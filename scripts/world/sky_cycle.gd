class_name SkyCycle
extends Node
## Day and night, an hour a full turn (45 minutes of daylight, 15 of night), and the weather: clear, cloudy, rain,
## storms with lightning, and valley fog of a morning. Moves the sun and a dim moon, colours the sky, fog and fill
## light, rains around the camera (not indoors), and tells the rest of the game how dark (`night`) and wet (`wet`)
## it is. On a LAN game the host's clock and weather are everyone's.

const DAY_S := 2700.0                 # 06:00 -> 18:00
const NIGHT_S := 900.0                # 18:00 -> 06:00
const WEATHERS := ["clear", "cloudy", "rain", "storm", "fog"]

static var inst: SkyCycle
var main
var tod := 7.5                        # hours
var weather := "clear"
var weather_left := 600.0             # seconds until it changes
var night := 0.0                      # 0 day .. 1 full night
var wet := 0.0                        # how wet the ground is (rain soaks in, dries off slowly)
# smoothed weather amounts
var cloud := 0.0
var rain := 0.0
var _wind := 0.8
var fogd := 0.0
var _rate := float(OS.get_environment("TOD_RATE")) if OS.get_environment("TOD_RATE") != "" else 1.0
var _drift := Vector2.ZERO
var base_cloud := 0.0                 # 0.2.94: the cover between the weather systems (the sky's own)
var vfog := 0.0                       # 0.2.94: tonight's valley fog (ValleyFog): 0 none .. 1 the valleys full
# Forge World tab: weather set by hand (a slider from clear to storm, and fog), and the clock stopped
var manual := false
var m_amt := 0.0                      # 0 clear .. 0.3 cloudy .. 0.6 rain .. 1 storm
var m_fog := 0.0
var frozen := false
var _flash := 0.0
var _next_strike := 10.0
var _thunder: Array = []              # [delay, stream]
var moon: DirectionalLight3D
var rain_fx: GPUParticles3D
var rain_snd: AudioStreamPlayer
var thunder_snd: AudioStreamPlayer
var _indoor := false
var _indoor_t := 0.0
var _rng := RandomNumberGenerator.new()
var _sky: ProceduralSkyMaterial
var sky_sh: ShaderMaterial
var astro := false                    # 0.2.129: the sun, moon and stars from Astronomy
var date0 := [2026, 12, 7]
var day_n := 0                        # days gone by since date0
var moon_phase := 0.0                 # (F9) 0 new .. 0.5 full
var moon_lit := 0.0
var _moon_up := 0.0
var _astro: Dictionary = {}
## 0.2.142 (the user: "the moon doesn't light anything up": the real calendar had it new): the moon keeps its own
## calendar, a month going by in LUNAR_K-times-quick days (one every eight game days), starting a few nights short of
## full. Where it is and how much is lit follow from that date, so it still rises and sets and waxes like the moon
const LUNAR_K := 3.69
var moon_ph0 := 0.26                  # its phase at midnight starting day 0 (0 new .. 0.5 full)
var _moon: Dictionary = {}

func _moon_start() -> void:
	# a waxing gibbous moon the first evening, up in the east after dark
	moon_ph0 = 0.37 - (21.0 / 24.0) * LUNAR_K / 29.53

## the moon now: its phase from its own quick month, and where it is: where the sun was that much of a day ago (the moon
## falls behind the sun by its phase: new with the sun, full opposite it), so it rises, crosses and sets like the moon
func _moon_now() -> Dictionary:
	var ph := fposmod(moon_ph0 + (float(day_n) + tod / 24.0) * LUNAR_K / 29.53, 1.0)
	var a := Astronomy.compute(int(date0[0]), int(date0[1]), int(date0[2]), tod - ph * 24.84)
	return {"moon": a.sun, "phase": ph, "lit": (1.0 - cos(TAU * ph)) * 0.5, "sun": _astro.sun}

