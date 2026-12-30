"""Verify real Shell A/B samples. The first argument is the main capture."""
import csv
import sys
from pathlib import Path

from PIL import Image, ImageDraw
from run import digest, read, require, PIN


def records(root, mode):
    meta = read(root/"manifest.json")
    info = meta["runs"][mode]
    base = root/mode/"capture"
    require(meta["passed"] and meta["engine"]==PIN and not info["errors"],mode)
    require(digest(base/"shots.json")==info["shots"] and digest(base/"run.log")==info["log"],mode)
    data = read(base/"shots.json")["rows"]
    for row in data:
        for suffix,sha in row["pics"].items():
            path = base/f"{row['tag']}_{row['name']}_{suffix}.png"
            require(digest(path)==sha,str(path))
    return data


def check(root, settings):
    require(read(root/"manifest.json")["head"]==read(settings/"manifest.json")["head"],"different versions")
    table = []
    expected = {f"{chapter}0{i}" for chapter in "LS" for i in range(1,6)}
    ref = {}
    for mode in ("normal","reduced"):
        reduced = mode=="reduced"
        data = records(root,mode)
        extra = records(settings,mode)
        require(len(data)==42 and len(extra)==3,"incomplete matrix")
        require([(r["tag"],r["name"]) for r in extra]==[("L04","restored"),("S05","restored"),("S03","shift")],"settings")
        for action,levels in [("turn",expected),("idle",expected),("fall",{"S04","S05"}),
                              ("shift",expected-{"S02","S04"})]:
            require({r["tag"] for r in data+extra if r["name"]==action}==levels,action)
        for row in data+extra:
            tag,action = row["tag"],row["name"]
            key = tag+"_"+action
            start,ss,pause = row["before"],row["samples"],row["paused"]
            end = ss[-1]
            require(len(ss)==62 and end["idle"] and not end["echo"],key)
            require(all(s["reduced"]==reduced for s in [start]+ss+pause),key+" route")
            if reduced:
                require(all(s["sky"]==start["sky"] and not s["echo"] for s in ss),key+" decoration")
            if action in ("turn","shift","fall"):
                point = ss[40 if action=="fall" and "phase" in start else 2]
                require(not point["idle"] and len(pause)==25 and all(s==point for s in pause),key+" pause")
                if action=="turn":
                    require(end["q"]!=start["q"] and end["camera"]!=start["camera"],key+" camera")
                elif action=="shift":
                    require(end["world"]!=start["world"],key+" world")
                    if tag.startswith("S"):
                        require((min(s["scale"] for s in ss)>.999)==reduced,key+" pulse")
                    elif "strength" in start:
                        require((max(s["strength"]["other"] for s in ss)==0)==reduced,key+" material")
                else:
                    require(end["location"]!=start["location"] and any(s["echo"] for s in ss)!=reduced,key+" fall")
                    if "phase" in start:
                        require(point["phase"]=="LANDING",key+" landing")
                    require((max(abs(s["scale"]-1) for s in ss)<.0001)==reduced,key+" deformation")
            if action in ("idle","restored"):
                require((row["pics"]["2"]==row["pics"]["60"])==reduced,key+" idle")
            final = {k:end[k] for k in ("q","camera","world","pose","location","orientation")}
            if key=="S03_shift":
                # Goal immediately suspends framing. Reduced mode skips the outgoing
                # board release. Report center/size separately, still verify basis.
                camera = final["camera"]
                print("S03 completion",mode,camera)
                require(all(s["camera"]==camera for s in ss[-20:]),key+" unsettled")
                final["camera"] = camera.split("O:")[0]
            require(final==ref.setdefault(key,final),key+" parity")
            table.append([mode,tag,action,sum(not s["idle"] for s in ss),len(pause),
                          sum(s["echo"] for s in ss),min(s["scale"] for s in ss),max(s["scale"] for s in ss),
                          end["sky"]-start["sky"]])
    dest = root/"analysis"
    dest.mkdir()
    with (dest/"summary.csv").open("w",newline="") as out:
        w = csv.writer(out)
        w.writerow("mode level action busy_samples pause_samples echo_samples min_scale max_scale sky_delta".split())
        w.writerows(table)
    sheet = Image.new("RGB",(960,5*384),"#142528")
    draw = ImageDraw.Draw(sheet)
    for y,name in enumerate(["L04_shift_12","S05_shift_2","S04_fall_40","S05_fall_40","S05_fall_pause"]):
        for x,mode in enumerate(("normal","reduced")):
            pic = Image.open(root/mode/"capture"/(name+".png"))
            sheet.paste(pic.resize((480,360),Image.Resampling.LANCZOS),(480*x,384*y+24))
            draw.text((480*x+6,384*y+4),mode+" "+name)
    sheet.save(dest/"review.jpg",quality=96)
    print(len(table),"rows",sum(1 for r in table if r[4]),"pause windows",len(ref),"paired endpoints")


if __name__=="__main__":
    check(*map(Path,sys.argv[1:]))
