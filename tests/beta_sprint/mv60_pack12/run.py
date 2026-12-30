"""Read-only MV51 log audit and private-desktop playback lifetime controls."""
from pathlib import Path
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / 'mv38_space009'))
from run_isolated import isolated

ORIGINAL = Path('E:/godot/qa/mv51-00-export01')
ENGINE = Path('E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64.exe')
PACK = ORIGINAL / 'trial/Mutsumi.pck'
SHELL = 'res://game/shell/game_feel_shell.tscn'


def digest(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def inspect(path):
    log = path.with_suffix('.stdout').read_text(encoding='utf8', errors='replace')
    err = path.with_suffix('.stderr').read_text(encoding='utf8', errors='replace')
    leaks = re.findall(r'Leaked instance: (\w+):(\d+)', log)
    voices = re.findall(r'^VOICE (\S+) (-?\d+) (-?\d+) (\S+) (\S+)', log, re.M)
    expected = sorted(int(i) % (1 << 64) for voice in voices for i in voice[1:3])
    return dict(case=path.name, leaks=leaks, voices=voices,
                exact_ids=bool(leaks) and sorted(int(i) for _, i in leaks) == expected,
                events=[line for line in log.splitlines() if line.startswith(
                    ('MENU ', 'LEVEL ', 'DRAIN ', 'RETURN ', 'REQUEST', 'DIRECT_END', 'GRACEFUL_END'))],
                stderr=err, errors='ERROR:' in err + log)


def child(name, *args):
    # This helper inherits the private desktop and only writes under the new QA root.
    profile = Path.cwd() / (name + '-profile')
    for key in ('APPDATA', 'LOCALAPPDATA', 'TEMP', 'TMP'):
        folder = profile / key
        folder.mkdir(parents=True)
        os.environ[key] = str(folder)
    cmd = [ENGINE, '--headless', '--audio-driver', 'Dummy', '--verbose', '--main-pack',
           Path.cwd() / PACK.name, '--script', Path.cwd() / 'exit.gd', '--', *args]
    with open(name + '.stdout', 'xb') as stdout, open(name + '.stderr', 'xb') as stderr:
        return subprocess.run(cmd, stdout=stdout, stderr=stderr, timeout=45,
                              creationflags=subprocess.CREATE_NO_WINDOW).returncode


def main(label, selection):
    if not re.fullmatch('[A-Za-z0-9_-]+', label):
        raise ValueError('Use a new simple evidence suffix')
    out = ORIGINAL.parent / ('mv60-pack12-' + label)
    out.mkdir()
    if digest(ENGINE) != 'ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424':
        raise ValueError('Unexpected editor')
    pack = out / PACK.name
    shutil.copyfile(PACK, pack)
    if digest(pack) != '6e44d30c5f1d0487a0833eeea74057d6008a585d1adb0865990c32c077f0bc91':
        raise ValueError('Unexpected MV51 PCK')
    shutil.copyfile(HERE / 'exit.gd', out / 'exit.gd')
    report = dict(pck=digest(pack), editor=digest(ENGINE),
                  original=[inspect(p) for p in sorted(ORIGINAL.glob('scene-*.stdout'))],
                  controls=[])
    if len(report['original']) != 10:
        raise ValueError('Missing original scene logs')

    def run(name, mode, scene, level=''):
        code = isolated([sys.executable, '-B', str(HERE / 'run.py'), '--child',
                         name, mode, scene, level], out, 60)
        row = inspect(out / name)
        row['exit'] = code
        complete = 'DIRECT_END' if mode in ('direct', 'drain') else 'GRACEFUL_END'
        row['complete'] = not code and not row['errors'] and complete in row['events']
        report['controls'].append(row)
        (out / 'results.json').write_text(json.dumps(report, indent=2), encoding='utf8')
        print(name, code, len(row['leaks']), row['exact_ids'], row['events'][-2:], flush=True)
        if not row['complete']:
            print('INCOMPLETE', name, flush=True)

    def standard():
        for chapter in ('batch_01', 'spatial_chapter'):
            book = HERE.parents[2] / 'game/levels/mutsumi' / chapter / 'level_order.json'
            for entry in json.loads(book.read_text(encoding='utf8'))['levels']:
                for mode in ('direct', 'drain'):
                    run(mode + '-' + entry['id'], mode, entry['scene'])
        run('menu', 'menu', SHELL)
        for level in ('mutsumi_l01', 'spatial_face_lock_lab'):
            for mode in ('playing', 'pause', 'cycles'):
                run(mode + '-' + level, mode, SHELL, level)

    if selection == '--focused':
        for mode in ('cycles', 'pause_cycles', 'pause_wait', 'playing', 'pause_resume', 'pause_wait', 'playing', 'pause_wait'):
            run(str(len(report['controls'])) + '-' + mode, mode, SHELL, 'spatial_face_lock_lab')
    elif selection == '--immediate':
        for index in range(4):
            run('pause-' + str(index), 'pause', SHELL, 'spatial_face_lock_lab')
    else:
        standard()
    if digest(PACK) != report['pck'] or digest(pack) != report['pck']:
        raise RuntimeError('PCK changed')
    if any(not row['complete'] for row in report['controls']):
        raise RuntimeError('Incomplete diagnostic, inspect results.json')


if __name__ == '__main__':
    if sys.argv[1] == '--child':
        sys.exit(child(*sys.argv[2:]))
    main(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else '')
