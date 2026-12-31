"""Collect compact counts from the immutable per-process reports."""
from pathlib import Path
import json
import sys

for label in sys.argv[1:]:
    report = json.loads((Path("E:/godot/qa") / ("mv61-audio11-" + label) / "results.json").read_text())
    rows = report["rows"]
    print(label, report["build"][:10], len(rows), "complete", sum(r["complete"] for r in rows),
          "stderr", sum(bool(r["stderr"]) for r in rows),
          "leak cases", [r["case"] for r in rows if r["leaks"]],
          "exact matches", sum(r["exact_ids"] for r in rows),
          "drains", [e for r in rows for e in r["events"] if e.startswith("DRAIN ")])
