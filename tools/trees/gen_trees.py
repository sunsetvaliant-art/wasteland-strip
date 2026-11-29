"""0.2.78: Australian trees generated in Blender (bpy), so the Tweed's bush is gums and paperbarks, not stock trees.
Each tree: a trunk and limbs as tapered tubes (bark texture tiled up them), twigs ending in leaf-spray cards (the
atlases from make_tree_tex.py) that hang and face out of the crown. Vertex colour carries the wind: r = how far it
bends (0 at the foot of the trunk, ~0.25 on the limbs, 1 on the leaves), g = a phase so neighbours don't sway together.
  spottedgum  tall straight pale trunk, small high open crown       (forest, open)
  ghostgum    white, leaning, a wide twisting open crown              (open country, paddock trees)
  redgum      grey, heavier limbs from lower down, a broad crown      (forest, open)
  paperbark   papery cream trunk, a dense upright bushy crown         (wet ground, creeks, swamps)
usage: python3 tools/trees/gen_trees.py TEXDIR OUTDIR [key ...]   -> OUTDIR/<key>_<n>.glb (n = variant)"""
import math, os, random, sys, zlib
import bpy, bmesh
from mathutils import Vector, Matrix, Quaternion

TEX, OUT = sys.argv[1], sys.argv[2]
ONLY = sys.argv[3:]
os.makedirs(OUT, exist_ok=True)

SPECIES = {
    # height, trunk radius at the foot, crown starts (fraction), limbs, limb length (fraction of height), limb angle
    # off vertical (deg), limb rise, sub-branches, leaf cards per tip, card size, bark, leaf, lean (deg), wiggle
    "spottedgum": dict(h=26.0, r=0.45, crown=0.6, limbs=(5, 7), limb_len=0.27, limb_ang=(25, 45), rise=0.5, subs=(3, 5), cards=(7, 10), card=2.4, bark="bark_spotted", leaf="eucalypt_leaf", lean=4, wig=0.05, bark_v=2.4),
    "ghostgum": dict(h=16.0, r=0.4, crown=0.38, limbs=(5, 7), limb_len=0.42, limb_ang=(35, 65), rise=0.3, subs=(3, 5), cards=(7, 10), card=2.2, bark="bark_ghost", leaf="eucalypt_leaf", lean=10, wig=0.14, bark_v=2.0),
    "redgum": dict(h=22.0, r=0.58, crown=0.42, limbs=(5, 7), limb_len=0.36, limb_ang=(30, 55), rise=0.4, subs=(3, 5), cards=(8, 11), card=2.5, bark="bark_redgum", leaf="eucalypt_leaf", lean=5, wig=0.09, bark_v=2.2),
    "paperbark": dict(h=12.0, r=0.34, crown=0.32, limbs=(6, 8), limb_len=0.34, limb_ang=(15, 35), rise=0.75, subs=(4, 6), cards=(9, 13), card=1.8, bark="bark_paper", leaf="paperbark_leaf", lean=6, wig=0.1, bark_v=1.6),
}
VARIANTS = 2


def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name, tex, alpha):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes["Principled BSDF"]
    img = bpy.data.images.load(os.path.join(TEX, tex + "_alb.png"))
    ti = nt.nodes.new("ShaderNodeTexImage"); ti.image = img
    nt.links.new(ti.outputs["Color"], bsdf.inputs["Base Color"])
    if alpha:
        nt.links.new(ti.outputs["Alpha"], bsdf.inputs["Alpha"])
        m.blend_method = "CLIP" if hasattr(m, "blend_method") else m.blend_method
        try:
            m.surface_render_method = "DITHERED"
        except Exception:
            pass
    nimg = bpy.data.images.load(os.path.join(TEX, tex + "_nrm.png"))
    nimg.colorspace_settings.name = "Non-Color"
    tn = nt.nodes.new("ShaderNodeTexImage"); tn.image = nimg
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    bsdf.inputs["Roughness"].default_value = 0.85 if not alpha else 0.6
    return m


