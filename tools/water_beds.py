"""0.2.85: water deep enough to float a boat. The ground under the rivers was the LiDAR's water surface (a few cm under
the river meshes) and the sea floor past the beaches' 200 m shelf sat at 0 m under a sea at 0.1 m.
  - rivers and creeks: the river meshes rasterised onto the 5 m grid; wherever the water's over the ground, a bed
    carved under it, deeper the further from the bank (0.3 m at the edge, 0.1 m more a metre out, to 4 m), only ever
    lowered. -> assets/world/river_bed.bin ("HFX1", per region [rx, rz, n], n indices, n heights), laid at load.
  - the sea: past 100 m offshore (sea_dist.png) the bed carries on down from the beaches' shelf (-3 m at 100 m), 2 cm a
    metre, to -25 m. -> /home/claude/qld/apply_sea/<rx>_<rz>.bin for tools/apply_heights.gd (APPLY_DIR), and the
    border strip's sea in assets/world/north_h.bin.
  - and the dump in place (river beds and sea floor), so coast_fix.py and ground_fix.py run on the ground as it'll be.
usage: python3 tools/water_beds.py /tmp/tdn"""
import os, sys, glob, struct, json
import numpy as np
from scipy import ndimage
from PIL import Image

TD = sys.argv[1]
GAME = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
R = 1024; SP = 5.0; RW = R * SP
regs = {}
for f in glob.glob(os.path.join(TD, "*_h.bin")):
    rx, rz = map(int, os.path.basename(f).split("_")[:2])
    regs[(rx, rz)] = f
xs_r = sorted({k[0] for k in regs}); zs_r = sorted({k[1] for k in regs})
X0 = xs_r[0] * RW; Z0 = zs_r[0] * RW
W = (xs_r[-1] - xs_r[0] + 1) * R; H = (zs_r[-1] - zs_r[0] + 1) * R
Hg = np.full((H, W), np.nan, np.float32)
for (rx, rz), f in regs.items():
    oy = (rz - zs_r[0]) * R; ox = (rx - xs_r[0]) * R
    Hg[oy:oy + R, ox:ox + R] = np.fromfile(f, np.float32).reshape(R, R)
Horig = Hg.copy()
print("grid", Hg.shape)

# ---- where the sea is (sea_dist.png, from the coast fix)
im = np.array(Image.open(os.path.join(GAME, "assets", "world", "sea_dist.png")).convert("RGB")).astype(np.float32)
e = (im[..., 0] * 256 + im[..., 1]) / 65535.0
offm = e * e * 4000.0
SX0, SZ0 = 12000.0, -20480.0
xs = X0 + np.arange(W) * SP; zs = Z0 + np.arange(H) * SP
fx = (xs - SX0) / 10.0 - 0.5; fz = (zs - SZ0) / 10.0 - 0.5
FZ, FX = np.meshgrid(fz, fx, indexing="ij")
inside = (FX >= 0) & (FX < im.shape[1] - 1) & (FZ >= 0) & (FZ < im.shape[0] - 1)
D = ndimage.map_coordinates(offm, [FZ, FX], order=1, mode="nearest").astype(np.float32)
D = np.where(inside, D, 0.0)
blue = ndimage.map_coordinates(im[..., 2], [FZ, FX], order=0, mode="nearest")
# ---- the river meshes onto the grid (max water height a cell)
Wt = np.full((H, W), -np.inf, np.float32)
bary = []
n = 5
for i in range(n + 1):
    for j in range(n + 1 - i):
        bary.append((i / n, j / n, 1 - i / n - j / n))
bary = np.array(bary, np.float32)
tot = 0
for f in sorted(glob.glob(os.path.join(GAME, "assets", "water", "*.glb"))):
    b = open(f, "rb").read()
    jl = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + jl])
    off = 20 + jl; bl = struct.unpack("<I", b[off:off + 4])[0]; bin_ = b[off + 8:off + 8 + bl]
    for prim in j["meshes"][0]["primitives"]:
        pa = j["accessors"][prim["attributes"]["POSITION"]]; bv = j["bufferViews"][pa["bufferView"]]
        pos = np.frombuffer(bin_[bv.get("byteOffset", 0) + pa.get("byteOffset", 0):][:pa["count"] * 12], np.float32).reshape(-1, 3)
        ia = j["accessors"][prim["indices"]]; ibv = j["bufferViews"][ia["bufferView"]]
        dt = {5125: np.uint32, 5123: np.uint16}[ia["componentType"]]
        idx = np.frombuffer(bin_[ibv.get("byteOffset", 0) + ia.get("byteOffset", 0):][:ia["count"] * np.dtype(dt).itemsize], dt).reshape(-1, 3)
        tri = pos[idx]                                   # (T, 3, 3)
        # sample points inside each triangle, enough for its size (5 m cells)
        P = np.einsum("bk,tkc->tbc", bary, tri).reshape(-1, 3)
        gx = np.floor((P[:, 0] - X0) / SP + 0.5).astype(np.int64); gz = np.floor((P[:, 2] - Z0) / SP + 0.5).astype(np.int64)
        ok = (gx >= 0) & (gx < W) & (gz >= 0) & (gz < H)
        np.maximum.at(Wt, (gz[ok], gx[ok]), P[ok, 1])
        tot += len(idx)
