"""0.2.102: the tropical island (a Far North Queensland high island: rainforest ranges straight down to the sea, long
surf beaches between rocky headlands on the weather (east) side, a mangrove estuary and mud flats on the sheltered
west, two rivers, a coral reef flat in the north). Generated, not real: every run with the same SEED gives the same
island.

The game's frame: 15,360 m square from (-10240, -10240), x east, z south; 3072 x 3072 cells of 5 m (Terrain3D regions
x -2..0, z -2..0). Height in metres over the sea.

Stages (each cached in WORK as .npy so later stages can be re-run alone: STAGE=coast python3 ...):
  shape    the land: an outline and an uplift map along the ranges
  erode    stream-power erosion at 20 m (fastscape), the coarse ranges and valleys
  detail   up to 5 m, rock texture noise, particle erosion, talus
  coast    sea floor, beaches built out across the bays, dunes, rocky points, reef, mud flats
  rivers   the two rivers and their creeks traced from the drainage, beds dug, flood plains laid
  towns    four town sites levelled
  roads    road lines found across the country (A* on grade), profiles, cut and fill, bridges
  out      everything the game reads (assets/world/tropic/*)
usage: python3 tools/tropic/gen_island.py [stage]   (runs from that stage on; default all)"""
import json, math, os, shutil, struct, sys, time, gzip
import numpy as np
from scipy import ndimage
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import erode as E

SEED = 7102
GAME = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
WORK = os.environ.get("WORK", "/tmp/trop")
OUT = os.path.join(GAME, "assets", "world", "tropic")
os.makedirs(WORK, exist_ok=True); os.makedirs(OUT, exist_ok=True)
X0 = Z0 = -10240.0
SIZE = 15360.0
N5 = 3072                   # 5 m
N20 = 768                   # 20 m
T0 = time.time()

def log(*a):
    print("[%6.1fs]" % (time.time() - T0), *a, flush=True)

def save(name, a): np.save(os.path.join(WORK, name + ".npy"), a)
def load(name): return np.load(os.path.join(WORK, name + ".npy"))

# ---------------------------------------------------------------- noise
def fbm(n, oct_res, gains, seed, warp=None):
    """sum of smooth random octaves: oct_res = grid cells across for each octave"""
    rng = np.random.default_rng(seed)
    out = np.zeros((n, n), np.float32)
    for r, g in zip(oct_res, gains):
        a = rng.standard_normal((r + 3, r + 3)).astype(np.float32)
        z = ndimage.zoom(a, (n + 3 * n / r) / (r + 3), order=3)
        o = int(1.5 * n / r) // 2
        out += g * z[o:o + n, o:o + n][:n, :n]
    return out

def ridged(n, oct_res, gains, seed):
    rng = np.random.default_rng(seed)
    out = np.zeros((n, n), np.float32)
    for r, g in zip(oct_res, gains):
        a = rng.standard_normal((r + 3, r + 3)).astype(np.float32)
        z = ndimage.zoom(a, (n + 3 * n / r) / (r + 3), order=3)
        o = int(1.5 * n / r) // 2
        z = z[o:o + n, o:o + n][:n, :n]
        out += g * (1.0 - np.abs(np.tanh(z * 1.2)))
    return out

def grid_km(n):
    s = SIZE / 1000.0 / n
    v, u = np.mgrid[0:n, 0:n].astype(np.float32)
    return (u + 0.5) * s, (v + 0.5) * s      # u east, v south, km from the north-west corner

def seg_dist(u, v, pts):
    """distance (km) to a polyline and the polyline parameter (0..1) at the nearest point"""
    best = np.full(u.shape, 1e9, np.float32); par = np.zeros(u.shape, np.float32)
    L = [0.0]
    for a, b in zip(pts[:-1], pts[1:]): L.append(L[-1] + math.hypot(b[0] - a[0], b[1] - a[1]))
    for k, (a, b) in enumerate(zip(pts[:-1], pts[1:])):
        ax, ay = a; bx, by = b
        dx, dy = bx - ax, by - ay
        l2 = dx * dx + dy * dy
        t = np.clip(((u - ax) * dx + (v - ay) * dy) / l2, 0, 1)
        d = np.hypot(u - ax - t * dx, v - ay - t * dy)
        m = d < best
        best[m] = d[m]; par[m] = ((L[k] + t * math.sqrt(l2)) / L[-1])[m]
    return best, par

# ---------------------------------------------------------------- the island's plan (km, u east, v south)
# the range: peaks along a spine, heights as a share of the highest (about 1,080 m)
SPINE = [(4.9, 3.3, 0.35), (6.0, 4.0, 0.75), (7.0, 5.4, 1.0), (7.7, 7.0, 0.62), (7.9, 8.2, 0.34), (8.5, 9.6, 0.62),
         (9.0, 10.9, 0.86), (9.5, 12.0, 0.6), (9.8, 12.7, 0.3)]
# a spur off the main peak east to the headland between the beaches
SPUR = [(7.0, 5.4, 0.7), (9.2, 6.8, 0.45), (11.6, 7.6, 0.3), (12.9, 7.9, 0.16)]
# the west river's valley (saddle to the estuary) and the east river's (saddle to the beach)
RIVER_W = [(7.6, 8.0), (6.0, 8.9), (4.6, 9.9), (3.4, 10.6), (2.2, 11.2)]
RIVER_E = [(8.1, 8.3), (9.6, 8.9), (11.0, 9.5), (12.6, 9.9)]
# the land: blobs (centre u, v, radii, rotation deg)
BLOBS = [(7.6, 7.7, 4.6, 5.9, -14), (4.9, 10.2, 2.6, 2.3, 10), (6.2, 3.7, 3.0, 1.9, -25), (10.4, 11.3, 2.6, 2.2, 20),
         (10.8, 5.4, 2.0, 2.3, 0)]
# bays cut into the outline (u, v, radius km, depth) and points pushed out (the headlands)
BAYS = [(13.7, 5.6, 2.4, 0.33), (13.9, 10.4, 2.7, 0.33), (6.5, 1.9, 1.3, 0.4), (8.6, 14.5, 1.6, 0.35), (1.6, 7.6, 1.4, 0.3)]
POINTS = [(12.9, 7.95, 0.55, 0.25), (12.0, 3.7, 0.6, 0.2), (12.3, 12.8, 0.6, 0.2), (4.6, 2.4, 0.5, 0.15), (5.2, 13.3, 0.5, 0.12)]
# towns: (name, u, v, radius m, kind)
# 0.2.106: sized to the island (15 km, ~130 km^2 of land, a few thousand people: Magnetic Island's scale): the port's
# the real town, Rainbow Beach a beach town, Turtle Bay a village, Cassowary Creek a handful of houses at a crossroads
TOWNS = [("Port Kinsale", 3.15, 11.05, 560, "port"), ("Cassowary Creek", 7.9, 8.25, 160, "hill"),
         ("Rainbow Beach", 12.45, 10.55, 360, "surf"), ("Turtle Bay", 6.35, 1.75, 240, "bay")]
# each kind's street grid: cross streets off the main road (how many, how long each side, apart), back streets along
# behind them (at these fractions of the cross streets' length, this long each way)
GRID = {"port": dict(nst=6, ln=330, gap=90, backs=(0.5, 1.0), bl=260),
        "surf": dict(nst=4, ln=220, gap=90, backs=(0.55,), bl=160),
        "bay": dict(nst=2, ln=150, gap=95, backs=(0.6,), bl=100),
        "hill": dict(nst=1, ln=100, gap=95, backs=(), bl=0)}

def stage_shape():
    n = N20
    u, v = grid_km(n)
    # outline: smooth union of the blobs, warped
    wu = fbm(n, [4, 9, 20], [0.55, 0.25, 0.09], SEED + 1)
    wv = fbm(n, [4, 9, 20], [0.55, 0.25, 0.09], SEED + 2)
    uu, vv = u + wu, v + wv
    # the land: a width either side of the range (wider through the middle), the west plain and the south-east
    # hills as lobes, then the coast made ragged at every scale
    ds_, ts_ = seg_dist(uu, vv, [(p[0], p[1]) for p in SPINE])
    wsp = np.interp(ts_, [0, 0.15, 0.45, 0.75, 1.0], [1.7, 3.6, 4.4, 3.8, 1.7])
    F = 1.0 - ds_ / wsp
    for cu, cv, ru, rv, rot in BLOBS[1:]:
        c, s_ = math.cos(math.radians(rot)), math.sin(math.radians(rot))
        x = (uu - cu) * c + (vv - cv) * s_
        y = -(uu - cu) * s_ + (vv - cv) * c
        f = 1.0 - np.sqrt((x / ru) ** 2 + (y / rv) ** 2)
        F = np.log(np.exp(F * 5) + np.exp(f * 5)) / 5
    F += fbm(n, [5, 11, 24, 50, 100], [0.13, 0.08, 0.045, 0.025, 0.012], SEED + 3)
    for bu, bv, br, bd in BAYS: F -= bd * np.exp(-((u - bu) ** 2 + (v - bv) ** 2) / br ** 2)
    for bu, bv, br, bd in POINTS: F += bd * np.exp(-((u - bu) ** 2 + (v - bv) ** 2) / br ** 2)
    # the estuary: a bay where the west river comes out; a smaller one on the east where it reaches the beach
    dW, _ = seg_dist(u, v, [(3.6, 10.5), (2.0, 11.3), (0.8, 11.8)])
    F -= 0.22 * np.exp(-(dW / 0.55) ** 2)
    land = F > 0.0
    lab, nl = ndimage.label(land)
    if nl > 1:
        big = np.argmax(np.bincount(lab.ravel())[1:]) + 1
        land = lab == big
    land = ndimage.binary_fill_holes(land)
    # uplift: the spine and the spur, low everywhere else; troughs down the river valleys
    U = np.zeros((n, n), np.float32)
    for line, w in ((SPINE, 1.55), (SPUR, 1.0)):
        d, t = seg_dist(uu * 0.92 + u * 0.08, vv * 0.92 + v * 0.08, [(p[0], p[1]) for p in line])
        hs = np.interp(t, np.linspace(0, 1, len(line)), [p[2] for p in line])
        U = np.maximum(U, hs * np.exp(-(d / w) ** 2))
    U += 0.09 * np.clip(F * 3, 0, 1)                             # coastal hills
    for line, w, depth in ((RIVER_W, 0.7, 0.55), (RIVER_E, 0.45, 0.4)):
        d, _ = seg_dist(u, v, line)
        U *= 1.0 - depth * np.exp(-(d / w) ** 2)
    # the west lowlands (the plain the river winds across) stay low
    dp = np.hypot((u - 3.6) / 2.4, (v - 10.2) / 1.6)
    U *= 1.0 - 0.75 * np.exp(-dp ** 2)
    U *= np.clip(ndimage.distance_transform_edt(land) * 20 / 400.0, 0, 1) ** 0.6      # ease down to the coast
    U[~land] = 0
    # rock hardness: bands of harder rock (they stand up as ridges and headlands)
    hard = np.clip(0.5 + fbm(n, [5, 12, 26], [0.45, 0.25, 0.12], SEED + 4), 0, 1)
    save("land20", land); save("U20", U); save("F20", F); save("hard20", hard.astype(np.float32))
    log("shape: land %.1f km^2" % (land.sum() * 0.0004))

def stage_erode():
    land = load("land20"); U = load("U20"); hard = load("hard20")
    n = N20
    base = ~land
    h0 = (U * 120 + fbm(n, [12, 30, 70], [6, 3, 1.5], SEED + 5)).astype(np.float64)
    h0[base] = 0
    K = (2.2e-5 * (1.35 - 0.85 * hard)).astype(np.float64)
    Um = (U * 0.0012).astype(np.float64)
    # rain: the trade winds come from the east-south-east, the eastern slopes and the tops get the most
    u, v = grid_km(n)
    rain = (1.0 + 0.5 * np.clip((u - 6.5) / 6.0, -0.6, 1) + 0.6 * U).astype(np.float64)
    h = E.fastscape(h0, Um, K, base, 20.0, int(os.environ.get("FS_IT", "420")), 2.5e4, m=0.45, kd=0.004, rain=rain, log=log, jitter=1.5, seed=SEED, kd_steps=int(os.environ.get("KD_STEPS", "5")))
    h[base] = 0
    # one-cell striping the 8-way flow routing leaves on every slope (it showed as fine diagonal ribbing on all the hills)
    h = np.where(base, 0.0, ndimage.gaussian_filter(h, 0.85))
    top = float(h.max())
    h = h / top * float(os.environ.get("TOP", "920"))
    log("erode: max %.0f m (scaled from %.0f)" % (h.max(), top))
    save("h20", h.astype(np.float32))
    shade(h.astype(np.float32), 20.0, "h20", water=0.01)

def up4(a, order=3):
    return ndimage.zoom(a.astype(np.float32), 4, order=order)

def stage_detail():
    h20 = load("h20"); hard20 = load("hard20"); land20 = load("land20")
    h = up4(h20)
    hard = np.clip(up4(hard20, 1), 0, 1)
    landf = up4(land20.astype(np.float32), 1)
    n = N5
    gy, gx = np.gradient(h, 5.0)
    slope = np.hypot(gx, gy)
    # rock texture: ridged noise, more on the steep and the high ground
    r = ridged(n, [48, 110, 260, 600], [1.0, 0.55, 0.3, 0.15], SEED + 11) - 1.5
    amp = (2.0 + 0.012 * np.clip(h, 0, None)) * np.clip(0.3 + slope * 1.4, 0, 1.6)
    h = h + r * amp * (landf > 0.5)
    # bluffs: the hard bands step (strata), on the high ground only
    T = 18.0
    ter = np.floor(h / T) * T + T * np.clip((h / T - np.floor(h / T) - 0.35) / 0.3, 0, 1)
    wb = np.clip((hard - 0.62) / 0.2, 0, 1) * np.clip((h - 120) / 150, 0, 1) * 0.45
    h = h * (1 - wb) + ter * wb
    h = np.where(landf > 0.5, np.maximum(h, 0.3), -8.0).astype(np.float64)
    log("detail: droplets")
    h = E.droplets(h, int(os.environ.get("DROPS", "1400000")), SEED, 5.0, hard.astype(np.float64), minh=0.6,
                   cap=6.0, erode=0.25, depo=0.25, evap=0.012, life=120, rad=2, maxstep=1.5)
    log("detail: talus")
    h = E.thermal(h, 30, 5.0 * 0.8, 0.35, 0.5)          # nothing much steeper than ~39 degrees but the bluffs
    # the rills the drops cut were too even (corrugated hillsides from afar): soften them by half
    hs_ = ndimage.gaussian_filter(h, 1.6)
    h = np.where(h > 1.0, h * 0.5 + hs_ * 0.5, h)
    h = np.where(landf > 0.5, np.maximum(h, 0.3), 0.0)
    save("h5d", h.astype(np.float32)); save("hard5", hard.astype(np.float32))
    shade(h[::2, ::2].astype(np.float32), 10.0, "h5d", water=0.01)
    log("detail: max %.0f" % h.max())

def exposure(land20, ang_deg, reach_km):
    """1 where the sea is open to swell from ang (deg from north, clockwise), 0 in the lee of the land"""
    a = math.radians(ang_deg)
    du, dv = math.sin(a), -math.cos(a)            # toward where the swell comes from
    acc = np.zeros_like(land20)
    steps = int(reach_km * 1000 / 20)
    for k in range(3, steps, 2):
        acc |= ndimage.shift(land20.astype(np.uint8), (-dv * k, -du * k), order=0, cval=0).astype(bool)
    ex = (~acc).astype(np.float32)
    # on the land: the exposure of the nearest sea
    _, (ii, jj) = ndimage.distance_transform_edt(land20, return_indices=True)
    return ex[ii, jj]

def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)

def stage_coast():
    h = load("h5d").astype(np.float32); hard = load("hard5")
    n = N5
    land = h > 0.0
    lab, nl = ndimage.label(land)
    if nl > 1: land = lab == (np.argmax(np.bincount(lab.ravel())[1:]) + 1)
    land = ndimage.binary_fill_holes(land)
    land20 = land[::4, ::4]
    ex = np.maximum(exposure(land20, 110, 9), 0.7 * exposure(land20, 60, 9))
    ex = np.clip(up4(ndimage.gaussian_filter(ex, 22), 1), 0, 1)
    # how convex the coast is here (a point sticks out: rock; a bay curves in: sand)
    lf = ndimage.gaussian_filter(land.astype(np.float32), 90)
    convex = np.clip((0.5 - lf) * 3.0, -1, 1)          # >0 where little land round about: out on a point
    nz = fbm(n, [20, 60], [1.0, 0.5], SEED + 21)
    rocky = np.clip((hard - 0.55) * 4 + convex * 2.2 + nz * 0.5, 0, 1)
    # beaches build out across the bays: the outline smoothed, where it's open to the swell and not rock
    sm = ndimage.gaussian_filter(land.astype(np.float32), 50) > 0.42
    fillz = sm & ~land & (ex > 0.35) & (ndimage.gaussian_filter(rocky, 20) < 0.55)
    land2 = land | fillz
    land2 = ndimage.binary_opening(land2, iterations=3) | land
    land2 = ndimage.binary_fill_holes(land2)
    dl = ndimage.distance_transform_edt(land2) * 5.0          # metres inland
    ds = ndimage.distance_transform_edt(~land2) * 5.0         # metres out to sea
    # the kind of shore, carried along it (seen from the land and the sea alike)
    ex_s = ex; rk = ndimage.gaussian_filter(rocky, 6)
    sandy = np.clip(0.55 + (ex_s - 0.3) * 2, 0, 1) * (1 - smoothstep(0.45, 0.7, rk))
    low = ndimage.gaussian_filter(np.clip((25.0 - ndimage.grey_dilation(h[::4, ::4], size=9)) / 15.0, 0, 1), 6)
    low = up4(low, 1)
    u_, v_ = grid_km(n)
    estu = np.exp(-(((u_ - 2.4) / 2.2) ** 2 + ((v_ - 11.0) / 1.8) ** 2))
    muddy = np.clip((0.4 - ex_s) * 4, 0, 1) * np.clip(low * 1.3, 0, 1) * np.clip(estu * 2.0 + 0.15, 0, 1)
    muddy = np.clip(ndimage.gaussian_filter(muddy, 12) * 1.6, 0, 1)
    rk = smoothstep(0.45, 0.7, rk) * (1 - muddy)
    sandy = sandy * (1 - muddy)
    nb = fbm(n, [30, 90, 200], [1.0, 0.5, 0.25], SEED + 22)
    out = h.copy()
    # ---- the sea floor
    shelf = -np.minimum(2.0 + ds * 0.011 + np.maximum(ds - 1200, 0) * 0.012, 55.0) + nb * 1.2
    beachf = -(ds / 11.0)                                                    # the beach face
    bar = 1.3 * np.exp(-((ds - 115) / 30) ** 2)                              # the bar the waves break on
    sandsea = np.maximum(np.where(ds < 26, beachf, -2.4 - (ds - 26) * 0.006) + bar, shelf)
    sandsea = np.minimum(sandsea, -0.15)
    platform = -0.5 + 0.9 * np.clip(nb * 1.6 + fbm(n, [300, 700], [0.6, 0.4], SEED + 23), -1, 1)
    rocksea = np.where(ds < 45, platform, np.maximum(platform - (ds - 45) * 0.08, shelf))
    mudsea = np.maximum(-0.25 - ds * 0.0012 + nb * 0.15, shelf * 0.5)       # the mud flats: shallow a long way out
    fade = smoothstep(500, 1600, ds)                                         # far out it's all just the shelf
    sandsea = sandsea * (1 - fade) + shelf * fade
    mudsea = mudsea * (1 - fade) + shelf * fade
    sea = shelf * (1 - np.maximum(sandy, np.maximum(rk, muddy))) + sandsea * sandy + rocksea * rk + mudsea * muddy
    # 0.2.109: the fringing reef, by the rules real ones grow by. Corals want clear water moving past them: none off
    # the mud and the estuary (silt), none in front of the windward surf beaches (sand on the move smothers them);
    # on the windward rocky points a narrow reef close in, its crest taking the swell; in the lee, where the broken
    # coral washes round and piles up, broad reef flats with a lagoon (a moat) behind them. W: how far out the reef
    # runs from each bit of shore, carried out to sea from the nearest shore.
    u, v = grid_km(n)
    turbid = np.clip(ndimage.gaussian_filter(muddy, 60) * 4.0 + estu * 1.6, 0, 1)
    shore = land2 & ~ndimage.binary_erosion(land2, iterations=1)
    lee = 1.0 - ex_s
    Wpt = (110.0 + 70.0 * nb) * np.clip((rk - 0.25) * 3, 0, 1) * np.clip((ex_s - 0.3) * 3, 0, 1)        # windward points
    Wlee = (220.0 + 420.0 * np.clip(lee - 0.35, 0, 1) + 140.0 * nb) * np.clip((lee - 0.45) * 3, 0, 1) * (1 - 0.6 * sandy)
    W = np.maximum(Wpt, Wlee) * (1 - turbid) * np.clip(1.0 + fbm(n, [60, 200], [0.6, 0.4], SEED + 24) * 1.2, 0, 1.6)
    Wsh = np.where(shore, W, 0.0).astype(np.float32)
    _, (ii_, jj_) = ndimage.distance_transform_edt(~shore, return_indices=True)
    Wsea = ndimage.gaussian_filter(Wsh[ii_, jj_], 8)
    reefb = np.clip((Wsea - ds) / 25.0, 0, 1) * np.clip((ds - 6.0) / 10.0, 0, 1) * (~land2)
    wide = np.clip((Wsea - 200.0) / 100.0, 0, 1)
    # the flat a hand's depth under low water, rough; the crest at its outer edge a little higher (it breaks the
    # swell); the slope off its front down to the shelf; on the wide ones a moat behind the flat
    crest = np.exp(-((ds - Wsea + 18.0) / 12.0) ** 2) * reefb
    flat = -0.75 + nb * 0.35 + crest * 0.45
    slope_off = np.clip((ds - Wsea) / 40.0, 0, 1)
    reef_top = flat * (1 - slope_off) + (flat - 12.0) * slope_off
    sea = np.where(Wsea > 40, np.maximum(sea, np.where(ds < Wsea + 40, reef_top, sea)), sea)
    moat = np.exp(-((ds - Wsea * 0.32) / (Wsea * 0.13 + 1.0)) ** 2) * wide * (Wsea > 200)
    sea = np.where(moat > 0.35, np.minimum(sea, -2.4 + nb * 0.7), sea)
    reefb = reefb * (1 - (moat > 0.5))
    lagoon = moat
    sea = np.minimum(sea, -0.12)
    # ---- on land near the shore
    lnd = np.maximum(h, 0.3)
    # sand: beach face, berm, foredune, swale behind
    dune_h = 5.5 + 3.0 * np.clip(nb + 0.3, 0, 1.5)
    prof = np.where(dl < 28, dl / 28 * 1.9, 1.9 + (dune_h - 1.9) * smoothstep(40, 85, dl) - (dune_h - 2.5) * smoothstep(95, 150, dl) * 0.7)
    sandland = np.where(dl < 32, prof, np.maximum(lnd, prof))
    sandland = sandland * (1 - smoothstep(130, 220, dl)) + lnd * smoothstep(130, 220, dl)
    # rock: a cliff up from the platform
    cliff_h = 7 + 18 * np.clip(hard + nb * 0.5, 0, 1)
    rockland = np.maximum(lnd, cliff_h * smoothstep(2, 30, dl) + platform * 0.3 * (dl < 4))
    rockland = rockland * (1 - smoothstep(60, 160, dl)) + np.maximum(lnd, cliff_h * 0.9) * smoothstep(60, 160, dl)
    rockland = np.maximum(rockland, lnd)
    # mud: the land runs out flat and low (the mangroves' ground)
    mudland = np.minimum(lnd, 0.25 + dl * 0.006 + nb * 0.25)
    mudland = mudland * (1 - smoothstep(150, 500, dl)) + lnd * smoothstep(150, 500, dl)
    other = 1 - np.maximum(sandy, np.maximum(rk, muddy))
    landh = lnd * other + sandland * sandy + rockland * rk + mudland * muddy
    out = np.where(land2, np.maximum(landh, 0.05), sea).astype(np.float32)
    shore = np.where(sandy > 0.5, 1, np.where(rk > 0.5, 2, np.where(muddy > 0.5, 3, 0))).astype(np.uint8)
    for nm in ("land5", "dl5", "ds5", "mud5", "sandy5"):
        if os.path.exists(os.path.join(WORK, nm + "_0.npy")): os.remove(os.path.join(WORK, nm + "_0.npy"))
    save("h5c", out); save("land5", land2); save("shore5", shore); save("ds5", ds.astype(np.float32)); save("dl5", dl.astype(np.float32))
    save("sandy5", sandy.astype(np.float32)); save("rock5", rk.astype(np.float32)); save("mud5", muddy.astype(np.float32))
    save("reef5", (reefb * 1.0).astype(np.float32))
    save("reefw5", Wsea.astype(np.float32)); save("clear5", (1.0 - turbid).astype(np.float32))
    shade(out[::2, ::2], 10.0, "h5c", water=0.0)
    log("coast: land %.1f km^2, sand %.0f%%, rock %.0f%%, mud %.0f%% of the shore" % (land2.sum() * 25e-6,
        *(100 * np.mean(x[(dl > 0) & (dl < 8)] > 0.5) for x in (sandy, rk, muddy))))

