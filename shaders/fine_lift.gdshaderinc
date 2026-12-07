// 0.2.129: the half-metre ground (scripts/world/fine_ground.gd) for anything stood on the terrain: the plants are put
// on the 5 m ground and lifted (or lowered) here onto the half-metre ground wherever the terrain draws it, with the
// same fade out to the 5 m ground as the terrain's (150-185 m from you). So they sit on the ground that's drawn,
// wherever you've walked since.
global uniform sampler2D fine_g_tex : filter_nearest;      // heights, 0.5 m (RF)
global uniform sampler2D fine_g_mask : filter_nearest;     // a byte a 64 m tile: loaded
global uniform vec4 fine_g_rect;                           // the window's corner (xz), the fade's centre (xz)
global uniform vec4 fine_g_par;                            // on, fade from, fade to, samples a metre

float fine_lift(vec3 org) {
	if (fine_g_par.x < 0.5) return 0.0;
	vec2 dd = abs(org.xz - fine_g_rect.zw);
	float fd = 1.0 - smoothstep(fine_g_par.y, fine_g_par.z, max(dd.x, dd.y));
	if (fd <= 0.0) return 0.0;
	ivec2 sz = textureSize(fine_g_tex, 0);
	ivec2 msz = textureSize(fine_g_mask, 0);
	int ns = max(sz.x / max(msz.x, 1), 1);
	vec2 f = (org.xz - fine_g_rect.xy) * fine_g_par.w;
	ivec2 i = ivec2(floor(f));
	vec2 t = f - vec2(i);
	float hs = 0.0, ws = 0.0;
	for (int k = 0; k < 4; k++) {
		ivec2 o = ivec2(k & 1, k >> 1);
		ivec2 q = i + o;
		if (q.x < 0 || q.y < 0 || q.x >= sz.x || q.y >= sz.y) continue;
		if (texelFetch(fine_g_mask, q / ns, 0).r <= 0.0) continue;
		float w = (o.x == 1 ? t.x : 1.0 - t.x) * (o.y == 1 ? t.y : 1.0 - t.y);
		hs += texelFetch(fine_g_tex, q, 0).r * w;
		ws += w;
	}
	if (ws < 0.5) return 0.0;
	return fd * (hs / ws - org.y);
}
