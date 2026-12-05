class_name SoftPatch
extends MeshInstance3D
## 0.2.110: SoftGround's give, everywhere the terrain is soft (beach sand, wet sand, river and cane mud, both worlds).
## The ground is cut into 16 m tiles; a tile wakes up the first time a tyre presses on soft ground in it and keeps a
## 10 cm depth grid like the old test strips: tyres press it down to where they settle, spinning ones dig, the sides
## heap up, and the ruts stay till the tile's recycled (the oldest-touched go first past MAX).
## Drawing: the terrain still draws the untouched ground. The tile's mesh only shows where it's been pressed or heaped,
## and it's drawn after the terrain with its own depth test: a rut's floor is below the terrain, so it's tested where
## the eye ray crosses the untouched surface instead (anything in front of that hides it; a tyre sat down in the rut
## shows through it). So no holes, no seams, and the terrain's own texture around it.

const TILE := 16.0
const CELL := 0.1
const N := 161                      # cells across a tile (both edges included: neighbours share their edge row)
const MAX := 32
const NEAR := 220.0                 # only near the camera; further out it's the plain settle()

static var tiles := {}              # Vector2i -> SoftPatch
static var _mesh: ArrayMesh
static var _sh: Shader
static var _clock := 0

var key := Vector2i.ZERO
var depth := PackedFloat32Array()
var touched := 0
var _img: Image
var _tex: ImageTexture
var _dirty := false
var _t := 0.0

static func on() -> bool:
	return OS.get_environment("SOFT_OFF") == ""

static func _main() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.current_scene if tree else null

static func _near(p: Vector3) -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null: return false
	var cam := tree.root.get_camera_3d()
	return cam != null and cam.global_position.distance_to(p) < NEAR

static func _key(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / TILE), floori(z / TILE))

static func _tile(k: Vector2i) -> SoftPatch:
	var sp = tiles.get(k)
	if sp != null and is_instance_valid(sp): return sp
	tiles.erase(k)
	return null

## How far the ground's been pressed here (m; 0.2.120: negative on a berm, up to 15 cm, which a tyre rides up on), or -9 if
## there's no tile here
static func depth_at(p: Vector3) -> float:
	var sp := _tile(_key(p.x, p.z))
	if sp == null: return -9.0
	var i := roundi((p.x - sp.position.x) / CELL)
	var j := roundi((p.z - sp.position.z) / CELL)
	if i < 0 or j < 0 or i >= N or j >= N: return -9.0
	return maxf(sp.depth[j * N + i], -0.15)

## A tyre pressing on soft terrain of kind k (SoftGround.TYPES), swept from where it pressed last step (prev). Returns how deep it sits, or -1 if it's too far from
## the camera to bother (the caller falls back to settle()).
static func press(k: String, p: Vector3, prev: Vector3, load_n: float, psi: float, r: float, b: float, slip: float, dt: float) -> float:
	if not SoftGround.TYPES.has(k) or not _near(p): return -1.0
	var t: Dictionary = SoftGround.TYPES[k]
	var hard := float(t.max)
	var eq := SoftGround.sink_eq(k, load_n, psi, b)
	# 0.2.120: where what's pressed out goes (to the sides of the tyre, off the way it's going), and how steep it stands
	var sl: Dictionary = SoftGround.SOIL[k]
	var bulk := float(sl.bulk)
	var rep := tan(deg_to_rad(float(sl.repose))) * CELL
	var fwd := Vector2(p.x - prev.x, p.z - prev.z)
	fwd = fwd.normalized() if fwd.length() > 0.001 else Vector2(1, 0)
	var dig := float(t.dig) * absf(slip) * dt * clampf(load_n / 3000.0, 0.3, 2.0)
	var hw := maxi(1, roundi(b * 0.5 / CELL))
	# every tile the footprint (and its heaped edge) reaches
	var reach := float(hw + 2) * CELL
	if prev.distance_to(p) > 2.0: prev = p                    # jumped (a reset or a teleport): no streak
	var k0 := _key(minf(p.x, prev.x) - reach, minf(p.z, prev.z) - reach)
	var k1 := _key(maxf(p.x, prev.x) + reach, maxf(p.z, prev.z) + reach)
	var out := -1.0
	_clock += 1
	for kz in range(k0.y, k1.y + 1):
		for kx in range(k0.x, k1.x + 1):
			var sp := _tile(Vector2i(kx, kz))
			if sp == null: sp = _make(Vector2i(kx, kz))
			if sp == null: continue
			var steps := maxi(1, ceili(prev.distance_to(p) / CELL))
			var d := 0.0
			for st in range(1, steps + 1):
				d = sp._press(prev.lerp(p, float(st) / float(steps)), eq, dig / float(steps), hard, hw, fwd, bulk, rep)
			if Vector2i(kx, kz) == _key(p.x, p.z): out = d
	return out

