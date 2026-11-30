class_name WaterLevel
extends Node
## 0.2.85: how high the water is at a point: the sea (0.1 m), the rivers and creeks (their surface meshes, given
## collision shapes on a layer of their own, only where something asks, so nothing pays for the 550k triangles at
## load), and a flood (Floods sets `flood`: water up to that height over the low ground away from the open sea).
## Boats float on it; cars and trailers get wet in it.

const LAYER := 1 << 19          # water surfaces: nothing collides with them, only the probes look
const SEA := 0.1
const CELL := 512.0

static var inst: WaterLevel
var main
var flood := 0.0                # metres above sea level the floods have reached (0: none)
var _rivers: Array = []         # [aabb, MeshInstance3D, StaticBody3D or null]
var _grid := {}                 # Vector2i (512 m cell) -> [river indices]
var _ray := PhysicsRayQueryParameters3D.new()
var _sea_img: Image             # sea_dist.png: where the open sea is (no flood there)
var _sea_rect := Vector4.ZERO

func setup(m) -> void:
	inst = self
	main = m
	_ray.collision_mask = LAYER
	_ray.hit_back_faces = true
	_ray.hit_from_inside = true
	if ResourceLoader.exists("res://assets/world/sea_dist.png"):
		var t: Texture2D = load("res://assets/world/sea_dist.png")
		_sea_img = t.get_image()
		if _sea_img and _sea_img.is_compressed(): _sea_img.decompress()
		_sea_rect = Vector4(12000.0, -20480.0, _sea_img.get_width() * 10.0, _sea_img.get_height() * 10.0)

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

func _body(i: int) -> void:
	var e: Array = _rivers[i]
	if e[2] != null: return
	var mi: MeshInstance3D = e[1]
	if not is_instance_valid(mi): return
	var sb := StaticBody3D.new()
	sb.collision_layer = LAYER
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := mi.mesh.create_trimesh_shape()
	(sh as ConcavePolygonShape3D).backface_collision = true
	cs.shape = sh
	sb.add_child(cs)
	add_child(sb)
	sb.global_transform = mi.global_transform
	e[2] = sb

## The water's height at (x, z), or -INF where there's none (the sea counts everywhere: it's under all the land)
static func at(x: float, z: float) -> float:
	if inst == null: return SEA
	return inst._at(x, z)

func _at(x: float, z: float) -> float:
	var h := SEA
	if flood > 0.0 and not open_sea(x, z): h = maxf(h, SEA + flood)
	var k := Vector2i(floori(x / CELL), floori(z / CELL))
	var list: Array = _grid.get(k, [])
	if list.is_empty(): return h
	var any := false
	for i in list:
		var ab: AABB = _rivers[i][0]
		if x < ab.position.x - 1.0 or x > ab.end.x + 1.0 or z < ab.position.z - 1.0 or z > ab.end.z + 1.0: continue
		_body(i)
		any = true
	if not any: return h
	var space := get_viewport().world_3d.direct_space_state if get_viewport() else null
	if space == null: return h
	_ray.from = Vector3(x, 600.0, z)
	_ray.to = Vector3(x, -50.0, z)
	var r := space.intersect_ray(_ray)
	if not r.is_empty(): h = maxf(h, (r.position as Vector3).y)
	return h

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
