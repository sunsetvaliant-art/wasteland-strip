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
    # 0.2.82: broadleaf trees on the same frame (reference: iNaturalist photos from the Northern Rivers)
    "tallowwood": dict(h=30.0, r=0.6, crown=0.55, limbs=(5, 7), limb_len=0.3, limb_ang=(25, 45), rise=0.45, subs=(3, 5), cards=(9, 12), card=2.6, bark="bark_tallow", leaf="eucalypt_leaf", lean=3, wig=0.06, bark_v=2.0),
    "brushbox": dict(h=22.0, r=0.5, crown=0.42, limbs=(6, 8), limb_len=0.32, limb_ang=(25, 45), rise=0.6, subs=(3, 5), cards=(10, 13), card=2.4, bark="bark_brushbox", leaf="brushbox_leaf", lean=3, wig=0.07, bark_v=2.0),
    "camphor": dict(h=16.0, r=0.62, crown=0.22, limbs=(5, 7), limb_len=0.5, limb_ang=(40, 68), rise=0.35, subs=(4, 6), cards=(11, 15), card=2.6, bark="bark_camphor", leaf="camphor_leaf", lean=4, wig=0.1, bark_v=1.8, flare=1.6),
    "fig": dict(h=20.0, r=1.05, crown=0.2, limbs=(7, 9), limb_len=0.7, limb_ang=(55, 80), rise=0.2, subs=(5, 7), cards=(14, 18), card=3.2, bark="bark_fig", leaf="fig_leaf", lean=2, wig=0.08, bark_v=2.4, flare=2.4),
    "poinciana": dict(h=9.0, r=0.38, crown=0.32, limbs=(6, 8), limb_len=0.7, limb_ang=(65, 82), rise=0.02, subs=(3, 5), cards=(8, 11), card=2.4, bark="bark_poinciana", leaf="poinciana_leaf", lean=4, wig=0.1, bark_v=1.8, flare=1.5),
    "jacaranda": dict(h=12.0, r=0.32, crown=0.36, limbs=(4, 6), limb_len=0.45, limb_ang=(30, 50), rise=0.5, subs=(3, 5), cards=(7, 10), card=2.2, bark="bark_poinciana", leaf="jacaranda_leaf", lean=5, wig=0.12, bark_v=1.8),
    "banksia": dict(h=9.0, r=0.3, crown=0.3, limbs=(5, 7), limb_len=0.42, limb_ang=(35, 62), rise=0.3, subs=(3, 5), cards=(8, 11), card=1.7, bark="bark_banksia", leaf="banksia_leaf", lean=8, wig=0.2, bark_v=1.6),
    "casuarina": dict(h=14.0, r=0.3, crown=0.3, limbs=(6, 8), limb_len=0.38, limb_ang=(30, 55), rise=0.2, subs=(3, 5), cards=(9, 12), card=2.3, bark="bark_casuarina", leaf="needle_leaf", lean=7, wig=0.12, bark_v=1.6),
    "cottonwood": dict(h=8.0, r=0.36, crown=0.25, limbs=(5, 7), limb_len=0.55, limb_ang=(50, 75), rise=0.15, subs=(3, 5), cards=(10, 13), card=2.0, bark="bark_banksia", leaf="cottonwood_leaf", lean=8, wig=0.16, bark_v=1.6),
    # palms and the tree fern: one trunk, a crown of fronds (ribbons, or fans on stalks)
    "bangalow": dict(form="palm", h=16.0, r=0.16, wig=0.025, lean=4, fronds=(10, 12), frond=3.6, elev=(65, -30), droop=0.35, fw=1.7, vshape=0.3, bark="bark_palm", leaf="palm_frond", bark_v=2.0),
    "cabbagepalm": dict(form="fan", h=20.0, r=0.2, wig=0.02, lean=3, fronds=(16, 22), frond=1.7, fan=2.3, elev=(70, -35), bark="bark_palm", leaf="fan_frond", bark_v=2.0),
    "coconut": dict(form="palm", h=14.0, r=0.18, wig=0.05, lean=20, fronds=(16, 20), frond=4.4, elev=(60, -35), droop=0.4, fw=1.9, vshape=0.35, bark="bark_palm", leaf="coconut_frond", bark_v=2.0),
    "treefern": dict(form="palm", h=4.0, r=0.19, wig=0.05, lean=6, fronds=(18, 22), frond=2.8, elev=(50, -20), droop=0.3, fw=2.0, vshape=0.12, bark="bark_treefern", leaf="fern_frond", bark_v=1.2),
    "pandanus": dict(form="pandanus", h=6.0, r=0.15, wig=0.1, lean=10, bark="bark_pandanus", leaf="strap_leaf", bark_v=1.2),
    # 0.2.87: the rest of the natives, the garden and orchard trees, the weeds
    "scribblygum": dict(h=14.0, r=0.36, crown=0.4, limbs=(5, 7), limb_len=0.4, limb_ang=(30, 60), rise=0.35, subs=(3, 5), cards=(7, 10), card=2.1, bark="bark_scribbly", leaf="eucalypt_leaf", lean=8, wig=0.13, bark_v=2.0),
    "ironbark": dict(h=22.0, r=0.5, crown=0.45, limbs=(5, 7), limb_len=0.34, limb_ang=(25, 50), rise=0.45, subs=(3, 5), cards=(7, 10), card=2.3, bark="bark_ironbark", leaf="eucalypt_leaf", lean=4, wig=0.08, bark_v=1.6),
    "blackbutt": dict(h=32.0, r=0.62, crown=0.56, limbs=(5, 7), limb_len=0.28, limb_ang=(25, 45), rise=0.5, subs=(3, 5), cards=(8, 11), card=2.5, bark="bark_blackbutt", leaf="eucalypt_leaf", lean=3, wig=0.05, bark_v=2.0),
    "swampmahogany": dict(h=18.0, r=0.55, crown=0.35, limbs=(6, 8), limb_len=0.38, limb_ang=(30, 58), rise=0.35, subs=(3, 5), cards=(9, 12), card=2.4, bark="bark_mahogany", leaf="brushbox_leaf", lean=6, wig=0.1, bark_v=1.8, flare=1.6),
    "hooppine": dict(h=30.0, r=0.5, crown=0.45, limbs=(11, 14), limb_len=0.17, limb_ang=(74, 88), rise=0.06, subs=(2, 3), cards=(5, 7), card=1.6, bark="bark_hooppine", leaf="hooppine_leaf", lean=1, wig=0.03, bark_v=2.0),
    "lillypilly": dict(h=10.0, r=0.3, crown=0.22, limbs=(6, 8), limb_len=0.45, limb_ang=(25, 50), rise=0.45, subs=(4, 6), cards=(12, 16), card=2.0, bark="bark_camphor", leaf="lillypilly_leaf", lean=4, wig=0.1, bark_v=1.6),
    "flametree": dict(h=12.0, r=0.36, crown=0.4, limbs=(5, 7), limb_len=0.35, limb_ang=(20, 42), rise=0.55, subs=(3, 5), cards=(8, 11), card=2.0, bark="bark_poinciana", leaf="flame_leaf", lean=3, wig=0.08, bark_v=1.8, flare=1.5),
    "mango": dict(h=12.0, r=0.5, crown=0.24, limbs=(6, 8), limb_len=0.5, limb_ang=(40, 66), rise=0.3, subs=(4, 6), cards=(14, 18), card=2.4, bark="bark_mango", leaf="mango_leaf", lean=4, wig=0.1, bark_v=1.6, flare=1.5),
    "frangipani": dict(h=5.0, r=0.2, crown=0.3, limbs=(4, 5), limb_len=0.5, limb_ang=(30, 55), rise=0.45, subs=(2, 3), cards=(3, 5), card=1.3, bark="bark_frangipani", leaf="frangipani_leaf", lean=6, wig=0.22, bark_v=1.2),
    "bottlebrush": dict(h=6.0, r=0.18, crown=0.25, limbs=(5, 7), limb_len=0.5, limb_ang=(30, 55), rise=-0.25, subs=(3, 5), cards=(8, 11), card=1.5, bark="bark_banksia", leaf="bottlebrush_leaf", lean=6, wig=0.15, bark_v=1.4),
    "macadamia": dict(h=9.0, r=0.3, crown=0.2, limbs=(6, 8), limb_len=0.45, limb_ang=(30, 55), rise=0.4, subs=(4, 6), cards=(12, 16), card=2.0, bark="bark_mango", leaf="macadamia_leaf", lean=3, wig=0.09, bark_v=1.6),
    "lantana": dict(h=2.2, r=0.05, crown=0.04, limbs=(7, 9), limb_len=0.75, limb_ang=(40, 80), rise=0.2, subs=(3, 4), cards=(5, 8), card=1.0, bark="bark_banksia", leaf="lantana_leaf", lean=6, wig=0.25, bark_v=1.0, flare=1.0),
    "banana": dict(form="palm", h=2.5, r=0.2, wig=0.03, lean=5, fronds=(7, 9), frond=3.0, elev=(70, 0), droop=0.22, fw=1.35, vshape=0.06, bark="bark_banana", leaf="banana_frond", bark_v=1.4),
    "burrawang": dict(form="palm", h=0.35, r=0.16, wig=0.02, lean=2, fronds=(14, 18), frond=1.6, elev=(55, 12), droop=0.12, fw=0.75, vshape=0.15, bark="bark_grasstree", leaf="palm_frond", bark_v=1.0),
    "grasstree": dict(form="grasstree", h=1.6, r=0.17, wig=0.06, lean=6, bark="bark_grasstree", leaf="grass_blade", bark_v=1.0),
    # 0.2.92: plantation slash pine (tall and bare, the crown in the top third), and a fallen log for the forest floor
    "slashpine": dict(h=26.0, r=0.42, crown=0.66, limbs=(9, 12), limb_len=0.2, limb_ang=(55, 82), rise=0.12, subs=(2, 3), cards=(6, 9), card=1.7, bark="bark_slashpine", leaf="needle_leaf", lean=2, wig=0.03, bark_v=2.0),
    "log": dict(form="log", h=0.6, r=0.28, wig=0.0, lean=0, bark="bark_redgum", leaf="eucalypt_leaf", bark_v=1.0),
    # 0.2.99: generated understorey in place of the imported and scanned plants (the user: "remove any non generated
    # foliage"): a ground fern (a tree fern with no trunk), an elephant ear (a few broad leaves on stalks), and a
    # rainforest shrub (a little lilly pilly)
    "groundfern": dict(form="palm", h=0.08, r=0.07, wig=0.0, lean=3, fronds=(12, 16), frond=1.25, elev=(62, 8), droop=0.38, fw=0.7, vshape=0.15, bark="bark_treefern", leaf="fern_frond", bark_v=1.0),
    "elephantear": dict(form="palm", h=0.15, r=0.06, wig=0.02, lean=4, fronds=(5, 7), frond=1.3, elev=(68, 30), droop=0.12, fw=1.05, vshape=0.05, bark="bark_banana", leaf="banana_frond", bark_v=1.0),
    "brushshrub": dict(h=1.8, r=0.05, crown=0.05, limbs=(6, 8), limb_len=0.7, limb_ang=(35, 70), rise=0.3, subs=(3, 4), cards=(6, 9), card=0.9, bark="bark_camphor", leaf="lillypilly_leaf", lean=5, wig=0.2, bark_v=1.0, flare=1.0),
    # grasses: one clump of ribbons from a point (n blades, length, width, elevation range, droop)
    "tussock": dict(form="clump", h=0.8, n=80, L=(0.5, 0.85), w=0.045, elev=(55, 86), droop=0.45, seg=3, bark="bark_grasstree", leaf="grass_blade", bark_v=1.0, lean=0, wig=0, r=0.05),
    "lomandra": dict(form="clump", h=1.0, n=55, L=(0.7, 1.1), w=0.06, elev=(40, 82), droop=0.35, seg=3, bark="bark_grasstree", leaf="grass_blade", bark_v=1.0, lean=0, wig=0, r=0.05),
    "bladygrass": dict(form="clump", h=1.2, n=60, L=(0.8, 1.3), w=0.055, elev=(72, 88), droop=0.15, seg=3, bark="bark_grasstree", leaf="grass_blade", bark_v=1.0, lean=0, wig=0, r=0.05),
    "spinifex": dict(form="clump", h=0.5, n=45, L=(0.4, 0.7), w=0.028, elev=(8, 50), droop=0.02, seg=2, bark="bark_grasstree", leaf="grass_blade", bark_v=1.0, lean=0, wig=0, r=0.05),
    # 0.2.93: the mangroves of the Tweed's estuaries. Grey (Avicennia marina): a low spreading tree, often several
    # stems, pale grey bark, and a carpet of pencil roots (pneumatophores) poking up out of the mud all round it. River
    # (Aegiceras corniculatum): a dense many-stemmed shrub on the creek banks and the landward edge. Red / stilt
    # (Rhizophora stylosa): on arching prop roots at the water's edge, aerial roots dropping from the branches.
    "greymangrove": dict(h=6.5, r=0.2, crown=0.22, limbs=(6, 8), limb_len=0.55, limb_ang=(40, 72), rise=0.3, subs=(3, 5), cards=(9, 12), card=1.6, bark="bark_greymangrove", leaf="greymangrove_leaf", lean=10, wig=0.15, bark_v=1.6, flare=1.2, stems=(1, 3)),
    "rivermangrove": dict(h=3.2, r=0.07, crown=0.1, limbs=(4, 6), limb_len=0.62, limb_ang=(25, 60), rise=0.35, subs=(2, 3), cards=(6, 8), card=1.2, bark="bark_rivermangrove", leaf="rivermangrove_leaf", lean=8, wig=0.2, bark_v=1.0, flare=1.0, stems=(2, 4)),
    # the grey mangrove's pencil roots, a patch of them on their own (scattered near you under the mangroves: in the
    # trees' own mesh they were most of the triangles out to the horizon)
    "pneu": dict(form="pneu", h=0.3, r=0.015, wig=0.0, lean=0, bark="bark_greymangrove", leaf="greymangrove_leaf", bark_v=1.0, pneu=(75, 95), pneu_r=2.6),
    "redmangrove": dict(h=7.0, r=0.19, crown=0.42, limbs=(6, 8), limb_len=0.45, limb_ang=(35, 65), rise=0.35, subs=(3, 5), cards=(11, 15), card=1.9, bark="bark_redmangrove", leaf="redmangrove_leaf", lean=6, wig=0.12, bark_v=1.4, flare=1.0, props=(10, 16), drops=(3, 6)),
    # 0.2.102: Far North Queensland. Licuala fan palms in the wet gullies; black bean, a buttressed rainforest giant;
    # beach almond, tiers of branches behind the sand; ginger, a leafy herb of the forest floor; and the vines: lianas
    # (thick woody stems twisting up into a crown, cords hanging back down out of it) and a climber wound round a trunk
    "fanpalm": dict(form="fan", h=7.5, r=0.09, wig=0.03, lean=5, fronds=(13, 17), frond=1.9, fan=2.7, elev=(75, -20), bark="bark_palm", leaf="fan_frond", bark_v=2.0),
    "blackbean": dict(h=26.0, r=0.62, crown=0.45, limbs=(6, 8), limb_len=0.34, limb_ang=(30, 55), rise=0.4, subs=(3, 5), cards=(10, 13), card=2.5, bark="bark_fig", leaf="blackbean_leaf", lean=3, wig=0.07, bark_v=2.2, flare=3.0),
    "beachalmond": dict(h=13.0, r=0.42, crown=0.28, limbs=(7, 9), limb_len=0.52, limb_ang=(76, 88), rise=0.02, subs=(3, 4), cards=(9, 12), card=2.4, bark="bark_mango", leaf="almond_leaf", lean=6, wig=0.1, bark_v=1.6, flare=1.4),
    "ginger": dict(form="palm", h=0.2, r=0.04, wig=0.02, lean=4, fronds=(8, 11), frond=2.1, elev=(84, 55), droop=0.08, fw=0.42, vshape=0.05, bark="bark_banana", leaf="banana_frond", bark_v=1.0),
    "liana": dict(form="liana", h=17.0, r=0.07, wig=0.0, lean=0, card=1.3, bark="bark_vine", leaf="vine_leaf", bark_v=1.0),
    "climber": dict(form="climber", h=12.0, r=0.5, wig=0.0, lean=0, card=0.9, bark="bark_vine", leaf="vine_leaf", bark_v=1.0),
    # 0.2.127: Magnetic Island (Queensland's regional ecosystems): coastal bloodwood (Corymbia clarksoniana), Moreton Bay
    # ash (C. tessellaris: tall, white above a dark stocking, a weeping crown), kapok (Cochlospermum gillivraei: a
    # small sparse tree, yellow flowers), Burdekin plum (Pleiogynium timorense: a dense dark crown), the native cycad
    # (Cycas media), the weeping fan palm (Livistona decora), kangaroo grass, black spear grass, samphire, salt couch
    "bloodwood": dict(h=18.0, r=0.5, crown=0.42, limbs=(5, 7), limb_len=0.38, limb_ang=(30, 58), rise=0.35, subs=(3, 5), cards=(8, 11), card=2.4, bark="bark_bloodwood", leaf="bloodwood_leaf", lean=6, wig=0.1, bark_v=1.6),
    "moretonash": dict(h=22.0, r=0.42, crown=0.5, limbs=(5, 7), limb_len=0.33, limb_ang=(25, 50), rise=0.4, subs=(3, 5), cards=(8, 11), card=2.4, bark="bark_moretonash", leaf="eucalypt_leaf", lean=5, wig=0.09, bark_v=2.2),
    "kapok": dict(h=7.0, r=0.2, crown=0.4, limbs=(4, 6), limb_len=0.42, limb_ang=(25, 45), rise=0.5, subs=(2, 4), cards=(4, 6), card=1.5, bark="bark_kapok", leaf="kapok_leaf", lean=5, wig=0.15, bark_v=1.4),
    "burdekinplum": dict(h=13.0, r=0.45, crown=0.3, limbs=(6, 8), limb_len=0.45, limb_ang=(35, 60), rise=0.35, subs=(4, 6), cards=(12, 16), card=2.2, bark="bark_plum", leaf="plum_leaf", lean=4, wig=0.08, bark_v=1.6, flare=1.4),
    "cycad": dict(form="palm", h=1.7, r=0.17, wig=0.02, lean=4, fronds=(20, 26), frond=1.5, elev=(62, 18), droop=0.08, fw=0.6, vshape=0.14, bark="bark_grasstree", leaf="palm_frond", bark_v=1.0),
    "livistona": dict(form="fan", h=12.0, r=0.15, wig=0.02, lean=4, fronds=(16, 20), frond=1.8, fan=2.4, elev=(68, -45), bark="bark_palm", leaf="fan_frond", bark_v=2.0),
    "kangaroograss": dict(form="clump", h=0.9, n=70, L=(0.5, 0.95), w=0.04, elev=(65, 88), droop=0.3, seg=3, bark="bark_grasstree", leaf="blade_kangaroo", bark_v=1.0, lean=0, wig=0, r=0.05),
    "speargrass": dict(form="clump", h=1.0, n=60, L=(0.6, 1.05), w=0.035, elev=(68, 88), droop=0.35, seg=3, bark="bark_grasstree", leaf="blade_spear", bark_v=1.0, lean=0, wig=0, r=0.05),
    "samphire": dict(form="clump", h=0.35, n=40, L=(0.2, 0.35), w=0.05, elev=(30, 80), droop=0.05, seg=2, bark="bark_grasstree", leaf="blade_samphire", bark_v=1.0, lean=0, wig=0, r=0.05),
    "saltcouch": dict(form="clump", h=0.25, n=90, L=(0.15, 0.3), w=0.02, elev=(20, 70), droop=0.1, seg=2, bark="bark_grasstree", leaf="blade_couch", bark_v=1.0, lean=0, wig=0, r=0.05),
    "bamboo": dict(form="bamboo", h=11.0, r=0.05, wig=0.02, lean=8, bark="bark_bamboo", leaf="bamboo_leaf", bark_v=2.0, card=1.4),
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
        self.crown_c = Vector((0, 0, sp["h"] * (sp.get("crown", 0.8) + 1.0) * 0.5 + sp["h"] * 0.05))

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
            if i == 0 and flex0 == 0.0: rad *= self.sp.get("flare", 1.35)          # the flare at the foot
            elif i == 1 and flex0 == 0.0 and self.sp.get("flare", 1.35) > 2.0: rad *= 1.3          # (a fig's buttresses)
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
        self.limbs = []
        self.trunks = []
        H = sp["h"] * r.uniform(0.85, 1.12)
        lean = math.radians(sp["lean"]) * r.uniform(0.3, 1.0)
        la = r.uniform(0, 2 * math.pi)
        ns = r.randint(*sp["stems"]) if "stems" in sp else 1          # (no extra draw: the old trees come out the same)
        for k in range(ns):
            if k == 0:
                self._grow_one(Vector((0, 0, -0.3)), H, lean, la, 1.0)
            else:
                # 0.2.93: more stems from the same root, leaning out, a bit shorter, thinner
                a = r.uniform(0, 2 * math.pi)
                base = Vector((math.cos(a), math.sin(a), 0)) * r.uniform(0.1, 0.45) + Vector((0, 0, -0.3))
                self._grow_one(base, H * r.uniform(0.6, 0.92), lean + math.radians(r.uniform(10, 28)), a, r.uniform(0.6, 0.85))
        if sp.get("pneu"): self.pneumatophores()
        if sp.get("props"): self.prop_roots()
        if sp.get("drops"): self.drop_roots()

    def pneumatophores(self):
        """0.2.93: the grey mangrove's pencil roots: hundreds of thin pegs standing up out of the mud round the tree"""
        sp, r = self.sp, self.r
        for i in range(r.randint(*sp["pneu"])):
            a = r.uniform(0, 2 * math.pi)
            d = (0.5 if sp.get("form") != "pneu" else 0.0) + (sp["pneu_r"] - (0.5 if sp.get("form") != "pneu" else 0.0)) * math.sqrt(r.random())
            p0 = Vector((math.cos(a) * d, math.sin(a) * d, -0.06))
            hgt = r.uniform(0.08, 0.32) * (1.0 - 0.4 * d / sp["pneu_r"])
            tip = p0 + Vector((r.gauss(0, 0.02), r.gauss(0, 0.02), hgt))
            self.tube([p0, tip], r.uniform(0.01, 0.016), 0.005, 0.02, 0.02, 0.0, 4)

    def prop_roots(self):
        """0.2.93: the red mangrove's stilts: roots arching out and down from the lower trunk, some forking"""
        sp, r = self.sp, self.r
        trunk = self.trunks[0]
        n = r.randint(*sp["props"])
        for i in range(n):
            a = i * 2 * math.pi / n + r.uniform(-0.25, 0.25)
            hgt = r.uniform(0.6, 2.4)
            k = min(int(hgt / (trunk[-1].z - trunk[0].z) * (len(trunk) - 1)), len(trunk) - 2)
            p0 = trunk[k]
            out = Vector((math.cos(a), math.sin(a), 0))
            R = r.uniform(0.9, 2.6) * (0.6 + 0.4 * hgt / 2.4)
            p1 = Vector((0, 0, -0.15)) + out * R + Vector((p0.x, p0.y, 0))
            c = p0 + out * R * 0.55 + Vector((0, 0, 0.25 + hgt * 0.15))
            pts = []
            for j in range(7):
                u = j / 6
                pts.append(p0 * (1 - u) ** 2 + c * 2 * u * (1 - u) + p1 * u * u)
            rad = r.uniform(0.035, 0.055)
            self.tube(pts, rad, rad * 0.8, 0.0, 0.0, 0.0, 6)
            if r.random() < 0.45:
                # a fork near the mud
                q0 = pts[4]
                a2 = a + r.choice([-1, 1]) * r.uniform(0.35, 0.8)
                q1 = Vector((q0.x, q0.y, 0)) + Vector((math.cos(a2), math.sin(a2), 0)) * r.uniform(0.4, 0.9) + Vector((0, 0, -0.15))
                qc = q0.lerp(q1, 0.5) + Vector((0, 0, 0.15))
                self.tube([q0, qc, q1], rad * 0.7, rad * 0.6, 0.0, 0.0, 0.0, 5)

    def drop_roots(self):
        """0.2.93: aerial roots hanging straight down from the red mangrove's branches into the mud"""
        sp, r = self.sp, self.r
        for i in range(r.randint(*sp["drops"])):
            if not self.limbs: break
            limb = r.choice(self.limbs)
            p0 = limb[r.randint(1, max(1, len(limb) // 2))]
            if p0.z < 1.0: continue
            pts = [p0 + Vector((r.gauss(0, 0.04), r.gauss(0, 0.04), 0)) * k + Vector((0, 0, -(p0.z + 0.15) * k / 4)) for k in range(5)]
            self.tube(pts, 0.025, 0.02, 0.3, 0.0, 0.0, 4)

    def _grow_one(self, base, H, lean, la, rs):
        sp, r = self.sp, self.r
        d0 = Vector((math.sin(lean) * math.cos(la), math.sin(lean) * math.sin(la), math.cos(lean)))
        trunk = self.path(base, d0, H * 0.98, 14, sp["wig"] * 0.6, 0.6)
        self.trunks.append(trunk)
        R0 = sp["r"] * r.uniform(0.85, 1.15) * rs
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
            self.limbs.append(limb)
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

    # ---- ribbons: fronds and strap leaves (into the leaf mesh). V across: the edges a little below the rachis
    def ribbon(self, pts, widths, ph, f0, f1, vshape):
        bm = self.bm_leaf
        rows = []
        n = len(pts)
        for i, p in enumerate(pts):
            t = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
            side = t.cross(Vector((0, 0, 1)))
            side = side.normalized() if side.length > 1e-3 else Vector((1, 0, 0))
            up = side.cross(t).normalized()
            w = widths[i]
            fl = f0 + (f1 - f0) * i / (n - 1)
            row = []
            for u, off in ((0.0, -1.0), (0.5, 0.0), (1.0, 1.0)):
                v = bm.verts.new(p + side * off * w * 0.5 - up * abs(off) * w * vshape)
                v[self.cl] = (fl, ph, 0.0, 1.0)
                row.append((v, u, i / (n - 1)))
            rows.append(row)
        for i in range(n - 1):
            for k in range(2):
                a, b, c, d = rows[i][k], rows[i][k + 1], rows[i + 1][k + 1], rows[i + 1][k]
                f = bm.faces.new((a[0], b[0], c[0], d[0]))
                for lp, q in zip(f.loops, (a, b, c, d)):
                    lp[self.uvl].uv = (q[1], q[2])

    def fan(self, end, d, size, ph):
        """a fan leaf at the end of its stalk: a cupped 4 x 4 card, the fan texture's base on the stalk"""
        bm = self.bm_leaf
        side = d.cross(Vector((0, 0, 1)))
        side = side.normalized() if side.length > 1e-3 else Vector((1, 0, 0))
        up2 = (d * 0.55 + Vector((0, 0, 0.85))).normalized()
        nrm = side.cross(up2).normalized()
        g = []
        for j in range(4):
            row = []
            for i in range(4):
                gu, gv = i / 3, j / 3
                x, y = (gu - 0.5) * size, (gv - 0.38) * size
                cup = -((gu - 0.5) ** 2) * size * 0.5 + max(0.0, gv - 0.5) * size * 0.25
                v = bm.verts.new(end + side * x + up2 * y + nrm * cup)
                v[self.cl] = (0.6 + 0.4 * abs(gu - 0.5) * 2 * gv, ph, 0.0, 1.0)
                row.append((v, gu, gv))
            g.append(row)
        for j in range(3):
            for i in range(3):
                q = (g[j][i], g[j][i + 1], g[j + 1][i + 1], g[j + 1][i])
                f = bm.faces.new([x[0] for x in q])
                for lp, x in zip(f.loops, q):
                    lp[self.uvl].uv = (x[1], x[2])

    def palm(self):
        sp, r = self.sp, self.r
        H = sp["h"] * r.uniform(0.85, 1.12)
        lean = math.radians(sp["lean"]) * r.uniform(0.3, 1.0)
        la = r.uniform(0, 2 * math.pi)
        d0 = Vector((math.sin(lean) * math.cos(la), math.sin(lean) * math.sin(la), math.cos(lean)))
        trunk = self.path(Vector((0, 0, -0.3)), d0, H, 12, sp["wig"], 0.9 if sp["lean"] > 12 else 0.3)
        R0 = sp["r"] * r.uniform(0.9, 1.1)
        self.tube(trunk, R0, R0 * 0.8, 0.0, 0.3, r.random(), 10)
        top = trunk[-1]
        self.crown_c = top + Vector((0, 0, 0.3))
        n = r.randint(*sp["fronds"])
        for i in range(n):
            yaw = i * 2.39996 + r.uniform(-0.25, 0.25)
            age = i / max(n - 1, 1)
            e0, e1 = sp["elev"]
            elev = math.radians(e0 + (e1 - e0) * age) + r.gauss(0, 0.08)
            d = Vector((math.cos(elev) * math.cos(yaw), math.cos(elev) * math.sin(yaw), math.sin(elev)))
            ph = r.random()
            L = sp["frond"] * r.uniform(0.82, 1.15)
            if sp["form"] == "fan":
                stalk = [top + d * L * k / 4 + Vector((0, 0, -0.08 * (k / 4) ** 2 * L)) for k in range(5)]
                self.tube(stalk, 0.035, 0.02, 0.3, 0.6, ph, 4)
                self.fan(stalk[-1], d, sp["fan"] * r.uniform(0.85, 1.12), ph)
            else:
                m = 12
                pts = []
                for k in range(m + 1):
                    t = k / m
                    pts.append(top + d * L * t + Vector((0, 0, -sp["droop"] * (L * t) ** 2 / L * 1.2)))
                ws = [sp["fw"] * (0.15 + 0.85 * math.sin(min(k / m * 1.6, 1.0) * math.pi / 2)) * (1.0 - 0.7 * max(0.0, k / m - 0.7) / 0.3) for k in range(m + 1)]
                self.ribbon(pts, ws, ph, 0.4, 1.0, sp["vshape"])

    def pandanus(self):
        sp, r = self.sp, self.r
        H0 = r.uniform(1.6, 2.6)
        lean = math.radians(sp["lean"]) * r.uniform(0.3, 1.0)
        la = r.uniform(0, 2 * math.pi)
        d0 = Vector((math.sin(lean) * math.cos(la), math.sin(lean) * math.sin(la), math.cos(lean)))
        trunk = self.path(Vector((0, 0, 0.0)), d0, H0, 5, 0.05, 0.4)
        R0 = sp["r"] * r.uniform(0.9, 1.15)
        self.tube(trunk, R0, R0 * 0.85, 0.0, 0.15, r.random(), 8)
        # stilt roots down from the lower trunk
        for k in range(r.randint(5, 8)):
            a = k * 2 * math.pi / 7 + r.uniform(-0.3, 0.3)
            hgt = r.uniform(0.7, 1.5)
            p0 = trunk[0].lerp(trunk[-1], hgt / H0)
            p1 = Vector((math.cos(a), math.sin(a), 0)) * r.uniform(0.6, 1.1) + Vector((0, 0, -0.2))
            pts = [p0.lerp(p1, u) + Vector((0, 0, 0.15 * math.sin(u * math.pi))) for u in (0, 0.33, 0.66, 1.0)]
            self.tube(pts, 0.045, 0.035, 0.0, 0.0, 0.0, 5)
        self.crown_c = trunk[-1] + Vector((0, 0, 2.0))

        def branch(p, d, depth, rad):
            L = r.uniform(1.1, 1.9) * (0.85 ** depth)
            pts = self.path(p, d, L, 4, 0.12, 0.6)
            self.tube(pts, rad, rad * 0.85, 0.15 + 0.1 * depth, 0.3 + 0.1 * depth, r.random(), 6)
            if depth < 2 and r.random() < 0.85:
                for sgn in (-1, 1):
                    yaw = math.atan2(d.y, d.x) + sgn * r.uniform(0.4, 0.9)
                    el = math.radians(r.uniform(25, 55))
                    nd = Vector((math.cos(el) * math.cos(yaw), math.cos(el) * math.sin(yaw), math.sin(el)))
                    branch(pts[-1], nd, depth + 1, rad * 0.8)
            else:
                self.tuft(pts[-1], r.random())
        for k in range(r.randint(2, 3)):
            yaw = la + k * 2.4 + r.uniform(-0.4, 0.4)
            el = math.radians(r.uniform(35, 60))
            branch(trunk[-1], Vector((math.cos(el) * math.cos(yaw), math.cos(el) * math.sin(yaw), math.sin(el))), 0, R0 * 0.7)

    def grasstree(self):
        """0.2.87: Xanthorrhoea: a short black trunk (sometimes none), a ball of fine blades, a flower spear"""
        sp, r = self.sp, self.r
        H0 = sp["h"] * r.uniform(0.2, 1.3)
        lean = math.radians(sp["lean"]) * r.uniform(0.3, 1.0)
        la = r.uniform(0, 2 * math.pi)
        d0 = Vector((math.sin(lean) * math.cos(la), math.sin(lean) * math.sin(la), math.cos(lean)))
        trunk = self.path(Vector((0, 0, -0.2)), d0, H0, 5, sp["wig"], 0.3)
        self.tube(trunk, sp["r"], sp["r"] * 1.15, 0.0, 0.05, r.random(), 8)
        top = trunk[-1]
        self.crown_c = top + Vector((0, 0, 0.3))
        n = 150
        for i in range(n):
            yaw = i * 2.39996 + r.uniform(-0.1, 0.1)
            elev = math.radians(85 - 120 * (i / n) ** 0.8) + r.gauss(0, 0.06)
            d = Vector((math.cos(elev) * math.cos(yaw), math.cos(elev) * math.sin(yaw), math.sin(elev)))
            L = r.uniform(0.9, 1.3)
            pts = [top + d * L * t + Vector((0, 0, -0.28 * (L * t) ** 2)) for t in (k / 5 for k in range(6))]
            self.ribbon(pts, [0.12 * (1.0 - 0.6 * k / 5) for k in range(6)], r.random(), 0.5, 1.0, 0.0)
        if r.random() < 0.8:
            sl = r.uniform(1.4, 2.4)
            spear = [top + Vector((r.gauss(0, 0.03) * k, r.gauss(0, 0.03) * k, sl * k / 5)) for k in range(6)]
            self.tube(spear, 0.035, 0.05, 0.2, 0.5, r.random(), 6)

    def log(self):
        """0.2.92: a fallen trunk lying along X, half sunk, a broken end and a couple of snapped branch stubs"""
        sp, r = self.sp, self.r
        L = r.uniform(4.0, 7.0)
        self.crown_c = Vector((0, 0, 0.3))
        rad = sp["r"] * r.uniform(0.8, 1.3)
        pts = [Vector((-L / 2 + L * k / 6, r.gauss(0, 0.05), rad * 0.75 + r.gauss(0, 0.03))) for k in range(7)]
        self.tube(pts, rad, rad * 0.75, 0.0, 0.3, r.random(), 10)
        for k in range(r.randint(1, 3)):
            p0 = pts[r.randint(2, 5)]
            d = Vector((r.uniform(-0.3, 0.3), r.choice([-1, 1]) * r.uniform(0.4, 1.0), r.uniform(0.2, 0.9))).normalized()
            self.tube([p0, p0 + d * r.uniform(0.4, 1.1)], rad * 0.3, rad * 0.22, 0.0, 0.5, r.random(), 6)

    def clump(self):
        """0.2.87: a grass clump: ribbons from one point, arching out (no stem: the bark mesh is left empty)"""
        sp, r = self.sp, self.r
        self.crown_c = Vector((0, 0, sp["h"] * 0.3))
        m = sp["seg"]
        for i in range(sp["n"]):
            yaw = i * 2.39996 + r.uniform(-0.2, 0.2)
            elev = math.radians(r.uniform(*sp["elev"]))
            d = Vector((math.cos(elev) * math.cos(yaw), math.cos(elev) * math.sin(yaw), math.sin(elev)))
            L = r.uniform(*sp["L"])
            p0 = Vector((r.gauss(0, 0.05), r.gauss(0, 0.05), -0.03))
            pts = [p0 + d * L * t + Vector((0, 0, -sp["droop"] * (L * t) ** 2)) for t in (k / m for k in range(m + 1))]
            self.ribbon(pts, [sp["w"] * (1.0 - 0.7 * k / m) for k in range(m + 1)], r.random(), 0.15, 1.0, 0.0)

    def bamboo(self):
        """0.2.87: a clump of culms arching out from one root mass, leaf sprays along the upper two thirds"""
        sp, r = self.sp, self.r
        n = r.randint(12, 18)
        self.crown_c = Vector((0, 0, sp["h"] * 0.6))
        for i in range(n):
            a = r.uniform(0, 2 * math.pi)
            p0 = Vector((math.cos(a), math.sin(a), 0)) * r.uniform(0.1, 0.9) + Vector((0, 0, -0.2))
            H = sp["h"] * r.uniform(0.6, 1.1)
            out = math.radians(r.uniform(3, 16))
            d = Vector((math.sin(out) * math.cos(a), math.sin(out) * math.sin(a), math.cos(out)))
            pts = [p0.copy()]
            p = p0.copy()
            for k in range(10):
                d = (d + Vector((math.cos(a), math.sin(a), 0)) * 0.035 * k / 10).normalized()
                p = p + d * (H / 10)
                pts.append(p.copy())
            ph = r.random()
            self.tube(pts, sp["r"] * r.uniform(0.8, 1.2), sp["r"] * 0.45, 0.0, 0.9, ph, 6)
            for k in range(4, 11):
                if r.random() < 0.75:
                    self.leafcards(pts[k], d, ph, r.randint(1, 3))

    def liana(self):
        """0.2.102: lianas: two or three thick woody stems twisting up from the ground into a crown (the host tree's,
        placed with it), leaves bunched where they spread through it, and cords hanging back down out of it, some to
        the ground, some in loops"""
        sp, r = self.sp, self.r
        H = sp["h"] * r.uniform(0.85, 1.15)
        ph = r.random()
        for k in range(r.randint(2, 3)):
            a = r.uniform(0, 2 * math.pi)
            base = Vector((math.cos(a), math.sin(a), 0)) * r.uniform(0.7, 2.2) + Vector((0, 0, -0.25))
            top = Vector((r.gauss(0, 1.6), r.gauss(0, 1.6), H * r.uniform(0.72, 1.0)))
            side = Vector((-math.sin(a), math.cos(a), 0))
            bow = r.uniform(0.6, 1.8) * (1 if r.random() < 0.5 else -1)
            turns = r.uniform(1.5, 3.5)
            n = 18
            pts = []
            for i in range(n + 1):
                t = i / n
                p = base.lerp(top, t)
                tw = 0.28 * math.sin(t * math.pi)
                p += Vector((math.cos(a + t * turns * 6.28) * tw, math.sin(a + t * turns * 6.28) * tw, 0))
                p += side * math.sin(t * math.pi) * bow
                pts.append(p)
            self.tube(pts, r.uniform(0.06, 0.1), 0.035, 0.0, 0.35, ph, 5)
            for i in range(n // 2, n + 1, 2):
                self.leafcards(pts[i] + Vector((0, 0, 0.3)), Vector((0, 0, 1)), ph, 2)
            for _ in range(5):
                self.leafcards(top + Vector((r.gauss(0, 1.2), r.gauss(0, 1.2), r.gauss(0, 0.5))), Vector((0, 0, 1)), ph, 2)
        for k in range(r.randint(6, 10)):
            top = Vector((r.gauss(0, 2.0), r.gauss(0, 2.0), H * r.uniform(0.55, 0.95)))
            drop = top.z * r.uniform(0.45, 1.05)
            bot = top + Vector((r.gauss(0, 1.0), r.gauss(0, 1.0), -drop))
            if bot.z < 0.0: bot.z = -0.1
            sag = Vector((r.gauss(0, 1.0), r.gauss(0, 1.0), 0)) * 0.6
            loop = r.random() < 0.35
            n = 12
            pts = []
            for i in range(n + 1):
                t = i / n
                p = top.lerp(bot, t) + sag * math.sin(t * math.pi)
                if loop: p += Vector((0, 0, 1.6 * math.sin(t * math.pi * 2) * (1 - t)))
                pts.append(p)
            self.tube(pts, 0.03, 0.018, 0.5, 1.0, ph, 4)
            for i in range(0, n // 2, 2):
                if r.random() < 0.6: self.leafcards(pts[i], Vector((0, 0, -1)), ph, 1)

    def climber(self):
        """0.2.102: a vine wound up a trunk (radius sp r, tapering as a trunk does), leaves standing off it"""
        sp, r = self.sp, self.r
        H = sp["h"] * r.uniform(0.8, 1.1)
        R = sp["r"]
        ph = r.random()
        for k in range(2):
            a0 = r.uniform(0, 2 * math.pi)
            turns = r.uniform(2.0, 3.6) * (1 if k == 0 else -1)
            n = 44
            pts = []
            for i in range(n + 1):
                t = i / n
                ang = a0 + t * turns * 2 * math.pi
                rad = R * (1.0 - 0.4 * t) * 0.93
                pts.append(Vector((math.cos(ang) * rad, math.sin(ang) * rad, t * H - 0.2)))
            self.tube(pts, 0.05, 0.025, 0.0, 0.3, ph, 4)
            for i in range(2, n + 1, 2):
                p = pts[i]
                out = Vector((p.x, p.y, 0)).normalized() * r.uniform(0.15, 0.4)
                self.leafcards(p + out + Vector((0, 0, 0.25)), out, ph, 1 if i < n * 0.6 else 2)

    def tuft(self, p, ph):
        r = self.r
        n = r.randint(30, 38)
        for i in range(n):
            yaw = i * 2.39996
            elev = math.radians(70 - 115 * i / n) + r.gauss(0, 0.1)
            d = Vector((math.cos(elev) * math.cos(yaw), math.cos(elev) * math.sin(yaw), math.sin(elev)))
            L = r.uniform(1.0, 1.5)
            pts = [p + d * L * t + Vector((0, 0, -0.35 * (L * t) ** 2)) for t in (k / 8 for k in range(9))]
            self.ribbon(pts, [0.1] * 9, ph, 0.5, 1.0, 0.35)

    def build(self, name):
        objs = []
        for bm, mat, nm in ((self.bm_bark, material(name + "_bark", self.sp["bark"], False), "bark"),
                            (self.bm_leaf, material(name + "_leaf", self.sp["leaf"], True), "leaf")):
            if len(bm.faces) == 0:
                bm.free()
                continue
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
        for v in range(VARIANTS if key in ("spottedgum", "ghostgum", "redgum", "paperbark") else 1):
            clear()
            t = Tree(sp, zlib.crc32(("%s/%d" % (key, v)).encode()))       # (not hash(): it changes every run)
            form = sp.get("form", "broad")
            if form in ("palm", "fan"): t.palm()
            elif form == "pandanus": t.pandanus()
            elif form == "grasstree": t.grasstree()
            elif form == "bamboo": t.bamboo()
            elif form == "clump": t.clump()
            elif form == "log": t.log()
            elif form == "liana": t.crown_c = Vector((0, 0, sp["h"] * 0.8)); t.liana()
            elif form == "climber": t.crown_c = Vector((0, 0, sp["h"] * 0.5)); t.climber()
            elif form == "pneu": t.crown_c = Vector((0, 0, 0.2)); t.pneumatophores()
            else: t.grow()
            nb, nl = len(t.bm_bark.faces), len(t.bm_leaf.faces)
            objs = t.build(key)
            out = os.path.join(OUT, "%s_%d.glb" % (key, v))
            export(out)
            print("TREE", key, v, "bark faces", nb, "leaf cards", nl, "->", out)
