"""Picture pass: cuts, beat-synced kill punches, blurred pushes and the logo opener. python render.py [--preview]"""
import math, subprocess, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from edl import *

N = BEATS * 24
PREVIEW = "--preview" in sys.argv
OUT = os.path.join(HERE, "out", "_video.mp4")
os.makedirs(os.path.dirname(OUT), exist_ok=True)


PATCHES = ((0, 47, 116, 91), (1674, 4, 1780, 42))   # owner-only ADMIN button, server/fps readout (x0, y0, x1, y1)


def blur1(a, n):
    k = np.ones(n) / n
    p = np.pad(a, ((n // 2, n // 2), (0, 0)), mode="edge")
    return np.stack([np.convolve(p[:, c], k, "valid") for c in range(3)], 1)


def patch(a):
    """Fill the owner-only overlays from wide, smoothed borders (ffmpeg's delogo samples one pixel row and smears the codec halo)."""
    for x0, y0, x1, y1 in PATCHES:
        w, h = x1 - x0, y1 - y0
        reg = lambda ya, yb, xa, xb, ax: a[ya:yb, xa:xb].astype(np.float32).mean(ax)
        top, bot = blur1(reg(y0 - 3, y0, x0, x1, 0), 9), blur1(reg(y1, y1 + 4, x0, x1, 0), 9)
        right = blur1(reg(y0, y1, x1, x1 + 4, 1), 7)
        left = blur1(reg(y0, y1, max(0, x0 - 4), max(4, x0), 1), 7)
        yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
        ws = [(yy + 1) ** -2 * 0.5, (h - yy) ** -2.0, (xx + 1) ** -2, (w - xx) ** -2.0]
        tot = sum(ws)
        fill = (ws[0][..., None] * top[None] + ws[1][..., None] * bot[None] + ws[2][..., None] * left[:, None] + ws[3][..., None] * right[:, None]) / tot[..., None]
        fill = np.asarray(Image.fromarray(fill.clip(0, 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(2.5)))
        a[y0:y1, x0:x1] = fill
    return a


class Reader:
    """Sequential source frames of one shot at 60 fps."""

    def __init__(s, t0, t1):
        s.f0 = int(round(t0 * FPS))
        n = int(math.ceil((t1 - t0) * FPS)) + 3
        s.p = subprocess.Popen(
            [FF, "-v", "error", "-ss", f"{max(0, s.f0 / FPS - 0.004):.4f}", "-i", SRC, "-frames:v", str(n), "-an", "-vf",
             "eq=contrast=1.04:saturation=1.07,scale=in_color_matrix=bt709:flags=accurate_rnd+full_chroma_int",
             "-pix_fmt", "rgb24", "-f", "rawvideo", "-"], stdout=subprocess.PIPE, bufsize=W * H * 3)
        s.i, s.cur, s.img = s.f0 - 1, None, None

    def get(s, idx):
        idx = max(idx, s.f0)
        while s.i < idx:
            b = s.p.stdout.read(W * H * 3)
            if len(b) < W * H * 3:
                break
            s.cur, s.i, s.img = b, s.i + 1, None
        if s.img is None:
            s.img = patch(np.frombuffer(s.cur, np.uint8).reshape(H, W, 3).copy())
        return s.img

    def close(s):
        s.p.stdout.close()
        s.p.kill()
        s.p.wait()


def zoom(a, sc, cx, cy, dx=0.0, dy=0.0):
    if sc <= 1.0005:
        return a
    w, h = W / sc, H / sc
    x0 = min(max(cx - cx / sc + dx, 0), W - w)
    y0 = min(max(cy - cy / sc + dy, 0), H - h)
    return np.asarray(Image.fromarray(a).transform((W, H), Image.AFFINE, (1 / sc, 0, x0, 0, 1 / sc, y0), Image.BICUBIC))


def smooth(p):
    p = min(max(p, 0), 1)
    return p * p * (3 - 2 * p)


def quint_out(p):
    p = min(max(p, 0), 1)
    return 1 - (1 - p) ** 5


def quint_in(p):
    p = min(max(p, 0), 1)
    return p ** 5


def cubic_io(p):
    p = min(max(p, 0), 1)
    return 4 * p ** 3 if p < 0.5 else 1 - (-2 * p + 2) ** 3 / 2


# ---------------------------------------------------------------- logo layers (approved Draft Ticket, Lobby Gold)
L = os.path.join(ROOT, "art-source", "ui", "draft-duels", "draft-ticket-lobby-gold")
full = Image.open(os.path.join(L, "draft-ticket-lobby-gold.png")).convert("RGBA")


def up(n):
    return np.asarray(Image.open(os.path.join(L, "ui", n)).convert("RGBA").resize(full.size, Image.LANCZOS)).astype(np.float32)


f_, t_, d_ = np.asarray(full).astype(np.float32), up("draft-ticket.png"), up("duels.png")
ticket = np.where((t_[..., 3:] > 250) & (np.abs(f_ - t_).max(-1, keepdims=True) < 45), f_, t_)
duels = np.where(t_[..., 3:] < 3, f_, d_)
LW = 1500
LH = round(820 * LW / 2000)
LX, LY = (W - LW) // 2, (H - LH) // 2 - 6


def fit(a):
    return Image.fromarray(a.clip(0, 255).astype(np.uint8)).resize((LW, LH), Image.LANCZOS)


ticket, duels, full = fit(ticket), fit(duels), full.resize((LW, LH), Image.LANCZOS)


def put(base, im, sc, pivot, dx, dy, op, ang=0.0):
    """Composite a layer scaled and turned about a pivot (fractions of the logo canvas)."""
    if op <= 0:
        return
    px, py = pivot[0] * LW, pivot[1] * LH
    if ang:
        im = im.rotate(ang, Image.BICUBIC, center=(px, py))
    if abs(sc - 1) > 1e-3:
        im = im.resize((max(1, round(LW * sc)), max(1, round(LH * sc))), Image.BICUBIC)
    if op < 1:
        im = im.copy()
        im.putalpha(im.getchannel("A").point(lambda v: int(v * op)))
    tmp = Image.new("RGBA", base.size)
    tmp.paste(im, (round(LX + dx + px * (1 - sc)), round(LY + dy + py * (1 - sc))))
    base.alpha_composite(tmp)


SK = 0.36                                  # slant of every edge, px of x per px of y


def slant(x0, x1):
    k = SK * H / 2
    return [(x0 + k, 0), (x1 + k, 0), (x1 - k, H), (x0 - k, H)]


def band(x0, x1):
    m = Image.new("L", (W, H))
    if x1 > x0:
        big = Image.new("L", (W * 2, H * 2))
        ImageDraw.Draw(big).polygon([(x * 2, y * 2) for x, y in slant(x0, x1)], fill=255)
        m = big.resize((W, H), Image.BILINEAR)
    return m


GOLD, DARK, DEEP, CREAM = (255, 210, 63), (25, 24, 29), (203, 147, 44), (255, 247, 233)
X0 = -SK * H / 2 - 110
SPAN = W + SK * H + 220
T_TICKET, T_DUELS = 0.40, 0.80             # landing times: beats 1 and 2


def opener(a, f):
    """Frames 0-99: charcoal slab wipes in, the ticket stamps on beat 1, DUELS lands on beat 2, the slab wipes out on beat 4."""
    t = f / FPS
    enter, leave = quint_out((t + 1 / 60) / 0.36), cubic_io((t - 1.22) / 0.42)
    if leave >= 1:
        return a
    lead = X0 + SPAN * enter
    trail = X0 + (SPAN + 200) * leave
    img = Image.fromarray(a)
    small = img.resize((W // 8, H // 8), Image.BILINEAR).filter(ImageFilter.GaussianBlur(4)).resize((W, H), Image.BICUBIC)
    slab = Image.blend(small, Image.new("RGB", (W, H), DARK), 0.86)
    st = Image.new("L", (W // 2, H // 2))
    d = ImageDraw.Draw(st)
    off = (t * 190) % 320
    for i in range(-3, 10):
        x = i * 320 + off
        d.polygon([(px / 2, py / 2) for px, py in slant(x, x + 120)], fill=78)
    slab.paste((70, 65, 76), (0, 0, W, H), st.resize((W, H), Image.BILINEAR))
    slab = slab.convert("RGBA")
    grow = 1 + 0.010 * max(0, t - T_DUELS) + 0.20 * quint_in((t - 1.10) / 0.50)
    for s0, side, dy_, ln, th, col in ((0.00, -1, -70, 300, 20, GOLD), (0.02, 1, 40, 340, 20, GOLD), (0.05, -1, 70, 180, 12, CREAM), (0.04, 1, -60, 160, 12, CREAM)):
        sp = (t - T_DUELS + 0.06 - s0) / 0.40  # slanted shards thrown out from behind the logo as DUELS lands
        if 0 < sp < 1:
            e = quint_out(sp)
            xh = W / 2 + side * (260 + 820 * e)
            ln_ = ln * (1 - e) + 14
            y_ = LY + LH * 0.60 + dy_
            sh_ = Image.new("RGBA", (W, H))
            ImageDraw.Draw(sh_).polygon([(xh + SK * th / 2, y_ - th / 2), (xh - side * ln_ + SK * th / 2, y_ - th / 2),
                                         (xh - side * ln_ - SK * th / 2, y_ + th / 2), (xh - SK * th / 2, y_ + th / 2)], fill=col + (int(255 * (1 - sp ** 3)),))
            slab.alpha_composite(sh_)
    dp = quint_out((t - 0.52) / 0.28)
    punch = 1 + 0.025 * math.exp(-((t - T_DUELS) / 0.07) ** 2)
    put(slab, duels, grow * punch, (0.5, 0.60), 0, (1 - dp) * LH * 0.30, min(1, max(0, (t - 0.50) / 0.08)))
    tp = quint_out((t - 0.16) / 0.24)
    if t >= 0.16:
        settle = 0.02 * math.exp(-max(0, t - T_TICKET) / 0.07)
        put(slab, ticket, grow * (1 + 0.26 * (1 - tp) + settle), (0.5, 0.60) if tp >= 1 else (0.5, 0.25),
            -(1 - tp) * 230, -(1 - tp) * 170, min(1, (t - 0.16) / 0.07), (1 - tp) * 7)
    gp = (t - 0.84) / 0.36                  # glint across the settled logo
    if 0 < gp < 1:
        gx = LX - 260 + (LW + 520) * smooth(gp)
        al = Image.new("L", (W, H))
        big = full.resize((round(LW * grow), round(LH * grow)), Image.BICUBIC)
        lum = np.asarray(big.convert("RGBA")).astype(np.float32)
        fg = Image.fromarray(((lum[..., 1] / 255 - 0.45).clip(0, 0.4) / 0.4 * lum[..., 3]).astype(np.uint8))  # faces only, never the dark outline
        al.paste(fg, (round(LX + 0.5 * LW * (1 - grow)), round(LY + 0.6 * LH * (1 - grow))))
        m = np.asarray(band(gx - 48, gx + 48)).astype(np.uint32) * np.asarray(al) // 255 * 170 // 255
        slab.paste((255, 255, 255, 255), (0, 0, W, H), Image.fromarray(m.astype(np.uint8)))
    slab = slab.convert("RGB")
    for t0, amp in ((T_TICKET, 6), (T_DUELS, 12)):
        dt = t - t0
        if 0 <= dt < 0.3:
            q = amp * math.exp(-dt / 0.06)
            slab = slab.transform((W, H), Image.AFFINE, (0.97, 0, W * 0.015 + q * math.sin(dt * 110), 0, 0.97, H * 0.015 + q * math.cos(dt * 95)), Image.BILINEAR, fillcolor=DARK)
    base = img.copy()
    base.paste(slab, (0, 0), band(trail, lead))
    if enter < 0.999:
        base.paste(DEEP, (0, 0, W, H), band(lead - 104, lead - 74))
        base.paste(GOLD, (0, 0, W, H), band(lead - 74, lead))
    if leave > 0:
        base.paste(GOLD, (0, 0, W, H), band(trail - 160, trail))
        base.paste(CREAM, (0, 0, W, H), band(trail - 196, trail - 176))
    return np.asarray(base)


def fx(f):
    s, flash, dx, dy = 1.0, 0.0, 0.0, 0.0
    for k in KILLS + list(HITS):
        dt = (f - k * 24) / FPS
        if 0 <= dt < 0.5:
            amp = 1.5 if k in BIG else HITS.get(k, 1.0)
            e = math.exp(-dt / 0.085)
            s += 0.045 * amp * e
            flash += 0.16 * amp * math.exp(-dt / 0.035)
            q = 0.30 * 0.045 * amp * e * W
            dx += q * math.sin(dt * 95)
            dy += q * 0.6 * math.cos(dt * 120)
    for k in LOCKS:
        dt = (f - k * 24) / FPS
        if 0 <= dt < 0.4:
            s += 0.05 * math.exp(-dt / 0.06)
    return s, flash, dx, dy


def shot_at(f):
    return next(s for s in SHOTS if s[0] * 24 <= f < s[1] * 24)


def frame(sh, rd, f):
    p = (f - sh[0] * 24) / ((sh[1] - sh[0]) * 24)
    t = sh[2] + p * (sh[3] - sh[2])
    speed = (sh[3] - sh[2]) / ((sh[1] - sh[0]) * BEAT)
    i = int(round(t * FPS))
    a = rd.get(i)
    if speed > 1.3:
        a = ((a.astype(np.uint16) + rd.get(i + 1)) // 2).astype(np.uint8)
    s, fl, dx, dy = fx(f)
    z = sh[4] + (sh[5] - sh[4]) * quint_out(p)
    a = zoom(a, z * s, *sh[6], dx, dy)
    if fl > 0.01:
        a = (a.astype(np.float32) * (1 + 0.7 * min(fl, 0.3))).clip(0, 255).astype(np.uint8)  # gain, so the scope's black stays black
    return a


def first_frame(beat):
    sh = shot_at(beat * 24)
    rd = Reader(sh[2], sh[2] + 0.05)
    a = frame(sh, rd, beat * 24).copy()
    rd.close()
    return a


HALF = 6


def push(ao, ai, p0, p1, K=28):
    strip = np.concatenate([ai, ao], 1)
    acc = np.zeros((H, W, 3), np.uint32)
    for j in range(K):
        x = int(round(W * smooth(p0 + (p1 - p0) * (j + 0.5) / K)))
        acc += strip[:, W - x:2 * W - x]
    return (acc // K).astype(np.uint8)


def main():
    enc = subprocess.Popen(
        [FF, "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}", "-r", "60", "-i", "-", "-vf",
         "scale=out_color_matrix=bt709:out_range=tv:flags=accurate_rnd+full_chroma_int", "-c:v", "libx264", "-preset",
         "veryfast" if PREVIEW else "slow", "-crf", "16", "-maxrate", "40M", "-bufsize", "60M", "-pix_fmt", "yuv420p",
         "-color_range", "tv", "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", OUT], stdin=subprocess.PIPE)
    rd = cur = last = nxt = None
    for f in range(N):
        sh = shot_at(f)
        if sh is not cur:
            if rd:
                rd.close()
            rd, cur = Reader(sh[2], sh[3]), sh
        res = a = frame(sh, rd, f)
        cut = next((c for c in PUSH if c * 24 - HALF <= f < c * 24 + HALF), None)
        if cut is not None:
            q = f - (cut * 24 - HALF)
            if f < cut * 24:
                if q == 0:
                    nxt = first_frame(cut)
                last = a.copy()
                res = push(a, nxt, q / (2 * HALF), (q + 1) / (2 * HALF))
            else:
                res = push(last, a, q / (2 * HALF), (q + 1) / (2 * HALF))
        if f < 100:
            res = opener(res, f)
        enc.stdin.write(np.ascontiguousarray(res).tobytes())
        if f % 240 == 0:
            print(f, flush=True)
    enc.stdin.close()
    enc.wait()
    rd.close()
    print("picture done, exit", enc.returncode)


if __name__ == "__main__":
    main()
