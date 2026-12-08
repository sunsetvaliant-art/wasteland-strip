extends Node
## close-ups of generated trees (TREES env: comma list of assets/veg/<name>.res): the trunk and a branch of leaves
func _ready() -> void:
	for g in ["veg_wind", "ground_wet", "veg_push", "wind_dir", "wind_strength"]:
		if not g in RenderingServer.global_shader_parameter_get_list():
			RenderingServer.global_shader_parameter_add(g, RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)
	_run()
func _run() -> void:
	await get_tree().process_frame
	var sv := SubViewport.new()
	sv.size = Vector2i(640, 640)
	sv.own_world_3d = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.65, 0.78)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.58, 0.62)
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	sv.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.7, 0.9, 0)
	sun.light_energy = 1.3
	sv.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 40
	sv.add_child(cam)
	cam.current = true
	for nm in OS.get_environment("TREES").split(",", false):
		var r = load("res://assets/veg/%s.res" % nm)
		var node: Node3D
		if r is PackedScene: node = r.instantiate()
		else:
			node = MeshInstance3D.new(); node.mesh = r
		sv.add_child(node)
		var ab := AABB()
		var first := true
		for mi in node.find_children("*", "MeshInstance3D", true, false) + ([node] if node is MeshInstance3D else []):
			var b: AABB = mi.mesh.get_aabb()
			ab = b if first else ab.merge(b); first = false
		var h := ab.size.y
		print("TREEVIEW ", nm, " aabb ", ab)
		# 1: whole tree, 2: trunk close-up at 1.2 m, 3: up into the crown
		var shots := [[Vector3(0, h * 0.5, h * 1.25), Vector3(0, h * 0.45, 0)],
			[Vector3(0.0, 1.3, 1.6), Vector3(0, 1.1, 0)],
			[Vector3(ab.size.x * 0.35, h * 0.62, ab.size.z * 0.35 + h * 0.3), Vector3(0, h * 0.75, 0)]]
		var i := 0
		for s in shots:
			cam.position = s[0]
			cam.look_at(s[1])
			for _f in 6: await RenderingServer.frame_post_draw
			sv.get_texture().get_image().save_png("/tmp/tv/%s_%d.png" % [nm, i])
			i += 1
		node.queue_free()
		await get_tree().process_frame
	get_tree().quit()
