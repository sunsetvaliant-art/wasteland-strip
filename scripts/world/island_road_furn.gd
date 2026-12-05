class_name IslandRoadFurn
extends Node3D
## 0.2.107: Kinsale Island's road furniture, from roadfurn.json (tools/tropic/gen_island.py make_roadfurn):
##   power poles down the roads (timber, a crossarm, three conductors sagging between them; in town a street light on
##   every other pole), curve warning signs with their advisory speed before the bends, chevron boards round the outside
##   of the tight ones, town name boards and 50 / 100 signs where the main roads come into the towns, and W-beam guard
##   rail where the ground drops away. Built a 256 m tile at a time near you: per tile a multimesh per kind, one mesh
##   for the wires, one for the rail, one static body (poles and rail you can hit).

const TILE := 256.0
const R := 480.0
const DROP := 600.0
const ARMS := [Vector3(-1.15, 9.86, 0.0), Vector3(1.15, 9.86, 0.0), Vector3(0.0, 10.78, 0.0)]

var main
var poles: Array = []
var signs: Array = []
var rails: Array = []
var by_tile := {}
var tiles := {}
var _meshes := {}
var _mat: StandardMaterial3D
var _wire_mat: StandardMaterial3D
var _rail_mat: StandardMaterial3D
var _lamp_mat: StandardMaterial3D
var _t := 0.0

func setup(m) -> void:
	main = m
	var path := WorldDef.file("roadfurn.json")
	if not FileAccess.file_exists(path) or OS.get_environment("ROADFURN_OFF") != "":
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(d) != TYPE_DICTIONARY: return
	poles = d.get("poles", [])
	signs = d.get("signs", [])
	rails = d.get("rails", [])
	for i in poles.size():
		_bucket(float(poles[i][0]), float(poles[i][1]), "poles", i)
	for r in d.get("runs", []):
		for i in range(int(r[0]), int(r[1])):
			var a: Array = poles[i]; var b: Array = poles[i + 1]
			if Vector2(a[0] - b[0], a[1] - b[1]).length() > 110.0: continue
			_bucket((float(a[0]) + float(b[0])) * 0.5, (float(a[1]) + float(b[1])) * 0.5, "spans", i)
	for i in signs.size():
		_bucket(float(signs[i][1]), float(signs[i][2]), "signs", i)
	for i in rails.size():
		var p0: Array = rails[i][0]
		_bucket(float(p0[0]), float(p0[2]), "rails", i)
	_make_meshes()

func _bucket(x: float, z: float, what: String, i: int) -> void:
	var k := Vector2i(floori(x / TILE), floori(z / TILE))
	if not by_tile.has(k): by_tile[k] = {"poles": [], "spans": [], "signs": [], "rails": []}
	by_tile[k][what].append(i)

## 0.2.117: timed (Prof "road furniture")
func _process(dt: float) -> void:
	var _pt := Prof.t()
	_process_timed(dt)
	Prof.add("road furniture", _pt)

func _process_timed(dt: float) -> void:
	_t -= dt
	if _t > 0.0 or main == null or main.player == null or by_tile.is_empty(): return
	_t = 0.2
	var me: Vector3 = main.player.vehicle.global_position if main.player.vehicle else main.player.global_position
	var cam := get_viewport().get_camera_3d()
	if cam: me = cam.global_position          # (the Forge's camera, a chase cam, the screenshot rig: wherever you're looking from)
	for k in tiles.keys():
		if Vector2((k.x + 0.5) * TILE, (k.y + 0.5) * TILE).distance_to(Vector2(me.x, me.z)) > DROP:
			(tiles[k] as Node).queue_free()
			tiles.erase(k)
	# a jump (a teleport, the Forge's camera, a screenshot): build everything in reach now, not a tile a pass
	var burst := 1
	if me.distance_to(_last) > 150.0: burst = 64
	_last = me
	for _b in burst:
		if not _build_nearest(me): break

var _last := Vector3(1e9, 0, 1e9)

func _build_nearest(me: Vector3) -> bool:
	var best := Vector2i.ZERO
	var bd := INF
	var n := int(ceil(R / TILE))
	var mc := Vector2i(floori(me.x / TILE), floori(me.z / TILE))
	for gx in range(mc.x - n, mc.x + n + 1):
		for gz in range(mc.y - n, mc.y + n + 1):
			var k := Vector2i(gx, gz)
			if tiles.has(k) or not by_tile.has(k): continue
			var dd := Vector2((gx + 0.5) * TILE, (gz + 0.5) * TILE).distance_to(Vector2(me.x, me.z))
			if dd < R and dd < bd:
				bd = dd; best = k
	if bd < INF:
		var t := _build(best)
		add_child(t)
		tiles[best] = t
		return true
	return false

