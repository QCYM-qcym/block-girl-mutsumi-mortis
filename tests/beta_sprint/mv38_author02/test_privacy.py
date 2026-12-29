import json
from pathlib import Path
import struct
import subprocess
import sys
import tempfile
import unittest
from compression import zstd


def pack(*rows):
    payload = bytearray()
    index = bytearray(struct.pack("<I", len(rows)))
    for name, data in rows:
        name = name.encode()
        name += bytes(-len(name) % 4)
        index.extend(struct.pack("<I", len(name)) + name)
        index.extend(struct.pack("<QQ16sI", len(payload), len(data), bytes(16), 0))
        payload.extend(data)
    return struct.pack("<6I2Q", 0x43504447, 4, 4, 7, 2, 2, 112, 112 + len(payload)).ljust(112, b"\0") + payload + index


def gdsc(data):
    return struct.pack("<4sII", b"GDSC", 101, len(data)) + zstd.compress(data)


def rscc(data):
    chunks = [zstd.compress(data[i:i+4096]) for i in range(0, len(data)+1, 4096)]
    return (struct.pack("<4sIII", b"RSCC", 2, 4096, len(data))
            + b"".join(struct.pack("<I", len(x)) for x in chunks)
            + b"".join(chunks) + b"RSCC")


class Privacy(unittest.TestCase):
    def scan(self, raw, expected, *options):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "NeverEcho.pck"
            path.write_bytes(raw)
            proc = subprocess.run([sys.executable, "-B", str(Path(__file__).with_name("privacy.py")),
                                   str(path), *options], capture_output=True, timeout=15)
            self.assertEqual(proc.stderr, b"")
            self.assertNotIn(b"NeverEcho", proc.stdout)
            self.assertEqual(proc.returncode, expected, proc.stdout)
            self.assertEqual(path.read_bytes(), raw)
            return json.loads(proc.stdout)

    def test_clean(self):
        report = self.scan(pack(("a.gdc", gdsc(b"res://a user://b https://example.org E:/")),
                                ("b.scn", rscc(bytes(4096)))), 0)
        self.assertEqual(report["compression"], {"GDSC": 1, "RSCC": 1})

    def test_script(self):
        self.scan(pack(("NeverEcho.gdc", gdsc(rb"C:\Users\NeverEcho\AppData\file"))), 1)

    def test_resource_cross_block(self):
        self.scan(pack(("a.scn", rscc(bytes(4093) + b"/home/NeverEcho/test"))), 1)

    def test_wide_paths(self):
        for enc in ("utf-16le", "utf-32le"):
            self.scan(pack(("project.binary", "D:/项目/NeverEcho/test".encode(enc))), 1)

    def test_wide_urls(self):
        for enc in ("utf-16le", "utf-32le"):
            self.scan(pack(("font", "http://example.org/site/ https://example.org/site/".encode(enc))), 0)

    def test_credential(self):
        self.scan(pack(("a.json", b'{"api_key":"NeverEcho123"}')), 1)

    def test_network(self):
        self.scan(pack(("a.tres", rb"\\NeverEcho\folder\one")), 1)

    def test_invalid_utf8_path_needs_review(self):
        self.scan(pack(("blob", b"X:/x\xf5/")), 3)

    def test_short_folder(self):
        self.scan(pack(("data", b"E:/x/NeverEcho")), 1)

    def test_corrupt_frame(self):
        self.scan(pack(("data", gdsc(b"abc")[:-1])), 2)

    def test_review(self):
        self.scan(pack(("a.txt", b"NeverEcho@example.invalid")), 3)

    def test_name(self):
        self.scan(pack(("profile/NeverEcho.cfg", b"")), 1)

    def test_incomplete(self):
        for raw in (b"bad", pack(("a", b""))[:-1], pack(("a", b""), ("a", b"")),
                    pack(("../a", b"")), pack(("a.gdc", b"GDSC")),
                    pack(("a.scn", rscc(b"test")[:-2])), pack(("a.gdc", gdsc(b"x") + b"!"))):
            self.scan(raw, 2)

    def test_sha(self):
        self.scan(pack(("a", b"")), 2, "--sha256", "0"*64)


if __name__ == "__main__":
    unittest.main()
