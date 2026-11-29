"""Draft Duels Home preview: the edit list. Everything is in beats (150 BPM, 1 beat = 0.4 s = 24 frames at 60 fps)."""
import os

SRC = os.path.expanduser(r"~\Downloads\DraftDuelsVideo.mp4")
FF = os.path.expanduser(r"~\AppData\Local\npm-cache\_npx\03f2691502ea26ff\node_modules\ffmpeg-static\ffmpeg.exe")
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
FPS, BEAT, W, H = 60, 0.4, 1920, 1080
BEATS = 72
C = (960, 540)
CARDS = (960, 500)
# (beat in, beat out, source in, source out, zoom start, zoom end, zoom centre)
SHOTS = [
    (0, 7, 0.000, 2.800, 1, 1, C),        # countdown ends, throws the storm beacon (logo over the first 4 beats)
    (7, 8, 2.800, 3.485, 1, 1, C),        # ramp into the scope
    (8, 11, 3.485, 4.685, 1, 1, C),       # lightning storm, big strike on beat 10
    (11, 14, 6.170, 7.370, 1, 1, C),      # kill 13
    (14, 18, 8.050, 9.650, 1, 1, C),      # kill 16, CLUTCH
    (18, 20, 10.860, 11.660, 1, 1, C),    # molly throw
    (20, 24, 12.970, 14.570, 1, 1, C),    # kill 23
    (24, 27, 17.850, 19.050, 1, 1, C),    # fire on 25, freeze throw
    (27, 31, 19.770, 21.370, 1, 1, C),    # kill 28, firewall
    (31, 32, 21.783, 21.960, 1.16, 1.24, CARDS),   # five draft locks, one a beat
    (32, 33, 22.150, 22.320, 1.16, 1.24, CARDS),
    (33, 34, 22.517, 22.680, 1.16, 1.24, CARDS),
    (34, 35, 22.883, 23.050, 1.16, 1.24, CARDS),
    (35, 36, 23.250, 23.400, 1.16, 1.24, CARDS),
    (36, 38, 28.620, 29.420, 1, 1, C),    # beacon throw
    (38, 40, 30.020, 30.820, 1, 1, C),    # flash 39
    (40, 43, 31.080, 32.280, 1, 1, C),    # kill 42
    (43, 47, 33.750, 35.350, 1, 1, C),    # kill 45 through the firewall
    (47, 53, 35.900, 38.300, 1, 1, C),    # knife, ACE on 51
    (53, 58, 39.800, 41.800, 1, 1, C),    # kill 57
    (58, 60, 43.430, 44.230, 1, 1, C),    # kill 59
    (60, 62, 45.720, 46.520, 1, 1, C),    # kill 61
    (62, 64, 47.520, 48.320, 1, 1, C),    # last kill on 64
    (64, 66, 48.320, 48.640, 1, 1.05, C), # slow motion
    (66, 68, 48.640, 49.440, 1.05, 1.0, C),
    (68, 72, 49.685, 51.285, 1, 1, C),    # countdown 2, 1: loops into frame 0
]
PUSH = [18, 31, 36, 53, 68]               # beats where a blurred push hides a scene change
KILLS = [13, 16, 23, 28, 42, 45, 51, 57, 59, 61, 64]
BIG = {16, 51, 64}                        # round won, ACE, clutch
HITS = {10: 0.6, 25: 0.35, 39: 0.6}       # lightning, fire, lightning flash
LOCKS = [31, 32, 33, 34, 35]