def chaikin(p, it=2):
    for _ in range(it):
        q = [p[0]]
        for a, b in zip(p[:-1], p[1:]):
            q.append(a * 0.75 + b * 0.25); q.append(a * 0.25 + b * 0.75)
        q.append(p[-1])
        p = np.array(q)
    return p

def resample(p, step):
    d = np.r_[0, np.cumsum(np.hypot(*np.diff(p[:, :2], axis=0).T))]
    if d[-1] < step: return p, d
    s = np.arange(0, d[-1], step)
    s = np.r_[s, d[-1]]
    return np.column_stack([np.interp(s, d, p[:, k]) for k in range(p.shape[1])]), s

def sample(img, x, z, dx=5.0, order=1):
    return ndimage.map_coordinates(img, [(np.asarray(z) - Z0) / dx - 0.5, (np.asarray(x) - X0) / dx - 0.5], order=order, mode="nearest")

def stage_rivers():
    h = load("h5c").astype(np.float32); land = load("land5")
    # drainage on a 20 m grid (each cell the lowest of its 4x4 so channels aren't lost)
    h20 = h.reshape(N20, 4, N20, 4).min(axis=(1, 3))
    base = h20 <= 0.2
    u, v = grid_km(N20)
    rain = (1.0 + 0.5 * np.clip((u - 6.5) / 6.0, -0.6, 1)).astype(np.float64)
    f, rcv, A, order = E.flow(h20, base, 20.0, rain)
    A = A / 1e6                                  # km^2
    # how far each cell is from the sea down its river (receivers come first in the order)
    Lsea = np.zeros(N20 * N20)
    for c in order:
        r = rcv[c]
        if r != c:
            Lsea[c] = Lsea[r] + (28.3 if (abs(r - c) == N20 + 1 or abs(r - c) == N20 - 1) else 20.0)
    Lsea = Lsea.reshape(N20, N20)
    AMIN = 1.6
    big = A >= AMIN
    rcv2 = rcv.reshape(N20, N20)
    # sources: river cells no river cell drains into
    donor = np.zeros(N20 * N20, np.int32)
    idx = np.flatnonzero(big.ravel())
    for c in idx:
        r = rcv[c]
        if r != c: donor[r] += 1
    taken = np.zeros(N20 * N20, bool)
    segs = []
    for c in idx[np.argsort(-A.ravel()[idx])][::-1]:       # smallest first: the heads
        if donor[c] != 0 or taken[c]: continue
        path = [c]; taken[c] = True
        while True:
            r = rcv[path[-1]]
            if r == path[-1]: break
            path.append(r)
            if taken[r] or base.ravel()[r]: break
            taken[r] = True
        if len(path) > 4: segs.append(path)
    # out to world coordinates, smoothed, 10 m points, with the area along them
    rivers = []
    for path in segs:
        ii = np.array(path) // N20; jj = np.array(path) % N20
        pts = np.column_stack([X0 + (jj + 0.5) * 20.0, Z0 + (ii + 0.5) * 20.0, A[ii, jj], Lsea[ii, jj]])
        pts = chaikin(pts, 3)
        pts, L = resample(pts, 10.0)
        if len(pts) > 30:
            # meanders where it runs slow across the flats: sideways by a wave a dozen widths long
            hg = sample(h, pts[:, 0], pts[:, 1])
            slow = np.clip((22.0 - ndimage.uniform_filter1d(hg, 25)) / 14.0, 0, 1)
            hw_ = np.clip(1.6 + 1.9 * np.sqrt(pts[:, 2]), 2.0, 26.0)
            amp = slow * np.clip(hw_ * 3.2, 0, 70) * np.clip(L / 300, 0, 1) * np.clip((L[-1] - L) / 300, 0, 1)
            ph = np.cumsum(np.r_[0, np.diff(L)] / np.maximum(hw_ * 14, 60)) * 2 * np.pi
            ph += 0.6 * np.sin(ph * 0.37 + len(pts))
            tx = np.gradient(pts[:, 0]); tz = np.gradient(pts[:, 1]); tl = np.hypot(tx, tz) + 1e-6
            off = amp * np.sin(ph)
            pts[:, 0] += -tz / tl * off; pts[:, 1] += tx / tl * off
            pts, _ = resample(chaikin(pts, 1), 10.0)
        rivers.append(pts)
    # the main stems first (bigger area at the mouth), so tributaries meet a level already set
    rivers.sort(key=lambda p: -p[-1, 2])
    log("rivers: %d reaches, biggest %.1f km^2" % (len(rivers), rivers[0][-1, 2]))
    out = []
    ws_at = {}                                    # (rounded end point) -> water level of a reach already laid
    pts_all = []
    for k, p in enumerate(rivers):
        x, z, a, lsea = p[:, 0], p[:, 1], p[:, 2], p[:, 3]
        g = sample(h, x, z)
        g = ndimage.minimum_filter1d(g, 5)
        g = ndimage.uniform_filter1d(g, 7)
        w = np.clip(1.6 + 1.9 * np.sqrt(a), 2.0, 26.0)              # half-width
        ws = g - 0.6 - 0.04 * w
        ws = np.minimum.accumulate(ws)                               # never runs uphill
        # where it joins one already laid: not below it there
        for q in pts_all:
            d = np.hypot(q[:, 0] - x[-1], q[:, 1] - z[-1])
            m = int(np.argmin(d))
            if d[m] < 30:
                ws = np.maximum(ws, q[m, 2]); break
        ws = np.maximum(ws, 0.1)
        # the estuary: widen over the last 1.5 km when it's a big river reaching the sea at the mud
        if a.max() > 8:
            w = w + np.clip((1500 - lsea) / 1500, 0, 1) ** 2 * 55
        arr = np.column_stack([x, z, ws, w, a]).astype(np.float32)
        pts_all.append(arr)
        out.append(arr)
    # dig: flood plains on the bigger rivers' low country, then the beds
    seg = []
    for p in out:
        for a_, b_ in zip(p[:-1], p[1:]):
            seg.append([a_[0], a_[1], b_[0], b_[1], a_[2], b_[2], a_[3], b_[3]])
    seg = np.array(seg, np.float64)
    dist, wsv, hwv, sid = E.stamp(N5, N5, X0, Z0, 5.0, seg, 260.0)
    near = sid >= 0
    area_seg = np.repeat([p[:-1, 4] for p in out], 1) if False else np.concatenate([p[:-1, 4] for p in out])
    asg = np.where(near, area_seg[np.maximum(sid, 0)], 0)
    e = np.maximum(dist - hwv, 0)
    nz = fbm(N5, [60, 150], [1.0, 0.5], SEED + 31)
    # flood plain: the valley floor filled to a little over the water, out as far as the big river's reach
    fpw = np.clip((asg - 4) * 6, 0, 220) * (wsv < 60)
    fp = wsv + 1.4 + e * 0.012 + nz * 0.35
    wfp = np.clip(1 - e / np.maximum(fpw, 1), 0, 1) ** 0.7 * (fpw > 0)
    hn = np.where(near & (h < fp) & land, h * (1 - wfp) + fp * wfp, h)
    # banks down to the water, then the bed
    bank = np.clip(e / (2.0 + hwv * 0.6), 0, 1)
    top = wsv + 0.5 + (hn - wsv - 0.5) * smoothstep(0, 1, bank)
    depth = np.minimum(0.7 + hwv * 0.09, 3.2) * (1 - (dist / np.maximum(hwv, 0.1)) ** 2)
    bed = wsv - np.maximum(depth, 0.25)
    hn = np.where(near & (dist <= hwv), np.minimum(hn, bed), np.where(near & (e < 2.0 + hwv * 0.6), np.minimum(hn, top), hn))
    river = near & (dist <= hwv)
    save("h5r", hn.astype(np.float32)); save("river5", river); save("riverws5", np.where(river, wsv, np.nan).astype(np.float32))
    with open(os.path.join(WORK, "rivers.json"), "w") as fo:
        json.dump([{"pts": [[round(float(c), 2) for c in r[:4]] for r in p]} for p in out], fo)
    shade(hn[::2, ::2], 10.0, "h5r", water=0.0)
    im = np.asarray(Image.open(os.path.join(WORK, "h5r.png"))).copy()
    im[river[::2, ::2]] = [40, 90, 200]
    Image.fromarray(im).save(os.path.join(WORK, "h5r.png"))
    log("rivers: %d reaches, %.0f km of water" % (len(out), sum(np.hypot(*np.diff(p[:, :2], axis=0).T).sum() for p in out) / 1000))

def roughness(h20, r):
    m = ndimage.uniform_filter(h20, r); m2 = ndimage.uniform_filter(h20 * h20, r)
    return np.sqrt(np.maximum(m2 - m * m, 0))

def stage_towns():
    # (the coast as the coast stage left it: the port's reclamation below rewrites these, so a re-run starts clean)
    for nm in ("land5", "dl5", "ds5", "mud5", "sandy5"):
        if not os.path.exists(os.path.join(WORK, nm + "_0.npy")): save(nm + "_0", load(nm))
        save(nm, load(nm + "_0"))
    h = load("h5r"); land = load("land5"); river = load("river5"); sandy = load("sandy5"); ds = load("ds5"); dl = load("dl5")
    mud20 = load("mud5")[::4, ::4]
    h20 = h.reshape(N20, 4, N20, 4).mean(axis=(1, 3))
    riv20 = river.reshape(N20, 4, N20, 4).any(axis=(1, 3))
    dl20 = dl[::4, ::4]; sand20 = sandy[::4, ::4]
    driv = ndimage.distance_transform_edt(~riv20) * 20
    u, v = grid_km(N20)
    towns = []
    sdf = ndimage.gaussian_filter(np.where(land, -dl, ds).astype(np.float32), 6)
    sgz, sgx = np.gradient(sdf)
    rivd5 = ndimage.distance_transform_edt(~river) * 5.0
    rock = load("rock5")
    Hs = lambda x, z: sample(h, x, z)
    for name, tu, tv, r, kind in TOWNS:
        if kind == "port":
            # 0.2.108: a port is on the water. The shore near its spot where the ground behind is low and gentle for
            # 450 m, the water deepens fast (a wharf without a long jetty), no river mouth and no rock: the town's
            # front is reclaimed behind a seawall there (stage_towns, below) and the main street runs up from the wharf
            ii, jj = np.nonzero((ds > 0) & (ds <= 5))
            xs, zs = X0 + (jj + 0.5) * 5, Z0 + (ii + 0.5) * 5
            tx_, tz_ = X0 + tu * 1000, Z0 + tv * 1000
            sel = np.flatnonzero(np.hypot(xs - tx_, zs - tz_) < 3500)[::4]
            best = None
            for c in sel:
                x, z = xs[c], zs[c]
                gx_, gz_ = sgx[ii[c], jj[c]], sgz[ii[c], jj[c]]; gl_ = math.hypot(gx_, gz_)
                if gl_ < 1e-4: continue
                nx_, nz_ = -gx_ / gl_, -gz_ / gl_          # inland
                ax_, az_ = -nz_, nx_                       # along the shore
                if rivd5[ii[c], jj[c]] < 220: continue
                A_, B_ = np.meshgrid(np.linspace(-260, 260, 14), np.linspace(25, 450, 12))
                X_ = x + ax_ * A_ + nx_ * B_; Z_ = z + az_ * A_ + nz_ * B_
                lnd = land[np.clip(((Z_ - Z0) / 5).astype(int), 0, N5 - 1), np.clip(((X_ - X0) / 5).astype(int), 0, N5 - 1)]
                if lnd.mean() < 0.9: continue
                hh = Hs(X_.ravel(), Z_.ravel())
                if hh.max() > 45 or np.median(hh) > 25: continue
                rv = rivd5[np.clip(((Z_ - Z0) / 5).astype(int), 0, N5 - 1), np.clip(((X_ - X0) / 5).astype(int), 0, N5 - 1)]
                if rv.min() < 25: continue
                dep = [0.1 - float(Hs([x - nx_ * o], [z - nz_ * o])[0]) for o in (60, 120, 200)]
                if dep[2] < 2.6: continue
                rk = float(rock[ii[c], jj[c]])
                sc = math.hypot(x - tx_, z - tz_) / 400 + np.std(hh) * 0.3 + rk * 20 + max(0, 4.0 - dep[1]) * 2
                if best is None or sc < best[0]: best = (sc, x, z, nx_, nz_)
            if best:
                _, wx, wz, nx_, nz_ = best
                x, z = wx + nx_ * 280, wz + nz_ * 280
                # the works at the esplanade's end nearer the cane country (north: -z), where the tramway comes in
                ax0, az0 = -nz_, nx_
                works_side = 1.0 if az0 < 0 else -1.0
                towns.append({"name": name, "x": float(x), "z": float(z), "r": r, "kind": kind,
                              "wharf": [float(wx), float(wz)], "inland": [float(nx_), float(nz_)], "works": works_side})
                log("town %s (port): on the shore at %.0f, %.0f, the centre %.0f, %.0f" % (name, wx, wz, x, z))
                continue
            log("town %s: no shore fit for a port; inland siting" % name)
        rc = max(int(r / 20), 3)
        rough = roughness(h20, rc * 2)
        sc = rough * 1.0 + np.hypot(u - tu, v - tv) * 2.0
        if kind == "hill": sc += np.where((h20 > 140) & (h20 < 520), 0, 1e4)
        else:
            lo_ = {"port": 0.45, "bay": 0.4}.get(kind, 0.9) * r
            sc += np.where((dl20 > lo_) & (dl20 < (r + 120 if kind == "bay" else r + 800)) & (h20 > 5.0) & (h20 < 35) & (ndimage.maximum_filter(mud20, int(min(r, 260) / 20)) < 0.3), 0, 1e4)
            if kind == "port": sc += dl20 * 0.004          # the port as near the water as it can be
        if kind == "surf": sc += (1 - ndimage.maximum_filter(sand20, 60)) * 30
        sc += np.where(driv < r * 0.8, 1e4, 0) + np.where(~land[::4, ::4], 1e5, 0)
        sc += np.where(np.hypot(u - tu, v - tv) > 3.0, 1e5, 0)
        i, j = np.unravel_index(np.argmin(sc), sc.shape)
        x, z = X0 + (j + 0.5) * 20, Z0 + (i + 0.5) * 20
        towns.append({"name": name, "x": float(x), "z": float(z), "r": r, "kind": kind})
        log("town %s (%s): %.0f, %.0f at %.0f m, roughness %.1f" % (name, kind, x, z, h20[i, j], rough[i, j]))
    # level each: a plane fitted to the ground (no steeper than 1 in 25), blended out past the edge; rivers untouched
    yy, xx = np.mgrid[0:N5, 0:N5]
    for t in towns:
        # (0.2.108: each by its kind: the hill village keeps its slopes; the beach towns a gentle fall to the sea)
        if t["kind"] == "hill":
            t["y"] = float(sample(h, [t["x"]], [t["z"]])[0]); continue
        cx = (t["x"] - X0) / 5 - 0.5; cz = (t["z"] - Z0) / 5 - 0.5; R = {"port": 330, "surf": 240, "bay": 200}[t["kind"]] / 5
        i0, i1 = int(max(cz - R * 1.8, 0)), int(min(cz + R * 1.8, N5)); j0, j1 = int(max(cx - R * 1.8, 0)), int(min(cx + R * 1.8, N5))
        sub = h[i0:i1, j0:j1]; X = xx[i0:i1, j0:j1] - cx; Z = yy[i0:i1, j0:j1] - cz
        d = np.hypot(X, Z) / R
        m = (d < 1) & land[i0:i1, j0:j1] & ~river[i0:i1, j0:j1]
        A_ = np.column_stack([X[m], Z[m], np.ones(m.sum())])
        c, *_ = np.linalg.lstsq(A_, sub[m], rcond=None)
        g = math.hypot(c[0], c[1]) / 5.0
        gm = 0.035 if t["kind"] == "port" else 0.06
        if g > gm: c[0] *= gm / g; c[1] *= gm / g
        pl = c[0] * X + c[1] * Z + c[2]
        w = 1 - smoothstep(0.85, 1.6, d)
        w = w * ~river[i0:i1, j0:j1] * land[i0:i1, j0:j1] * (sub > 0.5)
        pl = np.maximum(pl, 1.8)
        h[i0:i1, j0:j1] = sub * (1 - w) + pl * w
        t["y"] = float(c[2])
    # the port's waterfront: a straight seawall 8 m out from the shore for 560 m, the ground behind it filled to 2.9 m
    # (the mud and the gaps in the shore made land), a rock toe going down in front of it
    for t in towns:
        if "wharf" not in t: continue
        wx, wz = t["wharf"]; nx_, nz_ = t["inland"]; ax_, az_ = -nz_, nx_
        HL = 290.0
        i0, i1 = int((wz - HL - 200 - Z0) / 5), int((wz + HL + 200 - Z0) / 5); j0, j1 = int((wx - HL - 200 - X0) / 5), int((wx + HL + 200 - X0) / 5)
        X_ = X0 + (xx[i0:i1, j0:j1] + 0.5) * 5 - wx; Z_ = Z0 + (yy[i0:i1, j0:j1] + 0.5) * 5 - wz
        A_ = X_ * ax_ + Z_ * az_; B_ = X_ * nx_ + Z_ * nz_          # along, inland (0 at the shore point)
        wall = -8.0
        ends = smoothstep(HL - 40, HL, np.abs(A_))                  # the wall's ends turn in
        inside = (np.abs(A_) < HL) & (B_ > wall + ends * 60) & (B_ < 170)
        sub = h[i0:i1, j0:j1]
        fill = np.maximum(sub, 2.9 + np.maximum(B_ - 60, 0) * 0.01)
        bl_ = 1 - smoothstep(120, 170, B_)
        sub2 = np.where(inside, sub * (1 - bl_) + np.maximum(fill, sub) * bl_, sub)
        # in front of the wall straight down (the wall's face stands 2.7 m out, over the ground's 5 m slope)
        toe = (np.abs(A_) < HL - 30) & (B_ <= wall) & (B_ > wall - 14)
        sub2 = np.where(toe, np.minimum(sub2, -1.6 - (wall - B_) * 0.1), sub2)
        h[i0:i1, j0:j1] = sub2
        land[i0:i1, j0:j1] |= inside
        for nm in ("mud5", "sandy5"):
            a_ = load(nm); a_[i0:i1, j0:j1][inside] = 0.0; save(nm, a_)
        t["seawall"] = [[round(float(wx + ax_ * a + nx_ * (wall + smoothstep(HL - 40, HL, abs(a)) * 60)), 2), round(float(wz + az_ * a + nz_ * (wall + smoothstep(HL - 40, HL, abs(a)) * 60)), 2)]
                        for a in np.linspace(-HL, HL, 59)]
        log("town %s: seawall %d m, %.2f km^2 reclaimed" % (t["name"], 2 * HL, inside.sum() * 25e-6))
    save("land5", land)
    save("dl5", (ndimage.distance_transform_edt(land) * 5.0).astype(np.float32))
    save("ds5", (ndimage.distance_transform_edt(~land) * 5.0).astype(np.float32))
    save("h5t", h)
    json.dump(towns, open(os.path.join(WORK, "towns.json"), "w"), indent=1)

