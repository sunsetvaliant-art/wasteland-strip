extends Node
## test (0.2.138): finds the nearest proper grass to the spawn (the lawn or the rough grass, no trees on it) and
## pictures it: standing in it, crouched in it, and looking out over it to where the blades give way to the ground.
## /tmp/shots/gr_<name>.png. GR_AT="x,z" to say where.  As an autoload.
func _shot(nm: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/shots/gr_%s.png" % nm)
	print("GRSHOT ", nm)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var main = null
	for i in 600:
		await get_tree().create_timer(0.5).timeout
		main = get_tree().current_scene
		if main and "terrain" in main and main.terrain and main.get("player"): break
	await get_tree().create_timer(4.0).timeout
	var p = main.player
	var t3 = main.terrain.data
	var at := Vector2.INF
	if OS.get_environment("GR_AT") != "":
		var xs := OS.get_environment("GR_AT").split(",")
		at = Vector2(float(xs[0]), float(xs[1]))
	else:
		# rings out from the player: the first spot where a 12 m square is nearly all lawn / rough grass
		var o := Vector2(p.global_position.x, p.global_position.z)
		for r in range(15, 260, 15):
			for k in 24:
				var a := TAU * k / 24.0
				var c := o + Vector2(cos(a), sin(a)) * r
				var good := 0
				for j in 5:
					for i in 5:
						var tv: Vector3 = t3.get_texture_id(Vector3(c.x - 6 + i * 3, 0, c.y - 6 + j * 3))
						if not is_nan(tv.x) and (int(tv.x) == 0 or int(tv.x) == 8) and tv.z < 0.5: good += 1
				if good >= 24:
					at = c
					break
			if at != Vector2.INF: break
	print("GR at ", at)
	var y: float = t3.get_height(Vector3(at.x, 0, at.y))
	p.global_position = Vector3(at.x, y + 0.3, at.y)
	p.set_physics_process(false)
	# (the world round the new spot loads in)
	await get_tree().create_timer(8.0).timeout
	var cam := Camera3D.new()
	main.add_child(cam)
	cam.fov = 60.0
	cam.current = true
	for v in [["stand", Vector3(0, 1.65, 0), Vector3(6, 0.2, -10)], ["crouch", Vector3(0, 0.55, 0), Vector3(2.5, 0.15, -4)], ["out", Vector3(0, 2.2, 0), Vector3(0, -1.2, -40)], ["top", Vector3(0, 4.0, 3), Vector3(0, 0, -6)]]:
		var e: Vector3 = Vector3(at.x, t3.get_height(Vector3(at.x, 0, at.y)), at.y) + v[1]
		cam.global_position = e
		cam.look_at(e + v[2])
		for i in 90:
			cam.current = true
			await get_tree().process_frame
		await _shot(v[0])
	print("GR DONE")
	get_tree().quit()
