"""Inspect committed MV31 inputs and MV36 notice pins. No archive, staging, or engine."""
from pathlib import Path
import hashlib
import json
import re
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[3]
BASE = 'b90cff71155519c512a0c83b149800dec9a4df35'
SOURCE = 'a58acc916d265c47c7c1d8c7f4e0825114345929'
sys.dont_write_bytecode = True
sys.path.insert(0, str(ROOT / 'tools/mv31_export12'))
sys.path.insert(0, str(ROOT / 'tools/mv36_delivery12'))
import export
import delivery


def git(*args):
    return subprocess.check_output(['git', *args], cwd=ROOT)


def candidate(name):
    # Mirror MV31 stage and exclusions, excluding metadata from the runtime set.
    path = Path(name)
    return not (set(path.parts) & {'source', 'previews', 'evidence', 'receipts', 'profile', '__pycache__'}
                or name in {'production/ui/beta_shell_01/icons_source.svg',
                            'production/ui/beta_shell_01/icons_source.svg.import'}
                or path.suffix in {'.md', '.py', '.ps1', '.txt', '.gif'}
                or path.suffix == '.json' and path.name not in {
                    'manifest.json', 'orientation_sprite_manifest.json', 'level_order.json',
                    'guide_zh.json', 'map_a.json', 'map_b.json', 'asset_manifest.json'})


def inspect():
    if git('diff', '--name-only', SOURCE, '--', 'tools/mv31_export12', 'tools/mv36_delivery12'):
        raise ValueError('Review filters again after tool changes')
    paths = set(git('ls-tree', '-r', '--name-only', SOURCE, '--', *export.INPUTS).decode().splitlines())
    staged = {p for p in paths if candidate(p)}
    changed = set(git('diff', '--name-only', BASE, SOURCE, '--', ':!tests', ':!docs').decode().splitlines())
    errors = sorted(changed - staged)
    if 'export_filter="all_resources"' not in export.PRESET:
        errors.append('resource filter')
    refs = set()
    shaders = sorted(n for n in staged if n.endswith('.gdshader'))
    icons = 'arch arrow check checked lock pause quit reset return settings slider_grab steps unchecked'.split()
    refs.update('production/ui/beta_shell_01/icons/' + i + '.svg' for i in icons)
    refs.update(export.POLICY['assets'])
    media = {p for p in staged if Path(p).suffix.lower() in {
        '.ttf', '.otf', '.ttc', '.woff', '.woff2', '.fnt', '.wav', '.mp3', '.ogg'}
        or '/lucide/' in p and p.endswith(('.gd', '.svg'))}
    errors.extend('unmatched media ' + n for n in sorted(media ^ set(export.POLICY['assets'])))
    notices = {p for p in paths if re.search(r'licen[cs]e|copyright|notice|credits|ofl\.txt$', Path(p).name, re.I)}
    errors.extend('unmatched notice ' + n for n in sorted(notices ^ set(export.POLICY['notices'])))
    for name in ('production/audio/p01/manifest.json', 'production/experimental/game_feel_01/audio/manifest.json'):
        manifest = json.loads(git('show', SOURCE + ':' + name))
        groups = [manifest] if '/p01/' in name else [manifest['music'], manifest['sfx']]
        for group in groups:
            for cue in group.values():
                refs.add(cue['path'].removeprefix('res://'))
    for role in ('ENV_%s_FLOOR', 'ENV_%s_BRIDGE', 'MEC_%s_PRESSURE_PLATE',
                 'MEC_%s_GATE', 'MEC_%s_EXIT', 'MEC_%s_WORLD_SWITCH'):
        for world in ['INNER', 'SURFACE']:
            key = 'BG_' + role % world + '_001'
            refs.add(f'production/art_3d/{key}/godot/{key}.tscn')
            refs.add(f'production/art_3d/{key}/reports/asset_manifest.json')
    for chapter in ['batch_01', 'spatial_chapter']:
        book = json.loads(git('show', SOURCE + ':game/levels/mutsumi/' + chapter + '/level_order.json'))
        for row in book['levels']:
            refs.update(row[k].removeprefix('res://') for k in ['scene', 'resource'])
    files = sorted(p for p in staged if p.endswith(('.gd', '.gdshader', '.tscn', '.tres')))
    batch = subprocess.run(['git', 'cat-file', '--batch'], cwd=ROOT, check=True,
                           input=''.join(SOURCE + ':' + p + '\n' for p in files).encode(),
                           stdout=subprocess.PIPE).stdout
    pos = 0
    inline = []
    for name in files:
        end = batch.index(b'\n', pos)
        size = int(batch[pos:end].split()[-1])
        text = batch[end+1:end+1+size].decode('utf8')
        pos = end + size + 2
        refs.update(re.findall(r'"res://([^"\n]+\.(?:gd|gdshader|tscn|tres|svg|png|glb|ttf|json|wav))"', text))
        if name in changed and 'Shader.new()' in text:
            inline.append(name)
        if name.endswith('reconstruction.gdshader'):
            for marker in ('void vertex() {', 'ALBEDO=c.rgb;', 'cull_disabled'):
                if text.count(marker) != 1:
                    errors.append('shader marker ' + marker)
        if name in changed and re.search(r'HTTPRequest|HTTPClient|WebSocket|OS\.execute|OS\.shell_open|Steam\.|#include|[A-Za-z]:[\\/]+(?:Users|godot|Study)[\\/]', text, re.I):
            errors.append('review external dependency ' + name)
    errors.extend(sorted(refs - staged))
    errors.extend('unreferenced shader ' + n for n in shaders if n not in refs)
    for kind, mapping in export.POLICY.items():
        for name, expected in mapping.items():
            if name not in paths or hashlib.sha256(git('show', SOURCE + ':' + name)).hexdigest() != expected:
                errors.append('pin ' + name)
            if kind == 'notices' and delivery.PINS.get(Path(name).name) != expected:
                errors.append('notice mismatch ' + name)
    for name in ('COPYRIGHT.txt', 'LICENSE.txt'):
        if export.HASHES[name] != delivery.PINS['Godot-' + name]:
            errors.append('Godot notice ' + name)
    for name in sorted(refs | changed):
        if any((p / '.gdignore').as_posix() in paths for p in Path(name).parents):
            errors.append('ignored ' + name)
    return dict(source=SOURCE, since=BASE, changed=sorted(changed), literal_and_dynamic_targets=len(refs),
                scanned=len(files), shaders=shaders, runtime_shader_sources=inline,
                assets=len(export.POLICY['assets']), notices=sorted(delivery.PINS), errors=errors)


if __name__ == '__main__':
    result = inspect()
    print(json.dumps(result, indent=2))
    sys.exit(bool(result['errors']))
