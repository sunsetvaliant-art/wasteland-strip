class_name GunAudio
extends RefCounted
## 0.2.90: what a shot sounds like where you are. Real recordings (the SSE Library, CC0: assets/audio/guns, cut and
## shaped by tools/guns_audio/cut.py) in layers, put together by distance and place:
##   close   the bang as heard near the gun (6 classes: rifle, carbine, rimfire, pistol, magnum, shotgun)
##   far     the same shot a long way off: the crack gone, a dull thump and a roll (real distant recordings for the
##           rifles and pistols, the close ones run through air for the rest)
##   tail    the place answering, where you stand: a long low roll in the open, quick bright scatter in the forest,
##           slaps off walls in town, a tight boom indoors
##   echoes  the hills: off the real ground round you, each one later and fainter by its path, from its direction
## Sound takes its time: a shot 340 m off reaches you a second after the flash, its echoes after that. A rifle bullet
## going past close cracks (the supersonic snap, before the shot's own sound arrives); a pistol or .22 whizzes.

const SPEED := 343.0
const CLASS := {"enfield": "rifle", "slr": "rifle", "hunter": "rifle", "m1919": "rifle", "sks": "carbine", "lever": "carbine",
	"ruger1022": "rimfire", "glock": "pistol", "python": "magnum", "magnum45": "magnum", "dbshotgun": "shotgun",
	"sawnoff": "shotgun", "rem870": "shotgun"}
const COUNT := {"rifle": [6, 3], "carbine": [5, 3], "rimfire": [4, 3], "pistol": [5, 4], "magnum": [3, 3], "shotgun": [5, 3]}
const LOUD := {"rifle": 0.0, "carbine": -1.0, "rimfire": -11.0, "pistol": -4.0, "magnum": -1.5, "shotgun": 0.5}

static var _s := {}
static var _echo_cache := {}           # Vector3i(shooter cell, listener cell) -> [[point, path, strength], ...]
static var _echo_t := 0.0

static func _stream(n: String) -> AudioStream:
	if not _s.has(n):
		_s[n] = load("res://assets/audio/guns/%s.ogg" % n)
	return _s[n]

static func has_class(key: String) -> bool:
	return CLASS.has(key)

## dB for a sound d metres away (spreading in the open: 6 dB less every time the distance doubles), and a little
## more lost in the air over long ones
static func _fall(d: float) -> float:
	return -20.0 * log(maxf(d, 8.0) / 8.0) / log(10.0) - d * 0.004

static func _play(tree: SceneTree, s: AudioStream, at: Vector3, delay: float, db: float, positional := true, pitch := 1.0) -> void:
	if db < -60.0 or s == null: return
	var scn := tree.current_scene
	if scn == null: return
	var n: Node
	if positional:
		var a := AudioStreamPlayer3D.new()
		a.stream = s
		a.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED      # the level's ours (the distance and the path)
		a.volume_db = db
		a.max_db = 6.0
		a.pitch_scale = pitch
		a.panning_strength = 1.0
		scn.add_child(a)
		a.global_position = at
		n = a
	else:
		var b := AudioStreamPlayer.new()
		b.stream = s
		b.volume_db = db
		b.pitch_scale = pitch
		scn.add_child(b)
		n = b
	n.finished.connect(n.queue_free)
	if delay > 0.01:
		tree.create_timer(delay).timeout.connect(func(): if is_instance_valid(n): n.play())
	else:
		n.play()

## A shot from gun `key` at `pos`. `own`: the player's own (heard at the ear, straight away). `burst`: an automatic's
## nth round (the tails and echoes are thinned so a belt doesn't stack a hundred of them).
static func shot(tree: SceneTree, key: String, pos: Vector3, own: bool, burst := 0) -> void:
	var cls: String = CLASS.get(key, "rifle")
	var cam := tree.root.get_viewport().get_camera_3d() if tree.root else null
	if cam == null: return
	var ear := cam.global_position
	var d := pos.distance_to(ear)
	if own: d = 0.5
	var base: float = LOUD[cls]
	var delay := d / SPEED if d > 12.0 else 0.0
	var pitch := randf_range(0.95, 1.05)
	var nc: int = COUNT[cls][0]
	var nf: int = COUNT[cls][1]
	# close and far, crossfaded by distance (the crack's gone a few hundred metres off)
	var wc := clampf(1.0 - (d - 40.0) / 300.0, 0.0, 1.0)
	var wf := 1.0 - wc
	if d < 60.0: wf = 0.0
	if wc > 0.01:
		_play(tree, _stream("%s_close_%d" % [cls, randi() % nc]), pos, delay, base + _fall(d) + linear_to_db(wc), not own, pitch)
	if wf > 0.01 and (burst % 2 == 0):
		_play(tree, _stream("%s_far_%d" % [cls, randi() % nf]), pos, delay, base + 4.0 + _fall(d) + linear_to_db(wf), true, pitch)
	if burst % 3 != 0: return
	# the place answering, round you (a reverberant field: it falls off slower than the shot itself)
	var env := _place(ear)
	var tdb := base - 5.0 + _fall(d) * 0.6
	if env == "indoor" and d > 15.0: tdb -= 8.0
	_play(tree, _stream("tail_%s_%d" % [env, randi() % 3]), ear, delay + (0.0 if d < 30.0 else 0.03), tdb, false, pitch)
	# echoes off the hills (not indoors: the walls are all you hear)
	if env != "indoor" and d < 2500.0:
		for e in _echoes(tree, pos, ear):
			var p: Vector3 = e[0]
			var path: float = e[1]
			var strength: float = e[2]
			var edb := base - 4.0 + _fall(path) + linear_to_db(clampf(strength, 0.05, 1.0))
			_play(tree, _stream("%s_far_%d" % [cls, randi() % nf]), p, path / SPEED, edb, true, pitch * 0.97)

