shader_type spatial;
render_mode world_vertex_coords, cull_disabled, diffuse_burley, specular_schlick_ggx;
// 0.2.128: grass blades, after Ghost of Tsushima's (and 2Retr0's GodotGrass, MIT): thousands of single blades on a
// GPU-instanced patch, each shaped here in the vertex shader: random height, facing and lean, a curve that bends
// further with the wind (a scrolling noise for the gusts sweeping across, the weather's veg_wind for how hard), pushed
// aside by you and the cars, and a rounded normal across the blade so it shades like a blade, not a card.
// The mesh only holds roots (xz in the patch) and per-vertex: UV.x side (-1, 0, 1), UV.y how far up (0..1),
// COLOR.r/g/b per blade random numbers. The ground's height, how much grass grows, how tall and how dry come from
// the data texture GrassBlades fills round the camera.
global uniform float veg_wind;
uniform highp sampler2D gdata : filter_linear, repeat_disable;     // R height, G density, B tall, A dry
uniform vec4 grect = vec4(0.0, 0.0, 96.0, 1.0);                     // x0, z0, size (m)
uniform sampler2D wind_noise : filter_linear_mipmap, repeat_enable;
uniform vec2 wind_dir = vec2(0.8, 0.6);
uniform float radius = 24.0;
uniform float near_hide = 0.0;                                       // the far patch's blades start here
uniform float width = 0.04;
uniform float tall = 1.0;
uniform float keep_k = 1.0;                                          // the far patch keeps fewer (it has fewer)
uniform vec4 pushers[8];                                             // xyz, radius (w 0: none)
uniform vec3 col_base : source_color = vec3(0.16, 0.19, 0.08);
uniform vec3 col_green : source_color = vec3(0.30, 0.42, 0.12);
uniform vec3 col_dry : source_color = vec3(0.62, 0.55, 0.30);
varying vec3 v_col;
varying float v_t;

float h21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	vec3 root = VERTEX;
	float t = UV.y;
	v_t = t;
	vec2 guv = (root.xz - grect.xy) / grect.z;
	vec4 g = vec4(0.0);
	if (guv.x > 0.0 && guv.y > 0.0 && guv.x < 1.0 && guv.y < 1.0) g = texture(gdata, guv);
	float d = distance(root.xz, CAMERA_POSITION_WORLD.xz);
	float keep = g.g * keep_k * (1.0 - smoothstep(radius * 0.7, radius, d)) * smoothstep(near_hide - 1.5, near_hide + 1.5, d);
	if (COLOR.r >= keep) {
		VERTEX = vec3(root.x, -10000.0, root.z);         // not grown here: off below the world, culled
	} else {
		float h = (0.22 + 0.38 * COLOR.g) * g.b * tall;
		// 0.2.130: the root a little into the ground, more on a slope (the steepness from the data a metre each way)
		vec2 e = vec2(1.0 / grect.z, 0.0);
		float gx = texture(gdata, guv + e.xy).r - g.r, gz = texture(gdata, guv + e.yx).r - g.r;
		float sink = 0.05 + 0.3 * min(length(vec2(gx, gz)), 1.5);
		g.r -= sink;
		h += sink;
		float a = COLOR.b * 6.2831853;
		vec3 wd = vec3(cos(a), 0.0, sin(a));                 // across the blade
		vec3 fd = vec3(-wd.z, 0.0, wd.x);                    // the way it leans
		// the wind: gusts sweeping across (a scrolling noise), how hard from the weather
		float wn = texture(wind_noise, root.xz * 0.025 - wind_dir * TIME * 0.09).r;
		float ws = clamp(veg_wind, 0.2, 3.0) * (0.15 + 0.85 * wn);
		vec2 bend = wind_dir * ws * 0.45 + fd.xz * (0.12 + 0.3 * fract(COLOR.r * 17.3));
		// a little flutter
		bend += wind_dir * sin(TIME * (2.5 + COLOR.g * 2.0) + COLOR.b * 30.0) * 0.06 * ws;
		// pushed aside by whoever walks or drives through
		for (int i = 0; i < 8; i++) {
			vec4 p = pushers[i];
			if (p.w <= 0.0) continue;
			vec2 dp = root.xz - p.xz;
			float dl = length(dp);
			float k = (1.0 - smoothstep(p.w * 0.4, p.w, dl)) * (1.0 - smoothstep(1.5, 3.0, abs(g.r - p.y)));
			if (k > 0.0) bend += dp / max(dl, 0.05) * k * 1.6;
		}
		float bl = length(bend);
		if (bl > 1.4) bend *= 1.4 / bl;
		// up the blade: a curve over, keeping its length (the bend shortens the height)
		float bt = t * t;
		vec3 up = vec3(bend.x * bt, t * (1.0 - 0.35 * min(bl, 1.4) * t), bend.y * bt) * h;
		float wdt = width * (0.7 + 0.6 * COLOR.g) * (1.0 - t) * (1.0 + step(t, 0.001) * 0.0);
		VERTEX = vec3(root.x, g.r, root.z) + up + wd * UV.x * wdt;
		// the normal: across the blade's face, turned round its sides (rounded), tipped up toward the light
		vec3 tang = normalize(vec3(bend.x * 2.0 * t, 1.0 - 0.7 * min(bl, 1.4) * t, bend.y * 2.0 * t));
		vec3 nf = normalize(cross(wd, tang));
		nf = normalize(nf + wd * UV.x * 0.55);
		NORMAL = normalize(mix(nf, vec3(0.0, 1.0, 0.0), 0.25));
		float dry = clamp(g.a + (h21(floor(root.xz * 0.35)) - 0.5) * 0.35 + (COLOR.g - 0.5) * 0.2, 0.0, 1.0);
		vec3 tip = mix(col_green, col_dry, dry) * (0.85 + 0.3 * fract(COLOR.b * 7.7));
		v_col = mix(col_base, tip, smoothstep(0.0, 0.7, t));
	}
}

void fragment() {
	ALBEDO = v_col;
	ROUGHNESS = 0.75;
	SPECULAR = 0.3;
	BACKLIGHT = v_col * 0.55 * v_t;
	AO = mix(0.45, 1.0, v_t);
	AO_LIGHT_AFFECT = 0.6;
}
