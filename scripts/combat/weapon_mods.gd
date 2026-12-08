class_name WeaponMods
extends RefCounted
## 0.2.135: weapon mods, done at the weapon bench (Dead Island style). A melee weapon takes one of each kind:
##   edge     barbed wire wound round the head (it tears: they bleed), or nails driven through it (wood only)
##   element  a shock pack (a power-tool battery wired to copper round the head: every hit locks them up) or a fuel
##            rag (rag wired on, soaked in petrol, lit: it burns them, a third of the time they catch)
## The element runs down: a battery's good for 30 hits, a rag for 24; Recharge at the bench puts in a new one.
## Kept on the weapon itself (the stack's data.mods: {"edge", "elem", "charge"}), so it goes where the weapon goes.
## What they look like on the weapon is built here too (decorate): the wire's a coil with barbs, the nails stick
## out, the battery sits on the handle with its leads up to the copper, the rag's wound round and burning.

const MODS := {
	"wire": {"name": "Barbed wire", "slot": "edge", "needs": {"barbed_wire": 1, "tape": 1}, "tools": ["pliers"],
		"note": "Wound tight round the head and taped off. It tears: they bleed (6 a second for 5 seconds), and it hits a bit harder."},
	"nails": {"name": "Nails", "slot": "edge", "needs": {"nails": 1}, "tools": ["hammer"], "wood": true,
		"note": "A box of nails driven through the head. It tears, and hits a fair bit harder. Wood only."},
	"shock": {"name": "Shock pack", "slot": "elem", "needs": {"battery_pack": 1, "wire": 1, "tape": 1}, "tools": ["pliers"], "charges": 30,
		"note": "A power-tool battery taped to the handle, wired to bared copper round the head. Every hit locks them up where they stand. 30 hits to a battery."},
	"fire": {"name": "Fire lighter", "slot": "elem", "needs": {"lighter": 1, "fuel_bottle": 1, "tape": 1}, "tools": ["pliers"], "charges": 24,
		"note": "A flip lighter taped to the handle with its wick run up a fuel line, the head painted in sticky residue the lighter keeps alight while it's in your hand. Every hit burns, and a third of the time they catch. 24 hits to a fill."},
}
## a new battery / a new rag for one that's run down
const RECHARGE := {"shock": {"battery_pack": 1}, "fire": {"fuel_bottle": 1}}
const SLOT_NAMES := {"edge": "EDGE", "elem": "ELEMENT"}
## 0.2.136: weapons with nowhere sensible for wire or nails
const NO_EDGE := {"frying_pan": "Nothing on a pan to wind it round", "baton": "The grip's in the way on a tonfa", "shock_baton": "The grip's in the way on a tonfa"}

static func mods_of(s) -> Dictionary:
	if s == null or not (s is Dictionary): return {}
	return (s as Dictionary).get("data", {}).get("mods", {})

## "" if this weapon can take that mod, else why not
static func why_not(id: String, mod: String) -> String:
	var w: Dictionary = Melee.WEAPONS.get(id, {})
	if w.is_empty() or not Melee.is_weapon(id): return "That's not a weapon"
	var m: Dictionary = MODS[mod]
	if float(Melee.LEN.get(id, 0.5)) < 0.3: return "Too small to take it"
	if m.slot == "edge":
		if w.get("spikes", false): return "It's spiked already"
		if NO_EDGE.has(id): return NO_EDGE[id]
		if float(Melee.LEN.get(id, 0.5)) < 0.45: return "Too short to wind anything on"
		if m.get("wood", false) and str(w.get("mat", "")) != "wood": return "Nails only go into wood"
	else:
		if w.has("shock"): return "It's electric already"
		if w.has("burn"): return "It burns already"
	return ""

## The weapon's numbers with its mods on
static func eff(id: String, mods: Dictionary) -> Dictionary:
	var w: Dictionary = Melee.WEAPONS.get(id, Melee.WEAPONS.fists).duplicate()
	if mods.is_empty(): return w
	match str(mods.get("edge", "")):
		"wire":
			w["spikes"] = true
			w["dmg"] = float(w.dmg) * 1.12
			w["bleed"] = 6.0
		"nails":
			w["spikes"] = true
			w["dmg"] = float(w.dmg) * 1.2
			w["p"] = float(w.get("p", float(w.force) * 3.0)) * 1.05
	if int(mods.get("charge", 0)) > 0:
		match str(mods.get("elem", "")):
			"shock": w["shock"] = 1.5
			"fire":
				w["burn"] = 0.35
				w["dmg"] = float(w.dmg) + 6.0
	return w

