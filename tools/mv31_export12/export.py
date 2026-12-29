"""Windows x64 feasibility experiment. Run from an approved Git snapshot, never a live project."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import struct
import subprocess
import tarfile
import time
import zipfile

PIN = 'f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011'
ENGINE = 'Godot_v4.7.2-stable_win64.exe'
HASHES = {
    'engine/' + ENGINE: 'ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424',
    'LICENSE.txt': 'b0435e3b3e4e55238f05f4b306f30524a1b2e20147810d436eaa554fa6855c80',
    'COPYRIGHT.txt': 'cb1980c88089573bcacd7221d777c689bb8bbd778799f24c27fca0fe5f774d6d',
}
ROOT = Path(__file__).resolve().parents[2]
POLICY = json.loads(Path(__file__).with_name('notices.json').read_text(encoding='utf8'))
INPUTS = ['docs/beta-sprint/mv38/FONT-CREDITS.txt',
          'foundation', 'game', 'production', 'prototype', 'tools/foundation/level',
          'experiments/game_feel_01', 'experiments/spatial_puzzle_batch_01',
          'tests/foundation/level/baker_fixture.gd', 'tests/foundation/level/baker_fixture.gd.uid',
          'default_bus_layout.tres', 'project.godot', 'icon.svg', 'icon.svg.import']
PRESET = '''[preset.0]
name="Windows Desktop"
platform="Windows Desktop"
runnable=true
advanced_options=true
export_filter="all_resources"
include_filter="*.json"
exclude_filter="*.md,*.py,*.ps1,*.txt,*.gif"
script_export_mode=2

[preset.0.options]
custom_template/release="{template}"
debug/export_console_wrapper=0
binary_format/embed_pck=false
binary_format/architecture="x86_64"
texture_format/s3tc_bptc=true
texture_format/etc2_astc=false
codesign/enable=false
application/modify_resources=false
application/export_angle=0
application/export_d3d12=0
'''


def sha(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def write(path, obj):
    path.write_text(json.dumps(obj, ensure_ascii=False, indent=2), encoding='utf8')


def stage(root, commit):
    project = root / 'project'
    project.mkdir()
    archive = root / 'snapshot.tar'
    subprocess.run(['git', 'archive', '-o', archive, commit, *INPUTS], check=True, cwd=ROOT)
    with tarfile.open(archive) as snapshot:
        for item in snapshot:
            path = project / item.name
            if item.name in ('production/ui/beta_shell_01/icons_source.svg',
                             'production/ui/beta_shell_01/icons_source.svg.import'):
                continue  # dimensionless symbol collection, individual icons ship separately
            if not item.isfile() or set(Path(item.name).parts) & {
                    'source', 'previews', 'evidence', 'receipts', 'profile', '__pycache__'}:
                continue
            if not path.resolve().is_relative_to(project):
                raise ValueError(item.name)
            if path.suffix == '.json' and path.name not in {
                    'manifest.json', 'orientation_sprite_manifest.json', 'level_order.json',
                    'guide_zh.json', 'map_a.json', 'map_b.json', 'asset_manifest.json'}:
                continue
            path.parent.mkdir(parents=True, exist_ok=True)
            data = snapshot.extractfile(item).read()
            if path.name == 'asset_manifest.json':
                # Preserve mechanism contracts and state tables alongside logical heights.
                write(path, json.loads(data, object_hook=without_baseline))
            else:
                with path.open('xb') as output:
                    output.write(data)
    cfg = project / 'project.godot'
    name = 'MV31Trial_' + commit[:12]
    text = cfg.read_text(encoding='utf8').replace('[application]', '[application]\n'
        'config/use_custom_user_dir=true\nconfig/custom_user_dir_name="' + name + '"')
    cfg.write_text(text + '\n[editor]\nexport/convert_text_resources_to_binary=false\n', encoding='utf8')
    return project


def collect_notices(project, cache, destination):
    """Preflight the entire set before creating the flat Windows directory."""
    expected = POLICY['notices']
    assets = POLICY['assets']
    found = set()
    media = set()
    reserved = {'godot-license.txt', 'godot-copyright.txt'}
    for path in project.rglob('*'):
        if not path.is_file():
            continue
        rel = path.relative_to(project).as_posix()
        key = path.name.casefold()
        if rel in expected or re.search(r'licen[cs]e|copyright|notice|credits|ofl\.txt$', key):
            if key in reserved:
                raise ValueError('Notice name collision: ' + rel)
            reserved.add(key)
            found.add(rel)
        if (rel in assets or path.suffix.lower() in {
                '.ttf', '.otf', '.ttc', '.woff', '.woff2', '.fnt', '.wav', '.mp3', '.ogg'}
                or '/lucide/' in rel and path.suffix.lower() in {'.gd', '.svg'}):
            media.add(rel)
    for label, actual, pins in [('notice', found, expected), ('asset', media, assets)]:
        if actual != set(pins):
            raise ValueError(f'Unexpected {label} inventory: {sorted(actual ^ set(pins))}')
        for rel, pin in pins.items():
            if sha(project / rel) != pin:
                raise ValueError(f'Changed {label}: {rel}')
    copies = {Path(rel).name: (project / rel, pin) for rel, pin in expected.items()}
    for name in ('LICENSE.txt', 'COPYRIGHT.txt'):
        copies['Godot-' + name] = (cache / name, HASHES[name])
    destination.mkdir()
    for name, (source, pin) in copies.items():
        data = source.read_bytes()
        if hashlib.sha256(data).hexdigest() != pin:
            raise ValueError('Notice digest mismatch: ' + name)
        with (destination / name).open('xb') as target:
            target.write(data)


def without_baseline(fields):
    fields.pop('baseline_file', None)
    return fields


def run(root, label, args, cwd, profile):
    env = os.environ.copy()
    for key, folder in [('APPDATA', 'Roaming'), ('LOCALAPPDATA', 'Local'), ('TEMP', 'Temp'), ('TMP', 'Temp')]:
        location = root / profile / folder
        location.mkdir(parents=True, exist_ok=True)
        env[key] = str(location)
    start = time.monotonic()
    result = subprocess.run(args, cwd=cwd, env=env, timeout=240, capture_output=True,
                            creationflags=subprocess.CREATE_NO_WINDOW)
    (root / (label + '.stdout')).write_bytes(result.stdout)
    (root / (label + '.stderr')).write_bytes(result.stderr)
    log = (result.stdout + result.stderr).decode('utf8', 'replace')
    errors = re.findall(r'(?m)^(?:ERROR|SCRIPT ERROR|FAIL):.*', log)
    receipt = dict(exit=result.returncode, seconds=round(time.monotonic()-start, 3),
                   errors=errors, stderr_bytes=len(result.stderr))
    write(root / (label + '.json'), receipt)
    if result.returncode or errors:
        raise RuntimeError(label + ' failed, see captured logs')
    return log


def audit(pck, project):
    # Plain, separate Godot 4.7.2 PCK v4. Fail closed on other formats.
    entries = {}
    with pck.open('rb') as stream:
        magic, fmt, major, minor, patch, flags, base, index = struct.unpack('<6I2Q', stream.read(40))
        if (magic, fmt, major, minor, patch, flags) != (0x43504447, 4, 4, 7, 2, 2):
            raise ValueError('Unexpected pack header')
        stream.seek(index)
        count, = struct.unpack('<I', stream.read(4))
        for _ in range(count):
            length, = struct.unpack('<I', stream.read(4))
            name = stream.read(length).rstrip(b'\0').decode()
            offset, size, _, entry_flags = struct.unpack('<QQ16sI', stream.read(36))
            if (entry_flags or name in entries or base + offset + size > index
                    or name.endswith(('.gd', '.py', '.ps1', '.cmd', '.bak', '.log', '.env', '.key'))
                    or re.search(r'(^|/)(profile|saves|\.git|user_data|editor|source|evidence)/', name)
                    or name.startswith('tests/') and not name.startswith('tests/foundation/level/baker_fixture.gd')):
                raise ValueError('Unapproved entry ' + name)
            entries[name] = (base + offset, size)
        expected = {x.relative_to(project).as_posix() for x in project.rglob('*.json')
                    if '.godot' not in x.parts}
        if {n for n in entries if n.endswith('.json')} != expected:
            raise ValueError('Unexpected JSON inventory')
        for name, (offset, size) in entries.items():
            stream.seek(offset)
            data = stream.read(size)
            if name.endswith('.gdc') and not data.startswith(b'GDSC'):
                raise ValueError('Expected bytecode ' + name)
            if name in expected and data != (project / name).read_bytes():
                raise ValueError('Changed manifest ' + name)
            if re.search(rb'(?i)[a-z]:[\\/]+(?:users|godot|study|appdata)[\\/]', data):
                raise ValueError('Local path in ' + name)
    return sorted(entries)


def main():
    parser = argparse.ArgumentParser()
    for arg in ['cache', 'tpz', 'output']:
        parser.add_argument('--' + arg, type=Path, required=True)
    parser.add_argument('--commit', required=True)
    a = parser.parse_args()
    root = a.output.resolve()
    if not re.fullmatch('[0-9a-f]{40}', a.commit):
        raise ValueError('Provide an exact Git commit')
    if root.exists() or any((p / '.git').exists() for p in root.parents):
        raise ValueError('Use a fresh output outside Git')
    if sha(a.tpz) != PIN or any(sha(a.cache / f) != h for f, h in HASHES.items()):
        raise ValueError('Unexpected official engine, license or template digest')
    root.mkdir(parents=True)
    template = root / 'windows_release_x86_64.exe'
    with zipfile.ZipFile(a.tpz) as archive:
        template.write_bytes(archive.read('templates/' + template.name))
    editor = root / ENGINE
    shutil.copyfile(a.cache / 'engine' / ENGINE, editor)
    project = stage(root, a.commit)
    (project / 'export_presets.cfg').write_text(PRESET.format(template=template.as_posix()), encoding='utf8')
    dist = root / 'trial'
    dist.mkdir()
    exe = dist / 'Mutsumi.exe'
    collect_notices(project, a.cache, dist / 'licenses')
    write(root / 'origin.json', dict(commit=a.commit, template_sha256=sha(template), tpz=PIN, engine=HASHES))
    base = [editor, '--headless', '--path', project]
    run(root, 'import', base + ['--import'], root, 'build-profile')
    run(root, 'export', base + ['--export-release', 'Windows Desktop', exe], root, 'build-profile')
    pck = exe.with_suffix('.pck')
    write(root / 'files.json', {p.relative_to(dist).as_posix(): sha(p) for p in dist.rglob('*') if p.is_file()})
    if sha(exe) != sha(template) or not pck.is_file():
        raise ValueError('Unexpected executable or missing pack')
    write(root / 'entries.json', audit(pck, project))
    cold = run(root, 'cold', [exe, '--headless', '--quit-after', '90', '--verbose'], dist, 'cold-profile')
    profile = root / 'cold-profile/Roaming' / ('MV31Trial_' + a.commit[:12])
    if 'game/shell/game_feel_shell.tscn' not in cold or not (profile / 'logs/godot.log').is_file():
        raise RuntimeError('Missing menu or isolated log')
    assets = sorted('res://' + x.relative_to(project).as_posix() for x in project.rglob('*')
                    if x.suffix in {'.wav', '.glb', '.png', '.ttf', '.svg'} and '.godot' not in x.parts)
    if not assets:
        raise ValueError('Empty resource list')
    (root / 'assets.txt').write_text('\n'.join(assets), encoding='utf8', newline='\n')
    probe = Path(__file__).with_name('probe.gd').resolve()
    log = run(root, 'probe', [editor, '--headless', '--main-pack', pck, '--script', probe], dist, 'probe-profile')
    if 'MV31_PASS' not in log:
        raise RuntimeError('Probe did not finish')
    for chapter in ['batch_01', 'spatial_chapter']:
        book = project / 'game/levels/mutsumi' / chapter / 'level_order.json'
        for row in json.loads(book.read_text(encoding='utf8'))['levels']:
            scene = row['scene']
            label = 'scene-' + row['id']
            if not re.fullmatch('[a-zA-Z0-9_-]+', label):
                raise ValueError('Invalid scene ID')
            # Official release disables path overrides. Use the editor with the unchanged PCK.
            log = run(root, label, [editor, '--headless', '--main-pack', pck, '--verbose', '--quit-after', '15', scene],
                      dist, label + '-profile')
            if 'Loading resource: ' + scene not in log:
                raise RuntimeError('Scene override not confirmed ' + scene)


if __name__ == '__main__':
    main()
