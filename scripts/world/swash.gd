class_name Swash
extends RefCounted
## 0.2.92: little waves on the beaches. Each one tumbles in, rushes up the sand in a thin clear sheet with foam at its
## front, slows, stops and drains back, and leaves the sand it covered dark and shiny, drying over half a minute;
## the next reaches a little higher or lower, and they arrive at slightly different times along the beach.
## It's drawn on the ground itself (Terrain3D's own shader, with this added to it at start): the water's a few cm
## thick, so it needs no geometry, and it follows the real shape of every beach. How high each wave runs is in
## height over the still sea, so it runs a long way up a flat beach and a short way up a steep one.
## Where: the open coast (assets/world/sea_dist.png: within ~60 m of the waterline). SWASH_OFF=1 leaves the
## terrain's shader alone.

const UNIFORMS := """
// ---- 0.2.92: the swash (scripts/world/swash.gd)
uniform bool _sw_on = false;
uniform sampler2D _sw_dist : filter_nearest, repeat_disable;
uniform vec4 _sw_rect = vec4(12000.0, -20480.0, 13600.0, 35840.0);
uniform float _sw_sea = 0.1;
uniform sampler2D _sw_foam : hint_default_white, filter_linear_mipmap, repeat_enable;
vec2 _sw_e(ivec2 c, ivec2 sz) {
	vec3 t = texelFetch(_sw_dist, clamp(c, ivec2(0), sz - 1), 0).rgb;
	return vec2((floor(t.r * 255.0 + 0.5) * 256.0 + floor(t.g * 255.0 + 0.5)) / 65535.0, t.b * 255.0);
}
// metres out to sea (x) and metres inland (y); very far when off the map of it
vec2 _sw_shore(vec2 p) {
	vec2 uv = (p - _sw_rect.xy) / _sw_rect.zw;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) return vec2(9999.0);
	ivec2 sz = textureSize(_sw_dist, 0);
	vec2 f = uv * vec2(sz) - 0.5;
	ivec2 c = ivec2(floor(f));
	vec2 w = f - floor(f);
	vec2 e = mix(mix(_sw_e(c, sz), _sw_e(c + ivec2(1, 0), sz), w.x), mix(_sw_e(c + ivec2(0, 1), sz), _sw_e(c + ivec2(1, 1), sz), w.x), w.y);
	return vec2(e.x * e.x * 4000.0, e.y);
}
float _sw_h(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float _sw_n(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(_sw_h(i), _sw_h(i + vec2(1.0, 0.0)), f.x), mix(_sw_h(i + vec2(0.0, 1.0)), _sw_h(i + vec2(1.0, 1.0)), f.x), f.y);
}
// how high (m over the still sea) wave k runs up, along this bit of beach: every one different, in sets
float _sw_R(float k, float along) {
	return mix(0.1, 0.42, _sw_n(vec2(k * 1.37, along / 55.0))) * mix(0.55, 1.0, _sw_n(vec2(k * 0.31 + 4.0, along / 400.0)));
}
// the front's height through a wave (phase 0..1): a quick rush up slowing to its top, a longer drain back
float _sw_front(float ph, float R) {
	if (ph < 0.28) { float u = ph / 0.28; return R * (1.0 - (1.0 - u) * (1.0 - u)); }
	if (ph > 0.9) return -0.05;
	float u = (ph - 0.28) / 0.62;
	return R * (1.0 - pow(clamp(u, 0.0, 1.0), 1.3)) - 0.05 * smoothstep(0.75, 0.9, ph);
}
"""

