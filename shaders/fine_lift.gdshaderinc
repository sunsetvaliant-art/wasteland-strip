// 0.2.129: the half-metre ground (scripts/world/fine_ground.gd) for anything stood on the terrain: the plants are put
// on the 5 m ground and lifted (or lowered) here onto the half-metre ground wherever the terrain draws it, with the
// same fade out to the 5 m ground as the terrain's (150-185 m from you). So they sit on the ground that's drawn,
// wherever you've walked since.
global uniform sampler2D fine_g_tex : filter_nearest;      // heights, 0.5 m (RF)
global uniform sampler2D fine_g_mask : filter_nearest;     // a byte a 64 m tile: loaded
global uniform vec4 fine_g_rect;                           // the window's corner (xz), the fade's centre (xz)
global uniform vec4 fine_g_par;                            // on, fade from, fade to, samples a metre

// 0.2.130: and sunk into a slope: `base` metres plus `r` (how far its foot reaches out from its middle) times how
// steep the half-metre ground is there, so the downhill side doesn't hang off it (user: "they need to go further
// down into the ground if they're on a slope")
float fine_lift_sunk(vec3 org, float base, float r) {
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
	if (i.x < 0 || i.y < 0 || i.x + 1 >= sz.x || i.y + 1 >= sz.y) return 0.0;
	if (texelFetch(fine_g_mask, i / ns, 0).r <= 0.0 || texelFetch(fine_g_mask, (i + ivec2(1)) / ns, 0).r <= 0.0) return 0.0;
	float h00 = texelFetch(fine_g_tex, i, 0).r, h10 = texelFetch(fine_g_tex, i + ivec2(1, 0), 0).r;
	float h01 = texelFetch(fine_g_tex, i + ivec2(0, 1), 0).r, h11 = texelFetch(fine_g_tex, i + ivec2(1, 1), 0).r;
	float h = mix(mix(h00, h10, t.x), mix(h01, h11, t.x), t.y);
	// the steepness over a metre or so round it (the cell's, and the next ones' to smooth the bumps)
	float gx = mix(h10 - h00, h11 - h01, t.y) * fine_g_par.w;
	float gz = mix(h01 - h00, h11 - h10, t.x) * fine_g_par.w;
	float g = min(length(vec2(gx, gz)), 1.5);
	return fd * (h - org.y - base - r * g);
}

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
