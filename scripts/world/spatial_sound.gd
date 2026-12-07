class_name SpatialSound
extends Node
## 0.2.128: sound that knows the world's shape (after SpatialAudio3D / Steam Audio's ideas, done our own way: the
## echoes off the hills and the place's tail were already GunAudio's):
##   occlusion  anything playing out there (a shot, an engine, a bird) with a wall, a house or a hill between it and
##              you is heard through it: muffled (a low-pass bus) and quieter. A ray for the near world (the
##              buildings, the walls, the near ground), the ground's own heights along the line for the far hills
##   the room   rays round your head every half second: how closed in you are (the walls and roof, the forest, a
##              street of buildings) and how far the surfaces are set a reverb on everything you hear: a tight
##              slap in a room, a bigger hall in a shed or a street, almost nothing out in the open
## SPATIAL_SOUND_OFF turns it off.

const MUFFLED := &"Muffled"
const NEAR_RAY := 120.0
var main
var _players: Array = []           # weakrefs of AudioStreamPlayer3D in the tree
var _t := 0.0
var _room_t := 0.0
var _reverb: AudioEffectReverb
var _rev_idx := -1
var enclosure := 0.0               # (F9) 0 the open .. 1 a closed room
var room_size := 0.0
var muffled_now := 0
static var inst: SpatialSound

func setup(m) -> void:
	main = m
	inst = self
	if AudioServer.get_bus_index(MUFFLED) < 0:
		AudioServer.add_bus()
		var bi := AudioServer.bus_count - 1
		AudioServer.set_bus_name(bi, MUFFLED)
		AudioServer.set_bus_send(bi, &"Master")
		var lp := AudioEffectLowPassFilter.new()
		lp.cutoff_hz = 750.0
		lp.resonance = 0.4
		AudioServer.add_bus_effect(bi, lp)
		AudioServer.set_bus_volume_db(bi, -7.0)
	# the room's reverb on everything (wet 0 out in the open)
	var mi := AudioServer.get_bus_index(&"Master")
	for i in AudioServer.get_bus_effect_count(mi):
		if AudioServer.get_bus_effect(mi, i) is AudioEffectReverb:
			_rev_idx = i
			_reverb = AudioServer.get_bus_effect(mi, i)
	if _reverb == null:
		_reverb = AudioEffectReverb.new()
		_reverb.wet = 0.0
		_reverb.dry = 1.0
		_reverb.predelay_msec = 20.0
		AudioServer.add_bus_effect(mi, _reverb, 0)
		_rev_idx = 0
	get_tree().node_added.connect(_on_node)
	for n in get_tree().root.find_children("*", "AudioStreamPlayer3D", true, false): _on_node(n)

func _on_node(n: Node) -> void:
	if n is AudioStreamPlayer3D: _players.append(weakref(n))

func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var ear := cam.global_position
	_t -= dt
	if _t <= 0.0:
		_t = 0.2
		_occlude(ear)
	_room_t -= dt
	if _room_t <= 0.0:
		_room_t = 0.5
		_room(ear)

func _occlude(ear: Vector3) -> void:
	var space := get_viewport().world_3d.direct_space_state if get_viewport().world_3d else null
	var keep: Array = []
	var n := 0
	var ex := _exclude()
	for w in _players:
		var a = w.get_ref()
		if a == null: continue
		keep.append(w)
		var p := a as AudioStreamPlayer3D
		if not p.is_inside_tree(): continue
		if not p.playing:
			continue
		var src := p.global_position
		var d := src.distance_to(ear)
		var blocked := false
		if d > 2.5 and d < 1500.0:
			if space and d < NEAR_RAY:
				var q := PhysicsRayQueryParameters3D.create(ear, src)
				q.exclude = ex
				q.collide_with_areas = false
				var hit := space.intersect_ray(q)
				# (what's hit right at the source is the source's own body: not in the way)
				if not hit.is_empty() and (hit.position as Vector3).distance_to(src) > 1.6:
					var c = hit.collider
					blocked = not (c is RigidBody3D or c is CharacterBody3D or c is PhysicalBone3D)
			if not blocked and d > 40.0 and main.has_method("height_at"):
				blocked = _hill_between(ear, src, d)
		var want: StringName = MUFFLED if blocked else &"Master"
		if p.bus != want and (p.bus == &"Master" or p.bus == MUFFLED):
			p.bus = want
		if blocked: n += 1
	_players = keep
	muffled_now = n

## the ground standing over the line from the ear to the sound (the far hills: no collision out there)
func _hill_between(a: Vector3, b: Vector3, d: float) -> bool:
	var steps := clampi(int(d / 25.0), 3, 24)
	for i in range(1, steps):
		var t := float(i) / steps
		var q := a.lerp(b, t)
		var h: float = main.height_at(q.x, q.z)
		if not is_nan(h) and h > q.y + 1.5: return true
	return false

func _exclude() -> Array[RID]:
	var ex: Array[RID] = []
	var pl = main.player
	if pl and pl is CollisionObject3D: ex.append((pl as CollisionObject3D).get_rid())
	if pl and pl.vehicle and pl.vehicle is CollisionObject3D: ex.append((pl.vehicle as CollisionObject3D).get_rid())
	return ex

## how closed in: 14 rays (10 round, 4 up and out) out to 40 m
func _room(ear: Vector3) -> void:
	var space := get_viewport().world_3d.direct_space_state if get_viewport().world_3d else null
	if space == null: return
	var ex := _exclude()
	var hits := 0
	var dsum := 0.0
	var up_hit := false
	var dirs: Array[Vector3] = []
	for i in 10:
		var a := TAU * i / 10.0
		dirs.append(Vector3(cos(a), 0.08, sin(a)).normalized())
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		dirs.append(Vector3(cos(a) * 0.35, 1.0, sin(a) * 0.35).normalized())
	for k in dirs.size():
		var q := PhysicsRayQueryParameters3D.create(ear, ear + dirs[k] * 40.0)
		q.exclude = ex
		var hit := space.intersect_ray(q)
		if hit.is_empty(): continue
		var c = hit.collider
		if c is RigidBody3D or c is CharacterBody3D: continue
		hits += 1
		dsum += (hit.position as Vector3).distance_to(ear)
		if k >= 10: up_hit = true
	var sky = SkyCycle.inst
	var indoor: bool = sky != null and sky._indoor
	var e := float(hits) / dirs.size()
	if indoor or up_hit: e = maxf(e, 0.75)
	enclosure = lerpf(enclosure, e, 0.5)
	var mean := dsum / maxi(hits, 1)
	room_size = clampf(mean / 30.0, 0.15, 0.9)
	if _reverb:
		_reverb.room_size = room_size
		_reverb.damping = 0.35 if indoor else 0.6
		_reverb.spread = 0.8
		_reverb.predelay_msec = clampf(mean * 2.0 / 0.343, 8.0, 120.0)
		# a room rings, a street slaps, the open hardly at all (GunAudio's tails do the open country)
		_reverb.wet = clampf(smoothstep(0.25, 0.9, enclosure) * (0.22 if indoor else 0.12), 0.0, 0.25)
