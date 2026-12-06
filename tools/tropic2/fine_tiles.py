"""Generator 2 (0.2.124): the half-metre ground. Queensland Government LiDAR (DEM_TimeSeries_AllUsers ImageServer,
0.5 m bare earth, MGA zone 55) resampled onto the game's frame at 0.5 m and cut into 64 m tiles that the game streams
round the player (scripts/world/fine_ground.gd).

The game frame is the one real_base.py builds the 5 m map in: lon/lat linear about the map centre (WORK/centre.json),
x east, z south, Terrain3D vertex j at X0 + 5 j standing for the 5 m cell centred 2.5 m further on. Every half-metre
sample is put through the same mapping (a coarse lattice transformed to MGA exactly, interpolated), so the fine ground
sits on the 5 m map to the millimetre.

Each sample is the LiDAR height; where there's no LiDAR (the sea) it's the 5 m map's height, and for 8 m in from the
edge of the LiDAR the two are eased together so the fine ground runs into the coarse without a step. Tiles with no
LiDAR at all aren't stored (the game uses the 5 m map there).

Output: assets/world/<world>/fine.pak
  "FIN1", u32 tile count, f32 x0, f32 z0 (tile 0,0's corner), u32 tile samples (128), f32 spacing (0.5),
  then per tile i32 tx, i32 tz, u32 offset, u32 size; then the tiles: zstd of 128 x 128 float32 heights (row = z),
  sample (i, k) of tile (tx, tz) at (x0 + 64 tx + 0.5 k, z0 + 64 tz + 0.5 i), quantised to 1/64 m.

usage: python3 fine_tiles.py X0 Z0 X1 Z1 [world]   (game metres, snapped out to 64 m)
Licence of the data: Queensland Government, CC BY 4.0 ("Elevation data (c) State of Queensland").
"""
import os, sys, json, math, struct, time, io
import numpy as np
from scipy import ndimage
import urllib.request

sys.path.insert(0, os.path.dirname(__file__))
import real_base as rb

URL = "https://spatial-img.information.qld.gov.au/arcgis/rest/services/Elevation/DEM_TimeSeries_AllUsers/ImageServer/exportImage"
X0G = -10240.0
TILE = 64.0
NS = 128
SP = TILE / NS
FEATHER = 8.0
HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.abspath(os.path.join(HERE, "..", ".."))


def game_to_lonlat(x, z, clon, clat):
    mx = 111320.0 * math.cos(math.radians(clat))
    my = 110574.0
    east = x - X0G + 2.5 - rb.SIZE / 2
    south = z - X0G + 2.5 - rb.SIZE / 2
    return clon + east / mx, clat - south / my


def to_mga(lon, lat):
    from rasterio.warp import transform
    xs, ys = transform("EPSG:4326", "EPSG:28355", np.ravel(lon).tolist(), np.ravel(lat).tolist())
    return np.array(xs).reshape(np.shape(lon)), np.array(ys).reshape(np.shape(lat))


def fetch(x0, y0, x1, y1):
    """one export from the state's service: MGA bounds, 0.5 m pixels (at most 4096 x 2048), row 0 north"""
    import rasterio
    w, h = int(round((x1 - x0) / 0.5)), int(round((y1 - y0) / 0.5))
    q = "%s?bbox=%.1f,%.1f,%.1f,%.1f&bboxSR=28355&imageSR=28355&size=%d,%d&format=tiff&pixelType=F32&noData=-9999" \
        "&interpolation=RSP_BilinearInterpolation&f=image" % (URL, x0, y0, x1, y1, w, h)
    for attempt in range(4):
        try:
            data = urllib.request.urlopen(q, timeout=180).read()
            with rasterio.MemoryFile(data) as mf, mf.open() as d:
                a = d.read(1).astype(np.float32)
            a[a < -1000] = np.nan
            return a
        except Exception as e:
            print("  retry", attempt, e); time.sleep(3)
    raise RuntimeError("fetch failed")