func _pole_xf(i: int) -> Transform3D:
	var p: Array = poles[i]
	var x := float(p[0]); var z := float(p[1])
	return Transform3D(Basis(Vector3.UP, float(p[2])), Vector3(x, main.height_at(x, z) - 0.6, z))

func _build(k: Vector2i) -> Node3D:
	var root := Node3D.new()
	root.name = "RF_%d_%d" % [k.x, k.y]
	var org := Vector3(k.x * TILE, 0.0, k.y * TILE)
	root.position = org
	var b: Dictionary = by_tile[k]
	var body := StaticBody3D.new()
	body.add_to_group("road")
	root.add_child(body)
	# poles (and the street lights on them)
	var lists := {"pole": [], "pole_lamp": []}
	for i in b.poles:
		var xf := _pole_xf(i)
		xf.origin -= org
		lists["pole_lamp" if int(poles[i][3]) == 1 else "pole"].append(xf)
		var cs := CollisionShape3D.new()
		var cy := CylinderShape3D.new(); cy.radius = 0.15; cy.height = 8.0
		cs.shape = cy
		cs.position = xf.origin + Vector3(0, 4.6, 0)
		body.add_child(cs)
	for key in lists:
		_multi(root, key, lists[key], 480.0)
	# the wires: three conductors, each a thin three-sided tube hanging in a curve
	if not b.spans.is_empty():
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in b.spans:
			var xa := _pole_xf(i); var xb := _pole_xf(i + 1)
			for a: Vector3 in ARMS:
				var pa := xa * a - org; var pb := xb * a - org
				# match the arms side for side (a pole turned the other way round would cross them)
				if a.x != 0.0 and (xa.basis.x.dot(xb.basis.x) < 0.0): pb = xb * Vector3(-a.x, a.y, a.z) - org
				_wire(st, pa, pb)
		st.generate_normals()
		var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = _wire_mat
		mi.visibility_range_end = 320.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	# the signs
	var sl := {}
	for i in b.signs:
		var s: Array = signs[i]
		var kind := str(s[0]); var x := float(s[1]); var z := float(s[2]); var yaw := float(s[3]); var txt := str(s[4])
		var y: float = main.height_at(x, z) - 0.1
		var bs := Basis(Vector3.UP, yaw)
		var mk := kind
		if kind in ["curve", "chevron"] and txt.begins_with("L"): bs = bs * Basis.from_scale(Vector3(-1, 1, 1))
		if not sl.has(mk): sl[mk] = []
		sl[mk].append(Transform3D(bs, Vector3(x, y, z) - org))
		var lt := ""
		var lp := Vector3.ZERO; var px := 0.01; var col := Color.BLACK
		match kind:
			"curve":
				lt = txt.substr(1); lp = Vector3(0, 1.33, 0.04); px = 0.0042
			"speed":
				lt = txt; lp = Vector3(0, 2.05, 0.05); px = 0.0055 if txt.length() > 2 else 0.0068
			"town":
				lt = txt; lp = Vector3(0, 2.1, 0.07); px = 0.0085; col = Color.WHITE
		if lt != "":
			var lb := Label3D.new()
			lb.text = lt; lb.font_size = 64; lb.pixel_size = px; lb.outline_size = 0; lb.modulate = col
			lb.double_sided = false
			lb.position = Vector3(x, y, z) - org + Basis(Vector3.UP, yaw) * lp
			lb.rotation.y = yaw
			lb.visibility_range_end = 140.0 if kind == "town" else 70.0
			root.add_child(lb)
		var cs := CollisionShape3D.new()
		var cy := CylinderShape3D.new(); cy.radius = 0.05 if kind != "town" else 0.09; cy.height = 2.6
		cs.shape = cy; cs.position = Vector3(x, y + 1.3, z) - org
		body.add_child(cs)
	for key in sl:
		_multi(root, key, sl[key], 250.0)
	# guard rail: W-beam on posts every 2 m
	if not b.rails.is_empty():
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in b.rails:
			_rail(st, rails[i], org, body)
		st.generate_normals()
		var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = _rail_mat
		mi.visibility_range_end = 350.0
		root.add_child(mi)
	return root

