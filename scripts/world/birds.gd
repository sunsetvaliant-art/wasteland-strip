class_name Birds
extends Node
## 0.2.93: birds you can see, where they'd live, by day:
##   crow      Torresian crows in twos and threes over the paddocks, roadsides and towns: perched up a tree or walking
##             the ground pecking, flying off to another tree now and then (flap, flap, glide), and up and away cawing
##             when you come near or fire a shot
##   cockatoo  a screeching mob of white cockatoos in the open forest and the paddock trees (morning and evening most)
##   gull      silver gulls wheeling over the beach, the river mouths and the water
##   eagle     a wedge-tailed eagle soaring high in slow circles over open country and the ranges
## Flight: they turn at a bird's rate and bank into it, flap when climbing or slow and glide coming down, slow and
## drop in to land, and keep clear of the ground. A flock picks its trees together, each bird its own perch.
## Night: they've roosted (none about); rain keeps most of them down.

static var inst: Birds
var main
const TYPES := {
	# glb, scale and ctr (the model's own units: its body centre, y at its feet for the ones that perch; measured in
	# Blender off the posed meshes: a crow 0.48 m long with a 1 m span), speed (m/s), flock, spook radius (m),
	# anim segments [start, end] s: perch (loops), take (once), fly (loops), glide (a held frame)
	"crow": {"glb": "res://assets/animals/crow.glb", "yaw": PI, "scale": 0.0118, "ctr": Vector3(-1.56, -65.55, 12.57), "size_t": 0.0, "speed": 10.0, "flock": [1, 3], "spook": 20.0,
		"perch": [0.0, 6.7], "take": [6.8, 7.9], "fly": [7.9, 8.8], "glide": 9.3, "call": "crow", "ground": 0.45},
	"cockatoo": {"glb": "res://assets/animals/pigeon.glb", "yaw": PI, "scale": 0.0175, "ctr": Vector3(-0.09, -1.42, -0.96), "size_t": 0.0, "speed": 11.0, "flock": [5, 11], "spook": 28.0,
		"perch": [0.0, 0.0], "take": [0.3, 1.0], "fly": [0.3, 2.3], "glide": 1.2, "call": "cockatoo", "ground": 0.25},
	"gull": {"glb": "res://assets/animals/seagull.glb", "yaw": -PI / 2.0, "scale": 0.45, "ctr": Vector3(0.07, 0.08, 0.0), "size_t": 4.3, "speed": 9.0, "flock": [2, 6], "spook": 0.0,
		"fly": [0.0, 9.4], "glide": 4.3, "ground": 0.0},
	"eagle": {"glb": "res://assets/animals/eagle.glb", "yaw": PI, "scale": 0.024, "ctr": Vector3(-99.5, 46.3, 93.07), "size_t": 1.0, "speed": 13.0, "flock": [1, 1], "spook": 0.0,
		"fly": [0.0, 8.6], "glide": 2.0, "tint": Color(0.45, 0.33, 0.24), "ground": 0.0},
}
const NEAR := 35.0          # 0.2.90: was 70-170 m (a crow up a tree that far off is a speck you never notice)
const FAR := 130.0
const DROP := 280.0
const MAX_BIRDS := 22

class Bird:
	var kind := ""
	var t: Dictionary
	var node: Node3D
	var model: Node3D
	var ap: AnimationPlayer
	var clip := ""
	var seg := Vector2.ZERO            # the anim segment looping now (x start, y end; y < x: held at x)
	var state := "perch"               # perch, take, fly, land, soar
	var st := 0.0                      # time in state / till it moves on
	var vel := Vector3.ZERO
	var yaw := 0.0
	var bank := 0.0
	var dest := Vector3.ZERO
	var flock: Dictionary
	var on_ground := false
	var gliding := false

var flocks: Array = []                 # {kind, birds: [Bird], home: Vector3, perches: [], t}
var _t := 1.0
var _rng := RandomNumberGenerator.new()
var _scenes := {}
var _fwd := {}                         # kind -> yaw that puts the model's head along -z
var enabled := true
var _wings: AudioStream

