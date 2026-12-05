class_name AirDrops
extends Node3D
## 0.2.93: air drops. About once a game day a four-engined transport drones over a few hundred metres up, and off its
## ramp goes a pallet crate on a big round parachute. It swings down slowly, thumps into the ground, and a red smoke
## flare on it pours a column you can see from kilometres off (a strobe blinks on it at night). Inside: the good stuff
## (military rifles and ammo, medkits, ration packs, water). The thump carries to the zombies; a bandit patrol may well
## have seen it come down too. The HUD says where it is while it's fresh.
## Env: AIRDROP_NOW=1 (one in a few seconds, for testing), AIRDROPS_OFF=1.

const ALT := 260.0                 # over the highest ground on its track
const SPEED := 105.0               # m/s
const FALL := 6.5                  # under the canopy, m/s
const SMOKE_T := 300.0             # the flare burns this long (s)
const FIRST := Vector2(480.0, 840.0)        # the first one comes after this long (s)
const EVERY := Vector2(2400.0, 3600.0)      # then about once a game day (an hour)

var main
var _rng := RandomNumberGenerator.new()
var _wait := 0.0
var _plane: Node3D
var _plane_snd: AudioStreamPlayer3D
var _from := Vector3.ZERO
var _dir := Vector3.ZERO
var _along := 0.0
var _len := 0.0
var _drop_at := 0.0
var _target := Vector3.ZERO
var _dropped := false
var _crate: Node3D
var _chute: Node3D
var _vel := Vector3.ZERO
var _fall_t := 0.0
var _landed: Array = []            # [{node, smoke, strobe, t, pos}]
var _label: Label
var _msg_t := 0.0
var enabled := true

func setup(m) -> void:
	main = m
	_rng.randomize()
	enabled = OS.get_environment("AIRDROPS_OFF") == ""
	_wait = 5.0 if OS.get_environment("AIRDROP_NOW") != "" else _rng.randf_range(FIRST.x, FIRST.y)
	var cl := CanvasLayer.new()
	cl.layer = 5
	add_child(cl)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 20)
	_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.45))
	_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_label.add_theme_constant_override("outline_size", 6)
	_label.anchor_left = 0.5; _label.anchor_right = 0.5
	_label.offset_left = -300; _label.offset_right = 300; _label.offset_top = 70
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cl.add_child(_label)

func _me() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam: return cam.global_position
	if main and main.player: return main.player.global_position
	return Vector3.ZERO

func _say(t: String, secs := 7.0) -> void:
	_label.text = t
	_msg_t = secs

## 0.2.117: timed (Prof "air drops")
func _process(dt: float) -> void:
	var _pt := Prof.t()
	_process_timed(dt)
	Prof.add("air drops", _pt)

func _process_timed(dt: float) -> void:
	if main == null: return
	_msg_t -= dt
	_label.modulate.a = clampf(_msg_t, 0.0, 1.0)
	if enabled and _plane == null and not (main.get("forge") != null and main.forge.get("active") == true):
		_wait -= dt
		if _wait <= 0.0:
			_start()
	if _plane: _fly(dt)
	if _crate: _fall(dt)
	_tick_landed(dt)

## Pick where it comes down (open dry ground 400 m - 1.4 km off), and a track over it
func _start() -> void:
	_wait = _rng.randf_range(EVERY.x, EVERY.y)
	var me := _me()
	var tgt := Vector3.INF
	for k in 40:
		var a := _rng.randf() * TAU
		var d := _rng.randf_range(400.0, 1400.0)
		var p := me + Vector3(cos(a) * d, 0, sin(a) * d)
		var h: float = main.height_at(p.x, p.z)
		if is_nan(h) or h < 0.8: continue
		if WaterLevel.at(p.x, p.z) > h - 0.2: continue
		if Buildings.blocked(p.x, p.z, 8.0): continue
		# not on a cliff
		var hx: float = main.height_at(p.x + 6.0, p.z) - main.height_at(p.x - 6.0, p.z)
		var hz: float = main.height_at(p.x, p.z + 6.0) - main.height_at(p.x, p.z - 6.0)
		if absf(hx) > 4.0 or absf(hz) > 4.0: continue
		tgt = Vector3(p.x, h, p.z)
		break
	if tgt == Vector3.INF: return
	start_at(tgt)

