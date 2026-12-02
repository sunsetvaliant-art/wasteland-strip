"""0.2.93: the air drop's plane, heard from the ground: a four-engined turboprop (a Hercules) a few hundred metres up.
Four engines' blade-pass tones (~ 68 Hz and its harmonics, each engine a hair off the others so they beat and throb),
the turbines' whine high over them, and the broad roar of the air, all softened by the distance. A seamless 16 s loop.
usage: python3 tools/synth_plane.py   -> assets/audio/airdrop/plane.ogg"""
import os, subprocess, numpy as np
from scipy import signal
SR = 44100; T = 16.0
n = int(SR * T); t = np.arange(n) / SR
rng = np.random.default_rng(93)
y = np.zeros(n)
# loop-safe frequencies: whole cycles in T
def f_(f): return round(f * T) / T
for k, base in enumerate([68.0, 68.4, 67.7, 68.9]):
    f0 = f_(base)
    ph = rng.uniform(0, 2 * np.pi)
    for h, a in ((1, 1.0), (2, 0.55), (3, 0.35), (4, 0.2), (6, 0.08)):
        y += a * np.sin(2 * np.pi * f0 * h * t + ph * h) * 0.22
# turbine whine
for f, a in ((f_(2950.0), 0.012), (f_(3110.0), 0.008)):
    y += a * np.sin(2 * np.pi * f * t)
# the air's roar: brown-ish noise, low-passed, made periodic by a circular filter
nz = rng.normal(0, 1, n)
N = np.fft.rfft(nz); fr = np.fft.rfftfreq(n, 1 / SR)
N *= 1.0 / np.maximum(fr, 40.0) ** 0.9 * (fr < 1400)
roar = np.fft.irfft(N, n); roar /= np.abs(roar).max()
y += roar * 0.5
# a slow throb (the engines' beat) and distance softening
y *= 0.85 + 0.15 * np.sin(2 * np.pi * f_(0.7) * t)
Y = np.fft.rfft(y); Y *= 1.0 / (1.0 + (fr / 900.0) ** 2); y = np.fft.irfft(Y, n)
y /= np.abs(y).max() * 1.1
wav = "/tmp/plane.wav"
import wave
with wave.open(wav, "wb") as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
    w.writeframes((y * 32767).astype(np.int16).tobytes())
out = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "audio", "airdrop", "plane.ogg")
subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "4", out], check=True)
print("->", out)
