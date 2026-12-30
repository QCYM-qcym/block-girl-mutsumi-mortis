"""Compare native game captures only. Pixel counts are not usability scores."""
import json,sys,hashlib
from pathlib import Path
from PIL import Image,ImageChops
base,current,host=map(Path,sys.argv[1:])
module=Path("game/levels/mutsumi/spatial_chapter/visuals/mechanism_accents.gd")
def report(path,name):
    r=json.loads((path/name).read_text())
    assert not r["failures"]
    log=(path/"run.log").read_text()
    assert "4.7.2.stable" in log and "ERROR:" not in log
    rec=json.loads((path/"receipt.json").read_text())
    assert rec["exit"]==0
    if path!=base:
        assert rec["sha256"]==hashlib.sha256(module.read_bytes()).hexdigest()
    return r
a,b=[report(p,"matrix.json") for p in (base,current)]
h=report(host,"graphical_report.json")
assert len(a["captures"])==len(b["captures"])==120 and len(h["captures"])==48
sheet=Image.new("RGB",(4*340,4*160))
rows=[]
for x,y in zip(a["captures"],b["captures"]):
    assert x["label"]==y["label"]
    level,q,width=x["label"].rsplit("_",2)
    size=(int(width),1080 if width=="1920" else 720)
    old,new=[Image.open(r["path"]).convert("RGB") for r in [x,y]]
    assert old.size==new.size==size
    assert new.getcolors(16) is None
    if "fork_lab" in level and width=="960":
        for i,im in enumerate([old,new]):
            sheet.paste(im.crop((310,280,650,440)),(340*int(q[-1]),160*i))
            sheet.paste(im.crop((310,440,650,600)),(340*int(q[-1]),320+160*i))
    rows.append((level,q,width,ImageChops.difference(old,new).getbbox()))
assert len({r[0] for r in rows})==10 and len({r[:3] for r in rows})==120
sheet.save(current/"S04.png")
(current/"pairs.json").write_text(json.dumps(rows,indent=1))
print(a["checks"],b["checks"],h["checks"],len(rows))
