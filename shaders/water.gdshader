shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, specular_schlick_ggx;
// Rivers and sea: muddy-green shallows fading to deep blue-green, sky reflections via roughness/fresnel,
// layered moving ripples, a soft foam line where it meets the bank.

uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform vec3 shallow : source_color = vec3(0.30, 0.34, 0.22);
uniform vec3 deep : source_color = vec3(0.03, 0.10, 0.11);
uniform float clarity = 1.6;
uniform float base_depth = 0.0;      // the sea: the map's seabed is flat at 0 m, so pretend it's this much deeper
uniform float foam_max = 0.35;
uniform float rough = 0.04;           // 0.2.86: floodwater's choppy and muddy: rougher       // foam where the water's shallower than this

// ripples: one seamless normal-map noise sampled three times at different scales, angles and drift, so there's no
// grid to see (the old hash noise fell apart into blocks at the map's big world coordinates)
uniform sampler2D ripple_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D foam_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float ripple_strength = 0.55;
uniform float flow = 1.0;            // 0.2.74: how fast the ripples drift (rivers lie still: small)
vec2 rot(vec2 p, float a) { float c = cos(a), s = sin(a); return vec2(c * p.x - s * p.y, s * p.x + c * p.y); }
vec3 ripple(vec2 q, float t) {
	q = mod(q, 4096.0);                      // keep the numbers small: the texture tiles anyway
	vec3 a = texture(ripple_tex, rot(q, 0.4) / 23.0 + vec2(t * 0.011, t * 0.004)).rgb * 2.0 - 1.0;
	vec3 b = texture(ripple_tex, rot(q, 2.1) / 9.0 - vec2(t * 0.007, t * 0.019)).rgb * 2.0 - 1.0;
	vec3 c = texture(ripple_tex, rot(q, 4.0) / 3.1 + vec2(-t * 0.03, t * 0.024)).rgb * 2.0 - 1.0;
	vec2 xy = (a.xy * 0.5 + b.xy * 0.35 + c.xy * 0.2) * ripple_strength;
	return normalize(vec3(xy.x, 1.0, xy.y));
}

varying vec3 wpos;
// dry boxes (x0, z0, x1, z1): no water drawn inside them; basements below sea level (Tweed City's car park)
uniform vec4 dry[4];
uniform int dry_n = 0;
// 0.2.86 floods: the flood sheet isn't drawn on the open sea (sea_dist.png: RG sqrt(m from land / 4000), B m inland)
uniform bool use_sea_mask = false;
uniform sampler2D sea_mask : filter_nearest;
uniform vec4 sea_rect = vec4(0.0);
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	if (use_sea_mask) {
		vec2 uv = (wpos.xz - sea_rect.xy) / sea_rect.zw;
		if (uv.x > 0.0 && uv.y > 0.0 && uv.x < 1.0 && uv.y < 1.0) {
			vec4 c = texture(sea_mask, uv);
			float e = (floor(c.r * 255.0 + 0.5) * 256.0 + floor(c.g * 255.0 + 0.5)) / 65535.0;
			if (e * e * 4000.0 > 60.0 && c.b < 0.01) discard;
		}
	}
	for (int k = 0; k < dry_n; k++) {
		vec4 b = dry[k];
		if (wpos.x > b.x && wpos.x < b.z && wpos.z > b.y && wpos.z < b.w) discard;
	}
	float t = TIME * flow;
	vec2 q = wpos.xz;
	vec3 n = ripple(q, t);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	// how much water lies between this surface and the bed behind it
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	v.xyz /= v.w;
	float thick = max(0.0, VERTEX.z - v.z);
	// 0.2.92: straight down to the bed (the line of sight's many times that at a low angle), for a soft edge
	vec3 bed_w = (INV_VIEW_MATRIX * vec4(v.xyz, 1.0)).xyz;
	vec3 surf_w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float vdep = max(0.0, surf_w.y - bed_w.y);
	float near = clamp(1.0 + VERTEX.z / 600.0, 0.0, 1.0);     // the depth buffer's no good a long way off
	float k = 1.0 - exp(-(thick + base_depth * mix(1.0, smoothstep(0.0, 0.6, vdep), near)) / clarity);
	vec2 ruv = SCREEN_UV + n.xz * 0.02 * k;
	vec3 under = texture(screen_tex, ruv).rgb;
	vec3 col = mix(under * shallow * 2.2, deep, k);
	float foam = smoothstep(0.004, 0.03, vdep) * (1.0 - smoothstep(0.0, foam_max, thick)) * clamp(1.0 + VERTEX.z / 250.0, 0.0, 1.0) * (0.5 + 0.5 * texture(foam_tex, mod(q, 4096.0) / 2.5 + t * 0.02).r);
	ALBEDO = mix(col, vec3(0.85, 0.88, 0.85), foam * 0.5);
	ROUGHNESS = rough + foam * 0.4;
	METALLIC = 0.0;
	SPECULAR = 0.55;
	// 0.2.92: no hard line at the bank: the water fades in over its first ~8 cm of depth
	ALPHA = mix(1.0, smoothstep(0.0, 0.08, vdep), near);
}
