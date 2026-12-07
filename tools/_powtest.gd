extends Node
## test (0.2.132): the powered ragdolls. A zombie 2.5 m in front of you: is it powered, how close do its bodies keep
## to the animation; a bat to the head (pictures as it goes back and comes round); kicks to the legs till it falls,
## and it getting up; seven more round you (how many are powered, what the physics costs); then it's killed (the body
## it has is the corpse). POW_SHOTS=1 for pictures (/tmp/shots/pow_*.png).  As an autoload (see HANDOVER).
var cam: Camera3D
func _shot(nm: String) -> void:
	if OS.get_environment("POW_SHOTS") == "": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/shots/pow_%s.png" % nm)
	print("POWSHOT ", nm)

func _gap(z) -> float:
	var r: Ragdoll = z.ragdoll
	if r == null or not is_instance_valid(r): return -1.0
	var g := 0.0
	for p in r.bodies:
		if r.targets.has(p) and is_instance_valid(r.bodies[p]):
			g = maxf(g, ((r.targets[p] as Transform3D).origin - (r.bodies[p] as Node3D).global_position).length())
	return g

func _str(z) -> String:
	var r: Ragdoll = z.ragdoll
	if r == null or not is_instance_valid(r): return "-"
	var o := ""
	for p in ["head", "chest", "pelvis", "l_thigh", "r_shin"]:
		o += "%s=%.2f/%.2f " % [p, float(r.strength.get(p, -1)), float(r.show.get(p, -1))]
	return o

func _frames(n: int, z = null) -> void:
	for i in n:
		await get_tree().physics_frame
		if z and is_instance_valid(z):
			cam.global_position = z.global_position + Vector3(2.6, 1.5, 0.8)
			cam.look_at(z.global_position + Vector3(0, 0.9, 0))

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
	cam = Camera3D.new()
	main.add_child(cam)
	cam.fov = 45.0
	cam.current = true
	var z := NPC.new()
	z.kind = "zombie"
	main.add_child(z)
	z.global_position = p.global_position + Vector3(0, 0.3, -2.5)
	z.hp = 5000.0
	await _frames(240, z)
	print("POW powered=%s set=%d gap=%.3f m  %s" % [z.powered(), NPC.powered_set.size(), _gap(z), _str(z)])
	await _shot("0_standing")
	# a bat to the side of the head, left to right
	var J: float = float(Melee.WEAPONS.bat.p) * Melee.MELEE_K
	z.hit_kind = "blunt"
	z.take_hit({"head": 8.0}, Vector3(1, 0, -0.3).normalized(), z.rig.bone_pos("Head"), 5.0, p, J)
	print("POW bat J=%.0f dv=%.2f  %s" % [J, J / NPC.MASS, _str(z)])
	for t in [["1_head_010", 12], ["2_head_030", 24], ["3_head_080", 60]]:
		await _frames(t[1], z)
		print("POW ", t[0], " down=%.2f gap=%.2f %s" % [z.down_t, _gap(z), _str(z)])
		await _shot(t[0])
	await _frames(120, z)
	# kicks to the legs till it goes
	var k := 0
	while z.down_t <= 0.0 and k < 8 and not z.dead:
		z.take_hit({"l_shin" if k % 2 == 0 else "r_thigh": 2.0}, Vector3(0.3, 0, -1).normalized(), z.rig.bone_pos("LeftLeg"), 3.0, p, 60.0)
		k += 1
		await _frames(18, z)
	print("POW legs: %d hits, down_t=%.2f limp=%s %s" % [k, z.down_t, z.ragdoll.limp if z.powered() else "?", _str(z)])
	await _frames(30, z)
	await _shot("4_down")
	var w := 0
	while z.down_t > 0.0 and w < 1200:
		await _frames(1, z)
		w += 1
	print("POW got up after %d frames: rise=%.2f powered=%s %s" % [w, z.rise_t, z.powered(), _str(z)])
	await _frames(60, z)
	await _shot("5_rising")
	print("POW rising gap=%.2f %s" % [_gap(z), _str(z)])
	await _frames(240, z)
	print("POW up again: rise=%.2f gap=%.3f %s" % [z.rise_t, _gap(z), _str(z)])
	await _shot("6_up")
	# a crowd: what it costs
	var crowd := []
	for i in 7:
		var c := NPC.new()
		c.kind = "zombie"
		main.add_child(c)
		var a := TAU * i / 7.0
		c.global_position = p.global_position + Vector3(cos(a) * 4.0, 0.3, sin(a) * 4.0)
		c.hp = 5000.0
		crowd.append(c)
	await _frames(120)
	var acc := 0.0
	Ragdoll.pow_us = 0
	var t0 := Time.get_ticks_usec()
	for i in 240:
		await get_tree().physics_frame
		acc += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
	var npw := 0
	for c in crowd: if c.powered(): npw += 1
	print("POW crowd: %d of 7 powered (set %d), physics process %.2f ms a step, driving the bodies %.3f ms a step (%.1f%% of the wall time)" % [npw, NPC.powered_set.size(), acc / 240.0 * 1000.0, Ragdoll.pow_us / 240.0 / 1000.0, 100.0 * Ragdoll.pow_us / maxf(1.0, Time.get_ticks_usec() - t0)])
	# killed: the body it has is the corpse
	var rd = z.ragdoll
	if OS.get_environment("NO_POWERED") != "":
		print("POW DONE"); get_tree().quit(); return
	z.hp = 1.0
	z.take_hit({"chest": 50.0}, Vector3(0, 0, -1), z.global_position + Vector3(0, 1.2, 0), 8.0, p, 90.0)
	await _frames(90)
	print("POW dead=%s same body=%s powered=%s" % [z.dead, z.ragdoll == rd, z.ragdoll.powered if z.ragdoll else "none"])
	print("POW DONE")
	get_tree().quit()
