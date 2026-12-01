shader_type spatial;
// 0.2.89: smoke and dust puffs for CPUParticles3D: camera-facing, each one a billowing lump (two octaves of noise,
// turned and offset per particle) that thins and frays from the edges as it ages, lit by the sun from its side
// (brighter where the light hits, darker underneath), and soft where it meets the ground or a car (no hard
// line through the billboard). Diesel soot, wheel dust, mud spray.
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded, shadows_disabled;

uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear;
uniform vec3 sun_dir = vec3(0.3, 0.8, 0.4);     // toward the sun, world space
uniform vec3 sun_col : source_color = vec3(1.0, 0.95, 0.88);
uniform vec3 amb_col : source_color = vec3(0.55, 0.58, 0.62);
uniform float lit = 1.0;                        // 0 for soot (black smoke barely takes light), 1 for dust
uniform float soft = 0.6;                       // metres of soft fade into whatever's behind
uniform float clumpy = 0.5;                     // 0 a soft blob .. 1 a lumpy cauliflower

varying float v_age;
varying float v_rand;
varying vec3 v_right;
varying vec3 v_up;

void vertex() {
	mat4 mw = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	float a = INSTANCE_CUSTOM.x;
	mw = mw * mat4(vec4(cos(a), -sin(a), 0.0, 0.0), vec4(sin(a), cos(a), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * mw;
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	v_age = INSTANCE_CUSTOM.y;
	v_rand = INSTANCE_CUSTOM.z;
	v_right = normalize(mw[0].xyz);
	v_up = normalize(mw[1].xyz);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	// the lump: noise in two octaves, slowly turning over as it ages
	vec2 o = vec2(v_rand * 7.13, v_rand * 3.71);
	float n1 = texture(noise, UV * 0.55 + o + vec2(v_age * 0.12, -v_age * 0.08)).r;
	float n2 = texture(noise, UV * 1.3 + o * 1.7 - vec2(v_age * 0.2, v_age * 0.15)).r;
	float n = n1 * 0.65 + n2 * 0.35;
	// the edge eats in with age; more ragged when clumpy
	float edge = 1.0 - r + (n - 0.5) * (0.6 + 0.8 * clumpy) - v_age * 0.25;
	float a = smoothstep(0.0, 0.45, edge);
	// a pseudo sphere normal for the light: facing out of the screen at the centre, round at the rim
	vec3 nv = normalize(v_right * p.x + v_up * -p.y + normalize(-(INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz) * sqrt(max(1.0 - r * r, 0.05)));
	nv = normalize(nv + (v_right * (n2 - 0.5) + v_up * (n1 - 0.5)) * clumpy);
	float dl = clamp(dot(nv, normalize(sun_dir)) * 0.5 + 0.5, 0.0, 1.0);
	vec3 base = COLOR.rgb;
	vec3 shade = base * (amb_col * (0.55 + 0.45 * n) + sun_col * dl * 0.75 * lit);
	// dense middles are darker (self-shadowed), the thin edges catch the light
	shade *= mix(1.0, 0.72, clamp(n * (1.0 - r), 0.0, 1.0) * lit);
	ALBEDO = mix(base * amb_col * 0.6, shade, lit * 0.85 + 0.15);
	// soft against the ground and anything behind
	float zd = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, zd) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, zd);
#endif
	vec4 wp = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	wp.xyz /= wp.w;
	float fade = clamp((VERTEX.z - wp.z) / max(soft, 0.01), 0.0, 1.0);
	ALPHA = clamp(a * COLOR.a * fade * (1.0 - smoothstep(0.75, 1.0, v_age) * 0.6), 0.0, 1.0);
}
