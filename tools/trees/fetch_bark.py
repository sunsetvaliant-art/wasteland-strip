"""0.2.139: photo-scanned bark for the generated trees, in place of the drawn bark (tools/trees/make_tree_tex.py).
Each bark kind gets a CC0 scan from ambientCG or Poly Haven that looks like it, with its own normal map, written over
assets/veg/gen/tex/bark_<kind>_alb.png / _nrm.png (the baked trees point at those, so nothing's rebaked).
The trees' UVs put 0.8 m of the trunk's girth across the texture and bark_v (about 1.6-2.2 m) up it, so the square scan
is stacked twice up a 1:2 texture (it keeps its proportions; furrows don't stretch). Colour: matched part of the way
(MATCH) to the drawn texture's average, so a ghost gum stays white and an ironbark black.
  albedo 1024 x 2048, normal 512 x 1024 (OpenGL), both png.
usage: python3 tools/trees/fetch_bark.py [kind ...]   (UA header or the sites 403)"""
import io, json, os, sys, zipfile, urllib.request
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "veg", "gen", "tex")
UA = {"User-Agent": "Mozilla/5.0"}
MATCH = 0.6
# kind -> (site, id). Australian trees mostly have no scan of their own: the nearest look
PICK = {
    "ghost": ("acg", "Bark009"),          # near-white smooth, faint blotches
    "scribbly": ("acg", "Bark010"),       # smooth cream, marks
    "spotted": ("ph", "bark_platanus"),   # mottled plates shed in patches
    "redgum": ("ph", "eucalyptus_bark"),  # smooth grey gum
    "moretonash": ("ph", "bark_bluegum"),
    "bloodwood": ("acg", "Bark012"),      # tessellated, cracked into blocks
    "ironbark": ("acg", "Bark001"),       # deep black furrows
    "blackbutt": ("ph", "bark_brown_01"), # stringy furrowed
    "tallow": ("acg", "Bark014"),         # fibrous, spongy
    "brushbox": ("acg", "Bark003"),       # fibrous buff
    "paper": ("acg", "Bark002"),          # papery layers
    "camphor": ("ph", "japanese_camphor_bark"),
    "fig": ("ph", "chinese_hackberry_bark"),   # smooth grey with lenticels
    "mango": ("ph", "bark_willow"),
    "mahogany": ("ph", "bark_brown_02"),
    "poinciana": ("acg", "Bark005"),      # smooth grey-green
    "frangipani": ("acg", "Bark005"),
    "kapok": ("ph", "fever_tree_bark"),   # smooth green
    "plum": ("ph", "sakura_bark"),        # cherry: banded, dark
    "slashpine": ("ph", "pine_bark"),
    "hooppine": ("ph", "japanese_cedar_bark"),
    "casuarina": ("ph", "chinese_cedar_bark"),
    "palm": ("ph", "palm_tree_bark"),      # ringed with old frond scars
    "pandanus": ("ph", "palm_tree_bark"),
    "treefern": ("ph", "japanese_cedar_bark"),
    "greymangrove": ("ph", "eucalyptus_bark"),
    "redmangrove": ("ph", "bark_willow_02"),
    "rivermangrove": ("acg", "Bark004"),
    "vine": ("ph", "bark_brown_02"),
    "banksia": ("ph", "jolcham_oak_bark_01"),
}
_cache = {}


def get(url):
    return urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=180).read()


def fetch(site, aid):
    if (site, aid) in _cache: return _cache[(site, aid)]
    if site == "acg":
        z = zipfile.ZipFile(io.BytesIO(get("https://ambientcg.com/get?file=%s_2K-JPG.zip" % aid)))
        def pick(suf):
            for n in z.namelist():
                if n.endswith("_%s.jpg" % suf): return Image.open(io.BytesIO(z.read(n)))
        col, nrm = pick("Color"), pick("NormalGL")
    else:
        files = json.loads(get("https://api.polyhaven.com/files/%s" % aid))
        col = Image.open(io.BytesIO(get(files["Diffuse"]["2k"]["jpg"]["url"])))
        nrm = Image.open(io.BytesIO(get(files["nor_gl"]["2k"]["jpg"]["url"])))
    _cache[(site, aid)] = (col.convert("RGB").resize((1024, 1024), Image.LANCZOS), nrm.convert("RGB").resize((512, 512), Image.LANCZOS))
    return _cache[(site, aid)]


def stack(im):
    w, h = im.size
    out = Image.new("RGB", (w, h * 2))
    out.paste(im, (0, 0))
    out.paste(im, (0, h))
    return out


def lin(a): return np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)
def srgb(a): return np.where(a <= 0.0031308, a * 12.92, 1.055 * np.power(np.clip(a, 0, None), 1 / 2.4) - 0.055)


def main():
    kinds = sys.argv[1:] or list(PICK)
    for k in kinds:
        site, aid = PICK[k]
        alb_p = os.path.join(OUT, "bark_%s_alb.png" % k)
        old = np.asarray(Image.open(alb_p).convert("RGB"), dtype=np.float32) / 255.0
        target = lin(old).reshape(-1, 3).mean(0)
        col, nrm = fetch(site, aid)
        c = lin(np.asarray(col, dtype=np.float32) / 255.0)
        mean = c.reshape(-1, 3).mean(0)
        gain = (target / np.maximum(mean, 1e-4)) ** MATCH
        c = np.clip(c * gain, 0, 1)
        Image.fromarray((srgb(c) * 255 + 0.5).astype(np.uint8), "RGB").save("/tmp/_b.png")
        stack(Image.open("/tmp/_b.png")).save(alb_p, optimize=True)
        stack(nrm).save(os.path.join(OUT, "bark_%s_nrm.png" % k), optimize=True)
        print(k, "<-", site, aid, "gain", np.round(gain, 2))


main()
