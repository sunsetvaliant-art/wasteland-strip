# 0.2.92: forest floor litter cards (laid flat on the ground by veg.gd): a patch made of the litter itself, cut out
# by its own pieces (alpha scissor), one atlas per forest:
#   rain   broad leaves in every stage of rotting (dark brown, orange, a few still green), twigs, a seed pod
#   dry    eucalypt leaves (long, sickle-shaped, grey-green to red-brown), strips of shed bark, twigs, gumnuts
#   pine   a mat of fallen pine needles, orange-brown and grey, and the odd cone
# usage: make_litter.py OUTDIR
import math, sys, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

S = 1024
out = sys.argv[1] if len(sys.argv) > 1 else "/tmp/litter"
os.makedirs(out, exist_ok=True)

def col(c, r, v=0.12):
    return tuple(int(max(0, min(1, x * r.uniform(1 - v, 1 + v))) * 255) for x in c) + (255,)

def patch_mask(r):
    """a blobby patch so the cards don't read as squares"""
    m = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(m)
    for k in range(40):
        a = r.uniform(0, 2 * math.pi); rr = r.uniform(0, S * 0.3)
        cx, cy = S / 2 + math.cos(a) * rr, S / 2 + math.sin(a) * rr
        rad = r.uniform(S * 0.12, S * 0.22)
        d.ellipse([cx - rad, cy - rad, cx + rad, cy + rad], fill=255)
    return m

def leaf(d, r, x, y, L, W, ang, c, curve=0.0):
    pts_l, pts_r = [], []
    for k in range(12):
        t = k / 11
        w = W * math.sin(math.pi * t) ** 0.8
        bx = (t - 0.5) * L
        by = curve * L * (t - 0.5) ** 2
        for side, arr in ((1, pts_l), (-1, pts_r)):
            px, py = bx, by + side * w * 0.5
            arr.append((x + px * math.cos(ang) - py * math.sin(ang), y + px * math.sin(ang) + py * math.cos(ang)))
    d.polygon(pts_l + pts_r[::-1], fill=c)
    # the midrib
    d.line([pts_l[0], pts_l[-1]], fill=tuple(max(0, v - 25) for v in c[:3]) + (255,), width=2)

def make(kind, seed):
    r = np.random.default_rng(seed)
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    mask = np.asarray(patch_mask(r)) > 128
    ys, xs = np.nonzero(mask[::4, ::4])
    def spot():
        i = r.integers(0, len(xs)); return float(xs[i] * 4 + r.uniform(0, 4)), float(ys[i] * 4 + r.uniform(0, 4))
    if kind == "rain":
        base = [(0.24, 0.15, 0.08), (0.34, 0.2, 0.1), (0.45, 0.27, 0.12), (0.18, 0.12, 0.07), (0.52, 0.36, 0.16), (0.3, 0.32, 0.12)]
        for k in range(900):
            x, y = spot()
            c = col(base[r.integers(0, len(base))], r)
            leaf(d, r, x, y, r.uniform(40, 95), r.uniform(18, 42), r.uniform(0, 2 * math.pi), c, r.uniform(-0.3, 0.3))
        for k in range(30):
            x, y = spot(); a = r.uniform(0, 2 * math.pi); L = r.uniform(60, 220)
            d.line([(x, y), (x + math.cos(a) * L, y + math.sin(a) * L)], fill=col((0.22, 0.16, 0.1), r), width=int(r.uniform(4, 9)))
    elif kind == "dry":
        base = [(0.48, 0.42, 0.3), (0.55, 0.38, 0.24), (0.4, 0.42, 0.32), (0.62, 0.5, 0.34), (0.38, 0.26, 0.17)]
        for k in range(1100):
            x, y = spot()
            c = col(base[r.integers(0, len(base))], r)
            leaf(d, r, x, y, r.uniform(70, 140), r.uniform(10, 20), r.uniform(0, 2 * math.pi), c, r.uniform(-0.6, 0.6))
        for k in range(16):
            # shed bark: long curling strips, pale inside
            x, y = spot(); a = r.uniform(0, 2 * math.pi); L = r.uniform(120, 260); W = r.uniform(8, 16)
            c = col((0.56, 0.48, 0.38), r)
            pts = [(x + math.cos(a) * L * t - math.sin(a) * math.sin(t * 6) * 6, y + math.sin(a) * L * t + math.cos(a) * math.sin(t * 6) * 6) for t in np.linspace(0, 1, 10)]
            d.line(pts, fill=c, width=int(W))
            d.line(pts, fill=col((0.45, 0.34, 0.25), r), width=max(2, int(W * 0.3)))
        for k in range(40):
            x, y = spot(); rr = r.uniform(6, 10)
            d.ellipse([x - rr, y - rr, x + rr, y + rr], fill=col((0.3, 0.22, 0.15), r))
            d.ellipse([x - rr * 0.4, y - rr * 0.4, x + rr * 0.4, y + rr * 0.4], fill=col((0.15, 0.1, 0.07), r))
        for k in range(25):
            x, y = spot(); a = r.uniform(0, 2 * math.pi); L = r.uniform(60, 200)
            d.line([(x, y), (x + math.cos(a) * L, y + math.sin(a) * L)], fill=col((0.3, 0.24, 0.18), r), width=int(r.uniform(4, 8)))
    else:
        base = [(0.6, 0.38, 0.2), (0.5, 0.32, 0.18), (0.42, 0.3, 0.2), (0.55, 0.45, 0.32), (0.35, 0.26, 0.18)]
        for k in range(9000):
            x, y = spot(); a = r.uniform(0, 2 * math.pi); L = r.uniform(40, 110)
            d.line([(x, y), (x + math.cos(a) * L, y + math.sin(a) * L)], fill=col(base[r.integers(0, len(base))], r), width=2)
        for k in range(6):
            x, y = spot(); a = r.uniform(0, 2 * math.pi)
            for q in range(14):
                t = q / 13
                cx, cy = x + math.cos(a) * 50 * (t - 0.5), y + math.sin(a) * 50 * (t - 0.5)
                rr = 16 * math.sin(math.pi * (0.15 + 0.7 * t))
                d.ellipse([cx - rr, cy - rr, cx + rr, cy + rr], fill=col((0.4, 0.27, 0.16), r) if q % 2 else col((0.3, 0.2, 0.12), r))
    a = np.asarray(img).copy()
    a[..., 3] = np.where(mask & (a[..., 3] > 0), 255, 0)
    Image.fromarray(a).save(f"{out}/litter_{kind}.png")
    print("litter", kind)

for k, sd in (("rain", 201), ("dry", 203), ("pine", 205)):
    make(k, sd)
