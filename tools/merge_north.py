"""0.2.83: a terrain dump (tools/dump_terrain.gd) with the border strip in it, the way the game lays it down at start
(main.gd _extend_north / _north_ground): heights from assets/world/north_h.bin stitched to the old map edge, and the
ground texture of each point mirrored from south of the seam, sand along the ocean, forest litter under bush, mud
under water (assets/vegmask_north.png). So tools/coast_fix.py and tools/ground_fix.py can work on the whole coast.
usage: python3 tools/merge_north.py /tmp/td /tmp/tdn"""
import os, sys, glob, shutil, struct
import numpy as np
from PIL import Image

src, dst = sys.argv[1], sys.argv[2]
GAME = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
R = 1024; SP = 5.0; RW = R * SP
os.makedirs(dst, exist_ok=True)
for f in glob.glob(os.path.join(src, "*.bin")):
    shutil.copy(f, dst)
regs = {}
def reg(rx, rz):
    k = (rx, rz)
    if k not in regs:
        hp = os.path.join(dst, "%d_%d_h.bin" % k)
        if not os.path.exists(hp): regs[k] = None
        else:
            regs[k] = [np.fromfile(hp, np.float32).reshape(R, R).copy(), np.fromfile(hp.replace("_h.bin", "_c.bin"), np.uint32).reshape(R, R).copy(), False]
    return regs[k]
def at(x, z):
    rx, rz = int(np.floor(x / RW)), int(np.floor(z / RW))
    r = reg(rx, rz)
    if r is None: return None, 0, 0
    return r, int(round((z - rz * RW) / SP)), int(round((x - rx * RW) / SP))
def get_h(x, z):
    r, j, i = at(x, z)
    return np.nan if r is None else float(r[0][j, i])
def get_base(x, z):
    r, j, i = at(x, z)
    return 0 if r is None else int((r[1][j, i] >> 27) & 31)

raw = open(os.path.join(GAME, "assets", "world", "north_h.bin"), "rb").read()
XA, ZN, W, H, SPN = struct.unpack("<ffIIf", raw[:20])
buf = (np.frombuffer(raw[20:20 + W * H * 2], "<u2").astype(np.float64) - 1000.0) * 0.01
buf = buf.reshape(H, W)
STITCH = 220.0
edge_z = ZN + H * SPN
step = np.zeros(W)
for c in range(W):
    x = XA + c * SPN
    last = buf[H - 1, c]
    e0 = get_h(x, edge_z); e1 = get_h(x, edge_z + SPN)
    want = e0 + (e0 - e1)
    if np.isnan(e0) or np.isnan(e1): want = last
    step[c] = want - last
vm = np.asarray(Image.open(os.path.join(GAME, "assets", "vegmask_north.png")).convert("RGBA")).astype(np.float32) / 255.0
# 0.2.84: the heights first (stitched), then the ground textures by rule over the whole strip, written to
# assets/world/north_c.bin (the game lays them with the heights) and into the dump
V = np.zeros((H, W))
zs_ = ZN + np.arange(H) * SPN; xs_ = XA + np.arange(W) * SPN
for r_ in range(H):
    t = np.clip((edge_z - zs_[r_]) / STITCH, 0, 1)
    keep = 1.0 - t * t * (3 - 2 * t)
    V[r_] = buf[r_] + step * keep
from scipy.ndimage import gaussian_filter, map_coordinates
gy, gx = np.gradient(V, SPN)
slope = np.hypot(gx, gy)
# the plant map, smooth (bilinear, then a little blur: its 10 m pixels made stair-steps)
pz = (zs_ + 19960.0) / 10.0 - 0.5; px = (xs_ - 8480.0) / 10.0 - 0.5
PZ, PX = np.meshgrid(pz, px, indexing="ij")
m_r = gaussian_filter(map_coordinates(vm[..., 0], [PZ, PX], order=1, mode="nearest"), 1.2)
m_g = gaussian_filter(map_coordinates(vm[..., 1], [PZ, PX], order=1, mode="nearest"), 1.2)
noise = np.sin(xs_[None, :] * 0.031 + np.sin(zs_[:, None] * 0.023) * 2.0) * np.sin(zs_[:, None] * 0.027 + np.sin(xs_[None, :] * 0.019) * 2.0)
base = np.zeros((H, W), np.uint32); ov = np.full((H, W), 8, np.uint32)
bl = np.clip((noise * 0.5 + 0.5) * 255, 0, 255).astype(np.uint32)
fo = m_r > 0.5
base[fo] = 1; ov[fo] = 0; bl[fo] = np.clip((0.75 - m_r[fo]) * 600, 0, 120).astype(np.uint32)
st = (slope > 0.75) & ~fo
base[st] = 5; ov[st] = 1; bl[st] = 90
sd = m_g > 0.35
base[sd] = 4; ov[sd] = 8; bl[sd] = np.clip((0.5 - m_g[sd]) * 900, 0, 140).astype(np.uint32)
wet = V < 0.25
base[wet] = 7; ov[wet] = 7; bl[wet] = 0
# by the old map edge: fade from the old map's own ground (mirrored across) into these over the stitch
keepz = 1.0 - np.clip((edge_z - zs_) / STITCH, 0, 1); keepz = keepz * keepz * (3 - 2 * keepz)
mir = np.zeros((H, W), np.uint32)
for r_ in range(H):
    z = zs_[r_]
    if keepz[r_] <= 0.02: continue
    for c in range(W):
        mir[r_, c] = get_base(xs_[c], edge_z + (edge_z - z) + 5.0)
fade = (keepz[:, None] > 0.02) & ~wet & ~sd
ov = np.where(fade, mir, ov); bl = np.where(fade, np.clip(keepz[:, None] * 255, 0, 255).astype(np.uint32), bl)
CTL = ((base << 27) | (ov << 22) | (bl << 14)).astype(np.uint32)
CTL.astype("<u4").tofile(os.path.join(GAME, "assets", "world", "north_c.bin"))
print("north_c.bin written", CTL.shape)
n = 0
for r_ in range(H):
    z = zs_[r_]
    for c in range(W):
        x = xs_[c]
        rr, j, i = at(x, z)
        if rr is None: continue
        rr[0][j, i] = V[r_, c]
        rr[1][j, i] = CTL[r_, c]
        rr[2] = True
        n += 1
for k, r in regs.items():
    if r is None or not r[2]: continue
    r[0].astype(np.float32).tofile(os.path.join(dst, "%d_%d_h.bin" % k))
    r[1].astype(np.uint32).tofile(os.path.join(dst, "%d_%d_c.bin" % k))
    print("region", k, "merged")
print("north points", n)
