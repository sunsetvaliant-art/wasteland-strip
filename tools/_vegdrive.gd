extends Node
## test (0.2.116): move along at 100 km/h through the rainforest (as the F9 report) and time the plants per frame
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var main = null
	for i in 600:
		await get_tree().create_timer(0.5).timeout
		main = get_tree().current_scene
		if main and "terrain" in main and main.terrain and main.get("player"): break
	var p := Vector2(float(OS.get_environment("VD_X")) if OS.get_environment("VD_X") != "" else -5143.8, float(OS.get_environment("VD_Z")) if OS.get_environment("VD_Z") != "" else 654.5)
	var dirv := Vector2(float(OS.get_environment("VD_DX")) if OS.get_environment("VD_DX") != "" else 1.0, float(OS.get_environment("VD_DZ")) if OS.get_environment("VD_DZ") != "" else 0.3).normalized()
	main.player.global_position = Vector3(p.x, main.height_at(p.x, p.y) + 1.0, p.y)
	if not main.veg.cards_ready:
		var am := ArrayMesh.new()          # (headless: no picture of the grass to make cards of)
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, QuadMesh.new().get_mesh_arrays())
		main.veg.card_mesh = am
		main.veg.cards_ready = true
	print("VD settled start")
	for i in 900:
		await get_tree().process_frame
		if i % 150 == 0: print("VD settle ", i, " ", Prof.cur)
	if main.buildings and OS.get_environment("VD_FLY") == "": main.buildings.fast = true
	if OS.get_environment("VD_NOCOLL") != "":
		var dummy := Node3D.new()
		main.add_child(dummy)
		dummy.global_position = main.player.global_position
		main._coll_tgt = main.player
		main.terrain.set_collision_target(dummy)
	var per := {}
	var worst := {}
	var frames := []
	var t_prev := Time.get_ticks_usec()
	for i in 600:
		p += dirv * float(OS.get_environment("VD_V") if OS.get_environment("VD_V") != "" else "28") / 30.0           # as if 30 fps
		main.player.global_position = Vector3(p.x, main.height_at(p.x, p.y) + 1.0, p.y)
		main.player.velocity = Vector3.ZERO
		var before := Prof.totals.duplicate()
		var n0 := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
		var o0 := Performance.get_monitor(Performance.OBJECT_COUNT)
		await get_tree().process_frame
		for k in Prof.totals:
			var d: float = float(Prof.totals[k]) - float(before.get(k, 0.0))
			per[k] = float(per.get(k, 0.0)) + d
			worst[k] = maxf(float(worst.get(k, 0.0)), d)
		var now := Time.get_ticks_usec()
		if i % 100 == 0: print("VD at ", i)
		frames.append((now - t_prev) / 1000.0)
		if (now - t_prev) > 40000: print("VD slow frame %d: %.1f ms phys %.1f nodes %+d objects %+d" % [i, (now - t_prev) / 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.OBJECT_NODE_COUNT) - n0, Performance.get_monitor(Performance.OBJECT_COUNT) - o0])
		t_prev = now
	frames.sort()
	print("VD frame median %.1f worst %.1f 99%% %.1f" % [frames[300], frames[599], frames[594]])
	var ks := per.keys()
	ks.sort_custom(func(a, b): return per[a] > per[b])
	for k in ks.slice(0, 14):
		print("VD %-22s total %7.1f ms  avg %5.2f  worst %6.1f" % [k, per[k], per[k] / 600.0, worst[k]])
	pass
	for ln in main.veg.layers:
		print("VD layer %s cells %d pending %d" % [ln, main.veg.layers[ln].cells.size(), (main.veg._pending.get(ln, {}) as Dictionary).size()])
	get_tree().quit()
