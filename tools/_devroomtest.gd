extends Node
## test (0.2.148): the dev white room. Goes in, watches the zombie come at you and swing (the arms only: how far its
## chest leans off its hips, and the walk under it), hits it with a wound-up sledge and a machete till it should be
## dead (it isn't), turns the limb threshold down in Tune and takes an arm off, opens the panel, copies the values,
## clears the gore, three zombies, comes back out. DEV_SHOTS=1: pictures (/tmp/shots/dev_*.png). As an autoload.
var side_cam: Camera3D
func _shot(nm: String, side_of = null) -> void:
	if OS.get_environment("DEV_SHOTS") == "": return
	var prev := get_viewport().get_camera_3d()
	if side_of != null:
		if side_cam == null:
			side_cam = Camera3D.new()
			side_cam.fov = 50.0
			get_tree().current_scene.add_child(side_cam)
		var at: Vector3 = (side_of as Node3D).global_position
		side_cam.global_position = at + Vector3(3.2, 1.2, 0.9)
		side_cam.look_at(at + Vector3(0, 1.0, 0.9))
		side_cam.current = true
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/shots/dev_%s.png" % nm)
	if side_of != null and prev: prev.current = true

func _lean(z) -> float:
	# how far the chest is off over the hips, across the ground (m)
	var h: Vector3 = z.rig.bone_pos("Hips")
	var s: Vector3 = z.rig.bone_pos("Spine2")
	return Vector2(s.x - h.x, s.z - h.z).length()