def main():
    gx0, gz0, gx1, gz1 = [float(v) for v in sys.argv[1:5]]
    world = sys.argv[5] if len(sys.argv) > 5 else "magnetic"
    gx0 = math.floor(gx0 / TILE) * TILE; gz0 = math.floor(gz0 / TILE) * TILE
    gx1 = math.ceil(gx1 / TILE) * TILE; gz1 = math.ceil(gz1 / TILE) * TILE
    ntx, ntz = int((gx1 - gx0) / TILE), int((gz1 - gz0) / TILE)
    clon, clat = rb.centre()
    # the MGA box the area needs (its corners, plus a margin for the slight rotation)
    cx = np.array([gx0, gx1, gx0, gx1]); cz = np.array([gz0, gz0, gz1, gz1])
    lo, la = game_to_lonlat(cx, cz, clon, clat)
    mx, my = to_mga(lo, la)
    bx0 = math.floor((mx.min() - 30) / 0.5) * 0.5; bx1 = math.ceil((mx.max() + 30) / 0.5) * 0.5
    by0 = math.floor((my.min() - 30) / 0.5) * 0.5; by1 = math.ceil((my.max() + 30) / 0.5) * 0.5
    W, H = int((bx1 - bx0) / 0.5), int((by1 - by0) / 0.5)
    print("area %d x %d tiles, MGA %.0f %.0f %.0f %.0f (%d x %d px)" % (ntx, ntz, bx0, by0, bx1, by1, W, H))
    mos = np.full((H, W), np.nan, np.float32)
    for py in range(0, H, 2000):
        for px in range(0, W, 4000):
            w = min(4000, W - px); h = min(2000, H - py)
            x0 = bx0 + px * 0.5; y1 = by1 - py * 0.5
            t0 = time.time()
            mos[py:py + h, px:px + w] = fetch(x0, y1 - h * 0.5, x0 + w * 0.5, y1)
            print("  fetched %d,%d (%.1fs)" % (px, py, time.time() - t0))
    has = np.isfinite(mos)
    print("lidar cover %.1f%%" % (100 * has.mean()))
    # the 5 m map, for where there's no LiDAR
    h5 = np.load(os.path.join(rb.WORK, "hreal5.npy")).astype(np.float32)
    # the MGA of every 0.5 m game sample: exact on a 16 m lattice, interpolated between
    LS = 16.0
    lx = np.arange(gx0, gx1 + LS, LS); lz = np.arange(gz0, gz1 + LS, LS)
    LX, LZ = np.meshgrid(lx, lz)
    lo, la = game_to_lonlat(LX, LZ, clon, clat)
    MX, MY = to_mga(lo, la)
    tiles = {}
    mos0 = np.where(has, mos, 0.0).astype(np.float32)
    for tz in range(ntz):
        zs = gz0 + tz * TILE + np.arange(NS) * SP
        xs = gx0 + np.arange(ntx * NS) * SP
        XX, ZZ = np.meshgrid(xs, zs)
        fi = (ZZ - gz0) / LS; fj = (XX - gx0) / LS
        mxs = ndimage.map_coordinates(MX, [fi, fj], order=1)
        mys = ndimage.map_coordinates(MY, [fi, fj], order=1)
        pr = (by1 - mys) / 0.5 - 0.5; pc = (mxs - bx0) / 0.5 - 0.5
        lid = ndimage.map_coordinates(mos0, [pr, pc], order=1)
        cov = ndimage.map_coordinates(has.astype(np.float32), [pr, pc], order=1)
        coarse = ndimage.map_coordinates(h5, [(ZZ - X0G) / 5.0, (XX - X0G) / 5.0], order=1)
        good = cov > 0.999
        # metres in from the edge of the LiDAR (a strip with a 16 m margin above and below so it's seamless)
        tiles_row = []
        for tx in range(ntx):
            sl = slice(tx * NS, (tx + 1) * NS)
            if not good[:, sl].any(): continue
            tiles_row.append(tx)
        if not tiles_row: continue
        # distance to no-data, on a strip padded with the rows either side
        pad = int(FEATHER / SP) + 2
        zs2 = gz0 + tz * TILE + np.arange(-pad, NS + pad) * SP
        XX2, ZZ2 = np.meshgrid(xs, zs2)
        mxs2 = ndimage.map_coordinates(MX, [(ZZ2 - gz0) / LS, (XX2 - gx0) / LS], order=1, mode="nearest")
        mys2 = ndimage.map_coordinates(MY, [(ZZ2 - gz0) / LS, (XX2 - gx0) / LS], order=1, mode="nearest")
        cov2 = ndimage.map_coordinates(has.astype(np.float32), [(by1 - mys2) / 0.5 - 0.5, (mxs2 - bx0) / 0.5 - 0.5], order=1)
        dist = ndimage.distance_transform_edt(cov2 > 0.999) * SP
        dist = dist[pad:pad + NS]
        a = np.clip(dist / FEATHER, 0, 1)
        a = a * a * (3 - 2 * a)
        hf = np.where(good, coarse + a * (lid - coarse), coarse)
        hf = (np.round(hf * 64) / 64).astype(np.float32)
        for tx in tiles_row:
            tiles[(tx, tz)] = np.ascontiguousarray(hf[:, tx * NS:(tx + 1) * NS])
        print("  row %d/%d: %d tiles" % (tz + 1, ntz, len(tiles_row)))
    del mos, mos0
    edge_feather(tiles, gx0, gz0, ntx, ntz, h5)
    write_pak(tiles, gx0, gz0, world)


