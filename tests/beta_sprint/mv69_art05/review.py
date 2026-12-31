from PIL import Image, ImageDraw
from pathlib import Path
import sys

before, after, method, level = sys.argv[1:]
sheet = Image.new("RGB", (1120, 1040), "#23343a")
draw = ImageDraw.Draw(sheet)
for row, (folder, state) in enumerate([(before,"closed"),(after,"closed"),(before,"pressed"),(after,"pressed")]):
    for i, (x,y) in enumerate([(680,350),(460,135),(0,151),(215,380)]):
        name = f"{level}_{state}{i}.png"
        with Image.open(Path(folder)/method/name) as img:
            draw.text((280*i+6,260*row+2),f"{level} {i*90} / {state} / "+("before" if folder==before else "after"))
            sheet.paste(img.crop((x,y,x+280,y+240)),(i*280,260*row+20))
sheet.save(Path(after)/f"{method}_{level}.png")
