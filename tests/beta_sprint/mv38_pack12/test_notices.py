import hashlib
import importlib.util
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import json


def module(name, path):
    spec = importlib.util.spec_from_file_location(name, Path(__file__).resolve().parents[3] / path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


export = module('native', 'tools/mv31_export12/export.py')
delivery = module('delivery', 'tools/mv36_delivery12/delivery.py')


class NoticeTests(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.project = self.root / 'project'
        self.dest = self.root / 'licenses'
        self.expected = {}
        policy = {}
        for group, paths in export.POLICY.items():
            policy[group] = {}
            for rel in paths:
                path = self.project / rel
                path.parent.mkdir(exist_ok=True, parents=True)
                path.write_bytes(rel.encode())
                policy[group][rel] = export.sha(path)
                if group == 'notices':
                    self.expected[path.name] = path.read_bytes()
        engine = {}
        for name in ('LICENSE.txt', 'COPYRIGHT.txt'):
            (self.root / name).write_bytes(name.encode())
            engine[name] = hashlib.sha256(name.encode()).hexdigest()
            self.expected['Godot-' + name] = name.encode()
        self.enterContext(patch.object(export, 'POLICY', policy))
        self.enterContext(patch.object(export, 'HASHES', engine))

    def collect(self):
        export.collect_notices(self.project, self.root, self.dest)

    def test_seven_distinct_notices(self):
        self.collect()
        self.assertEqual({f.name: f.read_bytes() for f in self.dest.iterdir()}, self.expected)
        self.assertEqual(set(self.expected), delivery.LICENSES)
        self.assertEqual(len(self.expected), 7)

    def test_windows_collisions_and_unknown_notices(self):
        for name in ('LICENSE.txt', 'License.TXT', 'Godot-license.txt', 'new-OFL.txt', 'NOTICE'):
            with self.subTest(name=name):
                extra = self.project / name
                extra.write_bytes(b'unrelated')
                with self.assertRaises(ValueError):
                    self.collect()
                self.assertFalse(self.dest.exists())
                extra.unlink()

    def test_wrong_ofl(self):
        next(self.project.rglob('NotoSerifSC-OFL.txt')).write_bytes(b'wrong version')
        with self.assertRaisesRegex(ValueError, 'Changed notice'):
            self.collect()
        self.assertFalse(self.dest.exists())

    def test_missing_credits(self):
        next(self.project.rglob('FONT-CREDITS.txt')).unlink()
        with self.assertRaisesRegex(ValueError, 'notice inventory'):
            self.collect()

    def test_unbound_font(self):
        (self.project / 'extra.TTF').write_bytes(b'new font')
        with self.assertRaisesRegex(ValueError, 'asset inventory'):
            self.collect()

    def test_changed_registered_asset(self):
        next(self.project.rglob('*.wav')).write_bytes(b'new audio')
        with self.assertRaisesRegex(ValueError, 'Changed asset'):
            self.collect()

    def test_archive_gate_independent_of_receipts(self):
        with patch.object(delivery, 'payload', return_value={
                'licenses/' + n: b'wrong' for n in delivery.LICENSES}):
            with self.assertRaisesRegex(ValueError, 'Unexpected notice digest'):
                delivery.checked_payload(self.root, 'a' * 40)

    def test_delivery_rejects_extra_font(self):
        (self.root / 'entries.json').write_text(json.dumps(['unexpected.ttf.import']))
        with patch.object(delivery, 'payload', return_value={'licenses/x': b'x'}), \
                patch.object(delivery, 'PINS', {'x': delivery.digest(b'x')}):
            with self.assertRaisesRegex(ValueError, 'licensed assets'):
                delivery.checked_payload(self.root, 'a' * 40)
