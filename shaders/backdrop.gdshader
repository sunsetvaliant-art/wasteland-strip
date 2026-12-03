shader_type spatial;
// 0.2.99: the country past the map (main.gd _build_backdrop, tools/bake_backdrop.py). Its hole was cut for the original
// map only, so over the Queensland ground added since (the border strip and the north) it lay over the real terrain,
// a grey sheet across the Broadwater with the islands poking through (bug 065759). Now it isn't drawn over any
// terrain region the map has (`have`: one texel a region).
render_mode cull_back;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D have : filter_nearest;
uniform float region_m = 1280.0;
uniform vec2 grid0 = vec2(-16.0);
uniform vec2 grid_n = vec2(32.0);
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 g = floor(wp.xz / region_m) - grid0;
	if (g.x >= 0.0 && g.y >= 0.0 && g.x < grid_n.x && g.y < grid_n.y && texelFetch(have, ivec2(g), 0).r > 0.5) discard;
	ALBEDO = texture(albedo_tex, UV).rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.2;
}
