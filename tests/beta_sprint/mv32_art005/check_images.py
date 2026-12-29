from pathlib import Path
import re, sys, json, hashlib
from PIL import Image, ImageChops
root = Path(sys.argv[1])
report = json.loads((root/"report.json").read_text())
receipt = json.loads((root/"receipt.json").read_text())
assert receipt["exit"] == 0 and not report["failures"]
assert "ERROR:" not in (root/"run.log").read_text()
assert hashlib.sha256(Path("game/levels/mutsumi/spatial_chapter/visuals/marker_layout.gd").read_bytes()).hexdigest() == receipt["sha256"]
captures = {item["label"]: Path(item["path"]) for item in report["captures"]}
assert len(captures) == 69
results = []
sheet = Image.new("RGB",(1080,6*320))
for i,(name,anchors,segments) in enumerate(report["records"]):
    img = Image.open(captures[name]).convert("RGB")
    w = int(name.split("_")[-1])
    assert img.size == (w,1080 if w==1920 else 720)
    if w==960:
        sheet.paste(img.crop((210,200,750,520)),(540*((i//3)%2),320*(i//6)))
    if segments=="[]":
        assert "rubik" in name and "reset" in name
        continue
    control = Image.open(captures[name+"_control"]).convert("RGB")
    diff = ImageChops.difference(img,control)
    coords = [float(n) for n in re.findall(r"[0-9.]+",segments)]
    assert len(coords)==8
    for x,y in [coords[2:4],coords[6:8]]:
        area = diff.crop((round(x)-4,round(y)-4,round(x)+5,round(y)+5))
        changed = sum(max(rgb)>40 for rgb in (area.getpixel((u,v)) for u in range(9) for v in range(9)))
        results.append([name,x,y,changed])
assert len(results)==66
(root/"endpoints.json").write_text(json.dumps(results,indent=1))
sheet.save(root/"matrix960.png")
print(len(results), min(r[-1] for r in results))
assert all(r[-1]>=12 for r in results)
