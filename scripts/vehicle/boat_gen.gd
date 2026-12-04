class_name BoatGen
extends RefCounted
## 0.2.85: builds a boat from its design (BoatSpecs): the hull lofted from cross-sections stern to bow (vee, flat,
## round bilge, fin keel, or twin pontoons), deck or open with a floor and seats, cabins with windows, the helm
## (a console and wheel, or a tiller on the outboard), rails, the motors (outboards from a 2 hp to twin 250s, or the
## inboards' sterndrive legs and an engine hatch), masts and sails, fenders and a towing bitt on the tug.
## Local frame: origin on the keel amidships, +z the bow, y up. Returns the visual and what the physics needs.

const ST := 26          # stations stern to bow

static var _mats := {}

static func mat(key: String, col: Color, metal := 0.0, rough := 0.6, cull := false) -> StandardMaterial3D:
	var k := "%s_%s_%.2f_%.2f_%s" % [key, col.to_html(), metal, rough, cull]
	if _mats.has(k): return _mats[k]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.metallic = metal
	m.roughness = rough
	m.vertex_color_use_as_albedo = key == "vc"
	if cull: m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats[k] = m
	return m

## half-beam, keel height, gunwale height at t (-1 transom .. 1 bow)
static func section(h: Dictionary, t: float) -> Vector3:
	var L: float = h.L; var B: float = h.B; var D: float = h.D
	var form: String = h.form
	var bow0 := 0.25
	var transom := 0.92
	match form:
		"flat": bow0 = 0.5; transom = 0.97
		"round": bow0 = 0.15; transom = 0.8
		"keel": bow0 = 0.05; transom = 0.7
		"pontoon": bow0 = 0.7; transom = 1.0
	var b := B * 0.5
	if t > bow0:
		var u := (t - bow0) / (1.0 - bow0)
		match form:
			"flat": b *= 1.0 - 0.38 * u * u
			"pontoon": b *= 1.0
			_: b *= maxf(0.0, 1.0 - pow(u, 1.7)) * (1.0 - 0.04 * u)
	elif t < -0.55:
		b *= lerpf(transom, 1.0, (t + 1.0) / 0.45)
	var rock := 0.0
	var tb := 0.25 if form != "flat" else 0.35
	if t > tb: rock = pow((t - tb) / (1.0 - tb), 2.0) * D * (0.75 if form == "flat" else 0.6)
	if form == "keel" or form == "round": rock = maxf(rock, pow(maxf(0.0, -t - 0.6) / 0.4, 2.0) * D * 0.25)
	var sheer := D + 0.12 * D * maxf(0.0, t) * maxf(0.0, t)
	if form == "round": sheer += 0.18 * D * maxf(0.0, t) * maxf(0.0, t)
	return Vector3(b, rock, sheer)

## one side's profile at a station, keel to gunwale (x >= 0)
static func profile(h: Dictionary, s: Vector3) -> PackedVector2Array:
	var b := s.x; var ky := s.y; var sy := s.z
	var p := PackedVector2Array()
	match str(h.form):
		"vee":
			var dr := tan(deg_to_rad(float(h.get("dead", 14.0))))
			var cy := minf(ky + b * 0.9 * dr, sy - 0.05)
			p.append(Vector2(0, ky)); p.append(Vector2(b * 0.45, ky + b * 0.45 * dr)); p.append(Vector2(b * 0.9, cy))
			p.append(Vector2(b * 0.96, cy + 0.03)); p.append(Vector2(b, lerpf(cy, sy, 0.5))); p.append(Vector2(b * 1.02, sy))
		"flat":
			p.append(Vector2(0, ky)); p.append(Vector2(b * 0.94, ky)); p.append(Vector2(b * 0.99, ky + 0.06)); p.append(Vector2(b * 1.04, sy))
		_:
			var bil := minf(sy - ky, b) * 0.85
			p.append(Vector2(0, ky))
			for k in 6:
				var a := float(k + 1) / 6.0 * PI * 0.5
				p.append(Vector2(b - bil + sin(a) * bil, ky + bil - cos(a) * bil))
			p.append(Vector2(b * 1.02, sy))
	return p