func setup(m) -> void:
	main = m
	inst = self
	_rng.randomize()
	enabled = OS.get_environment("BIRDS_OFF") == ""
	_wings = load("res://assets/audio/nature/wings.ogg")

func count() -> int:
	var n := 0
	for f in flocks: n += (f.birds as Array).size()
	return n

# ---------------------------------------------------------------- spawning
## 0.2.117: timed (Prof "birds")
func _process(dt: float) -> void:
	var _pt := Prof.t()
	_process_timed(dt)
	Prof.add("birds", _pt)

func _process_timed(dt: float) -> void:
	if not enabled or main == null: return
	var cam: Camera3D = main.get_viewport().get_camera_3d()
	if cam == null: return
	for f in flocks:
		for b in f.birds: _tick(b, dt, cam)
	_t -= dt
	if _t > 0.0: return
	_t = 2.0
	var me: Vector3 = cam.global_position
	# far behind you: gone
	for f in flocks.duplicate():
		var c := _centre(f)
		if c.distance_to(me) > DROP:
			for b in f.birds: (b as Bird).node.queue_free()
			flocks.erase(f)
	if main.net and main.net.online(): return
	var sky: SkyCycle = SkyCycle.inst
	if sky and (sky.night > 0.5 or sky.rain > 0.6): return
	if count() >= MAX_BIRDS: return
	# a new flock out there, of whatever lives there
	for attempt in 6:
		var a := _rng.randf() * TAU
		var p: Vector3 = me + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(NEAR, FAR)
		var k := _kind_at(p)
		if k == "": continue
		var same := 0
		for f in flocks:
			if f.kind == k: same += 1
		if same >= ({"eagle": 1, "gull": 2, "cockatoo": 1, "crow": 3} as Dictionary)[k]: continue
		_spawn(k, p, cam)
		return

## What lives here by day
func _kind_at(p: Vector3) -> String:
	var veg = main.veg
	if veg == null or veg.mask == null: return ""
	var m: Color = veg.sample(p.x, p.z)
	var m2: Color = veg.sample2(p.x, p.z)
	var h: float = main.height_at(p.x, p.z)
	if is_nan(h): return ""
	var w := {}
	if m.g > 0.25 or m2.b > 0.5 or h < 0.5: w["gull"] = 1.0
	if m2.b < 0.5 and h > 0.5:
		w["crow"] = clampf(1.0 - m.r * 0.8, 0.1, 1.0) * (0.3 if m.g > 0.4 else 1.0)
		if m.r > 0.08 and m.r < 0.75 and m.b < 0.4: w["cockatoo"] = 0.35
		if h > 15.0 and m.b < 0.2: w["eagle"] = 0.12
	var tot := 0.0
	for k in w: tot += w[k]
	if tot <= 0.0: return ""
	var r := _rng.randf() * tot
	for k in w:
		r -= w[k]
		if r <= 0.0: return k
	return ""

