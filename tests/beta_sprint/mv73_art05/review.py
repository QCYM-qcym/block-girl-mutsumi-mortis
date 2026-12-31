from pathlib import Path
from PIL import Image, ImageDraw, ImageStat
import sys,csv
root = Path(sys.argv[1])
for m in ["gl_compatibility","forward_plus"]:
    if not (root/m/"L05_0_33.png").exists(): continue
    board=Image.new("RGB",(17*82,20*88),"#182833")
    draw=ImageDraw.Draw(board)
    wide=Image.new("RGB",(1440,5*230),"#182833")
    with (root/(m+".csv")).open("w",newline="") as f:
        w=csv.writer(f)
        w.writerow(["level","target","frame","mean_luma","near_white_pct","dark_pct"])
        for i in range(5):
            for j,target in enumerate([1,0]):
                prefix=f"L0{i+1}_{target}_"
                values=[]
                for frame in range(34):
                    img=Image.open(root/m/f"{prefix}{frame:02}.png").convert("RGB")
                    size=img.width*img.height
                    value=ImageStat.Stat(img.convert("L")).mean[0]
                    white=100*sum(min(c)>=250 for c in img.get_flattened_data())/size
                    dark=100*sum(img.convert("L").histogram()[:25])/size
                    w.writerow([i+1,target,frame,value,white,dark])
                    values.append((value,white,dark))
                    x=82*(frame%17)
                    y=88*(4*i+2*j+frame//17)
                    draw.text((x+3,y),f"{i+1}>{target}  {frame}")
                    board.paste(img.resize((48,73)),(x+17,y+15))
                print(m,i+1,target,"mean,white%,dark% min/max",[(round(min(v),2),round(max(v),2)) for v in zip(*values)],"peak white",max(range(34),key=lambda n:values[n][1]))
                for col,frame in enumerate([0,12]):
                    full=Image.open(root/m/f"{prefix}{frame:02}_full.png")
                    wide.paste(full.resize((360,270)),(360*(2*j+col),230*i-20))
    board.save(root/(m+".png"))
    wide.save(root/(m+"_levels.png"))
