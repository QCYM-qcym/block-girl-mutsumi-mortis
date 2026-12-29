"""Read-only package/catalog/evidence audit. Never launches gameplay or edits saves."""
import argparse
import hashlib
import json
from pathlib import Path
import struct
import subprocess


def digest(data):
    return hashlib.sha256(data).hexdigest()


def audit(build, repo, evidence):
    identity = json.loads((build / 'BUILD_IDENTITY.json').read_text(encoding='utf-8'))
    source = identity['integration_commit']
    tree = subprocess.check_output(['git', '-C', str(repo), 'ls-tree', '-rz', source])
    blobs = {}
    for row in tree.split(b'\0'):
        if row:
            header, name = row.split(b'\t', 1)
            blobs[name.decode('utf-8')] = header.split()[2].decode()
    errors = []
    source_count = 0
    for row in identity['files']:
        path = build / row['path']
        if not path.is_file():
            errors.append({'missing': row['path']})
            continue
        data = path.read_bytes()
        if len(data) != row['bytes'] or digest(data) != row['sha256']:
            errors.append({'manifest_mismatch': row['path']})
        if row['kind'] == 'git_source':
            source_count += 1
            blob = hashlib.sha1(b'blob ' + str(len(data)).encode() + b'\0' + data).hexdigest()
            if blobs.get(row['path'].removeprefix('project/')) != blob:
                errors.append({'source_mismatch': row['path']})
    entries = []
    for rel in ['batch_01/level_order.json', 'spatial_chapter/level_order.json']:
        entries += json.loads((build / 'project/game/levels/mutsumi' / rel).read_text(encoding='utf-8'))['levels']
    if len(entries) != 10 or len({r['id'] for r in entries}) != 10:
        errors.append('Expected ten unique catalog entries')
    for row in entries:
        for key in ['scene', 'resource']:
            if not (build / 'project' / row[key].removeprefix('res://')).is_file():
                errors.append({'entry_missing': row['id'], 'field': key})
    historical = json.loads((evidence / 'native_graphical_report.json').read_text(encoding='utf-8'))
    captures = []
    for row in historical['captures']:
        path = evidence / Path(row['path']).name
        data = path.read_bytes()
        if data[:8] != b'\x89PNG\r\n\x1a\n':
            errors.append({'not_png': path.name})
            continue
        dimensions = list(struct.unpack('>II', data[16:24]))
        if dimensions != row['viewport']:
            errors.append({'capture_size_mismatch': path.name})
        captures.append({'file': path.name, 'sha256': digest(data), 'actual_png_dimensions': dimensions})
    return {'build_source': source, 'build': str(build), 'manifest_files': len(identity['files']),
            'git_source_files': source_count, 'identity_sha256': digest((build / 'BUILD_IDENTITY.json').read_bytes()),
            'catalog': entries, 'historical_captures': captures, 'errors': errors,
            'scope': 'Read-only identity/catalog-file and historical capture dimension audit; NOT runtime entry/progression',
            'human_qa': 'NOT_RUN', 'new_gameplay': 'NOT_RUN', 'softlocks': 'NOT_ASSESSED'}


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--build', type=Path, required=True)
    parser.add_argument('--repo', type=Path, required=True)
    parser.add_argument('--historical-evidence', type=Path, required=True)
    parser.add_argument('--out', type=Path, required=True)
    args = parser.parse_args()
    result = audit(args.build, args.repo, args.historical_evidence)
    # Exclusive output creation preserves previous evidence, including failed audits.
    with args.out.open('x', encoding='utf-8') as stream:
        json.dump(result, stream, ensure_ascii=False, indent=2)
    print(json.dumps({k: result[k] for k in ['build_source', 'manifest_files', 'git_source_files', 'errors', 'human_qa']}, ensure_ascii=False))
    raise SystemExit(bool(result['errors']))
