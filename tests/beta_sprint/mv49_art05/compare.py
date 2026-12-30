from pathlib import Path
import sys
from PIL import Image, ImageStat
before,after=map(Path,sys.argv[1:])
board=Image.new("RGB",(1200,1800))
y=0
for width,height in [(960,720),(1280,900),(1920,1080)]:
    for layer in range(2):
        name=f"{width}_{layer}.png"
        frames=[Image.open(root/method/name).convert("RGBA") for method in ("gl_compatibility","forward_plus") for root in (before,after)]
        assert all(im.size==(width,height) for im in frames)
        assert frames[2].tobytes()==frames[3].tobytes(),name
        def patch(im,a,b,c,d):
            return im.crop((int(width*a),int(height*b),int(width*c),int(height*d)))
        for box in [(.55,.17,.76,.215),(.55,.49,.76,.66),(.52,.82,.76,.89)]:
            assert patch(frames[0],*box).tobytes()==patch(frames[1],*box).tobytes(),(name,box)
        def mean(im,box):
            return round(ImageStat.Stat(patch(im,*box).convert("L")).mean[0],1)
        print(name,"D3D12 exact, GL actor patches exact, sky/hat or crown",[(mean(im,(.5,.02,.84,.09)),mean(im,(.55,.17,.76,.215))) for im in frames[:3]])
        h=round(400*height/width)
        for i,im in enumerate(frames[:3]):
            board.paste(im.resize((400,h)),(400*i,y))
        y+=h
board.crop((0,0,1200,y)).save(after/"comparison.png")
