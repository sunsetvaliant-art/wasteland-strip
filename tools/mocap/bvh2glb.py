"""0.2.143: mocap loops (BVH) -> one GLB of clips on one skeleton, for Godot's humanoid retarget.
    blender-python: python3 bvh2glb.py OUT.glb SCALE name=file.bvh name=file.bvh ...
Every file must share the skeleton. The first is imported as the armature; the others' actions go onto it as NLA
tracks (named for the clip). A tiny mesh skinned to every bone goes with it, so the glTF has a skin and Godot makes a
Skeleton3D of it."""
import sys, bpy, bmesh
out, scale = sys.argv[1], float(sys.argv[2])
pairs = [a.split("=", 1) for a in sys.argv[3:]]
bpy.ops.wm.read_factory_settings(use_empty=True)
arm = None
acts = []
for name, f in pairs:
    bpy.ops.import_anim.bvh(filepath=f, global_scale=scale, use_fps_scale=False, update_scene_fps=True, update_scene_duration=True, rotate_mode="NATIVE", axis_forward="-Z", axis_up="Y")
    o = bpy.context.active_object
    a = o.animation_data.action
    a.name = name
    a.use_fake_user = True
    acts.append(a)
    if arm is None:
        arm = o
        arm.name = "Armature"
    else:
        bpy.data.objects.remove(o, do_unlink=True)
# a speck of mesh on every bone
me = bpy.data.meshes.new("skin")
bm = bmesh.new()
groups = []
for b in arm.data.bones:
    h = arm.matrix_world @ b.head_local
    v0 = bm.verts.new(h); v1 = bm.verts.new(h + __import__("mathutils").Vector((0.001, 0, 0))); v2 = bm.verts.new(h + __import__("mathutils").Vector((0, 0.001, 0)))
    bm.faces.new((v0, v1, v2))
    groups.append(b.name)
bm.to_mesh(me)
bm.free()
mo = bpy.data.objects.new("skin", me)
bpy.context.scene.collection.objects.link(mo)
for i, g in enumerate(groups):
    vg = mo.vertex_groups.new(name=g)
    vg.add([i * 3, i * 3 + 1, i * 3 + 2], 1.0, "REPLACE")
mo.parent = arm
md = mo.modifiers.new("arm", "ARMATURE")
md.object = arm
arm.animation_data_create()
for tr in list(arm.animation_data.nla_tracks): arm.animation_data.nla_tracks.remove(tr)
for a in acts:
    tr = arm.animation_data.nla_tracks.new(); tr.name = a.name
    tr.strips.new(a.name, int(a.frame_range[0]), a)
arm.animation_data.action = None
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_animations=True, export_animation_mode="NLA_TRACKS", export_skins=True, export_force_sampling=True)
print("GLB", out, [a.name for a in acts], [round(a.frame_range[1] - a.frame_range[0]) for a in acts])
