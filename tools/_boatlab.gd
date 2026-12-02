extends SceneTree
## 0.2.97: the boats as BoatGen builds them, in a row, from above and from the side (no water, no world).
## HULLS=tinny,punt,... CAM=top|side|q OUT=file.png
func _init() -> void:
	await process_frame
	var w := Node3D.new(); root.add_child(w)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.55, 0.62, 0.7)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color.WHITE; env.environment.ambient_light_energy = 0.5
	w.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-55, 30, 0); w.add_child(sun)
	var hulls := OS.get_environment("HULLS").split(",", false) if OS.get_environment("HULLS") != "" else PackedStringArray(BoatSpecs.ORDER)
	var x := 0.0
	var xs := []
	for hk in hulls:
		var h: Dictionary = BoatSpecs.HULLS[hk]
		var d := {"hull": hk, "motor": h.motor, "steer": h.steer, "seed": 3}
		var b: Dictionary = BoatGen.build(d)
		var n: Node3D = b.node
		x += float(h.B) * 0.5 + 1.5
		n.position = Vector3(x, 0, 0)
		xs.append(x)
		x += float(h.B) * 0.5 + 1.5
		w.add_child(n)
	var cam := Camera3D.new(); w.add_child(cam); cam.current = true
	var mid := x * 0.5
	match OS.get_environment("CAM"):
		"side": cam.look_at_from_position(Vector3(mid, 3.0, 30.0 + x * 0.6), Vector3(mid, 0.5, 0), Vector3.UP)
		"q": cam.look_at_from_position(Vector3(mid - x * 0.2, x * 0.45, x * 0.55), Vector3(mid, 0.0, 0), Vector3.UP)
		_:
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.size = maxf(x, 26.0)
			cam.look_at_from_position(Vector3(mid, 60, 0.01), Vector3(mid, 0, 0), Vector3(0, 0, -1))
	for _f in 6: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_environment("OUT"))
	print("BOATLAB ", OS.get_environment("OUT"))
	quit()
