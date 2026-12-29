"""Offline source-playable wrapper. Python stdlib only; never exports a project."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import urllib.request
import zipfile

VERSION = "4.7.2-stable"
ARCHIVE = f"Godot_v{VERSION}_win64.exe.zip"
EXE = f"Godot_v{VERSION}_win64.exe"
CONSOLE = f"Godot_v{VERSION}_win64_console.exe"
RELEASE = f"https://github.com/godotengine/godot/releases/download/{VERSION}/"
SOURCE = f"https://raw.githubusercontent.com/godotengine/godot/{VERSION}/"
# Official release asset digest plus official source license files, pinned 2026-12-30.
PINS = {
    ARCHIVE: "731980f9608d61333e5baf54a2ef17210acc7a538446c0cb9969f002aca1e953",
    "LICENSE.txt": "b0435e3b3e4e55238f05f4b306f30524a1b2e20147810d436eaa554fa6855c80",
    "COPYRIGHT.txt": "cb1980c88089573bcacd7221d777c689bb8bbd778799f24c27fca0fe5f774d6d",
}
PLAY_CMD = '@echo off\r\npowershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0play.ps1"\r\nif errorlevel 1 pause\r\n'
PLAY_PS1 = r'''param([switch]$Headless, [int]$QuitAfterFrames=0)
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$engine = Join-Path $root 'engine/Godot_v4.7.2-stable_win64.exe'
$project = Join-Path $root 'project'
$profile = Join-Path $root 'portable-profile'
$env:APPDATA = Join-Path $profile 'Roaming'
$env:LOCALAPPDATA = Join-Path $profile 'Local'
$env:TEMP = Join-Path $profile 'Temp'
$env:TMP = $env:TEMP
New-Item -ItemType Directory -Force -Path $env:APPDATA,$env:LOCALAPPDATA,$env:TEMP | Out-Null
$gameArgs = @('--path', $project, '--log-file', (Join-Path $profile 'game.log'))
if ($Headless) { $gameArgs += '--headless' }
if ($QuitAfterFrames -gt 0) { $gameArgs += @('--quit-after', [string]$QuitAfterFrames) }
# Call operator preserves Unicode, whitespace and shell metacharacters in paths.
& $engine @gameArgs
exit $LASTEXITCODE
'''


def digest(path):
    h = hashlib.sha256()
    with Path(path).open('rb') as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b''):
            h.update(block)
    return h.hexdigest()


def write_json(path, value):
    Path(path).write_text(json.dumps(value, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')


def check_engine(cache):
    cache = Path(cache).resolve()
    for name, sha in PINS.items():
        if digest(cache / name) != sha:
            raise ValueError(f'Official engine checksum mismatch: {name}')
    # Also prove extracted executables are the exact bytes in the verified ZIP.
    with zipfile.ZipFile(cache / ARCHIVE) as archive:
        for name in (EXE, CONSOLE):
            if hashlib.sha256(archive.read(name)).hexdigest() != digest(cache / 'engine' / name):
                raise ValueError(f'Extracted executable mismatch: {name}')
    return cache


def fetch_engine(destination):
    destination = Path(destination).resolve()
    # Existing verified cache can be reused; an incomplete cache is never overwritten.
    if destination.exists():
        return check_engine(destination)
    destination.mkdir(parents=True)
    for name, sha in PINS.items():
        url = RELEASE + name if name == ARCHIVE else SOURCE + name
        urllib.request.urlretrieve(url, destination / name)
        if digest(destination / name) != sha:
            raise ValueError(f'Download checksum mismatch: {name}; preserved for inspection')
    (destination / 'engine').mkdir()
    with zipfile.ZipFile(destination / ARCHIVE) as archive:
        for name in (EXE, CONSOLE):
            # No arbitrary ZIP member extraction or traversal.
            (destination / 'engine' / name).write_bytes(archive.read(name))
    write_json(destination / 'PROVENANCE.json', {
        'version': VERSION, 'release': RELEASE, 'source': SOURCE, 'sha256': PINS,
    })
    return check_engine(destination)


def inventory(root):
    """Reject links/junctions and exclude only VCS + machine/editor caches."""
    files = []
    for parent, dirs, names in os.walk(root, followlinks=False):
        for name in dirs + names:
            entry = Path(parent) / name
            if entry.is_symlink() or (hasattr(entry, 'is_junction') and entry.is_junction()):
                raise ValueError(f'Link or junction is not a package input: {entry}')
        dirs[:] = [d for d in dirs if d not in {'.git', '__pycache__'} and not (
            Path(parent).name == '.godot' and d in {'editor', 'shader_cache'})]
        for name in names:
            if name != '.git' and not name.endswith('.pyc'):
                files.append((Path(parent) / name).relative_to(root))
    return sorted(files)


def inside(path, parent):
    return path == parent or parent in path.parents


def build(source, engine_cache, output, source_sha, source_label):
    source, output = Path(source).resolve(), Path(output).resolve()
    cache = check_engine(engine_cache)
    if len(source_sha) != 40 or any(c not in '0123456789abcdef' for c in source_sha):
        raise ValueError('Source SHA must be a full lowercase Git SHA supplied by the build owner')
    if not (source / 'project.godot').is_file() or not (source / '.godot/imported').is_dir():
        raise ValueError('Expected an existing prepared source-playable project with import cache')
    archive_path = Path(str(output) + '.zip')
    checksum_path = Path(str(archive_path) + '.sha256')
    if any(p.exists() for p in (output, archive_path, checksum_path)):
        raise ValueError('Output directory or ZIP already exists; choose a new output name')
    if inside(output, source) or inside(source, output) or inside(output, cache):
        raise ValueError('Output must be separate from source and engine cache')
    for parent in [output.parent, *output.parents]:
        if (parent / '.git').exists():
            raise ValueError('Keep engine and packages outside every Git worktree')
    paths = inventory(source)
    before = {p.as_posix(): digest(source / p) for p in paths}
    output.mkdir(parents=True)
    for rel in paths:
        dest = output / 'project' / rel
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(source / rel, dest)
        if digest(dest) != before[rel.as_posix()]:
            raise ValueError(f'Source changed during copy: {rel}')
    # Never silently certify a source package that changed while being copied.
    if paths != inventory(source) or any(digest(source / p) != before[p.as_posix()] for p in paths):
        raise ValueError('Source changed during packaging; incomplete output retained')
    (output / 'engine').mkdir()
    (output / 'licenses/godot').mkdir(parents=True)
    for name in (EXE, CONSOLE):
        shutil.copy2(cache / 'engine' / name, output / 'engine' / name)
    for name in ('LICENSE.txt', 'COPYRIGHT.txt'):
        shutil.copy2(cache / name, output / 'licenses/godot' / name)
    (output / 'Play.cmd').write_bytes(PLAY_CMD.encode('ascii'))
    (output / 'play.ps1').write_text(PLAY_PS1, encoding='utf-8-sig')
    (output / 'README.txt').write_text(
        'Mutsumi Veilshift - offline source-playable candidate\n\n'
        'Windows x64: fully extract ZIP to a writable folder, then double-click Play.cmd.\n'
        'No Steam, installed Godot, Python or network required to play.\n'
        'PowerShell 5.1 (Windows built-in) is required. Do not run from inside ZIP.\n'
        'Saves, logs and temporary files stay in portable-profile beside this launcher.\n'
        'Each new extraction starts with an isolated profile; move the entire folder to retain saves.\n'
        'Keep all engine/project/licenses files together. This is not an exported EXE build.\n'
        'Human QA, graphical acceptance and asset redistribution approval are separate gates.\n'
        'Godot MIT and third-party notices: licenses/godot/. Project notices remain under project/.\n',
        encoding='utf-8')
    write_json(output / 'BUILD_IDENTITY.json', {
        'format': 1, 'kind': 'offline-source-playable', 'source_sha_owner_declared': source_sha,
        'source_label': source_label, 'source_files_sha256': before,
        'engine_version': VERSION, 'engine_archive_url': RELEASE + ARCHIVE,
        'engine_archive_sha256': PINS[ARCHIVE], 'engine_exe_sha256': digest(cache / 'engine' / EXE),
        'engine_license_source': SOURCE, 'save_isolation': 'portable-profile (APPDATA/LOCALAPPDATA/TEMP/TMP)',
        'human_qa': 'NOT_RUN', 'redistribution_asset_review': 'PENDING_OWNER_APPROVAL',
    })
    immutable = {p.relative_to(output).as_posix(): digest(p)
                 for p in sorted(output.rglob('*')) if p.is_file()}
    write_json(output / 'SHA256.json', immutable)
    verify(output)
    # Exclusive creation: never overwrite an older package.
    with zipfile.ZipFile(archive_path, 'x', zipfile.ZIP_DEFLATED) as archive:
        for rel in [*immutable, 'SHA256.json']:
            archive.write(output / rel, output.name + '/' + rel)
    with checksum_path.open('x', encoding='utf-8') as stream:
        stream.write(digest(archive_path) + '  ' + archive_path.name + '\n')
    return output


def verify(package):
    package = Path(package).resolve()
    manifest = json.loads((package / 'SHA256.json').read_text(encoding='utf-8'))
    for rel, expected in manifest.items():
        path = (package / rel).resolve()
        if not inside(path, package) or digest(path) != expected:
            raise ValueError(f'Package checksum mismatch or unsafe path: {rel}')
    return len(manifest)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest='command', required=True)
    fetch = commands.add_parser('fetch-engine')
    fetch.add_argument('--destination', type=Path, required=True)
    package = commands.add_parser('build')
    package.add_argument('--source-project', type=Path, required=True)
    package.add_argument('--engine-cache', type=Path, required=True)
    package.add_argument('--output', type=Path, required=True)
    package.add_argument('--source-sha', required=True)
    package.add_argument('--source-label', required=True)
    check = commands.add_parser('verify')
    check.add_argument('package', type=Path)
    args = parser.parse_args()
    if args.command == 'fetch-engine':
        print(fetch_engine(args.destination))
    elif args.command == 'build':
        print(build(args.source_project, args.engine_cache, args.output, args.source_sha, args.source_label))
    else:
        print(f'PASS: {verify(args.package)} file checksums')


if __name__ == '__main__':
    main()
