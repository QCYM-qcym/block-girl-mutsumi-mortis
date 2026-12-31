"""Compare native and wired reports produced by run.py. No image manipulation."""
import json
from pathlib import Path
import sys


def load(root, name):
    return json.loads((root / name).read_text("utf-8"))


def compare(before, after):
    original, wired = (load(path, "process.json") for path in (before, after))
    assert original["baseline"] and not wired["baseline"]
    assert original["status"] == wired["status"] == "PASS"
    assert original["engine_sha256"] == wired["engine_sha256"]
    a, b = (load(path, "report.json") for path in (before, after))
    for key in ("save_sha256", "goals", "cases", "gpu"):
        assert a[key] == b[key], key
    assert len(a["rows"]) == len(b["rows"]) == len(a["frames"]) == len(b["frames"]) == 127
    adjusted = []
    clear = []
    other_diffs = []
    for left, right, frame, current in zip(a["rows"], b["rows"], a["frames"], b["frames"]):
        name = frame["file"]
        for key in ("file", "state", "hud", "row", "draw"):
            assert frame[key] == current[key], (name, key)
        for key in ("tag", "sample", "subtitle", "controls", "world", "labels", "immediate_resume"):
            assert left.get(key) == right.get(key), (name, key)
        assert left["pose"]["basis"] == right["pose"]["basis"], name
        assert left["pose"]["phase"] == right["pose"]["phase"], name
        covered = left.get("metrics", {}).get("overlap", 0) > 0
        assert covered == right.get("active", False), name
        if covered:
            old, new = left["metrics"], right["metrics"]
            assert old["sheet"] == new["sheet"] and new["overlap"] == 0, name
            assert new["gap"] >= 21.9 and new["bounds"][0] >= new["sheet"][2] + 21.9, name
            assert new["zoom"] >= old["zoom"] and frame["sha256"] != current["sha256"], name
            adjusted.append(dict(file=name, overlap=old["overlap"], gap=new["gap"], scale=old["zoom"]/new["zoom"]))
        else:
            # Includes exact camera, labels and backdrop after resize, motion, reset and completion.
            assert left == right, name
            if "metrics" in left:
                clear.append(name)
            # Report separately: GPU output can vary by a few channel values across processes.
            if frame["sha256"] != current["sha256"]:
                other_diffs.append(name)
    assert len(adjusted) + len(clear) == 76
    assert any(r["file"].startswith("L01_") for r in adjusted)
    assert any(r["file"].startswith("S04_") and r["scale"] == 1 for r in adjusted)
    return dict(status="PASS", native=original["head"], wired=wired["head"], pairs=len(a["frames"]),
                affected=len(adjusted), translated=sum(r["scale"] == 1 for r in adjusted),
                clear=len(clear), non_adjusted_png_differences=other_diffs, details=adjusted)


if __name__ == "__main__":
    if not __debug__:
        raise RuntimeError("Run without -O to enable comparison checks")
    print(json.dumps(compare(Path(sys.argv[1]), Path(sys.argv[2])), indent=2))