## A drop aimed at tgt (the shot tool calls this straight)
func start_at(tgt: Vector3) -> void:
	if is_instance_valid(_plane): _plane.queue_free()
	_target = tgt
	var yaw := _rng.randf() * TAU
	_dir = Vector3(cos(yaw), 0, sin(yaw))
	_len = 12000.0
	_from = tgt - _dir * _len * 0.5
	# high enough over everything on the way
	var top := tgt.y
	for i in 25:
		var q := _from + _dir * _len * float(i) / 24.0
		var hq: float = main.height_at(q.x, q.z)
		if not is_nan(hq): top = maxf(top, hq)
	_from.y = top + ALT
	_along = 0.0
	# out of the ramp a little before it's overhead (the crate carries on forward a way before the canopy bites)
	_drop_at = _len * 0.5 - 170.0
	_dropped = false
	_plane = _make_plane()
	add_child(_plane)
	_say("You hear a plane. Something's coming down: watch the sky")

func _fly(dt: float) -> void:
	_along += SPEED * dt
	var p := _from + _dir * _along
	_plane.global_position = p
	_plane.look_at(p + _dir, Vector3.UP)
	# props
	for pr in _plane.get_meta("props", []):
		(pr as Node3D).rotate_object_local(Vector3.FORWARD, dt * 60.0)
	if not _dropped and _along >= _drop_at:
		_dropped = true
		_release(p)
	if _along > _len:
		_plane.queue_free()
		_plane = null

func _release(p: Vector3) -> void:
	_crate = _make_crate()
	add_child(_crate)
	_crate.global_position = p + Vector3(0, -4.0, 0) - _dir * 14.0
	_vel = _dir * SPEED * 0.9
	_fall_t = 0.0
	_chute = _make_chute()
	_crate.add_child(_chute)
	_chute.position = Vector3(0, 0.9, 0)
	_chute.scale = Vector3.ONE * 0.05

func _fall(dt: float) -> void:
	_fall_t += dt
	# a couple of seconds' free fall behind the plane, then the canopy blossoms and it hangs, swinging
	var open := clampf((_fall_t - 1.6) / 1.8, 0.0, 1.0)
	_chute.scale = Vector3.ONE * lerpf(0.05, 1.0, ease(open, 0.4))
	var wind := Vector3(1.2, 0, 0.6)
	if open < 0.05:
		_vel += Vector3(0, -9.8, 0) * dt
		_vel.x *= 1.0 - 0.15 * dt; _vel.z *= 1.0 - 0.15 * dt
	else:
		var want := Vector3(wind.x, -FALL, wind.z)
		_vel = _vel.lerp(want, 1.0 - exp(-dt * (0.6 + 1.6 * open)))
	_crate.global_position += _vel * dt
	var swing := sin(_fall_t * 1.3) * 0.12 * open
	_crate.rotation = Vector3(swing, _crate.rotation.y + dt * 0.05, swing * 0.6)
	var p := _crate.global_position
	var g: float = main.height_at(p.x, p.z)
	if is_nan(g): g = 0.0
	g = maxf(g, WaterLevel.at(p.x, p.z))
	if p.y - 0.0 <= g:
		_land(Vector3(p.x, g, p.z))

