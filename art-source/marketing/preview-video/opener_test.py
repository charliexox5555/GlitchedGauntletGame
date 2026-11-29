"""Contact sheet of the opener without a full render."""
import sys
from render import *
fs = list(range(0, 100, 4)); sh = shot_at(0); rd = Reader(0, 1.8)
im = Image.new("RGB", (480 * 5, 270 * 5))
for k, f in enumerate(fs):
    im.paste(Image.fromarray(opener(frame(sh, rd, f), f)).resize((480, 270), Image.LANCZOS), ((k % 5) * 480, (k // 5) * 270))
rd.close(); im.save(sys.argv[1])
Image.fromarray(opener(first_frame(0), 60)).save(sys.argv[1].replace(".jpg", "_hold.jpg"))
