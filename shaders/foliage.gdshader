shader_type spatial;
// 0.2.78: trees and big plants (tools/bake_veg.gd puts it on every one). Wind: the whole tree leans with slow gusts and
// the leaves flutter, by how far each vertex bends: the generated trees carry that in vertex colour (r = bend, g =
// phase), the older models take it from their height. Leaves: alpha-tested with soft edges where MSAA allows, lit
// through from behind (translucency), and kept facing out of the crown (the generated trees' normals) so a crown reads
// as one soft mass rather than a pile of flat cards.
render_mode cull_disabled;   // 0.2.84: opaque pass (alpha-tested), was depth_prepass_alpha: that put every tree in the transparent pass, sorted by whole chunks against the cane and grass cards, so cards behind showed through the leaves

uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_normal = false;
uniform bool leaf = false;
uniform vec4 albedo : source_color = vec4(1.0);
uniform float alpha_cut = 0.4;
uniform float rough = 0.75;
uniform float translucency = 0.45;
uniform bool flex_from_height = false;   // models without the vertex colours
uniform float height = 10.0;
uniform float sway = 0.18;               // metres the crown moves at full bend in a gust
uniform float flutter = 0.06;
uniform float wind = 1.0;                // this plant's own share
global uniform float veg_wind;           // the weather's (sky_cycle.gd: ~0.6 still .. 2.4 storm)
#include "res://shaders/fine_lift.gdshaderinc"

varying float v_flex;

void vertex() {
	float flex = flex_from_height ? pow(clamp(VERTEX.y / max(height, 0.1), 0.0, 1.0), 1.6) : COLOR.r;
	float ph = flex_from_height ? 0.0 : COLOR.g * 6.2831;
	vec3 org = MODEL_MATRIX[3].xyz;
	float t = TIME;
	float gust = 0.55 + 0.45 * sin(t * 0.31 + org.x * 0.011 + org.z * 0.009) * sin(t * 0.17 + org.z * 0.007);
	float lean = sin(t * 0.85 + org.x * 0.045 + org.z * 0.037) * 0.6 + 0.4;          // mostly downwind
	float shimmy = sin(t * 2.7 + ph + VERTEX.y * 0.6 + org.x * 0.3) * flex;
	vec3 wdir = normalize(vec3(1.0, 0.0, 0.35));
	vec3 off = wdir * (lean * flex * flex * sway * height * 0.05 * gust) + wdir.zyx * shimmy * sway * 0.25 * gust;
	if (leaf) {
		off += vec3(sin(t * 7.3 + ph * 3.0 + VERTEX.x), sin(t * 6.1 + ph * 2.0 + VERTEX.z) * 0.6, cos(t * 6.7 + ph + VERTEX.y)) * flutter * flex * gust;
	}
	// 0.2.129: onto the half-metre ground where it's drawn (the plants are put on the 5 m ground)
	// (0.2.130: sunk by the slope: the trunk's or the clump's downhill side into the ground)
	float fl = fine_lift_sunk(org, 0.05, 0.55 * length(MODEL_MATRIX[0].xyz));
	VERTEX += inverse(mat3(MODEL_MATRIX)) * (off * wind * veg_wind + vec3(0.0, fl, 0.0));
	v_flex = flex;
}

void fragment() {
	vec4 c = texture(albedo_tex, UV) * albedo;
	ALBEDO = c.rgb;
	if (leaf) {
		// 0.2.90: keep the crowns full further off. The mipmaps average each leaf's alpha with the gaps round it, so
		// past a few metres more and more of every leaf fell under the cut and the crowns went thin and see-through
		// (worse at a low render scale). Scale the alpha back up by how far down the mip chain this pixel reads.
		vec2 tsz = vec2(textureSize(albedo_tex, 0));
		vec2 ddx = dFdx(UV * tsz), ddy = dFdy(UV * tsz);
		float mip = max(0.0, 0.5 * log2(max(dot(ddx, ddx), dot(ddy, ddy))));
		c.a *= 1.0 + mip * 0.28;
		BACKLIGHT = c.rgb * translucency;
		// a little darker deep in the crown and lower down: cheap self-shadowing
		ALBEDO *= mix(0.78, 1.05, clamp(v_flex, 0.0, 1.0));
	} else if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	// 0.2.95: the alpha test and its soft edges for the bark too, solid: set only for the leaves, the bark's edge test
	// worked from a zero texture coordinate (no slope: a divide by zero), and every trunk came out half see-through
	ALPHA = leaf ? c.a : 1.0;
	ALPHA_SCISSOR_THRESHOLD = leaf ? alpha_cut : 0.0;
	ALPHA_ANTIALIASING_EDGE = leaf ? 0.25 : 0.0;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(albedo_tex, 0));
	if (has_normal) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = leaf ? 0.6 : 1.0;
	}
	ROUGHNESS = rough;
	SPECULAR = leaf ? 0.35 : 0.25;
}