def grade_profile(g, step, gmax, sigma, fix=None):
    """a road's level along it: the ground smoothed, then no grade over gmax (forward and back, a few rounds);
    fix: {index: level} held (town centres, junctions, bridge clearances as minimums: (index, level, 'min'))"""
    y = ndimage.gaussian_filter1d(g, sigma, mode="nearest")
    # (0.2.108: step may be the real spacing between the points: a short piece where runs were joined gets its
    # share of the grade, not a whole 6 m's worth)
    lim_a = gmax * (np.r_[np.asarray(step, float), 6.0] if np.ndim(step) else np.full(len(g), float(step)))
    for _ in range(40):
        if fix:
            for i, (lv, how) in fix.items():
                y[i] = max(y[i], lv) if how == "min" else lv
        for i in range(1, len(y)): y[i] = min(max(y[i], y[i - 1] - lim_a[i - 1]), y[i - 1] + lim_a[i - 1])
        for i in range(len(y) - 2, -1, -1): y[i] = min(max(y[i], y[i + 1] - lim_a[i]), y[i + 1] + lim_a[i])
    # (0.2.108: the grade wins at the last: a junction or a bridge's level that can't be met gets a short ramp, not a step)
    for _ in range(3):
        for i in range(1, len(y)): y[i] = min(max(y[i], y[i - 1] - lim_a[i - 1]), y[i - 1] + lim_a[i - 1])
        for i in range(len(y) - 2, -1, -1): y[i] = min(max(y[i], y[i + 1] - lim_a[i]), y[i + 1] + lim_a[i])
    return y

ROADS = [  # from, to, kind
    ("Port Kinsale", "Cassowary Creek", "main"), ("Cassowary Creek", "Rainbow Beach", "main"),
    ("Port Kinsale", "Turtle Bay", "main"), ("Turtle Bay", "Rainbow Beach", "main"),
    ("Cassowary Creek", "@summit", "track"), ("Turtle Bay", "@nw", "track"), ("Rainbow Beach", "@se", "track"),
    ("Port Kinsale", "@south", "track")]
KIND = {"main": dict(hs=3.4, surf=0.0, mark=0.25, wild=0.35, gmax=0.095), "track": dict(hs=2.1, surf=0.5, mark=0.0, wild=0.7, gmax=0.2),
        "street": dict(hs=3.0, surf=0.0, mark=0.0, wild=0.45, gmax=0.12),
        # 0.2.108: a town's main street: two lanes and angle parking both sides (12 m of seal)
        "mainst": dict(hs=8.0, surf=0.0, mark=0.25, wild=0.3, gmax=0.08),
        # 0.2.107: the airstrip (a gravel runway graded dead level-ish) and the cane tramway's formation (ballast)
        "strip": dict(hs=10.0, surf=0.6, mark=0.0, wild=0.6, gmax=0.012), "rail": dict(hs=1.7, surf=0.85, mark=0.0, wild=0.8, gmax=0.033)}
NOT_ROAD = ("strip", "rail")

# 0.2.106: jetties at the coastal towns. Each kind: how long (min, max), the depth wanted at the end, the deck's width,
# rails, a T-head, a marina pontoon alongside (the port), the boats tied up and the ones out at anchor
MARINE = {"port": dict(lmin=70, lmax=200, depth=3.4, width=3.2, rails=True, thead=True, pontoon=True,
                       boats=["fishing", "cruiser", "fishing", "runabout", "tinny", "punt"], berths=["yacht_s", "runabout", "inflatable", "tinny", "yacht_s"],
                       anchor=["superyacht", "yacht_s"]),
          "surf": dict(lmin=100, lmax=240, depth=3.0, width=2.6, rails=True, thead=False, pontoon=False,
                       boats=["inflatable", "tinny", "runabout"], berths=[], anchor=["cruiser"]),
          "bay": dict(lmin=45, lmax=150, depth=2.2, width=2.4, rails=False, thead=True, pontoon=False,
                      boats=["punt", "tinny", "fishing", "inflatable"], berths=[], anchor=["yacht_s", "yacht_s"])}
BOAT_L = {"inflatable": 3.9, "tinny": 3.7, "punt": 4.6, "runabout": 8.4, "fishing": 11.5, "cruiser": 15.0, "yacht_s": 7.5, "superyacht": 40.0}
BOAT_B = {"inflatable": 1.8, "tinny": 1.55, "punt": 1.85, "runabout": 2.6, "fishing": 3.9, "cruiser": 4.4, "yacht_s": 2.5, "superyacht": 8.2}
BOAT_T = {"inflatable": 0.3, "tinny": 0.4, "punt": 0.35, "runabout": 0.8, "fishing": 1.5, "cruiser": 1.5, "yacht_s": 1.6, "superyacht": 3.4}
SEA_L = 0.1
WIND = (1.0, 0.35)

def site_marine(towns, lines, h, land, river, route):
    ds = load("ds5"); dl = load("dl5"); rock = load("rock5")
    sdf = ndimage.gaussian_filter(np.where(land, -dl, ds).astype(np.float32), 5)
    gz_, gx_ = np.gradient(sdf)
    rivd = ndimage.distance_transform_edt(~river) * 5.0
    rng = np.random.default_rng(SEED + 77)
    allp = np.concatenate([np.asarray(l["pts"]) for l in lines])
    H = lambda x, z: float(sample(h, np.array([x]), np.array([z]))[0])
    seaok = lambda x, z: not land[int(np.clip((z - Z0) / 5, 0, N5 - 1)), int(np.clip((x - X0) / 5, 0, N5 - 1))] and H(x, z) < SEA_L - 0.3
    structs, boats, streets = [], [], []
    def ray_sea(x, z, fx, fz, s0, s1, step=3.0):
        s_ = s0
        while s_ <= s1:
            if not seaok(x + fx * s_, z + fz * s_): return False
            s_ += step
        return True
    def root_of(x, z, fx, fz, need):
        # walk back up the beach to where the ground's this high (the deck's level), on land, clear of the rivers
        for back in np.arange(0, 70, 2.0):
            rx, rz = x - fx * back, z - fz * back
            i = int((rz - Z0) / 5); j = int((rx - X0) / 5)
            if land[i, j] and H(rx, rz) >= need:
                return (rx, rz, back) if (rivd[i, j] > 50 and H(rx, rz) < need + 1.4) else None
        return None
    for t in towns.values():
        if t["kind"] not in MARINE: continue
        M = MARINE[t["kind"]]
        ii, jj = np.nonzero((ds > 2) & (ds <= 7))
        xs = X0 + (jj + 0.5) * 5; zs = Z0 + (ii + 0.5) * 5
        near = np.hypot(xs - t["x"], zs - t["z"]) < t["r"] + 900
        if "wharf" in t:
            # the port's jetty off the seawall at the foot of the main street
            near = np.hypot(xs - t["wharf"][0], zs - t["wharf"][1]) < 45
        cand = np.flatnonzero(near)[::3]
        best = None
        for c in cand:
            x, z = xs[c], zs[c]; i, j = ii[c], jj[c]
            fx, fz = gx_[i, j], gz_[i, j]; fl = math.hypot(fx, fz)
            if fl < 1e-4: continue
            fx /= fl; fz /= fl
            # out along the normal: how far to the depth it wants
            sd = None
            for s_ in np.arange(6, M["lmax"] + 1, 3.0):
                if not seaok(x + fx * s_, z + fz * s_): sd = -1; break
                if SEA_L - H(x + fx * s_, z + fz * s_) >= M["depth"]: sd = s_; break
            if sd is None or sd < 0: continue
            Ls = max(sd, M["lmin"])
            if not ray_sea(x, z, fx, fz, 6, Ls + 30): continue
            rt = root_of(x, z, fx, fz, 2.4)
            if rt is None: continue
            rx, rz, back = rt
            rd = float(np.min(np.hypot(allp[:, 0] - rx, allp[:, 1] - rz)))
            rk = float(rock[int((rz - Z0) / 5), int((rx - X0) / 5)])
            sc = Ls + back * 2 + np.hypot(rx - t["x"], rz - t["z"]) * 0.6 + rd * 0.8 + rk * 400 + (0 if rd < 500 else 1e4)
            if best is None or sc < best[0]: best = (sc, rx, rz, fx, fz, back + Ls)
        if best is None:
            log("marine %s: no jetty site" % t["name"]); continue
        _, rx, rz, fx, fz, L = best
        ay = H(rx, rz)
        structs.append({"kind": "jetty", "a": [round(rx, 2), round(ay, 2), round(rz, 2)], "b": [round(rx + fx * L, 2), 0.0, round(rz + fz * L, 2)],
                        "o": {"seed": int(rng.integers(1, 99999)), "width": M["width"], "rails": M["rails"], "thead": M["thead"]}, "w": SEA_L, "town": t["name"]})
        log("marine %s: jetty %.0f m (%.0f m out over the water) at %.0f, %.0f" % (t["name"], L, L - 0, rx, rz))
        # the road down to it: straight from the nearest street, if the ground lets it
        k = int(np.argmin(np.hypot(allp[:, 0] - (rx - fx * 6), allp[:, 1] - (rz - fz * 6))))
        p0 = allp[k]; p1 = np.array([rx - fx * 6, rz - fz * 6])
        if np.hypot(*(p1 - p0)) > 12:
            q, _ = resample(np.array([p0, p1]), 6.0)
            iq = np.clip(((q[:, 1] - Z0) / 5).astype(int), 0, N5 - 1); jq = np.clip(((q[:, 0] - X0) / 5).astype(int), 0, N5 - 1)
            if np.hypot(*(p1 - p0)) < 260 and (land[iq, jq] & ~river[iq, jq]).all() and abs(H(*p0) - H(*p1)) / np.hypot(*(p1 - p0)) < 0.08:
                streets.append({"kind": "street", "pts": q, "a": t["name"], "b": ""})
            else:
                q = route(p1[0], p1[1], p0[0], p0[1])
                if q is not None: streets.append({"kind": "street", "pts": q, "a": t["name"], "b": ""})
                else: log("marine %s: no road down to the jetty" % t["name"])
        rx_, rz_ = fz, -fx                          # the kit's right-hand side (UP x along)
        hw = M["width"] * 0.5
        head_w = max(8.0, M["width"] + 4.0)
        yaw_f = math.atan2(fx, fz)
        def depth_at(x, z): return SEA_L - H(x, z)
        def put(hull, x, z, yaw, moored=True):
            boats.append({"hull": hull, "x": round(float(x), 2), "z": round(float(z), 2), "yaw": round(float(yaw), 4), "moor": moored})
        todo = list(M["boats"])
        # the T-head's outer face: the biggest boat lies across it
        if M["thead"] and todo:
            big = max(todo, key=lambda b: BOAT_L[b])
            d_ = L + 4.0 + BOAT_B[big] * 0.5 + 0.7
            bx, bz = rx + fx * d_, rz + fz * d_
            if depth_at(bx, bz) > BOAT_T[big] + 0.4 and seaok(bx, bz):
                put(big, bx, bz, math.atan2(rx_, rz_) + (math.pi if rng.random() < 0.5 else 0)); todo.remove(big)
        # alongside, both sides, from the end back towards the shore
        cur = {-1: L - 1.0, 1: L - 1.0}
        side = 1
        for hull in todo:
            for _ in range(2):
                bl, bb = BOAT_L[hull], BOAT_B[hull]
                sc_ = cur[side] - bl * 0.5
                ox = side * (hw + bb * 0.5 + 0.7) + (side * (head_w * 0.5 - hw) * 0 if True else 0)
                bx, bz = rx + fx * sc_ + rx_ * ox, rz + fz * sc_ + rz_ * ox
                if sc_ - bl * 0.5 > 8 and depth_at(bx, bz) > BOAT_T[hull] + 0.3 and seaok(bx, bz):
                    put(hull, bx, bz, yaw_f + (0 if rng.random() < 0.7 else math.pi))
                    cur[side] = sc_ - bl * 0.5 - 2.5
                    side = -side
                    break
                side = -side
        # the marina: a pontoon off the jetty's right-hand side, its finger berths on the far side
        if M["pontoon"]:
            for off in (45.0, 60.0, 75.0):
                px, pz = rx + rx_ * off, rz + rz_ * off
                # down the beach to the water, then back up to a root on the bank
                for s_ in np.arange(-40, 80, 2.0):
                    if seaok(px + fx * s_, pz + fz * s_): break
                sx, sz = px + fx * s_, pz + fz * s_
                rt = root_of(sx, sz, fx, fz, 0.8)
                PL = 78.0
                if rt is None or not ray_sea(sx, sz, fx, fz, 6, PL + 12) or not ray_sea(sx + rx_ * 12, sz + rz_ * 12, fx, fz, 8, PL):
                    continue
                ax, az, back = rt
                PL += back
                if depth_at(sx + fx * (PL - back) * 0.6, sz + fz * (PL - back) * 0.6) < 1.8: continue
                ya = max(H(ax, az), SEA_L + 0.6)
                structs.append({"kind": "pontoon", "a": [round(ax, 2), round(H(ax, az), 2), round(az, 2)], "b": [round(ax + fx * PL, 2), 0.0, round(az + fz * PL, 2)],
                                "o": {"seed": int(rng.integers(1, 99999)), "fingers": 6, "fuel": True}, "w": SEA_L, "town": t["name"]})
                gl = min(max(abs(ya - (SEA_L + 0.45)) / 0.22, 5.0), PL - 6.0)
                fs = gl + 5.0
                for n_b, hull in enumerate(M["berths"]):
                    if fs + 7.0 > PL - 1.0: break
                    bs = fs + 3.5; ox = 1.2 + 4.4
                    bx, bz = ax + fx * bs + rx_ * ox, az + fz * bs + rz_ * ox
                    if depth_at(bx, bz) > BOAT_T[hull] + 0.3:
                        boats.append({"hull": hull, "x": round(float(bx), 2), "z": round(float(bz), 2), "yaw": 0.0, "moor": True, "berth": n_b, "flip": int(rng.random() < 0.4)})
                    fs += 7.0
                log("marine %s: marina pontoon %.0f m, %d m along the shore" % (t["name"], PL, off))
                break
        # out at anchor: bows into the wind, off the end, where it's deep enough
        for n_, hull in enumerate(M["anchor"]):
            a_ = math.atan2(fz, fx) + (n_ - (len(M["anchor"]) - 1) * 0.5) * 0.45
            ux, uz = math.cos(a_), math.sin(a_)
            for s_ in np.arange(L + 60, L + 700, 10.0):
                bx, bz = rx + ux * s_, rz + uz * s_
                if not seaok(bx, bz): break
                if depth_at(bx, bz) > BOAT_T[hull] + 2.0 and ray_sea(rx + ux * (L + 20), rz + uz * (L + 20), ux, uz, 0, s_ - L - 20, 10.0):
                    put(hull, bx, bz, math.atan2(-WIND[0], -WIND[1]) + rng.uniform(-0.3, 0.3)); break
    log("marine: %d structures, %d boats, %d access roads" % (len(structs), len(boats), len(streets)))
    lines.extend(streets)
    return {"structures": structs, "boats": boats}

