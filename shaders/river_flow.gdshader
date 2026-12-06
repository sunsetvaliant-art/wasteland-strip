shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, specular_schlick_ggx;
// 0.2.102: the island's rivers: clear tea-and-green rainforest water over a stony bed, ripples carried downstream
// (UV.y is metres down the river), running white where it drops fast (COLOR.r: rapids and cascades), a soft edge
// where it meets the bank.
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D ripple_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D foam_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec3 shallow : source_color = vec3(0.42, 0.44, 0.30);
uniform vec3 deep : source_color = vec3(0.03, 0.12, 0.10);
uniform float clarity = 2.2;
varying vec3 wpos;
varying vec4 vcol;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; vcol = COLOR; }

void fragment() {
	float steep = vcol.r;
	float speed = 0.35 + steep * 2.5;
	vec2 q = vec2(UV.x, UV.y - TIME * speed);
	vec3 a = texture(ripple_tex, q / vec2(7.0, 11.0)).rgb * 2.0 - 1.0;
	vec3 b = texture(ripple_tex, q / vec2(2.6, 4.0) + vec2(0.37, 0.0)).rgb * 2.0 - 1.0;
	vec2 xy = (a.xy * 0.6 + b.xy * 0.4) * (0.25 + steep * 0.9);
	vec3 n = normalize(vec3(xy.x, 1.0, xy.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float d = texture(depth_tex, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
	v.xyz /= v.w;
	float thick = max(0.0, VERTEX.z - v.z);
	vec3 bed_w = (INV_VIEW_MATRIX * vec4(v.xyz, 1.0)).xyz;
	vec3 surf_w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float vdep = max(0.0, surf_w.y - bed_w.y);
	float near = clamp(1.0 + VERTEX.z / 600.0, 0.0, 1.0);
	float k = 1.0 - exp(-thick / clarity);
	vec3 under = texture(screen_tex, SCREEN_UV + n.xz * 0.025 * k).rgb;
	vec3 col = mix(under * shallow * 2.3, deep, k);
	// white water: the steep runs, broken up by the foam noise streaming down
	float fn = texture(foam_tex, vec2(UV.x / 3.0, (UV.y - TIME * speed * 1.3) / 5.0)).r;
	float fn2 = texture(foam_tex, vec2(UV.x / 1.3, (UV.y - TIME * speed * 1.8) / 2.2)).r;
	// (0.2.122: broken white only, streaks and patches: a long steep reach used to go solid white, like snow)
	float white = smoothstep(0.15, 0.7, steep) * smoothstep(0.45, 0.85, fn * 0.6 + fn2 * 0.6) * 0.85;
	float edge = smoothstep(0.004, 0.03, vdep) * (1.0 - smoothstep(0.0, 0.25, thick)) * (0.5 + 0.5 * fn2) * near;
	float foam = clamp(white + edge * 0.5, 0.0, 1.0);
	ALBEDO = mix(col, vec3(0.88, 0.9, 0.88), foam);
	ROUGHNESS = 0.05 + foam * 0.5;
	SPECULAR = 0.55;
	ALPHA = mix(1.0, smoothstep(0.0, 0.08, vdep), near);
	ALPHA *= 1.0 - vcol.b;                     // 0.2.120: out at the mouth, where the sea takes over
}