## what it says it is: "Baseball bat (barbed wire, shock 22)"
static func label(s: Dictionary) -> String:
	var d := Items.def(str(s.id))
	var m := mods_of(s)
	if m.is_empty(): return str(d.name)
	var bits: Array = []
	if m.has("edge"): bits.append(str(MODS[m.edge].name).to_lower())
	if m.has("elem"):
		var c := int(m.get("charge", 0))
		bits.append(("%s %d" % [str(MODS[m.elem].name).to_lower(), c]) if c > 0 else ("flat battery" if m.elem == "shock" else "out of fuel"))
	return "%s (%s)" % [d.name, ", ".join(bits)]

static func fit(s: Dictionary, mod: String) -> void:
	if not s.has("data"): s["data"] = {}
	var m: Dictionary = s.data.get("mods", {}).duplicate()
	var md: Dictionary = MODS[mod]
	m[md.slot] = mod
	if md.slot == "elem": m["charge"] = int(md.charges)
	s.data["mods"] = m

static func strip(s: Dictionary, slot: String) -> void:
	var m: Dictionary = mods_of(s).duplicate()
	m.erase(slot)
	if slot == "elem": m.erase("charge")
	s.data["mods"] = m

static func recharge(s: Dictionary) -> void:
	var m: Dictionary = mods_of(s).duplicate()
	if not m.has("elem"): return
	m["charge"] = int(MODS[m.elem].charges)
	s.data["mods"] = m

## one hit's worth of battery / fuel gone; true when that was the last of it
static func use_charge(s: Dictionary) -> bool:
	var m: Dictionary = mods_of(s)
	if not m.has("elem") or int(m.get("charge", 0)) <= 0: return false
	m["charge"] = int(m.charge) - 1
	return int(m.charge) <= 0

## a key that changes when what's on it changes (the held model's rebuilt then)
static func sig(m: Dictionary) -> String:
	if m.is_empty(): return ""
	return "|%s|%s|%s" % [m.get("edge", ""), m.get("elem", ""), "on" if int(m.get("charge", 0)) > 0 else "off"]

# ---------------------------------------------------------------- what it looks like
## 0.2.137: the mods' own materials, from photo-scanned sets (ambientCG, CC0: assets/mods/<name>_alb/_nrm/_orm.jpg),
## tinted where the thing's coloured (the battery's yellow housing is the scanned plastic in yellow)
static var _tex_cache := {}
const METAL := {"wire": 0.4, "nails": 0.4, "copper": 0.85, "chrome": 0.9, "tape": 0.25}
static func tex(name: String, tint := Color.WHITE, uv := 1.0, metal := -1.0) -> Material:
	var key := "%s|%s|%s|%s" % [name, tint.to_html(), uv, metal]
	if _tex_cache.has(key): return _tex_cache[key]
	var m := ORMMaterial3D.new()
	m.albedo_texture = load("res://assets/mods/%s_alb.jpg" % name)
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = load("res://assets/mods/%s_nrm.jpg" % name)
	m.orm_texture = load("res://assets/mods/%s_orm.jpg" % name)
	# (the texture's metalness is scaled by this; metals keep some of it so a thin wire isn't black in the shade)
	m.metallic = METAL.get(name, 0.0) if metal < 0.0 else metal
	m.roughness = 1.0
	m.uv1_scale = Vector3(uv, uv, uv)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_tex_cache[key] = m
	return m

static func _mat(c: Color, metal := 0.0, rough := 0.7) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	return m

