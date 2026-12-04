"""0.2.108: checks the island's generated layout for things that would look wrong in the game"""
import json, math, sys, importlib.util, collections
import numpy as np
from scipy.spatial import cKDTree
spec = importlib.util.spec_from_file_location('g', '/home/claude/game/tools/tropic/gen_island.py'); g = importlib.util.module_from_spec(spec); spec.loader.exec_module(g)
W = '/home/claude/game/assets/world/tropic/'
h = g.load('h5g'); land = g.load('land5'); river = g.load('river5'); dl = g.load('dl5')
roads = json.load(open('/tmp/trop/roads.json'))['lines']; lots = json.load(open(W + 'buildings.json'))['lots']
feats = json.load(open(W + 'features.json')); mar = json.load(open(W + 'marine.json')); rf = json.load(open(W + 'roadfurn.json'))
H = lambda x, z: float(g.sample(h, [x], [z])[0])
def at(a, x, z): return a[int(np.clip((z - g.Z0) / 5, 0, g.N5 - 1)), int(np.clip((x - g.X0) / 5, 0, g.N5 - 1))]
bad = collections.defaultdict(list)
# road points with half widths
RP, RH, RK = [], [], []
for l in roads:
    p = np.asarray(l['pts']); RP.append(p); RH += [g.KIND[l['kind']]['hs']] * len(p); RK += [l['kind']] * len(p)
RP = np.concatenate(RP); RH = np.array(RH); rt = cKDTree(RP)
def road_clear(x, z, r=0.0):
    """distance from (x, z) to the nearest road's edge (negative: on it)"""
    idx = rt.query_ball_point([x, z], 40 + r)
    if not idx: return 99.0
    d = np.hypot(RP[idx, 0] - x, RP[idx, 1] - z) - RH[idx]
    return float(d.min())
# ---- roads: grades, in the sea
for l in roads:
    p = np.asarray(l['pts']); y = np.asarray(l['y']); br = np.asarray(l['bridge'])
    s = np.hypot(*np.diff(p, axis=0).T); gr = np.abs(np.diff(y)) / np.maximum(s, 0.1)
    lim = g.KIND[l['kind']]['gmax'] * 1.15
    if gr.max() > lim: bad['road too steep'].append((l['kind'], round(float(gr.max()), 3), [round(float(v)) for v in p[int(np.argmax(gr))]]))
    for k in range(0, len(p), 3):
        if not br[k] and not at(land, *p[k]): bad['road over the sea'].append((l['kind'], [round(float(v)) for v in p[k]])); break
# ---- lots
LP = np.array([[l[1], l[2]] for l in lots]); lt = cKDTree(LP)
for i, l in enumerate(lots):
    x, z, yaw, w, d = l[1], l[2], l[3], l[4], l[5]
    c, s_ = math.cos(yaw), math.sin(yaw)
    corners = [(x + lx * c + lz * s_, z - lx * s_ + lz * c) for lx in (-w / 2, 0, w / 2) for lz in (-d / 2, 0, d / 2)]
    if min(road_clear(*q) for q in corners) < 0.3: bad['building on a road'].append((l[0], round(x), round(z)))
    if min(H(*q) for q in corners) < 1.5 or not all(at(land, *q) for q in corners): bad['building in the water'].append((l[0], round(x), round(z)))
    for j in lt.query_ball_point([x, z], max(w, d)):
        if j <= i: continue
        o = lots[j]
        if math.hypot(o[1] - x, o[2] - z) < (min(w, d) + min(o[4], o[5])) * 0.45: bad['buildings overlapping'].append((l[0], o[0], round(x), round(z)))
    # facing: its front (+z local) towards the nearest road
    if l[0] not in ('shed', 'warehouse', 'machine_shed'):
        # some road within d/2 + 25 m out in front of it
        fx, fz = s_, c
        idx = rt.query_ball_point([x, z], d / 2 + 25)
        ok_ = False
        for k in idx:
            vx, vz = RP[k, 0] - x, RP[k, 1] - z; vl = math.hypot(vx, vz) or 1
            if (fx * vx + fz * vz) / vl > 0.6: ok_ = True; break
        if not ok_: bad['building facing away from its road'].append((l[0], round(x), round(z)))
    for f in feats:
        if f['kind'] in ('tramway', 'seawall'): continue
        if math.hypot(f['x'] - x, f['z'] - z) < math.hypot(f['w'], f['d']) / 2 * 0.8: bad['building on a feature'].append((l[0], f['kind'], round(x), round(z)))
