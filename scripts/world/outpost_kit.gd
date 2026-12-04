class_name OutpostKit
extends RefCounted
## 0.2.109: the pieces a militia fortifies a building with (ScavCamps): sandbag walls (a downloaded sandbag laid in
## staggered courses, one multimesh), razor wire, corrugated iron sheet fencing on timber posts, a timber lookout with a
## sandbagged platform and a tin roof, a flag, plywood sheets with painted warnings. Everything's gathered into one node:
## a multimesh for the bags, one vertex-coloured mesh for the rest, one static body.

var main
var bags: Array = []                 # Transform3D
var st := SurfaceTool.new()
var wire_st := SurfaceTool.new()
var n := 0
var nw := 0
var shapes: Array = []               # [Transform3D, Shape3D]
var labels: Array = []               # [Transform3D, text, colour, pixel]
static var _bag_mesh: Mesh
static var _vc: StandardMaterial3D
static var _wire_mat: StandardMaterial3D

const BAG_L := 0.62
const BAG_H := 0.14
const BAG_W := 0.34

func _init() -> void:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	wire_st.begin(Mesh.PRIMITIVE_LINES)

static func bag_mesh() -> Mesh:
	if _bag_mesh: return _bag_mesh
	var ps: PackedScene = load("res://assets/props/sandbag.glb")
	if ps == null: return null
	var inst: Node3D = ps.instantiate()
	for c in inst.find_children("*", "MeshInstance3D", true, false):
		_bag_mesh = (c as MeshInstance3D).mesh
		break
	inst.free()
	return _bag_mesh

## a wall of bags from a to b (on the ground), courses high, each course half a bag along from the last
func sandbags(a: Vector3, b: Vector3, courses: int, rng: RandomNumberGenerator) -> void:
	var m := bag_mesh()
	if m == null: return
	var aabb := m.get_aabb()
	var sc := Vector3(BAG_W / aabb.size.x, BAG_H / aabb.size.y, BAG_L / aabb.size.z)
	var d := Vector3(b.x - a.x, 0, b.z - a.z)
	var L := d.length()
	if L < 0.3: return
	var f := d / L
	var yaw := atan2(f.x, f.z)
	var nb := int(ceil(L / (BAG_L * 0.95)))
	for c in courses:
		var off := (BAG_L * 0.5) if c % 2 == 1 else 0.0
		for k in nb + (0 if c % 2 == 0 else -1):
			var t := (k * BAG_L * 0.95 + off + BAG_L * 0.5) / maxf(L, 0.01)
			if t > 1.0: break
			var p := a.lerp(b, t)
			var gy: float = main.height_at(p.x, p.z)
			var bs := Basis(Vector3.UP, yaw + rng.randf_range(-0.12, 0.12)) * Basis(Vector3.FORWARD, rng.randf_range(-0.06, 0.06))
			bs = bs * Basis.from_scale(sc)
			var org := Vector3(p.x, gy + c * BAG_H * 0.92 - aabb.position.y * sc.y - 0.03, p.z) - bs * (aabb.get_center() * Vector3(1, 0, 1))
			bags.append(Transform3D(bs, org))
	var h := courses * BAG_H * 0.92
	var bx := BoxShape3D.new(); bx.size = Vector3(BAG_W + 0.05, h, L)
	var mid := a.lerp(b, 0.5)
	shapes.append([Transform3D(Basis(Vector3.UP, yaw), Vector3(mid.x, main.height_at(mid.x, mid.z) + h * 0.5, mid.z)), bx])

## razor wire: a loose coil lying along the top of a wall (lines: it reads as wire from any distance)
func wire(a: Vector3, b: Vector3, h: float) -> void:
	var d := Vector3(b.x - a.x, 0, b.z - a.z)
	var L := d.length()
	if L < 0.3: return
	var f := d / L
	var side := f.cross(Vector3.UP).normalized()
	var R := 0.3
	var steps := int(L / 0.03)
	var prev := Vector3.ZERO
	for i in steps + 1:
		var t := float(i) / steps
		var ang := t * L / 0.16 * TAU
		var p := a.lerp(b, t)
		p.y = main.height_at(p.x, p.z) + h + R
		var q := p + side * cos(ang) * R + Vector3.UP * sin(ang) * R + f * sin(ang * 0.5) * 0.03
		if i > 0:
			wire_st.add_vertex(prev); wire_st.add_vertex(q)
			nw += 1
		prev = q

