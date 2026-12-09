"""0.2.143: cut a seamless loop out of a mocap take (100STYLE: XSens 60 fps, cm; CMU: 120 fps, units 5.64 cm) and write it as its own BVH, in place
(the hips' x / z and turning taken out). The loop: a steady straight stretch whose last pose matches its first (all
the joints' rotations, the hips' height), length near CYCLES gait cycles (or for an idle a few seconds).
    python3 bvh_loop.py IN.bvh OUT.bvh MIN_S MAX_S [TURN rad/s] [UNIT m]   -> prints the loop and its ground speed"""
import sys, math
import numpy as np

src, dst, mn, mx = sys.argv[1], sys.argv[2], float(sys.argv[3]), float(sys.argv[4])
txt = open(src).read()
head, motion = txt.split("MOTION")
lines = motion.strip().splitlines()
ft = float(lines[1].split(":")[1])
data = np.array([[float(v) for v in l.split()] for l in lines[2:] if l.strip()])
F, C = data.shape
UNIT = float(sys.argv[6]) if len(sys.argv) > 6 else 0.01
rch = head.split("CHANNELS", 1)[1].split("\n")[0].split()[1:]
ix = [rch.index(c) for c in ("Xposition", "Yposition", "Zposition")]
iy = rch.index("Yrotation")
pos = data[:, ix] * UNIT * 100.0       # hips x y z (cm)
yaw = data[:, iy]                      # hips Y rotation (deg)
rot = np.delete(data, ix, axis=1)      # every joint's rotation (deg)
# how fast the hips go and turn, smoothed over half a second
w = int(0.5 / ft)
k = np.ones(w) / w
vx = np.convolve(np.gradient(pos[:, 0]), k, "same") / ft
vz = np.convolve(np.gradient(pos[:, 2]), k, "same") / ft
spd = np.hypot(vx, vz) / 100.0
head_ = np.unwrap(np.arctan2(vx, vz))
turn = np.abs(np.convolve(np.gradient(head_), k, "same")) / ft
lo, hi = int(mn / ft), int(mx / ft)
moving = np.median(spd) > 0.3
TURN = float(sys.argv[5]) if len(sys.argv) > 5 else 0.35
import os
MIN_SPD = float(os.environ.get("MIN_SPD", "0"))
print("median speed %.2f, turn p50 %.2f p10 %.2f, hip y %.1f" % (np.median(spd), np.median(turn), np.percentile(turn, 10), np.median(pos[:, 1])))
best = None
step = 3
for a in range(int(0.3 / ft), F - hi - int(0.3 / ft), step):
    if moving:
        seg = slice(a, a + hi)
        if turn[seg].max() > TURN or spd[seg].std() > 0.3 * spd[seg].mean(): continue
        if MIN_SPD > 0.0 and spd[seg].mean() < MIN_SPD: continue
    for L in range(lo, hi + 1, 1):
        b = a + L
        d = rot[a] - rot[b]
        d = (d + 180.0) % 360.0 - 180.0
        e = np.sqrt(np.mean(d * d)) + abs(pos[a, 1] - pos[b, 1]) * 0.5
        # (a velocity match too: the motion carries on through the seam)
        dv = (rot[a + 1] - rot[a]) - (rot[b + 1] - rot[b])
        dv = (dv + 180.0) % 360.0 - 180.0
        e += np.sqrt(np.mean(dv * dv)) * 2.0
        if best is None or e < best[0]: best = (e, a, b)
if os.environ.get("FORCE"):
    # 0.2.147: a short take that's one cycle already (Bandai's dash, walk-back): the frames given, a,b
    a, b = (int(v) for v in os.environ["FORCE"].split(","))
    best = (0.0, a, b)
e, a, b = best
clip = data[a:b + 1].copy()
# 0.2.144: the seam made exact: what's left of the end's difference from the start (every rotation, the hips' height)
# ramped out over the loop, so the last pose is the first
rc = [i for i in range(C) if i not in (ix[0], ix[2])]
dd = clip[-1, rc] - clip[0, rc]
for j, c in enumerate(rc):
    if c != ix[1]: dd[j] = (dd[j] + 180.0) % 360.0 - 180.0
ramp = np.linspace(0.0, 1.0, len(clip))[:, None]
clip[:, rc] -= ramp * dd[None, :]
# 0.2.147: and the last frame (now the first again) dropped: the clip wraps from the one before it straight to the
# first, a frame's step like any other (kept, it was a frame's hold every cycle: 33 ms at 30 fps)
clip = clip[:-1]
# in place: the hips' x / z and their turning taken out (it walks straight ahead, along +z in the BVH)
sp = float(np.hypot(*(pos[b, [0, 2]] - pos[a, [0, 2]])) / 100.0 / ((b - a) * ft))
clip[:, ix[0]] = 0.0
clip[:, ix[2]] = 0.0
# and facing the skeleton's own front: the hips' turn taken out (right when the Y rotation is applied first, as
# 100STYLE's is; CMU's isn't, and its rig retargets badly anyway)
rot_ch = [c for c in rch if c.endswith("rotation")]
if rot_ch[0] == "Yrotation":
    yy = np.unwrap(np.radians(clip[:, iy]))
    clip[:, iy] = np.degrees(yy - yy.mean())
out = head + "MOTION\nFrames: %d\nFrame Time: %f\n" % (len(clip), ft) + "\n".join(" ".join("%.4f" % v for v in r) for r in clip) + "\n"
open(dst, "w").write(out)
print("LOOP %s frames %d-%d (%.2f s) err %.2f speed %.2f m/s" % (src.split("/")[-1], a, b, (b - a) * ft, e, sp))