func _spawn(kind: String, p: Vector3, cam: Camera3D, perched := false) -> void:
	var t: Dictionary = TYPES[kind]
	var n := _rng.randi_range(int(t.flock[0]), int(t.flock[1]))
	var f := {"kind": kind, "birds": [], "home": p, "perches": [], "t": _rng.randf_range(12.0, 45.0)}
	var h: float = main.height_at(p.x, p.z)
	var seen := cam != null and (-cam.global_transform.basis.z).dot((p - cam.global_position).normalized()) > 0.3
	var fly_in: bool = kind in ["gull", "eagle"] or ((seen or _rng.randf() < 0.6) and not perched)
	if kind in ["crow", "cockatoo"]: _pick_perches(f, p)
	for i in n:
		var b := Bird.new()
		b.kind = kind
		b.t = t
		b.flock = f
		_make_node(b)
		b.yaw = _rng.randf() * TAU
		if kind == "eagle":
			b.state = "soar"
			b.dest = Vector3(p.x, h + _rng.randf_range(70.0, 140.0), p.z)
			b.node.global_position = b.dest + Vector3(cos(b.yaw), 0, sin(b.yaw)) * 90.0
		elif fly_in:
			# coming in from further out, already flying
			var from := p + (p - cam.global_position).normalized() * 120.0 + Vector3(_rng.randf_range(-15, 15), 0, _rng.randf_range(-15, 15))
			from.y = maxf(float(main.height_at(from.x, from.z)), h) + _rng.randf_range(20.0, 40.0)
			b.node.global_position = from
			b.vel = (p - from).normalized() * float(t.speed)
			b.yaw = atan2(-b.vel.x, -b.vel.z)
			b.state = "fly"
			b.dest = _perch_for(b, i)
		else:
			b.node.global_position = _perch_for(b, i)
			b.dest = b.node.global_position
			_perch(b)
		f.birds.append(b)
	flocks.append(f)

## Trees near p for the flock (or the open ground when there are none)
func _pick_perches(f: Dictionary, p: Vector3) -> void:
	var trees: Array = main.veg.trees_near(p, 45.0, 10) if main.veg.has_method("trees_near") else []
	f.perches = []
	for tr in trees:
		var top: Vector3 = tr[0]
		var hh: float = tr[1]
		if hh < 4.0: continue
		f.perches.append(top - Vector3(0, hh * _rng.randf_range(0.06, 0.16), 0))
	f.home = p

## Where bird i of its flock sits: a branch out in the crown of one of the flock's trees, or the ground (crows
## walk about on it; cockatoos come down to feed in the open)
func _perch_for(b: Bird, i: int) -> Vector3:
	var f: Dictionary = b.flock
	var on_ground := (f.perches as Array).is_empty() or _rng.randf() < float(b.t.ground)
	var p: Vector3
	if on_ground:
		var c: Vector3 = f.home
		p = c + Vector3(_rng.randf_range(-6, 6), 0, _rng.randf_range(-6, 6))
		p.y = float(main.ground_at(p.x, p.z))
	else:
		var top: Vector3 = f.perches[(i + _rng.randi()) % f.perches.size()]
		var a := _rng.randf() * TAU
		p = top + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(0.6, 2.2)
	b.on_ground = on_ground
	return p

func _make_node(b: Bird) -> void:
	var path: String = b.t.glb
	if not _scenes.has(path): _scenes[path] = load(path)
	var ps: PackedScene = _scenes[path]
	b.node = Node3D.new()
	b.node.name = "Bird_" + b.kind
	main.add_child(b.node)
	b.model = ps.instantiate()
	b.node.add_child(b.model)
	for mi in b.model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visibility_range_end = 220.0
		if b.t.has("tint") and m.mesh:
			for si in m.mesh.get_surface_count():
				var src := m.mesh.surface_get_material(si)
				if src is StandardMaterial3D:
					var nm := (src as StandardMaterial3D).duplicate() as StandardMaterial3D
					nm.albedo_color = b.t.tint
					m.set_surface_override_material(si, nm)
	var aps := b.model.find_children("*", "AnimationPlayer", true, false)
	b.ap = aps[0] if aps.size() else null
	if b.ap:
		b.clip = b.ap.get_animation_list()[0]
		var an := b.ap.get_animation(b.clip)
		if an: an.loop_mode = Animation.LOOP_NONE
		b.ap.play(b.clip)
		b.ap.seek(float(b.t.size_t), true)
	# size and place, and which way it faces (worked out once a kind, off its head and pelvis bones)
	var k := float(b.t.scale)
	b.model.scale = Vector3.ONE * k
	b.model.position = -(b.t.ctr as Vector3) * k
	# 0.2.90: which way each model faces is measured (head and tail bones in Blender): worked out from the skeleton in
	# here it missed the Sketchfab files' own root turns, and the eagle flew side-on
	if not _fwd.has(b.kind): _fwd[b.kind] = float(b.t.yaw)
	var inner := Node3D.new()
	b.node.add_child(inner)
	b.model.reparent(inner, false)
	inner.rotation.y = _fwd[b.kind]
	b.model.set_meta("inner", inner)

