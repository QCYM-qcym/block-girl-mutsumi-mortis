from pathlib import Path
from PIL import Image, ImageChops, ImageDraw
import csv,sys
before,after=map(Path,sys.argv[1:])
sheet=Image.new("RGB",(1200,960),"#203038")
draw=ImageDraw.Draw(sheet)
with (after/"audit.csv").open("w",newline="") as f:
    w=csv.writer(f)
    w.writerow(["method","level","target","frame","before_nearwhite","after_nearwhite","changed"])
    for method in ["gl_compatibility","forward_plus"]:
        for i in range(1,6):
            for t in [1,0]:
                name=f"L0{i}_{t}"
                assert (before/method/(name+".csv")).read_bytes()==(after/method/(name+".csv")).read_bytes()
                changed=0
                totals=[0,0]
                for frame in range(34):
                    fn=f"{name}_{frame:02}.png"
                    pair=[Image.open(d/method/fn).convert("RGB") for d in (before,after)]
                    diff=ImageChops.difference(*pair).getbbox() is not None
                    changed+=int(diff)
                    counts=[]
                    for j,img in enumerate(pair):
                        roi=img.crop((174,137,314,332))
                        r,g,b=roi.split()
                        n=sum(ImageChops.darker(r,ImageChops.darker(g,b)).histogram()[250:])
                        counts.append(n)
                        totals[j]+=n
                        if method=="gl_compatibility" and i in [1,5] and frame in (0,1,12,19,25,26):
                            col=(0,1,12,19,25,26).index(frame)
                            row=(0 if i==1 else 2)+(1-t)
                            x,y=col*200,row*240
                            draw.text((x+4,y+2),f"{name} frame {frame}")
                            sheet.paste(roi.resize((98,145)),(x+100*j,y+25))
                            draw.text((x+100*j,y+175),("old " if not j else "new ")+str(n))
                    w.writerow([method,i,t,frame,*counts,int(diff)])
                print(method,name,changed,totals)
sheet.save(after/"board.png")
