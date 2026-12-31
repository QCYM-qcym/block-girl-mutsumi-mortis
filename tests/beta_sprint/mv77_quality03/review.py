"""MV77 frame continuity evidence. Pillow and NumPy required."""
from pathlib import Path
from itertools import groupby
import sys
import csv

import numpy as np
from PIL import Image, ImageDraw

from run import read, digest, require, PIN


def review(out, mode):
    folder = out/mode/"capture"
    report = read(out/"manifest.json")
    meta = report["runs"][mode]
    require(report["engine"]==PIN and meta["exit"]==0 and not meta["errors"] and
            digest(folder/"shots.json")==meta["shots"] and digest(folder/"run.log")==meta["log"],mode)
    rows = read(folder/"shots.json")["rows"]
    faults, motion, highlights = [], [], []
    prev = None
    prior = None
    for i,row in enumerate(rows):
        level,stage = row["tag"],row["stage"]
        require(i==row["frame"],"frame order")
        if "sha" in row:
            require(digest(folder/f"{i}.png")==row["sha"],"image drift")
        with Image.open(folder/f"f{i}.png") as im:
            rgb = np.asarray(im.convert("RGB"),dtype=np.int16)
        # Outer right margin, outside the left result panel and central board.
        bands = np.stack((rgb[36:56,222:238],rgb[142:162,222:238]))
        reasons = []
        if np.ptp(rgb,axis=(0,1)).max()<12: reasons.append("flat frame")
        if stage=="exit":
            if row["screen"]!="main" or "world" in row: reasons.append("old level")
        else:
            if not row["cover"] or row["facing"]<0.99999: reasons.append("plane")
            if not row["shift"] and row["palette"]!=row["world"]: reasons.append("palette")
            if stage in ("quick_reset","replay","enter") and row["world"]!=0: reasons.append("reset world")
        if prev and "world" in row and "world" in prev:
            delta = np.abs(bands-prior).mean(axis=(1,2,3))
            stable = (prev["screen"]==row["screen"] and prev["palette"]==row["palette"]
                      and not stage.startswith("settings") and not prev["stage"].startswith("settings"))
            motion.append([level,stage,i,row["screen"],row["world"],row["palette"],*delta,stable])
            if stable and max(delta)>5: reasons.append("margin jump")
            if row["reduced"] and prev["reduced"] and row["sky"]!=prev["sky"]:
                reasons.append("reduced phase")
            if prev["world"]!=row["world"] or prev["screen"]!=row["screen"]=="complete":
                highlights.append(i)
        if prev and stage!=prev["stage"] and stage in ("exit","quick_reset","replay","fall","inner_camera"):
            highlights.append(i)
        if reasons: faults.append((i,level,stage,reasons))
        prior,prev = bands,row
    summary = {}
    for tag,seq in groupby(rows,key=lambda r:r["tag"]):
        group = list(seq)
        require(any(r.get("world")==1 and r["stage"]=="shift" for r in group),tag+" shift")
        require(all(r["reduced"]==(mode=="reduced") for r in group if r["stage"] in ("camera","shift","result","replay")),tag+" applied")
        require(sum(r["stage"]=="result" and r["screen"]=="complete" for r in group)==20,tag)
        require(any(r.get("world")==1 for r in group) and group[-1]["stage"]=="exit",tag)
        for stage,part in groupby(group,key=lambda r:r["stage"]):
            clip = list(part)
            if stage in ("exit","enter") or stage.startswith("settings"): continue
            end = clip[-1]
            if stage in ("result","quick_reset","replay","camera","reverse","fall","inner_camera"):
                summary[tag+stage] = [end[k] for k in ("world","location","orientation","q","pose")]
                if not (end["phase"]=="complete" if tag=="L03" and stage=="result" else end["idle"]): faults.append((end["frame"],tag,stage,"not idle"))
            if stage=="result" and len({(r["sky"],r["pose"],r["camera"]) for r in clip})!=1:
                faults.append((end["frame"],tag,stage,"result phase"))
    with (out/f"{mode}.csv").open("w",newline="") as stream:
        writer = csv.writer(stream)
        writer.writerow("tag,stage,frame,screen,world,palette,sky_delta,water_delta,stable".split(","))
        writer.writerows(motion)
    indices = sorted(set(highlights+[f[0] for f in faults]))
    for page in range(0,len(indices),8):
        batch = indices[page:page+8]
        sheet = Image.new("RGB",(960,len(batch)*200),"#142631")
        draw = ImageDraw.Draw(sheet)
        for j,n in enumerate(batch):
            draw.text((4,j*200),f"{rows[n]['tag']} {rows[n]['stage']} {n} (-2, -1, 0, +1)")
            for k in range(4):
                sheet.paste(Image.open(folder/f"f{n-2+k}.png"),(240*k,j*200+20))
        sheet.save(out/f"{mode}_{page//8}.png")
    print(mode,len(rows),len(faults),faults[:8],max(max(m[6:8]) for m in motion if m[-1]))
    return summary,faults


if __name__=="__main__":
    root = Path(sys.argv[1])
    a,x = review(root,"normal")
    b,y = review(root,"reduced")
    print("terminal differences",[k for k in a if a[k]!=b.get(k)])
    require(a==b and not x and not y,"review frame evidence")
