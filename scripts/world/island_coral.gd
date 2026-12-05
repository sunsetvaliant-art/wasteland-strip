class_name IslandCoral
extends Node3D
## 0.2.109: the bommies (coral heads) from coral.bin (tools/tropic/gen_island.py make_coral): round porites domes,
## table corals on a stalk, clumps of branching staghorn, standing up off the bottom in the lagoons behind the reef flats,
## along the reef's front slope and here and there over the clear floor of the sheltered bays, their tops a metre or two
## under (a few awash at low tide). Each a shape made here from noise, coloured per head (browns, olive, purple, pink,
## cream; tips paler), drawn in 256 m cells near the camera; the ones near the top are solid, so a boat hits them.

const CELL := 256.0
const DRAW := 420.0
var main
var _cells := {}               # cell -> PackedFloat32Array (7 per head)
var _built := {}
var _meshes: Array = []
var _t := 0.0
var _mat: StandardMaterial3D

const COLS := [Color(0.55, 0.42, 0.26), Color(0.48, 0.47, 0.25), Color(0.52, 0.32, 0.45), Color(0.72, 0.45, 0.48), Color(0.78, 0.72, 0.58),
	Color(0.4, 0.33, 0.24), Color(0.36, 0.42, 0.5), Color(0.6, 0.52, 0.3)]

func setup(m) -> void:
	main = m
	var path := WorldDef.file("coral.bin")
	if not FileAccess.file_exists(path) or OS.get_environment("CORAL_OFF") != "": return
	var by := FileAccess.get_file_as_bytes(path)
	var n := by.decode_u32(0)
	var all := by.slice(4).to_float32_array()
	for i in n:
		var k := Vector2i(floori(all[i * 7] / CELL), floori(all[i * 7 + 1] / CELL))
		if not _cells.has(k): _cells[k] = PackedFloat32Array()
		var buf: PackedFloat32Array = _cells[k]
		for c in 7: buf.append(all[i * 7 + c])
		_cells[k] = buf
	_mat = StandardMaterial3D.new()
	_mat.vertex_color_use_as_albedo = true
	_mat.roughness = 0.9
	_mat.albedo_texture = load("res://assets/ground/mossy_rock_alb_h.png")
	_mat.uv1_triplanar = true
	_mat.uv1_world_triplanar = true
	_mat.uv1_scale = Vector3.ONE * 0.8
	for k in 3: _meshes.append(_mesh(k))
	print("CORAL %d bommies in %d cells" % [n, _cells.size()])

## a unit-sized coral (1 across, 1 high, sat on y = 0)
func _mesh(kind: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fn := FastNoiseLite.new()
	fn.seed = 77 + kind * 13
	fn.frequency = 2.2
	fn.fractal_octaves = 3
	match kind:
		0:
			# a porites dome: lumpy, knobbly, wider than tall, the colour paler on top
			var sm := SphereMesh.new(); sm.radius = 0.5; sm.height = 1.0; sm.radial_segments = 16; sm.rings = 10
			var arr := sm.get_mesh_arrays()
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			for i in vs.size():
				var d := vs[i].normalized()
				var r := 0.5 * (1.0 + 0.22 * fn.get_noise_3dv(d * 1.5) + 0.1 * fn.get_noise_3dv(d * 5.0))
				var p := d * r
				p.y = maxf(p.y, -0.05) + 0.05
				vs[i] = p * Vector3(1.0, 1.9, 1.0)
			for ii in idx:
				var v := vs[ii]
				st.set_color(Color(1, 1, 1).lerp(Color(1.15, 1.12, 1.05), clampf(v.y, 0.0, 1.0)))
				st.add_vertex(v)
		1:
			# a table: a short thick stalk and a broad flat plate, its rim ragged
			_cyl(st, Vector3(0, 0, 0), Vector3(0, 0.62, 0), 0.08, 0.06, 7, Color(0.9, 0.9, 0.9))
			var N := 18
			for i in N:
				var a0 := TAU * i / N; var a1 := TAU * (i + 1) / N
				var r0 := 0.5 * (0.85 + 0.15 * fn.get_noise_2d(cos(a0) * 3.0, sin(a0) * 3.0)); var r1 := 0.5 * (0.85 + 0.15 * fn.get_noise_2d(cos(a1) * 3.0, sin(a1) * 3.0))
				var c := Vector3(0, 0.7, 0)
				var p0 := Vector3(cos(a0) * r0, 0.66 + 0.06 * sin(a0 * 3.0), sin(a0) * r0); var p1 := Vector3(cos(a1) * r1, 0.66 + 0.06 * sin(a1 * 3.0), sin(a1) * r1)
				st.set_color(Color(1.1, 1.08, 1.0)); st.add_vertex(c); st.add_vertex(p1); st.add_vertex(p0)
				st.set_color(Color(0.85, 0.85, 0.85)); st.add_vertex(c - Vector3(0, 0.08, 0)); st.add_vertex(p0 - Vector3(0, 0.05, 0)); st.add_vertex(p1 - Vector3(0, 0.05, 0))
				st.set_color(Color(0.95, 0.95, 0.95)); st.add_vertex(p0); st.add_vertex(p1); st.add_vertex(p1 - Vector3(0, 0.05, 0))
				st.add_vertex(p0); st.add_vertex(p1 - Vector3(0, 0.05, 0)); st.add_vertex(p0 - Vector3(0, 0.05, 0))
		2:
			# staghorn: branches forking up and out from a low base, the tips pale
			var rng := RandomNumberGenerator.new(); rng.seed = 5
			var stack := []
			for i in 7:
				var a := TAU * i / 7.0 + rng.randf_range(-0.3, 0.3)
				stack.append([Vector3(cos(a) * 0.08, 0, sin(a) * 0.08), Vector3(cos(a) * 0.5, 1.0, sin(a) * 0.5).normalized(), 0.045, 0])
			while not stack.is_empty():
				var b: Array = stack.pop_back()
				var p0: Vector3 = b[0]; var dir: Vector3 = b[1]; var r: float = b[2]; var gen: int = b[3]
				var L := rng.randf_range(0.18, 0.3)
				var p1 := p0 + dir * L
				p1.x = clampf(p1.x, -0.5, 0.5); p1.z = clampf(p1.z, -0.5, 0.5); p1.y = minf(p1.y, 1.0)
				var tip := gen >= 2
				_cyl(st, p0, p1, r, r * 0.8, 5, Color(1.18, 1.15, 1.1) if tip else Color(0.9, 0.9, 0.9))
				if gen < 2:
					for k in 2:
						var nd := (dir + Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(0.1, 0.5), rng.randf_range(-0.6, 0.6))).normalized()
						stack.append([p1, nd, r * 0.8, gen + 1])
	st.generate_normals()
	var am := st.commit()
	am.surface_set_material(0, _mat)
	return am

