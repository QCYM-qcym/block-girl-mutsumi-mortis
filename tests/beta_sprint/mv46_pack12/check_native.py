"""Check the extracted MV46 archive, then cold-start its native menu on a private desktop."""
import argparse
import json
import os
from pathlib import Path
import re
import sys
import time

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / 'mv38_space009'))
sys.path.insert(0, str(HERE.parents[2] / 'tools/mv36_delivery12'))
from run_isolated import isolated
import delivery

SOURCE = '15a18bdcc8ca3ba7db33b95ef08b1f10dccb38e1'
PCK = 'b3d023d77ef14641b1358cd7b2f6de0d0809aac612654e0459905b5692e05ee6'


def check(folder, data):
    delivery.plain(folder, True)
    delivery.plain(folder / 'licenses', True)
    expected = set(data) | {'licenses'}
    actual = {p.relative_to(folder).as_posix() for p in folder.rglob('*')}
    delivery.require(actual == expected, 'Unexpected extraction contents')
    for name, raw in data.items():
        path = delivery.plain(folder / name)
        delivery.require(delivery.file_hash(path) == delivery.digest(raw), 'Changed file ' + name)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for key in ('root', 'zipdir', 'extracted', 'evidence'):
        parser.add_argument('--' + key, type=Path, required=True)
    args = parser.parse_args()
    game = args.extracted.resolve() / delivery.TOP
    data = delivery.checked_payload(args.root, SOURCE)
    delivery.require(delivery.digest(data['Mutsumi.pck']) == PCK, 'Different MV46 build')
    delivery.verify(args.zipdir, data, args.root)
    check(game, data)
    evidence = delivery.fresh(args.evidence, args.root, args.zipdir, args.extracted)
    for key, name in [('APPDATA', 'Roaming'), ('LOCALAPPDATA', 'Local'), ('TEMP', 'Temp'), ('TMP', 'Temp')]:
        path = evidence / name
        path.mkdir(exist_ok=True)
        os.environ[key] = str(path)
    profile = evidence / 'Roaming' / ('MV31Trial_' + SOURCE[:12])
    start = time.monotonic()
    # Default renderer and adjacent PCK. No external input, script, scene or project override.
    flags = ['--verbose', '--audio-driver', 'Dummy', '--quit-after', '120']
    code = isolated([str(game / 'Mutsumi.exe'), *flags], game, 120)
    elapsed = round(time.monotonic() - start, 3)
    log = (profile / 'logs/godot.log').read_text(encoding='utf8', errors='replace')
    check(game, data)
    summary = dict(source=SOURCE, pck_sha256=PCK, flags=flags, exit_code=code,
                   elapsed_seconds=elapsed, files=len(data), notices=len(delivery.LICENSES),
                   profile=profile.relative_to(evidence).as_posix(), human_double_click='NOT_RUN',
                   menu='game/shell/game_feel_shell.tscn' in log,
                   errors=re.findall(r'(?m)^(?:SCRIPT ERROR|ERROR|FAIL):.*', log),
                   warnings=re.findall(r'(?m)^WARNING:.*', log))
    (evidence / 'result.json').write_text(json.dumps(summary, indent=2), encoding='utf8')
    print(json.dumps(summary))
    delivery.require(code == 0 and summary['menu'] and not summary['errors'], 'Native startup failed')


if __name__ == '__main__':
    main()
