extends Node
## test (0.2.131): a zombie walks at you (pictured: stood up, arms up), its leg's broken with a blunt blow, it goes
## down and comes on crawling (pictured). Prints its state, set, speed, capsule. CRAWL_SHOTS=1 for the pictures
## (/tmp/shots/crawl_*.png). Then the melee: a tapped combo's clips, an aimed swing each of the 8 ways, tired swings.
func _shot(nm: String) -> void:
	if OS.get_environment("CRAWL_SHOTS") == "": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/shots/crawl_%s.png" % nm)
	print("CRAWLSHOT ", nm)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var main = null
	for i in 600:
		await get_tree().create_timer(0.5).timeout
		main = get_tree().current_scene
		if main and "terrain" in main and main.terrain and main.get("player"): break
	await get_tree().create_timer(3.0).timeout
	var p = main.player
	p.yaw = 0.0; p.body_yaw = 0.0; p.pitch = 0.0
	p.set_physics_process(false)
	if OS.get_environment("CRAWL_MELEE_ONLY") != "":
		await _melee(p)
		return
	var z := NPC.new()
	z.kind = "zombie"
	main.add_child(z)
	z.global_position = p.global_position + Vector3(0, 0.3, -9.0)
	z.hp = 5000.0
	var cam := Camera3D.new()
	main.add_child(cam)
	cam.fov = 45.0
	cam.current = true
	for i in 60: await get_tree().physics_frame
	z.state = "chase"
	z.vis = 1.0
	for i in 90:
		await get_tree().physics_frame
		cam.global_position = z.global_position + Vector3(2.4, 1.4, -1.6)
		cam.look_at(z.global_position + Vector3(0, 1.0, 0))
	print("CRAWL walker state=%s set=%s reach=%.2f upright=%.2f roll=%.2f tilt=%s v=%.2f" % [z.state, z.anim_set, z.rig.mods.arm_reach, z.rig.mods.upright, z.rig.mods.shoulder_roll, z.rig.mods.head_tilt, Vector2(z.velocity.x, z.velocity.z).length()])
	await _shot("walker_side")
	cam.global_position = z.global_position + Vector3(0, 1.5, 3.0)
	cam.look_at(z.global_position + Vector3(0, 1.0, 0))
	await _shot("walker_front")
	# a blunt blow that breaks the left shin
	z.wear["l_shin"] = float(NPC.SEVER_AT.get("l_shin", 100.0)) * 0.6
	z.hit_kind = "blunt"
	z.take_hit({"l_shin": 1.0}, Vector3(1, 0, 0), z.global_position + Vector3(0, 0.4, 0), 5.0, p, 30.0)
	print("CRAWL hit: crawler=%s set=%s broken=%s down=%.2f cap=%.2f" % [z.crawler, z.anim_set, z.broken, z.down_t, (z.shape.shape as CapsuleShape3D).height])
	var w := 0
	while (z.down_t > 0.0) and w < 900:
		await get_tree().physics_frame
		w += 1
	z.state = "chase"
	var p0: Vector3 = z.global_position
	for i in 180:
		await get_tree().physics_frame
		z.vis = 1.0
		cam.global_position = z.global_position + Vector3(2.0, 1.2, -1.0)
		cam.look_at(z.global_position + Vector3(0, 0.3, 0))
	var moved := Vector2(z.global_position.x - p0.x, z.global_position.z - p0.z).length()
	print("CRAWL after %d frames down: state=%s set=%s clip=%s speed_scale=%.2f moved=%.2f m in 3 s, reach=%.2f head=%.2f m" % [w, z.state, z.anim_set, z.rig.anim.current_animation, z.rig.anim.speed_scale, moved, z.rig.mods.arm_reach, z.rig.bone_pos("Head").y - z.global_position.y])
	await _shot("crawler")
	cam.global_position = z.global_position + Vector3(0, 1.0, 2.5)
	cam.look_at(z.global_position + Vector3(0, 0.3, 0))
	await _shot("crawler_front")
	await _melee(p)

func _melee(p) -> void:
	# the melee: the combo, the 8 ways, tired
	p.set_physics_process(true)
	p.holstered = true
	var m: Melee = p.melee
	p.inv.equip["primary"] = Items.fresh("machete", 1)
	m.slot_weapon = "primary"
	m.weapon = m._pick()
	m._show_weapon()
	var wd: Dictionary = Melee.WEAPONS[m.weapon]
	var names := []
	m._combo_i = 0
	for k in 4:
		m.aim_deg = -1
		var c: Array = m._next_clip()
		names.append(c[0] if c.size() else "?")
		m._combo_i += 1
	print("CRAWL combo clips (", m.weapon, "): ", names)
	var ways := []
	for d in [0, 45, 90, 135, 180, 225, 270, 315]:
		m.aim_deg = d
		var c2: Array = m._next_clip()
		ways.append("%d:%s" % [d, c2[0] if c2.size() else "?"])
	m.aim_deg = -1
	print("CRAWL aimed: ", ways)
	print("CRAWL snap: (1,0)=%d (0,-1)=%d (-1,0)=%d (0,1)=%d (0.7,0.7)=%d" % [Melee.snap_deg(Vector2(1, 0)), Melee.snap_deg(Vector2(0, -1)), Melee.snap_deg(Vector2(-1, 0)), Melee.snap_deg(Vector2(0, 1)), Melee.snap_deg(Vector2(0.7, 0.7))])
	# swing timing, fresh and tired
	var gm = Settings.v.get("game_mode", "creative")
	Settings.v["game_mode"] = "survival"
	for tired in [false, true]:
		m.stamina = 0.0 if tired else 100.0
		m.cool = 0.0
		m._charge_k = 1.0
		m.start_swing(wd)
		var dmgk := 0.5 if m._tired else 1.0
		var t := 0.0
		while m.swing >= 0.0 and t < 5.0:
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
		print("CRAWL swing tired=%s: tk=%.2f took %.2f s (time %.2f), dmg x%.1f" % [tired, m._tk, t, float(wd.time), dmgk])
		for i in 20: await get_tree().process_frame
	Settings.v["game_mode"] = gm
	print("CRAWL DONE")
	get_tree().quit()