## 0.2.106: a downloaded model for this hull (BoatSpecs.MODELS): turned bow to +Z, scaled to the hull's length,
## centred, its bottom on the keel (y 0, or the keel's foot on a yacht). null if there's none.
static func model(hull_key: String) -> Node3D:
	if not BoatSpecs.MODELS.has(hull_key): return null
	var p := "res://assets/boats/%s.glb" % hull_key
	if not ResourceLoader.exists(p): return null
	var h: Dictionary = BoatSpecs.HULLS[hull_key]
	var md: Dictionary = BoatSpecs.MODELS[hull_key]
	var raw: Node3D = (load(p) as PackedScene).instantiate()
	var holder := Node3D.new()
	holder.name = "Model"
	holder.add_child(raw)
	var bb := _bounds(raw)
	var yaw := deg_to_rad(float(md.get("yaw", 0.0)))
	if bb.size.x > bb.size.z: yaw += PI * 0.5
	var b := Basis(Vector3.UP, yaw)
	var len_ := maxf(bb.size.x, bb.size.z)
	var k: float = float(h.L) / maxf(len_, 0.001)
	raw.transform = Transform3D(b.scaled(Vector3.ONE * k), Vector3.ZERO)
	var bb2 := _bounds(holder)
	var foot := -float(h.get("keel", 0.0)) if str(h.form) == "keel" else 0.0
	raw.position = Vector3(-bb2.get_center().x, foot - bb2.position.y + float(md.get("dy", 0.0)), -bb2.get_center().z)
	for mi in raw.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# (0.2.108: a boat model's drawn to 900 m (a superyacht's seen further); its parts are many draw calls)
	var vis := 1400.0 if hull_key == "superyacht" else 900.0
	for mi in holder.find_children("*", "GeometryInstance3D", true, false):
		(mi as GeometryInstance3D).visibility_range_end = vis
	return holder

static func _bounds(n: Node3D) -> AABB:
	var out := AABB(); var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null: continue
		var xf := n.global_transform.affine_inverse() * m.global_transform if n.is_inside_tree() else _rel(n, m)
		var bb := xf * m.mesh.get_aabb()
		out = bb if first else out.merge(bb)
		first = false
	return out

