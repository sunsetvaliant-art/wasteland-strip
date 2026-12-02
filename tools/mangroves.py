"""0.2.93: where the mangroves grow, from the Tweed Shire vegetation map (NSW DCCEEW, VIS map 3912: "Vegetation of
the Tweed LGA", class "Mangrove Open Forest to Woodland"), served as a raster by
mapprod3.environment.nsw.gov.au/arcgis/rest/services/VIS/Vegetation_TweedLGA_3912/MapServer (layer 2, Vegetation
Type). Fetched in four 2048 px tiles at 10 m a pixel in the game's frame (tools/geo.py: the map's lon/lat grid lines up
with the game's axes), each pixel matched to the nearest legend colour.
Writes assets/world/mangrove.png (10 m a pixel from (-8960, -20480), 2848 x 3584):
  R  255 mangrove (the map's polygons)
  G  metres to open water (the map's Open Water class), x4, to 63 m
  B  metres in from the mangroves' landward edge, x4, to 63 m
usage: python3 tools/mangroves.py [workdir]   (workdir keeps the tiles: /tmp/mang)"""
import json, math, os, subprocess, sys, base64, io
import numpy as np
from PIL import Image
from scipy import ndimage

W = sys.argv[1] if len(sys.argv) > 1 else "/tmp/mang"
os.makedirs(W, exist_ok=True)
GAME = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LAT0 = -28.3285718; LON0 = 153.4035024
KX = 111320 * math.cos(math.radians(LAT0)) * 1.00075033; KZ = 110574.0 * 1.00226813
B = "https://mapprod3.environment.nsw.gov.au/arcgis/rest/services/VIS/Vegetation_TweedLGA_3912/MapServer"
X0, Z0, S, N = -8960.0, -20480.0, 10.0, 2048
WW, HH = 2848, 3584

lp = os.path.join(W, "legend.json")
if not os.path.exists(lp):
    subprocess.run(["curl", "-s", "-o", lp, "--max-time", "60", B + "/legend?f=json"], check=True)
labs, cols = [], []
for L in json.load(open(lp))["layers"]:
    if L["layerId"] != 2: continue
    for e in L["legend"]:
        im = Image.open(io.BytesIO(base64.b64decode(e["imageData"]))).convert("RGBA")
        labs.append(e["label"]); cols.append(im.getpixel((im.size[0] // 2, im.size[1] // 2))[:3])
cols = np.array(cols, np.int32)

NR = int(round(N * (KX / KZ)))           # rows for N columns: the same span of metres is fewer degrees of latitude... in pixels
A = np.zeros((2 * N, 2 * N, 4), np.uint8)
for ty in range(2):
    for tx in range(2):
        out = os.path.join(W, "t_%d_%d.png" % (tx, ty))
        if not os.path.exists(out):
            x0 = X0 + tx * N * S; x1 = x0 + N * S
            z0 = Z0 + ty * N * S; z1 = z0 + N * S
            # (the server keeps its pixels square in degrees: ask for as many rows as the latitude span needs, or it
            # widens the box to fit and everything comes out ~10 % stretched north-south)
            url = (B + "/export?bbox=%f,%f,%f,%f&bboxSR=4283&imageSR=4283&size=%d,%d&layers=show:2&format=png32"
                   "&transparent=true&dpi=96&f=image") % (LON0 + x0 / KX, LAT0 - z1 / KZ, LON0 + x1 / KX, LAT0 - z0 / KZ, N, NR)
            subprocess.run(["curl", "-s", "-o", out, "--max-time", "180", url], check=True)
        im = Image.open(out).convert("RGBA")
        A[ty * N:(ty + 1) * N, tx * N:(tx + 1) * N] = np.array(im.resize((N, N), Image.NEAREST))
A = A[:HH, :WW].astype(np.int32)
op = A[..., 3] > 0
px = A[op][:, :3]
best = np.zeros(len(px), np.int32); bd = np.full(len(px), 1 << 30)
for i, c in enumerate(cols):
    dd = ((px - c) ** 2).sum(1)
    b = dd < bd; best[b] = i; bd[b] = dd[b]
best[bd > 64] = -1                                  # (anti-aliased edges: no class)
cls = np.full((HH, WW), -1, np.int32); cls[op] = best
mang = cls == labs.index("Mangrove Open Forest to Woodland")
water = cls == labs.index("Open Water")
mang = ndimage.binary_opening(mang, iterations=1) | (mang & ndimage.binary_dilation(water, iterations=2))
dw = ndimage.distance_transform_edt(~water) * S
de = ndimage.distance_transform_edt(mang) * S
out = np.zeros((HH, WW, 3), np.uint8)
out[..., 0] = np.where(mang, 255, 0)
out[..., 1] = np.clip(dw / 63.0 * 255, 0, 255).astype(np.uint8)
out[..., 2] = np.where(mang, np.clip(de / 63.0 * 255, 0, 255), 0).astype(np.uint8)
Image.fromarray(out).save(os.path.join(GAME, "assets", "world", "mangrove.png"))
print("mangroves", int(mang.sum()), "px (%.1f km2)" % (mang.sum() * S * S / 1e6), "-> assets/world/mangrove.png")
