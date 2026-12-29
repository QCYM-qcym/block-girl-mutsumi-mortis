# Summarize completed isolated runs without copying user paths or raw saves.
from collections import Counter
import json
from pathlib import Path
import sys

folder = Path(sys.argv[1])
audit = json.loads((folder / "audit.json").read_text(encoding="utf8"))
process = json.loads((folder / "process.json").read_text(encoding="utf8"))
trace = audit["trace"]
events = audit["cues"]
keys = Counter(tuple(c[1:]) for c in events)
results = [r for r in trace if r["label"] == "result"]
levels = []
for row in results:
    level = row["id"]
    rows = [r for r in trace if r["id"] == level and "active" in r]
    counts = Counter(c[3] for c in events if c[2] == level)
    levels.append(dict(id=level, peak_db={r["label"]: round(r["peak"], 2) for r in rows},
                       longest_quiet_seconds=row["quiet_seconds"], restarts=row["restarts"],
                       cues=counts))
summary = dict(process=process, driver=audit["driver"], version=audit["engine"]["string"],
               repeated_owner_level_cue_identity=sum(n-1 for n in keys.values()),
               samples=Counter(r["label"] for r in trace if "active" in r),
               counts=Counter(c[3] for c in events), levels=levels)
print(json.dumps(summary, ensure_ascii=False, indent=2))
