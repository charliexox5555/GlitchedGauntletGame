"""Textures for the arena portal (the card gate). Writes art-source/vfx/portal/*.png; all white or grey, tinted in code,
except the slanted map pictures (pic_<MapId>), which are our own vote pictures cut to the card's outline.

    python tools/vfx/make_portal_vfx.py
"""
import math
import os
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "art-source", "vfx", "portal")
PICS = os.path.join(ROOT, "art-source", "ui", "mapvote", "release-v2")
os.makedirs(OUT, exist_ok=True)
W, H, LEAN = 16.5, 21.5, 12.0
SS = 4


def slant(w, h, lean=LEAN):
    s = h * math.tan(math.radians(lean))
    return [(-w / 2 - s / 2, 0), (w / 2 - s / 2, 0), (w / 2 + s / 2, h), (-w / 2 + s / 2, h)]


def unit(a, b):
    d = math.hypot(b[0] - a[0], b[1] - a[1])
    return ((b[0] - a[0]) / d, (b[1] - a[1]) / d)


def offset(p, d):
    out = []
    n = len(p)
    for i in range(n):
        a, b = unit(p[i - 1], p[i]), unit(p[i], p[(i + 1) % n])
        na, nb = (a[1], -a[0]), (b[1], -b[0])
        k = 1 + na[0] * nb[0] + na[1] * nb[1]
        out.append((p[i][0] + (na[0] + nb[0]) / k * d, p[i][1] + (na[1] + nb[1]) / k * d))
    return out


def cut(p, r):
    out = []
    n = len(p)
    for i in range(n):
        a, b = unit(p[i], p[i - 1]), unit(p[i], p[(i + 1) % n])
        out += [(p[i][0] + a[0] * r[i], p[i][1] + a[1] * r[i]), (p[i][0] + b[0] * r[i], p[i][1] + b[1] * r[i])]
    return out


def white(alpha, name):
    a = Image.fromarray(np.clip(alpha, 0, 255).astype("uint8"), "L") if not isinstance(alpha, Image.Image) else alpha
    im = Image.new("RGBA", a.size, (255, 255, 255, 0))
    im.putalpha(a)
    im.save(os.path.join(OUT, name + ".png"))


def poly_px(p, size, box, pad=0.0):
    x0, y0, x1, y1 = box
    s = min(size[0] * (1 - 2 * pad) / (x1 - x0), size[1] * (1 - 2 * pad) / (y1 - y0))
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    return [(size[0] / 2 + (x - cx) * s, size[1] / 2 - (y - cy) * s) for x, y in p]


def bbox(p):
    return min(x for x, _ in p), min(y for _, y in p), max(x for x, _ in p), max(y for _, y in p)


# the opening's outline
OPEN = cut(slant(W, H), [1.5, 0.9, 2.6, 0.9])


def frame():
    """one card frame, for the walk-in moment on screen: a hard outline with a thin second line inside"""
    size = (820 * 2, 1024 * 2)
    im = Image.new("L", size, 0)
    d = ImageDraw.Draw(im)
    b = bbox(OPEN)
    outer = poly_px(OPEN, size, b, 0.02)
    raw = slant(W, H)
    i1 = poly_px(cut(offset(raw, -0.62), [1.25, 0.7, 2.3, 0.7]), size, b, 0.02)
    i2 = poly_px(cut(offset(raw, -0.86), [1.15, 0.65, 2.2, 0.65]), size, b, 0.02)
    i3 = poly_px(cut(offset(raw, -0.98), [1.12, 0.62, 2.15, 0.62]), size, b, 0.02)
    d.polygon(outer, fill=255)
    d.polygon(i1, fill=0)
    d.polygon(i2, fill=150)
    d.polygon(i3, fill=0)
    white(im.resize((820, 1024), Image.LANCZOS), "frame")


def card():
    """a whole card, filled (the last one covers the screen)"""
    size = (820 * 2, 1024 * 2)
    im = Image.new("L", size, 0)
    ImageDraw.Draw(im).polygon(poly_px(OPEN, size, bbox(OPEN), 0.02), fill=255)
    white(im.resize((820, 1024), Image.LANCZOS), "card")


def mini():
    size = (512, 512)
    im = Image.new("L", size, 0)
    d = ImageDraw.Draw(im)
    p = cut(slant(1.75, 2.55), [0.14, 0.1, 0.36, 0.1])
    b = bbox(p)
    d.polygon(poly_px(p, size, b, 0.1), fill=255)
    d.polygon(poly_px(cut(offset(slant(1.75, 2.55), -0.2), [0.1, 0.06, 0.28, 0.06]), size, b, 0.1), fill=70)
    white(im.resize((128, 128), Image.LANCZOS), "mini")


