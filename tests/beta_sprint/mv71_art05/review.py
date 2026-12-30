from PIL import Image, ImageDraw, ImageChops, ImageStat
from pathlib import Path
import sys

root = Path(sys.argv[1])
for level in ("L01","L05"):
    sheet = Image.new("RGB",(1120,1040),"#243239")
    draw = ImageDraw.Draw(sheet)
    for i,(x,y) in enumerate([(680,350),(460,135),(0,151),(215,380)]):
        for j,state in enumerate(("closed","pressed")):
            name = f"{level}_{state}{i}"
            for k,stage in enumerate(("before","after")):
                img = Image.open(root/"gl_compatibility"/f"{name}_{stage}.png").convert("RGB")
                tile = img.crop((x,y,x+280,y+240))
                offset = 260*(2*j+k)
                sheet.paste(tile,(280*i,offset+20))
                draw.text((280*i+4,offset+2),f"{name} {stage}")
                print(name,stage,sum(min(rgb)>=250 for rgb in tile.get_flattened_data()))
            if (root/"forward_plus"/f"{name}_after.png").exists():
                a,b=[Image.open(root/"forward_plus"/f"{name}_{s}.png").convert("RGB") for s in ("before","after")]
                print("Forward+ mean absolute RGB difference",sum(ImageStat.Stat(ImageChops.difference(a,b).crop((x,y,x+280,y+240))).mean)/3)
    sheet.save(root/f"{level}.png")
