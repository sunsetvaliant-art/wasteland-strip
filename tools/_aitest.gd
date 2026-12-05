extends Node
## test (0.2.120): what a scav sees of you by day and by night (standing, crouched, torch on), and how much of its
## shooting lands in 12 s at 25 m (day, night)
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var main = null
	for i in 600:
		await get_tree().create_timer(0.5).timeout
		main = get_tree().current_scene
		if main and "terrain" in main and main.terrain and main.get("player"): break
	for i in 60: await get_tree().process_frame
	var p: Player = main.player
	# a way that's open for 55 m
	var way := Vector3(0, 0, -1)
	for k in 16:
		var dv := Vector3(0, 0, -1).rotated(Vector3.UP, k * TAU / 16.0)
		var ok := true
		for dd in [8.0, 15.0, 25.0, 30.0, 50.0]:
			var a: Vector3 = p.global_position + Vector3(0, 1.3, 0)
			var b: Vector3 = p.global_position + dv * dd
			b.y = main.height_at(b.x, b.z) + 1.6
			var q := PhysicsRayQueryParameters3D.create(a, b, 1, [p.get_rid()])
			if not p.get_world_3d().direct_space_state.intersect_ray(q).is_empty(): ok = false
		if ok:
			way = dv
			break
	print("AI way ", way)
	for tod in [13.0, 0.5]:
		main.sky.tod = tod
		for i in 10: await get_tree().process_frame
		for dist in [8.0, 15.0, 30.0, 50.0]:
			var z := NPC.new()
			z.kind = "scav"
			main.add_child(z)
			z.global_position = p.global_position + way * dist
			await get_tree().process_frame
			z.set_physics_process(false)
			z.face_dir = -way
			var row := []
			for stance in ["stand", "crouch", "flash"]:
				p.crouching = stance == "crouch"
				z._flash_t = 1.0 if stance == "flash" else 0.0
				z.see_t = 0.0
				z._perceive(0.15)
				row.append("%s %.2f" % [stance, z.vis])
			p.crouching = false
			print("AI tod %4.1f night %.2f dist %2.0f: %s  (dark %.2f)" % [tod, SkyCycle.inst.night, dist, ", ".join(row), z.dark_k])
			z.queue_free()
			await get_tree().process_frame
		# shooting: 12 s from 25 m at you standing still
		var s := NPC.new()
		s.kind = "scav"
		main.add_child(s)
		s.global_position = p.global_position + way * 25.0
		for i in 20: await get_tree().process_frame
		p.hp = 100.0
		p.set("god", false)
		s.face_dir = -way
		s.suspicion = 1.0
		s._alert()
		var shots := 0
		var t := 0.0
		var hp0 := p.hp
		while t < 12.0 and is_instance_valid(s) and not p.dead:
			var a0: int = s.gun.ammo if s.gun else 0
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
			if s.gun and s.gun.ammo < a0: shots += a0 - s.gun.ammo
			if p.hp < 30.0: p.hp = 100.0; hp0 += 70.0
		print("AI creative %s " % Settings.creative(), "tod %4.1f: shot %d times, took %.0f hp, aim_err now %.2f vis %.2f state %s" % [tod, shots, hp0 - p.hp, s.aim_err, s.vis, s.state])
		s.queue_free()
		for i in 10: await get_tree().process_frame
	get_tree().quit()
