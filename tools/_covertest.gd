extends Node
## test (0.2.129): a scav that's been hit goes to cover (ScavBrain), and the tree's trace says so
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var main = null
	for i in 600:
		await get_tree().create_timer(0.5).timeout
		main = get_tree().current_scene
		if main and "terrain" in main and main.terrain and main.get("player"): break
	for i in 120: await get_tree().process_frame
	var p: Player = main.player
	p.set("god", true)
	p.global_position = Vector3(677, main.height_at(677, -4992) + 0.3, -4992)
	for i in 240: await get_tree().physics_frame
	for dir in [Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)]:
		var s := NPC.new()
		s.kind = "scav"
		main.add_child(s)
		s.global_position = p.global_position + dir * 18.0
		for i in 20: await get_tree().physics_frame
		s.face_dir = -dir
		s.suspicion = 1.0
		s._alert()
		s.hp = s.hp_max * 0.4 if s.hp_max > 0 else 60.0
		s.hit_at = Time.get_ticks_msec() / 1000.0
		var start := s.global_position
		var hits := 0
		var tp: Vector3 = p.global_position
		for r in [3.5, 7.0, 11.0]:
			for k in 10:
				var q: Vector3 = s.global_position + Vector3(cos(TAU * k / 10.0), 0, sin(TAU * k / 10.0)) * r
				q.y = main.height_at(q.x, q.z)
				if ScavBrain._hides(s, q, tp): hits += 1
		print("COVER probe player=%s hides at %d of 30, find=%s" % [s.player != null, hits, ScavBrain._find_cover(s, tp)])
		var traces := {}
		for i in 360:
			await get_tree().physics_frame
			if is_instance_valid(s): traces["/".join(s.bt_trace)] = traces.get("/".join(s.bt_trace), 0) + 1
		print("COVER dir %s moved %.1f m, cover %s, traces %s" % [dir, start.distance_to(s.global_position), s.cover_pt, traces])
		s.queue_free()
	get_tree().quit()
