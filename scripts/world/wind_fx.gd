class_name WindFX
extends Node3D
## 0.2.128: what the wind carries round you: dust motes drifting through the light in the open and in town, leaves
## torn off and tumbling under the trees (more in the gusts), sand skimming low over the beach in a strong wind.
## GPU particles in a box that follows the camera, blown along the clouds' steering wind (sky_cycle.gd), as many as
## the weather and the place call for (Ambience's habitat: canopy, open, town, beach). Our own (the Vefects pack's
## licence doesn't allow it in a public repository); off with WIND_FX_OFF.

var main
var dust: GPUParticles3D
var leaves: GPUParticles3D
var sand: GPUParticles3D
var _t := 0.0
var _rate := {"dust": 0.0, "leaves": 0.0, "sand": 0.0}
static var inst: WindFX

func setup(m) -> void:
	main = m
	inst = self
	dust = _make(220, 9.0, Vector3(16, 5, 16), _dot_tex(), Vector2(0.035, 0.035), 0.55, false)
	leaves = _make(70, 7.0, Vector3(14, 6, 14), _leaf_tex(), Vector2(0.09, 0.07), 1.0, true)
	sand = _make(260, 2.2, Vector3(12, 0.25, 12), _streak_tex(), Vector2(0.45, 0.04), 0.6, false)
	(sand.process_material as ParticleProcessMaterial).gravity = Vector3(0, -0.2, 0)
	(leaves.process_material as ParticleProcessMaterial).gravity = Vector3(0, -0.9, 0)

func _make(n: int, life: float, box: Vector3, tex: Texture2D, size: Vector2, alpha: float, tumble: bool) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = n
	p.lifetime = life
	p.preprocess = life
	p.local_coords = false
	p.visibility_aabb = AABB(-box * 2.5, box * 5.0)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = box
	pm.direction = Vector3(1, 0, 0)
	pm.spread = 25.0
	pm.initial_velocity_min = 1.0
	pm.initial_velocity_max = 3.0
	pm.gravity = Vector3.ZERO
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 1.6 if tumble else 0.8
	pm.turbulence_noise_scale = 6.0
	pm.turbulence_influence_min = 0.05
	pm.turbulence_influence_max = 0.2
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	if tumble:
		pm.angular_velocity_min = -260.0
		pm.angular_velocity_max = 260.0
		pm.angle_min = 0.0
		pm.angle_max = 360.0
		pm.color_initial_ramp = _leaf_cols()
	# fade in and out over their lives
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0)); fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.15, Color(1, 1, 1, 1)); fade.add_point(0.8, Color(1, 1, 1, 1))
	var ft := GradientTexture1D.new(); ft.gradient = fade
	pm.color_ramp = ft
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = size
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = tex
	m.albedo_color = Color(1, 1, 1, alpha)
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL if tumble else BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = m
	p.draw_pass_1 = q
	p.emitting = false
	add_child(p)
	return p

func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var c := cam.global_position
	dust.global_position = c
	leaves.global_position = c + Vector3(0, 1.5, 0)
	var g: float = main.height_at(c.x, c.z) if main.has_method("height_at") else c.y - 1.6
	sand.global_position = Vector3(c.x, g + 0.15, c.z)
	_t -= dt
	if _t > 0.0: return
	_t = 0.5
	var sky = SkyCycle.inst
	var wind: float = float(sky.get("_wind")) if sky and sky.get("_wind") != null else 0.8
	var rain: float = sky.rain if sky else 0.0
	var night: float = sky.night if sky else 0.0
	var inside: bool = sky != null and sky._indoor
	var hab: Dictionary = Ambience.inst.hab if Ambience.inst and not Ambience.inst.hab.is_empty() else {"canopy": 0.3, "open": 0.5, "town": 0.0, "beach": 0.0}
	var dry := clampf(1.0 - rain * 2.0 - (sky.wet if sky else 0.0) * 0.8, 0.0, 1.0)
	_rate.dust = 0.0 if inside else clampf(0.35 + wind * 0.35, 0.0, 1.0) * clampf(float(hab.open) + float(hab.town) * 0.8 + float(hab.beach), 0.15, 1.0) * dry * (1.0 - night * 0.6)
	_rate.leaves = 0.0 if inside else clampf((wind - 0.5) * 0.8, 0.0, 1.0) * clampf(float(hab.canopy) * 1.5, 0.0, 1.0) * clampf(1.0 - rain, 0.3, 1.0)
	_rate.sand = 0.0 if inside else clampf((wind - 1.0) * 0.9, 0.0, 1.0) * clampf(float(hab.beach) * 2.0, 0.0, 1.0) * dry
	var wd3 := Vector3(1.0, 0.0, 0.35).normalized()
	var spd := 1.0 + wind * 2.2
	for k in [["dust", dust, 0.5], ["leaves", leaves, 1.0], ["sand", sand, 2.0]]:
		var p: GPUParticles3D = k[1]
		var r: float = _rate[k[0]]
		p.amount_ratio = clampf(r, 0.0, 1.0)
		p.emitting = r > 0.03
		var pm := p.process_material as ParticleProcessMaterial
		pm.direction = wd3
		pm.initial_velocity_min = spd * 0.6 * k[2]
		pm.initial_velocity_max = spd * 1.2 * k[2]
		# (the box sits upwind, so what's blown through has come from somewhere)
		p.position = Vector3.ZERO

# ---------------------------------------------------------------- the sprites (made here: tiny)
func _dot_tex() -> Texture2D:
	var im := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			var d := Vector2(x - 7.5, y - 7.5).length() / 7.5
			im.set_pixel(x, y, Color(1.0, 0.97, 0.9, clampf(1.0 - d, 0.0, 1.0) ** 2))
	return ImageTexture.create_from_image(im)

func _streak_tex() -> Texture2D:
	var im := Image.create_empty(64, 8, false, Image.FORMAT_RGBA8)
	for y in 8:
		for x in 64:
			var a := sin(PI * x / 63.0) * clampf(1.0 - absf(y - 3.5) / 3.5, 0.0, 1.0)
			im.set_pixel(x, y, Color(0.93, 0.86, 0.7, a * 0.8))
	return ImageTexture.create_from_image(im)

func _leaf_tex() -> Texture2D:
	var im := Image.create_empty(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			# a gum leaf: long, thin, pointed, a midrib
			var u := (x - 15.5) / 15.5; var v := (y - 15.5) / 15.5
			var w := 0.32 * (1.0 - u * u)
			var a := clampf((w - absf(v)) * 12.0, 0.0, 1.0)
			var rib := 1.0 - 0.25 * clampf(1.0 - absf(v) * 25.0, 0.0, 1.0)
			im.set_pixel(x, y, Color(rib, rib, rib, a))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

func _leaf_cols() -> GradientTexture1D:
	var g := Gradient.new()
	g.set_color(0, Color(0.45, 0.5, 0.3)); g.set_color(1, Color(0.62, 0.45, 0.25))
	g.add_point(0.5, Color(0.55, 0.52, 0.32))
	var t := GradientTexture1D.new(); t.gradient = g
	return t