## Where the mods go on the weapon as it's held (Melee._model: the grip at the origin, the business end off down -z).
## 0.2.136: measured off the mesh in slices along it. A bat or a blade gets them on its business end; a weapon with a
## head that's far wider than its shaft (an axe, a sledge, a pick, a sickle, a shovel) gets them on the shaft just
## below the head, where you'd wind wire on, not round the head itself. Returns the stretch (z0..z1), its middle and
## how fat it is there, and where the grip end is (for the battery).
const SLICES := 20
## the tonfas measure fat through the head (something in the model): held to the bar's own size
const THIN := {"baton": 0.018, "shock_baton": 0.018}
static func _head(root: Node3D, id := "") -> Dictionary:
	var bb := WorldItem._aabb(root)
	var z_tip := bb.position.z
	var z_end := bb.end.z
	var span := maxf(z_end - z_tip, 0.05)
	var lo: Array = []
	var hi: Array = []
	for i in SLICES:
		lo.append(Vector2(1e9, 1e9))
		hi.append(Vector2(-1e9, -1e9))
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		if mesh == null: continue
		var xf := Transform3D()
		var p: Node = mi
		while p and p != root:
			if p is Node3D: xf = (p as Node3D).transform * xf
			p = p.get_parent()
		var faces := mesh.get_faces()
		var step := maxi(1, faces.size() / 6000)
		for i in range(0, faces.size(), step):
			var v: Vector3 = xf * faces[i]
			var k := clampi(int((v.z - z_tip) / span * SLICES), 0, SLICES - 1)
			lo[k] = Vector2(minf(lo[k].x, v.x), minf(lo[k].y, v.y))
			hi[k] = Vector2(maxf(hi[k].x, v.x), maxf(hi[k].y, v.y))
	var wid: Array = []
	for k in SLICES:
		wid.append(maxf(hi[k].x - lo[k].x, hi[k].y - lo[k].y) if lo[k].x < 1e8 else 0.0)
	# the shaft: how wide it typically is along the grip half
	var grip_w: Array = []
	for k in range(SLICES / 2, SLICES):
		if wid[k] > 0.0: grip_w.append(wid[k])
	grip_w.sort()
	var shaft: float = grip_w[grip_w.size() / 2] if grip_w.size() > 0 else 0.04
	# the head: slices from the tip that are much wider than the shaft
	var k0 := 0
	while k0 < 8 and (wid[k0] == 0.0 or wid[k0] > shaft * 2.4):
		k0 += 1
	# (a head is short: wide for more than a third of it, it's a blade or a barrel, and that's what gets wound)
	var headed := k0 > 0 and k0 <= 7
	if not headed: k0 = 1
	var n := 7 if not headed else 6
	var k1 := mini(k0 + n, SLICES - 4)
	var z0 := z_tip + span * float(k0) / SLICES
	var z1 := z_tip + span * float(k1) / SLICES
	var l2 := Vector2(1e9, 1e9)
	var h2 := Vector2(-1e9, -1e9)
	for k in range(k0, k1):
		if lo[k].x > 1e8: continue
		l2 = Vector2(minf(l2.x, lo[k].x), minf(l2.y, lo[k].y))
		h2 = Vector2(maxf(h2.x, hi[k].x), maxf(h2.y, hi[k].y))
	if l2.x > h2.x:
		l2 = Vector2(bb.position.x, bb.position.y)
		h2 = Vector2(bb.end.x, bb.end.y)
	var c := (l2 + h2) * 0.5
	var half := (h2 - l2) * 0.5
	if THIN.has(id):
		half = half.clamp(Vector2.ZERO, Vector2.ONE * float(THIN[id]))
		c = Vector2(c.x, h2.y - half.y)
	return {"c": c, "rx": clampf(half.x + 0.004, 0.012, 0.09), "ry": clampf(half.y + 0.004, 0.012, 0.09), "z0": z0, "z1": z1,
		"tip": z_tip, "grip": z_end, "span": span, "headed": headed, "lo": lo, "hi": hi}

## the shaft's cross-section at z (centre, half-size), from _head's slices (the nearest that has any)
static func _section(h: Dictionary, z: float) -> Array:
	var k := clampi(int((z - float(h.tip)) / float(h.span) * SLICES), 0, SLICES - 1)
	for d in SLICES:
		for kk in [k - d, k + d]:
			if kk < 0 or kk >= SLICES: continue
			var lo: Vector2 = h.lo[kk]
			var hi: Vector2 = h.hi[kk]
			if lo.x < 1e8: return [(lo + hi) * 0.5, ((hi - lo) * 0.5).clamp(Vector2(0.006, 0.006), Vector2(0.05, 0.05))]
	return [h.c, Vector2(0.015, 0.015)]

