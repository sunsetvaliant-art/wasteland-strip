class_name IslandFeatures
extends Node3D
## 0.2.107: Kinsale Island's infrastructure and town features, from features.json (tools/tropic/gen_island.py
## site_pads / site_strip_rail: each on a pad graded level for it):
##   oval       a footy oval: white picket boundary, goal and behind posts, clubrooms with a verandah, scoreboard,
##              light towers at the port
##   park       a town park: playground (swings, slide, climbing frame) on soft-fall, picnic shelter and table, a BBQ,
##              benches, a bin; the port's has the war memorial and a flagpole
##   cemetery   an iron fence and gate with its name, rows of headstones, crosses and ledgers
##   caravan    Rainbow Beach's caravan park: vans on their sites with annexes, the office, the amenities block,
##              a camp kitchen
##   depot      the port's fuel depot: three tanks in a bund, the pump shed, a chain-wire fence
##   watertower a concrete tower and tank over the port
##   lighthouse Cape Kinsale: a white tower, the gallery, the lantern (its beam turns at night), the keeper's cottage
##   mast       the radio mast on the range: a 45 m lattice tower with its red lights, the hut, a fence
##   airstrip   the gravel strip's markers, windsock, a curved-roof hangar
##   tramway    the cane tramway (2 ft gauge): rails and sleepers, timber trestles over the rivers, a siding with cane
##              bins and the loco by the port, cross-bucks where the roads cross
## Each is one mesh (vertex colours; a second surface for anything that glows) and one static body; the tramway in
## pieces of ~300 m so the far ones are culled.

var main
var _vc: Material
var _glow: StandardMaterial3D
var _beam: Node3D
var _beam_mat: StandardMaterial3D
var _sock: Node3D
var _t := 0.0

const WHITE := Color(0.93, 0.93, 0.9)
const TIMBER := Color(0.42, 0.33, 0.24)
const GALV := Color(0.68, 0.7, 0.7)
const STEEL := Color(0.3, 0.3, 0.32)
const CONC := Color(0.74, 0.73, 0.7)
const BRICK := Color(0.62, 0.36, 0.28)
const TIN := Color(0.72, 0.74, 0.74)
const RED := Color(0.75, 0.1, 0.08)
const GREEN := Color(0.12, 0.36, 0.2)
const BLUE := Color(0.1, 0.25, 0.6)
const YELLOW := Color(0.95, 0.75, 0.08)
const BLACK := Color(0.06, 0.06, 0.06)
const BARK := Color(0.38, 0.26, 0.16)
const GRANITE := Color(0.5, 0.5, 0.52)

class Kit:
	var st := SurfaceTool.new()
	var gl := SurfaceTool.new()
	var n := 0
	var ng := 0
	var shapes := []          # [Transform3D, Shape3D]
	var labels := []          # [pos, yaw, text, pixel, colour, range]
	var blockers := []        # [x, z, yaw, w, d] world
	var xf := Transform3D.IDENTITY     # the feature's own frame (local -> the kit's node)
	func _init() -> void:
		st.begin(Mesh.PRIMITIVE_TRIANGLES); gl.begin(Mesh.PRIMITIVE_TRIANGLES)
	func tri(s: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
		var nn := (b - a).cross(c - a).normalized()
		s.set_color(col); s.set_normal(nn)
		s.add_vertex(a); s.add_vertex(b); s.add_vertex(c)
	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, glow := false) -> void:
		var s := gl if glow else st
		a = xf * a; b = xf * b; c = xf * c; d = xf * d
		tri(s, a, b, c, col); tri(s, a, c, d, col)
		if glow: ng += 2
		else: n += 2
	func box(t: Transform3D, size: Vector3, col: Color, solid := false, glow := false) -> void:
		var h := size * 0.5
		var c := [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z),
			Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]
		for f in [[4, 5, 6, 7], [1, 0, 3, 2], [0, 4, 7, 3], [5, 1, 2, 6], [7, 6, 2, 3], [0, 1, 5, 4]]:
			quad(t * c[f[0]], t * c[f[1]], t * c[f[2]], t * c[f[3]], col, glow)
		if solid:
			var bs := BoxShape3D.new(); bs.size = size
			shapes.append([xf * t, bs])
	func at(p: Vector3, size: Vector3, col: Color, solid := false, yaw := 0.0) -> void:
		box(Transform3D(Basis(Vector3.UP, yaw), p + Vector3(0, size.y * 0.5, 0)), size, col, solid)
	func beam(p0: Vector3, p1: Vector3, w: float, col: Color) -> void:
		var d := p1 - p0
		if d.length() < 0.001: return
		var z := d.normalized()
		var x := z.cross(Vector3.UP if absf(z.y) < 0.95 else Vector3.RIGHT).normalized()
		var y := x.cross(z)
		box(Transform3D(Basis(x, y, z), (p0 + p1) * 0.5), Vector3(w, w, d.length()), col)
	func cyl(p0: Vector3, p1: Vector3, r0: float, r1: float, col: Color, sides := 10, solid := false, glow := false, cap := true) -> void:
		var ax := (p1 - p0).normalized()
		var u := ax.cross(Vector3.FORWARD if absf(ax.y) > 0.9 else Vector3.UP).normalized()
		var v := ax.cross(u)
		for i in sides:
			var a0 := TAU * i / sides; var a1 := TAU * (i + 1) / sides
			var d0 := u * cos(a0) + v * sin(a0); var d1 := u * cos(a1) + v * sin(a1)
			quad(p0 + d0 * r0, p0 + d1 * r0, p1 + d1 * r1, p1 + d0 * r1, col, glow)
			if cap:
				var s := gl if glow else st
				tri(s, xf * p1, xf * (p1 + d1 * r1), xf * (p1 + d0 * r1), col)
		if solid:
			var cs := CylinderShape3D.new(); cs.radius = maxf(r0, r1); cs.height = p0.distance_to(p1)
			shapes.append([xf * Transform3D(Basis.IDENTITY, (p0 + p1) * 0.5), cs])
	func disc(c: Vector3, r: float, sides: int, col: Color, up := true) -> void:
		for i in sides:
			var a0 := TAU * i / sides; var a1 := TAU * (i + 1) / sides
			var p0 := c + Vector3(cos(a0), 0, sin(a0)) * r; var p1 := c + Vector3(cos(a1), 0, sin(a1)) * r
			if up: tri(st, xf * c, xf * p1, xf * p0, col)
			else: tri(st, xf * c, xf * p0, xf * p1, col)
			n += 1
	func label(p: Vector3, yaw: float, text: String, px: float, col := Color.BLACK, rng := 150.0) -> void:
		labels.append([xf * p, xf.basis.get_euler().y + yaw, text, px, col, rng])
	func block(x: float, z: float, w: float, d: float, yaw := 0.0) -> void:
		var p := xf * Vector3(x, 0, z)
		blockers.append([p.x, p.z, xf.basis.get_euler().y + yaw, w, d])

func setup(m) -> void:
	main = m
	var path := WorldDef.file("features.json")
	if not FileAccess.file_exists(path) or OS.get_environment("FEATURES_OFF") != "":
		return
	var list = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(list) != TYPE_ARRAY: return
	_vc = IslandFeatures.kit_material()
	_glow = StandardMaterial3D.new()
	_glow.vertex_color_use_as_albedo = true
	_glow.emission_enabled = true
	_glow.emission = Color(1.0, 0.85, 0.6)
	_glow.emission_energy_multiplier = 2.0
	for f in list:
		var kind := str(f.kind)
		if kind == "tramway":
			_tramway(f)
			continue
		if kind == "seawall":
			_seawall(f)
			continue
		if not has_method("_f_" + kind): continue
		var k := Kit.new()
		var y := float(f.y)
		var x := float(f.x); var z := float(f.z)
		k.xf = Transform3D(Basis(Vector3.UP, float(f.yaw)), Vector3(x, y, z))
		var rng := RandomNumberGenerator.new(); rng.seed = int(f.get("seed", 1))
		call("_f_" + kind, k, f, rng)
		_emit(k, "%s_%s" % [kind, str(f.get("town", "")).replace(" ", "")], 900.0 if kind in ["lighthouse", "mast", "watertower"] else 600.0)