func _multi(root: Node3D, key: String, xfs: Array, vis: float) -> void:
	if xfs.is_empty(): return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _meshes[key]
	mm.instance_count = xfs.size()
	for j in xfs.size(): mm.set_instance_transform(j, xfs[j])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.visibility_range_end = vis
	root.add_child(mmi)

func _wire(st: SurfaceTool, a: Vector3, b: Vector3) -> void:
	var L := a.distance_to(b)
	var sag := 0.25 + L * 0.016
	const N := 10
	const RAD := 0.016
	var prev := []
	for i in N + 1:
		var t := float(i) / N
		var c := a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		var f := (b - a).normalized()
		var s1 := f.cross(Vector3.UP).normalized() * RAD
		var u1 := Vector3.UP * RAD
		var ring := [c + u1, c - u1 * 0.5 + s1 * 0.87, c - u1 * 0.5 - s1 * 0.87]
		if i > 0:
			for j in 3:
				var j2 := (j + 1) % 3
				st.add_vertex(prev[j]); st.add_vertex(ring[j]); st.add_vertex(ring[j2])
				st.add_vertex(prev[j]); st.add_vertex(ring[j2]); st.add_vertex(prev[j2])
		prev = ring

func _rail(st: SurfaceTool, pts: Array, org: Vector3, body: StaticBody3D) -> void:
	# the line through the posts, every 2 m along it
	var P := PackedVector3Array()
	for q in pts: P.append(Vector3(float(q[0]), float(q[1]), float(q[2])))
	var acc := 0.0
	var next := 0.0
	for i in P.size() - 1:
		var a := P[i]; var b := P[i + 1]
		var L := Vector2(b.x - a.x, b.z - a.z).length()
		var f := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
		var side := f.cross(Vector3.UP).normalized()
		while next <= acc + L:
			var t := (next - acc) / maxf(L, 0.01)
			var p := a.lerp(b, t)
			var gy := minf(main.height_at(p.x, p.z), p.y)
			_box(st, Transform3D(Basis(Vector3.UP, atan2(f.x, f.z)), Vector3(p.x, (gy + p.y + 0.62) * 0.5 - 0.3, p.z) - org), Vector3(0.1, p.y + 0.62 - gy + 0.6, 0.15))
			next += 2.0
		# the beam: a W profile as two angled faces each side, 0.32 m deep, its centre 0.55 m up
		var ya := a.y + 0.55; var yb := b.y + 0.55
		var o := side * 0.12
		var A := Vector3(a.x, ya, a.z) - org + o; var B := Vector3(b.x, yb, b.z) - org + o
		for prof in [[0.16, 0.04, 0.05], [0.04, -0.04, 0.0], [-0.04, -0.16, 0.05]]:
			var y0: float = prof[0]; var y1: float = prof[1]; var out: float = prof[2]
			var w0 := side * out; var w1 := side * (0.05 - out)
			st.add_vertex(A + Vector3(0, y0, 0) + w0); st.add_vertex(B + Vector3(0, y0, 0) + w0); st.add_vertex(B + Vector3(0, y1, 0) + w1)
			st.add_vertex(A + Vector3(0, y0, 0) + w0); st.add_vertex(B + Vector3(0, y1, 0) + w1); st.add_vertex(A + Vector3(0, y1, 0) + w1)
		var cs := CollisionShape3D.new()
		var bx := BoxShape3D.new(); bx.size = Vector3(0.25, 0.9, L)
		cs.shape = bx
		var mid := (A + B) * 0.5
		cs.transform = Transform3D(Basis(Vector3.UP, atan2(f.x, f.z)), mid + Vector3(0, -0.15, 0))
		body.add_child(cs)
		acc += L

static func _box(st: SurfaceTool, xf: Transform3D, size: Vector3, col := Color.WHITE) -> void:
	var h := size * 0.5
	var c := [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z),
		Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]
	for f in [[4, 5, 6, 7], [1, 0, 3, 2], [0, 4, 7, 3], [5, 1, 2, 6], [7, 6, 2, 3], [0, 1, 5, 4]]:
		var v := [xf * c[f[0]], xf * c[f[1]], xf * c[f[2]], xf * c[f[3]]]
		st.set_color(col)
		st.add_vertex(v[0]); st.add_vertex(v[1]); st.add_vertex(v[2])
		st.add_vertex(v[0]); st.add_vertex(v[2]); st.add_vertex(v[3])