## a skin through rings of points (each the same count, going round): faces out from the line through `mid`
static func _loft(st: SurfaceTool, rings: Array, mid: Vector2) -> void:
	var n: int = (rings[0] as Array).size()
	for r in rings.size() - 1:
		for i in n:
			var a: Vector3 = rings[r][i]
			var b: Vector3 = rings[r][(i + 1) % n]
			var c: Vector3 = rings[r + 1][i]
			var d: Vector3 = rings[r + 1][(i + 1) % n]
			for q in [[a, i, r], [c, i, r + 1], [b, i + 1, r], [b, i + 1, r], [c, i, r + 1], [d, i + 1, r + 1]]:
				var v: Vector3 = q[0]
				st.set_normal(Vector3(v.x - mid.x, v.y - mid.y, 0.0).normalized())
				st.set_uv(Vector2(float(q[1]) / n * 3.0, float(q[2]) * 0.25))
				st.add_vertex(v)

## a box (a battery, a lighter): a mesh with the material, placed
static func _box(root: Node3D, size: Vector3, at: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = at
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi

## tape wound round the shaft and whatever's held to it (an ellipse round both, a band this wide)
static func _band(root: Node3D, cx: float, y0: float, y1: float, hx: float, z: float, w: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cy := (y0 + y1) * 0.5
	var ry := (y1 - y0) * 0.5 + 0.003
	var rx := hx + 0.003
	var n := 16
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var p0 := Vector3(cx + cos(a0) * rx, cy + sin(a0) * ry, 0.0)
		var p1 := Vector3(cx + cos(a1) * rx, cy + sin(a1) * ry, 0.0)
		var n0 := Vector3(cos(a0), sin(a0), 0.0)
		var n1 := Vector3(cos(a1), sin(a1), 0.0)
		for q in [[p0, n0, 0.0, float(i) / n], [p0, n0, 1.0, float(i) / n], [p1, n1, 0.0, float(i + 1) / n], [p1, n1, 0.0, float(i + 1) / n], [p0, n0, 1.0, float(i) / n], [p1, n1, 1.0, float(i + 1) / n]]:
			st.set_normal(q[1])
			st.set_uv(Vector2(q[2], q[3] * 4.0))
			st.add_vertex((q[0] as Vector3) + Vector3(0, 0, z - w * 0.5 + float(q[2]) * w))
	_mi(root, st, tex("tape", Color(0.78, 0.8, 0.82)))

## HD flames (Unity Labs' SmallFlame01 flipbook, CC0: 64 frames of a Houdini-simulated flame) licking up a stretch of
## the weapon, centred at, half that long either way; with its warm light. Starts out (emitting false, light off) if
## not lit: Melee lights it when it's in your hand.
static var _flame_mat: Material
static func flames(root: Node3D, at: Vector3, half: float, width: float, lit: bool, size := 1.0) -> Node3D:
	if _flame_mat == null:
		var fm := StandardMaterial3D.new()
		fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		fm.albedo_texture = load("res://assets/mods/flame_16x4.png")
		fm.vertex_color_use_as_albedo = true
		fm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		fm.billboard_keep_scale = true
		fm.particles_anim_h_frames = 16
		fm.particles_anim_v_frames = 4
		fm.particles_anim_loop = true
		fm.disable_receive_shadows = true
		_flame_mat = fm
	var g := Node3D.new()
	g.name = "ModFlames"
	root.add_child(g)
	g.position = at
	for layer in [[16, 0.42, 0.11, 0.2, 1.0], [8, 0.3, 0.07, 0.12, 0.85]]:
		var p := CPUParticles3D.new()
		p.amount = int(layer[0])
		p.lifetime = float(layer[1])
		p.emitting = lit
		p.local_coords = false
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(width, width, half)
		p.direction = Vector3.UP
		p.spread = 12.0
		p.gravity = Vector3(0, 1.2 * size, 0)
		p.initial_velocity_min = 0.15 * size
		p.initial_velocity_max = 0.4 * size
		p.scale_amount_min = float(layer[2]) / 0.1
		p.scale_amount_max = float(layer[3]) / 0.1
		p.anim_speed_min = 1.0
		p.anim_speed_max = 1.3
		p.anim_offset_max = 1.0
		var grad := Gradient.new()
		grad.set_color(0, Color(1, 1, 1, 0.0))
		grad.add_point(0.15, Color(1, 1, 1, float(layer[4])))
		grad.add_point(0.7, Color(1, 0.9, 0.8, float(layer[4]) * 0.8))
		grad.set_color(grad.get_point_count() - 1, Color(1, 0.8, 0.7, 0.0))
		p.color_ramp = grad
		var q := QuadMesh.new()
		q.size = Vector2(0.05, 0.1) * size
		q.material = _flame_mat
		p.mesh = q
		g.add_child(p)
	var lt := FlickerLight.new()
	lt.light_color = Color(1.0, 0.58, 0.25)
	lt.base = 1.1
	lt.omni_range = 2.8 * maxf(size, 0.5)
	lt.shadow_enabled = false
	lt.on = lit
	lt.light_energy = 0.0
	g.add_child(lt)
	return g

## a tube along points (round, n sides)
static func _tube(st: SurfaceTool, pts: Array, r: float, n := 5) -> void:
	if pts.size() < 2: return
	var rings: Array = []
	for i in pts.size():
		var t: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var u := t.cross(Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT).normalized()
		var v := t.cross(u)
		var ring: Array = []
		for k in n:
			var a := TAU * k / n
			ring.append([pts[i] + (u * cos(a) + v * sin(a)) * r, u * cos(a) + v * sin(a)])
		rings.append(ring)
	var along: Array = [0.0]
	for i in range(1, pts.size()): along.append(float(along[i - 1]) + (pts[i] - pts[i - 1]).length())
	for i in pts.size() - 1:
		for k in n:
			var a: Array = rings[i][k] + [Vector2(float(along[i]) * 6.0, float(k) / n)]
			var b: Array = rings[i][(k + 1) % n] + [Vector2(float(along[i]) * 6.0, float(k + 1) / n)]
			var c: Array = rings[i + 1][k] + [Vector2(float(along[i + 1]) * 6.0, float(k) / n)]
			var d: Array = rings[i + 1][(k + 1) % n] + [Vector2(float(along[i + 1]) * 6.0, float(k + 1) / n)]
			for q in [a, c, b, b, c, d]:
				st.set_normal(q[1])
				st.set_uv(q[2])
				st.add_vertex(q[0])

static func _mi(root: Node3D, st: SurfaceTool, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi

## What's been done to the weapon, built onto its model. `lit`: the fire mod burns (in your hand); loose on the ground
## or on the bench it's out.
static func decorate(root: Node3D, id: String, m: Dictionary, lit := false) -> void:
	if m.is_empty(): return
	var h := _head(root, id)
	var c: Vector2 = h.c
	var rx: float = h.rx
	var ry: float = h.ry
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	match str(m.get("edge", "")):
		"wire":
			# a coil wound up the head, and barbs on it every so often
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var turns := 9.0
			var pts: Array = []
			var N := 160
			for i in N + 1:
				var t := float(i) / N
				var a := t * turns * TAU
				var z := lerpf(h.z0, h.z1, t) + sin(a * 0.5) * 0.004
				pts.append(Vector3(c.x + cos(a) * (rx + 0.003), c.y + sin(a) * (ry + 0.003), z))
			_tube(st, pts, 0.0028)
			for i in range(4, N, 7):
				var p0: Vector3 = pts[i]
				var out := Vector3(p0.x - c.x, p0.y - c.y, 0.0).normalized()
				var side := Vector3(0, 0, 1).cross(out)
				_tube(st, [p0 - side * 0.012 + out * 0.004, p0 + side * 0.012 + out * 0.012], 0.0016, 4)
				_tube(st, [p0 - Vector3(0, 0, 0.012), p0 + Vector3(0, 0, 0.012) + out * 0.01], 0.0016, 4)
			_mi(root, st, tex("wire", Color(1.35, 1.35, 1.35), 1.0))
		"nails":
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for i in 14:
				var a := rng.randf() * TAU
				var z := lerpf(h.z0 + 0.01, h.z1 - 0.02, rng.randf())
				var dir := Vector3(cos(a), sin(a), rng.randf_range(-0.25, 0.25)).normalized()
				var base := Vector3(c.x + cos(a) * rx * 0.85, c.y + sin(a) * ry * 0.85, z)
				var L := rng.randf_range(0.045, 0.07)
				_tube(st, [base - dir * 0.01, base + dir * L], 0.0024, 5)
				# the head of the nail, flat against the wood
				_tube(st, [base - dir * 0.012, base - dir * 0.008], 0.0055, 6)
			_mi(root, st, tex("nails", Color(1.25, 1.22, 1.2), 1.0))
	# where things get taped on: the shaft just up from your hand (the hand's at the origin, the head off down -z)
	var mount_z: float = maxf(float(h.grip) - float(h.span) * 0.3, float(h.z1) + 0.06)
	mount_z = minf(mount_z, -0.08)
	var sec: Array = _section(h, mount_z)
	var sc: Vector2 = sec[0]
	var shalf: Vector2 = sec[1]
	match str(m.get("elem", "")):
		"shock":
			var live := int(m.get("charge", 0)) > 0
			# the copper wound round the head
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var pts: Array = []
			var zc0: float = lerpf(h.z0, h.z1, 0.25)
			var zc1: float = lerpf(h.z0, h.z1, 0.75)
			for i in 61:
				var t := float(i) / 60.0
				var a := t * 6.0 * TAU
				pts.append(Vector3(c.x + cos(a) * (rx + 0.007), c.y + sin(a) * (ry + 0.007), lerpf(zc0, zc1, t)))
			_tube(st, pts, 0.0024)
			_mi(root, st, tex("copper"))
			# the battery against the underside of the handle, taped round both at each end
			var bsz := Vector3(0.05, 0.06, 0.11)
			var by := sc.y - shalf.y - bsz.y * 0.5 + 0.002
			_box(root, bsz, Vector3(sc.x, by, mount_z), tex("plastic", Color(1.0, 0.72, 0.12)))
			_box(root, Vector3(bsz.x * 0.92, 0.012, bsz.z * 0.7), Vector3(sc.x, by - bsz.y * 0.5 - 0.004, mount_z), tex("plastic", Color(0.12, 0.12, 0.13)))
			for e in [-1.0, 1.0]:
				_band(root, sc.x, by - bsz.y * 0.5, sc.y + shalf.y, maxf(shalf.x, bsz.x * 0.5), mount_z + e * bsz.z * 0.32, 0.024)
			# the leads up the shaft to the copper, taped down halfway
			for e in [[-0.012, Color(0.85, 0.12, 0.1)], [0.012, Color(0.15, 0.15, 0.16)]]:
				var sw := SurfaceTool.new()
				sw.begin(Mesh.PRIMITIVE_TRIANGLES)
				var p0 := Vector3(sc.x + float(e[0]), by + bsz.y * 0.3, mount_z - bsz.z * 0.5)
				var zm: float = lerpf(mount_z, zc1, 0.5)
				var sm: Array = _section(h, zm)
				var pm := Vector3(sc.x + float(e[0]), (sm[0] as Vector2).y - (sm[1] as Vector2).y - 0.003, zm)
				var p1 := Vector3(c.x + float(e[0]), c.y - ry - 0.004, zc1)
				_tube(sw, [p0, p0.lerp(pm, 0.5) + Vector3(0, -0.004, 0), pm, pm.lerp(p1, 0.5), p1], 0.0026, 5)
				_mi(root, sw, tex("lead", e[1]))
			if live:
				# it crackles: blue sparks off the copper, a flicker of light
				var sp := CPUParticles3D.new()
				sp.amount = 6
				sp.lifetime = 0.18
				sp.explosiveness = 0.6
				sp.randomness = 1.0
				sp.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
				sp.emission_box_extents = Vector3(rx, ry, (zc1 - zc0) * 0.5)
				sp.direction = Vector3.UP
				sp.spread = 180.0
				sp.gravity = Vector3.ZERO
				sp.initial_velocity_min = 0.3
				sp.initial_velocity_max = 1.2
				sp.scale_amount_min = 0.3
				sp.scale_amount_max = 0.8
				var q := QuadMesh.new()
				q.size = Vector2(0.03, 0.03)
				var qm := StandardMaterial3D.new()
				qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
				qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				qm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
				qm.albedo_texture = Melee._flame_dot()
				qm.albedo_color = Color(0.55, 0.8, 1.0)
				qm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
				q.material = qm
				sp.mesh = q
				sp.position = Vector3(c.x, c.y, (zc0 + zc1) * 0.5)
				root.add_child(sp)
				var lt := FlickerLight.new()
				lt.kind = "spark"
				lt.light_color = Color(0.5, 0.75, 1.0)
				lt.base = 0.5
				lt.omni_range = 1.6
				lt.position = sp.position
				root.add_child(lt)
		"fire":
			var live := int(m.get("charge", 0)) > 0
			# the head painted in sticky residue: dark, glossy, built up (a skin a few mm proud of the weapon)
			var rz0: float = h.z0
			var rz1: float = h.z1
			var res := SurfaceTool.new()
			res.begin(Mesh.PRIMITIVE_TRIANGLES)
			var rings: Array = []
			var NR := 18
			for ring in NR:
				var z := lerpf(rz0, rz1, float(ring) / (NR - 1))
				var sr: Array = _section(h, z)
				# thicker in the middle, feathered off at the ends, lumpy
				var th := 0.004 * sin(PI * float(ring) / (NR - 1)) + 0.0012
				var ring_pts: Array = []
				for i in 24:
					var a := TAU * i / 24.0
					var wob := 1.0 + 0.1 * sin(a * 3.0 + z * 60.0) + rng.randf_range(-0.04, 0.04)
					ring_pts.append(Vector3((sr[0] as Vector2).x + cos(a) * ((sr[1] as Vector2).x + th * wob), (sr[0] as Vector2).y + sin(a) * ((sr[1] as Vector2).y + th * wob), z))
				rings.append(ring_pts)
			_loft(res, rings, (sec[0] as Vector2) * 0.0 + c)
			_mi(root, res, tex("tar", Color(0.55, 0.45, 0.35), 2.0))
			# the flip lighter taped to the side of the handle, lid open, its wick fed up a fuel line to the head
			var side := 1.0
			var lsz := Vector3(0.014, 0.038, 0.056)
			var lx := sc.x + side * (shalf.x + lsz.x * 0.5 + 0.001)
			var lz := mount_z
			var lighter := _box(root, lsz, Vector3(lx, sc.y, lz), tex("chrome", Color(0.92, 0.92, 0.95)))
			# the lid, flipped open off the head end, and the chimney the flame sits in
			_box(root, Vector3(lsz.x, lsz.y, 0.016), Vector3(lx + side * 0.012, sc.y, lz - lsz.z * 0.5 - 0.004), tex("chrome", Color(0.88, 0.88, 0.9)), Vector3(0, side * 1.7, 0))
			_box(root, Vector3(lsz.x * 0.8, lsz.y * 0.7, 0.012), Vector3(lx, sc.y, lz - lsz.z * 0.5 - 0.006), tex("chrome", Color(0.7, 0.7, 0.72)))
			_band(root, sc.x + side * lsz.x * 0.5, sc.y - maxf(shalf.y, lsz.y * 0.5), sc.y + maxf(shalf.y, lsz.y * 0.5), shalf.x + lsz.x * 0.5, lz + lsz.z * 0.25, 0.022)
			# the fuel line: a thin copper pipe from the lighter along the shaft into the residue
			var fl := SurfaceTool.new()
			fl.begin(Mesh.PRIMITIVE_TRIANGLES)
			var fpts: Array = []
			for i in 9:
				var z := lerpf(lz - lsz.z * 0.5 - 0.01, rz1 - 0.01, float(i) / 8.0)
				var sr: Array = _section(h, z)
				fpts.append(Vector3((sr[0] as Vector2).x + side * ((sr[1] as Vector2).x + 0.004), (sr[0] as Vector2).y + 0.004, z))
			_tube(fl, fpts, 0.002, 5)
			_mi(root, fl, tex("copper", Color(0.8, 0.7, 0.6)))
			if live:
				# the lighter's own little flame at the chimney, and the residue alight up the head
				var pilot := flames(root, Vector3(lx, sc.y + 0.005, lz - lsz.z * 0.5 - 0.012), 0.004, 0.003, lit, 0.35)
				pilot.name = "PilotFlame"
				(pilot.get_child(pilot.get_child_count() - 1) as FlickerLight).base = 0.25
				flames(root, Vector3(c.x, c.y, (rz0 + rz1) * 0.5), (rz1 - rz0) * 0.45, maxf(rx, ry) * 0.8, lit)
