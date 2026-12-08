// 0.2.96: the clouds, shared by the sky (shaders/sky.gdshader: over the sky, in its quarter-resolution pass) and the
// cloud quad (shaders/cloud_front.gdshader: in front of the hills and the ground, which the sky can't draw over).
// The caller declares cloud_col, sun_col and night. SkyCycle sets the sky's; CloudFront copies them across.
uniform float cover = 0.2;         // 0.2.94: the cloud over the country round about (between the weather systems)
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform sampler3D shape3d : repeat_enable, filter_linear;      // 0.2.95: the clouds' shapes (SkyCycle: a 3D noise)
uniform sampler3D detail3d : repeat_enable, filter_linear;     // ... and the billows on them
uniform vec2 drift = vec2(0.0);                                // how far the wind has carried them (m)
// 0.2.142: cloud caps on the windward peaks (SkyCycle finds the peaks): x, z, the summit's height, its radius (m);
// cap_k how humid the trade wind is (0 none .. 1 a thick cap streaming off downwind); wind_dir the way it blows
uniform vec4 caps[6];
uniform float cap_k = 0.0;
uniform vec2 wind_dir = vec2(0.943, 0.33);
// 0.2.142 (Nubis): the shape texture is Perlin-Worley in R and Worley FBM in G B A (tools/sky/make_cloud_noise.py)
uniform float nubis = 0.0;
// 0.2.142: the highest any cloud's top is right now (SkyCycle: a few km, the tropopause only with a storm about):
// the march stops there instead of at TOP_MAX, so its steps are a third as far apart (they banded the clouds)
uniform float top_now = 11500.0;
// 0.2.90: storm cells (Storms): direction (x, z), distance (m), rain core radius (m); strength, flash, seed
uniform vec4 cells[4];
uniform vec4 cellx[4];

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
	if (p.y < BASE - 300.0 || p.y > min(TOP_MAX, top_now)) return 0.0;
	vec4 cv = cover_at(p.xz, p.y, cam);
	if (cv.x < 0.01) return 0.0;
	float base = BASE - 300.0 * cv.z;                  // a storm's base comes down lower
	float hf = (p.y - base) / max(cv.y - base, 1.0);
	if (hf < 0.0 || hf > 1.0) return 0.0;
	// rounded bottoms, tapering tops; a storm's anvil a flat slab at the top
	float grad = smoothstep(0.0, 0.08, hf) * (1.0 - smoothstep(0.55, 1.0, hf) * (1.0 - cv.z * 0.75));
	vec3 q = (p + vec3(drift.x, 0.0, drift.y)) / 5200.0;
	float d;
	if (nubis > 0.5) {
		// 0.2.142, after Nubis: the Perlin-Worley billows, their edges eaten by the Worley FBM, then the cover
		// (coverage remap: the cloudier it is, the more of each billow is cloud)
		vec4 sn = texture(shape3d, q * vec3(1.0, 1.6, 1.0));
		float wf = sn.g * 0.625 + sn.b * 0.25 + sn.a * 0.125;
		float sh = clamp((sn.r - (wf - 1.0)) / (2.0 - wf), 0.0, 1.0);
		float cvr = cv.x * 0.92;
		d = clamp((sh * grad - (1.0 - cvr)) / max(cvr, 0.05), 0.0, 1.0) * cvr;
		if (fine && d > 0.0) {
			vec4 dn = texture(detail3d, p / 1100.0 + vec3(tm * 0.004, -tm * 0.002, 0.0));
			float df = dn.r * 0.625 + dn.g * 0.25 + dn.b * 0.125;
			// wispy underneath, billowing up top
			float dm = mix(df, 1.0 - df, clamp(hf * 6.0, 0.0, 1.0));
			d = clamp((d - dm * 0.3) / (1.0 - dm * 0.3), 0.0, 1.0);
		}
		return d * (1.6 + 0.8 * cv.z);
	}
	float sh = texture(shape3d, q * vec3(1.0, 1.6, 1.0)).r;
	d = clamp((sh * grad - (1.0 - cv.x)) / max(cv.x, 0.05), 0.0, 1.0);
	if (fine && d > 0.0) {
		float dt = texture(detail3d, p / 900.0 + vec3(tm * 0.004, -tm * 0.002, 0.0)).r;
		d = clamp(d - (1.0 - dt) * 0.35 * (1.0 - d), 0.0, 1.0);
	}
	return d * (0.7 + 0.6 * cv.z);
}

