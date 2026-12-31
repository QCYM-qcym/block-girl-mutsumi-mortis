from pathlib import Path
from PIL import Image,ImageDraw
import sys,csv
for method in ('gl_compatibility','forward_plus'):
    folder=Path(sys.argv[1])/method
    with (folder/'states.csv').open() as f:
        rows=list(csv.DictReader(f))
    assert len(rows)==864
    assert all(r['visible']=='false' for r in rows if 'true' in (r['shift'],r['occlusion'],r['goal']))
    assert any(r['busy']==r['occlusion']=='true' for r in rows)
    assert rows[-1]['state']=='complete'
    names=['16_X_00','16_X_15','16_X_35','18_E_10','19_E_10','20_E_10','21_E_10','22_R_05','22_R_15','22_R_35','23_._35','unload']
    board=Image.new('RGB',(1260,1340),'#182932')
    draw=ImageDraw.Draw(board)
    for i,name in enumerate(names):
        im=Image.open(folder/(name+'.png')).convert('RGB')
        if name=='unload':
            assert not im.getbbox() or im.getcolors(1)
        x,y=i%3*420,i//3*335
        draw.text((x+5,y+2),name)
        board.paste(im.resize((420,315)),(x,y+20))
    board.save(folder/'review.png')
