class_name Boat
extends RigidBody3D
## 0.2.85: a boat. Built by BoatGen from a design (BoatSpecs: the hull, tiller or cabin steering, the motor).
## Floats on points over its bottom (each a spring, as deep as it's under the water at WaterLevel, with damping), so it
## sits at its own draft, heels and pitches, settles lower with a heavy motor and swamps if it's driven under. Drag in
## the water: little end-on, a lot sideways (the keel), a wall at hull speed for the displacement hulls, a hump and
## then planing for the vee and flat bottoms. Thrust at the propellers: an outboard turns to steer; inboards push
## straight and a rudder steers. Yachts can put up sail (G): drive by the wind's angle, nothing into the wind.
## Driving: W / S move the throttle lever (it stays), Space back to neutral, A / D steer, G sail, V helm view, F out.

const G := 9.8
var design := {}
var hull: Dictionary
var motor: Dictionary
var driver = null
var running := false
var thr := 0.0                 # the lever: -1 full astern .. 1 full ahead
var steer := 0.0
var rpm := 0.0
var crank := 0.0
var engine_load := 0.0
var throttle := 0.0
var eng := {}
var kind := "boat"
var cam_chase: Camera3D
var cam_cab: Camera3D
var cab_view := false
var chase_yaw := 0.0
var chase_pitch := 0.35
var seat := Vector3.ZERO
var buoy: Array = []
var motor_pts: Array = []      # [node, local thrust point]
var bow_eye := Vector3.ZERO
var sail_up := false
var sail: Node3D
var sail_furl: Node3D
var look: Node3D
var k_spring := 0.0
var c_damp := 0.0
var k_drag := 0.0
var vh := 3.0
var n_rest := 1
var _wl := WaterLevel.SEA
var _wl_t := 0.0
var _sea := true
var _sub := 0.0               # how much of it's in the water (0 out .. 1 at its draft)
var _wake: CPUParticles3D
var audio: EngineAudio
var _lights: Array = []
var test_thr := -2.0           # tests: drive it without anyone in it (-2: off)
var test_steer := 0.0
var moor := {}                 # 0.2.106: tied up / at anchor: {pos, yaw}; its lines hold it there till someone takes the helm
var _far_t := 0.0

func _init(d: Dictionary = {}) -> void:
	design = d

func _ready() -> void:
	add_to_group("vehicles")
	add_to_group("physgun")
	add_to_group("boats")
	if design.is_empty(): design = BoatSpecs.design("tinny")
	hull = BoatSpecs.HULLS[design.hull]
	motor = BoatSpecs.MOTORS[design.motor]
	var g := BoatGen.build(design)
	look = g.node
	add_child(look)
	# 0.2.106: a downloaded model where there is one: the made-in-code hull stays for the collision, the floats and the
	# seat, hidden
	var mdl := BoatGen.model(str(design.hull)) if OS.get_environment("BOAT_CODED") == "" else null
	if mdl:
		for c in look.get_children():
			if c is Node3D: (c as Node3D).visible = false
		look.add_child(mdl)
	seat = g.seat
	buoy = g.buoy
	motor_pts = g.motor_pts
	bow_eye = g.bow_eye
	sail = g.sail
	sail_furl = g.get("sail_furl")
	# the hull as one convex shape, the cabins as boxes (so you can't walk through them)
	var cs := CollisionShape3D.new()
	var cv := ConvexPolygonShape3D.new()
	cv.points = g.hull_pts
	cs.shape = cv
	add_child(cs)
	for b in g.boxes:
		var bc := CollisionShape3D.new()
		var bs := BoxShape3D.new(); bs.size = b[1]
		bc.shape = bs
		bc.position = b[0]
		add_child(bc)
	if hull.form == "keel":
		var kc := CollisionShape3D.new()
		var ks := BoxShape3D.new(); ks.size = Vector3(0.3, float(hull.keel), float(hull.L) * 0.18)
		kc.shape = ks
		kc.position = Vector3(0, -float(hull.keel) * 0.5, float(hull.L) * 0.04)
		add_child(kc)
	mass = float(hull.kg) + float(motor.kg)
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	var com_y := float(hull.D) * 0.32
	if hull.form == "keel": com_y = -float(hull.keel) * 0.15
	center_of_mass = Vector3(0, com_y, -float(hull.L) * 0.06)
	continuous_cd = true
	can_sleep = false
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE       # the water's drag is all ours (the default damping added ~25 %)
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp = 0.05
	linear_damp = 0.0
	_calibrate()
	eng = {"sound": motor.sound, "pitch_mul": motor.pitch}
	design["ride"] = 0.0
	design["axles"] = [{"z": 0.0}]
	audio = EngineAudio.new()
	add_child(audio)
	audio.setup(self)
	audio.position = Vector3(0, float(hull.D), -float(hull.L) * 0.45)
	cam_chase = Camera3D.new()
	cam_chase.fov = 70; cam_chase.far = 30000; cam_chase.near = 0.1
	cam_chase.top_level = true
	add_child(cam_chase)
	cam_cab = Camera3D.new()
	cam_cab.fov = 75; cam_cab.far = 30000; cam_cab.near = 0.05
	cam_cab.position = seat + Vector3(0, 0.7, 0)
	cam_cab.rotation = Vector3(0, PI, 0)
	add_child(cam_cab)
	_make_wake()
	_make_lights()

