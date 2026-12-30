"""Verify unchanged interaction and UI boundaries, including reduced-motion presses."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess

from PIL import Image, ImageChops

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
UI = "game/feel/ui/game_feel_ui.gd"
BASE = "c4c987a187aa824f3184b7b7bcb4b195d192a503"


def read(path):
    return json.loads(path.read_text(encoding="utf-8"))


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def rect(value):
    x, y, w, h = (round(float(i)) for i in re.findall(r"-?[0-9.]+", value))
    return x, y, x+w, y+h


def check_stage(before, after, stage):
    a, b = before / stage, after / stage
    old, new = read(a / "report.json"), read(b / "report.json")
    for folder in (a, b):
        assert read(folder / "process.json")["status"] == "PASS", folder
    for field in ("positions", "progress", "apply", "cancel", "boot_sha", "end_sha"):
        assert old[field] == new[field], field
    result = {}
    fields = {}
    for i, state in enumerate(new["positions"]):
        name = state["name"]
        fields[name] = state["fields"]
        for record, folder in ((old, a), (new, b)):
            shot = record["shots"][i]
            assert shot["name"] == name + ".png"
            assert digest(folder / shot["name"]) == shot["sha256"]
        with Image.open(a / (name + ".png")) as x, Image.open(b / (name + ".png")) as y:
            assert x.size == y.size, name
            bounds = ImageChops.difference(x.convert("RGB"), y.convert("RGB")).getbbox()
        if fields[name]:
            left, top, right, bottom = rect(state["panel"])
            assert bounds and left <= bounds[0] and top <= bounds[1] and bounds[2] <= right and bounds[3] <= bottom, (name, bounds)
        else:
            assert not bounds, (name, bounds)
        result[name] = bounds

    # Examine only the target control. The backdrop is animated.
    pairs = [("cold_cancel_hover", "cold_cancel_down", "cancel")] if stage == "restart" else [
        ("900_"+world+"_"+x, "900_"+world+"_"+y, key)
        for world in ("surface", "inner")
        for x, y, key in (("off", "hover", "muted"), ("hover", "pressed", "muted"), ("on", "on_held", "muted"),
                          ("footer", "apply_hover", "apply"), ("apply_hover", "apply_down", "apply"))]
    feedback = {}
    for first, last, field in pairs:
        assert fields[first] == fields[last], last
        box = rect(fields[first][field])
        counts = []
        for folder in (a, b):
            with Image.open(folder / (first + ".png")) as x, Image.open(folder / (last + ".png")) as y:
                delta = ImageChops.difference(x.crop(box).convert("RGB"), y.crop(box).convert("RGB"))
                peak = ImageChops.lighter(ImageChops.lighter(delta.getchannel("R"), delta.getchannel("G")), delta.getchannel("B"))
                counts.append(sum(peak.histogram()[5:]))
        feedback[last] = counts
        assert counts[1] > box[2]-box[0], (last, counts)
    return {"image_diff_bounds": result, "feedback_pixels_before_after": feedback}


def compare(before, after):
    if not __debug__:
        raise RuntimeError('Assertions are required for this test')
    assert before != after and all(p.parent == Path("E:/godot/qa") and p.name.startswith("mv74-ui07-") for p in (before, after))
    assert read(before / "preview/process.json")["baseline"] == BASE
    assert (before / "project" / UI).read_bytes() == subprocess.check_output(["git", "show", BASE+":"+UI], cwd=ROOT)
    assert digest(after / "project" / UI) == digest(ROOT / UI)
    assert read(before / "cache.json") == read(after / "cache.json")
    old, new = (read(folder / "sources.json") for folder in (before, after))
    assert old.keys() == new.keys() and [p for p in old if old[p] != new[p]] == [UI]
    report = {stage: check_stage(before, after, stage) for stage in ("preview", "restart")}
    report.update(baseline=before.as_posix(), result=after.as_posix(), status="PASS")
    with (after / "comparison.json").open("x", encoding="utf-8") as output:
        json.dump(report, output, ensure_ascii=False, indent=2)
    print("Matched preview, pause and cold settings against", before.name)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("before", type=Path)
    parser.add_argument("after", type=Path)
    args = parser.parse_args()
    compare(args.before.resolve(), args.after.resolve())
