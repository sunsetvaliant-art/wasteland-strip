# 0.2.91: the "empty map" world: which road pieces are town side streets. Each piece in lines.bin / lines_north.bin
# carries its road's "wildness" (bake_roads.py WILD by OSM class): 0.7 residential, 0.8 living street, 1.0 service.
# Residential and living streets go; service roads go only where they're in a town (within 60 m of a residential
# street: driveways, car parks, servo lanes); out in the country they're the farm and forest tracks and stay.
# Writes assets/roads/empty_drop.json: {"lines.bin": {"tx,tz": [piece index, ...]}, "lines_north.bin": {...}}
import json, struct, math, os
from collections import Counter
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
G = 60.0

def read(path):
    b = open(path, "rb").read(); o = 0
    nt, = struct.unpack_from("<I", b, o); o += 4
    out = []
    for _ in range(nt):
        tx, tz, npc = struct.unpack_from("<iiI", b, o); o += 12
        for pi in range(npc):
            hs, sf, mk, wl, n = struct.unpack_from("<ffffI", b, o); o += 20
            pts = struct.unpack_from("<%df" % (n * 5), b, o); o += n * 20
            out.append((tx, tz, pi, wl, [(pts[k * 5], pts[k * 5 + 1]) for k in range(n)]))
    return out

res = {}
stats = Counter()
for fn in ("lines.bin", "lines_north.bin"):
    path = ROOT + "/assets/roads/" + fn
    if not os.path.exists(path): continue
    pcs = read(path)
    town = set()
    drop = {}
    for (tx, tz, pi, wl, pts) in pcs:
        if abs(wl - 0.7) < 0.02 or abs(wl - 0.8) < 0.02:
            drop.setdefault("%d,%d" % (tx, tz), []).append(pi)
            stats[(fn, "street")] += 1
            for (x, z) in pts: town.add((int(math.floor(x / G)), int(math.floor(z / G))))
    for (tx, tz, pi, wl, pts) in pcs:
        if abs(wl - 1.0) < 0.02:
            near = 0
            for (x, z) in pts:
                gx, gz = int(math.floor(x / G)), int(math.floor(z / G))
                if any((gx + dx, gz + dz) in town for dx in (-1, 0, 1) for dz in (-1, 0, 1)): near += 1
            if near * 2 >= len(pts):
                drop.setdefault("%d,%d" % (tx, tz), []).append(pi)
                stats[(fn, "town service")] += 1
            else:
                stats[(fn, "track kept")] += 1
        elif not (abs(wl - 0.7) < 0.02 or abs(wl - 0.8) < 0.02):
            stats[(fn, "main kept")] += 1
    res[fn] = drop
json.dump(res, open(ROOT + "/assets/roads/empty_drop.json", "w"))
print(dict(stats))
