"""YouTube thumbnail: ChatGPT picture + more sky + the exact Draft Ticket logo. Output 1920x1080, under 2 MB."""
import os
from PIL import Image, ImageEnhance, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
W, H = 1920, 1080
SKY, EXTRA = 112, 100                       # only rows above the wall are stretched, so its edge stays straight
LOGO_W, LOGO_AT = 985, (46, 24)

a = Image.open(os.path.join(HERE, "out", "base_chatgpt.webp")).convert("RGB")
a = a.resize((W, round(a.height * W / a.width)), Image.LANCZOS)
b = Image.new("RGB", (W, H))
b.paste(a.crop((0, 0, W, SKY)).resize((W, SKY + EXTRA), Image.BICUBIC), (0, 0))
b.paste(a.crop((0, SKY, W, H - EXTRA)), (0, SKY + EXTRA))
b = b.filter(ImageFilter.UnsharpMask(1.6, 60, 2))
b = ImageEnhance.Contrast(b).enhance(1.03)

logo = Image.open(os.path.join(HERE, "..", "..", "ui", "draft-duels", "draft-ticket-lobby-gold", "draft-ticket-lobby-gold.png")).convert("RGBA")
logo = logo.crop(logo.getchannel("A").getbbox())
logo = logo.resize((LOGO_W, round(logo.height * LOGO_W / logo.width)), Image.LANCZOS)
sh = Image.new("L", (W, H))
sh.paste(logo.getchannel("A").point(lambda v: int(v * 0.42)), (LOGO_AT[0] + 4, LOGO_AT[1] + 14))
b.paste((6, 34, 84), (0, 0, W, H), sh.filter(ImageFilter.GaussianBlur(12)))
b.paste(logo, LOGO_AT, logo)
out = os.path.join(HERE, "out", "DraftDuels_YouTube_Thumbnail.jpg")
for q in (95, 92, 89, 86):
    b.save(out, quality=q, subsampling=0, optimize=True)
    if os.path.getsize(out) < 1_950_000:
        break
print(b.size, q, os.path.getsize(out), "logo", LOGO_AT, logo.size)
