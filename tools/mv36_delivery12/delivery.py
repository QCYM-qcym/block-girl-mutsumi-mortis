"""Build and independently recheck a Windows ZIP against trusted MV31 receipts."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import stat
import zipfile

ZIP = 'Mutsumi-Win64.zip'
TOP = 'Mutsumi-Win64/'
EXE = 'd34d36f3be1a6c49c56525ae86469b92e4f417ddf0b43cf00dd80c385c4b0562'
TPZ = 'f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011'
POLICY = json.loads((Path(__file__).resolve().parents[1] / 'mv31_export12/notices.json').read_text(encoding='utf8'))
PINS = {'Godot-LICENSE.txt': 'b0435e3b3e4e55238f05f4b306f30524a1b2e20147810d436eaa554fa6855c80',
        'Godot-COPYRIGHT.txt': 'cb1980c88089573bcacd7221d777c689bb8bbd778799f24c27fca0fe5f774d6d'}
for path, pin in POLICY['notices'].items():
    name = Path(path).name
    if name.casefold() in {key.casefold() for key in PINS}:
        raise ValueError('Notice name collision: ' + name)
    PINS[name] = pin
LICENSES = set(PINS)
ALLOW = {'Mutsumi.exe', 'Mutsumi.pck'} | {'licenses/' + name for name in LICENSES}
GUIDE = """方块少女 · 若叶睦 | Mutsumi Veilshift
Windows 64 位离线试玩

1. 在 ZIP 上右键选择“全部解压”，选择一个新文件夹。
2. 打开 Mutsumi-Win64，双击 Mutsumi.exe。请勿在压缩包内直接运行。
3. 保留同目录的 Mutsumi.pck 和 licenses 文件夹。无需安装 Steam 或 Godot。

