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
	"fire": {"name": "Fuel rag", "slot": "elem", "needs": {"cloth": 2, "fuel_bottle": 1, "wire": 1}, "tools": ["lighter"], "charges": 24,
		"note": "Rag wired round the head, soaked in petrol and lit. Every hit burns, and a third of the time they catch. Burns for 24 hits."},
}
## a new battery / a new rag for one that's run down
const RECHARGE := {"shock": {"battery_pack": 1}, "fire": {"cloth": 1, "fuel_bottle": 1}}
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
		bits.append(("%s %d" % [str(MODS[m.elem].name).to_lower(), c]) if c > 0 else ("flat battery" if m.elem == "shock" else "burnt-out rag"))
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
		"tip": z_tip, "grip": z_end, "span": span, "headed": headed}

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
	for i in pts.size() - 1:
		for k in n:
			var a: Array = rings[i][k]
			var b: Array = rings[i][(k + 1) % n]
			var c: Array = rings[i + 1][k]
			var d: Array = rings[i + 1][(k + 1) % n]
			for q in [a, c, b, b, c, d]:
				st.set_normal(q[1])
				st.add_vertex(q[0])

static func _mi(root: Node3D, st: SurfaceTool, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi

static func decorate(root: Node3D, id: String, m: Dictionary) -> void:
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
			_mi(root, st, _mat(Color(0.42, 0.42, 0.4), 0.85, 0.45))
		"nails":
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for i in 14:
				var a := rng.randf() * TAU
				var z := lerpf(h.z0 + 0.01, h.z1 - 0.02, rng.randf())
				var dir := Vector3(cos(a), sin(a), rng.randf_range(-0.25, 0.25)).normalized()
				var base := Vector3(c.x + cos(a) * rx * 0.85, c.y + sin(a) * ry * 0.85, z)
				var L := rng.randf_range(0.045, 0.07)
				_tube(st, [base - dir * 0.01, base + dir * L], 0.0024, 4)
			_mi(root, st, _mat(Color(0.5, 0.48, 0.45), 0.8, 0.5))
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
			_mi(root, st, _mat(Color(0.78, 0.45, 0.22), 0.9, 0.3))
			# the battery on the handle, leads up the shaft to the copper
			var gz: float = h.grip - h.span * 0.28
			var bat := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.05, 0.065, 0.11)
			bat.mesh = bm
			bat.material_override = _mat(Color(0.85, 0.55, 0.08), 0.0, 0.6)
			bat.position = Vector3(c.x, c.y - 0.055, gz)
			bat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(bat)
			var tape := MeshInstance3D.new()
			var tm := BoxMesh.new()
			tm.size = Vector3(0.056, 0.09, 0.03)
			tape.mesh = tm
			tape.material_override = _mat(Color(0.55, 0.56, 0.58), 0.3, 0.5)
			tape.position = Vector3(c.x, c.y - 0.04, gz)
			tape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(tape)
			for e in [[-0.012, Color(0.75, 0.1, 0.08)], [0.012, Color(0.08, 0.08, 0.08)]]:
				var sw := SurfaceTool.new()
				sw.begin(Mesh.PRIMITIVE_TRIANGLES)
				var p0 := Vector3(c.x + float(e[0]), c.y - 0.03, gz - 0.05)
				var p1 := Vector3(c.x + float(e[0]), c.y - ry - 0.006, zc1)
				_tube(sw, [p0, p0.lerp(p1, 0.5) + Vector3(0, -0.01, 0), p1], 0.0026, 4)
				_mi(root, sw, _mat(e[1], 0.0, 0.6))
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
				var lt := OmniLight3D.new()
				lt.light_color = Color(0.5, 0.75, 1.0)
				lt.light_energy = 0.5
				lt.omni_range = 1.6
				lt.position = sp.position
				root.add_child(lt)
		"fire":
			var live := int(m.get("charge", 0)) > 0
			# rag wound round the head, wire binding it, alight while there's fuel in it
			var rag := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 1.0
			cm.bottom_radius = 0.92
			var len: float = (h.z1 - h.z0) * 0.6
			cm.height = len
			cm.radial_segments = 12
			cm.rings = 3
			rag.mesh = cm
			rag.rotation.x = PI / 2
			# 0.2.136: hugging the weapon (it was a fat sleeve): the cylinder's x and z are the weapon's across-ways
			rag.scale = Vector3(rx + 0.006, 1.0, ry + 0.006)
			var zm: float = (h.z0 + h.z1) * 0.5
			rag.position = Vector3(c.x, c.y, zm)
			rag.material_override = _mat(Color(0.3, 0.24, 0.17) if live else Color(0.08, 0.07, 0.06), 0.0, 0.95)
			rag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(rag)
			# wire binding it on at both ends
			var sb := SurfaceTool.new()
			sb.begin(Mesh.PRIMITIVE_TRIANGLES)
			for zz in [zm - len * 0.42, zm + len * 0.42]:
				var ring: Array = []
				for i in 25:
					var a := TAU * i / 24.0 * 2.0
					ring.append(Vector3(c.x + cos(a) * (rx + 0.009), c.y + sin(a) * (ry + 0.009), zz + float(i) / 24.0 * 0.012))
				_tube(sb, ring, 0.002, 4)
			_mi(root, sb, _mat(Color(0.42, 0.42, 0.4), 0.85, 0.45))
			if live: Melee.add_flames(root, Vector3(c.x, c.y, (h.z0 + h.z1) * 0.5), (h.z1 - h.z0) * 0.45)
