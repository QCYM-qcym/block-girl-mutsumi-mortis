"""Offline run4 audit. Python 3.14+. Read only trusted build inputs, print no hits."""
import argparse
from collections import Counter
from compression import zstd
from hashlib import sha256
import json
from pathlib import Path
import re
import struct
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT))
from tools.mv31_export12 import export
from tools.mv36_delivery12 import delivery

SAMPLE = "31edc69803ef04e0a1e4911eda58b11f94c00466"
PCK = "b49085a8986feb3216c038a1fb3935963b4fcbea3a8cce12b0288aa030df56ac"
FONT = ROOT / "production/ui/beta_shell_01/fonts"
PATTERNS = {
    "local": rb"(?i)(?<![a-z])[a-z]:[\\/]|/(?:home|users|mnt|private|tmp)/|\\\\[\w.-]+\\[\w.-]+|file:///",
    "credential": (rb"(?i)-----BEGIN (?:RSA |EC |OPENSSH )?PRIVATE KEY-----|"
                   rb"""(?:api[_-]?key|password|access_token)["']?\s*[:=]\s*["']?[\w.-]{8,}|gh[pousr]_[A-Za-z0-9]{30,}"""),
    "email": rb"[\w.+-]{1,64}@[\w.-]+\.[A-Za-z]{2,}",
}
SIGNS = {k: re.compile(v) for k, v in PATTERNS.items()}


def require(ok, label):
    if not ok:
        raise ValueError(label)


def detect(data):
    # Collapse common wide-character ASCII representations as an additional pass.
    forms = [data, data.replace(b"\0", b"")] if b"\0" in data else [data]
    return sorted(k for k, pattern in SIGNS.items() if any(pattern.search(d) for d in forms))


def unpack(data):
    if data.startswith(b"GDSC"):
        version, size = struct.unpack_from("<II", data, 4)
        require(version == 101, "Unexpected GDSC version")
        result = zstd.decompress(data[12:]) if size else data[12:]
        require(not size or len(result) == size, "Short GDSC")
        return result
    if data.startswith(b"RSCC"):
        mode, block, size = struct.unpack_from("<III", data, 4)
        require(mode == 2 and block == 4096, "Unexpected RSCC encoding")
        count = size // block + 1
        lengths = struct.unpack_from(f"<{count}I", data, 16)
        pos = 16 + 4 * count
        result = bytearray()
        for length in lengths:
            result.extend(zstd.decompress(data[pos:pos + length]))
            pos += length
        require(len(result) == size and data[pos:] == b"RSCC", "RSCC length/trailer mismatch")
        return bytes(result)
    return data


def records(raw):
    magic, fmt, major, minor, patch, flags, base, pos = struct.unpack_from("<6I2Q", raw)
    require((magic, fmt, major, minor, patch, flags) == (0x43504447, 4, 4, 7, 2, 2), "Unexpected pack")
    index = pos
    count, = struct.unpack_from("<I", raw, pos)
    pos += 4
    for _ in range(count):
        length, = struct.unpack_from("<I", raw, pos)
        pos += 4
        name = raw[pos:pos + length].rstrip(b"\0").decode()
        pos += length
        offset, size, _, flags = struct.unpack_from("<QQ16sI", raw, pos)
        pos += 36
        require(not flags and base + offset + size <= index, "Unexpected entry")
        yield name, raw[base + offset:base + offset + size]


def font_name(data, field):
    # OpenType name table, Windows English (US).
    for i in range(struct.unpack_from(">H", data, 4)[0]):
        tag, _, offset, _ = struct.unpack_from(">4sIII", data, 12 + 16*i)
        if tag != b"name":
            continue
        _, count, start = struct.unpack_from(">HHH", data, offset)
        for j in range(count):
            platform, _, lang, key, length, rel = struct.unpack_from(">6H", data, offset + 6 + 12*j)
            if (platform, lang, key) == (3, 1033, field):
                pos = offset + start + rel
                return data[pos:pos + length].decode("utf-16be")
    raise ValueError("Missing font name record")


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT).decode().splitlines()


