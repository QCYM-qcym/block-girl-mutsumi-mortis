from pathlib import Path
from PIL import Image,ImageDraw
import numpy as np
import sys,csv
out=Path(sys.argv[1])
folders=[out/k for k in ('gl_compatibility','forward_plus')]
def rows(f):
    return [line.split()[1:] for line in (f/'960x720.log').read_text().splitlines() if line.startswith('PAIR ')]
a,b=map(rows,folders)
assert len(a)==40 and a==b
stats=[]
for w in '01':
    board=Image.new('RGB',(1280,1250),'#162936')
    draw=ImageDraw.Draw(board)
    for tag,x,y,g,h,size,phase in a:
        if tag[4]!=w: continue
        images=[Image.open(f/(tag+'.png')).convert('RGB') for f in folders]
        for i,im in enumerate(images):
            u,v=int(tag[-1])*320+i*160,(int(tag[2])-1)*250
            draw.text((u+4,v+2),tag+('  D3D12' if i else '  GL'))
            for j,(cx,cy) in enumerate([(int(x),int(y)),(int(g),int(h))]):
                r=round((520 if not j else 960)/float(size))
                board.paste(im.crop((cx-r,cy-r,cx+r,cy+r)).resize((114,114)),(u+22,v+19+j*115))
        for key,cx,cy,r in [('actor',int(x),int(y),round(190/float(size))),('exit',int(g),int(h),round(580/float(size))),('sky',600,40,24),('water',80,606,24)]:
            patches=[np.asarray(im.crop((cx-r,cy-r,cx+r,cy+r)),dtype=float) for im in images]
            delta=patches[0]-patches[1]
            values=[abs(delta).mean(),*(delta.mean(axis=(0,1))),*[100*(p.min(axis=2)>=250).mean() for p in patches]]
            stats.append([tag,key,*np.round(values,2)])
    board.save(out/('world'+w+'.png'))
with (out/'regions.csv').open('w',newline='') as f:
    writer=csv.writer(f)
    writer.writerow(['tag','region','MAE','R_GL-D3D','G_GL-D3D','B_GL-D3D','white_GL_pct','white_D3D_pct'])
    writer.writerows(stats)
for key in ('actor','exit','sky','water'):
    sub=[r for r in stats if r[1]==key]
    print(key,'mean',np.mean([r[2:] for r in sub],axis=0).round(2),'max MAE',max(sub,key=lambda r:r[2]))
for w in '01':
    board=Image.new('RGB',(960,1900),'#162936')
    draw=ImageDraw.Draw(board)
    for j in range(5):
        tag=f'L0{j+1}_{w}_{(3,0,2,1,0)[j]}'
        for i,f in enumerate(folders):
            draw.text((480*i+8,j*380+2),tag+('  D3D12' if i else '  GL'))
            board.paste(Image.open(f/(tag+'.png')).resize((480,360)),(480*i,j*380+20))
    board.save(out/f'scenes{w}.png')
