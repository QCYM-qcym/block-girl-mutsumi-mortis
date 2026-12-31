"""Report observed draw intervals, excluding leading partial frames."""
import json
from math import ceil
from pathlib import Path
from statistics import median
import sys


def review(path):
    data = json.loads((path / "gl/report.json").read_text("utf8"))
    print(data["gpu"], data["checks"], data["failures"])
    for tag, info in data["rows"]:
        print(tag, info)
    groups = {"L": [], "S": []}
    for shift in data["timing"]:
        frames = [t / 1000 for t in shift["intervals"][1:]]
        if not frames:
            raise ValueError(shift)
        groups[shift["id"][0]].extend(frames)
        print(shift["id"], shift["to"], "ms", round(shift["elapsed"]/1000, 2),
              "first draw", shift["intervals"][0]/1000, "last", frames[-1],
              "frames", len(frames), "max", max(frames))
    for chapter, values in groups.items():
        values.sort()
        print(chapter, len(values), "median/p95/max ms", median(values),
              values[ceil(len(values)*.95)-1], max(values), "over 33.33", sum(x>33.33 for x in values))


if __name__ == "__main__":
    review(Path(sys.argv[1]))