func setup(m) -> void:
	main = m
	inst = self
	_rng.randomize()
	_sky = main.env.sky.sky_material as ProceduralSkyMaterial
	# our own sky over the top of it: clouds that move, stars, a moon
	sky_sh = ShaderMaterial.new()
	sky_sh.shader = load("res://shaders/sky.gdshader")
	# 0.2.142: on the higher settings the clouds are worked out at half the screen's size, not a quarter (four times
	# the pixels, fewer steps each: sharper near clouds, about twice the cost)
	if (OS.get_environment("SKY_HALF") != "" or (Settings.has_method("get_v") and int(Settings.get_v("shadow_quality")) >= 3)) and OS.get_environment("SKY_QUARTER") == "":
		var hs := Shader.new()
		hs.code = sky_sh.shader.code.replace("use_quarter_res_pass", "use_half_res_pass").replace("AT_QUARTER_RES_PASS", "AT_HALF_RES_PASS").replace("QUARTER_RES_COLOR", "HALF_RES_COLOR")
		sky_sh.shader = hs
	# 0.2.129: the real sun, moon and stars (Astronomy, after Sky3D): the date starts as today's
	if OS.get_environment("ASTRO_OFF") == "":
		astro = true
		var dd := Time.get_date_dict_from_system()
		date0 = [int(dd.year), int(dd.month), int(dd.day)]
		sky_sh.set_shader_parameter("astro_on", 1.0)
		sky_sh.set_shader_parameter("milkyway", load("res://assets/sky/milkyway.jpg"))
		sky_sh.set_shader_parameter("moon_tex", load("res://assets/sky/moon.jpg"))
		sky_sh.set_shader_parameter("star_tex", load("res://assets/sky/stars.png"))
		_moon_start()
	var fn := FastNoiseLite.new()
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.fractal_octaves = 5
	fn.frequency = 0.006
	var nt := NoiseTexture2D.new()
	nt.width = 512
	nt.height = 512
	nt.seamless = true
	nt.noise = fn
	sky_sh.set_shader_parameter("noise", nt)
	# 0.2.95: the volumetric clouds' 3D noises: soft heaps for their shapes, and cells inverted for the billows on them
	var f3 := FastNoiseLite.new()
	f3.noise_type = FastNoiseLite.TYPE_PERLIN
	f3.fractal_octaves = 4
	f3.frequency = 0.045
	var s3 := NoiseTexture3D.new()
	s3.width = 64; s3.height = 64; s3.depth = 64
	s3.seamless = true
	s3.normalize = true
	s3.noise = f3
	var c3 := FastNoiseLite.new()
	c3.noise_type = FastNoiseLite.TYPE_CELLULAR
	c3.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	c3.fractal_octaves = 2
	c3.frequency = 0.12
	var d3 := NoiseTexture3D.new()
	d3.width = 32; d3.height = 32; d3.depth = 32
	d3.seamless = true
	d3.invert = true
	d3.normalize = true
	d3.noise = c3
	sky_sh.set_shader_parameter("shape3d", s3)
	sky_sh.set_shader_parameter("detail3d", d3)
	# 0.2.142: Nubis's noises (tools/sky/make_cloud_noise.py), when they're there
	if ResourceLoader.exists("res://assets/sky/cloud_shape.png") and OS.get_environment("NUBIS_OFF") == "":
		sky_sh.set_shader_parameter("shape3d", load("res://assets/sky/cloud_shape.png"))
		sky_sh.set_shader_parameter("detail3d", load("res://assets/sky/cloud_detail.png"))
		sky_sh.set_shader_parameter("nubis", 1.0)
	sky_sh.set_shader_parameter("wind_dir", Vector2(1.0, 0.35).normalized())
	main.env.sky.sky_material = sky_sh
	moon = DirectionalLight3D.new()
	moon.light_color = Color(0.62, 0.7, 0.95)
	moon.light_energy = 0.0
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 120.0
	moon.rotation_degrees = Vector3(-62, 150, 0)
	moon.visible = false
	main.add_child(moon)
	_make_rain()
	rain_snd = AudioStreamPlayer.new()
	rain_snd.stream = load("res://assets/audio/weather/rain.wav")
	rain_snd.volume_db = -80.0
	rain_snd.bus = "Master"
	add_child(rain_snd)
	thunder_snd = AudioStreamPlayer.new()
	add_child(thunder_snd)
	if OS.get_environment("TOD") != "":
		tod = float(OS.get_environment("TOD"))
	if OS.get_environment("WEATHER") != "":
		set_weather(OS.get_environment("WEATHER"), 900.0)
		cloud = _target_cloud()
		rain = _target_rain()
		fogd = _target_fog()
	# (tests: TOD_RATE slows the clock; MANUAL_WX="amount,fog" is the Forge's sliders)
	if OS.get_environment("MANUAL_WX") != "":
		var mw := OS.get_environment("MANUAL_WX").split(",")
		set_manual(float(mw[0]), float(mw[1]) if mw.size() > 1 else 0.0)
		vfog = m_fog

