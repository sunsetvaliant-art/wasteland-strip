extends Node
## test (0.2.149): Tune's two sets (the white room's and the game's), the body parts, a 0.2.148 file read in, the
## panel built. As an autoload, headless.
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# a 0.2.148 file (one set): it's the game's, and the room starts from it
	var f := FileAccess.open(Tune.PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"v": {"w_dmg": 1.5}, "weapons": {"bat": {"dmg": 40.0}}}))
	f = null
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
	print("TUNE old file: game w_dmg %.2f bat dmg %.0f editing %s" % [Tune.f("w_dmg"), Tune.weapon_v("bat", "dmg"), Tune.editing()])
	print("TUNE parts: l_upperarm sever %.0f push %.2f, chest sever %.0f (fallback), pelvis push %.2f, head mus %.2f" % [
		Tune.part("l_upperarm", "sever", -1), Tune.part("l_upperarm", "push"), Tune.part("chest", "sever", -1), Tune.part("pelvis", "push"), Tune.part("head", "mus")])
	DevRoom.enter(main)
	for i in 60: await get_tree().physics_frame
	print("TUNE in room: editing %s w_dmg %.2f (room started from the game's) differs %s" % [Tune.editing(), Tune.f("w_dmg"), str(Tune.room_differs())])
	Tune.set_v("bp_farm_sever", 6.0)
	Tune.set_v("bp_head_dmg", 2.0)
	Tune.set_v("bp_shin_mus", 0.3)
	print("TUNE set in room: farm sever %.0f differs %s" % [Tune.part("r_forearm", "sever", -1), str(Tune.room_differs())])
	# a forearm off in one blow (worn in at 6)
	var z = DevRoom.inst.zombies[0]
	DevRoom.inst.hold = true
	DevRoom.inst.apply_flags()
	for n in 3:
		z.global_position = Vector3(p.global_position.x, z.global_position.y, p.global_position.z - 1.6)
		for i in 60: await get_tree().physics_frame
		m.dev_weapon = "machete"
		m.weapon = m._pick()
		m._show_weapon()
		m.cool = 0.0
		for it in 20:
			var c: Vector3 = p.active_camera().global_position
			var d: Vector3 = (z.rig.bone_pos("RightForeArm") - c).normalized()
			p.pitch = asin(clampf(d.y, -1.0, 1.0))
			p.yaw = atan2(-d.x, -d.z)
			await get_tree().process_frame
		m.last_part = "-"
		m._arc_begin(m.wdef())
		for i in 240:
			await get_tree().physics_frame
			if m._arc.is_empty(): break
		for i in 60: await get_tree().physics_frame
		print("TUNE machete %d: part %s severed %d" % [n, m.last_part, z.rig.mods.severed.size()])
	# the panel
	var dp: DevPanel = main.pause_menu.dev_panel
	dp.open_panel()
	for i in 30: await get_tree().process_frame
	if OS.get_environment("DEV_SHOTS") != "":
		# the forearms' section unfolded, scrolled to it
		for bt in dp.box.find_children("*", "Button", true, false):
			if (bt as Button).text.ends_with("Body part: forearms"): (bt as Button).pressed.emit()
			if (bt as Button).text.ends_with("The white room") or (bt as Button).text.ends_with("The weapon"): (bt as Button).pressed.emit()
		for i in 10: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/shots/tune_panel.png")
	var pcs: Control = dp.root.get_child(0)
	print("TUNE panel box: x %.0f w %.0f (screen %.0f)" % [pcs.global_position.x, pcs.size.x, get_viewport().get_visible_rect().size.x])
	print("TUNE panel: %d sliders, room row %s, pending '%s', sub '%s'" % [dp.sliders.size(), str(dp.room_row.visible), dp.pending.text, dp.sub.text.left(40)])
	dp.close_panel()
	DevRoom.leave()
	for i in 30: await get_tree().physics_frame
	print("TUNE out: editing %s farm sever %.0f (the game's: 32) head dmg %.2f" % [Tune.editing(), Tune.part("r_forearm", "sever", -1), Tune.part("head", "dmg")])
	DevRoom.enter(main)
	for i in 30: await get_tree().physics_frame
	print("TUNE back in: farm sever %.0f (kept)" % Tune.part("r_forearm", "sever", -1))
	Tune.room_to_game()
	DevRoom.leave()
	for i in 30: await get_tree().physics_frame
	print("TUNE after Use these in the game: out, farm sever %.0f head dmg %.2f" % [Tune.part("r_forearm", "sever", -1), Tune.part("head", "dmg")])
	print("TUNE file: %s" % FileAccess.get_file_as_string(Tune.PATH).replace("\n", " ").left(400))
	print(Tune.dump())
	# clean
	Tune.reset()
	Tune.game_to_room()
	Tune.save()
	print("TUNE cleaned: file there %s" % str(FileAccess.file_exists(Tune.PATH)))
	print("TUNE DONE")
	get_tree().quit()
