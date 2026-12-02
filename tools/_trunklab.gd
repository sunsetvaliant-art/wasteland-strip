extends SceneTree
## 0.2.95: a tree trunk up close in front of things, the way veg.gd draws it (a MultiMeshInstance3D, its visibility
## range, the solid-trunk mesh), under Vulkan, with the settings' TAA / scaling: is the trunk see-through, and why.
## env: TREE (veg key), FADE (1: VISIBILITY_RANGE_FADE_SELF), TAA (1), SCALE (render scale), OUT
func _init():
	await process_frame
	var vp := root
	vp.use_taa = OS.get_environment("TAA") == "1"
	var sc := float(OS.get_environment("SCALE")) if OS.get_environment("SCALE") != "" else 1.0
	vp.scaling_3d_scale = sc
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if sc < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
	var w := Node3D.new(); root.add_child(w)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.5, 0.45, 0.7)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color.WHITE; env.environment.ambient_light_energy = 0.5
	env.environment.ssao_enabled = OS.get_environment("SSAO") == "1"
	w.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, 30, 0); sun.shadow_enabled = true; w.add_child(sun)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(400, 400); g.mesh = pm; w.add_child(g)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.25, 0.4, 0.15); g.material_override = gm
	# things behind: a hill and a dark crown
	for k in 3:
		var b := MeshInstance3D.new(); var bm := SphereMesh.new(); bm.radius = 6; bm.height = 12; b.mesh = bm
		b.position = Vector3(-6 + k * 6, 4, -30 - k * 10); w.add_child(b)
		var mm2 := StandardMaterial3D.new(); mm2.albedo_color = Color(0.1, 0.2 + k * 0.1, 0.05); b.material_override = mm2
	var veg = load("res://scripts/veg.gd").new()
	var key := OS.get_environment("TREE") if OS.get_environment("TREE") != "" else "spottedgum0"
	var mesh: Mesh = load("res://assets/veg/%s.res" % key)
	if OS.get_environment("SOLID") == "1": mesh = veg._solid_trunks(mesh)
	for i in mesh.get_surface_count():
		var sm = mesh.surface_get_material(i)
		print("SURF ", i, " ", sm.get_class() if sm else "none", " leaf=", sm.get_shader_parameter("leaf") if sm is ShaderMaterial else "-", " prio=", sm.render_priority if sm else 0, " next=", sm.next_pass if sm else null)
	if OS.get_environment("OVR") == "1":
		var om := StandardMaterial3D.new(); om.albedo_color = Color(0.8, 0.75, 0.7)
		var am2 := ArrayMesh.new()
		for i in mesh.get_surface_count():
			am2.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(i))
			am2.surface_set_material(i, om)
		mesh = am2
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = 3
	mm.set_instance_transform(0, Transform3D(Basis(), Vector3(0, 0, 0)))
	mm.set_instance_transform(1, Transform3D(Basis(), Vector3(120, 0, -60)))
	mm.set_instance_transform(2, Transform3D(Basis(), Vector3(-110, 0, 100)))
	var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm
	if OS.get_environment("FADE") == "1":
		mmi.visibility_range_end = 690.0
		mmi.visibility_range_end_margin = 30.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	w.add_child(mmi)
	var cam := Camera3D.new(); w.add_child(cam); cam.current = true
	cam.position = Vector3(0.8, 1.8, 5.0); cam.look_at(Vector3(0.0, 2.0, -20.0))
	for f in 40:
		cam.position.x = 0.8 + sin(f * 0.15) * 0.05
		await process_frame
	var out := OS.get_environment("OUT") if OS.get_environment("OUT") != "" else "/tmp/trunk.png"
	root.get_texture().get_image().save_png(out)
	print("TRUNK ", key, " -> ", out)
	quit()
