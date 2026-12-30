"""Read mv68_qa08 report.json without modifying evidence."""
import json
from pathlib import Path
import re
import sys


def rect(value):
    x, y, w, h = map(float, re.findall(r"-?\d+(?:\.\d+)?", value))
    return x, y, x + w, y + h


def distance(a, b):
    return max(a[0]-b[2], b[0]-a[2], a[1]-b[3], b[1]-a[3])


def audit(folder):
    report = json.loads((folder / "report.json").read_text("utf8"))
    errors = list(report["failures"])
    pairs, extra, margins = [], set(), []
    for row in report["rows"]:
        tag, texts = row["tag"], row["texts"]
        actor = rect(row["actor"])
        panels = list(map(rect, row["panels"]))
        for index, panel in enumerate(panels):
            margins.append((distance(actor, panel), tag, index))
        if "\n" in texts.get("cue", ""):
            extra.add(tag[:3])
        if "cue" in texts and "feedback" in texts:
            gap = distance(panels[-1], panels[-2])
            pairs.append((gap, tag))
            if gap < 0 or not row["same"] or "\n" in texts["cue"]:
                errors.append(tag + " collision or stale enhanced text")
    levels = {tag[:3] for _, tag in pairs}
    if len(levels) != 10 or len(report["frames"]) != 100 or len(pairs) != 48:
        errors.append("coverage")
    if len(extra) != (10 if folder.name == "enhanced" else 0):
        errors.append("enhanced coverage")
    if min(margins)[0] < 0:
        errors.extend(str(item) for item in margins if item[0] < 0)
    print(folder.name, "pairs", len(pairs), "same row", sum(r["same"] for r in report["rows"]),
          "min gap", min(pairs, default=None), "min actor", min(margins), "extra", sorted(extra), errors)
    return bool(errors)


if __name__ == "__main__":
    failed = [audit(Path(sys.argv[1]) / stage) for stage in ("standard", "enhanced")]
    sys.exit(int(any(failed)))