EDGE = 24.0


def edge_feather(tiles, gx0, gz0, ntx, ntz, h5):
    """ease the fine ground into the 5 m map over the last 24 m inside the edge of the area, so where the area stops
    (across the hills) there's no step between the two"""
    for (tx, tz), a in tiles.items():
        xs = gx0 + tx * TILE + np.arange(NS) * SP; zs = gz0 + tz * TILE + np.arange(NS) * SP
        XX, ZZ = np.meshgrid(xs, zs)
        d = np.minimum.reduce([XX - gx0, gx0 + ntx * TILE - SP - XX, ZZ - gz0, gz0 + ntz * TILE - SP - ZZ])
        if d.min() >= EDGE: continue
        t = np.clip(d / EDGE, 0, 1); t = t * t * (3 - 2 * t)
        coarse = ndimage.map_coordinates(h5, [(ZZ - X0G) / 5.0, (XX - X0G) / 5.0], order=1)
        tiles[(tx, tz)] = (np.round((coarse + t * (a - coarse)) * 64) / 64).astype(np.float32)


def read_pak(path):
    import zstandard
    f = open(path, "rb").read()
    mg, n, x0, z0, ns, sp = struct.unpack_from("<4sIffIf", f, 0)
    d = zstandard.ZstdDecompressor()
    tiles = {}
    for i in range(n):
        tx, tz, o, s = struct.unpack_from("<iiII", f, 24 + 16 * i)
        tiles[(tx, tz)] = np.frombuffer(d.decompress(f[o:o + s]), np.float32).reshape(ns, ns).copy()
    return tiles, x0, z0


def write_pak(tiles, gx0, gz0, world):
    import zstandard
    cz_ = zstandard.ZstdCompressor(level=19)
    out = os.path.join(GAME, "assets", "world", world)
    os.makedirs(out, exist_ok=True)
    keys = sorted(tiles)
    blobs = [cz_.compress(tiles[k].tobytes()) for k in keys]
    hdr = struct.pack("<4sIffIf", b"FIN1", len(keys), gx0, gz0, NS, SP)
    off = len(hdr) + 16 * len(keys)
    idx = b""
    for k, b in zip(keys, blobs):
        idx += struct.pack("<iiII", k[0], k[1], off, len(b)); off += len(b)
    with open(os.path.join(out, "fine.pak"), "wb") as f:
        f.write(hdr); f.write(idx)
        for b in blobs: f.write(b)
    print("fine.pak: %d tiles, %.1f MB (%.1f KB a tile)" % (len(keys), off / 1e6, off / 1e3 / max(len(keys), 1)))


if __name__ == "__main__":
    if sys.argv[1] == "feather":          # re-feather an existing pak's edges: feather X1 Z1 [world]
        world = sys.argv[4] if len(sys.argv) > 4 else "magnetic"
        tiles, x0, z0 = read_pak(os.path.join(GAME, "assets", "world", world, "fine.pak"))
        ntx = int((float(sys.argv[2]) - x0) / TILE); ntz = int((float(sys.argv[3]) - z0) / TILE)
        edge_feather(tiles, x0, z0, ntx, ntz, np.load(os.path.join(rb.WORK, "hreal5.npy")).astype(np.float32))
        write_pak(tiles, x0, z0, world)
    else:
        main()
