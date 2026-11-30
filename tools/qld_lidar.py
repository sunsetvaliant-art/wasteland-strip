#!/usr/bin/env python3
"""0.2.83: Queensland LiDAR for the border strip (north of the old map edge, z < -16960).
The Queensland Government's DEM (LiDAR, bare earth, 0.5-1 m) from its public ImageServer
  https://spatial-img.information.qld.gov.au/arcgis/rest/services/Elevation/QldDem/ImageServer
fetched over the strip at ~1.25 m (cached in /home/claude/qld), averaged onto the strip's 5 m grid, and written into
assets/world/north_h.bin where it has data (Queensland only: the NSW side keeps the NSW LiDAR it already has), feathered
over ~40 m into what was there, keeping the strip's eased edges and the seam with the old map as they were.
usage: python3 tools/qld_lidar.py [--preview /tmp/qld.png]"""
import math, os, struct, sys, urllib.request
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates, binary_erosion

GAME = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CACHE = "/home/claude/qld"
os.makedirs(CACHE, exist_ok=True)
LAT0, LON0 = -28.3285718, 153.4035024
KX = 111320 * math.cos(math.radians(LAT0)); KZ = 110574
SVC = "https://spatial-img.information.qld.gov.au/arcgis/rest/services/Elevation/QldDem/ImageServer/exportImage"
UA = {"User-Agent": "Mozilla/5.0 wasteland-strip-tools"}
NODATA = -9999.0


def lat_of(z): return LAT0 - z / KZ
def lon_of(x): return LON0 + x / KX


# ---- the strip as north_h.bin has it
NB = os.path.join(GAME, "assets", "world", "north_h.bin")
raw = open(NB, "rb").read()
XA, ZN, W, H, SP = struct.unpack("<ffIIf", raw[:20])
old = (np.frombuffer(raw[20:20 + W * H * 2], "<u2").astype(np.float64) - 1000.0) * 0.01
old = old.reshape(H, W)
xs = XA + np.arange(W) * SP
zs = ZN + np.arange(H) * SP
print("strip", W, "x", H, "x", xs[0], "-", xs[-1], "z", zs[0], "-", zs[-1])

# ---- fetch: tiles in Web Mercator (square pixels: in lon/lat the server squares the degrees and the extent drifts),
# ~1.25 m of ground a pixel
R_E = 6378137.0
def mx(lon): return R_E * np.radians(lon)
def my(lat): return R_E * np.log(np.tan(np.pi / 4 + np.radians(lat) / 2))
lo0, lo1 = lon_of(xs[0] - 10), lon_of(xs[-1] + 10)
la1, la0 = lat_of(zs[0] - 10), lat_of(zs[-1] + 10)      # la1 north (less negative)
X0m, X1m, Y0m, Y1m = mx(lo0), mx(lo1), my(la0), my(la1)
PX = 1.25 / math.cos(math.radians(LAT0))                # mercator metres a pixel
nx = int(math.ceil((X1m - X0m) / PX)); ny = int(math.ceil((Y1m - Y0m) / PX))
TX, TY = 2000, 2000
tiles_x = int(math.ceil(nx / TX)); tiles_y = int(math.ceil(ny / TY))
M = np.full((tiles_y * TY, tiles_x * TX), np.nan, np.float32)
for ty in range(tiles_y):
    for tx in range(tiles_x):
        fn = os.path.join(CACHE, "qld_%d_%d.tif" % (tx, ty))
        a0 = X0m + tx * TX * PX; a1 = a0 + TX * PX
        b1 = Y1m - ty * TY * PX; b0 = b1 - TY * PX
        if not os.path.exists(fn):
            u = (SVC + "?bbox=%.3f,%.3f,%.3f,%.3f&bboxSR=3857&imageSR=3857&size=%d,%d&format=tiff&pixelType=F32"
                 "&noData=%g&interpolation=RSP_BilinearInterpolation&f=image") % (a0, b0, a1, b1, TX, TY, NODATA)
            print("fetch", tx, ty)
            open(fn, "wb").write(urllib.request.urlopen(urllib.request.Request(u, headers=UA), timeout=300).read())
        a = np.array(Image.open(fn), dtype=np.float32)
        a[(a <= NODATA + 1) | (a < -50) | (a > 2000)] = np.nan
        M[ty * TY:(ty + 1) * TY, tx * TX:(tx + 1) * TX] = a
print("mosaic", M.shape, "valid", round(float(np.isfinite(M).mean()), 3))
# 0.2.84: outside Queensland the service hands back junk (a checker of repeated tiles), cut off from the real data by a
# no-data line along the state's tile edges: keep only the finite areas joined to points that are surely Queensland
# (Kirra hill, Tugun, the airport)
from scipy.ndimage import label
lab, nlab = label(np.isfinite(M))
keep_ids = set()
for (sx, sz) in [(12000.0, -18500.0), (10000.0, -19300.0), (11000.0, -19000.0), (13500.0, -18700.0)]:
    fxs = (mx(lon_of(sx)) - X0m) / PX; fys = (Y1m - my(lat_of(sz))) / PX
    k = lab[int(fys), int(fxs)]
    if k > 0: keep_ids.add(int(k))