func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	var nn := (b - a).cross(c - a).normalized()
	st.set_color(col); st.set_normal(nn)
	for v in [a, b, c, a, c, d]: st.add_vertex(v)
	n += 2

func _box(t: Transform3D, size: Vector3, col: Color, solid := false) -> void:
	var h := size * 0.5
	var c := [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z),
		Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]
	for fc in [[4, 5, 6, 7], [1, 0, 3, 2], [0, 4, 7, 3], [5, 1, 2, 6], [7, 6, 2, 3], [0, 1, 5, 4]]:
		_quad(t * c[fc[0]], t * c[fc[1]], t * c[fc[2]], t * c[fc[3]], col)
	if solid:
		var bs := BoxShape3D.new(); bs.size = size
		shapes.append([t, bs])

func _beam(p0: Vector3, p1: Vector3, wd: float, col: Color, solid := false) -> void:
	var d := p1 - p0
	if d.length() < 0.01: return
	var z := d.normalized()
	var x := z.cross(Vector3.UP if absf(z.y) < 0.95 else Vector3.RIGHT).normalized()
	_box(Transform3D(Basis(x, z.cross(x), z), (p0 + p1) * 0.5), Vector3(wd, wd, d.length()), col, solid)

## corrugated iron sheets nailed to timber posts and rails from a to b: sheets 0.85 m wide, 1.8-2.2 m tall, each its
## own shade of grey or rust, ridged (light and dark stripes), now and then one leaning or missing
func tin_fence(a: Vector3, b: Vector3, rng: RandomNumberGenerator) -> void:
	var d := Vector3(b.x - a.x, 0, b.z - a.z)
	var L := d.length()
	if L < 0.5: return
	var f := d / L
	var nrm := f.cross(Vector3.UP).normalized()
	var timber := Color(0.36, 0.29, 0.22)
	var np := int(ceil(L / 2.4))
	for i in np + 1:
		var p := a.lerp(b, float(i) / np)
		var gy: float = main.height_at(p.x, p.z)
		_box(Transform3D(Basis(Vector3.UP, atan2(f.x, f.z)), Vector3(p.x, gy + 0.95, p.z) - nrm * 0.06), Vector3(0.09, 1.9, 0.09), timber)
	var ns := int(ceil(L / 0.82))
	for i in ns:
		if rng.randf() < 0.04: continue
		var t0 := float(i) / ns; var t1 := float(i + 1) / ns
		var p0 := a.lerp(b, t0); var p1 := a.lerp(b, t1)
		var g0: float = main.height_at(p0.x, p0.z) - 0.05; var g1: float = main.height_at(p1.x, p1.z) - 0.05
		var ht := rng.randf_range(1.8, 2.2)
		var lean := nrm * (rng.randf_range(0.0, 0.25) if rng.randf() < 0.12 else rng.randf_range(-0.03, 0.03))
		var base: Color = [Color(0.55, 0.56, 0.56), Color(0.62, 0.36, 0.22), Color(0.5, 0.3, 0.2), Color(0.66, 0.67, 0.66), Color(0.45, 0.25, 0.15)][rng.randi() % 5]
		base = base * rng.randf_range(0.85, 1.1)
		# the ridges: 8 strips, light and dark by turns, each a little proud of the last
		for k in 8:
			var q0 := p0.lerp(p1, k / 8.0); var q1 := p0.lerp(p1, (k + 1) / 8.0)
			var gq0 := lerpf(g0, g1, k / 8.0); var gq1 := lerpf(g0, g1, (k + 1) / 8.0)
			var pr := nrm * (0.02 if k % 2 == 0 else 0.0)
			var col := base * (1.08 if k % 2 == 0 else 0.86)
			_quad(Vector3(q0.x, gq0, q0.z) + pr, Vector3(q1.x, gq1, q1.z) + pr, Vector3(q1.x, gq1 + ht, q1.z) + pr + lean, Vector3(q0.x, gq0 + ht, q0.z) + pr + lean, col)
	var mid := a.lerp(b, 0.5)
	var bx := BoxShape3D.new(); bx.size = Vector3(0.12, 2.0, L)
	shapes.append([Transform3D(Basis(Vector3.UP, atan2(f.x, f.z)), Vector3(mid.x, main.height_at(mid.x, mid.z) + 1.0, mid.z)), bx])