## Springs sized so it sits at its own draft with its own motor; damping a bit under critical
func _calibrate() -> void:
	var d0: float = hull.d0
	var sum := 0.0
	n_rest = 0
	for p: Vector3 in buoy:
		var dd := maxf(0.0, d0 - p.y)
		sum += dd
		if dd > 0.0: n_rest += 1
	var m0 := float(hull.kg) + float(BoatSpecs.MOTORS[hull.motor].kg)
	k_spring = m0 * G / maxf(sum, 0.01)
	c_damp = 2.0 * 0.45 * sqrt(k_spring * m0 / maxf(n_rest, 1))
	vh = 1.25 * sqrt(float(hull.L))
	# drag sized so its own motor's thrust at its top speed just balances it (thrust: the lesser of the static pull
	# and power over speed)
	var vt := float(hull.top) / 3.6
	var m0d: Dictionary = BoatSpecs.MOTORS[hull.motor]
	var t_top := minf(85.0 * float(m0d.kw), float(m0d.kw) * 1000.0 * 0.55 / vt)
	k_drag = t_top / (vt * vt * _wave(vt))

## how much harder the water pushes back than plain drag, by speed: displacement hulls hit a wall at hull speed,
## planing hulls climb a hump and then skim
func _wave(v: float) -> float:
	var r := v / vh
	if bool(hull.planing):
		return 1.0 + 1.5 * exp(-pow((r - 1.3) / 0.55, 2.0)) - 0.25 * smoothstep(1.6, 3.0, r)
	return 1.0 + 10.0 * pow(maxf(0.0, r - 0.9), 2.0)

func _make_wake() -> void:
	_wake = CPUParticles3D.new()
	_wake.amount = 80
	_wake.lifetime = 1.6
	_wake.emitting = false
	_wake.local_coords = false
	var qm := QuadMesh.new(); qm.size = Vector2(0.6, 0.6)
	_wake.mesh = qm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1, 1, 1, 0.55)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_wake.material_override = m
	_wake.direction = Vector3(0, 1, -1)
	_wake.spread = 35.0
	_wake.gravity = Vector3(0, -6, 0)
	_wake.initial_velocity_min = 1.0
	_wake.initial_velocity_max = 3.0
	_wake.scale_amount_min = 0.6
	_wake.scale_amount_max = 1.8
	_wake.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_wake.emission_box_extents = Vector3(float(hull.B) * 0.4, 0.05, 0.2)
	_wake.position = Vector3(0, float(hull.d0), -float(hull.L) * 0.5)
	add_child(_wake)

func _make_lights() -> void:
	for e in [[Vector3(0.6, 0.2, 0.15), Color(1, 0.1, 0.1)], [Vector3(-0.6, 0.2, 0.15), Color(0.1, 1, 0.2)], [Vector3(0, 0.5, -0.48), Color(1, 1, 0.95)]]:
		var l := OmniLight3D.new()
		var v: Vector3 = e[0]
		l.position = Vector3(v.x * float(hull.B) * 0.8, float(hull.D) + v.y, v.z * float(hull.L))
		l.light_color = e[1]
		l.light_energy = 0.8
		l.omni_range = 6.0
		l.visible = false
		add_child(l)
		_lights.append(l)

# ------------------------------------------------------------------ what the player needs
func active_camera() -> Camera3D:
	return cam_cab if cab_view else cam_chase

func seat_position() -> Vector3:
	return global_transform * (seat + Vector3(0, -0.4, 0))