## The yaw that turns the model's head to -z: from its pelvis or tail to its head bone
func _facing(model: Node3D) -> float:
	for sk in model.find_children("*", "Skeleton3D", true, false):
		var s := sk as Skeleton3D
		var head := -1
		var back := -1
		for i in s.get_bone_count():
			var n := s.get_bone_name(i).to_lower()
			if n.contains("end"): continue
			if head < 0 and n.contains("head"): head = i
			if back < 0 and (n.contains("pelvis") or n.contains("tail")): back = i
		if head >= 0 and back >= 0:
			var xf := model.transform * s.transform
			var d := xf.basis * (s.get_bone_global_pose(head).origin - s.get_bone_global_pose(back).origin)
			d.y = 0.0
			if d.length() > 0.0001:
				return -atan2(-d.x, -d.z)     # rotate this much about y to bring d onto -z
	return 0.0

func _centre(f: Dictionary) -> Vector3:
	var c := Vector3.ZERO
	for b in f.birds: c += (b as Bird).node.global_position
	return c / maxf((f.birds as Array).size(), 1.0)

# ---------------------------------------------------------------- animation
func _anim(b: Bird, seg: Vector2) -> void:
	if b.ap == null: return
	if b.seg != seg:
		b.seg = seg
		b.ap.seek(seg.x + (_rng.randf() * (seg.y - seg.x) if seg.y > seg.x + 0.5 else 0.0), true)
	if seg.y <= seg.x:
		b.ap.speed_scale = 0.0
		return
	b.ap.speed_scale = 1.0
	if b.ap.current_animation_position >= seg.y - 0.02 or b.ap.current_animation_position < seg.x - 0.05 or not b.ap.is_playing():
		if not b.ap.is_playing(): b.ap.play(b.clip)
		b.ap.seek(seg.x, true)

func _seg(b: Bird, name: String) -> Vector2:
	if name == "glide": return Vector2(float(b.t.glide), float(b.t.glide))
	var a: Array = b.t.get(name, b.t.fly)
	return Vector2(float(a[0]), float(a[1]))

# ---------------------------------------------------------------- behaviour
func _perch(b: Bird) -> void:
	b.state = "perch"
	b.vel = Vector3.ZERO
	b.bank = 0.0
	b.st = _rng.randf_range(15.0, 70.0)
	if b.t.has("perch"): _anim(b, _seg(b, "perch"))
	b.node.global_position = b.dest
	b.node.rotation = Vector3(0, b.yaw, 0)

func _take_off(b: Bird, from := Vector3.INF) -> void:
	if b.state in ["take", "fly", "soar"]: return
	b.state = "take"
	b.st = 0.0
	var away := Vector3(-sin(b.yaw), 0, -cos(b.yaw))
	if from != Vector3.INF:
		away = (b.node.global_position - from)
		away.y = 0.0
		away = away.normalized()
		b.yaw = atan2(-away.x, -away.z)
	b.vel = away * 3.0 + Vector3(0, 3.5, 0)
	_anim(b, _seg(b, "take") if b.t.has("take") else _seg(b, "fly"))

