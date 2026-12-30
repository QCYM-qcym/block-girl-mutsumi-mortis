"""Read verified MV61 captures. RGB endpoints and frame intervals are measurements."""
import csv
import itertools
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

from run import digest, read, require, write, PIN

TAGS = "S05 S05_step2 S05_step5 S05_step7 S01 S01_step2 L04 L04_inner L01 L02 L03 L05 S02 S03 S04".split()
MODES = ["forward_plus", "gl_compatibility"]


def highlights(rgb, region):
    bright = np.min(rgb, axis=2)
    peak = np.max(rgb, axis=2)
    return {region + "_any255_pct": float(np.mean(peak == 255)*100),
            region + "_white255_pct": float(np.mean(bright == 255)*100),
            region + "_all250_pct": float(np.mean(bright >= 250)*100),
            region + "_p99_luma": float(np.percentile(rgb @ np.array([.2126,.7152,.0722]),99))}


def bounds(labels):
    issues = []
    require({"title_label","world_label","objective_label","footer"} <= {r["name"] for r in labels}, "missing HUD")
    for item in labels:
        x,y,r,b = item["box"]
        if not (0 <= x < r <= 1280 and 0 <= y < b <= 900):
            issues.append("viewport: "+item["name"])
        if item.get("visible_lines",0) < item.get("lines",0):
            issues.append("lines: "+item["name"])
    for a,b in itertools.combinations(labels,2):
        l,t,r,d = a["box"]
        x,y,u,v = b["box"]
        if min(r,u)>max(l,x) and min(d,v)>max(t,y):
            issues.append("overlap: "+a["name"]+" / "+b["name"])
    return issues


def analyze(root):
    meta = read(root/"manifest.json")
    require(meta["passed"] and meta["engine"] == PIN, "incomplete capture")
    rows, findings, reference = [], {}, {}
    sheet = Image.new("RGB",(5*320,6*250),"#14252e")
    draw = ImageDraw.Draw(sheet)
    for i,mode in enumerate(MODES):
        folder = root/mode/"capture"
        receipt = folder/"shots.json"
        require(digest(receipt) == meta["runs"][mode]["shots"], "receipt drift")
        data = read(receipt)
        require([s["tag"] for s in data["rows"]] == TAGS, "missing points")
        require(len({s["level"] for s in data["rows"]}) == 10, "catalog coverage")
        for j,s in enumerate(data["rows"]):
            tag = s["tag"]
            key = (s["level"],s["world"],s["state"])
            require(key == reference.setdefault(tag,key), "state mismatch "+tag)
            file = folder/(tag+".png")
            require(digest(file) == s["sha256"], "capture drift")
            im = Image.open(file).convert("RGB")
            require(im.size == (1280,900), "dimensions")
            rgb = np.asarray(im)
            require(rgb.std()>1, "blank frame")
            ms = np.asarray(s["us"])/1000
            require(ms.shape == (90,) and ms.min()>0, "timing sample")
            issues = bounds(s["labels"])
            if issues:
                findings[mode+"/"+tag] = issues
            values = dict(driver=data["driver"], tag=tag, world=s["world"], labels=len(s["labels"]),
                          flags=len(issues), median_ms=float(np.median(ms)), p95_ms=float(np.percentile(ms,95)),
                          max_ms=float(ms.max()), over_16_67=int((ms>1000/60).sum()))
            values.update(highlights(rgb,"full"))
            values.update(highlights(rgb[135:765,64:1216],"center"))
            rows.append(values)
            x,y = 320*(j%5),250*(2*(j//5)+i)
            sheet.paste(im.resize((320,225), Image.Resampling.LANCZOS),(x,y+25))
            draw.text((x+5,y+5),data["driver"]+"  "+tag+"  center 250+ %.2f%%"%values["center_all250_pct"],fill="#d8f2e5")
    result = root/"analysis"
    result.mkdir()
    sheet.save(result/"review.jpg",quality=94)
    write(result/"flags.json",findings)
    with (result/"samples.csv").open("w",encoding="utf8",newline="") as f:
        writer = csv.DictWriter(f,fieldnames=list(rows[0]))
        writer.writeheader()
        writer.writerows(rows)
    print(len(rows),"samples",sum(r["labels"] for r in rows),"labels",sum(r["flags"] for r in rows),"bounds flags")


if __name__ == "__main__":
    analyze(Path(sys.argv[1]).resolve())
