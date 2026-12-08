"""0.2.78: the ground textures from 2K photo scans (Poly Haven and ambientCG, both CC0), packed the way Terrain3D wants:
  <name>_alb_h.png  rgb albedo, alpha height
  <name>_nrm_r.png  rgb normal (OpenGL, y up), alpha roughness
Albedo 2048 square, normals 1024 (Terrain3D needs each kind the same size: the ones kept are scaled to match).
Picked for the Tweed: kikuyu lawn, rough paddock with bare patches, rainforest leaf litter, the pale coast sand, damp
sand, the Cudgen plateau's red volcanic soil, river mud, wet mud, dark basalt for the headlands.
usage: python3 tools/fetch_ground.py [slot ...]   (downloads cached in /tmp/ground_dl)"""
import io, json, os, sys, urllib.request, zipfile
import numpy as np
from PIL import Image

G = os.path.join(os.path.dirname(__file__), "..", "assets", "ground")
DL = "/tmp/ground_dl"
N = 2048
NN = 1024          # normals + roughness at 1K: the patch has to stay under GitHub's 100 MB a file, and Terrain3D only needs
                   # each kind (albedo, normal) to match in size among themselves
UA = {"User-Agent": "Mozilla/5.0 wasteland-strip-tools"}
# slot -> (source, id, albedo multiplier rgb, roughness add)
PICK = {
    # 0.2.138: the lime lawn (Grass004) clashed with the darker grass blades over it: a muted olive lawn with dry
    # blades through it, and an olive-brown thatch with dirt showing for the rough grass (was a yellow-green moss)
    "pasture": ("acg", "Grass003", (1.0, 1.0, 1.0), 0.0),
    "rough_grass": ("ph", "grass_ground", (1.0, 1.0, 1.0), 0.0),
    "forest_floor": ("ph", "forest_leaves_03", (1.05, 1.05, 1.0), 0.0),
    # 0.2.127: fine pale beach sand (the aerial scan read as gravel close up) and damp sand of the same grain, a shade
    # darker and glossier (the old one read as brown mud)
    "sand": ("ph", "sand_03", (1.5, 1.42, 1.26), 0.3),
    "wet_sand": ("ph", "damp_beach_sand", (1.12, 1.06, 0.98), -0.45),
    "farm_soil": ("ph", "red_dirt_mud_01", (0.74, 0.67, 0.68), 0.0),
    "river_mud": ("ph", "brown_mud_02", (1.0, 1.0, 1.0), -0.05),
    "wet_mud": ("ph", "brown_mud_03", (0.9, 0.9, 0.9), -0.2),
    "mossy_rock": ("ph", "seaside_rock", (1.0, 1.0, 1.0), 0.0),     # slot 11 since 0.2.83: rock by the sea only
    # 0.2.83: the grey splotches (tools/ground_fix.py): slot 5 inland is earth and stones on the steep hillsides, slot 6
    # (was concrete, read off the photos for every pale paddock) bare ploughed paddock soil
    "hill_earth": ("ph", "forest_ground_04", (0.95, 0.92, 0.86), 0.0),
    "paddock_soil": ("ph", "farm_soil", (1.12, 1.1, 1.08), 0.0),
    # 0.2.127: not a terrain kind: Magnetic's dirt tracks (scripts/roads.gd), decomposed granite
    "dg_gravel": ("ph", "gravelly_sand", (1.12, 1.12, 1.12), 0.35),
    # 0.2.128: Magnetic Island's own ground in the Tweed's unused slots there (scripts/main.gd GROUND_MAG): dry gum
    # leaf litter under the open ironbark woodland, granite grit and stones on the hillsides between the tors, and bare
    # granite (Namaqualand's, the same rock as the boulder kit) on the steep faces, projected on the vertical
    "mag_litter": ("ph", "dry_decay_leaves", (1.0, 0.98, 1.0), 0.1),
    "mag_grit": ("ph", "dry_ground_rocks", (1.0, 0.98, 0.95), 0.0),
    "mag_granite": ("ph", "rock_face", (1.3, 1.26, 1.26), 0.0),
}
KEEP = ["cane_mud", "concrete"]
SAT = {"paddock_soil": 0.5, "hill_earth": 0.8, "dg_gravel": 0.5, "mag_grit": 0.75, "mag_litter": 0.45, "mag_granite": 0.55}