func _emit(k: Kit, nm: String, vis: float) -> Node3D:
	var root := Node3D.new()
	root.name = nm
	add_child(root)
	var am := ArrayMesh.new()
	if k.n > 0:
		k.st.commit(am); am.surface_set_material(am.get_surface_count() - 1, _vc)
	if k.ng > 0:
		k.gl.commit(am); am.surface_set_material(am.get_surface_count() - 1, _glow)
	if am.get_surface_count() > 0:
		var mi := MeshInstance3D.new(); mi.mesh = am; mi.visibility_range_end = vis
		root.add_child(mi)
	if not k.shapes.is_empty():
		var sb := StaticBody3D.new()
		sb.add_to_group("road")
		for s in k.shapes:
			var cs := CollisionShape3D.new(); cs.shape = s[1]; cs.transform = s[0]
			sb.add_child(cs)
		root.add_child(sb)
	for l in k.labels:
		var lb := Label3D.new()
		lb.text = l[2]; lb.pixel_size = float(l[3]); lb.font_size = 64; lb.outline_size = 0; lb.modulate = l[4]
		lb.position = l[0]; lb.rotation.y = float(l[1]); lb.visibility_range_end = float(l[5])
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		root.add_child(lb)
	for b in k.blockers: Buildings.add_blocker(b[0], b[1], b[2], b[3], b[4])
	return root

## 0.2.117: timed (Prof "island features")
func _process(dt: float) -> void:
	var _pt := Prof.t()
	_process_timed(dt)
	Prof.add("island features", _pt)

func _process_timed(dt: float) -> void:
	if _beam:
		_beam.rotate_y(dt * 0.9)
		var nt: float = float(main.sky.night) if main.get("sky") and main.sky else 0.0
		_beam.visible = nt > 0.15
		if _beam_mat: _beam_mat.albedo_color.a = 0.10 * nt
	if _sock:
		_t -= dt
		if _t <= 0.0:
			_t = 0.5
			# (the weather's wind as the sky keeps it: asking the renderer for its global every half second is an error
			# in the compatibility renderer, and slow)
			var w = main.sky.get("_wind") if main.get("sky") and main.sky else null
			var ws := clampf(float(w) if w != null else 1.0, 0.0, 3.0)
			# the trade wind's from the east-south-east: the sock streams downwind, drooping in a calm
			_sock.rotation = Vector3(-deg_to_rad(lerpf(55.0, 2.0, clampf(ws / 2.2, 0, 1))), atan2(-1.0, -0.35) + sin(Time.get_ticks_msec() * 0.0007) * 0.15, 0)

# ------------------------------------------------------------------ the kinds (local: X across, Z along, y 0 the pad)
func _picket_ring(k: Kit, rx: float, rz: float, h: float, col: Color, gap_at := -1.0) -> void:
	var N := int(TAU * sqrt((rx * rx + rz * rz) * 0.5) / 2.5)
	for i in N:
		var a0 := TAU * i / N; var a1 := TAU * (i + 1) / N
		if gap_at >= 0.0 and absf(wrapf(a0 - gap_at, -PI, PI)) < 0.06: continue
		var p0 := Vector3(cos(a0) * rx, 0, sin(a0) * rz); var p1 := Vector3(cos(a1) * rx, 0, sin(a1) * rz)
		k.at(p0, Vector3(0.1, h, 0.1), col)
		k.beam(p0 + Vector3(0, h * 0.8, 0), p1 + Vector3(0, h * 0.8, 0), 0.07, col)
		k.beam(p0 + Vector3(0, h * 0.35, 0), p1 + Vector3(0, h * 0.35, 0), 0.07, col)

func _shed(k: Kit, c: Vector3, w: float, d: float, h: float, wall: Color, roof: Color, yaw := 0.0, verandah := 0.0) -> void:
	var b := Basis(Vector3.UP, yaw)
	k.box(Transform3D(b, c + Vector3(0, h * 0.5, 0)), Vector3(w, h, d), wall, true)
	# a skillion roof with an overhang, falling to the back
	var o := 0.5
	var p := [Vector3(-w / 2 - o, h + 0.6, d / 2 + o + verandah), Vector3(w / 2 + o, h + 0.6, d / 2 + o + verandah), Vector3(w / 2 + o, h + 0.05, -d / 2 - o), Vector3(-w / 2 - o, h + 0.05, -d / 2 - o)]
	if verandah > 0.0:
		p[0].y = h + 0.3; p[1].y = h + 0.3
	k.quad(c + b * p[0], c + b * p[1], c + b * p[2], c + b * p[3], roof)
	if verandah > 0.0:
		for x: float in [-w / 2, -w / 6, w / 6, w / 2]:
			k.cyl(c + b * Vector3(x, 0, d / 2 + verandah), c + b * Vector3(x, h + 0.3, d / 2 + verandah), 0.06, 0.06, WHITE, 6)
		k.box(Transform3D(b, c + b * Vector3(0, 0.08, d / 2 + verandah * 0.5)), Vector3(w, 0.16, verandah), CONC)
	# door and windows on the front
	k.quad(c + b * Vector3(-0.5, 0, d / 2 + 0.02), c + b * Vector3(0.5, 0, d / 2 + 0.02), c + b * Vector3(0.5, 2.1, d / 2 + 0.02), c + b * Vector3(-0.5, 2.1, d / 2 + 0.02), Color(0.25, 0.2, 0.16))
	for x: float in [-w * 0.3, w * 0.3]:
		k.quad(c + b * Vector3(x - 0.7, 1.0, d / 2 + 0.02), c + b * Vector3(x + 0.7, 1.0, d / 2 + 0.02), c + b * Vector3(x + 0.7, 2.0, d / 2 + 0.02), c + b * Vector3(x - 0.7, 2.0, d / 2 + 0.02), Color(0.15, 0.18, 0.2))

func _f_oval(k: Kit, f: Dictionary, rng: RandomNumberGenerator) -> void:
	var w := float(f.w); var d := float(f.d)
	var rx := w / 2 - 10.0; var rz := d / 2 - 14.0
	_picket_ring(k, rx, rz, 0.75, WHITE, PI * 0.5)
	# the goals at each end (on the long axis), white padded
	for sx: float in [-1.0, 1.0]:
		var gx: float = sx * (rx - 1.0)
		for gz: float in [-3.2, 3.2]:
			k.cyl(Vector3(gx, 0, gz), Vector3(gx, 6.5, gz), 0.07, 0.06, WHITE, 8, true)
			k.cyl(Vector3(gx, 0, gz), Vector3(gx, 2.0, gz), 0.16, 0.16, Color(0.85, 0.1, 0.1), 8)
		for gz: float in [-9.6, 9.6]:
			k.cyl(Vector3(gx, 0, gz), Vector3(gx, 4.0, gz), 0.06, 0.05, WHITE, 8, true)
			k.cyl(Vector3(gx, 0, gz), Vector3(gx, 2.0, gz), 0.15, 0.15, Color(0.85, 0.1, 0.1), 8)
		# the goal square's lines and the centre square are painted on the grass
		k.quad(Vector3(gx - sx * 9, 0.03, -3.2), Vector3(gx - sx * 9, 0.03, 3.2), Vector3(gx - sx * 9 + sx * 0.12, 0.03, 3.2), Vector3(gx - sx * 9 + sx * 0.12, 0.03, -3.2), WHITE)
	for e in [[-25.0, -25.0, 25.0, -24.88], [-25.0, 24.88, 25.0, 25.0], [-25.0, -25.0, -24.88, 25.0], [24.88, -25.0, 25.0, 25.0]]:
		k.quad(Vector3(e[0], 0.03, e[1]), Vector3(e[2], 0.03, e[1]), Vector3(e[2], 0.03, e[3]), Vector3(e[0], 0.03, e[3]), WHITE)
	k.disc(Vector3(0, 0.035, 0), 1.5, 16, WHITE)
	# the clubrooms behind the fence on the north side, with a verandah to watch from; the scoreboard opposite
	_shed(k, Vector3(0, 0, rz + 8.0), 22.0, 9.0, 3.2, Color(0.85, 0.82, 0.72), Color(0.2, 0.32, 0.22), PI, 3.0)
	k.label(Vector3(0, 3.0, rz + 2.4), PI, "%s FOOTBALL CLUB" % str(f.town).to_upper(), 0.01, Color(0.15, 0.25, 0.15))
	for x: float in [-3.0, 3.0]:
		k.cyl(Vector3(x, 0, -rz - 6), Vector3(x, 4.5, -rz - 6), 0.12, 0.12, STEEL, 8, true)
	k.box(Transform3D(Basis.IDENTITY, Vector3(0, 5.2, -rz - 6)), Vector3(9.0, 3.0, 0.3), BLACK)
	k.label(Vector3(0, 5.9, -rz - 5.8), 0.0, "HOME          AWAY", 0.011, Color(1.0, 0.85, 0.2))
	k.label(Vector3(0, 4.7, -rz - 5.8), 0.0, "0.0.0         0.0.0", 0.011, Color(1, 1, 1))
	k.block(0, rz + 8.0, 26, 15); k.block(0, -rz - 6, 12, 4)
	# the playing field kept clear of trees
	k.block(0, 0, rx * 2.0, rz * 2.0)
	if bool(f.get("lights", false)):
		for a: float in [0.6, PI - 0.6, PI + 0.6, TAU - 0.6]:
			var p := Vector3(cos(a) * (rx + 4.0), 0, sin(a) * (rz + 4.0))
			k.cyl(p, p + Vector3(0, 24.0, 0), 0.35, 0.22, GALV, 8, true)
			var face := Vector3(-p.x, 0, -p.z).normalized()
			var right := face.cross(Vector3.UP)
			var c := p + Vector3(0, 24.5, 0) + face * 0.4
			k.box(Transform3D(Basis(right, Vector3.UP, -face), c), Vector3(4.0, 2.4, 0.3), STEEL)
			for i in 3:
				for j in 2:
					k.box(Transform3D(Basis(right, Vector3.UP, -face), c + face * 0.2 + right * (-1.3 + i * 1.3) + Vector3(0, -0.6 + j * 1.2, 0)), Vector3(1.0, 0.9, 0.08), WHITE, false, true)

