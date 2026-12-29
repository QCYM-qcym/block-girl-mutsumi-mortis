"""Snapshot-only verification. No user windows, external input or player saves."""
import hashlib
import json
import os
import re
from pathlib import Path
import shutil
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[3]
ENGINE = Path('E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64_console.exe')
OUT = Path(sys.argv[1]).resolve()
OUT.mkdir(parents=True, exist_ok=False)
COPY = OUT / 'project'
COPY.mkdir()
prefixes = ('foundation/', 'game/', 'experiments/', 'production/', 'prototype/', 'tools/',
            'tests/beta_sprint/mv30_inter001/')
paths = subprocess.check_output(['git', '-C', str(ROOT), 'ls-files', '-z']).decode().split('\0')
paths += [p.relative_to(ROOT).as_posix() for folder in [
    ROOT / 'tests/beta_sprint/mv30_inter001',
    ROOT / 'game/levels/mutsumi/spatial_chapter/visuals'] if folder.exists()
    for p in folder.rglob('*') if p.is_file()]
hashes = {}
for name in sorted(set(paths)):
    if not name or not (name.startswith(prefixes) or name in ['project.godot', 'default_bus_layout.tres', 'icon.svg', 'icon.svg.import']):
        continue
    src = ROOT / name
    dst = COPY / name
    dst.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(src, dst)
    hashes[name] = hashlib.sha256(src.read_bytes()).hexdigest()
(OUT / 'SOURCE_SHA256.json').write_text(json.dumps(hashes, indent=2), encoding='utf-8')
env = os.environ.copy()
for key in ['APPDATA', 'LOCALAPPDATA', 'TEMP', 'TMP']:
    slot = OUT / 'profile' / key
    slot.mkdir(parents=True)
    env[key] = str(slot)
startup = subprocess.STARTUPINFO()
startup.dwFlags = subprocess.STARTF_USESHOWWINDOW
startup.wShowWindow = 0
runs = []

def execute(label, args):
    record = {'label': label, 'args': args, 'started': time.time()}
    with (OUT / f'{label}.stdout.log').open('wb') as stdout, (OUT / f'{label}.stderr.log').open('wb') as stderr:
        child = subprocess.Popen([str(ENGINE), '--path', str(COPY)] + args,
                                 env=env, startupinfo=startup, stdout=stdout, stderr=stderr)
        record['pid'] = child.pid
        try:
            record['exit_code'] = child.wait(timeout=180)
        except subprocess.TimeoutExpired:
            child.kill()
            child.wait()
            record['exit_code'] = 'TIMEOUT_OWNED_PROCESS_ONLY'
    record['seconds'] = time.time() - record['started']
    record['stderr_bytes'] = (OUT / f'{label}.stderr.log').stat().st_size
    stderr_text = (OUT / f'{label}.stderr.log').read_text(encoding='utf-8', errors='replace')
    record['engine_errors'] = len(re.findall(r'^(?:SCRIPT ERROR:|ERROR:)', stderr_text, re.MULTILINE))
    runs.append(record)
    return record['exit_code'] == 0 and record['engine_errors'] == 0

good = execute('import', ['--headless', '--editor', '--import'])
if good:
    mode = sys.argv[2] if len(sys.argv) > 2 else 'unit'
    script = 'test_classic.gd' if mode.startswith('classic') else 'test_atmosphere.gd'
    common = ['--script', 'res://tests/beta_sprint/mv30_inter001/' + script, '--',
              '--evidence=' + OUT.as_posix()]
    if mode in ['graphical', 'classic-graphical']:
        good = execute('graphical', ['--position', '30000,30000', '--audio-driver', 'Dummy',
                       '--disable-render-loop'] + common + ['--graphical'])
    else:
        good = execute(mode, ['--headless', '--verbose'] + common + (['--baseline'] if mode.endswith('baseline') else []))
manifest = {'head': subprocess.check_output(['git', '-C', str(ROOT), 'rev-parse', 'HEAD']).decode().strip(),
            'engine': str(ENGINE), 'engine_sha256': hashlib.sha256(ENGINE.read_bytes()).hexdigest(),
            'runs': runs, 'human_qa': 'NOT_RUN',
            'source_drift': [p for p, digest in hashes.items()
                             if hashlib.sha256((ROOT / p).read_bytes()).hexdigest() != digest]}
(OUT / 'PROCESS.json').write_text(json.dumps(manifest, indent=2), encoding='utf-8')
print(json.dumps(manifest, ensure_ascii=False))
sys.exit(0 if good and not manifest['source_drift'] else 1)
