"""Check static press feedback against the same row at hover, using native PNGs."""
import json
from pathlib import Path
import re
import sys
from PIL import Image, ImageChops


def rect(text):
    return list(map(float, re.findall(r"-?\d+(?:\.\d+)?", text)))


def review(folder):
    report = json.loads((folder / "report.json").read_text("utf8"))
    if report["failures"] or len(report["frames"]) != 31:
        raise ValueError(folder)
    print(folder.name, report["checks"], "checks")
    margins = {}
    for tag, data in report["observed"].items():
        if "actor" not in data:
            continue
        _, y, _, h = rect(data["actor"])
        for name, pair in data.items():
            if name.startswith("@Button"):
                margins[tag] = rect(pair[0])[1] - y - h
    print("gap", min((v, k) for k, v in margins.items()))
    for theme in ("reduced0", "reduced1"):
        x, y, w, h = map(round, report["observed"][theme+"_target"])
        crops = []
        for action in ("hover", "held"):
            with Image.open(folder / f"{theme}_{action}.png") as image:
                crops.append(image.crop((x, y, x+w, y+h)).convert("RGB"))
        delta = ImageChops.difference(*crops).convert("L")
        count = sum(delta.histogram()[5:])
        print(theme, count, "changed pixels of", w*h)
        if count == 0:
            raise ValueError("No visible feedback")


if __name__ == "__main__":
    for width in ("900", "960"):
        review(Path(sys.argv[1]) / width)
