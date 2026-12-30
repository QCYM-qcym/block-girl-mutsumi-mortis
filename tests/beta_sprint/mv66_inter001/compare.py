"""Read-only comparison of fixed-frame menu captures. Python, Pillow, NumPy."""
import hashlib
import json
from pathlib import Path
import sys

import numpy as np
from PIL import Image


def frames(folder):
    data = json.loads((folder / "report.json").read_text(encoding="utf8"))
    assert not data["failures"] and len(data["frames"]) == 36
    for case in data["cases"]:
        if case["tag"].endswith("_0"):
            assert not case["costumes"]
    result = {}
    for item in data["frames"]:
        path = folder / item["file"]
        assert hashlib.sha256(path.read_bytes()).hexdigest() == item["sha256"]
        result[path.name] = path
    return result


def rgb(path):
    with Image.open(path) as image:
        return np.asarray(image.convert("RGB"), dtype=np.int16)


before, after = [frames(Path(path)) for path in sys.argv[1:]]
assert before.keys() == after.keys()
for width in (960, 1280, 1920):
    changes = []
    for file in before:
        a = before[file]
        b = after[file]
        if file.startswith(f"{width}_0_"):
            delta = np.abs(rgb(a) - rgb(b)).max(axis=2)
            changes.append(int(np.count_nonzero(delta)))
            assert np.count_nonzero(delta) / delta.size < 0.0005
        if file.startswith(f"{width}_1_"):
            assert np.any(rgb(a) != rgb(b))
    print(width, "surface changed pixels per shot", changes)

regions = dict(crown=(510,112,300,41), band=(510,178,300,16), bow=(367,172,116,18),
               collar=(642,560,62,16), ribbon=(562,613,10,17), pleat=(461,607,55,53))
original, final = [rgb(files["960_1_idle.png"]) for files in (before, after)]
assert np.array_equal(original[417:493,421:752], final[417:493,421:752])
for capture in (original, final):
    luma = capture @ [0.2126, 0.7152, 0.0722]
    for key, (x,y,w,h) in regions.items():
        sample = luma[y:y+h,x:x+w]
        print(key, round(sample.mean(),1), round(sample.std(),1))
