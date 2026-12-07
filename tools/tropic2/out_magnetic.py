"""Generator 2 (0.2.124): the Magnetic Island world's files (assets/world/magnetic/) from real_base.py's maps, in the
forms the island systems read (the same as tools/tropic/gen_island.py's stage_out writes for Kinsale Island).

This first cut is the ground alone: the terrain (5 m heights; the ground textures blended softly from the land
cover, the two strongest at each point mixed by how strong each is, so there's no hard line between kinds of ground),
the plant maps, the sea maps and the paper map. No roads, towns, rivers, rocks or coral yet (empty files): those are
the later stages of Generator 2. fine_tiles.py makes the half-metre ground (fine.pak) separately.

usage: python3 tools/tropic2/out_magnetic.py
"""
import os, sys, json, math, struct, gzip
import numpy as np
from scipy import ndimage
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import real_base as rb
import features_magnetic as fm

GAME = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(GAME, "assets", "world", "magnetic")
X0 = Z0 = -10240.0
SIZE = 15360.0
N = 3072
SEA_L = 0.1
SPAWN = (400.0, -4880.0)          # Horseshoe Bay, behind the beach
# (0.2.128: slots 0, 2, 3 are Magnetic's own: dry gum litter, bare granite, granite grit; scripts/main.gd GROUND_MAG)
GROUND = ["mag_litter", "forest_floor", "mag_granite", "mag_grit", "sand", "hill_earth", "paddock_soil", "river_mud",
          "rough_grass", "wet_sand", "wet_mud", "mossy_rock"]
