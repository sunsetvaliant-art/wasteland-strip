class_name Rocks
extends Node3D
## 0.2.102: the island's boulders (assets/world/tropic/rocks.bin from tools/tropic/gen_island.py): heaped on the
## rocky points and awash on their platforms, on the cliff faces and up on the tops, choking the steep creeks. Four
## rock shapes made here from noise (a slab, a round boulder, a blocky one, a tall one), drawn mossy-grey from the
## ground's own rock texture, in 256 m cells out to DRAW; the big ones near you are solid.

const CELL := 256.0
const DRAW := 850.0
const SOLID := 140.0
const SHADOW := 260.0
var main
var meshes: Array = []
var far_meshes: Array = []          # 0.2.125: the scanned granite's far copies (Magnetic Island)
var hulls: Array = []               # and their collision shapes
var scanned := false
const NEAR := 120.0
var mat: StandardMaterial3D
var _cells := {}           # Vector2i -> PackedFloat32Array (6 floats a rock)
var _built := {}           # Vector2i -> Node3D
var _solid := {}           # Vector2i -> StaticBody3D
var _t := 0.0

func setup(m) -> void:
	main = m
	var f := FileAccess.open(WorldDef.DIR + "rocks.bin", FileAccess.READ)
	if f == null: return
	var n := f.get_32()
	var all := f.get_buffer(n * 24).to_float32_array()
	var t0 := Time.get_ticks_msec()
	var tmp := {}
	for i in n:
		var k := Vector2i(floori(all[i * 6] / CELL), floori(all[i * 6 + 1] / CELL))
		if not tmp.has(k): tmp[k] = []
		(tmp[k] as Array).append(i)
	for k in tmp:
		var idx: Array = tmp[k]
		var buf := PackedFloat32Array(); buf.resize(idx.size() * 6)
		for j in idx.size():
			for c in 6: buf[j * 6 + c] = all[int(idx[j]) * 6 + c]
		_cells[k] = buf
	mat = StandardMaterial3D.new()
	mat.albedo_texture = load("res://assets/ground/mossy_rock_alb_h.png")
	mat.normal_enabled = true
	mat.normal_texture = load("res://assets/ground/mossy_rock_nrm_r.png")
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3.ONE * 0.33
	mat.albedo_color = Color(0.9, 0.9, 0.86)
	mat.roughness = 0.85
	# 0.2.125: Magnetic Island's rocks are scanned granite (assets/ph/rocks, tools/tropic2/rock_kit.py: Poly Haven's
	# Namaqualand boulders and faces, CC0), coloured from the scan, with a far copy and a hull to stand on
	if WorldDef.magnetic() and ResourceLoader.exists("res://assets/ph/rocks/mag_rock_0.glb"):
		var gm := StandardMaterial3D.new()
		gm.vertex_color_use_as_albedo = true
		gm.albedo_texture = load("res://assets/ground/mossy_rock_alb_h.png")
		gm.albedo_color = Color(1.35, 1.32, 1.3)
		gm.normal_enabled = true
		gm.normal_texture = load("res://assets/ground/mossy_rock_nrm_r.png")
		gm.normal_scale = 0.6
		gm.uv1_triplanar = true
		gm.uv1_world_triplanar = true
		gm.uv1_scale = Vector3.ONE * 0.5
		gm.roughness = 0.9
		for v in 8:
			var near_m := _scan_mesh("res://assets/ph/rocks/mag_rock_%d.glb" % v, gm)
			var far_m := _scan_mesh("res://assets/ph/rocks/mag_rock_%d_far.glb" % v, gm)
			if near_m == null or far_m == null: break
			meshes.append(near_m); far_meshes.append(far_m)
			hulls.append(far_m.create_convex_shape(true, true))
		scanned = meshes.size() == 8
		if not scanned:
			meshes.clear()
			far_meshes.clear()
			hulls.clear()
	if not scanned:
		for v in 4: meshes.append(_rock_mesh(v))
	print("ROCKS %d in %d cells, %d ms" % [n, _cells.size(), Time.get_ticks_msec() - t0])

func _scan_mesh(path: String, m: Material) -> Mesh:
	var ps: PackedScene = load(path)
	if ps == null: return null
	var n := ps.instantiate()
	var found: Mesh = null
	var stack := [n]
	while not stack.is_empty() and found == null:
		var c: Node = stack.pop_back()
		if c is MeshInstance3D: found = (c as MeshInstance3D).mesh
		stack.append_array(c.get_children())
	n.free()
	if found:
		found = found.duplicate()
		for i in found.get_surface_count(): found.surface_set_material(i, m)
	return found

## a rock: an icosphere pushed about by noise, flattened underneath, stretched by kind
func _rock_mesh(kind: int) -> ArrayMesh:
	var sm := SphereMesh.new()
	sm.radius = 0.5; sm.height = 1.0
	sm.radial_segments = 14; sm.rings = 8
	var arr := sm.get_mesh_arrays()
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var fn := FastNoiseLite.new()
	fn.seed = 31 + kind * 7
	fn.frequency = 1.6
	fn.fractal_octaves = 3
	var stretch: Vector3 = [Vector3(1.4, 0.55, 1.1), Vector3(1.0, 0.85, 1.0), Vector3(1.2, 0.9, 0.8), Vector3(0.8, 1.35, 0.85)][kind]
	for i in vs.size():
		var p := vs[i]
		var d := p.normalized()
		var r := 0.5 * (1.0 + 0.32 * fn.get_noise_3dv(d * 1.3) + 0.08 * fn.get_noise_3dv(d * 4.0))
		if kind == 2: r *= 1.0 + 0.12 * absf(sin(d.x * 6.0) * cos(d.z * 5.0))         # blocky facets
		p = d * r * stretch
		if p.y < -0.15 * stretch.y: p.y = lerpf(p.y, -0.15 * stretch.y, 0.7)      # sits flat
		vs[i] = p
	# faceted (each face its own normal): it reads as rock
	var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ii in idx:
		st.set_uv(uvs[ii])
		st.add_vertex(vs[ii])
	st.generate_normals()
	st.generate_tangents()
	var am := st.commit()
	am.surface_set_material(0, mat)
	return am