## the lookout: four posts braced, a plank platform 4.6 m up with sandbags round it and a gap for the ladder, a tin
## roof on short posts, a flag. Returns where someone stands on it.
func tower(c: Vector3, yaw: float, rng: RandomNumberGenerator) -> Vector3:
	var b := Basis(Vector3.UP, yaw)
	var timber := Color(0.4, 0.31, 0.22)
	var gy: float = main.height_at(c.x, c.z)
	var H := 4.6
	var s := 1.3
	for px in [-s, s]:
		for pz in [-s, s]:
			var p := Vector3(c.x, gy, c.z) + b * Vector3(px, 0, pz)
			_beam(p + Vector3(0, -0.3, 0), p + Vector3(0, H + 2.4, 0), 0.14, timber, true)
	# bracing on each face
	for k in 4:
		var aa := [Vector3(-s, 0, -s), Vector3(s, 0, -s), Vector3(s, 0, s), Vector3(-s, 0, s)]
		var p0: Vector3 = Vector3(c.x, gy, c.z) + b * aa[k]; var p1: Vector3 = Vector3(c.x, gy, c.z) + b * aa[(k + 1) % 4]
		_beam(p0 + Vector3(0, 0.4, 0), p1 + Vector3(0, H - 0.3, 0), 0.08, timber)
		_beam(p1 + Vector3(0, 0.4, 0), p0 + Vector3(0, H - 0.3, 0), 0.08, timber)
	# the platform
	var top := Vector3(c.x, gy + H, c.z)
	_box(Transform3D(b, top - Vector3(0, 0.08, 0)), Vector3(s * 2 + 0.4, 0.16, s * 2 + 0.4), Color(0.48, 0.38, 0.27), true)
	# sandbags round its edge (not the ladder side)
	for k in 3:
		var aa := [Vector3(-s - 0.05, 0, -s - 0.05), Vector3(s + 0.05, 0, -s - 0.05), Vector3(s + 0.05, 0, s + 0.05), Vector3(-s - 0.05, 0, s + 0.05)]
		var p0: Vector3 = top + b * aa[k]; var p1: Vector3 = top + b * aa[(k + 1) % 4]
		_bags_on(p0, p1, 3, rng)
	# the ladder up the open side
	var l0 := Vector3(c.x, gy, c.z) + b * Vector3(-s - 0.05, 0, s + 0.6)
	var l1 := Vector3(c.x, gy, c.z) + b * Vector3(-s - 0.05, H, s + 0.1)
	for sx in [-0.25, 0.25]:
		var o := b * Vector3(sx + 0.6, 0, 0)
		_beam(l0 + o, l1 + o, 0.06, timber)
	for r in 13:
		var t := (r + 0.5) / 13.0
		_beam(l0.lerp(l1, t) + b * Vector3(0.35, 0, 0), l0.lerp(l1, t) + b * Vector3(0.85, 0, 0), 0.04, timber)
	# the roof: tin on four short posts (the main posts carry on up)
	var rh := H + 2.4
	var rc: Color = [Color(0.6, 0.38, 0.24), Color(0.58, 0.59, 0.58)][rng.randi() % 2]
	_quad(top + b * Vector3(-s - 0.4, 2.55, -s - 0.4), top + b * Vector3(s + 0.4, 2.55, -s - 0.4), top + b * Vector3(s + 0.4, 2.3, s + 0.4), top + b * Vector3(-s - 0.4, 2.3, s + 0.4), rc)
	# the flag on a pole lashed to a corner post
	var fp := Vector3(c.x, gy, c.z) + b * Vector3(s, 0, -s)
	_beam(fp + Vector3(0, H + 2.4, 0), fp + Vector3(0, H + 5.0, 0), 0.04, Color(0.7, 0.7, 0.7))
	var fc: Color = [Color(0.06, 0.06, 0.06), Color(0.55, 0.06, 0.05), Color(0.1, 0.1, 0.1)][rng.randi() % 3]
	var fdir := b * Vector3(1, 0, 0.3).normalized()
	_quad(fp + Vector3(0, H + 4.95, 0), fp + Vector3(0, H + 4.95, 0) + fdir * 1.3 + Vector3(0, -0.1, 0), fp + Vector3(0, H + 4.15, 0) + fdir * 1.25 + Vector3(0, -0.2, 0), fp + Vector3(0, H + 4.2, 0), fc)
	return top

