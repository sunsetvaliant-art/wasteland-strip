"""Generator 2 (0.2.125): Magnetic Island's features from the real data. out_magnetic.py calls build() and uses the
masks it returns for the ground textures, the coast kinds in the sea map and the plant maps.

  roads      Queensland Roads and Tracks (class, surface): Secondary = main road, sealed streets, unsealed tracks;
             lines.bin (the game's road pieces), the bandits' road graph, roadmask.png (how far to the road's edge)
  creeks     the state's watercourses (with stream order): sandy beds through the bush (Magnetic's creeks run dry
             most of the year), water only in the tidal lower reaches behind the beaches; rivers.json
  coast      every stretch of shore sorted by the LiDAR: rocky (steep, rough: granite headlands and boulder shores),
             mangrove mud (the land cover's mangroves, the state's marine swamps: West Point, Cockle Bay), or sand
  reefs      the GBRMPA fringing reefs (from the state's coastal waters layer) on the bathymetry: the reef flat, the
             front slope; coral heads on both (coral.bin)
  rocks      scanned granite (tools/tropic2/rock_kit.py, kinds 0-5 boulders, 6-7 rock faces): heaped on the rocky
             shores, tors on the rough steep ground, faces on the steepest, scattered through the bush, in the creeks
  buildings  the state's LiDAR building outlines (2025): each one a lot of the right size, turned to its street, its
             kind from its floor area and roof height; towns from the state's populated places
"""
import os, math, json, struct
import numpy as np
from scipy import ndimage
from scipy.spatial import cKDTree
from PIL import Image, ImageDraw

VEC = "/home/claude/geo/vec"
X0 = Z0 = -10240.0
N = 3072
SEA_L = 0.1
RX0, RZ0 = -8960.0, -16960.0
KIND = {"main": dict(hs=3.4, surf=0.0, mark=0.25, wild=0.35), "street": dict(hs=3.0, surf=0.0, mark=0.0, wild=0.45),
        "track": dict(hs=2.1, surf=0.5, mark=0.0, wild=0.7)}


class Frame:
    def __init__(self, clon, clat):
        self.clon, self.clat = clon, clat
        self.mx = 111320.0 * math.cos(math.radians(clat)); self.my = 110574.0

    def xz(self, lon, lat):
        lon = np.asarray(lon, np.float64); lat = np.asarray(lat, np.float64)
        return (lon - self.clon) * self.mx + X0 - 2.5 + 7680.0, (self.clat - lat) * self.my + X0 - 2.5 + 7680.0


def load(name):
    p = os.path.join(VEC, name + ".geojson")
    return json.load(open(p))["features"] if os.path.exists(p) else []


def lines_of(geom):
    if geom is None: return []
    if geom["type"] == "LineString": return [geom["coordinates"]]
    if geom["type"] == "MultiLineString": return geom["coordinates"]
    return []


def rings_of(geom):
    if geom is None: return []
    if geom["type"] == "Polygon": return [geom["coordinates"][0]]
    if geom["type"] == "MultiPolygon": return [p[0] for p in geom["coordinates"]]
    return []


def densify(p, step):
    out = [p[0]]
    for a, b in zip(p[:-1], p[1:]):
        d = math.hypot(b[0] - a[0], b[1] - a[1])
        k = max(1, int(math.ceil(d / step)))
        for i in range(1, k + 1):
            t = i / k
            out.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
    return np.array(out)


def bil(a, x, z):
    sc = np.ndim(x) == 0
    r = ndimage.map_coordinates(a, [np.atleast_1d((np.asarray(z, float) - Z0) / 5.0), np.atleast_1d((np.asarray(x, float) - X0) / 5.0)], order=1, mode="nearest")
    return float(r[0]) if sc else r


def mark(mask, pts):
    j = np.clip(np.round((pts[:, 0] - X0) / 5.0).astype(int), 0, N - 1)
    i = np.clip(np.round((pts[:, 1] - Z0) / 5.0).astype(int), 0, N - 1)
    mask[i, j] = True


def poly_mask(polys):
    im = Image.new("L", (N, N), 0)
    dr = ImageDraw.Draw(im)
    for xs, zs in polys:
        if len(xs) >= 3:
            dr.polygon(list(zip(((xs - X0) / 5.0).tolist(), ((zs - Z0) / 5.0).tolist())), fill=255)
    return np.asarray(im) > 127


