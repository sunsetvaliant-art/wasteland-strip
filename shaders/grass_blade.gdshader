shader_type spatial;
render_mode world_vertex_coords, cull_disabled, diffuse_burley, specular_schlick_ggx;
// Grass blades after Ghost of Tsushima (Eric Wohllaib, GDC 2021 "Procedural Grass in Ghost of Tsushima"), 2Retr0's
// GodotGrass (MIT) and Cain Rademan's Unity-Grass write-up. Thousands of single blades on a GPU-instanced patch, each
// shaped here in the vertex shader.
// 0.2.138, the second go (the first was fat blades spread thin, 4 cm wide at 48 a square metre):
//  - thin blades (8-14 mm at the root), packed close: 180 a square metre near you, 55 further out drawn twice as
//    wide (GoT: half as many, twice as wide, the same cover)
//  - each blade a cubic Bezier: root, a control point up the stem, one leaning over, the tip; the wind and whoever's
//    walking through push the upper two. The near ones have 4 segments with the vertices bunched toward the tip,
//    where the bend is
//  - clumps (GoT): a Voronoi cell every half metre; the blades in one share a height, lean the same way and out from
//    its middle, pulled in toward it, and share a shade (greener or drier)
//  - side-on blades turned toward you a little so they don't go to a hairline (GodotGrass)
//  - the normal rounded across the blade, and eased to the ground's up further off (less shimmer)
//  - colour: dark at the root, olive up the blade, straw where it's dry; matched to the lawn scan under it
//    (ambientCG Grass003) and eased to it at the edge of the grass so the field and the ground are one colour
// The mesh only holds roots (xz in the patch) and per-vertex: UV.x side (-1, 0, 1), UV.y how far up (0..1),
// COLOR.r/g/b per blade random numbers. The ground's height, how much grass, how tall and how dry come from the data
// texture GrassBlades fills round the camera.
global uniform float veg_wind;
uniform highp sampler2D gdata : filter_linear, repeat_disable;     // R height, G density, B tall, A dry
uniform vec4 grect = vec4(0.0, 0.0, 96.0, 1.0);                     // x0, z0, size (m)
uniform sampler2D wind_noise : filter_linear_mipmap, repeat_enable;
uniform vec2 wind_dir = vec2(0.8, 0.6);
uniform float radius = 24.0;
uniform float near_hide = 0.0;                                       // the far patch's blades start here
uniform float width = 0.012;
uniform float widen = 1.0;                                           // the far patch: fewer, wider
uniform float tall = 1.0;
uniform float keep_k = 1.0;
uniform float clump_size = 0.55;
uniform vec4 pushers[8];                                             // xyz, radius (w 0: none)
uniform vec3 col_base : source_color = vec3(0.19, 0.19, 0.08);
uniform vec3 col_green : source_color = vec3(0.37, 0.40, 0.17);
uniform vec3 col_tip : source_color = vec3(0.54, 0.53, 0.29);
uniform vec3 col_dry : source_color = vec3(0.68, 0.60, 0.38);
uniform vec3 col_far : source_color = vec3(0.30, 0.31, 0.15);        // the ground's lawn, seen from a way off
varying vec3 v_col;
varying float v_t;
varying float v_far;

float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
vec2 h22(vec2 p) { return fract(sin(vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)))) * 43758.5453); }

vec3 bez(vec3 a, vec3 b, vec3 c, vec3 d, float t) {
	float u = 1.0 - t;
	return u * u * u * a + 3.0 * u * u * t * b + 3.0 * u * t * t * c + t * t * t * d;
}
vec3 bez_d(vec3 a, vec3 b, vec3 c, vec3 d, float t) {
	float u = 1.0 - t;
	return 3.0 * u * u * (b - a) + 6.0 * u * t * (c - b) + 3.0 * t * t * (d - c);
}