class Tree:
    def __init__(self, sp, seed):
        self.sp = sp
        self.r = random.Random(seed)
        self.bm_bark = bmesh.new()
        self.bm_leaf = bmesh.new()
        for b in (self.bm_bark, self.bm_leaf):
            b.loops.layers.uv.new("UVMap")
        self.cb = self.bm_bark.verts.layers.float_color.new("Col")
        self.cl = self.bm_leaf.verts.layers.float_color.new("Col")
        self.uvb = self.bm_bark.loops.layers.uv["UVMap"]
        self.uvl = self.bm_leaf.loops.layers.uv["UVMap"]
        self.tips = []           # (pos, dir, phase)
        self.crown_c = Vector((0, 0, sp["h"] * (sp["crown"] + 1.0) * 0.5 + sp["h"] * 0.05))

    # a tapered tube along a list of points
    def tube(self, pts, r0, r1, flex0, flex1, phase, sides):
        bm = self.bm_bark
        rings = []
        L = 0.0
        acc = [0.0]
        for i in range(1, len(pts)):
            L += (pts[i] - pts[i - 1]).length
            acc.append(L)
        up = Vector((0, 0, 1))
        prev_side = None
        for i, p in enumerate(pts):
            t = acc[i] / max(L, 1e-6)
            d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            side = (up.cross(d) if abs(d.dot(up)) < 0.95 else Vector((1, 0, 0)).cross(d)).normalized()
            if prev_side is not None and side.dot(prev_side) < 0: side = -side
            prev_side = side
            other = d.cross(side).normalized()
            rad = r0 + (r1 - r0) * t
            if i == 0 and flex0 == 0.0: rad *= 1.35          # the flare at the foot
            ring = []
            for k in range(sides):
                a = 2 * math.pi * k / sides
                v = bm.verts.new(p + (side * math.cos(a) + other * math.sin(a)) * rad)
                v[self.cb] = (flex0 + (flex1 - flex0) * t, phase, 0.0, 1.0)
                ring.append(v)
            rings.append((ring, acc[i]))
        circ = 2 * math.pi * max(r0, 0.05)
        for i in range(len(rings) - 1):
            ra, la = rings[i]; rb, lb = rings[i + 1]
            for k in range(sides):
                k2 = (k + 1) % sides
                f = bm.faces.new((ra[k], ra[k2], rb[k2], rb[k]))
                us = (k / sides, (k + 1) / sides, (k + 1) / sides, k / sides)
                vs = (la, la, lb, lb)
                for lp, u, v in zip(f.loops, us, vs):
                    lp[self.uvb].uv = (u * max(1, round(circ / 0.8)), v / self.sp["bark_v"])

    def path(self, start, d, length, n, wig, rise):
        pts = [start.copy()]
        p = start.copy()
        d = d.normalized()
        for i in range(n):
            d = (d + Vector((self.r.gauss(0, wig), self.r.gauss(0, wig), self.r.gauss(0, wig) + rise * 0.06))).normalized()
            p = p + d * (length / n)
            pts.append(p.copy())
        return pts

    def leafcards(self, pos, d, phase, n):
        sp = self.sp
        bm = self.bm_leaf
        for i in range(n):
            s = sp["card"] * self.r.uniform(0.75, 1.2)
            yaw = self.r.uniform(0, 2 * math.pi)
            off = Vector((self.r.gauss(0, 0.5), self.r.gauss(0, 0.5), self.r.gauss(0, 0.35))) * sp["card"] * 0.5
            top = pos + off
            # card hangs from its top edge, tilted out a little
            right = Vector((math.cos(yaw), math.sin(yaw), 0)) * s * 0.5
            tilt = self.r.uniform(0.0, 0.5)
            down = (Vector((0, 0, -1)) + Vector((-math.sin(yaw), math.cos(yaw), 0)) * tilt).normalized() * s
            q = [top - right, top + right, top + right + down, top - right + down]
            vs = [bm.verts.new(v) for v in q]
            for j, v in enumerate(vs):
                v[self.cl] = (0.55 if j < 2 else 1.0, phase, 0.0, 1.0)
            f = bm.faces.new(vs)
            cell = self.r.randrange(4)
            cu, cv = (cell % 2) * 0.5, (cell // 2) * 0.5
            # (the atlas's sprays hang from the top of each cell; v flipped for Blender)
            uvs = [(cu, 1 - cv), (cu + 0.5, 1 - cv), (cu + 0.5, 0.5 - cv), (cu, 0.5 - cv)]
            if self.r.random() < 0.5: uvs = [uvs[1], uvs[0], uvs[3], uvs[2]]
            for lp, uv in zip(f.loops, uvs):
                lp[self.uvl].uv = uv

    def grow(self):
        sp, r = self.sp, self.r
        H = sp["h"] * r.uniform(0.85, 1.12)
        lean = math.radians(sp["lean"]) * r.uniform(0.3, 1.0)
        la = r.uniform(0, 2 * math.pi)
        d0 = Vector((math.sin(lean) * math.cos(la), math.sin(lean) * math.sin(la), math.cos(lean)))
        trunk = self.path(Vector((0, 0, -0.3)), d0, H * 0.98, 14, sp["wig"] * 0.6, 0.6)
        R0 = sp["r"] * r.uniform(0.85, 1.15)
        self.tube(trunk, R0, R0 * 0.32, 0.0, 0.2, r.random(), 12)
        nl = r.randint(*sp["limbs"])
        for i in range(nl):
            t = sp["crown"] + (0.92 - sp["crown"]) * (i + r.uniform(0, 0.8)) / nl
            k = min(int(t * (len(trunk) - 1)), len(trunk) - 2)
            p = trunk[k].lerp(trunk[k + 1], t * (len(trunk) - 1) - k)
            ang = math.radians(r.uniform(*sp["limb_ang"]))
            yaw = r.uniform(0, 2 * math.pi) + i * 2.4
            d = Vector((math.sin(ang) * math.cos(yaw), math.sin(ang) * math.sin(yaw), math.cos(ang)))
            ll = H * sp["limb_len"] * r.uniform(0.7, 1.15) * (1.15 - 0.4 * (t - sp["crown"]))
            rl = R0 * (1.0 - t) * r.uniform(0.55, 0.8) + 0.04
            ph = r.random()
            limb = self.path(p, d, ll, 7, sp["wig"], sp["rise"])
            self.tube(limb, rl, rl * 0.3, 0.2 * t, 0.45, ph, 8)
            ns = r.randint(*sp["subs"])
            for j in range(ns):
                tt = r.uniform(0.35, 0.95)
                kk = min(int(tt * (len(limb) - 1)), len(limb) - 2)
                q = limb[kk].lerp(limb[kk + 1], tt * (len(limb) - 1) - kk)
                dl = (limb[-1] - limb[0]).normalized()
                ds = (dl + Vector((r.gauss(0, 0.7), r.gauss(0, 0.7), r.uniform(-0.1, 0.5)))).normalized()
                sl = ll * r.uniform(0.35, 0.6)
                sub = self.path(q, ds, sl, 4, sp["wig"] * 1.4, sp["rise"])
                rs = rl * 0.45 * (1.0 - tt * 0.5) + 0.02
                self.tube(sub, rs, 0.02, 0.45, 0.8, ph, 5)
                self.leafcards(sub[-1], ds, ph, r.randint(*sp["cards"]))
                self.leafcards(sub[len(sub) // 2], ds, ph, max(1, r.randint(*sp["cards"]) // 3))
            self.leafcards(limb[-1], d, ph, r.randint(*sp["cards"]))

    def build(self, name):
        objs = []
        for bm, mat, nm in ((self.bm_bark, material(name + "_bark", self.sp["bark"], False), "bark"),
                            (self.bm_leaf, material(name + "_leaf", self.sp["leaf"], True), "leaf")):
            me = bpy.data.meshes.new(name + "_" + nm)
            bm.normal_update()
            bm.to_mesh(me)
            bm.free()
            me.materials.append(mat)
            ca = me.color_attributes.get("Col")
            if ca:
                me.color_attributes.active_color = ca
                me.color_attributes.render_color_index = me.color_attributes.find("Col")
            ob = bpy.data.objects.new(name + "_" + nm, me)
            bpy.context.scene.collection.objects.link(ob)
            if nm == "leaf":
                # leaves lit as one soft mass: normals pointing out of the crown, not the flat cards' own
                me.shade_smooth() if hasattr(me, "shade_smooth") else None
                cn = []
                for lp in me.loops:
                    p = me.vertices[lp.vertex_index].co
                    n = (p - self.crown_c)
                    n.z *= 0.6
                    n = n.normalized() if n.length > 1e-4 else Vector((0, 0, 1))
                    cn.append(n)
                try:
                    me.normals_split_custom_set(cn)
                except Exception as e:
                    print("custom normals", e)
            else:
                for poly in me.polygons: poly.use_smooth = True
            objs.append(ob)
        return objs


def export(path):
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_vertex_color="ACTIVE", export_all_vertex_colors=False,
                              export_normals=True, export_yup=True, export_apply=True, export_image_format="AUTO")


if __name__ == "__main__":
    for key, sp in SPECIES.items():
        if ONLY and key not in ONLY: continue
        for v in range(VARIANTS):
            clear()
            t = Tree(sp, zlib.crc32(("%s/%d" % (key, v)).encode()))       # (not hash(): it changes every run)
            t.grow()
            nb, nl = len(t.bm_bark.faces), len(t.bm_leaf.faces)
            objs = t.build(key)
            out = os.path.join(OUT, "%s_%d.glb" % (key, v))
            export(out)
            print("TREE", key, v, "bark faces", nb, "leaf cards", nl, "->", out)