vec4 clouds(vec3 ro, vec3 rd, vec3 L, vec3 skycol, float jit, float tm, float tmax, int N, int NL) {
	if (rd.y < -0.02 && ro.y < BASE) return vec4(0.0);
	float t0, t1;
	if (abs(rd.y) < 1e-4) { t0 = 0.0; t1 = 60000.0; }
	else {
		float ta = (BASE - 600.0 - ro.y) / rd.y;
		float tb = (min(TOP_MAX, top_now) - ro.y) / rd.y;
		t0 = max(0.0, min(ta, tb));
		t1 = max(ta, tb);
	}
	t1 = min(t1, min(60000.0, tmax));        // (the cloud quad: no further than the ground there)
	// 0.2.142: a grazing ray through the layer is tens of km of it; the steps spread that far came out as streaks
	// along the horizon. Far enough (the haze has them by then)
	t1 = min(t1, t0 + 32000.0);
	if (t1 <= t0) return vec4(0.0);
	float T = 1.0;
	vec3 acc = vec3(0.0);
	float mu = dot(rd, L);
	float g1 = 0.6, g2 = -0.25;
	float hg = mix((1.0 - g1 * g1) / pow(1.0 + g1 * g1 - 2.0 * g1 * mu, 1.5), (1.0 - g2 * g2) / pow(1.0 + g2 * g2 - 2.0 * g2 * mu, 1.5), 0.35) / 12.566;
	// 0.2.142: the multiple-scattering octaves (Wrenninge's, as in Nubis and Hillaire): each further bounce less
	// extinguished, dimmer and more evenly scattered, so the cloud lights through instead of going grey inside
	float g1b = g1 * 0.5, g2b = g2 * 0.5;
	float hg2 = mix((1.0 - g1b * g1b) / pow(1.0 + g1b * g1b - 2.0 * g1b * mu, 1.5), (1.0 - g2b * g2b) / pow(1.0 + g2b * g2b - 2.0 * g2b * mu, 1.5), 0.35) / 12.566;
	float prev = t0;
	for (int i = 0; i < N; i++) {
		float u = (float(i) + jit) / float(N);
		float t = mix(t0, t1, u * u);                  // finer steps near
		float dt = t - prev;
		prev = t;
		vec3 p = ro + rd * t;
		float d = cloud_d(p, true, ro, tm);
		if (d <= 0.001) continue;
		// the sun through the cloud toward it: NL steps, further apart the fewer there are (the same reach, 2.2 km)
		float od = 0.0;
		float ls = 2250.0 / float(NL * NL);
		for (int k = 1; k <= NL; k++) od += cloud_d(p + L * (float(k * k) * ls), false, ro, tm) * float(2 * k - 1) * ls;
		float sig = 0.0035;
		float beer = exp(-od * sig * 0.85);
		float powder = 1.0 - exp(-d * 6.0);
		float ms = nubis > 0.5 ? (exp(-od * sig * 0.85 * 0.5) * 0.5 * (hg2 * 6.0 + 0.35) + exp(-od * sig * 0.85 * 0.25) * 0.25 * (1.0 / 12.566 * 6.0 + 0.35)) : 0.0;
		vec4 cv = cover_at(p.xz, p.y, ro);
		float hf = clamp((p.y - BASE) / max(cv.y - BASE, 1.0), 0.0, 1.0);
		vec3 amb = mix(skycol * 0.55 + vec3(0.05), cloud_col * 0.9, hf) * mix(1.0, 0.45, cv.z) * mix(1.0, 0.62, cv.w * (1.0 - hf));
		// (0.2.142: the flat bases in the cloud's own shadow: grey underneath, the way a cumulus is)
		if (nubis > 0.5) amb *= mix(0.55, 1.0, smoothstep(0.0, 0.45, hf));
		vec3 Ls = sun_col * (beer * powder * 2.0) * (hg * 6.0 + 0.35) * (1.0 - night) + sun_col * ms * powder * 2.0 * (1.0 - night);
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
vec4 rain_shafts(vec3 ro, vec3 rd, vec3 skycol, float tm, float tmax) {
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
		tb = min(tb, tmax);
		if (tb <= ta) continue;
		float mid = (ta + tb) * 0.5;
		vec3 pm = ro + rd * mid;
		float rr = length(pm.xz - cp) / R;
		float streak = texture(noise, vec2(atan(pm.z - cp.y, pm.x - cp.x) * 1.3 + e.z * 9.0, tm * 0.01)).r;
		float len = (tb - ta) * (1.0 - rr * rr * 0.6);
		A = max(A, (1.0 - exp(-len * 0.0016 * e.x * (0.6 + 0.7 * streak))) * (1.0 - smoothstep(25000.0, 60000.0, mid)));
	}
	// (0.2.96: never a solid wall: you see the hills through heavy rain, greyed)
	A *= 0.6;
	vec3 rc = mix(vec3(0.34, 0.37, 0.42), skycol, 0.35) * mix(1.0, 0.1, night);
	return vec4(rc * A, A);
}


// ---------------------------------------------------------------- 0.2.142: cloud caps on the windward peaks
// The trade wind climbs a peak, cools and cloud forms on the summit: a cap sitting on it, streaming off downwind,
// the air flowing through it (the detail noise carried by the wind) while the cap itself stays put.
float cap_d(vec3 p, float tm) {
	float d = 0.0;
	vec2 wp = vec2(-wind_dir.y, wind_dir.x);
	for (int i = 0; i < 6; i++) {
		vec4 c = caps[i];
		if (c.w <= 0.0) continue;
		vec2 rel = p.xz - c.xy;
		float a = dot(rel, wind_dir);
		float cc = dot(rel, wp);
		float ra = c.w * (a > 0.0 ? 1.0 + 1.6 * cap_k : 0.75);
		float rc = c.w * (0.7 + 0.25 * cap_k);
		float e = a * a / (ra * ra) + cc * cc / (rc * rc);
		if (e > 1.3) continue;
		vec3 qb = (p - vec3(wind_dir.x, 0.0, wind_dir.y) * tm * 7.0) / 1400.0;
		vec4 bn = texture(shape3d, qb);
		e += (0.5 - bn.r) * 0.7;
		if (e > 1.0) continue;
		float base = c.z - 40.0 - 90.0 * cap_k + 50.0 * e + (bn.b - 0.5) * 90.0;
		float roof = c.z + 60.0 + 170.0 * cap_k - 160.0 * e;
		if (p.y < base || p.y > roof) continue;
		float v = smoothstep(base, base + 45.0, p.y) * (1.0 - smoothstep(roof - 60.0, roof, p.y));
		float rad = 1.0 - smoothstep(0.3, 1.0, e);
		vec3 q = (p - vec3(wind_dir.x, 0.0, wind_dir.y) * tm * 7.0) / 380.0;
		vec4 dn = texture(detail3d, q);
		float n = dn.r * 0.6 + dn.g * 0.3 + dn.b * 0.1;
		d = max(d, clamp((v * rad * (0.5 + 0.7 * cap_k) - (1.0 - n) * 0.62 - (1.0 - bn.g) * 0.2) * 2.6, 0.0, 1.0));
	}
	return d;
}

// where the ray's in any cap's reach: [t in, t out] (t out < t in: nowhere)
vec2 cap_span(vec3 ro, vec3 rd) {
	vec2 sp = vec2(1e9, -1e9);
	for (int i = 0; i < 6; i++) {
		vec4 c = caps[i];
		if (c.w <= 0.0) continue;
		float R = c.w * (1.0 + 1.6 * cap_k) + 50.0;
		vec2 o = ro.xz - c.xy - wind_dir * c.w * 0.6 * cap_k;
		vec2 dd = rd.xz;
		float A = dot(dd, dd);
		if (A < 1e-8) {
			if (dot(o, o) < R * R) { sp.x = 0.0; sp.y = max(sp.y, 3000.0); }
			continue;
		}
		float B = dot(o, dd), C = dot(o, o) - R * R;
		float disc = B * B - A * C;
		if (disc <= 0.0) continue;
		float sq = sqrt(disc);
		float ta = (-B - sq) / A, tb = (-B + sq) / A;
		// and between the cap's floor and roof
		float lo = c.z - 200.0, hi = c.z + 300.0;
		if (abs(rd.y) > 1e-5) {
			float t0 = (lo - ro.y) / rd.y, t1 = (hi - ro.y) / rd.y;
			ta = max(ta, min(t0, t1)); tb = min(tb, max(t0, t1));
		} else if (ro.y < lo || ro.y > hi) continue;
		ta = max(ta, 0.0);
		if (tb <= ta) continue;
		sp.x = min(sp.x, ta); sp.y = max(sp.y, tb);
	}
	return sp;
}

vec4 caps_march(vec3 ro, vec3 rd, vec3 L, vec3 skycol, float jit, float tm, float tmax, int N) {
	if (cap_k <= 0.01) return vec4(0.0);
	vec2 sp = cap_span(ro, rd);
	float t0 = sp.x, t1 = min(sp.y, tmax);
	if (t1 <= t0) return vec4(0.0);
	float T = 1.0;
	vec3 acc = vec3(0.0);
	float mu = dot(rd, L);
	float hg = (1.0 - 0.36) / pow(1.0 + 0.36 - 1.2 * mu, 1.5) / 12.566;
	float dt = (t1 - t0) / float(N);
	for (int i = 0; i < N; i++) {
		float t = t0 + (float(i) + jit) * dt;
		vec3 p = ro + rd * t;
		float d = cap_d(p, tm);
		if (d <= 0.001) continue;
		float od = (cap_d(p + L * 60.0, tm) + cap_d(p + L * 180.0, tm)) * 120.0;
		float beer = exp(-od * 0.012);
		vec3 amb = mix(skycol * 0.7 + vec3(0.06), cloud_col * 0.95, 0.5);
		vec3 Lc = sun_col * beer * (hg * 6.0 + 0.4) * 1.6 * (1.0 - night) + amb * 0.75;
		float a = 1.0 - exp(-d * 0.02 * dt);
		acc += T * a * Lc;
		T *= 1.0 - a;
		if (T < 0.03) break;
	}
	return vec4(acc, 1.0 - T);
}
