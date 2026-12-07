class_name FineGround
extends Node3D
## 0.2.124: the half-metre ground that follows you. The real LiDAR (assets/world/<world>/fine.pak, 64 m tiles of
## 0.5 m heights from tools/tropic2/fine_tiles.py) streamed round the player over the 5 m terrain:
##
##  looks  Terrain3D's own mesh, tessellated near the camera (tessellation level 3: 0.625 m within ~60 m, then 1.25,
##         2.5, 5 m further out, the clipmap's own rings, so no seams), with the terrain's shader patched at run time
##         to take each vertex's height from the fine window instead of the 5 m map, and its normal from the fine
##         window too (so the light picks out every bank, rut and dune ridge). The window is 7 x 7 tiles (448 m) round
##         the player, moved a tile at a time (assembled on a worker thread), faded to the 5 m map 150-185 m out.
##  feels  collision: Terrain3D's dynamic collision is 80 m squares of 5 m heights round its target. Every one of its
##         squares within 150 m that the fine window covers is switched off and replaced by one of 0.5 m heights
##         (each square its own static body, reported as the terrain so tyres, feet and bullets treat it as ground).
##
## Where there's no fine data (the rest of the island for now) nothing changes. Ideas from Terrain3D's clipmap and
## dynamic collision (MIT, Cory Petkovsek et al.), and Mike Savage's geometry clipmaps.

const TILE := 64.0
const NS := 128
const SP := 0.5
const WT := 7                      # window tiles across
const WN := WT * NS                # window texels across
const FADE := Vector2(150.0, 185.0)
const COLL_R := 150.0

static var inst: FineGround

var main
var terrain: Terrain3D
var ok := false                    # data loaded
var shaded := false                # the terrain's shader patched
var _pak := PackedByteArray()
var _idx := {}                     # Vector2i (global tile) -> [offset, size]
var _win_tile := Vector2i(1 << 30, 0)   # global tile at the window's corner
var _win_img: Image                # RF, the window's heights (for collision and height_at)
var _win_mask := PackedByteArray() # WT*WT, 1 where a tile was there
var _win_tex: ImageTexture
var _mask_tex: ImageTexture
var _job := -1
var _job_corner := Vector2i.ZERO
var _job_img: Image
var _job_mask := PackedByteArray()
var _job_range := Vector2.ZERO
var _win_range := Vector2(-50.0, 600.0)
var _dirty := true
var _snap := Vector2i(1 << 30, 0)
var _chunks := {}                  # Vector2i (chunk corner in m) -> [body RID, shape RID]
var _coll_size := 80.0
var _off_shapes := {}              # Terrain3D shape ids we switched off

func setup(m, at: Vector3) -> void:
	main = m
	inst = self
	terrain = m.terrain
	process_physics_priority = 10           # after Terrain3D's own collision update
	var path: String = WorldDef.DIR + "fine.pak"
	if OS.get_environment("FINE_OFF") != "" or not FileAccess.file_exists(path): return
	_pak = FileAccess.get_file_as_bytes(path)
	if _pak.size() < 24 or _pak.slice(0, 4).get_string_from_ascii() != "FIN1":
		push_warning("fine ground: bad file"); return
	var n := _pak.decode_u32(4)
	var gx := roundi(_pak.decode_float(8) / TILE); var gz := roundi(_pak.decode_float(12) / TILE)
	for i in n:
		var o := 24 + i * 16
		_idx[Vector2i(_pak.decode_s32(o) + gx, _pak.decode_s32(o + 4) + gz)] = [_pak.decode_u32(o + 8), _pak.decode_u32(o + 12)]
	ok = true
	_coll_size = float(terrain.collision_shape_size) * terrain.vertex_spacing
	print("FINE ground: %d tiles (%.1f MB)" % [n, _pak.size() / 1e6])
	# the window round where you start, now (so you're stood on the fine ground from the first frame)
	_job_corner = Vector2i(floori(at.x / TILE) - WT / 2, floori(at.z / TILE) - WT / 2)
	_build_window(_job_corner)
	_take_window()
	_patch_shader.call_deferred()

