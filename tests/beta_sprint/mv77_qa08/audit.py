"""Extend mv75_qa08/audit.py to repeat failures. Exit 1 for a likely false-disabled or missing mute cue."""
import json
from pathlib import Path
import sys

from PIL import Image


def review(folder):
    data = json.loads((folder / "report.json").read_text("utf8"))
    if data["failures"] or len(data["frames"]) < 20:
        raise ValueError("Incomplete run")
    obs = data["observed"]
    y = int(folder.name == "960") * 20 + 517
    issues = []
    for x in (97, 247):
        def ink(tag):
            with Image.open(folder / (tag+".png")) as image:
                return image.convert("L").crop((x, y+10, x+36, y+34)).getextrema()[1]
        before = ink("inner_mute")
        after = min(ink(tag) for tag in ("inner_failed", "inner_again", "inner_delayed"))
        print(folder.name, x, "peak luma", before, after)
        if not obs["inner_delayed"]["apply_disabled" if x == 97 else "cancel_disabled"] and after < before*.75:
            issues.append("dim enabled text "+str(x))
    edited = obs["inner_edit"]
    if edited["bus"] and edited["mute"] and edited["slider"] > 0 and not edited["badge"]:
        issues.append("muted preview without badge")
    print(folder.name, issues)
    return issues


if __name__ == "__main__":
    reports = [review(Path(sys.argv[1]) / width) for width in ("900", "960")]
    sys.exit(int(any(reports)))