func _f_park(k: Kit, f: Dictionary, rng: RandomNumberGenerator) -> void:
	var w := float(f.w); var d := float(f.d)
	# the playground: soft-fall bark, swings, a slide off a platform, a climbing frame
	var pc := Vector3(-w * 0.22, 0, d * 0.1)
	k.box(Transform3D(Basis.IDENTITY, pc + Vector3(0, 0.03, 0)), Vector3(14.0, 0.06, 11.0), BARK)
	var sw := pc + Vector3(-3.5, 0, -2.5)
	for sx: float in [-2.2, 2.2]:
		for sz: float in [-1.0, 1.0]:
			k.beam(sw + Vector3(sx, 0, sz), sw + Vector3(sx, 2.6, 0), 0.08, Color(0.15, 0.4, 0.75))
	k.beam(sw + Vector3(-2.3, 2.6, 0), sw + Vector3(2.3, 2.6, 0), 0.1, Color(0.15, 0.4, 0.75))
	for sx: float in [-1.0, 1.0]:
		for cx: float in [-0.25, 0.25]:
			k.beam(sw + Vector3(sx + cx, 2.55, 0), sw + Vector3(sx + cx, 0.55, 0), 0.02, GALV)
		k.at(sw + Vector3(sx, 0.5, 0), Vector3(0.6, 0.05, 0.25), BLACK)
	var sl := pc + Vector3(3.0, 0, 0.0)
	for px: float in [-0.7, 0.7]:
		for pz: float in [-0.7, 0.7]:
			k.cyl(sl + Vector3(px, 0, pz), sl + Vector3(px, 2.6, pz), 0.06, 0.06, Color(0.9, 0.75, 0.1), 6)
	k.at(sl + Vector3(0, 1.45, 0), Vector3(1.6, 0.08, 1.6), Color(0.8, 0.2, 0.15), true)
	var c0 := sl + Vector3(0, 1.5, 0.8); var c1 := sl + Vector3(0, 0.3, 4.6)
	k.quad(c0 + Vector3(-0.35, 0, 0), c0 + Vector3(0.35, 0, 0), c1 + Vector3(0.35, 0, 0), c1 + Vector3(-0.35, 0, 0), Color(0.2, 0.6, 0.25))
	for s_: float in [-1.0, 1.0]:
		k.quad(c0 + Vector3(0.35 * s_, 0, 0), c1 + Vector3(0.35 * s_, 0, 0), c1 + Vector3(0.35 * s_, 0.2, 0), c0 + Vector3(0.35 * s_, 0.2, 0), Color(0.2, 0.6, 0.25))
	for i in 6:
		k.beam(sl + Vector3(-0.4, 0.25 * i, -0.8 - 0.12 * i), sl + Vector3(0.4, 0.25 * i, -0.8 - 0.12 * i), 0.05, GALV)
	var cf := pc + Vector3(-0.5, 0, 3.2)
	for i in 4:
		for j in 3:
			k.beam(cf + Vector3(-1.5 + i, 0, -1.0 + j), cf + Vector3(-1.5 + i, 1.8, -1.0 + j), 0.04, RED)
		k.beam(cf + Vector3(-1.5 + i, 1.8, -1.0), cf + Vector3(-1.5 + i, 1.8, 1.0), 0.04, RED)
	for j in 3:
		for y: float in [0.6, 1.2, 1.8]:
			k.beam(cf + Vector3(-1.5, y, -1.0 + j), cf + Vector3(1.5, y, -1.0 + j), 0.04, RED)
	k.block(pc.x, pc.z, 15, 12)
	# the picnic shelter and the BBQ
	var ps := Vector3(w * 0.2, 0, -d * 0.12)
	for px: float in [-3.6, 3.6]:
		for pz: float in [-2.2, 2.2]:
			k.cyl(ps + Vector3(px, 0, pz), ps + Vector3(px, 2.5, pz), 0.07, 0.07, GREEN, 8, true)
	k.quad(ps + Vector3(-4.2, 2.5, -2.8), ps + Vector3(4.2, 2.5, -2.8), ps + Vector3(4.2, 3.4, 0), ps + Vector3(-4.2, 3.4, 0), GREEN)
	k.quad(ps + Vector3(-4.2, 3.4, 0), ps + Vector3(4.2, 3.4, 0), ps + Vector3(4.2, 2.5, 2.8), ps + Vector3(-4.2, 2.5, 2.8), GREEN)
	k.box(Transform3D(Basis.IDENTITY, ps + Vector3(0, 0.75, 0)), Vector3(2.4, 0.06, 0.9), TIMBER)
	k.at(ps + Vector3(0, 0, 0), Vector3(0.12, 0.72, 0.6), STEEL)
	for bz: float in [-0.85, 0.85]:
		k.box(Transform3D(Basis.IDENTITY, ps + Vector3(0, 0.45, bz)), Vector3(2.4, 0.05, 0.3), TIMBER)
	k.at(ps + Vector3(3.0, 0, 0), Vector3(1.6, 0.85, 0.8), BRICK, true)
	k.box(Transform3D(Basis.IDENTITY, ps + Vector3(3.0, 0.88, 0)), Vector3(1.4, 0.05, 0.65), STEEL)
	k.block(ps.x, ps.z, 9.5, 6.5)
	# benches round the edge and a bin
	for b: Vector3 in [Vector3(-w * 0.4, 0, -d * 0.4), Vector3(w * 0.05, 0, d * 0.42), Vector3(w * 0.42, 0, d * 0.3)]:
		k.box(Transform3D(Basis.IDENTITY, b + Vector3(0, 0.45, 0)), Vector3(1.8, 0.06, 0.45), TIMBER)
		k.box(Transform3D(Basis.IDENTITY, b + Vector3(0, 0.75, -0.2)), Vector3(1.8, 0.35, 0.05), TIMBER)
		for x: float in [-0.75, 0.75]: k.at(b + Vector3(x, 0, 0), Vector3(0.06, 0.45, 0.45), STEEL)
	k.cyl(Vector3(w * 0.1, 0, -d * 0.4), Vector3(w * 0.1, 0.9, -d * 0.4), 0.28, 0.28, Color(0.15, 0.3, 0.18), 10)
	if bool(f.get("memorial", false)):
		# the war memorial: a granite obelisk on its plinth, LEST WE FORGET, and a flagpole beside it
		var m := Vector3(w * 0.25, 0, d * 0.3)
		k.at(m, Vector3(4.0, 0.3, 4.0), CONC, true)
		k.at(m + Vector3(0, 0.3, 0), Vector3(2.2, 1.3, 2.2), GRANITE, true)
		k.cyl(m + Vector3(0, 1.6, 0), m + Vector3(0, 6.8, 0), 0.62, 0.28, GRANITE, 4, true)
		k.cyl(m + Vector3(0, 6.8, 0), m + Vector3(0, 7.4, 0), 0.28, 0.0, GRANITE, 4)
		k.label(m + Vector3(0, 1.25, -1.12), PI, "LEST WE FORGET", 0.0042, Color(0.85, 0.75, 0.4), 40.0)
		k.label(m + Vector3(0, 0.95, -1.12), PI, "1914-1918   1939-1945", 0.0032, Color(0.85, 0.75, 0.4), 40.0)
		k.cyl(m + Vector3(3.5, 0, 0), m + Vector3(3.5, 9.0, 0), 0.06, 0.04, WHITE, 8, true)
		k.box(Transform3D(Basis.IDENTITY, m + Vector3(4.4, 8.3, 0)), Vector3(1.8, 1.0, 0.02), BLUE)
		k.box(Transform3D(Basis.IDENTITY, m + Vector3(3.95, 8.55, 0.012)), Vector3(0.85, 0.48, 0.01), Color(0.8, 0.1, 0.1))
		k.block(m.x, m.z, 6, 6)

