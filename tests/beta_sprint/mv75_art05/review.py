from pathlib import Path
from PIL import Image,ImageChops,ImageDraw
import sys,csv
a,b=map(Path,sys.argv[1:])
with (b/'still.csv').open('w',newline='') as f:
 w=csv.writer(f)
 w.writerow(['renderer','file','original_motion','candidate_motion','middle_changed'])
 for method in ['gl_compatibility','forward_plus']:
    board=Image.new("RGB",(1280,2000),"#162936")
    draw=ImageDraw.Draw(board)
    for p in sorted((a/method).glob('???_?.png')):
        old,new=[Image.open(root/method/p.name).convert('RGB') for root in (a,b)]
        strip=(0,404,960,496)
        change=ImageChops.difference(old,new).crop(strip).getbbox()
        motion=[]
        for root,img in zip([a,b],[old,new]):
            still=Image.open(root/method/(p.stem+'_still.png')).convert('RGB')
            d=ImageChops.difference(img,still)
            motion.append(any(d.crop(box).getbbox() for box in [(580,15,770,100),(10,580,160,651),(805,580,950,651)]))
        w.writerow([method,p.name,*motion,change])
        if any(motion) or change: print(method,p.name,motion,change)
    for j,name in enumerate(['L01_0','L03_1','S01_0','S05_0']):
        for i,folder in enumerate((a,b)):
            img=Image.open(folder/method/(name+'.png'))
            x,y=640*i,500*j
            draw.text((x+8,y+2),name+(' / original' if not i else ' / candidate'))
            board.paste(img.resize((640,480)),(x,y+20))
    board.save(b/(method+'.png'))

detail=Image.new('RGB',(960,600),'#233643')
for j,name in enumerate(['L02_0','L03_1','S01_0']):
    for i,folder in enumerate([a,b]):
        img=Image.open(folder/'forward_plus'/(name+'.png'))
        detail.paste(img.crop((480,506,960,666)),(480*i,200*j+25))
        ImageDraw.Draw(detail).text((480*i+6,200*j+4),name+(' / candidate' if i else ' / original'))
detail.save(b/'water.png')
