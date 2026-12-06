shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_disabled, specular_schlick_ggx;
// 0.2.102: the island's sea, in 3D. A grid round the camera (scripts/world/ocean.gd) moved by:
//  - the open ocean: six Gerstner waves (the trade-wind swell from the east-south-east, a crossing swell, wind chop),
//    the same sum Ocean.height() floats the boats on, smaller in the lee of the island (sea_depth.png alpha)
//  - the surf: a train of swell lines following the shape of the coast (they bend round the points), growing as the
//    water shoals, leaning forward and peaking, breaking where the water's about as deep as the wave is high (on the
//    bar, then again at the beach), white water rolling in after it, running up the sand as swash
// The far sheet (is_far) draws the same water flat past the grid.
uniform sampler2D depth_tex : hint_depth_texture, filter_linear_mipmap;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D dist_tex : filter_nearest, repeat_disable;       // sea_dist.png: RG 16-bit sqrt(m out / 4000), B m inland
uniform vec4 dist_rect = vec4(-10240.0, -10240.0, 15360.0, 15360.0);
uniform sampler2D sea_tex : filter_linear, repeat_disable;         // sea_depth.png: G sqrt(depth / 60), A open to the swell
uniform sampler2D ripple_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D foam_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform bool is_far = false;
uniform float grid_r = 2400.0;          // the grid's reach (the far sheet starts there)
uniform vec3 cam = vec3(0.0);
uniform float swell = 1.0;              // the weather: 0.6 calm .. 1.7 a storm (SkyCycle)
uniform vec4 waves[6];                   // dir x, dir z, wavelength, amplitude
uniform float steep_q = 0.55;
uniform vec3 sand_tint : source_color = vec3(0.86, 0.98, 0.95);
uniform vec3 shallow : source_color = vec3(0.2, 0.74, 0.70);
uniform vec3 mid : source_color = vec3(0.04, 0.45, 0.58);
uniform vec3 deep : source_color = vec3(0.012, 0.10, 0.22);
uniform float clarity = 3.4;
uniform vec3 sky_tint : source_color = vec3(0.52, 0.66, 0.8);
global uniform float ocean_t;
// 0.2.121: the FFT waves (scripts/world/ocean_fft.gd): per cascade xyz displacement, and (dh/dx, dh/dz, , foam)
uniform bool fft_on = false;
uniform sampler2DArray fft_disp : filter_linear, repeat_enable;
uniform sampler2DArray fft_nrm : filter_linear_mipmap, repeat_enable;
uniform vec4 fft_scales[3];
uniform float fft_k = 1.0;
varying float v_open;
varying vec2 v_q;

vec2 _e(ivec2 c, ivec2 sz) {
	vec3 t = texelFetch(dist_tex, clamp(c, ivec2(0), sz - 1), 0).rgb;
	return vec2((floor(t.r * 255.0 + 0.5) * 256.0 + floor(t.g * 255.0 + 0.5)) / 65535.0, t.b * 255.0);
}
// metres out from the land, metres inland
vec2 out_dist(vec2 p) {
	vec2 uv = (p - dist_rect.xy) / dist_rect.zw;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) return vec2(4000.0, 0.0);
	ivec2 sz = textureSize(dist_tex, 0);
	vec2 f = uv * vec2(sz) - 0.5;
	ivec2 c = ivec2(floor(f));
	vec2 w = f - floor(f);
	vec2 e = mix(mix(_e(c, sz), _e(c + ivec2(1, 0), sz), w.x), mix(_e(c + ivec2(0, 1), sz), _e(c + ivec2(1, 1), sz), w.x), w.y);
	return vec2(e.x * e.x * 4000.0, e.y);
}
// depth of water at rest (m) and how open to the swell (0 in the lee .. 1)
vec2 sea_at(vec2 p) {
	vec2 uv = (p - dist_rect.xy) / dist_rect.zw;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) return vec2(60.0, 1.0);
	vec4 s = textureLod(sea_tex, uv, 0.0);
	return vec2(s.g * s.g * 60.0, s.a);
}
float hash2(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float vnoise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x), mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

varying vec3 wpos;
varying vec3 wnrm;
varying float v_foam;
varying float v_swash;     // 0.2.127: where this spot is in the run-up: 0 the bore just arrived ... 1 drained away
varying float v_d;
varying float v_dep;

