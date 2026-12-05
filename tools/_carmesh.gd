extends Node
## test (0.2.116): what a car is made of, mesh by mesh (name, range, surfaces, shadow), at the F9 report's town
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var main = null
	for i in 600:
		await get_tree().create_timer(0.5).timeout
		main = get_tree().current_scene
		if main and "terrain" in main and main.terrain and main.get("player"): break
	var pt := Vector2(-5391.2, 1147.6)
	main.player.global_position = Vector3(pt.x, main.height_at(pt.x, pt.y) + 0.5, pt.y)
	for i in 900: await get_tree().process_frame
	var done := 0
	for c in get_tree().get_nodes_in_group("vehicles"):
		if not (c is Car) or (c as Node3D).global_position.distance_to(main.player.global_position) > 60.0: continue
		var ms := (c as Node).find_children("*", "GeometryInstance3D", true, false)
		var by := {}
		for m in ms:
			var gi := m as GeometryInstance3D
			var path := str(c.get_path_to(gi.get_parent())).get_slice("/", 0) + "/" + gi.name.rstrip("0123456789")
			var k := "%s r%d %s%s" % [path, int(gi.visibility_range_end), "vis" if gi.is_visible_in_tree() else "hid", " sh" if gi.cast_shadow != 0 else ""]
			by[k] = int(by.get(k, 0)) + 1
		var ks := by.keys()
		ks.sort_custom(func(a, b): return by[a] > by[b])
		print("CM car %s (%s): %d geometry: %s" % [c.name, c.get("kind"), ms.size(), ", ".join(ks.map(func(k): return "%s x%d" % [k, by[k]]))])
		done += 1
		if done >= 3: break
	get_tree().quit()
