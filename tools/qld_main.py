#!/usr/bin/env python3
"""0.2.84: Queensland LiDAR for the main map. North-west of the border (Currumbin and Tallebudgera valleys, Tomewin,
the McPherson Range) the map's ground came from public satellite heights (the NSW LiDAR stops at the border). This
fetches the Queensland Government's LiDAR DEM over the map's north (same service as tools/qld_lidar.py), averages it
onto the terrain's 5 m grid and writes, per terrain region, the heights to use (NaN = leave alone):
  /home/claude/qld/apply/<rx>_<rz>.bin  (1024 x 1024 float32)
Where the DEM stops (the border, give or take its tiles) it's feathered over ~80 m into what's there; where both are
LiDAR they agree to a few cm, so the join doesn't show. tools/apply_heights.gd writes them into res://terrain.
usage: python3 tools/qld_main.py /tmp/td  [x0 z0 x1 z1]   (default: the map's north, x -8960..8480, z -16960..-5000)
EXT=1: new ground where there was none (north of the old map, west of the border strip): the LiDAR straight in (no
check against the old), its last 200 m east blended into the strip's west edge (assets/world/north_h.bin, which is in
the short frame), and the ground textures worked out too (<rx>_<rz>_c.bin, 0xFFFFFFFF = leave alone): mud under
water, forest litter where the bush is thick (the old map's plant mask mirrored across the edge), earth on the steep
ground, and grass and rough grass in soft drifts everywhere else. Merged into any heights already written there."""
import math, os, sys, urllib.request
import numpy as np
from PIL import Image
from scipy.ndimage import map_coordinates, gaussian_filter, binary_erosion

TD = sys.argv[1]
X0w, Z0w, X1w, Z1w = (-8960.0, -16960.0, 8480.0, -5000.0) if len(sys.argv) < 6 else tuple(map(float, sys.argv[2:6]))
CACHE = "/home/claude/qld"; OUT = os.path.join(CACHE, "apply")
os.makedirs(OUT, exist_ok=True)
LAT0, LON0 = -28.3285718, 153.4035024
KX = 111320 * math.cos(math.radians(LAT0)); KZ = 110574
SVC = "https://spatial-img.information.qld.gov.au/arcgis/rest/services/Elevation/QldDem/ImageServer/exportImage"
UA = {"User-Agent": "Mozilla/5.0 wasteland-strip-tools"}
R_E = 6378137.0
SX, SZ = 1.00075033, 1.00226813          # the main map's own frame (tools/geo.py, geo_fit.json): not the short one
def lat_of(z): return LAT0 - z / (KZ * SZ)
def lon_of(x): return LON0 + x / (KX * SX)
def mx(lon): return R_E * np.radians(lon)
def my(lat): return R_E * np.log(np.tan(np.pi / 4 + np.radians(lat) / 2))

RES = 2.5
PX = RES / math.cos(math.radians(LAT0))
Xa, Xb = mx(lon_of(X0w - 20)), mx(lon_of(X1w + 20))
Yb, Ya = my(lat_of(Z0w - 20)), my(lat_of(Z1w + 20))      # Yb north
nx = int(math.ceil((Xb - Xa) / PX)); ny = int(math.ceil((Yb - Ya) / PX))
T = 2000
tx_n, ty_n = int(math.ceil(nx / T)), int(math.ceil(ny / T))
M = np.full((ty_n * T, tx_n * T), np.nan, np.float32)
tag = "main2_%d_%d_%d_%d" % (X0w, Z0w, X1w, Z1w)
for ty in range(ty_n):
    for tx in range(tx_n):
        fn = os.path.join(CACHE, "%s_%d_%d.tif" % (tag, tx, ty))
        a0 = Xa + tx * T * PX; a1 = a0 + T * PX
        b1 = Yb - ty * T * PX; b0 = b1 - T * PX
        if not os.path.exists(fn):
            u = (SVC + "?bbox=%.3f,%.3f,%.3f,%.3f&bboxSR=3857&imageSR=3857&size=%d,%d&format=tiff&pixelType=F32"
                 "&noData=-9999&interpolation=RSP_BilinearInterpolation&f=image") % (a0, b0, a1, b1, T, T)
            print("fetch", tx, ty, flush=True)
            open(fn, "wb").write(urllib.request.urlopen(urllib.request.Request(u, headers=UA), timeout=600).read())
        try:
            a = np.array(Image.open(fn), dtype=np.float32)
        except Exception:
            print("  tile", tx, ty, "unreadable: left empty")
            a = np.full((T, T), np.nan, np.float32)
        a[(a < -50) | (a > 2000)] = np.nan
        M[ty * T:(ty + 1) * T, tx * T:(tx + 1) * T] = a
