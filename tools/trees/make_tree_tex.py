"""0.2.78: textures for the generated Australian trees (tools/trees/gen_trees.py), drawn here so they're ours (no
licences): leaf-spray atlases with alpha and normals, and tiling bark.
  eucalypt_leaf   2x2 sprays of hanging sickle leaves, grey-green (gums)
  paperbark_leaf  2x2 sprays of shorter, denser, upright leaves (melaleuca)
  bark_spotted    cream with grey, pink and olive blotches (spotted gum)
  bark_ghost      near-white, faint pink and grey (ghost / scribbly gum)
  bark_redgum     smooth grey upper with darker patches (forest red gum, tallowwood's look from afar)
  bark_paper      layered peeling cream and buff paper (broad-leaved paperbark)
Each *_alb.png (rgb + alpha for leaves) and *_nrm.png (OpenGL normal). usage: python3 tools/trees/make_tree_tex.py OUT"""
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

OUT = sys.argv[1] if len(sys.argv) > 1 else "/tmp/tree_tex"
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(7)
PHOTO = "--photo" in sys.argv          # 0.2.140: scanned leaves (python3 make_tree_tex.py OUT --photo --leaves)
_CANVAS = [None, None]


def noise(shape, sigma, seed, wrap=True):
    r = np.random.default_rng(seed)
    n = r.normal(0, 1, shape).astype(np.float32)
    n = ndimage.gaussian_filter(n, sigma, mode="wrap" if wrap else "reflect")
    return (n - n.min()) / (n.max() - n.min() + 1e-9)


def normal_from_h(h, strength):
    gy, gx = np.gradient(h)
    nx, ny = -gx * strength, gy * strength          # OpenGL: green up
    nz = np.ones_like(h)
    l = np.sqrt(nx * nx + ny * ny + nz * nz)
    return np.dstack([nx / l * 0.5 + 0.5, ny / l * 0.5 + 0.5, nz / l * 0.5 + 0.5])


def save(name, rgb, a=None, nrm=None):
    rgb = np.clip(rgb, 0, 1)
    if a is not None:
        Image.fromarray((np.dstack([rgb, a]) * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, name + "_alb.png"))
    else:
        Image.fromarray((rgb * 255).astype(np.uint8), "RGB").save(os.path.join(OUT, name + "_alb.png"))
    if nrm is not None:
        Image.fromarray((np.clip(nrm, 0, 1) * 255).astype(np.uint8), "RGB").save(os.path.join(OUT, name + "_nrm.png"))


# ---------------------------------------------------------------- leaves
# 0.2.82: more leaf kinds. L = leaf length (fraction of the cell), WR = width / length, hang = how they sit (down: hang
# from the twig; out: stand out at an angle; up: point up and out), n = leaves per twig, tw = twigs, col = base colour
KINDS = {
    "broad": dict(L=(0.11, 0.16), WR=(0.36, 0.46), hang="out", curve=0.15, n=18, tw=5, col=(0.30, 0.44, 0.20), seg=0.06),
    "camphor": dict(L=(0.10, 0.14), WR=(0.4, 0.5), hang="out", curve=0.1, n=22, tw=5, col=(0.42, 0.56, 0.24), seg=0.06),
    "fig": dict(L=(0.18, 0.26), WR=(0.38, 0.46), hang="out", curve=0.08, n=12, tw=4, col=(0.20, 0.33, 0.13), seg=0.07),
    "brushbox": dict(L=(0.13, 0.19), WR=(0.3, 0.38), hang="out", curve=0.12, n=18, tw=5, col=(0.24, 0.36, 0.16), seg=0.06),
    "banksia": dict(L=(0.11, 0.16), WR=(0.12, 0.16), hang="up", curve=0.1, n=26, tw=5, col=(0.30, 0.40, 0.24), seg=0.055),
    "cottonwood": dict(L=(0.17, 0.22), WR=(0.85, 1.0), hang="out", curve=0.0, n=10, tw=4, col=(0.36, 0.48, 0.22), seg=0.07),
    # 0.2.87: the rest of the natives and the garden trees. alt = (colour, chance) for odd leaves (new growth, old
    # leaves); fl = flowers drawn over the twigs: (colour, clusters, size, shape: cluster / brush / star, centre)
    "lillypilly": dict(L=(0.09, 0.13), WR=(0.38, 0.46), hang="out", curve=0.1, n=24, tw=5, col=(0.20, 0.34, 0.14), seg=0.055, alt=((0.62, 0.3, 0.32), 0.12)),
    "mango": dict(L=(0.2, 0.28), WR=(0.18, 0.24), hang="down", curve=0.1, n=16, tw=5, col=(0.15, 0.27, 0.10), seg=0.06, alt=((0.5, 0.26, 0.18), 0.06)),
    "macadamia": dict(L=(0.13, 0.18), WR=(0.28, 0.34), hang="out", curve=0.06, n=20, tw=5, col=(0.19, 0.31, 0.12), seg=0.06),
    "frangipani": dict(L=(0.22, 0.3), WR=(0.3, 0.36), hang="up", curve=0.05, n=9, tw=4, col=(0.32, 0.5, 0.2), seg=0.05, fl=((0.97, 0.95, 0.86), 5, 0.032, "star", (0.98, 0.82, 0.3))),
    "flame": dict(L=(0.1, 0.15), WR=(0.5, 0.7), hang="out", curve=0.0, n=6, tw=5, col=(0.30, 0.45, 0.20), seg=0.06, fl=((0.86, 0.12, 0.05), 16, 0.03, "cluster", None)),
    "bottlebrush": dict(L=(0.08, 0.12), WR=(0.12, 0.16), hang="down", curve=0.1, n=22, tw=5, col=(0.27, 0.40, 0.20), seg=0.06, fl=((0.82, 0.07, 0.1), 3, 0.05, "brush", None)),
    "hooppine": dict(L=(0.035, 0.055), WR=(0.22, 0.3), hang="up", curve=0.05, n=70, tw=6, col=(0.16, 0.27, 0.13), seg=0.045),
    "lantana": dict(L=(0.06, 0.09), WR=(0.5, 0.6), hang="out", curve=0.0, n=20, tw=5, col=(0.26, 0.40, 0.18), seg=0.05, fl=((0.95, 0.42, 0.55), 10, 0.022, "cluster", (0.98, 0.8, 0.25))),
    "bamboo": dict(L=(0.16, 0.24), WR=(0.1, 0.13), hang="down", curve=0.15, n=14, tw=5, col=(0.38, 0.52, 0.2), seg=0.06),
    # 0.2.93: the mangroves. Grey: olive leaves, silvery-grey underneath (half of them show it); river: glossy, rounded,
    # a paler flush of new ones; red (stilt): big leathery leaves in rosettes at the twig ends, the odd old yellow one
    "greymangrove": dict(L=(0.1, 0.14), WR=(0.34, 0.42), hang="out", curve=0.12, n=20, tw=5, col=(0.27, 0.36, 0.19), seg=0.055, alt=((0.5, 0.54, 0.45), 0.16)),
    "rivermangrove": dict(L=(0.09, 0.12), WR=(0.48, 0.58), hang="out", curve=0.05, n=20, tw=5, col=(0.20, 0.33, 0.14), seg=0.055, alt=((0.46, 0.56, 0.26), 0.1)),
    "redmangrove": dict(L=(0.16, 0.22), WR=(0.42, 0.5), hang="up", curve=0.05, n=12, tw=4, col=(0.19, 0.33, 0.13), seg=0.07, alt=((0.74, 0.64, 0.22), 0.025)),
    # 0.2.102: the island: a vine's glossy heart-shaped leaves, the beach almond's big paddles (some turning red), the
    # black bean's dark glossy leaflets
    "vine": dict(L=(0.12, 0.17), WR=(0.75, 0.9), hang="down", curve=0.05, n=14, tw=4, col=(0.17, 0.31, 0.11), seg=0.07, alt=((0.32, 0.46, 0.16), 0.15)),
    "almond": dict(L=(0.22, 0.3), WR=(0.48, 0.56), hang="out", curve=0.04, n=10, tw=4, col=(0.26, 0.42, 0.16), seg=0.07, alt=((0.74, 0.28, 0.12), 0.1)),
    "blackbean": dict(L=(0.11, 0.15), WR=(0.3, 0.36), hang="out", curve=0.08, n=22, tw=5, col=(0.11, 0.22, 0.08), seg=0.06),
    # 0.2.127: Magnetic Island: the bloodwoods' long dull leaves; kapok's lobed leaves and big yellow flowers; the
    # Burdekin plum's dark glossy leaflets and purple-black fruit
    "bloodwood": dict(L=(0.13, 0.19), WR=(0.16, 0.22), hang="down", curve=0.18, n=20, tw=5, col=(0.27, 0.36, 0.2), seg=0.06, alt=((0.48, 0.34, 0.22), 0.05)),
    "kapok": dict(L=(0.12, 0.17), WR=(0.75, 0.9), hang="out", curve=0.0, n=8, tw=4, col=(0.34, 0.46, 0.2), seg=0.07, fl=((0.97, 0.82, 0.12), 4, 0.045, "star", (0.9, 0.55, 0.1))),
    "plum": dict(L=(0.09, 0.13), WR=(0.32, 0.4), hang="out", curve=0.06, n=24, tw=5, col=(0.12, 0.23, 0.08), seg=0.055, fl=((0.28, 0.12, 0.26), 5, 0.02, "cluster", None)),
}


