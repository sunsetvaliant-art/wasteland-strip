class_name FarTrees
extends Node3D
## 0.2.129: the forest beyond where the real trees are drawn, as impostors (shaders/impostor.gdshader, baked by
## tools/bake_impostors.gd): every ~14 m of canopy (the plant map's) out to 3-4.5 km by the tree distance setting gets
## a tree card of the kind that grows there (the plant community's: ironbark and bloodwood on the open hills, brush
## box and figs in the gullies, hoop pines, paperbarks in the swamps, she-oaks and Moreton Bay ash on the shore),
## so the hills have trees on their skylines instead of bare ground. 512 m squares, built on a worker thread, one
## draw each. FAR_TREES_OFF turns it off.

const CELL := 512.0
const STEP := 14.0
var main
var mat: ShaderMaterial
var info := {}
var kinds: Array = []
var far_r := 3000.0
var near_r := 650.0
var _cells := {}                 # Vector2i -> MultiMeshInstance3D (or null while building)
var _want: Array = []
var _job := -1
var _job_key := Vector2i.ZERO
var _job_data: PackedFloat32Array
var _job_n := 0
var _last := Vector3(INF, 0, INF)
var _quad: QuadMesh
static var inst: FarTrees

## which kinds grow in which community (Magnetic's), and for the other worlds' forest types
const MIX := {
	"m_ironbark": {"ironbark0": 0.45, "bloodwood0": 0.4, "moretonash0": 0.3, "casuarina0": 0.1},
	"m_lowwood": {"brushbox0": 0.35, "ironbark0": 0.2, "bloodwood0": 0.15, "fig0": 0.12},
	"m_brushbox": {"brushbox0": 0.9, "casuarina0": 0.1},
	"m_vine": {"fig0": 0.5, "hooppine0": 0.3, "brushbox0": 0.2},
	"m_hooppine": {"hooppine0": 0.8, "fig0": 0.2},
	"m_alluvial": {"bloodwood0": 0.3, "moretonash0": 0.3, "paperbark0": 0.2, "casuarina0": 0.15},
	"m_beach": {"moretonash0": 0.4, "casuarina0": 0.5},
	"m_teatree": {"paperbark0": 1.0},
	"m_grass": {"moretonash0": 0.35, "bloodwood0": 0.35, "ironbark0": 0.3},
	"m_town": {"fig0": 0.4, "moretonash0": 0.4},
	"rain": {"fig0": 0.4, "brushbox0": 0.35, "hooppine0": 0.25},
	"wetscl": {"brushbox0": 0.5, "fig0": 0.2, "ironbark0": 0.3},
	"dryscl": {"ironbark0": 0.4, "bloodwood0": 0.3, "moretonash0": 0.3},
	"swamp": {"paperbark0": 0.8, "casuarina0": 0.2},
	"littoral": {"casuarina0": 0.5, "moretonash0": 0.3, "paperbark0": 0.2},
	"": {"ironbark0": 0.4, "brushbox0": 0.3, "bloodwood0": 0.3},
}
const NONE := ["m_mangrove", "m_saltmarsh"]

func setup(m) -> void:
	main = m
	inst = self
	var js = JSON.parse_string(FileAccess.get_file_as_string("res://assets/veg/imp/trees.json"))
	if not js is Dictionary:
		set_process(false); return
	info = js.kinds
	kinds.resize(info.size())
	for k in info: kinds[int(info[k].index)] = k
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/impostor.gdshader")
	mat.set_shader_parameter("atlas", load("res://assets/veg/imp/trees.png"))
	mat.set_shader_parameter("kinds", float(kinds.size()))
	mat.set_shader_parameter("grid", float(js.grid))
	_quad = QuadMesh.new()
	_quad.size = Vector2(2, 2)

func _ranges() -> void:
	var tr: float = main.veg.TREE_R if main.get("veg") and main.veg else 650.0
	near_r = tr
	far_r = clampf(tr * 4.0, 1800.0, 4500.0)
	mat.set_shader_parameter("fade_near", Vector2(near_r - 60.0, near_r + 20.0))
	mat.set_shader_parameter("fade_far", Vector2(far_r - 400.0, far_r))

