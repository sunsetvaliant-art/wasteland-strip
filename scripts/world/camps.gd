class_name ScavCamps
extends Node3D
## Scav outposts (0.2.109; were bush camps): fixed sites (same every game), each a real building the scavs have taken
## over and fortified militia style: the windows boarded from inside with gaps to shoot through, the outer doors
## nailed shut but the one round the back (Buildings._board_outpost), a sandbag wall with razor wire across the front
## yard, a wreck dragged across the drive for a gate, corrugated iron sheets round the sides and back, a timber lookout
## with a sandbagged platform in the back corner, a flag, painted warnings, the fire drum out the back where they sit,
## loot, and the scavs: one up the lookout, one on the gate, one behind the sandbags, the rest round the fire. Built only
## when you're near, torn down when you leave. Kill them and it stays empty until you've been away.

const BUILD_R := 360.0
const DROP_R := 480.0
const SHELTERS := ["props:hut", "props:quonset", "props:cont1"]   # (steel_frame_shelves_01 comes in at 21 m tall: not used)
const BARRICADE := ["props:barrier", "props:tyre", "props:drum1", "props:drum2", "ph:wooden_barrels_01", "ph:Barrel_01", "props:wcrate", "ph:modular_chainlink_fence"]
const CLUTTER := ["props:crate", "props:jerry", "props:boxes", "props:propane", "ph:wooden_crate_01", "ph:wooden_crate_02", "ph:plastic_crate_01",
	"ph:trashbag", "ph:Sofa_01", "ph:old_bed_frame", "ph:plastic_monobloc_chair_01", "ph:wooden_picnic_table", "ph:worn_metal_rack",
	"ph:barrel_stove", "ph:cardboard_box_01", "props:tyre", "props:stove", "ph:steel_frame_shelves_01"]
const LOOT := ["slr", "enfield", "rem870", "dbshotgun", "python", "sawnoff", "hunter", "magnum45", "ak47", "ar15", "garand", "thompson", "mp5", "deagle"]

var main
var sites: Array = []                  # [{pos, seed, built: Node3D or null, scavs: Array, cleared: bool}]
var _t := 0.0
static var _scenes := {}

var _picked := false
func setup(m) -> void:
	main = m

## Sites: buildings the scavs would pick: an outlying house, a servo, a pub, a shop, a station, a hall: away from the
## middle of town (a few neighbours at most within 45 m), 600 m to 6 km from where you start, 700 m apart.
const HOLD := ["qlder", "cottage", "brick", "two_storey", "pub", "shop", "school", "church", "police", "fire", "post", "motel", "club", "workshop", "warehouse", "hospital"]
func _pick_sites() -> void:
	var b = main.get("buildings")
	if b == null or (b as Buildings).lots.is_empty(): return
	var lots: Array = b.lots
	var rng := RandomNumberGenerator.new()
	rng.seed = 1977
	var cands := []
	var centre: Vector3 = main.PUB
	for i in lots.size():
		var l: Array = lots[i]
		if not str(l[0]) in HOLD: continue
		var p := Vector3(float(l[1]), 0, float(l[2]))
		var d := Vector2(p.x - centre.x, p.z - centre.z).length()
		if d < 500.0 or d > (14000.0 if WorldDef.tropic() else 6000.0): continue
		var nb := 0
		for j in b.lots_near(p, 32.0):
			if j != i and str(lots[j][0]) != "shed": nb += 1
		var civic := str(l[0]) in ["pub", "shop", "police", "school", "motel", "club", "workshop", "warehouse", "church", "hospital", "fire", "post"]
		if nb > (8 if civic else 5): continue
		# the further out and the fewer neighbours the likelier; a pub, a servo or a station a good deal likelier
		var sc := rng.randf() + nb * 0.12 - (0.35 if str(l[0]) in ["pub", "shop", "police", "school", "motel", "club", "workshop"] else 0.0)
		cands.append([sc, i, p])
	cands.sort_custom(func(a, c): return a[0] < c[0])
	var want := 14
	for c in cands:
		if sites.size() >= want: break
		var p: Vector3 = c[2]
		var far := true
		for s in sites:
			if Vector2(s.pos.x - p.x, s.pos.z - p.z).length() < 600.0: far = false; break
		if not far: continue
		p.y = main.height_at(p.x, p.z)
		var i: int = c[1]
		sites.append({"pos": p, "lot": i, "seed": int(lots[i][6]) * 7 + 13, "built": null, "scavs": [], "cleared": false})
		b.outposts[i] = true
		if b.full.has(i): b._board_outpost(i, b._plan(i), b.full[i])

