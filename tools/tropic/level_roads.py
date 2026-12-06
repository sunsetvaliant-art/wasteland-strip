"""0.2.121: level the island's roads across. The generator (gen_island.py, roads stage) cut the formation to the road's
level only out to the seal's edge plus 2 m; with the ground on 5 m triangles, every triangle the seal's edge lies on
had an outer corner up the batter (or down the fill), so on a side slope the bitumen leaned with the facets.

This widens the formation to the seal plus 5.5 m each side (every triangle under the seal then has all three corners
at the road's level), at the level the road already has along its centreline, and re-cuts the batters from the new
edge (1:1 in cut with the table drain, 1:2 in fill, no more than ~12 m off the natural ground), leaving rivers and
anything over 4 m of change alone. It works on the shipped height.bin.gz in place (run it once; it says if it's
already been run).   python3 tools/tropic/level_roads.py
"""
import gzip, json, math, os, struct, sys
import numpy as np
sys.path.insert(0, os.path.dirname(__file__))
import erode as E

GAME = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(GAME, "assets", "world", "tropic")
X0 = Z0 = -10240.0
N5 = 3072
EXTRA = 5.5
MARK = os.path.join(OUT, "roads_levelled.txt")


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def read_lines(path):
    out = []
    with open(path, "rb") as f:
        nt, = struct.unpack("<I", f.read(4))
        for _ in range(nt):
            tx, tz, np_ = struct.unpack("<iiI", f.read(12))
            for _ in range(np_):
                hs, sf, mk, wl, n = struct.unpack("<ffffI", f.read(20))
                pts = np.frombuffer(f.read(n * 20), np.float32).reshape(n, 5)
                out.append((hs, pts[:, :2].astype(np.float64)))
    return out


def bilinear(h, x, z):
    fi = (z - Z0) / 5.0 - 0.5
    fj = (x - X0) / 5.0 - 0.5
    i0 = np.clip(np.floor(fi).astype(int), 0, N5 - 2); j0 = np.clip(np.floor(fj).astype(int), 0, N5 - 2)
    a = np.clip(fi - i0, 0, 1); b = np.clip(fj - j0, 0, 1)
    return (h[i0, j0] * (1 - a) * (1 - b) + h[i0, j0 + 1] * (1 - a) * b + h[i0 + 1, j0] * a * (1 - b) + h[i0 + 1, j0 + 1] * a * b)


def main():
    if os.path.exists(MARK) and "--force" not in sys.argv:
        print("already levelled (", open(MARK).read().strip(), "): --force to run again")
        return
    raw = gzip.decompress(open(os.path.join(OUT, "height.bin.gz"), "rb").read())
    h = np.frombuffer(raw, np.float32).reshape(N5, N5).copy()
    h0 = h.copy()
    lines = read_lines(os.path.join(OUT, "lines.bin"))
    seg = []
    for hs, p in lines:
        if len(p) < 2: continue
        y = bilinear(h, p[:, 0], p[:, 1])          # the formation level along the centreline as the generator cut it
        # (a light smoothing along the road: where the old narrow formation met a batter corner the centre sample
        # could pick up a few cm of it)
        if len(y) >= 5:
            ys = np.convolve(np.pad(y, 2, mode="edge"), np.ones(5) / 5.0, mode="valid")
            y = np.where(np.abs(ys - y) < 0.3, ys, y)
        w = hs + EXTRA
        for i in range(len(p) - 1):
            seg.append([p[i, 0], p[i, 1], p[i + 1, 0], p[i + 1, 1], y[i], y[i + 1], w, w])
    seg = np.array(seg, np.float64)
    print("segments", len(seg))
    dist, yv, hwv, sid = E.stamp(N5, N5, X0, Z0, 5.0, seg, 60.0)
    near = sid >= 0
    # rivers: keep their beds and banks as they are (fords, and under bridges)
    rseg = []
    for r in json.load(open(os.path.join(OUT, "rivers.json"))):
        q = r["pts"]
        for i in range(len(q) - 1):
            w = max(float(q[i][3]), float(q[i + 1][3])) * 0.5 + 4.0
            rseg.append([q[i][0], q[i][1], q[i + 1][0], q[i + 1][1], 0, 0, w, w])
    rd, _, rhw, rs = E.stamp(N5, N5, X0, Z0, 5.0, np.array(rseg, np.float64), 1.0)
    river = (rs >= 0) & (rd <= rhw)
    # and the town lots and features (houses, the oval, the airstrip...) keep the ground they were built on
    keep = np.zeros((N5, N5), bool)
    rects = [(l[1], l[2], l[3], l[4], l[5]) for l in json.load(open(os.path.join(OUT, "buildings.json")))["lots"]]
    rects += [(o["x"], o["z"], o.get("yaw", 0.0), o.get("w", 10.0), o.get("d", 10.0)) for o in json.load(open(os.path.join(OUT, "features.json"))) if "x" in o]
    for x, z, yaw, w, dd in rects:
        c, s_ = math.cos(yaw), math.sin(yaw)
        r = math.hypot(w, dd) / 2 + 6.0
        i0 = max(int((z - r - Z0) / 5) - 1, 0); i1 = min(int((z + r - Z0) / 5) + 2, N5)
        j0 = max(int((x - r - X0) / 5) - 1, 0); j1 = min(int((x + r - X0) / 5) + 2, N5)
        ii, jj = np.mgrid[i0:i1, j0:j1]
        px = X0 + (jj + 0.5) * 5.0 - x; pz = Z0 + (ii + 0.5) * 5.0 - z
        # (either way round the yaw's taken: a few metres more kept is no harm)
        for sg in (1.0, -1.0):
            u = px * c - sg * pz * s_; v = sg * px * s_ + pz * c
            keep[i0:i1, j0:j1] |= (np.abs(u) <= w / 2 + 5.0) & (np.abs(v) <= dd / 2 + 5.0)
    e = np.maximum(dist - hwv, 0)
    cut = h > yv
    hc = np.minimum(h, yv - 0.04 + e * 1.0 - 0.45 * np.exp(-((e - 1.2) / 0.9) ** 2))
    hf = np.maximum(h, yv - 0.04 - e * 0.5)
    taper = 1.0 - smoothstep(30.0, 60.0, e)
    hc = np.maximum(hc, h - 12.0 * taper - 0.5)
    hf = np.minimum(hf, h + 10.0 * taper + 0.5)
    hn = np.where(cut, hc, hf)
    hn = np.where(dist <= hwv, yv - 0.04, hn)
    ok = near & ~river & ~keep & (np.abs(hn - h) <= 4.0)
    h = np.where(ok, hn, h).astype(np.float32)
    d = h - h0
    ch = np.abs(d) > 0.02
    print("changed %d vertices (%.2f km^2): cut %.0f m^3, fill %.0f m^3, biggest cut %.2f m, fill %.2f m" % (
        ch.sum(), ch.sum() * 25e-6, -d[d < 0].sum() * 25, d[d > 0].sum() * 25, -d.min(), d.max()))
    with open(os.path.join(OUT, "height.bin.gz"), "wb") as f:
        f.write(gzip.compress(h.tobytes(), 9))
    open(MARK, "w").write("formation +%.1f m each side, %d vertices\n" % (EXTRA, ch.sum()))


if __name__ == "__main__":
    main()