func _swing(p, m, z, wid: String, bone: String, ck: float) -> void:
	# (stood back in front of you: a blow sends it off, and it's told to stand still)
	z.global_position = Vector3(p.global_position.x, z.global_position.y, p.global_position.z - 1.6)
	z.velocity = Vector3.ZERO
	for i in 30: await get_tree().physics_frame
	m.dev_weapon = wid
	m.weapon = m._pick()
	m._show_weapon()
	m.cool = 0.0
	for it in 20:
		var c: Vector3 = p.active_camera().global_position
		var d: Vector3 = (z.rig.bone_pos(bone) - c).normalized()
		p.pitch = asin(clampf(d.y, -1.0, 1.0))
		p.yaw = atan2(-d.x, -d.z)
		await get_tree().process_frame
	m._arc_begin(m.wdef())
	m._arc.charge = ck
	for i in 240:
		await get_tree().physics_frame
		if m._arc.is_empty(): break

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var main = null
	for i in 600:
		await get_tree().create_timer(0.5).timeout
		main = get_tree().current_scene
		if main and "terrain" in main and main.terrain and main.get("player"): break
	for i in 120: await get_tree().process_frame
	var p: Player = main.player
	var m: Melee = p.melee
	for i in 1200:
		if p.is_on_floor() and absf(p.velocity.y) < 0.05: break
		await get_tree().physics_frame
	p.first_person = OS.get_environment("DEV_FP") != ""
	p._apply_camera()
	var back := p.global_position
	print("DEV start at %s" % str(back))
	DevRoom.enter(main)
	print("DEV on %s room centre %s zombies %d" % [str(DevRoom.on), str(DevRoom.inst.c), DevRoom.inst.zombies.size()])
	for i in 120: await get_tree().physics_frame
	print("DEV player %s on floor %s hp %.0f weapon %s" % [str(p.global_position.snapped(Vector3.ONE * 0.01)), str(p.is_on_floor()), p.hp, m.weapon])
	var z = DevRoom.inst.zombies[0]
	z.anim_set = "zombie_a"
	await _shot("enter")
	# it comes at you and swings: the lean in the walk and in the swing
	var walk_lean := 0.0; var nw := 0
	var idle_lean := 0.0; var ni := 0
	var sw_lean := 0.0; var ns := 0
	var sw_lean_max := 0.0
	var under_seen := 0.0
	var attacks := 0
	var was := ""
	var shot_sw := false
	var hp0 := p.hp
	for i in 1440:
		await get_tree().physics_frame
		p.velocity = Vector3.ZERO
		var a: String = z.rig.action
		if a != "" and a != was: attacks += 1; print("DEV zombie action %s (under %s body %s only %s)" % [a, str(z.rig.legs_under), str(z.rig.body_under), str(z.rig.under_only)])
		was = a
		if a == "":
			if z.velocity.length() > 0.3: walk_lean += _lean(z); nw += 1
			elif z.velocity.length() < 0.05: idle_lean += _lean(z); ni += 1
		elif a in z.rig.under_only:
			var l := _lean(z)
			sw_lean += l; ns += 1
			sw_lean_max = maxf(sw_lean_max, l)
			under_seen = maxf(under_seen, z.rig._under_w)
			if not shot_sw and z.rig._under_w > 0.9:
				shot_sw = true
				await _shot("attack", z)
				await _shot("attack_fp")
		if i % 120 == 0: print("DEV t %.1f z %s d %.2f state %s action %s" % [i / 120.0, str(z.global_position.snapped(Vector3.ONE * 0.01)), z.global_position.distance_to(p.global_position), z.state, a])
	print("DEV lean standing (no swing) %.3f" % (idle_lean / maxf(ni, 1)))
	print("DEV lean: walking %.3f m, swinging avg %.3f max %.3f (under-blend up to %.2f), %d actions; player hp %.0f -> %.0f" % [walk_lean / maxf(nw, 1), sw_lean / maxf(ns, 1), sw_lean_max, under_seen, attacks, hp0, p.hp])
	# for contrast: the same swing without the trunk held
	z.rig.body_under = false
	var raw_max := 0.0
	var t0 := 0
	while t0 < 600:
		await get_tree().physics_frame
		t0 += 1
		if z.rig.action in z.rig.under_only: raw_max = maxf(raw_max, _lean(z))
	z.rig.body_under = true
	print("DEV lean without body_under: max %.3f" % raw_max)
	# hit it till it should be dead
	DevRoom.inst.hold = true
	DevRoom.inst.apply_flags()
	for n in 6:
		while z.down_t > 0.0 or z.rise_t > 0.0 or z.stag: await get_tree().physics_frame
		m.last_part = "-"
		await _swing(p, m, z, "sledge", "Head" if n % 2 == 0 else "Spine1", 1.8)
		var st := ""
		for i in 240:
			await get_tree().physics_frame
			if z.stag and not st.contains("stag"): st += "stag "
			if z.down_t > 0.0 and not st.contains("down"): st += "down "
		print("DEV sledge %d: hp %.0f dead %s [%s] part %s landed %d d %.2f result %s" % [n, z.hp, str(z.dead), st, m.last_part, m._landed, z.global_position.distance_to(p.global_position), z.ragdoll.st_result if z.ragdoll else "-"])
		if n == 1: await _shot("sledge")
	# limbs: as shipped, then with the threshold down
	print("DEV severed before: %d" % z.rig.mods.severed.size())
	Tune.set_v("z_sever", 0.25)
	for n in 4:
		while z.down_t > 0.0 or z.rise_t > 0.0: await get_tree().physics_frame
		m.last_part = "-"
		await _swing(p, m, z, "machete", "LeftForeArm", 1.0)
		for i in 120: await get_tree().physics_frame
		print("DEV machete %d: part %s severed %d hp %.0f dead %s" % [n, m.last_part, z.rig.mods.severed.size(), z.hp, str(z.dead)])
	await _shot("limbs")
	# the panel
	main.pause_menu.dev_panel.open_panel()
	for i in 10: await get_tree().process_frame
	await _shot("panel")
	print("DEV panel sliders %d, weapon %s" % [main.pause_menu.dev_panel.sliders.size(), main.pause_menu.dev_panel.w_cur])
	print(Tune.dump())
	main.pause_menu.dev_panel.close_panel()
	Tune.reset()
	DevRoom.inst.clear_gore()
	DevRoom.inst.z_count = 3
	DevRoom.inst.respawn()
	for i in 240: await get_tree().physics_frame
	print("DEV three: %d live" % DevRoom.inst.zombies.size())
	await _shot("three")
	DevRoom.leave()
	for i in 60: await get_tree().physics_frame
	print("DEV out: on %s player %s (was %s) weapon %s scale %.2f" % [str(DevRoom.on), str(p.global_position.snapped(Vector3.ONE * 0.01)), str(back.snapped(Vector3.ONE * 0.01)), m.weapon, Engine.time_scale])
	print("DEV DONE")
	get_tree().quit()