func _process(dt: float) -> void:
	var _pt := Prof.t()
	_process_inner(dt)
	Prof.add("camps", _pt)

func _process_inner(dt: float) -> void:
	if _picked: _beacons(dt)
	_t -= dt
	if _t > 0.0 or main == null or main.player == null:
		return
	_t = 1.0
	if not _picked:
		_picked = true
		_pick_sites()
		print("CAMPS %d outposts: %s" % [sites.size(), ", ".join(sites.map(func(q): return "%s at %d %d (%s)" % [main.buildings.lots[int(q.lot)][0], int(q.pos.x), int(q.pos.z), main.buildings.town_at(q.pos.x, q.pos.z, 1500.0)]))])
	var me: Vector3 = main.player.vehicle.global_position if main.player.vehicle else main.player.global_position
	# 0.2.91: flying the Forge, it's where the camera is (the camps and roadblocks never came up under you)
	if main.forge and main.forge.active and main.get_viewport().get_camera_3d():
		me = main.get_viewport().get_camera_3d().global_position
	# (0.2.109: and a camera off away from you (a spectator, a screenshot) sees them built where it's looking)
	var cam3: Camera3D = main.get_viewport().get_camera_3d()
	if cam3 and cam3.global_position.distance_to(me) > 60.0: me = cam3.global_position
	for s in sites:
		var d: float = Vector2(me.x - s.pos.x, me.z - s.pos.z).length()
		if d < BUILD_R and s.built == null:
			_build(s)
		elif d > DROP_R and s.built != null:
			_teardown(s)

## Where the nearest camp is (for the HUD / debugging)
func nearest(p: Vector3) -> Dictionary:
	var best := {}
	var bd := 1e12
	for s in sites:
		var d: float = p.distance_to(s.pos)
		if d < bd:
			bd = d
			best = s
	return best

# ---------------------------------------------------------------- building an outpost
const SIGNS := ["KEEP OUT", "LOOTERS\nWILL BE SHOT", "NO ENTRY", "TURN BACK", "TRESPASSERS\nSHOT", "WE ARE ARMED", "PRIVATE\nKEEP OUT", "GO AWAY", "NO FOOD\nHERE", "THIS MEANS YOU"]
const SIGN_COL := [Color(0.75, 0.05, 0.04), Color(0.06, 0.06, 0.06), Color(0.75, 0.05, 0.04), Color(0.95, 0.95, 0.92)]

