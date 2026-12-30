"""Print width deficits from captured Godot label and mesh geometry. No source or evidence writes."""
import json
from pathlib import Path
import sys


def main(folder):
    report = json.loads((folder / "menu/report.json").read_text(encoding="utf8"))
    samples = report["samples"]
    if report["failures"] or len(samples) != 168:
        raise ValueError("Incomplete")
    print("width,world,continue_margin,clipped_titles,shortest_margin,right_edge,lean_panel_gap")
    for row in samples:
        if not row["name"].endswith("_idle"):
            continue
        width, world, _ = row["name"].split("_")
        group = [s for s in samples if s["name"].startswith(width + "_" + world + "_")]
        if len(group) != 7:
            raise ValueError("Missing pose")
        lean = next(s for s in group if s["name"].endswith("_catalog_lean"))
        titles = [t for t in lean["labels"] if t[0].startswith(("L-", "S-"))]
        if len(titles) != 10:
            raise ValueError("Expected ten titles")
        detail = next(t for t in row["labels"] if "暂无" in t[0])
        print(width, world, detail[3], sum(t[3] < 0 for t in titles),
              min(t[3] for t in titles), round(min(s["right"] for s in group), 2),
              round(lean["gap"], 2), sep=",")


if __name__ == "__main__":
    main(Path(sys.argv[1]))
