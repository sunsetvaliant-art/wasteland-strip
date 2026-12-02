import bpy, sys
src, out, keep = sys.argv[1], sys.argv[2], sys.argv[3].split(',')
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
for a in list(bpy.data.actions):
    if a.name not in keep: bpy.data.actions.remove(a, do_unlink=True)
print('KEPT', [a.name for a in bpy.data.actions])
for o in list(bpy.context.scene.objects):
    if o.type == 'MESH': bpy.data.objects.remove(o)
for o in list(bpy.context.scene.objects):
    if o.name.startswith('Icosphere'): bpy.data.objects.remove(o)
arm = [o for o in bpy.context.scene.objects if o.type == 'ARMATURE'][0]
# give every action a fake user and push to NLA so the exporter takes all of them
arm.animation_data_create()
for tr in list(arm.animation_data.nla_tracks): arm.animation_data.nla_tracks.remove(tr)
for a in bpy.data.actions:
    a.use_fake_user = True
    tr = arm.animation_data.nla_tracks.new(); tr.name = a.name
    st = tr.strips.new(a.name, int(a.frame_range[0]), a)
arm.animation_data.action = None
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_animations=True, export_animation_mode='NLA_TRACKS', export_skins=True)
