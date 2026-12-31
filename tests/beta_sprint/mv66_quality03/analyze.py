"""Compare MV64 visual receipts and S05 frame / marker timings."""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from run_ab import BASE, ORDER, PIN, digest, read, require, write


def receipt(base):
    meta = read(base/"result.json")
    data = base/"capture/shots.json"
    require(meta["code"]==0 and not meta["notes"] and digest(data)==meta["samples"]
            and digest(data.parent/"run.log")==meta["log"],str(base))
    return read(data)


def analyze(root):
    info = read(root/"manifest.json")
    require(info["base"]==BASE and info["engine"]==PIN and info["order"]==ORDER,"manifest")
    require(digest(root/"original.gd")==info["sources"]["A"] and
            digest(root/"candidate.gd")==info["sources"]["B"],"source drift")
    results = {}
    states = []
    for i,key in enumerate(ORDER):
        name = f"{i}{key}"
        row = receipt(root/name)
        states.append(row["state"])
        results[name] = {}
        for field,n in [("layout_us",60),("intervals",900)]:
            values = np.array(row[field])
            require(len(values)==n and values.min()>0,field)
            results[name][field] = np.percentile(values,[50,95]).tolist()
        print(name,results[name])
    require(all(state==states[0] for state in states),"state mismatch")
    for key in "AB":
        runs = [v for k,v in results.items() if k.endswith(key)]
        for field in ("layout_us","intervals"):
            print(key,field,np.median([r[field][0] for r in runs]))
    ref,new = [receipt(root/key)["rows"] for key in ("ref","new")]
    require(len(ref)==len(new)==83 and len({r["tag"] for r in ref})==83,"coverage")
    differences = {}
    sheet = Image.new("RGB",(1080,5*230),"#132027")
    draw = ImageDraw.Draw(sheet)
    for a,b in zip(ref,new):
        tag = a["tag"]
        pics = []
        for key,row in [("ref",a),("new",b)]:
            path = root/key/"capture"/(tag+".png")
            require(row["tag"]==tag and digest(path)==row["sha256"],tag)
            pics.append(Image.open(path).convert("RGBA"))
        delta = np.any(np.asarray(pics[0])!=np.asarray(pics[1]),axis=2)
        if delta.any() or a!=b:
            differences[tag] = [int(delta.sum()),[k for k in a if a[k]!=b[k]]]
        if tag.startswith("S05_step") and tag.split("_")[1] in ("step0","step2","step4","step5","step7"):
            y = [0,2,4,5,7].index(int(tag.split("_")[1][4:]))*230
            x = int(tag[-1])*270
            sheet.paste(pics[1].resize((270,210)),(x,y+20))
            draw.text((x+6,y+2),tag)
    sheet.save(root/"review.jpg",quality=95)
    write(root/"summary.json",dict(timing=results,differences=differences))
    require(not differences,"see summary.json")
    print("83 identical frames and receipts")
    slowest_new = max(v["layout_us"][0] for k,v in results.items() if k.endswith("B"))
    fastest_old = min(v["layout_us"][0] for k,v in results.items() if k.endswith("A"))
    require(slowest_new<fastest_old,"overlapping layout medians, investigate load")


if __name__ == "__main__":
    analyze(Path(sys.argv[1]))
