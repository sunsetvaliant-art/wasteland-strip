# 0.2.90: the bandit patrols' road network (assets/roads/patrol_graph.json) from the road graph: only the main roads,
# the country roads and tracks (no residential, living or service streets); the graph's short pieces (it's cut at
# every block) joined end to end through every junction that only has two roads at it, so each edge runs junction
# to junction. Ends within 1.5 m are the same junction.
import json, math, os
from collections import defaultdict
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
KEEP = {"motorway", "motorway_link", "trunk", "trunk_link", "primary", "primary_link", "secondary", "secondary_link",
        "tertiary", "tertiary_link", "unclassified", "track"}
RANKC = ["motorway", "trunk", "primary", "secondary", "motorway_link", "trunk_link", "primary_link", "secondary_link",
         "tertiary", "tertiary_link", "unclassified", "track"]
g = json.load(open(ROOT + "/assets/roads/rg_graph.json"))
snap = {}
ids = {}
JUN = [(j["id"], j["pos"], float(j.get("r", 10.0) or 10.0)) for j in g.get("junctions", [])]
jgrid = defaultdict(list)
for (jid, jp, jr) in JUN: jgrid[(int(jp[0] // 100), int(jp[2] // 100))].append((jid, jp, jr))
def node_id(i, p):
    # a junction the graph names (the roads are cut back from its middle, so their ends don't meet): by name;
    # an unnamed end near a junction belongs to it too
    if i is None:
        best, bd = None, 1e9
        gx, gz = int(p[0] // 100), int(p[2] // 100)
        for dx in (-1, 0, 1):
            for dz in (-1, 0, 1):
                for (jid, jp, jr) in jgrid.get((gx + dx, gz + dz), ()):
                    d = math.hypot(jp[0] - p[0], jp[2] - p[2])
                    if d < jr + 14.0 and d < bd: best, bd = jid, d
        i = best
    if i is not None:
        if i not in ids: ids[i] = "j" + str(i)
        return ids[i]
    return node(p)
def node(p):
    k = (round(p[0] / 6.0), round(p[2] / 6.0))
    for dx in (-1, 0, 1):
        for dz in (-1, 0, 1):
            kk = (k[0] + dx, k[1] + dz)
            if kk in snap: return snap[kk]
    snap[k] = len(snap)
    return snap[k]
E = []
for e in g["edges"]:
    if e["cls"] not in KEEP or len(e["pts"]) < 2: continue
    pts = [list(map(float, q)) for q in e["pts"]]
    a, b = node_id(e.get("a"), pts[0]), node_id(e.get("b"), pts[-1])
    if a == b: continue
    ow = int(e.get("rev", 1)) == 0 and e["cls"].startswith("motorway")
    E.append({"cls": e["cls"], "ow": ow, "pts": pts, "a": a, "b": b, "dead": False})
# loose ends (a road whose junction the graph lost, a junction with only side streets kept off it) joined to the
# nearest other junction within 30 m
npos = defaultdict(list)
for e in E:
    npos[e["a"]].append(e["pts"][0]); npos[e["b"]].append(e["pts"][-1])
deg = defaultdict(int)
for e in E: deg[e["a"]] += 1; deg[e["b"]] += 1
par = {}
def find(n):
    while par.get(n, n) != n: n = par[n]
    return n
ngrid = defaultdict(list)
for n, ps in npos.items():
    for q in ps: ngrid[(int(q[0] // 30), int(q[2] // 30))].append((n, q))
other = {}
for e in E: other.setdefault(e["a"], set()).add(e["b"]); other.setdefault(e["b"], set()).add(e["a"])
for n, ps in npos.items():
    if deg[n] != 1: continue
    q = ps[0]
    best, bd = None, 30.0
    gx, gz = int(q[0] // 30), int(q[2] // 30)
    for dx in (-1, 0, 1):
        for dz in (-1, 0, 1):
            for (m, r) in ngrid.get((gx + dx, gz + dz), ()):
                if m == n or m in other.get(n, ()): continue
                d = math.hypot(r[0] - q[0], r[2] - q[2])
                if d < bd: best, bd = m, d
    if best is not None:
        a, b = find(n), find(best)
        if a != b: par[a] = b
for e in E:
    e["a"] = find(e["a"]); e["b"] = find(e["b"])
    if e["a"] == e["b"]: e["dead"] = True
inc = defaultdict(list)
for i, e in enumerate(E):
    if e["dead"]: continue
    inc[e["a"]].append(i); inc[e["b"]].append(i)
# join through degree-2 junctions
changed = True
while changed:
    changed = False
    for n, lst in list(inc.items()):
        lst = [i for i in lst if not E[i]["dead"]]
        inc[n] = lst
        if len(lst) != 2: continue
        i, j = lst
        if i == j: continue
        ei, ej = E[i], E[j]
        if ei["ow"] != ej["ow"]: continue
        # orient: ei ends at n, ej starts at n
        if ei["b"] != n:
            if ei["ow"]: continue
            ei["pts"].reverse(); ei["a"], ei["b"] = ei["b"], ei["a"]
        if ej["a"] != n:
            if ej["ow"]: continue
            ej["pts"].reverse(); ej["a"], ej["b"] = ej["b"], ej["a"]
        if ei["b"] != n or ej["a"] != n: continue
        if ej["b"] == ei["a"]: continue            # a loop: leave it
        ei["pts"] = ei["pts"] + ej["pts"][1:]
        ei["b"] = ej["b"]
        ei["cls"] = min(ei["cls"], ej["cls"], key=lambda c: RANKC.index(c))
        ej["dead"] = True
        inc[ej["b"]] = [i if k == j else k for k in inc[ej["b"]]]
        inc[n] = []
        changed = True
# only the networks big enough to patrol (20 roads or more joined up); dead ends stay (they turn round in them)
adj = defaultdict(list)
for i, e in enumerate(E):
    if not e["dead"]: adj[e["a"]].append(e["b"]); adj[e["b"]].append(e["a"])
seen = {}
cid = 0
sizes = defaultdict(int)
for n0 in adj:
    if n0 in seen: continue
    st = [n0]; seen[n0] = cid
    while st:
        n = st.pop()
        for m in adj[n]:
            if m not in seen: seen[m] = cid; st.append(m)
    cid += 1
for e in E:
    if not e["dead"]: sizes[seen[e["a"]]] += 1
for e in E:
    if not e["dead"] and sizes[seen[e["a"]]] < 20: e["dead"] = True
nid = {}
for e in E:
    for k in ("a", "b"):
        if e[k] not in nid: nid[e[k]] = len(nid)
out = []
for e in E:
    if e["dead"]: continue
    # thin the points to about every 6 m
    P = [e["pts"][0]]
    for q in e["pts"][1:-1]:
        if math.dist(q, P[-1]) >= 6.0: P.append(q)
    P.append(e["pts"][-1])
    out.append({"cls": e["cls"], "ow": e["ow"], "a": nid[e["a"]], "b": nid[e["b"]], "pts": [[round(v, 2) for v in q] for q in P]})
json.dump({"edges": out}, open(ROOT + "/assets/roads/patrol_graph.json", "w"))
L = sum(sum(math.dist(e["pts"][i], e["pts"][i + 1]) for i in range(len(e["pts"]) - 1)) for e in out)
print("patrol graph: %d edges, %.0f km, mean %.0f m" % (len(out), L / 1000, L / max(len(out), 1)))
