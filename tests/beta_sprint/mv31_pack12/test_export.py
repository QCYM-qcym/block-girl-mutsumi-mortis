import importlib.util
import json
from pathlib import Path
import struct
import tempfile
import unittest

spec = importlib.util.spec_from_file_location(
    'native', Path(__file__).resolve().parents[3] / 'tools/mv31_export12/export.py')
native = importlib.util.module_from_spec(spec)
spec.loader.exec_module(native)


class NativeAudit(unittest.TestCase):
    def check_entry(self, name, data):
        with tempfile.TemporaryDirectory() as directory:
            project = Path(directory)
            pack = project / 'sample.pck'
            header = struct.pack('<6I2Q', 0x43504447, 4, 4, 7, 2, 2, 112, 112 + len(data))
            index = struct.pack('<II', 1, len(name)) + name.encode()
            index += struct.pack('<QQ16sI', 0, len(data), bytes(16), 0)
            pack.write_bytes(header.ljust(112, b'\0') + data + index)
            return native.audit(pack, project)

    def test_bytecode(self):
        self.assertEqual(self.check_entry('game/example.gdc', b'GDSC'), ['game/example.gdc'])

    def test_rejects_source_profiles_and_local_paths(self):
        for name, data in [('example.gd', b'extends Node'), ('example.gdc', b'extends Node'),
                           ('save.json', b'{}'), ('profile/config.cfg', b''),
                           ('game.tres', b'C:\\Users\\Example\\file')]:
            with self.subTest(name=name), self.assertRaises(ValueError):
                self.check_entry(name, data)

    def test_keeps_mechanism_contract(self):
        original = dict(state_contract={'initial_state': 'closed'}, states=['closed'],
                        provenance={'baseline_file': 'private', 'author': 'artist'})
        sanitized = json.loads(json.dumps(original), object_hook=native.without_baseline)
        self.assertEqual(sanitized['state_contract'], original['state_contract'])
        self.assertEqual(sanitized['states'], original['states'])
        self.assertEqual(sanitized['provenance'], {'author': 'artist'})
