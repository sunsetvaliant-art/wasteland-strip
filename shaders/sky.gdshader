shader_type sky;
render_mode use_debanding, use_quarter_res_pass;
// 0.2.95: the clouds are volumes out in the world now: marched through in the quarter-resolution pass from where the
// camera is (POSITION), so they've depth and parallax and look right from anywhere: you can fly up into them. Fair
// weather cumulus with rounded tops and flat grey bases over the country; Storms' cells are towers climbing to 11 km
// with their anvils spread downwind, dark bases and rain shafts hanging under them; showers are lower, greyer heaps
// with their rain. Lit by the sun through themselves (dark where the sun's behind a lot of cloud, silver at the edges
// looking toward it), by the sky round them, and from inside by their lightning.
// The sky (0.2.89 rework): an atmosphere rather than a two-colour gradient. Deep blue overhead fading to a pale
// hazy band at the horizon; the sky brightens round the sun (forward scattering) and is a touch deeper opposite it;
// at sunrise and sunset a warm glow spreads along the horizon under the sun with the earth's blue shadow and the
// pink "belt of Venus" on the other side; the sun has a limb-darkened disc and a soft bloom. Stars and the Milky
// Way after dark.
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
uniform sampler3D shape3d : repeat_enable, filter_linear;      // 0.2.95: the clouds' shapes (SkyCycle: a 3D noise)
uniform sampler3D detail3d : repeat_enable, filter_linear;     // ... and the billows on them
uniform vec2 drift = vec2(0.0);                                // how far the wind has carried them (m)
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

// ---------------------------------------------------------------- 0.2.95: the volumetric clouds
const float BASE = 1500.0;
const float TOP_MAX = 11500.0;

// what's over this spot: x how cloudy (0..1), y the tops' height, z a storm (0..1, its anvil and its dark base), w a
// shower
vec4 cover_at(vec2 xz, float y, vec3 cam) {
	vec2 q = (xz + drift) / 16000.0;
	float wn = texture(noise, q).r * 0.65 + texture(noise, q * 2.7 + 0.3).r * 0.35;
	float cv = smoothstep(1.02 - cover, 1.3 - cover, wn + 0.12) * smoothstep(0.0, 0.08, cover);
	float storm = 0.0;
	float shower = 0.0;
	for (int i = 0; i < 4; i++) {
		vec4 c = cells[i];
		vec4 e = cellx[i];
		if (e.x < 0.02 || c.z > 120000.0) continue;
		vec2 cp = cam.xz + c.xy * c.z;
		float R = max(c.w, 1.0);
		float dd = length(xz - cp);
		if (e.w > 0.5) {
			shower = max(shower, min(1.0, e.x * 1.4) * smoothstep(R * 2.2, R * 0.6, dd));
		} else {
			// the anvil spreads out up top, more downwind
			float hf = clamp((y - BASE) / 9000.0, 0.0, 1.0);
			vec2 dw = normalize(vec2(1.0, 0.35));
			float sk = 1.0 + 0.6 * smoothstep(0.7, 0.95, hf) * max(dot(normalize(xz - cp + 1e-3), dw), 0.0);
			float r = R * (1.7 + 3.6 * smoothstep(0.8, 0.95, hf) * sk);
			storm = max(storm, e.x * smoothstep(r * 1.35, r * 0.5, dd));
		}
	}
	float ctop = mix(BASE + 700.0 + 1600.0 * cv, 4800.0, shower);
	ctop = mix(ctop, 10500.0, smoothstep(0.02, 0.25, storm));     // a flat top: the anvil spreads at the tropopause
	return vec4(clamp(max(max(cv, storm), shower * 0.95), 0.0, 1.0), ctop, storm, shower);
}

