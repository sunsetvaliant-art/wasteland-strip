extends Node
## test (0.2.137): the fire lighter and the shock pack on weapons in the hand (cold as it comes out, lit a moment
## later), the fire one lying on the ground (out), and a zombie electrocuted by a shock hit: rigid and shaking, then
## over, then up. SH_SHOTS=1 pictures (/tmp/shots/sh_*.png).  As an autoload.
func _shot(nm: String) -> void:
	if OS.get_environment("SH_SHOTS") == "": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/shots/sh_%s.png" % nm)
	print("SHSHOT ", nm)

func _frames(n: int) -> void:
	for i in n: await get_tree().physics_frame

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var main = null
	for i in 600:
		await get_tree().create_timer(0.5).timeout
		main = get_tree().current_scene
		if main and "terrain" in main and main.terrain and main.get("player"): break
	for i in 90: await get_tree().process_frame
	var p = main.player
	p.holstered = true
	p.yaw = 0.0; p.pitch = 0.0
	var m: Melee = p.melee
	var fire_bat := Items.fresh("baseball_bat", 1)
	WeaponMods.fit(fire_bat, "wire"); WeaponMods.fit(fire_bat, "fire")
	var shock_bat := Items.fresh("bat", 1)
	WeaponMods.fit(shock_bat, "nails"); WeaponMods.fit(shock_bat, "shock")
	var hc := Camera3D.new()
	main.add_child(hc)
	hc.fov = 32.0
	for e in [[fire_bat, "fire"], [shock_bat, "shock"]]:
		p.inv.equip["primary"] = e[0]
		m.slot_weapon = "primary"
		m.weapon = m._pick()
		m._show_weapon()
		for t in [[3, "cold"], [70, "lit"]]:
			for i in t[0]: await get_tree().process_frame
			if m.held:
				var at: Vector3 = m.held.global_position
				var fw: Vector3 = -m.held.global_transform.basis.z
				hc.global_position = at + fw * 0.35 + Vector3(0.6, 0.12, 0.25)
				hc.look_at(at + fw * 0.35)
				hc.current = true
				await _shot("%s_%s" % [e[1], t[1]])
				hc.current = false
	print("SH lit flames emitting: ", m.held.find_children("*", "CPUParticles3D", true, false).filter(func(c): return c.emitting).size())
	# the fire one on the ground: out
	var wi = WorldItem.spawn(main, [fire_bat.duplicate(true)], p.global_position + Vector3(1.0, 0.5, -1.5))
	for i in 90: await get_tree().physics_frame
	var lit_on_ground := 0
	for c in wi.find_children("*", "CPUParticles3D", true, false): if c.emitting: lit_on_ground += 1
	print("SH on the ground: flames emitting %d" % lit_on_ground)
	hc.global_position = wi.global_position + Vector3(0.5, 0.5, 0.6)
	hc.look_at(wi.global_position)
	hc.current = true
	await _shot("ground")
	hc.current = false
	wi.queue_free()
	# a zombie, shocked
	var z := NPC.new()
	z.kind = "zombie"
	main.add_child(z)
	z.global_position = p.global_position + Vector3(0, 0.3, -2.0)
	z.hp = 3000.0
	await _frames(120)
	var cam := Camera3D.new()
	main.add_child(cam)
	cam.fov = 45.0
	cam.global_position = z.global_position + Vector3(2.4, 1.4, 1.0)
	cam.look_at(z.global_position + Vector3(0, 1.0, 0))
	cam.current = true
	m.weapon = m._pick()
	m._wd_frame = -1
	m._land(m.wdef(), z, "chest", z.rig.bone_pos("Spine2"), Vector3(0, 0, -1))
	print("SH shocked: shock_t %.2f powered %s ragdoll shock %.2f" % [z.shock_t, z.powered(), z.ragdoll.shock_t if z.powered() else -1.0])
	var t := 0.0
	var marks := [0.15, 0.5, 1.0, 1.45, 1.9, 2.6, 5.5]
	var mi := 0
	var pos0: Vector3 = z.global_position
	while t < 7.0 and mi < marks.size():
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if t >= marks[mi]:
			print("SH +%.2f shock %.2f down %.2f rise %.2f moved %.2f head y %.2f" % [t, z.shock_t, z.down_t, z.rise_t, (z.global_position - pos0).length(), z.rig.bone_pos("Head").y - pos0.y])
			await _shot("z_%03d" % int(marks[mi] * 100))
			mi += 1
	print("SH DONE")
	get_tree().quit()
