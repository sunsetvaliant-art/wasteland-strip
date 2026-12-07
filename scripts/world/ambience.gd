class_name Ambience
extends Node
## 0.2.93: the bush's sound, by where you are and the time of day.
##   Beds (loops, crossfaded every second from what's around the camera): the rainforest's drip and chatter in rain
##   and wet forest, a dawn-to-dusk bird chorus in the open country, gardens and the dry forest, cicadas through the
##   hot middle of the day where there are gums, frogs at night, and the swamp frogs where it's wet or after rain.
##   Calls (one bird somewhere out there, 30-130 m off, up in the trees or on the ground):
##     kookaburra  dawn and dusk, the open forest, the paddocks with trees, the edges of town
##     whipbird    rainforest and wet forest, gullies, mostly mornings (never in the open)
##     magpie      paddocks, roadsides, town, all day (carolling at first light)
##     crow        open country and town, all day
##     cockatoo    the open forest and paddocks, morning and evening flocks
##   Rain quietens the birds, a storm stops them; indoors and in a car the beds drop away.
##   0.2.128: the surf: the waves breaking on the nearest beaches, from where they are (two 3D sources moved along the
##   shore near you, the swell's size and the beach's exposure: lapping in a sheltered bay, a proper break on an
##   open one), the sea's wash from further off as a bed, and the wind (out in the open, up high, on the beach, and
##   with the weather; quieter under the trees).
## Footsteps: ground_kind() says what a foot comes down on (player.gd plays assets/audio/steps).

static var inst: Ambience
var main
const BEDS := {
	"rain":   "res://assets/audio/nature/bed_rainforest.ogg",
	"birds":  "res://assets/audio/nature/bed_birds_day.ogg",
	"cicada": "res://assets/audio/nature/bed_cicadas.ogg",
	"night":  "res://assets/audio/nature/bed_night_frogs.ogg",
	"frogs":  "res://assets/audio/nature/bed_frogs_wet.ogg",
	# 0.2.128: the sea from a way off, and the wind (SSE Library WATER / WIND, CC0)
	"surf_far": "res://assets/audio/nature/bed_surf_far.ogg",
	"wind":   "res://assets/audio/nature/bed_wind.ogg",
	"gust":   "res://assets/audio/nature/bed_wind_gust.ogg",
}
const BED_DB := {"rain": -9.0, "birds": -13.0, "cicada": -16.0, "night": -12.0, "frogs": -12.0, "surf_far": -10.0, "wind": -15.0, "gust": -12.0}
## call: file, windows [start, length] in the file (seconds; tools: the loud stretches of each recording), dB
const CALLS := {
	"kookaburra": {"f": "kookaburra", "w": [[2.8, 8.0], [15.9, 5.5], [0.0, 1.8]], "db": 4.0},
	"whipbird": {"f": ["whipbird_0", "whipbird_1", "whipbird_2"], "db": 0.0},
	"magpie": {"f": "magpie", "w": [[2.3, 1.6], [4.3, 6.9], [11.4, 4.4], [27.2, 4.7], [35.1, 2.6], [39.3, 4.2], [51.4, 5.6],
		[63.0, 4.7], [68.6, 5.0], [74.7, 5.4], [82.0, 5.5], [95.1, 2.7], [101.8, 5.2], [107.2, 3.4], [111.0, 4.0],
		[121.9, 2.8], [130.2, 2.1]], "db": 0.0},
	"crow": {"f": "crow", "w": [[0.0, 8.0], [15.8, 3.0], [19.6, 7.5], [29.0, 4.2], [37.2, 4.5], [43.7, 1.5]], "db": 0.0},
	# 0.2.120: a real flock (xeno-canto XC517536, Kuranda): three calls, then one close; quieter than the old one
	"cockatoo": {"f": "cockatoo", "w": [[0.0, 1.85], [2.0, 3.15]], "db": -3.0},
}
var _beds := {}               # name -> AudioStreamPlayer
var _want := {}               # name -> linear 0..1
var _t := 0.0
var _call_t := {}             # name -> seconds till the next one might call
var _rng := RandomNumberGenerator.new()
var _streams := {}
var hab := {}                 # what's around (for the birds and the tests): canopy, town, open, wet, water, cane, ft
var enabled := true
var _surf: Array[AudioStreamPlayer3D] = []      # 0.2.128: the surf at the two nearest bits of shore, and the lap
var _surf_want: Array[float] = []
var _surf_at: Array[Vector3] = []
var shore := {"d": INF, "expo": 0.0, "sea": 0.0}   # (tests, F9): how far the nearest shore, how open, how much sea about

