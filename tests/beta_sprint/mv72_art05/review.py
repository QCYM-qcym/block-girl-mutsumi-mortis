from PIL import Image, ImageDraw, ImageChops, ImageStat
from pathlib import Path
import sys
root=Path(sys.argv[1])
board=Image.new("RGB",(960,960),"#253642")
draw=ImageDraw.Draw(board)
for i,(x,y) in enumerate([(142,380),(593,518),(816,401),(484,232),(260,524),(252,273),(216,382),(142,369)]):
    key=f"L01_{i}" if i<4 else f"L0{i-2}_0"
    box=(x-55,y-74,x+55,y+74)
    for method in ["gl_compatibility","forward_plus"]:
        a,b=[Image.open(root/method/f"{key}_{stage}.png").convert("RGB").crop(box) for stage in ("before","after")]
        print(key,method,[sum(min(rgb)>=250 for rgb in im.get_flattened_data()) for im in [a,b]],ImageStat.Stat(ImageChops.difference(a,b)).mean)
        if method=="gl_compatibility":
            for j,im in enumerate([a,b]):
                left=(i%2)*480+j*240
                top=(i//2)*240
                draw.text((left+4,top+3), key+("   before" if not j else "   after"))
                board.paste(im.resize((160,215)),(left+30,top+20))
board.save(root/"review.png")
