class_name GrassBlades
extends Node3D
## 0.2.128: a carpet of single grass blades round the camera, under the clumps and tussocks (shaders/grass_blade.gdshader,
## after Ghost of Tsushima / 2Retr0's GodotGrass). Two GPU-instanced patches: 4 m squares of blades with 3 segments
## near you, single tapered blades further out to the grass distance. Where it grows, how tall and how dry comes
## from a data texture worked out on a worker thread for 96 m round the camera (1 m): the ground's height (the
## half-metre LiDAR on Magnetic), the ground's kind (lawn and rough grass full, litter and grit sparse, none on sand,
## rock, mud or the roads), the plant community (Magnetic's tall tussock grass under the open woodland, lawns in
## town, little under the closed forest). Off with GRASS_BLADES_OFF or on the Low setting.

const N := 96                 # data texture: 96 x 96 m at 1 m
const PATCH := 4.0
const RECENTRE := 12.0
const NEAR_R := 9.0
const NEAR_PER_M2 := 180
const FAR_PER_M2 := 55
var main
var data_tex: ImageTexture
var mat_near: ShaderMaterial
var mat_far: ShaderMaterial
var mm_near: MultiMeshInstance3D
var mm_far: MultiMeshInstance3D
var radius := 24.0
var density := 1.0
var _centre := Vector2(INF, INF)
var _job := -1
var _job_img: Image
var _job_origin := Vector2.ZERO
var _cell := Vector2i(1 << 30, 0)
var _wind_tex: NoiseTexture2D
var _fver := -1
static var inst: GrassBlades

func setup(m) -> void:
	main = m
	inst = self
	var sh := load("res://shaders/grass_blade.gdshader")
	_wind_tex = NoiseTexture2D.new()
	_wind_tex.width = 256; _wind_tex.height = 256
	_wind_tex.seamless = true
	_wind_tex.generate_mipmaps = true
	var fn := FastNoiseLite.new()
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.frequency = 0.02
	_wind_tex.noise = fn
	var img := Image.create_empty(N, N, false, Image.FORMAT_RGBAF)
	data_tex = ImageTexture.create_from_image(img)
	mat_near = ShaderMaterial.new(); mat_near.shader = sh
	mat_far = ShaderMaterial.new(); mat_far.shader = sh
	for mt in [mat_near, mat_far]:
		mt.set_shader_parameter("gdata", data_tex)
		mt.set_shader_parameter("wind_noise", _wind_tex)
		mt.set_shader_parameter("grect", Vector4(0, 0, N, 1))
		mt.set_shader_parameter("tall", 1.0)
		if WorldDef.magnetic():
			# the dry tropics: tussock grass goes gold and straw through the dry season, over gum-leaf litter
			mt.set_shader_parameter("col_green", Color(0.32, 0.35, 0.14))
			mt.set_shader_parameter("col_tip", Color(0.5, 0.47, 0.25))
			mt.set_shader_parameter("col_dry", Color(0.66, 0.57, 0.31))
			mt.set_shader_parameter("col_far", Color(0.38, 0.32, 0.24))
	# 0.2.138: thin blades, close packed (180 / 55 a square metre, were 48 / 22 and 4-5 cm wide); the far ones fewer and twice as
	# wide (Ghost of Tsushima's trade), one segment each; the near ones four, bunched toward the tip
	mat_far.set_shader_parameter("near_hide", NEAR_R)
	mat_far.set_shader_parameter("widen", 2.2)
	mat_far.set_shader_parameter("keep_k", 1.0)
	mat_near.set_shader_parameter("near_hide", 0.0)
	mat_near.set_shader_parameter("radius", NEAR_R + 1.5)
	mm_near = _mmi(_patch_mesh(NEAR_PER_M2, 4), mat_near)
	mm_far = _mmi(_patch_mesh(FAR_PER_M2, 1), mat_far)
	_apply_settings()

func _mmi(mesh: ArrayMesh, mt: ShaderMaterial) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mt
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-200, -60, -200), Vector3(400, 900, 400))
	add_child(mi)
	return mi

## A 4 m patch of blade roots: per m^2 `per_m2`, `seg` segments each (1: one tapered triangle)
func _patch_mesh(per_m2: int, seg: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1300 + seg
	var n := int(PATCH * PATCH * per_m2)
	var v := PackedVector3Array(); var uv := PackedVector2Array(); var col := PackedColorArray(); var idx := PackedInt32Array()
	for b in n:
		var p := Vector3(rng.randf() * PATCH, 0.0, rng.randf() * PATCH)
		var c := Color(rng.randf(), rng.randf(), rng.randf(), 1.0)
		var base := v.size()
		for s in seg:
			var t := float(s) / seg
			for side in [-1.0, 1.0]:
				v.append(p); uv.append(Vector2(side, t)); col.append(c)
		v.append(p); uv.append(Vector2(0.0, 1.0)); col.append(c)
		for s in seg:
			var a := base + s * 2
			if s < seg - 1:
				idx.append_array([a, a + 1, a + 3, a, a + 3, a + 2])
			else:
				idx.append_array([a, a + 1, a + 2])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_COLOR] = col; arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.custom_aabb = AABB(Vector3(-1, -60, -1), Vector3(PATCH + 2, 900, PATCH + 2))
	return am

