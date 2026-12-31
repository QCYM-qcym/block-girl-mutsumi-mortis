from pathlib import Path
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / 'tests/beta_sprint/mv30_space009'))
from run_isolated import isolated

BASE = '2489ea5664ead76d41a492a86d20102975ae09e7'
out = Path(sys.argv[1]).resolve()
renderer, variant, map_id = sys.argv[2:5]
assert out.parent == Path('E:/godot/qa') and out.name.startswith('mv82-space009-')
assert renderer in ['forward_plus', 'gl_compatibility']
assert variant in ['current', 'removed']
assert map_id in ['face_lock_lab', 'rubik_spatial_puzzle_01']
out.mkdir(exist_ok=False)
engine = Path('E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64.exe')
def sha(p): return hashlib.sha256(p.read_bytes()).hexdigest()
def git(*args): return subprocess.check_output(['git', *args], cwd=ROOT).decode().strip()
assert sha(engine) == 'ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424'
production = ['game', 'foundation', 'experiments', 'production', 'prototype', 'tools', 'project.godot', 'default_bus_layout.tres', 'icon.svg', 'icon.svg.import']
assert not git('diff', '--name-only', BASE, '--', *production), 'Production differs from assigned base'
source_sha = git('rev-parse', 'HEAD')
for key in ['APPDATA', 'LOCALAPPDATA', 'TEMP', 'TMP']:
    path = out / 'profile' / key
    path.mkdir(parents=True)
    os.environ[key] = str(path)
os.environ.update(MV82_OUTPUT=out.as_posix(), MV82_MAP=map_id, MV82_VARIANT=variant, MV82_SOURCE_SHA=source_sha)
names = git('ls-files', '-z', '--', *production).strip('\0').split('\0')
names += ['tests/beta_sprint/mv82_space009/check.gd']
project = out / 'project'
for name in names:
    dest = project / name
    dest.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(ROOT / name, dest)
sources = {n: sha(ROOT / n) for n in names}
(out / 'sources.json').write_text(json.dumps(sources, indent=2), encoding='utf8')
target = 'game/levels/mutsumi/spatial_chapter/spatial_level.gd'
removed = '\tif host.camera.environment == null and get_world_3d().environment == null:\n\t\thost.camera.environment = Environment.new()\n'
if variant == 'removed':
    raw = (project / target).read_bytes()
    exact = removed.replace('\n', '\r\n').encode() if b'\r\n' in raw else removed.encode()
    assert raw.count(exact) == 1
    (project / target).write_bytes(raw.replace(exact, b''))
    (out / 'ablation.diff').write_text('--- a/' + target + '\n+++ b/' + target + '\n@@ camera Environment ablation only @@\n' + ''.join('-' + line + '\n' for line in removed.splitlines()), encoding='utf8')
effective = {n: sha(project / n) for n in names}
(out / 'effective_sources.json').write_text(json.dumps(effective, indent=2), encoding='utf8')
changed = [n for n in names if sources[n] != effective[n]]
assert changed == ([target] if variant == 'removed' else [])
command = [str(engine), '--path', str(project), '--audio-driver', 'Dummy']
assert isolated(command + ['--headless', '--editor', '--import', '--log-file', str(out / 'import.log')], project, 240) == 0
imported = {n: sha(project / n) for n in names}
import_changes = [n for n in names if imported[n] != effective[n]]
assert all(n.endswith('.import') for n in import_changes)
import_diagnostics = re.findall(r'^.*(?:ERROR:|WARNING:).*$', (out / 'import.log').read_text('utf8'), re.M)
assert all('icons_source.svg' in line or 'ImageLoaderSVG:' in line for line in import_diagnostics)
code = isolated(command + ['--rendering-method', renderer, '--rendering-driver', 'd3d12' if renderer == 'forward_plus' else 'opengl3', '--fixed-fps', '60', '--max-fps', '60', '--windowed', '--resolution', '960x720', '--log-file', str(out / 'run.log'), '--script', 'res://tests/beta_sprint/mv82_space009/check.gd'], project, 600)
report = json.loads((out / 'report.json').read_text('utf8')) if (out / 'report.json').exists() else {}
diagnostics = re.findall(r'^.*(?:ERROR:|WARNING:|FAIL:).*$', (out / 'run.log').read_text('utf8'), re.M)
drift = [n for n in names if sha(ROOT / n) != sources[n] or sha(project / n) != imported[n]]
expected = 16 if map_id == 'face_lock_lab' else 32
passed = code == 0 and not diagnostics and not drift and report.get('failures') == [] and len(report.get('frames', [])) == expected
for frame in report.get('frames', []): assert sha(out / frame['file']) == frame['sha256']
proof = {n: sha(out / n) for n in ['menu.png', 'L05.png'] if (out / n).exists()}
passed = passed and len(proof) == 2
meta = dict(base=BASE, source_commit=source_sha, branch=git('branch', '--show-current'), renderer=renderer, variant=variant, map=map_id, script_sha256=sources[names[-1]], original_spatial_level_sha256=sources[target], effective_spatial_level_sha256=effective[target], patched_paths=changed, fixed_fps=60, capture_freezes_processing=True, exit=code, checks=report.get('checks'), frames=len(report.get('frames', [])), proof=proof, diagnostics=diagnostics, source_drift=drift, import_changes=import_changes, import_diagnostics=import_diagnostics, passed=passed, desktop='private never switched', os_input=False, engine_sha256=sha(engine))
(out / 'process.json').write_text(json.dumps(meta, indent=2), encoding='utf8')
print(json.dumps(meta))
raise SystemExit(0 if passed else 1)
