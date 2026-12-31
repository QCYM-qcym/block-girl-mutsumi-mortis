"""Check lifecycle coverage independently of the paired run."""
from pathlib import Path
import sys
from run import read, digest, require, OLD

root = Path(sys.argv[1])
require(read(root/"differences.json")==[], "paired differences")
for mode in ("old","new"):
    folder = root/mode
    manifest = read(folder/"manifest.json")
    source = OLD if mode=="old" else "b0ed877b03f0a1ba531dd0eee77574791272eff0"
    receipt = folder/"run/capture/shots.json"
    require(manifest["passed"] and manifest["head"]==source and
            digest(receipt)==manifest["runs"][mode]["shots"], "receipt drift")
    report = read(receipt)
    rows = {r["label"]:r for r in report["rows"]}
    require(len(rows)==len(report["rows"])==102, "incomplete samples")
    for i in range(1,6):
        name = f"S0{i}_"
        start = rows[name+"start"]
        for suffix in ("cancel","reset","replay","return"):
            row = rows[name+suffix]
            require(row["identity"]==start["identity"] and row["pose"]==start["pose"]
                    and row["scope"]!=start["scope"] and not row["goal"],name+suffix)
        if i in (1,4):
            before,after = rows[name+"pre0"],rows[name+"cancel_special"]
            require(after["identity"]==before["identity"] and after["scope"]!=before["scope"]
                    and after["count"]==before["count"] and after["pose"]==before["pose"],name+" special")
        group = [r for label,r in rows.items() if label.startswith(name)]
        require(sum(r["goal"] for r in group)==(3 if i==2 else 2),name+" goals")
    for letter in "ab":
        chain = [rows[letter+str(i)] for i in range(4)]
        require([r["count"] for r in chain]==[0,1,2,0] and chain[0]["identity"]==chain[3]["identity"],
                letter+" fall, roll and reset")
    print(mode,report["checks"],len(rows),sum(r["goal"] for r in rows.values()),len(report["stats"]))
