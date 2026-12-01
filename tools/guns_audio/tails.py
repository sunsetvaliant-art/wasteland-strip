# 0.2.90: the place's own answer to a shot (played on top of the gun's close layer), a bullet's snap and whizz.
#   tail_open    open paddock: a dry rolling rumble that drags out low for 2-3 s
#   tail_forest  forest: dense quick scatter, bright, gone in about 1.2 s
#   tail_town    hard walls: a couple of slaps then a short ring
#   tail_indoor  a room: tight, boomy, 0.4 s
#   snap         a supersonic bullet passing close: the N-wave crack (sharp, 0.3 ms rise), a little ring after
#   whiz         a subsonic one going by: a short buzzy whoosh
import numpy as np, subprocess, os, sys
import scipy.io.wavfile as w
from scipy.signal import butter, sosfilt
SR = 44100; out = sys.argv[1]; os.makedirs(out, exist_ok=True)
rng = np.random.default_rng(11)
def lp(x, hz, o=2): return sosfilt(butter(o, hz/(SR/2), 'low', output='sos'), x)
def hp(x, hz, o=2): return sosfilt(butter(o, hz/(SR/2), 'high', output='sos'), x)
def bp(x, a, b, o=2): return sosfilt(butter(o, [a/(SR/2), b/(SR/2)], 'band', output='sos'), x)
def save(name, x):
    x = x / (np.abs(x).max() + 1e-9) * 0.9
    n = int(0.01*SR); x[-n:] *= np.linspace(1, 0, n)
    p = f"{out}/{name}.wav"; w.write(p, SR, (x*32767).astype(np.int16))
    subprocess.run(["ffmpeg","-v","error","-y","-i",p,"-c:a","libvorbis","-q:a","4",p[:-4]+".ogg"]); os.remove(p); print(name, round(len(x)/SR,2))
def env(n, rise, t60):
    t = np.arange(n)/SR
    return np.minimum(t/rise, 1.0) * np.exp(-t*6.9/t60)
for k in range(3):
    # open: low rolling, slow swell (the ground reflection and the far hills), a few soft lumps
    n = int(3.0*SR); t = np.arange(n)/SR
    x = lp(rng.normal(0,1,n), 380, 3) * env(n, 0.08, 2.6)
    for j in range(rng.integers(2,5)):
        c = rng.uniform(0.25, 1.6); x += lp(rng.normal(0,1,n), 600) * np.exp(-((t-c)/0.12)**2) * rng.uniform(0.4,0.9)
    save(f"tail_open_{k}", x)
    # forest: dense, bright scatter, quick
    n = int(1.4*SR)
    x = bp(rng.normal(0,1,n), 300, 6000) * env(n, 0.015, 1.1) + lp(rng.normal(0,1,n), 300) * env(n, 0.03, 0.7) * 0.6
    save(f"tail_forest_{k}", x)
    # town: two or three slaps off walls, then a short ring
    n = int(1.2*SR); t = np.arange(n)/SR
    x = bp(rng.normal(0,1,n), 200, 4000) * env(n, 0.005, 0.8) * 0.5
    for j in range(3):
        c = rng.uniform(0.04, 0.35); L = int(0.02*SR); i = int(c*SR)
        x[i:i+L] += hp(rng.normal(0,1,L), 400) * np.exp(-np.arange(L)/(0.004*SR)) * rng.uniform(0.6, 1.2)
    save(f"tail_town_{k}", x)
    # indoor: tight boomy room
    n = int(0.6*SR)
    x = lp(rng.normal(0,1,n), 2500) * env(n, 0.003, 0.4) + lp(rng.normal(0,1,n), 200) * env(n, 0.01, 0.5)
    save(f"tail_indoor_{k}", x)
    # snap: N-wave (up, linear fall through zero, back) ~0.25 ms, a hard high crack and a short bright ring
    n = int(0.25*SR); x = np.zeros(n); L = int(0.00035*SR) + k
    x[5:5+L] = np.linspace(1, -1, L); x[5+L] = 0
    x += hp(rng.normal(0,1,n), 2500) * env(n, 0.0005, 0.08) * 0.25
    save(f"snap_{k}", x)
    # whiz: buzzy pass-by, rising then falling
    n = int(0.35*SR); t = np.arange(n)/SR
    f = 900 + 500*np.cos(np.pi*t/0.35)
    buzz = np.sign(np.sin(2*np.pi*np.cumsum(f)/SR)) * 0.3 + rng.normal(0,1,n)
    x = bp(buzz, 600, 5000) * np.exp(-((t-0.16)/0.07)**2)
    save(f"whiz_{k}", x)
