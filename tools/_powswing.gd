extends Node
## test (0.2.133): real swings at a powered zombie stood in front of you, logged over the next 2.5 s (alive, down,
## crawling, powered, strengths/shown). PS_CASES=sledge,sledge_charged,machete_leg,bat_head. PS_SHOTS=1 pictures
## (/tmp/shots/ps_<case>_<t>.png from the side).  As an autoload.
var PS_D := 1.6
func _shot(nm: String) -> void:
	if OS.get_environment("PS_SHOTS") == "": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/shots/ps_%s.png" % nm)

func _st(z) -> String:
	if not is_instance_valid(z): return "gone"
	var hv: Vector3 = z.velocity * Vector3(1, 0, 1)
	var o := "[%s act=%s v %.1f knock %.2f stag %.2f ps %.2f] " % [String(z.rig.anim.current_animation).trim_prefix("pool/"), z.rig.action, hv.length(), z.knock_t, z.stagger, z.rig.anim.speed_scale]
	o += "hp %4.0f %s%s%s%s " % [z.hp, "DEAD " if z.dead else "", "DOWN " if z.down_t > 0.0 else "", "CRAWL " if z.crawler else "", "PW" if z.powered() else ("rag" if z.ragdoll else "anim")]
	var r = z.ragdoll
	if r and is_instance_valid(r) and r.powered and r.limp:
		o += "FALL k %.2f stun %.2f " % [r.fall_k, r.stun]
	if r and is_instance_valid(r) and r.powered:
		for p in ["head", "chest", "l_upperarm", "pelvis", "l_thigh", "r_shin"]:
			o += "%s %.1f/%.1f " % [p.substr(0, 4), float(r.strength.get(p, -1)), float(r.show.get(p, -1))]
	return o

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.get_environment("PS_D") != "": PS_D = float(OS.get_environment("PS_D"))
	var main = null
	for i in 600:
		await get_tree().create_timer(0.5).timeout
		main = get_tree().current_scene
		if main and "terrain" in main and main.terrain and main.get("player"): break
	for i in 120: await get_tree().process_frame
	var p: Player = main.player
	var m: Melee = p.melee
	p.holstered = true
	var cases := (OS.get_environment("PS_CASES") if OS.get_environment("PS_CASES") != "" else "sledge,sledge_charged,machete_leg,bat_head").split(",")
	var cam := Camera3D.new()
	main.add_child(cam)
	cam.fov = 50.0
	for cs in cases:
		var wid := {"sledge_direct": "sledge", "charged_direct": "sledge", "charged_behind_direct": "sledge", "sledge": "sledge", "sledge_charged": "sledge", "machete_leg": "machete", "bat_head": "bat"}[cs] as String
		var bone := {"sledge_direct": "Spine2", "charged_direct": "Spine2", "charged_behind_direct": "Spine2", "sledge": "Spine2", "sledge_charged": "Spine2", "machete_leg": "LeftLeg", "bat_head": "Face"}[cs] as String
		var z := NPC.new()
		z.kind = "zombie"
		main.add_child(z)
		p.yaw = 0.0
		p.body_yaw = 0.0
		z.global_position = p.global_position + Vector3(0, 0, -PS_D)
		z.rotation.y = 0.0
		await get_tree().process_frame
		z.state = "idle"
		z.goal_t = 99.0
		for i in 60: await get_tree().physics_frame
		p.inv.equip["primary"] = Items.fresh(wid, 1)
		m.slot_weapon = "primary"
		var swings := 6 if cs == "machete_leg" else (2 if cs == "sledge" or cs == "sledge_direct" else 1)
		for sw in swings:
			if not is_instance_valid(z) or z.dead or z.crawler: break
			z.global_position = Vector3(z.global_position.x, z.global_position.y, p.global_position.z - PS_D) if z.down_t <= 0.0 else z.global_position
			for it2 in 20:
				var cp := p.active_camera().global_position
				var tp: Vector3 = (z.rig.bone_pos("Head") + Vector3(0, 0.05, 0)) if bone == "Face" else z.rig.bone_pos(bone)
				var d: Vector3 = (tp - cp).normalized()
				p.pitch = asin(clampf(d.y, -1.0, 1.0))
				p.yaw = atan2(-d.x, -d.z)
				for i in 2: await get_tree().process_frame
			m.weapon = m._pick()
			m._show_weapon()
			m.stamina = 100.0
			m.cool = 0.0
			m._charge_k = 1.8 if cs == "sledge_charged" else 1.0
			var hp0: float = z.hp
			if cs.ends_with("_direct"):
				# the blow _land would give a sledgehammer on the chest (no swing: the test's aim can't miss)
				var wd: Dictionary = Melee.WEAPONS.sledge
				var push := Vector3(0.6, 0, -0.8).normalized() if not cs.ends_with("behind_direct") else Vector3(-0.2, 0, 1.0).normalized()
				z.hit_kind = "blunt"
				var ck := 1.8 if cs.begins_with("charged") else 1.0
				if cs.ends_with("behind_direct"): z.rotation.y = 0.0
				z.take_hit({"chest": float(wd.dmg) * ck, "pelvis": float(wd.dmg) * 0.25 * ck}, push, z.rig.bone_pos("Spine2"), float(wd.force), p, float(wd.p) * Melee.MELEE_K * ck)
			else:
				m.start_swing(Melee.WEAPONS[m.weapon])
			var t := 0.0
			var hit_t := -1.0
			var shots := [0.1, 0.25, 0.5, 0.9, 1.6]
			var si := 0
			var logt := 0.0
			cam.current = OS.get_environment("PS_SHOTS") != ""
			while t < 2.6:
				await get_tree().physics_frame
				t += get_physics_process_delta_time()
				if is_instance_valid(z):
					cam.global_position = p.global_position + Vector3(3.2, 1.4, -0.9)
					cam.look_at(z.global_position + Vector3(0, 0.9, 0))
				if hit_t < 0.0 and is_instance_valid(z) and (z.hp < hp0 or z.dead):
					t = 0.0 if cs.ends_with("_direct") else t
					hit_t = t
					print("PS %s swing %d HIT at %.2f s on %s: %s" % [cs, sw, t, m.last_part, _st(z)])
				if hit_t >= 0.0:
					if t - logt >= 0.2:
						logt = t
						print("PS %s  +%.1f  %s" % [cs, t - hit_t, _st(z)])
					if si < shots.size() and t - hit_t >= shots[si] and sw == swings - 1 or (si < shots.size() and t - hit_t >= shots[si] and (z.crawler or z.dead)):
						await _shot("%s_%d" % [cs, int(shots[si] * 100)])
						si += 1
			if hit_t < 0.0: print("PS %s swing %d MISSED (%s)" % [cs, sw, _st(z)])
			m._charge_k = 1.0
		print("PS %s END %s" % [cs, _st(z)])
		cam.current = false
		if is_instance_valid(z):
			if z.ragdoll and is_instance_valid(z.ragdoll): z.ragdoll.queue_free()
			z.queue_free()
		for i in 20: await get_tree().process_frame
	print("PS DONE")
	get_tree().quit()
