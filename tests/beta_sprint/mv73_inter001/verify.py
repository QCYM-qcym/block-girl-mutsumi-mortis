"""Check the interrupted switch, including the original 45-frame checkpoint."""
from pathlib import Path
import sys
import json
import math

for mode in ("standard", "wide", "reduced"):
    data = json.loads((Path(sys.argv[1])/mode/"report.json").read_bytes())
    rows = [r for r in data["rows"] if r["tag"] == "surface"]
    assert not data["failures"] and len(rows)==100
    assert [row["layer"] for row in rows] == [1,1]+[0]*98
    step = abs(rows[2]["lean"]-rows[1]["lean"])
    assert step < 0.5
    if mode == "reduced":
        assert all(r["gesture"]==0 for r in rows)
    else:
        assert rows[2]["gesture"] > math.radians(7)
    assert rows[44]["gesture"] < math.radians(0.05)
    assert all(r["gesture"]==0 for r in rows[60:])
    print(mode,step,math.degrees(rows[44]["gesture"]))
