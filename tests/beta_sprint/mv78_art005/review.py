import sys,csv
from pathlib import Path
from PIL import Image, ImageDraw
import numpy as np
d=Path(sys.argv[1])
gl=d/'gl_compatibility'
dx=d/'forward_plus'
def load(api,tag,mode):
    return Image.open(api/(tag+'_'+mode+'.png')).convert('RGB')
def arr(api,tag,mode):
    return np.asarray(load(api,tag,mode),np.int16)
def mask(api,tag):
    a=arr(api,tag,'mask')
    return (a[:,:,0]>245)&(a[:,:,1]<5)&(a[:,:,2]>245)
def board(size,pose):
    out=Image.new('RGB',(1440,768),'#142433')
    for i in range(2):
        tag=f'{size}_{i}_{pose}'
        y,x=np.where(mask(gl,tag))
        s=max(x.max()-x.min()+36,y.max()-y.min()+36)
        u,v=(x.min()+x.max()-s)//2,(y.min()+y.max()-s)//2
        for j,(api,k) in enumerate([(dx,'base'),(gl,'base'),(gl,'C'),(gl,'D')]):
            im=load(api,tag,k)
            out.paste(im.crop((u,v,u+s,v+s)).resize((360,360),Image.Resampling.LANCZOS),(360*j,384*i+24))
            ImageDraw.Draw(out).text((360*j+6,384*i+5),tag+'  '+['D3D12','GL original','GL C','GL D'][j],fill='#f4fffd')
    out.save(d/f'{size}_{pose}.png')
board(960,'idle')
if len(sys.argv)>2: sys.exit()
for size,pose in [(900,'lean'),(960,'turn'),(1920,'idle')]: board(size,pose)
def poses(folder):
    return [l for l in (folder/'run.log').read_text(encoding='utf8').splitlines() if l.startswith('POSE ')]
assert poses(gl)==poses(dx) and len(poses(dx))==14
rows=[]
clipped=white=0
for p in sorted(dx.glob('*_base.png')):
    tag=p.stem[:-5]
    ref=arr(dx,tag,'base')
    for variant in ('A','B','C','D','restore'):
        assert np.array_equal(ref,arr(dx,tag,variant)),(tag,variant)
    old=arr(gl,tag,'base')
    assert np.array_equal(old,arr(gl,tag,'restore'))
    m=mask(gl,tag)
    common=m&mask(dx,tag)
    y,x=np.where(common)
    ends=y>np.quantile(y,.88)
    for mode in ['base','A','B','C','D']:
        a=arr(gl,tag,mode)
        if mode=="D":
            clipped+=int((a[m].max(1)==255).sum())
            white+=int((a[m].min(1)>245).sum())
            assert np.array_equal(a[~m],old[~m])
        err=abs(a[common]-ref[common]).mean()
        outside=np.any((a!=old),axis=2)&~m
        rows.append([tag,mode,common.sum(),err,outside.sum(),a[common].max(),*(a[common].mean(0)),*(a[common][ends].mean(0))])
        if tag.endswith('idle'): print(tag,mode,np.round(rows[-1][3:],1))
with (d/'metrics.csv').open('w',newline='') as f:
    w=csv.writer(f)
    w.writerow('pose mode n mae outside peak r g b lower_r lower_g lower_b'.split())
    w.writerows(rows)
assert len(rows)==70
for mode in ['base','A','B','C','D']:
    print(mode,np.mean([r[3] for r in rows if r[1]==mode]),max(r[4] for r in rows if r[1]==mode),max(r[5] for r in rows if r[1]==mode))

print('D any channel 255 / all channels >245',clipped,white)
