"""Run from repository root with final and base evidence directories."""
import hashlib
import json
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

out, base = map(Path, sys.argv[1:])
receipt = json.loads((out/'receipt.json').read_text())
shader = Path('game/levels/mutsumi/spatial_chapter/visuals/world_atmosphere.gdshader')
for key, path in [('script',shader.with_suffix('.gd')), ('shader',shader), ('probe',Path(__file__).with_name('audit.gd'))]:
    assert hashlib.sha256(path.read_bytes()).hexdigest() == receipt[key+'_sha256'], path

fp, gl = out/'forward_plus', out/'gl_compatibility'
levels = [f'{c}0{i}' for c in 'LS' for i in range(1,6)]
entries = [l+'_surface' for l in levels]
inner = [l+'_inner' for l in ('L01','L02','L04','L05','S01','S05')]
extras = [l+'_'+state for l in ('S01','S05') for state in ('compact','back','complete')]
def read(folder, name):
    with Image.open(folder/(name+'.png')) as src:
        assert src.size == ((960,720) if name.endswith('_compact') else (1280,900)), name
        return src.convert('RGB')

for folder in (fp,gl):
    log = (folder/'run.log').read_text(encoding='utf8')
    assert 'AUDIT_DONE' in log and 'ERROR:' not in log and 'WARNING:' not in log
    for name in entries+inner+extras:
        read(folder,name)
    for level in levels:
        assert np.array_equal(read(folder,level+'_still'),read(folder,level+'_held')), (folder,level)

stats = {}
for name in entries+inner:
    crops = [np.asarray(read(folder,name).crop((270,140,370,165)),float) for folder in (fp,gl)]
    stats[name] = np.abs(crops[0]-crops[1]).mean(axis=(0,1)).round(2).tolist()
print('20 reduced-motion pairs identical. Sky RGB MAE',stats)
(out/'sky_mae.json').write_text(json.dumps(stats,indent=2))
def sheet(file, rows, width=400):
    h = round(width*900/1280)
    page = Image.new('RGB',(width*len(rows[0]),(h+26)*len(rows)), '#14212b')
    draw = ImageDraw.Draw(page)
    for y,row in enumerate(rows):
        for x,(folder,name,label) in enumerate(row):
            img = read(folder,name)
            img.thumbnail((width,h),Image.Resampling.LANCZOS)
            pos = x*width,y*(h+26)
            draw.text((pos[0]+10,pos[1]+6),name+'   /   '+label,fill='#b6e6dc')
            page.paste(img,(pos[0]+(width-img.width)//2,pos[1]+26))
    page.save(out/file)
sheet('compare.png',[[(base/fp.name,n,'Base D3D12'),(fp,n,'Final D3D12'),(gl,n,'Final GL')]
                     for n in ['L01_surface','S01_surface','S01_inner','S05_inner']])
for filename,names in [('ten.png',entries),('inner.png',inner),('extras.png',extras)]:
    sheet(filename,[[(fp,n,'D3D12') for n in names[i:i+2]] for i in range(0,len(names),2)],360)