## where you step off: on deck by the helm on the big ones, over the side of a small one
func exit_spot() -> Vector3:
	if float(hull.L) > 6.5:
		return global_transform * (seat + Vector3(0.0, 0.2, -1.2))
	return global_transform * Vector3(float(hull.B) * 0.5 + 0.8, float(hull.D) + 0.3, 0)

func gear_name() -> String:
	if not running: return "OFF"
	if absf(thr) < 0.04: return "N"
	return ("F %d%%" if thr > 0 else "R %d%%") % roundi(absf(thr) * 100.0)

func speedo_kmh() -> float:
	return linear_velocity.length() * 3.6

func speed_kmh() -> float:
	return speedo_kmh()

# ------------------------------------------------------------------ input
func _unhandled_input(e: InputEvent) -> void:
	if driver == null or get_tree().paused: return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		chase_yaw -= e.relative.x * 0.003
		chase_pitch = clampf(chase_pitch + e.relative.y * 0.003, -0.1, 1.2)
		if cab_view:
			cam_cab.rotation.y = clampf(cam_cab.rotation.y - e.relative.x * 0.0025, PI - 2.2, PI + 2.2)
			cam_cab.rotation.x = clampf(cam_cab.rotation.x - e.relative.y * 0.0025, -0.9, 0.7)
	if e.is_action_pressed("camera"):
		cab_view = not cab_view
		active_camera().current = true
		driver.camera_changed.emit(active_camera())
	if e.is_action_pressed("lights"):
		for l in _lights: l.visible = not l.visible
	if e.is_action_pressed("board") and sail != null:
		sail_up = not sail_up
		sail.visible = sail_up
		if sail_furl: sail_furl.visible = not sail_up

