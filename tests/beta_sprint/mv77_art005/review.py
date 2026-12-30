from pathlib import Path
import json,sys,csv
import numpy as np
from PIL import Image
d,c=map(Path,sys.argv[1:])
for api in ['forward_plus','gl_compatibility']:
    p=d/api
    assert p.is_dir()
    log=(p/'run.log').read_text(encoding='utf8')
    assert 'AUDIT_DONE' in log
    rows=[json.loads(line[5:]) for line in log.splitlines() if line.startswith('SHOT ')]
    steps=[float(line.split()[-1]) for line in log.splitlines() if line.startswith('STEP ')]
    assert len(rows)==78 and len(steps)==14
    with (p/'samples.csv').open('w',newline='') as f:
        w=csv.writer(f)
        w.writerow('frame layer roll_deg left top right bottom rightmost bonnet_meshes private_iris background'.split())
        w.writerows(rows)
    print(api,len(rows),max(steps),'private',sum(r[9] for r in rows))
    for r in rows:
        assert r[10]==['d9e0d3ff','191d27ff'][r[1]]
        assert (p/(r[0]+'.png')).is_file()
    for prefix in sorted(set('_'.join(r[0].split('_')[:2]) for r in rows)):
        group=[r for r in rows if r[0].startswith(prefix)]
        print(prefix,len(group),np.round(np.min([r[3:7] for r in group],axis=0),2),sum(r[5]<0 for r in group))
    board=Image.new('RGB',(1200,1112))
    for i,tag in enumerate(['1_turn','0_peak','0_after0']):
        for j,mode in enumerate(['base','fit']):
            im=Image.open(p/f'{mode}_900x900_{tag}.png')
            board.paste(im.resize((400,400)),(400*i,j*400))
    for i,sz in enumerate(['900x700','960x720','1920x1080']):
        im=Image.open(p/f'base_{sz}_0_after0.png')
        im.thumbnail((400,400))
        board.paste(im,(400*i,800))
    board.save(d/(api+'.png'))
    for mode in ['base','fit']:
        for sz in ['900x900','960x900']:
            for layer in [0,1]:
                for frame in ['peak','after0','after1','after8']:
                    name=f'{mode}_{sz}_{layer}_{frame}'
                    row=next(r for r in rows if r[0]==name)
                    if mode=='fit':
                        ref=next(r for r in rows if r[0]==name.replace('fit','base'))
                        assert abs(ref[2]-row[2])<0.001
                    assert row[1]==(layer if frame=='peak' else 1-layer)
sheet=Image.new('RGB',(1100,1100))
for i,pose in enumerate(['idle','lean']):
    pair=[]
    for j,mode in enumerate(['current','candidate']):
        im=Image.open(c/'gl_compatibility'/f'{pose}_{mode}.png').convert('RGB')
        pair.append(np.array(im))
        sheet.paste(im.crop((285,30,905,650)).resize((550,550)),(j*550,i*550))
        if i==0:
            for box in [(540,105,712,134),(550,550,690,582)]:
                print(mode,box,np.asarray(im.crop(box)).mean((0,1)))
    assert np.array_equal(pair[0][300:420,485:775],pair[1][300:420,485:775])
sheet.save(c/'review.png')
