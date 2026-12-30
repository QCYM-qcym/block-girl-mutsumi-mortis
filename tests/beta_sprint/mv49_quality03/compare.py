"""Offline RGB comparison for the ten sampled frames. No gameplay assertions."""
import hashlib
import json
import sys
from pathlib import Path

from PIL import Image, ImageChops


def compare(root):
    frames = {}
    for mode in ("pack", "source"):
        folder = root / mode
        meta = json.loads((folder / "process.json").read_bytes())
        if not meta["passed"]:
            raise ValueError(mode + " run failed")
        frames[mode] = json.loads((folder / "report.json").read_bytes())["frames"]
    if len(frames["pack"]) != 10 or frames["pack"].keys() != frames["source"].keys():
        raise ValueError("frame inventory mismatch")
    errors = []
    for key in sorted(frames["pack"]):
        images = []
        for mode, files in frames.items():
            path = root / mode / (key + ".png")
            if hashlib.sha256(path.read_bytes()).hexdigest() != files[key]:
                raise ValueError("digest mismatch " + key)
            with Image.open(path) as image:
                images.append(image.convert("RGB"))
        a, b = images
        expected = (960, 720) if key.startswith("960_") else (900, 700)
        if a.size != expected or b.size != expected or ImageChops.difference(a, b).getbbox():
            errors.append(key)
    print("10 pairs, RGB or size differences", errors)
    return int(bool(errors))


if __name__ == "__main__":
    raise SystemExit(compare(Path(sys.argv[1])))