func _land(at: Vector3) -> void:
	_crate.queue_free()
	_crate = null
	_chute = null
	var root := Node3D.new()
	add_child(root)
	root.global_position = at
	# the crate itself: something to open (F), and to stand behind
	var body := StaticBody3D.new()
	body.add_child(_crate_mesh())
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.6, 1.1, 1.2)
	cs.shape = bs
	cs.position = Vector3(0, 0.55, 0)
	body.add_child(cs)
	body.set_meta("container", "airdrop")
	body.set_meta("container_name", "Air drop crate")
	body.set_meta("loot_seed", _rng.randi())
	root.add_child(body)
	body.rotation.y = _rng.randf() * TAU
	# the canopy lies collapsed beside it
	var heap := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 2.6; sm.height = 0.7; sm.radial_segments = 12; sm.rings = 4
	heap.mesh = sm
	heap.material_override = _cloth_mat()
	heap.scale = Vector3(1.0, 0.35, 0.6)
	root.add_child(heap)
	heap.position = Vector3(_dir.x * 3.5, 0.05, _dir.z * 3.5)
	# red smoke
	var smoke := PuffFX.make("dust", 110, 28.0, 6.0)
	smoke.color = Color(0.86, 0.3, 0.24, 0.7)
	smoke.direction = Vector3.UP
	smoke.spread = 10.0
	smoke.initial_velocity_min = 2.6
	smoke.initial_velocity_max = 3.6
	smoke.gravity = Vector3(0.25, -0.004, 0.1)
	smoke.damping_min = 0.01; smoke.damping_max = 0.03
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.25)); curve.add_point(Vector2(0.3, 1.2)); curve.add_point(Vector2(1.0, 3.2))
	smoke.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.0))
	grad.add_point(0.05, Color(1, 1, 1, 0.9))
	grad.add_point(0.55, Color(1, 0.92, 0.9, 0.5))
	grad.set_color(grad.get_point_count() - 1, Color(1, 1, 1, 0.0))
	smoke.color_ramp = grad
	smoke.visibility_aabb = AABB(Vector3(-200, -10, -200), Vector3(400, 200, 400))
	root.add_child(smoke)
	smoke.position = Vector3(0, 1.2, 0)
	smoke.emitting = true
	# a strobe on top for the night
	var strobe := OmniLight3D.new()
	strobe.light_color = Color(1.0, 0.25, 0.15)
	strobe.omni_range = 18.0
	strobe.light_energy = 0.0
	strobe.shadow_enabled = false
	root.add_child(strobe)
	strobe.position = Vector3(0, 1.4, 0)
	_landed.append({"node": root, "smoke": smoke, "strobe": strobe, "t": 0.0, "pos": at})
	Hearing.emit(get_tree(), at, 140.0, "crash", root)
	# a bandit patrol saw it come down
	var b = main.get("bandits")
	if b != null and b.has_method("_spawn") and _rng.randf() < 0.6:
		b._spawn(at, 500.0, 1300.0)
	_say("The crate's down: %s" % _where(at), 9.0)

func _where(p: Vector3) -> String:
	var me := _me()
	var d := Vector2(p.x - me.x, p.z - me.z)
	var dirs := ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]
	var a := fposmod(atan2(d.x, -d.y), TAU)
	return "red smoke to the %s, %d m" % [dirs[int(round(a / (TAU / 8.0))) % 8], int(round(d.length() / 10.0) * 10.0)]

func _tick_landed(dt: float) -> void:
	var night := 0.0
	if SkyCycle.inst: night = float(SkyCycle.inst.get("night")) if SkyCycle.inst.get("night") != null else 0.0
	for L in _landed.duplicate():
		L.t += dt
		if is_instance_valid(L.smoke): (L.smoke as CPUParticles3D).emitting = L.t < SMOKE_T
		if is_instance_valid(L.strobe):
			(L.strobe as OmniLight3D).light_energy = (3.0 if fmod(L.t, 1.4) < 0.09 else 0.0) * clampf(night * 1.5, 0.0, 1.0)
		# while it's fresh, now and then remind them where it is
		if L.t < SMOKE_T and fmod(L.t, 45.0) < dt and L.t > 5.0:
			var me := _me()
			if Vector2(me.x - L.pos.x, me.z - L.pos.z).length() > 40.0:
				_say("Air drop: %s" % _where(L.pos), 5.0)
		# an hour on, nobody came: it's gone (someone else got it)
		if L.t > 3600.0 and is_instance_valid(L.node):
			var me2 := _me()
			if Vector2(me2.x - L.pos.x, me2.z - L.pos.z).length() > 300.0:
				(L.node as Node3D).queue_free()
				_landed.erase(L)

