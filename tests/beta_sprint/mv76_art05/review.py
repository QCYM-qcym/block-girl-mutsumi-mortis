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

from statistics import median, quantiles
for method in ('gl_compatibility','forward_plus'):
    for p in sorted((b/method).glob('*_times.csv')):
        with p.open() as f:
            data=list(csv.DictReader(f))
        print(method,p.name)
        for i in ('0','1'):
            v=[int(r['us']) for r in data if r['variant']==i]
            assert len(v)==240
            print(i,median(v),quantiles(v,n=100)[94])
    for p in sorted((b/method).glob('???_?.png')):
        d=ImageChops.difference(Image.open(p).convert('RGB'),Image.open(a/method/p.name).convert('RGB'))
        # 2% oversized quad, UV y=.55, .70, .95
        for uv in (.55,.7,.95):
            y=round((uv*1.02-.01)*720)
            peak=max(hi for lo,hi in d.crop((0,y-1,960,y+1)).getextrema())
            if peak>1: print('edge',p,uv,peak)
    for p in sorted((b/method).glob('???_normal.png')):
        moving=p.with_name(p.name.replace('normal','moving'))
        diff=ImageChops.difference(Image.open(p).convert('RGB'),Image.open(moving).convert('RGB'))
        assert diff.crop((805,580,950,651)).getbbox(), p
    shifts=Image.new('RGB',(960,1080))
    for j,name in enumerate(['L05_shift1','L05_shift0','S01_inner']):
        for i,folder in enumerate([a,b]):
            img=Image.open(folder/method/(name+'.png'))
            shifts.paste(img.resize((480,360)),(480*i,360*j))
    shifts.save(b/(method+'_shift.png'))