func _f_cemetery(k: Kit, f: Dictionary, rng: RandomNumberGenerator) -> void:
	var w := float(f.w); var d := float(f.d)
	# the iron fence, a gate in the middle of the front
	var hw := w / 2; var hd := d / 2
	var sides := [[Vector3(-hw, 0, -hd), Vector3(hw, 0, -hd)], [Vector3(hw, 0, -hd), Vector3(hw, 0, hd)], [Vector3(hw, 0, hd), Vector3(3, 0, hd)],
		[Vector3(-3, 0, hd), Vector3(-hw, 0, hd)], [Vector3(-hw, 0, hd), Vector3(-hw, 0, -hd)]]
	for sd in sides:
		var a: Vector3 = sd[0]; var b: Vector3 = sd[1]
		var L := a.distance_to(b)
		var m := int(L / 2.4)
		for i in m + 1:
			var p := a.lerp(b, float(i) / maxi(m, 1))
			k.at(p, Vector3(0.08, 1.4, 0.08), BLACK)
		for y: float in [0.2, 1.2]:
			k.beam(a + Vector3(0, y, 0), b + Vector3(0, y, 0), 0.04, BLACK)
		for i in int(L / 0.15):
			var p := a.lerp(b, (i + 0.5) / int(L / 0.15))
			k.beam(p + Vector3(0, 0.2, 0), p + Vector3(0, 1.3, 0), 0.015, BLACK)
	# the gate's arch with the name
	for x: float in [-3.0, 3.0]:
		k.at(Vector3(x, 0, hd), Vector3(0.5, 2.4, 0.5), Color(0.78, 0.76, 0.7), true)
	k.beam(Vector3(-3, 3.0, hd), Vector3(3, 3.0, hd), 0.08, BLACK)
	k.beam(Vector3(-3, 2.4, hd), Vector3(3, 2.4, hd), 0.06, BLACK)
	k.label(Vector3(0, 2.7, hd + 0.05), 0.0, "%s CEMETERY" % str(f.town).to_upper(), 0.0075, BLACK, 60.0)
	# rows of graves: upright slabs, crosses, low ledgers, a few angels
	var zr := -hd + 4.0
	while zr < hd - 4.0:
		var x := -hw + 3.0
		while x < hw - 3.0:
			if absf(x) < 2.0: x += 2.4; continue
			var r := rng.randf()
			var col: Color = [GRANITE, Color(0.85, 0.85, 0.82), Color(0.2, 0.2, 0.22), Color(0.7, 0.66, 0.6)][rng.randi() % 4]
			var p := Vector3(x + rng.randf_range(-0.2, 0.2), 0, zr)
			var lean := Basis(Vector3.FORWARD, rng.randf_range(-0.04, 0.04))
			k.box(Transform3D(Basis.IDENTITY, p + Vector3(0, 0.1, -1.0)), Vector3(1.0, 0.2, 2.1), CONC.darkened(rng.randf() * 0.2))
			if r < 0.5:
				k.box(Transform3D(lean, p + Vector3(0, 0.55, 0)), Vector3(0.7, 0.9 + rng.randf() * 0.4, 0.1), col)
			elif r < 0.75:
				k.box(Transform3D(lean, p + Vector3(0, 0.6, 0)), Vector3(0.1, 1.2, 0.1), col)
				k.box(Transform3D(lean, p + Vector3(0, 0.9, 0)), Vector3(0.55, 0.1, 0.1), col)
			elif r < 0.95:
				k.box(Transform3D(Basis.IDENTITY, p + Vector3(0, 0.3, -1.0)), Vector3(0.9, 0.25, 1.9), col)
			else:
				k.at(p, Vector3(0.6, 0.6, 0.6), col)
				k.cyl(p + Vector3(0, 0.6, 0), p + Vector3(0, 1.6, 0), 0.22, 0.12, Color(0.88, 0.88, 0.86), 8)
			x += 2.4
		zr += 4.0
	k.block(0, 0, w, d)

func _caravan(k: Kit, c: Vector3, yaw: float, col: Color, annex: bool, rng: RandomNumberGenerator) -> void:
	var b := Basis(Vector3.UP, yaw)
	var L := rng.randf_range(5.5, 7.0)
	k.box(Transform3D(b, c + b * Vector3(0, 1.75, 0)), Vector3(2.3, 2.3, L), Color(0.95, 0.95, 0.93), true)
	k.box(Transform3D(b, c + b * Vector3(0, 2.95, 0)), Vector3(2.15, 0.12, L - 0.3), Color(0.9, 0.9, 0.88))
	for s: float in [-1.0, 1.0]:
		k.box(Transform3D(b, c + b * Vector3(1.16 * s, 1.2, 0)), Vector3(0.02, 0.18, L), col)
		k.box(Transform3D(b, c + b * Vector3(1.16 * s, 2.0, 0.3)), Vector3(0.02, 0.6, L * 0.55), Color(0.12, 0.14, 0.16))
	k.box(Transform3D(b, c + b * Vector3(0, 2.0, L / 2 + 0.01)), Vector3(1.6, 0.6, 0.02), Color(0.12, 0.14, 0.16))
	for s: float in [-1.0, 1.0]:
		k.cyl(c + b * Vector3(1.2 * s, 0.33, -0.3), c + b * Vector3(1.0 * s, 0.33, -0.3), 0.33, 0.33, BLACK, 10)
	k.beam(c + b * Vector3(-0.5, 0.45, L / 2), c + b * Vector3(0, 0.45, L / 2 + 1.4), 0.08, STEEL)
	k.beam(c + b * Vector3(0.5, 0.45, L / 2), c + b * Vector3(0, 0.45, L / 2 + 1.4), 0.08, STEEL)
	k.cyl(c + b * Vector3(0, 0, L / 2 + 1.2), c + b * Vector3(0, 0.45, L / 2 + 1.2), 0.06, 0.06, BLACK, 6)
	if annex:
		var ac: Color = [Color(0.2, 0.45, 0.6), Color(0.75, 0.55, 0.3), Color(0.35, 0.55, 0.35), Color(0.6, 0.25, 0.2)][rng.randi() % 4]
		k.quad(c + b * Vector3(1.15, 2.6, -L * 0.4), c + b * Vector3(1.15, 2.6, L * 0.35), c + b * Vector3(3.8, 2.2, L * 0.35), c + b * Vector3(3.8, 2.2, -L * 0.4), ac)
		for z: float in [-L * 0.4, L * 0.35]:
			k.cyl(c + b * Vector3(3.8, 0, z), c + b * Vector3(3.8, 2.2, z), 0.025, 0.025, GALV, 6)
		k.at(c + b * Vector3(2.6, 0, 0), Vector3(0.9, 0.72, 0.6), Color(0.85, 0.85, 0.82))
		for z: float in [-0.7, 0.7]:
			k.at(c + b * Vector3(2.6, 0, z), Vector3(0.5, 0.45, 0.5), [BLUE, GREEN, RED][rng.randi() % 3])

func _f_caravan(k: Kit, f: Dictionary, rng: RandomNumberGenerator) -> void:
	var w := float(f.w); var d := float(f.d)
	# the office at the gate with the park's sign, the amenities block, the camp kitchen
	_shed(k, Vector3(-w / 2 + 9, 0, d / 2 - 7), 9.0, 6.0, 2.8, Color(0.95, 0.92, 0.8), Color(0.75, 0.2, 0.15), PI, 2.0)
	for x: float in [-1.6, 1.6]:
		k.cyl(Vector3(-w / 2 + 20 + x, 0, d / 2 - 1.5), Vector3(-w / 2 + 20 + x, 3.0, d / 2 - 1.5), 0.08, 0.08, WHITE, 6)
	k.box(Transform3D(Basis.IDENTITY, Vector3(-w / 2 + 20, 3.0, d / 2 - 1.5)), Vector3(4.4, 1.2, 0.12), Color(0.1, 0.35, 0.6))
	k.label(Vector3(-w / 2 + 20, 3.15, d / 2 - 1.43), 0.0, "%s\nCARAVAN PARK" % str(f.town).to_upper(), 0.0062, Color.WHITE, 80.0)
	k.label(Vector3(-w / 2 + 20, 3.15, d / 2 - 1.57), PI, "%s\nCARAVAN PARK" % str(f.town).to_upper(), 0.0062, Color.WHITE, 80.0)
	_shed(k, Vector3(0, 0, 0), 12.0, 6.0, 2.7, Color(0.85, 0.85, 0.8), TIN, 0.0)
	k.label(Vector3(0, 2.3, 3.05), 0.0, "AMENITIES", 0.006, Color(0.1, 0.2, 0.4), 50.0)
	var ck := Vector3(w / 2 - 12, 0, d / 2 - 8)
	for px: float in [-3.0, 3.0]:
		for pz: float in [-2.0, 2.0]:
			k.cyl(ck + Vector3(px, 0, pz), ck + Vector3(px, 2.6, pz), 0.07, 0.07, TIMBER, 6, true)
	k.quad(ck + Vector3(-3.6, 2.6, -2.6), ck + Vector3(3.6, 2.6, -2.6), ck + Vector3(3.6, 3.0, 2.6), ck + Vector3(-3.6, 3.0, 2.6), TIN)
	k.at(ck + Vector3(0, 0, -1.6), Vector3(4.5, 0.9, 0.7), Color(0.7, 0.7, 0.7))
	k.at(ck + Vector3(0, 0, 0.6), Vector3(2.4, 0.75, 0.9), TIMBER)
	k.block(0, 0, 14, 8); k.block(ck.x, ck.z, 8, 6); k.block(-w / 2 + 9, d / 2 - 7, 11, 10)
	# the sites: two rows each side of the middle, a van on most
	var cols := [Color(0.2, 0.4, 0.7), Color(0.7, 0.2, 0.15), Color(0.2, 0.55, 0.35), Color(0.85, 0.6, 0.1), Color(0.35, 0.35, 0.35)]
	for row: float in [-d / 2 + 9, -d / 2 + 25, d / 2 - 22]:
		var x := -w / 2 + 8.0
		while x < w / 2 - 6.0:
			if absf(x) < 9.0 and absf(row) < 8.0: x += 10.0; continue
			if rng.randf() < 0.8:
				_caravan(k, Vector3(x, 0, row), PI * 0.5 if rng.randf() < 0.5 else -PI * 0.5, cols[rng.randi() % cols.size()], rng.randf() < 0.7, rng)
				k.block(x, row, 7, 9)
			x += 10.0