同一源码版本的试玩副本使用同一份试验进度，重新解压不会重置进度。
若无法启动，请先检查是否完整解压，再对照 SHA256SUMS.txt 核对文件。
来源见 SOURCE.json，许可见 licenses 文件夹。
"""


def require(ok, message):
    if not ok:
        raise ValueError(message)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def file_hash(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def plain(path, directory=False):
    info = path.lstat()
    require(not getattr(info, 'st_file_attributes', 0) & stat.FILE_ATTRIBUTE_REPARSE_POINT
            and (stat.S_ISDIR if directory else stat.S_ISREG)(info.st_mode),
            f'Unexpected link or file type: {path.name}')
    return path


def fresh(path, *protected):
    target = path.resolve()
    require(not path.is_symlink() and not path.exists() and not target.exists()
            and not any(target.is_relative_to(p.resolve()) for p in protected)
            and not any((p / '.git').exists() for p in target.parents),
            'Choose a new external directory outside the input and Git')
    target.mkdir(parents=True)
    return target


def check_receipts(root, source):
    def read(name):
        return json.loads(plain(root / name).read_text(encoding='utf8'))

    require(re.fullmatch('[0-9a-f]{40}', source), 'Expected full lowercase source SHA')
    plain(root, True)
    origin = read('origin.json')
    require(origin['commit'] == source and origin['template_sha256'] == EXE
            and origin['tpz'] == TPZ, 'Source or Godot template mismatch')
    files = read('files.json')
    require(set(files) == ALLOW and files['Mutsumi.exe'] == EXE, 'Unexpected trial manifest')
    for name in ('LICENSE.txt', 'COPYRIGHT.txt'):
        require(files['licenses/Godot-' + name] == origin['engine'][name], 'Godot notice mismatch')
    probe = plain(root / 'probe.stdout').read_text(encoding='utf8')
    scenes = set(re.findall(r'^SCENE ([a-zA-Z0-9_-]+)$', probe, re.M))
    require(len(scenes) == 10 and probe.rstrip().endswith('RESULT scenes=10 baked=5 missing=0\nMV31_PASS'),
            'Incomplete resource probe')
    for label in ['import', 'export', 'cold', 'probe', *('scene-' + s for s in scenes)]:
        receipt = read(label + '.json')
        require(receipt['exit'] == 0 and receipt['errors'] == [], 'Failed stage ' + label)
    entries = read('entries.json')
    require(entries and 'project.binary' in entries and not any(
        n.endswith(('.gd', '.py', '.ps1', '.log', '.bak')) for n in entries), 'Missing or unsafe PCK audit')
    return files


def checked_payload(root, source):
    """Distribution gate over the receipt/byte checks, independent of files.json pins."""
    data = payload(root, source)
    for name, pin in PINS.items():
        require(digest(data['licenses/' + name]) == pin, 'Unexpected notice digest: ' + name)
    entries = json.loads(plain(root / 'entries.json').read_text(encoding='utf8'))
    expected = {n + ('c' if n.endswith('.gd') else '.import') for n in POLICY['assets']}
    actual = {n for n in entries if n.lower().endswith((
        '.ttf.import', '.otf.import', '.ttc.import', '.woff.import', '.woff2.import',
        '.fnt.import', '.wav.import', '.ogg.import', '.mp3.import'))
        or '/lucide/' in n and n.endswith(('.gdc', '.svg.import'))}
    require(actual == expected, 'Unregistered or missing licensed assets')
    return data


def payload(root, source):
    hashes = check_receipts(root, source)
    trial = plain(root / 'trial', True)
    for folder, expected in [(trial, {'Mutsumi.exe', 'Mutsumi.pck', 'licenses'}),
                             (trial / 'licenses', LICENSES)]:
        require({p.name for p in plain(folder, True).iterdir()} == expected, 'Unexpected trial contents')
    data = {}
    for name in sorted(ALLOW):
        raw = plain(trial / name).read_bytes()
        require(raw and digest(raw) == hashes[name], 'Changed trial file ' + name)
        if name == 'Mutsumi.pck':
            require(raw.startswith(b'GDPC') and ('MV31Trial_' + source[:12]).encode() in raw,
                    'Pack profile does not match the source revision')
        if name != 'Mutsumi.exe':
            # Stock EXE is pinned. Check pack and notices for workstation paths.
            for pattern in (rb'(?i)[a-z]:[\\/]+(?:users|godot|study|appdata|worktrees|temp)[\\/]',
                            rb'(?<![A-Za-z])[A-Za-z]:[\\/]+[A-Za-z0-9_. -]{2,}[\\/]',
                            rb'/(?:home|Users)/[^/]+/'):
                require(not re.search(pattern, raw), 'Local path in ' + name)
        if name.startswith('licenses/'):
            require(not re.search(r'(?i)(?<!\w)[a-z]:[\\/]|\\\\\w+\\', raw.decode('utf8')),
                    'Absolute path in notice')
        data[name] = raw
    data['双击试玩说明.txt'] = GUIDE.replace('\n', '\r\n').encode('utf-8-sig')
    data['SOURCE.json'] = json.dumps({
        'source_sha': source, 'platform': 'Windows x86_64', 'engine': 'Godot 4.7.2 stable',
        'template_archive_sha256': TPZ, 'license_directory': 'licenses',
        'upstream': 'https://github.com/godotengine/godot/releases/tag/4.7.2-stable',
    }, indent=2).encode()
    data['SHA256SUMS.txt'] = ''.join(f'{digest(data[n])}  {n}\n' for n in sorted(data)).encode()
    return data


def sidecar(archive):
    return (file_hash(archive) + '  ' + ZIP + '\n').encode()


def verify(directory, data, root, extract=None):
    archive = plain(plain(directory, True) / ZIP)
    require(plain(directory / (ZIP + '.sha256')).read_bytes() == sidecar(archive), 'ZIP hash mismatch')
    with zipfile.ZipFile(archive) as z:
        require(not z.comment and z.namelist() == [TOP + n for n in sorted(data)], 'Unexpected ZIP inventory')
        for name, raw in data.items():
            info = z.getinfo(TOP + name)
            require(info.orig_filename == TOP + name and not info.extra and not info.comment
                    and info.external_attr == 0o100644 << 16 and info.file_size == len(raw)
                    and z.read(info) == raw, 'ZIP content mismatch ' + name)
        if extract is not None:
            dest = fresh(extract, root, directory)
            for name in data:
                path = dest / TOP / name
                path.parent.mkdir(parents=True, exist_ok=True)
                with path.open('xb') as out:
                    out.write(z.read(TOP + name))
                require(file_hash(path) == digest(data[name]), 'Extracted file mismatch ' + name)
    print(f'PASS {len(data)} files SHA256 {file_hash(archive)}')


def build(root, directory, data):
    directory = fresh(directory, root)
    archive = directory / ZIP
    with zipfile.ZipFile(archive, 'x') as z:
        for name in sorted(data):
            info = zipfile.ZipInfo(TOP + name)
            info.create_system = 3
            info.external_attr = 0o100644 << 16
            z.writestr(info, data[name], compress_type=zipfile.ZIP_DEFLATED, compresslevel=6)
    with (directory / (ZIP + '.sha256')).open('xb') as out:
        out.write(sidecar(archive))
    verify(directory, data, root)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('command', choices=['build', 'verify'])
    parser.add_argument('--root', required=True, type=Path)
    parser.add_argument('--source-sha', required=True)
    parser.add_argument('--output', required=True, type=Path)
    parser.add_argument('--extract', type=Path)
    args = parser.parse_args()
    expected = checked_payload(args.root, args.source_sha)
    if args.command == 'build':
        require(args.extract is None, 'Use verify for extraction')
        build(args.root, args.output, expected)
    else:
        verify(args.output, expected, args.root, args.extract)