float cloud_d(vec3 p, bool fine, vec3 cam, float tm) {
	if (p.y < BASE - 300.0 || p.y > TOP_MAX) return 0.0;
	vec4 cv = cover_at(p.xz, p.y, cam);
	if (cv.x < 0.01) return 0.0;
	float base = BASE - 300.0 * cv.z;                  // a storm's base comes down lower
	float hf = (p.y - base) / max(cv.y - base, 1.0);
	if (hf < 0.0 || hf > 1.0) return 0.0;
	// rounded bottoms, tapering tops; a storm's anvil a flat slab at the top
	float grad = smoothstep(0.0, 0.08, hf) * (1.0 - smoothstep(0.55, 1.0, hf) * (1.0 - cv.z * 0.75));
	vec3 q = (p + vec3(drift.x, 0.0, drift.y)) / 5200.0;
	float sh = texture(shape3d, q * vec3(1.0, 1.6, 1.0)).r;
	float d = clamp((sh * grad - (1.0 - cv.x)) / max(cv.x, 0.05), 0.0, 1.0);
	if (fine && d > 0.0) {
		float dt = texture(detail3d, p / 900.0 + vec3(tm * 0.004, -tm * 0.002, 0.0)).r;
		d = clamp(d - (1.0 - dt) * 0.35 * (1.0 - d), 0.0, 1.0);
	}
	return d * (0.7 + 0.6 * cv.z);
}

vec4 clouds(vec3 ro, vec3 rd, vec3 L, vec3 skycol, float jit, float tm) {
	if (rd.y < -0.02 && ro.y < BASE) return vec4(0.0);
	float t0, t1;
	if (abs(rd.y) < 1e-4) { t0 = 0.0; t1 = 60000.0; }
	else {
		float ta = (BASE - 600.0 - ro.y) / rd.y;
		float tb = (TOP_MAX - ro.y) / rd.y;
		t0 = max(0.0, min(ta, tb));
		t1 = max(ta, tb);
	}
	t1 = min(t1, 60000.0);
	if (t1 <= t0) return vec4(0.0);
	const int N = 64;
	float T = 1.0;
	vec3 acc = vec3(0.0);
	float mu = dot(rd, L);
	float g1 = 0.6, g2 = -0.25;
	float hg = mix((1.0 - g1 * g1) / pow(1.0 + g1 * g1 - 2.0 * g1 * mu, 1.5), (1.0 - g2 * g2) / pow(1.0 + g2 * g2 - 2.0 * g2 * mu, 1.5), 0.35) / 12.566;
	float prev = t0;
	for (int i = 0; i < N; i++) {
		float u = (float(i) + jit) / float(N);
		float t = mix(t0, t1, u * u);                  // finer steps near
		float dt = t - prev;
		prev = t;
		vec3 p = ro + rd * t;
		float d = cloud_d(p, true, ro, tm);
		if (d <= 0.001) continue;
		// the sun through the cloud toward it: 5 steps
		float od = 0.0;
		for (int k = 1; k <= 5; k++) od += cloud_d(p + L * (float(k * k) * 90.0), false, ro, tm) * float(2 * k - 1) * 90.0;
		float sig = 0.0035;
		float beer = exp(-od * sig * 0.85);
		float powder = 1.0 - exp(-d * 6.0);
		vec4 cv = cover_at(p.xz, p.y, ro);
		float hf = clamp((p.y - BASE) / max(cv.y - BASE, 1.0), 0.0, 1.0);
		vec3 amb = mix(skycol * 0.55 + vec3(0.05), cloud_col * 0.9, hf) * mix(1.0, 0.45, cv.z) * mix(1.0, 0.62, cv.w * (1.0 - hf));
		vec3 Ls = sun_col * (beer * powder * 2.0) * (hg * 6.0 + 0.35) * (1.0 - night);
		vec3 Lc = Ls + amb * (0.55 + 0.45 * hf);
		// lightning in a storm: the cloud lit from inside round the strike
		for (int c = 0; c < 4; c++) {
			if (cellx[c].y < 0.01) continue;
			vec3 cp = vec3(ro.x + cells[c].x * cells[c].z, 3500.0, ro.z + cells[c].y * cells[c].z);
			Lc += vec3(0.8, 0.85, 1.0) * cellx[c].y * 3.0 * exp(-length(p - cp) / 3500.0);
		}
		float a = 1.0 - exp(-d * sig * dt);
		acc += T * a * Lc;
		T *= 1.0 - a;
		if (T < 0.02) break;
	}
	// far off they melt into the haze
	float far = 1.0 - exp(-max(t0, 0.0) / 38000.0);
	float A = (1.0 - T) * (1.0 - far * 0.85);
	vec3 C = acc * (1.0 - far * 0.85) + skycol * (1.0 - T) * far * 0.5 * 0.0;
	return vec4(C, A);
}

