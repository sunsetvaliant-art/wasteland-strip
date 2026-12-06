class_name Roads
extends Node3D
## The Tweed road network (tools/bake_roads.py, FLUSH): the roads are a skin laid on the terrain, built here a 1 km tile
## at a time from the centrelines (assets/roads/lines.bin) with every vertex on the ground under it, so there's no edge
## to catch a wheel: you drive on the terrain itself, and the car knows it's on bitumen from the road mask. Bridges are
## baked meshes (assets/roads/road_X_Z.glb) and the only road with collision of its own, near the player and cars.

const COLLIDE_IN := 700.0
const COLLIDE_OUT := 1000.0
const DRAW := 3200.0

var tiles: Array = []            # [{pos: Vector3, mi (bridges), mesh, body, names, lines, flush: MeshInstance3D}]
var _by_key := {}                # Vector2i tile -> tile dict
var road_mat: ShaderMaterial
var conc_mat: StandardMaterial3D
var main
var _t := 0.0

static var inst: Roads
var _seg := {}          # Vector2i (32 m) -> PackedFloat32Array of segments [x0, z0, x1, z1, half-width]

func setup(m) -> void:
	main = m
	inst = self
	road_mat = ShaderMaterial.new()
	road_mat.shader = load("res://shaders/road.gdshader")
	var P := "res://assets/ph/tex/"
	road_mat.set_shader_parameter("asph_alb", load(P + "asphalt_02/asphalt_02_diffuse.jpg"))
	road_mat.set_shader_parameter("asph_nrm", load(P + "asphalt_02/asphalt_02_nor_gl.jpg"))
	road_mat.set_shader_parameter("asph_rgh", load(P + "asphalt_02/asphalt_02_rough.jpg"))
	road_mat.set_shader_parameter("tyre_alb", load(P + "aerial_asphalt_01/aerial_asphalt_01_diffuse.jpg"))
	# (0.2.127: Magnetic's tracks are decomposed granite: pale gritty sand and gravel, not the Tweed's red soil)
	var dirt := "dg_gravel" if WorldDef.magnetic() and ResourceLoader.exists("res://assets/ground/dg_gravel_alb_h.png") else "farm_soil"
	road_mat.set_shader_parameter("dirt_alb", load("res://assets/ground/%s_alb_h.png" % dirt))
	road_mat.set_shader_parameter("dirt_nrm", load("res://assets/ground/%s_nrm_r.png" % dirt))
	road_mat.set_shader_parameter("grass_alb", load("res://assets/ground/rough_grass_alb_h.png"))
	road_mat.set_shader_parameter("grass_nrm", load("res://assets/ground/rough_grass_nrm_r.png"))
	road_mat.set_shader_parameter("conc_alb", load("res://assets/ground/concrete_alb_h.png"))
	road_mat.set_shader_parameter("conc_nrm", load("res://assets/ground/concrete_nrm_r.png"))
	conc_mat = StandardMaterial3D.new()
	conc_mat.albedo_texture = load("res://assets/ground/concrete_alb_h.png")
	conc_mat.normal_enabled = true
	conc_mat.normal_texture = load("res://assets/ground/concrete_nrm_r.png")
	conc_mat.uv1_triplanar = true
	conc_mat.uv1_scale = Vector3.ONE * 0.25
	conc_mat.albedo_color = Color(0.82, 0.8, 0.76)
	conc_mat.roughness = 0.9
	conc_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_setup_overlay()
	var isl := WorldDef.tropic()
	var idx = {"tiles": []} if isl else JSON.parse_string(FileAccess.get_file_as_string("res://assets/roads/index.json"))
	if typeof(idx) != TYPE_DICTIONARY:
		push_warning("no road index")
		return
	var lines := {} if isl else _read_lines()
	# the roads north of the old map edge (tools/bake_north.py): tiles of their own, no bridges
	# (0.2.102: the island's roads come in the same way: tools/tropic/gen_island.py)
	var north := _read_lines(WorldDef.DIR + "lines.bin") if isl else _read_lines("res://assets/roads/lines_north.bin")
	for k in north:
		if lines.has(k): lines[k] = lines[k] + north[k]
		else: lines[k] = north[k]
	print("ROADS flush tiles ", lines.size())
	_index_segments(lines)
	var listed := {}
	for t in idx.tiles:
		listed[Vector2i(floori((float(t.x) - X0) / 1024.0), floori((float(t.z) - Z0) / 1024.0))] = true
	for k in north:
		if listed.has(k): continue
		var td0 := {"pos": Vector3(X0 + k.x * 1024.0 + 512.0, 0, Z0 + k.y * 1024.0 + 512.0), "mi": null, "mesh": null, "body": null, "names": [], "lines": lines[k], "flush": null}
		tiles.append(td0)
		_by_key[k] = td0
	# bridges: the modular kit (scripts/world/bridge_kit.gd) unless BRIDGE_OLD asks for the old baked decks
	var kit := OS.get_environment("BRIDGE_OLD") == "" and FileAccess.file_exists(WorldDef.file("res://assets/world/bridges.json"))
	for t in idx.tiles:
		var key := Vector2i(floori((float(t.x) - X0) / 1024.0), floori((float(t.z) - Z0) / 1024.0))
		var td := {"pos": Vector3(t.x, 0, t.z), "mi": null, "mesh": null, "body": null, "names": t.names, "lines": lines.get(key, []), "flush": null}
		tiles.append(td)
		_by_key[key] = td
		if str(t.get("file", "")) == "" or kit:
			continue
		var ps: PackedScene = load("res://assets/roads/" + t.file)
		if ps == null:
			continue
		var n: Node3D = ps.instantiate()
		add_child(n)
		var mi: MeshInstance3D = n.find_children("*", "MeshInstance3D", true, false)[0]
		var mesh := mi.mesh
		for s in mesh.get_surface_count():
			var mat := mesh.surface_get_material(s)
			mi.set_surface_override_material(s, conc_mat if (mat and mat.resource_name == "concrete") else road_mat)
		mi.visibility_range_end = DRAW
		mi.visibility_range_end_margin = 200.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		# 0.2.96: no shadows: the road tiles lie flush on the ground (the bridges are the kit's, with their own), and
		# their shadow draws were a fifth of the frame's (both cascades, 400+ surfaces round you)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		td.mi = mi
		td.mesh = mesh

	if kit: _build_bridges()

