# 0.2.90: cut single shots out of the SSE Library (CC0) gun recordings, by class, into ogg layers for GunAudio.
#   close  the shot and its own first 0.6-1.4 s (as recorded near the gun), peak-normalised, faded out
#   far    real distant recordings where there are some; otherwise the close one through air (low-passed, softened
#          onset) and a long outdoor wash
# usage: cut.py SRC_DIR OUT_DIR
import sys, os, subprocess, numpy as np
from scipy.signal import butter, sosfilt
SR = 44100
src, out = sys.argv[1], sys.argv[2]
os.makedirs(out, exist_ok=True)
def load(f):
    raw = subprocess.run(["ffmpeg","-v","error","-i",os.path.join(src,f),"-ac","1","-ar",str(SR),"-f","f32le","-"],capture_output=True).stdout
    return np.frombuffer(raw, np.float32).copy()
def onsets(x):
    hop = 220
    e = np.array([np.max(np.abs(x[i:i+hop])) for i in range(0, len(x)-hop, hop)])
    floor = np.percentile(e, 20); on = []; i = 0
    while i < len(e):
        if e[i] > max(floor*8, e.max()*0.25) and (i == 0 or e[i] > e[i-1]*3 or e[max(i-4,0)] < e[i]*0.2):
            on.append(i*hop)
            pk = e[i:i+20].max(); j = i
            while j < len(e) and e[j] > pk/30: j += 1
            i = max(j, i + int(0.25*SR/hop))
        else: i += 1
    return on
TAU = {"rimfire": 0.022, "pistol": 0.035, "magnum": 0.05, "carbine": 0.045, "rifle": 0.05, "shotgun": 0.07}
FLOOR = {"rimfire": 0.05, "pistol": 0.06, "magnum": 0.07, "carbine": 0.07, "rifle": 0.08, "shotgun": 0.08}
def shape(seg, cls):
    # the old recordings are compressed and roomy (the shot sits at full level for half a second): put the bang back
    # on top. The first 12 ms as recorded, then down fast to the class's body decay, the recording's own tail
    # underneath at -22 to -26 dB. (GunAudio adds the place's own tail on top.)
    t = np.arange(len(seg)) / SR
    env = np.where(t < 0.012, 1.0, np.exp(-(t - 0.012) / TAU[cls]))
    env = np.maximum(env, FLOOR[cls] * np.exp(-t / 0.9))
    y = seg * env
    # a little weight under the bang (these were thin: tape and optical film)
    thump = lp(y, 140, 2) * 1.6
    y = y + thump
    return y / (np.abs(y).max() + 1e-9) * 0.9
def cut(x, s0, L, fade=0.25):
    # back up to just before the rise
    s = max(s0 - int(0.004*SR), 0)
    seg = x[s:s+int(L*SR)].copy()
    n = len(seg); fl = int(fade*SR)
    if fl < n: seg[-fl:] *= np.linspace(1, 0, fl)**2
    seg[:32] *= np.linspace(0, 1, 32)
    return seg / (np.abs(seg).max() + 1e-9) * 0.9
def lp(x, hz, order=2): return sosfilt(butter(order, hz/(SR/2), 'low', output='sos'), x)
def hp(x, hz, order=2): return sosfilt(butter(order, hz/(SR/2), 'high', output='sos'), x)
rng = np.random.default_rng(3)
def wash(x, t60, wet, lo=2500):
    n = int(t60*SR)
    ir = rng.normal(0,1,n) * np.exp(-np.arange(n)/SR*6.9/t60)
    ir = lp(ir, lo); ir[:int(0.03*SR)] *= np.linspace(0,1,int(0.03*SR))
    y = np.convolve(x, ir) * 0.02
    o = np.zeros(len(y)); o[:len(x)] = x
    return o*(1-wet) + y/ (np.abs(y).max()+1e-9) * np.abs(x).max() * wet
def save(name, x):
    x = x / (np.abs(x).max()+1e-9) * 0.9
    p = os.path.join(out, name + ".wav")
    import scipy.io.wavfile as w
    w.write(p, SR, (x*32767).astype(np.int16))
    subprocess.run(["ffmpeg","-v","error","-y","-i",p,"-c:a","libvorbis","-q:a","5",p[:-4]+".ogg"]); os.remove(p)
    print(name, round(len(x)/SR,2))
def far_of(x):
    # through air: the crack goes first (highs), the onset softens, a long low wash after it
    y = lp(x, 1400, 2); y = hp(y, 60)
    y = np.convolve(y, np.hanning(int(0.006*SR)))[:len(y)]
    return wash(np.concatenate([y, np.zeros(int(0.3*SR))]), 2.2, 0.55, 900)
F = lambda pat: sorted([f for f in os.listdir(src) if pat in f])[0]
plan = {
    "rifle":   [(F("30_30_rifle"), [0,1,2], 1.3), (F("GUNRif_Rifle_shots_CS"), [0], 1.0), (F("Japanese_rifle"), [0,1], 1.4)],
    "carbine": [(F("Rifle_shots_with_reverb_CS"), [0,1], 1.1), (F("Rifle_shots_with_good_reverb"), [0,1,2], 1.1)],
    "rimfire": [(F("Very_sharp_small_rifle"), [0,1], 0.6), (F("Derringer_22"), [0,1], 0.45)],
    "pistol":  [(F("Exterior_pistol_shot_CS"), [0], 0.8), (F("pistol_shots_with_no_reverb"), [0], 0.9), (F("Exterior_pistol_shots_CS"), [0,1,2], 1.0)],
    "magnum":  [(F("big_revolver_shots"), [0,1,2], 1.3)],
    "shotgun": [(F("GUNShotg_Shotgun_CS"), [0], 1.5), (F("Gun_Shot_very_big"), [0], 1.25), (F("western_shotgun"), [0,1,2], 1.3)],
}
far_real = {
    "rifle":  [(F("Distant_rifle_shot_with_long"), [0], 2.5), (F("Rifle_shot_at_some_distance"), [0], 1.3), (F("Mountain_rifle_with"), [0], 2.5)],
    "pistol": [(F("pistol_shots_medium_distance"), [0,1,2,3], 1.4)],
}
for cls, srcs in plan.items():
    k = 0; closes = []
    for f, idx, L in srcs:
        x = load(f); on = onsets(x)
        for i in idx:
            if i < len(on):
                c = shape(cut(x, on[i], L), cls); save(f"{cls}_close_{k}", c); closes.append(c); k += 1
    k = 0
    if cls in far_real or cls in ("carbine",):
        for f, idx, L in far_real.get("rifle" if cls == "carbine" else cls, []):
            x = load(f); on = onsets(x)
            for i in idx:
                if i < len(on): save(f"{cls}_far_{k}", cut(x, on[i], L, 0.6)); k += 1
    else:
        for c in closes[:3]:
            save(f"{cls}_far_{k}", far_of(c)); k += 1
