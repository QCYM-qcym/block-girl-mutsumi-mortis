from pathlib import Path
import sys,json,hashlib
import numpy as np
from PIL import Image,ImageDraw
d=Path(sys.argv[1])
old=Path(sys.argv[2]) if len(sys.argv)>2 else None
stats={}
receipt=json.loads((d/'receipt.json').read_text())
assert receipt['module']==hashlib.sha256(Path('game/shell/visual_02/menu_iris.gd').read_bytes()).hexdigest()
assert receipt['probe']==hashlib.sha256(Path(__file__).with_name('audit.gd').read_bytes()).hexdigest()
for api in ['forward_plus','gl_compatibility']:
    folder=d/api
    log=(folder/'run.log').read_text(encoding='utf8')
    assert 'AUDIT_DONE' in log and 'ERROR:' not in log and 'WARNING:' not in log
    assert log.count('released')==14
    sheet=Image.new('RGB',(1120,1200),'#152238')
    for layer in range(2):
        for j,pose in enumerate(['still','turn','lean']):
            name=f'{layer}_{pose}_'
            frames=[Image.open(folder/(name+k+'.png')).convert('RGB') for k in ['base','eyes','restore']]
            a,b,c=[np.asarray(im,dtype=np.int16) for im in frames]
            assert np.array_equal(a,c)
            delta=np.abs(a-b).max(2)
            y,x=np.where(delta>0)
            assert 6000<len(x)<10000 and np.ptp(x)<450 and np.ptp(y)<160
            left=int((x.min()+x.max())//2)-280
            top=int((y.min()+y.max())//2)-88
            row=(layer*3+j)*200
            for n,im in enumerate(frames[:2]):
                sheet.paste(im.crop((left,top,left+560,top+176)),(560*n,row+24))
                ImageDraw.Draw(sheet).text((560*n+8,row+5),f"{api}   {['Wakaba','Mortis'][layer]}   {pose}   {['base','B'][n]}",fill='#ebf6eb')
            stats[api+name]=[len(x),int(delta.max()),round(float(delta[y,x].mean()),3)]
            if old and pose!='lean':
                for mode,im in zip(['base','eyes'],frames):
                    previous=np.asarray(Image.open(old/api/(name+mode+'.png')).convert('RGB'))
                    print(api,name,mode,np.count_nonzero(np.any(previous!=np.asarray(im),axis=2)))
    sheet.save(d/(api+'.png'))
(d/'metrics.json').write_text(json.dumps(stats,indent=2))
print(stats)
