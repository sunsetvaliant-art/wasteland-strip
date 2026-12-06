class_name ValleyFog
extends Node3D
## 0.2.94: valley fog. After a clear, still night the valleys fill with fog: the Tweed's floodplain and its side
## valleys, the creek flats, up to a level (deeper where the hills round about are higher: more cold air drains in),
## the hills and ridges standing out of it. It builds through the night, and next morning the sun burns it off, but
## only where the sun gets to it: the slopes facing the sun first, the valley floors in the shadow of the eastern
## ridges last; it thins from the top down. Drawn by shaders/valley_fog.gdshader, a layer marched through along every
## line of sight. Inside it you see 50-60 m (SkyCycle closes the near fog in too).
## SkyCycle.vfog is how much fog there is tonight (its weather "fog": a foggy night and morning; the Forge's fog
## slider). Env VFOG_OFF=1.

static var inst: ValleyFog
var main
var _mi: MeshInstance3D
var _mat: ShaderMaterial
var _img: Image
var _rect := Vector4(-10240.0, -20480.0, 35840.0, 35840.0)
var cam_in := 0.0                  # how far in it the camera is (0 out .. 1 deep in the thick of it)
var enabled := true

func setup(m) -> void:
	main = m
	inst = self
	enabled = OS.get_environment("VFOG_OFF") == ""
	var vfp := WorldDef.file("res://assets/world/valley_fog.png")
	var tex: Texture2D = load(vfp) if ResourceLoader.exists(vfp) else null
	if tex == null:
		enabled = false
		return
	_img = tex.get_image()
	if _img and _img.is_compressed(): _img.decompress()
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/valley_fog.gdshader")
	_mat.render_priority = 120             # over the water and the smoke
	_mat.set_shader_parameter("fogmap", tex)
	var sn = SkyCycle.inst.sky_sh.get_shader_parameter("noise") if SkyCycle.inst and SkyCycle.inst.sky_sh else null
	_mat.set_shader_parameter("noise", sn if sn is Texture2D else _noise())
	_mat.set_shader_parameter("rect", _rect)
	_mi = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2.0, 2.0)
	_mi.mesh = q
	_mi.material_override = _mat
	_mi.custom_aabb = AABB(Vector3(-1e6, -1e6, -1e6), Vector3(2e6, 2e6, 2e6))
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mi.visible = false
	add_child(_mi)

func _noise() -> Texture2D:
	var nt := NoiseTexture2D.new()
	var fn := FastNoiseLite.new()
	fn.frequency = 0.012
	fn.fractal_octaves = 4
	nt.noise = fn
	nt.seamless = true
	nt.width = 256; nt.height = 256
	return nt

## The fog's state here (as the shader works it out): [top, floor, thickness 0..1]
func at(x: float, z: float) -> Vector3:
	if _img == null: return Vector3(-1e4, 0, 0)
	var u := (x - _rect.x) / _rect.z
	var v := (z - _rect.y) / _rect.w
	if u < 0.0 or v < 0.0 or u >= 1.0 or v >= 1.0: return Vector3(-1e4, 0, 0)
	var c := _img.get_pixel(int(u * _img.get_width()), int(v * _img.get_height()))
	var sky: SkyCycle = SkyCycle.inst
	var amount: float = sky.vfog if sky else 0.0
	var tod: float = sky.tod if sky else 12.0
	var hold := 1.0 if sky and (sky.frozen or (sky.manual and sky.m_fog > 0.01)) else 0.0      # (0.2.101: the Forge's fog stays)
	var flo := c.b * 510.0
	var top := flo + (c.r * 510.0 - flo) * amount
	var ts := c.g * 6.5 + 5.5
	var burn := (1.0 - hold) * clampf((tod - ts - 0.2) / 2.2, 0.0, 1.0) * (1.0 if tod >= 4.0 else 0.0)
	top = lerpf(top, flo - 2.0, burn)
	return Vector3(top, flo, c.a * pow(1.0 - burn, 0.6))

var _top_t := 0.0
var _y_top := 420.0

func _process(_dt: float) -> void:
	if not enabled or main == null: return
	var sky: SkyCycle = SkyCycle.inst
	var amount: float = sky.vfog if sky else 0.0
	_mi.visible = amount > 0.01
	var cam := get_viewport().get_camera_3d()
	cam_in = 0.0
	if not _mi.visible or cam == null: return
	var p := cam.global_position
	var f := at(p.x, p.z)
	cam_in = clampf((f.x - p.y) / 8.0, 0.0, 1.0) * f.z
	# the highest the fog's top gets round about: the march only works the slab under that (a tighter slab, finer steps)
	_top_t -= _dt
	if _top_t <= 0.0:
		_top_t = 0.5
		var hi := -1e4
		for j in range(-10, 11):
			for i in range(-10, 11):
				var q := at(p.x + i * 900.0, p.z + j * 900.0)
				if q.z > 0.01: hi = maxf(hi, q.x)
		_y_top = hi + 30.0
		_mat.set_shader_parameter("y_top", _y_top)
	if _y_top < -1000.0: _mi.visible = false
	_mat.set_shader_parameter("amount", amount)
	_mat.set_shader_parameter("tod", sky.tod)
	# 0.2.101: fog set in the Forge stays put whatever the hour (at 5 pm the sun had burnt it all off: bug 220018)
	_mat.set_shader_parameter("hold", 1.0 if sky.frozen or (sky.manual and sky.m_fog > 0.01) else 0.0)
	if main.sun:
		_mat.set_shader_parameter("sun_dir", main.sun.global_basis.z)
		_mat.set_shader_parameter("sun_col", main.sun.light_color * minf(main.sun.light_energy, 1.4))
	var env: Environment = main.env
	if env:
		var a := env.ambient_light_color * env.ambient_light_energy
		_mat.set_shader_parameter("amb_col", env.fog_light_color.lerp(a, 0.4) * (0.55 + 0.45 * (1.0 - sky.night)))
