extends Node
## test (0.2.114): stand where the bug report was (PROBE_AT=x,z, default Port Kinsale's main street) and measure the
## frame on the processor: average and worst over 300 frames, the game's own jobs (Prof), node and object counts
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var main = null
	for i in 600:
		await get_tree().create_timer(0.5).timeout
		main = get_tree().current_scene
		if main and "terrain" in main and main.terrain and main.get("player"): break
	var at := OS.get_environment("PROBE_AT")
	var pt := Vector2(-5579.45, 1633.82)
	if at != "": pt = Vector2(float(at.get_slice(",", 0)), float(at.get_slice(",", 1)))
	main.player.global_position = Vector3(pt.x, main.height_at(pt.x, pt.y) + 0.5, pt.y)
	main.player.yaw = deg_to_rad(float(OS.get_environment("PROBE_YAW")) if OS.get_environment("PROBE_YAW") != "" else 80.0)
	# let the streaming settle
	for i in 1500: await get_tree().process_frame
	var j0 := Prof.totals.duplicate()
	var ts := []
	var t0 := Time.get_ticks_usec()
	for i in 300:
		await get_tree().process_frame
		var t1 := Time.get_ticks_usec()
		ts.append((t1 - t0) / 1000.0)
		t0 = t1
	ts.sort()
	var avg := 0.0
	for t in ts: avg += t
	avg /= ts.size()
	var jobs := []
	for k in Prof.totals:
		var ms := (float(Prof.totals[k]) - float(j0.get(k, 0.0))) / 300.0
		if ms > 0.05: jobs.append([k, ms])
	jobs.sort_custom(func(a, b): return a[1] > b[1])
	var js := 0.0
	for j in jobs: js += j[1]
	print("PROBE %s frame avg %.1f ms, median %.1f, worst %.1f | jobs %.1f ms: %s" % [OS.get_environment("PROBE_TAG"), avg, ts[150], ts[299], js, ", ".join(jobs.slice(0, 8).map(func(j): return "%s %.1f" % [j[0], j[1]]))])
	print("PROBE nodes %d objects %d bodies %d meshes %d" % [Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT), get_tree().root.find_children("*", "CollisionObject3D", true, false).size(), get_tree().root.find_children("*", "GeometryInstance3D", true, false).size()])
	# what's actually within its draw distance of the camera (what the renderer works on each frame)
	var cpos: Vector3 = get_viewport().get_camera_3d().global_position if get_viewport().get_camera_3d() else main.player.global_position
	var live := 0
	var live_b := 0
	for g in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		if not gi.is_visible_in_tree(): continue
		var d := gi.global_position.distance_to(cpos)
		if gi.visibility_range_end > 0.0 and d > gi.visibility_range_end: continue
		if d > 1500.0: continue
		live += 1
		if str(main.get_path_to(gi)).begins_with("Buildings"): live_b += 1
	print("PROBE within draw distance: %d mesh instances (%d in buildings)" % [live, live_b])
	# who owns the mesh instances within 120 m (each is culled and queued on the processor every frame)
	var own := {}
	var pp: Vector3 = main.player.global_position
	for g in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		if not gi.is_visible_in_tree() or gi.global_position.distance_to(pp) > 120.0: continue
		var n: Node = gi
		var key := ""
		for k in 8:
			n = n.get_parent()
			if n == null or n == main: break
			key = str(n.name).rstrip("0123456789_@")
			var sc = n.get_script()
			if sc: key = (sc as Script).resource_path.get_file() + "/" + str(n.name).rstrip("0123456789_@").left(14)
		own[key] = int(own.get(key, 0)) + 1
	# inside the buildings: what each one is (the node under the building, and what the mesh is)
	var bown := {}
	for g in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		if not gi.is_visible_in_tree() or gi.global_position.distance_to(pp) > 120.0: continue
		if gi.visibility_range_end > 0.0 and gi.global_position.distance_to(cpos) > gi.visibility_range_end: continue
		var path := str(main.get_path_to(gi)).split("/")
		if path.size() < 3 or path[0] != "Buildings": continue
		var mn := ""
		if gi is MeshInstance3D and (gi as MeshInstance3D).mesh: mn = (gi as MeshInstance3D).mesh.resource_path.get_file().get_basename()
		var k2: String = str(path[2]).rstrip("0123456789_@") + ("/" + str(path[3]).rstrip("0123456789_@") if path.size() > 4 else "") + ("/" + str(path[4]).rstrip("0123456789_@") if path.size() > 5 else "") + " " + gi.get_class() + (" " + mn if mn != "" else "") + (" r%d" % int(gi.visibility_range_end))
		bown[k2] = int(bown.get(k2, 0)) + 1
	var bk := bown.keys()
	bk.sort_custom(func(a, b): return bown[a] > bown[b])
	print("PROBE in buildings: ", ", ".join(bk.slice(0, 30).map(func(k): return "%s %d" % [k, bown[k]])))
	var ok := own.keys()
	ok.sort_custom(func(a, b): return own[a] > own[b])
	var tot := 0
	for k in ok: tot += own[k]
	print("PROBE %d visible mesh instances within 120 m: " % tot, ", ".join(ok.slice(0, 25).map(func(k): return "%s %d" % [k, own[k]])))
	# who ticks every frame: nodes with _process / _physics_process on, by script (or class)
	var proc := {}
	for n in get_tree().root.find_children("*", "", true, false):
		var pr := n.is_processing() or n.is_physics_processing() or n.is_processing_internal() or n.is_physics_processing_internal()
		if not pr: continue
		var sc = n.get_script()
		var k: String = (sc as Script).resource_path.get_file() if sc else n.get_class()
		proc[k] = int(proc.get(k, 0)) + 1
	var ks := proc.keys()
	ks.sort_custom(func(a, b): return proc[a] > proc[b])
	print("PROBE ticking: ", ", ".join(ks.slice(0, 30).map(func(k): return "%s %d" % [k, proc[k]])))
	# and the time each script's nodes take: switch them off a script at a time and see what the frame saves
	if OS.get_environment("PROBE_SPLIT") != "":
		var base := await _avg(120)
		for k in ks.slice(0, 14):
			var off := []
			for n in get_tree().root.find_children("*", "", true, false):
				var sc = n.get_script()
				var kk: String = (sc as Script).resource_path.get_file() if sc else n.get_class()
				if kk == k and (n.is_processing() or n.is_physics_processing()):
					off.append([n, n.is_processing(), n.is_physics_processing()])
					n.set_process(false); n.set_physics_process(false)
			var ms := await _avg(120)
			for o in off:
				if is_instance_valid(o[0]):
					o[0].set_process(o[1]); o[0].set_physics_process(o[2])
			print("PROBE without %-28s saves %5.2f ms (%d nodes)" % [k, base - ms, off.size()])
	get_tree().quit()

func _avg(n: int) -> float:
	for i in 10: await get_tree().process_frame
	var t0 := Time.get_ticks_usec()
	for i in n: await get_tree().process_frame
	return (Time.get_ticks_usec() - t0) / 1000.0 / n
