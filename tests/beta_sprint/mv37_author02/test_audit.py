"""Synthetic checks only. No sample files are written."""
from compression import zstd
import struct
import unittest

import audit


class AuditTests(unittest.TestCase):
    def test_compressed_script(self):
        data = b"string literal C:/Users/Example/project"
        packed = b"GDSC" + struct.pack("<II", 101, len(data)) + zstd.compress(data)
        self.assertIn("local", audit.detect(audit.unpack(packed)))

    def test_resource_blocks(self):
        raw = b"." * 4093 + b"/home/example/work"
        blocks = [zstd.compress(raw[:4096]), zstd.compress(raw[4096:])]
        header = struct.pack("<4s5I", b"RSCC", 2, 4096, len(raw), *map(len, blocks))
        self.assertIn("local", audit.detect(audit.unpack(header + b"".join(blocks) + b"RSCC")))

    def test_sensitive_markers(self):
        for value in (r"\\example\share\folder", "file:///tmp/test", "D:/示例/目录"):
            with self.subTest(value=value):
                self.assertIn("local", audit.detect(value.encode("utf-16le")))
        self.assertIn("credential", audit.detect(b'{"api_key": "example_value"}'))
        self.assertIn("email", audit.detect(b"sample@example.invalid"))

    def test_project_uris(self):
        self.assertEqual([], audit.detect(b"res://game/main.tscn user://save.json"))

    def test_wrong_pack_version(self):
        with self.assertRaises(ValueError):
            list(audit.records(bytes(40)))

    def test_wrong_resource_encoding(self):
        with self.assertRaises(ValueError):
            audit.unpack(b"RSCC" + bytes(12))
