class_name Storms
extends Node
## 0.2.90: thunderstorms as cells you can watch coming.
##   A cell is a place on the map (x, z) with a rain core a few km across, drifting on the steering wind (from the
##   west-south-west, the way storms come in up here), that builds, matures and dies over 10-15 minutes.
##   Far off it's a tower on the horizon: the sky shader draws each one where it really is (its bearing and its
##   distance give its height and width in the sky): a cauliflower column climbing to an anvil, lit on the side
##   toward the sun, dark underneath, the rain hanging below its base in a grey curtain, hazed by distance.
##   Close in it's the weather: the gust front runs ahead of the rain (the trees bend, dust blows across the open
##   ground), then the cloud closes over and the rain comes, and it clears behind.
##   Lightning: strikes at real points in the cell: a branched bolt you can see from 15 km, the flash lighting the
##   tower (and the whole sky and ground when it's close); most flashes stay in the cloud. Thunder comes from the
##   strike's direction after the light, a second every 343 m: a sharp tearing crack close by, a clap and ring a few
##   km off, a low roll from far away.
## SkyCycle asks: local_cloud / local_rain / gust (its weather is the larger of its own and the cells'), and "storm"
## weather now means a cell is on its way rather than the sky going black at once. Tropical afternoons build their
## own cells now and then. The Forge's weather slider at storm puts one right overhead.

static var inst: Storms
var main
const MAX_CELLS := 6                  # (the sky draws the nearest 4)
const SPEED := 28.0                    # m/s across the map (game time runs fast: a storm crosses in a few minutes)
const STEER := Vector2(0.92, 0.39)     # the steering wind: toward the east-north-east
const BASE_H := 1600.0                 # cloud base above the ground

class Cell:
	var pos := Vector2.ZERO
	var vel := Vector2.ZERO
	var r := 3000.0                     # the rain core
	var peak := 1.0
	var i := 0.0                        # how strong now
	var age := 0.0
	var life := 800.0
	var seed := 0.0
	var flash := 0.0
	var next_strike := 5.0
	var pinned := false                 # (unused since 0.2.94)
	var shower := false                 # 0.2.94: a rain shower: a low grey cloud with rain under it, no tower or lightning
	var manual := false                 # the Forge's weather made it

var cells: Array = []
var local_cloud := 0.0
var local_rain := 0.0
var gust := 0.0
var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _afternoon_t := 60.0
var _dust: CPUParticles3D
var _thunder := {}
var enabled := true

func setup(m) -> void:
	main = m
	inst = self
	_rng.randomize()
	enabled = OS.get_environment("STORMS_OFF") == ""
	for k in ["close_0", "close_1", "mid_0", "mid_1", "far_0", "far_1"]:
		_thunder[k] = load("res://assets/audio/weather/thunder_%s.ogg" % k)

func _cam() -> Camera3D:
	return main.get_viewport().get_camera_3d() if main else null

## A cell `d` metres from p (upwind if `toward`: on its way to p), or overhead
func spawn(p: Vector2, d: float, toward := true, strength := 1.0) -> Cell:
	var c := Cell.new()
	var steer := STEER.rotated(_rng.randf_range(-0.35, 0.35))
	if toward:
		c.pos = p - steer * d + steer.orthogonal() * _rng.randf_range(-0.25, 0.25) * d
	else:
		var a := _rng.randf() * TAU
		c.pos = p + Vector2(cos(a), sin(a)) * d
	c.vel = steer * SPEED * _rng.randf_range(0.8, 1.2)
	c.r = _rng.randf_range(2200.0, 3800.0)
	c.peak = strength * _rng.randf_range(0.75, 1.0)
	c.life = _rng.randf_range(700.0, 1100.0) * (1.0 + d / 30000.0)
	c.seed = _rng.randf()
	c.next_strike = _rng.randf_range(2.0, 8.0)
	cells.append(c)
	return c

## 0.2.117: timed (Prof "storms")
func _process(dt: float) -> void:
	var _pt := Prof.t()
	_process_timed(dt)
	Prof.add("storms", _pt)

