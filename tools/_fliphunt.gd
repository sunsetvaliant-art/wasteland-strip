extends Node
## test (0.2.150): hunting the bug report's upside-down zombie (a zombie_female mid-swing, standing on its head, in
## the white room with a sledge). Plays like you: the zombie comes at you, you swing at it (a random part, a random
## wind-up) whenever it's in reach, for FLIP_SECS seconds. Every frame it looks at what's shown: the head below the
## hips while the zombie isn't down, getting up or staggering is the bug; it logs what the body was doing.
## As an autoload. FLIP_MODEL=zombie_female (default).
var main
var p
var m
var z
var flips := 0
var flip_t := 0.0
var events: Array = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 600:
		await get_tree().create_timer(0.5).timeout
		main = get_tree().current_scene
		if main and "terrain" in main and main.terrain and main.get("player"): break
	for i in 120: await get_tree().process_frame
	p = main.player
	m = p.melee
	for i in 1200:
		if p.is_on_floor() and absf(p.velocity.y) < 0.05: break
		await get_tree().physics_frame
	DevRoom.enter(main)
	for i in 30: await get_tree().physics_frame
	var secs := float(OS.get_environment("FLIP_SECS")) if OS.get_environment("FLIP_SECS") != "" else 120.0
	var model := OS.get_environment("FLIP_MODEL") if OS.get_environment("FLIP_MODEL") != "" else "zombie_female"
	var weapons := ["sledge", "sledge", "bat", "machete"]
	var rounds := 0
	while rounds < 4:
		rounds += 1
		# a fresh one of that body each round
		DevRoom.inst._clear_zombies()
		var zz := NPC.new()
		zz.kind = "zombie"
		zz.model_key = model
		zz.position = DevRoom.inst.c + Vector3(0, 0.05, -5.0)
		zz.rotation.y = PI
		zz.home = zz.position
		zz.goal = zz.position
		DevRoom.inst.add_child(zz)
		zz.dev = true
		zz.dev_immortal = true
		zz.dev_harmless = true
		zz.state = "chase"
		zz.last_seen = p.global_position
		DevRoom.inst.zombies.append(zz)
		z = zz
		print("FLIP round %d: %s %s" % [rounds, z.model_key, z.anim_set])
		var t := 0.0
		var swing_wait := 0.0
		while t < secs / 4.0:
			await get_tree().physics_frame
			var dt := get_physics_process_delta_time()
			t += dt
			p.velocity = Vector3.ZERO
			p.global_position = Vector3(DevRoom.inst.c.x, p.global_position.y, DevRoom.inst.c.z + 6.0) if p.global_position.distance_to(DevRoom.inst.c) > 11.0 else p.global_position
			_watch(dt)
			swing_wait -= dt
			if swing_wait <= 0.0 and m._arc.is_empty() and z.global_position.distance_to(p.global_position) < 2.2 and z.down_t <= 0.0:
				swing_wait = randf_range(0.6, 2.0)
				_swing(weapons.pick_random(), ["Head", "Spine1", "Spine2", "Hips", "LeftUpLeg", "RightLeg", "LeftForeArm"].pick_random(), randf_range(1.0, 1.8))
	print("FLIP found %d upside-down spells; bodies put back the right way up %d times" % [flips, Ragdoll.snaps])
	for e in events: print("FLIP  %s" % e)
	print("FLIP DONE")
	get_tree().quit()

func _swing(wid: String, bone: String, ck: float) -> void:
	m.dev_weapon = wid
	m.weapon = m._pick()
	m._show_weapon()
	m.cool = 0.0
	var c: Vector3 = p.active_camera().global_position
	var d: Vector3 = (z.rig.bone_pos(bone) - c).normalized()
	p.pitch = asin(clampf(d.y, -1.0, 1.0))
	p.yaw = atan2(-d.x, -d.z)
	m._arc_begin(m.wdef())
	if not m._arc.is_empty(): m._arc.charge = ck
	events.append("%.1f swing %s at %s x%.1f" % [Time.get_ticks_msec() / 1000.0, wid, bone, ck])
	if events.size() > 400: events = events.slice(-200)

func _watch(dt: float) -> void:
	if z == null or not is_instance_valid(z) or z.dead: return
	var sk: Skeleton3D = z.rig.skel
	var xf := sk.global_transform
	var hp := xf * sk.get_bone_global_pose(sk.find_bone("Hips")).origin
	var hd := xf * sk.get_bone_global_pose(sk.find_bone("Head")).origin
	var busy: bool = z.down_t > 0.0 or z.rise_t > 0.0 or z.stag
	var bad: bool = hd.y - hp.y < 0.15 and not busy and not z.crawler
	if bad:
		flip_t += dt
		if flip_t > 0.25 and flip_t - dt <= 0.25:
			flips += 1
			var rd = z.ragdoll
			var info := "no ragdoll"
			if rd != null and is_instance_valid(rd):
				var cu := "-"
				if rd.bodies.has("chest"): cu = str(snappedf(rad_to_deg((rd.bodies["chest"] as Node3D).global_transform.basis.y.angle_to(Vector3.UP)), 1.0))
				info = "powered %s limp %s stag %s shock %.2f chest-body tilt %s show chest %.2f pelvis %.2f strength chest %.2f pelvis %.2f result '%s'" % [
					str(rd.powered), str(rd.get("limp")), str(rd.stag), float(rd.get("shock_t")), cu, float(rd.show.get("chest", 0.0)), float(rd.show.get("pelvis", 0.0)),
					float(rd.strength.get("chest", 1.0)), float(rd.strength.get("pelvis", 1.0)), rd.st_result]
			events.append("%.1f UPSIDE DOWN head-hips %.2f state %s action '%s' under '%s' w %.2f face_up %s | %s" % [Time.get_ticks_msec() / 1000.0, hd.y - hp.y, z.state, z.rig.action, z.rig._under_clip, z.rig._under_w, str(z._face_up), info])
			print("FLIP %s" % events[-1])
	else:
		flip_t = 0.0
	# when it goes down and gets up
	if z.down_t > 0.0 and not z.get_meta("was_down", false): events.append("%.1f down" % (Time.get_ticks_msec() / 1000.0))
	z.set_meta("was_down", z.down_t > 0.0)
	if z.rise_t > 0.0 and not z.get_meta("was_rise", false):
		var real := "?"
		var rd = z.ragdoll
		if rd != null and is_instance_valid(rd) and rd.bodies.has("chest"):
			var bw: Transform3D = (rd.bodies["chest"] as Node3D).global_transform * (rd.offsets["chest"] as Transform3D)
			real = str(bw.basis.z.y > 0.0)
		events.append("%.1f rising face_up %s (the chest body: on its back %s)%s" % [Time.get_ticks_msec() / 1000.0, str(z._face_up), real, "  WRONG" if real != "?" and real != str(z._face_up) else ""])
		z.set_meta("after", 0.0)
		z.set_meta("worst", 9.0)
	if z.has_meta("after"):
		var af: float = z.get_meta("after")
		if z.rise_t <= 0.0: af += dt
		z.set_meta("after", af)
		z.set_meta("worst", minf(float(z.get_meta("worst")), hd.y - hp.y))
		if af > 1.2:
			events.append("%.1f  up again: worst head-over-hips while rising and 1.2 s after %.2f" % [Time.get_ticks_msec() / 1000.0, float(z.get_meta("worst"))])
			z.remove_meta("after")
	z.set_meta("was_rise", z.rise_t > 0.0)
