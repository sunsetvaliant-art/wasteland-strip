"""0.2.80: the sugar cane card (veg.gd's cane layer), drawn properly instead of at run time with one-pixel lines: a
stool of jointed stalks (waxy yellow-green to purple, a ring at every node), long arching blades with a pale midrib
that droop at the tips, and dead trash hanging lower down. 1024 x 1280 (the card is 2.5 m x 3.1 m), alpha, normals.
usage: python3 tools/trees/make_cane_tex.py  -> assets/veg/cane_alb.png, cane_nrm.png"""
import math, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "veg")
W, H, SS = 1024, 1280, 3
r = np.random.default_rng(4711)
col = Image.new("RGBA", (W * SS, H * SS), (0, 0, 0, 0))
hgt = Image.new("L", (W * SS, H * SS), 0)
dc, dh = ImageDraw.Draw(col), ImageDraw.Draw(hgt)


def blade(x, y, ang, L, Wd, droop, c, dead=False):
    """a tapered curved blade from (x, y): a polygon along a midrib that bends over"""
    m = 26
    left, right, rib = [], [], []
    a = ang
    px, py = x, y
    for j in range(m + 1):
        u = j / m
        w = Wd * (1.0 - u) ** 0.7 * (0.55 + 0.45 * math.sin(min(u * 6, 1.0) * math.pi / 2))
        nx, ny = math.cos(a + math.pi / 2), math.sin(a + math.pi / 2)
        left.append((px + nx * w / 2, py + ny * w / 2)); right.append((px - nx * w / 2, py - ny * w / 2)); rib.append((px, py))
        step = L / m
        px += math.cos(a) * step; py += math.sin(a) * step
        a += droop * (0.4 + u * 1.6) / m        # bends over more towards the tip
    dc.polygon(left + right[::-1], fill=c)
    dh.polygon(left + right[::-1], fill=int(r.uniform(120, 230)))
    if not dead:
        rc = tuple(min(255, int(v * 1.28)) for v in c[:3]) + (255,)
        dc.line(rib[:int(m * 0.85)], fill=rc, width=max(2, int(Wd * 0.12)))


stalks = []
for k in range(13):
    bx = r.uniform(0.18, 0.82) * W * SS
    top = r.uniform(0.38, 0.62) * H * SS
    lean = r.uniform(-0.07, 0.07) * W * SS
    stalks.append((bx, top, lean))
# dead trash low down, behind everything
for bx, top, lean in stalks:
    for i in range(r.integers(3, 6)):
        y = H * SS * r.uniform(0.62, 0.95)
        side = -1 if r.random() < 0.5 else 1
        c = tuple(int(v * 255) for v in np.clip(np.array([0.58, 0.5, 0.33]) * r.uniform(0.75, 1.1), 0, 1)) + (255,)
        blade(bx + lean * (1 - y / (H * SS)), y, math.pi / 2 + side * r.uniform(0.3, 1.1), H * SS * r.uniform(0.12, 0.25), W * SS * 0.03, -side * 0.6, c, dead=True)
# the stalks
for bx, top, lean in stalks:
    base = (bx, H * SS)
    tip = (bx + lean, top)
    c0 = np.array([0.66, 0.68, 0.32]) * (1 - r.uniform(0, 0.4)) + np.array([0.45, 0.32, 0.4]) * r.uniform(0, 0.4)
    wd = W * SS * r.uniform(0.022, 0.03)
    n = 9
    for j in range(n):
        p0 = (base[0] + (tip[0] - base[0]) * j / n, base[1] + (tip[1] - base[1]) * j / n)
        p1 = (base[0] + (tip[0] - base[0]) * (j + 1) / n, base[1] + (tip[1] - base[1]) * (j + 1) / n)
        cc = np.clip(c0 * r.uniform(0.9, 1.08), 0, 1)
        dc.line([p0, p1], fill=tuple(int(v * 255) for v in cc) + (255,), width=int(wd))
        dh.line([p0, p1], fill=200, width=int(wd))
        # the node ring, and the waxy band just above it
        dc.line([(p1[0] - wd * 0.55, p1[1]), (p1[0] + wd * 0.55, p1[1])], fill=tuple(int(v * 255 * 0.55) for v in cc) + (255,), width=max(3, int(wd * 0.18)))
        dc.line([(p1[0] - wd * 0.48, p1[1] - wd * 0.3), (p1[0] + wd * 0.48, p1[1] - wd * 0.3)], fill=tuple(min(255, int(v * 255 * 1.2)) for v in cc) + (255,), width=max(2, int(wd * 0.12)))
# green blades from the upper stalk, arching up and over
for bx, top, lean in stalks:
    for i in range(r.integers(14, 20)):
        t = r.uniform(0.0, 0.45)                      # from the top part of the stalk
        y = top + (H * SS - top) * t
        x = bx + lean * (1 - t)
        side = -1 if r.random() < 0.5 else 1
        ang = -math.pi / 2 + side * r.uniform(0.15, 0.9)
        g = np.array([0.24, 0.45, 0.13]) + (np.array([0.5, 0.62, 0.22]) - np.array([0.24, 0.45, 0.13])) * r.random()
        if r.random() < 0.1: g = np.array([0.6, 0.6, 0.3])
        c = tuple(int(v * 255) for v in np.clip(g * r.uniform(0.85, 1.1), 0, 1)) + (255,)
        blade(x, y, ang, H * SS * r.uniform(0.28, 0.5), W * SS * r.uniform(0.016, 0.024), side * r.uniform(1.6, 2.8), c)

col = col.resize((W, H), Image.LANCZOS)
hgt = hgt.filter(ImageFilter.GaussianBlur(5)).resize((W, H), Image.LANCZOS)
a = np.asarray(col).astype(np.float32) / 255.0
rgb, al = a[..., :3], a[..., 3]
m = al > 0.5
idx = ndimage.distance_transform_edt(~m, return_distances=False, return_indices=True)
rgb = rgb[idx[0], idx[1]]
# streaks and blotches so the blades aren't flat colour
n1 = ndimage.gaussian_filter(r.normal(0, 1, (H, W)).astype(np.float32), (1.0, 6.0))
n2 = ndimage.gaussian_filter(r.normal(0, 1, (H, W)).astype(np.float32), 12.0)
n1 = (n1 - n1.min()) / (np.ptp(n1) + 1e-6); n2 = (n2 - n2.min()) / (np.ptp(n2) + 1e-6)
rgb = rgb * (0.8 + 0.3 * n1[..., None]) * (0.88 + 0.2 * n2[..., None])
rgb = np.clip(rgb, 0, 1)
h = np.asarray(hgt).astype(np.float32) / 255.0
gy, gx = np.gradient(h)
nx, ny, nz = -gx * 6, gy * 6, np.ones_like(h)
l = np.sqrt(nx * nx + ny * ny + nz * nz)
nrm = np.dstack([nx / l * 0.5 + 0.5, ny / l * 0.5 + 0.5, nz / l * 0.5 + 0.5])
Image.fromarray((np.dstack([rgb, al]) * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, "cane_alb.png"))
Image.fromarray((nrm * 255).astype(np.uint8), "RGB").save(os.path.join(OUT, "cane_nrm.png"))
print("cane texture written")
