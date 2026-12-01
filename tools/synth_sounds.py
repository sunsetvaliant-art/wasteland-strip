# 0.2.93: sounds made from scratch (no free recording to hand): the eastern whipbird's call and footsteps by surface.
#   whipbird   the male's long pure whistle swelling up, the whip-crack (a sweep up through 1.5-7 kHz in 40 ms with a
#              snap), the female's quick "choo-choo" answer; three takes, a bit of forest echo on each
#   steps      per surface, six steps each: leaves (a heel thump and a crackle of dry litter), dirt (a dull thud and
#              grit), grass (a soft swish), gravel (crunch), seal (a hard tap), sand (a soft hiss)
# usage: synth_sounds.py OUTDIR   (wav; convert to ogg after)
import sys, os, numpy as np
import scipy.io.wavfile as wav
from scipy.signal import butter, lfilter

SR = 44100
out = sys.argv[1] if len(sys.argv) > 1 else "/tmp/synth"
os.makedirs(out, exist_ok=True)
rng = np.random.default_rng(7)

def bp(x, lo, hi, order=2):
    b, a = butter(order, [lo / (SR / 2), min(hi / (SR / 2), 0.99)], btype="band")
    return lfilter(b, a, x)

def lp(x, hi, order=2):
    b, a = butter(order, hi / (SR / 2), btype="low")
    return lfilter(b, a, x)

def env(n, a, d, sustain=0.0):
    t = np.arange(n) / SR
    e = np.minimum(t / max(a, 1e-4), 1.0) * np.exp(-np.maximum(t - a, 0) / max(d, 1e-4))
    return np.maximum(e, sustain * (t < a + d))

def tone(f, dur, amp_env, harm=(1.0, 0.12, 0.04)):
    n = int(dur * SR)
    fr = f if hasattr(f, "__len__") else np.full(n, f)
    ph = 2 * np.pi * np.cumsum(fr) / SR
    s = sum(a * np.sin(ph * (k + 1)) for k, a in enumerate(harm))
    return s * amp_env

def reverb(x, t60=0.9, wet=0.25):
    n = int(t60 * SR)
    ir = rng.normal(0, 1, n) * np.exp(-np.arange(n) / SR * 6.9 / t60)
    ir = lp(ir, 4000)
    y = np.convolve(x, ir) * 0.02
    out = np.zeros(len(y)); out[: len(x)] = x
    return out * (1 - wet) + y * wet

def save(name, x):
    x = x / (np.abs(x).max() + 1e-9) * 0.85
    wav.write(f"{out}/{name}.wav", SR, (x * 32767).astype(np.int16))
    print(name, round(len(x) / SR, 2), "s")

# ---------------------------------------------------------------- whipbird
def whipbird(seed):
    r = np.random.default_rng(seed)
    parts = []
    # the whistle: 0.9-1.6 s, 1.6-2.2 kHz, swelling, a slight rise and a wobble
    wd = r.uniform(0.9, 1.6); n = int(wd * SR); t = np.arange(n) / SR
    f0 = r.uniform(1600, 2100)
    fr = f0 * (1 + 0.06 * t / wd) * (1 + 0.004 * np.sin(2 * np.pi * 7 * t))
    a = np.minimum(t / (wd * 0.6), 1.0) ** 1.5 * (1 - np.clip((t - wd + 0.05) / 0.05, 0, 1))
    parts.append(tone(fr, wd, a, (1.0, 0.05)))
    # the crack: 1.5 -> 7 kHz in 40 ms, a hard snap at the top
    cd = 0.05; n = int(cd * SR); t = np.arange(n) / SR
    fr = 1500 * (7000 / 1500) ** (t / cd) ** 0.7
    a = np.sin(np.pi * np.clip(t / cd, 0, 1)) ** 0.5
    crack = tone(fr, cd, a, (1.0, 0.25, 0.1))
    snap = bp(r.normal(0, 1, n), 3000, 9000) * np.exp(-t / 0.006) * 1.2
    parts.append(crack + snap)
    parts.append(np.zeros(int(r.uniform(0.04, 0.12) * SR)))
    # the answer: two quick notes, 2.6-3.4 kHz, falling
    for k in range(2):
        nd = r.uniform(0.07, 0.1); n = int(nd * SR); t = np.arange(n) / SR
        f1 = r.uniform(2700, 3400) * (1 - 0.15 * t / nd)
        parts.append(tone(f1, nd, np.sin(np.pi * t / nd) * 0.7, (1.0, 0.15)))
        parts.append(np.zeros(int(0.06 * SR)))
    x = np.concatenate([np.zeros(int(0.05 * SR))] + parts)
    return reverb(x, 1.1, 0.3)

for k in range(3):
    save(f"whipbird_{k}", whipbird(100 + k))

# ---------------------------------------------------------------- footsteps
def step(surface, r):
    n = int(0.32 * SR); t = np.arange(n) / SR
    noise = r.normal(0, 1, n)
    thump = lp(r.normal(0, 1, n), 160) * np.exp(-t / 0.03) * 3.0
    if surface == "leaves":
        crackle = np.zeros(n)
        for g in range(r.integers(30, 60)):          # dry leaves and twigs breaking: little clicks
            i = int(r.uniform(0.005, 0.2) * SR)
            L = int(r.uniform(0.002, 0.008) * SR)
            if i + L < n: crackle[i:i + L] += r.normal(0, 1, L) * r.uniform(0.3, 1.0) * np.exp(-np.arange(L) / (L * 0.3))
        x = thump * 0.6 + bp(crackle, 1500, 9000) * 1.6 + bp(noise, 800, 5000) * np.exp(-t / 0.08) * 0.4
    elif surface == "dirt":
        x = thump + bp(noise, 300, 2500) * np.exp(-t / 0.05) * 0.8
    elif surface == "grass":
        sw = bp(noise, 1500, 7000) * np.exp(-((t - 0.06) / 0.05) ** 2) * 0.9
        x = thump * 0.5 + sw
    elif surface == "gravel":
        gr = np.zeros(n)
        for g in range(r.integers(40, 70)):
            i = int(r.uniform(0.0, 0.15) * SR); L = int(r.uniform(0.002, 0.005) * SR)
            if i + L < n: gr[i:i + L] += r.normal(0, 1, L) * r.uniform(0.4, 1.0)
        x = thump * 0.7 + bp(gr, 1000, 7000) * 1.3 * np.exp(-t / 0.12)
    elif surface == "sand":
        x = thump * 0.4 + bp(noise, 800, 4000) * np.exp(-t / 0.07) * 0.6
    else:   # seal / concrete: a hard heel tap
        tap = bp(noise, 600, 6000) * np.exp(-t / 0.012) * 1.5
        x = thump * 0.8 + tap
    return x * r.uniform(0.8, 1.0)

for s in ["leaves", "dirt", "grass", "gravel", "sand", "seal"]:
    for k in range(5):
        save(f"step_{s}_{k}", step(s, np.random.default_rng(hash(s) % 1000 + k)))
