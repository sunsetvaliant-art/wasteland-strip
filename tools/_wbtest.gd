extends Node
## test (0.2.135): the weapon bench. Builds one in front of you (picture), gives you weapons and parts, fits mods
## through the bench screen (picture of it), checks the numbers, lands hits on a zombie (charges run down, it bleeds),
## and pictures each modded weapon in your hand.  WB_SHOTS=1 for pictures (/tmp/shots/wb_*.png). As an autoload.
func _shot(nm: String) -> void:
	if OS.get_environment("WB_SHOTS") == "": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/shots/wb_%s.png" % nm)
	print("WBSHOT ", nm)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var main = null
	for i in 600:
		await get_tree().create_timer(0.5).timeout
		main = get_tree().current_scene
		if main and "terrain" in main and main.terrain and main.get("player"): break
	for i in 90: await get_tree().process_frame
	var p = main.player
	Settings.v["game_mode"] = "survival"
	p.holstered = true
	p.yaw = 0.0; p.pitch = -0.2
	# the bench
	var bb = main.get("base")
	var b: BasePiece = bb.spawn("weaponbench", "wood", p.global_position + Vector3(0, 0, -2.2), 0.0)
	var cam := Camera3D.new()
	main.add_child(cam)
	cam.global_position = b.global_position + Vector3(1.6, 1.7, 2.4)
	cam.look_at(b.global_position + Vector3(0, 0.9, 0))
	cam.current = true
	for i in 10: await get_tree().process_frame
	await _shot("bench")
	cam.current = false
	print("WB menu: ", b.menu(p).map(func(e): return e[0]))
	# weapons and parts
	for it in [["baseball_bat", 1], ["bat", 1], ["machete", 1], ["katana", 1], ["barbed_wire", 2], ["tape", 3], ["nails", 2], ["battery_pack", 2], ["wire", 4], ["cloth", 4], ["fuel_bottle", 2], ["pliers", 1], ["hammer", 1], ["lighter", 1]]:
		p.inv.add(Items.fresh(it[0], it[1]))
	var wb: WeaponBenchUI = main.weapon_bench_ui
	wb.open_bench()
	var ws := wb.weapons()
	print("WB weapons: ", ws.map(func(s): return s.id))
	var bat = ws.filter(func(s): return s.id == "baseball_bat")[0]
	var cb = ws.filter(func(s): return s.id == "bat")[0]
	var mach = ws.filter(func(s): return s.id == "machete")[0]
	print("WB why nails on machete: '%s', on baseball bat: '%s'" % [WeaponMods.why_not("machete", "nails"), WeaponMods.why_not("baseball_bat", "nails")])
	wb.sel = bat; wb._fit("wire"); wb._fit("shock")
	wb.sel = cb; wb._fit("nails"); wb._fit("fire")
	wb.sel = mach; wb._fit("wire")
	print("WB fitted: %s | %s | %s" % [WeaponMods.label(bat), WeaponMods.label(cb), WeaponMods.label(mach)])
	print("WB left: barbed %d tape %d nails %d packs %d wire %d cloth %d fuel %d" % [p.inv.count("barbed_wire"), p.inv.count("tape"), p.inv.count("nails"), p.inv.count("battery_pack"), p.inv.count("wire"), p.inv.count("cloth"), p.inv.count("fuel_bottle")])
	print("WB baseball bat numbers: ", WeaponMods.eff("baseball_bat", WeaponMods.mods_of(bat)))
	wb.sel = bat
	wb._refresh()
	for i in 30: await get_tree().process_frame
	await _shot("screen")
	wb.close()
	# in the hand: hit a zombie with the shock + wire bat
	p.inv.equip["primary"] = bat
	var m: Melee = p.melee
	m.slot_weapon = "primary"
	m.weapon = m._pick()
	m._show_weapon()
	var z := NPC.new()
	z.kind = "zombie"
	main.add_child(z)
	z.global_position = p.global_position + Vector3(0, 0, -1.5)
	z.hp = 400.0
	for i in 30: await get_tree().physics_frame
	var c0 := int(WeaponMods.mods_of(bat).charge)
	for k in 3:
		m._land(m.wdef(), z, "chest", z.rig.bone_pos("Spine2"), Vector3(0.5, 0, 0))
		for i in 12: await get_tree().physics_frame
	print("WB after 3 hits: charge %d -> %d, bleeding %.1f s at %.0f/s, stagger %.2f, hp %.0f" % [c0, int(WeaponMods.mods_of(bat).charge), z.bleed_t, z.bleed_rate, z.stagger, z.hp])
	var hp1: float = z.hp
	for i in 120: await get_tree().physics_frame
	print("WB 1 s later hp %.0f (bled %.0f)" % [z.hp, hp1 - z.hp])
	# run the battery flat
	WeaponMods.mods_of(bat).charge = 1
	m._wd_frame = -1
	m._land(m.wdef(), z, "chest", z.rig.bone_pos("Spine2"), Vector3(0.5, 0, 0))
	m._wd_frame = -1
	print("WB flat: label '%s', shock in numbers: %s" % [WeaponMods.label(bat), m.wdef().has("shock")])
	z.queue_free()
	WeaponMods.recharge(bat)
	# each in the hand
	var hc := Camera3D.new()
	main.add_child(hc)
	hc.fov = 35.0
	for s in [bat, cb, mach]:
		p.inv.equip["primary"] = s
		m.weapon = m._pick()
		m._show_weapon()
		for i in 20: await get_tree().process_frame
		if m.held:
			var at: Vector3 = m.held.global_position
			var fw: Vector3 = -m.held.global_transform.basis.z
			hc.global_position = at + fw * 0.45 + Vector3(0.75, 0.25, 0.3)
			hc.look_at(at + fw * 0.5)
			hc.current = true
			for i in 6: await get_tree().process_frame
			await _shot("held_" + str(s.id))
			hc.current = false
	print("WB DONE")
	get_tree().quit()