## the fine ground's height here, or NAN where there's none loaded
func height_at(x: float, z: float) -> float:
	if _win_img == null: return NAN
	var fx := (x - _win_tile.x * TILE) / SP; var fz := (z - _win_tile.y * TILE) / SP
	var i := int(floor(fx)); var k := int(floor(fz))
	if i < 0 or k < 0 or i >= WN - 1 or k >= WN - 1: return NAN
	if _win_mask[(k / NS) * WT + i / NS] == 0 or _win_mask[((k + 1) / NS) * WT + (i + 1) / NS] == 0: return NAN
	var tx := fx - i; var tz := fz - k
	var a := _win_img.get_pixel(i, k).r; var b := _win_img.get_pixel(i + 1, k).r
	var c := _win_img.get_pixel(i, k + 1).r; var d := _win_img.get_pixel(i + 1, k + 1).r
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), tz)

# ---------------------------------------------------------------- the window
func _process(_dt: float) -> void:
	if not ok: return
	var p := terrain.get_collision_target_position()
	var want := Vector2i(floori(p.x / TILE) - WT / 2, floori(p.z / TILE) - WT / 2)
	if _job >= 0:
		if WorkerThreadPool.is_task_completed(_job):
			WorkerThreadPool.wait_for_task_completion(_job)
			_job = -1
			_take_window()
		return
	if want != _win_tile:
		_job_corner = want
		_job = WorkerThreadPool.add_task(_build_window.bind(want))
	if shaded:
		RenderingServer.material_set_param(terrain.material.get_material_rid(), "_fine_centre", Vector2(p.x, p.z))
		if Vector2(p.x, p.z).distance_squared_to(_g_centre) > 0.25:
			_g_centre = Vector2(p.x, p.z)
			var o := Vector2(_win_tile.x * TILE, _win_tile.y * TILE)
			RenderingServer.global_shader_parameter_set("fine_g_rect", Vector4(o.x, o.y, p.x, p.z))
		if _wet_set: RenderingServer.material_set_param(terrain.material.get_material_rid(), "_wet_swell", Ocean.swell)
		if OS.get_environment("FINE_DEBUG") != "" and Engine.get_process_frames() % 120 == 0:
			var rid: RID = terrain.material.get_material_rid()
			print("FINE dbg on=%s origin=%s centre=%s tex=%s" % [RenderingServer.material_get_param(rid, "_fine_on"), RenderingServer.material_get_param(rid, "_fine_origin"), RenderingServer.material_get_param(rid, "_fine_centre"), RenderingServer.material_get_param(rid, "_fine_tex")])

func _build_window(corner: Vector2i) -> void:
	var img := Image.create_empty(WN, WN, false, Image.FORMAT_RF)
	var mask := PackedByteArray(); mask.resize(WT * WT)
	for tz in WT:
		for tx in WT:
			var e = _idx.get(corner + Vector2i(tx, tz))
			if e == null: continue
			var raw := _pak.slice(e[0], e[0] + e[1]).decompress(NS * NS * 4, FileAccess.COMPRESSION_ZSTD)
			if raw.size() != NS * NS * 4: continue
			var ti := Image.create_from_data(NS, NS, false, Image.FORMAT_RF, raw)
			img.blit_rect(ti, Rect2i(0, 0, NS, NS), Vector2i(tx * NS, tz * NS))
			mask[tz * WT + tx] = 255
	# the window's lowest and highest ground (on a coarse look, padded): the collision squares' bounds
	var lo := img.duplicate() as Image
	lo.resize(WN / 8, WN / 8, Image.INTERPOLATE_NEAREST)
	var mn := INF; var mx := -INF
	for v in lo.get_data().to_float32_array():
		if v != 0.0:
			mn = minf(mn, v)
			mx = maxf(mx, v)
	_job_range = Vector2(mn - 6.0, mx + 6.0) if mn <= mx else Vector2(-50.0, 600.0)
	_job_img = img
	_job_mask = mask

func _take_window() -> void:
	_win_tile = _job_corner
	_win_img = _job_img
	_win_mask = _job_mask
	_win_range = _job_range
	var any := _win_mask.has(255)
	if _win_tex == null:
		_win_tex = ImageTexture.create_from_image(_win_img)
		_mask_tex = ImageTexture.create_from_image(Image.create_from_data(WT, WT, false, Image.FORMAT_R8, _win_mask))
	else:
		_win_tex.update(_win_img)
		_mask_tex.update(Image.create_from_data(WT, WT, false, Image.FORMAT_R8, _win_mask))
	_apply_params(any)
	_refresh_chunks()

