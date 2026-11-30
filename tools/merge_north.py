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
n = 0
for r_ in range(H):
    z = ZN + r_ * SPN
    t = np.clip((edge_z - z) / STITCH, 0, 1)
    keep = 1.0 - t * t * (3 - 2 * t)
    for c in range(W):
        x = XA + c * SPN
        v = buf[r_, c] + step[c] * keep
        rr, j, i = at(x, z)
        if rr is None: continue
        rr[0][j, i] = v
        # the ground: as _north_ground
        idv = get_base(x, edge_z + (edge_z - z) + 5.0)
        if v < 0.25: idv = 7
        else:
            px = min(max(int((x - 8480.0) / 10.0), 0), vm.shape[1] - 1)
            pz = min(max(int((z + 19960.0) / 10.0), 0), vm.shape[0] - 1)
            m = vm[pz, px]
            if m[1] > 0.35: idv = 4
            elif m[0] > 0.5: idv = 1
            elif idv == 4: idv = 8
        rr[1][j, i] = (rr[1][j, i] & np.uint32(~(31 << 27) & 0xFFFFFFFF)) | np.uint32(idv << 27)
        rr[2] = True
        n += 1
for k, r in regs.items():
    if r is None or not r[2]: continue
    r[0].astype(np.float32).tofile(os.path.join(dst, "%d_%d_h.bin" % k))
    r[1].astype(np.uint32).tofile(os.path.join(dst, "%d_%d_c.bin" % k))
    print("region", k, "merged")
print("north points", n)
