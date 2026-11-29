"""How the three stems sit against each other, per section and at each kill."""
import soundfile as sf, numpy as np
from edl import *
S={n:sf.read(os.path.join(HERE,'out',f'stem_{n}.wav'))[0] for n in ('game','sfx','music')}
d=lambda x: 20*np.log10(np.sqrt((x**2).mean())+1e-9)
for a,z in ((0,4),(4,11),(11,18),(18,24),(24,31),(31,36),(36,47),(47,53),(53,62),(62,64),(64,66),(66,68),(68,72)):
    i,j=int(a*.4*48000),int(z*.4*48000); print(f"beats {a:2}-{z:2}  "+"  ".join(f"{n} {d(x[i:j]):6.1f}" for n,x in S.items()))
for k in KILLS:
    i=int(k*.4*48000); print(f"kill {k:2}  "+"  ".join(f"{n} {d(x[i:i+9600]):6.1f}" for n,x in S.items()))
m=sf.read(os.path.join(HERE,'out','mix_music.wav'))[0]; print('loop join', np.abs(m[0]-m[-1]).max().round(4), 'len', len(m)/48000, 'L/R corr', np.corrcoef(m[:,0],m[:,1])[0,1].round(3))
lo=np.abs(np.fft.rfft(m.mean(1)))**2; fr=np.fft.rfftfreq(len(m),1/48000)
for a,z in ((20,60),(60,120),(120,250),(250,500),(500,2000),(2000,6000),(6000,20000)): print(f"{a}-{z} Hz {10*np.log10(lo[(fr>=a)&(fr<z)].sum()/lo.sum()):5.1f} dB")
