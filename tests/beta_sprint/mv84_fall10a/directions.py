"""Summarize measured, committed one-key turns in the MV84 probe report."""
from pathlib import Path
import json
import sys

data = json.loads(Path(sys.argv[1]).read_text(encoding="utf8"))
print("checks", data["checks"], "failures", len(data["failures"]), "frames", len(data["rows"]))
print("direction | turns | max zoom vs tighter endpoint | max zoom out | peak logical pixels/frame")
for region in ["fork", "ledge", "surface"]:
    for pair in ["03","30","01","10","12","21","23","32"]:
        cases = [s for s in data["summary"] if s[0].endswith(region+"_"+pair)]
        if not cases:
            continue
        assert len(cases) == (2 if region == "surface" else 4)
        print(region, pair, len(cases), round(max(1, max(s[6] for s in cases)), 4),
              round(max(1, max(s[3]/max(s[1],s[4]) for s in cases)), 4),
              round(max(s[5] for s in cases), 2))
assert len(data["summary"]) == 80
assert not data["failures"], data["failures"][:10]
