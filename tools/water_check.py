"""0.2.92: all the game's water (the sea sheet over ground under 0.1 m, the river and creek meshes) against the water in
the NSW aerial photos (docs/ref/sat/coast_z16_rgb.png), 5 m a pixel. Needs the terrain dump the coast fix works on
(/tmp/tdn: tools/dump_terrain.gd + tools/merge_north.py) and assets/world/coast_fix.bin.
Writes /tmp/wc_<name>.png for each crop: the photo, the game's water edge in red, the photo's water edge in yellow;
and prints how much of each the other misses, per crop.
usage: python3 tools/water_check.py /tmp/tdn [name:x0:z0:x1:z1 ...]"""
import sys, os, glob, json, struct
import numpy as np
from scipy import ndimage
from PIL import Image
Image.MAX_IMAGE_PIXELS = None
GAME = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TD = sys.argv[1]
crops = [a.split(":") for a in sys.argv[2:]] or [["cudgen", "16500", "-9200", "18300", "-6000"]]
meta = json.load(open(os.path.join(GAME, "docs", "ref", "sat", "coast_z16.json")))
PX0, PZ0 = meta["x0"], meta["z0"]
sat = np.asarray(Image.open(os.path.join(GAME, "docs", "ref", "sat", "coast_z16_rgb.png")).convert("RGB"))
R = 1024; SP = 5.0; RW = R * SP

def photo_water(img):
    r, g, b = [img[..., i].astype(np.int16) for i in range(3)]
    lum = (r + g + b) / 3
    w = ((np.maximum(g, b) - r > 6) & (r < 170)) | ((r < 75) & (lum < 85) & (b >= r - 2)) | ((np.minimum(np.minimum(r, g), b) > 185) & (r - b < 7))
    w = ndimage.binary_opening(w, iterations=1)
    w = ndimage.binary_closing(w, iterations=2)
    lab, n = ndimage.label(w)
    if n:
        sz = ndimage.sum(w, lab, np.arange(1, n + 1))
        keep = np.zeros(n + 1, bool); keep[1:] = sz >= 40          # (pools and roofs that read as water)
        w = keep[lab]
    return w

def cfx(path):
    out = {}
    if not os.path.exists(path): return out
    b = open(path, "rb").read(); o = 4
    while o < len(b):
        rx, rz, n = struct.unpack("<iii", b[o:o + 12]); o += 12
        idx = np.frombuffer(b[o:o + 4 * n], np.int32); o += 4 * n
        h = np.frombuffer(b[o:o + 4 * n], np.float32); o += 4 * n
        o += 4 * n
        out[(rx, rz)] = (idx, h)
    return out
fix = cfx(os.path.join(GAME, "assets", "world", "coast_fix.bin"))

# the river meshes, as the highest water a 5 m cell has
rivers = []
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
        rivers.append(pos[idx])
tris = np.concatenate(rivers) if rivers else np.zeros((0, 3, 3), np.float32)
bary = np.array([(i / 6, j / 6, 1 - i / 6 - j / 6) for i in range(7) for j in range(7 - i)], np.float32)

for name, x0, z0, x1, z1 in crops:
    x0, z0, x1, z1 = map(float, (x0, z0, x1, z1))
    W = int((x1 - x0) / SP); H = int((z1 - z0) / SP)
    Hg = np.full((H, W), np.nan, np.float32)
    for rz in range(int(np.floor(z0 / RW)), int(np.floor((z1 - 1) / RW)) + 1):
        for rx in range(int(np.floor(x0 / RW)), int(np.floor((x1 - 1) / RW)) + 1):
            f = os.path.join(TD, "%d_%d_h.bin" % (rx, rz))
            if not os.path.exists(f): continue
            h = np.fromfile(f, np.float32).reshape(R, R).copy()
            if (rx, rz) in fix:
                ii, hh = fix[(rx, rz)]; h.ravel()[ii] = hh
            ox = int((rx * RW - x0) / SP); oz = int((rz * RW - z0) / SP)
            a0, b0 = max(0, -oz), max(0, -ox)
            a1, b1 = min(R, H - oz), min(R, W - ox)
            if a1 > a0 and b1 > b0:
                Hg[oz + a0:oz + a1, ox + b0:ox + b1] = h[a0:a1, b0:b1]
    Wt = np.full((H, W), -1e9, np.float32)
    if len(tris):
        mn = tris.min(axis=1); mx = tris.max(axis=1)
        sel = (mx[:, 0] >= x0) & (mn[:, 0] <= x1) & (mx[:, 2] >= z0) & (mn[:, 2] <= z1)
        P = np.einsum("bk,tkc->tbc", bary, tris[sel]).reshape(-1, 3)
        gx = np.floor((P[:, 0] - x0) / SP).astype(np.int64); gz = np.floor((P[:, 2] - z0) / SP).astype(np.int64)
        ok = (gx >= 0) & (gx < W) & (gz >= 0) & (gz < H)
        np.maximum.at(Wt, (gz[ok], gx[ok]), P[ok, 1])
    game = (Hg < 0.1) | (Wt > Hg + 0.02)
    game &= np.isfinite(Hg)
    pj0 = int((z0 - PZ0) / SP); pi0 = int((x0 - PX0) / SP)
    ph = sat[pj0:pj0 + H, pi0:pi0 + W]
    pw = photo_water(ph)
    miss = pw & ~ndimage.binary_dilation(game, iterations=3)         # water in the photo, 15 m+ from the game's
    extra = game & ~ndimage.binary_dilation(pw, iterations=3)
    print("%s: photo water %d px, game water %d px; the game lacks %d px (%.0f%%), has %d px the photo hasn't (%.0f%%)" % (
        name, pw.sum(), game.sum(), miss.sum(), 100.0 * miss.sum() / max(pw.sum(), 1), extra.sum(), 100.0 * extra.sum() / max(game.sum(), 1)))
    im = ph.copy().astype(np.float32)
    im[miss] = im[miss] * 0.4 + np.array([255, 230, 0]) * 0.6
    im[extra] = im[extra] * 0.4 + np.array([255, 0, 0]) * 0.6
    eg = game ^ ndimage.binary_erosion(game)
    ep = pw ^ ndimage.binary_erosion(pw)
    im[ep] = (255, 255, 0); im[eg] = (255, 0, 0)
    Image.fromarray(im.astype(np.uint8)).save("/tmp/wc_%s.png" % name)
    np.savez_compressed("/tmp/wc_%s.npz" % name, h=Hg, w=Wt, pw=pw, game=game, origin=np.array([x0, z0]))