static func _make(k: Vector2i) -> SoftPatch:
	var main := _main()
	if main == null or not main.has_method("height_at"): return null
	if tiles.size() >= MAX:
		# recycle the one touched longest ago
		var old: Vector2i = tiles.keys()[0]
		for kk in tiles:
			var o = tiles[kk]
			if not is_instance_valid(o): old = kk; break
			if (o as SoftPatch).touched < (tiles[old] as SoftPatch).touched: old = kk
		var o2 = tiles[old]
		tiles.erase(old)
		if is_instance_valid(o2): (o2 as Node).queue_free()
	var sp := SoftPatch.new()
	sp.key = k
	sp.name = "SoftPatch_%d_%d" % [k.x, k.y]
	main.add_child(sp)
	sp.position = Vector3(float(k.x) * TILE, 0.0, float(k.y) * TILE)
	sp._build(main)
	tiles[k] = sp
	return sp

## Drop every tile (a new game or a world change)
static func clear() -> void:
	for kk in tiles:
		var o = tiles[kk]
		if is_instance_valid(o): (o as Node).queue_free()
	tiles.clear()

func _build(main: Node) -> void:
	depth.resize(N * N)
	depth.fill(0.0)
	# the untouched surface every metre (where the eye ray crosses it), and what the terrain's painted there
	var m := int(TILE) + 1
	var base := PackedFloat32Array(); base.resize(m * m)
	var lo := INF; var hi := -INF
	for j in m:
		for i in m:
			var h := float(main.height_at(position.x + float(i), position.z + float(j)))
			base[j * m + i] = h
			lo = minf(lo, h); hi = maxf(hi, h)
	var ids := PackedByteArray(); ids.resize(16 * 16)
	var terr = main.get("terrain")
	for j in 16:
		for i in 16:
			var id := 4
			if terr and terr.data:
				var tv: Vector3 = terr.data.get_texture_id(Vector3(position.x + float(i) + 0.5, 0.0, position.z + float(j) + 0.5))
				if not is_nan(tv.x): id = int(tv.y) if tv.z > 0.5 else int(tv.x)
			ids[j * 16 + i] = clampi(id, 0, 15)
	var base_tex := ImageTexture.create_from_image(Image.create_from_data(m, m, false, Image.FORMAT_RF, base.to_byte_array()))
	var id_tex := ImageTexture.create_from_image(Image.create_from_data(16, 16, false, Image.FORMAT_R8, ids))
	_img = Image.create_from_data(N, N, false, Image.FORMAT_RF, depth.to_byte_array())
	_tex = ImageTexture.create_from_image(_img)
	mesh = _grid()
	custom_aabb = AABB(Vector3(0, lo - 1.0, 0), Vector3(TILE, hi - lo + 2.0, TILE))
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end = 160.0
	var mat := ShaderMaterial.new()
	mat.shader = _shader()
	mat.set_shader_parameter("depth_tex", _tex)
	mat.set_shader_parameter("base_tex", base_tex)
	mat.set_shader_parameter("id_tex", id_tex)
	var uvs := PackedFloat32Array(); uvs.resize(16); uvs.fill(0.5)
	var us = main.get("UV_SCALE")
	if us is Array:
		for i in mini((us as Array).size(), 16): uvs[i] = float(us[i])
	mat.set_shader_parameter("uvs", uvs)
	var vs := 1.0
	if terr and "vertex_spacing" in terr: vs = float(terr.vertex_spacing)
	mat.set_shader_parameter("vdens", 1.0 / maxf(vs, 0.1))
	material_override = mat
	# the terrain's own ground textures (the same array its shader samples), so a rut's the sand it's pressed in
	if terr and terr.assets and terr.assets.has_method("get_albedo_array_rid"):
		var rid: RID = terr.assets.get_albedo_array_rid()
		if rid.is_valid(): RenderingServer.material_set_param(mat.get_rid(), "alb", rid)
	touched = _clock

