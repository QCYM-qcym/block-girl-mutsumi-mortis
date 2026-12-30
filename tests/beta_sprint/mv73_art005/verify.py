from pathlib import Path
from PIL import Image,ImageDraw
import numpy as np
import sys,json
d=Path(sys.argv[1])
stats={}
for api in ['forward_plus','gl_compatibility']:
    root=d/api
    assert 'AUDIT_DONE' in (root/'run.log').read_text()
    for pose in ['still','turn']:
        canvas=Image.new('RGB',(1440,980),'#182337')
        for layer in range(2):
            tag=f'{layer}_{pose}_'
            def frame(mode):
                return Image.open(root/(tag+mode+'.png')).convert('RGB')
            base=np.array(frame('base'),dtype=np.int16)
            assert np.array_equal(base,np.asarray(frame('restore')))
            union=np.zeros(base.shape[:2],bool)
            for mode in ['eyes','hair','both']:
                diff=np.abs(np.asarray(frame(mode))-base).max(2)
                y,x=np.where(diff>0)
                stats[api+tag+mode]=[len(x),int(diff.max()),round(float(diff[y,x].mean()),3),*[int(i) for i in [x.min(),y.min(),x.max(),y.max()]]]
                if mode=='eyes':
                    assert y.min()>610 and y.max()<750
                if mode=='both':
                    assert not np.any((diff>0)&~union)
                union|=diff>0
            for j,name in enumerate(['base','both']):
                left=890 if pose=='still' else 970
                canvas.paste(frame(name).crop((left,345,left+720,805)),(j*720,layer*490+30))
                ImageDraw.Draw(canvas).text((j*720+12,layer*490+7),f"{api}    {pose}    {['Wakaba','Mortis'][layer]}    {name}",fill='#e4eeee')
        canvas.save(d/f'{api}_{pose}.png')
(d/'metrics.json').write_text(json.dumps(stats,indent=2))
print(len(stats),'measurements')
# Compare the second eye-only study against the retained first study.
if len(sys.argv)>2:
    first=Path(sys.argv[2])
    board=Image.new('RGB',(1530,8*146),'#1a2735')
    for i,api in enumerate(['forward_plus','gl_compatibility']):
        for j,pose in enumerate(['still','turn']):
            for layer in range(2):
                tag=f'{layer}_{pose}_'
                y0=(4*i+2*j+layer)*146
                x0=991 if pose=='still' else 1080
                assert np.array_equal(np.asarray(Image.open(first/api/(tag+'base.png'))),np.asarray(Image.open(d/api/(tag+'base.png'))))
                for col,(path,mode,label) in enumerate([(d,'base','current'),(first,'eyes','A'),(d,'eyes','B')]):
                    img=Image.open(path/api/(tag+mode+'.png'))
                    board.paste(img.crop((x0,620,x0+510,741)),(col*510,y0+25))
                    ImageDraw.Draw(board).text((col*510+7,y0+4),f"{api}   {pose}   {['Wakaba','Mortis'][layer]}   {label}",fill='#d6ebe6')
    board.save(d/'eye_review.png')
