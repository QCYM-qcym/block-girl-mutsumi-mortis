"""Check the complete matrix and create two contact sheets. Requires Pillow."""
import csv
import math
import sys
from pathlib import Path
from PIL import Image, ImageDraw
from run import digest, read, require, PIN


def distance(a, b):
    x, y, r, d = a
    l, t, u, v = b
    return max(x-u, l-r, y-v, t-d)


def analyze(root):
    meta = read(root/"manifest.json")
    require(meta["passed"] and meta["engine"] == PIN, "capture failed")
    folder = root/"forward_plus"/"capture"
    receipt = folder/"shots.json"
    run = meta["runs"]["forward_plus"]
    require(digest(receipt) == run["shots"] and digest(folder/"run.log") == run["log"], "receipt drift")
    data = read(receipt)
    rows = {r["tag"]: r for r in data["rows"]}
    require(len(rows) == len(data["rows"]) == 80, "matrix incomplete")
    result = root/"analysis"
    result.mkdir()
    checks = []
    for w,h in [(900,700),(960,720)]:
        sheet = Image.new("RGB",(8*200,5*180),"#132027")
        draw = ImageDraw.Draw(sheet)
        for level in range(1,6):
            for world in range(2):
                cameras = set()
                for view in range(4):
                    tag = f"{w}x{h}_mutsumi_l0{level}_w{world}_v{view}"
                    row = rows[tag]
                    cameras.add(row["camera"])
                    png = folder/(tag+".png")
                    require(digest(png)==row["sha256"], tag)
                    im = Image.open(png).convert("RGB")
                    require(im.size==(w,h) and row["area"]==[w,h], tag)
                    x,y = (4*world+view)*200,(level-1)*180
                    im.thumbnail((200,156))
                    sheet.paste(im,(x,y+20))
                    draw.text((x+5,y+2),tag.split("mutsumi_")[1])
                    expected = {"actor"}
                    if not world or level not in (2,4):
                        expected.add("exit")
                    if level in (1,5):
                        expected.add("gate")
                    if level in (3,4,5):
                        expected.update(["ConnectionEndpoint0","ConnectionEndpoint1"])
                    require(expected <= row["objects"].keys(), tag+" missing object")
                    panels = row["panels"]
                    require({"header","pause","footer"} <= panels.keys(), tag+" missing panel")
                    for name,rect in row["objects"].items():
                        # Line capture includes 5px. Allow another 3 for the 6.5px tip and AA.
                        pad = 3 if name.startswith("line") else 0
                        l,t,r,b = rect
                        require(all(map(math.isfinite,rect)) and l<r and t<b, tag)
                        edge = min(l,t,w-r,h-b)-pad
                        gap,panel = min((distance(rect,p)-pad,k) for k,p in panels.items())
                        checks.append((tag,name,edge,gap,panel,min(edge,gap)<0))
                require(len(cameras)==4, "duplicate camera "+tag)
        sheet.save(result/f"{w}.jpg",quality=95)
    with (result/"bounds.csv").open("w",newline="") as f:
        writer = csv.writer(f)
        writer.writerow(["tag","object","edge_px","panel_px","nearest_panel","review"])
        writer.writerows(checks)
    for idx in (2,3):
        print("closest",min(checks,key=lambda item:item[idx]))
    print(len(rows),"frames",len(checks),"objects")
    require(not any(c[-1] for c in checks), "review bounds.csv")


if __name__ == "__main__":
    analyze(Path(sys.argv[1]))