## 0.2.129: the window for the plants too (global shader parameters, shaders/fine_lift.gdshaderinc): they're put on the
## 5 m ground and lifted onto this one where the terrain draws it
static var _g_placeholder: ImageTexture
static func ensure_globals() -> void:
	var have := RenderingServer.global_shader_parameter_get_list()
	if "fine_g_par" in have: return
	_g_placeholder = ImageTexture.create_from_image(Image.create_empty(1, 1, false, Image.FORMAT_RF))
	RenderingServer.global_shader_parameter_add("fine_g_tex", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, _g_placeholder.get_rid())
	RenderingServer.global_shader_parameter_add("fine_g_mask", RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D, _g_placeholder.get_rid())
	RenderingServer.global_shader_parameter_add("fine_g_rect", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO)
	RenderingServer.global_shader_parameter_add("fine_g_par", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO)

var win_ver := 0                  # (GrassBlades: a new window, its heights change)
func _globals(on: bool) -> void:
	if _win_tex == null: return
	RenderingServer.global_shader_parameter_set("fine_g_tex", _win_tex.get_rid())
	RenderingServer.global_shader_parameter_set("fine_g_mask", _mask_tex.get_rid())
	var o := Vector2(_win_tile.x * TILE, _win_tile.y * TILE)
	RenderingServer.global_shader_parameter_set("fine_g_rect", Vector4(o.x, o.y, _g_centre.x, _g_centre.y))
	RenderingServer.global_shader_parameter_set("fine_g_par", Vector4(1.0 if on and shaded else 0.0, FADE.x, FADE.y, 1.0 / SP))
var _g_centre := Vector2.ZERO

func _apply_params(on: bool) -> void:
	win_ver += 1
	_globals(on)
	if not shaded or _win_tex == null: return
	_param("_fine_tex", _win_tex)
	_param("_fine_mask", _mask_tex)
	_param("_fine_origin", Vector2(_win_tile.x * TILE, _win_tile.y * TILE))
	_param("_fine_on", 1.0 if on else 0.0)
	_param("_fine_fade", FADE)
	_canopy_params()
	_wet_params()
	if OS.get_environment("FINE_EXAG") != "": _param("_fine_k", float(OS.get_environment("FINE_EXAG")))      # (tests)

## through Terrain3DMaterial (it keeps them and sends them again whenever it rebuilds) and straight to the material
func _param(k: String, v) -> void:
	var mat: Terrain3DMaterial = terrain.material
	# (0.2.128: textures as their RIDs to Terrain3D as well: it hands its params straight to the RenderingServer,
	# which won't take an object: "material_set_param: p_value.get_type() == Variant::OBJECT" in the log)
	var vv = v.get_rid() if v is Texture2D else v
	mat.set_shader_param(k, vv)
	RenderingServer.material_set_param(mat.get_material_rid(), k, vv)

var _canopy_tex: ImageTexture
func _canopy_params() -> void:
	if _canopy_tex == null:
		var p := WorldDef.DIR + "vegmask.png"
		var im = load(p) if ResourceLoader.exists(p) else null
		if im is Image: _canopy_tex = ImageTexture.create_from_image(im)
		elif im is Texture2D: _canopy_tex = im
	if _canopy_tex == null or OS.get_environment("CANOPY_OFF") != "": return
	var tr: float = main.veg.TREE_R if main.get("veg") and main.veg else 750.0
	_param("_canopy_tex", _canopy_tex)
	_param("_canopy_rect", Vector3(WorldDef.X0, WorldDef.Z0, WorldDef.SIZE))
	_param("_canopy_d", Vector2(tr * 0.55, tr * 0.9))
	_param("_canopy_on", 1.0)

## the waves' wet sand needs the ocean (its clock) and the sea maps
func _wet_ready() -> bool:
	if OS.get_environment("WET_OFF") != "": return false
	if not Ocean.active(): return false          # (it registers the ocean's clock, ocean_t)
	return ResourceLoader.exists(WorldDef.DIR + "sea_depth.png") and ResourceLoader.exists(WorldDef.DIR + "sea_dist.png")