# ------------------------------------------------------------------ simulation
func _physics_process(dt: float) -> void:
	if driver != null and not running:
		running = true
		crank = 0.6
	if test_thr > -1.5:
		running = true
		thr = test_thr
		steer = test_steer
	elif driver == null:
		running = false
		thr = move_toward(thr, 0.0, dt)
		steer = move_toward(steer, 0.0, dt)
	else:
		if Input.is_action_pressed("move_forward"): thr = minf(thr + dt * 0.6, 1.0)
		if Input.is_action_pressed("move_back"): thr = maxf(thr - dt * 0.6, -1.0)
		if Input.is_action_pressed("brake"): thr = move_toward(thr, 0.0, dt * 2.0)
		var st_in := Input.get_axis("move_right", "move_left")
		steer = move_toward(steer, -st_in, dt * (2.2 if absf(st_in) > 0.1 else 1.4))
	crank = maxf(crank - dt, 0.0)
	throttle = absf(thr)
	# the water under it (a probe a few times a second; the sea gets a swell)
	_wl_t -= dt
	if _wl_t <= 0.0:
		_wl_t = 0.2
		_wl = WaterLevel.at(global_position.x, global_position.z)
		_sea = _wl <= WaterLevel.SEA + 0.01
	var xf := global_transform
	var t := Time.get_ticks_msec() * 0.001
	var sub_n := 0
	var depth_sum := 0.0
	for p: Vector3 in buoy:
		var gp := xf * p
		var wl := _wl
		if _sea: wl += 0.14 * sin(gp.x * 0.33 + gp.z * 0.12 - t * 1.6) + 0.06 * sin(gp.z * 0.5 - t * 2.3)
		var d := wl - gp.y
		if d <= 0.0: continue
		var dmax := float(hull.D) - p.y
		d = minf(d, maxf(dmax, 0.05))
		sub_n += 1
		depth_sum += d
		var off := gp - xf.origin
		var pv := linear_velocity + angular_velocity.cross(off)
		var f := k_spring * d - c_damp * pv.y
		apply_force(Vector3(0, maxf(f, -k_spring * 0.2), 0), off)
	_sub = clampf(float(sub_n) / float(maxi(n_rest, 1)), 0.0, 1.0)
	var lv := xf.basis.inverse() * linear_velocity
	var vz := lv.z
	var sp := absf(vz)
	if _sub > 0.0:
		# drag: end-on (with the wave wall / planing hump), sideways (the keel), plus a little linear to stop drift
		var fz := -k_drag * _wave(sp) * vz * sp * _sub
		var klat := k_drag * (40.0 if hull.form == "keel" else 18.0)
		var fx := (-klat * lv.x * absf(lv.x) - mass * 0.6 * lv.x) * _sub
		apply_force(xf.basis * Vector3(fx, 0, 0), xf.basis * (center_of_mass + Vector3(0, 0.1, 0)))
		apply_central_force(xf.basis * Vector3(0, 0, fz))
		# turning and rolling are damped by the water
		var av := xf.basis.inverse() * angular_velocity
		var L: float = hull.L
		var yaw_d := mass * L * L * 0.05 * (1.0 + sp * 0.3)
		apply_torque(xf.basis * Vector3(-av.x * mass * L * 0.4, -av.y * yaw_d, -av.z * mass * float(hull.B) * 2.0) * _sub)
		# no hull turns faster than its own rate (a big one swings round slowly whatever the rudder says)
		var ymax := deg_to_rad(float(hull.get("yaw", 30.0)))
		if absf(av.y) > ymax:
			apply_torque(xf.basis.y * (-(av.y - signf(av.y) * ymax) * mass * L * L * 0.6))
		# the hull's own stability (its metacentre over the centre of mass), and on the plane the planing surface's: rights
		# it towards upright, strongest when it's well in the water or skimming fast; a keel boat's ballast more so
		var up := xf.basis.y
		var gm := float(hull.B) * (0.3 if hull.form == "keel" else (0.22 if hull.form == "pontoon" else 0.16))
		var plane_k := smoothstep(0.8, 2.0, sp / vh) if bool(hull.planing) else 0.0
		var wk := clampf(maxf(_sub, plane_k), 0.0, 1.0)
		var tq := up.cross(Vector3.UP)
		var fwd_ax := xf.basis.z; var side_ax := xf.basis.x
		# side to side its beam's worth; end to end far stiffer (a hull's length keeps its nose up: no pitch-poling)
		apply_torque(fwd_ax * tq.dot(fwd_ax) * mass * G * gm * wk + side_ax * tq.dot(side_ax) * mass * G * float(hull.L) * 0.45 * wk)
		# planing lift: on the plane it rides up and the bow lifts a little first

		if bool(hull.planing):
			var r := sp / vh
			var lift := mass * G * 0.22 * smoothstep(1.1, 2.4, r)
			apply_force(Vector3(0, lift, 0), xf.basis * Vector3(0, 0, L * 0.1 * (1.0 - smoothstep(2.0, 3.0, r))))
	# tied up: the lines pull it back to its spot and its heading (slack, so it still rides the swell and swings a little)
	if not moor.is_empty():
		if driver != null:
			moor = {}
		else:
			var mp: Vector3 = moor.pos
			var dh := Vector3(mp.x - xf.origin.x, 0.0, mp.z - xf.origin.z)
			var slack := maxf(dh.length() - 0.4, 0.0)
			var hv := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
			apply_central_force(dh.normalized() * slack * mass * 0.6 - hv * mass * 0.5 if dh.length() > 0.001 else -hv * mass * 0.5)
			var fwd := xf.basis.z; fwd.y = 0.0
			var want := Vector3(sin(float(moor.yaw)), 0.0, cos(float(moor.yaw)))
			var err := fwd.normalized().cross(want).y
			apply_torque(Vector3(0, err * mass * float(hull.L) * 0.4 - angular_velocity.y * mass * float(hull.L) * 0.6, 0))
	# the motors
	var kw_each := float(motor.kw) * 1000.0 / float(motor.n)
	var fs := 85.0 * float(motor.kw) / float(motor.n)
	var load := 0.0
	# how far an outboard swings: full lock slow, less at speed (a boat at 40 km/h on full lock flips)
	var lock := 0.55 * (1.0 - 0.55 * smoothstep(4.0, 14.0, sp))
	for e in motor_pts:
		var lp: Vector3 = e[1]
		var node: Node3D = e[0]
		if bool(motor.out) and is_instance_valid(node):
			node.rotation.y = steer * 0.55
		var gp := xf * lp
		var wet := gp.y < _wl + 0.08
		if not running or not wet: continue
		var tmax := minf(fs, kw_each * 0.55 / maxf(sp, 0.5))
		var tt := thr * tmax if thr >= 0.0 else thr * fs * 0.45
		load = maxf(load, absf(tt) / maxf(fs, 1.0))
		var dir := Vector3(0, 0, 1)
		if bool(motor.out): dir = Vector3(sin(steer * lock), 0, cos(steer * lock))
		# pushed at the prop's place along the boat but at the centre of mass's height: the sideways part turns it
		# without levering it over
		apply_force(xf.basis * (dir * tt), xf.basis * Vector3(lp.x, center_of_mass.y, lp.z))
	# inboards: a rudder behind each prop pushes the stern round, by the water going past it and the prop wash
	if not bool(motor.out) and _sub > 0.0:
		var rf := steer * (k_drag * 0.8 * vz * absf(vz) + absf(thr) * fs * float(motor.n) * 0.08)
		apply_force(xf.basis * Vector3(rf, 0, 0), xf.basis * Vector3(0, center_of_mass.y, -float(hull.L) * 0.5))
	# sail
	if sail_up and sail != null and _sub > 0.0:
		var wdir := Vector3(1.0, 0.0, 0.35).normalized()
		var ws: float = 4.0 * float(RenderingServer.global_shader_parameter_get("veg_wind") if RenderingServer.global_shader_parameter_get("veg_wind") != null else 1.0)
		var fwd := xf.basis.z; fwd.y = 0; fwd = fwd.normalized()
		var ca := fwd.dot(wdir)
		var a := acos(clampf(ca, -1.0, 1.0))
		var area := float(hull.mast) * float(hull.L) * 0.42 * 0.8
		var drive := 0.0 if a > deg_to_rad(140.0) else 0.5 * 1.2 * ws * ws * area * clampf((1.0 + ca) * 0.35 + 0.6 * sin(a), 0.0, 1.0)
		apply_central_force(fwd * drive)
		var side := wdir - fwd * ca
		apply_force(side * drive * 0.35, xf.basis * Vector3(0, float(hull.mast) * 0.4, 0))
		# the boom swings out to leeward, as near downwind as it'll go
		var lw := xf.basis.inverse() * wdir
		sail.rotation.y = clampf(atan2(-lw.x, -lw.z), -1.4, 1.4)
	engine_load = load
	var want_rpm := 0.0
	if running:
		want_rpm = 850.0 + absf(thr) * 4600.0 * (0.55 + 0.45 * clampf(load + 0.3, 0.0, 1.0))
		if _sub <= 0.0: want_rpm = 850.0 + absf(thr) * 5200.0           # out of the water: it screams
	rpm = lerpf(rpm, want_rpm, clampf(dt * 3.0, 0.0, 1.0))
	if _wake:
		_wake.emitting = _sub > 0.2 and sp > 1.2
		_wake.initial_velocity_max = 1.0 + sp * 0.35