print("river triangles", tot)
# close the little gaps big triangles leave between samples
Wt = np.where(np.isfinite(Wt), Wt, -1e9).astype(np.float32)
Wd = ndimage.grey_dilation(Wt, size=3)
Wt = np.where(Wt > -1e8, Wt, np.where(ndimage.grey_erosion(np.where(Wt > -1e8, 1, 0), size=3) == 0, -1e9, Wd)).astype(np.float32)
# the water over a cell: the river's, or the sea's 0.1 m wherever the ground's under it (estuaries, the broadwater,
# lagoons: the sea sheet shows there too)
mesh = Wt > -1e8
Wt = np.maximum(Wt, np.float32(0.1))
seaish = inside & (D > 5.0) & (blue < 1)          # the sea and the estuaries the coast fix knows: the floor pass below
wet = np.isfinite(Hg) & (Wt > Hg + 0.02) & ~seaish
# only under the rivers and creeks themselves (and a cell round them): the low flats the sea sheet shows over are left
# as they are (their water's already drawn; carving them all would be 3 million heights to lay at every start)
wet &= ndimage.binary_dilation(mesh, iterations=1)
dist = ndimage.distance_transform_edt(wet) * SP
depth = np.clip(0.3 + 0.1 * (dist - SP * 0.5), 0.3, 4.0)
bed = np.where(wet, np.minimum(Hg, Wt - depth), Hg).astype(np.float32)
chg = wet & (bed < Hg - 0.01)
print("river cells wet", int(wet.sum()), "carved", int(chg.sum()), "max depth", float(depth[wet].max()) if wet.any() else 0)
Hg = np.where(chg, bed, Hg)
# write river_bed.bin
with open(os.path.join(GAME, "assets", "world", "river_bed.bin"), "wb") as fo:
    fo.write(b"HFX1")
    for (rx, rz) in sorted(regs):
        oy = (rz - zs_r[0]) * R; ox = (rx - xs_r[0]) * R
        m = chg[oy:oy + R, ox:ox + R].ravel()
        ii = np.nonzero(m)[0].astype(np.int32)
        if ii.size == 0: continue
        fo.write(struct.pack("<iiI", rx, rz, ii.size))
        fo.write(ii.tobytes())
        fo.write(Hg[oy:oy + R, ox:ox + R].ravel()[ii].astype(np.float32).tobytes())
print("river_bed.bin", os.path.getsize(os.path.join(GAME, "assets", "world", "river_bed.bin")) // 1024, "KB")

# ---- the sea floor
sea = inside & (D > 100.0) & (blue < 1) & np.isfinite(Hg)
floor = np.maximum(-25.0, -3.0 - 0.02 * (D - 100.0))
floor = np.where((zs < -16960.0)[:, None], np.maximum(floor, -9.9), floor)      # the strip's file can't go under -10 m
deep = sea & (floor < Hg - 0.01)
Hg = np.where(deep, floor, Hg).astype(np.float32)
print("sea cells deepened", int(deep.sum()))
OUT = "/home/claude/qld/apply_sea"
os.makedirs(OUT, exist_ok=True)
for f in glob.glob(OUT + "/*.bin"): os.remove(f)
for (rx, rz) in sorted(regs):
    oy = (rz - zs_r[0]) * R; ox = (rx - xs_r[0]) * R
    m = deep[oy:oy + R, ox:ox + R]
    # only the old map's sea (the border strip's is in north_h.bin, laid at load)
    zz = rz * RW + np.arange(R) * SP
    m = m & (zz >= -16960.0)[:, None]
    if not m.any(): continue
    a = np.where(m, Hg[oy:oy + R, ox:ox + R], np.nan).astype(np.float32)
    a.tofile(os.path.join(OUT, "%d_%d.bin" % (rx, rz)))
    print("sea region", rx, rz, int(m.sum()))
# the border strip's sea, into north_h.bin
NB = os.path.join(GAME, "assets", "world", "north_h.bin")
raw = open(NB, "rb").read()
XA, ZN, Wn, Hn, SPN = struct.unpack("<ffIIf", raw[:20])
nh = (np.frombuffer(raw[20:20 + Wn * Hn * 2], "<u2").astype(np.float64) - 1000.0) * 0.01
nh = nh.reshape(Hn, Wn)
nxs = XA + np.arange(Wn) * SPN; nzs = ZN + np.arange(Hn) * SPN
nfx = (nxs - SX0) / 10.0 - 0.5; nfz = (nzs - SZ0) / 10.0 - 0.5
NZ, NX = np.meshgrid(nfz, nfx, indexing="ij")
nin = (NX >= 0) & (NZ >= 0)
ND = np.where(nin, ndimage.map_coordinates(offm, [NZ, NX], order=1, mode="nearest"), 0.0)
nblue = ndimage.map_coordinates(im[..., 2], [NZ, NX], order=0, mode="nearest")
nsea = nin & (ND > 100.0) & (nblue < 1) & (nh < 0.3)
nfloor = np.maximum(-9.9, -3.0 - 0.02 * (ND - 100.0))
# keep the strip's stitch to the old map: its last 60 m south fade in (the old map's edge has its own bed now too)
nh2 = np.where(nsea & (nfloor < nh), nfloor, nh)
with open(NB, "wb") as fo:
    fo.write(struct.pack("<ffIIf", XA, ZN, Wn, Hn, SPN))
    fo.write(np.clip(nh2 * 100 + 1000, 0, 65535).astype("<u2").tobytes())
print("north strip sea deepened", int((nh2 < nh - 0.01).sum()))
# ---- the dump as it'll be
for (rx, rz), f in regs.items():
    oy = (rz - zs_r[0]) * R; ox = (rx - xs_r[0]) * R
    blk = Hg[oy:oy + R, ox:ox + R]
    if np.array_equal(np.nan_to_num(blk, nan=-9e9), np.nan_to_num(Horig[oy:oy + R, ox:ox + R], nan=-9e9)): continue
    blk.astype(np.float32).tofile(f)
print("dump updated")
