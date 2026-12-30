import sys,json,hashlib
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
base,out=map(Path,sys.argv[1:])
def poses(d):
    log=(d/'run.log').read_text(encoding='utf8')
    assert not any(k in log for k in ('ERROR:','WARNING:','FAIL:'))
    return {tag:v for tag,*v in (json.loads(l[5:]) for l in log.splitlines() if l.startswith('POSE '))}
for method in ('forward_plus','gl_compatibility'):
    old=base/method
    new=out/method
    assert 'AUDIT_DONE' in (new/'run.log').read_text()
    before=poses(old)
    after=poses(new)
    assert len(before)==39 and before==after
    stats={}
    sheet=Image.new('RGB',(960,900),'#152637')
    labels=['L01_start','L01_large','L01_angle1','L01_roll','L01_land','L01_cue','L01_shift','L01_inner','L03_cross','L04_start','L04_roll','L04_inner']
    for tag,row in after.items():
        assert row==before[tag],tag
        x,y=map(round,row[2])
        pair=[Image.open(d/(tag+'.png')).convert('RGB') for d in [old,new]]
        a,b=[np.asarray(im,dtype=np.int16) for im in pair]
        delta=a-b
        hits=np.any(abs(delta)>2,axis=2)
        ys,xs=np.where(hits)
        stats[tag]=[int(hits.sum()),int(delta.max()),int(delta.min()),int(max(abs(xs-x),default=0)),int(max(abs(ys-y),default=0))]
        if tag in labels:
            i=labels.index(tag)
            for j,im in enumerate(pair):
                u,v=i%3*320+j*160,i//3*225
                sheet.paste(im.crop((x-80,y-140,x+80,y+60)),(u,v+25))
                ImageDraw.Draw(sheet).text((u+5,v+5),tag+(' old' if not j else ' new'),fill='#b3e0de')
    assert all(v[0]==0 for tag,v in stats.items() if tag.endswith('_shift'))
    assert all(v[0]>0 for tag,v in stats.items() if tag.endswith(('_roll','_start')))
    print(method,len(stats),stats['L01_start'],stats['L01_roll'])
    print('max extent',max(r[3] for r in stats.values()),max(r[4] for r in stats.values()),'min diff',min(r[2] for r in stats.values()))
    sheet.save(out/(method+'.png'))
    (out/(method+'.json')).write_text(json.dumps(stats,indent=2))

receipt=json.loads((out/'receipt.json').read_text())
assert receipt['module_sha256']==hashlib.sha256(Path('game/levels/mutsumi/batch_01/levels_3d/contact_shadow.gd').read_bytes()).hexdigest()
assert receipt['probe_sha256']==hashlib.sha256(Path(__file__).with_name('audit.gd').read_bytes()).hexdigest()
assert json.loads((base/'receipt.json').read_text())['module_sha256'] is None
zoom=Image.new('RGB',(1120,3*192),'#142734')
for j,method in enumerate(('forward_plus','gl_compatibility')):
    for i,tag in enumerate(('L01_start','L01_roll','L01_land')):
        x,y=map(round,poses(out/method)[tag][2])
        for n,folder in enumerate((base,out)):
            with Image.open(folder/method/(tag+'.png')) as im:
                zoom.paste(im.crop((x-70,y-50,x+70,y+46)).resize((280,192),Image.Resampling.NEAREST),((2*j+n)*280,i*192))
zoom.save(out/'contact.png')
