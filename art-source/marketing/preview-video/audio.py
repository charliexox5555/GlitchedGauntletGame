"""Audio pass: lifted game sound + licensed SFX + an original 150 BPM bed (synthesised here, no samples, no lyrics).
Writes out/stem_game.wav, stem_sfx.wav, stem_music.wav, mix_music.wav and mix_sfx_only.wav."""
import subprocess
import numpy as np
import soundfile as sf
from scipy.signal import butter, sosfilt, sosfiltfilt, fftconvolve, resample_poly
from edl import *

SR = 48000
TOTAL = int(round(BEATS * BEAT * SR))
PAD = SR * 4
rng = np.random.default_rng(7)
B = lambda b: int(round(b * BEAT * SR))
db = lambda x: 10 ** (x / 20)
LIB = os.path.join(ROOT, "art-source", "audio", "library", "GDC2016")
PRJ = os.path.join(ROOT, "art-source", "audio")


def filt(x, kind, fc, order=2, zero=False):
    sos = butter(order, fc, kind, fs=SR, output="sos")
    return (sosfiltfilt if zero else sosfilt)(sos, x, axis=0)


def stereo(x):
    return x if x.ndim == 2 else np.stack([x, x], 1)


def track():
    return np.zeros((TOTAL + PAD, 2))


def add(tr, x, at, gain=1.0, pan=0.0):
    x = stereo(x) * gain * np.array([min(1, 1 - pan), min(1, 1 + pan)])
    if at < 0:
        x, at = x[-at:], 0
    n = min(len(x), len(tr) - at)
    if n > 0:
        tr[at:at + n] += x[:n]


_idx = {}
for dp, _, fs in os.walk(LIB):
    for f in fs:
        _idx.setdefault(f, os.path.join(dp, f))