func _make_rain() -> void:
	rain_fx = GPUParticles3D.new()
	rain_fx.amount = 7000
	rain_fx.lifetime = 1.4
	rain_fx.preprocess = 1.4
	rain_fx.visibility_aabb = AABB(Vector3(-30, -30, -30), Vector3(60, 60, 60))
	rain_fx.local_coords = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(24, 1, 24)
	pm.direction = Vector3(0.08, -1, 0.04)
	pm.spread = 3.0
	pm.initial_velocity_min = 16.0
	pm.initial_velocity_max = 20.0
	pm.gravity = Vector3(0, -4, 0)
	rain_fx.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.018, 0.55)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.75, 0.8, 0.85, 0.32)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	mat.billboard_keep_scale = true
	q.material = mat
	rain_fx.draw_pass_1 = q
	rain_fx.emitting = false
	rain_fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	main.add_child(rain_fx)

func set_weather(w: String, secs: float) -> void:
	weather = w
	weather_left = secs

## The weather by hand, straight away (no easing in): amt 0 clear .. 1 storm, fog 0..1. It holds until natural_weather().
func set_manual(amt: float, fog: float) -> void:
	manual = true
	m_amt = clampf(amt, 0.0, 1.0)
	m_fog = clampf(fog, 0.0, 1.0)
	if m_amt > 0.85: weather = "storm"
	elif m_amt > 0.55: weather = "rain"
	elif m_amt > 0.25: weather = "cloudy"
	elif m_fog > 0.5: weather = "fog"
	else: weather = "clear"
	weather_left = 1e9
	cloud = _target_cloud(); rain = _target_rain(); fogd = _target_fog(); base_cloud = _base_cover()

func natural_weather() -> void:
	manual = false
	weather_left = 0.0

## 0.2.90: with storm cells (Storms) the weather here is the larger of the day's and the cells' over you, and a
## "storm" day is a building, cloudy one with the storm itself on its way as a cell
func _target_cloud() -> float:
	var st: float = Storms.inst.local_cloud if Storms.inst and Storms.inst.enabled else 0.0
	if manual: return maxf(_manual_cover(), st)
	return maxf(_base_cover(), st)

## 0.2.94: the cloud over the country round about, between the systems (the sky shader draws the systems' own cloud
## where they are)
func _base_cover() -> float:
	if manual: return _manual_cover()
	var base: float = {"clear": 0.05, "cloudy": 0.7, "rain": 0.9, "storm": 1.0, "fog": 0.1}.get(weather, 0.0)
	# 0.2.129: in the tropics the fair-weather cumulus builds through the late morning and afternoon (the sea breeze and
	# the heat off the land) and melts away toward evening: clear dawns, cloudy afternoons
	if WorldDef.tropic() and weather in ["clear", "fog"]:
		base += 0.22 * exp(-pow((tod - 14.5) / 3.2, 2.0))
	if Storms.inst and Storms.inst.enabled:
		if weather == "storm": base = 0.45
		elif weather == "rain": base = 0.55
	return base
