"""0.2.142: the clouds' 3D noises, after Guerrilla's Nubis (Schneider, Advances in Real-Time Rendering 2015/2017):
  assets/sky/cloud_shape.png   128^3: R Perlin-Worley (soft Perlin billows dilated by inverted Worley cells: the
                               cauliflower), G B A Worley FBM at 3 frequencies (for eroding the shape's edges)
  assets/sky/cloud_detail.png  32^3: R G B Worley FBM at higher frequencies (the wispy fringe)
All tile in x, y and z. Saved as a vertical strip of slices (a Texture3D import with that many vertical slices).
    python3 make_cloud_noise.py OUTDIR"""
import sys, os
import numpy as np
from PIL import Image

def worley(n, cells, seed):
    rng = np.random.default_rng(seed)
    pts = rng.random((cells, cells, cells, 3))
    g = (np.arange(n) + 0.5) / n * cells
    X, Y, Z = np.meshgrid(g, g, g, indexing="ij")
    ci = np.floor(X).astype(int); cj = np.floor(Y).astype(int); ck = np.floor(Z).astype(int)
    best = np.full(X.shape, 9.0)
    for di in (-1, 0, 1):
        for dj in (-1, 0, 1):
            for dk in (-1, 0, 1):
                a, b, c = ci + di, cj + dj, ck + dk
                p = pts[a % cells, b % cells, c % cells]
                d = (X - (a + p[..., 0])) ** 2 + (Y - (b + p[..., 1])) ** 2 + (Z - (c + p[..., 2])) ** 2
                best = np.minimum(best, d)
    return 1.0 - np.clip(np.sqrt(best), 0, 1)          # inverted: 1 at the points

def perlin(n, period, seed):
    rng = np.random.default_rng(seed)
    g = rng.normal(size=(period, period, period, 3))
    g /= np.linalg.norm(g, axis=-1, keepdims=True)
    c = (np.arange(n) + 0.5) / n * period
    X, Y, Z = np.meshgrid(c, c, c, indexing="ij")
    i0 = np.floor(X).astype(int); j0 = np.floor(Y).astype(int); k0 = np.floor(Z).astype(int)
    fx, fy, fz = X - i0, Y - j0, Z - k0
    f = lambda t: t * t * t * (t * (t * 6 - 15) + 10)
    u, v, w = f(fx), f(fy), f(fz)
    out = 0
    for di in (0, 1):
        for dj in (0, 1):
            for dk in (0, 1):
                gg = g[(i0 + di) % period, (j0 + dj) % period, (k0 + dk) % period]
                dot = gg[..., 0] * (fx - di) + gg[..., 1] * (fy - dj) + gg[..., 2] * (fz - dk)
                wt = (u if di else 1 - u) * (v if dj else 1 - v) * (w if dk else 1 - w)
                out = out + wt * dot
    return out

def fbm_perlin(n, base, oct, seed):
    s = 0; a = 1; tot = 0
    for o in range(oct):
        s = s + perlin(n, base * 2 ** o, seed + o) * a; tot += a; a *= 0.5
    return s / tot

def fbm_worley(n, base, seed):
    return worley(n, base, seed) * 0.625 + worley(n, base * 2, seed + 1) * 0.25 + worley(n, base * 4, seed + 2) * 0.125

def remap(v, lo, hi, a, b):
    return a + (v - lo) / (hi - lo) * (b - a)

def save(vol, path):
    n = vol.shape[0]
    # (x, y, z) -> slices along z, each slice an image x across, y down; stacked vertically
    rows = [np.transpose(vol[:, :, k], (1, 0, 2)) for k in range(n)]
    img = np.concatenate(rows, axis=0)
    Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8), "RGBA").save(path)

out = sys.argv[1]
N = 128
p = fbm_perlin(N, 4, 4, 11)
p = np.clip(p * 0.5 + 0.5, 0, 1) * 1.2 - 0.1
w0 = fbm_worley(N, 4, 21)
pw = remap(np.clip(p, 0, 1), 0.0, 1.0, w0, 1.0)               # Perlin-Worley: the billows (Schneider's remap)
def norm(v):
    lo, hi = np.percentile(v, 0.5), np.percentile(v, 99.5)
    return np.clip((v - lo) / (hi - lo), 0, 1)
shape = np.stack([norm(pw), norm(fbm_worley(N, 4, 31)), norm(fbm_worley(N, 8, 41)), norm(fbm_worley(N, 16, 51))], -1)
save(shape, os.path.join(out, "cloud_shape.png"))
M = 32
det = np.stack([norm(fbm_worley(M, 2, 61)), norm(fbm_worley(M, 4, 71)), norm(fbm_worley(M, 8, 81)), np.ones((M, M, M))], -1)
save(det, os.path.join(out, "cloud_detail.png"))
print("ok", shape.shape, det.shape, [(float(shape[..., c].mean()), float(shape[..., c].std())) for c in range(4)])
