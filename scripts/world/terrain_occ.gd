class_name TerrainOcc
extends Node3D
## 0.2.100: the hills as occluders, so the renderer skips what they hide (occlusion culling only had the buildings: a
## whole forest or town behind a ridge was still drawn). Built from tools/terrain_occ.py's grids, whose every point
## is the lowest ground within a grid step less 1.5 m, so a triangle never stands above the ground it stands for.
## 1280 m chunks round the camera out to FAR: 40 m triangles within NEAR, 160 m beyond. Env TERRAIN_OCC_OFF=1.

const X0 := -10240.0
const Z0 := -20480.0
const CHUNK := 1280.0
const NEAR := 1800.0
const FAR := 6000.0
var main
var _g40 := PackedByteArray()
var _g160 := PackedByteArray()
var _chunks := {}             # Vector2i -> [OccluderInstance3D, lod]
var _t := 0.0

func setup(m) -> void:
	main = m
	if OS.get_environment("TERRAIN_OCC_OFF") != "": return
	_g40 = FileAccess.get_file_as_bytes(WorldDef.file("res://assets/world/occ_h40.bin"))
	_g160 = FileAccess.get_file_as_bytes(WorldDef.file("res://assets/world/occ_h160.bin"))
	print("TERRAIN occluders ", _g40.size() > 0 and _g160.size() > 0)

func _h(g: PackedByteArray, n: int, step: float, x: float, z: float) -> float:
	var i := clampi(roundi((x - X0) / step), 0, n - 1)
	var j := clampi(roundi((z - Z0) / step), 0, n - 1)
	var q := g.decode_u16((j * n + i) * 2)
	return NAN if q == 0 else q / 10.0 - 200.0

## 0.2.117: timed (Prof "terrain occluders")
func _process(dt: float) -> void:
	var _pt := Prof.t()
	_process_timed(dt)
	Prof.add("terrain occluders", _pt)

func _process_timed(dt: float) -> void:
	if _g40.is_empty(): return
	_t -= dt
	if _t > 0.0: return
	_t = 0.5
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var p := cam.global_position
	var c := Vector2i(floori((p.x - X0) / CHUNK), floori((p.z - Z0) / CHUNK))
	var r := ceili(FAR / CHUNK)
	var want := {}
	var built := 0
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var k := c + Vector2i(dx, dz)
			if k.x < 0 or k.y < 0 or k.x >= 28 or k.y >= 28: continue
			var cx := X0 + (k.x + 0.5) * CHUNK
			var cz := Z0 + (k.y + 0.5) * CHUNK
			var d := maxf(Vector2(p.x - cx, p.z - cz).length() - CHUNK * 0.7, 0.0)
			if d > FAR: continue
			var lod := 0 if d < NEAR else 1
			want[k] = true
			var have: Array = _chunks.get(k, [])
			if not have.is_empty() and int(have[1]) == lod: continue
			if built >= 3: continue                  # a few a go: they're quick, but not free
			if not have.is_empty(): (have[0] as Node).queue_free()
			var oi := _build(k, lod)
			_chunks[k] = [oi, lod]
			built += 1
	for k in _chunks.keys():
		if not want.has(k):
			(_chunks[k][0] as Node).queue_free()
			_chunks.erase(k)

func _build(k: Vector2i, lod: int) -> OccluderInstance3D:
	var step := 40.0 if lod == 0 else 160.0
	var g := _g40 if lod == 0 else _g160
	var n := 896 if lod == 0 else 224
	var m := int(CHUNK / step)
	var x0 := X0 + k.x * CHUNK
	var z0 := Z0 + k.y * CHUNK
	var verts := PackedVector3Array()
	verts.resize((m + 1) * (m + 1))
	var ok := PackedByteArray()
	ok.resize((m + 1) * (m + 1))
	for j in m + 1:
		for i in m + 1:
			var x := x0 + i * step
			var z := z0 + j * step
			var h := _h(g, n, step, x, z)
			ok[j * (m + 1) + i] = 0 if is_nan(h) else 1
			verts[j * (m + 1) + i] = Vector3(x, -150.0 if is_nan(h) else h, z)
	var idx := PackedInt32Array()
	for j in m:
		for i in m:
			var a := j * (m + 1) + i
			var b := a + 1
			var cc := a + m + 1
			var dd := cc + 1
			if ok[a] == 0 or ok[b] == 0 or ok[cc] == 0 or ok[dd] == 0: continue
			idx.append_array([a, b, dd, a, dd, cc])
	var ao := ArrayOccluder3D.new()
	ao.set_arrays(verts, idx)
	var oi := OccluderInstance3D.new()
	oi.occluder = ao
	add_child(oi)
	return oi