def min_rect(x, z):
    """the smallest rectangle round a footprint: centre, angle of its first side, the two side lengths"""
    pts = np.c_[x, z]
    try:
        from scipy.spatial import ConvexHull
        hull = pts[ConvexHull(pts).vertices]
    except Exception:
        hull = pts
    best = None
    for a, b in zip(hull, np.roll(hull, -1, 0)):
        th = math.atan2(b[1] - a[1], b[0] - a[0])
        c, s = math.cos(th), math.sin(th)
        u = hull @ np.array([c, s]); v = hull @ np.array([-s, c])
        area = (u.max() - u.min()) * (v.max() - v.min())
        if best is None or area < best[0]:
            cu = (u.max() + u.min()) / 2; cv = (v.max() + v.min()) / 2
            best = (area, cu * c - cv * s, cu * s + cv * c, th, u.max() - u.min(), v.max() - v.min())
    return best[1:]


def build(OUT, fr, h, land, cov, dl, ds, slope, log=print):
    rng = np.random.default_rng(125)
    island_near = ndimage.distance_transform_edt(~land) * 5.0 < 400      # (the mainland's things left out)

    def on_island(x, z):
        j = int(np.clip((x - X0) / 5, 0, N - 1)); i = int(np.clip((z - Z0) / 5, 0, N - 1))
        return bool(island_near[i, j])

    # ---------------------------------------------------------------- roads
    pieces = []
    rmask = {k: np.zeros((N, N), bool) for k in KIND}
    for f in load("roads"):
        p = f["properties"]
        cls = p.get("class"); surf = p.get("surface_type") or ""
        if cls in ("Walkway", "Ferry") or p.get("op_status_ind") not in (None, "Operational"): continue
        kind = "main" if cls == "Secondary" else ("track" if cls == "Track" or surf.lower().startswith("unsealed") else "street")
        for ln in lines_of(f["geometry"]):
            x, z = fr.xz([c[0] for c in ln], [c[1] for c in ln])
            if len(x) < 2 or not on_island(x[len(x) // 2], z[len(z) // 2]): continue
            q = densify(np.c_[x, z], 4.0)
            pieces.append((kind, q, p.get("road_name_full") or ""))
            mark(rmask[kind], q)
    roadclear = np.full((N, N), 99.0, np.float32)
    for k, m in rmask.items():
        if m.any(): roadclear = np.minimum(roadclear, ndimage.distance_transform_edt(~m) * 5.0 - KIND[k]["hs"])
    tiles = {}
    for kind, q, _ in pieces:
        K = KIND[kind]
        al = np.r_[0, np.cumsum(np.hypot(*np.diff(q, axis=0).T))]
        hd = np.unwrap(np.arctan2(np.gradient(q[:, 1]), np.gradient(q[:, 0])))
        curv = np.abs(np.gradient(hd)) / 4.0
        cf = (ndimage.maximum_filter1d(curv, 9) > 1 / 150.0).astype(np.float32)
        key = [(int(math.floor((x - RX0) / 1024)), int(math.floor((z - RZ0) / 1024))) for x, z in q]
        s0 = 0
        for i in range(1, len(q) + 1):
            if i == len(q) or key[i] != key[s0]:
                e_ = min(i + 1, len(q))
                if e_ - s0 >= 2:
                    pts = np.column_stack([q[s0:e_, 0], q[s0:e_, 1], al[s0:e_], np.zeros(e_ - s0), cf[s0:e_]]).astype(np.float32)
                    tiles.setdefault(key[s0], []).append((K["hs"], K["surf"], K["mark"], K["wild"], pts))
                s0 = i
    with open(os.path.join(OUT, "lines.bin"), "wb") as f:
        f.write(struct.pack("<I", len(tiles)))
        for (tx, tz), pcs in tiles.items():
            f.write(struct.pack("<iiI", tx, tz, len(pcs)))
            for hs, sf, mk, wl, pts in pcs:
                f.write(struct.pack("<ffffI", hs, sf, mk, wl, len(pts)))
                f.write(pts.tobytes())
    Image.fromarray(np.clip((roadclear + 10) * 10, 0, 255).astype(np.uint8), "L").save(os.path.join(OUT, "roadmask.png"))
    # the bandits' road graph: the main road and the tracks, joined where their ends meet
    nodes = []
    def node(x, z):
        for i, (a, b) in enumerate(nodes):
            if (a - x) ** 2 + (b - z) ** 2 < 30 ** 2: return i
        nodes.append((x, z)); return len(nodes) - 1
    edges = []
    for kind, q, _ in pieces:
        if kind == "street" or len(q) < 4: continue
        a = node(*q[0]); b = node(*q[-1])
        if a == b: continue
        y = bil(h, q[:, 0], q[:, 1])
        idx = list(range(0, len(q) - 1, 3)) + [len(q) - 1]
        edges.append({"cls": "secondary" if kind == "main" else "track", "ow": False, "a": a, "b": b,
                      "pts": [[round(float(q[i, 0]), 2), round(float(y[i]) + 0.1, 2), round(float(q[i, 1]), 2)] for i in idx]})
    json.dump({"edges": edges}, open(os.path.join(OUT, "patrol_graph.json"), "w"))
    json.dump({"bridges": []}, open(os.path.join(OUT, "bridges.json"), "w"))
    log("roads: %d pieces (%s), %d road tiles, %d graph edges" % (len(pieces), {k: sum(1 for p in pieces if p[0] == k) for k in KIND}, len(tiles), len(edges)))

    # ---------------------------------------------------------------- creeks
    creekbed = np.zeros((N, N), np.float32)
    rivers = []
    for f in load("stream_order") or load("watercourse"):
        order = f["properties"].get("stream_order") or 1
        try: order = int(order)
        except Exception: order = 1
        for ln in lines_of(f["geometry"]):
            x, z = fr.xz([c[0] for c in ln], [c[1] for c in ln])
            if len(x) < 2 or not on_island(x[0], z[0]): continue
            q = densify(np.c_[x, z], 3.0)
            m = np.zeros((N, N), bool); mark(m, q)
            creekbed = np.maximum(creekbed, m * (0.6 + 0.2 * min(order, 3)))
            # water in the tidal lower reach: where the bed's within a metre of the sea, near the shore
            hb = bil(h, q[:, 0], q[:, 1])
            dq = bil(dl, q[:, 0], q[:, 1])
            wet = (hb < 1.3) & (dq < 600) & (dq > 0)
            runs, cur = [], []
            for i, w_ in enumerate(wet):
                if w_: cur.append(i)
                else:
                    if len(cur) > 8: runs.append(cur)
                    cur = []
            if len(cur) > 8: runs.append(cur)
            for r in runs:
                hw = 2.0 + 1.6 * min(order, 3)
                rivers.append({"pts": [[round(float(q[i, 0]), 2), round(float(q[i, 1]), 2), 0.35, round(hw, 2)] for i in r]})
    creekbed = ndimage.grey_dilation(creekbed, size=(2, 2))
    json.dump(rivers, open(os.path.join(OUT, "rivers.json"), "w"))
    log("creeks: %.2f km of bed, %d tidal reaches with water" % (np.count_nonzero(creekbed) * 5e-3, len(rivers)))

    # ---------------------------------------------------------------- coast kinds
    sea = ~land
    slope_l = np.where(land, slope, 0.0)
    shore = land & (dl < 30)
    # the shore's steepness and roughness, averaged along the coast
    rough = np.sqrt(np.maximum(ndimage.uniform_filter((h - ndimage.gaussian_filter(h, 2)) ** 2, 5), 0))
    k = ndimage.uniform_filter(np.where(shore, 1.0, 0.0), 9) + 1e-6
    sl_s = ndimage.uniform_filter(np.where(shore, slope_l, 0.0), 9) / k
    rg_s = ndimage.uniform_filter(np.where(shore, rough, 0.0), 9) / k
    swamp = np.zeros((N, N), bool)
    sp = []
    for f in load("swamp"):
        for r in rings_of(f["geometry"]):
            x, z = fr.xz([c[0] for c in r], [c[1] for c in r]); sp.append((x, z))
    if sp: swamp = poly_mask(sp)
    mud = ndimage.binary_dilation((cov == 95) | swamp, iterations=8)
    rocky = (sl_s > 0.32) | (rg_s > 0.55)
    band = (land & (dl < 35)) | (sea & (ds < 45) & (h > -3.0))
    near = ndimage.distance_transform_edt(~(rocky & shore), return_indices=False) * 5.0 < 40
    rockshore = band & near & ~mud
    mudshore = band & mud
    sandshore = band & ~rockshore & ~mudshore
    log("coast: rocky %.1f km^2-band, sand %.1f, mud %.1f" % (rockshore.sum() * 25e-6, sandshore.sum() * 25e-6, mudshore.sum() * 25e-6))

    # ---------------------------------------------------------------- reefs
    rp = []
    for f in load("reefs"):
        for r in rings_of(f["geometry"]):
            x, z = fr.xz([c[0] for c in r], [c[1] for c in r]); rp.append((x, z))
    reef = poly_mask(rp) & sea if rp else np.zeros((N, N), bool)
    depth = SEA_L - h
    reefflat = reef & (depth < 2.5)
    reeffront = ~reef & sea & (ndimage.distance_transform_edt(~reef) * 5.0 < 70) & (depth > 1.5) & (depth < 14) & (ds > 20)
    out = []
    for zone, dens, sz in ((reefflat & (depth > 0.6), 1 / 2800.0, (1.2, 5.0)), (reeffront, 1 / 1400.0, (1.2, 4.5)), (reef & (depth >= 2.5), 1 / 1800.0, (1.5, 6.0))):
        ii, jj = np.nonzero(zone)
        if not len(ii): continue
        kk = rng.random(len(ii)) < dens * 25.0
        for i, j in zip(ii[kk], jj[kk]):
            x = X0 + (j + rng.random()) * 5; z = Z0 + (i + rng.random()) * 5
            y = float(h[i, j]); size = float(rng.uniform(*sz)); kind = int(rng.choice([0, 0, 1, 2, 2]))
            top = min(SEA_L - rng.uniform(0.2, 1.8) if rng.random() < 0.85 else SEA_L - 0.1, y + size * (0.9 if kind == 0 else 0.6))
            out.append((x, z, y, size, float(rng.uniform(0, 2 * math.pi)), kind, max(top, y + 0.3)))
    with open(os.path.join(OUT, "coral.bin"), "wb") as f:
        f.write(struct.pack("<I", len(out))); f.write(np.array(out, np.float32).ravel().tobytes())
    log("reefs: %d polygons, flat %.2f km^2, front %.2f km^2, %d coral heads" % (len(rp), reefflat.sum() * 25e-6, reeffront.sum() * 25e-6, len(out)))

    # ---------------------------------------------------------------- buildings and towns
    bp = []
    lots = []
    allroad = np.concatenate([q for _, q, _ in pieces]) if pieces else np.zeros((1, 2))
    rkt = cKDTree(allroad)
    HOUSES = [("qlder", "tropic", 30), ("brick", "besser", 18), ("cottage", "pole", 16), ("qlder", "", 14), ("cottage", "", 12), ("brick", "", 10)]
    hw_ = np.array([m[2] for m in HOUSES], float); hw_ /= hw_.sum()
    for f in load("buildings"):
        p = f["properties"]
        for r in rings_of(f["geometry"]):
            x, z = fr.xz([c[0] for c in r], [c[1] for c in r])
            if len(x) < 4 or not on_island(x.mean(), z.mean()): continue
            bp.append((x, z))
            cx, cz, th, a, b = min_rect(x, z)
            area = a * b
            if area < 8: continue
            H = float((p.get("bsm_edge") or 0) - (p.get("dtm_centre") or 0))       # (the eaves: the max catches trees over the roof)
            dd, ii = rkt.query([cx, cz])
            nx, nz = cx - allroad[ii, 0], cz - allroad[ii, 1]
            nl = math.hypot(nx, nz) or 1.0
            nx, nz = nx / nl, nz / nl
            ux, uz = math.cos(th), math.sin(th)
            if abs(ux * nx + uz * nz) > abs(-uz * nx + ux * nz):     # the first side faces the street
                ax, az, d_, w_ = ux, uz, a, b
            else:
                ax, az, d_, w_ = -uz, ux, b, a
            if ax * nx + az * nz < 0: ax, az = -ax, -az
            yaw = math.atan2(-ax, -az)
            sub = ""
            if area < 30: kind = "shed"
            elif area < 70: kind = "cottage"; sub = "shack" if bil(dl, cx, cz) < 120 else ""
            elif area < 380:
                if H > 5.2: kind, sub = "two_storey", "highset"
                else:
                    m = HOUSES[int(rng.choice(len(HOUSES), p=hw_))]; kind, sub = m[0], m[1]
            elif area < 900: kind = "shop" if dd < 25 else ("motel" if H > 6 else "warehouse")
            else: kind = "motel" if H > 6 else "warehouse"
            lots.append([kind, round(float(cx), 2), round(float(cz), 2), round(yaw, 4), round(float(w_), 2), round(float(d_), 2),
                         int(rng.integers(1, 2 ** 31 - 1))] + ([sub] if sub else []))
    bmask = poly_mask(bp) if bp else np.zeros((N, N), bool)
    bu = []
    for f in load("built_up"):
        for r in rings_of(f["geometry"]):
            x, z = fr.xz([c[0] for c in r], [c[1] for c in r]); bu.append((x, z))
    built = (poly_mask(bu) if bu else np.zeros((N, N), bool)) & land
    towns = []
    for f in load("places"):
        p = f["properties"]
        x, z = fr.xz(p["longitude_dd"], p["latitude_dd"])
        if not on_island(float(x), float(z)): continue
        towns.append({"name": p["place_name"], "x": round(float(x), 1), "z": round(float(z), 1), "r": 500, "kind": "bay",
                      "y": round(float(bil(h, x, z)), 2)})
    json.dump({"lots": lots, "towns": [{"name": t["name"], "x": t["x"], "z": t["z"]} for t in towns], "ver": "magnetic2"},
              open(os.path.join(OUT, "buildings.json"), "w"))
    from collections import Counter
    log("buildings: %d lots %s, towns %s" % (len(lots), dict(Counter(l[0] for l in lots)), [t["name"] for t in towns]))

    # ---------------------------------------------------------------- rocks
    clear = (roadclear > 3.0) & ~ndimage.binary_dilation(bmask | built, iterations=2)
    rout = []
    def add(mask, p, smin, smax, sink, kinds):
        ii, jj = np.nonzero(mask & (rng.random(mask.shape) < p))
        n = len(ii)
        if not n: return 0
        x = X0 + (jj + rng.random(n)) * 5.0; z = Z0 + (ii + rng.random(n)) * 5.0
        sz = smin * (smax / smin) ** (rng.random(n) ** 1.7)
        y = bil(h, x, z) - sz * sink
        rout.append(np.column_stack([x, z, y, sz, rng.random(n) * 6.283, rng.choice(kinds, n)]).astype(np.float32))
        return n
    B = [0, 1, 2, 3, 4, 5]
    a1 = add(rockshore & clear, 0.12, 0.7, 5.0, 0.12, B)
    a2 = add(land & (slope > 0.75) & (rough > 0.6) & clear, 0.06, 1.5, 9.0, 0.12, B)
    a3 = add(land & (slope > 1.1) & (rough > 0.8) & clear, 0.012, 7.0, 20.0, 0.2, [6, 7])
    a4 = add(land & (slope > 0.3) & (slope < 0.75) & clear & (h > 8), 0.007, 0.6, 3.0, 0.15, B)
    a5 = add((creekbed > 0) & land & (h > 12) & clear, 0.04, 0.5, 2.2, 0.2, B)
    allr = np.concatenate(rout) if rout else np.zeros((0, 6), np.float32)
    with open(os.path.join(OUT, "rocks.bin"), "wb") as f:
        f.write(struct.pack("<I", len(allr))); f.write(allr.tobytes())
    log("rocks: %d (shores %d, tors %d, faces %d, bush %d, creeks %d)" % (len(allr), a1, a2, a3, a4, a5))
    return dict(roadclear=roadclear, creekbed=creekbed, rockshore=rockshore, mudshore=mudshore, sandshore=sandshore,
                reef=reef, reefflat=reefflat, reeffront=reeffront, bmask=bmask, built=built, towns=towns)


# ---------------------------------------------------------------- 0.2.126: the plant communities
# Queensland's regional ecosystem map (Biota/RegionalEcosystemMapping, remnant; CC BY 4.0) sorted into the island's
# communities (codes in vegmask2's alpha, x20; scripts/veg.gd FT_MAG reads them back)
COMM = {"m_ironbark": 1, "m_lowwood": 2, "m_brushbox": 3, "m_vine": 4, "m_hooppine": 5, "m_alluvial": 6, "m_beach": 7,
        "m_teatree": 8, "m_saltmarsh": 9, "m_grass": 10, "m_mangrove": 11, "m_town": 12}


def re_comm(re):
    if not re: return None
    r = re.strip()
    pre = lambda *ps: any(r == p or r.startswith(p) for p in ps)
    if pre("11.12.13", "11.12.15", "11.12.9"): return "m_ironbark"        # grey ironbark, bloodwoods, poplar gum
    if pre("11.12.16"): return "m_lowwood"                                  # mixed low woodland and shrubland on granite
    if pre("11.12.14"): return "m_brushbox"                                 # Lophostemon low closed forest
    if pre("11.12.4", "11.3.11", "11.2.3"): return "m_vine"                 # semi-evergreen vine thicket, beach scrub
    if pre("11.12.12"): return "m_hooppine"                                 # hoop pine woodland on the rocks
    if pre("11.3.9", "11.3.35", "11.3.4", "11.3.25"): return "m_alluvial"  # poplar gum, bloodwood, red gum on the flats
    if pre("11.2.1", "11.2.2", "11.2.5"): return "m_beach"                  # Moreton Bay ash, she-oak, spinifex on dunes
    if pre("11.3.12", "11.3.27", "11.2.4"): return "m_teatree"              # tea-tree (Melaleuca), freshwater wetlands
    if pre("11.1.1", "11.1.2"): return "m_saltmarsh"                        # salt couch, samphire
    if pre("11.1.4", "11.1.3"): return "m_mangrove"
    if pre("11.3.31"): return "m_grass"
    if r == "non-remnant": return "nonrem"
    return None


def communities(fr, h, land, town, slope, rough, log=print):
    """the plant community at every 5 m cell: the state's map, mixed polygons split in blobs by their percentages;
    cleared land to town gardens (in town) or grass; hoop pines in among the rough rocks below 200 m (they only live
    where the fire can't reach)"""
    rng = np.random.default_rng(126)
    feats = load("re")
    im = Image.new("I", (N, N), 0)
    dr = ImageDraw.Draw(im)
    props = [None]
    for f in feats:
        p = f["properties"]
        mix = [(re_comm(p.get("re%d" % k)), float(p.get("pc%d" % k) or 0)) for k in range(1, 6)]
        mix = [(c, w) for c, w in mix if c and w > 0]
        if not mix: continue
        for r in rings_of(f["geometry"]):
            x, z = fr.xz([c[0] for c in r], [c[1] for c in r])
            if len(x) < 3: continue
            props.append(mix)
            dr.polygon(list(zip(((x - X0) / 5.0).tolist(), ((z - Z0) / 5.0).tolist())), fill=len(props) - 1)
    pid = np.asarray(im, np.int32)
    # a smooth uniform field: the mixed polygons' parts come in patches of a few hundred metres, not salt and pepper
    nz = ndimage.gaussian_filter(rng.standard_normal((N, N)), 25)
    u = (np.argsort(np.argsort(nz.ravel())) / nz.size).reshape(N, N)
    code = np.zeros((N, N), np.uint8)
    for i in range(1, len(props)):
        m = pid == i
        if not m.any(): continue
        mix = props[i]
        tot = sum(w for _, w in mix)
        acc = 0.0
        uu = u[m]
        out = np.zeros(uu.shape, np.uint8)
        for c, w in mix:
            lo = acc / tot; acc += w; hi = acc / tot
            sel = (uu >= lo) & (uu < hi + (1e-9 if hi >= 1 else 0))
            out[sel] = COMM.get(c, 0) if c != "nonrem" else 250
        code[m] = out
    # cleared land: town gardens in town, grass and regrowth elsewhere; land the map doesn't cover: low woodland
    code[(code == 250) & (town > 0.3)] = COMM["m_town"]
    code[code == 250] = COMM["m_grass"]
    code[(code == 0) & land] = COMM["m_lowwood"]
    code[(town > 0.5) & land & ~np.isin(code, [COMM["m_mangrove"], COMM["m_saltmarsh"]])] = COMM["m_town"]
    hp = (rough > 0.55) & (slope > 0.55) & (h < 200) & (h > 3) & np.isin(code, [COMM["m_ironbark"], COMM["m_lowwood"], COMM["m_brushbox"]])
    blob = ndimage.gaussian_filter(rng.standard_normal((N, N)), 6) > 0.0
    code[hp & blob] = COMM["m_hooppine"]
    code[~land] = 0
    from collections import Counter
    c = Counter(code[land].tolist())
    inv = {v: k for k, v in COMM.items()}
    log("plant communities: " + ", ".join("%s %.1f%%" % (inv.get(k, k), 100.0 * n / land.sum()) for k, n in c.most_common()))
    return code