# ---------------------------------------------------------------- 0.2.140: photo-scanned leaves
# Each leaf in a spray is a real scanned leaf (ambientCG LeafSets, CC0), cut out of the set's atlas, turned to lie
# along its stem, scaled to the kind's size and shape, tinted to the kind's colour keeping the scan's veins and
# texture, and given a height (domed, veins from the scan, tilted a little) the normal map's made from. The twigs, the
# layouts and the flowers are as they were, so the trees' cards still line up.
LEAF_SETS = {
    "eucalypt": "LeafSet013", "paperbark": "LeafSet020", "broad": "LeafSet022", "camphor": "LeafSet001", "fig": "LeafSet014",
    "brushbox": "LeafSet022", "banksia": "LeafSet013", "cottonwood": "LeafSet004", "lillypilly": "LeafSet001", "mango": "LeafSet003",
    "macadamia": "LeafSet024", "frangipani": "LeafSet018", "flame": "LeafSet029", "bottlebrush": "LeafSet020", "hooppine": "LeafSet013",
    "lantana": "LeafSet024", "bamboo": "LeafSet013", "greymangrove": "LeafSet022", "rivermangrove": "LeafSet001", "redmangrove": "LeafSet014",
    "vine": "LeafSet004", "almond": "LeafSet018", "blackbean": "LeafSet022", "bloodwood": "LeafSet003", "kapok": "LeafSet025", "plum": "LeafSet001",
}
_LEAVES = {}
SCAN_CACHE = "/tmp/leafscan"