## 0.2.117: timed (Prof "rocks")
func _process(dt: float) -> void:
	var _pt := Prof.t()
	_process_timed(dt)
	Prof.add("rocks", _pt)

func _process_timed(dt: float) -> void:
	_t -= dt
	if _t > 0.0 or _cells.is_empty(): return
	_t = 0.4
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var c := cam.global_position
	var me: Vector3 = main.player.vehicle.global_position if main.player and main.player.vehicle else (main.player.global_position if main.player else c)
	var r := int(ceil(DRAW / CELL))
	var ck := Vector2i(floori(c.x / CELL), floori(c.z / CELL))
	var built := 0
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var k := ck + Vector2i(dx, dz)
			if not _cells.has(k) or _built.has(k): continue
			var cc := Vector2((k.x + 0.5) * CELL, (k.y + 0.5) * CELL)
			if cc.distance_to(Vector2(c.x, c.z)) > DRAW + CELL * 0.7: continue
			_built[k] = _build(k)
			built += 1
			if built >= 3: break
		if built >= 3: break
	for k in _built.keys():
		var cc := Vector2((k.x + 0.5) * CELL, (k.y + 0.5) * CELL)
		var d := cc.distance_to(Vector2(c.x, c.z))
		if d > DRAW + CELL * 1.2:
			(_built[k] as Node3D).queue_free()
			_built.erase(k)
			continue
		for mi in (_built[k] as Node3D).get_children():
			if mi is MultiMeshInstance3D:
				(mi as MultiMeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if d < SHADOW else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# solid near you
	var mk := Vector2i(floori(me.x / CELL), floori(me.z / CELL))
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var k := mk + Vector2i(dx, dz)
			if _cells.has(k) and not _solid.has(k):
				_solid[k] = _body(k)
	for k in _solid.keys():
		if absi(k.x - mk.x) > 1 or absi(k.y - mk.y) > 1:
			(_solid[k] as Node).queue_free()
			_solid.erase(k)

func _build(k: Vector2i) -> Node3D:
	var node := Node3D.new()
	var buf: PackedFloat32Array = _cells[k]
	var n := buf.size() / 6
	var nk := meshes.size()
	var per := []
	for v in nk: per.append([])
	for i in n:
		per[int(buf[i * 6 + 5]) % nk].append(i)
	for v in nk:
		if (per[v] as Array).is_empty(): continue
		# (scanned: the full rock near, a tenth of it past NEAR; tilted less, they sit as they lie)
		for lod in (2 if scanned else 1):
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = meshes[v] if lod == 0 else far_meshes[v]
			mm.instance_count = (per[v] as Array).size()
			for j in mm.instance_count:
				var i: int = per[v][j]
				var s := buf[i * 6 + 3]
				var b := Basis(Vector3.UP, buf[i * 6 + 4]).scaled(Vector3.ONE * s)
				b = b.rotated(Vector3(sin(buf[i * 6 + 4] * 3.0), 0, cos(buf[i * 6 + 4] * 5.0)).normalized(), 0.08 if scanned else 0.18)
				mm.set_instance_transform(j, Transform3D(b, Vector3(buf[i * 6], buf[i * 6 + 2], buf[i * 6 + 1])))
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			if scanned and lod == 0:
				mi.visibility_range_end = NEAR
				mi.visibility_range_end_margin = 10.0
			else:
				mi.visibility_range_begin = NEAR if scanned else 0.0
				mi.visibility_range_end = DRAW + 100.0
				mi.visibility_range_end_margin = 60.0
			node.add_child(mi)
	add_child(node)
	return node

func _body(k: Vector2i) -> StaticBody3D:
	var body := StaticBody3D.new()
	var buf: PackedFloat32Array = _cells[k]
	for i in buf.size() / 6:
		var s := buf[i * 6 + 3]
		if s < 0.8: continue
		var cs := CollisionShape3D.new()
		if scanned:
			var a := buf[i * 6 + 4]
			var b := Basis(Vector3.UP, a).rotated(Vector3(sin(a * 3.0), 0, cos(a * 5.0)).normalized(), 0.08)
			cs.shape = hulls[int(buf[i * 6 + 5]) % hulls.size()]
			cs.transform = Transform3D(b.scaled(Vector3.ONE * s), Vector3(buf[i * 6], buf[i * 6 + 2], buf[i * 6 + 1]))
		else:
			var sp := SphereShape3D.new()
			sp.radius = s * 0.42
			cs.shape = sp
			cs.position = Vector3(buf[i * 6], buf[i * 6 + 2] + s * 0.25, buf[i * 6 + 1])
		body.add_child(cs)
	add_child(body)
	return body
