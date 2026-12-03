"""0.2.94: where valley fog lies, and when the morning sun gets to it.
On a clear still night the cold air drains downhill and pools: fog fills the valley floors and the river flats up to
a level, the hills standing out of it. Next morning the sun burns it off, but only where it reaches: slopes facing
the sun first, the valley floors under the eastern ridges last.
From the terrain dump (5 m), worked at 20 m. Writes assets/world/valley_fog.png, 1792 x 1792 px of 20 m from
(-10240, -20480):
  R  the fog's top (m over the sea) / 2: the lowest ground in 1.5 km round about, plus the fog's depth, smoothed
  G  when the morning sun first lights the ground here: (hour - 5.5) / 6.5 x 255 (255: not before noon), from the
     horizon of the real terrain toward the sun as it climbs (its path as SkyCycle has it: up in the east at 6,
     64 degrees high in the north at noon)
  B  the floor (the lowest ground round about) / 2
  A  255 on land (no valley fog out at sea)
usage: python3 tools/valley_fog.py /tmp/tdn"""
import math, os, sys
import numpy as np
from PIL import Image
from scipy import ndimage

TD = sys.argv[1]
GAME = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
R = 1024; RW = 5120.0
X0, Z0, S = -10240.0, -20480.0, 20.0
N = 1792
H = np.full((N, N), np.nan, np.float32)
for rz in range(-4, 3):
    for rx in range(-2, 5):
        f = os.path.join(TD, "%d_%d_h.bin" % (rx, rz))
        if not os.path.exists(f): continue
        h = np.fromfile(f, np.float32).reshape(R, R)
        h = h.reshape(256, 4, 256, 4).mean(axis=(1, 3))
        oz = int((rz * RW - Z0) / S); ox = int((rx * RW - X0) / S)
        H[oz:oz + 256, ox:ox + 256] = h
sea = ~np.isfinite(H) | (H < 0.1)
lab, n = ndimage.label(sea)
edge = np.unique(np.concatenate([lab[:, -1], lab[0, :], lab[-1, :]])); edge = edge[edge > 0]
ocean = np.isin(lab, edge)
Hf = np.where(np.isfinite(H), H, 0.0).astype(np.float32)
Hf = np.maximum(Hf, 0.0)
# the floor: the lowest ground within 1.5 km, smoothed (the fog lies level across a valley)
floor = ndimage.minimum_filter(np.where(ocean, 1e4, Hf), size=151)
floor = np.where(floor > 5e3, 0.0, floor)
floor = ndimage.gaussian_filter(floor, 20)
# the fog's depth: deeper in the big valleys (more cold air drains in: the relief round about), 12-75 m
relief = ndimage.maximum_filter(Hf, size=151) - floor
depth = np.clip(12.0 + relief * 0.14, 12.0, 75.0)
depth = ndimage.gaussian_filter(depth, 15)
top = floor + depth
# when the sun gets here: its path, and the terrain's horizon toward it
def sun(t):
    u = (t - 6.0) / 12.0 * math.pi
    el = math.sin(u) * math.radians(64.0)
    az = math.radians(90.0) - u
    return el, az
dists = np.unique(np.round(np.geomspace(40.0, 9000.0, 36) / S).astype(int))
tsun = np.full((N, N), 12.0, np.float32)
lit = np.zeros((N, N), bool)
hcache = {}
for t in np.arange(6.0, 12.01, 0.2):
    el, az = sun(t)
    azk = round(math.degrees(az) / 4.0) * 4.0
    if azk not in hcache:
        a = math.radians(azk)
        dx, dz = math.sin(a), -math.cos(a)
        hor = np.full((N, N), -1.0, np.float32)
        for d in dists:
            sx, sz = int(round(dx * d)), int(round(dz * d))
            sh = np.full((N, N), -1e4, np.float32)
            ys0, ys1 = max(0, -sz), min(N, N - sz)
            xs0, xs1 = max(0, -sx), min(N, N - sx)
            sh[ys0:ys1, xs0:xs1] = Hf[ys0 + sz:ys1 + sz, xs0 + sx:xs1 + sx]
            np.maximum(hor, np.arctan2(sh - Hf, d * S), out=hor)
        hcache[azk] = hor
        print("horizon toward %d deg" % azk, flush=True)
    now = (~lit) & (el > hcache[azk])
    tsun[now] = t
    lit |= now
print("lit by 8 am: %.0f %%, by 10: %.0f %%" % ((tsun <= 8.0).mean() * 100, (tsun <= 10.0).mean() * 100))
out = np.zeros((N, N, 4), np.uint8)
out[..., 0] = np.clip(top / 2.0, 0, 255).astype(np.uint8)
out[..., 1] = np.clip((tsun - 5.5) / 6.5 * 255, 0, 255).astype(np.uint8)
out[..., 2] = np.clip(floor / 2.0, 0, 255).astype(np.uint8)
out[..., 3] = np.where(ocean, 0, 255).astype(np.uint8)
Image.fromarray(out, "RGBA").save(os.path.join(os.environ.get("OUT_DIR", os.path.join(GAME, "assets", "world")), "valley_fog.png"))
print("-> assets/world/valley_fog.png")
