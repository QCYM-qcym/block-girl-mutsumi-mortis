"""Offline, read-only privacy checks for trusted standalone Godot 4.7.2 packs."""
import argparse
from hashlib import sha256
import json
from pathlib import Path
import re
import struct
import sys
from compression import zstd

LIMIT = 256 << 20
RULES = {
    "path": re.compile(
        rb"(?i)(?<![a-z])(?:[a-z]:[\\/]+[a-z0-9_. \x80-\xff-]{1,128}[\\/]|"
        rb"\\\\[\w.-]{2,64}\\[\w.-]{2,64}\\|file:///)|/(?:home|users|private|tmp|mnt)/"),
    "credential": re.compile(
        rb"(?i)-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----|"
        rb"""(?:api[_-]?key|password|access_token)["']?\s*[:=]\s*["']?[\w.-]{8,}|gh[pousr]_[A-Za-z0-9]{30,}"""),
    "email": re.compile(rb"[\w.+-]{1,64}@[\w.-]{1,128}\.[A-Za-z]{2,}"),
}
PRIVATE = {".git", "profile", "profiles", "saves", "user_data", "evidence", "editor"}


def require(condition):
    if not condition:
        raise ValueError()


def frame(data, size):
    require(0 <= size <= LIMIT)
    decoder = zstd.ZstdDecompressor()
    result = decoder.decompress(data, size + 1)
    require(len(result) == size and decoder.eof and not decoder.unused_data)
    return result


def unpack(data, counters):
    if data.startswith(b"GDSC"):
        version, size = struct.unpack_from("<II", data, 4)
        require(version == 101 and len(data) > 12)
        counters["GDSC"] += 1
        return frame(data[12:], size) if size else data[12:]
    if data.startswith(b"RSCC"):
        mode, block, size = struct.unpack_from("<III", data, 4)
        require(mode == 2 and block == 4096 and 0 < size <= LIMIT)
        count = size // block + 1
        lengths = struct.unpack_from(f"<{count}I", data, 16)
        pos = 16 + 4 * count
        out = bytearray()
        for length in lengths:
            out.extend(frame(data[pos:pos + length], min(block, size - len(out))))
            pos += length
        require(len(out) == size and data[pos:] == b"RSCC")
        counters["RSCC"] += 1
        return bytes(out)
    return data


def entries(raw):
    magic, fmt, major, minor, patch, flags, base, index = struct.unpack_from("<6I2Q", raw)
    require((magic, fmt, major, minor, patch, flags) == (0x43504447, 4, 4, 7, 2, 2))
    require(112 <= base <= index < len(raw))
    count, = struct.unpack_from("<I", raw, index)
    require(0 < count <= 100000)
    pos = index + 4
    seen = set()
    for i in range(count):
        length, = struct.unpack_from("<I", raw, pos)
        pos += 4
        require(0 < length <= 4096)
        name = raw[pos:pos + length].rstrip(b"\0").decode()
        pos += length
        offset, size, _, flags = struct.unpack_from("<QQ16sI", raw, pos)
        pos += 36
        require(not flags and size <= LIMIT and base + offset + size <= index)
        require(name not in seen and not any(x in ("", ".", "..") for x in name.split("/")))
        require(not any(x in name for x in ("\0", "\\", ":")))
        seen.add(name)
        yield i, name, raw[base + offset:base + offset + size]
    require(pos == len(raw))


def inspect_value(value, rules):
    for key, pattern in RULES.items():
        for match in pattern.finditer(value):
            if key == "path":
                try:
                    match.group().decode("utf-8")
                    if len(match.group()) <= 5:
                        context = value[max(0, match.start()-4):match.start()]
                        context.decode("utf-8")
                except UnicodeDecodeError:
                    rules.add("binary_path_candidate")
                    continue
            rules.add(key)
            break


def scan(raw, expected=None):
    digest = sha256(raw).hexdigest()
    require(expected is None or expected.lower() == digest)
    compression = {"GDSC": 0, "RSCC": 0}
    findings = []
    count = 0
    for index, name, data in entries(raw):
        count += 1
        lower = name.casefold()
        if lower.endswith(".gdc"):
            require(data.startswith(b"GDSC"))
        if lower.endswith((".scn", ".fontdata", ".sample")):
            require(data.startswith((b"RSCC", b"RSRC")))
        decoded = unpack(data, compression)
        rules = set()
        if PRIVATE.intersection(lower.split("/")) or lower.endswith(
                (".env", ".pem", ".pfx", ".key", ".p12", ".log", ".bak", ".gd")):
            rules.add("private_entry")
        for value in (name.encode(), decoded):
            inspect_value(value, rules)
            if b"\0" in value:
                inspect_value(value.replace(b"\0", b""), rules)
                # Wide strings can contain non-ASCII directory components.
                if b":\0" not in value:
                    continue
                for width in (2, 4):
                    sep = bytes(width-1)
                    prefix = b"[A-Za-z]" + sep + b":" + sep + rb"[\\/]" + sep
                    for match in re.finditer(prefix, value):
                        start = match.start()
                        if start >= width and re.fullmatch(b"[A-Za-z]" + sep, value[start-width:start]):
                            continue  # Do not treat the last letter of a URI scheme as a drive.
                        wide = value[start:start+width*256].decode(f"utf-{width*8}le", errors="replace")
                        path = wide.split("\0", 1)[0]
                        if "\ufffd" not in path and path.isprintable():
                            inspect_value(path.encode(), rules)
                        else:
                            rules.add("binary_path_candidate")
        if rules:
            findings.append({"index": index, "rules": sorted(rules)})
    status = "CLEAN"
    if findings:
        status = "FLAGGED" if any(set(f["rules"]) - {"email", "binary_path_candidate"} for f in findings) else "REVIEW"
    return {"status": status, "sha256": digest, "entries": count,
            "compression": compression, "findings": findings}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("pck", type=Path)
    parser.add_argument("--sha256", help="optional expected pack SHA-256")
    args = parser.parse_args()
    try:
        require(args.pck.is_file() and args.pck.stat().st_size <= 2 * LIMIT)
        report = scan(args.pck.read_bytes(), args.sha256)
    except (OSError, ValueError, struct.error, zstd.ZstdError, MemoryError):
        report = {"status": "INCOMPLETE", "reason": "input, digest, format or decoding error"}
    print(json.dumps(report, sort_keys=True))
    return {"CLEAN": 0, "FLAGGED": 1, "INCOMPLETE": 2, "REVIEW": 3}[report["status"]]


if __name__ == "__main__":
    sys.exit(main())