def flow():
    """thin light strokes running up, pointed at both ends, seamless in V; sparse, crisp (no haze)"""
    w, h = 512, 1024
    r = random.Random(5)
    a = np.zeros((h * 2, w * 2))
    im = Image.new("L", (w * 2, h * 2), 0)
    d = ImageDraw.Draw(im)
    for _ in range(46):
        x, y = r.uniform(0, w * 2), r.uniform(0, h * 2)
        L, t = r.uniform(90, 520), r.uniform(1.2, 4.2)
        v = int(r.uniform(90, 255))
        for dy in (-h * 2, 0, h * 2):
            d.polygon([(x, y + dy), (x + t, y + dy + L * 0.22), (x, y + dy + L), (x - t, y + dy + L * 0.22)], fill=v)
    white(im.resize((w, h), Image.LANCZOS), "flow")


def deal():
    """card outlines of mixed sizes adrift, seamless both ways"""
    n = 1024
    r = random.Random(9)
    im = Image.new("L", (n * 2, n * 2), 0)
    d = ImageDraw.Draw(im)
    placed = []
    tries = 0
    while len(placed) < 26 and tries < 900:
        tries += 1
        s = r.choice([46, 70, 70, 104, 150])
        x, y = r.uniform(0, n * 2), r.uniform(0, n * 2)
        if any(math.hypot(min(abs(x - a), n * 2 - abs(x - a)), min(abs(y - b), n * 2 - abs(y - b))) < (s + c) * 1.05 for a, b, c in placed):
            continue
        placed.append((x, y, s))
        v = int(r.uniform(70, 230))
        shape = cut(slant(1.3, 1.9), [0.1, 0.07, 0.26, 0.07])
        inner = cut(offset(slant(1.3, 1.9), -0.085), [0.07, 0.05, 0.22, 0.05])
        solid = r.random() < 0.18
        for ox in (-n * 2, 0, n * 2):
            for oy in (-n * 2, 0, n * 2):
                d.polygon([(x + px * s + ox, y - (py - 0.95) * s + oy) for px, py in shape], fill=v)
                if not solid:
                    d.polygon([(x + px * s + ox, y - (py - 0.95) * s + oy) for px, py in inner], fill=0)
    white(im.resize((n, n), Image.LANCZOS), "deal")


def rim():
    """a soft even light inside the card's outline (the surface's edge), clear middle"""
    size = (820, 1024)
    im = Image.new("L", size, 0)
    ImageDraw.Draw(im).polygon(poly_px(OPEN, size, bbox(OPEN), 0.0), fill=255)
    hard = np.asarray(im).astype(float) / 255
    soft = np.asarray(im.filter(ImageFilter.GaussianBlur(60))).astype(float) / 255
    a = hard * np.clip(1.25 - soft * 1.28, 0, 1) ** 1.3
    white(a * 255, "rim")


def pics():
    raw = offset(slant(W, H), -2.76)
    p = cut(raw, [0.55, 0.36, 1.15, 0.36])
    b = bbox(p)
    sc = 46
    size = (int((b[2] - b[0]) * sc), int((b[3] - b[1]) * sc))
    for name, src in (("BigArena", "BigArena"), ("Dockyard", "Dockyard"), ("CanyonOutpost", "CanyonOutpost"), ("Foundry4", "Foundry4")):
        f = os.path.join(PICS, src + ".jpg")
        if not os.path.exists(f):
            f = os.path.join(ROOT, "art-source", "ui", "mapvote", "release", src + ".jpg")
        if not os.path.exists(f):
            print("no picture for", name)
            continue
        im = Image.open(f).convert("RGB")
        w = int(im.height * size[0] / size[1])
        x = (im.width - w) // 2
        im = im.crop((x, 0, x + w, im.height)).resize(size, Image.LANCZOS)
        m = Image.new("L", (size[0] * SS, size[1] * SS), 0)
        ImageDraw.Draw(m).polygon([(px * SS, py * SS) for px, py in poly_px(p, size, b)], fill=255)
        # bleed the colours under the edge so no dark fringe shows
        im.putalpha(m.resize(size, Image.LANCZOS))
        im.save(os.path.join(OUT, f"pic_{name}.png"))
    print("pic box (studs):", round(b[2] - b[0], 3), round(b[3] - b[1], 3), "centre", round((b[0] + b[2]) / 2, 3), round((b[1] + b[3]) / 2, 3))


if __name__ == "__main__":
    frame()
    card()
    mini()
    flow()
    deal()
    rim()
    pics()
