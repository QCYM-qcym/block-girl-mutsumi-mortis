from pathlib import Path
from PIL import Image, ImageDraw
import numpy as np
import sys,json,hashlib

base, out = map(Path,sys.argv[1:])
def roads(d):
    log=(d/'run.log').read_text(encoding='utf8')
    assert 'ERROR:' not in log and 'WARNING:' not in log and 'AUDIT_DONE' in log
    return [json.loads(line[5:]) for line in log.splitlines() if line.startswith('ROAD ')]
def read(d,tag):
    return Image.open(d/(tag+'.png')).convert('RGB')
def median(d,tag,box):
    return np.median(np.array(read(d,tag).crop(box)),axis=(0,1)).tolist()
def summary(d):
    print(d.name)
    for tag,box in [('L04_start',(382,343,410,360)),('S05_start',(458,445,502,467)),('S05_start',(496,496,516,520)),('S05_start',(445,496,465,520)),('S05_inner_view1',(318,250,332,260))]:
        print(tag,median(d,tag,box))
    assert len(list(d.glob('*.png')))==40
    return roads(d)
for method in ['forward_plus','gl_compatibility']:
    d=out/method
    assert (d/'S05_step8.png').exists()
    rows=summary(d)
    for tag in ['L04_start','S05_start']:
        for path in [base/method,d]:
            box=(382,343,410,360) if tag=='L04_start' else (458,445,502,467)
            print(tag,path.parent.name,median(path,tag,box))
    assert sorted(f.name for f in d.glob("*.png"))==sorted(f.name for f in (base/method).glob("*.png"))
    for tag in ("L04_start","L04_inner"):
        print(tag,"identical",np.array_equal(read(base/method,tag),read(d,tag)))
    views=Image.new("RGB",(1200,600))
    for q in range(4):
        for j,path in enumerate([base/method,d]):
            views.paste(read(path,"S05_view"+str(q)).crop((330,245,630,545)),(300*q,300*j))
    views.save(out/(method+"_views.png"))
    assert rows==roads(base/method)
    print('projected tiles',len(rows))
    cases=[('L04_start',400,348),('S05_start',480,430),('S05_view3',480,430),('S05_1920',960,641),('L04_inner',340,330),('S05_inner_view1',307,246)]
    sheet=Image.new('RGB',(960,3*260))
    for i,(tag,x,y) in enumerate(cases):
        for j,path in enumerate([base/method,d]):
            sheet.paste(read(path,tag).crop((x-120,y-130,x+120,y+130)),((i%2)*480+j*240,(i//2)*260))
    sheet.save(out/(method+'.png'))

    # Sample two projected treads per orientation. Mask includes any foreground occluder.
    # Also sample small rectangles just below projected centres.
    stats=[]
    peaks=[]
    changed=[]
    for tag,cube,inner,pts in rows:
        if not (tag.startswith('S05_view') or tag in ['S05_start','S05_1280','S05_1920']): continue
        center=np.mean(pts,axis=0)
        x,y=np.rint(center).astype(int)
        frame=read(d,tag)
        # Use 96% of the projected linear dimensions to avoid background at the perimeter.
        mask=Image.new("1",frame.size)
        verts=center+(np.array(pts)-center)*0.96
        ImageDraw.Draw(mask).polygon([tuple(v) for v in verts],fill=1)
        pixels=np.asarray(frame)[np.asarray(mask)]
        prior=np.asarray(read(base/method,tag))[np.asarray(mask)]
        diff=np.any(pixels!=prior,axis=1)
        changed.append((int(diff.sum()),int(pixels[diff].max()),int(((pixels==255).any(axis=1)&diff).sum())))
        peaks.append((tag,cube,len(pixels),int(pixels.max()),int((pixels==255).any(axis=1).sum())))
        patch=np.array(frame)[y+4:y+10,x-9:x+9]
        stats.append((tag,cube,np.median(patch,(0,1)).tolist(),int(patch.max())))
    assert len(stats)==14
    print("Area samples, peak channel, clipped pixels:",sum(v[2] for v in peaks),max(v[3] for v in peaks),sum(v[4] for v in peaks))
    (out/(method+"_peaks.json")).write_text(json.dumps(peaks,indent=2))
    print("Changed area, peak, clipped",sum(v[0] for v in changed),max(v[1] for v in changed),sum(v[2] for v in changed))
    print("Max patch value",max(s[3] for s in stats))
    (out/(method+'.json')).write_text(json.dumps(stats,indent=2))
    assert max(s[3] for s in stats)<255
receipt=json.loads((out/'receipt.json').read_text())
assert receipt['shader_sha256']==hashlib.sha256(Path('game/levels/mutsumi/spatial_chapter/visuals/path_finish.gdshader').read_bytes()).hexdigest()
assert receipt['probe_sha256']==hashlib.sha256(Path(__file__).with_name('audit.gd').read_bytes()).hexdigest()