func _build_bridges() -> void:
	var t0 := Time.get_ticks_msec()
	var data: Terrain3DData = main.terrain.data
	BridgeKit.load_all()
	var moved := BridgeKit.conform(data)
	if moved > 0: data.update_maps(Terrain3DRegion.TYPE_HEIGHT)
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.62, 0.64, 0.66); steel.metallic = 0.7; steel.roughness = 0.45
	steel.cull_mode = BaseMaterial3D.CULL_DISABLED
	var built := BridgeKit.build(data, [road_mat, conc_mat, steel], X0, Z0)
	for key in built:
		var td: Dictionary = _by_key.get(key, {})
		if td.is_empty():
			td = {"pos": built[key].org, "mi": null, "mesh": null, "body": null, "names": [], "lines": [], "flush": null}
			tiles.append(td); _by_key[key] = td
		var mi := MeshInstance3D.new()
		mi.mesh = built[key].mesh
		mi.position = built[key].org
		mi.visibility_range_end = DRAW
		mi.visibility_range_end_margin = 200.0
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		add_child(mi)
		td.mi = mi
		td.mesh = mi.mesh
	print("BRIDGES kit: %d bridges in %d tiles, %d ground points reshaped, %d ms" % [BridgeKit.bridges.size(), built.size(), moved, Time.get_ticks_msec() - t0])

## Points that need solid road under them: you, cars with someone in them, the Forge camera, and any car moving
func _anchors() -> Array:
	var a := []
	if main.player: a.append(main.player.global_position)
	if main.forge and main.forge.active: a.append(main.forge.cam.global_position)
	for v in get_tree().get_nodes_in_group("vehicles"):
		if v.driver or (v is RigidBody3D and (v as RigidBody3D).linear_velocity.length() > 1.0):
			a.append(v.global_position)
	return a

const X0 := -8960.0
const Z0 := -16960.0

var _drops := {}
func _empty_drop(path: String) -> Dictionary:
	if str(Settings.get_v("world_kind")) != "empty": return {}
	if _drops.is_empty():
		var t := FileAccess.get_file_as_string("res://assets/roads/empty_drop.json")
		_drops = JSON.parse_string(t) if t != "" else {}
	return _drops.get(path.get_file(), {})

