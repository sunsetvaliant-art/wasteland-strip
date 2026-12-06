class_name OceanFFT extends Node
## 0.2.121: the open sea's waves from an ocean-wave spectrum (JONSWAP) turned into a height field by an FFT on the
## GPU, three cascades (a 330 m swell, 97 m wind sea, 23 m chop), from GodotOceanWaves (2Retr0, MIT; the
## ManickYoj fork) in scripts/world/fft. It only makes the maps: shaders/ocean.gdshader reads them for the open water
## (our own shoaling surf still takes over in the shallows, and the beach run-up is ours). Forward+ (and Mobile)
## only: compute shaders. On Compatibility the old six Gerstner swells stay.
## The biggest cascade's heights are read back to the CPU (a frame or two late, never stalling) so swimming and
## floating things ride the same waves: Ocean.height() asks sample().

const MAP := 256                  # per cascade: 256 is light on a 1650; the look's in the spectrum, not the size
const UPDATES := 30.0             # wave sim steps a second
const TILES := [330.0, 97.0, 23.0]
const DISP := [1.0, 0.75, 0.45]
const NORM := [1.0, 0.8, 0.6]
const WIND := [13.0, 10.0, 7.0]

var gen: WaveGenerator
var params: Array[WaveCascadeParameters] = []
var disp_tex := Texture2DArrayRD.new()
var nrm_tex := Texture2DArrayRD.new()
var scales := PackedVector4Array()
var _t := 0.0
var _next := 0.0
var _rb_t := 0.0
var _img: Image
var _busy := false
## Whether the maps have waves in them yet. If they're still flat 4 s in (a driver that won't run the compute
## shaders properly), it says so and the sea goes back to the Gerstner swells (Ocean._fft_failed)
var ok := false
var _age := 0.0
signal failed

static func can() -> bool:
	return RenderingServer.get_rendering_device() != null and not OS.has_feature("headless") and DisplayServer.get_name() != "headless"

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	for i in TILES.size():
		var p := WaveCascadeParameters.new()
		p.tile_length = Vector2(TILES[i], TILES[i])
		p.displacement_scale = DISP[i]
		p.normal_scale = NORM[i]
		p.wind_speed = WIND[i]
		p.wind_direction = 35.0 + i * 12.0
		p.fetch_length = 300.0
		p.swell = 0.85 if i == 0 else 0.5
		p.spread = 0.35 if i == 0 else 0.55
		p.whitecap = 0.95
		p.foam_amount = 3.5
		p.spectrum_seed = Vector2i(rng.randi_range(-10000, 10000), rng.randi_range(-10000, 10000))
		p.time = 120.0 + PI * i
		params.append(p)
		scales.append(Vector4(1.0 / TILES[i], 1.0 / TILES[i], DISP[i], NORM[i]))
	gen = WaveGenerator.new()
	gen.map_size = MAP
	gen.init_gpu(maxi(2, params.size()))
	add_child(gen)
	disp_tex.texture_rd_rid = gen.descriptors[&"displacement_map"].rid
	nrm_tex.texture_rd_rid = gen.descriptors[&"normal_map"].rid

## Hand the maps to the sea's material
var _mat: ShaderMaterial
func bind(mat: ShaderMaterial) -> void:
	_mat = mat                     # (switched on once there are waves in the maps)
	mat.set_shader_parameter("fft_disp", disp_tex)
	mat.set_shader_parameter("fft_nrm", nrm_tex)
	mat.set_shader_parameter("fft_scales", scales)

func _process(dt: float) -> void:
	_age += dt
	if not ok and _age > 4.0:
		print("OCEAN fft: the wave maps stayed flat: back to the Gerstner swells")
		failed.emit()
		set_process(false)
		return
	_t += dt
	if _t >= _next:
		var step := 1.0 / UPDATES + (_t - _next)
		_next = _t + 1.0 / UPDATES
		gen.update(minf(step, 0.1), params)
	# the swell's heights back to the CPU, ten times a second, without waiting on the GPU
	_rb_t -= dt
	if _rb_t <= 0.0 and not _busy:
		_rb_t = 0.1
		var rd := RenderingServer.get_rendering_device()
		var rid: RID = gen.descriptors[&"displacement_map"].rid
		if rd and rid.is_valid():
			_busy = true
			rd.texture_get_data_async(rid, 0, _got)

func _got(data: PackedByteArray) -> void:
	_busy = false
	var n := MAP * MAP * 8
	if data.size() < n: return
	if _img == null: _img = Image.create_from_data(MAP, MAP, false, Image.FORMAT_RGBAH, data.slice(0, n))
	else: _img.set_data(MAP, MAP, false, Image.FORMAT_RGBAH, data.slice(0, n))
	if not ok:
		var hi := 0.0
		for y in range(0, MAP, 16):
			for x in range(0, MAP, 16): hi = maxf(hi, absf(_img.get_pixel(x, y).g))
		if hi > 0.01:
			ok = true
			if _mat: _mat.set_shader_parameter("fft_on", true)
			print("OCEAN fft running: swell cascade up to %.2f m" % hi)

## The swell cascade's displacement under (x, z) (m; times the cascade's scale), or zero until the first read-back
func sample(x: float, z: float) -> Vector3:
	if _img == null or not ok: return Vector3.ZERO
	var u := fposmod(x / float(TILES[0]), 1.0) * MAP - 0.5
	var v := fposmod(z / float(TILES[0]), 1.0) * MAP - 0.5
	var x0 := int(floorf(u)); var y0 := int(floorf(v))
	var fx := u - x0; var fy := v - y0
	var c00 := _img.get_pixel(posmod(x0, MAP), posmod(y0, MAP))
	var c10 := _img.get_pixel(posmod(x0 + 1, MAP), posmod(y0, MAP))
	var c01 := _img.get_pixel(posmod(x0, MAP), posmod(y0 + 1, MAP))
	var c11 := _img.get_pixel(posmod(x0 + 1, MAP), posmod(y0 + 1, MAP))
	var c := c00.lerp(c10, fx).lerp(c01.lerp(c11, fx), fy)
	return Vector3(c.r, c.g, c.b) * float(DISP[0])