def audit(run, directory):
    # Use the real delivery verifier without extraction or build.
    files = delivery.payload(run, SAMPLE)
    delivery.verify(directory, files, run)
    raw = files["Mutsumi.pck"]
    require(sha256(raw).hexdigest() == PCK, "Not original run4")
    require(export.audit(run / "trial/Mutsumi.pck", run / "project") ==
            json.loads((run / "entries.json").read_bytes()), "Inventory differs")
    notices = {"LICENSE.txt": ROOT / "game/shell/visual_02/lucide/LICENSE.txt",
               "LICENSE_PROVENANCE.md": ROOT / "production/experimental/game_feel_01/audio/LICENSE_PROVENANCE.md"}
    notices.update({path.name: path for path in FONT.glob("*OFL.txt")})
    for name, path in notices.items():
        require(files["licenses/" + name] == path.read_bytes(), "Source notice drift")
    for name in ("COPYRIGHT.txt", "LICENSE.txt"):
        require(sha256(files["licenses/Godot-" + name]).hexdigest() == export.HASHES[name], "Godot notice drift")
    require(len(notices) + 2 == len(delivery.LICENSES), "Unmapped license")
    results, entries, counts, font_rows = {}, [], Counter(), []
    for name, data in records(raw):
        entries.append(name)
        decoded = unpack(data)
        counts[Path(name).suffix] += 1
        hits = detect(decoded)
        if hits:
            results[name] = hits
        if name.endswith(".json"):
            require(b'"baseline_file"' not in decoded, "Unsanitized manifest")
        if name.endswith(".fontdata"):
            row, = [f for f in json.loads((FONT / "font_manifest.json").read_bytes())["fonts"]
                    if Path(f["destination"]).name + "-" in name]
            ttf = (FONT / Path(row["destination"]).name).read_bytes()
            require(sha256(ttf).hexdigest() == row["sha256"] and ttf in decoded, "Font payload drift")
            notice = files["licenses/" + row["font_family"] + "-OFL.txt"]
            require(sha256(notice).hexdigest() == row["license_sha256"], "Font notice drift")
            require("SIL Open Font License" in font_name(ttf, 13), "Unexpected font license")
            copyright_line = font_name(ttf, 0)
            dates = re.search(r"\d{4}-\d{4} \w+", copyright_line).group()
            font_rows.append([row["font_family"], copyright_line, dates.encode() in notice])
    require(sorted(entries) == json.loads((run / "entries.json").read_bytes()), "Incomplete inventory")
    require("game/shell/visual_02/lucide/glyphs.gdc" in entries and len(font_rows) == 2, "Missing assets")
    require(not any(n.casefold().endswith((".env", ".key", ".pfx", ".pem", ".p12", ".log", ".bak"))
                    or "profile" in Path(n.casefold()).parts for n in entries), "Sensitive file type")
    require(not any(n.endswith(("font_manifest.json", "ASSET_BINDING_MANIFEST.json"))
                    for n in entries), "Unexpected source metadata")
    changed = git("diff", "--name-only", SAMPLE, "HEAD", "--", *export.INPUTS)
    for path in changed:
        if (ROOT / path).is_file():
            hits = detect((ROOT / path).read_bytes())
            if hits:
                results[path] = hits
    for name, data in files.items():
        if name not in ("Mutsumi.pck", "Mutsumi.exe"):
            hits = detect(data)
            if hits:
                results[name] = hits
    return {"status": "REVIEW" if results or any(not r[2] for r in font_rows) else "OK",
            "sample": SAMPLE, "pck_sha256": PCK, "head": git("rev-parse", "HEAD")[0],
            "changed_inputs": changed, "inventory": counts, "notice_files": len(delivery.LICENSES),
            "fonts_and_notice_match": font_rows, "review_hits": results}


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("run4", type=Path)
    parser.add_argument("zip_directory", type=Path)
    args = parser.parse_args()
    print(json.dumps(audit(args.run4, args.zip_directory), indent=2))