## The whole flock goes (a fright: up and well away; otherwise to another few trees not far off)
func flush(f: Dictionary, from := Vector3.INF) -> void:
	var p: Vector3 = f.home
	var away := Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized()
	if from != Vector3.INF:
		away = (p - from)
		away.y = 0
		away = away.normalized().rotated(Vector3.UP, _rng.randf_range(-0.6, 0.6))
	var to := p + away * _rng.randf_range(90.0, 200.0 if from != Vector3.INF else 120.0)
	if f.kind in ["crow", "cockatoo"]: _pick_perches(f, to)
	f.home = to
	f.t = _rng.randf_range(15.0, 50.0)
	var i := 0
	for b in f.birds:
		(b as Bird).dest = _perch_for(b, i)
		i += 1
		var delay := _rng.randf_range(0.0, 0.7)
		get_tree().create_timer(delay).timeout.connect(_take_off.bind(b, from))
	# the noise of it: wings and a call or two
	var c := _centre(f)
	_sound(_wings, c, [[8.8, 1.8], [15.2, 1.6], [21.1, 1.6]], 0.0 if from != Vector3.INF else -6.0)
	if TYPES[f.kind].has("call") and Ambience.inst and (from != Vector3.INF or _rng.randf() < 0.5):
		Ambience.inst.call_bird(str(TYPES[f.kind].call), c, c + Vector3(0, 2, 0))

func _sound(s: AudioStream, at: Vector3, wins: Array, db: float) -> void:
	var a := AudioStreamPlayer3D.new()
	a.stream = s
	a.unit_size = 10.0
	a.max_distance = 120.0
	a.volume_db = db
	add_child(a)
	a.global_position = at
	var w: Array = wins[_rng.randi() % wins.size()]
	a.play(float(w[0]))
	var tw := a.create_tween()
	tw.tween_interval(float(w[1]))
	tw.tween_property(a, "volume_db", -60.0, 0.3)
	tw.tween_callback(a.queue_free)

## A noise: a shot or a bang puts every flock in earshot up
func hear(pos: Vector3, radius: float, kind: String) -> void:
	if not (kind in ["gunshot", "shot", "explosion"] or radius > 60.0): return
	for f in flocks:
		if f.kind in ["eagle", "gull"]: continue
		if _centre(f).distance_to(pos) < maxf(radius * 1.5, 150.0):
			flush(f, pos)

func _tick(b: Bird, dt: float, cam: Camera3D) -> void:
	var f: Dictionary = b.flock
	var me := b.node.global_position
	b.st += dt if b.state != "perch" else -dt
	match b.state:
		"perch":
			# something coming: you on foot (crouched and slow you get closer), a car
			var spook := float(b.t.spook)
			var p = main.player
			if p and spook > 0.0:
				var who: Node3D = p.vehicle if p.vehicle else p
				var d := who.global_position.distance_to(me)
				if p.vehicle == null:
					if p.crouching: spook *= 0.5
					if p.velocity.length() > 4.0: spook *= 1.4
				else: spook *= 1.3
				if d < spook:
					flush(f, who.global_position)
					return
			if b.t.has("perch"): _anim(b, _seg(b, "perch"))
			# a crow on the ground wanders about a little
			if b.on_ground and b.kind == "crow" and _rng.randf() < dt * 0.15:
				b.yaw += _rng.randf_range(-1.2, 1.2)
				b.node.rotation.y = b.yaw
			f.t = float(f.t) - dt / maxf((f.birds as Array).size(), 1.0)
			if float(f.t) <= 0.0 and b == f.birds[0]:
				flush(f)           # time to move on
		"take":
			b.vel.y = move_toward(b.vel.y, 2.0, dt * 2.0)
			var fwd := Vector3(-sin(b.yaw), 0, -cos(b.yaw))
			var hs := Vector2(b.vel.x, b.vel.z).length()
			hs = move_toward(hs, float(b.t.speed) * 0.7, dt * 6.0)
			b.vel = Vector3(fwd.x * hs, b.vel.y, fwd.z * hs)
			b.node.global_position = me + b.vel * dt
			b.node.rotation = Vector3(0.3, b.yaw, 0)
			var take_len := (_seg(b, "take").y - _seg(b, "take").x) if b.t.has("take") else 0.6
			if b.st > take_len:
				b.state = "fly"
				b.st = 0.0
		"fly", "land":
			_fly(b, dt)
		"soar":
			_soar(b, dt)

