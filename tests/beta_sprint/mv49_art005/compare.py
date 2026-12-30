from pathlib import Path
from PIL import Image,ImageDraw,ImageStat
import numpy as np
import hashlib,json,sys

a,b=map(Path,sys.argv[1:])
gl,fp='gl_compatibility','forward_plus'
def rgb(folder,method,tag):
    im=Image.open(folder/method/(tag+'.png')).convert('RGB')
    assert im.size==(1280,900)
    return im
def digest(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()
shader=Path('game/levels/mutsumi/spatial_chapter/visuals/world_atmosphere.gdshader')
stats={}
for d in [a,b]:
    rec=json.loads((d/'receipt.json').read_text())
    assert rec['probe_sha256']==digest(Path(__file__).with_name('audit.gd'))
    assert rec['shader_sha256']==digest(d/'project'/shader)
    assert 'ERROR' not in (d/'import.log').read_text(encoding='utf8')
    for method in [gl,fp]:
        log=(d/method/'run.log').read_text(encoding='utf8')
        assert 'AUDIT_DONE' in log and 'ERROR' not in log and 'WARNING' not in log
        assert len(list((d/method).glob('*.png')))==17
assert digest(shader)==digest(b/'project'/shader)
for f in (a/fp).glob('*.png'):
    assert np.array_equal(np.asarray(rgb(a,fp,f.stem)),np.asarray(rgb(b,fp,f.stem))),f.name
for tag in ['menu0','menu1','linear_probe']:
    assert np.array_equal(np.asarray(rgb(a,gl,tag)),np.asarray(rgb(b,gl,tag)))
stats['identical_forward_plus']=17
linear=np.array([.075,.18,.39,.66])
for method in [gl,fp]:
    values=np.array([rgb(a,method,'linear_probe').getpixel((x,60))[0] for x in [430,580,700,855]])
    stats[method]=values.tolist()
    assert abs(values-255*(linear if method==gl else 1.055*linear**(1/2.4)-.055)).max()<5
tags=['S01_start','S01_step2','S05_start','S05_step5']
board=Image.new('RGB',(1440,1440),'#132332')
detail=Image.new('RGB',(600,600),'#132332')
for i,(tag,x,y) in enumerate(zip(tags,[687,700,735,819],[530,529,540,332])):
    regions=[]
    gray=[]
    patches=[]
    for j,(d,m,label) in enumerate([(a,gl,'GL original'),(b,gl,'GL corrected'),(a,fp,'D3D12 reference')]):
        im=rgb(d,m,tag)
        board.paste(im.resize((480,338)),(j*480,i*360+22))
        ImageDraw.Draw(board).text((j*480+8,i*360+3),tag+'   /   '+label)
        detail.paste(im.crop((x-100,y-75,x+100,y+75)),(j*200,i*150))
        u,v=[(697,530),(700,529),(735,540),(793,340)][i]
        patches.append(np.asarray(im.crop((u-18,v-18,u+18,v+18))))
        regions.append(np.asarray(im.crop((400,40,900,110)),float))
        gray.append(round(ImageStat.Stat(im.crop((300,40,900,110)).convert('L')).mean[0],2))
    old,new,ref=regions
    mae=lambda z:round(float(abs(z-ref).mean()),3)
    stats[tag]=dict(gray=gray,mae_before=mae(old),mae_after=mae(new),gl_patch_changed=int(np.any(patches[0]!=patches[1],axis=2).sum()))
    assert np.array_equal(patches[0][4:-4,4:-4],patches[1][4:-4,4:-4]) and mae(new)<1 and mae(old)>60
print(stats)
board.save(b/'review.png')
detail.save(b/'mechanisms.png')
(b/'metrics.json').write_text(json.dumps(stats,indent=2))