## What's round the ear: indoors, town, forest or the open
static func _place(ear: Vector3) -> String:
	var sky = SkyCycle.inst
	if sky and sky.get("_indoor"): return "indoor"
	var amb = Ambience.inst
	if amb and amb.hab is Dictionary and not amb.hab.is_empty():
		if float(amb.hab.get("town", 0.0)) > 0.4: return "town"
		if float(amb.hab.get("canopy", 0.0)) > 0.45: return "forest"
	return "open"

## Hillsides that send the shot back: look out from the ear in 12 directions for the first rise that stands up
## above it (a face toward us), path = gun -> face -> ear. The strongest three, at least 30 m longer than the
## direct sound and spread in time.
static func _echoes(tree: SceneTree, gun: Vector3, ear: Vector3) -> Array:
	var main = tree.current_scene
	if main == null or not main.has_method("height_at"): return []
	var now := Time.get_ticks_msec() / 1000.0
	if now - _echo_t > 4.0:
		_echo_cache.clear()
		_echo_t = now
	var ck := Vector3i(floori(gun.x / 25.0), floori(gun.z / 25.0), floori(ear.x / 25.0) * 100003 + floori(ear.z / 25.0))
	if _echo_cache.has(ck): return _echo_cache[ck]
	var direct := gun.distance_to(ear)
	var found: Array = []
	for i in 12:
		var a := TAU * float(i) / 12.0 + 0.13
		var dir := Vector3(cos(a), 0.0, sin(a))
		var prev: float = main.height_at(ear.x, ear.z)
		for k in range(1, 36):
			var r := 40.0 * float(k) * (1.0 + float(k) * 0.03)
			var q := ear + dir * r
			var h: float = main.height_at(q.x, q.z)
			if is_nan(h): break
			var rise := h - prev
			prev = h
			var elev := (h - ear.y) / r
			# a face: the ground standing up over the ear's line, and climbing toward us here
			if elev > 0.05 and rise > 4.0:
				var p := Vector3(q.x, h - rise * 0.5, q.z)
				var path := gun.distance_to(p) + p.distance_to(ear)
				if path - direct > 30.0:
					found.append([p, path, clampf(elev * 4.0, 0.15, 1.0) * clampf(rise / 20.0, 0.3, 1.0)])
				break
	found.sort_custom(func(x, y): return float(x[2]) / float(x[1]) > float(y[2]) / float(y[1]))
	var out: Array = []
	for e in found:
		var ok := true
		for o in out:
			if absf(float(e[1]) - float(o[1])) < 50.0: ok = false
		if ok: out.append(e)
		if out.size() >= 3: break
	_echo_cache[ck] = out
	return out

## A bullet from `from` along `dir` (m/s `vel`, out to `to`) past the ear: a supersonic one cracks at the point it
## passed closest, a slow one whizzes. Not for your own shots.
static func pass_by(tree: SceneTree, from: Vector3, to: Vector3, vel: float) -> void:
	var cam := tree.root.get_viewport().get_camera_3d() if tree.root else null
	if cam == null: return
	var ear := cam.global_position
	var seg := to - from
	var L := seg.length()
	if L < 1.0: return
	var dir := seg / L
	var along := clampf((ear - from).dot(dir), 0.0, L)
	if along < 8.0: return
	var p := from + dir * along
	var miss := p.distance_to(ear)
	if vel > SPEED * 1.1:
		if miss > 14.0: return
		_play(tree, _stream("snap_%d" % (randi() % 3)), p, along / vel, -2.0 - 20.0 * log(maxf(miss, 0.6) / 0.6) / log(10.0), true, randf_range(0.9, 1.1))
	else:
		if miss > 5.0: return
		_play(tree, _stream("whiz_%d" % (randi() % 3)), p, maxf(along / vel - 0.15, 0.0), -6.0 - 20.0 * log(maxf(miss, 0.5) / 0.5) / log(10.0), true, randf_range(0.9, 1.15))