func _process_timed(dt: float) -> void:
	if not enabled or main == null: return
	var cam := _cam()
	if cam == null: return
	var me := Vector2(cam.global_position.x, cam.global_position.z)
	var sky: SkyCycle = SkyCycle.inst
	# 0.2.94: the Forge's weather is systems in places, not the whole sky at once: at "rain" a few showers drifting
	# across with broken sky between them, at "storm" a few thunderstorms about, one on its way over you
	var want := ""
	if sky != null and sky.manual:
		if sky.m_amt > 0.85: want = "storm"
		elif sky.m_amt > 0.55: want = "rain"
	elif sky != null and sky.weather == "rain":
		want = "rain"
	_systems(want, me, sky != null and sky.manual)
	# a storm in the forecast: one on its way, 10-14 km upwind
	if sky and not sky.manual and sky.weather == "storm":
		var coming := false
		for c in cells:
			if not c.pinned and (c.pos - me).length() < 20000.0 and c.age < c.life * 0.7: coming = true
		if not coming and cells.size() < MAX_CELLS:
			spawn(me, _rng.randf_range(10000.0, 14000.0), true, 1.0)
	# tropical afternoons: towers building out over the ranges and the sea, now and then one comes through
	_afternoon_t -= dt
	if _afternoon_t <= 0.0:
		_afternoon_t = _rng.randf_range(90.0, 200.0)
		var tod: float = sky.tod if sky else 12.0
		if sky and not sky.manual and tod > 12.5 and tod < 19.0 and cells.size() < MAX_CELLS and sky.weather != "fog":
			if _rng.randf() < 0.35:
				var toward := _rng.randf() < 0.3
				spawn(me, _rng.randf_range(12000.0, 30000.0) if not toward else _rng.randf_range(9000.0, 13000.0), toward, _rng.randf_range(0.6, 1.0))
	# grow, drift, die
	for c in cells.duplicate():
		c.age += dt
		if not c.pinned:
			c.pos += c.vel * dt
			var grow := smoothstep(0.0, 150.0, c.age)
			var die := 1.0 - smoothstep(c.life - 180.0, c.life, c.age)
			c.i = c.peak * grow * die
			if c.age > c.life or (c.pos - me).length() > 60000.0:
				cells.erase(c)
				continue
		c.flash = maxf(c.flash - dt * 7.0, 0.0)
		_lightning(c, dt, cam)
	# what it means where you are
	local_cloud = 0.0
	local_rain = 0.0
	gust = 0.0
	for c in cells:
		var d: float = (c.pos - me).length()
		local_rain = maxf(local_rain, c.i * smoothstep(c.r * 1.15, c.r * 0.55, d))
		local_cloud = maxf(local_cloud, c.i * smoothstep(c.r * 2.4, c.r * 0.9, d))
		# the gust front: a band ahead of the rain (and a weaker one behind it)
		var ahead: float = c.vel.normalized().dot((me - c.pos).normalized()) if d > 1.0 else 0.0
		var front: float = exp(-pow((d - c.r * 1.45) / (c.r * 0.45), 2.0)) * (1.0 if ahead > 0.0 else 0.4)
		gust = maxf(gust, c.i * maxf(front, local_rain * 0.6))
	_dust_tick(dt, cam)
	_t -= dt
	if _t <= 0.0:
		_t = 0.1
		_to_sky(cam)

## 0.2.94: keep the weather's systems about: showers or storms, so many, one of them coming over
func _systems(want: String, me: Vector2, manual: bool) -> void:
	# the Forge moved off a kind: its cells fade out
	for c in cells:
		if c.manual and ((want == "storm") == c.shower or want == ""):
			c.life = minf(c.life, c.age + 60.0)
			c.manual = false
	if want == "": return
	var shower := want == "rain"
	var n := 0
	var coming := false
	for c in cells:
		if c.shower != shower or c.age > c.life - 120.0: continue
		if (c.pos - me).length() > 30000.0: continue
		n += 1
		# on its way over (upwind and heading this way) or already over
		var rel: Vector2 = me - c.pos
		if rel.length() < c.r * 1.2 or (rel.normalized().dot(c.vel.normalized()) > 0.85 and rel.length() < 12000.0): coming = true
	var want_n := 4 if shower else 3
	if n < want_n and cells.size() < MAX_CELLS:
		var c: Cell
		if not coming:
			# one on its way: a couple of km upwind if it's the Forge (to see it come), further off naturally
			c = spawn(me, _rng.randf_range(3500.0, 5500.0) if manual else _rng.randf_range(8000.0, 13000.0), true, 1.0)
		else:
			# the others about the place, mostly off to the sides of you
			c = spawn(me, _rng.randf_range(6000.0, 22000.0), false, 1.0)
		c.manual = manual
		if shower:
			c.shower = true
			c.r = _rng.randf_range(1400.0, 2800.0)
			c.peak = _rng.randf_range(0.45, 0.7)
			c.life = _rng.randf_range(450.0, 800.0)
		if manual:
			c.age = 150.0               # (grown already)

