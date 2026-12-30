from pathlib import Path
from PIL import Image,ImageDraw
import numpy as np
import json,sys,csv,hashlib
root=Path(sys.argv[1])
fp,gl=root/'forward_plus',root/'gl_compatibility'
def cases(d):
    log=(d/'run.log').read_text(encoding='utf8')
    assert 'AUDIT_DONE' in log and 'ERROR:' not in log and 'WARNING:' not in log
    return {k:v for k,*v in (json.loads(l[5:]) for l in log.splitlines() if l.startswith('CASE '))}
def pixels(d,k,m):
    with Image.open(d/(k+'_'+m+'.png')) as im:
        return np.array(im.convert('RGB'),dtype=np.int16)
def mask(d,k):
    return (pixels(d,k,'white')-pixels(d,k,'black')).min(axis=2)
samples=cases(fp)
assert samples==cases(gl)
modes=['base','spec','g76','g83','g90']
if (gl/'L01_surface_soft.png').exists(): modes.append('soft')
board=Image.new('RGB',((1+len(modes))*192,len(samples)*195),'#142433')
draw=ImageDraw.Draw(board)
rows=[]
for i,(key,(x,y,_,n)) in enumerate(samples.items()):
    f=pixels(fp,key,'base')
    g=pixels(gl,key,'base')
    mf,mg=mask(fp,key),mask(gl,key)
    keep=(mf>175)&(mg>175)
    assert keep.sum()>500
    if key.startswith('S') and 'soft' in modes: assert np.array_equal(g,pixels(gl,key,'soft'))
    for d in fp,gl:
        assert np.array_equal(pixels(d,key,'base'),pixels(d,key,'restore')), (key,d)
    for j,m in enumerate(['FP']+modes):
        im=f if not j else pixels(gl,key,m)
        a=im[keep]
        outside=int(np.count_nonzero(np.any(im!=g,axis=2)&(mg==0))) if j else 0
        if j: assert outside==0,(key,m,outside)
        row=[key,m,len(a),round(np.mean(a.max(axis=1)==255)*100,2),round(np.mean(a.min(axis=1)==255)*100,2),round(np.mean(abs(a-f[keep])),2),outside]
        rows.append(row)
        u,v=j*192,i*195
        draw.text((u+5,v+5),key+' / '+m,fill='#b8e0df')
        x,y=round(x),round(y)
        board.paste(Image.fromarray(im.astype(np.uint8)).crop((x-96,y-86,x+96,y+86)),(u,v+22))
    print(key,[(r[1],float(r[3]),float(r[5]),r[6]) for r in rows[-len(modes):]])
board.save(root/'compare.png')
with (root/'rgb.csv').open('w',newline='') as file:
    w=csv.writer(file)
    w.writerow(['case','variant','pixels','any255_pct','white_pct','rgb_mae_vs_fp','outside_changed'])
    w.writerows(rows)
assert json.loads((root/'after.json').read_text())==json.loads((root/'receipt.json').read_text())['before']

if 'soft' in modes:
    assert json.loads((root/'receipt.json').read_text())['probe']==hashlib.sha256(Path(__file__).with_name('audit.gd').read_bytes()).hexdigest()
    grid=Image.new('RGB',(576,195*len(samples)))
    for j,column in enumerate([0,1,6]):
        grid.paste(board.crop((192*column,0,192*column+192,board.height)),(192*j,0))
    grid.save(root/'review.png')