func _bags_on(a: Vector3, b: Vector3, courses: int, rng: RandomNumberGenerator) -> void:
	# sandbags laid on a platform (not on the ground): the same staggered courses at a's height
	var m := bag_mesh()
	if m == null: return
	var aabb := m.get_aabb()
	var sc := Vector3(BAG_W / aabb.size.x, BAG_H / aabb.size.y, BAG_L / aabb.size.z)
	var d := Vector3(b.x - a.x, 0, b.z - a.z)
	var L := d.length()
	var f := d / L
	var yaw := atan2(f.x, f.z)
	for c in courses:
		var off := (BAG_L * 0.5) if c % 2 == 1 else 0.0
		var k := 0
		while true:
			var t := (k * BAG_L * 0.95 + off + BAG_L * 0.5) / L
			if t > 1.0: break
			var p := a.lerp(b, t)
			var bs := (Basis(Vector3.UP, yaw + rng.randf_range(-0.1, 0.1))) * Basis.from_scale(sc)
			bags.append(Transform3D(bs, Vector3(p.x, a.y + c * BAG_H * 0.92 - aabb.position.y * sc.y, p.z) - bs * (aabb.get_center() * Vector3(1, 0, 1))))
			k += 1
	var bx := BoxShape3D.new(); bx.size = Vector3(BAG_W, courses * BAG_H, L)
	var mid := a.lerp(b, 0.5)
	shapes.append([Transform3D(Basis(Vector3.UP, yaw), mid + Vector3(0, courses * BAG_H * 0.5, 0)), bx])

## a plywood sheet with a warning painted on it, leaning back a little, facing out
func sign(p: Vector3, yaw: float, text: String, col: Color, rng: RandomNumberGenerator) -> void:
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -0.18)
	var gy: float = main.height_at(p.x, p.z)
	var c := Vector3(p.x, gy + 0.62, p.z)
	var ply := Color(0.72, 0.6, 0.42) * rng.randf_range(0.8, 1.05)
	_box(Transform3D(b, c), Vector3(1.25, 1.2, 0.025), ply)
	labels.append([Transform3D(b, c + b * Vector3(0, 0.0, 0.016)), text, col, 0.0052 if text.length() < 10 else 0.0042])

func node() -> Node3D:
	var root := Node3D.new()
	root.name = "Fortified"
	if _vc == null:
		_vc = StandardMaterial3D.new()
		_vc.vertex_color_use_as_albedo = true
		_vc.roughness = 0.85
		_vc.cull_mode = BaseMaterial3D.CULL_DISABLED
		_wire_mat = StandardMaterial3D.new()
		_wire_mat.albedo_color = Color(0.62, 0.63, 0.63)
		_wire_mat.metallic = 0.6
		_wire_mat.roughness = 0.4
	if n > 0:
		var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = _vc
		mi.visibility_range_end = 450.0
		root.add_child(mi)
	if nw > 0:
		var wi := MeshInstance3D.new(); wi.mesh = wire_st.commit(); wi.material_override = _wire_mat
		wi.visibility_range_end = 120.0
		wi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(wi)
	if not bags.is_empty() and bag_mesh():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = bag_mesh()
		mm.instance_count = bags.size()
		for i in bags.size(): mm.set_instance_transform(i, bags[i])
		var mmi := MultiMeshInstance3D.new(); mmi.multimesh = mm
		mmi.visibility_range_end = 350.0
		root.add_child(mmi)
	if not shapes.is_empty():
		var sb := StaticBody3D.new()
		for s in shapes:
			var cs := CollisionShape3D.new(); cs.shape = s[1]; cs.transform = s[0]
			sb.add_child(cs)
		root.add_child(sb)
	for l in labels:
		var lb := Label3D.new()
		lb.text = l[1]; lb.modulate = l[2]; lb.pixel_size = float(l[3]); lb.font_size = 72; lb.outline_size = 0
		lb.transform = l[0]
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lb.visibility_range_end = 60.0
		root.add_child(lb)
	return root
