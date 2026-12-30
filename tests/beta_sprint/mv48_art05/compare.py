"""Compare existing PNG captures, with no edits to the source frames."""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageStat

out = Path(sys.argv[1])
tags = ["menu0","menu1","S01_start","S01_step2","S05_start","S05_step5","S05_step7","S05_result"]
tags.extend(["L01_start","L01_inner","L04_start","L04_inner"])
sheet = Image.new("RGB",(960,len(tags)*359),"#19232a")
draw = ImageDraw.Draw(sheet)
for col,method in enumerate(["gl_compatibility","forward_plus"]):
    folder = out / method
    log = (folder / "run.log").read_text(encoding="utf8")
    assert "AUDIT_DONE" in log and "ERROR" not in log and "WARNING" not in log
    assert len(list(folder.glob("*.png"))) == 19
    for i,tag in enumerate(tags):
        im = Image.open(folder / (tag+".png")).convert("RGB")
        assert im.size == (1280,900)
        if tag.startswith("menu"):
            regions = [(620,15,1100,85),(700,240,960,420),(785,590,855,660)]
        else:
            regions = [(300,40,900,110)]
        print(method,tag,[round(ImageStat.Stat(im.crop(box).convert("L")).mean[0],1) for box in regions])
        draw.text((col*480+6,i*359+3),method+" / "+tag)
        sheet.paste(im.resize((480,338)),(col*480,i*359+21))
sheet.save(out / "review.png")