## 0.2.94: the Forge's slider sets the sky between the systems: thin to broken cloud as it goes up; at rain and
## storm the cloud's broken (the showers and the storms are cells, Storms, with sky between them)
func _manual_cover() -> float:
	if m_amt <= 0.55: return lerpf(0.05, 0.55, m_amt / 0.55)
	return lerpf(0.5, 0.35, clampf((m_amt - 0.55) / 0.45, 0.0, 1.0))

func _target_rain() -> float:
	var st: float = Storms.inst.local_rain if Storms.inst and Storms.inst.enabled else 0.0
	if manual: return st if Storms.inst and Storms.inst.enabled else clampf((m_amt - 0.5) / 0.5, 0.0, 1.0)
	var base: float = {"rain": 0.55, "storm": 1.0}.get(weather, 0.0)
	if (weather == "storm" or weather == "rain") and Storms.inst and Storms.inst.enabled: base = 0.0    # (0.2.94: the cells' rain)
	return maxf(base, st)
## The fog right here: rain's haze, and (0.2.94) in the valley fog when you're down in it. The fog itself is out
## in the valleys now (ValleyFog), not everywhere at once
func _target_fog() -> float:
	var inside: float = ValleyFog.inst.cam_in * 0.85 if ValleyFog.inst and ValleyFog.inst.enabled else 0.0
	if manual: return maxf(inside, _target_rain() * 0.35)
	return maxf(inside, {"rain": 0.25, "storm": 0.35}.get(weather, 0.0))

## How much valley fog there is tonight: a foggy night builds it from the evening on; the Forge's fog slider sets it
func _target_vfog() -> float:
	if manual: return m_fog
	if weather != "fog": return 0.0
	# it forms through the evening and night, and the morning sun takes it (per place: ValleyFog)
	if tod >= 19.0: return clampf((tod - 19.0) / 6.0, 0.0, 1.0) * 0.75 + 0.25
	if tod < 12.0: return 1.0
	return 0.0

func clock() -> String:
	var h := int(tod)
	var mi := int((tod - h) * 60.0)
	return "%02d:%02d" % [h, mi]

func _next_weather() -> void:
	# 0.2.94: a clear still evening or night often turns foggy in the valleys by morning; it lasts till the sun's
	# burned it off (noon at the latest)
	var evening := tod > 19.0 or tod < 4.5
	if evening and (weather == "clear" or weather == "cloudy") and _rng.randf() < 0.45:
		set_weather("fog", 1e5)            # (till noon: the rule in _process_inner ends it)
		return
	var r := _rng.randf()
	var w := "clear"
	if r < 0.45: w = "clear"
	elif r < 0.7: w = "cloudy"
	elif r < 0.9: w = "rain"
	else: w = "storm"
	set_weather(w, _rng.randf_range(360, 1080))

func _process(dt: float) -> void:
	var _pt := Prof.t()
	_process_inner(dt)
	Prof.add("sky", _pt)