var _wet_set := false
func _wet_params() -> void:
	if _wet_set or not _wet_ready(): return
	_wet_set = true
	var sd: Texture2D = load(WorldDef.DIR + "sea_dist.png")
	var so := WorldDef.sea_origin()
	_param("_wet_sea", load(WorldDef.DIR + "sea_depth.png"))
	_param("_wet_dist", sd)
	_param("_wet_rect", Vector4(so.x, so.y, sd.get_width() * 10.0, sd.get_height() * 10.0))
	_param("_wet_on", 1.0)

# ---------------------------------------------------------------- collision
var _rt := 0.0
func _physics_process(dt: float) -> void:
	if not ok: return
	_rt -= dt
	if _rt <= 0.0:
		_rt = 0.1
		_refresh_chunks()
	if _chunks.is_empty() and _off_shapes.is_empty(): return
	# only when something changed: a square built or dropped, or Terrain3D moving its grid (it switches its squares
	# back on then, in its own physics step, which runs before this one)
	var tp := terrain.get_collision_target_position()
	var sn := Vector2i(roundi(tp.x / _coll_size), roundi(tp.z / _coll_size))      # (Terrain3D's own snap)
	if not _dirty and sn == _snap and Engine.get_physics_frames() % 30 != 0: return
	_dirty = false
	_snap = sn
	# switch off Terrain3D's squares that a fine one stands in for (it switches them on again when it moves its grid)
	var body := terrain.collision.get_rid()
	if not body.is_valid(): return
	var now := {}
	for i in PhysicsServer3D.body_get_shape_count(body):
		var o := PhysicsServer3D.body_get_shape_transform(body, i).origin
		if o.x > 1e19: continue
		var key := Vector2i(roundi((o.x - _coll_size * 0.5) / _coll_size), roundi((o.z - _coll_size * 0.5) / _coll_size))
		if _chunks.has(key):
			now[i] = true
			PhysicsServer3D.body_set_shape_disabled(body, i, true)
	for i in _off_shapes:
		if not now.has(i) and i < PhysicsServer3D.body_get_shape_count(body):
			var o := PhysicsServer3D.body_get_shape_transform(body, i).origin
			if o.x < 1e19: PhysicsServer3D.body_set_shape_disabled(body, i, false)
	_off_shapes = now

func _refresh_chunks() -> void:
	if _win_img == null: return
	var p := terrain.get_collision_target_position()
	var c0 := Vector2i(floori((p.x - COLL_R) / _coll_size), floori((p.z - COLL_R) / _coll_size))
	var c1 := Vector2i(floori((p.x + COLL_R) / _coll_size), floori((p.z + COLL_R) / _coll_size))
	var want := {}
	for cz in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			var key := Vector2i(cx, cz)
			var ctr := Vector2((cx + 0.5) * _coll_size, (cz + 0.5) * _coll_size)
			if ctr.distance_to(Vector2(p.x, p.z)) > COLL_R: continue
			if _covered(key): want[key] = true
	for key in _chunks.keys():
		if not want.has(key):
			var e: Array = _chunks[key]
			PhysicsServer3D.free_rid(e[0]); PhysicsServer3D.free_rid(e[1])
			_chunks.erase(key)
			_dirty = true
	var built := 0
	for key in want:
		if _chunks.has(key): continue
		if built >= 2: break              # two a frame at most
		_build_chunk(key)
		built += 1

## the whole square inside the window, on loaded tiles
func _covered(key: Vector2i) -> bool:
	var x0 := key.x * _coll_size - _win_tile.x * TILE; var z0 := key.y * _coll_size - _win_tile.y * TILE
	if x0 < 0 or z0 < 0 or x0 + _coll_size > WT * TILE - SP or z0 + _coll_size > WT * TILE - SP: return false
	for tz in range(int(z0 / TILE), int((z0 + _coll_size) / TILE) + 1):
		for tx in range(int(x0 / TILE), int((x0 + _coll_size) / TILE) + 1):
			if tx >= WT or tz >= WT or _win_mask[tz * WT + tx] == 0: return false
	return true

