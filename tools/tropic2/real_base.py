"""Generator 2, stage 1 (0.2.124): the real island under Kinsale Island. Magnetic Island (Queensland, 19.15 S
146.84 E) at true scale in the game's frame (15,360 m square from (-10240, -10240), x east, z south, 5 m cells):

  land       Queensland Government LiDAR (bare earth: the ground under the trees), 5 m, from the state's elevation
             service (DEM_TimeSeries_AllUsers ImageServer, MGA zone 55); Copernicus GLO-30 only where it has none
  sea floor  Geoscience Australia "Great Barrier Reef Bathymetry 2020 30m" (Beaman), metres to mean sea level
  cover      ESA WorldCover 2021 10 m: trees, shrub, grass, built, bare, wetland, mangroves (where things really are)

Everything else (dunes, rock faces, rivers, reef zones, towns, roads) is built on this by the later stages.
Inputs are in /home/claude/geo (not in git); outputs to WORK (default /home/claude/geo/work) as .npy:
  hreal5 (m), cover5 (WorldCover class), landreal5 (bool), plus preview PNGs.
Licences: Copernicus DEM (free, attribution "produced using Copernicus WorldDEM-30 (c) DLR e.V. 2010-2014 and
(c) Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA"), GA
bathymetry (CC BY 4.0), WorldCover (CC BY 4.0, (c) ESA WorldCover project 2021).
"""
import os, sys, math
import numpy as np
from scipy import ndimage
from PIL import Image

GEO = os.environ.get("GEO", "/home/claude/geo")
WORK = os.environ.get("WORK", os.path.join(GEO, "work"))
os.makedirs(WORK, exist_ok=True)
N5 = 3072
CELL = 5.0
SIZE = N5 * CELL
# the source windows (lon, lat bounds) the three crops were taken with
LON0, LON1, LAT0, LAT1 = 146.74, 146.92, -19.24, -19.06


def lonlat_grid(clon, clat):
    """lon/lat of every 5 m cell centre of the game grid, the island's centre at the map's centre"""
    mx = 111320.0 * math.cos(math.radians(clat))
    my = 110574.0
    xs = (np.arange(N5) + 0.5) * CELL - SIZE / 2          # metres east of the centre
    zs = (np.arange(N5) + 0.5) * CELL - SIZE / 2          # metres south
    lon = clon + xs / mx
    lat = clat - zs / my
    return np.meshgrid(lon, lat)


def sample(arr, lon, lat, b, order=1, cval=np.nan):
    """arr covers bounds b = (lon0, lon1, lat0, lat1), row 0 at lat1 (north)"""
    h, w = arr.shape
    fx = (lon - b[0]) / (b[1] - b[0]) * w - 0.5
    fy = (b[3] - lat) / (b[3] - b[2]) * h - 0.5
    return ndimage.map_coordinates(arr, [fy, fx], order=order, mode="constant", cval=cval)


LIDAR_BBOX = (474227.0, 7877025.0, 490013.0, 7889765.0)   # MGA55 bounds of lidar/mag_lidar5.npy (row 0 north)


def lidar_on_grid(lon, lat):
    """the LiDAR heights at each grid cell (nan where there's none): grid lon/lat to MGA55, then sampled"""
    from rasterio.warp import transform as rtransform
    lp = os.path.join(GEO, "lidar", "mag_lidar5.npy")
    if not os.path.exists(lp): return None
    L = np.load(lp).astype(np.float32)
    # (an exact transform of a coarse grid, interpolated: over 15 km it's within millimetres)
    k = 64
    sl = (slice(None, None, k), slice(None, None, k))
    xs, ys = rtransform("EPSG:4326", "EPSG:28355", lon[sl].ravel().tolist(), lat[sl].ravel().tolist())
    gx = np.array(xs).reshape(lon[sl].shape); gy = np.array(ys).reshape(lon[sl].shape)
    # (0.2.124 fix: lattice point m is cell m*k exactly; the old linspace stretched it 2%, 200 m out at the far side)
    zf = np.arange(lon.shape[0]) / k; xf = np.arange(lon.shape[1]) / k
    ZZ, XX = np.meshgrid(zf, xf, indexing="ij")
    mx = ndimage.map_coordinates(gx, [ZZ, XX], order=1)
    my = ndimage.map_coordinates(gy, [ZZ, XX], order=1)
    h, w = L.shape
    fx = (mx - LIDAR_BBOX[0]) / (LIDAR_BBOX[2] - LIDAR_BBOX[0]) * w - 0.5
    fy = (LIDAR_BBOX[3] - my) / (LIDAR_BBOX[3] - LIDAR_BBOX[1]) * h - 0.5
    Lf = np.where(np.isfinite(L), L, -9999.0)
    out = ndimage.map_coordinates(Lf, [fy, fx], order=1, mode="constant", cval=-9999.0)
    return np.where(out > -1000, out, np.nan).astype(np.float32)


def island(dem):
    """the island alone: the connected land holding the highest point (the mainland at Pallarenda is left out), and
    the lon/lat of the centre of its bounding box (the game map's centre)"""
    land = dem > 0.3
    lab, n = ndimage.label(land)
    top = np.unravel_index(np.argmax(dem), dem.shape)
    isl = lab == lab[top]
    ys, xs = np.where(isl)
    h, w = dem.shape
    clon = LON0 + (xs.min() + xs.max() + 1) / 2 / w * (LON1 - LON0)
    clat = LAT1 - (ys.min() + ys.max() + 1) / 2 / h * (LAT1 - LAT0)
    return isl, clon, clat


