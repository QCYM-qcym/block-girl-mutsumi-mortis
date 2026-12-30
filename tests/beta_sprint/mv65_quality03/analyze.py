"""Validate MV65 captures and report per-process plus pooled distributions."""
import csv
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

from bench import ORDER, PIN, VERSIONS, digest, read, require

FIELDS = "interval gpu_root gpu_child cpu_root cpu_child calls primitives".split()


def stats(name, tag, a):
    row = dict(run=name, tag=tag, count=len(a), over60=int((a[:,0]>1000/60).sum()))
    for j,key in enumerate(FIELDS):
        col = a[:,j]
        if tag=="S05" and key.endswith("child"):
            require(np.isnan(col).all(),key)
            continue
        require(np.isfinite(col).all() and col.min()>=0 and np.median(col)>0,key)
        for p in (50,95,99):
            row[f"{key}_{p}"] = round(float(np.percentile(col,p)),5)
    return row


def analyze(root):
    meta = read(root/"manifest.json")
    require((meta["engine"],meta["versions"],meta["order"])==(PIN,VERSIONS,ORDER),"manifest")
    states, groups, table = {}, {}, []
    sheet = Image.new("RGB",(960,3*296),"#152530")
    draw = ImageDraw.Draw(sheet)
    for version in VERSIONS:
        require(read(root/version/"result.json")["code"]==0,"import")
    for i,key in enumerate(ORDER):
        name = str(i)+key
        base = root/name
        folder = base/"capture"
        result = read(base/"result.json")
        require(not result["notes"] and not result["code"] and digest(folder/"run.log")==result["log"],name)
        require(digest(folder/"samples.json")==result["samples"],name)
        data = read(folder/"samples.json")
        require([r["tag"] for r in data["rows"]]==["menu","S05","L04"],name)
        for j,r in enumerate(data["rows"]):
            tag = r["tag"]
            identity = (data["gpu"],data["method"],data["driver"],r["sub"],r["state"])
            require(states.setdefault(tag,identity)==identity,"different state "+name+tag)
            png = folder/(tag+".png")
            require(digest(png)==r["sha"],name+tag)
            with Image.open(png) as im:
                require(im.size==(1920,1080),name)
                if i<2:
                    sheet.paste(im.resize((480,270),Image.Resampling.LANCZOS),(480*i,296*j+24))
                    draw.text((480*i+5,296*j+4),tag+"  "+VERSIONS[key][:8])
            a = np.array(r["samples"],dtype=float)
            require(a.shape==(600,7) and a[:,0].min()>0,name)
            a[:,0] /= 1000
            table.append(stats(name,tag,a))
            groups.setdefault((key,tag),[]).append(a)
    for (key,tag),arrays in groups.items():
        table.append(stats(key,tag,np.vstack(arrays)))
    dest = root/"analysis"
    dest.mkdir()
    sheet.save(dest/"review.jpg",quality=95)
    with (dest/"summary.csv").open("w",newline="") as f:
        writer = csv.DictWriter(f,fieldnames=list(table[0]))
        writer.writeheader()
        writer.writerows(table)
    for row in table:
        print(*(row.get(k,"-") for k in "run tag over60 interval_50 interval_95 gpu_root_50 gpu_child_50 cpu_root_50 cpu_child_50 calls_50 primitives_50".split()))


if __name__ == "__main__":
    analyze(Path(sys.argv[1]))