const BLOCK := """
	// ---- 0.2.92: the swash and the wet sand it leaves (scripts/world/swash.gd)
	float _sw_y = v_vertex.y;
	if (_sw_on && _sw_y < _sw_sea + 0.9 && _sw_y > _sw_sea - 0.7) _sw_y = SW_Y;   // filtered from the heights (the triangles zigzag)
	if (_sw_on && _sw_y < _sw_sea + 0.75 && _sw_y > _sw_sea - 0.6) {
		vec2 sd = _sw_shore(v_vertex.xz);
		float coastal = (1.0 - smoothstep(40.0, 70.0, sd.y)) * (1.0 - smoothstep(30.0, 60.0, sd.x)) * step(sd.x + sd.y, 9000.0);
		// the open coast only, not the creeks' banks: 90 m out to sea (east: the coast runs north-south) it's well out
		if (coastal > 0.001) {
			float o1 = min(_sw_shore(v_vertex.xz + vec2(90.0, 0.0)).x, 9000.0);
			float o2 = min(_sw_shore(v_vertex.xz + vec2(64.0, -64.0)).x, 9000.0);        // (Kingscliff faces north-east)
			coastal *= smoothstep(45.0, 70.0, max(o1, o2));
		}
		if (coastal > 0.001) {
			float T = 9.5;
			float along = v_vertex.z * 0.93 + v_vertex.x * 0.37;          // about along the coast (it runs north-south)
			float tt = TIME + _sw_n(vec2(along / 140.0, 3.0)) * 6.0 + along * 0.012;
			float k = floor(tt / T);
			float ph = fract(tt / T);
			float heave = sin(TIME * 0.78 + v_vertex.z * 0.0021) * 0.7 + sin(TIME * 0.41 + v_vertex.z * 0.0013 + 1.7) * 0.3;
			float sea = _sw_sea + 0.05 * heave;                            // the sea sheet's own rise and fall (sea.gdshader)
			float R = _sw_R(k, along);
			float hz = _sw_y - sea;
			float e = _sw_front(ph, R) + (_sw_n(vec2(along / 6.0, k * 3.1)) - 0.5) * 0.05 * R / 0.3;     // tongues of water
			float depthf = max(e - hz, 0.0);
			float film = clamp((e - hz) / 0.012, 0.0, 1.0) * coastal * smoothstep(-0.25, -0.03, hz);   // under the sea it's the sea's
			// wet: where the last few ran up and drained off, drying out over half a minute
			float wet = 0.0;
			for (int j = 0; j < 3; j++) {
				float kj = k - float(j);
				float Rj = _sw_R(kj, along);
				if (hz < Rj) {
					float u = pow(clamp(1.0 - hz / max(Rj, 0.01), 0.0, 1.0), 1.0 / 1.3);
					float since = (ph + float(j) - (0.28 + 0.62 * u)) * T;
					if (since > 0.0) wet = max(wet, exp(-since / 14.0));
					else if (j == 0 && film > 0.0) wet = 1.0;
				}
			}
			wet = max(wet, (1.0 - smoothstep(0.0, 0.22, hz)) * 0.5);      // the low beach never dries
			wet = max(wet, 1.0 - smoothstep(-0.08, 0.0, hz)) * coastal;    // nor what's under the sea
			ALBEDO *= mix(vec3(1.0), vec3(0.5, 0.52, 0.54), wet);
			ROUGHNESS = mix(ROUGHNESS, 0.16, wet);
			SPECULAR = mix(SPECULAR, 0.55, wet);
			// the sheet of water: clear and a touch green over the sand, mirror-smooth, foam along its front as it
			// comes up and in streaks as it drains
			float fn = texture(_sw_foam, v_vertex.xz / 2.2 + vec2(TIME * 0.05, 0.0)).r;
			float fn2 = texture(_sw_foam, v_vertex.xz / 0.9 - vec2(0.0, TIME * 0.03)).r;
			vec3 wcol = mix(ALBEDO * vec3(0.84, 0.92, 0.9), vec3(0.16, 0.38, 0.36), clamp(depthf / 0.3, 0.0, 0.45));
			float front_band = film * (1.0 - smoothstep(0.0, 0.03, depthf)) * (ph < 0.32 ? 1.0 : 0.45);
			float foam = clamp(front_band * (0.55 + 0.75 * fn) + film * smoothstep(0.55, 0.85, fn2) * (ph < 0.3 ? 0.4 : 0.22) * (1.0 - smoothstep(0.03, 0.1, depthf)), 0.0, 1.0);
			ALBEDO = mix(ALBEDO, wcol, film * 0.85);
			ALBEDO = mix(ALBEDO, vec3(0.92, 0.94, 0.94), foam);
			ROUGHNESS = mix(ROUGHNESS, 0.04, film * (1.0 - foam));
			ROUGHNESS = mix(ROUGHNESS, 0.6, foam);
			SPECULAR = mix(SPECULAR, 0.7, film);
			NORMAL_MAP = mix(NORMAL_MAP, vec3(0.5, 0.5, 1.0), film * 0.85);
		}
	}

"""

static var _held: Array = []

## Terrain3D's shader with the swash in it. Call a frame after the terrain's in the tree (its shader is made then).
static func apply(main, mat: Terrain3DMaterial, foam: Texture2D) -> bool:
	if OS.get_environment("SWASH_OFF") != "": return false
	if not ResourceLoader.exists(WorldDef.file("res://assets/world/sea_dist.png")): return false
	mat.shader_override_enabled = true
	var base: Shader = mat.shader_override
	if base == null or base.code == "": return false
	var code := base.code
	if code.contains("_sw_on"):
		mat.set_shader_param("_sw_on", true)
		return true
	var i_frag := code.find("void fragment()")
	var i_end := code.rfind("}")          # the end of fragment(), the last thing in it: after the roads and the ground key
	if i_frag < 0 or i_end < i_frag or code.find("AO_LIGHT_AFFECT") < 0:
		push_warning("Swash: Terrain3D's shader isn't the one this was written for; no swash")
		return false
	var blk := BLOCK.replace("SW_Y", "interpolated_height(v_vertex.xz * _vertex_density)" if code.contains("float interpolated_height(") else "v_vertex.y")
	code = code.substr(0, i_end) + blk + code.substr(i_end)
	code = code.substr(0, i_frag) + UNIFORMS + "\n" + code.substr(i_frag)
	var sh := Shader.new()
	sh.code = code
	mat.shader_override = sh
	var sd: Texture2D = load(WorldDef.file("res://assets/world/sea_dist.png"))
	_held = [sd, foam]          # (passed as RIDs: the textures have to stay alive)
	mat.set_shader_param("_sw_dist", sd.get_rid())
	mat.set_shader_param("_sw_rect", Vector4(WorldDef.sea_origin().x, WorldDef.sea_origin().y, sd.get_width() * 10.0, sd.get_height() * 10.0))
	if foam: mat.set_shader_param("_sw_foam", foam.get_rid())
	mat.set_shader_param("_sw_sea", 0.1)
	mat.set_shader_param("_sw_on", true)
	return true
