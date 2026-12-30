"""Contact sheet of unretouched 960x720 viewport crops, using Pillow."""
import sys
from pathlib import Path
from PIL import Image, ImageDraw

root = Path(sys.argv[1])
sheet = Image.new("RGB", (1400, 1000), "#243739")
draw = ImageDraw.Draw(sheet)
for i, renderer in enumerate(("forward_plus", "gl_compatibility")):
    for j, level in enumerate(("L01", "L05")):
        y = (2*i+j)*250
        for col, state in enumerate(("east_before", "east_after", "inner", "open", "relocked")):
            x = col*280
            draw.text((x+5,y+4), f"{renderer} / {level} / {state}")
            with Image.open(root / renderer / f"{level}_{state}.png") as frame:
                sheet.paste(frame.crop((462,124,742,352)),(x,y+22))
sheet.save(root/"review.png")
