"""Read-only comparison of two delivery ZIPs built from the same MV31 export."""
import argparse
import codecs
import hashlib
import json
from pathlib import Path
import re
import zipfile

PREFIX = 'Mutsumi-Win64/'
GUIDE = PREFIX + '双击试玩说明.txt'
SUMS = PREFIX + 'SHA256SUMS.txt'


def check(before, after):
    with zipfile.ZipFile(before) as old, zipfile.ZipFile(after) as new:
        names = new.namelist()
        if names != old.namelist() or len(set(names)) != len(names):
            raise ValueError('ZIP inventory changed')
        changed = {name for name in names if old.read(name) != new.read(name)}
        if changed != {GUIDE, SUMS}:
            raise ValueError('Unexpected changes: ' + repr(changed))
        raw = new.read(GUIDE)
        if not raw.startswith(codecs.BOM_UTF8) or re.search(rb'(?<!\r)\n|\r(?!\n)', raw):
            raise ValueError('Expected UTF-8 BOM and Windows line endings')
        text = raw.decode('utf-8-sig')
        if re.search(r'[\x00-\x09\x0b\x0c\x0e-\x1f\ufffd]', text):
            raise ValueError('Control character or damaged text')
        source = json.loads(new.read(PREFIX + 'SOURCE.json'))['source_sha']
        save = r'%APPDATA%\MV31Trial_<前12位>\mutsumi_veilshift'
        if save not in text or ('MV31Trial_' + source[:12]).encode() not in new.read(PREFIX + 'Mutsumi.pck'):
            raise ValueError('Guide or actual pack lacks the trial profile')
        if source[:12] in text:
            raise ValueError('Guide hard-codes the rehearsal revision')
        digest = hashlib.sha256(raw).hexdigest()
        if digest + '  双击试玩说明.txt' not in new.read(SUMS).decode().splitlines():
            raise ValueError('Missing guide checksum')
        print('PASS', source, 'guide SHA256', digest, 'unchanged', len(names) - len(changed))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('before', type=Path)
    parser.add_argument('after', type=Path)
    args = parser.parse_args()
    check(args.before, args.after)
