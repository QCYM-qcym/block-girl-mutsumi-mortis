"""Compare native-size and resized settlement PNGs. Run after run.py."""
import json
import sys
from pathlib import Path
from PIL import Image


def flat_columns(image):
    # Count only columns constant from top to bottom, starting at the right.
    for offset in range(image.width):
        right = image.width - offset
        column = image.crop((right - 1, 0, right, image.height))
        if any(lo != hi for lo, hi in column.getextrema()):
            return offset
    return image.width


def main(out):
    review = []
    for chapter in ("L", "S"):
        for index in range(1, 6):
            for width in ("900", "960", "1280", "1920"):
                name = f"{chapter}{index:02}_{width}.png"
                spans = []
                for stage in (width, "results"):
                    with Image.open(out / stage / name) as image:
                        if image.width != int(width):
                            raise ValueError(name)
                        spans.append(flat_columns(image.convert("RGB")))
                review.append(dict(image=name, native=spans[0], resized=spans[1]))
    print(json.dumps(review, indent=2))
    return int(any(row["resized"] > row["native"] + 16 for row in review))


if __name__ == "__main__":
    sys.exit(main(Path(sys.argv[1])))