func _process_inner(dt: float) -> void:
	if main == null or main.sun == null:
		return
	var runs: bool = main.net == null or main.net.runs_world()
	if runs:
		# the clock: daylight hours pass slower than night ones
		var day := tod >= 6.0 and tod < 18.0
		if not frozen:
			tod += dt * (12.0 / DAY_S if day else 12.0 / NIGHT_S) * _rate
		if tod >= 24.0:
			tod -= 24.0
			day_n += 1
		weather_left -= dt
		if weather_left <= 0.0 and not manual:
			_next_weather()
		if weather == "fog" and tod > 12.0 and tod < 19.0 and not manual:
			set_weather("clear", _rng.randf_range(200, 500))
	# ease the weather in and out over a minute or so
	var k := clampf(dt / 50.0, 0.0, 1.0)
	cloud = lerpf(cloud, _target_cloud(), k)
	base_cloud = lerpf(base_cloud, _base_cover(), k)
	rain = lerpf(rain, _target_rain(), clampf(dt / 25.0, 0.0, 1.0))
	fogd = lerpf(fogd, _target_fog(), clampf(dt / 3.0, 0.0, 1.0) if ValleyFog.inst and ValleyFog.inst.cam_in > fogd else k)
	vfog = lerpf(vfog, _target_vfog(), clampf(dt / (4.0 if manual else 60.0), 0.0, 1.0))
	wet = clampf(wet + (rain * dt / 60.0 if rain > 0.1 else -dt / 400.0), 0.0, 1.0)
	if OS.get_environment("WET") != "": wet = float(OS.get_environment("WET"))        # (tests: the puddles)
	# 0.2.80: the trees, cane and big plants sway with the weather (foliage.gdshader's global veg_wind)
	var gst: float = Storms.inst.gust if Storms.inst else 0.0
	_wind = lerpf(_wind, 0.6 + cloud * 0.4 + rain * 1.4 + gst * 1.8, clampf(dt / (6.0 if gst > _wind - 0.6 else 20.0), 0.0, 1.0))
	RenderingServer.global_shader_parameter_set("veg_wind", _wind)
	RenderingServer.global_shader_parameter_set("ground_wet", wet)
	_apply_light(dt)
	_apply_rain(dt)
	_storm(dt)

## 0.2.142: the peaks a cap of cloud can sit on: the highest summits over CAP_MIN m, a kilometre or more apart, from
## the ground's heights (once the ground's in). [x, z, summit height, radius out to 150 m below the summit]
const CAP_MIN := 260.0
var _peaks_done := false
func _find_peaks() -> void:
	_peaks_done = true
	if main == null or main.get("terrain") == null or main.terrain.data == null: return
	var locs: Array = main.terrain.data.get_region_locations()
	if locs.is_empty(): return
	var rgn: float = float(main.terrain.region_size) * float(main.terrain.vertex_spacing)
	var lo := Vector2(1e9, 1e9); var hi := Vector2(-1e9, -1e9)
	for l: Vector2i in locs:
		lo = lo.min(Vector2(l) * rgn); hi = hi.max((Vector2(l) + Vector2.ONE) * rgn)
	var step := maxf(maxf(hi.x - lo.x, hi.y - lo.y) / 220.0, 60.0)
	var nx := int((hi.x - lo.x) / step); var nz := int((hi.y - lo.y) / step)
	var hs := PackedFloat32Array(); hs.resize(nx * nz)
	for j in nz:
		for i in nx:
			var h: float = main.terrain.data.get_height(Vector3(lo.x + (i + 0.5) * step, 0, lo.y + (j + 0.5) * step))
			hs[j * nx + i] = -1.0 if is_nan(h) else h
	var cand := []
	var w := int(ceil(600.0 / step))
	for j in range(w, nz - w):
		for i in range(w, nx - w):
			var h := hs[j * nx + i]
			if h < CAP_MIN: continue
			var top := true
			var near := 0
			for dj in range(-w, w + 1):
				for di in range(-w, w + 1):
					var o := hs[(j + dj) * nx + i + di]
					if o > h: top = false
					if o > h - 150.0: near += 1
			if top: cand.append([h, Vector2(lo.x + (i + 0.5) * step, lo.y + (j + 0.5) * step), sqrt(near * step * step / PI)])
	cand.sort_custom(func(a, b): return a[0] > b[0])
	var caps: Array[Vector4] = []
	for c in cand:
		var ok := true
		for k in caps:
			if Vector2(k.x, k.y).distance_to(c[1]) < 1100.0: ok = false
		if ok: caps.append(Vector4(c[1].x, c[1].y, c[0], clampf(c[2], 250.0, 900.0)))
		if caps.size() >= 6: break
	while caps.size() < 6: caps.append(Vector4(0, 0, 0, 0))
	if sky_sh: sky_sh.set_shader_parameter("caps", caps)
	print("SKY caps: ", caps.filter(func(v): return v.w > 0.0).map(func(v): return "(%d, %d) %d m r %d" % [v.x, v.y, v.z, v.w]))

