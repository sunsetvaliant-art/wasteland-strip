class_name Caustics
extends RefCounted
## 0.2.109: sunlight caustics on the sea floor: the bright net of light the waves' surface focuses onto the sand and
## the reef in shallow water, crawling as the swell moves. Drawn by the ground's own shader (Terrain3D's, added to it
## at start like the swash): two layers of moving cell edges, the light they make strongest in a metre or two of water
## and gone by ~10 m, only in daylight (the sky sets _cau_day), softer when it's overcast. CAUSTICS_OFF=1 leaves it.

const UNIFORMS := """
uniform bool _cau_on = false;
uniform float _cau_sea = 0.1;
uniform float _cau_day = 1.0;
vec2 _cau_h(vec2 p) { p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3))); return fract(sin(p) * 43758.5453); }
// how near this point is to the edge between two moving cells (0 on an edge)
float _cau_v(vec2 p, float t) {
	vec2 i = floor(p), f = fract(p);
	float d1 = 8.0, d2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = _cau_h(i + g);
			o = 0.5 + 0.42 * sin(t + 6.2831 * o);
			float d = length(g + o - f);
			if (d < d1) { d2 = d1; d1 = d; } else if (d < d2) { d2 = d; }
		}
	}
	return d2 - d1;
}
float _cau(vec2 p, float t) {
	vec2 w = p + 0.35 * vec2(sin(p.y * 0.9 + t * 0.6), cos(p.x * 0.8 - t * 0.5));     // the surface's swell bends it
	float a = _cau_v(w * 0.62, t * 0.9);
	float b = _cau_v(w * 0.95 + vec2(5.3, 1.7), t * 1.25 + 2.0);
	return pow(1.0 - smoothstep(0.0, 0.16, a), 2.5) * 0.65 + pow(1.0 - smoothstep(0.0, 0.12, b), 2.5) * 0.5;
}
"""

const BLOCK := """
	// ---- 0.2.109: sunlight caustics on the sea floor (scripts/world/caustics.gd)
	if (_cau_on && v_vertex.y < _cau_sea - 0.15 && v_vertex.y > _cau_sea - 12.0 && _cau_day > 0.01) {
		float dep = _cau_sea - v_vertex.y;
		float k = smoothstep(0.15, 0.8, dep) * (1.0 - smoothstep(2.5, 11.0, dep)) * _cau_day;
		float c = _cau(v_vertex.xz * 0.55, TIME * 0.9);
		ALBEDO *= 1.0 + c * 1.6 * k;
	}
"""

static func apply(mat: Terrain3DMaterial) -> bool:
	if OS.get_environment("CAUSTICS_OFF") != "": return false
	mat.shader_override_enabled = true
	var base: Shader = mat.shader_override
	if base == null or base.code == "": return false
	var code := base.code
	if code.contains("_cau_on"):
		mat.set_shader_param("_cau_on", true)
		return true
	var i_frag := code.find("void fragment()")
	var i_end := code.rfind("}")
	if i_frag < 0 or i_end < i_frag or not code.contains("v_vertex"):
		push_warning("Caustics: Terrain3D's shader isn't the one this was written for; no caustics")
		return false
	code = code.substr(0, i_end) + BLOCK + code.substr(i_end)
	code = code.substr(0, i_frag) + UNIFORMS + "\n" + code.substr(i_frag)
	var sh := Shader.new()
	sh.code = code
	mat.shader_override = sh
	mat.set_shader_param("_cau_sea", WaterLevel.SEA)
	mat.set_shader_param("_cau_on", true)
	return true

## the light on the floor follows the sun: full by day, nothing at night, softer under cloud
static func update(mat: Terrain3DMaterial) -> void:
	var sky: SkyCycle = SkyCycle.inst
	var day := 1.0
	if sky:
		day = clampf(1.0 - float(sky.night) * 1.6, 0.0, 1.0) * (1.0 - 0.6 * clampf(float(sky.get("cloud") if sky.get("cloud") != null else 0.0), 0.0, 1.0)) * (1.0 - 0.5 * float(sky.rain))
	mat.set_shader_param("_cau_day", day)