func _build(s: Dictionary) -> void:
	var b = main.get("buildings")
	if b == null or not s.has("lot"): return
	var l: Array = b.lots[int(s.lot)]
	var rng := RandomNumberGenerator.new()
	rng.seed = s.seed
	var root := Node3D.new()
	root.name = "ScavOutpost"
	main.add_child(root)
	s.built = root
	var w := float(l[4]); var d := float(l[5])
	var xf := Transform3D(Basis(Vector3.UP, float(l[3])), Vector3(float(l[1]), 0.0, float(l[2])))
	var W := func(x: float, z: float) -> Vector3:      # lot-local (x across, z out the front) to world, on the ground
		var q: Vector3 = xf * Vector3(x, 0, z)
		q.y = main.height_at(q.x, q.z)
		return q
	var yaw := float(l[3])
	var hx := w * 0.5 + 4.0                     # the yard's sides
	var fz := d * 0.5 + 2.6                     # the front line (the kerb's a few metres past it)
	var bz := -d * 0.5 - 9.0                    # the back fence
	var kit := OutpostKit.new()
	kit.main = main
	var gate_side := -1.0 if rng.randf() < 0.5 else 1.0
	# the front: a sandbag wall the width of the yard, a gap at the drive, razor wire along its top
	var gx := gate_side * (hx - 2.2)
	var a0: Vector3 = W.call(-hx * gate_side, fz)
	var a1: Vector3 = W.call(gx - gate_side * 2.0, fz)
	if not _hits_lot(b, int(s.lot), [a0, a1]):
		kit.sandbags(a0, a1, 4, rng)
		kit.wire(a0, a1, 4 * 0.14 + 0.05)
	# a fighting position at the front corner: sandbags round three sides of a square
	var nest: Vector3 = W.call(-gate_side * (w * 0.5 - 1.0), d * 0.5 + 0.8)
	var nl: Vector3 = (xf.basis * Vector3(1, 0, 0)) * 1.2
	var nf: Vector3 = (xf.basis * Vector3(0, 0, 1)) * 1.2
	kit.sandbags(nest - nl + nf, nest + nl + nf, 5, rng)
	kit.sandbags(nest - nl - nf * 0.3, nest - nl + nf, 5, rng)
	kit.sandbags(nest + nl - nf * 0.3, nest + nl + nf, 5, rng)
	# the gate: a wreck dragged across the drive, a drum each side
	var cat: Dictionary = Car.catalog()
	var keys: Array = cat.keys()
	var gp: Vector3 = W.call(gx, fz + 0.5)
	var wreck := _wreck(keys[rng.randi() % keys.size()], gp, yaw + PI * 0.5 + rng.randf_range(-0.2, 0.2))
	if wreck: root.add_child(wreck)
	for sd in [-1.0, 1.0]:
		_place(root, "props:drum1", W.call(gx + sd * 2.9, fz), rng.randf() * TAU, true)
	# corrugated iron round the sides and the back (where it doesn't run into next door)
	var corners := [W.call(-hx, fz - 0.3), W.call(-hx, bz), W.call(hx, bz), W.call(hx, fz - 0.3)]
	for k in 3:
		var p0: Vector3 = corners[k]; var p1: Vector3 = corners[k + 1]
		if _hits_lot(b, int(s.lot), [p0, p1, p0.lerp(p1, 0.5)]): continue
		kit.tin_fence(p0, p1, rng)
	# the lookout in a back corner: a timber tower, the platform sandbagged, a tin roof, a flag
	var tc: Vector3 = W.call(gate_side * (hx - 2.0), bz + 2.2)
	var top := kit.tower(tc, yaw, rng)
	# the fire out the back, chairs round it
	var fc: Vector3 = W.call(-gate_side * (w * 0.25), bz + 3.6)
	_place(root, "ph:barrel_stove", fc, rng.randf() * TAU, true)
	_fire(root, fc + Vector3(0, 0.6, 0))
	s["fire"] = fc
	for k in 4:
		var aa := TAU * k / 4.0 + rng.randf_range(-0.3, 0.3)
		_place(root, ["ph:plastic_monobloc_chair_01", "props:tyre", "ph:wooden_crate_01", "ph:plastic_monobloc_chair_01"][k], fc + Vector3(cos(aa), 0, sin(aa)) * 1.9, atan2(-cos(aa), -sin(aa)), false)
	# stores along the back fence: crates, jerry cans, a rack
	for k in rng.randi_range(4, 7):
		var cp: Vector3 = W.call(-hx + 1.2 + k * 1.0, bz + 0.8)
		_place(root, ["ph:wooden_crate_01", "props:jerry", "props:crate", "ph:plastic_crate_01", "props:wcrate", "props:jerry", "ph:Barrel_01"][rng.randi() % 7], cp, yaw + rng.randf_range(-0.2, 0.2), false)
	_place(root, "ph:worn_metal_rack", W.call(hx - 1.0, bz + 4.5), yaw + PI * 0.5, true)
	# painted warnings: plywood sheets on the sandbags and the fence, one on the gate's wreck
	var sp := [W.call(-hx * gate_side * 0.5, fz + 0.35), W.call(gx - gate_side * 3.6, fz + 0.4), W.call(-hx + 0.3, (fz + bz) * 0.5)]
	var syaw := [yaw, yaw, yaw - PI * 0.5]
	for k in sp.size():
		kit.sign(sp[k], syaw[k], SIGNS[(s.seed + k * 3) % SIGNS.size()], SIGN_COL[(s.seed + k) % SIGN_COL.size()], rng)
	# something worth taking, by the fire
	_loot(root, LOOT[rng.randi() % LOOT.size()], fc + Vector3(1.2, 0, -0.8))
	root.add_child(kit.node())
	# the people (on a LAN client they're the host's, sent over)
	if not s.cleared and (main.net == null or main.net.runs_world()) and OS.get_environment("NPC_OFF") == "" and not DevRoom.on:
		var spots := [[top, 0.6, xf.basis * Vector3(0, 0, 1)], [W.call(gx, fz + 2.0), 3.0, xf.basis * Vector3(0, 0, 1)],
			[nest - nf * 0.2, 1.0, xf.basis * Vector3(0, 0, 1)], [fc + Vector3(1.5, 0, 1.0), 6.0, Vector3.ZERO], [fc + Vector3(-1.4, 0, 0.6), 6.0, Vector3.ZERO]]
		var n := rng.randi_range(4, 5)
		for k in n:
			var npc := NPC.new()
			npc.kind = "scav"
			var p: Vector3 = spots[k][0]
			if k != 0: p.y = main.height_at(p.x, p.z) + 0.1
			else: p.y += 0.1
			main.add_child(npc)
			npc.global_position = p
			npc.home = p
			npc.goal = p
			npc.patrol_r = float(spots[k][1])
			var fd: Vector3 = spots[k][2]
			npc.face_dir = fd.normalized() if fd.length() > 0.1 else (fc - p).normalized()
			s.scavs.append(npc)