func _apply_light(dt: float) -> void:
	# sun: rises in the east, crosses the northern sky (we're south of the tropic), sets in the west
	var u := (tod - 6.0) / 12.0 * PI
	var el := sin(u) * deg_to_rad(64.0)
	var az := deg_to_rad(90.0) - u                  # from north, clockwise: east 90 -> north 0 -> west -90
	var s := Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el))
	# 0.2.129: or where it really is, for the world's place and the date
	if astro:
		var dt0 := Time.get_unix_time_from_datetime_dict({"year": date0[0], "month": date0[1], "day": date0[2], "hour": 12}) + day_n * 86400
		var dd := Time.get_datetime_dict_from_unix_time(int(dt0))
		_astro = Astronomy.compute(int(dd.year), int(dd.month), int(dd.day), tod)
		s = _astro.sun
		_moon = _moon_now()
		moon_phase = _moon.phase
		moon_lit = _moon.lit
	var up := s.y                                    # below zero: down under the horizon
	var day_amt := clampf((up + 0.06) / 0.2, 0.0, 1.0)
	night = 1.0 - day_amt
	if up > -0.2:
		var dirv := -s
		if absf(dirv.y) > 0.99: dirv = Vector3(0.05, dirv.y, 0.05).normalized()
		main.sun.global_basis = Basis.looking_at(dirv, Vector3.UP)
	var low := clampf(1.0 - up / 0.35, 0.0, 1.0)     # near the horizon: warm, weak
	main.sun.light_energy = 1.35 * day_amt * (1.0 - 0.72 * cloud) * (1.0 - 0.45 * low * low) + _flash * 2.0
	main.sun.light_color = Color(1.0, 0.96, 0.9).lerp(Color(1.0, 0.62, 0.38), low * low * (1.0 - cloud))
	main.sun.visible = main.sun.light_energy > 0.01
	moon.visible = night > 0.05
	moon.light_energy = 0.32 * night * (1.0 - 0.55 * cloud)
	if astro and not _astro.is_empty():
		# the moonlight from where the moon is, as bright as its phase (none when it's down)
		var mv: Vector3 = _moon.moon
		var mup := clampf((mv.y + 0.02) / 0.15, 0.0, 1.0)
		_moon_up = mup
		# (0.2.142: brighter, so a moonlit night is one you can see across; still none with the moon down or new)
		moon.light_energy = 0.75 * night * (1.0 - 0.6 * cloud) * (0.05 + 0.95 * moon_lit) * mup
		moon.visible = moon.light_energy > 0.01
		if mv.y > -0.1:
			var md := -mv
			if absf(md.y) > 0.99: md = Vector3(0.05, md.y, 0.05).normalized()
			moon.global_basis = Basis.looking_at(md, Vector3.UP)
	# sky colours: day, dusk, night, and grey under cloud
	var top := Color(0.13, 0.36, 0.78)
	var hor := Color(0.62, 0.76, 0.9)
	var dusk_t := low * day_amt * (1.0 - cloud)
	top = top.lerp(Color(0.16, 0.22, 0.48), dusk_t)
	hor = hor.lerp(Color(0.98, 0.6, 0.36), dusk_t)
	top = top.lerp(Color(0.42, 0.45, 0.5), cloud * 0.85)
	hor = hor.lerp(Color(0.6, 0.62, 0.64), cloud * 0.85)
	# (0.2.142: under a bright moon the night sky's a deep blue, not black)
	var ml := moon_lit * _moon_up * (1.0 - cloud * 0.6)
	top = top.lerp(Color(0.025, 0.035, 0.08).lerp(Color(0.05, 0.08, 0.17), ml), night)
	hor = hor.lerp(Color(0.08, 0.1, 0.16).lerp(Color(0.13, 0.17, 0.26), ml), night)
	if _flash > 0.0:
		top = top.lerp(Color(0.7, 0.72, 0.85), _flash)
		hor = hor.lerp(Color(0.8, 0.82, 0.9), _flash)
	_sky.sky_top_color = top
	_sky.sky_horizon_color = hor
	_sky.ground_horizon_color = hor
	_sky.ground_bottom_color = Color(0.16, 0.2, 0.15).lerp(Color(0.02, 0.02, 0.02), night)
	_sky.sun_curve = 0.08
	if sky_sh:
		sky_sh.set_shader_parameter("top", top)
		sky_sh.set_shader_parameter("horizon", hor)
		sky_sh.set_shader_parameter("ground", Color(0.16, 0.2, 0.15).lerp(Color(0.02, 0.02, 0.02), night))
		sky_sh.set_shader_parameter("night", night)
		sky_sh.set_shader_parameter("dusk", clampf(low * day_amt, 0.0, 1.0) * (1.0 - cloud * 0.8))
		sky_sh.set_shader_parameter("cover", clampf(maxf(base_cloud, 0.16), 0.0, 1.0))
		sky_sh.set_shader_parameter("cover_here", clampf(maxf(cloud, 0.16) + fogd * 0.2, 0.0, 1.0))
		sky_sh.set_shader_parameter("wind", 1.0 + rain * 1.5)
		# 0.2.142: the caps on the peaks: thicker of a morning and an evening, when it's cloudy and humid, gone in a
		# dry clear afternoon
		if not _peaks_done and main.get("terrain") != null: _find_peaks()
		var me := maxf(1.0 - absf(tod - 7.0) / 3.5, 1.0 - absf(tod - 19.5) / 4.0)
		var ck := clampf(0.12 + 0.55 * cloud + 0.4 * maxf(me, 0.0) + 0.35 * rain + 0.25 * night - 0.25 * (1.0 - cloud) * clampf(1.0 - absf(tod - 14.0) / 3.0, 0.0, 1.0), 0.0, 1.0)
		if OS.get_environment("CAP_K") != "": ck = float(OS.get_environment("CAP_K"))
		sky_sh.set_shader_parameter("cap_k", ck)
		var storming := false
		var cx = sky_sh.get_shader_parameter("cellx")
		if cx is Array:
			for c in cx:
				if c is Vector4 and (c as Vector4).x > 0.02: storming = true
		sky_sh.set_shader_parameter("top_now", 11500.0 if storming else 1500.0 + 700.0 + 1600.0 * clampf(maxf(base_cloud, cloud), 0.16, 1.0) + 500.0)
		# the clouds drift with the wind (the same way as the storms: Storms.WIND)
		_drift += Vector2(1.0, 0.35).normalized() * (6.0 + rain * 8.0) * dt
		sky_sh.set_shader_parameter("drift", -_drift)
		var cc := Color(1.0, 1.0, 1.0).lerp(Color(0.5, 0.52, 0.56), cloud * 0.9).lerp(Color(1.0, 0.7, 0.5), dusk_t * 0.6)
		sky_sh.set_shader_parameter("cloud_col", cc.lerp(Color(0.06, 0.07, 0.1), night) + Color(_flash, _flash, _flash) * 0.6)
		sky_sh.set_shader_parameter("sun_col", main.sun.light_color)
		sky_sh.set_shader_parameter("moon_dir", moon.global_basis.z)
		if astro and not _astro.is_empty():
			sky_sh.set_shader_parameter("moon_dir", _moon.moon)
			sky_sh.set_shader_parameter("sun_w", _moon.sun)
			var vc := get_viewport().get_camera_3d() if is_inside_tree() else null
			if vc: sky_sh.set_shader_parameter("px_ang", 2.0 * tan(deg_to_rad(vc.fov) * 0.5) / maxf(get_viewport().get_visible_rect().size.y, 1.0))
			sky_sh.set_shader_parameter("moon_lit", moon_lit)
			sky_sh.set_shader_parameter("sky_eq", Astronomy.sky_to_equatorial(float(_astro.lst), float(_astro.lat)))
	var env: Environment = main.env
	env.ambient_light_energy = lerpf(1.0, 0.34 + 0.22 * moon_lit * _moon_up, night) * (1.0 - 0.15 * cloud) + _flash * 1.5
	# 0.2.89: smoke and dust puffs are lit by hand: the sun, and the sky's light
	var amb := hor.lerp(top, 0.4) * lerpf(0.95, 0.25, night)
	PuffFX.light(main.sun.global_basis.z, main.sun.light_color * minf(main.sun.light_energy, 1.3), amb)
	env.ambient_light_color = Color(0.58, 0.6, 0.58).lerp(Color(0.32, 0.36, 0.5), night)
	env.fog_light_color = hor
	# fog: valley fog closes right in; rain hazes the distance
	var vd := float(Settings.get_v("view_distance")) if Settings.has_method("get_v") else 26000.0
	var far_end := maxf(vd * 2.2, 30000.0)
	env.fog_depth_begin = lerpf(1500.0, 20.0, fogd)
	env.fog_depth_end = lerpf(far_end, 420.0, pow(fogd, 0.6))
	env.volumetric_fog_density = lerpf(0.0035, 0.03, fogd)

