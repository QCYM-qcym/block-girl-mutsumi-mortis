"""MV83. Exit 1 means a measured failure. Missing evidence is a harness error."""
from pathlib import Path
from collections import Counter
import csv, json, sys
import numpy as np
from PIL import Image, ImageDraw

out=Path(sys.argv[1])
sizes=[(900,900),(900,1080),(1920,1080),(900,1200),(1920,800)]
errors=[]
rows=[]
board=Image.new("RGB",(1440,5*127),"#132231")
draw=ImageDraw.Draw(board)
for col,api in enumerate(["forward_plus","gl_compatibility"]):
    folder=out/api
    lines=(folder/"run.log").read_text(encoding="utf8").splitlines()
    assert "AUDIT_DONE 80" in lines and not any("ERROR:" in l or "WARNING:" in l for l in lines)
    frames=[json.loads(line[6:]) for line in lines if line.startswith("FRAME ")]
    expected={(lap,w,h,(lap+i+(event=="switch"))%2,event,f)
              for lap in range(4) for i,(w,h) in enumerate(sizes)
              for event in ["resize","switch"] for f in [1,12]}
    keys=("lap","width","height","world","event","frame")
    assert len(frames)==80 and {tuple(r[k] for k in keys) for r in frames}==expected
    mounts={}
    settled={}
    for r in frames:
        size=(r["width"],r["height"])
        key=(size,r["world"])
        if r["frame"]==12:
            mounts.setdefault(size,np.array(r["mount"]))
            settled.setdefault(key,r["tag"])
    for r in frames:
        size=(r["width"],r["height"])
        world=r["world"]
        tag=r["tag"]
        key=(size,world)
        issues=[]
        with Image.open(folder/(tag+".png")) as im:
            a=np.asarray(im.convert('RGB'))
        with Image.open(folder/(settled[key]+".png")) as im:
            b=np.asarray(im.convert('RGB'))
        if a.shape[:2]!=size[::-1] or not r["root_ok"] or not r["viewport_ok"]:
            issues.append("SIZE")
        if r["actual"]!=world or r["background"]!=["d9e0d3ff","191d27ff"][world]:
            issues.append("WORLD")
        if not np.isfinite([*r["mount"],r["axis"],r["lateral"],r["near_y"]]).all(): issues.append("INVALID")
        if not r["reduced"]: issues.append("MOTION")
        varying=np.flatnonzero(np.ptp(a,axis=1).max(1)>0)
        band=int(len(a)-1-varying[-1]) if len(varying) else len(a)
        if band: issues.append("BAND")
        if r["near_y"]<=0: issues.append("NEAR")
        mount=np.array(r.pop("mount"))
        drift=float(np.max(np.abs(mount-mounts[size])))
        if drift>0.0001 or r["lateral"]>0.0001: issues.append("DRIFT")
        if size[0]>=size[1] and abs(r["axis"]-7)>0.0001: issues.append("BASE")
        # A delayed iris can affect eye pixels. Compare the floor independently.
        same=a.shape==b.shape
        changed=int(np.count_nonzero(np.any(a!=b,axis=2))) if same else -1
        floor_diff=int(np.count_nonzero(np.any(a[-96:]!=b[-96:],axis=2))) if same else -1
        pair_floor=0
        pair_changed=0
        if r["frame"]==1:
            with Image.open(folder/(tag[:-2]+"12.png")) as im:
                end=np.asarray(im.convert("RGB"))
            if end.shape==a.shape:
                pair_floor=int(np.count_nonzero(np.any(a[-96:]!=end[-96:],axis=2)))
                pair_changed=int(np.count_nonzero(np.any(a!=end,axis=2)))
            else:
                pair_floor=pair_changed=-1
        if floor_diff or pair_floor: issues.append("FLOOR")
        # The camera and floor checks are exact. Other cross-lap pixels
        # are diagnostics, not evidence of an accumulating translation.
        if r["frame"]==12 and not r["eye_ready"]: issues.append("IRIS")
        if r["frame"]==1 and r["eye_ready"] and pair_changed: issues.append("UNSTABLE")
        if tag==settled[key]:
            x=(2*col+world)*360
            y=sizes.index(size)*127
            draw.text((x+6,y+4),f"{api}  {world}  {size[0]}x{size[1]}  band {band}",fill="#d2ecdf")
            board.paste(Image.fromarray(a[-240:]).resize((360,100)),(x,y+24))
        if issues: errors.append([api,tag,issues])
        rows.append(dict(api=api,**r,band=band,drift=drift,changed=changed,floor_diff=floor_diff,pair_floor=pair_floor,pair_changed=pair_changed,
                         result="|".join(issues) or "PASS"))
    print(api,flush=True)
    for size in sizes:
        group=[r for r in rows if r['api']==api and (r['width'],r['height'])==size]
        print(size,Counter(r["result"] for r in group),"band",max(r["band"] for r in group),
              "drift",max(r["drift"] for r in group),"first/settled changes",max(r["changed"] for r in group))
board.save(out/'bottom.png')
with (out/'frames.csv').open('w',newline='') as stream:
    writer=csv.DictWriter(stream,fieldnames=list(rows[0]))
    writer.writeheader()
    writer.writerows(rows)
(out/'summary.json').write_text(json.dumps(dict(frames=len(rows),failed=len(errors),errors=errors),indent=2))
print(len(rows),"samples",len(errors),"failed")
sys.exit(int(bool(errors)))