// the rain under the storms and showers: grey shafts from the cloud base to the ground (worked out straight, not marched)
vec4 rain_shafts(vec3 ro, vec3 rd, vec3 skycol, float tm) {
	float A = 0.0;
	for (int i = 0; i < 4; i++) {
		vec4 c = cells[i];
		vec4 e = cellx[i];
		if (e.x < 0.05 || c.z > 90000.0) continue;
		vec2 cp = ro.xz + c.xy * c.z;
		float R = max(c.w, 1.0) * 0.8;
		vec2 o = ro.xz - cp;
		vec2 dir = rd.xz;
		float dl = max(length(dir), 1e-5);
		dir /= dl;
		float b = dot(o, dir);
		float cc = dot(o, o) - R * R;
		float disc = b * b - cc;
		if (disc <= 0.0) continue;
		float sq = sqrt(disc);
		float s0 = max(-b - sq, 0.0), s1 = -b + sq;
		if (s1 <= 0.0) continue;
		// along the ray (horizontal distance s -> t = s / dl); only below the cloud base and above the ground
		float ta = s0 / dl, tb = s1 / dl;
		if (abs(rd.y) > 1e-4) {
			float tg = (0.0 - ro.y) / rd.y, tc = (BASE - 200.0 - ro.y) / rd.y;
			ta = max(ta, min(tg, tc)); tb = min(tb, max(tg, tc));
		}
		if (tb <= ta) continue;
		float mid = (ta + tb) * 0.5;
		vec3 pm = ro + rd * mid;
		float rr = length(pm.xz - cp) / R;
		float streak = texture(noise, vec2(atan(pm.z - cp.y, pm.x - cp.x) * 1.3 + e.z * 9.0, tm * 0.01)).r;
		float len = (tb - ta) * (1.0 - rr * rr * 0.6);
		A = max(A, (1.0 - exp(-len * 0.0016 * e.x * (0.6 + 0.7 * streak))) * (1.0 - smoothstep(25000.0, 60000.0, mid)));
	}
	vec3 rc = mix(vec3(0.34, 0.37, 0.42), skycol, 0.35) * mix(1.0, 0.1, night);
	return vec4(rc * A, A);
}

void sky() {
	if (AT_QUARTER_RES_PASS) {
		vec3 dq = normalize(EYEDIR);
		vec3 Lq = LIGHT0_ENABLED ? LIGHT0_DIRECTION : vec3(0.0, 1.0, 0.0);
		vec3 sk = mix(horizon, top, pow(max(dq.y, 0.0), 0.42));
		float jit = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
		vec4 rs = rain_shafts(POSITION, dq, sk, TIME);
		vec4 cl = clouds(POSITION, dq, Lq, sk, jit, TIME);
		// rain behind the cloud in front of it (nearly always the cloud's the nearer)
		vec3 C = cl.rgb + rs.rgb * (1.0 - cl.a);
		float A = 1.0 - (1.0 - cl.a) * (1.0 - rs.a);
		COLOR = C;
		ALPHA = A;
	} else {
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

	// ---- 0.2.95: the clouds, from the quarter-resolution pass, over everything above
	if (!AT_CUBEMAP_PASS) {
		vec4 cl = QUARTER_RES_COLOR;
		col = col * (1.0 - cl.a) + cl.rgb;
	} else {
		// (the light the world gets from the sky: just how overcast it is here)
		col = mix(col, cloud_col * mix(0.75, 0.35, cover_here) * (1.0 - 0.85 * night), cover_here * 0.8 * smoothstep(-0.05, 0.15, h));
	}
	COLOR = col;
	}
}