func setup(m) -> void:
	main = m
	inst = self
	_rng.randomize()
	enabled = OS.get_environment("AMBIENCE_OFF") == ""
	for k in BEDS:
		var s = load(BEDS[k])
		if s is AudioStreamOggVorbis: (s as AudioStreamOggVorbis).loop = true
		var p := AudioStreamPlayer.new()
		p.stream = s
		p.volume_db = -80.0
		p.bus = &"Master"
		add_child(p)
		_beds[k] = p
		_want[k] = 0.0
	for k in CALLS: _call_t[k] = _rng.randf_range(4.0, 25.0)
	for i in 3:
		var a3 := AudioStreamPlayer3D.new()
		var st = load("res://assets/audio/nature/%s.ogg" % ("surf_lap" if i == 2 else "surf_near"))
		if st is AudioStreamOggVorbis: (st as AudioStreamOggVorbis).loop = true
		a3.stream = st
		a3.unit_size = 22.0 if i < 2 else 9.0
		a3.max_distance = 420.0 if i < 2 else 90.0
		a3.attenuation_filter_cutoff_hz = 9000.0
		a3.volume_db = -80.0
		a3.bus = &"Master"
		add_child(a3)
		_surf.append(a3)
		_surf_want.append(0.0)
		_surf_at.append(Vector3.INF)

func _stream(name: String) -> AudioStream:
	if not _streams.has(name):
		_streams[name] = load("res://assets/audio/nature/%s.ogg" % name)
	return _streams[name]

func _cam() -> Camera3D:
	return main.get_viewport().get_camera_3d() if main else null

## What's about: sampled at the camera and 40 m round it
func _habitat(p: Vector3) -> Dictionary:
	var h := {"canopy": 0.0, "town": 0.0, "open": 0.0, "wet": 0.0, "water": 0.0, "cane": 0.0, "beach": 0.0, "ft": ""}
	var veg = main.veg
	if veg == null or veg.mask == null:
		h.open = 1.0
		return h
	var pts := [Vector2.ZERO, Vector2(40, 0), Vector2(-40, 0), Vector2(0, 40), Vector2(0, -40)]
	for o in pts:
		var m: Color = veg.sample(p.x + o.x, p.z + o.y)
		var m2: Color = veg.sample2(p.x + o.x, p.z + o.y)
		h.canopy += m.r / 5.0
		h.town += m.b / 5.0
		h.beach += m.g / 5.0
		h.wet += m.a / 5.0
		h.water += m2.b / 5.0
		h.cane += m2.g / 5.0
	h.open = clampf(1.0 - h.canopy - h.town * 0.5 - h.water, 0.0, 1.0)
	if h.canopy > 0.3: h.ft = veg.forest_type(p.x, p.z)
	return h

