"""Native-size label strips for both backends, sampled once per unique text and layer."""
from pathlib import Path
import sys
from PIL import Image, ImageDraw
from run import read

root = Path(sys.argv[1])
for width in (900,1280,1920):
    images = {}
    for mode in ("forward_plus","gl_compatibility"):
        folder = root/mode/"capture"
        for row in read(folder/"shots.json")["rows"]:
            tag = row["tag"]
            if not tag.startswith(str(width)+"_"): continue
            for key,box in row["labels"].items():
                ident = (key.split("/")[-1],row["state"]["player"]["location"]["layer"])
                pair = images.setdefault(ident,{})
                if mode in pair: continue
                l,t,r,b = map(round,box)
                with Image.open(folder/(tag+".png")) as im:
                    pair[mode]=(tag,im.crop((l-6,t-6,r+6,b+6)))
    sheet = Image.new("RGB",(960,130*len(images)),"#162132")
    draw = ImageDraw.Draw(sheet)
    for i,pair in enumerate(images.values()):
        for j,mode in enumerate(("forward_plus","gl_compatibility")):
            tag,im = pair[mode]
            draw.text((480*j+4,i*130),mode+" "+tag)
            sheet.paste(im,(480*j+4,i*130+19))
    sheet.save(root/f"labels_{width}.png")
