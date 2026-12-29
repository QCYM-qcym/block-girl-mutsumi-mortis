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
    for i,folder in enumerate([Path("E:/godot/qa/mv34-design13-00-green01"),p]):
        file=tag+("_east.png" if i==0 else "_east_1280x900.png")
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