def centre():
    """the map centre's lon/lat (saved in WORK/centre.json by main)"""
    import json
    return tuple(json.load(open(os.path.join(WORK, "centre.json"))))


def main():
    import json
    dem = np.load(os.path.join(GEO, "dem", "mag_raw.npy")).astype(np.float32)
    bathy = np.load(os.path.join(GEO, "bathy", "mag_bathy.npy")).astype(np.float32)
    cover = np.load(os.path.join(GEO, "cover", "mag_cover.npy"))
    B = (LON0, LON1, LAT0, LAT1)
    isl, clon, clat = island(dem)
    h, w = dem.shape
    json.dump([clon, clat], open(os.path.join(WORK, "centre.json"), "w"))
    print("island centre %.4f %.4f" % (clon, clat))
    lon, lat = lonlat_grid(clon, clat)
    # canopy off: Copernicus is the top of the trees; take about 8 m off under tree cover (eased at its edges)
    trees = (cover == 10).astype(np.float32)
    canopy = ndimage.gaussian_filter(trees, 3) * 8.0          # 10 m pixels: about 30 m of easing
    ch, cw = cover.shape
    ys2, xs2 = np.mgrid[0:h, 0:w]
    cv_at_dem = canopy[(ys2 * ch // h), (xs2 * cw // w)]
    dem_g = np.where(isl, np.maximum(dem - cv_at_dem, np.minimum(dem, 1.5)), 0.0)
    # land at 5 m: cubic for the shape (30 m data: smooth hills), the island mask resampled sharp
    hl = sample(dem_g, lon, lat, B, order=3, cval=0.0)
    il = sample(isl.astype(np.float32), lon, lat, B, order=1, cval=0.0) > 0.5
    # the LiDAR where there is some (all of the island): the real ground, and the real coastline from it
    li = lidar_on_grid(lon, lat)
    if li is not None:
        has = np.isfinite(li)
        hl = np.where(has, li, hl)
        lil = has & (li > 0.15)
        lab2, _ = ndimage.label(lil)
        top2 = np.unravel_index(np.argmax(np.where(has, li, -1)), li.shape)
        il = np.where(has, lab2 == lab2[top2], il)
        il = ndimage.binary_opening(il, iterations=1)
        print("lidar: %.0f%% of the island" % (100.0 * (has & il).sum() / max(il.sum(), 1)))
    hs = sample(bathy, lon, lat, B, order=3, cval=np.nan)
    # where the bathymetry has no data (rare; its own land), assume the shelf at 12 m
    hs = np.where(np.isfinite(hs), hs, -12.0)
    hs = np.minimum(hs, -0.3)
    # join: land on the island, sea floor elsewhere, a beach-face ramp across the 40 m either side of the line so the
    # two sources meet (the DEM's coast pixels are 30 m wide; the bathymetry's shallows are its own)
    dl = ndimage.distance_transform_edt(il) * CELL
    ds = ndimage.distance_transform_edt(~il) * CELL
    t = np.clip(dl / 40.0, 0, 1)
    land_h = np.where(dl < 40, np.maximum(hl, 0.4 + 1.6 * t), hl)       # never below the berm near the line
    land_h = np.where(dl < 40, np.minimum(land_h, 0.4 + 0.06 * dl + hl * t), land_h)
    if li is not None:                                        # the LiDAR's own beach where it has one
        land_h = np.where(has, np.maximum(li, 0.2), land_h)
    sea_h = np.where(ds < 60, np.minimum(hs, -0.05 - ds * 0.03), hs)
    hreal = np.where(il, land_h, sea_h).astype(np.float32)
    cov5 = sample(cover.astype(np.float32), lon, lat, B, order=0, cval=80).astype(np.uint8)
    np.save(os.path.join(WORK, "hreal5.npy"), hreal)
    np.save(os.path.join(WORK, "cover5.npy"), cov5)
    np.save(os.path.join(WORK, "landreal5.npy"), il)
    print("hreal: land %.1f km2, top %.0f m, deepest %.0f m" % (il.sum() * 25e-6, hreal.max(), hreal.min()))
    # previews
    gy, gx = np.gradient(hreal[::4, ::4], 20.0)
    shade = np.clip(0.55 + (gx - gy) * 0.6, 0, 1)
    hh = hreal[::4, ::4]
    rgb = np.zeros(hh.shape + (3,), np.float32)
    rgb[...] = np.stack([0.45 + hh / 900, 0.55 + hh / 1400, 0.35 + hh / 1200], -1)
    sea = hh < 0
    d = np.clip(-hh / 40.0, 0, 1)
    rgb[sea] = np.stack([0.55 - 0.45 * d, 0.85 - 0.5 * d, 0.85 - 0.25 * d], -1)[sea]
    rgb = rgb * shade[..., None]
    Image.fromarray((np.clip(rgb, 0, 1) * 255).astype(np.uint8)).save(os.path.join(WORK, "hreal_preview.png"))
    pal = {10: (40, 110, 40), 20: (150, 150, 60), 30: (170, 190, 90), 40: (200, 180, 90), 50: (200, 60, 60),
           60: (220, 210, 170), 80: (40, 80, 160), 90: (60, 160, 160), 95: (20, 90, 70)}
    c4 = cov5[::4, ::4]
    img = np.zeros(c4.shape + (3,), np.uint8)
    for k, v in pal.items(): img[c4 == k] = v
    Image.fromarray(img).save(os.path.join(WORK, "cover_preview.png"))


if __name__ == "__main__":
    main()
