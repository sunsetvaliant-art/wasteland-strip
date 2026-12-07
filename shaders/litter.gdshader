shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// 0.2.129: leaf litter cards (tools/make_litter.py's), every corner laid onto the half-metre ground where the terrain
// draws it (they're cut 3 x 3 so they follow its bumps), not a flat card standing off a bend (bug_20261207_085116)
#include "res://shaders/fine_lift.gdshaderinc"
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform float alpha_cut = 0.5;
uniform float fade_to = 45.0;          // gone by here (it thins over the last 15 m)

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float fl = fine_lift(w - vec3(0.0, 0.015, 0.0));
	VERTEX += inverse(mat3(MODEL_MATRIX)) * vec3(0.0, fl, 0.0);
}

void fragment() {
	vec4 a = texture(albedo_tex, UV);
	if (a.a < alpha_cut) discard;
	float d = length(VERTEX);
	float k = clamp((fade_to - d) / 15.0, 0.0, 1.0);
	if (fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453) > k) discard;
	ALBEDO = a.rgb;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