func _process(dt: float) -> void:
	if not enabled or main == null: return
	var cam := _cam()
	if cam == null: return
	# beds ease toward what they should be every frame; worked out once a second
	for k in _beds:
		var p: AudioStreamPlayer = _beds[k]
		var want: float = _want[k]
		var cur := db_to_linear(p.volume_db) if p.volume_db > -79.0 else 0.0
		var target := want * db_to_linear(BED_DB[k])
		cur = move_toward(cur, target, dt * 0.08)
		p.volume_db = linear_to_db(cur) if cur > 0.0005 else -80.0
		if cur > 0.0005 and not p.playing:
			p.play(_rng.randf() * maxf(p.stream.get_length() - 1.0, 0.0))
		elif cur <= 0.0005 and p.playing:
			p.stop()
	for i in _surf.size():
		var a3 := _surf[i]
		var cur := db_to_linear(a3.volume_db) if a3.volume_db > -79.0 else 0.0
		cur = move_toward(cur, _surf_want[i], dt * 0.15)
		a3.volume_db = linear_to_db(cur) if cur > 0.0005 else -80.0
		if _surf_at[i] != Vector3.INF:
			# slide along the shore (no jumps when the nearest bit of beach changes)
			a3.global_position = a3.global_position.move_toward(_surf_at[i], dt * 25.0) if a3.playing else _surf_at[i]
		if cur > 0.0005 and not a3.playing: a3.play(_rng.randf() * maxf(a3.stream.get_length() - 1.0, 0.0))
		elif cur <= 0.0005 and a3.playing: a3.stop()
	_t -= dt
	for k in _call_t: _call_t[k] -= dt
	if _t > 0.0: return
	_t = 1.0
	var forge_on: bool = main.forge != null and main.forge.active
	var pos := cam.global_position
	hab = _habitat(pos)
	var sky: SkyCycle = SkyCycle.inst
	var tod := sky.tod if sky else 9.0
	var night := sky.night if sky else 0.0
	var rain := sky.rain if sky else 0.0
	var wet := sky.wet if sky else 0.0
	var day := 1.0 - night
	var dawn := _bell(tod, 6.3, 1.2)             # first light: everything sings
	var dusk := _bell(tod, 17.6, 1.0)
	var hot := _bell(tod, 13.5, 3.0) * clampf(1.0 - (sky.cloud if sky else 0.0) * 0.6, 0.0, 1.0)
	var hush := clampf(1.0 - rain * 1.3, 0.0, 1.0)       # rain shuts the birds up, a storm altogether
	var inside := 1.0
	if sky and sky._indoor: inside = 0.25
	var p = main.player
	if p and p.vehicle != null: inside = 0.3
	if forge_on: inside = 0.0
	var forest := clampf(hab.canopy * 1.6, 0.0, 1.0)
	var rainforest := forest * (1.0 if hab.ft in ["rain", "swamp"] else (0.6 if hab.ft == "wetscl" else 0.0))
	var gums := clampf(hab.canopy * 1.2 + hab.open * 0.35 + hab.town * 0.2, 0.0, 1.0) * (0.2 if hab.ft == "pine" else 1.0)
	var watery := clampf(hab.wet * 1.5 + hab.water * 2.0 + hab.cane * 0.3, 0.0, 1.0)
	_want.rain = rainforest * clampf(day + 0.3, 0.0, 1.0) * maxf(hush, 0.5) * inside
	_want.birds = clampf(hab.open + hab.town * 0.7 + forest * 0.6 * (1.0 - rainforest), 0.0, 1.0) * day * (0.6 + dawn * 0.6) * hush * inside * (0.4 if hab.ft == "pine" else 1.0)
	_want.cicada = gums * hot * day * clampf(1.0 - rain * 2.0, 0.0, 1.0) * (1.0 - hab.town * 0.7) * inside
	_want.night = night * clampf(1.0 - hab.town * 0.6, 0.2, 1.0) * clampf(1.0 - rain, 0.3, 1.0) * inside
	_want.frogs = clampf(watery * (night + rain * 0.8 + wet * 0.5), 0.0, 1.0) * inside
	# 0.2.128: the sea and the wind
	var wind: float = float(sky.get("_wind")) if sky and sky.get("_wind") != null else 0.8
	_sea_sound(pos, inside, wind)
	var expose := clampf(0.45 + hab.open * 0.55 - forest * 0.45 + hab.beach * 0.5 + clampf((pos.y - 25.0) / 150.0, 0.0, 0.6), 0.1, 1.3)
	var in_car := 0.35 if (p and p.vehicle != null) else 1.0
	_want.wind = clampf((wind - 0.35) / 1.1, 0.0, 1.0) * expose * in_car * (0.25 if inside < 0.5 and in_car == 1.0 else 1.0)
	_want.gust = clampf((wind - 1.0) / 1.4, 0.0, 1.0) * expose * in_car * (0.25 if inside < 0.5 and in_car == 1.0 else 1.0)
	if forge_on or inside < 0.2: return
	# the calls
	var openc := clampf(hab.open + hab.town * 0.6 + hab.cane * 0.5, 0.0, 1.0)
	var woodland := clampf(hab.canopy * 1.4, 0.0, 1.0) * (1.0 - rainforest * 0.7) * (0.3 if hab.ft == "pine" else 1.0)
	var rates := {   # calls a minute, roughly
		"kookaburra": (dawn * 2.5 + dusk * 2.0 + day * 0.15) * clampf(woodland + openc * 0.6, 0.0, 1.0) * (1.0 - hab.town * 0.5),
		"whipbird": rainforest * day * (0.8 + dawn * 1.5) + forest * (0.3 if hab.ft == "wetscl" else 0.0) * day,
		"magpie": openc * day * (0.9 + dawn * 2.0) * (1.0 - rainforest),
		"crow": clampf(openc + woodland * 0.4, 0.0, 1.0) * day * 0.5 * (1.0 - rainforest),
		"cockatoo": clampf(woodland + openc * 0.5, 0.0, 1.0) * (dawn * 1.2 + dusk * 1.5 + day * 0.15) * (1.0 - hab.town * 0.6),
	}
	for k in rates:
		if _call_t[k] > 0.0: continue
		var r: float = rates[k] * hush
		_call_t[k] = _rng.randf_range(2.0, 6.0)
		if r <= 0.01: continue
		if _rng.randf() < r / 60.0 * 4.0:
			call_bird(k, pos)
			_call_t[k] = _rng.randf_range(8.0, 25.0) / maxf(r, 0.4)