## would any of these points stand in another lot (next door's house)?
func _hits_lot(b, mine: int, pts: Array) -> bool:
	for q: Vector3 in pts:
		var j: int = b.lot_at(q, 0.6, true)
		if j >= 0 and j != mine and str(b.lots[j][0]) != "shed": return true
	return false

func _teardown(s: Dictionary) -> void:
	var alive := 0
	for n in s.scavs:
		if is_instance_valid(n):
			if not n.dead: alive += 1
			n.free_body()
	s.cleared = s.scavs.size() > 0 and alive == 0 and false   # they come back once you've been gone
	s.scavs = []
	if is_instance_valid(s.built):
		s.built.queue_free()
	s.built = null

func _scene(spec: String) -> PackedScene:
	if _scenes.has(spec):
		return _scenes[spec]
	var kind := spec.get_slice(":", 0)
	var k := spec.get_slice(":", 1)
	var path := "res://assets/props/%s.glb" % k if kind == "props" else "res://assets/ph/world/%s/%s.gltf" % [k, k]
	var ps: PackedScene = load(path) if ResourceLoader.exists(path) else null
	_scenes[spec] = ps
	return ps

## A prop, sat on the ground, solid. Big ones are static; small ones can be knocked about.
func _place(root: Node3D, spec: String, p: Vector3, yaw: float, fixed: bool, level := 0) -> void:
	var ps := _scene(spec)
	if ps == null:
		return
	var vis: Node3D = ps.instantiate()
	var bb := Gun._aabb(vis)
	var body: CollisionObject3D = StaticBody3D.new() if fixed or bb.size.length() > 3.0 else RigidBody3D.new()
	body.add_child(vis)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = bb.size.max(Vector3(0.05, 0.05, 0.05))
	cs.shape = bs
	cs.position = bb.get_center()
	body.add_child(cs)
	# crates, boxes and toolboxes in a camp have things in them (F)
	var ck: String = spec.split(":")[1] if ":" in spec else spec
	if Items.CONTAINERS.has(ck):
		body.set_meta("container", ck)
		body.set_meta("container_name", ck.replace("_", " ").capitalize())
	if body is RigidBody3D:
		(body as RigidBody3D).mass = clamp(bb.size.x * bb.size.y * bb.size.z * 150.0, 3.0, 400.0)
		body.add_to_group("physgun")
	root.add_child(body)
	var gy: float = main.ground_at(p.x, p.z)
	# stacked: sat on top of the ones under it (same kind, same height)
	body.global_transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, gy - bb.position.y - 0.02 + bb.size.y * level, p.z))

