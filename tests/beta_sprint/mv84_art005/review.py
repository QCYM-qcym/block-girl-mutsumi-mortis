"""Read-only comparison of stage23 with a repeat and a cast-shadow control."""
import csv
import json
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageChops

old = Path("E:/godot/qa/mv83-art005-stage23")
out = Path(sys.argv[1]).resolve()
assert out.parent == old.parent and out.name.startswith("mv84-art005-")
assert (out / "protected.json").exists()
assert json.loads((out/"receipt.json").read_text())["camera"] == json.loads((old/"receipt.json").read_text())["camera"]
rows = list(csv.DictReader((old/"frames.csv").open()))
assert len(rows)==160
pairs, points, sequence = [], [], []
summary = {}
board = Image.new("RGB",(960,720),"#15202b")
pen = ImageDraw.Draw(board)


def read(folder, tag):
    with Image.open(folder/(tag+".png")) as img:
        return img.convert("RGB")


def diff(a,b):
    assert a.size == b.size
    delta = ImageChops.difference(a,b)
    box = delta.getbbox()
    if box is None:
        return 0,0
    arr = np.asarray(delta.crop(box))
    return int(np.any(arr,axis=2).sum()),int(arr.max())


def metadata(folder):
    lines = (folder/"run.log").read_text(encoding="utf8").splitlines()
    frames = [json.loads(s[6:]) for s in lines if s.startswith("FRAME ")]
    assert len(frames)==80 and "AUDIT_DONE 80" in lines
    assert all(r["actual"]==r["world"] and all(r[k] for k in ("eye_ready","reduced","root_ok","viewport_ok")) for r in frames)
    return {r["tag"]:r["mount"] for r in frames}


for index,api in enumerate(("forward_plus","gl_compatibility")):
    paths = [old/api, out/(api+"_native"), out/(api+"_shadow_off")]
    mounts = metadata(paths[1])
    assert mounts==metadata(paths[2])
    refs = {}
    for row in rows:
        if row["api"]!=api or row["frame"]!="12":
            continue
        t = row["tag"]
        first = t[:-2]+"01"
        ref = refs.setdefault((row["width"],row["height"],row["world"]),t)
        assert mounts[t]==mounts[first]==mounts[ref]
        record = dict(api=api,tag=t,ref=ref)
        images = []
        for key,path in zip(("stage23","repeat","off"),paths):
            a,b = read(path,first),read(path,t)
            assert b.size==(int(row["width"]),int(row["height"]))
            c = read(path,ref) if t!=ref else b
            record[key+"_pair"],record[key+"_peak"] = diff(a,b)
            record[key+"_lap"],record[key+"_lap_peak"] = diff(b,c)
            images.append((a,b,c))
        assert record["stage23_pair"]==int(row["pair_changed"]) and record["stage23_lap"]==int(row["changed"])
        record["repeat_vs_old"],record["repeat_peak_vs_old"] = diff(images[0][1],images[1][1])
        record["shadow_area"],_ = diff(images[1][1],images[2][1])
        pairs.append(record)
        if row["width"]=="1920" and row["height"]=="1080":
            for n in range(2,12):
                tag=t[:-2]+f"{n:02}"
                count,peak=diff(read(paths[1],tag),images[1][1])
                sequence.append(dict(api=api,tag=tag,changed_vs_12=count,peak=peak))
        if record["stage23_lap"]:
            _,b,c=images[0]
            for y,x in np.argwhere(np.any(np.asarray(b)!=np.asarray(c),axis=2)):
                p=int(x),int(y)
                rgb=[img.getpixel(p) for triple in images for img in triple]
                points.append(dict(api=api,tag=t,x=p[0],y=p[1],stage23_ref=rgb[2],stage23_first=rgb[0],
                    stage23_last=rgb[1],repeat_ref=rgb[5],repeat_last=rgb[4],off_ref=rgb[8],off_last=rgb[7],
                    shadow_changes_pixel=int(rgb[4]!=rgb[7] or rgb[5]!=rgb[8]),off_lap_changed=int(rgb[7]!=rgb[8])))
        if t=="1_1920x1080_1_resize_12":
            a,b,c=images[0]
            y=360*index
            pen.text((10,y+5),api+"    stage23    1920x1080    Inner    RGB    (1649,470)",fill="white")
            board.paste(b.resize((480,270),Image.Resampling.LANCZOS),(0,y+48))
            for i,(img,label) in enumerate(((c,"lap 0 / 12"),(a,"lap 1 / 01"),(b,"lap 1 / 12"))):
                x=484+i*158
                pen.text((x,y+24),label,fill="white")
                board.paste(img.crop((1573,395,1725,565)),(x,y+46))
                board.paste(img.crop((1640,463,1659,478)).resize((152,120),Image.Resampling.NEAREST),(x,y+222))
    section=[r for r in pairs if r["api"]==api]
    assert len(section)==40
    summary[api]={key:[sum(r[key] for r in section),max(r[key] for r in section)] for key in record if key not in ("api","tag","ref")}
    summary[api]["mid_max"]=max(r["changed_vs_12"] for r in sequence if r["api"]==api)
    summary[api]["lap_events"]=sum(r["stage23_lap"]>0 for r in section)
    for key in ("shadow_changes_pixel","off_lap_changed"):
        summary[api][key]=sum(r[key] for r in points if r["api"]==api)

for name,data in (("pairs",pairs),("points",points),("intermediate",sequence)):
    with (out/(name+".csv")).open("w",newline="") as f:
        writer=csv.DictWriter(f,fieldnames=data[0])
        writer.writeheader()
        writer.writerows(data)
board.save(out/"review.png")
print(json.dumps(summary,indent=2))
(out/"summary.json").write_text(json.dumps(summary,indent=2))
if any(s["mid_max"] or any(s[k][1] for k in ("stage23_pair","repeat_pair","off_pair")) for s in summary.values()):
    sys.exit(1)