static func _cyl(st: SurfaceTool, p0: Vector3, p1: Vector3, r0: float, r1: float, col: Color, sides := 8) -> void:
	var ax := (p1 - p0).normalized()
	var u := ax.cross(Vector3.FORWARD if absf(ax.y) > 0.9 else Vector3.UP).normalized()
	var v := ax.cross(u)
	st.set_color(col)
	for i in sides:
		var a0 := TAU * i / sides; var a1 := TAU * (i + 1) / sides
		var d0 := u * cos(a0) + v * sin(a0); var d1 := u * cos(a1) + v * sin(a1)
		st.add_vertex(p0 + d0 * r0); st.add_vertex(p1 + d1 * r1); st.add_vertex(p1 + d0 * r1)
		st.add_vertex(p0 + d0 * r0); st.add_vertex(p0 + d1 * r0); st.add_vertex(p1 + d1 * r1)
		st.add_vertex(p1); st.add_vertex(p1 + d0 * r1); st.add_vertex(p1 + d1 * r1)

## a flat plate in the sign's plane (local XY at z), as a polygon of n sides
static func _plate(st: SurfaceTool, c: Vector3, r: float, n: int, roll: float, col: Color, sx := 1.0, sy := 1.0) -> void:
	st.set_color(col)
	for i in n:
		var a0 := roll + TAU * i / n; var a1 := roll + TAU * (i + 1) / n
		st.add_vertex(c); st.add_vertex(c + Vector3(cos(a0) * r * sx, sin(a0) * r * sy, 0)); st.add_vertex(c + Vector3(cos(a1) * r * sx, sin(a1) * r * sy, 0))

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	st.set_color(col)
	st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
	st.add_vertex(a); st.add_vertex(c); st.add_vertex(d)

func _finish(st: SurfaceTool, mat: Material) -> ArrayMesh:
	st.generate_normals()
	var m := st.commit()
	m.surface_set_material(0, mat)
	return m

