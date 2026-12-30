"""Report real single-line label deficits and nearby background contrast. No image writes."""
import json
from pathlib import Path
from statistics import median
import sys

from PIL import Image


def luminance(rgb):
    def linear(byte):
        c = byte / 255
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return sum(linear(x) * k for x, k in zip(rgb, (0.2126, 0.7152, 0.0722)))


def review(folder):
    data = json.loads((folder / "report.json").read_text("utf8"))
    print(folder.name, data["checks"], len(data["frames"]), len(data["goals"]), data["failures"])
    for r in data["rows"]:
        for text, size, spare, lines, visible, rect in r["rows"]:
            if spare < 0 or visible < lines:
                print("FIT", r["tag"], text, size, spare, rect)
        if r["screen"] != "main" or not r["caption"]:
            continue
        with Image.open(folder / (r["tag"]+".png")) as source:
            im = source.convert("RGB")
        # Fixed 16 px caption at x=276. Sample either side of the text, outside its outline.
        end = 276 + 16 * len(r["caption"])
        y = im.height - 48
        ink = luminance(bytes.fromhex(r["color"][:6]))
        background = [luminance(im.getpixel((i, y + offset))) for i in range(276, end) for offset in (-14, 14)]
        ratios = [(ink + 0.05) / (b + 0.05) for b in background]
        print(r["tag"], r["caption"], "adjacent min/median", round(min(ratios), 2), round(median(ratios), 2))


if __name__ == "__main__":
    for stage in ("earn", "cold"):
        review(Path(sys.argv[1]) / stage)
