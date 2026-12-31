"""MV74: compare real leader and actor pixel changes inside the padded actor box."""
import csv
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt

from run import PIN, read, digest, require

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "mv64_quality03"))
from analyze import STEPS, gap, line_hit


def probe(folder, row, screen, result):
    tag = row["tag"]
    l,t,r,b = row["objects"]["actor"]
    x,y = round((l+r)/2),round((t+b)/2)
    rect = (x-120,y-110,x+120,y+110)
    images = [screen.crop(rect)]
    for name in ("repeat","plain","absent"):
        path = folder / f"{tag}_{name}.png"
        require(digest(path)==row["probes"][name], tag+" probe drift")
        with Image.open(path) as im:
            images.append(im.crop(rect).convert("RGB"))
    a,b,c,d = [np.asarray(im, dtype=np.int16) for im in images]
    noise,lines,actor = [np.abs(i-j).max(axis=2) for i,j in ((a,b),(b,c),(c,d))]
    require((actor>20).sum()>500,tag+" actor reference")
    # Retain weak antialiasing as well as stronger coverage separately.
    masks = []
    for threshold in (0,4,20):
        m = actor>threshold
        n = lines>threshold
        masks += [int(n.sum()),int((m&n).sum()),
                  round(float(distance_transform_edt(~m)[n].min()),3) if n.any() else None]
    overlay = np.zeros_like(a,dtype=np.uint8)
    overlay[actor>0] = (70,190,170)
    overlay[lines>0] = (245,216,123)
    overlay[(lines>0)&(actor>0)] = (255,0,0)
    pair = Image.new("RGB",(480,220))
    pair.paste(images[0])
    pair.paste(Image.fromarray(overlay),(240,0))
    pair.save(result/(tag+".png"))
    return [tag,int(noise.max())]+masks


def run(root, method):
    folder = root/method/"capture"
    receipt = read(root/"manifest.json")
    meta = receipt["runs"][method]
    require(receipt["engine"]==PIN and meta["exit"]==0 and not meta["errors"],method)
    require(meta["shots"]==digest(folder/"shots.json") and meta["log"]==digest(folder/"run.log"),method)
    rows = read(folder/"shots.json")["rows"]
    expected = {f"{w}_S{i:02}_step{s}_q{q}" for w in (900,1280,1920)
                for i,steps in enumerate(STEPS,1) for s in steps for q in range(4)}
    require({r["tag"] for r in rows}==expected and len(rows)==len(expected),"incomplete matrix")
    result = root/("audit_"+method)
    result.mkdir()
    flags, guides, pixels, labels = [],[],[],[]
    for row in sorted(rows,key=lambda r:r["tag"]):
        tag = row["tag"]
        path = folder/(tag+".png")
        require(digest(path)==row["sha256"] and int(tag[-1])==row["state"]["camera_quadrant"],tag)
        with Image.open(path) as im:
            w,h = im.size
            require(w==int(tag.split("_")[0]) and h=={900:700,1280:720,1920:1080}[w],tag)
            if row["lines"]:
                pixels.append(probe(folder,row,im.convert("RGB"),result))
        boxes = row["labels"]
        require(boxes and {"header","pause","footer"}<=row["panels"].keys(),tag)
        for name,box in boxes.items():
            l,t,r,b = box
            require(l<r and t<b,tag)
            gaps = {"edge":min(l,t,w-r,h-b)}
            for key,other in (row["objects"]|row["panels"]|boxes).items():
                if name!=key: gaps[key]=gap(box,other)
            labels.append([tag,name,min(gaps.values())])
            flags.extend([tag,name,k,v] for k,v in gaps.items() if v<0)
        for j,line in enumerate(row["lines"]):
            for key,rect in (row["panels"]|{"actor":row["objects"]["actor"]}|boxes).items():
                if "/MOVE_EDGE/" in key and line_hit(line[:2]*2,rect,4): continue
                if line_hit(line,rect) or line_hit(line[2:]*2,rect,5):
                    guides.append([tag,j,key])
    for file,header,data in [("labels","tag,label,min_gap",labels),("flags","tag,label,other,gap",flags),
        ("guides","tag,index,other",guides),("pixels","tag,noise,n0,hit0,d0,n4,hit4,d4,n20,hit20,d20",pixels)]:
        with (result/(file+".csv")).open("w",encoding="utf-8-sig",newline="") as f:
            writer = csv.writer(f)
            writer.writerow(header.split(","))
            writer.writerows(data)
    print(method,len(rows),len(labels),len(flags),len(guides),len(pixels))
    for width in (900,1280,1920):
        sheet = Image.new("RGB",(960,960),"#182434")
        draw = ImageDraw.Draw(sheet)
        for i,tag in enumerate(sorted({g[0] for g in guides if g[0].startswith(str(width)+"_") and g[2]=="actor"})):
            x,y = (i%2)*480,(i//2)*240
            sheet.paste(Image.open(result/(tag+".png")),(x,y+20))
            draw.text((x+4,y+3),tag)
        sheet.save(result/f"inspect_{width}.png")
    baseline = {(f"{w}_{tag}_q{q}",j,"actor") for w in (900,1280,1920)
                for tag,j in (("S04_step0",1),("S05_step5",0)) for q in range(4)}
    require(set(map(tuple,guides))==baseline,"guide candidates differ from stage14")
    require(len(pixels)==48 and len(labels)==528 and not flags,"review geometry")
    require(all(not p[1] and not p[3] for p in pixels),"inspect pixel masks")
    require(all(p[2] for p in pixels if p[0] in {g[0] for g in guides if g[2]=="actor"}),"missing guide mask")


if __name__=="__main__":
    for backend in sys.argv[2:] or ["forward_plus","gl_compatibility"]:
        run(Path(sys.argv[1]),backend)
