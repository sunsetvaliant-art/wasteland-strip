shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;   // 0.2.84: opaque pass (was depth_prepass_alpha)
#include "res://shaders/fine_lift.gdshaderinc"
// Scanned grass clumps (Poly Haven, CC0): the photo texture with alpha cut-out, normal map, wind that bends the tips
// more than the roots, light coming through the blades, and a per-clump dry / green variation.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform sampler2D rough_tex : hint_default_white, filter_linear_mipmap;
uniform float height = 0.2;              // model-space height of the clump (for the bend)
uniform float wind = 0.1;
uniform vec3 dry : source_color = vec3(0.92, 0.88, 0.6);
uniform float alpha_cut = 0.4;
uniform vec3 ground : source_color = vec3(0.27, 0.38, 0.13);     // what the paddock under it looks like from above
// the near (dense) and far (light) sets hand over at a ring round the camera: each shrinks away on its side of it
uniform float near_hide = 0.0;
uniform float far_hide = 10000.0;
varying float bend;
varying float var_k;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float dc = distance(w.xz, CAMERA_POSITION_WORLD.xz);
	var_k = fract(sin(dot(w.xz, vec2(12.9898, 78.233))) * 43758.5453);
	// handing over to the cards clump by clump across a band (the cards take the same share from the other side)
	float h2 = fract(var_k * 7.77);
	float keep = step(h2, 1.0 - smoothstep(far_hide - 4.0, far_hide + 3.0, dc)) * smoothstep(near_hide - 3.0, near_hide, dc);
	float k = clamp(VERTEX.y / height, 0.0, 1.0);
	bend = k;
	float t = TIME;
	float gust = sin(w.x * 0.05 + w.z * 0.03 + t * 0.7) * 0.5 + 0.5;
	float s = (sin(w.x * 0.8 + t * 2.1) + 0.6 * sin(w.z * 1.1 + t * 1.6)) * wind * (0.35 + gust);
	VERTEX.x += s * k * k * height * 4.0;
	VERTEX.z += s * 0.6 * k * k * height * 4.0;
	VERTEX *= keep;
	// 0.2.129: onto the half-metre ground where it is drawn
	{ float fl = fine_lift_sunk((MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz, 0.06, 0.4 * length(MODEL_MATRIX[0].xyz)); VERTEX += inverse(mat3(MODEL_MATRIX)) * vec3(0.0, fl, 0.0); }
	// lit as ground cover (up-facing), not blade by blade: two-sided blades went black on their backs
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.85));
}
void fragment() {
	vec4 a = texture(albedo_tex, UV);
	if (a.a < alpha_cut) discard;
	// some clumps have gone off in the heat
	vec3 col = mix(a.rgb, a.rgb * dry * 1.25, smoothstep(0.55, 0.95, var_k) * 0.7);
	col = mix(col * 1.7, ground, mix(0.55, 0.22, bend));
	ALBEDO = col * (0.85 + 0.3 * bend);
	ROUGHNESS = texture(rough_tex, UV).g * 0.9;
	SPECULAR = 0.3;
	BACKLIGHT = col * 0.45;
	AO = mix(0.45, 1.0, bend);
	AO_LIGHT_AFFECT = 0.6;
}
