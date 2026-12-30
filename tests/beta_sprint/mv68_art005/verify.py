from pathlib import Path
from PIL import Image,ImageDraw
import json,hashlib,sys

base,out=map(Path,sys.argv[1:])
receipt=json.loads((out/'receipt.json').read_text())
for k,path in [('script',Path('game/levels/mutsumi/spatial_chapter/visuals/mechanism_accents.gd')),('shader',Path('game/levels/mutsumi/spatial_chapter/visuals/mechanism_accents.gdshader')),('probe',Path(__file__).with_name('audit.gd'))]:
    assert hashlib.sha256(path.read_bytes()).hexdigest()==receipt[k+'_sha256']
legacy=json.loads((out/'report.json').read_text(encoding='utf8'))
assert legacy['status']=='PASS' and not legacy['failures']
print('legacy',legacy['checks'])

def frames(d):
    log=(d/'run.log').read_text(encoding='utf8')
    assert 'AUDIT_DONE' in log and 'ERROR:' not in log and 'WARNING:' not in log
    rows=[json.loads(line[6:]) for line in log.splitlines() if line.startswith('FRAME ')]
    for tag,*rest in rows:
        with Image.open(d/(tag+'.png')) as im:
            im.verify()
    return {row[0]:row[1:] for row in rows}
def lock(rows,name):
    return next(x for x in rows[name][2] if x['kind']=='FACE_LOCK')
def crop(d,tag,x,y,w=240,h=210):
    with Image.open(d/(tag+'.png')) as im:
        return im.crop((x-w//2,y-h//2,x+w//2,y+h//2))
for method in ('forward_plus','gl_compatibility'):
    prev,now=base/method,out/method
    before,after=frames(prev),frames(now)
    assert len(before)==38 and len(after)==40
    for tag,v in before.items():
        assert v[:3]==after[tag][:3],tag
        assert [r[:2] for r in v[3]]==[r[:2] for r in after[tag][3]]
        if v[3]!=after[tag][3]:
            print("projection differs",tag,v[3],after[tag][3])
            assert tag=="S03_step5"
    for stage in ('S03','S05'):
        for key in ('_wrong','_start','_step2','_step4'):
            r=lock(after,stage+key)
            assert r['target_number']==4
            assert r['display_state']==('MATCHED' if key.startswith('_step') else 'READY')
    print(method,len(before),len(after),'identical shared records')
    cases=[('S01_start',482,399),('S01_step1',482,399),('S01_step2',500,404),
        ('S03_start',494,398),('S03_step2',494,398),('S03_step4',494,398),
        ('S04_start',607,235),('S04_step2',646,458),('S04_step3',646,458),
        ('S05_step4',485,398),('S05_step5',607,235),('S05_step7',646,458)]
    board=Image.new('RGB',(1440,936),'#142734')
    draw=ImageDraw.Draw(board)
    for i,(tag,x,y) in enumerate(cases):
        for j,d in enumerate((prev,now)):
            u,v=(i%3*2+j)*240,i//3*234
            board.paste(crop(d,tag,x,y),(u,v+24))
            draw.text((u+8,v+6),tag+('   old' if j==0 else '   new'),fill='#b0e5da')
    board.save(out/(method+'.png'))
    board=Image.new('RGB',(1120,720),'#142734')
    for q in range(4):
        board.paste(crop(now,'S05_view'+str(q),480,400,280,280),(q*280,0))
        name='S05_inner_view'+str(q)
        center=next(row[2] for row in after[name][3] if row[0]=='inner_source')
        x,y=map(float,center.strip('()').split(','))
        board.paste(crop(now,name,round(x),round(y)-30,280,220),(q*280,280))
    for i,name in enumerate(('S03_wrong','S05_wrong','S02_step2','S02_step3')):
        board.paste(crop(now,name,480,405 if i<2 else (246 if i==2 else 455),280,220),(i*280,500))
    board.save(out/(method+'_angles.png'))
