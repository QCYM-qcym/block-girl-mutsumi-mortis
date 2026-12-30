"""Compare the two captured UI runs without modifying either."""
import hashlib
import json
from pathlib import Path
import re
import sys

from PIL import Image


def inspect(folder):
    data = json.loads((folder / "report.json").read_text(encoding="utf8"))
    assert not data["failures"]
    earned = data["metrics"]["earned"]
    assert earned["visible"] and earned["headers"][0]["text"] == "1 / 5 已完成"
    bar = int(float(re.search(r"P: \(([\d.]+)", earned["bar"])[1]))
    path = folder / "earned.png"
    assert hashlib.sha256(path.read_bytes()).hexdigest() == data["frames"]["earned"]
    with Image.open(path) as image:
        right = max(x for x in range(bar-32, bar) for y in range(231, 248)
                    if min(image.getpixel((x, y))[:3]) >= 128)
    return data, bar - right - 1


for width in ("960", "1280"):
    before, old = inspect(Path(sys.argv[1]) / width)
    after, new = inspect(Path(sys.argv[2]) / width)
    for page in ("select", "earned", "complete"):
        a, b = [run["metrics"][page] for run in (before, after)]
        assert a["buttons"] == b["buttons"] and a["bar"] == b["bar"]
        assert [h["rect"] for h in a["headers"]] == [h["rect"] for h in b["headers"]]
    assert len(after["metrics"]["earned"]["headers"]) == 2
    assert old == 1 and new >= 7
    print(width, old, new, after["checks"], "checks, same button bounds and focus")