## lines.bin: per tile, the road pieces: half-width, surface, marking style, wildness, then points (x, z, along, end fade, curve)
func _read_lines(path := "res://assets/roads/lines.bin") -> Dictionary:
	var out := {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return out
	var nt := f.get_32()
	for _t in nt:
		var tx := f.get_32()
		var tz := f.get_32()
		if tx > 0x7fffffff: tx -= 0x100000000
		if tz > 0x7fffffff: tz -= 0x100000000
		var np := f.get_32()
		var pcs := []
		for _p in np:
			var hs := f.get_float()
			var sf := f.get_float()
			var mk := f.get_float()
			var wl := f.get_float()
			var n := f.get_32()
			var buf := f.get_buffer(n * 20)
			pcs.append({"hs": hs, "surf": sf, "mark": mk, "wild": wl, "pts": buf.to_float32_array()})
		# 0.2.91: the empty world keeps only the main roads and the country tracks (tools/empty_map.py)
		var dr: Array = _empty_drop(path).get("%d,%d" % [tx, tz], [])
		if not dr.is_empty():
			var kept := []
			for pi in pcs.size():
				if not dr.has(pi): kept.append(pcs[pi])
			pcs = kept
		out[Vector2i(tx, tz)] = pcs
	return out

## The road skin for one tile, every vertex on the terrain (a few cm proud; the shader pulls it toward the camera a
## touch more so far-off terrain LODs don't swallow it)
func _flush_mesh(t: Dictionary) -> ArrayMesh:
	var data: Terrain3DData = main.terrain.data
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var cs := PackedColorArray()
	var idx := PackedInt32Array()
	var org: Vector3 = t.pos
	for pc in t.lines:
		var hs: float = pc.hs
		var pts: PackedFloat32Array = pc.pts
		var n := pts.size() / 5
		if n < 2: continue
		var nst := maxi(2, int(ceil(2.0 * hs / 1.6)))
		var offs := PackedFloat32Array([-hs - 0.9])
		for i in nst + 1: offs.append(-hs + 2.0 * hs * i / nst)
		offs.append(hs + 0.9)
		var m := offs.size()
		var base := vs.size()
		for i in n:
			var x := pts[i * 5]
			var z := pts[i * 5 + 1]
			var i0 := maxi(i - 1, 0)
			var i1 := mini(i + 1, n - 1)
			var tx := pts[i1 * 5] - pts[i0 * 5]
			var tz := pts[i1 * 5 + 1] - pts[i0 * 5 + 1]
			var tl := sqrt(tx * tx + tz * tz)
			if tl < 0.0001: tl = 1.0
			var nx := tz / tl
			var nz := -tx / tl
			for j in m:
				var o := offs[j]
				var p := Vector3(x + nx * o, 0.0, z + nz * o)
				var edge := j == 0 or j == m - 1
				vs.append(p - org)
				ns.append(Vector3.UP)
				uv.append(Vector2(o, pts[i * 5 + 2]))
				uv2.append(Vector2(hs, pts[i * 5 + 3]))
				cs.append(Color(0.5 if edge else float(pc.surf), float(pc.mark), pts[i * 5 + 4], float(pc.wild)))
		for i in n - 1:
			for j in m - 1:
				var v := base + i * m + j
				idx.append_array(PackedInt32Array([v, v + 1, v + m, v + 1, v + m + 1, v + m]))
	if vs.is_empty():
		return null
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_COLOR] = cs
	arr[Mesh.ARRAY_INDEX] = idx
	arr[Mesh.ARRAY_TANGENT] = Roads.tangents_x(vs.size())      # 0.2.95: its shader's normal map wants them
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.surface_set_material(0, overlay_mat)
	return am

## 0.2.95: a tangent along x for n vertices (meshes drawn by shaders with a normal map need some: Godot warns for every
## one without)
static func tangents_x(n: int) -> PackedFloat32Array:
	var t := PackedFloat32Array()
	t.resize(n * 4)
	for i in n:
		t[i * 4] = 1.0
		t[i * 4 + 3] = 1.0
	return t