func _fire(root: Node3D, c: Vector3) -> void:
	var y: float = main.ground_at(c.x, c.z)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.55, 0.22)
	l.omni_range = 14.0
	l.light_energy = 2.5
	l.shadow_enabled = OS.get_environment("NO_SHADOW_LIGHTS") == ""
	root.add_child(l)
	l.global_position = Vector3(c.x, y + 0.9, c.z)
	var fl := l.create_tween().set_loops()
	fl.tween_property(l, "light_energy", 1.8, 0.13)
	fl.tween_property(l, "light_energy", 2.9, 0.09)
	fl.tween_property(l, "light_energy", 2.2, 0.17)
	var p := CPUParticles3D.new()
	p.amount = 40
	p.lifetime = 0.9
	var q := QuadMesh.new()
	q.size = Vector2(0.35, 0.35)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = Gun._flash_tex()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	q.material = m
	p.mesh = q
	p.direction = Vector3.UP
	p.spread = 12.0
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 1.4
	p.gravity = Vector3(0, 0.8, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.3
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 0.75, 0.3, 0.9))
	grad.set_color(1, Color(0.6, 0.12, 0.02, 0.0))
	p.color_ramp = grad
	root.add_child(p)
	p.global_position = Vector3(c.x, y + 0.35, c.z)
	var a := AudioStreamPlayer3D.new()
	root.add_child(a)
	a.global_position = Vector3(c.x, y + 0.5, c.z)

func _wreck(kind: String, p: Vector3, yaw: float) -> Node3D:
	var d: Dictionary = Car.catalog().get(kind, {})
	if d.is_empty():
		return null
	var ps: PackedScene = load("res://assets/vehicles/%s.glb" % d.glb)
	if ps == null:
		return null
	var sb := StaticBody3D.new()
	var b: Node3D = ps.instantiate()
	b.rotation_degrees.y = -90
	sb.add_child(b)
	var bb := Gun._aabb(sb)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = bb.size
	cs.shape = bs
	cs.position = bb.get_center()
	sb.add_child(cs)
	var gy: float = main.ground_at(p.x, p.z)
	# no wheels, sat on its belly, a bit cocked over
	sb.transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.FORWARD, randf_range(-0.06, 0.06)), Vector3(p.x, gy - bb.position.y - 0.25, p.z))
	return sb

func _loot(root: Node3D, gk: String, p: Vector3) -> void:
	var rb := RigidBody3D.new()
	rb.mass = 4.0
	rb.collision_layer = Ragdoll.layer_bits()
	rb.collision_mask = 1
	var g := Gun.new()
	rb.add_child(g)
	g.setup(gk, null)
	g.set_process(false)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.1, 0.15, float(g.def.len))
	cs.shape = bs
	rb.add_child(cs)
	rb.add_to_group("pickups")
	rb.set_meta("items", [Items.stack("gun_" + gk, 1, {"ammo": int(g.def.mag)}), Items.stack(Items.GUN_AMMO.get(gk, "ammo_12g"), int(g.def.mag) * 2)])
	root.add_child(rb)
	var gy: float = main.ground_at(p.x, p.z)
	rb.global_transform = Transform3D(Basis(Vector3.UP, randf() * TAU) * Basis(Vector3.FORWARD, PI * 0.5), Vector3(p.x, gy + 0.3, p.z))