func _build_chunk(key: Vector2i) -> void:
	var n := int(_coll_size / SP) + 1
	var i0 := int((key.x * _coll_size - _win_tile.x * TILE) / SP)
	var k0 := int((key.y * _coll_size - _win_tile.y * TILE) / SP)
	var sub := _win_img.get_region(Rect2i(i0, k0, n, n))
	var hs := sub.get_data().to_float32_array()
	var mn := _win_range.x; var mx := _win_range.y
	var shape := PhysicsServer3D.heightmap_shape_create()
	PhysicsServer3D.shape_set_data(shape, {"width": n, "depth": n, "heights": hs, "min_height": mn, "max_height": mx})
	var body := PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
	PhysicsServer3D.body_set_space(body, get_world_3d().space)
	PhysicsServer3D.body_set_collision_layer(body, terrain.collision_layer)
	PhysicsServer3D.body_set_collision_mask(body, terrain.collision_mask)
	PhysicsServer3D.body_attach_object_instance_id(body, terrain.get_instance_id())
	var pm: PhysicsMaterial = terrain.physics_material
	if pm:
		PhysicsServer3D.body_set_param(body, PhysicsServer3D.BODY_PARAM_FRICTION, pm.friction)
		PhysicsServer3D.body_set_param(body, PhysicsServer3D.BODY_PARAM_BOUNCE, pm.bounce)
	var xf := Transform3D(Basis.from_scale(Vector3(SP, 1.0, SP)), Vector3((key.x + 0.5) * _coll_size, 0.0, (key.y + 0.5) * _coll_size))
	PhysicsServer3D.body_add_shape(body, shape, xf)
	_chunks[key] = [body, shape]
	_dirty = true

func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set("fine_g_par", Vector4.ZERO)
	for e in _chunks.values():
		PhysicsServer3D.free_rid(e[0]); PhysicsServer3D.free_rid(e[1])
	_chunks.clear()
	if _job >= 0: WorkerThreadPool.wait_for_task_completion(_job)
	if inst == self: inst = null

