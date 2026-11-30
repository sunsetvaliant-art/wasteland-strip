"""0.2.83: the grey splotches. The ground textures were read off the aerial photos, and anything pale and flat came out as
slot 6 (concrete): ploughed and fallow paddocks across the flood plain, the verges along every road, yards in town.
Slot 5 was the rock on steep ground, and since 0.2.79 that's the grey seaside rock scan, all over the hills.
The textures behind those slots change in main.gd (6 is now bare ploughed paddock soil, 5 earth and stones on the
hillsides, 11 the seaside rock). This works out the ground the slots can't fix on their own, from a dump of the
Terrain3D regions (tools/dump_terrain.gd):
  - thin runs of "concrete" (under ~20 m across: road verges, tracks) become rough grass (8);
  - rock (5) near the sea or a tidal river (within 400 m of water, under 30 m up) becomes the seaside rock (11).
Writes assets/world/ground_fix.bin in the river fix's form ("GFX1", per region [rx, rz, n], n indices, n controls),
laid down by CoastFix before the rivers and the coast.
usage: python3 tools/ground_fix.py /tmp/td assets/world/ground_fix.bin [preview.png]"""
import sys, struct, glob, os
import numpy as np
from scipy import ndimage

src, out = sys.argv[1], sys.argv[2]
R = 1024
regs = {}
for f in glob.glob(os.path.join(src, "*_h.bin")):
    rx, rz = map(int, os.path.basename(f).split("_")[:2])
    regs[(rx, rz)] = f
xs = sorted({k[0] for k in regs}); zs = sorted({k[1] for k in regs})
W = (xs[-1] - xs[0] + 1) * R; Hh = (zs[-1] - zs[0] + 1) * R
H = np.full((Hh, W), 99.0, np.float32)
C = np.zeros((Hh, W), np.uint32)
have = np.zeros((Hh, W), bool)
for (rx, rz), f in regs.items():
    h = np.fromfile(f, np.float32).reshape(R, R)
    c = np.fromfile(f.replace("_h.bin", "_c.bin"), np.uint32).reshape(R, R)
    oy = (rz - zs[0]) * R; ox = (rx - xs[0]) * R
    ok = np.isfinite(h)
    H[oy:oy + R, ox:ox + R] = np.where(ok, h, 99.0)
    C[oy:oy + R, ox:ox + R] = c
    have[oy:oy + R, ox:ox + R] = ok
print("grid", H.shape)
base = ((C >> 27) & 31).astype(np.uint8)
over = ((C >> 22) & 31).astype(np.uint8)
blend = ((C >> 14) & 255).astype(np.uint8)


def put(ids, mask, new, which):
    """replace id in base (which 27) or overlay (22) where mask"""
    global C
    sh = np.uint32(which)
    C = np.where(mask, (C & ~(np.uint32(31) << sh)) | (np.uint32(new) << sh), C)


# ---- concrete: thin runs -> rough grass
c6 = ((base == 6) & (blend < 240)) | ((over == 6) & (blend > 12))
c6 &= have
core = ndimage.binary_erosion(c6, iterations=2)
wide = ndimage.binary_dilation(core, iterations=3) & c6
thin = c6 & ~wide
print("concrete px", int(c6.sum()), "thin (-> grass)", int(thin.sum()), "wide (paddocks, stay: the slot's soil now)", int(wide.sum()))
put(base, thin & (base == 6), 8, 27)
put(over, thin & (over == 6), 8, 22)

# ---- rock by the water -> seaside rock
water = (H < 0.2) & have
d = ndimage.distance_transform_edt(~water).astype(np.float32) * 5.0
coastal = (d < 400.0) & (H < 30.0)
r5 = ((base == 5) | (over == 5)) & have
sea_r = r5 & coastal
print("rock px", int(r5.sum()), "by the water (-> 11)", int(sea_r.sum()))
put(base, sea_r & (base == 5), 11, 27)
put(over, sea_r & (over == 5), 11, 22)

# ---- write the changed points per region
C0 = np.zeros_like(C)
for (rx, rz), f in regs.items():
    oy = (rz - zs[0]) * R; ox = (rx - xs[0]) * R
    C0[oy:oy + R, ox:ox + R] = np.fromfile(f.replace("_h.bin", "_c.bin"), np.uint32).reshape(R, R)
n_all = 0
with open(out, "wb") as fo:
    fo.write(b"GFX1")
    for (rx, rz) in sorted(regs):
        oy = (rz - zs[0]) * R; ox = (rx - xs[0]) * R
        a = C[oy:oy + R, ox:ox + R].ravel(); b = C0[oy:oy + R, ox:ox + R].ravel()
        idx = np.nonzero(a != b)[0].astype(np.int32)
        if idx.size == 0: continue
        fo.write(struct.pack("<iiI", rx, rz, idx.size))
        fo.write(idx.tobytes())
        fo.write(a[idx].astype(np.uint32).tobytes())
        n_all += idx.size
print("wrote", out, n_all, "points", os.path.getsize(out) // 1024, "KB")
if len(sys.argv) > 3:
    from PIL import Image
    rgb = np.full(H.shape + (3,), 60, np.uint8)
    rgb[have] = (90, 110, 70)
    rgb[wide] = (150, 110, 80)
    rgb[thin] = (60, 200, 60)
    rgb[r5 & ~sea_r] = (200, 180, 90)
    rgb[sea_r] = (90, 90, 255)
    Image.fromarray(rgb[::4, ::4]).save(sys.argv[3])
