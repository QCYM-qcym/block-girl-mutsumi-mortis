"""Compact replay measurements and the original MV67 edge metrics."""
import json
from pathlib import Path
import subprocess
import sys

red, focus, full = map(Path,sys.argv[1:])
analyzer = Path(__file__).resolve().parent.parent / "mv67_audio11/analyze.py"
edges = json.loads(subprocess.check_output([sys.executable,"-B",analyzer,full]))[0]
summary = {}
for folder in [red,focus,full]:
    rows = json.loads((folder/"replays.json").read_text())
    process = json.loads((folder/"process.json").read_text())
    samples = []
    for row in rows:
        a,c,b = (row[key] for key in ["before","commit","after"])
        samples.append(dict(level=c["id"],paused_at_commit=c["paused"],spawn=c["world"],
                            gains=[x["db"] for x in (a,c,b)],
                            same_playbacks=a["ids"]==c["ids"]==b["ids"],
                            positions=[[round(x["positions"][key],4) for key in ("surface","inner")]
                                       for x in (a,c,b)]))
    summary[folder.name]=dict(process=process,observations=samples)
summary["normal_shift"] = json.loads((focus/"shift.json").read_text())
summary["replay_edges"] = [row for row in edges["rows"] if row["action"]=="replay"]
print(json.dumps(summary,indent=2))
