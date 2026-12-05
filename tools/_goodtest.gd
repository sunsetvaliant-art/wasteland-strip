extends Node
## test (0.2.118): what the zombie director's spawn-point checks cost
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var main = null
	for i in 600:
		await get_tree().create_timer(0.5).timeout
		main = get_tree().current_scene
		if main and "terrain" in main and main.terrain and main.get("player"): break
	var pt := Vector2(-2165.5, -2524.5)
	main.player.global_position = Vector3(pt.x, main.height_at(pt.x, pt.y) + 0.5, pt.y)
	for i in 300: await get_tree().process_frame
	var zd = null
	for c in main.get_children():
		if c.get_script() and str(c.get_script().resource_path).ends_with("zombie_director.gd"): zd = c
	var cam := get_viewport().get_camera_3d()
	var me: Vector3 = main.player.global_position
	for what in ["height", "blocked", "road_clearance", "camps", "good"]:
		var t0 := Time.get_ticks_usec()
		for i in 200:
			var p := me + Vector3(randf_range(-120, 120), 0, randf_range(-120, 120))
			match what:
				"height": main.height_at(p.x, p.z)
				"blocked": Buildings.blocked(p.x, p.z, 4.5)
				"road_clearance": main.veg.road_clearance(p.x, p.z)
				"camps": main.camps.nearest(p)
				"good": zd._good(p, cam)
		print("GT %s: %.3f ms each" % [what, (Time.get_ticks_usec() - t0) / 200000.0])
	get_tree().quit()