// the surf: height and slope (along the way out to sea) for a point d m out, depth dep, at time t
// returns (height, d height / d distance-out, breaking 0..1, phase)
vec4 surf(vec2 q, float d, float dep, float expo, float t) {
	float dd = max(d, 2.0);
	float warp = (vnoise(q / 380.0) - 0.5) * 2.4 + (vnoise(q / 1300.0 + 7.0) - 0.5) * 3.0;
	float ph = 0.5 * sqrt(dd) + t / 9.0 + warp;
	float group = 0.55 + 0.45 * sin((ph / 5.3 + vnoise(q / 900.0)) * 6.2831);      // sets
	float H0 = 1.15 * expo * swell * group;                                        // the swell's height out deep
	// shoaling: higher as it comes in (Green's law), then broken: no higher than ~0.6 of the depth
	float sh = H0 * clamp(pow(6.0 / max(dep, 0.4), 0.25), 0.8, 1.5);
	float lim = 0.62 * max(dep, 0.0) + 0.06;
	float brk = smoothstep(0.85, 1.15, sh / max(lim, 0.01));
	float H = min(sh, mix(sh, lim, brk));
	H *= smoothstep(1.0, 8.0, d) * (1.0 - smoothstep(380.0, 650.0, d));
	// a peaked, forward-leaning crest: steep face toward the beach
	float s = sin(ph * 6.2831 + 0.55 * sin(ph * 6.2831));
	float pk = pow(0.5 + 0.5 * s, 2.0 + 2.5 * smoothstep(0.4, 1.0, sh / max(lim, 0.01)));
	float h = H * (pk - 0.28);
	float dh = H * 6.2831 * 0.25 / sqrt(dd) * cos(ph * 6.2831) * (0.5 + 0.5 * s);
	return vec4(h, dh, brk * smoothstep(0.55, 0.95, pk) * step(0.01, H), ph);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 q = wpos.xz;
	float t = ocean_t;
	float camd = length(q - cam.xz);
	vec2 od = out_dist(q);
	vec2 sa = sea_at(q);
	float d = od.x, dep = sa.x, expo = mix(0.25, 1.0, sa.y);
	v_d = d; v_dep = dep;
	vec3 disp = vec3(0.0);
	vec3 n = vec3(0.0, 1.0, 0.0);
	float foam = 0.0;
	v_open = 0.0;
	v_swash = 1.0;
	if (!is_far) {
		// open ocean: Gerstner, fading as it comes into the shallows (the surf takes over) and with distance from
		// the camera for the short ones (the grid gets coarse)
		float open = smoothstep(4.0, 14.0, dep) * smoothstep(60.0, 260.0, d);
		vec2 gsum = vec2(0.0);
		float crest = 0.0;
		v_open = swell * expo * open;
		if (fft_on) {
			// the spectrum's waves; the short cascades fade out with distance where the grid's too coarse for them.
			// Each cascade feels the bottom once the water's shallower than about half its waves' length (Crest's
			// rule): the long swell goes first coming onto the shelf, the chop lasts into the shallows; inside ~30 m
			// of the beach our surf model has it
			// (0.2.122: carried right in to the beach: the swell shoals and slows but keeps coming, and runs on in
			// under the surf rather than stopping 30 m out)
			float ofs = smoothstep(2.0, 30.0, d);
			for (int i = 0; i < 3; i++) {
				vec4 sc = fft_scales[i];
				float L = 0.2 / sc.x;
				// (0.2.123: a sheltered harbour stays calm, and no wave stands taller than the water's deep: jetties
				// and moored boats were going under in Port Kinsale)
				float A = swell * expo * expo * ofs * mix(0.4, 1.0, smoothstep(0.0, 1.0, dep / (0.5 * L))) * clamp(dep / 8.0, 0.12, 1.0) * fft_k * sc.z * (1.0 - smoothstep(1.0 / sc.x * 3.0, 1.0 / sc.x * 9.0, camd));
				vec3 dv = textureLod(fft_disp, vec3(q * sc.xy, float(i)), 0.0).xyz;
				disp += dv * A;
				crest += max(dv.y, 0.0) * A * 0.3;
			}
		} else
		for (int i = 0; i < 6; i++) {
			vec4 w = waves[i];
			float k = 6.2831 / w.z;
			float om = sqrt(9.81 * k);
			float A = w.w * swell * expo * open * (1.0 - smoothstep(w.z * 9.0, w.z * 22.0, camd));
			float th = k * dot(w.xy, q) - om * t + float(i) * 1.7;
			float c = cos(th), s = sin(th);
			disp.x += -steep_q * A * w.x * s;
			disp.z += -steep_q * A * w.y * s;
			disp.y += A * c;
			gsum += -A * k * w.xy * s;
			crest += A * c * k;
		}
		// the surf near the shore
		float e5 = 6.0;
		vec2 gd = vec2(out_dist(q + vec2(e5, 0.0)).x - d, out_dist(q + vec2(0.0, e5)).x - d) / e5;
		vec4 sf = surf(q, d, dep, expo, t);
		float near = 1.0 - smoothstep(900.0, 1600.0, camd);
		disp.y += sf.x * near;
		// the crest leans in toward the beach as it breaks
		disp.xz += -gd * sf.x * 0.6 * smoothstep(0.3, 1.0, sf.z) * near;
		gsum += gd * sf.y * near;
		n = normalize(vec3(-gsum.x, 1.0, -gsum.y));
		foam = clamp(sf.z * near + smoothstep(0.32, 0.55, crest) * open * 0.6, 0.0, 1.0);
		// the swash at the very edge: a slow heave up and back the sand
		// 0.2.120: and the run-up behind each broken wave, washing up the sand and draining back (it moves the
		// water's edge a metre or two up and down the beach, so it doesn't sit along the ground's 5 m facets)
		// 0.2.127 (after Crest's shoreline: the foam is made where the wave breaks and runs up, then it thins and fades as
		// the water drains): each broken wave's bore runs up the sand fast, hangs, and drains back slowly. Its height
		// with the swell and the beach's exposure; the waves arrive later the further in, and not all along the
		// beach at once
		float per = 9.0;
		float ph = fract(t / per - sqrt(max(d, 0.0)) / 9.0 + q.x * 0.0011 + q.y * 0.0007 + 0.15 * sin(q.x * 0.013 + q.y * 0.009));
		float rise = smoothstep(0.0, 0.12, ph);
		float drain = pow(1.0 - smoothstep(0.12, 1.0, ph), 1.6);
		float runup = (0.18 + 0.34 * swell * expo) * rise * drain;
		float sw = runup - 0.06 + 0.04 * sin(t * 0.41 + q.x * 0.0017 + 1.3);
		v_swash = ph;
		disp.y += sw * (1.0 - smoothstep(0.0, 25.0, d));
	}
	VERTEX += disp;
	wpos += disp;
	v_q = wpos.xz - disp.xz;
	wnrm = n;
	v_foam = foam;
}

