class_name PuffFX
extends RefCounted
## 0.2.89: soft, lit smoke and dust puffs (shaders/puff.gdshader) for diesel soot, the dust cloud off loose ground
## and the clods and spray off a spinning tyre. One material per kind, shared; SkyCycle hands them the sun and sky
## light each frame so a dust cloud's bright on its sunny side at noon and dull grey at dusk.

static var _mats := {}
static var _noise: NoiseTexture2D

const KINDS := {
	# lit: how much it takes the sun; soft: metres of fade into the ground; clumpy: soft blob .. cauliflower
	"soot": {"lit": 0.18, "soft": 0.5, "clumpy": 0.65},
	"dust": {"lit": 1.0, "soft": 1.2, "clumpy": 0.45},
	"spray": {"lit": 1.0, "soft": 0.15, "clumpy": 0.9},
}

static func mat(kind: String) -> ShaderMaterial:
	if _mats.has(kind): return _mats[kind]
	if _noise == null:
		var fn := FastNoiseLite.new()
		fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		fn.fractal_octaves = 4
		fn.frequency = 0.012
		_noise = NoiseTexture2D.new()
		_noise.width = 256; _noise.height = 256
		_noise.seamless = true
		_noise.generate_mipmaps = true
		_noise.noise = fn
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/puff.gdshader")
	m.set_shader_parameter("noise", _noise)
	var k: Dictionary = KINDS.get(kind, KINDS.dust)
	for p in k: m.set_shader_parameter(p, k[p])
	_mats[kind] = m
	return m

## SkyCycle: where the sun is and what colour the light is (and the sky's)
static func light(sun_dir: Vector3, sun_col: Color, amb: Color) -> void:
	for k in _mats:
		var m: ShaderMaterial = _mats[k]
		m.set_shader_parameter("sun_dir", sun_dir)
		m.set_shader_parameter("sun_col", sun_col)
		m.set_shader_parameter("amb_col", amb)

## A particle system of puffs: quads with the shared material, random turn and random lump per particle
static func make(kind: String, amount: int, life: float, size: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.emitting = false
	var qm := QuadMesh.new()
	qm.size = Vector2(size, size)
	qm.material = mat(kind)
	p.mesh = qm
	p.angle_min = -180.0; p.angle_max = 180.0
	p.angular_velocity_min = -25.0; p.angular_velocity_max = 25.0
	p.anim_offset_min = 0.0; p.anim_offset_max = 1.0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p
