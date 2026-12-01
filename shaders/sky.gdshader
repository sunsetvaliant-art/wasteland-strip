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
uniform float cover = 0.2;
uniform float wind = 1.0;
uniform float dusk = 0.0;          // 0 day .. 1 the sun on the horizon (with clear sky)
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;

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
	float clear = 1.0 - cover;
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
		float az = dot(dh, lh) * 0.5 + 0.5;       // 1 toward the sun's azimuth, 0 away
		float band = exp(-hp * 7.0);
		vec3 glow = mix(vec3(1.0, 0.45, 0.18), vec3(1.0, 0.75, 0.45), exp(-hp * 18.0));
		col = mix(col, glow, band * pow(az, 2.2) * dusk * 0.85);
		// opposite: a blue-grey earth shadow low down, a pink band just above it
		float anti = pow(1.0 - az, 2.0);
		col = mix(col, vec3(0.32, 0.38, 0.55), exp(-hp * 30.0) * anti * dusk * 0.5);
		col = mix(col, vec3(0.85, 0.6, 0.62), exp(-pow((hp - 0.12) * 10.0, 2.0)) * anti * dusk * 0.35);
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
		float bandg = exp(-pow(dot(d, gal) * 3.2, 2.0));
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
		col += (sdisc + sun_col * pow(max(mu, 0.0), 900.0) * 0.9) * (1.0 - cover * 0.92) * (1.0 - night) * smoothstep(-0.02, 0.01, h);
	}

	// ---- the moon: a pale disc with a soft ring of light
	float md = dot(d, normalize(moon_dir));
	float mdisc = smoothstep(0.99925, 0.9995, md);
	float mare = 0.82 + 0.18 * texture(noise, d.xz * 9.0 + d.y * 4.0).r;
	col = mix(col, vec3(0.92, 0.94, 1.0) * mare * 1.3, mdisc * night * (1.0 - cover * 0.75));
	col += vec3(0.5, 0.6, 0.8) * pow(max(md, 0.0), 260.0) * 0.25 * night * clear;

	// ---- clouds on a flat ceiling: the same two layers, lit
	if (h > 0.0) {
		vec2 uv = d.xz / (h + 0.14);
		float t = TIME * 0.0006 * wind;
		float n = cloud_n(uv, t);
		float th = mix(0.68, 0.2, cover);
		float c = smoothstep(th, th + 0.22, n) * smoothstep(0.0, 0.12, h);
		float thick = smoothstep(th + 0.05, th + 0.5, n);
		// self-shadow: a step toward the sun through the layer; denser there = darker here
		vec2 toward = normalize(L.xz + vec2(1e-4)) * 1.6;
		float n2 = cloud_n(uv + toward, t);
		float shade = clamp((n2 - n) * 3.0 + 0.5, 0.0, 1.0);
		vec3 lit = cloud_col;
		vec3 base = cloud_col * mix(0.72, 0.42, cover) * vec3(0.92, 0.95, 1.0);
		vec3 cc = mix(lit, base, clamp(thick * (0.45 + 0.55 * cover) + shade * 0.35 * (1.0 - night), 0.0, 1.0));
		// silver lining: thin edges glow with the sun behind them
		float edge = (1.0 - thick) * c;
		cc += sun_col * (pow(max(mu, 0.0), 10.0) * 1.4 * edge + pow(max(mu, 0.0), 3.0) * 0.12) * (1.0 - night) * (1.0 - 0.6 * cover);
		// dusk lights the undersides warm
		cc = mix(cc, cc * vec3(1.25, 0.75, 0.55) + vec3(0.12, 0.03, 0.0), dusk * 0.6 * (1.0 - thick * 0.5));
		// far away the clouds sink into the horizon haze
		float far = exp(-hp * 9.0);
		cc = mix(cc, col * 0.92 + horizon * 0.08, far * 0.65);
		col = mix(col, cc, c * 0.95);
	}
	COLOR = col;
}