func _f_depot(k: Kit, f: Dictionary, rng: RandomNumberGenerator) -> void:
	var w := float(f.w); var d := float(f.d)
	# the bund wall round the tanks
	var bw := w - 6.0; var bd := d - 8.0
	for e in [[Vector3(0, 0, -bd / 2), Vector3(bw, 0.9, 0.3)], [Vector3(0, 0, bd / 2), Vector3(bw, 0.9, 0.3)], [Vector3(-bw / 2, 0, 0), Vector3(0.3, 0.9, bd)], [Vector3(bw / 2, 0, 0), Vector3(0.3, 0.9, bd)]]:
		k.at(e[0], e[1], CONC, true)
	k.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.02, 0)), Vector3(bw, 0.04, bd), Color(0.55, 0.54, 0.5))
	for i in 3:
		var c := Vector3(-bw / 2 + 7.0 + i * (bw - 14.0) / 2.0, 0, -1.0)
		k.cyl(c, c + Vector3(0, 7.5, 0), 4.6, 4.6, WHITE, 20, true)
		k.cyl(c + Vector3(0, 7.5, 0), c + Vector3(0, 8.2, 0), 4.6, 0.6, Color(0.85, 0.85, 0.83), 20)
		for y: float in [0.0, 2.0, 4.0, 6.0]:
			k.beam(c + Vector3(4.65, y, -0.4), c + Vector3(4.65, y + 1.0, 0.4), 0.04, GALV)
		k.cyl(c + Vector3(4.7, 0, -0.4), c + Vector3(4.7, 8.6, -0.4), 0.03, 0.03, GALV, 6)
		k.cyl(c + Vector3(4.7, 0, 0.4), c + Vector3(4.7, 8.6, 0.4), 0.03, 0.03, GALV, 6)
		k.label(c + Vector3(0, 4.2, 4.62), 0.0, ["ULP", "DIESEL", "AVGAS"][i], 0.012, Color(0.1, 0.2, 0.45), 120.0)
	k.beam(Vector3(-bw / 2 + 2, 1.2, bd / 2 - 1), Vector3(bw / 2 - 2, 1.2, bd / 2 - 1), 0.25, GALV)
	_shed(k, Vector3(w / 2 - 4, 0, d / 2 - 3), 5.0, 4.0, 2.6, Color(0.9, 0.9, 0.88), TIN, PI)
	# the chain-wire fence, a sign on the gate
	for sd in [[Vector3(-w / 2, 0, -d / 2), Vector3(w / 2, 0, -d / 2)], [Vector3(w / 2, 0, -d / 2), Vector3(w / 2, 0, d / 2)],
			[Vector3(-w / 2, 0, -d / 2), Vector3(-w / 2, 0, d / 2)], [Vector3(-w / 2, 0, d / 2), Vector3(-6, 0, d / 2)], [Vector3(6, 0, d / 2), Vector3(w / 2, 0, d / 2)]]:
		var a: Vector3 = sd[0]; var b: Vector3 = sd[1]
		var m := int(a.distance_to(b) / 3.0)
		for i in m + 1:
			k.cyl(a.lerp(b, float(i) / maxi(m, 1)), a.lerp(b, float(i) / maxi(m, 1)) + Vector3(0, 2.1, 0), 0.03, 0.03, GALV, 6)
		k.quad(a + Vector3(0, 0.05, 0), b + Vector3(0, 0.05, 0), b + Vector3(0, 2.0, 0), a + Vector3(0, 2.0, 0), Color(0.6, 0.62, 0.62, 1.0))
	k.box(Transform3D(Basis.IDENTITY, Vector3(-9, 1.6, d / 2 + 0.05)), Vector3(3.0, 0.9, 0.04), WHITE)
	k.label(Vector3(-9, 1.75, d / 2 + 0.08), 0.0, "KINSALE FUEL DEPOT", 0.004, Color(0.1, 0.2, 0.45), 50.0)
	k.label(Vector3(-9, 1.4, d / 2 + 0.08), 0.0, "NO SMOKING  NO NAKED FLAMES", 0.0028, RED, 40.0)
	k.block(0, 0, w, d)

func _f_watertower(k: Kit, f: Dictionary, rng: RandomNumberGenerator) -> void:
	k.cyl(Vector3.ZERO, Vector3(0, 22.0, 0), 2.4, 2.1, CONC, 16, true)
	k.cyl(Vector3(0, 21.5, 0), Vector3(0, 23.0, 0), 2.1, 6.4, CONC.darkened(0.05), 20)
	k.cyl(Vector3(0, 23.0, 0), Vector3(0, 30.5, 0), 6.4, 6.4, Color(0.86, 0.86, 0.83), 24, true)
	k.cyl(Vector3(0, 30.5, 0), Vector3(0, 31.6, 0), 6.4, 0.8, Color(0.75, 0.76, 0.74), 24)
	for i in 24:
		var a0 := TAU * i / 24.0; var a1 := TAU * (i + 1) / 24.0
		k.beam(Vector3(cos(a0) * 6.7, 31.5, sin(a0) * 6.7), Vector3(cos(a1) * 6.7, 31.5, sin(a1) * 6.7), 0.04, GALV)
		k.beam(Vector3(cos(a0) * 6.7, 30.5, sin(a0) * 6.7), Vector3(cos(a0) * 6.7, 31.5, sin(a0) * 6.7), 0.03, GALV)
	k.cyl(Vector3(2.5, 0, -0.3), Vector3(2.3, 23.0, -0.3), 0.03, 0.03, GALV, 6)
	k.cyl(Vector3(2.5, 0, 0.3), Vector3(2.3, 23.0, 0.3), 0.03, 0.03, GALV, 6)
	var y := 0.4
	while y < 23.0:
		k.beam(Vector3(2.5 - y * 0.009, y, -0.3), Vector3(2.5 - y * 0.009, y, 0.3), 0.03, GALV)
		y += 0.35
	k.label(Vector3(0, 27.0, 6.45), 0.0, "PORT KINSALE", 0.024, Color(0.15, 0.3, 0.55), 900.0)
	k.label(Vector3(0, 27.0, -6.45), PI, "PORT KINSALE", 0.024, Color(0.15, 0.3, 0.55), 900.0)
	k.block(0, 0, 14, 14)

