class_name FarCanopy
extends RefCounted
## 0.2.102: the forest from a long way off. Trees are only drawn out to the plants' tree range; past it the hills were
## bare brown forest floor. Here the terrain's shader paints the canopy itself on the ground the plant map says is
## forest, fading in where the trees fade out: crowns in clumps of greens (darker in the gullies, lighter on the ridges
## and in the sun), so a range of rainforest reads as rainforest to the skyline. Island world only (its plant map).

const UNIFORMS := """
uniform sampler2D _fc_mask : filter_linear, repeat_disable;
uniform sampler2D _fc_noise : filter_linear_mipmap, repeat_enable;
uniform vec4 _fc_rect = vec4(0.0);
uniform vec2 _fc_range = vec2(500.0, 700.0);
uniform bool _fc_on = false;
"""
const BLOCK := """
	if (_fc_on) {
		vec2 fcuv = (v_vertex.xz - _fc_rect.xy) / _fc_rect.zw;
		if (fcuv.x > 0.0 && fcuv.y > 0.0 && fcuv.x < 1.0 && fcuv.y < 1.0) {
			float fcd = length(VERTEX);
			float fcc = texture(_fc_mask, fcuv).r;
			float fcf = fcc * smoothstep(_fc_range.x, _fc_range.y, fcd);
			if (fcf > 0.001) {
				float n1 = texture(_fc_noise, v_vertex.xz / 37.0).r;
				float n2 = texture(_fc_noise, v_vertex.xz / 11.0 + 0.37).r;
				float n3 = texture(_fc_noise, v_vertex.xz / 160.0 + 0.71).r;
				// crowns: blotches of light and dark greens, some paler, the odd flowering or yellowing one
				vec3 dark = vec3(0.075, 0.13, 0.055);
				vec3 lite = vec3(0.21, 0.31, 0.12);
				vec3 cc = mix(dark, lite, smoothstep(0.3, 0.75, n1 * 0.6 + n2 * 0.4));
				cc = mix(cc, vec3(0.27, 0.32, 0.15), smoothstep(0.72, 0.9, n3) * 0.5);
				cc *= 0.8 + 0.4 * n2;
				ALBEDO = mix(ALBEDO, cc, fcf * 0.94);
				ROUGHNESS = mix(ROUGHNESS, 0.85, fcf);
				NORMAL_MAP = mix(NORMAL_MAP, normalize(vec3(n2 - 0.5, n1 - 0.5, 1.0) * vec3(0.6, 0.6, 1.0)) * 0.5 + 0.5, fcf * 0.7);
			}
		}
	}
"""
static var _held: Array = []

static func apply(main, mat: Terrain3DMaterial) -> bool:
	if not WorldDef.tropic() or OS.get_environment("FARCANOPY_OFF") != "": return false
	if main.veg == null or main.veg.mask == null: return false
	mat.shader_override_enabled = true
	var base: Shader = mat.shader_override
	if base == null or base.code == "": return false
	var code := base.code
	if not code.contains("_fc_on"):
		var i_frag := code.find("void fragment()")
		var i_end := code.rfind("}")
		if i_frag < 0 or i_end < i_frag: return false
		code = code.substr(0, i_end) + BLOCK + code.substr(i_end)
		code = code.substr(0, i_frag) + UNIFORMS + "\n" + code.substr(i_frag)
		var sh := Shader.new()
		sh.code = code
		mat.shader_override = sh
	var mt := ImageTexture.create_from_image(main.veg.mask)
	var nz := NoiseTexture2D.new()
	var fn := FastNoiseLite.new()
	fn.frequency = 0.035
	fn.fractal_octaves = 3
	nz.noise = fn
	nz.seamless = true
	nz.generate_mipmaps = true
	nz.width = 256; nz.height = 256
	_held = [mt, nz]
	mat.set_shader_param("_fc_mask", mt.get_rid())
	mat.set_shader_param("_fc_noise", nz.get_rid())
	mat.set_shader_param("_fc_rect", Vector4(WorldDef.X0, WorldDef.Z0, mt.get_width() * 10.0, mt.get_height() * 10.0))
	set_range(main)
	mat.set_shader_param("_fc_on", true)
	return true

## where the drawn trees give way to it
static func set_range(main) -> void:
	if _held.is_empty() or main.veg == null: return
	var r: float = main.veg.TREE_R
	(main.terrain.material as Terrain3DMaterial).set_shader_param("_fc_range", Vector2(r * 0.6, r * 0.92))