# ------------------------------------------------------------------ 0.2.107: the island's infrastructure and town features
def site_strip_rail(towns, lines, h, land, river, route, h20, slope, riv20, land20, dl20, bridge_ok, marine=None):
    """the airstrip (800 m of gravel into the trade wind, on the flattest low ground near the port, a road to its apron)
    and the cane tramway (2 ft gauge, from a siding by the port out through the cane plain), both as graded lines"""
    out = {}
    pk = towns["Port Kinsale"]
    rp = np.concatenate([np.asarray(l["pts"]) for l in lines])
    rr = np.zeros((N20, N20), bool)
    rr[np.clip(((rp[:, 1] - Z0) / 20).astype(int), 0, N20 - 1), np.clip(((rp[:, 0] - X0) / 20).astype(int), 0, N20 - 1)] = True
    rdist = ndimage.distance_transform_edt(~rr) * 20
    rivd = ndimage.distance_transform_edt(~riv20) * 20
    H20 = lambda x, z: ndimage.map_coordinates(h20, [(np.asarray(z) - Z0) / 20 - 0.5, (np.asarray(x) - X0) / 20 - 0.5], order=1, mode="nearest")
    G = lambda a, x, z: a[np.clip(((np.asarray(z) - Z0) / 20).astype(int), 0, N20 - 1), np.clip(((np.asarray(x) - X0) / 20).astype(int), 0, N20 - 1)]
    L = 800.0
    best = None
    ci, cj = np.nonzero(land20 & (h20 > 3) & (h20 < 60) & (dl20 > 150) & (rivd > 80) & (rdist > 60))
    cx_, cz_ = X0 + (cj + 0.5) * 20, Z0 + (ci + 0.5) * 20
    sel = np.flatnonzero(np.hypot(cx_ - pk["x"], cz_ - pk["z"]) < 7000)[::2]
    t = np.linspace(-L / 2, L / 2, 41)
    for k in sel:
        cx, cz = cx_[k], cz_[k]
        for ang in np.radians([-15, 0, 10, 20, 35]):
            ux, uz = math.cos(ang), math.sin(ang)
            hh = []; ok = True
            for o in (-16, 0, 16):
                X = cx + ux * t - uz * o; Z = cz + uz * t + ux * o
                if not G(land20, X, Z).all() or G(rivd, X, Z).min() < 50 or G(dl20, X, Z).min() < 80 or G(rdist, X, Z).min() < 40:
                    ok = False; break
                hh.append(H20(X, Z))
            if not ok: continue
            hh = np.concatenate(hh)
            # a planner's rules: the strip well clear of every town, and nobody's roof under the approach or the climb-out
            # (2 km out from each end along the centreline)
            tl_ = np.linspace(-L / 2 - 2000, L / 2 + 2000, 60)
            ax_, az_ = cx + ux * tl_, cz + uz * tl_
            if any(np.hypot(ax_ - tw["x"], az_ - tw["z"]).min() < tw["r"] + 350 for tw in towns.values()): continue
            if any(math.hypot(cx - tw["x"], cz - tw["z"]) < tw["r"] + 1100 for tw in towns.values()): continue
            cost = (hh.max() - hh.min()) + abs(math.hypot(cx - pk["x"], cz - pk["z"]) - 2500) / 600
            if best is None or cost < best[0]: best = (cost, cx, cz, ux, uz)
    if best:
        _, cx, cz, ux, uz = best
        pts, _ = resample(np.array([[cx - ux * L / 2, cz - uz * L / 2], [cx + ux * L / 2, cz + uz * L / 2]]), 6.0)
        sl = {"kind": "strip", "pts": pts, "a": "", "b": ""}
        lines.append(sl)
        nx_, nz_ = -uz, ux
        ap = (cx - ux * (L / 2 - 70) + nx_ * 48, cz - uz * (L / 2 - 70) + nz_ * 48)
        out["strip"] = {"line": sl, "dir": [ux, uz], "apron": ap}
        k = int(np.argmin(np.hypot(rp[:, 0] - ap[0], rp[:, 1] - ap[1])))
        q = route(ap[0] + nx_ * 26, ap[1] + nz_ * 26, rp[k, 0], rp[k, 1])
        if q is not None: lines.append({"kind": "street", "pts": q, "a": "", "b": ""}); out["strip"]["road"] = True
        log("airstrip: %.0f m at %.0f, %.0f heading %.0f deg (ground range %.1f m)" % (L, cx, cz, math.degrees(math.atan2(uz, ux)), best[0]))
    else:
        log("airstrip: nowhere flat enough")
    # the tramway: from a siding at the port's edge out to the cane, off the rivers, never steeper than 1 in 45
    blk = ~land20 | ((h20 < 2.0) & ~riv20)
    # (and out of the towns: not down anyone's street; the start's left open)
    tp_ = [np.asarray(l["pts"]) for l in lines if l["kind"] in ("street", "mainst")]
    if tp_:
        tp_ = np.concatenate(tp_)
        tb = np.zeros((N20, N20), bool)
        tb[np.clip(((tp_[:, 1] - Z0) / 20).astype(int), 0, N20 - 1), np.clip(((tp_[:, 0] - X0) / 20).astype(int), 0, N20 - 1)] = True
        town_blk = ndimage.binary_dilation(tb, iterations=3)
    else:
        town_blk = np.zeros((N20, N20), bool)
    nob = bridge_ok      # (over the rivers on timber trestles)
    if "strip" in out:
        sp_ = out["strip"]["line"]["pts"]
        sb = np.zeros((N20, N20), bool)
        sb[np.clip(((sp_[:, 1] - Z0) / 20).astype(int), 0, N20 - 1), np.clip(((sp_[:, 0] - X0) / 20).astype(int), 0, N20 - 1)] = True
        blk |= ndimage.binary_dilation(sb, iterations=3)
    starts = []
    # the cane goes to the wharf: the tramway starts at a loading siding near the port's jetty (the bins tipped into the
    # ships there), and runs out round the town to the cane
    jt = [s_ for s_ in (marine or {}).get("structures", []) if s_["kind"] == "jetty" and s_["town"] == pk["name"]]
    if "wharf" in pk:
        # (0.2.108: from behind the port's works, at the end of the esplanade: the bins tipped into ships at the wharf)
        ax_, az_ = -pk["inland"][1], pk["inland"][0]
        ws_ = float(pk.get("works", 1.0))
        jt = [{"a": [pk["wharf"][0] + ax_ * ws_ * 300 + pk["inland"][0] * 70, 0, pk["wharf"][1] + az_ * ws_ * 300 + pk["inland"][1] * 70]}]
    if jt:
        ja = (jt[0]["a"][0], jt[0]["a"][2])
        for r_ in ((0, 40, 80, 120) if "wharf" in pk else (140, 200, 260, 320)):
            for a in np.radians(np.arange(0, 360, 30)):
                x, z = ja[0] + math.cos(a) * r_, ja[1] + math.sin(a) * r_
                if G(land20, x, z) and not G(blk, x, z) and G(rdist, x, z) > 25 and G(dl20, x, z) > 35: starts.append((x, z))
    for a in np.radians(np.arange(180, 360, 20)):         # (else: north-ish of the port, z grows south)
        x, z = pk["x"] + math.cos(a) * pk["r"] * 1.05, pk["z"] + math.sin(a) * pk["r"] * 1.05
        if G(land20, x, z) and not G(blk, x, z) and G(rdist, x, z) > 25: starts.append((x, z))
    ends = [(-6200.0, -2700.0), (-5800.0, -3200.0), (-6600.0, -2100.0), (-5600.0, -1900.0)]
    done = False
    for (sx, sz) in starts:
        for (ex, ez) in ends:
            si, sj = int((sz - Z0) / 20), int((sx - X0) / 20); ti, tj = int((ez - Z0) / 20), int((ex - X0) / 20)
            blk_s = blk | town_blk
            blk_s[max(si - 4, 0):si + 5, max(sj - 4, 0):sj + 5] = False
            if blk_s[ti, tj]: continue
            path = E.astar(h20, slope, blk_s, nob, riv20, np.ones((N20, N20)), si, sj, ti, tj, 20.0, 0.045)      # (searched at 4.5 %: the formation's cut and fill bring it to 1 in 45)
            if len(path) < 2 or path[0] != si * N20 + sj: continue
            pi = np.array(path) // N20; pj = np.array(path) % N20
            pts = np.column_stack([X0 + (pj + 0.5) * 20.0, Z0 + (pi + 0.5) * 20.0])
            pts, _ = resample(chaikin(pts, 4), 6.0)
            sm = ndimage.gaussian_filter1d(pts, 4.0, axis=0, mode="nearest"); sm[0], sm[-1] = pts[0], pts[-1]
            pts, al = resample(sm, 6.0)
            rl = {"kind": "rail", "pts": pts, "a": "", "b": ""}
            lines.append(rl)
            out["rail"] = {"line": rl}
            log("cane tramway: %.1f km from %.0f, %.0f" % (al[-1] / 1000, sx, sz))
            done = True; break
        if done: break
    if not done: log("cane tramway: no way through")
    return out

PADS = {  # kind: w, d, min/max distance out from its anchor (x r for towns), most fall across it, road clearance
    "oval": (150, 125, 0.4, 1.5, 7.0, 8), "park": (46, 38, 0.0, 0.45, 4.0, 2.5), "cemetery": (72, 52, 0.8, 1.7, 7.0, 6),
    "caravan": (130, 80, 0.3, 2.0, 6.0, 5), "depot": (48, 34, 0.0, 0.0, 3.5, 6), "watertower": (14, 14, 0, 0, 4.0, 5),
    "lighthouse": (26, 26, 0, 0, 5.0, 3), "mast": (18, 18, 0, 0, 5.0, 3)}

