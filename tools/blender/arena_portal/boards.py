"""Concept boards: the hero render over two views from the spawn (bays kept / bays gone), laid on the Studio capture."""
import os
from PIL import Image, ImageDraw, ImageFilter, ImageFont

D = os.path.join(os.path.dirname(__file__), "..", "..", "..", "art-source", "lobby", "ArenaPortal", "concepts")
plate = Image.open(os.path.join(D, "spawn_plate.png")).convert("RGB")
POLY = [(820, 339), (852, 307), (1069, 307), (1101, 339), (1101, 481), (820, 481)]
mask = Image.new("L", plate.size, 0)
ImageDraw.Draw(mask).polygon(POLY, fill=255)
mask = mask.filter(ImageFilter.GaussianBlur(0.6))
BOX = (680, 215, 1240, 530)
try:
    F = ImageFont.truetype("C:/Windows/Fonts/arialbd.ttf", 30)
    FB = ImageFont.truetype("C:/Windows/Fonts/arialbd.ttf", 52)
except OSError:
    F = FB = ImageFont.load_default()


def label(im, xy, text, font):
    d = ImageDraw.Draw(im)
    x, y = xy
    w = d.textlength(text, font=font)
    h = font.size
    d.rectangle((x - 14, y - 9, x + w + 14, y + h + 11), fill=(16, 17, 19))
    d.text((x, y), text, font=font, fill=(240, 238, 232))


for n, title, glow in (("1_deck", "1  THE DECK", (255, 176, 70)), ("2_breach", "2  THE BREACH", (140, 205, 255)), ("3_shaft", "3  THE SHAFT", (255, 96, 60))):
    full = Image.open(os.path.join(D, f"spawnfull_{n}.png")).convert("RGB")
    gone = Image.composite(full, plate, mask)
    kept_r = Image.open(os.path.join(D, f"spawnkept_{n}.png")).convert("RGBA")
    over = plate.copy()
    over.paste(kept_r, (0, 0), kept_r)
    kept = Image.composite(over, plate, mask)
    b = Image.new("RGB", (1920, 1080 + 540), (12, 12, 14))
    b.paste(Image.open(os.path.join(D, f"hero_{n}.png")).convert("RGB"), (0, 0))
    for i, (im, t) in enumerate(((kept, "FROM THE SPAWN: all 8 bays stay, gate on the deck"), (gone, "FROM THE SPAWN: bays gone, gate over the chasm"))):
        c = im.crop(BOX).resize((957, 538), Image.LANCZOS)
        b.paste(c, (i * 963, 1082))
        label(b, (i * 963 + 30, 1104), t, F)
    label(b, (44, 40), title, FB)
    b.save(os.path.join(D, f"ArenaPortal_{n}.jpg"), quality=90)