func _apply_rain(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	# under a roof? (no rain falls in here, and it's quieter)
	_indoor_t -= dt
	if _indoor_t <= 0.0:
		_indoor_t = 0.3
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, cam.global_position + Vector3.UP * 25.0, 1)
		_indoor = not main.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
	var amt := rain * (0.0 if _indoor else 1.0)
	rain_fx.emitting = amt > 0.03
	rain_fx.amount_ratio = clampf(amt, 0.05, 1.0)
	rain_fx.global_position = cam.global_position + Vector3(0, 14, 0) + (-cam.global_basis.z) * 8.0
	var want_db := -80.0 if rain < 0.03 else linear_to_db(rain) - (12.0 if _indoor else 2.0)
	rain_snd.volume_db = lerpf(rain_snd.volume_db, want_db, clampf(dt * 2.0, 0.0, 1.0))
	if rain > 0.03 and not rain_snd.playing:
		rain_snd.play()
	elif rain <= 0.03 and rain_snd.playing and rain_snd.volume_db < -60.0:
		rain_snd.stop()

func _storm(dt: float) -> void:
	_flash = maxf(_flash - dt * 6.0, 0.0)
	for th in _thunder:
		th[0] -= dt
		if th[0] <= 0.0:
			thunder_snd.stream = th[1]
			thunder_snd.volume_db = -2.0 - _rng.randf() * 6.0
			thunder_snd.play()
	_thunder = _thunder.filter(func(t): return t[0] > 0.0)
	if weather != "storm" or rain < 0.5:
		return
	if Storms.inst and Storms.inst.enabled: return        # 0.2.90: the cells make their own (where they strike)
	_next_strike -= dt
	if _next_strike <= 0.0:
		_next_strike = _rng.randf_range(6.0, 22.0)
		_flash = 1.0
		get_tree().create_timer(0.12).timeout.connect(func(): _flash = 0.8)
		_thunder.append([_rng.randf_range(0.4, 4.0), load("res://assets/audio/weather/thunder%d.wav" % (_rng.randi() % 3))])

## For the LAN host to send round, and joiners to take
func state() -> Array:
	return [tod, weather, weather_left]

func take_state(st: Array) -> void:
	if st.size() < 3: return
	if absf(float(st[0]) - tod) > 0.05: tod = float(st[0])
	weather = str(st[1])
	weather_left = float(st[2])
