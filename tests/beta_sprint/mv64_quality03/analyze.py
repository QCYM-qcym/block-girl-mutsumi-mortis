"""MV64 projected marker checks and visual evidence. Requires Pillow."""
import csv
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw
from run import digest, read, require, PIN

STEPS = [range(3), range(3), range(5), [0, 2], [0, 1, 2, 3, 4, 5, 7]]


def gap(a, b):
    x, y, r, d = a
    l, t, u, v = b
    return max(x-u, l-r, y-v, t-d)


def line_hit(segment, rect, pad=2):
    """Clip the segment against the expanded panel, including stroke."""
    x, y, u, v = segment
    left, top, right, bottom = rect
    lo, hi = 0, 1
    for a, delta, start, stop in [(x,u-x,left-pad,right+pad),(y,v-y,top-pad,bottom+pad)]:
        if delta == 0:
            if not start <= a <= stop:
                return False
        else:
            t, s = sorted(((start-a)/delta, (stop-a)/delta))
            lo, hi = max(lo,t), min(hi,s)
    return lo <= hi


def analyze(root):
    meta = read(root/"manifest.json")
    require(meta["passed"] and meta["engine"] == PIN, "capture failed")
    folder = root/"forward_plus"/"capture"
    receipt = folder/"shots.json"
    run = meta["runs"]["forward_plus"]
    require(digest(receipt) == run["shots"] and digest(folder/"run.log") == run["log"], "receipt drift")
    data = read(receipt)["rows"]
    rows = {row["tag"]: row for row in data}
    require(len(rows) == len(data) == sum(map(len,STEPS))*4, "matrix incomplete")
    result = root/"review"
    result.mkdir()
    checks, flags, guides, details = [], [], [], []
    for level, stages in enumerate(STEPS,1):
        sheet = Image.new("RGB",(4*270,len(stages)*230),"#132027")
        draw = ImageDraw.Draw(sheet)
        for i,stage in enumerate(stages):
            cameras = set()
            for q in range(4):
                tag = f"S{level:02}_step{stage}_q{q}"
                row = rows[tag]
                cameras.add(row["camera"])
                png = folder/(tag+".png")
                require(digest(png)==row["sha256"] and row["state"]["camera_quadrant"]==q, tag)
                im = Image.open(png).convert("RGB")
                require(im.size==(900,700), tag)
                x,y = q*270,i*230
                sheet.paste(im.resize((270,210),Image.Resampling.LANCZOS),(x,y+20))
                draw.text((x+5,y+2),tag)
                labels, panels, objects = row["labels"], row["panels"], row["objects"]
                require(labels and {"header","pause","footer"} <= panels.keys(),tag)
                if level in (1,3,5) and row["state"]["player"]["location"]["layer"]==0:
                    require("cube/roof" in objects and any("/SHIFT_GATE/" in k for k in labels),tag)
                    if level!=1:
                        require(any("/FACE_LOCK/" in k for k in labels),tag)
                for name,box in labels.items():
                    l,t,r,b = box
                    require(all(map(math.isfinite,box)) and l<r and t<b,tag)
                    distances = {"edge":min(l,t,900-r,700-b)}
                    for key,other in (objects|panels|labels).items():
                        if key!=name:
                            distances[key] = gap(box,other)
                    for key,value in distances.items():
                        checks.append((tag,name,key,value))
                        if value<0:
                            flags.append((tag,name,key,value))
                for j,line in enumerate(row["lines"]):
                    for key,rect in (panels|{"actor":objects["actor"]}|labels).items():
                        if "/MOVE_EDGE/" in key and line_hit(line[:2]*2,rect,4):
                            continue
                        if line_hit(line,rect) or line_hit(line[2:]*2,rect,5):
                            guides.append((tag,j,key))
                actor = objects["actor"]
                roof = objects.get("cube/roof")
                if (roof and gap(actor,roof)<0) or (guides and guides[-1][0]==tag):
                    cx,cy = round((actor[0]+actor[2])/2), round((actor[1]+actor[3])/2)
                    details.append((tag,im.crop((cx-135,cy-140,cx+135,cy+90))))
            require(len(cameras)==4, "duplicate camera "+tag)
        sheet.save(result/f"S{level:02}.jpg",quality=95)
    if details:
        crops = Image.new("RGB",(1080,250*math.ceil(len(details)/4)),"#132027")
        caption = ImageDraw.Draw(crops)
        for i,(tag,crop) in enumerate(details):
            x,y = (i%4)*270,(i//4)*250
            crops.paste(crop,(x,y+20))
            caption.text((x+5,y+2),tag)
        crops.save(result/"inspect.png")
    for name,header,items in [("bounds","tag,label,other,gap_px",checks),
                              ("overlap","tag,label,other,gap_px",flags),
                              ("guides","tag,line,other",guides)]:
        with (result/(name+".csv")).open("w",encoding="utf-8-sig",newline="") as f:
            writer = csv.writer(f)
            writer.writerow(header.split(","))
            writer.writerows(items)
    print(len(rows),"frames",sum(len(r["labels"]) for r in data),"labels",
          sum(len(r["lines"]) for r in data),"guides",len(flags),"box and",len(guides),"line candidates")
    if details:
        print("Review actor crops:", [tag for tag,_ in details])
    require(not flags, "review label overlaps against PNGs")


if __name__ == "__main__":
    analyze(Path(sys.argv[1]))
