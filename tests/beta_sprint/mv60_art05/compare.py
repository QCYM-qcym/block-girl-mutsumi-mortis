"""Inspect matching menu frames from two isolated runs. Requires Pillow."""
from pathlib import Path
from PIL import Image, ImageDraw
import sys

before, after = map(Path,sys.argv[1:])
board = Image.new("RGB",(1440,1900),"#182635")
draw = ImageDraw.Draw(board)
y = 0
for w,h in [(960,720),(1280,900),(1920,1080)]:
    for layer in range(2):
        name = f"{w}_{layer}.png"
        for i,method in enumerate(("gl_compatibility","forward_plus")):
            old, new = [Image.open(folder/method/name).convert("RGB") for folder in (before,after)]
            assert old.size == new.size == (w,h)
            for a,b,c,d in [(.55,.17,.76,.215),(.55,.49,.76,.66),(.52,.82,.76,.89)]:
                box = (int(w*a),int(h*b),int(w*c),int(h*d))
                assert old.crop(box).tobytes()==new.crop(box).tobytes(), (name,method)
            for j,frame in enumerate((old,new)):
                x = (2*i+j)*360
                draw.text((x+4,y+2),f"{method} / {w} / "+("new" if j else "old"))
                board.paste(frame.resize((360,round(360*h/w))),(x,y+20))
            sky = new.crop((int(.2*w),0,int(.43*w),int(.28*h)))
            print(method,name,"sky RGB extrema",sky.getextrema())
        y += round(360*h/w)+20
board.crop((0,0,1440,y)).save(after/"review.png")