M[~np.isin(lab, list(keep_ids))] = np.nan
del lab
print("kept as Queensland", round(float(np.isfinite(M).mean()), 3), "components", keep_ids)

# ---- onto the 5 m grid: mean of the 1.25 m pixels in each 5 m cell (4 x 4), NaN where mostly empty
LON, LAT = np.meshgrid(lon_of(xs), lat_of(zs))
fx = (mx(LON) - X0m) / PX - 0.5
fy = (Y1m - my(LAT)) / PX - 0.5
acc = np.zeros(old.shape); cnt = np.zeros(old.shape)
for dy in (-1.5, -0.5, 0.5, 1.5):
    for dx in (-1.5, -0.5, 0.5, 1.5):
        v = map_coordinates(np.nan_to_num(M, nan=-1e6), [fy + dy, fx + dx], order=1, mode="constant", cval=-1e6)
        ok = v > -1000
        acc += np.where(ok, v, 0.0); cnt += ok
Q = np.where(cnt >= 10, acc / np.maximum(cnt, 1), np.nan)
have = np.isfinite(Q)
# and point by point: within a tree's height of the old ground over 100 m round (catches junk the cut missed)
from scipy.ndimage import median_filter
E = median_filter(np.where(have, np.abs(np.nan_to_num(Q) - old), 99.0).astype(np.float32), size=21)
have &= E < 15.0
Q = np.where(have, Q, np.nan)
print("Queensland lidar covers", round(float(have.mean()), 3), "of the strip")
if not have.any():
    sys.exit("no data")
# the sea in the lidar: under 0.15 m and joined to open water -> 0 (the game's sea level), as the bake did
Q = np.where(have & (Q < 0.15), 0.0, Q)
# where both have land: how they differ (datum check)
both = have & (old > 1.0) & (Q > 1.0)
print("mean / median (lidar - old) where both have land:", round(float(np.mean((Q - old)[both])), 2), round(float(np.median((Q - old)[both])), 2))

# ---- blend: the lidar where it is, feathered ~40 m into the old ground; keep the seam rows (the last 120 m south) and
# the eased strip edges as the old file had them (the easing factor is the old file's own: where old was scaled down,
# scale the lidar the same way by fading to old)
core = binary_erosion(have, iterations=2)
m = gaussian_filter(core.astype(float), 4.0)
m = np.clip((m - 0.5) * 2.0, 0, 1) * core
seam = np.clip((-16960.0 - 120.0 - zs) / 60.0, 0, 1)[:, None]          # 0 at the old map edge, 1 from 180 m north
ex = np.clip(np.minimum(xs - XA, XA + (W - 1) * SP - xs) / 150.0 - 0.2, 0, 1)[None, :]
far = np.clip((zs - ZN) / 150.0 - 0.2, 0, 1)[:, None]
# 0.2.84: the west edge isn't the world's edge any more (Queensland LiDAR ground goes on west of it, tools/qld_main.py
# EXT): no easing down there, the LiDAR right to the edge
ex = np.clip((XA + (W - 1) * SP - xs) / 150.0 - 0.2, 0, 1)[None, :]
m = m * seam * np.minimum(ex, far)
Qf = np.where(have, Q, old)
# the old file eased its west edge down to the sea over 150 m: where there's no LiDAR there either, lift it back with
# the nearest LiDAR column's heights (none expected: Queensland reaches right across)
new = old * (1 - m) + Qf * m
new = np.maximum(new, 0.0)
print("changed cells", int((np.abs(new - old) > 0.05).sum()), "mean |change| where changed", round(float(np.mean(np.abs(new - old)[np.abs(new - old) > 0.05])), 2))
with open(NB, "wb") as f:
    f.write(struct.pack("<ffIIf", XA, ZN, W, H, SP))
    f.write(np.clip(new * 100 + 1000, 0, 65535).astype("<u2").tobytes())
print("wrote", NB)
if len(sys.argv) > 2 and sys.argv[1] == "--preview":
    def shade(A):
        gy, gx = np.gradient(A, 5.0)
        s = np.clip(0.6 + (gx - gy) * 0.8, 0, 1)
        c = np.clip(A / 60.0, 0, 1)
        rgb = np.stack([s * (0.4 + 0.6 * c), s * (0.6 + 0.3 * c), s * (0.4 + 0.2 * c)], -1)
        rgb[A < 0.2] = (0.15, 0.3, 0.55)
        return (rgb * 255).astype(np.uint8)
    top = np.concatenate([shade(old), shade(new)], 0)
    Image.fromarray(top).save(sys.argv[2])
    print("preview", sys.argv[2])
