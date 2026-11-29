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
def spray(size, seed, kind):
    """one spray drawn at 4x: a twig from the top centre, leaves hanging off it. -> (rgba float, height)"""
    S = size * 4
    r = np.random.default_rng(seed)
    col = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    hgt = Image.new("L", (S, S), 0)
    dc, dh = ImageDraw.Draw(col), ImageDraw.Draw(hgt)
    for tw in range(4 if kind == "eucalypt" else 5):
        _twig(dc, dh, r, S, kind, S * (0.5 + r.uniform(-0.08, 0.08)), S * 0.02, math.pi / 2 + (tw - 1.5) * 0.42 + r.uniform(-0.15, 0.15))
    col = col.resize((size, size), Image.LANCZOS)
    hgt = hgt.filter(ImageFilter.GaussianBlur(6)).resize((size, size), Image.LANCZOS)
    return np.asarray(col).astype(np.float32) / 255.0, np.asarray(hgt).astype(np.float32) / 255.0


def _twig(dc, dh, r, S, kind, x, y, ang):
    pts = []
    n_seg = 12
    seg = S * (0.062 if kind == "eucalypt" else 0.06)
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
    nleaf = 16 if kind == "eucalypt" else 30
    for i in range(nleaf):
        t = 0.08 + 0.9 * i / nleaf
        k = min(int(t * (len(pts) - 1)), len(pts) - 2)
        f = t * (len(pts) - 1) - k
        px = pts[k][0] * (1 - f) + pts[k + 1][0] * f
        py = pts[k][1] * (1 - f) + pts[k + 1][1] * f
        side = 1 if i % 2 else -1
        if kind == "eucalypt":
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
        if kind == "eucalypt":
            base = np.array([0.46, 0.51, 0.31]) * r.uniform(0.85, 1.12) + r.normal(0, 0.025, 3)
            if r.random() < 0.12: base = np.array([0.55, 0.42, 0.28]) * r.uniform(0.85, 1.05)      # an old reddish leaf
        else:
            base = np.array([0.38, 0.47, 0.27]) * r.uniform(0.85, 1.12) + r.normal(0, 0.02, 3)
        c = tuple(int(v * 255) for v in np.clip(base, 0, 1)) + (255,)
        dc.polygon(poly, fill=c)
        dh.polygon(poly, fill=int(r.uniform(150, 255)))
        # the midrib, lighter
        rib = [((left[j][0] + right[j][0]) / 2, (left[j][1] + right[j][1]) / 2) for j in range(m + 1)]
        dc.line(rib, fill=tuple(int(min(255, v * 255 * 1.25)) for v in base) + (255,), width=max(2, int(W * 0.08)))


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
    nrm = normal_from_h(hh, 6.0)
    save(name, rgb, a, nrm)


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


if __name__ == "__main__":
    leaf_atlas("eucalypt_leaf", "eucalypt", 3)
    leaf_atlas("paperbark_leaf", "paperbark", 41)
    bark("bark_spotted", 11, (0.80, 0.77, 0.70), [((0.62, 0.62, 0.60), 0.55), ((0.74, 0.62, 0.56), 0.62), ((0.55, 0.57, 0.45), 0.7)], 9, 0.25, 0.15)
    bark("bark_ghost", 21, (0.90, 0.89, 0.86), [((0.82, 0.76, 0.74), 0.62), ((0.74, 0.74, 0.72), 0.68)], 12, 0.15, 0.08)
    bark("bark_redgum", 31, (0.60, 0.58, 0.54), [((0.45, 0.42, 0.38), 0.5), ((0.70, 0.66, 0.60), 0.63)], 7, 0.35, 0.3)
    bark("bark_paper", 51, (0.82, 0.78, 0.68), [((0.66, 0.6, 0.5), 0.5), ((0.9, 0.87, 0.8), 0.6), ((0.5, 0.45, 0.38), 0.72)], 4, 0.6, 0.6)
    print("tree textures ->", OUT)