vec3 ripple(vec2 q, float t) {
	q = mod(q, 4096.0);
	vec3 a = texture(ripple_tex, q / 23.0 + vec2(t * 0.011, t * 0.004)).rgb * 2.0 - 1.0;
	vec3 b = texture(ripple_tex, q / 9.0 - vec2(t * 0.007, t * 0.019)).rgb * 2.0 - 1.0;
	vec3 c = texture(ripple_tex, q / 3.1 + vec2(-t * 0.03, t * 0.024)).rgb * 2.0 - 1.0;
	return vec3((a.xy * 0.5 + b.xy * 0.35 + c.xy * 0.2) * 0.35, 0.0);
}

void fragment() {
	float t = ocean_t;
	vec2 q = wpos.xz;
	float camd = length(q - cam.xz);
	if (is_far && camd < grid_r * 0.97) discard;
	if (!is_far && camd > grid_r) discard;
	// the generated sea bed's depth here (per pixel: the far sheet's a few huge triangles, and it's a floor for what the
	// depth buffer says, which some renderers give poorly at a low angle)
	float sd_d = out_dist(q).x, sd_dep = sea_at(q).x;
	vec3 r = ripple(q, t);
	// 0.2.121: the FFT's slopes per pixel (and where its waves fold over: foam)
	vec3 fg = vec3(0.0);
	if (fft_on && !is_far) {
		float A = clamp(v_open, 0.0, 2.0) * fft_k;
		for (int i = 0; i < 3; i++) {
			vec4 sc = fft_scales[i];
			fg += texture(fft_nrm, vec3(v_q * sc.xy, float(i))).xyw * vec3(sc.ww * A, min(A, 1.0));
		}
	}
	vec3 n = normalize(wnrm + vec3(-fg.x, 0.0, -fg.y) + vec3(r.x, 0.0, r.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float zb = texture(depth_tex, SCREEN_UV).r;
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, zb, 1.0);
	v.xyz /= v.w;
	float thick = max(0.0, VERTEX.z - v.z);
	vec3 bed_w = (INV_VIEW_MATRIX * vec4(v.xyz, 1.0)).xyz;
	vec3 surf_w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float vdep = max(0.0, surf_w.y - bed_w.y);
	float fade = clamp(1.0 + VERTEX.z / 900.0, 0.0, 1.0);
	float depth = max(mix(sd_dep, max(vdep, 0.0), fade), sd_dep * 0.9);
	vdep = max(vdep, sd_dep - 0.25);
	vec2 ruv = SCREEN_UV + n.xz * 0.015 * clamp(depth, 0.0, 1.0);
	vec3 under = texture(screen_tex, ruv).rgb;
	float k = 1.0 - exp(-depth / clarity);
	vec3 wc = mix(shallow, mid, smoothstep(2.0, 9.0, depth));
	wc = mix(wc, deep, smoothstep(8.0, 30.0, depth));
	wc *= 0.9 + 0.2 * vnoise(q / 650.0 + vec2(t * 0.004, 0.0));
	// light through the crest of a wave: greener where it's thin and steep
	wc = mix(wc, vec3(0.1, 0.55, 0.45), clamp((1.0 - wnrm.y) * 3.0, 0.0, 0.5) * (1.0 - k * 0.5));
	vec3 col = mix(under * sand_tint, wc, k);
	// foam: breaking crests, the white water rolling in behind (it lingers and fades), lace, the edge
	float fn = texture(foam_tex, mod(q, 4096.0) / 3.0 + vec2(t * 0.03, -t * 0.02)).r;
	float fn2 = texture(foam_tex, mod(q, 4096.0) / 11.0 - vec2(t * 0.01, t * 0.015)).r;
	float lace = smoothstep(0.38, 0.8, fn2) * (0.4 + 0.6 * fn);
	float surfzone = smoothstep(0.0, 2.0, sd_d) * (1.0 - smoothstep(30.0, 160.0, sd_d)) * smoothstep(0.2, 1.2, 2.5 - sd_dep);
	// (0.2.127: the lace over the surf zone comes and goes with the broken waves instead of sitting there)
	float white = clamp(v_foam * 1.3 + surfzone * 0.18 * lace * swell * (0.3 + 0.7 * smoothstep(0.05, 0.5, v_foam)), 0.0, 1.0);
	// 0.2.120: a wider soft edge (the 5 m facets of the ground used to show as a hard zig-zag where the water met it)
	// with a band of thin foam and wet glaze along it
	float edge = smoothstep(0.004, 0.05, vdep) * (1.0 - smoothstep(0.1, 0.32, vdep)) * fade;
	// 0.2.127: the edge's foam is the run-up's: bright and thick as the bore arrives, breaking into lace as it drains,
	// gone by the time the next one comes (it used to be a white line that never changed)
	float age = v_swash;
	float edge_foam = edge * (1.0 - smoothstep(0.35, 0.95, age)) * mix(1.0, lace * 1.6, smoothstep(0.08, 0.6, age));
	float foam = clamp(white * (0.55 + 0.6 * lace) + edge_foam * (0.6 + 0.5 * fn), 0.0, 1.0);
	// (0.2.122: the FFT's foam only where its waves really fold: it was a blotchy white sheet over the shallows)
	foam = max(foam, smoothstep(0.45, 1.2, fg.z * 0.75) * lace * 0.55);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	col = mix(col, sky_tint, fres * 0.55);
	ALBEDO = mix(col, vec3(0.93, 0.96, 0.96), foam * 0.9);
	ROUGHNESS = 0.08 + foam * 0.55;
	SPECULAR = 0.15;
	ALPHA = mix(1.0, smoothstep(0.0, 0.18, vdep + fn * 0.04), fade);
}