func _f_lighthouse(k: Kit, f: Dictionary, rng: RandomNumberGenerator) -> void:
	k.cyl(Vector3(0, -0.5, 0), Vector3(0, 1.0, 0), 3.8, 3.8, CONC, 16, true)
	k.cyl(Vector3(0, 1.0, 0), Vector3(0, 19.0, 0), 3.2, 2.2, WHITE, 18, true)
	k.cyl(Vector3(0, 19.0, 0), Vector3(0, 19.4, 0), 3.1, 3.1, WHITE, 18)
	for i in 24:
		var a0 := TAU * i / 24.0; var a1 := TAU * (i + 1) / 24.0
		k.beam(Vector3(cos(a0) * 3.0, 20.4, sin(a0) * 3.0), Vector3(cos(a1) * 3.0, 20.4, sin(a1) * 3.0), 0.05, BLACK)
		k.beam(Vector3(cos(a0) * 3.0, 19.4, sin(a0) * 3.0), Vector3(cos(a0) * 3.0, 20.4, sin(a0) * 3.0), 0.04, BLACK)
	k.cyl(Vector3(0, 19.4, 0), Vector3(0, 19.9, 0), 1.7, 1.7, Color(0.15, 0.15, 0.15), 16)
	k.cyl(Vector3(0, 19.9, 0), Vector3(0, 22.2, 0), 1.6, 1.6, Color(0.95, 0.9, 0.7), 16, false, true, false)
	k.cyl(Vector3(0, 22.2, 0), Vector3(0, 23.4, 0), 1.75, 0.3, RED, 16)
	k.cyl(Vector3(0, 23.4, 0), Vector3(0, 24.2, 0), 0.08, 0.02, BLACK, 6)
	# windows up the tower and the door
	for i in 3:
		k.quad(Vector3(-0.35, 5.0 + i * 5.0, 3.05 - i * 0.28), Vector3(0.35, 5.0 + i * 5.0, 3.05 - i * 0.28), Vector3(0.35, 6.2 + i * 5.0, 3.0 - i * 0.28), Vector3(-0.35, 6.2 + i * 5.0, 3.0 - i * 0.28), Color(0.15, 0.17, 0.2))
	k.quad(Vector3(-0.6, 1.0, 3.22), Vector3(0.6, 1.0, 3.22), Vector3(0.6, 3.2, 3.2), Vector3(-0.6, 3.2, 3.2), Color(0.3, 0.12, 0.1))
	# the keeper's cottage
	_shed(k, Vector3(10.0, 0, 2.0), 8.0, 6.0, 2.8, WHITE, RED, -PI * 0.5, 1.8)
	k.label(Vector3(0, 2.0, 3.9), 0.0, str(f.get("name", "LIGHTHOUSE")) + "\nLIGHTHOUSE  1889", 0.0042, BLACK, 40.0)
	k.block(0, 0, 9, 9); k.block(10, 2, 11, 9)
	# the beam: two long faint cones turning at night (main's sky decides when)
	_beam = Node3D.new()
	_beam_mat = StandardMaterial3D.new()
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_beam_mat.albedo_color = Color(1.0, 0.95, 0.75, 0.0)
	_beam_mat.no_depth_test = false
	for s: float in [1.0, -1.0]:
		var cm := CylinderMesh.new(); cm.top_radius = 14.0; cm.bottom_radius = 0.6; cm.height = 220.0; cm.radial_segments = 10; cm.cap_top = false; cm.cap_bottom = false
		var mi := MeshInstance3D.new(); mi.mesh = cm; mi.material_override = _beam_mat
		mi.rotation = Vector3(PI * 0.5 * s, 0, 0)
		mi.position = Vector3(0, 0, 110.0 * s)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_beam.add_child(mi)
	_beam.position = k.xf * Vector3(0, 21.0, 0)
	add_child(_beam)
	var ol := OmniLight3D.new()
	ol.light_color = Color(1.0, 0.9, 0.7); ol.omni_range = 14.0; ol.light_energy = 1.5
	ol.position = k.xf * Vector3(0, 21.0, 0)
	ol.distance_fade_enabled = true; ol.distance_fade_begin = 300.0
	add_child(ol)

func _f_mast(k: Kit, f: Dictionary, rng: RandomNumberGenerator) -> void:
	# a three-legged lattice tower, tapering, zig-zag bracing, red lights at the top and halfway
	var H := 45.0
	var leg := func(y: float, i: int) -> Vector3:
		var r := lerpf(2.6, 0.5, y / H)
		var a := TAU * i / 3.0
		return Vector3(cos(a) * r, y, sin(a) * r)
	for i in 3:
		k.beam(leg.call(0.0, i), leg.call(H, i), 0.12, Color(0.78, 0.2, 0.15) if false else GALV)
	var y := 0.0
	var step := 2.5
	while y < H - 0.1:
		for i in 3:
			var j := (i + 1) % 3
			k.beam(leg.call(y, i), leg.call(y + step, j), 0.05, GALV)
			k.beam(leg.call(y + step, i), leg.call(y + step, j), 0.05, GALV)
		y += step
	k.cyl(Vector3(0, H, 0), Vector3(0, H + 4.0, 0), 0.08, 0.05, GALV, 6)
	for hy: float in [H + 4.0, H * 0.5]:
		k.box(Transform3D(Basis.IDENTITY, Vector3(0.0, hy, 0.0)), Vector3(0.35, 0.35, 0.35), Color(1.0, 0.1, 0.05), false, true)
	for i in 3:
		var p: Vector3 = leg.call(H * 0.8, i)
		k.box(Transform3D(Basis(Vector3.UP, TAU * i / 3.0), p + p.normalized() * 0.4), Vector3(0.5, 1.6, 0.25), WHITE)
	var cs := CylinderShape3D.new(); cs.radius = 2.0; cs.height = H
	k.shapes.append([k.xf * Transform3D(Basis.IDENTITY, Vector3(0, H * 0.5, 0)), cs])
	_shed(k, Vector3(5.0, 0, 3.0), 3.5, 3.0, 2.5, Color(0.8, 0.8, 0.76), TIN, PI)
	for sd in [[Vector3(-8, 0, -8), Vector3(8, 0, -8)], [Vector3(8, 0, -8), Vector3(8, 0, 8)], [Vector3(8, 0, 8), Vector3(-8, 0, 8)], [Vector3(-8, 0, 8), Vector3(-8, 0, -8)]]:
		var a: Vector3 = sd[0]; var b: Vector3 = sd[1]
		for i in 6:
			k.cyl(a.lerp(b, i / 5.0), a.lerp(b, i / 5.0) + Vector3(0, 2.4, 0), 0.03, 0.03, GALV, 6)
		k.quad(a + Vector3(0, 0.05, 0), b + Vector3(0, 0.05, 0), b + Vector3(0, 2.2, 0), a + Vector3(0, 2.2, 0), Color(0.6, 0.62, 0.62))
	k.block(0, 0, 17, 17)

func _f_airstrip(k: Kit, f: Dictionary, rng: RandomNumberGenerator) -> void:
	# the hangar: a curved roof of corrugated iron over a concrete floor, open at the strip's end
	var hw := 9.0; var hl := 16.0
	for i in 12:
		var a0 := PI * i / 12.0; var a1 := PI * (i + 1) / 12.0
		var p0 := Vector3(cos(a0) * hw, sin(a0) * 6.5, 0); var p1 := Vector3(cos(a1) * hw, sin(a1) * 6.5, 0)
		k.quad(p0 + Vector3(0, 0, -hl / 2), p1 + Vector3(0, 0, -hl / 2), p1 + Vector3(0, 0, hl / 2), p0 + Vector3(0, 0, hl / 2), TIN)
		k.tri(k.st, k.xf * Vector3(0, 0, -hl / 2), k.xf * (p0 + Vector3(0, 0, -hl / 2)), k.xf * (p1 + Vector3(0, 0, -hl / 2)), Color(0.66, 0.68, 0.68)); k.n += 1
	k.box(Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 0)), Vector3(hw * 2, 0.1, hl), CONC)
	for s: float in [-1.0, 1.0]:
		var bs := BoxShape3D.new(); bs.size = Vector3(0.3, 4.0, hl)
		k.shapes.append([k.xf * Transform3D(Basis.IDENTITY, Vector3(s * (hw - 0.4), 2.0, 0)), bs])
	var rs := BoxShape3D.new(); rs.size = Vector3(hw * 2, 0.3, hl)
	k.shapes.append([k.xf * Transform3D(Basis.IDENTITY, Vector3(0, 6.4, 0)), rs])
	var bk := BoxShape3D.new(); bk.size = Vector3(hw * 2, 6.0, 0.3)
	k.shapes.append([k.xf * Transform3D(Basis.IDENTITY, Vector3(0, 3.0, -hl / 2)), bk])
	k.label(Vector3(0, 4.6, hl / 2 + 0.02), 0.0, "%s AIRSTRIP" % str(f.get("name", "")), 0.012, Color(0.1, 0.15, 0.3), 200.0)
	k.block(0, 0, hw * 2 + 2, hl + 2)
	# the windsock beside the apron
	var wp := Vector3(hw + 10.0, 0, hl / 2 + 4.0)
	k.cyl(wp, wp + Vector3(0, 6.5, 0), 0.07, 0.05, WHITE, 8, true)
	_sock = Node3D.new()
	var sm := StandardMaterial3D.new(); sm.albedo_color = Color(1.0, 0.45, 0.05); sm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var cm := CylinderMesh.new(); cm.top_radius = 0.42; cm.bottom_radius = 0.18; cm.height = 3.0; cm.cap_top = false; cm.cap_bottom = false; cm.radial_segments = 10
	var mi := MeshInstance3D.new(); mi.mesh = cm; mi.material_override = sm
	mi.rotation.x = PI * 0.5; mi.position = Vector3(0, 0, 1.6)
	_sock.add_child(mi)
	_sock.position = k.xf * (wp + Vector3(0, 6.4, 0))
	add_child(_sock)
	# white markers down both edges of the strip and a gable at each end
	var a := Vector3(f.a[0], float(f.ya), f.a[1]); var b := Vector3(f.b[0], float(f.yb), f.b[1])
	var dir := (b - a); dir.y = 0; var L := dir.length(); dir = dir.normalized()
	var side := dir.cross(Vector3.UP)
	var saved := k.xf
	k.xf = Transform3D.IDENTITY
	var s_ := 0.0
	while s_ <= L + 0.1:
		for sx: float in [-1.0, 1.0]:
			var p := a.lerp(b, s_ / L) + side * sx * 11.0
			p.y = main.height_at(p.x, p.z)
			k.box(Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.z)), p + Vector3(0, 0.15, 0)), Vector3(0.5, 0.3, 1.6), WHITE)
		s_ += 60.0
	for e: Vector3 in [a, b]:
		for sx: float in [-1.0, 1.0]:
			var p: Vector3 = e + side * sx * 13.0
			p.y = main.height_at(p.x, p.z)
			k.box(Transform3D(Basis(Vector3.UP, atan2(side.x, side.z)), p + Vector3(0, 0.4, 0)), Vector3(0.1, 0.8, 2.4), WHITE)
	k.xf = saved