func _fly(b: Bird, dt: float) -> void:
	var me := b.node.global_position
	var to := b.dest - me
	var flat := Vector2(to.x, to.z).length()
	var speed := float(b.t.speed)
	var g: float = main.height_at(me.x, me.z)
	if is_nan(g): g = me.y - 20.0
	var cruise := maxf(b.dest.y, g) + clampf(flat * 0.25, 0.0, 30.0)       # up over the ground, down onto the perch
	var landing: bool = b.kind != "gull" and flat < 18.0
	if b.kind == "gull":
		# gulls don't come down: wheel over the water from one point to the next
		cruise = maxf(g, 0.0) + 10.0 + sin(b.st * 0.3) * 6.0
		if flat < 15.0:
			var f: Dictionary = b.flock
			b.dest = (f.home as Vector3) + Vector3(_rng.randf_range(-60, 60), 0, _rng.randf_range(-60, 60))
	if landing:
		b.state = "land"
		speed *= clampf(flat / 18.0, 0.18, 1.0)
		cruise = b.dest.y + flat * 0.3
	# steer: a bird's turn rate, banked into it
	var want := atan2(-to.x, -to.z)
	var turn := clampf(wrapf(want - b.yaw, -PI, PI), -1.0, 1.0) * (2.4 if landing else 1.3)
	b.yaw = wrapf(b.yaw + turn * dt, -PI, PI)
	b.bank = lerpf(b.bank, clampf(turn * 0.45, -0.7, 0.7), dt * 3.0)
	var vy := clampf((cruise - me.y) * 0.8, -4.0, 3.5)
	b.vel = Vector3(-sin(b.yaw) * speed, vy, -cos(b.yaw) * speed)
	var np := me + b.vel * dt
	if landing and flat < 2.5:
		np = me.move_toward(b.dest, maxf(speed, 2.0) * dt)       # the last bit: straight in
	np.y = maxf(np.y, g + (0.3 if landing else 2.5))
	b.node.global_position = np
	var pitch := clampf(atan2(vy, speed) * 0.6, -0.4, 0.4)
	b.node.rotation = Vector3(pitch, b.yaw, b.bank)
	# flap climbing or slow, glide coming down (and a gull or an eagle glides a lot)
	var glide := vy < -0.6 and not landing
	if b.kind == "gull": glide = vy < 0.2 and fmod(b.st, 7.0) > 3.0
	if b.gliding != glide or b.seg == Vector2.ZERO or (not glide and b.seg != _seg(b, "fly")):
		b.gliding = glide
		_anim(b, _seg(b, "glide") if glide else _seg(b, "fly"))
	else:
		_anim(b, b.seg)
	if landing and (b.dest - np).length() < 0.6:
		b.node.global_position = b.dest
		_perch(b)

## The eagle: slow wide circles on a thermal, drifting
func _soar(b: Bird, dt: float) -> void:
	var c := b.dest
	var me := b.node.global_position
	var r := Vector2(me.x - c.x, me.z - c.z)
	var rad := 90.0
	var ang := atan2(r.y, r.x) + dt * float(b.t.speed) / rad
	var target := Vector3(c.x + cos(ang) * rad, c.y + sin(b.st * 0.05) * 15.0, c.z + sin(ang) * rad)
	var v := (target - me) / maxf(dt, 0.001)
	if v.length() > float(b.t.speed) * 1.5: v = v.normalized() * float(b.t.speed) * 1.5
	b.node.global_position = me + v * dt
	b.yaw = atan2(-v.x, -v.z)
	b.node.rotation = Vector3(0.0, b.yaw, -0.35)
	b.dest += Vector3(1.2, 0, 0.6) * dt               # the thermal drifts downwind
	if b.seg == Vector2.ZERO or b.ap.current_animation_position >= b.seg.y - 0.02:
		_anim(b, _seg(b, "glide") if fmod(b.st, 20.0) < 12.0 else _seg(b, "fly"))
	else:
		_anim(b, b.seg)
