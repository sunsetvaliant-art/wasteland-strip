"""0.2.100: the ground as an occluder: so the renderer skips what a hill hides (a whole forest behind a ridge was drawn).
An occluder must never stand above the ground it stands for, or it hides things you can see. So each point of the
occluder grid is the LOWEST ground within one grid step of it (everything in the triangles that touch it), less a
margin: any point of a triangle is within a step of all three of its corners, so the triangle is under the ground
everywhere. From the terrain dump (5 m). Two grids, both from (-10240, -20480):
  assets/world/occ_h40.bin   896 x 896, 40 m   (near)
  assets/world/occ_h160.bin  224 x 224, 160 m  (further off)
uint16 little-endian, (height + 200) * 10, row by row from the north-west; 0: no ground there.
usage: python3 tools/terrain_occ.py /tmp/tdn"""
import os, sys
import numpy as np
from scipy import ndimage

TD = sys.argv[1]
GAME = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
R = 1024; RW = 5120.0
X0, Z0 = -10240.0, -20480.0
N5 = 7 * R
H = np.full((N5, N5), np.nan, np.float32)
for rz in range(-4, 3):
    for rx in range(-2, 5):
        f = os.path.join(TD, "%d_%d_h.bin" % (rx, rz))
        if not os.path.exists(f): continue
        oz = (rz + 4) * R; ox = (rx + 2) * R
        H[oz:oz + R, ox:ox + R] = np.fromfile(f, np.float32).reshape(R, R)
have = np.isfinite(H)
Hf = np.where(have, H, 1e5).astype(np.float32)          # (no ground: doesn't pull the minimum down)
MARGIN = 1.5

def grid(step_m):
    k = int(step_m / 5.0)
    lo = ndimage.minimum_filter(Hf, size=2 * k + 1, mode="nearest")
    g = lo[::k, ::k]
    hv = ndimage.maximum_filter(have.astype(np.uint8), size=2 * k + 1)[::k, ::k] > 0
    g = np.where(hv & (g < 5e4), g - MARGIN, np.nan)
    g = np.maximum(g, -150.0)                            # (the sea: well down, out of the way)
    q = np.where(np.isfinite(g), np.round((g + 200.0) * 10.0), 0).astype("<u2")
    return q

for step, name in [(40.0, "occ_h40.bin"), (160.0, "occ_h160.bin")]:
    q = grid(step)
    q.tofile(os.path.join(os.environ.get("OUT_DIR", os.path.join(GAME, "assets/world")), name))
    print(name, q.shape, "ground cells", int((q > 0).sum()))
