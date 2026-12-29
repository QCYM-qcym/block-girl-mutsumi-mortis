"""Compare matched captures with and without the individual inlay."""
from pathlib import Path
import csv,hashlib,json,sys
from PIL import Image,ImageChops,ImageDraw
before,after=map(Path,sys.argv[1:3])
module=Path("game/levels/mutsumi/spatial_chapter/visuals/mechanism_accents.gd")
digest=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
results=[]
for size in sys.argv[3:] or ["960x720","1280x900"]:
    groups=[]
    for index,folder in enumerate((before,after)):
        d=folder/size
        receipt=json.loads((d/"receipt.json").read_text())
        assert receipt["exit"]==0 and receipt["probe"]==digest(Path(__file__).with_name("probe.gd"))
        assert receipt["module"]==digest(folder/"project"/module)
        if index: assert receipt["module"]==digest(module)
        report=json.loads((d/"report.json").read_text(encoding="utf8"))
        assert not report["failures"] and len(report["captures"])==48
        print(size,folder.name,report["checks"])
        groups.append({c["label"]:c for c in report["captures"]})
    for state in ("free","occupied"):
        board=Image.new("RGB",(4*220,6*160),"#162935")
        for row,level in enumerate(["S02","S04","S05"]):
            for q in range(4):
                tag=f"{level}_{state}_q{q}"
                a,b=[g[tag] for g in groups]
                for key in ("camera","center","pose","zoom","marks","face","world","viewport"):
                    assert a[key]==b[key],(key,tag)
                assert [a["priority"],b["priority"]]==[0,1]
                x,y=map(round,b["center"])
                counts=[]
                for index,g in enumerate(groups):
                    actual,control=[Image.open(g[k]["path"]).convert("RGB") for k in (tag,tag+"_control")]
                    assert actual.size==control.size==tuple(map(int,size.split("x")))
                    radius=round(b["zoom"]*0.53)
                    roi=(x-radius,y-radius,x+radius,y+radius)
                    delta=ImageChops.difference(actual.crop(roi),control.crop(roi))
                    counts.append(sum(max(rgb)>70 for rgb in delta.get_flattened_data()))
                    crop=actual.crop((x-110,y-90,x+110,y+70))
                    ImageDraw.Draw(crop).text((5,4),tag+" "+("after" if index else "before"),fill="white",stroke_width=1,stroke_fill="black")
                    board.paste(crop,(q*220,(row*2+index)*160))
                results.append([size,tag,*counts])
                if state=="free":
                    assert counts[1]>100
                    if q in (1,2): assert counts[1] > 10 * counts[0]
                    else: assert abs(counts[0]-counts[1])<20
        board.save(after/size/(state+".png"))
with (after/"delta.csv").open("w",newline="") as f:
    csv.writer(f).writerows([["size","tag","before","after"],*results])