func _cyl(st: SurfaceTool, p0: Vector3, p1: Vector3, r0: float, r1: float, sides: int, col: Color) -> void:
	var ax := (p1 - p0).normalized()
	var u := ax.cross(Vector3.FORWARD if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := ax.cross(u)
	st.set_color(col)
	for i in sides:
		var a0 := TAU * i / sides; var a1 := TAU * (i + 1) / sides
		var d0 := u * cos(a0) + v * sin(a0); var d1 := u * cos(a1) + v * sin(a1)
		st.add_vertex(p0 + d0 * r0); st.add_vertex(p1 + d0 * r1); st.add_vertex(p1 + d1 * r1)
		st.add_vertex(p0 + d0 * r0); st.add_vertex(p1 + d1 * r1); st.add_vertex(p0 + d1 * r0)
		st.add_vertex(p1); st.add_vertex(p1 + d1 * r1); st.add_vertex(p1 + d0 * r1)

## 0.2.117: timed (Prof "coral")
func _process(dt: float) -> void:
	var _pt := Prof.t()
	_process_timed(dt)
	Prof.add("coral", _pt)

func _process_timed(dt: float) -> void:
	_t -= dt
	if _t > 0.0 or _cells.is_empty(): return
	_t = 0.5
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var c := cam.global_position
	var r := int(ceil(DRAW / CELL))
	var ck := Vector2i(floori(c.x / CELL), floori(c.z / CELL))
	var built := 0
	for dz in range(-r, r + 1):
		for dx in range(-r, r + 1):
			var k := ck + Vector2i(dx, dz)
			if not _cells.has(k) or _built.has(k): continue
			if Vector2((k.x + 0.5) * CELL, (k.y + 0.5) * CELL).distance_to(Vector2(c.x, c.z)) > DRAW + CELL * 0.7: continue
			_built[k] = _build(k)
			built += 1
			if built >= 2: break
		if built >= 2: break
	for k in _built.keys():
		if Vector2((k.x + 0.5) * CELL, (k.y + 0.5) * CELL).distance_to(Vector2(c.x, c.z)) > DRAW + CELL * 1.2:
			(_built[k] as Node3D).queue_free()
			_built.erase(k)

func _build(k: Vector2i) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	var buf: PackedFloat32Array = _cells[k]
	var per := [[], [], []]
	var body := StaticBody3D.new()
	for i in buf.size() / 7:
		var x := buf[i * 7]; var z := buf[i * 7 + 1]; var y := buf[i * 7 + 2]
		var size := buf[i * 7 + 3]; var yaw := buf[i * 7 + 4]; var kind := int(buf[i * 7 + 5]); var top := buf[i * 7 + 6]
		var hgt := maxf(top - y, 0.3)
		var b := Basis(Vector3.UP, yaw).scaled(Vector3(size, hgt, size))
		var col: Color = COLS[int(absf(x * 7.3 + z * 3.1)) % COLS.size()]
		per[kind].append([Transform3D(b, Vector3(x, y - 0.15, z)), col])
		if top > WaterLevel.SEA - 1.2:
			var cs := CollisionShape3D.new()
			var cy := CylinderShape3D.new(); cy.radius = size * 0.45; cy.height = hgt
			cs.shape = cy
			cs.position = Vector3(x, y + hgt * 0.5, z)
			body.add_child(cs)
	for kind in 3:
		var list: Array = per[kind]
		if list.is_empty(): continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _meshes[kind]
		mm.instance_count = list.size()
		for j in list.size():
			mm.set_instance_transform(j, list[j][0])
			mm.set_instance_color(j, list[j][1])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = DRAW + 60.0
		root.add_child(mmi)
	if body.get_child_count() > 0: root.add_child(body)
	else: body.free()
	return root
