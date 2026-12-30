"""Compare the frozen MV68 baseline and candidate, including nonterminal shifts."""
from pathlib import Path
import math
import sys

from PIL import Image, ImageDraw
from run import read, write, require, digest, PIN


def load(root, mode):
    meta = read(root/"manifest.json")
    log = meta["runs"][mode]
    folder = root/mode/"capture"
    require(meta["passed"] and meta["engine"]==PIN and log["exit"]==0,mode)
    require(digest(folder/"run.log")==log["log"] and digest(folder/"shots.json")==log["shots"],mode)
    data = read(folder/"shots.json")["rows"]
    for r in data:
        if r["sha"]:
            require(digest(folder/(r["key"]+".png"))==r["sha"],r["key"])
    rows = {r["key"]:r for r in data}
    require(len(rows)==len(data),mode)
    return rows


def check(base, candidate):
    files = [read(p/"inputs.json") for p in (base,candidate)]
    require(files[0].keys()==files[1].keys() and [k for k in files[0] if files[0][k]!=files[1][k]]==
            ["game/levels/mutsumi/spatial_chapter/visuals/chapter_framing.gd"],"input drift")
    sheet = Image.new("RGB",(3*360,4*294),"#152630")
    draw = ImageDraw.Draw(sheet)
    summary = {}
    for i,mode in enumerate(("normal","reduced")):
        a,b = [load(p,mode) for p in (base,candidate)]
        require(a.keys()==b.keys(),"coverage")
        for key,r in b.items():
            terminal = key.startswith(("S03_end","quick_end")) and r["complete"]
            if terminal:
                for field in ("mode","world","commits","cell","q","paused","disabled"):
                    require(r[field]==a[key][field],key+field)
                require(r["old"]==0 and r["paused"] and r["disabled"],key)
            else:
                require(r==a[key],"outside goal "+key+str([k for k in r if r[k]!=a[key][k]]))
        for level in ("S01","S02","S03","S04","S05","quick"):
            for width in (900,960,1920):
                require(b[f"{level}_width{width}"]["margin"]>=11.99,level)
            start = b[level+"_spawn"]
            for suffix in ("reset","reset2"):
                r = b[level+"_"+suffix]
                require(not r["old"] and not r["complete"] and not r["paused"],level+" reset")
                for field in ("world","cell","q","size","cam"):
                    require(start[field]==r[field],level+" reset "+field)
            require(b[level+"_pause"]["cam"]==b[level+"_pause2"]["cam"],level+" pause")
            if level!="quick":
                require(b[level+"_end64"]["complete"],level+" completion")
        for level in ("S01","S05"):
            require(all(f"{level}_shift{f}" in b for f in range(70)),level)
        frames = [b[f"S03_end{n}"] for n in range(65)]
        first = next(n for n,r in enumerate(frames) if r["complete"])
        prev = frames[first-1]
        require(all(r["cam"]==prev["cam"] and r["size"]==prev["size"] for r in frames[first:]),mode+" snap")
        margin = min(r["margin"] for r in b.values() if r["hud"])
        require(margin>=11.99,"HUD")
        for j,(folder,rows) in enumerate([(base,a),(candidate,b)]):
            before = rows[f"S03_end{first-1}"]
            after = rows[f"S03_end{first}"]
            key = mode+("_new" if j else "_old")
            delta = math.dist(before["xy"],after["xy"])
            summary[key] = dict(frame=first,shift_px=delta,size=after["size"],pending=after["old"],
                                margin_px=margin,rows=len(b))
            if j:
                require(delta<0.01,key)
            elif mode=="normal":
                require(after["old"] and rows["S03_end64"]["age"]==0,key)
            else:
                require(delta>70,key)
            for col,n in enumerate((18,20,64) if i==0 else (4,8,64)):
                path = folder/mode/"capture"/f"S03_end{n}.png"
                x,y = col*360,(2*i+j)*294
                sheet.paste(Image.open(path).resize((360,270),Image.Resampling.LANCZOS),(x,y+24))
                draw.text((x+5,y+3),key+"  "+str(n))
    write(candidate/"summary.json",summary)
    sheet.save(candidate/"comparison.jpg",quality=96)
    print(summary)


def angles(root):
    sheet = Image.new("RGB",(1200,468))
    for i,mode in enumerate(("normal","reduced")):
        rows = load(root,mode)
        for q in range(4):
            data = [rows[f"q{q}_end{j}"] for j in range(65)]
            first = next(j for j,r in enumerate(data) if r["complete"])
            prev = data[first-1]
            require(all(r["q"]==q and r["cam"]==prev["cam"] and r["size"]==prev["size"]
                        and not r["old"] and math.dist(prev["xy"],r["xy"])<.01
                        for r in data[first:]),mode+str(q))
            path = root/mode/"capture"/f"q{q}_end64.png"
            sheet.paste(Image.open(path).resize((300,234)),(q*300,i*234))
    sheet.save(root/"angles.png")
    print("8 stable S03 finishes")


if __name__=="__main__":
    check(Path(sys.argv[1]),Path(sys.argv[2]))
    angles(Path(sys.argv[3]))
