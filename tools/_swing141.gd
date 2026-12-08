extends Node
## test (0.2.141): the alternating swings (clip, hand, which way), hits on a zombie's head and body for a few weapons,
## the legs walking under a swing, and the melee recipes / mods at the gunsmith's bench.  As an autoload.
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
	p.holstered = true
	print("S141 mirrored clips: ", ["mx_swing_side_mir", "mx_two_power_mir", "mx_hook_mir"].map(func(c): return p.rig.has_clip(c)))
	var only := OS.get_environment("S141_ONLY")
	for wid in (only.split(",") if only != "" else ["sledge", "machete", "baseball_bat", "knife", "crowbar", "spear"]):
		for target in ["Head", "Spine2"]:
			var z := NPC.new()
			z.kind = "zombie"
			main.add_child(z)
			p.yaw = 0.0; p.body_yaw = 0.0
			z.global_position = p.global_position + Vector3(0, 0, -1.6)
			await get_tree().process_frame
			z.state = "idle"; z.goal_t = 99.0
			for i in 40: await get_tree().physics_frame
			if OS.get_environment("S141_FREEZE") != "": z.set_physics_process(false)
			p.inv.equip["primary"] = Items.fresh(wid, 1)
			m.slot_weapon = "primary"
			var log := []
			for sw in 4:
				if not is_instance_valid(z) or z.dead: break
				if z.down_t <= 0.0: z.global_position = Vector3(p.global_position.x, z.global_position.y, p.global_position.z - 1.6)
				for it in 10:
					var cp := p.active_camera().global_position
					var tp: Vector3 = z.rig.bone_pos(target) + (Vector3(0, 0.05, 0) if target == "Head" else Vector3.ZERO)
					var d: Vector3 = (tp - cp).normalized()
					p.pitch = asin(clampf(d.y, -1.0, 1.0)); p.yaw = atan2(-d.x, -d.z)
					await get_tree().process_frame
				m.weapon = m._pick(); m._show_weapon()
				m.stamina = 100.0; m.cool = 0.0; m._charge_k = 1.0
				var hp0: float = z.hp
				m.start_swing(m.wdef())
				var clip: String = p.rig.action
				var hand := "?"
				for i in 20:
					await get_tree().process_frame
					if m.held and m.held.get_parent(): hand = str(m.held.get_parent().name)
				var ks := []
				for i in 200:
					if m.swing < 0.0: break
					ks.append("%.2f%s" % [m.swing / float(m.wdef().time), "H" if m._hit_done else ""])
					await get_tree().process_frame
				if OS.get_environment("S141_K") != "": print("S141K ", ks)
				log.append("%s/%s/deg%d hp %d->%d%s part %s [aimed %s landed %d winN %d off %s dist %.2f band %s]" % [clip, hand, m.swing_deg, int(hp0), int(z.hp) if is_instance_valid(z) else -1, " DEAD" if (not is_instance_valid(z) or z.dead) else "", m.last_part, m._aimed, m._landed, m._win_n, str(m.debug_off), z.global_position.distance_to(p.global_position) if is_instance_valid(z) else -1.0, m.aim_band()])
				for i in 30: await get_tree().process_frame
			print("S141 %-12s at %-6s: %s" % [wid, target, " | ".join(log)])
			if is_instance_valid(z): z.queue_free()
			await get_tree().process_frame
	if only != "": get_tree().quit()
	# the legs under a swing while walking forward
	p.inv.equip["primary"] = Items.fresh("crowbar", 1)
	m.weapon = m._pick(); m._show_weapon()
	Input.action_press("move_forward")
	for i in 60: await get_tree().physics_frame
	m.cool = 0.0
	m.start_swing(m.wdef())
	var ws := []
	for i in 30:
		await get_tree().process_frame
		if i % 6 == 0: ws.append("%s w%.2f %s" % [p.rig._under_clip, p.rig._under_w, p.rig.action])
	Input.action_release("move_forward")
	print("S141 legs under a swing while walking: ", ws, " speed ", snappedf(Vector3(p.velocity.x, 0, p.velocity.z).length(), 0.1))
	# the gunsmith's bench: what it lists, and fitting the fire mod from it
	var n := 0
	var mods := []
	for id in Items.RECIPES:
		if Items.listed_at(id, "gunbench") and Items.melee_recipe(Items.RECIPES[id]):
			n += 1
			if str(id).begins_with("mod_"): mods.append(id)
	print("S141 gunbench melee recipes ", n, " mods ", mods)
	var cu = main.craft_ui
	var bb := Items.fresh("baseball_bat", 1)
	p.inv.equip["primary"] = bb
	m.slot_weapon = "primary"
	m.weapon = m._pick()
	for k in {"lighter": 1, "fuel_bottle": 1, "tape": 1, "pliers": 1}: p.inv.add(Items.fresh(k, 1))
	var rc: Dictionary = Items.RECIPES["mod_fire"]
	print("S141 fire mod target ", WeaponMods.label(cu.melee_target(rc)) if cu.melee_target(rc) != null else "none", " can (no bench near) ", cu._can(rc))
	cu.sel_id = "mod_fire"
	WeaponMods.fit(cu.melee_target(rc), "fire")
	print("S141 after fit: ", WeaponMods.label(p.inv.equip["primary"]), " wdef burn ", m.wdef().get("burn", 0))
	print("S141 dmg_of sledge %.0f machete %.0f knife %.0f" % [Melee.dmg_of(130), Melee.dmg_of(72), Melee.dmg_of(34)])
	get_tree().quit()
