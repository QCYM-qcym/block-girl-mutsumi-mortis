"""Run from the owner worktree. Arguments are base, first study, final."""
import sys, json, hashlib, statistics
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw

base, study, final = map(Path,sys.argv[1:])
fp,gl='forward_plus','gl_compatibility'
def read(d,name):
    with Image.open(d/(name+'.png')) as im:
        return im.convert('RGB')
def rgb(d,name):
    return np.asarray(read(d,name),dtype=int)
def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()
for root in (base,study,final):
    receipt=json.loads((root/'receipt.json').read_text())
    assert receipt['probe_sha256']==sha(Path(__file__).with_name('audit.gd'))
    assert receipt['shader_sha256']==sha(root/'project'/'game/levels/mutsumi/spatial_chapter/visuals/world_atmosphere.gdshader')
    if root==final:
        assert receipt['shader_sha256']==sha(Path('game/levels/mutsumi/spatial_chapter/visuals/world_atmosphere.gdshader'))
    for method in (fp,gl):
        d=root/method
        log=(d/'run.log').read_text(encoding='utf8')
        assert 'AUDIT_DONE' in log and 'ERROR:' not in log and 'WARNING:' not in log
        assert len(list(d.glob('*.png')))==32
        times=[float(line.split()[1]) for line in log.splitlines() if line.startswith('GPU ')]
        assert len(times)==30
        print(root.name,method,'GPU median,p90 ms',np.percentile(times,[50,90]))
        for tag in ('L01','L04','S01','S05'):
            for world in ('','_inner'):
                name=tag+world
                a=rgb(d,name+'_still')
                b=rgb(d,name+'_held')
                assert np.array_equal(a,b),(d,name,np.count_nonzero(a!=b))
        a=rgb(d,'S05_surface')
        b=rgb(d,'S05_drift')
        print('drift MAE',np.mean(abs(a[710:810,:260]-b[710:810,:260])), 'local jump', a[765,579]-a[765,578])
        assert np.any(a[710:810,:260]!=b[710:810,:260])
for name in ['S05_surface','S05_inner','S05_wide','S05_compact']:
    a,b=[rgb(final/m,name) for m in (fp,gl)]
    h,w=a.shape[:2]
    water=abs(a-b)[int(.78*h):int(.885*h)]
    print(name,'GL/FP RGB MAE',np.mean(water,axis=(0,1)).round(3))
for filename,names in [('compare',['L04_surface','L04_inner_held','S05_surface','S05_inner_held']),('resize',['S05_wide','S05_compact'])]:
    board=Image.new('RGB',(1260,324*len(names)),'#162735')
    draw=ImageDraw.Draw(board)
    for i,name in enumerate(names):
        for j,(d,label) in enumerate([(base/fp,'Base D3D12'),(final/fp,'Final D3D12'),(final/gl,'Final GL')]):
            im=read(d,name)
            im.thumbnail((420,300),Image.Resampling.LANCZOS)
            board.paste(im,(420*j,324*i+24))
            draw.text((420*j+8,324*i+6),name+'   /   '+label,fill='#c4eee6')
    board.save(final/(filename+'.png'))