static func _grid() -> ArrayMesh:
	if _mesh: return _mesh
	var v := PackedVector3Array(); v.resize(N * N)
	for j in N:
		for i in N:
			v[j * N + i] = Vector3(float(i) * CELL, 0.0, float(j) * CELL)
	var idx := PackedInt32Array(); idx.resize((N - 1) * (N - 1) * 6)
	var c := 0
	for j in N - 1:
		for i in N - 1:
			var a := j * N + i
			idx[c] = a; idx[c + 1] = a + 1; idx[c + 2] = a + N
			idx[c + 3] = a + 1; idx[c + 4] = a + N + 1; idx[c + 5] = a + N
			c += 6
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_INDEX] = idx
	_mesh = ArrayMesh.new()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return _mesh

## 0.2.120: one step of a tyre: the patch pressed down to where it settles (deeper while it spins), and what it
## pressed out of the way pushed up into a berm each side of it (most of it in loose sand and in mud; firm ground
## packs down instead). The walls and heaps slump to the soil's angle of repose in _process.
const BERM := [0.45, 0.33, 0.22]
var _rect := Rect2i()
var _rep := 0.06
var _hard := 0.5
func _press(p: Vector3, eq: float, dig: float, hard: float, hw: int, fwd := Vector2(1, 0), bulk := 0.5, rep := 0.06) -> float:
	var ci := roundi((p.x - position.x) / CELL)
	var cj := roundi((p.z - position.z) / CELL)
	touched = _clock
	_rep = rep
	_hard = hard
	var here := 0.0
	if ci >= 0 and cj >= 0 and ci < N and cj < N: here = depth[cj * N + ci]
	var settle := minf(maxf(here, eq), hard + 0.05)
	var want := minf(settle + dig, hard + 0.05)
	# what a spinning tyre digs mostly goes up as spray, thrown well clear (a little falls beside it): only what the
	# patch presses aside builds the berms
	var dug_k := 0.3 if dig > 0.0 and want > settle + 1e-5 else 1.0
	var moved := 0.0
	for dj in range(-hw, hw + 1):
		var j := cj + dj
		if j < 0 or j >= N: continue
		for di in range(-hw, hw + 1):
			var i := ci + di
			if i < 0 or i >= N: continue
			var k := j * N + i
			# a round-ish footprint: full depth under the middle, easing off to the shoulders
			var f := 1.0 - 0.35 * pow(float(maxi(absi(di), absi(dj))) / float(hw + 1), 2.0)
			var w2 := want * f
			if depth[k] < w2:
				var nd := lerpf(depth[k], w2, 0.6)
				moved += nd - depth[k]
				depth[k] = nd
	if moved > 0.0 and bulk > 0.0:
		# the berms: out to the sides, square to the way it's rolling, along the patch's length
		var side := Vector2(-fwd.y, fwd.x)
		var per := minf(moved * bulk * dug_k * 0.5 / float(2 * hw + 1), 0.004)
		for sgn in [-1.0, 1.0]:
			for o in 3:
				var off: Vector2 = side * sgn * float(hw + 1 + o)
				for a in range(-hw, hw + 1):
					var q: Vector2 = off + fwd * float(a)
					var i3 := ci + roundi(q.x); var j3 := cj + roundi(q.y)
					if i3 < 0 or j3 < 0 or i3 >= N or j3 >= N: continue
					depth[j3 * N + i3] -= per * float(BERM[o])
	var r := Rect2i(ci - hw - 4, cj - hw - 4, 2 * hw + 9, 2 * hw + 9)
	_rect = r if not _dirty or _rect.size == Vector2i.ZERO else _rect.merge(r)
	_dirty = true
	if ci < 0 or cj < 0 or ci >= N or cj >= N: return 0.0
	return maxf(depth[cj * N + ci], 0.0)

func _process(dt: float) -> void:
	if not _dirty: return
	_t -= dt
	if _t > 0.0: return
	_t = 0.08
	_dirty = false
	_slump()
	_rect = Rect2i()
	_img.set_data(N, N, false, Image.FORMAT_RF, depth.to_byte_array())
	_tex.update(_img)

## The walls of the ruts and the berms settle to the soil's angle of repose: wherever a cell stands more than that
## over its neighbour, the difference slides down into it (what's moved is kept: a slumping wall fills its rut in a
## little). Over just what's been touched since last time.
func _slump() -> void:
	var r := _rect.intersection(Rect2i(1, 1, N - 2, N - 2))
	if r.size.x <= 0 or r.size.y <= 0: return
	var m := _rep
	var lim := _hard + 0.05
	for it in 3:
		for j in range(r.position.y, r.end.y):
			for i in range(r.position.x, r.end.x):
				var k := j * N + i
				for k2 in [k + 1, k + N]:
					var d1 := depth[k]
					var d2 := depth[k2]
					# height above the untouched plane is -depth
					var diff := d2 - d1              # >0: k stands higher than k2
					if diff > m:
						var mv := (diff - m) * 0.4
						if d1 + mv > lim: mv = maxf(lim - d1, 0.0)
						depth[k] = d1 + mv
						depth[k2] = d2 - mv
					elif -diff > m:
						var mv2 := (-diff - m) * 0.4
						if d2 + mv2 > lim: mv2 = maxf(lim - d2, 0.0)
						depth[k2] = d2 + mv2
						depth[k] = d1 - mv2

