from pathlib import Path
from PIL import Image,ImageDraw
import numpy as np,sys,csv
d=Path(sys.argv[1])
def read(p):
    return np.asarray(Image.open(p).convert('RGB'),np.int16)
def band(a):
    return len(a)-1-np.where(np.ptp(a,axis=1).max(1)>0)[0][-1]
def paste(board,a,xy,size):
    board.paste(Image.fromarray(a.astype('uint8')).resize(size,Image.Resampling.LANCZOS),xy)
for api in ['forward_plus','gl_compatibility']:
    folder=d/api
    assert 'AUDIT_DONE' in (folder/'run.log').read_text()
    rows=[]
    print(api)
    board=Image.new('RGB',(1200,1050),'#142137')
    detail=Image.new('RGB',(1200,840),'#142137')
    for p in sorted(folder.glob('*_new.png')):
        layer,i,size,_=p.name.split('_')
        def img(mode):return read(str(p).replace('_new.png','_'+mode+'.png'))
        a,b=img('old'),img('new')
        h,w=b.shape[:2]
        first=img('first')
        back=img('back')
        assert np.array_equal(first,b) and np.array_equal(back,b)
        assert band(b)==(55 if i=='5' else 0)
        if i=='5': assert band(img('fit'))==0
        cut=int(.5*h)
        change=abs(a-b).max(2)
        shadows=[]
        for mode,c in [('old',a),('new',b)]:
            mask=(img(mode+'_unlit')-c).max(2)>4
            shadows.append(mask[int(.71*h):].sum())
        delta=change[:cut,int(.4*w):]
        rows.append([p.stem,band(a),band(b),band(img('fit')) if i=='5' else '',abs(first-b).max(),abs(back-b).max(),delta.mean(),delta.max(),(delta>8).sum(),*shadows])
        if i=='0':
            assert np.array_equal(b,read(folder/f'{layer}_6_{size}_new.png'))
            for j,c in enumerate([a,b,img('settings')]):paste(board,c,(j*400,int(layer)*400),(400,400))
        if i=='5' and layer=='0':
            for j,c in enumerate([a,b,img('fit')]):paste(board,c[-375:],(j*400,800),(400,167))
        if i=='4':
            for j,c in enumerate([a,b]):
                for k,y in enumerate([25,595]):
                    paste(detail,c[y:y+205,980:1580],(j*600,int(layer)*420+k*210),(600,205))
    print(api,len(rows))
    for r in rows:print(r[0],*[round(float(n),3) if n!='' else '-' for n in r[1:]])
    with (folder/'metrics.csv').open('w',newline='') as f:
        writer=csv.writer(f)
        writer.writerow('tag old_band new_band fit_band first_max restore_max upper_mae_maxRGB upper_peak upper_over8 shadow_old shadow_new'.split())
        writer.writerows(rows)
    assert len(rows)==14 and all(min(r[-2:])>0 for r in rows)
    for l in [0,1]:
        for size in ['900x900','1920x800','1920x1080']:
            selection=next(folder.glob(f'{l}_*_{size}_new.png'))
            old=read(str(selection).replace('_new.png','_old.png'))
            new=read(selection)
            h,w=old.shape[:2]
            patch=np.s_[int(.29*h):int(.38*h),int(.59*w):int(.71*w)]
            print(l,size,'upper patch',old[patch].mean(),new[patch].mean(),'peak',new[patch].max())
    board.crop((0,0,1200,967)).save(d/(api+'.png'))
    detail.save(d/(api+'_wide.png'))