GI = {k: i for i, k in enumerate(GROUND)}
FT = {"rain": 1, "wetscl": 2, "dryscl": 3, "swamp": 4, "lowland": 6, "upland": 7, "littoral": 8}


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def down10(a):
    return a.reshape(N // 2, 2, N // 2, 2).mean(axis=(1, 3))


def exposure(land20, ang_deg, reach_km):
    a = math.radians(ang_deg)
    du, dv = math.sin(a), -math.cos(a)
    acc = np.zeros_like(land20)
    for k in range(3, int(reach_km * 1000 / 20), 2):
        acc |= ndimage.shift(land20.astype(np.uint8), (-dv * k, -du * k), order=0, cval=0).astype(bool)
    ex = (~acc).astype(np.float32)
    _, (ii, jj) = ndimage.distance_transform_edt(land20, return_indices=True)
    return ex[ii, jj]


def main():
    os.makedirs(OUT, exist_ok=True)
    W = rb.WORK
    h = np.load(os.path.join(W, "hreal5.npy")).astype(np.float32)
    cov = np.load(os.path.join(W, "cover5.npy"))
    land = np.load(os.path.join(W, "landreal5.npy"))
    sea = ~land
    dl = ndimage.distance_transform_edt(land) * 5.0
    ds = ndimage.distance_transform_edt(sea) * 5.0
    gy, gx = np.gradient(h, 5.0)
    slope = np.hypot(gx, gy)
    rng = np.random.default_rng(124)
    nz = ndimage.gaussian_filter(rng.standard_normal((N, N)).astype(np.float32), 6)
    nz /= nz.std() + 1e-6
    # ---- 0.2.125: the features from the real data (roads, creeks, coast kinds, reefs, buildings, rocks)
    F = fm.build(OUT, fm.Frame(*rb.centre()), h, land, cov, dl, ds, slope)
    blur = lambda m, s_: ndimage.gaussian_filter(m.astype(np.float32), s_)
    # ---- the ground: a weight for each kind, from the cover (eased over ~15 m) and the shape of the land
    oh = lambda *cls: ndimage.gaussian_filter(np.isin(cov, cls).astype(np.float32), 3.0)
    trees, shrub, grass, built, bare = oh(10), oh(20), oh(30, 40), oh(50), oh(60)
    wetl, mang, water = oh(90), oh(95), oh(80)
    beachz = land & (h < 5.0) & (dl < 70) & ~np.isin(cov, (95,)) & ~F["rockshore"] & ~F["mudshore"]
    beach = ndimage.gaussian_filter(beachz.astype(np.float32), 2.0)
    steep = smoothstep(0.7, 1.2, slope)
    w = {}
    w["forest_floor"] = trees * (1 - steep) * (1 - beach)
    w["rough_grass"] = (grass * 0.9 + shrub * 0.6 + built * 0.4) * (1 - steep) * (1 - beach)
    w["hill_earth"] = (shrub * 0.5 + trees * 0.25 * smoothstep(0.35, 0.8, slope) + bare * 0.4) * (1 - beach) + 0.04
    w["mossy_rock"] = steep * 1.2 + bare * 0.8 * smoothstep(0.3, 0.7, slope)
    w["paddock_soil"] = built * 0.6
    # (0.2.128: no painted wet band on the beach: the terrain's shader wets the sand where the waves reach it,
    # with the ocean's own run-up (scripts/world/fine_ground.gd WET); the painted one came out as brown blotches)
    w["sand"] = beach * 1.5
    w["wet_sand"] = beach * 0.0
    w["wet_mud"] = (mang + wetl) * 1.3
    w["river_mud"] = water * land * 1.2
    # the sea floor: sand, a little rock off the steep shores
    w["sand"] = np.where(sea, 1.0 * (1 - smoothstep(0.6, 1.2, slope)), w["sand"])
    w["wet_sand"] = np.where(sea, smoothstep(0, 3, -h) * 0.5, w["wet_sand"])
    w["mossy_rock"] = np.where(sea, smoothstep(0.4, 1.0, slope) * smoothstep(50, 0, ds) * 1.5, w["mossy_rock"])
    # 0.2.126: the plant communities, and the ground under each: grass and bare granite soil under the open woodland
    # (not leaf litter), litter under the closed vine thicket, brush box and hoop pine, salt flats in the saltmarsh
    rough = np.sqrt(np.maximum(ndimage.uniform_filter((h - ndimage.gaussian_filter(h, 2)) ** 2, 5), 0))
    comm = fm.communities(fm.Frame(*rb.centre()), h, land, np.clip(blur(F["built"], 2.0) * 1.5 + blur(F["bmask"], 3.0) * 2, 0, 1), slope, rough)
    C = lambda *names: blur(np.isin(comm, [fm.COMM[n] for n in names]), 2.0)
    wood = C("m_ironbark", "m_lowwood", "m_alluvial", "m_grass")
    closed = C("m_vine", "m_brushbox", "m_hooppine")
    salt = C("m_saltmarsh"); tea = C("m_teatree")
    w["forest_floor"] = w["forest_floor"] * (1 - wood * 0.7) + closed * 0.8
    w["rough_grass"] = w["rough_grass"] + wood * 0.75 + tea * 0.3
    w["hill_earth"] = w["hill_earth"] + wood * 0.3 * smoothstep(0.15, 0.6, slope)
    w["wet_mud"] = w["wet_mud"] + salt * 1.2 + tea * 0.35
    w["paddock_soil"] = w["paddock_soil"] + salt * 0.4
    # the features: dry sandy creek beds, the rocky shores and platforms, mangrove mud, reef flats, lawns in town
    cb = blur(F["creekbed"], 1.0) * land
    rs = blur(F["rockshore"], 1.5); ms = blur(F["mudshore"], 1.5); rf = blur(F["reefflat"], 4.0) * sea * 0.55
    tw = blur(F["built"], 2.0) * land
    w["sand"] = w["sand"] * (1 - rs * 0.8) * (1 - ms * 0.8) + cb * 1.6
    w["wet_sand"] = w["wet_sand"] * (1 - rs * 0.8) * (1 - ms * 0.8)
    w["mossy_rock"] = w["mossy_rock"] + rs * 1.6 + rf * 1.1
    w["wet_mud"] = w["wet_mud"] + ms * 1.6
    w["rough_grass"] = w["rough_grass"] + tw * 0.9
    w["forest_floor"] = w["forest_floor"] * (1 - tw * 0.7) * (1 - cb * 0.7)
    # 0.2.128: Magnetic's own ground: dry gum leaf litter in patches under the ironbark and the low woodland (the
    # grass between), granite grit and stones on the open and steeper hillsides (the pine-forest earth only a little),
    # bare granite on the steep faces inland (the seaside rock kept for the rocky shores and the reef)
    lit_n = smoothstep(-0.3, 0.6, ndimage.gaussian_filter(np.random.default_rng(129).standard_normal((N, N)).astype(np.float32), 3) * 4.0)
    w["mag_litter"] = wood * trees * (1 - steep) * (0.35 + 0.65 * lit_n) * 0.9
    w["rough_grass"] = w["rough_grass"] * (1 - wood * trees * 0.35 * lit_n)
    w["mag_grit"] = w["hill_earth"] * 0.85 + bare * 0.6 + wood * smoothstep(0.3, 0.75, slope) * 0.45
    w["hill_earth"] = w["hill_earth"] * 0.2
    gran = (steep * 1.25 + bare * 0.8 * smoothstep(0.3, 0.7, slope)) * land * (1 - rs)
    w["mag_granite"] = gran
    w["mossy_rock"] = np.clip(w["mossy_rock"] - gran * 0.95, 0, None)
    # 0.2.127: the beach is sand: nothing else (grass, town lawns, leaf litter) speckled over it
    bz = blur(beachz & ~F["rockshore"], 1.2)
    for k in w:
        if k not in ("sand", "wet_sand"): w[k] = w[k] * (1 - bz * 0.95)
    # (and the speckle noise on land only: under the water it made blotches)
    for k in w: w[k] = np.clip(w[k] * (1 + 0.15 * nz * land), 0, None)
    names = list(w)
    stack = np.stack([w[k] for k in names])
    order = np.argsort(-stack, axis=0)
    i1, i2 = order[0], order[1]
    w1 = np.take_along_axis(stack, i1[None], 0)[0]; w2 = np.take_along_axis(stack, i2[None], 0)[0]
    gid = np.array([GI[k] for k in names], np.uint32)
    base = gid[i1]; over = gid[i2]
    bl = np.clip(w2 / (w1 + w2 + 1e-6), 0, 0.5)
    ctl = ((base & 31) << 27) | ((over & 31) << 22) | (np.clip(bl * 255, 0, 255).astype(np.uint32) << 14)
    hq = (np.round(h * 64) / 64).astype(np.float32)
    with open(os.path.join(OUT, "height.bin.gz"), "wb") as f: f.write(gzip.compress(hq.tobytes(), 9))
    with open(os.path.join(OUT, "control.bin.gz"), "wb") as f: f.write(gzip.compress(ctl.astype(np.uint32).tobytes(), 9))
    # ---- plant maps (10 m)
    canopy = np.clip(trees * 1.0 + shrub * 0.45, 0, 1) * land * (1 - beach) * (1 - smoothstep(0.9, 1.5, slope) * 0.5)
    canopy *= (1 - blur(F["bmask"], 1.5)) * (1 - tw * 0.6)
    canopy *= 1 - C("m_saltmarsh") * 0.95 - C("m_grass") * 0.6
    canopy = np.maximum(canopy, C("m_vine", "m_brushbox") * 0.75 * land)          # the closed forests are closed
    town = np.clip(built * land + tw * 0.8 + blur(F["bmask"], 2.0), 0, 1)
    wet = np.clip(wetl + mang * 0.5, 0, 1) * land
    m1 = np.dstack([down10(canopy), down10(beach * land), down10(town) * 0.5, down10(wet)])
    Image.fromarray((np.clip(m1, 0, 1) * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, "vegmask.png"))
    # 0.2.126: the plant communities from the state's regional ecosystem map (features_magnetic.communities)
    ft = comm
    ftm = ft[::2, ::2]
    bare_sand = beachz & (dl < 30)
    m2 = np.dstack([down10(np.clip(town * 0.8, 0, 1)) * 255, np.zeros((N // 2, N // 2)),
                    down10((sea | bare_sand).astype(np.float32)) * 255, ftm * 20.0])
    Image.fromarray(np.clip(m2, 0, 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, "vegmask2.png"))
    mg = np.isin(cov, (95,)) & (h < 2.5)
    mg10 = down10(mg.astype(np.float32)) > 0.5
    openw = down10(sea.astype(np.float32)) > 0.5
    dw = ndimage.distance_transform_edt(~openw) * 10
    de = ndimage.distance_transform_edt(mg10) * 10
    Image.fromarray(np.dstack([mg10 * 255, np.clip(dw / 63, 0, 1) * 255, np.clip(de / 63, 0, 1) * 255]).astype(np.uint8), "RGB").save(os.path.join(OUT, "mangrove.png"))
    # ---- the sea: distance, depth, shore kind (sand, or rock where the shore's steep), the swell from the ESE
    kind = np.clip(blur(F["sandshore"], 3) * 1.0 + blur(F["rockshore"], 3) * 0.5 + blur(F["mudshore"], 3) * 0.25, 0, 1)
    kind = np.where(blur(F["sandshore"] | F["rockshore"] | F["mudshore"], 3) > 0.05, kind / np.maximum(blur(F["sandshore"] | F["rockshore"] | F["mudshore"], 3), 0.05), 1.0)
    kind = np.clip(kind, 0.25, 1.0)
    land20 = land[::4, ::4]
    ex = np.maximum(exposure(land20, 110, 9), 0.6 * exposure(land20, 60, 9))
    ex = np.clip(ndimage.zoom(ndimage.gaussian_filter(ex, 14), 2, order=1), 0, 1)
    st = np.dstack([np.sqrt(np.clip(down10(ds) / 4000, 0, 1)), np.sqrt(np.clip(-down10(h), 0, 60) / 60), down10(kind), ex])
    Image.fromarray((np.clip(st, 0, 1) * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, "sea_depth.png"))
    v16 = np.round(np.sqrt(np.clip(down10(ds), 0, 4000) / 4000.0) * 65535.0).astype(np.uint32)
    enc = np.dstack([(v16 >> 8), (v16 & 255), np.clip(np.round(down10(dl)), 0, 255)]).astype(np.uint8)
    Image.fromarray(enc, "RGB").save(os.path.join(OUT, "sea_dist.png"))
    # ---- what's still empty (jetties and boats next)
    json.dump([], open(os.path.join(OUT, "features.json"), "w"))
    json.dump({"structures": [], "boats": []}, open(os.path.join(OUT, "marine.json"), "w"))
    json.dump({"poles": [], "runs": [], "signs": [], "rails": []}, open(os.path.join(OUT, "roadfurn.json"), "w"))
    json.dump({"name": "Magnetic Island", "x0": X0, "z0": Z0, "size": SIZE, "towns": F["towns"], "places": {},
               "spawn": list(SPAWN), "seed": 124}, open(os.path.join(OUT, "world.json"), "w"), indent=1)
    # ---- the paper map
    hh = ndimage.zoom(h, 2048 / N, order=1)
    g2y, g2x = np.gradient(hh, SIZE / 2048)
    nrm = np.dstack([-g2x, -g2y, np.ones_like(hh) * 0.6]); nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)
    lit = np.clip((nrm * np.array([-0.5, -0.6, 0.62])).sum(2), 0, 1)
    cp = ndimage.zoom(canopy, 2048 / N, order=1)
    lc = ndimage.zoom(land.astype(np.float32), 2048 / N, order=1)
    col = np.array([0.72, 0.74, 0.5]) * (1 - cp[..., None]) + np.array([0.36, 0.55, 0.3]) * cp[..., None]
    col *= (0.55 + 0.6 * lit)[..., None]
    dep = np.clip(-hh / 25, 0, 1)[..., None]
    seac = np.array([0.62, 0.86, 0.84]) * (1 - dep) + np.array([0.25, 0.5, 0.68]) * dep
    col = np.where(lc[..., None] > 0.5, col, seac)
    ct = (np.abs(np.mod(hh, 100) - 50) > 48.5) & (hh > 50)
    col = np.where(ct[..., None], col * 0.82, col)
    Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8)).save(os.path.join(OUT, "map.png"))
    print("magnetic: spawn height %.1f m; ground kinds %s" % (h[int((SPAWN[1] - Z0) / 5), int((SPAWN[0] - X0) / 5)],
          {k: int((base == GI[k]).sum()) for k in names}))


if __name__ == "__main__":
    main()