## The surf: the nearest open-water shore round the camera (sea_dist: out to sea, every 30 m out to 420 m), two
## sources on it (the nearest, and the nearest that's 70 m+ from that, for width), the lap at the water's edge when
## you're close; the wash from further off by how much sea there is about. Louder on open beaches and in a big swell
func _sea_sound(pos: Vector3, inside: float, wind: float) -> void:
	var oc = Ocean.inst
	if oc == null or oc.get("_dist_img") == null or oc._dist_img == null:
		_want.surf_far = 0.0
		for i in _surf_want.size(): _surf_want[i] = 0.0
		return
	var pts := []
	var R := 420.0
	var stp := 30.0
	var n := int(R / stp)
	for iz in range(-n, n + 1):
		for ix in range(-n, n + 1):
			var x := pos.x + ix * stp; var z := pos.z + iz * stp
			var o: float = oc._out(x, z)
			if o > 0.5 and o < 40.0:
				var d2 := Vector2(ix, iz).length_squared()
				if d2 <= n * n: pts.append(Vector3(d2, x, z))
	pts.sort()
	var sea := 0
	var tot := 0
	for iz in range(-6, 7):
		for ix in range(-6, 7):
			tot += 1
			if oc._out(pos.x + ix * 200.0, pos.z + iz * 200.0) > 0.5: sea += 1
	var swl := clampf(Ocean.swell, 0.5, 1.8)
	shore.sea = float(sea) / tot
	_want.surf_far = clampf(shore.sea * 1.8, 0.0, 1.0) * clampf(swl, 0.6, 1.4) * inside
	if pts.is_empty():
		shore.d = INF
		for i in _surf_want.size(): _surf_want[i] = 0.0
		return
	var a: Vector3 = pts[0]
	var b := Vector3.INF
	for q in pts:
		if Vector2(q.y - a.y, q.z - a.z).length() > 70.0:
			b = q
			break
	var expo: float = oc._sea(a.y, a.z).y
	shore.d = sqrt(a.x) * stp
	shore.expo = expo
	var g := 0.3 + 0.7 * smoothstep(0.0, 0.6, expo)        # a sheltered bay's surf is small
	var brk := clampf(g * swl, 0.2, 1.6)
	_surf_at[0] = Vector3(a.y, 0.6, a.z)
	_surf_want[0] = brk * inside
	if b != Vector3.INF:
		_surf_at[1] = Vector3(b.y, 0.6, b.z)
		_surf_want[1] = brk * 0.7 * inside
	else:
		_surf_want[1] = 0.0
	# the lap and wash right at the water's edge: strongest in a sheltered bay
	_surf_at[2] = Vector3(a.y, 0.3, a.z)
	_surf_want[2] = (1.0 - smoothstep(25.0, 80.0, shore.d)) * clampf(1.2 - g * 0.6, 0.4, 1.0) * inside

