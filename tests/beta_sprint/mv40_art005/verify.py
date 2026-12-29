from PIL import Image,ImageDraw
from pathlib import Path
import sys,json,hashlib,re,collections
p=Path(sys.argv[1])
sha=lambda f:hashlib.sha256(f.read_bytes()).hexdigest()
for size in ['960x720','1280x900']:
 d=p/size
 if not (d/'receipt.json').exists():continue
 receipt=json.loads((d/'receipt.json').read_text())
 assert receipt['exit']==0 and receipt['probe']==sha(p/'project/probe.gd')
 data=json.loads((d/'report.json').read_text(encoding='utf8'))
 assert not data['failures'] and len(data['captures'])==89
 result={}
 views=collections.defaultdict(set)
 labels=overlaps=0
 for i,row in enumerate(data['captures']):
    path=Path(row['path'])
    im=Image.open(path)
    assert im.size==tuple(map(int,size.split('x')))==tuple(row['viewport'])
    im.verify()
    result[path.name]=sha(path)
    if 'actor' not in row: continue
    phase,q=row['label'].rsplit('_q',1)
    views[phase].add(q)
    labels+=len(row['annotations'])
    overlaps+=sum(item[-1] for item in row['annotations'])
 assert len(views)==21 and all(len(v)==4 for v in views.values())
 (d/'png_sha256.json').write_text(json.dumps(result,indent=2))
 print(size,data['checks'],labels,overlaps)
 for group,indices in [('roof',[26,27,28,29,30,31,32,33,60,61,62,63,64,65,66,67]),('goals',[8,9,10,11,51,52,53,54,84,85,86,87]),('fork',[39,40,41,42,72,73,74,75,80,81,82,83]),('loop',[13,14,15,16,17,18,19,20])]:
    board=Image.new('RGB',(4*300,len(indices)//4*260))
    for j,i in enumerate(indices):
        row=data['captures'][i]
        x,y,w,h=map(float,re.findall(r'[0-9.]+',row['actor']))
        x,y=round(x+w/2),round(y+h/2)
        im=Image.open(row['path']).crop((x-150,y-150,x+150,y+110))
        ImageDraw.Draw(im).text((3,3),str(i)+' '+row['label'],fill='white',stroke_width=1,stroke_fill='black')
        board.paste(im,((j%4)*300,(j//4)*260))
    board.save(d/(group+'.png'))
    edges=Image.new("RGB",(1040,630))
    for j,i in enumerate([13,14,15,16,42,39,40,41,75,72,73,74]):
        row=data["captures"][i]
        a=next(v for v in row["annotations"] if v[1] in ["corner/TOP","return/TOP"])
        x,y,w,h=map(float,re.findall(r"[0-9.]+",a[2]))
        x,y=round(x+w/2),round(y+h/2)
        im=Image.open(row["path"]).crop((x-130,y-105,x+130,y+105))
        ImageDraw.Draw(im).text((3,3),str(i),fill="white",stroke_width=1,stroke_fill="black")
        edges.paste(im,(j%4*260,j//4*210))
    edges.save(d/"edges.png")