## The cells as the sky shader wants them: direction (x, z), distance, core radius; strength, flash, seed
func _to_sky(cam: Camera3D) -> void:
	var sky: SkyCycle = SkyCycle.inst
	if sky == null or sky.sky_sh == null: return
	var me := Vector2(cam.global_position.x, cam.global_position.z)
	var a: Array[Vector4] = []
	var b: Array[Vector4] = []
	var sorted := cells.duplicate()
	# far ones first: the sky shader paints them in order, the nearer over the further
	sorted.sort_custom(func(x, y): return (x.pos - me).length() < (y.pos - me).length())
	sorted = sorted.slice(0, MAX_CELLS)
	sorted.reverse()
	for k in MAX_CELLS:
		if k < sorted.size():
			var c: Cell = sorted[k]
			var v: Vector2 = c.pos - me
			var d := v.length()
			var dirv := v / maxf(d, 1.0)
			a.append(Vector4(dirv.x, dirv.y, d, c.r))
			b.append(Vector4(c.i, c.flash, c.seed, 1.0 if c.shower else 0.0))
		else:
			a.append(Vector4(1, 0, 1e6, 1.0))
			b.append(Vector4.ZERO)
	sky.sky_sh.set_shader_parameter("cells", a)
	sky.sky_sh.set_shader_parameter("cellx", b)

# ---------------------------------------------------------------- lightning and thunder
func _lightning(c: Cell, dt: float, cam: Camera3D) -> void:
	if c.i < 0.45 or c.shower: return
	c.next_strike -= dt
	if c.next_strike > 0.0: return
	c.next_strike = _rng.randf_range(3.0, 12.0) / c.i
	var a := _rng.randf() * TAU
	var sp := c.pos + Vector2(cos(a), sin(a)) * c.r * sqrt(_rng.randf()) * 0.9
	var ear := cam.global_position
	var g: float = main.height_at(sp.x, sp.y)
	if is_nan(g): g = 0.0
	var strike := Vector3(sp.x, g, sp.y)
	var d := Vector2(strike.x - ear.x, strike.z - ear.z).length()
	c.flash = 1.0
	var ground := _rng.randf() < 0.4
	get_tree().create_timer(0.09).timeout.connect(func(): c.flash = 0.7)
	if ground:
		_bolt(strike, cam, d)
	# the light over everything when it's near (SkyCycle's flash: the sun, the sky and the ambient)
	var sky: SkyCycle = SkyCycle.inst
	if sky:
		var k := clampf(1.15 - d / 7000.0, 0.0, 1.0) * (1.0 if ground else 0.55)
		if k > 0.02:
			sky._flash = maxf(sky._flash, k)
			get_tree().create_timer(0.12).timeout.connect(func(): if is_instance_valid(sky): sky._flash = maxf(sky._flash, k * 0.75))
	_thunder_at(strike, d, ground)

func _thunder_at(p: Vector3, d: float, ground: bool) -> void:
	if d > 19000.0: return
	var key := "far_%d" % (_rng.randi() % 2)
	var db := -10.0 - (d - 6000.0) / 1400.0
	if d < 1600.0 and ground:
		key = "close_%d" % (_rng.randi() % 2); db = 1.0 - d / 800.0
	elif d < 6000.0:
		key = "mid_%d" % (_rng.randi() % 2); db = -4.0 - (d - 1600.0) / 900.0
	if not ground: db -= 4.0
	var sky: SkyCycle = SkyCycle.inst
	if sky and sky._indoor: db -= 8.0
	var a := AudioStreamPlayer3D.new()
	a.stream = _thunder[key]
	a.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	a.volume_db = db
	a.max_db = 6.0
	a.pitch_scale = _rng.randf_range(0.88, 1.05)
	add_child(a)
	var cam := _cam()
	var ear := cam.global_position if cam else p
	var dirv := (p - ear)
	dirv.y = 0.0
	a.global_position = ear + dirv.normalized() * 300.0 + Vector3(0, 60, 0)
	a.finished.connect(a.queue_free)
	get_tree().create_timer(maxf(d / 343.0, 0.05)).timeout.connect(func(): if is_instance_valid(a): a.play())