static func _rel(root: Node3D, n: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var c: Node = n
	while c != null and c != root:
		if c is Node3D: xf = (c as Node3D).transform * xf
		c = c.get_parent()
	return xf

static func build(d: Dictionary) -> Dictionary:
	var h: Dictionary = BoatSpecs.HULLS[d.hull]
	var mo: Dictionary = BoatSpecs.MOTORS[d.motor]
	var L: float = h.L; var B: float = h.B; var D: float = h.D
	var rng := RandomNumberGenerator.new()
	rng.seed = int(d.get("seed", 1))
	var root := Node3D.new()
	root.name = "Look"
	var out := {"node": root, "hull_pts": PackedVector3Array(), "boxes": [], "buoy": [], "motor_pts": [], "seat": Vector3.ZERO,
		"bow_eye": Vector3(0, D * 0.6, L * 0.5), "deck_y": D, "sail": null}
	var hull_col: Color = h.col
	if not h.has("alu") and rng.randf() < 0.35 and d.hull in ["fishing", "yacht_s", "yacht_l", "houseboat"]:
		hull_col = [Color(0.15, 0.25, 0.45), Color(0.6, 0.12, 0.1), Color(0.9, 0.88, 0.8), Color(0.2, 0.35, 0.3)][rng.randi() % 4]
	var alu: bool = h.get("alu", false)
	var bottom_col: Color = hull_col if alu else ([Color(0.5, 0.1, 0.08), Color(0.08, 0.1, 0.18), Color(0.12, 0.12, 0.12)][rng.randi() % 3])
	var wl: float = float(h.d0) + 0.06
	if str(h.form) == "pontoon":
		_pontoons(root, h, out, hull_col)
	else:
		_hull(root, h, out, hull_col, bottom_col, wl, alu)
	var deck_col := Color(0.62, 0.5, 0.36) if not alu else Color(0.6, 0.62, 0.62)
	var trim := Color(0.92, 0.92, 0.9)
	var glass := mat("glass", Color(0.08, 0.12, 0.14), 0.3, 0.08)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var gl := SurfaceTool.new()
	gl.begin(Mesh.PRIMITIVE_TRIANGLES)
	var helm := Vector3(0, D, 0)
	match str(h.get("gen", d.hull)):
		"tinny", "punt":
			# floor and seats (thwarts), and a console if it's steered from one
			var fy := 0.12 + (0.0 if d.hull == "punt" else 0.06)
			_box(st, Vector3(0, fy, -0.1 * L), Vector3(B * 0.72, 0.03, L * 0.72), Color(0.55, 0.57, 0.57))
			for zf in ([-0.36, 0.05, 0.3] if d.hull == "tinny" else [-0.35, 0.0, 0.28]):
				_box(st, Vector3(0, D * 0.62, zf * L), Vector3(B * 0.92, 0.04, 0.26), Color(0.62, 0.64, 0.64))
			if d.steer == "cabin":
				_box(st, Vector3(0.25 * B * 0.5, D * 0.55, -0.05 * L), Vector3(0.5, 0.9, 0.42), Color(0.85, 0.85, 0.82))
				helm = Vector3(0.25 * B * 0.5, D * 0.62, -0.18 * L)
				_wheel(root, Vector3(0.25 * B * 0.5, D * 0.98, -0.05 * L - 0.22), 0.16)
				_box(gl, Vector3(0.25 * B * 0.5, D * 1.12, -0.05 * L + 0.12), Vector3(0.5, 0.25, 0.03), Color.WHITE)
			else:
				helm = Vector3(0.25, D * 0.62, -0.42 * L)
			out.seat = helm + Vector3(0, 0.25, 0)
			out.boxes.append([Vector3(0, fy, -0.1 * L), Vector3(B * 0.7, 0.05, L * 0.72)])
		"houseboat":
			var dy: float = out.deck_y
			_box(st, Vector3(0, dy + 0.02, 0), Vector3(B, 0.08, L), deck_col)
			var cz0 := -L * 0.28; var cz1 := L * 0.3
			var ch := 2.25
			_cabin(st, gl, Vector3(0, dy + 0.06, (cz0 + cz1) * 0.5), Vector3(B * 0.86, ch, cz1 - cz0), hull_col, trim, 3)
			_box(st, Vector3(0, dy + ch + 0.12, (cz0 + cz1) * 0.5 + 0.3), Vector3(B * 0.94, 0.1, cz1 - cz0 + 1.8), Color(0.85, 0.85, 0.82))
			_rails(root, out, Vector3(0, dy + ch + 0.17, (cz0 + cz1) * 0.5 + 0.3), B * 0.92, cz1 - cz0 + 1.7)
			_rails(root, out, Vector3(0, dy + 0.06, L * 0.42), B * 0.96, L * 0.14, true)
			helm = Vector3(0, dy + 0.1, cz1 - 1.0)
			out.seat = helm + Vector3(0, 0.45, 0)
			out.boxes.append([Vector3(0, dy + 0.06 + ch * 0.5, (cz0 + cz1) * 0.5), Vector3(B * 0.86, ch, cz1 - cz0)])
		"fishing":
			var dy: float = out.deck_y
			_deck(st, h, dy, deck_col, -0.95, 0.98)
			# cabin forward, cockpit aft, a flybridge over the cabin
			var cz0 := -L * 0.12; var cz1 := L * 0.3
			_cabin(st, gl, Vector3(0, dy, (cz0 + cz1) * 0.5), Vector3(B * 0.8, 1.85, cz1 - cz0), hull_col, trim, 2, true)
			_box(st, Vector3(0, dy + 1.95, (cz0 + cz1) * 0.5 - 0.6), Vector3(B * 0.82, 0.12, cz1 - cz0 + 1.6), hull_col)
			_box(st, Vector3(0, dy + 2.35, cz0 + 0.6), Vector3(1.2, 0.75, 0.6), Color(0.9, 0.9, 0.88))
			_wheel(root, Vector3(0, dy + 2.75, cz0 + 0.25), 0.22)
			_rails(root, out, Vector3(0, dy + 2.01, (cz0 + cz1) * 0.5 - 0.6), B * 0.8, cz1 - cz0 + 1.5)
			# game chair and rod holders in the cockpit
			_box(st, Vector3(0, dy + 0.45, -L * 0.33), Vector3(0.6, 0.9, 0.6), Color(0.9, 0.9, 0.85))
			for xs in [-1.0, 1.0]:
				for zz in [-0.4, -0.3]:
					_box(st, Vector3(xs * B * 0.42, dy + 0.55, zz * L), Vector3(0.06, 0.5, 0.06), Color(0.75, 0.76, 0.78))
			_rails(root, out, Vector3(0, dy + 0.02, L * 0.38), B * 0.6, L * 0.2, true)
			helm = Vector3(0, dy + 2.07, cz0 + 0.0)
			out.seat = helm + Vector3(0, 0.5, -0.2)
			out.boxes.append([Vector3(0, dy + 0.93, (cz0 + cz1) * 0.5), Vector3(B * 0.8, 1.85, cz1 - cz0)])
		"yacht_s", "yacht_l":
			var dy: float = out.deck_y
			_deck(st, h, dy, Color(0.86, 0.84, 0.78), -0.95, 0.99)
			var cz0 := -L * 0.08; var cz1 := L * 0.22
			_cabin(st, gl, Vector3(0, dy, (cz0 + cz1) * 0.5), Vector3(B * 0.62, 0.55 if d.hull == "yacht_s" else 0.75, cz1 - cz0), Color(0.95, 0.95, 0.94), trim, 2)
			_keelfin(st, h, bottom_col)
			# mast, boom, sail (furled until it's up)
			var mh: float = h.mast
			var mz := L * 0.16
			_cyl(root, Vector3(0, dy + mh * 0.5, mz), 0.06 if d.hull == "yacht_s" else 0.09, mh, Color(0.8, 0.82, 0.84), 0.8)
			var bl := L * 0.42
			var boom := _cyl(root, Vector3(0, dy + 1.0, mz - bl * 0.5), 0.05, bl, Color(0.8, 0.82, 0.84), 0.8)
			boom.rotation.x = PI * 0.5
			out.sail = _sail(root, Vector3(0, dy + 1.05, mz), mh * 0.92, bl)
			out.sail_furl = _cyl(root, Vector3(0, dy + 1.14, mz - bl * 0.5), 0.12, bl * 0.95, Color(0.12, 0.25, 0.45), 0.0)
			out.sail_furl.rotation.x = PI * 0.5
			_rails(root, out, Vector3(0, dy + 0.02, 0), B * 0.9, L * 0.82)
			if d.steer == "cabin":
				_wheel(root, Vector3(0, dy + 0.95, -L * 0.36), 0.38 if d.hull == "yacht_l" else 0.25, true)
				helm = Vector3(0, dy, -L * 0.4)
			else:
				helm = Vector3(0.3, dy, -L * 0.42)
				_box(st, Vector3(0, dy + 0.55, -L * 0.45), Vector3(0.06, 0.06, 1.0), Color(0.55, 0.38, 0.22))
			out.seat = helm + Vector3(0, 0.45, 0)
			out.boxes.append([Vector3(0, dy + 0.35, (cz0 + cz1) * 0.5), Vector3(B * 0.62, 0.7, cz1 - cz0)])
		"ferry":
			var dy: float = out.deck_y
			_deck(st, h, dy, Color(0.55, 0.55, 0.55), -0.97, 0.96)
			var cz0 := -L * 0.36; var cz1 := L * 0.3
			_cabin(st, gl, Vector3(0, dy, (cz0 + cz1) * 0.5), Vector3(B * 0.88, 2.4, cz1 - cz0), Color(0.95, 0.95, 0.93), Color(0.1, 0.35, 0.55), 8)
			_cabin(st, gl, Vector3(0, dy + 2.45, (cz0 + cz1) * 0.5 - 1.5), Vector3(B * 0.7, 2.2, (cz1 - cz0) * 0.6), Color(0.95, 0.95, 0.93), Color(0.1, 0.35, 0.55), 5)
			_box(st, Vector3(0, dy + 4.7, cz1 - 2.0), Vector3(B * 0.5, 1.9, 2.4), Color(0.95, 0.95, 0.93))
			_box(gl, Vector3(0, dy + 5.0, cz1 - 0.78), Vector3(B * 0.48, 0.9, 0.05), Color.WHITE)
			_rails(root, out, Vector3(0, dy + 2.45, (cz0 + cz1) * 0.5), B * 0.88, cz1 - cz0)
			_box(st, Vector3(0, dy + 6.0, cz1 - 2.6), Vector3(0.35, 0.8, 0.35), Color(0.9, 0.75, 0.1))
			helm = Vector3(0, dy + 3.75, cz1 - 1.6)
			out.seat = helm + Vector3(0, 0.6, 0)
			out.boxes.append([Vector3(0, dy + 1.2, (cz0 + cz1) * 0.5), Vector3(B * 0.88, 2.4, cz1 - cz0)])
			out.boxes.append([Vector3(0, dy + 3.55, (cz0 + cz1) * 0.5 - 1.5), Vector3(B * 0.7, 2.2, (cz1 - cz0) * 0.6)])
		"tug":
			var dy: float = out.deck_y
			_deck(st, h, dy, Color(0.35, 0.33, 0.3), -0.97, 0.97)
			var cz0 := -L * 0.05; var cz1 := L * 0.25
			_cabin(st, gl, Vector3(0, dy, (cz0 + cz1) * 0.5), Vector3(B * 0.7, 2.3, cz1 - cz0), Color(0.92, 0.92, 0.9), Color(0.2, 0.2, 0.2), 3)
			_cabin(st, gl, Vector3(0, dy + 2.35, (cz0 + cz1) * 0.5 + 0.4), Vector3(B * 0.55, 2.0, (cz1 - cz0) * 0.7), Color(0.92, 0.92, 0.9), Color(0.2, 0.2, 0.2), 4, true)
			_box(st, Vector3(0, dy + 5.2, (cz0 + cz1) * 0.5 - 0.6), Vector3(0.9, 1.6, 0.9), Color(0.8, 0.2, 0.12))
			# towing bitt aft, fenders all round (tyres hung on the sides, a fat bow fender)
			_box(st, Vector3(0, dy + 0.5, -L * 0.3), Vector3(0.9, 1.0, 0.5), Color(0.15, 0.15, 0.15))
			for i in 9:
				var tz := -L * 0.42 + i * L * 0.105
				var sx := section(h, tz / (L * 0.5)).x
				for side in [-1.0, 1.0]:
					var f := _cyl(root, Vector3(side * (sx + 0.15), dy * 0.72, tz), 0.42, 0.32, Color(0.06, 0.06, 0.06), 0.0)
					f.rotation.z = PI * 0.5
			var bf := _cyl(root, Vector3(0, dy * 0.75, L * 0.5 + 0.1), 0.55, B * 0.4, Color(0.05, 0.05, 0.05), 0.0)
			bf.rotation.z = PI * 0.5
			_rails(root, out, Vector3(0, dy + 0.02, -L * 0.25), B * 0.9, L * 0.4)
			helm = Vector3(0, dy + 2.4, (cz0 + cz1) * 0.5 + 0.6)
			out.seat = helm + Vector3(0, 0.6, 0)
			out.boxes.append([Vector3(0, dy + 1.15, (cz0 + cz1) * 0.5), Vector3(B * 0.7, 2.3, cz1 - cz0)])
	if d.steer == "cabin" and not d.hull in ["tinny", "punt"] and not d.hull.begins_with("yacht"):
		_wheel(root, helm + Vector3(0, 1.05, 0.45), 0.25)
	out.helm = helm
	# the motors
	_motors(root, st, h, d, mo, out, wl)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat("vc", Color.WHITE, 0.0, 0.55)
	root.add_child(mi)
	var gm := gl.commit()
	if gm.get_surface_count() > 0:
		var gmi := MeshInstance3D.new()
		gmi.mesh = gm
		gmi.material_override = glass
		root.add_child(gmi)
	# where it floats from: points over the bottom
	_buoy(h, out)
	return out

# ------------------------------------------------------------------ the hull
static func _hull(root: Node3D, h: Dictionary, out: Dictionary, col: Color, bottom: Color, wl: float, alu: bool) -> void:
	var L: float = h.L
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array = []
	for i in ST + 1:
		var t := -1.0 + 2.0 * float(i) / ST
		var s := section(h, t)
		rows.append([t, profile(h, s), s])
	var pts: PackedVector3Array = out.hull_pts
	for side: float in [1.0, -1.0]:
		for i in ST:
			var a: PackedVector2Array = rows[i][1]; var b: PackedVector2Array = rows[i + 1][1]
			var za: float = rows[i][0] * L * 0.5; var zb: float = rows[i + 1][0] * L * 0.5
			for j in a.size() - 1:
				var q := [Vector3(side * a[j].x, a[j].y, za), Vector3(side * b[j].x, b[j].y, zb), Vector3(side * b[j + 1].x, b[j + 1].y, zb), Vector3(side * a[j + 1].x, a[j + 1].y, za)]
				_quad(st, q, col, bottom, wl, side < 0.0)
	for r in rows:
		var p: PackedVector2Array = r[1]
		for v in p:
			pts.append(Vector3(v.x, v.y, float(r[0]) * L * 0.5)); pts.append(Vector3(-v.x, v.y, float(r[0]) * L * 0.5))
	out.hull_pts = pts
	# the transom: a fan across the stern section
	var tp: PackedVector2Array = rows[0][1]
	var zt := -L * 0.5
	var c := Vector3(0, (tp[0].y + tp[tp.size() - 1].y) * 0.5, zt)
	for j in tp.size() - 1:
		for side: float in [1.0, -1.0]:
			var a := Vector3(side * tp[j].x, tp[j].y, zt); var b := Vector3(side * tp[j + 1].x, tp[j + 1].y, zt)
			var cc: Color = bottom if (a.y + b.y) * 0.5 < wl else col
			for v in ([c, a, b] if side > 0 else [c, b, a]):
				st.set_color(cc); st.set_normal(Vector3(0, 0, -1)); st.add_vertex(v)
	var top := Vector3(0, tp[tp.size() - 1].y, zt)
	for side: float in [1.0, -1.0]:
		var a := Vector3(side * tp[tp.size() - 1].x, tp[tp.size() - 1].y, zt)
		for v in ([c, a, top] if side > 0 else [c, top, a]):
			st.set_color(col); st.set_normal(Vector3(0, 0, -1)); st.add_vertex(v)
	# the gunwale: a rubbing strip along the sheer
	var gw := Color(0.9, 0.9, 0.9) if not alu else Color(0.55, 0.57, 0.58)
	for side: float in [1.0, -1.0]:
		for i in ST:
			var a: Vector3 = rows[i][2]; var b: Vector3 = rows[i + 1][2]
			var pa := Vector3(side * a.x * 1.03, a.z, float(rows[i][0]) * L * 0.5)
			var pb := Vector3(side * b.x * 1.03, b.z, float(rows[i + 1][0]) * L * 0.5)
			_quad(st, [pa + Vector3(0, -0.05, 0), pb + Vector3(0, -0.05, 0), pb + Vector3(0, 0.03, 0), pa + Vector3(0, 0.03, 0)], gw, gw, -99.0, side < 0.0)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat("vc", Color.WHITE, 0.75 if alu else 0.0, 0.42 if alu else 0.35, true)
	mi.name = "Hull"
	root.add_child(mi)
	out.deck_y = section(h, 0.0).z - 0.02

static func _quad(st: SurfaceTool, q: Array, col: Color, bottom: Color, wl: float, flip: bool) -> void:
	var n: Vector3 = (q[1] - q[0]).cross(q[3] - q[0])
	if n.length_squared() < 1e-10: n = (q[2] - q[1]).cross(q[3] - q[2])
	n = n.normalized() * (-1.0 if flip else 1.0)
	var order := [0, 1, 2, 0, 2, 3] if not flip else [0, 2, 1, 0, 3, 2]
	for k in order:
		var v: Vector3 = q[k]
		st.set_color(bottom if v.y < wl else col)
		st.set_normal(n)
		st.add_vertex(v)

static func _deck(st: SurfaceTool, h: Dictionary, dy: float, col: Color, t0: float, t1: float) -> void:
	var L: float = h.L
	for i in ST:
		var ta := lerpf(t0, t1, float(i) / ST); var tb := lerpf(t0, t1, float(i + 1) / ST)
		var a := section(h, ta); var b := section(h, tb)
		var ya := minf(a.z, dy + (a.z - h.D) * 0.6); var yb := minf(b.z, dy + (b.z - h.D) * 0.6)
		var q := [Vector3(-a.x, ya, ta * L * 0.5), Vector3(-b.x, yb, tb * L * 0.5), Vector3(b.x, yb, tb * L * 0.5), Vector3(a.x, ya, ta * L * 0.5)]
		# (0.2.97: this way round: the other faced down and the deck vanished from above, bug "boats have no floors")
		for k in [0, 2, 1, 0, 3, 2]:
			st.set_color(col); st.set_normal(Vector3.UP); st.add_vertex(q[k])

static func _keelfin(st: SurfaceTool, h: Dictionary, col: Color) -> void:
	var L: float = h.L
	var kd: float = h.get("keel", 1.0)
	_box(st, Vector3(0, -kd * 0.5, L * 0.04), Vector3(0.12, kd, L * 0.16), col)
	_box(st, Vector3(0, -kd + 0.12, L * 0.03), Vector3(0.36, 0.26, L * 0.2), Color(0.2, 0.2, 0.22))     # the bulb
	_box(st, Vector3(0, -kd * 0.35, -L * 0.44), Vector3(0.06, kd * 0.7, L * 0.08), col)             # the rudder

static func _pontoons(root: Node3D, h: Dictionary, out: Dictionary, col: Color) -> void:
	var L: float = h.L; var B: float = h.B
	var r := 0.42
	for side: float in [-1.0, 1.0]:
		var c := _cyl(root, Vector3(side * (B * 0.5 - r), r, 0), r, L * 0.92, Color(0.75, 0.77, 0.78), 0.7)
		c.rotation.x = PI * 0.5
		var nose := MeshInstance3D.new()
		var sm := SphereMesh.new(); sm.radius = r; sm.height = r * 2.0
		nose.mesh = sm
		nose.scale = Vector3(1, 1, 2.2)
		nose.position = Vector3(side * (B * 0.5 - r), r + 0.08, L * 0.46)
		nose.material_override = mat("pt", Color(0.75, 0.77, 0.78), 0.7, 0.35)
		root.add_child(nose)
		var pts: PackedVector3Array = out.hull_pts
		for zz in [-L * 0.46, L * 0.5]:
			for a in 8:
				var an := float(a) / 8.0 * TAU
				pts.append(Vector3(side * (B * 0.5 - r) + cos(an) * r, r + sin(an) * r, zz))
		out.hull_pts = pts
	var pts2: PackedVector3Array = out.hull_pts
	for zz in [-L * 0.48, L * 0.48]:
		for xx in [-B * 0.5, B * 0.5]:
			pts2.append(Vector3(xx, 1.05, zz))
	out.hull_pts = pts2
	out.deck_y = 1.0

# ------------------------------------------------------------------ fittings
static func _box(st: SurfaceTool, c: Vector3, s: Vector3, col: Color) -> void:
	var h := s * 0.5
	var faces := [
		[Vector3(0, 1, 0), [Vector3(-h.x, h.y, -h.z), Vector3(-h.x, h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(h.x, h.y, -h.z)]],
		[Vector3(0, -1, 0), [Vector3(-h.x, -h.y, h.z), Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, -h.y, h.z)]],
		[Vector3(1, 0, 0), [Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(h.x, h.y, h.z), Vector3(h.x, -h.y, h.z)]],
		[Vector3(-1, 0, 0), [Vector3(-h.x, -h.y, h.z), Vector3(-h.x, h.y, h.z), Vector3(-h.x, h.y, -h.z), Vector3(-h.x, -h.y, -h.z)]],
		[Vector3(0, 0, 1), [Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z), Vector3(-h.x, -h.y, h.z)]],
		[Vector3(0, 0, -1), [Vector3(-h.x, -h.y, -h.z), Vector3(-h.x, h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(h.x, -h.y, -h.z)]],
	]
	for f in faces:
		var q: Array = f[1]
		for k in [0, 1, 2, 0, 2, 3]:
			st.set_color(col); st.set_normal(f[0]); st.add_vertex(c + (q[k] as Vector3))

## a cabin: walls, a roof, a strip of windows down each side and across the front (raked if `rake`)
static func _cabin(st: SurfaceTool, gl: SurfaceTool, base: Vector3, size: Vector3, col: Color, trim: Color, n_win: int, rake := false) -> void:
	_box(st, base + Vector3(0, size.y * 0.5, 0), size, col)
	_box(st, base + Vector3(0, size.y + 0.04, 0), Vector3(size.x + 0.12, 0.08, size.z + 0.12), trim)
	var wy := base.y + size.y * 0.62
	var wh := size.y * 0.36
	var seg := size.z / float(n_win)
	for side: float in [-1.0, 1.0]:
		for i in n_win:
			var zc := base.z - size.z * 0.5 + (i + 0.5) * seg
			_box(gl, Vector3(base.x + side * (size.x * 0.5 + 0.01), wy, zc), Vector3(0.02, wh, seg * 0.8), Color.WHITE)
	_box(gl, Vector3(base.x, wy, base.z + size.z * 0.5 + 0.01), Vector3(size.x * 0.86, wh * (1.2 if rake else 1.0), 0.02), Color.WHITE)
	_box(gl, Vector3(base.x, wy, base.z - size.z * 0.5 - 0.01), Vector3(size.x * 0.5, wh, 0.02), Color.WHITE)

static func _rails(root: Node3D, out: Dictionary, c: Vector3, w: float, l: float, front_only := false) -> void:
	var col := Color(0.82, 0.84, 0.86)
	var hgt := 0.75
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corners := [Vector3(-w * 0.5, 0, -l * 0.5), Vector3(-w * 0.5, 0, l * 0.5), Vector3(w * 0.5, 0, l * 0.5), Vector3(w * 0.5, 0, -l * 0.5)]
	var sides := [[0, 1], [1, 2], [2, 3]] if not front_only else [[1, 2]]
	if not front_only and l > 6.0: sides = [[0, 1], [2, 3]]
	for sd in sides:
		var a: Vector3 = c + corners[sd[0]]; var b: Vector3 = c + corners[sd[1]]
		var n := maxi(1, int(a.distance_to(b) / 1.4))
		for k in n + 1:
			var p := a.lerp(b, float(k) / n)
			_box(st, p + Vector3(0, hgt * 0.5, 0), Vector3(0.035, hgt, 0.035), col)
		var mid := (a + b) * 0.5
		var dir := b - a
		var ln := dir.length()
		var sz := Vector3(0.04, 0.04, ln) if absf(dir.z) > absf(dir.x) else Vector3(ln, 0.04, 0.04)
		_box(st, mid + Vector3(0, hgt, 0), sz, col)
		_box(st, mid + Vector3(0, hgt * 0.5, 0), sz * Vector3(1, 0.6, 1), col)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat("vc", Color.WHITE, 0.8, 0.3)
	root.add_child(mi)

static func _cyl(root: Node3D, c: Vector3, r: float, hgt: float, col: Color, metal: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r; cm.bottom_radius = r; cm.height = hgt
	cm.radial_segments = 14; cm.rings = 1
	mi.mesh = cm
	mi.position = c
	mi.material_override = mat("c", col, metal, 0.4)
	root.add_child(mi)
	return mi

static func _wheel(root: Node3D, c: Vector3, r: float, upright := false) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = r * 0.85; tm.outer_radius = r
	tm.rings = 16; tm.ring_segments = 6
	mi.mesh = tm
	mi.position = c
	mi.rotation.x = PI * 0.5 if upright else PI * 0.32
	mi.material_override = mat("w", Color(0.1, 0.1, 0.1), 0.2, 0.5)
	mi.name = "Wheel"
	root.add_child(mi)

static func _sail(root: Node3D, foot: Vector3, hgt: float, boom: float) -> Node3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := Vector3.ZERO; var b := Vector3(0, hgt, 0); var c := Vector3(0, 0.1, -boom * 0.95)
	for v in [a, b, c]:
		st.set_normal(Vector3.RIGHT); st.add_vertex(v)
	# and the jib forward
	var d := Vector3(0, hgt * 0.85, 0); var e := Vector3(0, -0.6, boom * 0.85); var f := Vector3(0, -0.6, 0.05)
	for v in [d, e, f]:
		st.set_normal(Vector3.RIGHT); st.add_vertex(v)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat("sail", Color(0.97, 0.96, 0.92), 0.0, 0.9, true)
	mi.position = foot
	mi.visible = false
	mi.name = "Sail"
	root.add_child(mi)
	return mi

# ------------------------------------------------------------------ motors
static func _motors(root: Node3D, st: SurfaceTool, h: Dictionary, d: Dictionary, mo: Dictionary, out: Dictionary, wl: float) -> void:
	var L: float = h.L
	var n: int = mo.n
	var tr := section(h, -1.0)
	var zt := -L * 0.5
	var pts: Array = []
	if bool(mo.out):
		var sz: float = mo.size
		var cols := [Color(0.12, 0.12, 0.13), Color(0.75, 0.77, 0.8), Color(0.92, 0.92, 0.9)]
		var cc: Color = cols[int(d.get("seed", 0)) % 3]
		for k in n:
			var x := 0.0 if n == 1 else (-0.45 if k == 0 else 0.45) * maxf(1.0, sz)
			var top := tr.z + 0.1
			if str(h.form) == "pontoon": top = 1.0
			var m := Node3D.new()
			m.name = "Outboard%d" % k
			m.position = Vector3(x, top, zt - 0.12 * sz)
			root.add_child(m)
			var cow := MeshInstance3D.new()
			var sm := SphereMesh.new(); sm.radius = 0.5; sm.height = 1.0
			cow.mesh = sm
			cow.scale = Vector3(0.36, 0.5, 0.6) * sz
			cow.position = Vector3(0, 0.22 * sz, -0.08 * sz)
			cow.material_override = mat("cow", cc, 0.3, 0.3)
			m.add_child(cow)
			var leg_len := top + 0.25 - 0.05
			var leg := MeshInstance3D.new()
			var bm := BoxMesh.new(); bm.size = Vector3(0.09 * sz + 0.03, leg_len, 0.2 * sz + 0.05)
			leg.mesh = bm
			leg.position = Vector3(0, -leg_len * 0.5, -0.04)
			leg.material_override = mat("leg", Color(0.15, 0.15, 0.16), 0.4, 0.5)
			m.add_child(leg)
			var prop := MeshInstance3D.new()
			var pm := CylinderMesh.new(); pm.top_radius = 0.12 * sz + 0.04; pm.bottom_radius = pm.top_radius; pm.height = 0.04
			prop.mesh = pm
			prop.rotation.x = PI * 0.5
			prop.position = Vector3(0, -leg_len + 0.12, -0.18)
			prop.material_override = mat("prop", Color(0.6, 0.6, 0.62), 0.9, 0.25)
			prop.name = "Prop"
			m.add_child(prop)
			if d.steer == "tiller":
				var til := MeshInstance3D.new()
				var tb := BoxMesh.new(); tb.size = Vector3(0.05, 0.05, 0.55 * sz + 0.2)
				til.mesh = tb
				til.position = Vector3(0, 0.12 * sz, 0.3 * sz + 0.1)
				til.material_override = mat("til", Color(0.1, 0.1, 0.1), 0.2, 0.5)
				m.add_child(til)
			pts.append([m, Vector3(x, -leg_len + top + 0.12, zt - 0.2)])
	else:
		# inboards: an engine hatch on deck, sterndrive legs (or shafts and rudders on the big ones) under the stern
		var big: bool = float(h.L) > 13.0
		var dy: float = out.deck_y
		_box(st, Vector3(0, dy + 0.12, -L * 0.38), Vector3(minf(1.6, float(h.B) * 0.5), 0.24, minf(1.8, L * 0.16)), Color(0.85, 0.85, 0.82))
		for k in n:
			var x := 0.0 if n == 1 else (-0.55 if k == 0 else 0.55) * (2.2 if big else 1.0)
			var m := Node3D.new()
			m.name = "Drive%d" % k
			m.position = Vector3(x, 0.15, zt + (2.0 if big else -0.1))
			root.add_child(m)
			var leg := MeshInstance3D.new()
			var bm := BoxMesh.new(); bm.size = Vector3(0.14, 0.55, 0.35) * (1.6 if big else 1.0)
			leg.mesh = bm
			leg.position = Vector3(0, -0.2, 0)
			leg.material_override = mat("leg", Color(0.15, 0.15, 0.16), 0.4, 0.5)
			m.add_child(leg)
			var prop := MeshInstance3D.new()
			var pm := CylinderMesh.new(); pm.top_radius = 0.22 * (2.2 if big else 1.0); pm.bottom_radius = pm.top_radius; pm.height = 0.05
			prop.mesh = pm
			prop.rotation.x = PI * 0.5
			prop.position = Vector3(0, -0.35 * (1.6 if big else 1.0), -0.25)
			prop.material_override = mat("prop", Color(0.75, 0.6, 0.3), 0.9, 0.25)
			prop.name = "Prop"
			m.add_child(prop)
			pts.append([m, Vector3(x, 0.0, zt + (2.0 if big else -0.2))])
	out.motor_pts = pts

# ------------------------------------------------------------------ floating
static func _buoy(h: Dictionary, out: Dictionary) -> void:
	var L: float = h.L; var B: float = h.B
	var pts: Array = []
	if str(h.form) == "pontoon":
		for side in [-1.0, 1.0]:
			for k in 5:
				var z := lerpf(-0.42, 0.42, k / 4.0) * L
				pts.append(Vector3(side * (B * 0.5 - 0.42), 0.0, z))
	else:
		for k in 6:
			var t := lerpf(-0.9, 0.75, k / 5.0)
			var s := section(h, t)
			for fx in [-0.88, -0.45, 0.0, 0.45, 0.88]:
				var p := profile(h, s)
				# the bottom's height at that x (between profile points)
				var x := absf(fx) * s.x
				var y := s.y
				for j in p.size() - 1:
					if x >= p[j].x and x <= p[j + 1].x:
						y = lerpf(p[j].y, p[j + 1].y, (x - p[j].x) / maxf(p[j + 1].x - p[j].x, 0.001))
						break
				pts.append(Vector3(fx * s.x, y, t * L * 0.5))
	out.buoy = pts