def site_pads(towns, lines, h, land, river, rclear, places, marine, extra):
    """the flat pieces of ground the features stand on: found, graded level, kept clear of the houses (make_lots)"""
    dl = load("dl5"); ds = load("ds5")
    rivd = ndimage.distance_transform_edt(~river) * 5.0
    feats, taken = [], []
    rng = np.random.default_rng(SEED + 91)
    def at(a, x, z):
        return a[np.clip(((np.asarray(z) - Z0) / 5).astype(int), 0, N5 - 1), np.clip(((np.asarray(x) - X0) / 5).astype(int), 0, N5 - 1)]
    def rect(x, z, yaw, w, d, n=None):
        nx = n or max(int(w / 5) + 1, 3); nz = n or max(int(d / 5) + 1, 3)
        lx, lz = np.meshgrid(np.linspace(-w / 2, w / 2, nx), np.linspace(-d / 2, d / 2, nz))
        c, s_ = math.cos(yaw), math.sin(yaw)
        return (x + lx * c + lz * s_).ravel(), (z - lx * s_ + lz * c).ravel()
    def grid_yaw(t):
        best = None
        for l in lines:
            if l["kind"] in NOT_ROAD: continue
            p = np.asarray(l["pts"]); d_ = np.hypot(p[:, 0] - t["x"], p[:, 1] - t["z"]); k = int(np.argmin(d_))
            if best is None or d_[k] < best[0]:
                k0, k1 = max(k - 2, 0), min(k + 2, len(p) - 1)
                best = (d_[k], math.atan2(p[k1, 0] - p[k0, 0], p[k1, 1] - p[k0, 1]))
        return best[1]
    ms_ = [np.asarray(l["pts"]) for l in lines if l["kind"] == "mainst"]
    ms_ = np.concatenate(ms_) if ms_ else np.zeros((0, 2))
    def find(kind, cx, cz, rmin, rmax, yaws, dlmin=40.0, score=None, step=12.0):
        w, d, _, _, maxr, margin = PADS[kind]
        best = None
        rad = math.hypot(w, d) / 2
        for r_ in np.arange(rmin, rmax + 0.1, step):
            na = 1 if r_ < 1 else max(int(2 * math.pi * r_ / step), 6)
            for a in np.linspace(0, 2 * math.pi, na, endpoint=False):
                x, z = cx + r_ * math.cos(a), cz + r_ * math.sin(a)
                if any((x - tx) ** 2 + (z - tz) ** 2 < (rad + tr) ** 2 for tx, tz, tr in taken): continue
                for yaw in yaws:
                    X, Z = rect(x, z, yaw, w + 6, d + 6)
                    if not at(land, X, Z).all() or at(rivd, X, Z).min() < 20 or at(dl, X, Z).min() < dlmin: continue
                    if at(rclear, X, Z).min() < margin: continue
                    # (the main streets' frontages are the shops': nothing big right behind them)
                    if len(ms_) and np.hypot(ms_[:, None, 0] - X[None, ::7], ms_[:, None, 1] - Z[None, ::7]).min() < 32: continue
                    hh = sample(h, X, Z)
                    if hh.min() < 2.5 or hh.max() - hh.min() > maxr: continue
                    sc = (hh.max() - hh.min()) + r_ * 0.01 + (score(x, z, hh) if score else 0.0)
                    if best is None or sc < best[0]: best = (sc, x, z, yaw, float(np.median(hh)))
        return best
    def grade(x, z, yaw, w, d, level, blend=14.0):
        c, s_ = math.cos(yaw), math.sin(yaw)
        R = math.hypot(w, d) / 2 + blend
        i0, i1 = int((z - R - Z0) / 5), int((z + R - Z0) / 5) + 1; j0, j1 = int((x - R - X0) / 5), int((x + R - X0) / 5) + 1
        zz, xx = np.mgrid[i0:i1, j0:j1]
        X = X0 + (xx + 0.5) * 5 - x; Z = Z0 + (zz + 0.5) * 5 - z
        lx = X * c - Z * s_; lz = X * s_ + Z * c
        dd = np.hypot(np.maximum(np.abs(lx) - w / 2, 0), np.maximum(np.abs(lz) - d / 2, 0))
        wt = (1 - smoothstep(0.0, blend, dd)) * (rclear[i0:i1, j0:j1] > 0.5) * land[i0:i1, j0:j1] * ~river[i0:i1, j0:j1]
        h[i0:i1, j0:j1] = h[i0:i1, j0:j1] * (1 - wt) + level * wt
    def add(kind, b, town="", **kw):
        _, x, z, yaw, lv = b
        w, d = PADS[kind][:2]
        lv = kw.pop("level", lv)
        grade(x, z, yaw, w, d, lv)
        feats.append(dict(kind=kind, x=round(x, 2), z=round(z, 2), yaw=round(yaw, 4), w=w, d=d, y=round(float(lv), 2), town=town, seed=int(rng.integers(1, 99999)), **kw))
        taken.append((x, z, math.hypot(w, d) / 2))
        log("feature %s %s at %.0f, %.0f (%.1f m)" % (kind, town, x, z, lv))
    # roads and strips: the pads keep off them (rclear does that); the strip and rail are lines too
    for t in towns.values():
        gy_ = grid_yaw(t); ys = [gy_, gy_ + math.pi / 2]
        r = t["r"]
        if t["kind"] in ("port", "surf"):
            b = find("oval", t["x"], t["z"], 0.4 * r, 1.5 * r, ys, dlmin=60, step=15)
            if b: add("oval", b, t["name"], clubrooms=True, lights=t["kind"] == "port")
        b = find("park", t["x"], t["z"], 0.0, 0.5 * r, ys, dlmin=30, step=8)
        if b: add("park", b, t["name"], memorial=t["kind"] == "port", bbq=True)
        if t["kind"] == "port":
            b = find("cemetery", t["x"], t["z"], 0.8 * r, 1.8 * r, ys, dlmin=60, step=15)
            if b: add("cemetery", b, t["name"])
        if t["kind"] == "surf":
            b = find("caravan", t["x"], t["z"], 0.3 * r, 2.0 * r, ys, dlmin=35, score=lambda x, z, hh: float(at(dl, x, z)) * 0.03, step=12)
            if b: add("caravan", b, t["name"])
    pk = towns["Port Kinsale"]
    if "seawall" in pk:
        sw = pk["seawall"]
        feats.append(dict(kind="seawall", x=sw[len(sw) // 2][0], z=sw[len(sw) // 2][1], yaw=0.0, w=0, d=0, y=2.9, town=pk["name"], seed=3,
                          pts=sw, inland=pk["inland"]))
    jet = [s_ for s_ in marine["structures"] if s_["kind"] == "jetty" and s_["town"] == "Port Kinsale"]
    if jet:
        a = jet[0]["a"]; fx, fz = jet[0]["b"][0] - a[0], jet[0]["b"][2] - a[2]; fl = math.hypot(fx, fz)
        yj = math.atan2(fx / fl, fz / fl)
        anc = (a[0], a[2])
        if "wharf" in pk:
            ax_, az_ = -pk["inland"][1], pk["inland"][0]
            ws_ = float(pk.get("works", 1.0))
            anc = (pk["wharf"][0] + ax_ * ws_ * 250 + pk["inland"][0] * 90, pk["wharf"][1] + az_ * ws_ * 250 + pk["inland"][1] * 90)
        b = find("depot", anc[0], anc[1], 0, 200, [yj, yj + math.pi / 2], dlmin=10, step=8)
        if b: add("depot", b, "Port Kinsale")
    # the water tower: the highest gentle ground near the port with a road close by (the town's pressure)
    b = find("watertower", pk["x"], pk["z"], 250, 1500, [0.0], dlmin=100, step=25,
             score=lambda x, z, hh: -float(hh.mean()) * 0.2 + (5.0 if float(at(rclear, x, z)) > 70 else 0.0) + (99 if hh.mean() > pk["y"] + 90 else 0))
    if b: add("watertower", b, "Port Kinsale")
    se = places["@se"]
    b = find("lighthouse", se["x"], se["z"], 0, 320, [0.0], dlmin=12, step=10, score=lambda x, z, hh: -float(hh.mean()) * 0.15 + float(at(dl, x, z)) * 0.03)
    if b: add("lighthouse", b, "", name="CAPE KINSALE")
    sm_ = places["@summit"]
    b = find("mast", sm_["x"], sm_["z"], 15, 260, [0.0], dlmin=100, step=10, score=lambda x, z, hh: -float(hh.mean()) * 0.1)
    if b: add("mast", b, "")
    if "strip" in extra:
        st = extra["strip"]; ux, uz = st["dir"]; ap = st["apron"]
        yaw = math.atan2(ux, uz)
        PADS["apron"] = (60, 44, 0, 0, 99, 0)
        lv = float(np.interp(0.0, [0.0], [float(st["line"]["y"][min(12, len(st["line"]["y"]) - 1)])]))
        grade(ap[0], ap[1], yaw, 60, 44, lv)
        feats.append(dict(kind="airstrip", x=round(ap[0], 2), z=round(ap[1], 2), yaw=round(yaw, 4), w=60, d=44, y=round(lv, 2), town="",
                          seed=7, a=[round(float(v), 2) for v in st["line"]["pts"][0]], b=[round(float(v), 2) for v in st["line"]["pts"][-1]],
                          ya=round(float(st["line"]["y"][0]), 2), yb=round(float(st["line"]["y"][-1]), 2), name="KINSALE"))
        taken.append((ap[0], ap[1], 40))
    if "rail" in extra:
        rl = extra["rail"]["line"]
        # level crossings: where a road crosses the tramway (a cross-buck each side, both ways)
        xings = []
        rp_ = np.asarray(rl["pts"])
        for l in lines:
            if l["kind"] in NOT_ROAD: continue
            q = np.asarray(l["pts"])
            d_ = np.hypot(q[:, None, 0] - rp_[None, ::2, 0], q[:, None, 1] - rp_[None, ::2, 1])
            i, j = np.unravel_index(np.argmin(d_), d_.shape)
            if d_[i, j] < 5.0:
                j *= 2
                t_ = rp_[min(j + 1, len(rp_) - 1)] - rp_[max(j - 1, 0)]
                xings.append([round(float(rp_[j, 0]), 2), round(float(rp_[j, 1]), 2), round(math.atan2(t_[0], t_[1]), 4), KIND[l["kind"]]["hs"]])
        feats.append(dict(kind="tramway", x=round(float(rl["pts"][0][0]), 2), z=round(float(rl["pts"][0][1]), 2), yaw=0.0, w=0, d=0, y=0.0, town="", seed=11,
                          pts=[[round(float(p[0]), 2), round(float(yy), 2), round(float(p[1]), 2)] for p, yy in zip(rl["pts"], rl["y"])],
                          trestle=[int(v) for v in rl["bridge"]], xings=xings))
    # a boat ramp beside Turtle Bay's jetty, with its pontoon and car park
    for j in marine["structures"]:
        if j["kind"] != "jetty" or j["town"] != "Turtle Bay": continue
        a = np.array([j["a"][0], j["a"][2]]); f = np.array([j["b"][0], j["b"][2]]) - a; f /= np.linalg.norm(f)
        rgt = np.array([f[1], -f[0]])
        for off in (-35, 35, -55, 55, -75, 75):
            p0 = a + rgt * off
            # down the beach to the water's edge, then back up to where the ground's 2.5 m
            sea_at = None
            for s_ in np.arange(-40, 80, 2.0):
                q = p0 + f * s_
                if not at(land, q[0], q[1]): sea_at = s_; break
            if sea_at is None: continue
            top = None
            for s_ in np.arange(sea_at, sea_at - 60, -2.0):
                q = p0 + f * s_
                if float(sample(h, [q[0]], [q[1]])[0]) >= 2.5: top = q; break
            if top is None: continue
            end = p0 + f * (sea_at + 28)
            if float(sample(h, [end[0]], [end[1]])[0]) > -1.0:
                # (0.2.109: over a reef flat: a channel dredged out through it to the deeper water, as villages do)
                for s2 in np.arange(sea_at, sea_at + 90, 2.5):
                    q = p0 + f * s2
                    i, j = int((q[1] - Z0) / 5), int((q[0] - X0) / 5)
                    if land[i, j]: continue
                    h[i - 1:i + 2, j - 1:j + 2] = np.minimum(h[i - 1:i + 2, j - 1:j + 2], -1.9)
            if any((top[0] - tx) ** 2 + (top[1] - tz) ** 2 < (30 + tr) ** 2 for tx, tz, tr in taken): continue
            marine["structures"].append({"kind": "ramp", "a": [round(float(top[0]), 2), round(float(sample(h, [top[0]], [top[1]])[0]), 2), round(float(top[1]), 2)],
                                         "b": [round(float(end[0]), 2), 0.0, round(float(end[1]), 2)], "o": {"seed": 4242, "lanes": 1, "pontoon": True, "park": True},
                                         "w": SEA_L, "town": "Turtle Bay"})
            taken.append((float(top[0] - f[0] * 20), float(top[1] - f[1] * 20), 30))
            feats.append(dict(kind="ramp_zone", x=round(float(top[0] - f[0] * 20), 2), z=round(float(top[1] - f[1] * 20), 2), yaw=0.0, w=40, d=40, y=0.0, town="Turtle Bay", seed=1))
            log("marine Turtle Bay: boat ramp %.0f m along the shore" % off)
            break
    return feats


# ------------------------------------------------------------------ 0.2.108: the towns' own plans
def _ok_run(q, h, land, river, gmax=0.16, need=8):
    """the longest stretch of a street line on dry land, off the rivers, no steeper than gmax between points"""
    ii = np.clip(((q[:, 1] - Z0) / 5).astype(int), 0, N5 - 1); jj = np.clip(((q[:, 0] - X0) / 5).astype(int), 0, N5 - 1)
    ok = land[ii, jj] & ~river[ii, jj] & (sample(h, q[:, 0], q[:, 1]) > 1.0)
    if len(q) > 1:
        g = np.abs(np.diff(sample(h, q[:, 0], q[:, 1]))) / np.maximum(np.hypot(*np.diff(q, axis=0).T), 0.1)
        ok[1:] &= g < gmax * 1.6          # (cut and fill will bring it under gmax; past this it's a cliff)
    lab_, n_ = ndimage.label(ok)
    if not n_: return None
    big = 1 + int(np.argmax(ndimage.sum(ok, lab_, range(1, n_ + 1))))
    idx = np.flatnonzero(lab_ == big)
    return q[idx[0]:idx[-1] + 1] if len(idx) >= need else None

def _from_start(q, h, land, river, need=6):
    """a street from where it starts until it first leaves the dry land (a street off another keeps its join)"""
    ii = np.clip(((q[:, 1] - Z0) / 5).astype(int), 0, N5 - 1); jj = np.clip(((q[:, 0] - X0) / 5).astype(int), 0, N5 - 1)
    ok = land[ii, jj] & ~river[ii, jj] & (sample(h, q[:, 0], q[:, 1]) > 1.0)
    n_ = int(np.argmin(np.r_[ok, False])) if not ok.all() else len(q)
    return q[:n_] if n_ >= need else None

def _trace(F, x, z, target, dx, dz, length, step=6.0, turn_max=0.5):
    """a line along the level of field F (the sea's distance, the ground's height) from (x, z), setting off along
    (dx, dz): each step along the level, then pulled back onto it"""
    pts = [(x, z)]
    d = np.array([dx, dz], float); d /= np.linalg.norm(d)
    for _ in range(int(length / step)):
        gx_ = (sample(F, [x + 2.5], [z])[0] - sample(F, [x - 2.5], [z])[0]) / 5.0
        gz_ = (sample(F, [x], [z + 2.5])[0] - sample(F, [x], [z - 2.5])[0]) / 5.0
        g = np.array([gx_, gz_]); gl = np.linalg.norm(g)
        if gl < 1e-6: break
        tang = np.array([-g[1], g[0]]) / gl
        if np.dot(tang, d) < 0: tang = -tang
        # no sharp turns: blend with the way it was going
        nd = d * (1 - turn_max) + tang * turn_max; nd /= np.linalg.norm(nd)
        x, z = x + nd[0] * step, z + nd[1] * step
        err = sample(F, [x], [z])[0] - target
        corr = -err * g / (gl * gl)
        cl = np.linalg.norm(corr)
        if cl > step * 0.5: corr *= step * 0.5 / cl
        x, z = x + corr[0], z + corr[1]
        d = nd
        pts.append((x, z))
    return np.array(pts)

def _street(kind, q, t):
    q, _ = resample(chaikin(np.asarray(q, float), 2) if len(q) > 3 else np.asarray(q, float), 6.0)
    return {"kind": kind, "pts": q, "a": t["name"], "b": ""}

def town_layout(t, lines, h, land, river):
    out = []
    k = t["kind"]
    dl = load("dl5")
    hs_ = ndimage.gaussian_filter(h, 3)
    dls = ndimage.gaussian_filter(dl, 3)
    def add(kind, q, gmax=0.16, from_start=False):
        q = np.asarray(q, float)
        q, _ = resample(q, 6.0)
        q = _from_start(q, h, land, river) if from_start else _ok_run(q, h, land, river, gmax)
        if q is not None: out.append(_street(kind, q, t))
        return q
    if k == "port" and "wharf" in t:
        # the port: the esplanade along the seawall, the main street straight up from the wharf, a grid square to the
        # shore behind (the streets getting shorter towards the edges, as a town grows out from its centre)
        wx, wz = t["wharf"]; nx_, nz_ = t["inland"]; ax_, az_ = -nz_, nx_
        P = lambda a, b: (wx + ax_ * a + nx_ * b, wz + az_ * a + nz_ * b)
        add("street", [P(a, 16) for a in np.linspace(-270, 270, 10)])
        add("mainst", [P(0, 18), P(0, 380)], from_start=True)
        for a, L in ((-95, 560), (95, 560), (-190, 520), (190, 520), (-285, 430), (285, 430), (-380, 300), (380, 300)):
            add("street", [P(a, 22), P(a, L)], from_start=True)
        for b, half in ((115, 285), (210, 380), (305, 380), (400, 340), (495, 290), (590, 200)):
            add("street", [P(a, b) for a in np.linspace(-half, half, 16)])
        t["shopfront"] = "both"
    elif k == "surf":
        # the surf town: strung out along its beach. The esplanade on the dune's back (90 m in from the sea) a kilometre
        # long, its middle the main street (shops on the land side, the surf club and the foreshore on the sea side),
        # short streets up from it, a back street, a couple of courts off that
        dl_c = float(sample(dl, [t["x"]], [t["z"]])[0])
        # the nearest point on the 90 m line
        gx_ = float(sample(dls, [t["x"] + 3], [t["z"]])[0] - sample(dls, [t["x"] - 3], [t["z"]])[0]) / 6
        gz_ = float(sample(dls, [t["x"]], [t["z"] + 3])[0] - sample(dls, [t["x"]], [t["z"] - 3])[0]) / 6
        gl = math.hypot(gx_, gz_) or 1
        sx, sz = t["x"] - gx_ / gl * (dl_c - 90), t["z"] - gz_ / gl * (dl_c - 90)
        a1 = _trace(dls, sx, sz, 90.0, -gz_, gx_, 540)
        a2 = _trace(dls, sx, sz, 90.0, gz_, -gx_, 540)
        esp = np.vstack([a2[::-1], a1[1:]])
        al = np.r_[0, np.cumsum(np.hypot(*np.diff(esp, axis=0).T))]
        mid = al[len(a2) - 1]
        m0, m1 = np.searchsorted(al, mid - 130), np.searchsorted(al, mid + 130)
        if m0 > 2: add("street", esp[:m0 + 1])
        add("mainst", esp[m0:m1 + 1])
        if m1 < len(esp) - 3: add("street", esp[m1:])
        t["shopfront"] = "land"
        # up from the esplanade: four streets, inland along the slope of the sea-distance field
        for s_ in (mid - 330, mid - 150, mid + 150, mid + 330):
            j = int(np.clip(np.searchsorted(al, s_), 1, len(esp) - 2))
            p0 = esp[j]; tt = esp[j + 1] - esp[j - 1]; tt /= np.linalg.norm(tt)
            n_in = np.array([tt[1], -tt[0]])
            if float(sample(dl, [p0[0] + n_in[0] * 20], [p0[1] + n_in[1] * 20])[0]) < 90: n_in = -n_in
            L = 230 if abs(s_ - mid) < 200 else 170
            add("street", [p0 + n_in * 3, p0 + n_in * L * 0.5 + tt * 8, p0 + n_in * L], from_start=True)
        # the back street (300 m in) and two courts off it
        bs_ = None
        try:
            p_back = _trace(dls, sx + gx_ / gl * 210, sz + gz_ / gl * 210, 300.0, -gz_, gx_, 360)
            p_back2 = _trace(dls, sx + gx_ / gl * 210, sz + gz_ / gl * 210, 300.0, gz_, -gx_, 360)
            bs_ = add("street", np.vstack([p_back2[::-1], p_back[1:]]))
        except Exception:
            pass
        if bs_ is not None:
            for j in (len(bs_) // 4, 3 * len(bs_) // 4):
                p0 = bs_[j]; tt = bs_[min(j + 1, len(bs_) - 1)] - bs_[j - 1]; tt /= np.linalg.norm(tt)
                n_in = np.array([tt[1], -tt[0]])
                if float(sample(dl, [p0[0] + n_in[0] * 20], [p0[1] + n_in[1] * 20])[0]) < float(sample(dl, [p0[0]], [p0[1]])[0]): n_in = -n_in
                add("street", [p0 + n_in * 3, p0 + n_in * 70], from_start=True)
    elif k == "bay":
        # the fishing village: the foreshore road round the bay (55 m back from the water), lanes winding up the slope
        # from it, a top road along the contour
        dl_c = float(sample(dl, [t["x"]], [t["z"]])[0])
        gx_ = float(sample(dls, [t["x"] + 3], [t["z"]])[0] - sample(dls, [t["x"] - 3], [t["z"]])[0]) / 6
        gz_ = float(sample(dls, [t["x"]], [t["z"] + 3])[0] - sample(dls, [t["x"]], [t["z"] - 3])[0]) / 6
        gl = math.hypot(gx_, gz_) or 1
        sx, sz = t["x"] - gx_ / gl * (dl_c - 55), t["z"] - gz_ / gl * (dl_c - 55)
        f1 = _trace(dls, sx, sz, 55.0, -gz_, gx_, 400, turn_max=0.35)
        f2 = _trace(dls, sx, sz, 55.0, gz_, -gx_, 400, turn_max=0.35)
        fore = add("street", np.vstack([f2[::-1], f1[1:]]))
        t["shopfront"] = "none"
        if fore is not None:
            al = np.r_[0, np.cumsum(np.hypot(*np.diff(fore, axis=0).T))]
            tops = []
            for frac in (0.2, 0.5, 0.8):
                j = int(np.clip(np.searchsorted(al, al[-1] * frac), 1, len(fore) - 2))
                p0 = fore[j]
                # up the slope, the way the ground rises (a lane bends as it climbs)
                q = [p0]; x, z = p0
                for _ in range(30):
                    gxh = float(sample(hs_, [x + 3], [z])[0] - sample(hs_, [x - 3], [z])[0]); gzh = float(sample(hs_, [x], [z + 3])[0] - sample(hs_, [x], [z - 3])[0])
                    gg = math.hypot(gxh, gzh)
                    if gg < 1e-3: break
                    # half up the hill, half across it: lanes zig up rather than straight up the fall line
                    ux, uz = gxh / gg, gzh / gg
                    cx_, cz_ = -uz, ux
                    if (len(q) // 8) % 2: cx_, cz_ = -cx_, -cz_
                    d_ = np.array([ux * 0.7 + cx_ * 0.3, uz * 0.7 + cz_ * 0.3]); d_ /= np.linalg.norm(d_)
                    x, z = x + d_[0] * 6, z + d_[1] * 6
                    q.append((x, z))
                ln_ = add("street", q, from_start=True)
                if ln_ is not None: tops.append(ln_[-1])
            if len(tops) >= 2:
                # the top road: along the contour from the middle lane's top
                ht = float(sample(hs_, [tops[1][0]], [tops[1][1]])[0]) if len(tops) > 2 else float(sample(hs_, [tops[0][0]], [tops[0][1]])[0])
                st_ = tops[len(tops) // 2]
                d0 = fore[-1] - fore[0]
                u1 = _trace(hs_, st_[0], st_[1], ht, d0[0], d0[1], 220, turn_max=0.3)
                u2 = _trace(hs_, st_[0], st_[1], ht, -d0[0], -d0[1], 220, turn_max=0.3)
                add("street", np.vstack([u2[::-1], u1[1:]]), gmax=0.14)
    elif k == "hill":
        # the hill village: houses along the roads through it (make_lots), a lane along the contour each way from the
        # crossroads, a short climb to the church
        ht = float(sample(hs_, [t["x"]], [t["z"]])[0])
        t["shopfront"] = "none"
        for d0 in ((1.0, 0.3), (-1.0, -0.3)):
            q = _trace(hs_, t["x"] + d0[0] * 30, t["z"] + d0[1] * 30, ht, d0[0], d0[1], 200, turn_max=0.3)
            add("street", q, gmax=0.12)
    return out


def stage_roads():
    h = load("h5t").astype(np.float32); land = load("land5"); river = load("river5"); rws = load("riverws5")
    towns = {t["name"]: t for t in json.load(open(os.path.join(WORK, "towns.json")))}
    h0 = h.copy()
    h20 = h.reshape(N20, 4, N20, 4).mean(axis=(1, 3)).astype(np.float64)
    riv20 = river.reshape(N20, 4, N20, 4).any(axis=(1, 3))
    rhw = ndimage.distance_transform_edt(river) * 5.0
    rhw20 = rhw.reshape(N20, 4, N20, 4).max(axis=(1, 3))
    bridge_ok = rhw20 < 75
    rwide = ndimage.binary_dilation(rhw >= 4.5, iterations=6).astype(np.float32) * river      # rivers, not creeks: bridges
    gy, gx = np.gradient(h20, 20.0)
    slope = np.hypot(gx, gy)
    block = (h20 < 1.2) & ~riv20
    block |= ~land[::4, ::4]
    # places the tracks go: the summit, the north-west point, the south-east headland, the south coast
    land20 = land[::4, ::4]
    def spot(tu, tv, rad, pick):
        u, v = grid_km(N20)
        m = (np.hypot(u - tu, v - tv) < rad) & land20 & (h20 > 3)
        sc = np.where(m, pick(h20), -1e9)
        i, j = np.unravel_index(np.argmax(sc), sc.shape)
        return {"x": X0 + (j + 0.5) * 20, "z": Z0 + (i + 0.5) * 20}
    dl20 = load("dl5")[::4, ::4]
    sl20 = ndimage.uniform_filter(slope, 5)
    # the lookout: as high as a track can get (gentle enough ground: not the needle of the peak itself)
    places = {"@summit": spot(7.0, 5.4, 9.0, lambda a: a - 3000.0 * np.maximum(sl20 - 0.34, 0)), "@nw": spot(4.4, 2.0, 1.4, lambda a: -np.abs(dl20 - 120) - 0.2 * a),
              "@se": spot(11.0, 13.6, 1.4, lambda a: -np.abs(dl20 - 90) + 0.3 * a), "@south": spot(6.0, 13.0, 1.6, lambda a: -np.abs(dl20 - 150) - 0.1 * a)}
    pen = 1.0 + 2.5 * np.exp(-np.maximum(dl20 - 40, 0) / 130.0)
    block |= dl20 < 45
    pen *= 1.0 + 1.2 * (ndimage.distance_transform_edt(~riv20) < 2.5)
    bonus = np.ones((N20, N20))
    lines = []
    for a, b, kind in ROADS:
        A_ = towns.get(a) or places[a]; B_ = towns.get(b) or places[b]
        ij = lambda p: (int((p["z"] - Z0) / 20), int((p["x"] - X0) / 20))
        si, sj = ij(A_); ti, tj = ij(B_)
        blk = block.copy(); blk[si, sj] = blk[ti, tj] = False
        blk[max(si - 3, 0):si + 4, max(sj - 3, 0):sj + 4] = False; blk[max(ti - 3, 0):ti + 4, max(tj - 3, 0):tj + 4] = False
        path = E.astar(h20, slope, blk, bridge_ok, riv20, bonus * pen, si, sj, ti, tj, 20.0, KIND[kind]["gmax"] * 0.8)
        if len(path) < 2 or path[0] != si * N20 + sj:
            log("road %s -> %s: no way found" % (a, b)); continue
        pi = np.array(path) // N20; pj = np.array(path) % N20
        bonus[ndimage.binary_dilation(np.isin(np.arange(N20 * N20).reshape(N20, N20), path), iterations=1)] = 0.75
        pts = np.column_stack([X0 + (pj + 0.5) * 20.0, Z0 + (pi + 0.5) * 20.0])
        pts, _ = resample(chaikin(pts, 3), 6.0)
        sm = ndimage.gaussian_filter1d(pts, 4.0 if kind == "main" else 2.5, axis=0, mode="nearest")
        sm[0], sm[-1] = pts[0], pts[-1]
        pts, L = resample(sm, 6.0)
        lines.append({"kind": kind, "pts": pts, "a": a, "b": b})
        log("road %s -> %s (%s): %.1f km" % (a, b, kind, L[-1] / 1000))
    # where a later road runs along one already laid (the search follows them), it joins it instead: the shared run is
    # cut out of the later one (two road skins on one strip of ground fight, and the bridges doubled up)
    from scipy.spatial import cKDTree
    kept = []
    for l in lines:
        if not kept:
            kept.append(l); continue
        tree = cKDTree(np.concatenate([k["pts"] for k in kept]))
        d, _ = tree.query(l["pts"])
        shared = d < 9.0
        # keep a few points into the shared run at each end so it meets the other road's surface
        keep = ~ndimage.binary_erosion(shared, iterations=2, border_value=0)
        lab, nb_ = ndimage.label(keep)
        for k in range(1, nb_ + 1):
            idx = np.flatnonzero(lab == k)
            if len(idx) >= 4:
                kept.append({"kind": l["kind"], "pts": l["pts"][idx[0]:idx[-1] + 1], "a": l["a"], "b": l["b"]})
    log("roads: %d stretches after joining shared runs (from %d)" % (len(kept), len(lines)))
    lines = kept
    # 0.2.108: each town laid out to its own plan (town_layout): the port's grid off its wharf and main street, the
    # surf town strung along its beachfront esplanade, the fishing village round its bay, the hill village along its
    # roads and the contour
    for t in towns.values():
        lines.extend(town_layout(t, lines, h, land, river))
    json.dump(list(towns.values()), open(os.path.join(WORK, "towns.json"), "w"), indent=1)
    # 0.2.106: the jetties, the port's marina, and the boats at them (and a road down to each jetty)
    blk0 = ((h20 < 1.2) & ~riv20) | ~land20
    def route(x0, z0, x1, z1):
        """an access road found by grade, like the main roads (a street's grade)"""
        si, sj = int((z0 - Z0) / 20), int((x0 - X0) / 20); ti, tj = int((z1 - Z0) / 20), int((x1 - X0) / 20)
        blk = blk0.copy()
        blk[max(si - 2, 0):si + 3, max(sj - 2, 0):sj + 3] = False; blk[max(ti - 2, 0):ti + 3, max(tj - 2, 0):tj + 3] = False
        path = E.astar(h20, slope, blk, bridge_ok, riv20, bonus * pen, si, sj, ti, tj, 20.0, KIND["street"]["gmax"] * 0.8)
        if len(path) < 2 or path[0] != si * N20 + sj: return None
        pi = np.array(path) // N20; pj = np.array(path) % N20
        pts = np.column_stack([X0 + (pj + 0.5) * 20.0, Z0 + (pi + 0.5) * 20.0])
        pts[0] = [x0, z0]; pts[-1] = [x1, z1]
        pts, _ = resample(chaikin(pts, 3), 6.0)
        sm = ndimage.gaussian_filter1d(pts, 2.5, axis=0, mode="nearest"); sm[0], sm[-1] = pts[0], pts[-1]
        return resample(sm, 6.0)[0]
    marine = site_marine(towns, lines, h, land, river, route)
    json.dump(marine, open(os.path.join(WORK, "marine.json"), "w"), indent=1)
    extra = site_strip_rail(towns, lines, h, land, river, route, h20, slope, riv20, land20, dl20, bridge_ok, marine)
    # levels: the ground smoothed, grade-limited; held at the towns; over a river, clear of the water
    laid = []
    for l in lines:
        p = l["pts"]; K = KIND[l["kind"]]
        g = sample(h, p[:, 0], p[:, 1])
        fix = {}
        onr = (sample(river.astype(np.float32), p[:, 0], p[:, 1], order=0) > 0.5) & (sample(rhw, p[:, 0], p[:, 1], order=0) >= 0) & (sample(rwide, p[:, 0], p[:, 1], order=0) > 0.5)
        wsr = sample(np.nan_to_num(rws, nan=-99), p[:, 0], p[:, 1], order=0)
        for i in np.flatnonzero(onr): fix[i] = (max(wsr[i], 0.1) + 3.2, "min")
        # meeting a road already laid: its level there
        for end in (0, len(p) - 1):
            for q in laid:
                d = np.hypot(q["pts"][:, 0] - p[end, 0], q["pts"][:, 1] - p[end, 1])
                m = int(np.argmin(d))
                if d[m] < 14: fix[end] = (q["y"][m], "set"); break
        y = grade_profile(g, np.hypot(*np.diff(p, axis=0).T), K["gmax"], 6 if l["kind"] != "track" else 3, fix)
        l["y"] = y; l["g"] = g; l["onr"] = onr
        laid.append(l)
    # bridges: over the river and wherever the road stands more than 11 m over the ground for 30 m or more
    bridges = []
    for l in lines:
        p, y, g = l["pts"], l["y"], l["g"]
        high = (y - g > 14.0) | l["onr"]
        lab, nb_ = ndimage.label(high)
        br = np.zeros(len(p), bool)
        for k in range(1, nb_ + 1):
            idx = np.flatnonzero(lab == k)
            if l["onr"][idx].any() or len(idx) >= 6:
                i0, i1 = idx[0], idx[-1]
                while i0 > 0 and y[i0] - g[i0] > 2.0: i0 -= 1
                while i1 < len(p) - 1 and y[i1] - g[i1] > 2.0: i1 += 1
                i0 = max(i0 - 2, 0); i1 = min(i1 + 2, len(p) - 1)
                br[i0:i1 + 1] = True
                K = KIND[l["kind"]]
                bridges.append({"hw": round(K["hs"] + 0.6, 2), "mark": K["mark"], "wild": K["wild"], "kind": l["kind"],
                                "pts": [[round(float(p[i, 0]), 2), round(float(y[i]), 2), round(float(p[i, 1]), 2)] for i in range(i0, i1 + 1)]})
        l["bridge"] = br
    log("bridges: %d" % len(bridges))
    # cut and fill: the formation at the road's level, batters 1:1 in cut, 1:2 in fill, a table drain in the cuts
    seg = []
    for l in lines:
        p, y, br = l["pts"], l["y"], l["bridge"]; hs = KIND[l["kind"]]["hs"] + 2.0
        for i in range(len(p) - 1):
            if br[i] and br[i + 1]: continue
            seg.append([p[i, 0], p[i, 1], p[i + 1, 0], p[i + 1, 1], y[i], y[i + 1], hs, hs])
    seg = np.array(seg, np.float64)
    dist, yv, hwv, sid = E.stamp(N5, N5, X0, Z0, 5.0, seg, 90.0)
    near = sid >= 0
    e = np.maximum(dist - hwv, 0)
    cut = h > yv
    hc = np.minimum(h, yv + e * 1.0 - 0.45 * np.exp(-((e - 1.2) / 0.9) ** 2))
    hf = np.maximum(h, yv - e * 0.5)
    # (no batter more than ~12 m from the natural ground: past that it'd be a wall or a bridge)
    taper = 1.0 - smoothstep(30.0, 90.0, e)
    hc = np.maximum(hc, h - 12.0 * taper - 0.5)
    hf = np.minimum(hf, h + 10.0 * taper + 0.5)
    hn = np.where(cut, hc, hf)
    hn = np.where(dist <= hwv, yv - 0.04, hn)
    hn = np.where(near & ~river, hn, h)
    # keep the river beds clear under the bridges
    h = hn.astype(np.float32)
    cutm = near & cut & (e > 0.5) & (h0 - h > 1.5) & ~(dist <= hwv)
    fillm = near & ~cut & (e > 0.5) & (h - h0 > 1.0) & ~(dist <= hwv)
    feats = site_pads(towns, lines, h, land, river, np.where(near, dist - hwv, 99.0), places, marine, extra)
    json.dump(feats, open(os.path.join(WORK, "features.json"), "w"), indent=1)
    json.dump(marine, open(os.path.join(WORK, "marine.json"), "w"), indent=1)
    save("h5g", h); save("cut5", cutm); save("fill5", fillm)
    # the road's clearance map for the plants (metres from the outer edge of the seal)
    seg2 = np.array([[q[0], q[1], q[2], q[3], 0, 0, KIND_HS[k], KIND_HS[k]] for q, k in []], np.float64) if False else None
    np.save(os.path.join(WORK, "roadclear.npy"), np.where(near, dist - hwv + 2.0, 99).astype(np.float32))
    with open(os.path.join(WORK, "roads.json"), "w") as fo:
        json.dump({"lines": [{"kind": l["kind"], "a": l["a"], "b": l["b"], "pts": np.round(l["pts"], 2).tolist(), "y": np.round(l["y"], 2).tolist(),
                              "bridge": l["bridge"].astype(int).tolist()} for l in lines], "bridges": bridges, "places": places}, fo)
    shade(h[::2, ::2], 10.0, "h5g", water=0.0)
    im = np.asarray(Image.open(os.path.join(WORK, "h5g.png"))).copy()
    im[river[::2, ::2]] = [40, 90, 200]
    im[(dist[::2, ::2] <= hwv[::2, ::2])] = [230, 230, 220]
    Image.fromarray(im).save(os.path.join(WORK, "h5g.png"))
    log("roads: %d lines, %.0f km; cut %.2f km^2, fill %.2f km^2" % (len(lines), sum(resample(l["pts"], 6.0)[1][-1] for l in lines) / 1000, cutm.sum() * 25e-6, fillm.sum() * 25e-6))

GROUND = ["pasture", "forest_floor", "cane_mud", "farm_soil", "sand", "hill_earth", "paddock_soil", "river_mud", "rough_grass", "wet_sand", "wet_mud", "mossy_rock"]
GI = {k: i for i, k in enumerate(GROUND)}
FT = {"rain": 1, "wetscl": 2, "dryscl": 3, "swamp": 4, "lowland": 6, "upland": 7, "littoral": 8}

def control(base, over, blend):
    """Terrain3D control words: base id bits 27-31, overlay 22-26, blend 14-21"""
    return ((base.astype(np.uint32) & 31) << 27) | ((over.astype(np.uint32) & 31) << 22) | ((np.clip(blend * 255, 0, 255).astype(np.uint32)) << 14)

def down10(a, how="mean"):
    a = a.reshape(N5 // 2, 2, N5 // 2, 2)
    return {"mean": a.mean(axis=(1, 3)), "max": a.max(axis=(1, 3)), "min": a.min(axis=(1, 3))}[how]

def stage_out():
    h = load("h5g").astype(np.float32); land = load("land5"); river = load("river5"); rws = load("riverws5")
    sandy = load("sandy5"); rock = load("rock5"); mud = load("mud5"); reef = load("reef5"); dl = load("dl5"); ds = load("ds5")
    cut = load("cut5"); fill = load("fill5")
    towns = json.load(open(os.path.join(WORK, "towns.json")))
    roads = json.load(open(os.path.join(WORK, "roads.json")))
    rivers = json.load(open(os.path.join(WORK, "rivers.json")))
    roadclear = np.load(os.path.join(WORK, "roadclear.npy"))
    n = N5
    u, v = grid_km(n)
    gy, gx = np.gradient(h, 5.0)
    slope = np.hypot(gx, gy)
    nz = fbm(n, [40, 120, 300], [1.0, 0.6, 0.3], SEED + 41)
    nz2 = fbm(n, [200, 600], [1.0, 0.5], SEED + 42)
    # ---- where things are
    townd = np.full((n, n), 1e9, np.float32)
    for t in towns:
        townd = np.minimum(townd, np.hypot((u - (t["x"] - X0) / 1000), (v - (t["z"] - Z0) / 1000)) * 1000 / t["r"])
    town = land & (townd < 1.0)
    # cane on the west plain's flats (gone wild): fields 150-300 m, headlands between, off the rivers and the mud
    drv = ndimage.distance_transform_edt(~river) * 5
    plain = land & (h > 1.6) & (h < 28) & (ndimage.uniform_filter(slope, 9) < 0.07) & (mud < 0.3) & (drv > 30) & ~town & (sandy < 0.2) & (u < 7.5) & (v > 6.5)
    fid = (np.floor((u * 1000 + 37) / 230).astype(int) * 7919 + np.floor((v * 1000 + 11) / 170).astype(int) * 104729) % 100
    cane = plain & (fid < 62) & (np.mod(u * 1000 + 37, 230) > 8) & (np.mod(v * 1000 + 11, 170) > 8) & (roadclear > 4)
    # mangroves: the low, wet, sheltered mud; the estuaries' banks
    estu = river & (rws < 1.5)
    near_estu = ndimage.binary_dilation(estu, iterations=30)
    mangz = ((mud > 0.4) | near_estu) & (h > -0.7) & (h < 1.5) & (sandy < 0.5) & ~(river & (rws > 0.2) & ~estu) & ~town
    mangz &= (dl < 700) | near_estu
    mangz = ndimage.binary_opening(mangz, iterations=2)
    sea = ~land
    water = sea | river
    # wet ground: swamps on the low plain, along the rivers
    wet = np.clip((6.0 - h) / 6.0, 0, 1) * land * (mud * 0.6 + np.clip(1 - drv / 120, 0, 1) * 0.8 + (h < 4) * 0.4)
    wet = np.clip(ndimage.gaussian_filter(wet, 4) + nz * 0.15, 0, 1)
    # open country: grassy ridges in the lee (west), the cliff tops, round the towns, the cuttings
    lee = np.clip((6.8 - u) / 3.0, 0, 1) * np.clip((h - 40) / 200, 0, 1) * np.clip(1 - (h - 500) / 200, 0, 1)
    ridge = np.clip((h - ndimage.uniform_filter(h, 60)) / 40, 0, 1)
    grassy = np.clip(lee * (0.4 + ridge) + nz2 * 0.35 - 0.25, 0, 1)
    canopy = np.clip(1.0 - grassy * 1.2, 0, 1) * land
    canopy *= np.clip(1 - sandy * smoothstep(0, 90, dl) * 0 - sandy * (dl < 60), 0, 1)
    canopy *= np.clip((slope - 1.6) / -0.6, 0, 1) * 0.6 + 0.4            # thin on the bluffs
    canopy *= ~town * 1.0
    canopy *= ~cane * 1.0
    canopy = np.where(townd < 1.35, canopy * smoothstep(1.0, 1.35, townd), canopy)
    canopy = np.where(town, np.clip(0.1 + nz * 0.25, 0, 0.3), canopy)
    canopy = np.where(mangz | water, 0, canopy)
    canopy = np.clip(canopy + nz * 0.12, 0, 1)
    # the tops: stunted, windswept and rocky over ~880 m; clearings at the lookouts the tracks run out to
    canopy *= 1.0 - 0.6 * smoothstep(860, 960, h)
    for pl in roads["places"].values():
        dpl = np.hypot(u * 1000 - (pl["x"] - X0), v * 1000 - (pl["z"] - Z0))
        canopy *= smoothstep(35, 70, dpl)
    beach = land & (sandy > 0.4) & (dl < 160) & (dl > 30)
    bare_sand = land & (sandy > 0.4) & (dl <= 34)              # the beach itself: nothing grows (counted as water)
    # forest types: lowland rainforest (palms, figs, vines) below 350 m, upland above, littoral behind the beaches,
    # paperbark swamp on the wet flats, open woodland on the lee ridges
    ft = np.full((n, n), FT["lowland"], np.uint8)
    ft[h > 380 + nz2 * 80] = FT["upland"]
    ft[(grassy > 0.15) & (h > 30)] = FT["dryscl"]
    ft[(wet > 0.55) & (h < 8)] = FT["swamp"]
    ft[land & (dl < 260) & (sandy > 0.3)] = FT["littoral"]
    # ---- the ground
    base = np.full((n, n), GI["forest_floor"], np.uint8); over = np.full((n, n), GI["hill_earth"], np.uint8)
    bl = np.clip((slope - 0.45) / 0.5, 0, 1) + np.clip(nz * 0.3, 0, 0.3)
    openg = grassy > 0.3
    base[openg] = GI["rough_grass"]; over[openg] = GI["hill_earth"]
    st = slope > 0.95
    base[st] = GI["hill_earth"]; over[st] = GI["mossy_rock"]; bl = np.where(st, np.clip((slope - 0.95) / 0.5, 0, 1), bl)
    rk = land & (rock > 0.5) & (dl < 60)
    base[rk] = GI["mossy_rock"]; over[rk] = GI["hill_earth"]; bl = np.where(rk, 0.2 * (nz > 0.3), bl)
    # sand: wet below 1 m, dry above; grass coming in on the dunes
    bs = land & (sandy > 0.4) & (dl < 180)
    base[bs] = GI["sand"]; over[bs] = GI["rough_grass"]; bl = np.where(bs, smoothstep(55, 120, dl) * 0.8 + (nz > 0.4) * 0.2 * (dl > 40), bl)
    ws_ = land & (sandy > 0.4) & (h < 1.1)
    base[ws_] = GI["wet_sand"]; over[ws_] = GI["sand"]; bl = np.where(ws_, smoothstep(0.7, 1.1, h), bl)
    m_ = mangz | (land & (mud > 0.5) & (h < 2.0))
    base[m_] = GI["wet_mud"]; over[m_] = GI["river_mud"]; bl = np.where(m_, np.clip(nz + 0.3, 0, 1), bl)
    # river banks: mud with grass (the plants read 7 / 8 as riverside)
    rb = land & ~river & (drv < 14) & ~m_
    base[rb] = GI["river_mud"]; over[rb] = GI["rough_grass"]; bl = np.where(rb, smoothstep(3, 14, drv), bl)
    base[river] = GI["river_mud"]; over[river] = GI["wet_mud"]; bl = np.where(river, 0.5, bl)
    # cane, towns, the road cuttings and fills
    base[cane] = GI["cane_mud"]; over[cane] = GI["farm_soil"]; bl = np.where(cane, 0.25, bl)
    town_edge = land & (townd < 1.4) & ~town & ~river & (slope < 0.6)
    base[town_edge] = GI["rough_grass"]; over[town_edge] = GI["forest_floor"]; bl = np.where(town_edge, smoothstep(1.0, 1.4, townd) * 0.9 + nz * 0.1, bl)
    base[town] = GI["rough_grass"]; over[town] = GI["paddock_soil"]; bl = np.where(town, np.clip(0.15 + nz * 0.35, 0, 0.5), bl)
    base[cut] = GI["hill_earth"]; over[cut] = GI["mossy_rock"]; bl = np.where(cut, np.clip(slope - 0.6, 0, 1) * 0.7, bl)
    base[fill] = GI["rough_grass"]; over[fill] = GI["hill_earth"]; bl = np.where(fill, 0.35, bl)
    sh = roadclear < 0.8
    base[sh & land] = GI["paddock_soil"]; over[sh & land] = GI["hill_earth"]; bl = np.where(sh & land, 0.3, bl)
    # the sea floor
    sf = sea.copy()
    base[sf] = GI["sand"]; over[sf] = GI["wet_sand"]; bl = np.where(sf, np.clip(-h / 6, 0, 1), bl)
    rf = sea & ((reef > 0.25) | ((rock > 0.5) & (ds < 70)))
    base[rf] = GI["mossy_rock"]; over[rf] = GI["sand"]; bl = np.where(rf, np.clip(0.6 - reef + nz * 0.4, 0, 1), bl)
    mf = sea & (mud > 0.5)
    base[mf] = GI["wet_mud"]; over[mf] = GI["sand"]; bl = np.where(mf, smoothstep(200, 900, ds), bl)
    # 0.2.107: the features' ground: mown grass on the oval, the park, the cemetery and the caravan park; packed earth
    # at the depot, the airstrip's apron, the tower and the mast
    fp = os.path.join(WORK, "features.json")
    for f_ in (json.load(open(fp)) if os.path.exists(fp) else []):
        if f_["kind"] in ("tramway", "ramp_zone"): continue
        c_, s_ = math.cos(f_["yaw"]), math.sin(f_["yaw"])
        R = math.hypot(f_["w"], f_["d"]) / 2 + 2
        i0, i1 = int((f_["z"] - R - Z0) / 5), int((f_["z"] + R - Z0) / 5) + 1; j0, j1 = int((f_["x"] - R - X0) / 5), int((f_["x"] + R - X0) / 5) + 1
        zz, xx = np.mgrid[i0:i1, j0:j1]
        X = X0 + (xx + 0.5) * 5 - f_["x"]; Z = Z0 + (zz + 0.5) * 5 - f_["z"]
        lx = X * c_ - Z * s_; lz = X * s_ + Z * c_
        m = (np.abs(lx) <= f_["w"] / 2) & (np.abs(lz) <= f_["d"] / 2) & land[i0:i1, j0:j1]
        g = GI["pasture"] if f_["kind"] in ("oval", "park", "cemetery", "caravan") else GI["paddock_soil"]
        base[i0:i1, j0:j1][m] = g; over[i0:i1, j0:j1][m] = GI["rough_grass"] if g == GI["pasture"] else GI["farm_soil"]
        bl[i0:i1, j0:j1][m] = 0.08 if f_["kind"] == "oval" else 0.3
    ctl = control(base, over, bl)
    # ---- write the terrain: heights (1/64 m), controls; region dumps for the fog and occluder bakes
    hq = (np.round(h * 64) / 64).astype(np.float32)
    raw = hq.tobytes()
    with open(os.path.join(OUT, "height.bin.gz"), "wb") as f: f.write(gzip.compress(raw, 9))
    with open(os.path.join(OUT, "control.bin.gz"), "wb") as f: f.write(gzip.compress(ctl.astype(np.uint32).tobytes(), 9))
    td = os.path.join(WORK, "td"); os.makedirs(td, exist_ok=True)
    for rz in (-2, -1, 0):
        for rx in (-2, -1, 0):
            oz, ox = (rz + 2) * 1024, (rx + 2) * 1024
            hq[oz:oz + 1024, ox:ox + 1024].tofile(os.path.join(td, "%d_%d_h.bin" % (rx, rz)))
            ctl[oz:oz + 1024, ox:ox + 1024].astype(np.uint32).tofile(os.path.join(td, "%d_%d_c.bin" % (rx, rz)))
    log("out: height %.1f MB, control %.1f MB" % (os.path.getsize(os.path.join(OUT, "height.bin.gz")) / 1e6, os.path.getsize(os.path.join(OUT, "control.bin.gz")) / 1e6))
    # ---- plant maps, 10 m from (X0, Z0)
    # (town at half: the game clears everything where it's over 0.55, the Tweed's yards being drawn on their own; the
    # island's towns keep their gardens, mangoes and palms)
    m1 = np.dstack([down10(canopy), down10(beach.astype(np.float32)), down10(town.astype(np.float32)) * 0.5, down10(wet)])
    shortg = np.clip(town * 0.8 + (roadclear < 3) * 0.5, 0, 1)
    ftm = ft.reshape(n // 2, 2, n // 2, 2)[:, 0, :, 0]
    m2 = np.dstack([down10(shortg.astype(np.float32)), down10(cane.astype(np.float32)), down10((water | bare_sand).astype(np.float32)), ftm / 255.0 * 20])
    Image.fromarray((np.clip(m1, 0, 1) * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, "vegmask.png"))
    Image.fromarray(np.clip(np.dstack([m2[..., :3] * 255, ftm * 20]), 0, 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, "vegmask2.png"))
    # mangroves: r in them, g metres to open water / 63, b metres in from the landward edge / 63
    mg10 = down10(mangz.astype(np.float32)) > 0.5
    openw = down10((water & ~mangz).astype(np.float32)) > 0.5
    dw = ndimage.distance_transform_edt(~openw) * 10
    de = ndimage.distance_transform_edt(mg10) * 10
    Image.fromarray(np.dstack([mg10 * 255, np.clip(dw / 63, 0, 1) * 255, np.clip(de / 63, 0, 1) * 255]).astype(np.uint8), "RGB").save(os.path.join(OUT, "mangrove.png"))
    # road clearance, 5 m: (m + 10) x 10
    Image.fromarray(np.clip((roadclear + 10) * 10, 0, 255).astype(np.uint8), "L").save(os.path.join(OUT, "roadmask.png"))
    # the sea (sea_depth.png, 10 m): r sqrt(m from land / 4000), g depth (sqrt(m / 60)), b shore kind (sand 1, rock .5,
    # mud .25), a how open to the swell (the trade winds' from the east-south-east, a little from the north-east)
    kindm = np.clip(sandy * 1.0 + rock * 0.5 + mud * 0.25, 0, 1)
    d10 = down10(ds); dep10 = np.clip(-down10(h), 0, 60)
    land20 = land[::4, ::4]
    ex = np.maximum(exposure(land20, 110, 9), 0.6 * exposure(land20, 60, 9))
    ex = np.clip(ndimage.zoom(ndimage.gaussian_filter(ex, 14), 2, order=1), 0, 1)
    st_ = np.dstack([np.sqrt(np.clip(d10 / 4000, 0, 1)), np.sqrt(dep10 / 60), down10(kindm), ex])
    Image.fromarray((np.clip(st_, 0, 1) * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, "sea_depth.png"))
    # sea_dist.png in the Tweed map's form: RG 16-bit sqrt(m out to sea / 4000), B m inland; 10 m from (X0, Z0)
    v16 = np.round(np.sqrt(np.clip(down10(ds), 0, 4000) / 4000.0) * 65535.0).astype(np.uint32)
    enc = np.dstack([(v16 >> 8), (v16 & 255), np.clip(np.round(down10(dl)), 0, 255)]).astype(np.uint8)
    Image.fromarray(enc, "RGB").save(os.path.join(OUT, "sea_dist.png"))
    log("out: plant maps, mangroves %.2f km^2, cane %.2f km^2" % (mangz.sum() * 25e-6, cane.sum() * 25e-6))
    # ---- roads in the game's lines.bin form (tiles of 1024 m from (-8960, -16960))
    RX0, RZ0 = -8960.0, -16960.0
    tiles = {}
    for l in roads["lines"]:
        K = KIND[l["kind"]]
        p = np.array(l["pts"]); br = np.array(l["bridge"], bool)
        # pieces between bridges
        runs = []
        cur = []
        for i in range(len(p)):
            if br[i]:
                if len(cur) > 1: runs.append(cur)
                cur = []
            else: cur.append(i)
        if len(cur) > 1: runs.append(cur)
        for run in runs:
            q = p[run]
            al = np.r_[0, np.cumsum(np.hypot(*np.diff(q, axis=0).T))]
            # curve flag: turning more than 1 in 150 m
            hd = np.unwrap(np.arctan2(np.gradient(q[:, 1]), np.gradient(q[:, 0])))
            curv = np.abs(np.gradient(hd)) / 6.0
            cf = (ndimage.maximum_filter1d(curv, 9) > 1 / 150.0).astype(np.float32)
            ef = np.clip(1 - np.minimum(al, al[-1] - al) / 25.0, 0, 1) * (l["kind"] == "street" or True)
            # cut into tiles by where each point lies, one point of overlap
            key = [(int(math.floor((x - RX0) / 1024)), int(math.floor((z - RZ0) / 1024))) for x, z in q]
            s0 = 0
            for i in range(1, len(q) + 1):
                if i == len(q) or key[i] != key[s0]:
                    e_ = min(i + 1, len(q))
                    if e_ - s0 >= 2:
                        pts = np.column_stack([q[s0:e_, 0], q[s0:e_, 1], al[s0:e_], ef[s0:e_] * 0.0, cf[s0:e_]]).astype(np.float32)
                        tiles.setdefault(key[s0], []).append((K["hs"], K["surf"], K["mark"], K["wild"], pts))
                    s0 = i
    with open(os.path.join(OUT, "lines.bin"), "wb") as f:
        f.write(struct.pack("<I", len(tiles)))
        for (tx, tz), pcs in tiles.items():
            f.write(struct.pack("<iiI", tx, tz, len(pcs)))
            for hs, sf, mk, wl, pts in pcs:
                f.write(struct.pack("<ffffI", hs, sf, mk, wl, len(pts)))
                f.write(pts.tobytes())
    json.dump({"bridges": [b for b in roads["bridges"] if b.get("kind") != "rail"]}, open(os.path.join(OUT, "bridges.json"), "w"))
    # the bandits' road graph: main roads and tracks, joined where their ends meet
    nodes = []
    def node(x, z):
        for i, (a, b) in enumerate(nodes):
            if (a - x) ** 2 + (b - z) ** 2 < 40 ** 2: return i
        nodes.append((x, z)); return len(nodes) - 1
    edges = []
    # the main roads and tracks, cut where another one's end joins them partway along (so it's a junction)
    segs = [(np.array(l["pts"]), np.array(l["y"]), l["kind"]) for l in roads["lines"] if l["kind"] not in ("street", "mainst") and l["kind"] not in NOT_ROAD]
    ends = [q[0][0] for q in segs] + [q[0][-1] for q in segs]
    pieces = []
    for p, y, kind in segs:
        cuts = set()
        for e in ends:
            d = np.hypot(p[:, 0] - e[0], p[:, 1] - e[1])
            k = int(np.argmin(d))
            if d[k] < 25 and 3 < k < len(p) - 4: cuts.add(k)
        bounds = [0] + sorted(cuts) + [len(p) - 1]
        for i0, i1 in zip(bounds[:-1], bounds[1:]):
            if i1 - i0 >= 2: pieces.append((p[i0:i1 + 1], y[i0:i1 + 1], kind))
    for p, y, kind in pieces:
        a = node(*p[0]); b = node(*p[-1])
        if a == b: continue
        q = [[round(float(p[i, 0]), 2), round(float(y[i]) + 0.1, 2), round(float(p[i, 1]), 2)] for i in list(range(0, len(p) - 1, 2)) + [len(p) - 1]]
        edges.append({"cls": "secondary" if kind == "main" else "track", "ow": False, "a": a, "b": b, "pts": q})
    json.dump({"edges": edges}, open(os.path.join(OUT, "patrol_graph.json"), "w"))
    # rivers: the water ribbons (x, z, level, half-width)
    json.dump(rivers, open(os.path.join(OUT, "rivers.json"), "w"))

    log("out: %d road tiles, %d bridges, %d rivers" % (len(tiles), len(roads["bridges"]), len(rivers)))
    make_rocks(h, land, river, rock, slope, dl, ds, cut, roadclear)
    make_coral(h, land, ds)
    lots = make_lots(towns, roads, h, land, river, slope)
    json.dump(make_roadfurn(towns, roads, h, land, river, lots), open(os.path.join(OUT, "roadfurn.json"), "w"))
    shutil.copy(os.path.join(WORK, "features.json"), os.path.join(OUT, "features.json"))
    shutil.copy(os.path.join(WORK, "marine.json"), os.path.join(OUT, "marine.json"))
    spawn = towns[0]
    json.dump({"name": "Kinsale Island", "x0": X0, "z0": Z0, "size": SIZE, "towns": towns, "places": roads["places"],
               "spawn": [spawn["x"], spawn["z"]], "seed": SEED}, open(os.path.join(OUT, "world.json"), "w"), indent=1)
    json.dump({"lots": lots, "towns": [{"name": t["name"], "x": t["x"], "z": t["z"]} for t in towns], "ver": "tropic1"},
              open(os.path.join(OUT, "buildings.json"), "w"))
    log("out: %d lots" % len(lots))
    make_map(h, land, river, roads, towns, cane, mangz, canopy)

def make_coral(h, land, ds):
    """0.2.109: bommies: coral heads standing up off the bottom, in the lagoons and moats behind the reef flats, along
    the reef's front slope, and scattered over the clear sandy floor of the sheltered bays; big round ones (porites),
    tables, clumps of branching coral; their tops a metre or two under the surface (the odd one awash at low tide).
    coral.bin: n, then per head x, z, y (the bottom), size, yaw, kind (0 round, 1 table, 2 branching), top, as float32"""
    reefw = load("reefw5"); clear = load("clear5"); reef = load("reef5")
    rng = np.random.default_rng(SEED + 131)
    depth = SEA_L - h
    zone_lagoon = (depth > 1.2) & (depth < 6.0) & (ds > 15) & (ds < reefw * 0.75) & (reefw > 180)
    zone_front = (depth > 2.0) & (depth < 14.0) & (ds > reefw) & (ds < reefw + 90) & (reefw > 40)
    zone_bay = (depth > 1.5) & (depth < 9.0) & (ds > 30) & (ds < 700) & (clear > 0.85) & (reef < 0.1)
    out = []
    for zone, dens, sz in ((zone_lagoon, 1 / 900.0, (1.5, 6.5)), (zone_front, 1 / 500.0, (1.2, 4.5)), (zone_bay, 1 / 15000.0, (1.0, 5.0))):
        ii, jj = np.nonzero(zone & ~land)
        if not len(ii): continue
        k = rng.random(len(ii)) < dens * 25.0
        for i, j in zip(ii[k], jj[k]):
            x = X0 + (j + rng.random()) * 5; z = Z0 + (i + rng.random()) * 5
            y = float(h[i, j]); d_ = SEA_L - y
            size = float(rng.uniform(*sz))
            kind = int(rng.choice([0, 0, 1, 2]))
            # the top: a metre or two under (a few at the surface at low tide), never above it
            top = min(SEA_L - rng.uniform(0.3, 2.2) if rng.random() < 0.85 else SEA_L - 0.15, y + size * (0.9 if kind == 0 else 0.6))
            top = max(top, y + 0.4)
            out.append((x, z, y, size, float(rng.uniform(0, 2 * math.pi)), kind, top))
    arr = np.array(out, np.float32).ravel()
    with open(os.path.join(OUT, "coral.bin"), "wb") as f:
        f.write(struct.pack("<I", len(out)))
        f.write(arr.tobytes())
    log("coral: %d bommies" % len(out))

def make_rocks(h, land, river, rock, slope, dl, ds, cut, roadclear):
    """boulders: heaped on the rocky points and their platforms (some awash), on the cliff faces and the outcrops up
    high, choking the steep creeks, scattered on the slopes. rocks.bin: n, then per rock x, z, y (the ground), size,
    yaw, kind (0-3), as float32"""
    rng = np.random.default_rng(SEED + 61)
    n = N5
    gy_ = np.gradient(ndimage.uniform_filter(h, 5), 5.0)
    out = []
    def add(mask, p, smin, smax, sink):
        ii, jj = np.nonzero(mask & (rng.random(mask.shape) < p))
        k = len(ii)
        x = X0 + (jj + rng.random(k)) * 5.0; z = Z0 + (ii + rng.random(k)) * 5.0
        y = h[ii, jj]
        sz = smin * (smax / smin) ** (rng.random(k) ** 1.6)
        out.append(np.column_stack([x, z, y - sz * sink, sz, rng.random(k) * 6.283, rng.integers(0, 4, k)]).astype(np.float32))
        return k
    clear = roadclear > 3.0
    a = add(((rock > 0.5) & (dl < 45) & land | (rock > 0.5) & ~land & (ds < 55) & (h > -3.0)) & clear, 0.32, 0.7, 4.2, 0.35)
    b = add(land & (slope > 1.05) & clear, 0.035, 1.2, 4.5, 0.4)
    c = add(land & (slope > 0.8) & (h > 220) & clear, 0.02, 0.8, 3.2, 0.4)
    rg = np.hypot(*np.gradient(ndimage.uniform_filter(np.nan_to_num(h), 3), 5.0))
    d = add(river & (rg > 0.05), 0.22, 0.4, 1.8, 0.45)
    e = add(land & (slope > 0.45) & (slope < 0.8) & clear & ~cut, 0.006, 0.35, 1.2, 0.3)
    allr = np.concatenate(out)
    with open(os.path.join(OUT, "rocks.bin"), "wb") as f:
        f.write(struct.pack("<I", len(allr)))
        f.write(allr.tobytes())
    log("rocks: %d (points %d, cliffs %d, tops %d, creeks %d, slopes %d)" % (len(allr), a, b, c, d, e))

# 0.2.106: the island's houses: FNQ high-sets on tall stumps with wrap-round verandahs, pole houses, besser-block
# 70s houses, built-in high-sets, beach shacks near the water; a few of the old Queenslanders and brick ones still
HOUSE_MIX = {
    "port": [("qlder", "tropic", 11, 11, 30), ("besser", "", 12, 11, 16), ("highset", "", 11, 12, 12), ("qlder", "", 10, 10, 12),
             ("cottage", "", 8, 10, 10), ("pole", "", 9, 10, 8), ("brick", "", 12, 13, 6), ("two_storey", "", 11, 11, 6)],
    "surf": [("qlder", "tropic", 11, 11, 28), ("besser", "", 12, 11, 18), ("highset", "", 11, 12, 14), ("pole", "", 9, 10, 14),
             ("cottage", "", 8, 10, 14), ("qlder", "", 10, 10, 8), ("two_storey", "", 11, 11, 4)],
    "bay": [("qlder", "tropic", 11, 11, 30), ("cottage", "", 8, 10, 20), ("pole", "", 9, 10, 16), ("besser", "", 12, 11, 14),
            ("qlder", "", 10, 10, 14), ("highset", "", 11, 12, 6)],
    "hill": [("pole", "", 9, 10, 28), ("qlder", "tropic", 11, 11, 26), ("qlder", "", 10, 10, 24), ("cottage", "", 8, 10, 14), ("besser", "", 12, 11, 8)]}
HOUSE_KIND = {"besser": ("brick", "besser"), "highset": ("two_storey", "highset"), "pole": ("cottage", "pole")}

def island_house(tkind, dl_here, r):
    """a house for a lot in this kind of town; within ~140 m of the water, often a beach shack"""
    if tkind != "hill" and dl_here < 140 and r < 0.35:
        return "cottage", 8, 10, "shack"
    r = (r - 0.35) / 0.65 if (tkind != "hill" and dl_here < 140) else r
    mix = HOUSE_MIX[tkind]
    tot = sum(m[4] for m in mix); acc = 0.0
    for k, sub, w, d, wt in mix:
        acc += wt / tot
        if r < acc: break
    if k in HOUSE_KIND: k, sub = HOUSE_KIND[k]
    return k, w, d, sub

# 0.2.107: the roads' furniture: power poles and their wires (with a street light on every other one in town), town
# signs and speed signs where the roads come in, curve warnings and chevrons on the bends, guard rail on the high fills
def make_roadfurn(towns, roads, h, land, river, lots):
    rivd = ndimage.distance_transform_edt(~river) * 5.0
    H = lambda x, z: float(sample(h, [x], [z])[0])
    def at(a, x, z): return a[int(np.clip((z - Z0) / 5, 0, N5 - 1)), int(np.clip((x - X0) / 5, 0, N5 - 1))]
    feats = json.load(open(os.path.join(WORK, "features.json")))
    marine = json.load(open(os.path.join(WORK, "marine.json")))
    keep_off = [(l[1], l[2], max(l[4], l[5]) * 0.55 + 0.8) for l in lots]
    keep_off += [(f_["x"], f_["z"], math.hypot(f_["w"], f_["d"]) / 2) for f_ in feats if f_["kind"] not in ("tramway",)]
    for s_ in marine["structures"]: keep_off.append((s_["a"][0], s_["a"][2], 8.0))
    ko = np.array(keep_off) if keep_off else np.zeros((0, 3))
    from scipy.spatial import cKDTree
    kt = cKDTree(ko[:, :2])
    RP_ = np.concatenate([np.asarray(l["pts"]) for l in roads["lines"]]); RH_ = np.concatenate([[KIND[l["kind"]]["hs"]] * len(l["pts"]) for l in roads["lines"]])
    rkt = cKDTree(RP_)
    def off_roads(x, z, m=0.8):
        idx = rkt.query_ball_point([x, z], 25.0)
        return not idx or float((np.hypot(RP_[idx, 0] - x, RP_[idx, 1] - z) - RH_[idx]).min()) > m
    def clear(x, z, r=0.6):
        if not off_roads(x, z): return False
        for i in kt.query_ball_point([x, z], 40.0):
            if (ko[i, 0] - x) ** 2 + (ko[i, 1] - z) ** 2 < (ko[i, 2] + r) ** 2: return False
        return True
    def townd(x, z):
        return min(math.hypot(x - t["x"], z - t["z"]) / t["r"] for t in towns)
    poles, runs, signs, rails = [], [], [], []
    OFF = {"main": 4.6, "street": 1.9, "track": 2.6, "mainst": 1.1}
    GAP = {"main": 58.0, "street": 38.0, "track": 66.0, "mainst": 30.0}
    lt = roads["lines"]
    feats_by = {f_["kind"]: f_ for f_ in feats}
    for l in lt:
        kind = l["kind"]
        if kind not in OFF: continue
        p = np.array(l["pts"]); y = np.array(l["y"]); br = np.array(l["bridge"]) if "bridge" in l else np.zeros(len(p))
        if len(p) < 3: continue
        hs = KIND[kind]["hs"]
        # tracks carry power only up to the mast and out to the lighthouse
        if kind == "track":
            end = p[-1]
            if not any(math.hypot(end[0] - f_["x"], end[1] - f_["z"]) < 450 for f_ in feats if f_["kind"] in ("mast", "lighthouse")): continue
        al = np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]
        tan = np.gradient(p, axis=0); tan /= np.maximum(np.linalg.norm(tan, axis=1, keepdims=True), 1e-6)
        # ---- poles: down the left side, a run broken at bridges, water and anything in the way
        run0 = len(poles); s_ = 3.0; nb = 0
        while s_ < al[-1] - 2:
            k = int(np.searchsorted(al, s_)); k = min(k, len(p) - 1)
            t_ = tan[k]; n_ = np.array([t_[1], -t_[0]])
            q = p[k] + n_ * (hs + OFF[kind])
            ok = (not br[max(k - 3, 0):k + 4].any()) and at(land, *q) and at(rivd, *q) > 8 and H(*q) > 0.6 and clear(*q)
            if not ok:
                # try a little on, then give up on this span
                moved = False
                for d_ in (6.0, 12.0, 18.0):
                    k2 = min(int(np.searchsorted(al, s_ + d_)), len(p) - 1); q2 = p[k2] + np.array([tan[k2][1], -tan[k2][0]]) * (hs + OFF[kind])
                    if not br[max(k2 - 3, 0):k2 + 4].any() and at(land, *q2) and at(rivd, *q2) > 8 and H(*q2) > 0.6 and clear(*q2):
                        q, k, s_, moved = q2, k2, s_ + d_, True; break
                if not moved:
                    if len(poles) - run0 >= 2: runs.append([run0, len(poles) - 1])
                    run0 = len(poles); s_ += GAP[kind]; continue
            lamp = 1 if (townd(*q) < 1.1 and kind != "track" and (len(poles) - run0) % 2 == 0) else 0
            poles.append([round(float(q[0]), 2), round(float(q[1]), 2), round(math.atan2(t_[0], t_[1]), 3), lamp])
            s_ += GAP[kind]
        if len(poles) - run0 >= 2: runs.append([run0, len(poles) - 1])
        if kind in ("street", "mainst"): continue
        # ---- the bends: warning signs before them, chevrons round the outside of the tight ones
        W = 5
        hd = np.unwrap(np.arctan2(tan[:, 1], tan[:, 0]))
        curv = np.zeros(len(p))
        curv[W:-W] = (hd[2 * W:] - hd[:-2 * W]) / np.maximum(al[2 * W:] - al[:-2 * W], 1)
        R = 1.0 / np.maximum(np.abs(curv), 1e-5)
        tight = R < (160.0 if kind == "main" else 70.0)
        lab_, nl_ = ndimage.label(tight)
        for c in range(1, nl_ + 1):
            idx = np.flatnonzero(lab_ == c)
            if al[idx[-1]] - al[idx[0]] < 12: continue
            if br[idx].any(): continue
            rmin = float(R[idx].min()); turn = float(np.sign(curv[idx][np.argmin(R[idx])]))
            spd = int(min(max(round(math.sqrt(25.4 * rmin) / 5) * 5, 15), 85))
            if townd(*p[idx[0]]) < 1.2: continue
            for dirn in (1, -1):
                # the warning: 70 m before the bend for traffic going this way, on its left
                s0 = al[idx[0]] - 70 if dirn == 1 else al[idx[-1]] + 70
                if s0 < 5 or s0 > al[-1] - 5: continue
                k = min(int(np.searchsorted(al, s0)), len(p) - 1)
                t_ = tan[k] * dirn; lft = np.array([t_[1], -t_[0]])
                q = p[k] + lft * (hs + 1.6)
                # turning right for this traffic when heading grows (z south) ... worked out from the bend's sign
                right = (turn * dirn) > 0
                if at(land, *q) and clear(*q):
                    signs.append(["curve", round(float(q[0]), 2), round(float(q[1]), 2), round(math.atan2(-t_[0], -t_[1]), 3), ("R" if right else "L") + str(spd)])
            if rmin < (95 if kind == "main" else 45):
                for k in idx[::3]:
                    t_ = tan[k]
                    outside = np.array([t_[1], -t_[0]]) * (1 if curv[k] > 0 else -1)      # away from the bend's centre (a right-hand bend's outside is on the left)
                    q = p[k] + outside * (hs + 1.3)
                    if not (at(land, *q) and clear(*q)): continue
                    right_fwd = curv[k] > 0
                    signs.append(["chevron", round(float(q[0]), 2), round(float(q[1]), 2), round(math.atan2(-t_[0], -t_[1]), 3), "R" if right_fwd else "L"])
                    signs.append(["chevron", round(float(q[0]), 2), round(float(q[1]), 2), round(math.atan2(t_[0], t_[1]), 3), "L" if right_fwd else "R"])
        # ---- guard rail: where the fill drops away more than 2.5 m beside the road (and the bridges' approaches)
        for side in (1, -1):
            drop = np.zeros(len(p), bool)
            for k in range(len(p)):
                n_ = np.array([tan[k][1], -tan[k][0]]) * side
                q = p[k] + n_ * (hs + 8.0)
                q2 = p[k] + n_ * (hs + 15.0)
                drop[k] = (y[k] - H(*q) > 3.5) or (y[k] - H(*q2) > 6.5) or bool(br[k])
            ext = ndimage.binary_dilation(drop, iterations=2)
            lab_, nl_ = ndimage.label(ext)
            for c in range(1, nl_ + 1):
                idx = np.flatnonzero(lab_ == c)
                seg = [k for k in idx if not br[k]]
                if len(seg) < 4: continue
                # split where it would cross a bridge
                pieces_ = np.split(np.array(seg), np.flatnonzero(np.diff(seg) > 1) + 1)
                for pc in pieces_:
                    if len(pc) < 3: continue
                    pts = []
                    for k in pc:
                        n_ = np.array([tan[k][1], -tan[k][0]]) * side
                        q = p[k] + n_ * (hs + 0.8)
                        pts.append([round(float(q[0]), 2), round(float(y[k]), 2), round(float(q[1]), 2)])
                    rails.append(pts)
    # ---- town and speed signs where the main roads come into each town
    for t in towns:
        for l in lt:
            if l["kind"] != "main": continue
            p = np.array(l["pts"])
            d_ = np.hypot(p[:, 0] - t["x"], p[:, 1] - t["z"]) / t["r"]
            tan = np.gradient(p, axis=0); tan /= np.maximum(np.linalg.norm(tan, axis=1, keepdims=True), 1e-6)
            for k in range(1, len(p)):
                for thr, kind_, txt in ((1.25, "town", t["name"].upper()), (1.08, "speed", "50")):
                    if (d_[k - 1] - thr) * (d_[k] - thr) < 0:
                        inward = 1 if d_[k] < d_[k - 1] else -1
                        t_ = tan[k] * inward; lft = np.array([t_[1], -t_[0]])
                        q = p[k] + lft * (KIND["main"]["hs"] + 2.2)
                        if at(land, *q): signs.append([kind_, round(float(q[0]), 2), round(float(q[1]), 2), round(math.atan2(-t_[0], -t_[1]), 3), txt])
                        if kind_ == "speed":
                            # and the way out: back to 100 for the traffic leaving, on its left
                            q = p[k] - lft * (KIND["main"]["hs"] + 2.2)
                            if at(land, *q): signs.append(["speed", round(float(q[0]), 2), round(float(q[1]), 2), round(math.atan2(t_[0], t_[1]), 3), "100"])
    log("road furniture: %d poles in %d runs, %d signs, %d guard rails (%.1f km)" % (len(poles), len(runs), len(signs), len(rails),
        sum(np.hypot(*np.diff(np.array(r)[:, ::2], axis=0).T).sum() for r in rails) / 1000))
    return {"poles": poles, "runs": runs, "signs": signs, "rails": rails}


SHOPS = {"port": [("general", "KINSALE IGA"), ("chemist", "PORT PHARMACY"), ("newsagent", "KINSALE NEWSAGENCY"), ("cafe", "WHARF CAFE"),
                  ("bank", "KINSALE CO-OP BANK"), ("hardware", "PORT HARDWARE"), ("clothes", "REEF WEAR"), ("cafe", "FISH AND CHIPS"),
                  ("grocer", "FRUIT AND VEG"), ("sports", "TACKLE WORLD"), ("cafe", "THE BAKERY"), ("general", "OP SHOP"), ("clothes", "BARBER"),
                  ("general", "KINSALE BOTTLE SHOP"), ("cafe", "MANGO CAFE"), ("newsagent", "BOOK EXCHANGE")],
         "surf": [("cafe", "SURF CAFE"), ("sports", "RAINBOW SURF SHOP"), ("general", "BEACH GENERAL STORE"), ("cafe", "GELATO"),
                  ("chemist", "BEACH PHARMACY"), ("clothes", "SWIMWEAR"), ("cafe", "PIZZA"), ("sports", "BOARD HIRE"), ("newsagent", "NEWSAGENCY")]}

def main_street_lots(t, l, civic, lots, taken, free, site_ok, corners_clear, dlm, rng):
    """shops along a main street: buildings side by side at the footpath's back edge, their awnings out over it"""
    p = np.array(l["pts"]); hs = KIND["mainst"]["hs"]
    al = np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]
    shops = list(SHOPS.get(t["kind"], []))
    n_ = 0
    surf_club = t["kind"] == "surf"
    for side in (-1, 1):
        sp = 8.0
        while sp < al[-1] - 8.0:
            k = min(int(np.searchsorted(al, sp)), len(p) - 2)
            x, z = p[k]
            tx, tz = p[k + 1] - p[k]; tl = math.hypot(tx, tz) or 1; tx /= tl; tz /= tl
            nx, nz = -tz * side, tx * side
            seaward = float(dlm[int((z + nz * 20 - Z0) / 5), int((x + nx * 20 - X0) / 5)]) < float(dlm[int((z - Z0) / 5), int((x - X0) / 5)])
            if t.get("shopfront") == "land" and seaward:
                if surf_club and al[-1] * 0.35 < sp:
                    # the surf club, on the beach side, halfway along
                    w, d = 30.0, 20.0
                    off = hs + 3.0 + d / 2
                    cx, cz = x + nx * off, z + nz * off
                    if free(cx, cz, max(w, d) * 0.55):
                        lots.append(["club", round(float(cx), 2), round(float(cz), 2), round(math.atan2(-nx, -nz), 4), w, d, int(rng.integers(1, 2 ** 31 - 1))])
                        taken.append((cx, cz, max(w, d) * 0.55)); n_ += 1
                        if "RAINBOW SURF CLUB" in civic: civic.remove("RAINBOW SURF CLUB")
                    surf_club = False
                sp += 12.0; continue
            if civic:
                name = civic[0]
                if "HOSPITAL" in name: kind, w, d, sub = "hospital", 24.0, 16.0, ""
                elif "HOTEL" in name or "TAVERN" in name: kind, w, d, sub = "pub", 26.0, 20.0, name
                elif name == "POST OFFICE": kind, w, d, sub = "post", 14.0, 12.0, ""
                elif name == "POLICE": kind, w, d, sub = "police", 16.0, 12.0, ""
                elif name == "FIRE STATION": kind, w, d, sub = "fire", 16.0, 14.0, ""
                elif "MOTEL" in name: kind, w, d, sub = "motel", 40.0, 14.0, name
                elif "CLUB" in name: kind, w, d, sub = "club", 30.0, 20.0, ""
                else: kind, w, d, sub = "shop", 12.0, 16.0, "general/0/3.5/" + name
            elif shops:
                st_, nm = shops.pop(0)
                w = float(rng.choice([9.0, 10.5, 12.0, 14.0])); d = 16.0
                kind, sub = "shop", "%s/0/3.5/%s" % (st_, nm)
            else:
                kind, w, d = "shop", float(rng.choice([9.0, 10.5, 12.0])), 16.0
                sub = "%s/0/3.5/" % ["cafe", "general", "clothes", "chemist", "newsagent"][int(rng.integers(0, 5))]
            back = 3.5 if kind == "shop" else 6.0          # the shops' fronts on the footpath; the rest set back a little
            off = hs + back + d / 2
            cx, cz = x + nx * off, z + nz * off
            if free(cx, cz, min(w, d) * 0.5) and site_ok(cx, cz, w, d) and corners_clear(cx, cz, math.atan2(-nx, -nz), w, d):
                lots.append([kind, round(float(cx), 2), round(float(cz), 2), round(math.atan2(-nx, -nz), 4), w, d, int(rng.integers(1, 2 ** 31 - 1))] + ([sub] if sub else []))
                taken.append((cx, cz, min(w, d) * 0.5))
                n_ += 1
                if civic and (civic[0] == sub or kind != "shop" or sub.endswith(civic[0])): civic.pop(0)
                sp += w + 0.4
            else:
                sp += 4.0
    return civic, n_

def make_lots(towns, roads, h, land, river, slope):
    dlm = load("dl5")
    """houses along the streets: Queenslanders up on stumps, cottages, sheds out the back; a pub, a shop or two, a servo
    on the main road; the port's warehouses and workshop; a church and a school in the bigger towns"""
    rng = np.random.default_rng(SEED + 51)
    lots = []
    taken = []
    fp = os.path.join(WORK, "features.json")
    for f_ in (json.load(open(fp)) if os.path.exists(fp) else []):
        if f_["kind"] == "tramway":
            for q in f_["pts"][::3]: taken.append((q[0], q[2], 6.0))
        else:
            taken.append((f_["x"], f_["z"], math.hypot(f_["w"], f_["d"]) / 2 + 3))
    def free(x, z, r):
        for (a, b, rr) in taken:
            if (a - x) ** 2 + (b - z) ** 2 < (r + rr) ** 2: return False
        return True
    def site_ok(x, z, w, d, mind=35):
        i = int((z - Z0) / 5); j = int((x - X0) / 5)
        r = int(max(w, d) / 10) + 2
        if i - r < 0 or j - r < 0 or i + r >= N5 or j + r >= N5: return False
        hs = h[i - r:i + r + 1, j - r:j + r + 1]
        return (land[i - r:i + r + 1, j - r:j + r + 1].all() and not river[i - r - 4:i + r + 5, j - r - 4:j + r + 5].any()
                and hs.max() - hs.min() < 4.5 and hs.min() > 2.5 and dlm[i, j] > mind)
    street_pts = [np.array(l["pts"]) for l in roads["lines"]]      # (the strip and the tramway too: houses keep off them)
    allp = np.concatenate(street_pts)
    def road_d(x, z):
        return np.min(np.hypot(allp[:, 0] - x, allp[:, 1] - z))
    from scipy.spatial import cKDTree
    allh = np.concatenate([[KIND[l["kind"]]["hs"]] * len(l["pts"]) for l in roads["lines"]])
    akt = cKDTree(allp)
    def corners_clear(x, z, yaw, w, d, m=0.6):
        """every corner and edge middle of a lot clear of every road's edge"""
        c, s_ = math.cos(yaw), math.sin(yaw)
        for lx in (-w / 2, 0, w / 2):
            for lz in (-d / 2, 0, d / 2):
                qx, qz = x + lx * c + lz * s_, z - lx * s_ + lz * c
                idx = akt.query_ball_point([qx, qz], 20.0)
                if idx and float((np.hypot(allp[idx, 0] - qx, allp[idx, 1] - qz) - allh[idx]).min()) < m: return False
        return True
    names = {"port": ["THE KINSALE HOTEL", "KINSALE GENERAL STORE", "POST OFFICE", "REEF MARINE", "POLICE", "BAIT AND TACKLE", "KINSALE HOSPITAL", "FIRE STATION"],
             "hill": ["CASSOWARY CREEK HOTEL", "CREEK STORE"], "surf": ["RAINBOW SURF CLUB", "BEACH KIOSK", "RAINBOW MOTEL", "POST OFFICE"],
             "bay": ["TURTLE BAY TAVERN", "BAY STORE"]}
    for t in towns:
        tr = t["r"]
        civic = list(names[t["kind"]])
        servo = t["kind"] in ("port", "surf")
        # 0.2.108: the main street first: the pub, the civic buildings and the shops shoulder to shoulder down both
        # sides (the beach town's on the land side only: the surf club and the foreshore face the sea)
        for l in roads["lines"]:
            if l["kind"] != "mainst" or l["a"] != t["name"]: continue
            # (the beach town's surf club goes on the sand side, its motel out on the road in: not in the shop row)
            keep = [c for c in civic if t["kind"] == "surf" and ("CLUB" in c or "MOTEL" in c)]
            rest, n_ = main_street_lots(t, l, [c for c in civic if c not in keep], lots, taken, free, site_ok, corners_clear, dlm, rng)
            civic = rest + [c for c in keep if not (c == "RAINBOW SURF CLUB" and any(q[0] == "club" for q in lots[-60:]))]
            log("lots: %s main street, %d buildings" % (t["name"], n_))
        if t["kind"] == "port" and "wharf" in t:
            # 0.2.108: the port's works at the far end of the esplanade, past the shops: warehouses, the marine workshop,
            # the slipway sheds, facing the water (the fuel depot's there too, site_pads)
            wx, wz = t["wharf"]; nx_, nz_ = t["inland"]; ax_, az_ = -nz_, nx_
            works = [("warehouse", 26, 22, ""), ("workshop", 16, 12, "mech:KINSALE MARINE"), ("warehouse", 30, 20, ""), ("machine_shed", 18, 12, ""),
                     ("workshop", 14, 12, "mech:REEF DIESEL"), ("warehouse", 24, 18, ""), ("machine_shed", 16, 10, "")]
            a_ = 150.0; n_w = 0; row = 0
            ws_ = float(t.get("works", 1.0))
            while n_w < len(works) and row < 2:
                kind, w, d, sub = works[n_w]
                b_ = 16 + KIND["street"]["hs"] + 5.0 + d / 2 + row * 34
                cx, cz = wx + ax_ * ws_ * (a_ + w / 2) + nx_ * b_, wz + az_ * ws_ * (a_ + w / 2) + nz_ * b_
                if free(cx, cz, max(w, d) * 0.5) and site_ok(cx, cz, w, d, mind=10) and corners_clear(cx, cz, math.atan2(-nx_, -nz_), w, d, 1.5):
                    lots.append([kind, round(float(cx), 2), round(float(cz), 2), round(math.atan2(-nx_, -nz_), 4), float(w), float(d), int(rng.integers(1, 2 ** 31 - 1))] + ([sub] if sub else []))
                    taken.append((cx, cz, max(w, d) * 0.5)); n_w += 1
                a_ += w + 6.0
                if a_ > 275: a_ = 150.0; row += 1
            log("lots: %d port works on the esplanade" % n_w)
        for l in roads["lines"]:
            if l["kind"] in NOT_ROAD or l["kind"] == "mainst": continue
            own = l["kind"] == "street" and l["a"] == t["name"]
            p = np.array(l["pts"])
            dd = np.hypot(p[:, 0] - t["x"], p[:, 1] - t["z"])
            if dd.min() > tr and not own: continue
            al = np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]
            hs = KIND[l["kind"]]["hs"]
            sp = 0.0
            while sp < al[-1]:
                k = int(np.searchsorted(al, sp))
                k = min(k, len(p) - 2)
                x, z = p[k]
                if (np.hypot(x - t["x"], z - t["z"]) > tr * 1.05 and not own) or l.get("bridge", [0])[min(k, len(l["bridge"]) - 1)]:
                    sp += 12; continue
                tx, tz = p[k + 1] - p[k]; tl = math.hypot(tx, tz) or 1; tx /= tl; tz /= tl
                central = np.hypot(x - t["x"], z - t["z"]) < tr * 0.35
                for side in (-1, 1):
                    nx, nz = -tz * side, tx * side
                    if central and civic and (l["kind"] == "main" or (own and t["kind"] in ("bay", "hill"))):
                        name = civic[0]
                        if "HOSPITAL" in name: kind, w, d, sub = "hospital", 24, 16, ""
                        elif "HOTEL" in name or "TAVERN" in name: kind, w, d, sub = "pub", 26, 20, name
                        elif name == "POST OFFICE": kind, w, d, sub = "post", 14, 12, ""
                        elif name == "POLICE": kind, w, d, sub = "police", 16, 12, ""
                        elif name == "FIRE STATION": kind, w, d, sub = "fire", 16, 14, ""
                        elif "MOTEL" in name: kind, w, d, sub = "motel", 40, 14, name
                        elif "CLUB" in name: kind, w, d, sub = "club", 30, 20, ""
                        else: kind, w, d, sub = "shop", 14, 16, "shop/1/0/" + name
                    elif central and servo and l["kind"] == "main":
                        kind, w, d, sub = "shop", 20, 20, "servo/1/0/Liberty"
                    else:
                        r_ = rng.random()
                        if False:
                            pass
                        else:
                            kind, w, d, sub = island_house(t["kind"], float(dlm[int((z - Z0) / 5), int((x - X0) / 5)]), rng.random())
                    off = hs + 4.5 + d / 2
                    cx, cz = x + nx * off, z + nz * off
                    yaw = math.atan2(-nx, -nz)
                    if not free(cx, cz, max(w, d) * 0.55) or road_d(cx, cz) < hs + 2.5 + min(w, d) * 0.45 or not site_ok(cx, cz, w, d) or not corners_clear(cx, cz, yaw, w, d, 1.5):
                        continue
                    lots.append([kind, round(float(cx), 2), round(float(cz), 2), round(yaw, 4), float(w), float(d), int(rng.integers(1, 2 ** 31 - 1))] + ([sub] if sub else []))
                    taken.append((cx, cz, max(w, d) * 0.55))
                    if kind in ("pub", "shop", "motel", "club", "post", "police", "fire", "hospital") and sub != "servo/1/0/Liberty" and civic: civic.pop(0)
                    elif sub == "servo/1/0/Liberty": servo = False
                    # a shed out the back of the houses
                    if kind in ("qlder", "cottage", "brick") and sub not in ("shack", "pole") and rng.random() < 0.4:
                        bx, bz = cx + nx * (d / 2 + 6), cz + nz * (d / 2 + 6)
                        if free(bx, bz, 3.5) and site_ok(bx, bz, 4, 6) and road_d(bx, bz) > 8 and corners_clear(bx, bz, yaw, 4, 6, 1.0):
                            lots.append(["shed", round(float(bx), 2), round(float(bz), 2), round(yaw + rng.uniform(-0.15, 0.15), 4), 3.6, 5.5, int(rng.integers(1, 2 ** 31 - 1))])
                            taken.append((bx, bz, 3.5))
                sp += float(rng.uniform(17, 26))
        # 0.2.107: the port's works (warehouses, the marine workshop, sheds) down the road to the jetty, away from the
        # houses, by the fuel depot: a port precinct, not sheds dropped among the homes
        # a church and (the port) a school at the edge of town
        for kind, w, d, sub in ([("church", 12, 20, ""), ("school", 12.5, 8.5, "era/1960")] if t["kind"] == "port" else [("church", 10, 16, "")]):
            for _ in range(60):
                a = rng.uniform(0, 2 * math.pi); r = rng.uniform(0.4, 0.9) * tr
                cx, cz = t["x"] + math.cos(a) * r, t["z"] + math.sin(a) * r
                rd = road_d(cx, cz)
                k = int(np.argmin(np.hypot(allp[:, 0] - cx, allp[:, 1] - cz)))
                yaw = math.atan2(allp[k, 0] - cx, allp[k, 1] - cz)
                if free(cx, cz, max(w, d) * 0.6) and 9 < rd < 30 and site_ok(cx, cz, w, d) and corners_clear(cx, cz, yaw, w, d, 1.5):
                    # face the nearest road
                    lots.append([kind, round(cx, 2), round(cz, 2), round(yaw, 4), w, d, int(rng.integers(1, 2 ** 31 - 1))] + ([sub] if sub else []))
                    taken.append((cx, cz, max(w, d) * 0.6)); break
    return lots

def make_map(h, land, river, roads, towns, cane, mangz, canopy):
    """the paper map (2048 px): shaded relief, jungle, cane, mangroves, rivers, roads, towns"""
    s = 3
    hh = h[::s, ::s][:1024, :1024]
    hh = ndimage.zoom(h, 2048 / N5, order=1)
    gy, gx = np.gradient(hh, SIZE / 2048)
    nrm = np.dstack([-gx, -gy, np.ones_like(hh) * 0.6]); nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)
    lit = np.clip((nrm * np.array([-0.5, -0.6, 0.62])).sum(2), 0, 1)
    z = lambda a: ndimage.zoom(a.astype(np.float32), 2048 / N5, order=1)
    lc, cc, mc, rc = z(land), z(cane), z(mangz), z(river)
    cp = z(canopy)
    col = np.zeros((2048, 2048, 3), np.float32)
    jungle = np.array([0.36, 0.55, 0.3]); openc = np.array([0.72, 0.74, 0.5]); hi = np.array([0.55, 0.6, 0.45])
    col[:] = openc * (1 - cp[..., None]) + jungle * cp[..., None]
    col = col * (1 - np.clip((hh - 500) / 600, 0, 0.5)[..., None]) + hi * np.clip((hh - 500) / 600, 0, 0.5)[..., None]
    col = np.where(cc[..., None] > 0.5, np.array([0.8, 0.78, 0.45]), col)
    col = np.where(mc[..., None] > 0.5, np.array([0.3, 0.45, 0.33]), col)
    col *= (0.55 + 0.6 * lit)[..., None]
    dep = np.clip(-hh / 25, 0, 1)[..., None]
    seac = np.array([0.62, 0.86, 0.84]) * (1 - dep) + np.array([0.25, 0.5, 0.68]) * dep
    col = np.where(lc[..., None] > 0.5, col, seac)
    col = np.where(rc[..., None] > 0.3, np.array([0.3, 0.55, 0.75]), col)
    # contours every 100 m
    ct = (np.abs(np.mod(hh, 100) - 50) > 48.5) & (hh > 50)
    col = np.where(ct[..., None], col * 0.82, col)
    img = Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8))
    from PIL import ImageDraw, ImageFont
    dr = ImageDraw.Draw(img)
    px = lambda x, z_: ((x - X0) / SIZE * 2048, (z_ - Z0) / SIZE * 2048)
    for l in roads["lines"]:
        pts = [px(a, b) for a, b in l["pts"][::2]]
        w = {"main": 5, "track": 2, "street": 3, "mainst": 5, "strip": 9, "rail": 2}[l["kind"]]
        c = {"main": (190, 60, 40), "track": (120, 85, 50), "street": (90, 90, 90), "mainst": (60, 60, 60), "strip": (170, 160, 140), "rail": (30, 30, 30)}[l["kind"]]
        if l["kind"] == "main": dr.line(pts, fill=(250, 240, 200), width=w + 3)
        dr.line(pts, fill=c, width=w)
    try: font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 30)
    except Exception: font = ImageFont.load_default()
    for t in towns:
        x, y = px(t["x"], t["z"])
        dr.ellipse([x - 9, y - 9, x + 9, y + 9], fill=(30, 30, 30), outline=(255, 255, 255), width=3)
        dr.text((x + 14, y - 34), t["name"], fill=(20, 20, 20), font=font, stroke_width=3, stroke_fill=(255, 255, 240))
    sm = roads["places"]["@summit"]; x, y = px(sm["x"], sm["z"])
    dr.polygon([(x, y - 12), (x - 10, y + 7), (x + 10, y + 7)], fill=(60, 40, 30))
    dr.text((x + 12, y - 10), "Mt Kinsale %d m" % int(h.max()), fill=(40, 30, 20), font=font, stroke_width=3, stroke_fill=(255, 255, 240))
    img.save(os.path.join(OUT, "map.png"))
    img.resize((1024, 1024)).save(os.path.join(WORK, "map_preview.png"))