func _process(dt: float) -> void:
	# 0.2.106: a tied-up boat a long way off sleeps (frozen where it is) till you come near
	if not moor.is_empty():
		_far_t -= dt
		if _far_t <= 0.0:
			_far_t = 1.0
			var cam := get_viewport().get_camera_3d()
			if cam:
				var far := cam.global_position.distance_to(global_position) > 350.0
				if far != freeze:
					if far: global_transform = Transform3D(Basis(Vector3.UP, float(moor.yaw)), Vector3(moor.pos.x, global_position.y, moor.pos.z))
					freeze = far
					set_physics_process(not far)
				if _wake: _wake.emitting = false
	for e in motor_pts:
		var node: Node3D = e[0]
		if not is_instance_valid(node): continue
		var pr := node.get_node_or_null("Prop")
		if pr: (pr as Node3D).rotate_object_local(Vector3.UP, rpm * dt * 0.05 * signf(thr if absf(thr) > 0.02 else 1.0))
	var w := look.find_child("Wheel", true, false) as Node3D
	if w: w.rotation.z = steer * 2.0
	if driver == null or cab_view: return
	if Input.get_last_mouse_velocity().length() < 5: chase_yaw = lerp(chase_yaw, 0.0, 1.0 * dt)
	var back := global_transform.basis.z
	back.y = 0
	back = back.normalized()
	var dir := back.rotated(Vector3.UP, chase_yaw + PI)
	var dist := 5.0 + float(hull.L) * 0.9
	var target := global_position + Vector3(0, float(hull.D) + 0.8, 0)
	var want := target + dir * cos(chase_pitch) * dist + Vector3(0, sin(chase_pitch) * dist, 0)
	var wl := WaterLevel.at(want.x, want.z)
	want.y = maxf(want.y, wl + 1.0)
	if cam_chase.global_position.distance_to(want) > 40.0: cam_chase.global_position = want
	cam_chase.global_position = cam_chase.global_position.lerp(want, clampf(8.0 * dt, 0, 1))
	cam_chase.look_at(target, Vector3.UP)

## the bow eye's world position (the trailer's winch strap clips on here)
func bow_eye_global() -> Vector3:
	return global_transform * bow_eye