# ---------------------------------------------------------------- the terrain's shader
## 0.2.127: the canopy from afar: past where the trees are drawn the ground under the forest takes the canopy's
## colour and clumpy crowns (vegmask's canopy channel), so the island isn't bare hills beyond the trees
const CANOPY := """
uniform sampler2D _canopy_tex : filter_linear, repeat_disable;
uniform vec3 _canopy_rect = vec3(-10240.0, -10240.0, 15360.0);
uniform vec2 _canopy_d = vec2(400.0, 700.0);
uniform float _canopy_on = 0.0;
float cn_hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float cn_noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(cn_hash(i), cn_hash(i + vec2(1, 0)), u.x), mix(cn_hash(i + vec2(0, 1)), cn_hash(i + vec2(1, 1)), u.x), u.y);
}
"""
const CANOPY_FRAG := """
	if (_canopy_on > 0.5) {
		float cd = length(v_vertex.xz - v_camera_pos.xz);
		float cf = smoothstep(_canopy_d.x, _canopy_d.y, cd);
		if (cf > 0.0) {
			vec2 cuv = (v_vertex.xz - _canopy_rect.xy) / _canopy_rect.z;
			float cn = smoothstep(0.12, 0.65, texture(_canopy_tex, cuv).r);
			float c1 = cn_noise(v_vertex.xz / 9.0), c2 = cn_noise(v_vertex.xz / 31.0 + 7.3);
			float crowns = smoothstep(0.25, 0.75, c1 * 0.6 + c2 * 0.4);
			float k = cf * cn * mix(0.55, 1.0, crowns);
			vec3 ccol = mix(vec3(0.15, 0.21, 0.10), vec3(0.30, 0.35, 0.19), c2) * mix(0.62, 1.12, c1);
			ALBEDO = mix(ALBEDO, ccol, k * 0.95);
			ROUGHNESS = mix(ROUGHNESS, 0.92, k);
			NORMAL_MAP = mix(NORMAL_MAP, normalize(vec3(c1 - 0.5, c2 - 0.5, 1.2)) * 0.5 + 0.5, k * 0.7);
		}
	}
"""
## 0.2.128: the sand wet where the waves reach it, from the ocean's own run-up (shaders/ocean.gdshader: the same
## phase, height and exposure), instead of a painted band: the beach face below the run-up's reach is damp and dark,
## the sand the backwash has just left glistens, and above the reach it's dry. Clean edges along the real ground
const WET := """
global uniform float ocean_t;
uniform sampler2D _wet_sea : filter_linear, repeat_disable;
uniform sampler2D _wet_dist : filter_linear, repeat_disable;
uniform vec4 _wet_rect = vec4(-10240.0, -10240.0, 15360.0, 15360.0);
uniform float _wet_swell = 1.0;
uniform float _wet_on = 0.0;
"""
const WET_FRAG := """
	if (_wet_on > 0.5) {
		vec2 wq = v_vertex.xz;
		float wy = v_vertex.y;
		vec2 wuv = (wq - _wet_rect.xy) / _wet_rect.zw;
		float inland = texture(_wet_dist, wuv).b * 255.0;
		if (wy < 1.6 && inland < 70.0) {
			float expo = mix(0.25, 1.0, texture(_wet_sea, wuv).a);
			float ph = fract(ocean_t / 9.0 + wq.x * 0.0011 + wq.y * 0.0007 + 0.15 * sin(wq.x * 0.013 + wq.y * 0.009));
			float rmax = 0.18 + 0.34 * _wet_swell * expo;
			float rise = smoothstep(0.0, 0.12, ph);
			float drain = pow(1.0 - smoothstep(0.12, 1.0, ph), 1.6);
			float wob = 0.04 * sin(ocean_t * 0.41 + wq.x * 0.0017 + 1.3) - 0.06;
			float sw = rmax * rise * drain + wob;          // the water's edge right now (the ocean's swash)
			float top = rmax - 0.06;                         // how high the waves reach, on average
			// the damp line: a little ragged, not a contour drawn with a ruler
			float edge = (cn_noise(wq * 0.8) - 0.5) * 0.07 + (cn_noise(wq * 0.13 + 3.1) - 0.5) * 0.12;
			float damp = 1.0 - smoothstep(top, top + 0.32, wy + edge);
			// the glisten the backwash leaves: just above the falling water, where this wave reached
			float sheen = (1.0 - smoothstep(0.0, 0.09, wy - sw)) * (1.0 - smoothstep(top + 0.02, top + 0.08, wy)) * smoothstep(0.1, 0.2, ph);
			float near = 1.0 - smoothstep(35.0, 70.0, inland);
			// (0.2.129: only out of the water: under it the sea's own colour; wetting the sea floor made it a dark mirror,
			// bug_20261207_085116)
			float dry_side = smoothstep(sw - 0.03, sw + 0.02, wy) * smoothstep(-0.35, -0.1, wy);
			damp *= near * dry_side; sheen *= near * dry_side;
			ALBEDO *= mix(1.0, 0.58, damp);
			ALBEDO = mix(ALBEDO, ALBEDO * vec3(0.96, 0.98, 1.04), sheen);
			ROUGHNESS = mix(ROUGHNESS, 0.42, damp);
			ROUGHNESS = mix(ROUGHNESS, 0.07, sheen);
		}
	}
"""
const UNI := """
uniform highp sampler2D _fine_tex : filter_nearest, repeat_disable;
uniform highp sampler2D _fine_mask : filter_nearest, repeat_disable;
uniform vec2 _fine_origin = vec2(0.0);
uniform vec2 _fine_centre = vec2(0.0);
uniform vec2 _fine_fade = vec2(150.0, 185.0);
uniform float _fine_on = 0.0;
uniform float _fine_k = 1.0;

float fine_present(ivec2 t) {
	if (t.x < 0 || t.y < 0 || t.x >= %d || t.y >= %d) return 0.0;
	return texelFetch(_fine_mask, ivec2(t.x / %d, t.y / %d), 0).r;
}
// premultiplied: x = sum of weight * present * height, y = sum of weight * present (exact bilinear, manual)
vec2 fine_sample(vec2 p) {
	vec2 f = (p - _fine_origin) * %.1f;
	ivec2 i = ivec2(floor(f));
	vec2 t = f - vec2(i);
	vec2 r = vec2(0.0);
	for (int k = 0; k < 4; k++) {
		ivec2 o = ivec2(k & 1, k >> 1);
		ivec2 q = i + o;
		float w = (o.x == 1 ? t.x : 1.0 - t.x) * (o.y == 1 ? t.y : 1.0 - t.y);
		float pr = fine_present(q);
		if (pr > 0.0) r += vec2(texelFetch(_fine_tex, q, 0).r * w * pr, w * pr);
	}
	return r;
}
float fine_fade(vec2 p) {
	vec2 d = abs(p - _fine_centre);
	return _fine_on * (1.0 - smoothstep(_fine_fade.x, _fine_fade.y, max(d.x, d.y)));
}
float fine_height(vec2 a, vec2 b, float lerp_k, vec2 p, float h) {
	float fd = fine_fade(p);
	if (fd <= 0.0) return h;
	vec2 s = mix(fine_sample(a), fine_sample(b), lerp_k);
	return h + fd * (s.x - s.y * h) * _fine_k;
}
vec3 fine_normal(vec2 p, vec3 n) {
	float fd = fine_fade(p);
	if (fd <= 0.0) return n;
	vec2 f = (p - _fine_origin) * %.1f;
	ivec2 c = ivec2(floor(f));
	float pr = min(min(fine_present(c - ivec2(2)), fine_present(c + ivec2(2))), min(fine_present(c + ivec2(2, -2)), fine_present(c + ivec2(-2, 2))));
	if (pr <= 0.0) return n;
	// the slope of the bilinear surface in this half-metre cell (4 fetches; no float filtering needed)
	vec2 t = f - vec2(c);
	float h00 = texelFetch(_fine_tex, c, 0).r;
	float h10 = texelFetch(_fine_tex, c + ivec2(1, 0), 0).r;
	float h01 = texelFetch(_fine_tex, c + ivec2(0, 1), 0).r;
	float h11 = texelFetch(_fine_tex, c + ivec2(1, 1), 0).r;
	float dx = mix(h10 - h00, h11 - h01, t.y);
	float dz = mix(h01 - h00, h11 - h10, t.x);
	vec3 nf = normalize(vec3(-dx, %.2f, -dz));
	return normalize(mix(n, nf, fd * pr));
}
"""