# ---------------------------------------------------------------- previews
def shade(h, dx, name, water=0.0):
    gy, gx = np.gradient(h, dx)
    l = np.array([-0.6, -0.6, 0.53])
    nrm = np.dstack([-gx, -gy, np.ones_like(h)])
    nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)
    s = np.clip((nrm * l).sum(2), 0, 1)
    col = np.zeros(h.shape + (3,), np.float32)
    t = np.clip(h / 1100.0, 0, 1)[..., None]
    lowc = np.array([0.32, 0.5, 0.22]); hic = np.array([0.55, 0.5, 0.38])
    col[:] = lowc * (1 - t) + hic * t
    sea = h < water
    dep = np.clip(-h / 30.0, 0, 1)[..., None]
    seac = np.array([0.45, 0.8, 0.8]) * (1 - dep) + np.array([0.05, 0.2, 0.4]) * dep
    col = np.where(sea[..., None], seac, col * (0.35 + 0.75 * s[..., None]))
    Image.fromarray((np.clip(col, 0, 1) * 255).astype(np.uint8)).save(os.path.join(WORK, name + ".png"))

STAGES = ["shape", "erode", "detail", "coast", "rivers", "towns", "roads", "out"]
if __name__ == "__main__":
    first = sys.argv[1] if len(sys.argv) > 1 else "shape"
    last = sys.argv[2] if len(sys.argv) > 2 else STAGES[-1]
    for s in STAGES[STAGES.index(first):STAGES.index(last) + 1]:
        fn = globals().get("stage_" + s)
        if fn is None: log("(stage %s not written yet)" % s); break
        log("== " + s); fn()