static func _shader() -> Shader:
	if _sh: return _sh
	_sh = Shader.new()
	_sh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_always, cull_back;
uniform sampler2D depth_tex : filter_nearest;
uniform sampler2D base_tex : filter_linear;
uniform sampler2D id_tex : filter_nearest;
uniform highp sampler2DArray alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D screen_depth : hint_depth_texture, filter_nearest;
uniform float uvs[16];
uniform float vdens = 0.2;
const float CELL = 0.1;
const int NN = 161;
varying float dep;
varying float plane;
varying vec3 wpos;
float dp(ivec2 c) { return texelFetch(depth_tex, clamp(c, ivec2(0), ivec2(NN - 1)), 0).r; }
float bs(vec2 l) { return textureLod(base_tex, (l + 0.5) / 17.0, 0.0).r; }
void vertex() {
	vec2 l = VERTEX.xz;
	ivec2 c = ivec2(round(l / CELL));
	float d = dp(c);
	float b = bs(l);
	dep = d;
	plane = b;
	VERTEX.y = b - d;
	float sx = (bs(l + vec2(0.5, 0.0)) - bs(l - vec2(0.5, 0.0))) - (dp(c + ivec2(1, 0)) - dp(c - ivec2(1, 0))) / (2.0 * CELL);
	float sz = (bs(l + vec2(0.0, 0.5)) - bs(l - vec2(0.0, 0.5))) - (dp(c + ivec2(0, 1)) - dp(c - ivec2(0, 1))) / (2.0 * CELL);
	NORMAL = normalize(vec3(-sx, 1.0, -sz));
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float a = smoothstep(0.004, 0.03, abs(dep));
	if (a < 0.01) discard;
	// along the eye ray: this fragment, where the ray crosses the untouched surface, and what's already drawn there
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 ray = wpos - cam;
	float fd = length(ray);
	float pd = fd;
	if (dep > 0.0 && ray.y < -1e-4) pd = fd * clamp((plane - cam.y) / ray.y, 0.0, 1.0);
	float raw = texture(screen_depth, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 v = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, raw) * 2.0 - 1.0, 1.0);
#else
	vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
#endif
	float sd = length(v.xyz / v.w);
	float sn = max(abs(ray.y) / max(fd, 1e-3), 0.08);
	float eps = 0.07 / sn;
	if (sd < pd - eps) discard;                                   // something in front of it
	if (dep > 0.0 && sd > pd + eps && sd < fd + 0.02) discard;    // a tyre (or a foot) down in the rut
	// 0.2.120: its own depth, so a rut hides its own far side behind its near wall (it used to draw with no depth
	// test at all, and you saw the floor and the far wall through the near one). Each fragment's written just in
	// front of where its ray meets the untouched ground (in front of the terrain), ordered by how far it really is.
	float mg = clamp(eps * 0.6, 0.03, 0.4);
	float vd = (dep > 0.0) ? pd - mg + clamp((fd - pd) * 0.01, 0.0, mg * 0.8) : fd - 0.01;
	vec4 clip = PROJECTION_MATRIX * vec4(VERTEX * (vd / max(fd, 1e-3)), 1.0);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	DEPTH = clip.z / clip.w * 0.5 + 0.5;
#else
	DEPTH = clip.z / clip.w;
#endif
	vec2 lc = clamp(floor(wpos.xz - (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xz), vec2(0.0), vec2(15.0));
	int id = int(texelFetch(id_tex, ivec2(lc), 0).r * 255.0 + 0.5);
	vec3 col = texture(alb, vec3(wpos.xz * vdens * uvs[id], float(id))).rgb;
	float wet = (id == 4) ? 0.0 : ((id == 9) ? 0.5 : 1.0);
	float rut = clamp(dep * 5.0, 0.0, 1.0);
	col *= (dep > 0.0) ? (1.0 - rut * (0.22 + 0.25 * wet)) : 1.06;
	ALBEDO = col;
	ROUGHNESS = mix(0.95, 0.2, rut * wet);
	SPECULAR = 0.4;
	ALPHA = a;
}
"""
	return _sh