def sample(name, start=0.0, length=None, hp=None, lp=None, fade=0.05):
    path = _idx.get(name) or os.path.join(PRJ, name)
    x, sr = sf.read(path, always_2d=True)
    x = x[int(start * sr):int((start + length) * sr) if length else None, :2]
    if x.shape[1] == 1:
        x = np.repeat(x, 2, 1)
    if sr != SR:
        g = np.gcd(sr, SR)
        x = resample_poly(x, SR // g, sr // g, axis=0)
    if hp:
        x = filt(x, "high", hp)
    if lp:
        x = filt(x, "low", lp)
    n = min(len(x) // 2, int(fade * SR))
    x[-n:] *= np.linspace(1, 0, n)[:, None] ** 2
    k = int(0.003 * SR)
    x[:k] *= np.linspace(0, 1, k)[:, None]
    return x / (np.abs(x).max() + 1e-9)


def peak_at(x):
    """Sample index of the loudest 20 ms."""
    e = np.convolve((x ** 2).sum(1), np.ones(960), "same")
    return int(e.argmax())


# ------------------------------------------------------------------------------------------------ game sound
raw = subprocess.run([FF, "-v", "error", "-i", SRC, "-vn", "-ar", str(SR), "-ac", "2", "-f", "f32le", "-"], capture_output=True).stdout
src = np.frombuffer(raw, np.float32).reshape(-1, 2).astype(np.float64)
game = track()
for b0, b1, s0, s1, *_ in SHOTS:
    speed = (s1 - s0) / ((b1 - b0) * BEAT)
    n = B(b1) - B(b0)
    if speed > 1.3 or b0 == 66:            # the ramp gets a whoosh instead; 66 is covered by the slow-motion shot's tail
        continue
    if b0 == 64:
        n = int(1.23 * SR)
    a = int(round(s0 * SR))
    xf = int(0.008 * SR)
    seg = src[a:a + n + xf].copy()
    seg[:xf] *= np.linspace(0, 1, xf)[:, None]
    tail = int(0.25 * SR) if b0 == 64 else xf
    seg[-tail:] *= np.linspace(1, 0, tail)[:, None]
    g = 1.0
    if b0 == 0:                            # opener: hold the game sound under the logo, up for the reveal
        env = np.interp(np.arange(len(seg)) / SR, [0, 0.1, 1.2, 1.6, 9], [0.8, 0.25, 0.25, 1, 1])
        seg *= env[:, None]
    add(game, seg, B(b0), g)
game = filt(game, "high", 35) * db(25)


def compress(x, thr=-20.0, ratio=2.6, att=0.004, rel=0.12, makeup=0.0):
    lv = np.abs(x).max(1)
    hop = 48
    e = lv[:len(lv) // hop * hop].reshape(-1, hop).max(1)
    env, cur = np.zeros_like(e), 0.0
    ca, cr = np.exp(-hop / SR / att), np.exp(-hop / SR / rel)
    for i, v in enumerate(e):
        c = ca if v > cur else cr
        cur = c * cur + (1 - c) * v
        env[i] = cur
    over = np.maximum(0, 20 * np.log10(env + 1e-9) - thr)
    gr = np.repeat(db(-over * (1 - 1 / ratio) + makeup), hop)
    gr = np.pad(gr, (0, len(x) - len(gr)), mode="edge")
    return x * gr[:, None]


game = compress(game, thr=-24, ratio=3.2, makeup=4)

# ------------------------------------------------------------------------------------------------ synth kit
t_ = lambda sec: np.arange(int(sec * SR)) / SR


def kick():
    t = t_(0.32)
    ph = 2 * np.pi * np.cumsum(46 + 150 * np.exp(-t / 0.022)) / SR
    x = np.tanh(2.2 * np.sin(ph) * np.exp(-t / 0.12))
    return x + 0.35 * filt(rng.standard_normal(len(t)), "high", 2500) * np.exp(-t / 0.004)


def clap():
    t = t_(0.28)
    n = filt(rng.standard_normal(len(t)), "band", [900, 7000])
    e = sum(np.where(t >= d, np.exp(-(t - d) / 0.008), 0) for d in (0, 0.010, 0.021)) * 0.6 + np.where(t >= 0.028, np.exp(-(t - 0.028) / 0.075), 0)
    body = 0.5 * np.sin(2 * np.pi * 195 * t) * np.exp(-t / 0.045)
    return np.tanh(1.6 * (n * e + body))


def hat(dec=0.028):
    t = t_(dec * 6)
    return filt(rng.standard_normal(len(t)), "high", 8200, 4) * np.exp(-t / dec)


def bass(f, dur, f_to=None):
    t = t_(dur)
    fr = np.full(len(t), f) if f_to is None else f + (f_to - f) * np.clip((t - dur * 0.55) / (dur * 0.2), 0, 1)
    ph = 2 * np.pi * np.cumsum(fr * (1 + 0.9 * np.exp(-t / 0.018))) / SR
    env = np.exp(-t / (dur * 0.9)) * np.clip((dur - t) / 0.02, 0, 1)
    x = np.sin(ph)
    return (0.45 * np.tanh(3.2 * x) + 0.15 * x + 0.22 * np.sin(2 * ph)) * env + 0.34 * filt(np.tanh(5 * x) * env, "band", [110, 1600])


def cowbell(f, dur=0.34, bright=1.0):
    t = t_(dur)
    sq = lambda fr: sum(np.sin(2 * np.pi * fr * k * t) / k for k in (1, 3, 5, 7, 9) if fr * k < 15000)
    x = sq(f) + 0.8 * sq(f * 1.4815)
    x = filt(x, "band", [f * 0.8, min(9000, f * 9)])
    env = (0.65 * np.exp(-t / 0.035) + 0.35 * np.exp(-t / 0.14)) * np.clip(t / 0.0015, 0, 1)
    return np.tanh(1.3 * x * env * bright) * 0.6


def noise_rise(sec, f0=300, f1=9000, power=2.2):
    """White noise through a band that climbs: built in short overlapped slices."""
    n = int(sec * SR)
    x = rng.standard_normal((n, 2))
    out, hop = np.zeros((n, 2)), int(0.02 * SR)
    win = np.hanning(hop * 2)[:, None]
    for i in range(0, n - hop * 2, hop):
        fc = f0 * (f1 / f0) ** (i / n)
        out[i:i + hop * 2] += filt(x[i:i + hop * 2], "band", [fc * 0.6, min(fc * 1.7, 20000)]) * win
    return out * (np.linspace(0, 1, n)[:, None] ** power)


def boom(sec=1.2, f0=95, f1=44, drive=1.6):
    f1 = max(f1, 44)
    t = t_(sec)
    ph = 2 * np.pi * np.cumsum(f1 + (f0 - f1) * np.exp(-t / 0.07)) / SR
    return np.tanh(drive * np.sin(ph)) * np.exp(-t / (sec * 0.33)) * np.clip(t / 0.002, 0, 1)


def reverb(x, sec=1.1, wet=0.25, hp=300):
    t = t_(sec)
    ir = filt(rng.standard_normal((len(t), 2)), "high", hp) * np.exp(-t / (sec / 5))[:, None]
    ir /= np.sqrt((ir ** 2).sum(0))
    y = np.stack([fftconvolve(x[:, c], ir[:, c])[:len(x)] for c in (0, 1)], 1)
    return x + wet * y


F = {"F": 349.23, "Ab": 415.30, "Bb": 466.16, "C": 523.25, "Db": 554.37, "Eb": 311.13, "E5": 622.25}
RIFF = {0: "F", 2: "F", 3: "Ab", 5: "F", 7: "Eb", 8: "F", 10: "F", 11: "C", 13: "Bb", 15: "Ab",
        16: "F", 18: "F", 19: "Ab", 21: "F", 23: "Eb", 24: "Db", 26: "C", 28: "Bb", 30: "Ab"}
ROOTS = [43.65, 43.65, 34.65, 38.89]       # F F Db Eb, one a bar
KICK, CLAP = (0, 3, 6, 10), (4, 12)

drums, low, bell, pad = track(), track(), track(), track()


def in_(b, *spans):
    return any(a <= b < z for a, z in spans)


DR = ((4, 9.5), (10, 18), (18, 31), (36, 50.25), (53, 62))
BL = ((4, 9.5), (10, 18), (24, 31), (36, 50.25), (53, 62))
BS = ((4, 9.75), (10, 31), (36, 50.5), (53, 62))
k_, c_ = kick(), clap()
for s in range(BEATS * 4):
    b = s / 4
    st = s % 16
    bar = s // 16
    hard = in_(b, (53, 62))
    if in_(b, *DR):
        if st in KICK:
            add(drums, k_, B(b), 0.95)
        if st in CLAP:
            add(drums, c_, B(b), 0.62)
        if st % 2 == 0 or hard:
            add(drums, hat(), B(b), 0.20 if st % 4 else 0.28, pan=0.15 if st % 4 == 2 else -0.1)
        if st in (14, 15) and bar % 2:
            add(drums, hat(0.02), B(b) + int(0.05 * SR), 0.2)
        if hard and st in (2, 10):
            add(drums, hat(0.12), B(b), 0.20, 0.2)
    if in_(b, *BS) and st in KICK:
        nxt = {0: 3, 3: 3, 6: 4, 10: 6}[st] / 4 * BEAT
        add(low, bass(ROOTS[bar % 4], nxt * 0.96), B(b), 0.62)
    if in_(b, *BL) and (s % 32) in RIFF:
        f = F[RIFF[s % 32]]
        if in_(b, (24, 31)):
            f *= 0.5
        add(bell, cowbell(f, bright=1.15 if hard else 1.0), B(b), 0.40, pan=0.12 * (-1) ** s)
        if hard:
            add(bell, cowbell(f * 2, 0.2), B(b), 0.14, pan=-0.2)
# draft section 31-36: a clap on every lock, a roll into the drop
for i, b in enumerate(range(31, 36)):
    add(drums, c_, B(b), 0.5 + 0.04 * i)
    add(drums, k_, B(b), 0.85)
    add(low, bass(43.65, 0.36), B(b), 0.5)
for j in range(16):
    b = 34 + j / 8 * 1.0
    if b < 35.85:
        add(drums, hat(0.018), B(b), 0.12 + 0.016 * j)
for j in range(6):
    add(drums, clap()[:int(0.09 * SR)], B(35 + j / 8), 0.16 + 0.06 * j)
# 62-64: stutter into the last kill, air before the hit
for j in range(7):
    b = 62 + j / 4
    add(drums, k_, B(b), 0.55 + 0.05 * j)
    add(drums, c_[:int(0.1 * SR)], B(b), 0.2 + 0.05 * j)
# opener and countdown
for b, g in ((3, 0.45), (3.25, 0.5), (3.5, 0.55), (3.75, 0.6)):
    add(drums, c_[:int(0.1 * SR)], B(b), g * 0.8)
for b, n in ((3, "F"), (3.25, "Ab"), (3.5, "Bb"), (3.75, "C")):
    add(bell, cowbell(F[n]), B(b), 0.34)
for j in range(4):
    add(drums, k_, B(68 + j), 0.75)
    add(drums, hat(0.03), B(68.5 + j), 0.2)
for b, n in ((70, "F"), (70.75, "Ab"), (71, "F"), (71.5, "Bb"), (71.75, "C")):
    add(bell, cowbell(F[n] * 0.5), B(b), 0.30)
# held low chord under the tense parts
for a, z, f, g in ((0, 4, 43.65, 0.20), (51, 53, 87.3, 0.16), (31, 36, 87.3, 0.10), (64, 68, 43.65, 0.26), (68, 72, 43.65, 0.18)):
    t = t_((z - a) * BEAT)
    saw = sum(((t * f * d) % 1) * 2 - 1 for d in (0.994, 1.0, 1.006))
    add(pad, filt(saw, "low", 420) * np.minimum(1, t / 0.15) * np.clip((t[-1] - t) / 0.1, 0, 1), B(a), g)
bell = reverb(bell, 0.9, 0.22)
drums = reverb(drums, 0.5, 0.06, 700)
# kick ducks bass, bells and pad
pump = np.ones(TOTAL + PAD)
for s in range(BEATS * 4):
    if in_(s / 4, *DR) and s % 16 in KICK:
        i = B(s / 4)
        n = int(0.16 * SR)
        pump[i:i + n] = np.minimum(pump[i:i + n], np.linspace(0.45, 1, n) ** 0.8)
music = drums * 0.9 + (low * 0.85 + bell * 0.85 + pad) * pump[:, None]
for a, z, f0 in ((0.6, 4, 400), (32, 36, 300), (48.5, 51, 400), (61.5, 63.8, 400), (69, 72, 300)):
    add(music, noise_rise((z - a) * BEAT, f0), B(a), 0.5)
music = filt(np.tanh(1.25 * music) / 1.1, "high", 42)
music = music + 0.35 * filt(music, "high", 2200, 1)
# room for the two big stops
hush = np.ones(TOTAL + PAD)
for a, z, g in ((50.5, 51.0, 0.0), (63.75, 64.0, 0.0)):
    hush[B(a):B(z)] = g
hush = np.convolve(hush, np.ones(480) / 480, "same")
music *= hush[:, None]

# ------------------------------------------------------------------------------------------------ effects
sfx = track()


def hit(x, beat, gain, lead=None, pan=0.0):
    add(sfx, x, int(round(beat * BEAT * SR)) - (peak_at(x) if lead is None else int(lead * SR)), gain, pan)


wh = [sample("Whoosh_Rod_Pole_022.wav", hp=90), sample("Swoosh_Rope_Whip_075.wav", hp=120), sample("Whoosh_Cloth_Leather_Fight_174.wav", hp=90)]
passby = sample("Whoosh_ShaverPassBy_005.wav", 0.9, 1.4, hp=150, fade=0.4)
drum = sample("Impact_Drum Hit_03.wav", 0.1, 1.2, lp=900, fade=0.6)
imp = sample("Bluezone-BC0212-impact-007.wav", 0, 2.2, fade=1.2)
bigboom = sample("Impact_Boom_Distorted_02.wav", 0.02, 2.4, lp=2500, fade=1.4)
cine = sample("CHT2_Cinematic_Hit_096.wav", 2.1, 3.0, fade=1.8)
strike = sample("powers/shock_strike.wav")
bolt = sample("powers/shock_storm_bolt.wav")
click = sample("ui/UiClick_Soft.wav")
# logo
hit(passby, 0.25, 0.40)
hit(wh[0], 0.85, 0.30)
hit(drum, 1.0, 0.55, lead=0.06)
add(sfx, filt(clap()[:int(0.12 * SR)], "low", 3500), B(1), 0.40)
hit(click, 1.0, 0.45)
hit(wh[2], 1.75, 0.34)
hit(imp, 2.0, 0.62, lead=0.02)
add(sfx, boom(1.0, 100, 36), B(2), 0.60)
hit(passby, 3.55, 0.50)
hit(wh[1], 3.75, 0.34)
# ramp into the scope
hit(wh[0], 7.6, 0.42)
for i, b in enumerate(PUSH):
    hit(wh[i % 3], b, 0.48)
    hit(passby, b, 0.16)
# lightning, fire
hit(strike, 10, 0.42, lead=0.01)
hit(bolt, 39, 0.42, lead=0.01)
add(sfx, boom(0.8, 80, 36), B(10), 0.35)
add(sfx, boom(0.8, 80, 36), B(39), 0.35)
hit(filt(passby, "low", 2500), 25, 0.30)
# kills: the game's own kill sound stays in front, this adds the weight under it
for k in KILLS:
    g = 1.0 if k in BIG else 0.72
    add(sfx, boom(0.55, 110, 42, 1.4), B(k), 0.52 * g)
    hit(drum, k, 0.34 * g, lead=0.06)
hit(bigboom, 16, 0.38, lead=0.06)
hit(bigboom, 51, 0.48, lead=0.06)
hit(imp, 51, 0.36, lead=0.02)
hit(cine, 64, 0.42)
add(sfx, boom(1.4, 130, 44, 2.0), B(64), 0.46)
for b in LOCKS:
    hit(click, b + 0.02, 0.38)
# slow motion: pitch falls away, then a swell back to speed
t = t_(0.8)
add(sfx, filt(np.sin(2 * np.pi * np.cumsum(60 + 260 * np.exp(-t / 0.22)) / SR) * np.exp(-t / 0.35), "low", 800), B(64), 0.28)
rev = imp[:int(0.9 * SR)][::-1] * np.linspace(0, 1, min(len(imp), int(0.9 * SR)))[:, None] ** 2
add(sfx, rev, B(66) - len(rev), 0.30)

sfx = filt(sfx, "high", 40)
# ------------------------------------------------------------------------------------------------ mix
def env_of(x, sec=0.05):
    n = int(sec * SR)
    return np.sqrt(np.convolve((x ** 2).mean(1), np.ones(n) / n, "same"))


def follow(e, att=0.01, rel=0.18):
    hop = 96
    v = e[:len(e) // hop * hop].reshape(-1, hop).max(1)
    out, cur = np.zeros_like(v), 0.0
    ca, cr = np.exp(-hop / SR / att), np.exp(-hop / SR / rel)
    for i, x in enumerate(v):
        c = ca if x > cur else cr
        cur = c * cur + (1 - c) * x
        out[i] = cur
    out = np.repeat(out, hop)
    return np.pad(out, (0, len(e) - len(out)), mode="edge")


side = follow(env_of(game) + 0.6 * env_of(sfx))
duck = db(-np.clip((20 * np.log10(side + 1e-6) + 26) * 0.55, 0, 6))
kill_duck = np.ones(TOTAL + PAD)
for k in KILLS:
    n = int(0.22 * SR)
    kill_duck[B(k):B(k) + n] = np.minimum(kill_duck[B(k):B(k) + n], np.linspace(0.45, 1, n))
music_m = music * (duck * kill_duck)[:, None] * db(-9.5)
game = game + 0.25 * filt(game, "high", 1800, 1)
gm, sm = game * db(1.5), sfx * db(-7.0)


def limit(x, ceil_db=-2.2, look=0.004, rel=0.09):
    """Look-ahead peak limiter on 4x oversampled peaks."""
    up = np.abs(resample_poly(x, 4, 1, axis=0)).max(1).reshape(-1, 4).max(1)
    need = np.minimum(1, db(ceil_db) / (up + 1e-9))
    L_ = int(look * SR)
    m = np.minimum.reduce([np.roll(need, -j) for j in range(0, L_, 6)] + [need])
    g, cur = np.empty_like(m), 1.0
    c = np.exp(-1 / (rel * SR))
    for i, v in enumerate(m):
        cur = v if v < cur else 1 - (1 - cur) * c if (1 - (1 - cur) * c) < v else v
        g[i] = cur
    g = np.convolve(g, np.ones(L_ // 2) / (L_ // 2), "same")
    return x * np.minimum(g, 1)[:, None]


def lufs(path):
    r = subprocess.run([FF, "-hide_banner", "-i", path, "-af", "ebur128=peak=true", "-f", "null", "-"], capture_output=True, text=True, errors="replace").stderr
    tail = r[r.rindex("Summary"):]
    grab = lambda k: float(tail.split(k)[1].split()[0])
    return grab("I:"), grab("LRA:"), grab("Peak:")


def wrap_tail(x):
    """The sound that rings past the end is folded onto the start so the loop has no hole."""
    y = x[:TOTAL].copy()
    n = min(PAD, int(0.35 * SR))
    y[:n] += x[TOTAL:TOTAL + n] * np.linspace(1, 0, n)[:, None]
    return y


out = os.path.join(HERE, "out")
for name, mix in (("mix_music", gm + sm + music_m), ("mix_sfx_only", gm * db(1) + sm)):
    x = wrap_tail(mix)
    path = os.path.join(out, name + ".wav")
    g = 0.0
    for _ in range(5):
        sf.write(path, limit(x * db(g)), SR, subtype="PCM_24")
        i, lra, tp = lufs(path)
        if abs(i + 14) < 0.15:
            break
        g += -14 - i
    print(f"{name}: {i:.1f} LUFS, LRA {lra:.1f}, true peak {tp:.1f} dBTP, gain {g:+.1f} dB")
for name, x in (("stem_game", gm), ("stem_sfx", sm), ("stem_music", music_m)):
    sf.write(os.path.join(out, name + ".wav"), wrap_tail(x).clip(-1, 1), SR, subtype="PCM_24")
    r = wrap_tail(x)
    print(f"{name}: rms {20 * np.log10(np.sqrt((r ** 2).mean()) + 1e-9):.1f} dB, peak {20 * np.log10(np.abs(r).max() + 1e-9):.1f} dB")
