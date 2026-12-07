class_name HeatHaze
extends CanvasLayer
## 0.2.128: the heat shimmer over hot ground (shaders/heat_haze.gdshader): strongest in the still, clear middle of a
## hot day over the open and the sealed roads, a little over the sea's far edge; none in rain, cloud, at night, or
## looking up. The setting "heat_haze" (Esc > Graphics) turns it off; HEAT_HAZE_OFF too.

var main
var rect: ColorRect
var mat: ShaderMaterial
var _k := 0.0
static var inst: HeatHaze

func setup(m) -> void:
	main = m
	inst = self
	layer = -20                 # under every bit of the HUD
	rect = ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/heat_haze.gdshader")
	var nt := NoiseTexture2D.new()
	nt.width = 256; nt.height = 256; nt.seamless = true; nt.generate_mipmaps = true
	var fn := FastNoiseLite.new(); fn.frequency = 0.03; fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nt.noise = fn
	nt.in_3d_space = false
	mat.set_shader_parameter("noise_tex", nt)
	rect.material = mat
	add_child(rect)
	rect.visible = false

func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	var on: bool = cam != null and bool(Settings.get_v("heat_haze")) and OS.get_environment("HEAT_HAZE_OFF") == ""
	var want := 0.0
	if on:
		var sky = SkyCycle.inst
		var tod: float = sky.tod if sky else 12.0
		var hot := exp(-pow((tod - 13.3) / 2.6, 2.0))
		var clear := clampf(1.0 - (sky.cloud if sky else 0.0) * 1.3, 0.0, 1.0)
		var dry := clampf(1.0 - (sky.rain if sky else 0.0) * 3.0 - (sky.wet if sky else 0.0), 0.0, 1.0)
		var wind: float = float(sky.get("_wind")) if sky and sky.get("_wind") != null else 0.8
		var still := clampf(1.4 - wind * 0.5, 0.3, 1.0)
		var inside := 0.0 if sky and sky._indoor else 1.0
		want = hot * clear * dry * still * inside * (1.0 if WorldDef.tropic() else 0.8)
		# where the horizon is on the screen: a point far ahead at eye height
		var f := -cam.global_transform.basis.z
		f.y = 0.0
		if f.length() > 0.01:
			var far := cam.global_position + f.normalized() * 4000.0
			if not cam.is_position_behind(far):
				var sp := cam.unproject_position(far)
				var vs := get_viewport().get_visible_rect().size
				mat.set_shader_parameter("horizon", sp.y / vs.y)
			else:
				want = 0.0
		# looking steeply down or up, no horizon in view
		var pitch := asin(clampf(-cam.global_transform.basis.z.y, -1.0, 1.0))
		want *= 1.0 - smoothstep(0.35, 0.6, absf(pitch))
	_k = move_toward(_k, want, dt * 0.2)
	mat.set_shader_parameter("strength", _k)
	rect.visible = _k > 0.01