func _make_meshes() -> void:
	_mat = StandardMaterial3D.new()
	_mat.vertex_color_use_as_albedo = true
	_mat.roughness = 0.75
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_wire_mat = StandardMaterial3D.new()
	_wire_mat.albedo_color = Color(0.18, 0.18, 0.18)
	_wire_mat.metallic = 0.6; _wire_mat.roughness = 0.5
	_rail_mat = StandardMaterial3D.new()
	_rail_mat.vertex_color_use_as_albedo = true
	_rail_mat.albedo_color = Color(0.72, 0.74, 0.74)
	_rail_mat.metallic = 0.7; _rail_mat.roughness = 0.45
	_rail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var timber := Color(0.36, 0.29, 0.22); var grey := Color(0.5, 0.5, 0.5); var white := Color(0.92, 0.92, 0.9)
	var galv := Color(0.68, 0.7, 0.7); var ins := Color(0.55, 0.42, 0.3)
	var yellow := Color(0.98, 0.78, 0.05); var black := Color(0.05, 0.05, 0.05); var red := Color(0.8, 0.06, 0.05)
	var green := Color(0.0, 0.36, 0.18)
	# the pole: tapered, the crossarm across the road, three insulators (one on top)
	for lamp: bool in [false, true]:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_cyl(st, Vector3(0, 0, 0), Vector3(0, 10.6, 0), 0.16, 0.11, timber, 8)
		_box(st, Transform3D(Basis.IDENTITY, Vector3(0, 9.7, 0)), Vector3(2.7, 0.1, 0.1), timber)
		for x: float in [-1.15, 1.15]:
			_cyl(st, Vector3(x, 9.75, 0), Vector3(x, 9.9, 0), 0.05, 0.035, ins, 6)
			_box(st, Transform3D(Basis(Vector3.FORWARD, 0.6 * signf(x)), Vector3(x * 0.55, 9.35, 0)), Vector3(0.04, 0.9, 0.04), galv)
		_cyl(st, Vector3(0, 10.6, 0), Vector3(0, 10.82, 0), 0.05, 0.035, ins, 6)
		if lamp:
			# the street light: an arm out over the road (the road's on the pole's -X side) and its lantern
			_cyl(st, Vector3(-0.1, 8.1, 0), Vector3(-2.2, 8.5, 0), 0.04, 0.035, galv, 6)
			_box(st, Transform3D(Basis.IDENTITY, Vector3(-2.35, 8.45, 0)), Vector3(0.6, 0.12, 0.26), grey)
		_meshes["pole_lamp" if lamp else "pole"] = _finish(st, _mat)
	# curve warning: a yellow diamond with a bent arrow (pointing right; flipped for left), the speed plate under it
	var st2 := SurfaceTool.new(); st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	_cyl(st2, Vector3(0, 0, -0.03), Vector3(0, 2.5, -0.03), 0.03, 0.03, galv, 6)
	_plate(st2, Vector3(0, 2.05, 0.0), 0.53, 4, PI * 0.25, black)
	_plate(st2, Vector3(0, 2.05, 0.005), 0.49, 4, PI * 0.25, yellow)
	_quad(st2, Vector3(-0.05, 1.78, 0.01), Vector3(0.05, 1.78, 0.01), Vector3(0.05, 2.08, 0.01), Vector3(-0.05, 2.08, 0.01), black)
	_quad(st2, Vector3(-0.05, 2.03, 0.01), Vector3(0.03, 2.13, 0.01), Vector3(0.18, 2.24, 0.01), Vector3(0.1, 2.3, 0.01), black)
	_plate(st2, Vector3(0.21, 2.27, 0.012), 0.1, 3, PI * 0.2, black)
	_quad(st2, Vector3(-0.26, 1.18, 0.0), Vector3(0.26, 1.18, 0.0), Vector3(0.26, 1.5, 0.0), Vector3(-0.26, 1.5, 0.0), black)
	_quad(st2, Vector3(-0.24, 1.2, 0.005), Vector3(0.24, 1.2, 0.005), Vector3(0.24, 1.48, 0.005), Vector3(-0.24, 1.48, 0.005), yellow)
	_meshes["curve"] = _finish(st2, _mat)
	# chevron alignment marker: a black board with a yellow chevron pointing right (flipped for left)
	var st3 := SurfaceTool.new(); st3.begin(Mesh.PRIMITIVE_TRIANGLES)
	_cyl(st3, Vector3(0, 0, -0.03), Vector3(0, 1.75, -0.03), 0.03, 0.03, galv, 6)
	_quad(st3, Vector3(-0.3, 1.0, 0.0), Vector3(0.3, 1.0, 0.0), Vector3(0.3, 1.75, 0.0), Vector3(-0.3, 1.75, 0.0), black)
	_quad(st3, Vector3(-0.18, 1.08, 0.006), Vector3(-0.04, 1.08, 0.006), Vector3(0.2, 1.375, 0.006), Vector3(0.06, 1.375, 0.006), yellow)
	_quad(st3, Vector3(0.06, 1.375, 0.006), Vector3(0.2, 1.375, 0.006), Vector3(-0.04, 1.67, 0.006), Vector3(-0.18, 1.67, 0.006), yellow)
	_meshes["chevron"] = _finish(st3, _mat)
	# speed limit: white disc with the red ring (the number's a label)
	var st4 := SurfaceTool.new(); st4.begin(Mesh.PRIMITIVE_TRIANGLES)
	_cyl(st4, Vector3(0, 0, -0.03), Vector3(0, 2.5, -0.03), 0.035, 0.035, galv, 6)
	_quad(st4, Vector3(-0.42, 1.55, 0.0), Vector3(0.42, 1.55, 0.0), Vector3(0.42, 2.55, 0.0), Vector3(-0.42, 2.55, 0.0), white)
	_plate(st4, Vector3(0, 2.05, 0.004), 0.38, 24, 0.0, red)
	_plate(st4, Vector3(0, 2.05, 0.008), 0.29, 24, 0.0, white)
	_meshes["speed"] = _finish(st4, _mat)
	# town name board: two posts, green with a white border
	var st5 := SurfaceTool.new(); st5.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x: float in [-1.3, 1.3]:
		_cyl(st5, Vector3(x, 0, -0.05), Vector3(x, 2.7, -0.05), 0.05, 0.05, galv, 6)
	_quad(st5, Vector3(-1.95, 1.6, 0.0), Vector3(1.95, 1.6, 0.0), Vector3(1.95, 2.65, 0.0), Vector3(-1.95, 2.65, 0.0), white)
	_quad(st5, Vector3(-1.9, 1.65, 0.004), Vector3(1.9, 1.65, 0.004), Vector3(1.9, 2.6, 0.004), Vector3(-1.9, 2.6, 0.004), green)
	_meshes["town"] = _finish(st5, _mat)