# tramway through buildings
for f in feats:
    if f['kind'] == 'tramway':
        for q in f['pts'][::2]:
            for j in lt.query_ball_point([q[0], q[2]], 12):
                bad['building on the tramway'].append((lots[j][0], round(q[0]), round(q[2])))
# ---- poles and signs
for p in rf['poles']:
    if road_clear(p[0], p[1]) < 0.2: bad['pole on a road'].append((round(p[0]), round(p[1])))
    if H(p[0], p[1]) < 0.5 or not at(land, p[0], p[1]): bad['pole in water'].append((round(p[0]), round(p[1])))
    for j in lt.query_ball_point([p[0], p[1]], 20):
        o = lots[j]
        if math.hypot(o[1] - p[0], o[2] - p[1]) < min(o[4], o[5]) * 0.5: bad['pole in a building'].append((o[0], round(p[0]), round(p[1])))
for s in rf['signs']:
    if road_clear(s[1], s[2]) < 0.2: bad['sign on a road'].append((s[0], round(s[1]), round(s[2])))
    if not at(land, s[1], s[2]): bad['sign in water'].append((s[0], round(s[1]), round(s[2])))
# ---- boats
BT = {'inflatable': 0.3, 'tinny': 0.4, 'punt': 0.35, 'runabout': 0.8, 'fishing': 1.5, 'cruiser': 1.5, 'yacht_s': 1.6, 'superyacht': 3.4}
BL = {'inflatable': 3.9, 'tinny': 3.7, 'punt': 4.6, 'runabout': 8.4, 'fishing': 11.5, 'cruiser': 15.0, 'yacht_s': 7.5, 'superyacht': 40.0}
for i, b in enumerate(mar['boats']):
    dep = 0.1 - H(b['x'], b['z'])
    if dep < BT[b['hull']] + 0.2: bad['boat aground'].append((b['hull'], round(b['x']), round(b['z']), round(dep, 1)))
    for j, o in enumerate(mar['boats'][i + 1:]):
        if math.hypot(o['x'] - b['x'], o['z'] - b['z']) < (BL[b['hull']] + BL[o['hull']]) * 0.3: bad['boats overlapping'].append((b['hull'], o['hull'], round(b['x']), round(b['z'])))
for st in mar['structures']:
    a, b = st['a'], st['b']
    if not at(land, a[0], a[2]): bad['jetty root in the water'].append((st['kind'], st['town']))
    if 0.1 - H(b[0], b[2]) < (1.5 if st['kind'] == 'ramp' else 1.8): bad['jetty end too shallow'].append((st['kind'], st['town'], round(0.1 - H(b[0], b[2]), 1)))
# ---- features on roads / in water
for f in feats:
    if f['kind'] in ('tramway', 'seawall', 'ramp_zone'): continue
    c, s_ = math.cos(f['yaw']), math.sin(f['yaw'])
    pts = [(f['x'] + lx * c + lz * s_, f['z'] - lx * s_ + lz * c) for lx in np.linspace(-f['w'] / 2, f['w'] / 2, 5) for lz in np.linspace(-f['d'] / 2, f['d'] / 2, 5)]
    if f['kind'] != 'airstrip' and min(road_clear(*q) for q in pts) < 0.5: bad['feature on a road'].append((f['kind'], f.get('town')))
    if not all(at(land, *q) for q in pts): bad['feature in the water'].append((f['kind'], f.get('town')))
    hh = [H(*q) for q in pts]
    if max(hh) - min(hh) > 1.5 and f['kind'] not in ('airstrip',): bad['feature not level'].append((f['kind'], f.get('town'), round(max(hh) - min(hh), 1)))
print("lots %d, poles %d, signs %d, boats %d, features %d" % (len(lots), len(rf['poles']), len(rf['signs']), len(mar['boats']), len(feats)))
for k, v in bad.items():
    print("%-36s %4d  e.g. %s" % (k, len(v), v[:4]))
if not bad: print("ALL CLEAR")
