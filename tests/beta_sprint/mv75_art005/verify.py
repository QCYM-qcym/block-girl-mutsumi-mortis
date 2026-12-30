import json,sys
from pathlib import Path
from PIL import Image,ImageDraw
import numpy as np
d=Path(sys.argv[1])
sheet=Image.new('RGB',(1200,800),'#172437')
results={}
for api_i,api in enumerate(['forward_plus','gl_compatibility']):
    folder=d/api
    log=(folder/'run.log').read_text(encoding='utf8')
    assert 'AUDIT_DONE' in log and 'ERROR:' not in log and 'WARNING:' not in log
    assert 'level_return OK' in log and 'CLOSE alive true' in log
    assert 'ENTRY alive true' in log
    assert 'cold 0 ' in log
    data=[json.loads(l[8:]) for l in log.splitlines() if l.startswith('MEASURE ')]
    assert len(data)==64
    results[api]={}
    for enabled in [False,True]:
        for cadence in [1,12]:
            rows=[r for r in data if r[:2]==[enabled,cadence]]
            assert len(rows)==16
            first=[r[4][0]/1000 for r in rows]
            button=[r[3]/1000 for r in rows]
            print(api,enabled,cadence,'press median, first median/peak, ready',np.median(button),np.median(first),max(first),sum(r[5]==1 for r in rows))
            results[api][str((enabled,cadence))]=[float(np.median(button)),float(np.median(first)),max(first),sum(r[5]==1 for r in rows)]
    for layer in range(2):
        for held in [False,True]:
            tag=str(layer)+('_hold' if held else '')
            a,b=[Image.open(folder/(tag+'_'+key+'.png')).convert('RGB') for key in ['raw','settled']]
            delta=np.abs(np.asarray(a,dtype=np.int16)-np.asarray(b)).max(2)
            y,x=np.where(delta>0)
            stats=[len(x),int(delta.max()),float(delta[y,x].mean()) if len(x) else 0]
            print(api,tag,stats)
            results[api][tag]=stats
            if not held: continue
            assert 3000<len(x)<9000 and np.ptp(x)<400 and np.ptp(y)<110
            left=int((x.max()+x.min())//2)-300
            top=int((y.min()+y.max())//2)-88
            row=(api_i*2+layer)*200
            for j,im in enumerate([a,b]):
                sheet.paste(im.crop((left,top,left+600,top+176)),(j*600,row+24))
                ImageDraw.Draw(sheet).text((j*600+8,row+5),f"{api}  {['Wakaba','Mortis'][layer]}  {['held first frame','settled B'][j]}",fill='#edf6ee')
sheet.save(d/'compare.png')
(d/'metrics.json').write_text(json.dumps(results,indent=2))
overview=Image.new('RGB',(960,1011))
for i,api in enumerate(['forward_plus','gl_compatibility']):
    for j,tag in enumerate(['0_initial','1_initial','level']):
        overview.paste(Image.open(d/api/(tag+'.png')).resize((480,337)),(480*i,337*j))
overview.save(d/'overview.png')
