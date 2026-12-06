shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// 0.2.122: the built-in-code structures (jetties, boardwalks, sea walls, light poles, the fortified outposts) used to be
// flat vertex colour. Now each face takes a real surface by what its colour is: browns and tans timber (deck boards),
// blue-greys painted / rusty metal, the rest concrete; laid in world space (triplanar), tinted by the colour so the
// built-in palette still reads. (No normal maps: these meshes carry no tangents.)
uniform sampler2D wood_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D conc_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D metal_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float wood_scale = 0.5;      // repeats a metre
uniform float conc_scale = 0.33;
uniform float metal_scale = 0.6;

varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec3 tri_w(vec3 n) {
	vec3 w = pow(abs(n), vec3(4.0));
	return w / max(w.x + w.y + w.z, 1e-4);
}
vec4 tri(sampler2D t, vec3 p, vec3 w, float s) {
	return texture(t, p.zy * s) * w.x + texture(t, p.xz * s) * w.y + texture(t, p.xy * s) * w.z;
}

void fragment() {
	vec3 c = COLOR.rgb;
	float mx = max(c.r, max(c.g, c.b));
	float mn = min(c.r, min(c.g, c.b));
	float sat = mx - mn;
	float warm = c.r - c.b;
	vec3 w = tri_w(wn);
	vec4 a;
	float rough;
	float metal = 0.0;
	float avg = 0.5;     // the texture's own average brightness, so it doesn't darken the colour
	if (warm > 0.05 && sat > 0.07) {
		// timber: the boards run along the longer way of each face (world x or z): good enough for decks
		a = tri(wood_alb, wp, w, wood_scale);
		rough = 0.82;
		avg = 0.3;
	} else if (c.b > c.r + 0.025) {
		a = tri(metal_alb, wp, w, metal_scale);
		rough = 0.55;
		metal = 0.35;
		avg = 0.3;
	} else {
		a = tri(conc_alb, wp, w, conc_scale);
		rough = 0.9;
	}
	// the texture's own detail, the colour's tint (texture luminance normalised so the palette's brightness holds)
	float lum = dot(a.rgb, vec3(0.299, 0.587, 0.114));
	vec3 detail = a.rgb / max(lum, 0.05);
	ALBEDO = c * mix(vec3(1.0), detail, 0.3) * clamp(0.55 + 0.45 * lum / avg, 0.4, 1.4);
	ROUGHNESS = rough;
	METALLIC = metal;
}