# ---------------------------------------------------------------- the models: drawn here, simple and solid
func _mat(c: Color, rough := 0.8, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

func _cloth_mat() -> StandardMaterial3D:
	var m := _mat(Color(0.52, 0.55, 0.4), 0.95)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _make_plane() -> Node3D:
	var n := Node3D.new()
	var grey := _mat(Color(0.36, 0.39, 0.36), 0.7, 0.2)
	var dark := _mat(Color(0.12, 0.12, 0.12), 0.5)
	# along -Z (look_at's forward)
	var fus := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 2.1; cm.bottom_radius = 2.1; cm.height = 26.0; cm.radial_segments = 14
	fus.mesh = cm; fus.material_override = grey
	fus.rotation.x = PI * 0.5
	n.add_child(fus)
	var nose := MeshInstance3D.new()
	var sm := SphereMesh.new(); sm.radius = 2.1; sm.height = 5.0; sm.radial_segments = 14; sm.rings = 6
	nose.mesh = sm; nose.material_override = grey
	nose.position = Vector3(0, -0.2, -13.0)
	n.add_child(nose)
	var tail := MeshInstance3D.new()
	var tc := CylinderMesh.new(); tc.top_radius = 0.6; tc.bottom_radius = 2.1; tc.height = 9.0; tc.radial_segments = 12
	tail.mesh = tc; tail.material_override = grey
	tail.rotation.x = -PI * 0.5
	tail.position = Vector3(0, 0.9, 17.0)
	n.add_child(tail)
	var wing := MeshInstance3D.new()
	var wb := BoxMesh.new(); wb.size = Vector3(40.0, 0.45, 4.2)
	wing.mesh = wb; wing.material_override = grey
	wing.position = Vector3(0, 1.9, -1.5)
	n.add_child(wing)
	var tp := MeshInstance3D.new()
	var tpb := BoxMesh.new(); tpb.size = Vector3(15.0, 0.3, 3.0)
	tp.mesh = tpb; tp.material_override = grey
	tp.position = Vector3(0, 1.6, 20.0)
	n.add_child(tp)
	var fin := MeshInstance3D.new()
	var fb := BoxMesh.new(); fb.size = Vector3(0.35, 7.5, 4.6)
	fin.mesh = fb; fin.material_override = grey
	fin.position = Vector3(0, 5.0, 19.5)
	fin.rotation.x = -0.25
	n.add_child(fin)
	var props: Array = []
	for x in [-13.5, -7.0, 7.0, 13.5]:
		var nac := MeshInstance3D.new()
		var nc := CylinderMesh.new(); nc.top_radius = 0.75; nc.bottom_radius = 0.65; nc.height = 6.0; nc.radial_segments = 10
		nac.mesh = nc; nac.material_override = grey
		nac.rotation.x = PI * 0.5
		nac.position = Vector3(x, 1.6, -3.0)
		n.add_child(nac)
		var hub := Node3D.new()
		hub.position = Vector3(x, 1.6, -6.2)
		n.add_child(hub)
		for k in 4:
			var bl := MeshInstance3D.new()
			var bb := BoxMesh.new(); bb.size = Vector3(0.35, 2.1, 0.08)
			bl.mesh = bb; bl.material_override = dark
			bl.rotation.z = k * PI * 0.5
			bl.position = Vector3(0, 1.05, 0).rotated(Vector3.FORWARD, -k * PI * 0.5)
			hub.add_child(bl)
		props.append(hub)
	n.set_meta("props", props)
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# the drone of it
	_plane_snd = AudioStreamPlayer3D.new()
	var st = load("res://assets/audio/airdrop/plane.ogg")
	if st is AudioStreamOggVorbis: (st as AudioStreamOggVorbis).loop = true
	_plane_snd.stream = st
	_plane_snd.unit_size = 260.0
	_plane_snd.max_distance = 9000.0
	_plane_snd.volume_db = 4.0
	_plane_snd.doppler_tracking = AudioStreamPlayer3D.DOPPLER_TRACKING_IDLE_STEP
	_plane_snd.attenuation_filter_cutoff_hz = 2500.0
	_plane_snd.attenuation_filter_db = -18.0
	n.add_child(_plane_snd)
	_plane_snd.autoplay = true
	return n

func _crate_mesh() -> Node3D:
	var n := Node3D.new()
	var wood := _mat(Color(0.45, 0.42, 0.28), 0.9)
	var olive := _mat(Color(0.26, 0.3, 0.2), 0.85)
	var strap := _mat(Color(0.12, 0.12, 0.1), 0.7)
	var pal := MeshInstance3D.new()
	var pb := BoxMesh.new(); pb.size = Vector3(1.7, 0.16, 1.3)
	pal.mesh = pb; pal.material_override = wood
	pal.position = Vector3(0, 0.08, 0)
	n.add_child(pal)
	var box := MeshInstance3D.new()
	var bb := BoxMesh.new(); bb.size = Vector3(1.55, 0.9, 1.15)
	box.mesh = bb; box.material_override = olive
	box.position = Vector3(0, 0.61, 0)
	n.add_child(box)
	for x in [-0.45, 0.45]:
		var s := MeshInstance3D.new()
		var sb := BoxMesh.new(); sb.size = Vector3(0.07, 0.94, 1.19)
		s.mesh = sb; s.material_override = strap
		s.position = Vector3(x, 0.61, 0)
		n.add_child(s)
	var s2 := MeshInstance3D.new()
	var sb2 := BoxMesh.new(); sb2.size = Vector3(1.59, 0.94, 0.07)
	s2.mesh = sb2; s2.material_override = strap
	s2.position = Vector3(0, 0.61, 0)
	n.add_child(s2)
	return n

func _make_crate() -> Node3D:
	var n := Node3D.new()
	n.add_child(_crate_mesh())
	return n

## A round canopy over the crate on its rigging lines, the top of the canopy 9 m up
func _make_chute() -> Node3D:
	var n := Node3D.new()
	var can := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 5.5; sm.height = 5.5; sm.is_hemisphere = true; sm.radial_segments = 20; sm.rings = 6
	can.mesh = sm
	var cm := _cloth_mat()
	cm.albedo_color = Color(0.55, 0.57, 0.42)
	can.material_override = cm
	can.position = Vector3(0, 7.0, 0)
	n.add_child(can)
	var line := _mat(Color(0.2, 0.2, 0.18), 0.8)
	for k in 10:
		var a := k * TAU / 10.0
		var top := Vector3(cos(a) * 5.3, 7.0, sin(a) * 5.3)
		var bot := Vector3(0, 0.1, 0)
		var lm := MeshInstance3D.new()
		var cy := CylinderMesh.new(); cy.top_radius = 0.02; cy.bottom_radius = 0.02; cy.height = (top - bot).length(); cy.radial_segments = 3
		lm.mesh = cy; lm.material_override = line
		# the cylinder's own Y along the line
		var yv := (top - bot).normalized()
		var xv := yv.cross(Vector3.FORWARD).normalized()
		var zv := xv.cross(yv).normalized()
		lm.transform = Transform3D(Basis(xv, yv, zv), (top + bot) * 0.5)
		n.add_child(lm)
	return n
