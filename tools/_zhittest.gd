extends Node
## test (0.2.113): what each weapon's hit does to a zombie 3 m in front of you (hp kept up so it doesn't die): the
## change in speed (dv = J / m) and whether it twitched, stumbled or went down. ZHIT_SHOTS=1 also saves pictures of a
## bat to the shoulder and a .303 to the chest at the peak of the reaction (/tmp/shots/zhit_*.png).
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var main = null
	for i in 600:
		await get_tree().create_timer(0.5).timeout
		main = get_tree().current_scene
		if main and "terrain" in main and main.terrain and main.get("player"): break
	await get_tree().create_timer(3.0).timeout
	var p = main.player
	var fwd := Vector3(0, 0, -1)
	p.yaw = 0.0; p.body_yaw = 0.0
	var z := NPC.new()
	z.kind = "zombie"
	main.add_child(z)
	z.global_position = p.global_position + fwd * 3.0 + Vector3(0, 0.2, 0)
	for i in 90: await get_tree().physics_frame
	var only := OS.get_environment("ZHIT_ONLY").split(",", false)
	var tests := [["fists", Melee.WEAPONS.fists.p * Melee.MELEE_K, "chest"], [".22", Gun.BULLET_P.ammo_22 * Gun.GUN_K, "chest"],
		["9 mm", Gun.BULLET_P.ammo_9mm * Gun.GUN_K, "chest"], ["machete", Melee.WEAPONS.machete.p * Melee.MELEE_K, "l_upperarm"],
		["crowbar", Melee.WEAPONS.crowbar.p * Melee.MELEE_K, "chest"], ["cricket bat", Melee.WEAPONS.bat.p * Melee.MELEE_K, "head"],
		[".303", Gun.BULLET_P.ammo_303 * Gun.GUN_K, "chest"], [".303 to the leg", Gun.BULLET_P.ammo_303 * Gun.GUN_K, "l_thigh"],
		["12g, 7 of 9 pellets", Gun.BULLET_P.ammo_12g * Gun.GUN_K * 7.0 / 9.0, "chest"], ["sledgehammer", Melee.WEAPONS.sledge.p * Melee.MELEE_K, "chest"]]
	for t in tests:
		if only.size() and not str(t[0]) in only: continue
		if not is_instance_valid(z) or z.dead: break
		# wait till it's up and steady again
		var w := 0
		while (z.down_t > 0.0 or z.rise_t > 0.0 or z.knock_t > 0.0) and w < 900:
			await get_tree().physics_frame
			w += 1
		z.hp = 5000.0
		z.balance = NPC.BALANCE
		z.global_position = Vector3(p.global_position.x, z.global_position.y, p.global_position.z - 3.0)
		for i in 30: await get_tree().physics_frame
		var p0: Vector3 = z.global_position
		z.take_hit({t[2]: 1.0}, Vector3(0, 0, -1), z.global_position + Vector3(0.15, 1.3, 0.1), 5.0, p, float(t[1]))
		if OS.get_environment("ZHIT_SHOTS") != "":
			var cam := Camera3D.new()
			main.add_child(cam)
			cam.fov = 45.0
			cam.global_position = z.global_position + Vector3(3.2, 1.3, 0.6)
			cam.look_at(z.global_position + Vector3(0, 1.0, 0))
			cam.current = true
			for k in 4:
				await get_tree().physics_frame
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("/tmp/shots/zhit_%s_%d.png" % [str(t[0]).replace(" ", "_").replace(".", ""), k])
			cam.queue_free()
		var act: String = z.rig.action
		var v0: Vector3 = z.velocity
		var moved := 0.0
		for i in 60:
			await get_tree().physics_frame
			moved = maxf(moved, p0.z - z.global_position.z)
		var what := "knocked down" if z.down_t > 0.0 or z.ragdoll != null else ("stumbled %.1f m back" % moved if moved > 0.25 else "rocked")
		print("ZHIT %-22s J %5.0f N s  dv %.2f m/s  %s  %s  v0 %s" % [t[0], float(t[1]), float(t[1]) / NPC.MASS, what, ("(" + act + ")") if act != "" else "", str(v0.snapped(Vector3.ONE * 0.1))])
	print("ZHIT_DONE")
	get_tree().quit()
