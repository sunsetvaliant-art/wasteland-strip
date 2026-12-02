shader_type sky;
render_mode use_debanding;
// The sky (0.2.89 rework): an atmosphere rather than a two-colour gradient. Deep blue overhead fading to a pale
// hazy band at the horizon; the sky brightens round the sun (forward scattering) and is a touch deeper opposite it;
// at sunrise and sunset a warm glow spreads along the horizon under the sun with the earth's blue shadow and the
// pink "belt of Venus" on the other side; the sun has a limb-darkened disc and a soft bloom. Stars and the Milky
// Way after dark. The two drifting cloud layers are the same as before (same cover and wind), now lit: bright
// silver edges with the sun behind them, grey undersides, self-shadowed toward the sun, warm at dusk, and fading
// into the haze near the horizon.
uniform vec3 top : source_color = vec3(0.13, 0.36, 0.78);
uniform vec3 horizon : source_color = vec3(0.62, 0.76, 0.9);
uniform vec3 ground : source_color = vec3(0.16, 0.2, 0.15);
uniform vec3 cloud_col : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 sun_col : source_color = vec3(1.0, 0.95, 0.85);
uniform vec3 moon_dir = vec3(0.3, 0.8, 0.4);
uniform float night = 0.0;
uniform float cover = 0.2;         // 0.2.94: the cloud over the country round about (between the weather systems)
uniform float cover_here = 0.2;    // ... and over you (the sun and the stars hide behind this)
uniform float wind = 1.0;
uniform float dusk = 0.0;          // 0 day .. 1 the sun on the horizon (with clear sky)
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
// 0.2.90: storm cells (Storms): direction (x, z), distance (m), rain core radius (m); strength, flash, seed
uniform vec4 cells[4];
uniform vec4 cellx[4];

float hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float cloud_n(vec2 uv, float t) {
	// the two layers, a little domain warp so the edges aren't plain noise blobs
	vec2 w = vec2(texture(noise, uv * 0.03 + vec2(t * 0.5, 0.0)).r, texture(noise, uv * 0.03 + vec2(0.37, t * 0.4)).r) - 0.5;
	uv += w * 3.0;
	return texture(noise, uv * 0.055 + vec2(t, t * 0.35)).r * 0.62 + texture(noise, uv * 0.16 + vec2(-t * 1.6, t * 0.9)).r * 0.38;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = d.y;
	float clear = 1.0 - cover_here;
	vec3 L = LIGHT0_ENABLED ? LIGHT0_DIRECTION : vec3(0.0, 1.0, 0.0);
	float sun_up = L.y;
	float mu = dot(d, L);                         // cos of the angle to the sun
	float hp = max(h, 0.0);

	// ---- the clear sky: a gradient with optical depth (the horizon thick and pale, the zenith deep)
	float zen = pow(hp, 0.42);
	vec3 col = mix(horizon, top, zen);
	// a thin bright haze band right on the horizon
	col = mix(col, mix(horizon, vec3(1.0), 0.35 * (1.0 - night)), exp(-hp * 22.0) * 0.45 * (1.0 - night));
	// forward scattering round the sun: a wide glow and a tighter aureole
	float fwd = (pow(max(mu, 0.0), 6.0) * 0.18 + pow(max(mu, 0.0), 48.0) * 0.28) * (1.0 - night);
	col += sun_col * fwd * (0.6 + 0.4 * clear);
	// the far side's a touch deeper blue by day
	col *= 1.0 - 0.07 * max(-mu, 0.0) * (1.0 - night) * clear;

	// ---- dusk and dawn: the glow along the horizon under the sun, the earth's shadow and the belt of Venus opposite
	if (dusk > 0.001) {
		vec2 dh = normalize(d.xz + vec2(1e-5));
		vec2 lh = normalize(L.xz + vec2(1e-5));
		// 0.2.90: clamped. A hair outside 0..1 (straight away from the sun) made pow() below NaN: a black-and-white
		// blob opposite the sun at dawn and dusk, and through the sky's light the ground flickering black
		float az = clamp(dot(dh, lh) * 0.5 + 0.5, 0.0, 1.0);       // 1 toward the sun's azimuth, 0 away
		float band = exp(-hp * 7.0);
		vec3 glow = mix(vec3(1.0, 0.45, 0.18), vec3(1.0, 0.75, 0.45), exp(-hp * 18.0));
		col = mix(col, glow, band * pow(az, 2.2) * dusk * 0.85);
		// opposite: a blue-grey earth shadow low down, a pink band just above it
		float anti = (1.0 - az) * (1.0 - az);
		col = mix(col, vec3(0.32, 0.38, 0.55), exp(-hp * 30.0) * anti * dusk * 0.5);
		col = mix(col, vec3(0.85, 0.6, 0.62), exp(-((hp - 0.12) * 10.0) * ((hp - 0.12) * 10.0)) * anti * dusk * 0.35);
	}

	// ---- below the horizon: the ground colour hazed into the horizon
	if (h < 0.0) col = mix(mix(horizon, col, 0.3), ground, clamp(-h * 5.0, 0.0, 1.0));

	// ---- night: stars (coloured, a few bright), the Milky Way's band, washed out low down and by the moon
	if (night > 0.05 && h > 0.0) {
		vec3 cell = floor(d * 260.0);
		float r = hash(cell);
		float star = smoothstep(0.9965, 1.0, r) * (0.65 + 0.35 * sin(TIME * 1.7 + r * 400.0));
		vec3 sc = mix(vec3(0.75, 0.85, 1.0), vec3(1.0, 0.85, 0.7), hash(cell + 7.0));
		float vis = night * clear * smoothstep(0.02, 0.3, h);
		col += sc * star * vis * 2.2;
		// the Milky Way: a soft band across the sky (it runs high over us in the south), mottled
		vec3 gal = normalize(vec3(0.35, 0.25, -0.9));
		float gk = dot(d, gal) * 3.2;
		float bandg = exp(-gk * gk);        // (0.2.90: was pow() of a negative: NaN over half the night sky)
		float mott = texture(noise, d.xz * 2.5 + d.y).r * texture(noise, d.zx * 6.0).r;
		col += vec3(0.55, 0.6, 0.75) * bandg * smoothstep(0.15, 0.55, mott) * 0.08 * vis;
		float fine = smoothstep(0.985, 1.0, hash(floor(d * 900.0)));
		col += vec3(0.8, 0.85, 1.0) * fine * bandg * vis * 0.6;
	}

	// ---- the sun: a limb-darkened disc and a bloom
	if (LIGHT0_ENABLED) {
		float disc = smoothstep(0.99955, 0.99975, mu);
		float limb = sqrt(clamp((mu - 0.99955) / 0.00045, 0.0, 1.0));
		vec3 sdisc = sun_col * disc * (4.0 + 4.0 * limb);
		col += (sdisc + sun_col * pow(max(mu, 0.0), 900.0) * 0.9) * (1.0 - cover_here * 0.92) * (1.0 - night) * smoothstep(-0.02, 0.01, h);
	}

	// ---- the moon: a pale disc with a soft ring of light
	float md = dot(d, normalize(moon_dir));
	float mdisc = smoothstep(0.99925, 0.9995, md);
	float mare = 0.82 + 0.18 * texture(noise, d.xz * 9.0 + d.y * 4.0).r;
	col = mix(col, vec3(0.92, 0.94, 1.0) * mare * 1.3, mdisc * night * (1.0 - cover_here * 0.75));
	col += vec3(0.5, 0.6, 0.8) * pow(max(md, 0.0), 260.0) * 0.25 * night * clear;

	// ---- 0.2.90: thunderstorms out there, where they really are: a tower climbing from a dark base to an anvil,
	// the side toward the sun lit, the far side in shadow, a grey rain curtain under it, hazed with distance; their
	// lightning lights them from inside
	for (int i = 0; i < 4; i++) {
		vec4 c = cells[i];
		vec4 e = cellx[i];
		float I = e.x;
		float D = c.z;
		float R = max(c.w, 1.0);
		if (I < 0.02 || D > 90000.0) continue;
		bool shower = e.w > 0.5;
		vec2 dh = normalize(d.xz + vec2(1e-5));
		float daz = atan(dh.x * c.y - dh.y * c.x, dot(dh, c.xy));
		float aw = atan(R, D);
		if (abs(daz) > aw * 6.5 + 0.05) continue;
		float el = asin(clamp(h, -1.0, 1.0));
		float base_el = atan(1600.0, D);
		float top_el = atan(8500.0 + 3000.0 * I, D);
		float hf = (el - base_el) / max(top_el - base_el, 1e-4);
		float haze = 1.0 - exp(-D / 42000.0);
		// in the cell's own frame: x across the rain core (-1..1), y from the base (0) to the top of the anvil (1)
		float x = daz / max(aw, 1e-5);
		float y = hf;
		vec2 uvc = vec2(x * 0.8, y * 2.4) + vec2(e.z * 17.0, e.z * 5.0);
		float b1 = texture(noise, uvc * 0.33 + vec2(0.0, -TIME * 0.0007)).r;
		float b2 = texture(noise, uvc * 0.85 + vec2(TIME * 0.0004, 0.0)).r;
		float b3 = texture(noise, uvc * 2.2).r;
		float fb = b1 * 0.55 + b2 * 0.3 + b3 * 0.15;
		// the outline: a billowing tower with a waist, then the anvil spreading out (more one way: downwind)
		float anv = smoothstep(0.7, 0.9, y);
		float tower = 1.35 + 0.18 * sin(y * 3.2 + e.z * 6.0) - 0.25 * y;
		float aw2 = 2.6 + 2.4 * I;
		float skew = e.z > 0.5 ? 1.0 : -1.0;
		float xs = abs(x * (1.0 - 0.4 * skew * sign(x) * anv));
		float W = mix(tower, aw2, anv);
		float inside = W + (fb - 0.5) * 0.7 - xs;
		// past the tower only the anvil: a slab whose underside rises outward
		float out_t = clamp((xs - tower) / max(aw2 - tower, 0.01), 0.0, 1.0);
		float under = xs > tower ? 0.74 + 0.14 * out_t + (fb - 0.5) * 0.05 : (fb - 0.5) * 0.06;
		float ctop = 1.0 + (fb - 0.5) * 0.1 - 0.06 * out_t;
		float body = smoothstep(0.0, 0.1, inside) * smoothstep(0.0, 0.04, y - under) * smoothstep(0.0, 0.05, ctop - y);
		// (a shower's only its low cloud and its rain; under a storm you're in it, no tower to see)
		if (shower || D < R * 1.05) body = 0.0;
		if (body > 0.001) {
			vec2 sh = normalize(L.xz + vec2(1e-5));
			float lit_side = clamp(0.5 - 0.5 * dot(sh, c.xy), 0.0, 1.0);          // 1: the sun behind us, the face lit
			float sun_x = dot(sh, vec2(-c.y, c.x));                               // the sun off to one side
			float across = clamp(0.5 + 0.5 * sun_x * x / max(W, 0.3), 0.0, 1.0);
			vec3 lit = sun_col * mix(vec3(0.97, 0.97, 0.99), vec3(1.0, 0.8, 0.62), dusk);
			vec3 dark = vec3(0.19, 0.22, 0.28);
			float v = clamp(y, 0.0, 1.0);
			// billows: lumps lit on their tops, shadowed in the folds
			float fold = clamp(0.62 + 0.75 * (b2 - 0.45) + 0.35 * (b3 - 0.5), 0.0, 1.0);
			float shade = clamp((0.16 + 0.7 * lit_side * (0.3 + 0.7 * v) + 0.25 * across * v) * (0.55 + 0.6 * fold), 0.0, 1.05);
			vec3 cc = mix(dark, lit, shade);
			cc = mix(cc, dark * 0.7, (1.0 - smoothstep(0.0, 0.3, v)) * 0.65);     // the dark base
			// looking toward the sun: a dark mass with bright edges
			cc += sun_col * (1.0 - lit_side) * (1.0 - smoothstep(0.0, 0.18, inside)) * 0.55 * (1.0 - night);
			cc *= mix(1.0, 0.05, night);
			cc += vec3(0.75, 0.8, 1.0) * e.y * (0.4 + 0.8 * fb) * (1.0 - v * 0.4);
			cc = mix(cc, col, haze * 0.8);
			col = mix(col, cc, body * clamp(I * 1.4, 0.0, 1.0));
		}
		// the rain hanging under the base, down to the horizon
		if (hf < 0.02 && h > -0.005 && D > R * 0.9) {
			float xr = abs(daz) / max(aw, 1e-5);
			float rag = texture(noise, vec2(xr * 0.9 + e.z * 9.0, hf * 0.35)).r;
			float rs = smoothstep(1.05 + rag * 0.35, 0.45, xr) * (1.0 - smoothstep(-0.0, 0.03, hf));
			// soft shafts, smeared down (falling rain), heavier toward the middle
			float streak = texture(noise, vec2(daz / max(aw, 1e-5) * 1.6 + e.z * 7.0, el * 0.25 + TIME * 0.002)).r;
			vec3 rc = mix(vec3(0.3, 0.33, 0.38) * mix(1.0, 0.08, night), col, haze * 0.75);
			rc += vec3(0.6, 0.65, 0.8) * e.y * 0.4;
			col = mix(col, rc, rs * (0.4 + 0.35 * streak) * I);
		}
	}

	// ---- clouds on a ceiling 2.2 km up, where they really are over the country (0.2.94: the cover varies from
	// place to place: thick and dark over the weather systems, Storms' cells, broken or clear between)
	if (h > 0.0) {
		float CH = 2200.0;
		vec2 P = POSITION.xz + d.xz * max(CH - POSITION.y, 300.0) / max(h, 0.012);
		vec2 uv = P / CH;
		float t = TIME * 0.0006 * wind;
		float n = cloud_n(uv, t);
		float cov = cover;
		float sys = 0.0;                  // how far into a system's cloud this is
		for (int i = 0; i < 4; i++) {
			vec4 c = cells[i];
			vec4 e = cellx[i];
			if (e.x < 0.02 || c.z > 90000.0) continue;
			vec2 cp = POSITION.xz + c.xy * c.z;
			float dd = length(P - cp);
			float R = max(c.w, 1.0);
			float k = e.x * smoothstep(R * (e.w > 0.5 ? 1.9 : 2.6), R * 0.6, dd + (n - 0.5) * R * 0.6);
			sys = max(sys, k);
		}
		cov = clamp(max(cov, sys * 1.1), 0.0, 1.0);
		float th = mix(0.68, 0.2, cov);
		float c = smoothstep(th, th + 0.22, n) * smoothstep(0.0, 0.12, h);
		float thick = smoothstep(th + 0.05, th + 0.5, n);
		// self-shadow: a step toward the sun through the layer; denser there = darker here
		vec2 toward = normalize(L.xz + vec2(1e-4)) * 1.6;
		float n2 = cloud_n(uv + toward, t);
		float shade = clamp((n2 - n) * 3.0 + 0.5, 0.0, 1.0);
		vec3 lit = cloud_col;
		vec3 base = cloud_col * mix(0.72, 0.42, cov) * vec3(0.92, 0.95, 1.0);
		base *= 1.0 - 0.5 * sys;                            // a storm's or a shower's underside: dark
		vec3 cc = mix(lit, base, clamp(thick * (0.45 + 0.55 * cov) + shade * 0.35 * (1.0 - night) + sys * 0.5, 0.0, 1.0));
		// silver lining: thin edges glow with the sun behind them
		float edge = (1.0 - thick) * c;
		cc += sun_col * (pow(max(mu, 0.0), 10.0) * 1.4 * edge + pow(max(mu, 0.0), 3.0) * 0.12) * (1.0 - night) * (1.0 - 0.6 * cov);
		// dusk lights the undersides warm
		cc = mix(cc, cc * vec3(1.25, 0.75, 0.55) + vec3(0.12, 0.03, 0.0), dusk * 0.6 * (1.0 - thick * 0.5));
		// far away the clouds sink into the horizon haze
		float far = exp(-hp * 9.0);
		cc = mix(cc, col * 0.92 + horizon * 0.08, far * 0.65);
		col = mix(col, cc, c * 0.95);
	}
	COLOR = col;
}