func _patch_shader() -> void:
	for i in 3: await get_tree().process_frame
	var mat: Terrain3DMaterial = terrain.material
	var code := RenderingServer.shader_get_code(mat.get_shader_rid())
	var dump := OS.get_environment("FINE_DUMP")
	if dump != "":
		var f := FileAccess.open(dump, FileAccess.WRITE); if f: f.store_string(code)
	var v_old := "v_vertex.y = h;"
	var n_old := "vec3 w_tangent = normalize(cross(w_normal, vec3(0.0, 0.0, 1.0)));"
	var rm := code.find("render_mode")
	var rm_end := code.find(";", rm) if rm >= 0 else -1
	if code == "" or rm_end < 0 or code.count(v_old) != 1 or code.count(n_old) != 1:
		push_warning("fine ground: the terrain shader isn't the one expected; fine ground off")
		print("FINE shader patch failed (code %d chars)" % code.length())
		if OS.get_environment("FINE_FORCE") == "": ok = false      # (tests: keep the collision headless)
		return
	var uni := UNI % [WN, WN, NS, NS, 1.0 / SP, 1.0 / SP, SP]
	var wet := _wet_ready()
	code = code.substr(0, rm_end + 1) + "\n" + uni + CANOPY + (WET if wet else "") + code.substr(rm_end + 1)
	# the far canopy, ahead of the roads' paint (a road shows through the trees)
	var ao := code.rfind("AO_LIGHT_AFFECT = mat.ao_affect;")
	if ao >= 0:
		var nl := code.find("\n", ao)
		code = code.substr(0, nl + 1) + (WET_FRAG if wet else "") + CANOPY_FRAG + code.substr(nl + 1)
	code = code.replace(v_old, "h = fine_height(start_pos * _vertex_spacing, end_pos * _vertex_spacing, vertex_lerp, v_vertex.xz, h);\n\t\t" + v_old)
	code = code.replace(n_old, "w_normal = fine_normal(v_vertex.xz, w_normal);\n\t" + n_old)
	var sh := Shader.new()
	sh.code = code
	mat.shader_override = sh
	mat.shader_override_enabled = true
	shaded = true
	if dump != "":
		var f2 := FileAccess.open(dump + ".patched", FileAccess.WRITE); if f2: f2.store_string(code)
	await get_tree().process_frame
	_apply_params(_win_mask.has(255))
	print("FINE shader patched")
