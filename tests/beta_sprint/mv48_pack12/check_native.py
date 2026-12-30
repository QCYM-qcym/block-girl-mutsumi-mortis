"""Validate an extracted MV36 delivery against a trusted MV31 export, then run a private copy."""
import argparse
import json
import os
from pathlib import Path
import shutil
import sys
import time

sys.dont_write_bytecode = True
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from mv46_pack12.check_native import check, delivery, isolated

FALLBACK = 'WARNING: Image format RGB8 not supported by hardware, converting to RGBA8.'


def inspect_log(text):
    lines = text.splitlines()
    graphics = [line for line in lines if 'Using Device' in line]
    menu = any('Loading resource: res://game/shell/game_feel_shell.tscn' in line for line in lines)
    issues = [line for line in lines if any(key in line for key in ('ERROR:', 'WARNING:', 'FAIL:'))]
    return dict(graphics=graphics, shell_loaded=menu, rgb8_conversions=issues.count(FALLBACK),
                blocking=[line for line in issues if line != FALLBACK])


def accept(root, source, extracted, evidence, zipdir=None):
    data = delivery.checked_payload(root, source)
    delivery.plain(extracted, True)
    game = extracted if (extracted / 'Mutsumi.exe').exists() else extracted / delivery.TOP
    check(game, data)
    protected = [root, extracted]
    if zipdir is not None:
        delivery.verify(zipdir, data, root)
        protected.append(zipdir)
    out = delivery.fresh(evidence, *protected)
    result = dict(status='FAIL', source_sha=source, zip_checked=zipdir is not None,
                  files={name: delivery.digest(raw) for name, raw in data.items()},
                  notices=sorted(delivery.LICENSES), human_qa='NOT_RUN', desktop='private')
    try:
        copy = out / '原生 试玩'
        (copy / 'licenses').mkdir(parents=True)
        for name in data:
            shutil.copyfile(game / name, copy / name)
        check(copy, data)
        folders = dict(APPDATA='Roaming', LOCALAPPDATA='Local', TEMP='Temp', TMP='Temp')
        old = {key: os.environ.get(key) for key in folders}
        flags = ['--verbose', '--audio-driver', 'Dummy', '--windowed', '--resolution',
                 '1280x720', '--quit-after', '150']
        result['flags'] = flags
        try:
            for key, folder in folders.items():
                path = out / folder
                path.mkdir(exist_ok=True)
                os.environ[key] = str(path)
            start = time.monotonic()
            result['exit_code'] = isolated([str(copy / 'Mutsumi.exe'), *flags], copy, 90)
            result['elapsed_seconds'] = round(time.monotonic() - start, 3)
        finally:
            for key, value in old.items():
                if value is None:
                    os.environ.pop(key, None)
                else:
                    os.environ[key] = value
        log = Path('Roaming') / ('MV31Trial_' + source[:12]) / 'logs/godot.log'
        result['log'] = log.as_posix()
        result.update(inspect_log(delivery.plain(out / log).read_text(encoding='utf8', errors='replace')))
        check(copy, data)
        check(game, data)
        delivery.require(result['exit_code'] == 0 and result['graphics'] and result['shell_loaded']
                         and not result['blocking'], 'Native smoke failed; inspect result.json')
        result['status'] = 'PASS'
    finally:
        (out / 'result.json').write_text(json.dumps(result, indent=2), encoding='utf8')
    print('PASS', source, 'PCK', result['files']['Mutsumi.pck'])


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    for key in ('root', 'extracted', 'evidence'):
        parser.add_argument('--' + key, type=Path, required=True)
    parser.add_argument('--source-sha', required=True)
    parser.add_argument('--zipdir', type=Path, help='Also verify ZIP and sidecar in this directory')
    args = parser.parse_args()
    accept(args.root, args.source_sha, args.extracted, args.evidence, args.zipdir)
