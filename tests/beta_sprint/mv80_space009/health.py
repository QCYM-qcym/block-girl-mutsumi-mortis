"""Exact fixed-view symptom check. Exit 1 means the sampled side is still black."""
from pathlib import Path
import json
import sys

report = json.loads((Path(sys.argv[1]) / "report.json").read_text("utf8"))
name = sys.argv[2] if len(sys.argv) > 2 else "S03_w0_q3.png"
frame = next(f for f in report["frames"] if f["file"] == name)
assert "dark_pixels" in frame, "Only the pinned S03 west view has a calibrated ROI"
healthy = frame["dark_pixels"] < 242
print(json.dumps({"file": name, "dark_pixels": frame["dark_pixels"], "roi_pixels": 484,
                  "healthy": healthy}))
raise SystemExit(0 if healthy else 1)
