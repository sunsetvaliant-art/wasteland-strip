extends Node
## test (0.2.147): the arc swing and the balance brain. A zombie stood in front of you (ARC_D m), a swing at the
## height given (ARC_CASES "weapon:height[:charge]" comma separated, height above its feet: 1.6 head, 1.2 chest,
## 0.5 knees), logged every 0.1 s for 4 s: the arc's phase, what it hit, the zombie's state (staggering: steps, the
## capture point's distance, the call it made), where it's got to. ARC_SHOTS=1: pictures from the side
## (/tmp/shots/arc_<case>_<t>.png). As an autoload.
var D := 1.7
func _shot(nm: String) -> void:
	if OS.get_environment("ARC_SHOTS") == "": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/shots/arc_%s.png" % nm)

func _st(z, p0: Vector3) -> String:
	if not is_instance_valid(z): return "gone"
	var r = z.ragdoll
	var o := "hp %3.0f %s%s%s%s moved %.2f " % [z.hp, "DEAD " if z.dead else "", "DOWN " if z.down_t > 0.0 else "", "STAG " if z.stag else "", "CRAWL " if z.crawler else "", Vector2(z.global_position.x - p0.x, z.global_position.z - p0.z).length()]
	if r and is_instance_valid(r) and r.powered:
		var cs: Array = r.com_state(true)
		var v: Vector3 = cs[1]
		o += "v %.2f h %.2f " % [Vector2(v.x, v.z).length(), (cs[0] as Vector3).y - r.st_gy]
		if r.stag: o += "brain_v %.2f steps %d xi-off %.2f " % [r.st_v.length(), r.st_steps, Vector2(r.st_xi.x - (cs[0] as Vector3).x, r.st_xi.z - (cs[0] as Vector3).z).length()]
		if r.st_result != "": o += "[%s] " % r.st_result
		if r.limp:
			o += "FALL k %.2f " % r.fall_k
			if OS.get_environment("ARC_DBG") == "3":
				for pp in r.bodies:
					if is_instance_valid(r.bodies[pp]): o += "%s %.1f " % [pp.substr(0, 5), (r.bodies[pp] as RigidBody3D).linear_velocity.length()]
	return o

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.get_environment("ARC_D") != "": D = float(OS.get_environment("ARC_D"))
	var main = null
	for i in 600:
		await get_tree().create_timer(0.5).timeout
		main = get_tree().current_scene
		if main and "terrain" in main and main.terrain and main.get("player"): break
	for i in 120: await get_tree().process_frame
	var p: Player = main.player
	var m: Melee = p.melee
	p.holstered = true
	p.first_person = false
	p._apply_camera()
	var cases := (OS.get_environment("ARC_CASES") if OS.get_environment("ARC_CASES") != "" else "sledge:1.2,sledge:0.45,bat:1.3,machete:1.5,sledge:1.2:1.8").split(",")
	var cam := Camera3D.new()
	main.add_child(cam)
	cam.fov = 55.0
	for i in 1200:
		if p.is_on_floor() and absf(p.velocity.y) < 0.05: break
		await get_tree().physics_frame
	print("ARC player at %s on floor %s" % [str(p.global_position), str(p.is_on_floor())])
	for cs in cases:
		var a := cs.split(":")
		var wid: String = a[0]
		var hh := float(a[1])
		var ck := float(a[2]) if a.size() > 2 else 1.0
		var z := NPC.new()
		z.kind = "zombie"
		main.add_child(z)
		p.yaw = 0.0
		p.body_yaw = 0.0
		p.velocity = Vector3.ZERO
		z.global_position = p.global_position + Vector3(0, 0, -D)
		z.rotation.y = PI
		await get_tree().process_frame
		z.state = "idle"
		z.goal_t = 99.0
		for i in 90: await get_tree().physics_frame
		z.global_position = Vector3(p.global_position.x, z.global_position.y, p.global_position.z - D)
		z.stagger = 5.0
		p.inv.equip["primary"] = Items.fresh(wid, 1)
		m.slot_weapon = "primary"
		m.weapon = m._pick()
		m._show_weapon()
		m.stamina = 100.0
		m.cool = 0.0
		# look so the crosshair's at that height that far out
		var w: Dictionary = m.wdef()
		var R: float = Melee.ARC_GRIP_R + 0.15 + float(Melee.LEN.get(wid, 0.6))
		# (ARC_BONE: look at that bone of it instead of a height)
		var lb := OS.get_environment("ARC_BONE")
		for it in 30:
			var c: Vector3 = p.active_camera().global_position
			var tgt: Vector3 = p.global_position + Vector3(0, hh, -R)
			if a.size() > 3: tgt = z.rig.bone_pos(a[3])
			var d: Vector3 = (tgt - c).normalized()
			p.pitch = asin(clampf(d.y, -1.0, 1.0))
			p.yaw = atan2(-d.x, -d.z)
			await get_tree().process_frame
		z.global_position = Vector3(p.global_position.x, z.global_position.y, p.global_position.z - D)
		z.state = "idle"
		var p0: Vector3 = z.global_position
		m.debug_on = OS.get_environment("ARC_DBG") != ""
		m._arc_begin(w)
		m._arc.charge = ck
		var bh := ""
		for bn in ["Hips", "Spine1", "Neck", "Head", "LeftLeg", "LeftArm"]:
			bh += "%s %s " % [bn, str((z.rig.bone_pos(bn) - z.global_position).snapped(Vector3.ONE * 0.01))]
		print("ARC %s zombie %s set %s bones %s" % [cs, str(z.get("model_name")), str(z.anim_set), bh])
		print("ARC %s begin: R %.2f H %.2f ts %.2f mass %.1f (zombie at %.2f)" % [cs, R, float(m._arc.H), Melee.arc_time(w, float(m._arc.L), ck), Melee.arc_mass(w), D])
		var t := 0.0
		var logt := -1.0
		var hit_logged := false
		var shots := [0.3, 0.6, 0.9, 1.3, 1.8, 2.6]
		var si := 0
		cam.current = OS.get_environment("ARC_SHOTS") != ""
		while t < 4.0:
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
			if is_instance_valid(z):
				cam.global_position = p0 + Vector3(3.6, 1.3, 0.6)
				cam.look_at(p0 + Vector3(0, 0.9, 0.6))
			# held where it was stood till the blow lands (it'd walk at you)
			if not hit_logged and is_instance_valid(z) and not z.stag and z.down_t <= 0.0:
				z.stagger = 0.5
			if not hit_logged and m._landed > 0:
				hit_logged = true
				print("ARC %s HIT %s at %.2f s" % [cs, m.last_part, t])
			if t - logt >= 0.1:
				logt = t
				var ph: String = str(m._arc.get("phase", "-")) if not m._arc.is_empty() else "-"
				print("ARC %s %.1f arc %s th %.2f H %.2f me %s z %s | %s" % [cs, t, ph, float(m._arc.get("th", 0.0)) if not m._arc.is_empty() else 0.0, float(m._arc.get("H", 0.0)) if not m._arc.is_empty() else 0.0, str(p.global_position.snapped(Vector3.ONE * 0.01)), str(z.global_position.snapped(Vector3.ONE * 0.01)) if is_instance_valid(z) else "-", _st(z, p0)])
				if OS.get_environment("ARC_DBG") == "2" and m.held and not m._arc.is_empty(): print("    held %s tip %s grip %s" % [str(m.held.global_position.snapped(Vector3.ONE * 0.01)), str((m.held.global_transform * Vector3(0, 0, -float(m._arc.L))).snapped(Vector3.ONE * 0.01)), str((m._arc_points(float(m._arc.th))[0] as Vector3).snapped(Vector3.ONE * 0.01))])
			if si < shots.size() and t >= shots[si]:
				await _shot("%s_%d" % [cs.replace(":", "_"), int(shots[si] * 10)])
				si += 1
		print("ARC %s END %s" % [cs, _st(z, p0)])
		if m.debug_on:
			var best := 9.0
			for sg in m.arc_debug:
				best = minf(best, Geometry3D.get_closest_point_to_segment(p0 + Vector3(0, hh, 0), sg[0], sg[1]).distance_to(p0 + Vector3(0, hh, 0)))
			print("ARC %s head path came within %.2f of the zombie's axis at that height (%d segments, first %s last %s)" % [cs, best, m.arc_debug.size(), str(m.arc_debug[0][0]) if m.arc_debug.size() > 0 else "-", str(m.arc_debug[m.arc_debug.size() - 1][1]) if m.arc_debug.size() > 0 else "-"])
		cam.current = false
		if is_instance_valid(z):
			if z.ragdoll and is_instance_valid(z.ragdoll): z.ragdoll.queue_free()
			z.queue_free()
		for i in 30: await get_tree().process_frame
	print("ARC DONE")
	get_tree().quit()
