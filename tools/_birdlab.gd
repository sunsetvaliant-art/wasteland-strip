extends SceneTree
## 0.2.94: the birds' models side by side, close up, under a sun: to see what they look like in the game's renderer
func _init():
	await process_frame
	var w := Node3D.new(); root.add_child(w)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.55, 0.7, 0.9)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color.WHITE; env.environment.ambient_light_energy = 0.5
	w.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-50, 30, 0); sun.light_energy = 1.3; w.add_child(sun)
	var kinds := Birds.TYPES
	var i := 0
	for k in kinds:
		var t: Dictionary = kinds[k]
		var ps: PackedScene = load(t.glb)
		var m: Node3D = ps.instantiate()
		var holder := Node3D.new(); w.add_child(holder)
		holder.add_child(m)
		var sc := float(t.scale)
		m.scale = Vector3.ONE * sc
		m.position = -(t.ctr as Vector3) * sc
		holder.rotation.y = float(t.yaw) + 0.6
		holder.position = Vector3((i - 1.5) * 1.6, 0, 0)
		if t.has("tint"):
			for mi in m.find_children("*", "MeshInstance3D", true, false):
				var mm := mi as MeshInstance3D
				for si in mm.mesh.get_surface_count():
					var src := mm.mesh.surface_get_material(si)
					print(k, " surface ", si, " ", src, " tex ", (src as BaseMaterial3D).albedo_texture if src is BaseMaterial3D else null)
		for mi in m.find_children("*", "MeshInstance3D", true, false):
			var mm := mi as MeshInstance3D
			for si in mm.mesh.get_surface_count():
				var src := mm.mesh.surface_get_material(si)
				print(k, " mat ", src.get_class() if src else "none", " tex ", (src as BaseMaterial3D).albedo_texture.resource_path if src is BaseMaterial3D and (src as BaseMaterial3D).albedo_texture else "NONE", " col ", (src as BaseMaterial3D).albedo_color if src is BaseMaterial3D else "")
		var aps := m.find_children("*", "AnimationPlayer", true, false)
		if aps.size():
			var ap := aps[0] as AnimationPlayer
			ap.play(ap.get_animation_list()[0]); ap.seek(float(t.get("glide", 0.0)), true); ap.pause()
		i += 1
	var cam := Camera3D.new(); w.add_child(cam); cam.current = true
	cam.position = Vector3(0, 0.6, 4.2); cam.look_at(Vector3(0, 0.1, 0))
	for _f in 8: await process_frame
	get_root().get_texture().get_image().save_png("/tmp/birdlab.png")
	quit()