## A cloud-to-ground bolt: the main channel wandering down from the base, a few branches off it, camera-facing
## ribbons, bright enough for the glow to catch; it flickers twice and it's gone
func _bolt(strike: Vector3, cam: Camera3D, d: float) -> void:
	if d > 16000.0: return
	var w := maxf(2.5, d * 0.0011)
	var top := strike + Vector3(_rng.randf_range(-300, 300), BASE_H + _rng.randf_range(-200, 300), _rng.randf_range(-300, 300))
	var paths: Array = []
	var main_path := _walk(top, strike, 28)
	paths.append([main_path, w])
	for k in _rng.randi_range(2, 5):
		var i0 := _rng.randi_range(3, 18)
		var s: Vector3 = main_path[i0]
		var e := s + Vector3(_rng.randf_range(-900, 900), -_rng.randf_range(300, 900), _rng.randf_range(-900, 900))
		paths.append([_walk(s, e, _rng.randi_range(6, 12)), w * 0.5])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var eye := cam.global_position
	for pw in paths:
		var pts: Array = pw[0]
		var ww: float = pw[1]
		for j in pts.size() - 1:
			var p0: Vector3 = pts[j]
			var p1: Vector3 = pts[j + 1]
			var side := (p1 - p0).cross(eye - p0).normalized() * ww * 0.5
			st.add_vertex(p0 - side); st.add_vertex(p0 + side); st.add_vertex(p1 + side)
			st.add_vertex(p0 - side); st.add_vertex(p1 + side); st.add_vertex(p1 - side)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(0.85, 0.88, 1.0)
	m.emission_enabled = true
	m.emission = Color(0.8, 0.85, 1.0)
	m.emission_energy_multiplier = 10.0
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	main.add_child(mi)
	# close ones light the ground round them
	var lamp: OmniLight3D = null
	if d < 3500.0:
		lamp = OmniLight3D.new()
		lamp.light_color = Color(0.8, 0.85, 1.0)
		lamp.light_energy = 12.0
		lamp.omni_range = 2500.0
		lamp.shadow_enabled = false
		main.add_child(lamp)
		lamp.global_position = strike + Vector3(0, 400, 0)
	var tw := mi.create_tween()
	tw.tween_interval(0.07)
	tw.tween_callback(func(): mi.visible = false; if lamp: lamp.visible = false)
	tw.tween_interval(0.06)
	tw.tween_callback(func(): mi.visible = true; if lamp: lamp.visible = true)
	tw.tween_interval(0.1)
	tw.tween_callback(func():
		mi.queue_free()
		if lamp: lamp.queue_free())

func _walk(a: Vector3, b: Vector3, n: int) -> Array:
	var pts: Array = [a]
	var p := a
	for k in range(1, n):
		var t := float(k) / float(n)
		var target := a.lerp(b, t)
		var step := a.distance_to(b) / float(n)
		p = Vector3(lerpf(p.x, target.x, 0.5), target.y, lerpf(p.z, target.z, 0.5)) + Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)) * step * 0.45
		pts.append(p)
	pts.append(b)
	return pts

# ---------------------------------------------------------------- the gust front's dust
## Dust and grit blowing across open dry ground ahead of the rain
func _dust_tick(_dt: float, cam: Camera3D) -> void:
	var sky: SkyCycle = SkyCycle.inst
	var wet: float = sky.wet if sky else 0.0
	var hab: Dictionary = Ambience.inst.hab if Ambience.inst else {}
	# 0.2.96: only bare ground throws dust (beach sand, town dirt, open paddock): grey puffs drifting through forest and
	# up green slopes read as smoke (bug 215116)
	var open: float = float(hab.get("beach", 0.0)) * 1.5 + float(hab.get("town", 0.0)) * 0.6 + float(hab.get("open", 0.0)) * 0.5 \
		- float(hab.get("canopy", 0.0)) * 3.0
	var amt := gust * clampf(1.0 - wet * 2.0, 0.0, 1.0) * clampf(1.0 - local_rain * 2.0, 0.0, 1.0) * clampf(open, 0.0, 1.0)
	if amt < 0.08:
		if _dust: _dust.emitting = false
		return
	if _dust == null:
		_dust = PuffFX.make("dust", 50, 3.0, 2.5)
		_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		_dust.emission_box_extents = Vector3(25, 0.3, 25)
		var wv := Vector3(STEER.x, 0.0, STEER.y)
		_dust.direction = wv + Vector3(0, 0.12, 0)
		_dust.spread = 12.0
		_dust.initial_velocity_min = 6.0
		_dust.initial_velocity_max = 12.0
		_dust.gravity = Vector3(0, 0.2, 0)
		_dust.damping_min = 0.2; _dust.damping_max = 0.6
		_dust.scale_amount_min = 0.4; _dust.scale_amount_max = 1.1
		_dust.color = Color(0.72, 0.62, 0.5, 0.22)
		main.add_child(_dust)
	var dp := cam.global_position - Vector3(STEER.x, 0, STEER.y) * 15.0
	var gh: float = main.height_at(dp.x, dp.z)
	dp.y = (gh if not is_nan(gh) else dp.y - 1.5) + 0.6
	_dust.global_position = dp
	_dust.amount_ratio = clampf(amt, 0.1, 1.0)
	_dust.emitting = true
