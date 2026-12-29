"""Read-only pixel checks against each native world's own settled frame."""
import hashlib
import json
from pathlib import Path
import sys

import numpy as np
from PIL import Image

out = Path(sys.argv[1]).resolve()
report = json.loads((out / "report.json").read_text(encoding="utf8"))
frames = {f["file"]: f["sha256"] for f in report["frames"]}
results = []
for stage in ("S01", "S05"):
    for width in (1280, 960):
        for direction in ("forward", "reverse"):
            name = f"on_{stage}_{width}_{direction}"
            rows = [r for r in report["rows"] if r.get("case") == name]
            assert [r["tick"] for r in rows] == list(range(27))
            assert all(b["draw"] == a["draw"]+1 for a,b in zip(rows, rows[1:]))
            commit = next(i for i,r in enumerate(rows) if r["world"] != rows[0]["world"])
            assert all(r["world"] == rows[-1]["world"] for r in rows[commit:])
            def pixels(tick):
                path = out / f"{name}_{tick:02d}.png"
                assert hashlib.sha256(path.read_bytes()).hexdigest() == frames[path.name]
                with Image.open(path) as im:
                    assert im.size == (width,720)
                    return np.array(im.convert("RGB"))
            source, target = pixels(0), pixels(26)
            assert not np.array_equal(source,target)
            diffs, counts, headers = [], [], []
            for i in range(27):
                rgb = pixels(i)
                diff = np.any(rgb != (source if i < commit else target), axis=2)
                diffs.append(int(diff.sum()))
                headers.append(int(diff[:130,:400].sum()))
                counts.append(int(np.all(rgb == (147,188,190),axis=2).sum()))
            results.append(dict(case=name,commit=commit,source_size=rows[0]["size"],
                                target_size=rows[-1]["size"],clear_pixels=counts,
                                finish_at_commit=rows[commit]["finished"],
                                finish_next=rows[commit+1]["finished"],
                                changed_pixels=diffs,header_changes=headers))
            print(name,commit,round(rows[0]["size"],3),round(rows[-1]["size"],3),
                  max(counts),max(diffs),diffs[commit],max(headers), [i for i,n in enumerate(diffs) if n],
                  rows[commit]["finished"], rows[commit+1]["finished"])
(out / "pixels.json").write_text(json.dumps(results,indent=2),encoding="utf8")
if any(max(r["clear_pixels"]) or max(r["changed_pixels"]) for r in results):
    raise SystemExit("Inspect pixel discrepancies in pixels.json")