func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var c := cam.global_position
	if _job >= 0 and WorkerThreadPool.is_task_completed(_job):
		WorkerThreadPool.wait_for_task_completion(_job)
		_job = -1
		_take()
	if Vector2(c.x - _last.x, c.z - _last.z).length() > 128.0:
		_last = c
		_ranges()
		_plan(c)
	if _job < 0 and not _want.is_empty():
		_job_key = _want.pop_front()
		_job = WorkerThreadPool.add_task(_build.bind(_job_key))

## the squares in the ring (nearest first), and drop the ones out of it
func _plan(c: Vector3) -> void:
	var n := int(ceil(far_r / CELL)) + 1
	var cc := Vector2i(floori(c.x / CELL), floori(c.z / CELL))
	var keep := {}
	var list := []
	for iz in range(-n, n + 1):
		for ix in range(-n, n + 1):
			var k := cc + Vector2i(ix, iz)
			var x0 := k.x * CELL; var z0 := k.y * CELL
			var nx := clampf(c.x, x0, x0 + CELL) - c.x; var nz := clampf(c.z, z0, z0 + CELL) - c.z
			var dn := sqrt(nx * nx + nz * nz)
			var fx := maxf(absf(x0 - c.x), absf(x0 + CELL - c.x)); var fz := maxf(absf(z0 - c.z), absf(z0 + CELL - c.z))
			if dn > far_r or sqrt(fx * fx + fz * fz) < near_r - 80.0: continue
			keep[k] = true
			if not _cells.has(k): list.append([dn, k])
	for k in _cells.keys():
		if not keep.has(k):
			if _cells[k]: _cells[k].queue_free()
			_cells.erase(k)
	list.sort_custom(func(a, b): return a[0] < b[0])
	_want = list.map(func(e): return e[1])

func _build(key: Vector2i) -> void:
	var veg = main.veg
	var t3 = main.terrain.data
	var out := PackedFloat32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key) ^ 0x5eed
	var per := int(CELL / STEP)
	var n := 0
	for j in per:
		for i in per:
			var x := key.x * CELL + (i + rng.randf_range(0.1, 0.9)) * STEP
			var z := key.y * CELL + (j + rng.randf_range(0.1, 0.9)) * STEP
			var u := rng.randf()
			if veg == null or veg.mask == null: continue
			var m: Color = veg.sample(x, z)
			var p := smoothstep(0.18, 0.7, m.r) * 0.9
			if u > p: continue
			var ft: String = veg.forest_type(x, z, m)
			if ft in NONE: continue
			var mix: Dictionary = MIX.get(ft, MIX[""])
			var tot := 0.0
			for k in mix: tot += float(mix[k])
			var pick := rng.randf() * tot
			var kind := "ironbark0"
			for k in mix:
				pick -= float(mix[k])
				if pick <= 0.0:
					kind = k; break
			if not info.has(kind): continue
			var h: float = t3.get_height(Vector3(x, 0, z))
			if is_nan(h) or h < 0.6: continue
			var s := rng.randf_range(0.75, 1.2)
			var inf: Dictionary = info[kind]
			out.append_array([x, h + float(inf.centre_y) * s, z, float(inf.index), float(inf.radius) * s, rng.randf()])
			n += 1
	_job_data = out
	_job_n = n

func _take() -> void:
	if _job_n == 0:
		_cells[_job_key] = null
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _quad
	mm.instance_count = _job_n
	var lo := Vector3(INF, INF, INF); var hi := -lo
	for i in _job_n:
		var o := i * 6
		var p := Vector3(_job_data[o], _job_data[o + 1], _job_data[o + 2])
		mm.set_instance_transform(i, Transform3D(Basis(), p))
		mm.set_instance_custom_data(i, Color(_job_data[o + 3], _job_data[o + 4], _job_data[o + 5], 0.0))
		lo = lo.min(p); hi = hi.max(p)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(lo - Vector3(20, 25, 20), hi - lo + Vector3(40, 50, 40))
	add_child(mi)
	if _cells.has(_job_key) and _cells[_job_key]: _cells[_job_key].queue_free()
	_cells[_job_key] = mi
