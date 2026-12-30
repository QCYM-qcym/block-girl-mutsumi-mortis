"""Explain MV38 candidates without printing pack names, strings or matched bytes."""
import argparse
from hashlib import sha256
import json
from pathlib import Path
import struct
import sys

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tests/beta_sprint/mv38_author02"))
import privacy


def original(data, position):
    """Index of a retained byte after removing all zero bytes."""
    lo, hi = position, len(data)
    while lo < hi:
        mid = (lo + hi) // 2
        if mid - data.count(b"\0", 0, mid + 1) < position:
            lo = mid + 1
        else:
            hi = mid
    if lo >= len(data):
        raise ValueError()
    return lo


def mesh(data, start, end):
    """Recognize only the explicit 16-bit ArrayMesh layout used by this build."""
    def u(pos):
        return struct.unpack_from("<I", data, pos)[0]

    def key(label):
        return struct.pack("<II", 5, len(label)+1) + label + b"\0"

    def indices(pos):
        size = u(pos+4)
        left, right = pos+8, pos+8+size
        if u(pos) != 31 or not size or size % 6 or right > len(data):
            raise ValueError()
        maximum = max(i for i, in struct.iter_unpack("<H", data[left:right]))
        if maximum >= vertices:
            raise ValueError()
        return left, right, maximum

    try:
        root = data.rfind(b"ArrayMesh\0", 0, start)
        vc = data.rfind(key(b"vertex_count"), 0, start)
        idx = data.rfind(key(b"index_data"), 0, start)
        if not 0 <= root < vc < idx:
            return None
        pos = vc + len(key(b"vertex_count"))
        vertices = u(pos+4)
        if u(pos) != 3 or not 0 < vertices <= 65535:
            return None
        main = indices(idx + len(key(b"index_data")))
        pos = main[1] + (main[0]-main[1]) % 4
        if not data.startswith(key(b"index_count"), pos):
            return None
        pos += len(key(b"index_count"))
        if u(pos) != 3 or u(pos+4)*2 != main[1]-main[0]:
            return None
        buffers = [main]
        pos += 8
        if start >= main[1] and data.startswith(key(b"lods"), pos):
            pos += len(key(b"lods"))
            if u(pos) != 30 or u(pos+4) % 2 or u(pos+4) > 128:
                return None
            pairs = u(pos+4)//2
            pos += 8
            for _ in range(pairs):
                if u(pos) != 4:
                    return None
                left, right, maximum = indices(pos+8)
                buffers.append((left, right, maximum))
                pos = right + (left-right) % 4
        for level, (left, right, maximum) in enumerate(buffers):
            if left <= start < end <= right:
                return dict(kind="mesh_u16", lod=level, vertices=vertices,
                            max_index=maximum, buffer=[left, right])
    except (ValueError, struct.error):
        pass
    return None


def font_tables(data):
    folder = ROOT / "production/ui/beta_shell_01/fonts"
    manifest = json.loads((folder / "font_manifest.json").read_bytes())
    for row in manifest["fonts"]:
        source = (folder / Path(row["destination"]).name).read_bytes()
        if sha256(source).hexdigest() != row["sha256"]:
            raise ValueError()
        base = data.find(source)
        if base < 0:
            continue
        for i in range(struct.unpack_from(">H", source, 4)[0]):
            tag, _, pos, size = struct.unpack_from(">4sIII", source, 12+16*i)
            if pos + size > len(source):
                raise ValueError()
            yield dict(kind="font_table", table=tag.decode("ascii"), font_sha256=row["sha256"],
                       buffer=[base+pos, base+pos+size])


def locations(data, kind):
    tables = list(font_tables(data)) if kind == "font" else []
    spans = {}
    for mode, view in (("decoded", data), ("compact", data.replace(b"\0", b""))):
        for rule, pattern in privacy.RULES.items():
            for match in pattern.finditer(view):
                start, end = match.span()
                if mode == "compact":
                    start, end = original(data, start), original(data, end-1)+1
                spans.setdefault((start, end, rule), []).append(mode)
    for (start, end, rule), views in sorted(spans.items()):
        evidence = next((t for t in tables if t["buffer"][0] <= start < end <= t["buffer"][1]), None)
        if kind == "scene":
            evidence = mesh(data, start, end)
        yield dict(span=[start, end], views=views, rule=rule,
                   zero_bytes=data.count(b"\0", start, end), evidence=evidence)


def explain(raw, expected):
    report = privacy.scan(raw, expected)
    hits = {f["index"]: f for f in report["findings"]}
    for index, name, packed in privacy.entries(raw):
        if index not in hits:
            continue
        row = hits[index]
        data = privacy.unpack(packed, {"GDSC": 0, "RSCC": 0})
        kind = {".scn": "scene", ".fontdata": "font"}.get(Path(name).suffix, "other")
        row.update(resource=kind, decoded_sha256=sha256(data).hexdigest(),
                   locations=list(locations(data, kind)))
    return report


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("pack", type=Path)
    parser.add_argument("--sha256", required=True)
    args = parser.parse_args()
    try:
        privacy.require(args.pack.is_file() and args.pack.stat().st_size <= 2*privacy.LIMIT)
        result = explain(args.pack.read_bytes(), args.sha256)
    except (OSError, ValueError, struct.error, privacy.zstd.ZstdError, MemoryError):
        result = {"status": "INCOMPLETE"}
    print(json.dumps(result, indent=2))
    sys.exit({"CLEAN": 0, "FLAGGED": 1, "INCOMPLETE": 2, "REVIEW": 3}[result["status"]])