print("mosaic", M.shape, "valid", round(float(np.isfinite(M).mean()), 3), flush=True)
# Outside Queensland the service hands back junk (a checker of repeated tiles), cut off from the real data by a
# no-data line along the state's tile edges. Keep only the finite area joined to the far north-west corner (deep in
# Queensland); the per-point check against the current ground below catches anything left.
from scipy.ndimage import label
lab, nlab = label(np.isfinite(M))          # full resolution: the no-data lines can be one pixel
seed = lab[0:100, 0:100] if os.environ.get("EXT", "") == "" else lab[:, 0:100]
cnt_ids = np.bincount(lab.ravel())
keep_ids = [k for k in np.unique(seed) if k > 0 and cnt_ids[k] > 100000]
keep = np.isin(lab, keep_ids)
M[~keep] = np.nan
del lab, keep
print("kept as Queensland", round(float(np.isfinite(M).mean()), 3), flush=True)

R = 1024; SP = 5.0; RW = R * SP
stats = []
for rz in range(int(np.floor(Z0w / RW)), int(np.floor((Z1w - 1) / RW)) + 1):
    for rx in range(int(np.floor(X0w / RW)), int(np.floor((X1w - 1) / RW)) + 1):
        hp = os.path.join(TD, "%d_%d_h.bin" % (rx, rz))
        if not os.path.exists(hp): continue
        old = np.fromfile(hp, np.float32).reshape(R, R)
        xs = rx * RW + np.arange(R) * SP; zs = rz * RW + np.arange(R) * SP
        inside = ((xs >= X0w) & (xs < X1w))[None, :] & ((zs >= Z0w) & (zs < Z1w))[:, None]
        if not inside.any(): continue
        LON, LAT = np.meshgrid(lon_of(xs), lat_of(zs))
        fx = (mx(LON) - Xa) / PX - 0.5; fy = (Yb - my(LAT)) / PX - 0.5
        acc = np.zeros((R, R)); cnt = np.zeros((R, R))
        Mz = np.nan_to_num(M, nan=-1e6)
        for dy in (-0.5, 0.5):
            for dx in (-0.5, 0.5):
                v = map_coordinates(Mz, [fy + dy, fx + dx], order=1, mode="constant", cval=-1e6)
                ok = v > -1000
                acc += np.where(ok, v, 0); cnt += ok
        Q = np.where(cnt >= 3, acc / np.maximum(cnt, 1), np.nan)
        EXT = os.environ.get("EXT", "") != ""
        if EXT:
            # two blocks of the service's junk that sit against real data with no gap to cut them off (found by eye in
            # a hillshade, x0, z0, x1, z1): cut out and filled from the ground round them
            JUNK = [(350.0, -17700.0, 1000.0, -16940.0), (5290.0, -17750.0, 6000.0, -16940.0)]
            jm = np.zeros((R, R), bool)
            for (a0, b0, a1, b1) in JUNK:
                jm |= ((xs >= a0) & (xs <= a1))[None, :] & ((zs >= b0) & (zs <= b1))[:, None]
            Q = np.where(jm, np.nan, Q)
            # every gap in the new ground (the junk blocks, the odd missing row at the old map edge) filled smooth:
            # a blurred first guess, then relaxed (Laplace) so it meets the ground round it with no step
            gap = inside & ~np.isfinite(Q)
            if gap.any():
                known = np.isfinite(Q)
                # the old map's own ground just south of the edge counts as known too
                Q = np.where(~inside & np.isfinite(old) & (zs >= -16960.0)[:, None], old, Q)
                known = np.isfinite(Q)
                Qf = np.where(known, Q, 0.0)
                est = gaussian_filter(Qf, 40.0) / np.maximum(gaussian_filter(known.astype(float), 40.0), 1e-6)
                F = np.where(known, Q, est)
                for _ in range(600):
                    av = 0.25 * (np.roll(F, 1, 0) + np.roll(F, -1, 0) + np.roll(F, 1, 1) + np.roll(F, -1, 1))
                    F = np.where(gap, av, F)
                Q = np.where(gap, F, Q)
                Q = np.where(inside, Q, np.nan)
                print("  gaps filled", int(gap.sum()), "points (junk blocks", int((jm & inside).sum()), ")")
            have = np.isfinite(Q) & inside
            Q = np.where(have & (Q < 0.15), 0.0, Q)
            # the strip's west edge (x 8480): blend the last 200 m into it
            import struct
            raw = open(os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "world", "north_h.bin"), "rb").read()
            XA, ZN, Wn, Hn, SPN = struct.unpack("<ffIIf", raw[:20])
            col0 = (np.frombuffer(raw[20:20 + Wn * Hn * 2], "<u2").astype(np.float64).reshape(Hn, Wn)[:, 0] - 1000.0) * 0.01
            sz = np.interp(zs, ZN + np.arange(Hn) * SPN, col0)
            t = np.clip((xs - (XA - 200.0)) / 200.0, 0, 1)[None, :]
            t = t * t * (3 - 2 * t)
            Q = np.where(have, Q * (1 - t) + sz[:, None] * t, Q)
            # the world's north edge: down to the sea over the last 300 m, as the strip does
            far = np.clip((zs - (-19960.0)) / 300.0, 0, 1)[:, None]
            far = far * far * (3 - 2 * far)
            Q = Q * far
            new = np.where(have, Q, np.nan).astype(np.float32)
            fo = os.path.join(OUT, "%d_%d.bin" % (rx, rz))
            if os.path.exists(fo):
                prev = np.fromfile(fo, np.float32).reshape(R, R)
                new = np.where(np.isfinite(new), new, prev).astype(np.float32)
            new.tofile(fo)
            # the ground textures
            Hh = np.nan_to_num(Q, nan=0.0)
            gy, gx = np.gradient(Hh, SP)
            slope = np.hypot(gx, gy)
            vm = np.asarray(Image.open(os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "vegmask.png")).convert("RGBA")).astype(np.float32) / 255.0
            mz = np.clip(((-16960.0 + (-16960.0 - zs) + 5.0) - (-16960.0)) / 10.0, 0, vm.shape[0] - 1).astype(int)
            mxi = np.clip((xs - (-8960.0)) / 10.0, 0, vm.shape[1] - 1).astype(int)
            forest = gaussian_filter(vm[mz][:, mxi][..., 0], 1.5)
            noise = np.sin(xs[None, :] * 0.031 + np.sin(zs[:, None] * 0.023) * 2.0) * np.sin(zs[:, None] * 0.027 + np.sin(xs[None, :] * 0.019) * 2.0)
            base = np.zeros((R, R), np.uint32); ov = np.full((R, R), 8, np.uint32)
            bl = np.clip((noise * 0.5 + 0.5) * 255, 0, 255).astype(np.uint32)
            fo_ = forest > 0.5
            base[fo_] = 1; ov[fo_] = 0; bl[fo_] = np.clip((0.75 - forest[fo_]) * 600, 0, 120).astype(np.uint32)
            st = slope > 0.75
            base[st] = 5; ov[st] = 1; bl[st] = 90
            wet = Hh < 0.25
            base[wet] = 7; ov[wet] = 7; bl[wet] = 0
            ctl = (base << 27) | (ov << 22) | (bl << 14)
            ctl = np.where(have, ctl, np.uint32(0xFFFFFFFF)).astype(np.uint32)
            fc = os.path.join(OUT, "%d_%d_c.bin" % (rx, rz))
            if os.path.exists(fc):
                pc = np.fromfile(fc, np.uint32).reshape(R, R)
                ctl = np.where(ctl != 0xFFFFFFFF, ctl, pc).astype(np.uint32)
            ctl.tofile(fc)
            print("region", rx, rz, "new ground points", int(have.sum()), flush=True)
            continue
        have = np.isfinite(Q) & inside & np.isfinite(old) & (old > -100)
        # junk check: the LiDAR and the old ground should be within a tree's height of each other over 100 m around
        from scipy.ndimage import median_filter
        E = median_filter(np.where(have, np.abs(np.nan_to_num(Q) - old), 99.0).astype(np.float32), size=21)
        have &= E < 15.0
        if have.sum() < 1000: continue
        Q = np.where(have & (Q < 0.15), 0.0, Q)
        both = have & (old > 1) & (Q > 1)
        d = (Q - old)[both]
        core = binary_erosion(have, iterations=3)
        m = gaussian_filter(core.astype(float), 6.0)
        m = np.clip((m - 0.5) * 2.0, 0, 1) * core
        new = np.where(m > 0, old * (1 - m) + np.nan_to_num(Q) * m, np.nan).astype(np.float32)
        new[m <= 0] = np.nan
        fo = os.path.join(OUT, "%d_%d.bin" % (rx, rz))
        if os.path.exists(fo):
            prev = np.fromfile(fo, np.float32).reshape(R, R)
            new = np.where(np.isfinite(new), new, prev).astype(np.float32)
        new.tofile(fo)
        ch = np.isfinite(new) & (np.abs(new - old) > 0.3)
        stats.append((rx, rz, int(np.isfinite(new).sum()), float(np.median(d)) if d.size else 0, float(np.mean(np.abs(d))) if d.size else 0, int(ch.sum())))
        print("region", rx, rz, "points", stats[-1][2], "median(lidar-old) %.2f  mean|d| %.2f  changed>0.3m %d" % stats[-1][3:], flush=True)