# ------------------------------------------------------------------ the cane tramway
func _tramway(f: Dictionary) -> void:
	var P: Array = f.pts
	var tr: Array = f.get("trestle", [])
	if P.size() < 2: return
	var pts := PackedVector3Array()
	for q in P: pts.append(Vector3(float(q[0]), float(q[1]) + 0.18, float(q[2])))
	const G := 0.305          # half of 2 ft gauge
	var k := Kit.new()
	var made := 0.0
	var acc := 0.0
	var next_sl := 0.0
	var piece := 0
	for i in pts.size() - 1:
		var a := pts[i]; var b := pts[i + 1]
		var seg := b - a
		var L := Vector2(seg.x, seg.z).length()
		var f_ := Vector3(seg.x, 0, seg.z).normalized()
		var side := f_.cross(Vector3.UP).normalized()
		var on_tr := i < tr.size() and int(tr[i]) == 1
		# the rails: a head, a web and a foot
		for sx: float in [-1.0, 1.0]:
			var o := side * G * sx
			k.box(Transform3D(Basis.looking_at(seg.normalized(), Vector3.UP), (a + b) * 0.5 + o + Vector3(0, 0.1, 0)), Vector3(0.05, 0.06, a.distance_to(b) + 0.02), Color(0.36, 0.3, 0.26))
			k.box(Transform3D(Basis.looking_at(seg.normalized(), Vector3.UP), (a + b) * 0.5 + o + Vector3(0, 0.135, 0)), Vector3(0.045, 0.02, a.distance_to(b) + 0.02), Color(0.62, 0.6, 0.58))
		while next_sl <= acc + L:
			var t := (next_sl - acc) / maxf(L, 0.01)
			var p := a.lerp(b, t)
			k.box(Transform3D(Basis(Vector3.UP, atan2(f_.x, f_.z)), p + Vector3(0, 0.03, 0)), Vector3(1.2, 0.1, 0.16), Color(0.3, 0.24, 0.18))
			if on_tr and fmod(next_sl, 5.0) < 0.9:
				# a timber trestle pier: four piles braced, a headstock under the sleepers
				var g: float = main.height_at(p.x, p.z)
				for sx: float in [-1.0, 1.0]:
					for sz: float in [-0.15, 0.15]:
						var q := p + side * sx * 0.75 + f_ * sz
						k.cyl(Vector3(q.x, minf(g, p.y) - 1.0, q.z), Vector3(q.x, p.y - 0.05, q.z), 0.12, 0.12, TIMBER, 6)
				k.box(Transform3D(Basis(Vector3.UP, atan2(f_.x, f_.z)), p + Vector3(0, -0.12, 0)), Vector3(2.0, 0.2, 0.3), TIMBER)
				if p.y - g > 2.0:
					k.beam(p + side * 0.75 + Vector3(0, -0.2, 0), Vector3(p.x, g, p.z) - side * 0.75, 0.1, TIMBER)
					k.beam(p - side * 0.75 + Vector3(0, -0.2, 0), Vector3(p.x, g, p.z) + side * 0.75, 0.1, TIMBER)
			next_sl += 0.9
		acc += L
		made += L
		if made > 300.0 or i == pts.size() - 2:
			_emit(k, "Tramway_%d" % piece, 450.0)
			k = Kit.new()
			made = 0.0
			piece += 1
	# the siding at the town end: cane bins on it and the loco at the head
	var k2 := Kit.new()
	var a0 := pts[0]
	var dir := Vector3(pts[min(20, pts.size() - 1)].x - a0.x, 0, pts[min(20, pts.size() - 1)].z - a0.z).normalized()
	var sd := dir.cross(Vector3.UP).normalized()
	var yaw := atan2(dir.x, dir.z)
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	for i in 10:
		var p := _along(pts, 8.0 + i * 3.6)
		var bc := Color(0.15, 0.32, 0.2) if rng.randf() < 0.7 else Color(0.5, 0.15, 0.1)
		var bb := Basis(Vector3.UP, yaw)
		k2.box(Transform3D(bb, p + Vector3(0, 0.45, 0)), Vector3(1.0, 0.15, 3.0), BLACK, true)
		for s: float in [-1.0, 1.0]:
			k2.box(Transform3D(bb, p + bb * Vector3(0.75 * s, 1.15, 0)), Vector3(0.05, 1.3, 3.1), bc)
		for e: float in [-1.0, 1.0]:
			k2.box(Transform3D(bb, p + bb * Vector3(0, 1.15, 1.55 * e)), Vector3(1.55, 1.3, 0.05), bc)
		k2.box(Transform3D(bb, p + Vector3(0, 0.55, 0)), Vector3(1.5, 0.04, 3.1), bc)
		if rng.randf() < 0.6:
			k2.box(Transform3D(bb, p + Vector3(0, 1.4, 0)), Vector3(1.45, 1.4, 3.0), Color(0.45, 0.42, 0.2))
		for e: float in [-0.9, 0.9]:
			for s: float in [-1.0, 1.0]:
				k2.cyl(p + bb * Vector3(0.36 * s, 0.22, e), p + bb * Vector3(0.28 * s, 0.22, e), 0.22, 0.22, STEEL, 8)
	var lp := _along(pts, 46.0)
	var lb := Basis(Vector3.UP, yaw)
	k2.box(Transform3D(lb, lp + Vector3(0, 0.55, 0)), Vector3(1.5, 0.3, 6.0), BLACK, true)
	k2.box(Transform3D(lb, lp + lb * Vector3(0, 1.4, 0.8)), Vector3(1.3, 1.4, 3.8), YELLOW, true)
	k2.box(Transform3D(lb, lp + lb * Vector3(0, 1.9, -1.9)), Vector3(1.6, 2.4, 1.8), YELLOW, true)
	k2.box(Transform3D(lb, lp + lb * Vector3(0, 3.15, -1.9)), Vector3(1.8, 0.1, 2.0), Color(0.2, 0.2, 0.2))
	for s: float in [-1.0, 1.0]:
		k2.box(Transform3D(lb, lp + lb * Vector3(0.81 * s, 2.3, -1.9)), Vector3(0.02, 0.6, 1.2), Color(0.15, 0.17, 0.2))
	k2.box(Transform3D(lb, lp + lb * Vector3(0, 2.3, -0.99)), Vector3(1.2, 0.6, 0.02), Color(0.15, 0.17, 0.2))
	k2.cyl(lp + lb * Vector3(0.3, 2.1, 2.2), lp + lb * Vector3(0.3, 2.9, 2.2), 0.08, 0.08, BLACK, 6)
	for e: float in [-2.0, -0.7, 0.7, 2.0]:
		for s: float in [-1.0, 1.0]:
			k2.cyl(lp + lb * Vector3(0.36 * s, 0.3, e), lp + lb * Vector3(0.28 * s, 0.3, e), 0.3, 0.3, STEEL, 10)
	for e: float in [-1.0, 1.0]:
		k2.box(Transform3D(lb, lp + lb * Vector3(0, 0.7, 3.05 * e)), Vector3(1.6, 0.25, 0.1), Color(0.9, 0.1, 0.05))
	# the cross-bucks where the roads cross
	for x in f.get("xings", []):
		var xp := Vector3(float(x[0]), 0, float(x[1]))
		var ry := float(x[2]); var hs := float(x[3])
		var rf := Vector3(sin(ry), 0, cos(ry))
		var rsd := rf.cross(Vector3.UP).normalized()
		for s: float in [-1.0, 1.0]:
			# on the road's verge, each side of the line, facing the traffic coming to it
			var p := xp + rf * (2.5 * s) + rsd * (hs + 1.5) * s
			p.y = main.height_at(p.x, p.z)
			var face := atan2(rf.x * s, rf.z * s)
			var bb := Basis(Vector3.UP, face)
			k2.cyl(p, p + Vector3(0, 3.2, 0), 0.05, 0.05, WHITE, 6, true)
			for r: float in [0.6, -0.6]:
				k2.box(Transform3D(bb * Basis(Vector3.BACK, r), p + Vector3(0, 2.8, 0.04)), Vector3(1.25, 0.22, 0.02), WHITE)
			k2.label(p + bb * Vector3(0, 2.8, 0.07), face, "RAILWAY  CROSSING", 0.0026, BLACK, 50.0)
			k2.box(Transform3D(bb, p + Vector3(0, 2.0, 0.04)), Vector3(0.55, 0.55, 0.02), YELLOW)
	_emit(k2, "TramSiding", 500.0)

