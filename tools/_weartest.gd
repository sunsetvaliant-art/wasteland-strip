extends Node
## test (0.2.119): machete at one arm until it comes off; bat at the legs (a sweep); hit-stop and the view kick
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var main = null
	for i in 600:
		await get_tree().create_timer(0.5).timeout
		main = get_tree().current_scene
		if main and "terrain" in main and main.terrain and main.get("player"): break
	for i in 60: await get_tree().process_frame
	var p: Player = main.player
	var m: Melee = p.melee
	for case in [["machete", "l_upperarm"], ["bat", "l_thigh"], ["bat", "chest"], ["sledge", "chest"], ["fists", "head"], ["sledge", "r_upperarm"], ["bat", "r_upperarm"], ["nail_bat", "l_forearm"], ["shovel", "head"]]:
		var z := NPC.new()
		z.kind = "zombie"
		main.add_child(z)
		z.global_position = p.global_position + Vector3(0, 0, -1.4)
		await get_tree().process_frame
		z.set_physics_process(false)
		for i in 10: await get_tree().process_frame
		var w: Dictionary = Melee.WEAPONS[case[0]]
		m.weapon = case[0]
		m._charge_k = 1.8 if case[0] == "shovel" else 1.0
		var out := []
		for hit in 6:
			if not is_instance_valid(z) or z.dead: break
			var pt: Vector3 = z.rig.bone_pos(Rig.HIT_BONES[case[1]])
			var before_down: float = z.down_t
			m._land(w, z, case[1], pt, Vector3(-1, 0, 0))
			var hs := m.hitstop
			for i in 12: await get_tree().process_frame
			var severed: bool = z.rig.mods.severed.has(z.rig.bone(Rig.HIT_BONES[case[1]])) if is_instance_valid(z) else false
			out.append("hit%d: wear %.0f bal %.2f down %s severed %s dead %s hitstop %.3f trauma %.2f limp %s broken %s spd" % [hit + 1, float(z.wear.get(case[1], 0.0)), z.balance, z.down_t > 0.0, severed, z.dead, hs, p.trauma, str(z.rig.mods.limp.keys()) if is_instance_valid(z) else "-", str(z.broken.keys()) if is_instance_valid(z) else "-"])
			z.balance = NPC.BALANCE if case[1] != "l_thigh" else z.balance
		print("WT %s on %s:\n   %s" % [case[0], case[1], "\n   ".join(out)])
		if is_instance_valid(z): z.queue_free()
		for i in 20: await get_tree().process_frame
	get_tree().quit()
