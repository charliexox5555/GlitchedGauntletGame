# Full-bleed Roblox badge art (owner 2026-11-29: "have a background and actually fit like a full Roblox badge").
# Takes each ChatGPT subject off its flat export (art-source/badges/*.png), then draws a themed scene behind it, a
# thick bevelled rim that fills the circle Roblox crops to, a sticker edge and a shadow. Writes ./final/*.png (512)
# and ./final/preview.png (how they look cropped, at 150 and 64 px).
#   python make_badges.py
import math, os, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageChops
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "final")
os.makedirs(OUT, exist_ok=True)
S = 1024  # work size (halved at the end)
C = S / 2


def rgb(h):
    return tuple(int(h[i : i + 2], 16) for i in (0, 2, 4))


def mix(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def subject(name, grow=3.0, thr=9):
    im = Image.open(os.path.join(HERE, name + ".png")).convert("RGB")
    a = np.asarray(im).astype(np.float32)
    yy, xx = np.mgrid[0:512, 0:512]
    r = np.hypot(xx - 255.5, yy - 255.5)
    # the flat backdrop's colour by radius (a soft vignette): the median of what is outside the ring and near it
    bg = np.zeros_like(a)
    inner = np.median(a[(r > 205) & (r < 222)], axis=0)
    bg[:] = inner
    d = np.abs(a - bg).max(axis=2)
    mask = (d > thr) & (r < 222)
    mask = ndimage.binary_opening(mask, iterations=1)
    lab, n = ndimage.label(mask)
    if n:
        sizes = ndimage.sum(mask, lab, range(1, n + 1))
        keep = [i + 1 for i, s in enumerate(sizes) if s > 400]
        mask = np.isin(lab, keep)
    mask = ndimage.binary_closing(mask, iterations=4)
    mask = ndimage.binary_fill_holes(mask)
    m = Image.fromarray((mask * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.9))
    out = im.convert("RGBA")
    out.putalpha(m)
    box = m.getbbox()
    return out.crop(box)


def radial(inner, outer, power=1.15):
    yy, xx = np.mgrid[0:S, 0:S]
    t = np.clip(np.hypot(xx - C, yy - C * 0.92) / (S * 0.52), 0, 1) ** power
    i, o = np.array(inner, np.float32), np.array(outer, np.float32)
    return Image.fromarray((i + (o - i) * t[..., None]).astype(np.uint8)).convert("RGBA")


def wedge_rays(im, colour, n, alpha, turn=0.0, cx=C, cy=C):
    layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for k in range(n):
        a0 = turn + k * 2 * math.pi / n
        a1 = a0 + math.pi / n
        d.polygon(
            [(cx, cy), (cx + math.cos(a0) * S, cy + math.sin(a0) * S), (cx + math.cos(a1) * S, cy + math.sin(a1) * S)],
            fill=colour + (alpha,),
        )
    im.alpha_composite(layer)


def facet(im, pts, fill, alpha=255):
    layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(layer).polygon(pts, fill=fill + (alpha,))
    im.alpha_composite(layer)


def crystal(im, x, y, w, h, lean, light, mid, dark):
    top = (x + lean, y - h)
    facet(im, [(x - w, y), (x - w * 0.55, y - h * 0.62), top, (x, y)], light)
    facet(im, [(x, y), top, (x + w * 0.6, y - h * 0.55), (x + w, y)], dark)
    facet(im, [(x - w * 0.2, y), (x - w * 0.1, y - h * 0.5), top, (x + w * 0.2, y - h * 0.45), (x + w * 0.2, y)], mid)


def floor_grid(im, horizon, near, far, line):
    d = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    dr = ImageDraw.Draw(d)
    for y in range(int(horizon), S):
        t = (y - horizon) / (S - horizon)
        dr.line([(0, y), (S, y)], fill=mix(far, near, t) + (255,))
    for k in range(-12, 13):
        dr.line([(C + k * 26, horizon), (C + k * 170, S)], fill=line + (150,), width=4)
    y, step = horizon, 10
    while y < S:
        dr.line([(0, y), (S, y)], fill=line + (150,), width=4)
        y += step
        step *= 1.55
    im.alpha_composite(d)


def shards(im, colours, seed, count, rmin, rmax, size):
    rng = random.Random(seed)
    for _ in range(count):
        a = rng.random() * math.tau
        r = rng.uniform(rmin, rmax)
        x, y = C + math.cos(a) * r, C + math.sin(a) * r
        s = rng.uniform(*size)
        b = rng.random() * math.tau
        pts = [(x + math.cos(b + k * 2.1) * s * (1.4 if k == 0 else 0.8), y + math.sin(b + k * 2.1) * s * (1.4 if k == 0 else 0.8)) for k in range(3)]
        facet(im, pts, rng.choice(colours), 235)


def rim(im, light, mid, dark):
    # the outer band: dark edge, bevelled colour, thin dark inner line and an inner shadow
    yy, xx = np.mgrid[0:S, 0:S]
    r = np.hypot(xx - C + 0.5, yy - C + 0.5)
    arr = np.asarray(im).astype(np.float32).copy()
    shade = np.clip((r - (C - 190)) / 120, 0, 1)[..., None] * 0.5
    arr[..., :3] = arr[..., :3] * (1 - shade)
    ang = np.arctan2(yy - C, xx - C)
    lit = (np.cos(ang + math.pi * 0.72) + 1) / 2
    l, m, k = (np.array(c, np.float32) for c in (light, mid, dark))
    band = k + (m - k) * np.clip(lit * 2, 0, 1)[..., None] + (l - m) * np.clip(lit * 2 - 1, 0, 1)[..., None]
    inner = k + (l - k) * (1 - lit)[..., None] * 0.8
    R = C - 4
    outline = np.array((12, 13, 18), np.float32)
    for lo, hi, col in ((R - 72, R - 62, outline), (R - 62, R - 48, inner), (R - 48, R - 6, band), (R - 6, R + 400, outline)):
        sel = (r >= lo) & (r < hi)
        arr[sel, :3] = col[sel] if getattr(col, "ndim", 1) == 3 else col
    return Image.fromarray(arr.astype(np.uint8))


def place(im, sub, size, dx=0, dy=0, edge=(12, 13, 18), glow=None):
    k = size / max(sub.size)
    sub = sub.resize((round(sub.width * k), round(sub.height * k)), Image.LANCZOS)
    layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    layer.alpha_composite(sub, (round(C - sub.width / 2 + dx), round(C - sub.height / 2 + dy)))
    # a clean edge at this size (the cut-out mask was made at half of it)
    alpha = layer.getchannel("A").filter(ImageFilter.GaussianBlur(5)).point(lambda v: max(0, min(255, (v - 118) * 12)))
    layer.putalpha(ImageChops.darker(alpha, layer.getchannel("A")))
    solid = alpha.point(lambda v: 255 if v > 110 else 0)
    if glow:
        g = solid.filter(ImageFilter.MaxFilter(25)).filter(ImageFilter.GaussianBlur(26)).point(lambda v: int(v * 0.75))
        im.paste(Image.new("RGBA", (S, S), glow + (255,)), (0, 0), g)
    shadow = ImageChops.offset(solid, 14, 26).filter(ImageFilter.GaussianBlur(14)).point(lambda v: int(v * 0.6))
    im.paste(Image.new("RGBA", (S, S), (0, 0, 0, 255)), (0, 0), shadow)
    border = solid.filter(ImageFilter.MaxFilter(15)).filter(ImageFilter.GaussianBlur(1.5))
    im.paste(Image.new("RGBA", (S, S), edge + (255,)), (0, 0), border)
    im.alpha_composite(layer)


def save(im, name):
    out = im.convert("RGB").resize((512, 512), Image.LANCZOS)
    out.save(os.path.join(OUT, name + ".png"))
    return out


def welcome():
    im = radial(rgb("FF9D2E"), rgb("7A1E0C"))
    wedge_rays(im, rgb("FFD871"), 14, 120, 0.1)
    # a skyline of arena blocks and confetti
    for x, w, h, c in ((90, 190, 360, "8E2A10"), (250, 160, 270, "A8380F"), (800, 210, 390, "8E2A10"), (660, 170, 285, "A8380F")):
        facet(im, [(x, S), (x, S - h), (x + 26, S - h - 26), (x + w, S - h - 26), (x + w, S)], rgb(c))
    floor_grid(im, 800, rgb("5A160A"), rgb("B9440F"), rgb("FFB347"))
    shards(im, [rgb("FFE9A8"), rgb("3CE0F0"), rgb("FF5A4E"), rgb("FFFFFF")], 4, 34, 250, 430, (10, 22))
    im = rim(im, rgb("FFF0B0"), rgb("FFC83D"), rgb("A05A08")).convert("RGBA")
    logo = Image.open(os.path.join(HERE, "..", "ui", "draft-duels", "draft-ticket-lobby-gold", "draft-ticket-lobby-gold.png")).convert("RGBA")
    logo = logo.crop(logo.getchannel("A").getbbox())
    place(im, logo, 815, 0, -14, glow=rgb("FFF3C4"))
    return im


def practice():
    im = radial(rgb("8FE3FF"), rgb("123A78"))
    wedge_rays(im, rgb("D8F6FF"), 12, 70, 0.26)
    facet(im, [(120, 640), (120, 250), (150, 220), (340, 220), (340, 640)], rgb("2C66B4"))
    facet(im, [(690, 640), (690, 300), (720, 270), (910, 270), (910, 640)], rgb("255AA4"))
    floor_grid(im, 630, rgb("1B4C92"), rgb("6FB8E8"), rgb("BFEBFF"))
    for x, y, w, h, l in ((215, 800, 70, 300, -40), (325, 850, 46, 190, 14), (820, 800, 76, 330, 46), (705, 855, 48, 200, -8)):
        crystal(im, x, y, w, h, l, rgb("E9FBFF"), rgb("9BE4FF"), rgb("3F9AD8"))
    shards(im, [rgb("FFFFFF"), rgb("BFEFFF")], 9, 22, 260, 430, (7, 16))
    im = rim(im, rgb("E9FBFF"), rgb("5CC8FF"), rgb("10508F")).convert("RGBA")
    place(im, subject("Practice"), 745, 0, -4, glow=rgb("E9FBFF"))
    return im


def first_win():
    im = radial(rgb("5B7BFF"), rgb("140F4A"))
    wedge_rays(im, rgb("9FB4FF"), 16, 90, 0.0, cy=C * 0.95)
    # a big faceted star behind the cup
    pts = []
    for k in range(10):
        a = -math.pi / 2 + k * math.pi / 5
        r = 400 if k % 2 == 0 else 225
        pts.append((C + math.cos(a) * r, C + 6 + math.sin(a) * r))
    for k in range(10):
        facet(im, [(C, C + 6), pts[k], pts[(k + 1) % 10]], rgb("FF8A1E") if k % 2 else rgb("D9540F"))
    shards(im, [rgb("FFFFFF"), rgb("FFD45C"), rgb("2FD3E6")], 12, 26, 150, 350, (8, 17))
    im = rim(im, rgb("FFF0B0"), rgb("FFC83D"), rgb("A05A08")).convert("RGBA")
    place(im, subject("FirstWin"), 655, 0, 4, glow=rgb("FFF3C4"))
    return im


def season1():
    im = radial(rgb("B07CFF"), rgb("220A5C"))
    wedge_rays(im, rgb("D9B8FF"), 10, 60, 0.31)
    for k, c in ((0, "FFC83D"), (1, "7A3CF0"), (2, "FFC83D")):
        y = 250 + k * 190
        facet(im, [(60, y + 330), (C, y), (S - 60, y + 330), (S - 60, y + 410), (C, y + 80), (60, y + 410)], rgb(c), 120 if c == "FFC83D" else 150)
    # arcade pixels (the season's theme)
    rng = random.Random(3)
    for _ in range(30):
        a, r, s = rng.random() * math.tau, rng.uniform(270, 420), rng.choice((14, 20, 28))
        x, y = C + math.cos(a) * r, C + math.sin(a) * r
        facet(im, [(x, y), (x + s, y), (x + s, y + s), (x, y + s)], rng.choice((rgb("FFE27A"), rgb("FF5FD2"), rgb("3CE0F0"))))
    im = rim(im, rgb("E6D0FF"), rgb("8A5CFF"), rgb("35128F")).convert("RGBA")
    place(im, subject("Season1"), 735, 6, 6, glow=rgb("E6D0FF"))
    return im


def glitched():
    im = radial(rgb("4C1A6B"), rgb("0B0618"))
    wedge_rays(im, rgb("FF4FD8"), 9, 90, 0.2)
    wedge_rays(im, rgb("3FD68A"), 9, 60, 0.45)
    shards(im, [rgb("FF4FD8"), rgb("3FD68A"), rgb("FFFFFF")], 21, 30, 270, 430, (10, 22))
    # torn strips: the whole scene slides sideways in bands
    rng = random.Random(8)
    arr = np.asarray(im).copy()
    y = 0
    while y < S:
        h = rng.choice((26, 40, 64, 92))
        if rng.random() < 0.55:
            s = rng.choice((-70, -38, 38, 70))
            arr[y : y + h] = np.roll(arr[y : y + h], s, axis=1)
            if rng.random() < 0.6:
                arr[y : y + 6, :, :3] = (255, 79, 216) if rng.random() < 0.5 else (63, 214, 138)
        y += h
    im = Image.fromarray(arr)
    im = rim(im, rgb("FFB0F0"), rgb("FF4FD8"), rgb("6A0F7E")).convert("RGBA")
    # the rim's lower half is the other glitch colour
    other = rim(Image.new("RGBA", (S, S), (0, 0, 0, 255)), rgb("C4FFDD"), rgb("3FD68A"), rgb("0B6A44")).convert("RGBA")
    yy, xx = np.mgrid[0:S, 0:S]
    r = np.hypot(xx - C, yy - C)
    sel = ((r > C - 68) & (yy > C + (xx - C) * 0.35)).astype(np.uint8) * 255
    im.paste(other, (0, 0), Image.fromarray(sel))
    sub = subject("Glitched", thr=7)
    place(im, sub, 745, 0, 0, glow=rgb("FF4FD8"))
    return im


MAKERS = {"Welcome": welcome, "Practice": practice, "FirstWin": first_win, "Season1": season1, "Glitched": glitched}
done = {n: save(f(), n) for n, f in MAKERS.items()}

sheet = Image.new("RGB", (5 * 260 + 20, 420), (32, 34, 40))
for i, n in enumerate(MAKERS):
    for size, y in ((240, 20), (64, 300)):
        m = Image.new("L", (size * 4, size * 4), 0)
        ImageDraw.Draw(m).ellipse((0, 0, size * 4 - 1, size * 4 - 1), fill=255)
        sheet.paste(done[n].resize((size, size), Image.LANCZOS), (20 + i * 260 + (240 - size) // 2, y), m.resize((size, size), Image.LANCZOS))
sheet.save(os.path.join(OUT, "preview.png"))
print("ok")