func _along(pts: PackedVector3Array, s: float) -> Vector3:
	var acc := 0.0
	for i in pts.size() - 1:
		var L := pts[i].distance_to(pts[i + 1])
		if acc + L >= s: return pts[i].lerp(pts[i + 1], (s - acc) / maxf(L, 0.01))
		acc += L
	return pts[pts.size() - 1]

# ------------------------------------------------------------------ the port's seawall (0.2.108)
## The reclaimed front: a concrete wall from the esplanade's level down into the water, a capping beam, a galvanised
## rail along the top with gaps for the jetty and the marina's gangway, lamps every 30 m, rock armour at its toe
func _seawall(f: Dictionary) -> void:
	var P: Array = f.pts
	if P.size() < 2: return
	var top := float(f.y) + 0.05
	var inl := Vector3(float(f.inland[0]), 0, float(f.inland[1]))
	var k := Kit.new()
	var pave := Kit.new()
	var rng := RandomNumberGenerator.new(); rng.seed = 21
	var gaps := []
	for st in _marine_roots(): gaps.append(st)
	var acc := 0.0
	var next_lamp := 15.0
	for i in P.size() - 1:
		var a := Vector3(float(P[i][0]), top, float(P[i][1])); var b := Vector3(float(P[i + 1][0]), top, float(P[i + 1][1]))
		var seg := b - a
		var L := seg.length()
		var out := -inl
		# the wall's face (2.7 m out, in front of where the ground falls away), leaning back a little, down past the bed
		var fa := a + out * 2.7; var fb := b + out * 2.7
		k.quad(fa + Vector3(0, -4.5, 0) + out * 0.5, fb + Vector3(0, -4.5, 0) + out * 0.5, fb, fa, Color(0.66, 0.65, 0.6))
		# the promenade slab over the top back to the fill, and the capping beam along its edge
		# (0.2.120: paved: square concrete pavers, Poly Haven CC0, laid in world space; was a flat grey)
		pave.tri(pave.st, a + out * 2.7 + Vector3(0, -0.02, 0), b + out * 2.7 + Vector3(0, -0.02, 0), b + inl * 3.5 + Vector3(0, -0.05, 0), Color(1, 1, 1))
		pave.tri(pave.st, a + out * 2.7 + Vector3(0, -0.02, 0), b + inl * 3.5 + Vector3(0, -0.05, 0), a + inl * 3.5 + Vector3(0, -0.05, 0), Color(1, 1, 1))
		pave.n += 2
		var bs := BoxShape3D.new(); bs.size = Vector3(6.2, 0.4, L + 0.05)
		k.shapes.append([Transform3D(Basis.looking_at(seg.normalized(), Vector3.UP), (a + b) * 0.5 + out * 0.4 + Vector3(0, -0.22, 0)), bs])
		k.box(Transform3D(Basis.looking_at(seg.normalized(), Vector3.UP), (a + b) * 0.5 + Vector3(0, 0.12, 0) + out * 2.45), Vector3(0.6, 0.3, L + 0.05), Color(0.78, 0.77, 0.73), true)
		# rock armour at the toe
		for j in int(L / 2.2):
			var p := a.lerp(b, (j + rng.randf()) / int(L / 2.2)) + out * rng.randf_range(3.4, 5.5)
			p.y = minf(main.height_at(p.x, p.z), 0.4) - 0.2
			k.box(Transform3D(Basis(Vector3(rng.randf() - 0.5, 1, rng.randf() - 0.5).normalized(), rng.randf() * TAU), p), Vector3.ONE * rng.randf_range(0.9, 1.7), GRANITE * rng.randf_range(0.7, 1.1))
		# the rail (posts every 2 m, two rails), broken where the jetty and the gangway leave the wall
		var mid := (a + b) * 0.5
		var in_gap := false
		for gp: Vector3 in gaps:
			if Vector2(gp.x - mid.x, gp.z - mid.z).length() < 6.0: in_gap = true
		if not in_gap:
			for j in int(L / 2.0) + 1:
				var p := a.lerp(b, float(j) / maxi(int(L / 2.0), 1)) + out * 2.45 - Vector3(0, 0.0, 0)
				k.cyl(p + Vector3(0, 0.3, 0), p + Vector3(0, 1.3, 0), 0.03, 0.03, GALV, 6)
			for hy: float in [0.8, 1.28]:
				k.beam(a + out * 2.45 + Vector3(0, hy, 0), b + out * 2.45 + Vector3(0, hy, 0), 0.045, GALV)
		while next_lamp <= acc + L:
			var p := a.lerp(b, (next_lamp - acc) / L) + inl * 1.2
			k.cyl(p, p + Vector3(0, 6.0, 0), 0.08, 0.06, STEEL, 8, true)
			k.beam(p + Vector3(0, 5.9, 0), p + Vector3(0, 6.0, 0) + out * 1.1, 0.06, STEEL)
			k.box(Transform3D(Basis.IDENTITY, p + Vector3(0, 5.88, 0) + out * 1.1), Vector3(0.35, 0.12, 0.35), Color(1, 0.95, 0.8), false, true)
			next_lamp += 30.0
		acc += L
	var wall := _emit(k, "Seawall", 800.0)
	# 0.2.120: and the wall itself in worn concrete (its faces and the back of the fill were plain flat grey)
	var wm := StandardMaterial3D.new()
	wm.vertex_color_use_as_albedo = true
	wm.albedo_texture = load("res://assets/ph/tex/concrete_floor_worn_001/concrete_floor_worn_001_diffuse.jpg")
	wm.normal_enabled = true
	wm.normal_texture = load("res://assets/ph/tex/concrete_floor_worn_001/concrete_floor_worn_001_nor_gl.jpg")
	wm.roughness = 0.92
	wm.cull_mode = BaseMaterial3D.CULL_DISABLED       # (the kit's faces aren't all wound one way)
	wm.uv1_triplanar = true
	wm.uv1_world_triplanar = true
	wm.uv1_scale = Vector3.ONE * 0.33
	wm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	for c in wall.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).mesh.get_surface_count() > 0:
			(c as MeshInstance3D).set_surface_override_material(0, wm)
	if pave.n > 0:
		var am := ArrayMesh.new()
		pave.st.commit(am)
		var pm := StandardMaterial3D.new()
		pm.albedo_texture = load("res://assets/ground/pavers_alb.jpg")
		pm.normal_enabled = true
		pm.normal_texture = load("res://assets/ground/pavers_nrm.jpg")
		pm.roughness = 0.88
		pm.cull_mode = BaseMaterial3D.CULL_DISABLED
		pm.uv1_triplanar = true
		pm.uv1_world_triplanar = true
		pm.uv1_scale = Vector3.ONE * 0.45          # the 2k sheet is ~2.2 m of pavers
		pm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		am.surface_set_material(0, pm)
		var mi := MeshInstance3D.new(); mi.mesh = am; mi.visibility_range_end = 800.0
		wall.add_child(mi)

func _marine_roots() -> Array:
	var out := []
	var path := WorldDef.file("marine.json")
	if not FileAccess.file_exists(path): return out
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(d) != TYPE_DICTIONARY: return out
	for st in d.get("structures", []):
		out.append(Vector3(float(st.a[0]), 0, float(st.a[2])))
	return out

## 0.2.122: the textured material for built-in-code structures (shaders/kit.gdshader)
static var _kit_mat: ShaderMaterial
static func kit_material() -> ShaderMaterial:
	if _kit_mat: return _kit_mat
	_kit_mat = ShaderMaterial.new()
	_kit_mat.shader = load("res://shaders/kit.gdshader")
	var P := "res://assets/ph/tex/"
	_kit_mat.set_shader_parameter("wood_alb", load(P + "wood_floor_deck/wood_floor_deck_diffuse.jpg"))
	_kit_mat.set_shader_parameter("conc_alb", load(P + "concrete_floor_worn_001/concrete_floor_worn_001_diffuse.jpg"))
	_kit_mat.set_shader_parameter("metal_alb", load(P + "rusty_metal_sheet/rusty_metal_sheet_diffuse.jpg"))
	return _kit_mat