func _apply_settings() -> void:
	var gr: float = main.veg.GRASS_R if main.get("veg") and main.veg else 45.0
	density = clampf(float(main.veg.density) if main.get("veg") and main.veg else 1.0, 0.3, 1.5)
	radius = clampf(gr * 0.5, 14.0, 34.0)
	for mt in [mat_near, mat_far]:
		mt.set_shader_parameter("keep_k", density)
	mat_far.set_shader_parameter("radius", radius)
	_cell = Vector2i(1 << 30, 0)

var _t := 0.0
func _process(dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var c := cam.global_position
	# (0.2.147: its own setting, Graphics > Blade grass; off on the Low preset)
	visible = main.veg == null or main.veg.blades_on()
	if not visible: return
	_t -= dt
	if _t <= 0.0:
		_t = 1.0
		if main.veg and (absf(main.veg.GRASS_R * 0.5 - radius) > 0.5 and radius < 34.0 or absf(clampf(main.veg.density, 0.3, 1.5) - density) > 0.01): _apply_settings()
		_pushers(c)
	# the data round the camera, on a worker
	if _job >= 0 and WorkerThreadPool.is_task_completed(_job):
		WorkerThreadPool.wait_for_task_completion(_job)
		_job = -1
		data_tex.update(_job_img)
		for mt in [mat_near, mat_far]: mt.set_shader_parameter("grect", Vector4(_job_origin.x, _job_origin.y, N, 1))
	# (a new half-metre window: its heights are the ground now, build again: bug_20261207_085116, grass floating)
	if FineGround.inst and FineGround.inst.win_ver != _fver:
		_fver = FineGround.inst.win_ver
		_centre = Vector2(INF, INF)
	if _job < 0 and Vector2(c.x, c.z).distance_to(_centre) > RECENTRE:
		_centre = Vector2(snappedf(c.x, 4.0), snappedf(c.z, 4.0))
		_job_origin = _centre - Vector2(N, N) * 0.5
		_job = WorkerThreadPool.add_task(_build_data.bind(_job_origin))
	# the patches round the camera (4 m grid)
	var cell := Vector2i(floori(c.x / PATCH), floori(c.z / PATCH))
	if cell != _cell:
		_cell = cell
		_lay(mm_near, cell, NEAR_R + 2.0, 0.0)
		_lay(mm_far, cell, radius + 2.0, NEAR_R - 3.0)

func _lay(mi: MultiMeshInstance3D, cell: Vector2i, r: float, r_in: float) -> void:
	var n := int(ceil(r / PATCH)) + 1
	var xs: Array[Transform3D] = []
	var cx := (cell.x + 0.5) * PATCH; var cz := (cell.y + 0.5) * PATCH
	for iz in range(-n, n + 1):
		for ix in range(-n, n + 1):
			var x0 := (cell.x + ix) * PATCH; var z0 := (cell.y + iz) * PATCH
			# nearest and farthest point of the square from the camera's cell centre
			var nx := clampf(cx, x0, x0 + PATCH) - cx; var nz := clampf(cz, z0, z0 + PATCH) - cz
			var dn := sqrt(nx * nx + nz * nz)
			var fx := maxf(absf(x0 - cx), absf(x0 + PATCH - cx)); var fz := maxf(absf(z0 - cz), absf(z0 + PATCH - cz))
			if dn > r or sqrt(fx * fx + fz * fz) < r_in: continue
			xs.append(Transform3D(Basis(), Vector3(x0, 0.0, z0)))
	var mm := mi.multimesh
	mm.instance_count = xs.size()
	for i in xs.size(): mm.set_instance_transform(i, xs[i])
	mi.global_position = Vector3.ZERO
	mi.custom_aabb = AABB(Vector3(cx - r - 8.0, -60.0, cz - r - 8.0), Vector3(r * 2 + 16.0, 900.0, r * 2 + 16.0))

func _pushers(c: Vector3) -> void:
	var ps: Array[Vector4] = []
	var p = main.player
	if p and p.vehicle == null: ps.append(Vector4(p.global_position.x, p.global_position.y, p.global_position.z, 0.9))
	for car in get_tree().get_nodes_in_group("vehicles"):
		if ps.size() >= 8: break
		if car is Node3D and (car as Node3D).global_position.distance_to(c) < radius + 10.0:
			var g: Vector3 = (car as Node3D).global_position
			ps.append(Vector4(g.x, g.y - 0.6, g.z, 2.6))
	while ps.size() < 8: ps.append(Vector4(0, 0, 0, 0))
	for mt in [mat_near, mat_far]: mt.set_shader_parameter("pushers", ps)
	# the wind's way: the storms' (or the trade wind from the south-east on the island)
	# (the clouds' drift, sky_cycle.gd: the same steering wind)
	var wd := Vector2(1.0, 0.35).normalized()
	for mt in [mat_near, mat_far]: mt.set_shader_parameter("wind_dir", wd)

# ---------------------------------------------------------------- the data (worker thread)
## per ground texture slot: how much grass on it
const KIND_GRASS := [1.0, 0.3, 0.0, 0.2, 0.0, 0.25, 0.15, 0.0, 1.0, 0.0, 0.0, 0.0]
const KIND_GRASS_MAG := [0.4, 0.25, 0.0, 0.2, 0.0, 0.25, 0.15, 0.0, 1.0, 0.0, 0.0, 0.0]
const DRY_MAG := {"m_ironbark": 0.7, "m_lowwood": 0.6, "m_alluvial": 0.35, "m_grass": 0.55, "m_teatree": 0.3,
	"m_beach": 0.5, "m_saltmarsh": 0.4, "m_town": 0.12, "m_brushbox": 0.3, "m_hooppine": 0.45, "m_vine": 0.2}

func _build_data(origin: Vector2) -> void:
	var img := Image.create_empty(N, N, false, Image.FORMAT_RGBAF)
	var veg = main.veg
	var mag := WorldDef.magnetic()
	var kinds: Array = KIND_GRASS_MAG if mag else KIND_GRASS
	var t3 = main.terrain.data
	var roads = main.get("roads")
	# the grass first at 2 m (the ground kind, the plants), then the height at every metre
	var G := N / 2
	var dens := PackedFloat32Array(); dens.resize(G * G)
	var tall := PackedFloat32Array(); tall.resize(G * G)
	var dry := PackedFloat32Array(); dry.resize(G * G)
	for j in G:
		for i in G:
			var x := origin.x + i * 2.0 + 1.0; var z := origin.y + j * 2.0 + 1.0
			var k := 0.0
			var tv: Vector3 = t3.get_texture_id(Vector3(x, 0, z))
			if not is_nan(tv.x):
				var a: float = kinds[clampi(int(tv.x), 0, 11)]; var b: float = kinds[clampi(int(tv.y), 0, 11)]
				# (the overlay only counts where it shows: Terrain3D's height blend hides a small one completely)
				k = lerpf(a, b, smoothstep(0.25, 0.7, tv.z))
			var tl := 1.0; var dr := 0.35
			if veg and veg.mask:
				var m: Color = veg.sample(x, z)
				k *= clampf(1.0 - m.r * 0.55, 0.0, 1.0) * (1.0 - m.b * 0.3)
				if mag:
					var ft: String = veg.forest_type(x, z, m)
					var gm: Vector2 = veg.GRASS_MAG.get(ft, Vector2.ONE)
					k *= clampf(gm.x, 0.0, 1.3)
					tl = gm.y
					dr = DRY_MAG.get(ft, 0.4)
				else:
					dr = 0.2
			if k > 0.0 and roads and roads.has_method("on_road") and roads.on_road(x, z): k = 0.0
			# (none through the slabs, floors, car parks and yards: the buildings' lots)
			if k > 0.0 and Buildings.blocked(x, z, 0.5): k = 0.0
			# 0.2.141: round the houses it's a mown lawn: short, thick and green
			if k > 0.0:
				var yd := Buildings.yard(x, z)
				if yd > 0.0:
					tl = lerpf(tl, 0.7, yd)
					dr = lerpf(dr, 0.1, yd)
					k = lerpf(k, maxf(k, 0.85), yd)
			dens[j * G + i] = k; tall[j * G + i] = tl; dry[j * G + i] = dr
	for j in N:
		for i in N:
			var x := origin.x + i + 0.5; var z := origin.y + j + 0.5
			var h: float = main.height_at(x, z)
			var gi := clampi(int((i) / 2.0), 0, G - 1); var gj := clampi(int((j) / 2.0), 0, G - 1)
			var o := gj * G + gi
			img.set_pixel(i, j, Color(h, dens[o], tall[o], dry[o]))
	_job_img = img
