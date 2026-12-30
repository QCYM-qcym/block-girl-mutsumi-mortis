"""Validate completion evidence before reporting framing candidates."""
import csv
import sys
from pathlib import Path
from PIL import Image, ImageDraw
from run import PIN, digest, read, require


def load(root, mode, levels, steps):
    meta = read(root/"manifest.json")
    receipt = meta["runs"][mode]
    folder = root/mode/"capture"
    require(meta["engine"]==PIN and meta["passed"] and not receipt["errors"],mode)
    for file,key in [("run.log","log"),("shots.json","shots")]:
        require(digest(folder/file)==receipt[key],file)
    data = read(folder/"shots.json")
    goals = [x["id"] for x in data["goals"] if x["real_goal"]]
    require(len(set(goals))==levels and not data["failures"] and data["checks"]>0,mode)
    rows = data["rows"]
    require(len(rows)==levels*steps and len({r["key"] for r in rows})==len(rows),mode)
    print(mode,len(rows),data["checks"],"checks")
    for i,r in enumerate(rows):
        require(r["completed"]==goals[:i//steps+1] and r["disabled"],r["key"])
        w,h = r["window"]
        require(r["vp"]==[w,h] and r["container"]==[0,0,w,h],"viewport mapping")
        png = folder/(r["key"]+".png")
        require(digest(png)==r["sha"] and Image.open(png).size==(w,h),str(png))
        yield r,png


def analyze(main,extra):
    require(read(main/"inputs.json")==read(extra/"inputs.json"),"source drift")
    dest = main/"analysis"
    dest.mkdir()
    images = {}
    details = []
    for mode in ["wide","narrow","east","direct","mid"]:
        short = mode in ["direct","mid"]
        for r,png in load(extra if short else main,mode,10 if mode in ["wide","narrow"] else 3,3 if short else 6):
            key = mode+"/"+r["key"]
            images[key] = png
            w,h = r["window"]
            x,y,u,v = r["sheet"]
            for name,(l,t,a,b) in r["objects"].items():
                edge = min(l,t,w-a,h-b)
                panel = max(l-u,x-a,t-v,y-b)
                details.append([key,w,h,r["q"],name,edge,panel,r["shift"],r["zoom"],l,t,a,b])
    with (dest/"bounds.csv").open("w",newline="") as f:
        writer = csv.writer(f)
        writer.writerow("key width height quadrant object edge_px sheet_gap_px translation_px camera_size left top right bottom".split())
        writer.writerows(details)
    for group in ["actor","exit","road"]:
        items = [x for x in details if x[4].startswith(group)]
        for j in [5,6]:
            print(group,j,"min",min(items,key=lambda r:r[j])[:7],"hits",sorted({x[0] for x in items if x[j]<0}))
    def render(keys,cols,width,height,name):
        sheet = Image.new("RGB",(width*cols,(height+22)*((len(keys)+cols-1)//cols)),"#142833")
        draw = ImageDraw.Draw(sheet)
        for i,key in enumerate(keys):
            with Image.open(images[key]) as pic:
                pic.thumbnail((width,height),Image.Resampling.LANCZOS)
                x,y = i%cols*width,i//cols*(height+22)
                sheet.paste(pic,(x+(width-pic.width)//2,y+22))
                draw.text((x+6,y+2),key)
        sheet.save(dest/name,quality=96)
    render(["wide/L03_first","wide/L03_1280","wide/L03_960","wide/L03_900",
            "narrow/L03_first","direct/L03_900","mid/L03_first","east/L03_900","wide/L03_back"],
           3,420,328,"L03.jpg")
    for chapter in "LS":
        render([mode+"/"+chapter+f"0{i}_"+step for i in range(1,6)
                for mode,step in [("wide","first"),("wide","900"),("narrow","first"),("wide","back")]],
               4,300,234,chapter+".jpg")
    print(len(images),"screens",len(details),"boxes")


if __name__=="__main__":
    analyze(*map(Path,sys.argv[1:]))
