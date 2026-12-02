shader_type spatial;
// 0.2.94: valley fog (scripts/world/valley_fog.gd). A layer of real thickness lying in the valleys: marched through
// along each pixel's line of sight, from the eye to whatever's there (or 12 km), so it's there from a ridge looking
// down on a sea of it as much as in it. Where it is and how deep: assets/world/valley_fog.png (tools/valley_fog.py):
// its top, its floor, and the hour the morning sun first gets onto the ground there. It burns off from the top
// down, starting where the sun reaches it (the slopes facing the sun first, the valley floors under the eastern ridges
// last); where the sun isn't on it yet it's a cold blue-grey, where it is it glows, brightest looking toward the sun.
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D fogmap : filter_linear, repeat_disable;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
uniform vec4 rect = vec4(-10240.0, -20480.0, 35840.0, 35840.0);
uniform float amount = 0.0;          // tonight's fog: 0 none .. 1 the valleys full
uniform float tod = 6.0;
uniform float hold = 0.0;            // 1: the clock's stopped (the Forge): nothing burns
uniform float lag = 2.2;             // hours from the sun reaching it to it gone
uniform float sigma = 0.045;         // per metre, in the thick of it (you see ~60 m)
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_col : source_color = vec3(1.0);
uniform vec3 amb_col : source_color = vec3(0.6, 0.65, 0.72);
uniform float max_dist = 12000.0;
uniform float y_top = 420.0;          // nothing over this

// the fog here: x its top now, y its floor, z how thick (0..1), w the sun on it (0..1)
vec4 cell(vec2 xz, float y) {
	vec2 uv = (xz - rect.xy) / rect.zw;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) return vec4(-1e4, 0.0, 0.0, 0.0);
	vec4 c = texture(fogmap, uv);
	float flo = c.b * 510.0;
	float top = flo + (c.r * 510.0 - flo) * amount;
	float ts = c.g * 6.5 + 5.5;
	// the sun gets to the top of it a little before the ground
	float tl = tod + clamp((y - flo) / max(top - flo, 1.0), 0.0, 1.0) * 0.35;
	float sun = smoothstep(ts - 0.15, ts + 0.15, tl) * step(5.6, tod) * step(tod, 18.4);
	float burn = (1.0 - hold) * clamp((tod - ts - 0.2) / lag, 0.0, 1.0) * step(4.0, tod);
	top = mix(top, flo - 2.0, burn);                        // it thins from the top down
	return vec4(top, flo, c.a * pow(1.0 - burn, 0.6), sun);
}

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

void fragment() {
	float depth = textureLod(depth_tex, SCREEN_UV, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth);
#endif
	vec4 vp = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	vp.xyz /= vp.w;
	vec3 ro = (INV_VIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	// the direction from a point part way in (at the far plane, reversed depth's 0, w is 0)
	vec4 vq = INV_PROJECTION_MATRIX * vec4(ndc.xy, 0.5, 1.0);
	vq.xyz /= vq.w;
	vec3 rd = normalize((INV_VIEW_MATRIX * vec4(vq.xyz, 0.0)).xyz);
	float scene = length(vp.xyz);
	// the sky: nothing there (reversed depth: 0 is the far plane)
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	if (depth >= 0.99999) scene = 1e9;
#else
	if (depth <= 0.0000001) scene = 1e9;
#endif
	if (!(scene < 1e9)) scene = 1e9;
	float tmax = min(scene, max_dist);
	// the slab the fog can be in
	float t0 = 0.0;
	float t1 = tmax;
	if (abs(rd.y) > 1e-4) {
		float ta = (y_top - ro.y) / rd.y;
		float tb = (-20.0 - ro.y) / rd.y;
		t0 = max(0.0, min(ta, tb));
		t1 = min(tmax, max(ta, tb));
	} else if (ro.y > y_top) {
		t1 = -1.0;
	}
	if (t1 <= t0 || amount < 0.001) discard;
	const int N = 28;
	// more of the steps near the eye: t = t0 + (t1 - t0) * u^1.6
	// (interleaved gradient noise, moving a little: smoother than white noise at the fog's edges)
	float jit = fract(52.9829189 * fract(dot(FRAGCOORD.xy + float(int(TIME * 30.0) % 8) * vec2(5.588, 3.712), vec2(0.06711056, 0.00583715))));
	float T = 1.0;
	vec3 acc = vec3(0.0);
	float mu = dot(rd, normalize(sun_dir));
	float phase = 0.35 + 1.3 * pow(max(mu, 0.0), 6.0) + 0.25 * mu;      // forward glow toward the sun
	float prev = t0;
	for (int i = 0; i < N; i++) {
		float u = (float(i) + jit) / float(N);
		float t = t0 + (t1 - t0) * pow(u, 1.6);
		float dt = t - prev;
		prev = t;
		vec3 p = ro + rd * t;
		vec4 c = cell(p.xz, p.y);
		if (c.z <= 0.0) continue;
		// a billowing top: it rolls and breaks a little, more so as it thins
		float n = texture(noise, p.xz / 420.0 + vec2(TIME * 0.0015, TIME * 0.0009)).r;
		float n2 = texture(noise, p.xz / 95.0 - vec2(TIME * 0.003, 0.0)).r;
		float top = c.x + (n - 0.5) * 22.0 + (n2 - 0.5) * 7.0;
		float d = c.z * smoothstep(top + 2.0, top - 10.0, p.y);
		if (d <= 0.0) continue;
		float s = sigma * d * (0.75 + 0.5 * n2);
		float a = 1.0 - exp(-s * dt);
		// light: the sun's glow where it's on it, dimming deeper in; the sky's grey-blue everywhere
		float deep = exp(-max(top - p.y, 0.0) * 0.03);
		vec3 L = amb_col * (0.75 + 0.25 * deep) + sun_col * c.w * phase * (0.35 + 0.65 * deep);
		acc += T * a * L;
		T *= 1.0 - a;
		if (T < 0.02) break;
	}
	float A = 1.0 - T;
	if (A < 0.002) discard;
	ALBEDO = acc / max(A, 1e-4);
	ALPHA = A;
}
