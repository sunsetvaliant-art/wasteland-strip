shader_type spatial;
// 0.2.96: the clouds in front of the hills (scripts/world/cloud_front.gd). The sky draws the clouds, but only where
// there's sky: a storm out past a range was cut off by the range's skyline, and from up high the clouds below you
// weren't there over the ground (bug 214743). This quad does them where there's ground or anything else in the
// picture, marched from the eye only as far as whatever's there. The same clouds as the sky's
// (shaders/clouds.gdshaderinc), with fewer steps. Most of the time nearly nothing to do: from the ground the line of
// sight to the hills doesn't climb to the cloud base before it gets there, and that's found before any march.
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec3 top : source_color = vec3(0.13, 0.36, 0.78);
uniform vec3 horizon : source_color = vec3(0.62, 0.76, 0.9);
uniform vec3 cloud_col : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 sun_col : source_color = vec3(1.0, 0.95, 0.85);
uniform float night = 0.0;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform int steps = 40;
uniform int light_steps = 3;
#include "res://shaders/clouds.gdshaderinc"

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float depth = textureLod(depth_tex, SCREEN_UV, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, depth) * 2.0 - 1.0;
	bool sky = depth >= 0.99999;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth);
	bool sky = depth <= 0.0000001;
#endif
	if (sky) discard;                     // the sky's own clouds are there
	vec4 vp = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	vp.xyz /= vp.w;
	vec3 ro = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	vec3 rd = normalize((INV_VIEW_MATRIX * vec4(vp.xyz, 0.0)).xyz);
	float scene = length(vp.xyz);
	// cheap way out: the line of sight never reaches the layer the cloud and the rain are in before the ground
	float lo = BASE - 600.0;
	bool reach = ro.y >= lo || (rd.y > 1e-4 && (lo - ro.y) / rd.y < scene);
	bool rain = false;
	for (int i = 0; i < 4; i++) rain = rain || (cellx[i].x >= 0.05 && cells[i].z < 90000.0);
	vec2 csp = cap_span(ro, rd);
	bool capped = cap_k > 0.01 && csp.y > csp.x && csp.x < scene;
	if (!reach && !rain && !capped) discard;
	vec3 sk = mix(horizon, top, pow(max(rd.y, 0.0), 0.42));
	vec4 cl = vec4(0.0);
	if (reach) {
		float jit = fract(52.9829189 * fract(dot(FRAGCOORD.xy + float(int(TIME * 30.0) % 8) * vec2(5.588, 3.712), vec2(0.06711056, 0.00583715))));
		cl = clouds(ro, rd, normalize(sun_dir), sk, jit, TIME, scene, steps, light_steps);
	}
	vec4 rs = rain ? rain_shafts(ro, rd, sk, TIME, scene) : vec4(0.0);
	vec3 C = cl.rgb + rs.rgb * (1.0 - cl.a);
	float A = 1.0 - (1.0 - cl.a) * (1.0 - rs.a);
	if (capped) {
		float jc = fract(52.9829189 * fract(dot(FRAGCOORD.xy + float(int(TIME * 30.0) % 8) * vec2(5.588, 3.712), vec2(0.06711056, 0.00583715))));
		vec4 cp = caps_march(ro, rd, normalize(sun_dir), sk, jc, TIME, scene, 16);
		C = cp.rgb + C * (1.0 - cp.a);
		A = 1.0 - (1.0 - cp.a) * (1.0 - A);
	}
	if (A < 0.003) discard;
	ALBEDO = C / A;
	ALPHA = A;
}