void vertex() {
	vec3 root = VERTEX;
	// the clump this blade's in: the nearest of the jittered cell centres (Voronoi)
	vec2 cp = root.xz / clump_size;
	vec2 ci = floor(cp);
	float best = 9.0;
	vec2 bc = ci;
	vec2 bctr = ci;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 c = ci + vec2(float(i), float(j));
			vec2 ctr = c + h22(c) * 0.9 + 0.05;
			float dd = distance(cp, ctr);
			if (dd < best) { best = dd; bc = c; bctr = ctr; }
		}
	}
	vec2 cctr = bctr * clump_size;
	float c_h = h21(bc + 3.1);              // the clump's height
	float c_a = h21(bc + 7.7) * 6.2831853;  // which way it leans
	float c_d = h21(bc + 1.9);              // how dry
	// pulled in toward the clump's middle
	root.xz = mix(root.xz, cctr, 0.22);
	float t = UV.y;
	vec2 guv = (root.xz - grect.xy) / grect.z;
	vec4 g = vec4(0.0);
	if (guv.x > 0.0 && guv.y > 0.0 && guv.x < 1.0 && guv.y < 1.0) g = texture(gdata, guv);
	float d = distance(root.xz, CAMERA_POSITION_WORLD.xz);
	float keep = g.g * keep_k * (1.0 - smoothstep(radius * 0.7, radius, d)) * smoothstep(near_hide - 1.5, near_hide + 1.5, d);
	// thinned out at the clump's edges a little (a clump reads as a tuft)
	keep *= 1.0 - 0.2 * smoothstep(0.4, 0.8, best);
	if (COLOR.r >= keep) {
		VERTEX = vec3(root.x, -10000.0, root.z);         // not grown here: off below the world, culled
		v_col = vec3(0.0); v_t = 0.0; v_far = 0.0;
	} else {
		float h = (0.16 + 0.5 * (0.35 + 0.65 * c_h) * (0.75 + 0.5 * COLOR.g)) * g.b * tall;
		// the root a little into the ground, more on a slope (the steepness from the data a metre each way)
		vec2 e = vec2(1.0 / grect.z, 0.0);
		float gx = texture(gdata, guv + e.xy).r - g.r, gz = texture(gdata, guv + e.yx).r - g.r;
		float sink = 0.04 + 0.3 * min(length(vec2(gx, gz)), 1.5);
		vec3 base = vec3(root.x, g.r - sink, root.z);
		h += sink;
		// which way it faces and leans: mostly the clump's, and out from its middle
		vec2 outw = root.xz - cctr;
		outw = length(outw) > 0.001 ? normalize(outw) : vec2(1.0, 0.0);
		float a = mix(COLOR.b * 6.2831853, c_a, 0.55);
		vec2 fd2 = normalize(mix(vec2(cos(a), sin(a)), outw, 0.45));
		vec3 fd = vec3(fd2.x, 0.0, fd2.y);                   // the way it leans
		vec3 wd = vec3(-fd.z, 0.0, fd.x);                    // across the blade
		// the wind: gusts sweeping across (a scrolling noise), how hard from the weather, and a flutter
		float wn = texture(wind_noise, root.xz * 0.025 - wind_dir * TIME * 0.09).r;
		float ws = clamp(veg_wind, 0.2, 3.0) * (0.15 + 0.85 * wn);
		vec2 push = wind_dir * ws * 0.38;
		push += wind_dir * sin(TIME * (2.4 + COLOR.g * 2.0) + COLOR.b * 30.0 + wn * 6.0) * 0.05 * ws;
		// pushed aside by whoever walks or drives through
		for (int i = 0; i < 8; i++) {
			vec4 p = pushers[i];
			if (p.w <= 0.0) continue;
			vec2 dp = root.xz - p.xz;
			float dl = length(dp);
			float k = (1.0 - smoothstep(p.w * 0.4, p.w, dl)) * (1.0 - smoothstep(1.5, 3.0, abs(g.r - p.y)));
			if (k > 0.0) push += dp / max(dl, 0.05) * k * 1.6;
		}
		float pl = length(push);
		if (pl > 1.3) push *= 1.3 / pl;
		// the curve: tilt (how far over the tip is) and bend (how much it arcs), then the wind on the top two points
		float tilt = 0.12 + 0.35 * fract(COLOR.r * 17.3) * (0.6 + 0.4 * c_h);
		float bend = 0.15 + 0.25 * fract(COLOR.g * 9.1);
		vec3 up = vec3(0.0, 1.0, 0.0);
		vec3 p0 = base;
		vec3 p3 = base + (up * (1.0 - tilt * 0.6) + fd * tilt) * h;
		vec3 p1 = base + up * h * 0.38;
		vec3 p2 = base + up * h * (0.72 - bend * 0.2) + fd * h * (tilt * 0.4 + bend * 0.25);
		vec3 w3 = vec3(push.x, 0.0, push.y);
		p2 += w3 * h * 0.45;
		p3 += w3 * h * 0.95;
		// keep the tip from going below the ground or stretching (bent over it shortens)
		p3.y -= min(pl, 1.3) * h * 0.38;
		p3.y = max(p3.y, base.y + h * 0.12);
		// the vertices bunched toward the tip, where it bends
		float tt = pow(t, 0.78);
		vec3 pos = bez(p0, p1, p2, p3, tt);
		vec3 tang = normalize(bez_d(p0, p1, p2, p3, max(tt, 0.02)));
		// side-on blades turned toward you a little (GodotGrass): they'd be a hairline otherwise
		vec3 vdir = normalize(pos - CAMERA_POSITION_WORLD);
		vec3 cam_r = normalize(cross(vdir, up));
		float side_on = 1.0 - abs(dot(wd, cam_r));
		vec3 wv = normalize(mix(wd, cam_r * sign(dot(wd, cam_r) + 0.0001), side_on * 0.55));
		float wdt = width * widen * (0.75 + 0.5 * COLOR.g) * pow(1.0 - tt, 0.85) * (1.0 + 0.35 * sin(3.14159 * tt));
		VERTEX = pos + wv * UV.x * wdt;
		// the normal: off the blade's face, rounded across it, eased to straight up further off
		vec3 nf = normalize(cross(wv, tang));
		if (dot(nf, up) < 0.0) nf = -nf;
		nf = normalize(nf + wv * UV.x * 0.6);
		v_far = smoothstep(radius * 0.35, radius * 0.95, d);
		NORMAL = normalize(mix(nf, up, 0.35 + 0.45 * v_far));
		// colour: root dark, olive up it, the tips paler; dry blades and dry clumps straw
		float dry = clamp(g.a + (c_d - 0.5) * 0.55 + (COLOR.g - 0.5) * 0.25, 0.0, 1.0);
		vec3 mid = mix(col_green, col_dry * 0.8, dry * 0.8);
		vec3 tip = mix(col_tip, col_dry, dry);
		vec3 col = mix(col_base, mid, smoothstep(0.0, 0.45, tt));
		col = mix(col, tip, smoothstep(0.5, 1.0, tt));
		col *= 0.88 + 0.24 * fract(COLOR.b * 7.7) + (c_h - 0.5) * 0.1;
		// toward the edge of the grass it takes the ground's colour, so there's no line where the blades stop
		v_col = mix(col, col_far * mix(1.0, 1.25, dry), v_far * 0.6);
		v_t = tt;
	}
}

void fragment() {
	ALBEDO = v_col;
	ROUGHNESS = 0.62;
	SPECULAR = 0.32;
	// light through the blade (it glows backlit)
	BACKLIGHT = v_col * 0.65 * v_t;
	AO = mix(0.55, 1.0, v_t);
	AO_LIGHT_AFFECT = 0.55;
}