def scan_leaves(set_id):
    """the leaves in a LeafSet: [(rgba float array, base at the left, tip at the right)]"""
    if set_id in _LEAVES: return _LEAVES[set_id]
    import io, zipfile, urllib.request
    os.makedirs(SCAN_CACHE, exist_ok=True)
    zp = os.path.join(SCAN_CACHE, set_id + ".zip")
    if not os.path.exists(zp):
        req = urllib.request.Request("https://ambientcg.com/get?file=%s_2K-JPG.zip" % set_id, headers={"User-Agent": "Mozilla/5.0"})
        open(zp, "wb").write(urllib.request.urlopen(req, timeout=180).read())
    z = zipfile.ZipFile(zp)
    def pick(suf):
        for n in z.namelist():
            if n.endswith("_%s.jpg" % suf) or n.endswith("_%s.png" % suf): return Image.open(io.BytesIO(z.read(n)))
    col = np.asarray(pick("Color").convert("RGB"), dtype=np.float32) / 255.0
    op = np.asarray(pick("Opacity").convert("L"), dtype=np.float32) / 255.0
    lab, n = ndimage.label(op > 0.5)
    out = []
    for i, sl in enumerate(ndimage.find_objects(lab)):
        if sl is None: continue
        m = lab[sl] == i + 1
        if m.sum() < 4000: continue
        a = op[sl] * m
        rgba = np.dstack([col[sl], a])
        # turn it to lie along x (its long axis), base (the wider end, where the stalk is) to the left
        ys, xs = np.nonzero(m)
        cov = np.cov(np.vstack([xs - xs.mean(), ys - ys.mean()]))
        w, v = np.linalg.eigh(cov)
        ang = math.degrees(math.atan2(v[1, 1], v[0, 1]))
        im = Image.fromarray((np.clip(rgba, 0, 1) * 255).astype(np.uint8), "RGBA").rotate(ang, resample=Image.BICUBIC, expand=True)
        arr = np.asarray(im).astype(np.float32) / 255.0
        al = arr[..., 3] > 0.5
        ys, xs = np.nonzero(al)
        arr = arr[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
        al = arr[..., 3] > 0.5
        prof = al.sum(0)
        L = len(prof)
        if L < 20: continue
        widest = int(np.argmax(ndimage.uniform_filter1d(prof.astype(np.float32), max(3, L // 12))))
        if widest > L / 2: arr = arr[:, ::-1]
        # longest side 640 px is plenty (the sprays are drawn at 2048 a cell)
        k = 640.0 / max(arr.shape[:2])
        if k < 1.0:
            arr = np.asarray(Image.fromarray((arr * 255).astype(np.uint8), "RGBA").resize((max(1, int(arr.shape[1] * k)), max(1, int(arr.shape[0] * k))), Image.LANCZOS)).astype(np.float32) / 255.0
        out.append(arr)
    _LEAVES[set_id] = out
    print("  scanned", set_id, len(out), "leaves")
    return out


def stamp(col, hgt, r, leaf, px, py, a, L, W, tint):
    """a scanned leaf onto the spray: its stalk end at (px, py), pointing at angle a (image radians), L long, about W
    wide, tinted"""
    lh, lw = leaf.shape[:2]
    Wp = max(4, int((L * lh / lw) * 0.55 + W * 0.45))
    Lp = max(6, int(L))
    im = Image.fromarray((leaf * 255).astype(np.uint8), "RGBA").resize((Lp, Wp), Image.LANCZOS)
    arr = np.asarray(im).astype(np.float32) / 255.0
    al = arr[..., 3]
    lum = arr[..., :3] @ np.array([0.3, 0.59, 0.11], np.float32)
    mlum = lum[al > 0.5].mean() if (al > 0.5).any() else 0.5
    det = np.clip(lum / max(mlum, 1e-3), 0.0, 2.0)
    rgb = np.asarray(tint, np.float32)[None, None, :] * det[..., None] ** 0.9
    # a little of the scan's own colour variation (veins, edges)
    chrom = arr[..., :3] / np.maximum(lum[..., None], 1e-3)
    rgb = rgb * (0.85 + 0.15 * np.clip(chrom, 0.5, 1.6))
    # height: domed off the edges, the veins from the scan, tilted a little one way
    dome = ndimage.distance_transform_edt(al > 0.5)
    dome = (dome / max(dome.max(), 1.0)) ** 0.5
    tilt = np.linspace(-1, 1, Wp)[:, None] * r.uniform(-0.25, 0.25) + np.linspace(-1, 1, Lp)[None, :] * r.uniform(-0.15, 0.15)
    hh = np.clip(0.35 + 0.4 * dome + 0.18 * (det - 1.0) + tilt, 0, 1) * (al > 0.5)
    cimg = Image.fromarray((np.dstack([np.clip(rgb, 0, 1), al]) * 255).astype(np.uint8), "RGBA")
    himg = Image.fromarray((hh * 255).astype(np.uint8), "L")
    mimg = Image.fromarray(((al > 0.5) * 255).astype(np.uint8), "L")
    deg = -math.degrees(a)
    cimg = cimg.rotate(deg, resample=Image.BICUBIC, expand=True)
    himg = himg.rotate(deg, resample=Image.BILINEAR, expand=True)
    mimg = mimg.rotate(deg, resample=Image.NEAREST, expand=True)
    # where the stalk end (0, Wp/2) went: rotated about the centre
    cx0, cy0 = Lp / 2.0, Wp / 2.0
    dx, dy = -cx0, 0.0
    ca, sa = math.cos(a), math.sin(a)
    bx, by = dx * ca - dy * sa, dx * sa + dy * ca
    ox = int(px - (cimg.size[0] / 2.0 + bx))
    oy = int(py - (cimg.size[1] / 2.0 + by))
    S = col.size[0]
    x0, y0 = max(0, ox), max(0, oy)
    x1, y1 = min(S, ox + cimg.size[0]), min(S, oy + cimg.size[1])
    if x1 <= x0 or y1 <= y0: return
    box = (x0 - ox, y0 - oy, x1 - ox, y1 - oy)
    col.alpha_composite(cimg.crop(box), (x0, y0))
    hgt.paste(himg.crop(box), (x0, y0), mimg.crop(box))


def spray(size, seed, kind):
    """one spray drawn at 4x: a twig from the top centre, leaves hanging off it. -> (rgba float, height)"""
    S = size * 4
    r = np.random.default_rng(seed)
    col = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    hgt = Image.new("L", (S, S), 0)
    dc, dh = ImageDraw.Draw(col), ImageDraw.Draw(hgt)
    _CANVAS[0], _CANVAS[1] = col, hgt
    if kind == "needle":
        _needles(dc, dh, r, S)
    elif kind in ("pinnate", "poinciana", "jacaranda"):
        _pinnate(dc, dh, r, S, kind)
    else:
        ntw = KINDS[kind]["tw"] if kind in KINDS else (4 if kind == "eucalypt" else 5)
        for tw in range(ntw):
            _twig(dc, dh, r, S, kind, S * (0.5 + r.uniform(-0.08, 0.08)), S * 0.02, math.pi / 2 + (tw - (ntw - 1) / 2) * 0.42 + r.uniform(-0.15, 0.15))
        if kind in KINDS and "fl" in KINDS[kind]:
            _flowers(dc, dh, r, S, KINDS[kind]["fl"], np.asarray(col)[..., 3])
    col = col.resize((size, size), Image.LANCZOS)
    hgt = hgt.filter(ImageFilter.GaussianBlur(2.0 if (PHOTO and kind in LEAF_SETS) else 6)).resize((size, size), Image.LANCZOS)
    return np.asarray(col).astype(np.float32) / 255.0, np.asarray(hgt).astype(np.float32) / 255.0


def _twig(dc, dh, r, S, kind, x, y, ang):
    pts = []
    n_seg = 12
    seg = S * (KINDS[kind]["seg"] if kind in KINDS else (0.062 if kind == "eucalypt" else 0.06))
    for i in range(n_seg):
        pts.append((x, y))
        ang += r.uniform(-0.12, 0.12)
        x += math.cos(ang) * seg
        y += math.sin(ang) * seg
    for i in range(len(pts) - 1):
        w = int(S * 0.012 * (1.0 - i / len(pts)) + 3)
        dc.line([pts[i], pts[i + 1]], fill=(92, 70, 52, 255), width=w)
        dh.line([pts[i], pts[i + 1]], fill=160, width=w)
    # leaves along it, both sides, hanging
    nleaf = KINDS[kind]["n"] if kind in KINDS else (16 if kind == "eucalypt" else 30)
    for i in range(nleaf):
        t = 0.08 + 0.9 * i / nleaf
        k = min(int(t * (len(pts) - 1)), len(pts) - 2)
        f = t * (len(pts) - 1) - k
        px = pts[k][0] * (1 - f) + pts[k + 1][0] * f
        py = pts[k][1] * (1 - f) + pts[k + 1][1] * f
        side = 1 if i % 2 else -1
        if kind in KINDS:
            K = KINDS[kind]
            L = S * r.uniform(*K["L"])
            W = L * r.uniform(*K["WR"])
            if K["hang"] == "out": a = math.pi / 2 + side * r.uniform(0.6, 1.3)
            elif K["hang"] == "up": a = -math.pi / 2 + side * r.uniform(0.3, 1.2) + (math.pi * 0.4 * side if r.random() < 0.3 else 0)
            else: a = math.pi / 2 + side * r.uniform(0.15, 0.55)
            curve = side * r.uniform(0.0, K["curve"])
        elif kind == "eucalypt":
            L = S * r.uniform(0.17, 0.26)
            W = L * r.uniform(0.12, 0.17)
            a = math.pi / 2 + side * r.uniform(0.15, 0.55)          # hanging, a little out to the side
            curve = side * r.uniform(0.25, 0.5)                    # sickle
        else:
            L = S * r.uniform(0.07, 0.11)
            W = L * r.uniform(0.18, 0.26)
            a = -math.pi / 2 + side * r.uniform(0.5, 1.2) + math.pi * (r.random() < 0.3)
            curve = side * r.uniform(0.0, 0.2)
        # leaf outline: points along a curved midrib, width as a lance
        m = 18
        left, right = [], []
        for j in range(m + 1):
            u = j / m
            aa = a + curve * u * u
            cx = px + math.cos(a) * L * u + math.cos(aa + math.pi / 2) * curve * L * 0.25 * u * u
            cy = py + math.sin(a) * L * u + math.sin(aa + math.pi / 2) * curve * L * 0.25 * u * u
            w = W * math.sin(math.pi * min(u * 1.15, 1.0)) ** 0.8 * (1.0 - 0.25 * u)
            nx, ny = math.cos(aa + math.pi / 2), math.sin(aa + math.pi / 2)
            left.append((cx + nx * w * 0.5, cy + ny * w * 0.5))
            right.append((cx - nx * w * 0.5, cy - ny * w * 0.5))
        poly = left + right[::-1]
        if kind in KINDS:
            base = np.array(KINDS[kind]["col"]) * r.uniform(0.85, 1.15) + r.normal(0, 0.02, 3)
            if kind == "banksia" and r.random() < 0.3: base = np.array([0.62, 0.66, 0.6]) * r.uniform(0.9, 1.08)   # the silver backs
            if kind == "camphor" and r.random() < 0.06: base = np.array([0.7, 0.32, 0.18])                       # a red old leaf
            if "alt" in KINDS[kind] and r.random() < KINDS[kind]["alt"][1]: base = np.array(KINDS[kind]["alt"][0]) * r.uniform(0.85, 1.12)
        elif kind == "eucalypt":
            base = np.array([0.46, 0.51, 0.31]) * r.uniform(0.85, 1.12) + r.normal(0, 0.025, 3)
            if r.random() < 0.12: base = np.array([0.55, 0.42, 0.28]) * r.uniform(0.85, 1.05)      # an old reddish leaf
        else:
            base = np.array([0.38, 0.47, 0.27]) * r.uniform(0.85, 1.12) + r.normal(0, 0.02, 3)
        c = tuple(int(v * 255) for v in np.clip(base, 0, 1)) + (255,)
        if PHOTO and kind in LEAF_SETS:
            # 0.2.140: a scanned leaf in its place (the sickle curve's lost; the scans have their own)
            leaves = scan_leaves(LEAF_SETS[kind])
            if leaves:
                stamp(_CANVAS[0], _CANVAS[1], r, leaves[int(r.integers(len(leaves)))], px, py, a + curve * 0.5, L, W, np.clip(base * 1.05, 0, 1))
                continue
        dc.polygon(poly, fill=c)
        dh.polygon(poly, fill=int(r.uniform(150, 255)))
        # the midrib, lighter
        rib = [((left[j][0] + right[j][0]) / 2, (left[j][1] + right[j][1]) / 2) for j in range(m + 1)]
        dc.line(rib, fill=tuple(int(min(255, v * 255 * 1.25)) for v in base) + (255,), width=max(2, int(W * 0.08)))


def _flowers(dc, dh, r, S, fl, alpha):
    """0.2.87: flowers over the sprays: clusters of little blooms, bottlebrushes, five-petalled stars; each one on
    the leaves or twigs already drawn (never in the air)"""
    colr, n, size, shape, centre = fl
    colr = np.array(colr)
    ys, xs = np.nonzero(alpha[::8, ::8] > 128)
    if len(xs) == 0: return
    for k in range(n):
        j = r.integers(0, len(xs))
        fx = float(xs[j] * 8); fy = float(ys[j] * 8)
        rad = S * size
        if shape == "cluster":
            for q in range(12):
                ox, oy = r.normal(0, rad * 0.7, 2)
                c = tuple(int(v * 255) for v in np.clip(colr * r.uniform(0.8, 1.15), 0, 1)) + (255,)
                if centre is not None and r.random() < 0.35: c = tuple(int(v * 255) for v in centre) + (255,)
                rr = rad * r.uniform(0.25, 0.45)
                dc.ellipse([fx + ox - rr, fy + oy - rr, fx + ox + rr, fy + oy + rr], fill=c)
                dh.ellipse([fx + ox - rr, fy + oy - rr, fx + ox + rr, fy + oy + rr], fill=255)
        elif shape == "brush":
            # a bottlebrush: a cylinder of stamens round a stem, hanging
            L = S * r.uniform(0.16, 0.24)
            ang = math.pi / 2 + r.uniform(-0.4, 0.4)
            for q in range(160):
                u = r.uniform(0, 1)
                px, py = fx + math.cos(ang) * L * u, fy + math.sin(ang) * L * u
                sa = ang + math.pi / 2 * (1 if r.random() < 0.5 else -1) + r.uniform(-0.5, 0.5)
                sl = rad * r.uniform(0.5, 0.9)
                c = tuple(int(v * 255) for v in np.clip(colr * r.uniform(0.75, 1.15), 0, 1)) + (255,)
                ex, ey = px + math.cos(sa) * sl, py + math.sin(sa) * sl
                dc.line([(px, py), (ex, ey)], fill=c, width=max(2, int(S * 0.003)))
                dh.line([(px, py), (ex, ey)], fill=220, width=max(2, int(S * 0.003)))
                dc.ellipse([ex - 3, ey - 3, ex + 3, ey + 3], fill=(240, 210, 90, 255))
        else:
            # star: five rounded petals, a yellow throat (frangipani)
            for q in range(r.integers(3, 6)):
                cx, cy = fx + r.normal(0, rad * 0.9), fy + r.normal(0, rad * 0.9)
                a0 = r.uniform(0, 2 * math.pi)
                for pk in range(5):
                    a = a0 + pk * 2 * math.pi / 5
                    px, py = cx + math.cos(a) * rad * 0.6, cy + math.sin(a) * rad * 0.6
                    pr = rad * 0.55
                    c = tuple(int(v * 255) for v in np.clip(colr * r.uniform(0.92, 1.04), 0, 1)) + (255,)
                    dc.ellipse([px - pr, py - pr * 0.8, px + pr, py + pr * 0.8], fill=c)
                    dh.ellipse([px - pr, py - pr * 0.8, px + pr, py + pr * 0.8], fill=230)
                cr = rad * 0.3
                dc.ellipse([cx - cr, cy - cr, cx + cr, cy + cr], fill=tuple(int(v * 255) for v in centre) + (255,))


def bark_scribbly(name, seed):
    """scribbly gum: smooth cream bark with the moth larvae's dark zigzag scribbles"""
    W, H = 512, 1024
    r = np.random.default_rng(seed)
    base = Image.new("RGB", (W, H), (222, 214, 196))
    d = ImageDraw.Draw(base)
    n = noise((H, W), (16, 10), seed)
    for k in range(70):
        x, y = r.uniform(0, W), r.uniform(0, H)
        a = r.uniform(0, 2 * math.pi)
        pts = []
        for j in range(r.integers(10, 30)):
            pts.append((x, y))
            a += r.uniform(-1.4, 1.4)
            x += math.cos(a) * 9; y += math.sin(a) * 9
        d.line(pts, fill=(70, 58, 48), width=2)
    rgb = np.asarray(base).astype(np.float32) / 255.0
    rgb *= (0.9 + 0.18 * n[..., None])
    blot = np.clip((noise((H, W), (20, 12), seed + 5) - 0.6) / 0.15, 0, 1)[..., None]
    rgb = rgb * (1 - blot * 0.4) + np.array([0.7, 0.66, 0.6]) * blot * 0.4
    h = n * 0.5 + (1.0 - rgb.mean(axis=2)) * 0.4
    save(name, rgb, None, normal_from_h(h, 3.0))


def _needles(dc, dh, r, S):
    """casuarina: fine drooping jointed branchlets hanging from a few twigs"""
    for tw in range(5):
        x, y = S * (0.5 + r.uniform(-0.15, 0.15)), S * 0.02
        ang = math.pi / 2 + (tw - 2) * 0.5 + r.uniform(-0.2, 0.2)
        pts = []
        for i in range(8):
            pts.append((x, y)); ang += r.uniform(-0.1, 0.1)
            x += math.cos(ang) * S * 0.05; y += math.sin(ang) * S * 0.035
        for i in range(len(pts) - 1):
            dc.line([pts[i], pts[i + 1]], fill=(88, 72, 58, 255), width=int(S * 0.008 + 2))
        for i in range(120):
            k = r.integers(0, len(pts))
            px, py = pts[k]
            px += r.uniform(-1, 1) * S * 0.03
            L = S * r.uniform(0.25, 0.55)
            sway = r.uniform(-0.25, 0.25)
            c = np.array([0.40, 0.48, 0.32]) * r.uniform(0.85, 1.15)
            cc = tuple(int(v * 255) for v in np.clip(c, 0, 1)) + (255,)
            seg = []
            for j in range(13):
                u = j / 12
                seg.append((px + sway * L * u * u, py + L * u))
            dc.line(seg, fill=cc, width=max(3, int(S * 0.005)))
            dh.line(seg, fill=int(r.uniform(140, 240)), width=max(3, int(S * 0.005)))
            for j in range(2, 12, 2):            # the joints
                q = seg[j]
                dc.ellipse([q[0] - 2, q[1] - 2, q[0] + 2, q[1] + 2], fill=tuple(int(v * 200) for v in c) + (255,))


def _pinnate(dc, dh, r, S, kind):
    """compound leaves: a rachis with many small paired leaflets (poinciana, jacaranda); flowers for those two"""
    for tw in range(4):
        x, y = S * (0.5 + r.uniform(-0.1, 0.1)), S * 0.03
        ang = math.pi / 2 + (tw - 1.5) * 0.55 + r.uniform(-0.2, 0.2)
        for lf in range(5):
            # each compound leaf from a point along the twig, out to the side
            bx = x + math.cos(ang) * S * 0.12 * lf; by = y + math.sin(ang) * S * 0.12 * lf
            la = ang + r.uniform(-1.1, 1.1)
            L = S * r.uniform(0.22, 0.34)
            rach = [(bx + math.cos(la) * L * j / 10, by + math.sin(la) * L * j / 10 + (L * 0.15) * (j / 10) ** 2) for j in range(11)]
            dc.line(rach, fill=(80, 90, 50, 255), width=max(2, int(S * 0.004)))
            col = np.array([0.34, 0.52, 0.2]) if kind != "jacaranda" else np.array([0.3, 0.48, 0.2])
            for j in range(1, 11):
                qx, qy = rach[j]
                for sd in (-1, 1):
                    pa = la + sd * 1.2
                    ll = S * 0.035 * (1.0 - j / 14)
                    c = tuple(int(v * 255) for v in np.clip(col * r.uniform(0.85, 1.15), 0, 1)) + (255,)
                    ex, ey = qx + math.cos(pa) * ll, qy + math.sin(pa) * ll
                    dc.line([(qx, qy), (ex, ey)], fill=c, width=max(3, int(S * 0.012)))
                    dh.line([(qx, qy), (ex, ey)], fill=int(r.uniform(150, 240)), width=max(3, int(S * 0.012)))
        if kind in ("poinciana", "jacaranda"):
            fc = (np.array([0.82, 0.16, 0.08]) if kind == "poinciana" else np.array([0.52, 0.42, 0.78]))
            for k in range(4 if kind == "poinciana" else 12):
                fx = S * r.uniform(0.12, 0.88); fy = S * r.uniform(0.08, 0.7)
                rad = S * r.uniform(0.018, 0.035)
                for q in range(9):
                    ox, oy = r.normal(0, rad * 0.6, 2)
                    c = tuple(int(v * 255) for v in np.clip(fc * r.uniform(0.8, 1.2), 0, 1)) + (255,)
                    rr = rad * r.uniform(0.3, 0.55)
                    dc.ellipse([fx + ox - rr, fy + oy - rr, fx + ox + rr, fy + oy + rr], fill=c)
                    dh.ellipse([fx + ox - rr, fy + oy - rr, fx + ox + rr, fy + oy + rr], fill=255)


def leaf_atlas(name, kind, seed):
    size = 512
    atlas = np.zeros((size * 2, size * 2, 4), np.float32)
    hh = np.zeros((size * 2, size * 2), np.float32)
    for i in range(4):
        c, h = spray(size, seed + i * 13, kind)
        y, x = (i // 2) * size, (i % 2) * size
        atlas[y:y + size, x:x + size] = c
        hh[y:y + size, x:x + size] = h
    a = atlas[..., 3]
    rgb = atlas[..., :3]
    # bleed the colour out under the transparent parts (no dark fringes when mipmapped)
    m = a > 0.5
    if m.any():
        idx = ndimage.distance_transform_edt(~m, return_distances=False, return_indices=True)
        rgb = rgb[idx[0], idx[1]]
    # a little tone variation across each leaf
    rgb = rgb * (0.88 + 0.24 * noise(a.shape, 3, seed, wrap=False)[..., None])
    nrm = normal_from_h(hh, 3.0 if (PHOTO and kind in LEAF_SETS) else 6.0)
    save(name, rgb, a, nrm)
    if PHOTO and kind in LEAF_SETS:
        # the normals at half size (the patch has to stay small; the scans' veins are in the colour)
        np_ = os.path.join(OUT, name + "_nrm.png")
        Image.open(np_).resize((a.shape[1] // 2, a.shape[0] // 2), Image.LANCZOS).save(np_)


# ---------------------------------------------------------------- bark (tiles both ways; v runs up the trunk)
def bark(name, seed, base, blot_cols, blot_scale, streak, rough_h):
    W, H = 512, 1024
    n1 = noise((H, W), (blot_scale * 2.0, blot_scale), seed)
    n2 = noise((H, W), (blot_scale * 1.2, blot_scale * 0.6), seed + 1)
    n3 = noise((H, W), (40, 2), seed + 2)            # long vertical streaks
    fine = noise((H, W), (1.5, 1.0), seed + 3)
    rgb = np.ones((H, W, 3), np.float32) * np.array(base, np.float32)
    for i, (c, th) in enumerate(blot_cols):
        nn = noise((H, W), (blot_scale * 1.6, blot_scale * 0.9), seed + 10 + i)
        k = np.clip((nn - th) / 0.13, 0, 1)[..., None] * 0.75
        rgb = rgb * (1 - k) + np.array(c, np.float32) * k
    rgb *= (1.0 - streak * 0.5 + streak * n3[..., None])
    rgb *= (0.92 + 0.16 * fine[..., None])
    h = n1 * 0.4 + n2 * 0.3 + fine * rough_h + n3 * streak
    save(name, rgb, None, normal_from_h(h, 3.0 + rough_h * 20))


# ---------------------------------------------------------------- fronds and straps (one texture each, not an atlas)
# drawn with the base at the bottom of the image and the tip at the top; the rachis down the middle (u = 0.5)
def _finish(name, col, hgt, W, H, seed):
    col = col.resize((W, H), Image.LANCZOS)
    hgt = hgt.filter(ImageFilter.GaussianBlur(4)).resize((W, H), Image.LANCZOS)
    a = np.asarray(col).astype(np.float32) / 255.0
    rgb, al = a[..., :3], a[..., 3]
    m = al > 0.5
    if m.any():
        idx = ndimage.distance_transform_edt(~m, return_distances=False, return_indices=True)
        rgb = rgb[idx[0], idx[1]]
    rgb = rgb * (0.88 + 0.24 * noise(al.shape, 3, seed, wrap=False)[..., None])
    save(name, np.clip(rgb, 0, 1), al, normal_from_h(np.asarray(hgt).astype(np.float32) / 255.0, 5.0))


BLADES = {     # 0.2.127: the dry tropics' grasses: (blade colour, tip colour, seed heads: colour or None)
    "blade": ((0.34, 0.46, 0.2), None, None),
    "blade_kangaroo": ((0.42, 0.44, 0.2), (0.62, 0.36, 0.18), (0.52, 0.26, 0.14)),     # Themeda: rusty red spikelets
    "blade_spear": ((0.46, 0.48, 0.22), (0.7, 0.6, 0.32), (0.22, 0.15, 0.1)),           # black spear grass: dark twisted awns
    "blade_samphire": ((0.42, 0.46, 0.22), (0.62, 0.3, 0.22), None),                    # samphire: fleshy, reddening
    "blade_couch": ((0.38, 0.48, 0.3), (0.55, 0.58, 0.4), None),                        # salt couch: fine, grey-green
}


def frond(name, kind, seed):
    r = np.random.default_rng(seed)
    blade = None
    if kind.startswith("blade"):
        blade = BLADES.get(kind, BLADES["blade"]); kind = "blade"
    if kind == "fan":
        W = H = 1024
    elif kind in ("strap", "blade"):
        W, H = 128, 1024
    elif kind == "banana":
        W, H = 512, 1024
    else:
        W, H = 512, 2048
    SS = 2
    col = Image.new("RGBA", (W * SS, H * SS), (0, 0, 0, 0)); hgt = Image.new("L", (W * SS, H * SS), 0)
    dc, dh = ImageDraw.Draw(col), ImageDraw.Draw(hgt)
    Wp, Hp = W * SS, H * SS
    cx = Wp / 2
    if kind in ("palm", "coconut"):
        base = np.array([0.32, 0.46, 0.18]) if kind == "palm" else np.array([0.42, 0.5, 0.2])
        dc.line([(cx, Hp), (cx, 0)], fill=(150, 150, 80, 255), width=int(Wp * 0.02))
        n = 64
        for i in range(n):
            t = 0.12 + 0.86 * i / n
            y0 = Hp * (1 - t)
            for sd in (-1, 1):
                L = Wp * 0.5 * (0.6 + 0.4 * math.sin(min(t * 1.4, 1.0) * math.pi / 2)) * (1.0 - 0.6 * max(0, t - 0.75) / 0.25) * r.uniform(0.9, 1.0)
                droop = Hp * r.uniform(0.02, 0.05)
                pts = [(cx + sd * L * u, y0 - Hp * 0.05 * u + droop * u * u) for u in np.linspace(0, 1, 10)]
                c = tuple(int(v * 255) for v in np.clip(base * r.uniform(0.85, 1.15), 0, 1)) + (255,)
                wl = Wp * 0.022
                dc.line(pts, fill=c, width=int(wl)); dh.line(pts, fill=int(r.uniform(150, 240)), width=int(wl))
    elif kind == "fern":
        base = np.array([0.36, 0.52, 0.2])
        dc.line([(cx, Hp), (cx, 0)], fill=(70, 55, 35, 255), width=int(Wp * 0.018))
        n = 34
        for i in range(n):
            t = 0.08 + 0.9 * i / n
            y0 = Hp * (1 - t)
            for sd in (-1, 1):
                L = Wp * 0.49 * math.sin(min(t, 0.999) * math.pi) ** 0.6
                pa = math.pi / 2 - sd * 1.15
                ex, ey = cx + math.cos(pa) * L * sd * sd * (1 if sd > 0 else -1) * 0 + sd * L * 0.92, y0 - L * 0.35
                dc.line([(cx, y0), (ex, ey)], fill=(80, 90, 40, 255), width=max(2, int(Wp * 0.005)))
                for j in range(1, 14):
                    u = j / 14
                    qx, qy = cx + (ex - cx) * u, y0 + (ey - y0) * u
                    pl = Wp * 0.035 * (1 - u * 0.7)
                    c = tuple(int(v * 255) for v in np.clip(base * r.uniform(0.85, 1.15), 0, 1)) + (255,)
                    for s2 in (-1, 1):
                        dc.line([(qx, qy), (qx + s2 * pl * 0.3, qy - s2 * pl * 0.95 * (-1))], fill=c, width=max(3, int(Wp * 0.011)))
                        dh.line([(qx, qy), (qx + s2 * pl * 0.3, qy + s2 * pl * 0.95)], fill=int(r.uniform(140, 240)), width=max(3, int(Wp * 0.011)))
    elif kind == "strap":
        base = np.array([0.30, 0.44, 0.18])
        pts_l, pts_r = [], []
        for j in range(60):
            t = j / 59
            w = Wp * 0.46 * (1.0 - t ** 2.5)
            y = Hp * (1 - t)
            tooth = (Wp * 0.03) if (j % 3 == 0 and t > 0.1) else 0
            pts_l.append((cx - w - tooth, y)); pts_r.append((cx + w + tooth, y))
        c = tuple(int(v * 255) for v in base) + (255,)
        dc.polygon(pts_l + pts_r[::-1], fill=c); dh.polygon(pts_l + pts_r[::-1], fill=180)
        dc.line([(cx, Hp), (cx, Hp * 0.05)], fill=tuple(int(v * 255 * 0.75) for v in base) + (255,), width=int(Wp * 0.05))
        for k in range(3):
            xx = cx + (k - 1) * Wp * 0.22
            dc.line([(xx, Hp), (cx + (xx - cx) * 0.1, Hp * 0.03)], fill=tuple(int(min(255, v * 255 * 1.15)) for v in base) + (255,), width=max(2, int(Wp * 0.02)))
    elif kind == "banana":
        # a broad paddle torn into strips by the wind, a pale midrib
        base = np.array([0.36, 0.52, 0.2])
        pts_l, pts_r = [], []
        for j in range(80):
            t = j / 79
            w = Wp * 0.47 * math.sin(math.pi * min(t * 1.08, 1.0)) ** 0.5
            y = Hp * (1 - t)
            pts_l.append((cx - w, y)); pts_r.append((cx + w, y))
        c = tuple(int(v * 255) for v in base) + (255,)
        dc.polygon(pts_l + pts_r[::-1], fill=c); dh.polygon(pts_l + pts_r[::-1], fill=190)
        # the tears: thin transparent cuts from the edge in to near the rib, along the veins
        for k in range(26):
            t = r.uniform(0.1, 0.95)
            y = Hp * (1 - t)
            sd = 1 if r.random() < 0.5 else -1
            w = Wp * 0.47 * math.sin(math.pi * min(t * 1.08, 1.0)) ** 0.5
            x0 = cx + sd * w * 1.02
            x1 = cx + sd * Wp * r.uniform(0.03, 0.12)
            dc.line([(x0, y - Hp * 0.01), (x1, y + Hp * 0.015)], fill=(0, 0, 0, 0), width=max(3, int(Wp * 0.008)))
        for k in range(40):
            t = k / 40
            y = Hp * (1 - t)
            col2 = tuple(int(v * 255 * 1.08) for v in base) + (255,)
            dc.line([(cx, y), (cx - Wp * 0.45, y - Hp * 0.04)], fill=col2, width=2)
            dc.line([(cx, y), (cx + Wp * 0.45, y - Hp * 0.04)], fill=col2, width=2)
        dc.line([(cx, Hp), (cx, Hp * 0.02)], fill=(190, 200, 120, 255), width=int(Wp * 0.05))
    elif kind == "blade":
        # a few long thin grass blades side by side (grass trees, tussocks, lomandra)
        for k in range(5):
            xx = Wp * (0.15 + 0.7 * k / 4) + r.uniform(-Wp * 0.04, Wp * 0.04)
            base = np.array(blade[0]) * r.uniform(0.8, 1.15)
            ww = Wp * r.uniform(0.07, 0.11)
            pts_l, pts_r = [], []
            bend = r.uniform(-0.08, 0.08) * Wp
            for j in range(30):
                t = j / 29
                w = ww * (1.0 - t ** 1.5) * 0.5
                y = Hp * (1 - t * r.uniform(0.92, 1.0))
                x = xx + bend * t * t
                pts_l.append((x - w, y)); pts_r.append((x + w, y))
            tip = np.clip(base * np.array([1.4, 1.15, 0.8]), 0, 1) if blade[1] is None else np.array(blade[1]) * r.uniform(0.85, 1.1)
            c = tuple(int(v * 255) for v in base) + (255,)
            dc.polygon(pts_l + pts_r[::-1], fill=c); dh.polygon(pts_l + pts_r[::-1], fill=int(r.uniform(150, 230)))
            dc.line([pts_l[22], pts_l[-1]], fill=tuple(int(np.clip(v, 0, 1) * 255) for v in tip) + (255,), width=max(1, int(ww * 0.3)))
            if blade[2] is not None and k % 2 == 0:
                # a seed head at the tip: spikelets (and their awns) off a thin stalk
                hx, hy = pts_l[-1][0] + ww * 0.5, pts_l[-1][1]
                hc = tuple(int(v * 255 * r.uniform(0.85, 1.1)) for v in blade[2]) + (255,)
                for q in range(9):
                    yy = hy + Hp * 0.012 * q
                    sd = 1 if q % 2 else -1
                    dc.line([(hx, yy), (hx + sd * Wp * 0.09, yy - Hp * 0.02)], fill=hc, width=max(2, int(Wp * 0.03)))
                    dh.line([(hx, yy), (hx + sd * Wp * 0.09, yy - Hp * 0.02)], fill=200, width=max(2, int(Wp * 0.03)))
    elif kind == "fan":
        base = np.array([0.30, 0.44, 0.2])
        ox, oy = Wp / 2, Hp * 0.62
        nseg = 48
        for i in range(nseg):
            a = math.pi * (-0.05 + 1.1 * i / (nseg - 1))
            ang = math.pi + a
            L = Wp * r.uniform(0.42, 0.49)
            c = tuple(int(v * 255) for v in np.clip(base * r.uniform(0.85, 1.15), 0, 1)) + (255,)
            pts = []
            for u in np.linspace(0, 1, 14):
                droop = (u > 0.62) * (u - 0.62) ** 2 * Hp * 0.9
                pts.append((ox + math.cos(ang) * L * u, oy + math.sin(ang) * L * u + droop))
            wseg = Wp * 0.045
            dc.line(pts[:10], fill=c, width=int(wseg)); dh.line(pts[:10], fill=200, width=int(wseg))
            dc.line(pts[9:], fill=c, width=int(wseg * 0.45)); dh.line(pts[9:], fill=170, width=int(wseg * 0.45))
        dc.ellipse([ox - Wp * 0.03, oy - Wp * 0.03, ox + Wp * 0.03, oy + Wp * 0.03], fill=(110, 110, 60, 255))
    _finish(name, col, hgt, W, H, seed)


def bark_rings(name, seed, base, spacing, contrast):
    """palm and pandanus trunks: the leaf-scar rings"""
    W, H = 256, 1024
    rgb = np.ones((H, W, 3), np.float32) * np.array(base, np.float32)
    y = np.arange(H, dtype=np.float32)[:, None]
    rings = 0.5 + 0.5 * np.sin(y / spacing * 2 * math.pi + noise((H, W), (2, 20), seed) * 3.0)
    rings = rings ** 6
    rgb *= (1.0 - contrast * rings[..., None])
    rgb *= (0.9 + 0.2 * noise((H, W), (6, 3), seed + 1)[..., None])
    h = 1.0 - rings + noise((H, W), (1, 1), seed + 2) * 0.2
    save(name, rgb, None, normal_from_h(h, 4.0))


if __name__ == "__main__" and "--leaves" in sys.argv:
    # 0.2.140: only the leaf atlases that use scans (the seeds are the ones they were drawn with)
    SEEDS = {"eucalypt": 3, "paperbark": 41, "broad": 61, "camphor": 63, "fig": 67, "brushbox": 69, "banksia": 71, "cottonwood": 73,
             "lillypilly": 111, "mango": 113, "macadamia": 115, "frangipani": 117, "flame": 119, "bottlebrush": 121, "hooppine": 123,
             "lantana": 125, "bamboo": 127, "greymangrove": 155, "rivermangrove": 157, "redmangrove": 159, "vine": 167, "almond": 169,
             "blackbean": 171, "bloodwood": 175, "kapok": 177, "plum": 179}
    only = [a for a in sys.argv[2:] if not a.startswith("--")]
    for kd, sd in SEEDS.items():
        if only and kd not in only: continue
        leaf_atlas(kd + "_leaf", kd, sd)
        print("leaf", kd)
    sys.exit(0)

if __name__ == "__main__":
    import sys as _s
    if "--new" in _s.argv:
        pass
    leaf_atlas("eucalypt_leaf", "eucalypt", 3)
    leaf_atlas("paperbark_leaf", "paperbark", 41)
    bark("bark_spotted", 11, (0.80, 0.77, 0.70), [((0.62, 0.62, 0.60), 0.55), ((0.74, 0.62, 0.56), 0.62), ((0.55, 0.57, 0.45), 0.7)], 9, 0.25, 0.15)
    bark("bark_ghost", 21, (0.90, 0.89, 0.86), [((0.82, 0.76, 0.74), 0.62), ((0.74, 0.74, 0.72), 0.68)], 12, 0.15, 0.08)
    bark("bark_redgum", 31, (0.60, 0.58, 0.54), [((0.45, 0.42, 0.38), 0.5), ((0.70, 0.66, 0.60), 0.63)], 7, 0.35, 0.3)
    bark("bark_paper", 51, (0.82, 0.78, 0.68), [((0.66, 0.6, 0.5), 0.5), ((0.9, 0.87, 0.8), 0.6), ((0.5, 0.45, 0.38), 0.72)], 4, 0.6, 0.6)
    print("tree textures ->", OUT)
    # 0.2.82
    leaf_atlas("broad_leaf", "broad", 61)
    leaf_atlas("camphor_leaf", "camphor", 63)
    leaf_atlas("fig_leaf", "fig", 67)
    leaf_atlas("brushbox_leaf", "brushbox", 69)
    leaf_atlas("banksia_leaf", "banksia", 71)
    leaf_atlas("cottonwood_leaf", "cottonwood", 73)
    leaf_atlas("needle_leaf", "needle", 75)
    leaf_atlas("poinciana_leaf", "poinciana", 77)
    leaf_atlas("jacaranda_leaf", "jacaranda", 79)
    frond("palm_frond", "palm", 81)
    frond("coconut_frond", "coconut", 83)
    frond("fern_frond", "fern", 85)
    frond("strap_leaf", "strap", 87)
    frond("fan_frond", "fan", 89)
    bark("bark_tallow", 91, (0.46, 0.37, 0.29), [((0.36, 0.29, 0.22), 0.5), ((0.55, 0.47, 0.38), 0.62)], 3, 0.7, 0.5)
    bark("bark_brushbox", 93, (0.70, 0.50, 0.38), [((0.60, 0.42, 0.32), 0.55), ((0.78, 0.6, 0.46), 0.62)], 10, 0.2, 0.1)
    bark("bark_camphor", 95, (0.44, 0.41, 0.37), [((0.34, 0.31, 0.28), 0.5)], 3, 0.8, 0.5)
    bark("bark_fig", 97, (0.60, 0.59, 0.55), [((0.52, 0.52, 0.48), 0.55), ((0.68, 0.66, 0.6), 0.65)], 14, 0.1, 0.08)
    bark("bark_treefern", 99, (0.36, 0.28, 0.2), [((0.44, 0.34, 0.24), 0.5)], 2, 0.6, 0.7)
    bark("bark_banksia", 101, (0.50, 0.47, 0.43), [((0.40, 0.38, 0.35), 0.5)], 3, 0.5, 0.5)
    bark("bark_casuarina", 103, (0.36, 0.33, 0.30), [((0.28, 0.26, 0.24), 0.5)], 3, 0.7, 0.45)
    bark("bark_poinciana", 105, (0.56, 0.53, 0.47), [((0.48, 0.46, 0.42), 0.55)], 9, 0.15, 0.1)
    bark_rings("bark_palm", 107, (0.62, 0.61, 0.57), 26.0, 0.35)
    bark_rings("bark_pandanus", 109, (0.60, 0.57, 0.52), 14.0, 0.3)
    print("0.2.82 textures done")
    # 0.2.87
    for nm, kd, sd in (("lillypilly_leaf", "lillypilly", 111), ("mango_leaf", "mango", 113), ("macadamia_leaf", "macadamia", 115),
                       ("frangipani_leaf", "frangipani", 117), ("flame_leaf", "flame", 119), ("bottlebrush_leaf", "bottlebrush", 121),
                       ("hooppine_leaf", "hooppine", 123), ("lantana_leaf", "lantana", 125), ("bamboo_leaf", "bamboo", 127)):
        leaf_atlas(nm, kd, sd)
    frond("banana_frond", "banana", 129)
    frond("grass_blade", "blade", 131)
    bark_scribbly("bark_scribbly", 133)
    bark("bark_ironbark", 135, (0.17, 0.15, 0.13), [((0.10, 0.09, 0.08), 0.5), ((0.27, 0.23, 0.2), 0.62)], 2, 0.9, 0.8)
    bark("bark_blackbutt", 137, (0.40, 0.36, 0.31), [((0.28, 0.25, 0.22), 0.5), ((0.52, 0.48, 0.42), 0.62)], 3, 0.8, 0.6)
    bark("bark_mahogany", 139, (0.44, 0.30, 0.22), [((0.34, 0.22, 0.16), 0.5), ((0.52, 0.38, 0.28), 0.62)], 3, 0.7, 0.55)
    bark("bark_frangipani", 141, (0.56, 0.56, 0.49), [((0.48, 0.49, 0.43), 0.55)], 10, 0.1, 0.08)
    bark("bark_mango", 143, (0.30, 0.28, 0.25), [((0.22, 0.21, 0.19), 0.5), ((0.38, 0.35, 0.3), 0.62)], 4, 0.5, 0.4)
    bark_rings("bark_hooppine", 145, (0.44, 0.33, 0.26), 18.0, 0.3)
    bark_rings("bark_grasstree", 147, (0.11, 0.10, 0.09), 6.0, 0.35)
    bark_rings("bark_banana", 149, (0.46, 0.50, 0.30), 60.0, 0.15)
    bark_rings("bark_bamboo", 151, (0.52, 0.60, 0.28), 170.0, 0.45)
    print("0.2.87 textures done")
    # 0.2.92: the slash pine's plated bark
    bark("bark_slashpine", 153, (0.36, 0.22, 0.15), [((0.24, 0.14, 0.1), 0.5), ((0.5, 0.34, 0.24), 0.62)], 3, 0.85, 0.7)
    print("0.2.92 textures done")
    # 0.2.93: the mangroves
    for nm, kd, sd in (("greymangrove_leaf", "greymangrove", 155), ("rivermangrove_leaf", "rivermangrove", 157), ("redmangrove_leaf", "redmangrove", 159)):
        leaf_atlas(nm, kd, sd)
    bark("bark_greymangrove", 161, (0.60, 0.60, 0.54), [((0.48, 0.50, 0.44), 0.55), ((0.70, 0.69, 0.62), 0.63), ((0.42, 0.40, 0.34), 0.72)], 7, 0.2, 0.12)
    bark("bark_rivermangrove", 163, (0.40, 0.37, 0.32), [((0.32, 0.30, 0.26), 0.55), ((0.48, 0.45, 0.39), 0.63)], 5, 0.3, 0.2)
    bark("bark_redmangrove", 165, (0.33, 0.28, 0.24), [((0.24, 0.20, 0.17), 0.5), ((0.42, 0.37, 0.31), 0.62)], 3, 0.6, 0.45)
    print("0.2.93 textures done")
    # 0.2.102: the island's vines and new trees
    for nm, kd, sd in (("vine_leaf", "vine", 167), ("almond_leaf", "almond", 169), ("blackbean_leaf", "blackbean", 171)):
        leaf_atlas(nm, kd, sd)
    bark("bark_vine", 173, (0.33, 0.27, 0.20), [((0.25, 0.20, 0.15), 0.5), ((0.42, 0.36, 0.27), 0.62)], 6, 0.9, 0.5)
    print("0.2.102 textures done")
    # 0.2.127: Magnetic Island's own
    for nm, kd, sd in (("bloodwood_leaf", "bloodwood", 175), ("kapok_leaf", "kapok", 177), ("plum_leaf", "plum", 179)):
        leaf_atlas(nm, kd, sd)
    for nm, sd in (("blade_kangaroo", 181), ("blade_spear", 183), ("blade_samphire", 185), ("blade_couch", 187)):
        frond(nm, nm, sd)
    # bloodwood: brown tessellated (rough, plated) the whole way up; Moreton Bay ash: the same "stocking" low down,
    # smooth white above (the plating is in the colour); kapok: smooth grey-brown; Burdekin plum: dark, flaky
    bark("bark_bloodwood", 189, (0.42, 0.30, 0.22), [((0.30, 0.21, 0.15), 0.5), ((0.52, 0.38, 0.28), 0.62)], 2, 0.3, 0.9)
    bark("bark_moretonash", 191, (0.86, 0.84, 0.78), [((0.70, 0.68, 0.64), 0.6), ((0.42, 0.36, 0.3), 0.74)], 8, 0.12, 0.12)
    bark("bark_kapok", 193, (0.52, 0.48, 0.42), [((0.44, 0.41, 0.36), 0.55)], 8, 0.15, 0.1)
    bark("bark_plum", 195, (0.30, 0.28, 0.25), [((0.22, 0.20, 0.18), 0.5), ((0.4, 0.37, 0.33), 0.62)], 3, 0.5, 0.6)
    print("0.2.127 textures done")
