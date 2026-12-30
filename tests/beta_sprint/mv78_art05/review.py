from pathlib import Path
from PIL import Image, ImageDraw, ImageChops
import sys
for renderer in ("gl_compatibility","forward_plus"):
    folder=Path(sys.argv[1])/renderer
    board=Image.new("RGB",(1200,840),"#162936")
    draw=ImageDraw.Draw(board)
    rows=[l.split() for l in (folder/"960x720.log").read_text().splitlines() if l.startswith("GEM ")]
    for _,tag,x,y,visible in rows:
        x,y=int(x),int(y)
        i,j=int(tag[-1]),int(tag[2])-1
        u,v=i*300,j*168
        draw.text((u+5,v+2),f"{tag}   original                 trial")
        pics=[]
        for k,label in enumerate(("old","test")):
            im=Image.open(folder/f"{tag}_{label}.png").convert("RGB")
            board.paste(im.crop((x-74,y-67,x+74,y+81)),(u+149*k,v+18))
            pics.append(im)
        diff=ImageChops.difference(*pics)
        box=diff.getbbox()
        if box is None or box[0]<x-24 or box[2]>x+24 or box[1]<y-40 or box[3]>y+40:
            raise AssertionError((renderer,tag,visible,box))
    board.save(folder/"board.png")
    assert len(rows)==20
