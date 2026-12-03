class_name WaterLevel
extends Node
## 0.2.85: how high the water is at a point: the sea (0.1 m), the rivers and creeks (their surface meshes' triangles,
## indexed only where something asks, so nothing pays for the 550k triangles at load), and a flood (Floods sets `flood`: water up to that height over the low ground away from the open sea).
## Boats float on it; cars and trailers get wet in it.

const SEA := 0.1
const CELL := 512.0

static var inst: WaterLevel
static var dry: Array = []      # Rect2s with no water in them (Tweed City's car park is below sea level)
var main
var flood := 0.0                # metres above sea level the floods have reached (0: none)
var _rivers: Array = []         # [aabb, MeshInstance3D, [faces, cells] once asked]
var _grid := {}                 # Vector2i (512 m cell) -> [river indices]
var _sea_img: Image             # sea_dist.png: where the open sea is (no flood there)
var _sea_rect := Vector4.ZERO

func setup(m) -> void:
	inst = self
	main = m
	if ResourceLoader.exists(WorldDef.file("res://assets/world/sea_dist.png")):
		var t: Texture2D = load(WorldDef.file("res://assets/world/sea_dist.png"))
		_sea_img = t.get_image()
		if _sea_img and _sea_img.is_compressed(): _sea_img.decompress()
		_sea_rect = Vector4(WorldDef.sea_origin().x, WorldDef.sea_origin().y, _sea_img.get_width() * 10.0, _sea_img.get_height() * 10.0)

## A river or creek surface mesh (main._build_water)
func add_river(mi: MeshInstance3D) -> void:
	if mi.mesh == null: return
	var ab: AABB = mi.global_transform * mi.mesh.get_aabb()
	var i := _rivers.size()
	_rivers.append([ab, mi, null])
	for gx in range(floori(ab.position.x / CELL), floori(ab.end.x / CELL) + 1):
		for gz in range(floori(ab.position.z / CELL), floori(ab.end.z / CELL) + 1):
			var k := Vector2i(gx, gz)
			if not _grid.has(k): _grid[k] = []
			_grid[k].append(i)

## 0.2.86: a river's surface triangles, bucketed into 8 m cells, read straight off its mesh the first time anything
## asks near it (no physics bodies: the wheels' and feet's rays would have stood on the water)
const TC := 8.0
func _tris(i: int) -> void:
	var e: Array = _rivers[i]
	if e[2] != null: return
	var mi: MeshInstance3D = e[1]
	var t0 := Time.get_ticks_msec()
	var faces := PackedVector3Array()
	var cells := {}
	if is_instance_valid(mi) and mi.mesh:
		var xf := mi.global_transform
		var f := mi.mesh.get_faces()
		faces.resize(f.size())
		for k in f.size(): faces[k] = xf * f[k]
		for t in faces.size() / 3:
			var a := faces[t * 3]; var b := faces[t * 3 + 1]; var c := faces[t * 3 + 2]
			for gx in range(floori(minf(a.x, minf(b.x, c.x)) / TC), floori(maxf(a.x, maxf(b.x, c.x)) / TC) + 1):
				for gz in range(floori(minf(a.z, minf(b.z, c.z)) / TC), floori(maxf(a.z, maxf(b.z, c.z)) / TC) + 1):
					var key := Vector2i(gx, gz)
					if not cells.has(key): cells[key] = PackedInt32Array()
					(cells[key] as PackedInt32Array).append(t)
	e[2] = [faces, cells]
	if OS.is_debug_build() and Time.get_ticks_msec() - t0 > 30:
		print("WATER river %d: %d triangles indexed in %d ms" % [i, faces.size() / 3, Time.get_ticks_msec() - t0])

func _surface(i: int, x: float, z: float) -> float:
	_tris(i)
	var d: Array = _rivers[i][2]
	var list = (d[1] as Dictionary).get(Vector2i(floori(x / TC), floori(z / TC)))
	if list == null: return -INF
	var faces: PackedVector3Array = d[0]
	var best := -INF
	var p := Vector2(x, z)
	for t in (list as PackedInt32Array):
		var a := faces[t * 3]; var b := faces[t * 3 + 1]; var c := faces[t * 3 + 2]
		var v0 := Vector2(b.x - a.x, b.z - a.z); var v1 := Vector2(c.x - a.x, c.z - a.z); var v2 := p - Vector2(a.x, a.z)
		var den := v0.x * v1.y - v1.x * v0.y
		if absf(den) < 1e-9: continue
		var u := (v2.x * v1.y - v1.x * v2.y) / den
		var v := (v0.x * v2.y - v2.x * v0.y) / den
		if u < -0.001 or v < -0.001 or u + v > 1.002: continue
		best = maxf(best, a.y + (b.y - a.y) * u + (c.y - a.y) * v)
	return best

## The water's height at (x, z), or -INF where there's none (the sea counts everywhere: it's under all the land)
static func at(x: float, z: float) -> float:
	if inst == null: return SEA
	return inst._at(x, z)

func _at(x: float, z: float) -> float:
	for r: Rect2 in dry:
		if r.has_point(Vector2(x, z)): return -INF
	# the sea where it's the sea (off the coast, or the ground under it is below sea level), not in a basement or
	# under a building dug below 0 m inland
	var h := -INF
	if _seaside(x, z) or (main and float(main.height_at(x, z)) < SEA - 0.05): h = Ocean.height(x, z) if Ocean.active() else SEA
	if flood > 0.0 and not open_sea(x, z): h = maxf(h, SEA + flood)
	var k := Vector2i(floori(x / CELL), floori(z / CELL))
	var list: Array = _grid.get(k, [])
	if list.is_empty(): return h
	for i in list:
		var ab: AABB = _rivers[i][0]
		if x < ab.position.x - 1.0 or x > ab.end.x + 1.0 or z < ab.position.z - 1.0 or z > ab.end.z + 1.0: continue
		h = maxf(h, _surface(i, x, z))
	return h

## Seaward of the coastline in sea_dist.png (no metres inland)
func _seaside(x: float, z: float) -> bool:
	if _sea_img == null: return true
	var px := int((x - _sea_rect.x) / 10.0)
	var pz := int((z - _sea_rect.y) / 10.0)
	if px < 0 or pz < 0 or px >= _sea_img.get_width() or pz >= _sea_img.get_height(): return true
	return _sea_img.get_pixel(px, pz).b < 0.01

## Out on the open sea (sea_dist.png: more than ~60 m offshore): floods don't lift the ocean
func open_sea(x: float, z: float) -> bool:
	if _sea_img == null: return false
	var px := int((x - _sea_rect.x) / 10.0)
	var pz := int((z - _sea_rect.y) / 10.0)
	if px < 0 or pz < 0 or px >= _sea_img.get_width() or pz >= _sea_img.get_height(): return false
	var c := _sea_img.get_pixel(px, pz)
	# RG: sqrt(metres from land / 4000) in 16 bits (R high byte), B: metres inland
	var e := (roundf(c.r * 255.0) * 256.0 + roundf(c.g * 255.0)) / 65535.0
	return e * e * 4000.0 > 60.0 and c.b < 0.01
