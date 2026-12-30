from pathlib import Path
from PIL import Image
import sys, json, hashlib
p=Path(sys.argv[1])
digest=lambda f:hashlib.sha256(f.read_bytes()).hexdigest()
receipt=json.loads((p/"receipt.json").read_text())
assert receipt["exit"]==0 and digest(Path("game/levels/mutsumi/batch_01/levels_3d/endpoint_pair.gd"))==receipt["sha256"]
r=json.loads((p/"report.json").read_text(encoding="utf8"))
assert len(r["frames"])==87 and len(r["rows"])==84 and not r["failures"]
for f in r["frames"]:
    path=p/f["file"]
    assert digest(path)==f["sha256"]
    with Image.open(path) as image:
        assert image.size==tuple(map(int,path.stem.split("_")[-1].split("x"))) if "turn" not in path.name else image.size==(1280,900)
        image.verify()
for tag in ("L03","L04","L05"):
    board=Image.new("RGB",(1280,450))
    for i,folder in enumerate([Path(sys.argv[2]),p]):
        file=tag+"_east_1280x900.png"
        board.paste(Image.open(folder/file).resize((640,450)),(640*i,0))
    board.save(p/(tag+"_historical_left_candidate_right.png"))
print(r["checks"],len(r["frames"]),len(r["rows"]))
from PIL import ImageDraw
import re
for stage in ("east","crossed","cue","spawn","q2","q3","q0"):
    board=Image.new("RGB",(4*320,3*160),"#243744")
    for i,row in enumerate([v for v in r["rows"] if v[1]==stage]):
        tag,_,extent,coords,_=row
        w,h=map(int,re.findall(r"\d+",extent))
        im=Image.open(p/f"{tag}_{stage}_{w}x{h}.png")
        values=list(map(float,re.findall(r"[0-9.]+",coords)))
        for j,(x,y) in enumerate(zip(values[::2],values[1::2])):
            if j and values[:2]==[x,y]: continue
            cut=im.crop((round(x)-130,round(y)-50,round(x)+130,round(y)+50))
            board.paste(cut.resize((208,80)),(320*(i%4)+55,160*(i//4)+80*j))
        ImageDraw.Draw(board).text((320*(i%4),160*(i//4)),tag+"\n"+str(w))
    board.save(p/("labels_"+stage+".png"))
base=Path(sys.argv[2])
before=json.loads((base/"report.json").read_text(encoding="utf8"))
assert not before["failures"] and len(before["frames"])==87
assert [f["state"] for f in before["frames"]]==[f["state"] for f in r["frames"]]
assert [row[:4] for row in before["rows"]]==[row[:4] for row in r["rows"]]
for f in before["frames"]:
    assert digest(base/f["file"])==f["sha256"]
for stage in ("cue","east","q2","q3"):
    board=Image.new("RGB",(3*400,2*300),"#243744")
    for i,tag in enumerate(("L03","L04","L05")):
        for j,folder in enumerate((base,p)):
            with Image.open(folder/f"{tag}_{stage}_960x720.png") as im:
                board.paste(im.resize((400,300),Image.Resampling.LANCZOS),(i*400,j*300))
    board.save(p/(stage+"_before_after.png"))
# Compare native-size pointers. Sub-viewport crops avoid resampling fine lines.
board=Image.new("RGB",(12*96,7*98),"#243744")
count=0
for i,(tag,stage,extent,coords,marks) in enumerate(r["rows"]):
    w,h=map(int,re.findall(r"\d+",extent))
    tips=re.findall(r'"tip": \(([\d.]+), ([\d.]+)\)',marks)
    for j,(x,y) in enumerate(tips):
        x,y=round(float(x)),round(float(y))
        with Image.open(p/f"{tag}_{stage}_{w}x{h}.png") as im:
            board.paste(im.crop((x-24,y-49,x+24,y+49)),(i%12*96+j*48,i//12*98))
        count+=1
board.save(p/"tips.png")
print("tips",count)
# Check rendered colour in each label crop separately from geometry metadata.
from collections import Counter
import numpy as np
visible=Counter()
for tag,stage,extent,coords,marks in r["rows"]:
    w,h=map(int,re.findall(r"\d+",extent))
    xy=list(map(float,re.findall(r"[0-9.]+",coords)))
    joined='"joined": true' in marks
    with Image.open(p/f"{tag}_{stage}_{w}x{h}.png") as im:
        for side,(x,y) in enumerate(zip(xy[::2],xy[1::2])):
            if side and joined: continue
            pixels=np.array(im.crop((round(x)-30,round(y)-10,round(x)+30,round(y)+10)).convert("RGB"),dtype=int)
            target=(148,241,197) if joined else [(134,226,238),(255,218,152)][side]
            matching=(np.abs(pixels-target).max(axis=2)<24).sum()
            visible["joined" if joined else "AB"[side]]+=1
            if matching<5: print("inspect",tag,stage,extent,side,matching)
print(visible)
assert count==144 and visible==Counter(A=60,B=60,joined=24)