func _bell(x: float, c: float, w: float) -> float:
	return exp(-pow((x - c) / w, 2.0))

## One bird calls from somewhere out there (or at `at` when given)
func call_bird(kind: String, near: Vector3, at := Vector3.INF) -> void:
	var c: Dictionary = CALLS[kind]
	var p := at
	if p == Vector3.INF:
		var a := _rng.randf() * TAU
		var d := _rng.randf_range(30.0, 130.0)
		p = near + Vector3(cos(a) * d, 0.0, sin(a) * d)
		var g: float = main.ground_at(p.x, p.z) if main.has_method("ground_at") else near.y
		if is_nan(g): g = near.y
		p.y = g + (_rng.randf_range(6.0, 18.0) if kind != "magpie" or _rng.randf() < 0.5 else 0.5)
	var f = c.f
	if f is Array: f = f[_rng.randi() % f.size()]
	var a3 := AudioStreamPlayer3D.new()
	a3.stream = _stream(f)
	a3.unit_size = 18.0
	a3.max_distance = 220.0
	a3.attenuation_filter_cutoff_hz = 6000.0
	a3.volume_db = float(c.db)
	a3.bus = &"Master"
	add_child(a3)
	a3.global_position = p
	var start := 0.0
	var dur: float = a3.stream.get_length()
	if c.has("w"):
		var w: Array = c.w[_rng.randi() % c.w.size()]
		start = float(w[0])
		dur = float(w[1]) + 0.4
	a3.play(start)
	# fade the tail so a cut-off window doesn't click
	var tw := a3.create_tween()
	tw.tween_interval(maxf(dur - 0.3, 0.1))
	tw.tween_property(a3, "volume_db", -60.0, 0.3)
	tw.tween_callback(a3.queue_free)

# ---------------------------------------------------------------- footsteps
const STEP_KINDS := ["leaves", "dirt", "grass", "gravel", "sand", "seal"]
static var _steps := {}
static func step_stream(kind: String, i: int) -> AudioStream:
	var k := "%s_%d" % [kind, i]
	if not _steps.has(k):
		_steps[k] = load("res://assets/audio/steps/step_%s.ogg" % k)
	return _steps[k]

## What a foot comes down on at p: seal (roads, slabs, floors, decks, anything built), gravel, sand, dirt, grass, or
## leaves (the forest floor's litter)
static func ground_kind(m, p: Vector3, collider: Object) -> String:
	if m == null: return "dirt"
	if collider != null and not (collider is Terrain3D) and not (collider.get_class() == "StaticBody3D" and collider.get_parent() is Terrain3D) and not str(collider.get("name")).begins_with("Terrain"):
		if collider.has_meta("soft_ground"):
			return "dirt" if (collider.get_meta("soft_ground") as SoftGround).kind == "mud" else "sand"
		return "seal"
	if m.get("roads") and m.roads.has_method("on_road") and m.roads.on_road(p.x, p.z): return "seal"
	if GroundKey.inst and GroundKey.inst.n > 0:
		var c := GroundKey.inst.at(p.x, p.z)
		if c in [1, 2, 3, 4, 9]: return "seal"
		if c == 7: return "gravel"
		if c == 6: return "dirt"
		if c == 5: return "grass"
	var id := 0
	if m.terrain and m.terrain.data:
		var t: Vector3 = m.terrain.data.get_texture_id(p)
		if not is_nan(t.x): id = int(t.y) if t.z > 0.5 else int(t.x)
	var kind: String = Car.TERRAIN_SURF[clampi(id, 0, Car.TERRAIN_SURF.size() - 1)][3]
	if kind == "rock": return "seal"
	if kind == "mud": return "dirt"
	if kind in ["grass", "dirt"] and m.veg and m.veg.mask:
		var mm: Color = m.veg.sample(p.x, p.z)
		if mm.r > 0.3 and mm.b < 0.4: return "leaves"
	return kind