## The same for a mesh a SurfaceTool made without (kerbs, islands)
static func with_tangents(m: ArrayMesh) -> ArrayMesh:
	if m == null: return m
	var out := ArrayMesh.new()
	for i in m.get_surface_count():
		var arr := m.surface_get_arrays(i)
		if arr[Mesh.ARRAY_TANGENT] == null:
			arr[Mesh.ARRAY_TANGENT] = tangents_x((arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_material(i, m.surface_get_material(i))
	return out

# ------------------------------------------------------------------ the roads, painted into the terrain
# The road skins live in a world of their own and are drawn from straight above into three textures that follow
# you (6 cm, 0.5 m and 4 m to a pixel); the terrain's shader blends them into the ground. One surface, so nothing to
# flicker, and no edge to drive into.
var overlay_world := World3D.new()
var overlay_mat: ShaderMaterial
var _cascades: Array = []         # [{vp, cam, size, px, centre: Vector2, dirty, step}]
const CASCADES := [[256.0, 3072], [1024.0, 2048], [8192.0, 2048]]
## 0.2.51: two pictures per cascade. The new one is drawn while the terrain still shows the old one, then both the
## picture and where it lies swap in the same frame (one picture redrawn in place showed the roads a frame in the
## wrong place every time it moved on: the flicker every second or two at speed). It moves on every quarter of its
## size (was an eighth) and leads the car a little, so it's redrawn half as often.

func _setup_overlay() -> void:
	if OS.get_environment("ROAD_OVERLAY_OFF") != "":
		return
	var code: String = (road_mat.shader as Shader).code
	code = code.replace("render_mode cull_back, diffuse_burley, specular_schlick_ggx;", "render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, blend_mix, fog_disabled;")
	code = code.replace("\tPOSITION = PROJECTION_MATRIX * vp;", "")
	# (0.2.127: the unsealed ones a shade under full cover: the terrain reads that as "no seal" and draws no asphalt
	# cracks on gravel and dirt tracks)
	code = code.replace("\tALBEDO = col;", "\tALBEDO = col;\n\tALPHA = (1.0 - smoothstep(hs, hs + 0.9, abs(off))) * (surf > 0.3 ? 0.955 : 1.0);")
	var sh := Shader.new()
	sh.code = code
	overlay_mat = road_mat.duplicate()
	overlay_mat.shader = sh
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	for i in CASCADES.size():
		var pair := []
		for k in 2:
			var vp := SubViewport.new()
			vp.size = Vector2i(CASCADES[i][1], CASCADES[i][1])
			vp.world_3d = overlay_world
			vp.transparent_bg = true
			vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
			vp.msaa_3d = Viewport.MSAA_DISABLED
			vp.positional_shadow_atlas_size = 0
			add_child(vp)
			var cam := Camera3D.new()
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			cam.size = CASCADES[i][0]
			cam.near = 1.0
			cam.far = 4000.0
			cam.environment = env
			vp.add_child(cam)
			cam.current = true
			pair.append({"vp": vp, "cam": cam})
		_cascades.append({"vp": pair[0].vp, "pair": pair, "front": 1, "busy": false, "size": float(CASCADES[i][0]), "centre": Vector2(INF, INF), "dirty": true, "step": float(CASCADES[i][0]) / 4.0})
	# the terrain's own shader with the cascades blended in at the end
	var tm: Terrain3DMaterial = main.terrain.material
	tm.shader_override_enabled = true
	var tsh: Shader = tm.shader_override
	if tsh == null:
		push_warning("no terrain shader to paint roads into")
		return
	var tc := tsh.code
	if not tc.contains("road_paint"):
		var funcs := """
uniform sampler2D road_c0 : source_color, filter_linear, repeat_disable;
uniform sampler2D road_c1 : source_color, filter_linear, repeat_disable;
uniform sampler2D road_c2 : source_color, filter_linear, repeat_disable;
uniform vec4 road_r0 = vec4(0.0, 0.0, -1.0, 0.0);
uniform vec4 road_r1 = vec4(0.0, 0.0, -1.0, 0.0);
uniform vec4 road_r2 = vec4(0.0, 0.0, -1.0, 0.0);
uniform sampler2D road_asph_alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_asph_nrm : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D road_asph_rgh : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float road_detail_scale = 0.28;
uniform float road_wear = 1.0;
global uniform float ground_wet;
// 0.2.98: twenty years without a road crew. Cracking (crocodile cracks where it's worst, wide blocks elsewhere),
// potholes, and puddles in them and in the low spots after rain (ground_wet: SkyCycle.wet)
vec2 rd_h2(vec2 p) { p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3))); return fract(sin(p) * 43758.5453); }
float rd_n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	float a = rd_h2(i).x; float b = rd_h2(i + vec2(1.0, 0.0)).x; float c = rd_h2(i + vec2(0.0, 1.0)).x; float d = rd_h2(i + vec2(1.0)).x;
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}
float rd_fbm(vec2 p) { return rd_n(p) * 0.5 + rd_n(p * 2.03 + 7.1) * 0.3 + rd_n(p * 4.1 + 3.3) * 0.2; }
// distance to the nearest crack (Voronoi cell edge) in cell units
float rd_edge(vec2 x) {
	vec2 n = floor(x); vec2 f = fract(x);
	vec2 mg; vec2 mr; float md = 8.0;
	for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
		vec2 g = vec2(float(i), float(j)); vec2 o = rd_h2(n + g);
		vec2 r = g + o - f; float d = dot(r, r);
		if (d < md) { md = d; mr = r; mg = g; }
	}
	md = 8.0;
	for (int j = -2; j <= 2; j++) for (int i = -2; i <= 2; i++) {
		vec2 g = mg + vec2(float(i), float(j)); vec2 o = rd_h2(n + g);
		vec2 r = g + o - f;
		if (dot(mr - r, mr - r) > 0.00001) md = min(md, dot(0.5 * (mr + r), normalize(r - mr)));
	}
	return md;
}
// the nearest pothole: x how deep you are in it (0 rim .. 1 bottom), y its rim band, z holds water when dry (0/1)
vec3 rd_pothole(vec2 p, float dmg) {
	vec2 c0 = floor(p / 4.0);
	vec3 best = vec3(0.0);
	for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
		vec2 cc = c0 + vec2(float(i), float(j));
		vec2 h = rd_h2(cc * 1.37 + 11.0);
		if (h.x > 0.04 + dmg * 0.3) continue;
		vec2 h2 = rd_h2(cc + 3.7);
		vec2 c = (cc + 0.2 + 0.6 * h2) * 4.0;
		float r = 0.22 + 0.75 * h.y * h.y;
		vec2 v = p - c;
		float an = atan(v.y, v.x);
		float rr = r * (1.0 + 0.22 * sin(an * 3.0 + h2.x * 6.3) + 0.12 * sin(an * 5.0 + h2.y * 6.3));
		float dd = length(v) / rr;
		if (dd < 1.35) {
			float depth = 1.0 - clamp(dd * dd, 0.0, 1.0);
			float rim = smoothstep(1.35, 1.0, dd) * step(1.0, dd);
			if (depth > best.x || (best.x == 0.0 && rim > best.y)) best = vec3(depth, rim, step(0.45, h2.x));
		}
	}
	return best;
}
vec4 road_cascade(sampler2D t, vec4 r, vec2 p, out float inside) {
	vec2 uv = (p - r.xy) / max(r.z, 1.0);
	vec2 e = min(uv, vec2(1.0) - uv);
	inside = r.z > 0.0 ? clamp(min(e.x, e.y) * 16.0, 0.0, 1.0) : 0.0;
	return texture(t, uv);
}
vec4 road_paint(vec2 p) {
	float i0; float i1; float i2;
	vec4 c2 = road_cascade(road_c2, road_r2, p, i2);
	vec4 c1 = road_cascade(road_c1, road_r1, p, i1);
	vec4 c0 = road_cascade(road_c0, road_r0, p, i0);
	vec4 c = c2 * i2;
	c = mix(c, c1, i1);
	c = mix(c, c0, i0);
	return c;
}
"""
		var blend := """
	vec4 rp = road_paint(v_vertex.xz);
	if (rp.a > 0.003) {
		vec3 rc = rp.rgb / max(rp.a, 0.003);
		// 0.2.97: HD up close. The picture is 8 cm a pixel at best, so the seal was a soft smear with no relief: the
		// asphalt's own photo, normal and roughness laid over it at full resolution (its grain as a multiplier round
		// its average, so the picture's colour, wear and patches stay), not over the paint lines
		vec2 duv = v_vertex.xz * road_detail_scale;
		vec3 da = texture(road_asph_alb, duv).rgb;
		vec3 dm = textureLod(road_asph_alb, duv, 11.0).rgb;
		float lum = dot(rc, vec3(0.299, 0.587, 0.114));
		float sat = max(rc.r, max(rc.g, rc.b)) - min(rc.r, min(rc.g, rc.b));
		float paint = clamp(smoothstep(0.45, 0.62, lum) + smoothstep(0.2, 0.32, sat), 0.0, 1.0);
		float dk = 1.0 - paint;
		rc *= mix(vec3(1.0), clamp(da / max(dm, vec3(0.03)), vec3(0.4), vec3(1.8)), dk * 0.85);
		ALBEDO = mix(ALBEDO, rc, rp.a);
		float drg = texture(road_asph_rgh, duv).r;
		ROUGHNESS = mix(ROUGHNESS, mix(0.82, clamp(drg, 0.55, 1.0), dk * 0.8), rp.a);
		SPECULAR = mix(SPECULAR, 0.3, rp.a);
		vec3 dn = texture(road_asph_nrm, duv).rgb;
		NORMAL_MAP = mix(NORMAL_MAP, mix(vec3(0.5, 0.5, 1.0), dn, mix(0.35, 1.0, dk)), rp.a * 0.9);
		AO = mix(AO, 1.0, rp.a);
		// 0.2.98: the wear. dmg: how far gone this stretch is; seal: asphalt rather than a gravel or dirt track
		vec2 wp = v_vertex.xz;
		float px = length(fwidth(wp));                                   // metres a pixel here
		float seal = (1.0 - smoothstep(0.08, 0.16, sat) * (1.0 - paint)) * smoothstep(0.972, 0.992, rp.a);
		float dmg = clamp(smoothstep(0.25, 0.65, rd_fbm(wp * 0.025)) * road_wear, 0.0, 1.0);
		float wet = clamp(ground_wet, 0.0, 1.0);
		vec2 warp = vec2(rd_n(wp * 1.3), rd_n(wp * 1.3 + 5.2)) - 0.5;
		// crocodile cracking (40 cm plates) where it's bad, long blocks (2.5 m) everywhere a little
		float e1 = rd_edge(wp / 0.42 + warp * 0.6) * 0.42;
		float e2 = rd_edge(wp / 2.6 + warp * 0.25) * 2.6;
		float w1 = 0.008 + 0.012 * dmg;
		float w2 = 0.008 + 0.008 * dmg;
		float aa = px * 0.75;
		float c1 = (1.0 - smoothstep(w1, w1 + aa, e1)) * smoothstep(0.35, 0.65, dmg) * step(0.25, rd_n(wp * 0.7));
		float c2 = (1.0 - smoothstep(w2, w2 + aa, e2)) * smoothstep(0.08, 0.3, dmg + 0.15) * step(0.35, rd_n(wp * 0.33 + 2.0));
		float crack = clamp(max(c1, c2), 0.0, 1.0) * (1.0 - smoothstep(0.03, 0.09, px)) * seal;
		// potholes, more where it's worse
		vec3 ph = rd_pothole(wp, dmg);
		float hole = smoothstep(0.0, 0.12, ph.x);
		// puddles: potholes fill first (a third of them hold water even in the dry), then the low spots when it's wet
		float fill = ph.z > 0.5 ? max(wet, 0.55) : wet;
		float pool = hole * smoothstep(1.0 - fill, 1.05 - fill, ph.x);
		float low = smoothstep(0.77 - wet * 0.08, 0.8 - wet * 0.08, rd_fbm(wp * 0.17 + 9.0)) * smoothstep(0.1, 0.35, wet);
		float water = clamp(max(pool, low), 0.0, 1.0) * rp.a;
		// what that does to the surface
		vec3 gravel = da * vec3(0.62, 0.58, 0.52) * 0.75;
		vec3 road_now = ALBEDO;
		road_now = mix(road_now, road_now * 0.25, crack * rp.a);
		road_now = mix(road_now, mix(gravel, gravel * 0.6, ph.x), hole * rp.a);
		road_now = mix(road_now, road_now * 0.78, ph.y * 0.6 * rp.a);
		road_now *= mix(1.0, 0.72, wet * rp.a);                         // wet seal's darker
		ALBEDO = mix(road_now, road_now * 0.45, water);
		ROUGHNESS = mix(ROUGHNESS, ROUGHNESS * mix(1.0, 0.45, wet), rp.a);
		ROUGHNESS = mix(ROUGHNESS, 0.95, hole * rp.a * (1.0 - wet));
		ROUGHNESS = mix(ROUGHNESS, 0.04, water);
		SPECULAR = mix(SPECULAR, 0.5, water);
		// the bowl of a pothole and the edges of the cracks, in the normal; still water's flat (a ripple in the rain)
		vec2 gp = vec2(dFdx(ph.x), dFdy(ph.x)) / max(px, 0.002);
		vec3 bowl = normalize(vec3(-gp.x * 0.25, gp.y * 0.25, 1.0)) * 0.5 + 0.5;
		NORMAL_MAP = mix(NORMAL_MAP, bowl, hole * rp.a * 0.8);
		NORMAL_MAP = mix(NORMAL_MAP, vec3(0.5, 0.5, 0.82), crack * rp.a * 0.6);
		vec2 rip = vec2(rd_n(wp * 9.0 + TIME * 1.7), rd_n(wp * 9.0 - TIME * 1.3 + 4.0)) - 0.5;
		NORMAL_MAP = mix(NORMAL_MAP, normalize(vec3(rip * 0.25 * wet, 1.0)) * 0.5 + 0.5, water);
	}
"""
		var fi := tc.find("void fragment()")
		tc = tc.substr(0, fi) + funcs + tc.substr(fi)
		var ai := tc.rfind("AO_LIGHT_AFFECT = mat.ao_affect;")
		var nl := tc.find("\n", ai)
		tc = tc.substr(0, nl + 1) + blend + tc.substr(nl + 1)
		var nsh := Shader.new()
		nsh.code = tc
		tm.shader_override = nsh
	tm.set_shader_param("road_asph_alb", road_mat.get_shader_parameter("asph_alb"))
	tm.set_shader_param("road_asph_nrm", road_mat.get_shader_parameter("asph_nrm"))
	tm.set_shader_param("road_asph_rgh", road_mat.get_shader_parameter("asph_rgh"))
	var asc = road_mat.get_shader_parameter("asph_scale")          # (null: the shader's own 0.28)
	tm.set_shader_param("road_detail_scale", float(asc) if asc != null else 0.28)
	print("ROADS painted into the terrain")

var _ov_t := 0.0
func _update_overlay(me: Vector3) -> void:
	if _cascades.is_empty():
		return
	_ov_t -= 0.1
	if _ov_t > 0.0:
		return
	_ov_t = 0.5
	var tm: Terrain3DMaterial = main.terrain.material
	# lead the car by a second or so: the picture is centred where you're going, not where you were
	var v := Vector3.ZERO
	if main.player and is_instance_valid(main.player.vehicle): v = (main.player.vehicle as RigidBody3D).linear_velocity
	var at := me + Vector3(v.x, 0, v.z) * 1.2
	for i in _cascades.size():
		var c: Dictionary = _cascades[i]
		if c.busy: continue
		var step: float = c.step
		var want := Vector2(roundf(at.x / step) * step, roundf(at.z / step) * step)
		if want == c.centre and not c.dirty:
			continue
		c.centre = want
		c.dirty = false
		c.busy = true
		var back: Dictionary = c.pair[1 - int(c.front)]
		(back.cam as Camera3D).look_at_from_position(Vector3(want.x, 2000.0, want.y), Vector3(want.x, 0.0, want.y), Vector3(0, 0, -1))
		(back.vp as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE
		_swap.call_deferred(tm, i, want)

## once the back picture has been drawn, show it and say where it lies, together
func _swap(tm: Terrain3DMaterial, i: int, centre: Vector2) -> void:
	await RenderingServer.frame_post_draw
	var c: Dictionary = _cascades[i]
	c.front = 1 - int(c.front)
	var size: float = c.size
	tm.set_shader_param("road_c%d" % i, (c.pair[int(c.front)].vp as SubViewport).get_texture())
	tm.set_shader_param("road_r%d" % i, Vector4(centre.x - size * 0.5, centre.y - size * 0.5, size, 0.0))
	c.busy = false

func _index_segments(lines: Dictionary) -> void:
	for key in lines:
		for pc in lines[key]:
			var pts: PackedFloat32Array = pc.pts
			var hs: float = pc.hs
			for i in pts.size() / 5 - 1:
				var ax := pts[i * 5]
				var az := pts[i * 5 + 1]
				var bx := pts[i * 5 + 5]
				var bz := pts[i * 5 + 6]
				var gx0 := floori((minf(ax, bx) - hs) / 32.0)
				var gx1 := floori((maxf(ax, bx) + hs) / 32.0)
				var gz0 := floori((minf(az, bz) - hs) / 32.0)
				var gz1 := floori((maxf(az, bz) + hs) / 32.0)
				for gx in range(gx0, gx1 + 1):
					for gz in range(gz0, gz1 + 1):
						var k := Vector2i(gx, gz)
						if not _seg.has(k): _seg[k] = PackedFloat32Array()
						_seg[k].append_array(PackedFloat32Array([ax, az, bx, bz, hs]))

# ------------------------------------------------------------------ 0.2.83: roads drawn and taken away in the Forge
func tile_key(x: float, z: float) -> Vector2i:
	return Vector2i(floori((x - X0) / 1024.0), floori((z - Z0) / 1024.0))

## Lays a road piece ({hs, surf, mark, wild, pts: x, z, along, end fade, curve per point}) into the tile its middle is
## in, paints it, and tells the tyres it's there. paint false: only the tyres (a bridge deck: nothing painted under it)
func add_piece(pc: Dictionary, paint := true) -> Vector2i:
	var pts: PackedFloat32Array = pc.pts
	var m := (pts.size() / 5) / 2
	var key := tile_key(pts[m * 5], pts[m * 5 + 1])
	_seg_add(pc)
	if not paint: return key
	var td: Dictionary = _by_key.get(key, {})
	if td.is_empty():
		td = {"pos": Vector3(X0 + key.x * 1024.0 + 512.0, 0, Z0 + key.y * 1024.0 + 512.0), "mi": null, "mesh": null, "body": null, "names": [], "lines": [], "flush": null}
		tiles.append(td)
		_by_key[key] = td
	(td.lines as Array).append(pc)
	_retile(key)
	return key

func remove_piece(key: Vector2i, pc: Dictionary, painted := true) -> void:
	_seg_remove(pc)
	if not painted: return
	var td: Dictionary = _by_key.get(key, {})
	if td.is_empty(): return
	(td.lines as Array).erase(pc)
	_retile(key)

## The painted pieces near p: [[tile key, piece, metres from p to its seal edge]], nearest first
func pieces_near(p: Vector3, r: float) -> Array:
	var out := []
	var k0 := tile_key(p.x - r, p.z - r); var k1 := tile_key(p.x + r, p.z + r)
	for kx in range(k0.x, k1.x + 1):
		for kz in range(k0.y, k1.y + 1):
			var td: Dictionary = _by_key.get(Vector2i(kx, kz), {})
			if td.is_empty(): continue
			for pc in td.lines:
				var pts: PackedFloat32Array = pc.pts
				var best := INF
				for i in pts.size() / 5 - 1:
					var a := Vector2(pts[i * 5], pts[i * 5 + 1]); var b := Vector2(pts[i * 5 + 5], pts[i * 5 + 6])
					var q := Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), a, b)
					best = minf(best, q.distance_to(Vector2(p.x, p.z)))
				if best - float(pc.hs) < r: out.append([Vector2i(kx, kz), pc, best - float(pc.hs)])
	out.sort_custom(func(a, b): return a[2] < b[2])
	return out

func _retile(key: Vector2i) -> void:
	var td: Dictionary = _by_key.get(key, {})
	if td.is_empty(): return
	if td.flush != null:
		(td.flush as Node).queue_free()
		td.flush = null
	for c in _cascades: c.dirty = true
	_ft = 0.0

func _seg_cells(ax: float, az: float, bx: float, bz: float, hs: float) -> Array:
	var out := []
	for gx in range(floori((minf(ax, bx) - hs) / 32.0), floori((maxf(ax, bx) + hs) / 32.0) + 1):
		for gz in range(floori((minf(az, bz) - hs) / 32.0), floori((maxf(az, bz) + hs) / 32.0) + 1):
			out.append(Vector2i(gx, gz))
	return out

func _seg_add(pc: Dictionary) -> void:
	var pts: PackedFloat32Array = pc.pts
	var hs: float = pc.hs
	for i in pts.size() / 5 - 1:
		var s5 := PackedFloat32Array([pts[i * 5], pts[i * 5 + 1], pts[i * 5 + 5], pts[i * 5 + 6], hs])
		for k in _seg_cells(s5[0], s5[1], s5[2], s5[3], hs):
			if not _seg.has(k): _seg[k] = PackedFloat32Array()
			_seg[k].append_array(s5)

func _seg_remove(pc: Dictionary) -> void:
	var pts: PackedFloat32Array = pc.pts
	var hs: float = pc.hs
	for i in pts.size() / 5 - 1:
		var ax := pts[i * 5]; var az := pts[i * 5 + 1]; var bx := pts[i * 5 + 5]; var bz := pts[i * 5 + 6]
		for k in _seg_cells(ax, az, bx, bz, hs):
			var a: PackedFloat32Array = _seg.get(k, PackedFloat32Array())
			var j := 0
			while j < a.size():
				if a[j] == ax and a[j + 1] == az and a[j + 2] == bx and a[j + 3] == bz and a[j + 4] == hs:
					for _r in 5: a.remove_at(j)
				else:
					j += 5
			_seg[k] = a

## Metres from (x, z) to the nearest road's seal edge (negative on the road); 30 if none near
## min_hs: ignore roads narrower than this half width (driveways, farm tracks), for placing real buildings
func edge_dist(x: float, z: float, min_hs := 0.0) -> float:
	var best := 30.0
	var c := Vector2i(floori(x / 32.0), floori(z / 32.0))
	for gx in range(c.x - 1, c.x + 2):
		for gz in range(c.y - 1, c.y + 2):
			var a: PackedFloat32Array = _seg.get(Vector2i(gx, gz), PackedFloat32Array())
			for i in range(0, a.size(), 5):
				if a[i + 4] < min_hs: continue
				var dx := a[i + 2] - a[i]
				var dz := a[i + 3] - a[i + 1]
				var l2 := dx * dx + dz * dz + 0.000001
				var t := clampf(((x - a[i]) * dx + (z - a[i + 1]) * dz) / l2, 0.0, 1.0)
				var ex := a[i] + dx * t - x
				var ez := a[i + 1] + dz * t - z
				var d := sqrt(ex * ex + ez * ez) - a[i + 4]
				if d < best: best = d
	return best

## Is (x, z) on a road's seal? (for tyres; the road mask: metres from the outer edge, negative on the road)
func on_road(x: float, z: float) -> bool:
	return edge_dist(x, z) < 0.1

var _ft := 0.0

func _process(dt: float) -> void:
	var _pt := Prof.t()
	_process_inner(dt)
	Prof.add("roads paint", _pt)

func _process_inner(dt: float) -> void:
	if main == null or main.terrain == null or main.terrain.data == null:
		return
	_ft -= dt
	if _ft > 0.0:
		return
	_ft = 0.1
	var me: Vector3 = main.player.global_position if main.player else Vector3.ZERO
	if main.player and main.player.vehicle: me = main.player.vehicle.global_position
	if main.forge and main.forge.active: me = main.forge.cam.global_position
	# lay the nearest wanted tile (one at a time), and drop far ones
	var best: Dictionary = {}
	var bd := INF
	for t in tiles:
		var d := Vector2(me.x - t.pos.x, me.z - t.pos.z).length()
		if t.flush == null and d < DRAW and not (t.lines as Array).is_empty() and d < bd:
			bd = d
			best = t
		elif t.flush != null and d > DRAW + 400.0:
			(t.flush as Node).queue_free()
			t.flush = null
	if not best.is_empty():
		var am := _flush_mesh(best)
		var mi := MeshInstance3D.new()
		mi.mesh = am
		mi.position = best.pos
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if _cascades.is_empty(): add_child(mi)
		else: _cascades[0].vp.add_child(mi)          # drawn only into the overlay, never in the world
		best.flush = mi
		for c in _cascades: c.dirty = true
	_update_overlay(me)

func _physics_process(dt: float) -> void:
	var _pt := Prof.t()
	_physics_process_inner(dt)
	Prof.add("road collision", _pt)

func _physics_process_inner(dt: float) -> void:
	_t -= dt
	if _t > 0.0:
		return
	_t = 0.4
	var anchors := _anchors()
	for t in tiles:
		if t.mesh == null: continue
		var d := 1e9
		for p: Vector3 in anchors:
			d = min(d, Vector2(p.x - t.pos.x, p.z - t.pos.z).length())
		if t.body == null and d < COLLIDE_IN:
			_make_body(t)
		elif t.body != null and d > COLLIDE_OUT:
			t.body.queue_free()
			t.body = null

func _make_body(t: Dictionary) -> void:
	var b := StaticBody3D.new()
	b.add_to_group("road")
	var cs := CollisionShape3D.new()
	cs.shape = (t.mesh as Mesh).create_trimesh_shape()
	b.add_child(cs)
	(t.mi as Node3D).add_child(b)
	t.body = b
