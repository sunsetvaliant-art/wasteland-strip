"""Generator 2 (0.2.125): the rock kit. Poly Haven's scanned Namaqualand granite (CC0: namaqualand_boulder_02..06,
namaqualand_boulders_01, namaqualand_cliff_01/02; Namaqualand's weathered granite domes and tors are the same rock and
the same weathering as Magnetic Island's) cut down to a few thousand triangles each, the scan's colour carried onto the
vertices (so the stains and lichen patches stay), made 1 m across (base at y = 0, centred), saved as .glb.
usage: python3 rock_kit.py SRC_DIR   (SRC_DIR holds the 1k glTF downloads, one folder per asset)"""
import os, sys, json
import numpy as np, trimesh, fast_simplification
from PIL import Image
from scipy.spatial import cKDTree

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "ph", "rocks")
KIT = [("namaqualand_boulder_02", 2600), ("namaqualand_boulder_03", 2600), ("namaqualand_boulder_04", 2600),
       ("namaqualand_boulder_05", 2600), ("namaqualand_boulder_06", 2600), ("namaqualand_boulders_01", 3200),
       ("namaqualand_cliff_01", 6000), ("namaqualand_cliff_02", 7000)]


def main(src):
    os.makedirs(OUT, exist_ok=True)
    info = []
    for i, (name, tris) in enumerate(KIT):
        d = os.path.join(src, name)
        sc = trimesh.load(os.path.join(d, name + "_1k.gltf"), force="scene")
        m = trimesh.util.concatenate([g.apply_transform(sc.graph.get(n)[0]) if False else g for n, g in sc.geometry.items()]) if len(sc.geometry) > 1 else list(sc.geometry.values())[0]
        # (scene transforms: bake them)
        m = sc.dump(concatenate=True) if hasattr(sc, "dump") else m
        v = np.asarray(m.vertices, np.float64); f = np.asarray(m.faces)
        uv = getattr(m.visual, "uv", None)
        tex = Image.open(os.path.join(d, "textures", name + "_diff_1k.jpg")).convert("RGB")
        ta = np.asarray(tex).astype(np.float32) / 255.0
        if uv is not None and len(uv) == len(v):
            px = np.clip((uv[:, 0] % 1.0) * (ta.shape[1] - 1), 0, ta.shape[1] - 1).astype(int)
            py = np.clip((1 - uv[:, 1] % 1.0) * (ta.shape[0] - 1), 0, ta.shape[0] - 1).astype(int)
            col = ta[py, px]
        else:
            col = np.full((len(v), 3), 0.55, np.float32)
        v2, f2 = fast_simplification.simplify(v.astype(np.float32), f.astype(np.int32), target_reduction=max(0.0, 1.0 - tris / len(f)))
        _, idx = cKDTree(v).query(v2, k=6)
        c2 = col[idx].mean(axis=1)
        # towards the grey-pink of the island's granite, a little (the Karoo's are browner)
        lum = (c2 @ np.array([0.3, 0.59, 0.11]))[:, None]
        c2 = np.clip((c2 * 0.5 + lum * np.array([1.04, 0.99, 0.96]) * 0.5) * 1.25, 0, 1)      # (lighter: the island's granite is pale)
        # 1 m across, base at 0, centred
        mn, mx = v2.min(0), v2.max(0)
        span = max(mx[0] - mn[0], mx[2] - mn[2])
        v2 = (v2 - np.array([(mn[0] + mx[0]) / 2, mn[1], (mn[2] + mx[2]) / 2])) / span
        out = trimesh.Trimesh(v2, f2, vertex_colors=(np.c_[c2, np.ones(len(c2))] * 255).astype(np.uint8), process=True)
        out.export(os.path.join(OUT, "mag_rock_%d.glb" % i))
        # the far copy: a tenth of the triangles (drawn past ~120 m)
        v3, f3 = fast_simplification.simplify(v2.astype(np.float32), np.asarray(out.faces, np.int32), target_reduction=0.88)
        _, idx3 = cKDTree(np.asarray(out.vertices)).query(v3)
        far = trimesh.Trimesh(v3, f3, vertex_colors=np.asarray(out.visual.vertex_colors)[idx3], process=True)
        far.export(os.path.join(OUT, "mag_rock_%d_far.glb" % i))
        info.append({"kind": i, "src": name, "tris": int(len(f2)), "height": round(float(v2[:, 1].max()), 3)})
        print(i, name, len(f), "->", len(f2), "height/width %.2f" % v2[:, 1].max())
    json.dump(info, open(os.path.join(OUT, "kit.json"), "w"), indent=1)


if __name__ == "__main__":
    main(sys.argv[1])
