"""0.2.93: mud under the mangroves (assets/world/mangrove.png, tools/mangroves.py): wet mud (10) with river mud (7)
through it, on every 5 m cell of the terrain inside them. Written as a control patch in the river fix's form ("GFX1",
per region [rx, rz, n], n indices, n controls), laid down by CoastFix after the rivers and before the coast.
usage: python3 tools/mangrove_floor.py /tmp/tdn   (the terrain dump: X_Z_c.bin controls)"""
import os, struct, sys
import numpy as np
from PIL import Image
from scipy import ndimage

TD = sys.argv[1]
GAME = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
mg = np.asarray(Image.open(os.path.join(GAME, "assets", "world", "mangrove.png")).convert("RGB"))[..., 0] > 127
R = 1024; SP = 5.0; RW = R * SP
keep = np.uint32(~((0x1F << 27) | (0x1F << 22) | (0xFF << 14)) & 0xFFFFFFFF)
rng = np.random.default_rng(93)
out = open(os.path.join(GAME, "assets", "world", "mangrove_floor.bin"), "wb")
out.write(b"GFX1")
tot = 0
for f in sorted(os.listdir(TD)):
    if not f.endswith("_c.bin"): continue
    rx, rz = map(int, f[:-6].split("_"))
    # this region's cells on the 10 m mangrove map
    xs = rx * RW + (np.arange(R) + 0.5) * SP
    zs = rz * RW + (np.arange(R) + 0.5) * SP
    px = ((xs + 8960.0) / 10.0).astype(int); pz = ((zs + 20480.0) / 10.0).astype(int)
    okx = (px >= 0) & (px < mg.shape[1]); okz = (pz >= 0) & (pz < mg.shape[0])
    if not okx.any() or not okz.any(): continue
    m = np.zeros((R, R), bool)
    m[np.ix_(okz, okx)] = mg[np.ix_(pz[okz], px[okx])]
    if not m.any(): continue
    C = np.fromfile(os.path.join(TD, f), np.uint32).reshape(R, R)
    inner = ndimage.binary_erosion(m, iterations=1)
    blend = np.where(inner, rng.uniform(0.25, 0.6, (R, R)), 0.75)        # the edges: more of the river mud
    newC = (C & keep) | (np.uint32(10) << np.uint32(27)) | (np.uint32(7) << np.uint32(22)) | ((blend * 255).astype(np.uint32) << np.uint32(14))
    idx = np.nonzero(m.ravel())[0].astype(np.int32)
    out.write(struct.pack("<iiI", rx, rz, idx.size))
    out.write(idx.tobytes())
    out.write(newC.ravel()[idx].astype(np.uint32).tobytes())
    tot += idx.size
out.close()
print("mangrove floor", tot, "cells -> assets/world/mangrove_floor.bin")
