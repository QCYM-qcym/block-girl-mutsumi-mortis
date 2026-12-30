"""Compare actual viewport crops centered on the projected actor."""
import hashlib
import json
import re
import sys
from pathlib import Path
from PIL import Image, ImageDraw

base, out = map(Path,sys.argv[1:3])
probe = Path(__file__).with_name("audit.gd")
folder = Path("game/levels/mutsumi/spatial_chapter/visuals")
for name,source in [('script',folder/'numbered_actor.gd'),('shader',folder/'numbered_actor_enamel.gdshader'),('probe',probe)]:
    assert hashlib.sha256(source.read_bytes()).hexdigest()==json.loads((out/'receipt.json').read_text())[name+'_sha256']

def positions(path):
    log = (path/'run.log').read_text(encoding='utf8')
    assert 'AUDIT_DONE' in log and 'ERROR:' not in log and 'WARNING:' not in log
    return {n:(round(float(x)),round(float(y))) for n,x,y in re.findall(r'(S\w+) \(([\d.]+), ([\d.]+)\)',log)}

for renderer in sys.argv[3:]:
    prev,now = base/renderer,out/renderer
    points = positions(now)
    assert points == positions(prev)
    print(renderer,len(points))
    for name,tags in [('start',['S05_960','S05_1280','S05_1920']),('faces',[f'S05_{s}view{i}' for s in ('','inner_') for i in range(4)]),('route',list(points))]:
        cols = 3 if name=='start' else 4 if name=='faces' else 6
        w = 300 if name=='start' else 170
        page=Image.new('RGB',(w*cols,(w*2+24)*((len(tags)+cols-1)//cols)),'#172336')
        draw=ImageDraw.Draw(page)
        for index,tag in enumerate(tags):
            x,y = points[tag]
            a,b = index%cols*w,index//cols*(2*w+24)
            draw.text((a+6,b+5),tag+'   old / new',fill='#b7e5da')
            for i,d in enumerate((prev,now)):
                with Image.open(d/(tag+'.png')) as im:
                    r=w//2
                    page.paste(im.crop((x-r,y-r,x+r,y+r)),(a,b+24+w*i))
        page.save(out/(renderer+'_'+name+'.png'))
