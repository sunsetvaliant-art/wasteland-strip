shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// 0.2.129: far trees as impostors (after wojtekpil's octahedral impostors / godot-imposter, MIT): each tree's 64 views
// over the upper hemisphere (tools/bake_impostors.gd: assets/veg/imp/trees.png, hemi-octahedral 8 x 8 a kind), the
// four views nearest the way you're looking at it blended, on a card turned to face you. Lit by the game's sun with a
// rounded crown's normal. INSTANCE_CUSTOM: r the kind, g the radius (m), b the tree's turn (0..1), a spare.
uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform float kinds = 8.0;
uniform float grid = 8.0;
uniform vec2 fade_near = vec2(600.0, 680.0);       // where the real trees hand over
uniform vec2 fade_far = vec2(3000.0, 3400.0);
varying vec2 v_cell;
varying float v_kind;
varying float v_keep;

void vertex() {
	vec3 centre = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float r = INSTANCE_CUSTOM.g;
	vec3 to_cam = CAMERA_POSITION_WORLD - centre;
	float dist = length(to_cam);
	vec3 v = to_cam / max(dist, 0.001);
	// in the tree's own frame (it was baked unturned)
	float yaw = INSTANCE_CUSTOM.b * 6.2831853;
	float cy = cos(yaw), sy = sin(yaw);
	vec3 vl = vec3(cy * v.x - sy * v.z, max(v.y, 0.0), sy * v.x + cy * v.z);
	vl = normalize(vl);
	vec2 oc = vl.xz / (abs(vl.x) + abs(vl.y) + abs(vl.z));
	vec2 uo = vec2(oc.x + oc.y, oc.x - oc.y);
	v_cell = (uo * 0.5 + 0.5) * grid - 0.5;
	v_kind = INSTANCE_CUSTOM.r;
	// the card: upright toward you (as it was baked: the camera's up the world's)
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), v));
	if (length(cross(vec3(0.0, 1.0, 0.0), v)) < 0.01) right = vec3(1.0, 0.0, 0.0);
	vec3 up = cross(v, right);
	VERTEX = (right * VERTEX.x + up * VERTEX.y) * r;
	NORMAL = v;
	// hand over from the real trees (tree by tree), and away at the far edge
	float h = fract(sin(dot(centre.xz, vec2(12.9898, 78.233))) * 43758.5453);
	float k = smoothstep(fade_near.x, fade_near.y, dist) * (1.0 - smoothstep(fade_far.x, fade_far.y, dist));
	v_keep = step(h, k);
	if (v_keep < 0.5) VERTEX = vec3(0.0, -100000.0, 0.0);
}

vec4 view_at(vec2 cell, vec2 uv) {
	vec2 c = clamp(cell, vec2(0.0), vec2(grid - 1.0));
	vec2 a = vec2((v_kind * grid + c.x + clamp(uv.x, 0.02, 0.98)) / (grid * kinds), (c.y + clamp(uv.y, 0.02, 0.98)) / grid);
	return texture(atlas, a);
}

void fragment() {
	vec2 i0 = floor(v_cell);
	vec2 f = v_cell - i0;
	vec4 c = view_at(i0, UV) * (1.0 - f.x) * (1.0 - f.y) + view_at(i0 + vec2(1.0, 0.0), UV) * f.x * (1.0 - f.y)
		+ view_at(i0 + vec2(0.0, 1.0), UV) * (1.0 - f.x) * f.y + view_at(i0 + vec2(1.0, 1.0), UV) * f.x * f.y;
	if (c.a < 0.42) discard;
	ALBEDO = c.rgb * 0.92;
	// a rounded crown: the normal bulges out from the card's middle
	vec2 p = UV * 2.0 - 1.0;
	NORMAL = normalize(vec3(p.x * 0.7, -p.y * 0.5 + 0.3, 1.0));
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	BACKLIGHT = ALBEDO * 0.25;
}