def get(u):
    return urllib.request.urlopen(urllib.request.Request(u, headers=UA), timeout=120).read()


def fetch(src, aid):
    """-> dict of map name -> PIL image (albedo, normal, rough, height)"""
    d = os.path.join(DL, aid)
    os.makedirs(d, exist_ok=True)
    out = {}
    if src == "ph":
        files = json.loads(get("https://api.polyhaven.com/files/" + aid))
        for m, key in (("albedo", "Diffuse"), ("normal", "nor_gl"), ("rough", "Rough"), ("height", "Displacement")):
            fn = os.path.join(d, m + ".png")
            if not os.path.exists(fn):
                ent = files[key]["2k"]
                u = (ent.get("png") or ent.get("jpg"))["url"]
                open(fn, "wb").write(get(u))
            out[m] = Image.open(fn)
    else:
        zp = os.path.join(d, "2k.zip")
        if not os.path.exists(zp):
            open(zp, "wb").write(get("https://ambientcg.com/get?file=%s_2K-PNG.zip" % aid))
        zf = zipfile.ZipFile(zp)
        names = zf.namelist()
        for m, tag in (("albedo", "_Color"), ("normal", "_NormalGL"), ("rough", "_Roughness"), ("height", "_Displacement")):
            n = [x for x in names if tag in x]
            if n:
                out[m] = Image.open(io.BytesIO(zf.read(n[0])))
    return out


def arr(im, mode):
    im = im.convert(mode) if im.mode not in ("I;16", "I", "F") or mode != "L" else im
    if im.mode in ("I;16", "I", "F"):
        a = np.asarray(im).astype(np.float32)
        a = (a - a.min()) / max(a.max() - a.min(), 1e-6)
        return Image.fromarray((a * 255).astype(np.uint8), "L").resize((N, N), Image.LANCZOS)
    return im.resize((N, N), Image.LANCZOS)


def build(slot, src, aid, mul, rough_add):
    m = fetch(src, aid)
    alb = np.asarray(arr(m["albedo"], "RGB")).astype(np.float32) / 255.0
    alb = np.clip(alb * np.array(mul, np.float32), 0, 1)
    if slot in SAT:          # 0.2.83: some scans are far redder than the Tweed's ground: take some colour out
        lum = (alb @ np.array([0.3, 0.59, 0.11], np.float32))[..., None]
        alb = np.clip(lum + (alb - lum) * SAT[slot], 0, 1)
    h = np.asarray(arr(m["height"], "L")).astype(np.float32) / 255.0 if "height" in m else np.full((N, N), 0.5, np.float32)
    nrm = np.asarray(arr(m["normal"], "RGB")).astype(np.float32) / 255.0
    r = np.asarray(arr(m["rough"], "L")).astype(np.float32) / 255.0 if "rough" in m else np.full((N, N), 0.85, np.float32)
    r = np.clip(r + rough_add, 0.05, 1.0)
    if slot in ("pasture", "rough_grass", "forest_floor", "mag_litter"):
        r = 0.72 + 0.28 * r          # (the grass scans' roughness reads glossy: grass and litter are matt)
    a = np.dstack([alb, h])
    b = np.dstack([nrm, r])
    Image.fromarray((a * 255 + 0.5).astype(np.uint8), "RGBA").save(os.path.join(G, slot + "_alb_h.png"))
    Image.fromarray((b * 255 + 0.5).astype(np.uint8), "RGBA").resize((NN, NN), Image.LANCZOS).save(os.path.join(G, slot + "_nrm_r.png"))
    print(slot, "<-", src, aid, "mean albedo", np.round(alb.reshape(-1, 3).mean(0), 3), "rough", round(float(r.mean()), 2))


def upscale(slot):
    for suf, n in (("_alb_h.png", N), ("_nrm_r.png", NN)):
        p = os.path.join(G, slot + suf)
        im = Image.open(p)
        if im.size != (n, n):
            im.convert("RGBA").resize((n, n), Image.BICUBIC).save(p)
    print(slot, "kept, scaled to", N)


if __name__ == "__main__":
    only = sys.argv[1:]
    for slot, (src, aid, mul, ra) in PICK.items():
        if only and slot not in only: continue
        build(slot, src, aid, mul, ra)
    for slot in KEEP:
        if only and slot not in only: continue
        upscale(slot)
