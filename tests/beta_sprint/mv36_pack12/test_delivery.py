import importlib.util
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import zipfile

spec = importlib.util.spec_from_file_location(
    'delivery', Path(__file__).resolve().parents[3] / 'tools/mv36_delivery12/delivery.py')
d = importlib.util.module_from_spec(spec)
spec.loader.exec_module(d)


class Delivery(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.base = Path(temp.name)
        self.root = self.base / 'verified'
        self.out = self.base / 'out'
        self.trial = self.root / 'trial'
        (self.trial / 'licenses').mkdir(parents=True)
        self.sha = '1' * 40
        engine = {}
        for name in d.ALLOW:
            (self.trial / name).write_bytes(b'fixture')
        for name in ['LICENSE.txt', 'COPYRIGHT.txt']:
            engine[name] = d.digest(b'fixture')
        (self.trial / 'Mutsumi.pck').write_bytes(b'GDPC MV31Trial_111111111111')
        self.write('origin', dict(commit=self.sha, tpz=d.TPZ, template_sha256=d.digest(b'fixture'), engine=engine))
        self.write('entries', ['project.binary'])
        scenes = [f'l{i}' for i in range(10)]
        (self.root / 'probe.stdout').write_text(
            ''.join(f'SCENE {n}\n' for n in scenes) + 'RESULT scenes=10 baked=5 missing=0\nMV31_PASS')
        for name in ['cold', 'probe', 'export', 'import', *['scene-' + s for s in scenes]]:
            self.write(name, {'exit': 0, 'errors': []})
        self.manifest()
        guard = patch.object(d, 'EXE', d.digest(b'fixture'))
        guard.start()
        self.addCleanup(guard.stop)

    def manifest(self):
        self.write('files', {name: d.file_hash(self.trial / name) for name in d.ALLOW})

    def write(self, name, value):
        (self.root / (name + '.json')).write_text(json.dumps(value))

    def test_roundtrip(self):
        (self.root / 'history.log').write_bytes(b'private')
        data = d.payload(self.root, self.sha)
        d.build(self.root, self.out, data)
        dest = self.base / '试玩 包'
        d.verify(self.out, data, self.root, dest)
        files = {p.relative_to(dest / d.TOP).as_posix(): p.read_bytes()
                 for p in dest.rglob('*') if p.is_file()}
        self.assertEqual(files, data)
        self.assertEqual(set(files), d.ALLOW | {'双击试玩说明.txt', 'SOURCE.json', 'SHA256SUMS.txt'})
        with self.assertRaises(ValueError):
            d.verify(self.out, data, self.root, dest)

    def test_reject_extra_save(self):
        (self.trial / 'save.json').write_text('{}')
        with self.assertRaises(ValueError):
            d.payload(self.root, self.sha)

    def test_sha_and_receipts(self):
        with self.assertRaises(ValueError):
            d.payload(self.root, '2' * 40)
        self.write('scene-l4', {'exit': 0, 'errors': ['SCRIPT ERROR']})
        with self.assertRaises(ValueError):
            d.payload(self.root, self.sha)

    def test_changed_file_and_private_path(self):
        (self.trial / 'licenses/LICENSE.txt').write_text(r'C:\Users\Private\work')
        with self.assertRaisesRegex(ValueError, 'Changed'):
            d.payload(self.root, self.sha)
        self.manifest()
        with self.assertRaisesRegex(ValueError, 'Local path'):
            d.payload(self.root, self.sha)

    def test_unsafe_destinations(self):
        repo = self.base / 'repo'
        repo.mkdir()
        (repo / '.git').touch()
        for dest in [repo / 'out', self.root / 'out', self.base]:
            with self.assertRaises(ValueError):
                d.fresh(dest, self.root)

    def test_tampered_zip_with_updated_sidecar(self):
        data = d.payload(self.root, self.sha)
        d.build(self.root, self.out, data)
        archive = self.out / d.ZIP
        with zipfile.ZipFile(archive, 'a') as z:
            z.writestr('../outside.txt', b'unexpected')
        with self.assertRaisesRegex(ValueError, 'hash'):
            d.verify(self.out, data, self.root)
        (self.out / (d.ZIP + '.sha256')).write_bytes(d.sidecar(archive))
        dest = self.base / 'extract'
        with self.assertRaisesRegex(ValueError, 'inventory'):
            d.verify(self.out, data, self.root, dest)
        self.assertFalse(dest.exists())