# ---------------------------------------------------------------- 0.2.90: seen from a distance
## Every camp with people in it keeps its fire going: by day a column of wood smoke climbs from it a couple of
## hundred metres and leans off downwind (you can pick the camps out across the valley from a ridge), by night the
## fire is a point of orange light you can see for kilometres.
const BEACON_R := 7000.0
var _bk := {}                          # site index -> {node, plume, glow}
func _beacons(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var sky: SkyCycle = SkyCycle.inst
	var night: float = sky.night if sky else 0.0
	var rain: float = sky.rain if sky else 0.0
	for i in sites.size():
		var s: Dictionary = sites[i]
		var d: float = cam.global_position.distance_to(s.pos)
		var live: bool = d < BEACON_R and not s.get("cleared", false)
		if not live:
			if _bk.has(i):
				(_bk[i].node as Node).queue_free()
				_bk.erase(i)
			continue
		if not _bk.has(i): _bk[i] = _beacon(s)
		var b: Dictionary = _bk[i]
		var plume: CPUParticles3D = b.plume
		plume.emitting = night < 0.6 and rain < 0.7
		var glow: MeshInstance3D = b.glow
		glow.visible = night > 0.25 and d > 60.0
		if glow.visible:
			# a few pixels however far: the size grows with the distance; dimmer in rain
			glow.scale = Vector3.ONE * maxf(1.0, d * 0.0035)
			(glow.material_override as StandardMaterial3D).albedo_color = Color(1.0, 0.55, 0.2) * clampf(night * 1.3, 0.0, 1.0) * (1.0 - rain * 0.6)

func _beacon(s: Dictionary) -> Dictionary:
	var n := Node3D.new()
	add_child(n)
	var at: Vector3 = s.get("fire", s.pos)
	var y: float = main.height_at(at.x, at.z)
	n.global_position = Vector3(at.x, y, at.z)
	# the smoke: big soft lit puffs rising slow, swelling, drifting downwind
	var p := PuffFX.make("dust", 90, 55.0, 14.0)
	p.color = Color(0.8, 0.8, 0.79, 0.7)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 1.5
	p.direction = Vector3.UP
	p.spread = 6.0
	p.initial_velocity_min = 3.4
	p.initial_velocity_max = 4.4
	p.gravity = Vector3(0.05, -0.006, 0.02)
	p.damping_min = 0.01; p.damping_max = 0.03
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.3))
	curve.add_point(Vector2(0.25, 1.3))
	curve.add_point(Vector2(1.0, 3.6))
	p.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.0))
	grad.add_point(0.06, Color(1, 1, 1, 0.75))
	grad.add_point(0.6, Color(1, 1, 1, 0.45))
	grad.set_color(grad.get_point_count() - 1, Color(1, 1, 1, 0.0))
	p.color_ramp = grad
	p.visibility_aabb = AABB(Vector3(-250, -10, -250), Vector3(500, 330, 500))
	p.preprocess = 60.0
	n.add_child(p)
	p.position = Vector3(0, 1.5, 0)
	p.emitting = true
	# the fire at night: an additive glow card, unshaded, always facing you
	var g := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(1.6, 1.6)
	g.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = Gun._flash_tex()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.55, 0.2)
	m.disable_receive_shadows = true
	g.material_override = m
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(g)
	g.position = Vector3(0, 0.9, 0)
	return {"node": n, "plume": p, "glow": g}
