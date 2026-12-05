class_name Bandits
extends Node
## 0.2.90: bandit patrols. A few carloads of armed scavs drive the main roads and dirt tracks (never the town side
## streets): a driver, often a mate in the passenger's seat, and on a ute a gunner on a mounted M1919 in the tub.
##
## They don't know where you are. Each of them sees the way a scav does: down their line of sight only (walls, hills,
## trees and the car itself in the way), worse at range, much worse if you're crouched in the cane, the scrub or long
## grass, or it's dark and you've no lights on; a car's easier to spot than a person. Gunshots and engines nearby
## make them look. Suspicion builds: "?" the car slows and they stare; past that they pull up near where they saw
## you and the passengers get out to look; seen properly, the gunner opens up and the others fight on foot. Lose
## them and they search a while, get back in and drive on.
##
## Far from you (no ground collision out there) a patrol isn't simulated as a car: it's moved along the road at its
## speed and placed on it, so it's where it should be when you come over the hill. Within 220 m it's a real car with
## a bandit steering it (pure pursuit along the road, the speed set by the road and the bends ahead).

const PHYS_R := 220.0          # a real car inside this
const SPAWN_MIN := 1300.0      # new patrols start this far off (out of sight) ..
const SPAWN_MAX := 2600.0
const DROP_R := 4200.0         # .. and are dropped past this
const MAX_PATROLS := 3
const KEEP := ["motorway", "motorway_link", "trunk", "trunk_link", "primary", "primary_link", "secondary", "secondary_link",
	"tertiary", "tertiary_link", "unclassified", "track"]
const SPEED := {"motorway": 26.0, "motorway_link": 18.0, "trunk": 24.0, "primary": 22.0, "secondary": 20.0, "tertiary": 17.0,
	"unclassified": 15.0, "track": 11.0}
const UTES := ["vhute", "xpute", "gtute", "xcute", "vz_ute", "hilux_dc", "ranger_dc", "pickupbo", "redpickup", "r24chevy", "f100"]
const SEDANS := ["falcon", "zdfair", "charger", "valgreen", "redwagon", "relic"]

static var inst: Bandits
var main
var edges: Array = []          # [{pts: PackedVector3Array, len: PackedFloat32Array (cumulative), cls, a: node, b: node, oneway}]
var node_edges := {}           # node id -> [edge index, ...]
var patrols: Array = []
var _spawn_t := 20.0
var _rng := RandomNumberGenerator.new()
var enabled := true

func setup(m) -> void:
	inst = self
	main = m
	_rng.randomize()
	enabled = OS.get_environment("BANDITS_OFF") == ""
	_load_graph()

# ------------------------------------------------------------------ the road network: main roads and tracks
func _load_graph() -> void:
	# tools/patrol_graph.py: the main roads and tracks, joined junction to junction
	var t0 := Time.get_ticks_msec()
	var f := FileAccess.open(WorldDef.file("res://assets/roads/patrol_graph.json"), FileAccess.READ)
	if f == null: return
	var g = JSON.parse_string(f.get_as_text())
	if g == null: return
	for e in g.edges:
		var raw: Array = e.pts
		var pts := PackedVector3Array()
		for q in raw: pts.append(Vector3(float(q[0]), float(q[1]), float(q[2])))
		var cum := PackedFloat32Array([0.0])
		for i in range(1, pts.size()): cum.append(cum[i - 1] + pts[i].distance_to(pts[i - 1]))
		var ei := edges.size()
		var na := int(e.a); var nb := int(e.b)
		edges.append({"pts": pts, "cum": cum, "cls": str(e.cls), "a": na, "b": nb, "oneway": bool(e.ow)})
		if not node_edges.has(na): node_edges[na] = []
		if not node_edges.has(nb): node_edges[nb] = []
		node_edges[na].append(ei)
		node_edges[nb].append(ei)
	print("BANDITS road graph: %d edges, %d junctions in %d ms" % [edges.size(), node_edges.size(), Time.get_ticks_msec() - t0])

## The next edge out of a junction, not straight back the way it came (unless it's a dead end), preferring to keep
## going roughly straight and on the bigger road
func _next_edge(at_node: int, from_e: int, heading: Vector3) -> Array:
	var opts := []
	for ei in node_edges.get(at_node, []):
		if ei == from_e and (node_edges[at_node] as Array).size() > 1: continue
		var e: Dictionary = edges[ei]
		var fwd: bool = e.a == at_node
		if e.oneway and not fwd: continue
		var pts: PackedVector3Array = e.pts
		var d0 := (pts[1] - pts[0]) if fwd else (pts[pts.size() - 2] - pts[pts.size() - 1])
		d0.y = 0.0
		var straight := heading.normalized().dot(d0.normalized()) if d0.length() > 0.01 else 0.0
		var w := 1.0 + straight * 1.5 + (1.5 if SPEED.get(e.cls, 12.0) >= 17.0 else 0.0)
		opts.append([maxf(w, 0.1), ei, fwd])
	if opts.is_empty():
		var e: Dictionary = edges[from_e]
		return [from_e, e.a == at_node]
	var tot := 0.0
	for o in opts: tot += float(o[0])
	var r := _rng.randf() * tot
	for o in opts:
		r -= float(o[0])
		if r <= 0.0: return [o[1], o[2]]
	return [opts[0][1], opts[0][2]]

# ------------------------------------------------------------------ a patrol
class Patrol:
	var car: Car
	var crew: Array = []        # NPCs
	var edge := 0
	var fwd := true
	var s := 0.0                # metres along the edge in the travel direction
	var phys := false
	var state := "patrol"       # patrol, wary (slowing, staring), stop (pulled up, crew looking), fight, search
	var state_t := 0.0
	var stuck_t := 0.0
	var seen_at := Vector3.ZERO
	var backing := 0.0          # turning round (a dead end, or overshot): reversing on the opposite lock

func _edge_point(e: Dictionary, fwd: bool, s: float) -> Array:
	## [position, direction] at s metres along an edge travelled fwd (or backwards)
	var pts: PackedVector3Array = e.pts
	var cum: PackedFloat32Array = e.cum
	var L: float = cum[cum.size() - 1]
	var u := clampf(s if fwd else L - s, 0.0, L)
	var i := cum.bsearch(u)
	i = clampi(i, 1, pts.size() - 1)
	var t := (u - cum[i - 1]) / maxf(cum[i] - cum[i - 1], 0.001)
	var p := pts[i - 1].lerp(pts[i], t)
	var d := (pts[i] - pts[i - 1]).normalized()
	if not fwd: d = -d
	return [p, d]

func _edge_len(e: Dictionary) -> float:
	var cum: PackedFloat32Array = e.cum
	return cum[cum.size() - 1]

## Along the route from a patrol's spot: the point `ahead` metres on (crossing into the next edges as it goes;
## the choice at each junction is made once and kept)
var _plan := {}                 # patrol -> [[edge, fwd], ...] the edges after this one
func _ahead(pt: Patrol, ahead: float) -> Array:
	var e: Dictionary = edges[pt.edge]
	var s := pt.s + ahead
	var L := _edge_len(e)
	if s <= L: return _edge_point(e, pt.fwd, s)
	var plan: Array = _plan.get(pt, [])
	var cur := pt.edge; var cf := pt.fwd
	var k := 0
	while s > L:
		s -= L
		if k >= plan.size():
			var node: int = (edges[cur].b if cf else edges[cur].a)
			var hd: Vector3 = _edge_point(edges[cur], cf, L)[1]
			plan.append(_next_edge(node, cur, hd))
		cur = plan[k][0]; cf = plan[k][1]
		L = _edge_len(edges[cur])
		k += 1
		if k > 40: break
	_plan[pt] = plan
	return _edge_point(edges[cur], cf, minf(s, L))

func _advance(pt: Patrol, ds: float) -> void:
	pt.s += ds
	var L := _edge_len(edges[pt.edge])
	while pt.s > L:
		pt.s -= L
		var plan: Array = _plan.get(pt, [])
		var nx: Array
		if plan.is_empty():
			var node: int = (edges[pt.edge].b if pt.fwd else edges[pt.edge].a)
			nx = _next_edge(node, pt.edge, _edge_point(edges[pt.edge], pt.fwd, L)[1])
		else:
			nx = plan.pop_front()
		pt.edge = nx[0]; pt.fwd = nx[1]
		L = _edge_len(edges[pt.edge])

## Keep left: the point offset into the left lane (we drive on the left)
func _lane(p: Vector3, d: Vector3, e: Dictionary) -> Vector3:
	if e.oneway: return p
	var left := Vector3.UP.cross(d).normalized()      # (looking along d, +X of a car facing d is its left)
	# 0.2.90: a roadblock across this lane: through the gap in the other one
	if RoadWrecks.inst and RoadWrecks.inst.blocked(p + left * 1.7, 2.0): return p - left * 1.7
	return p + left * 1.7

# ------------------------------------------------------------------ spawning and dropping
## 0.2.117: timed (Prof "bandits")
func _process(dt: float) -> void:
	var _pt := Prof.t()
	_process_timed(dt)
	Prof.add("bandits", _pt)

func _process_timed(dt: float) -> void:
	if not enabled or edges.is_empty() or main.player == null: return
	if main.net and not main.net.runs_world(): return
	if main.forge and main.forge.active: return
	var me: Vector3 = main.player.global_position
	_spawn_t -= dt
	if _spawn_t <= 0.0:
		_spawn_t = _rng.randf_range(45.0, 140.0)
		if patrols.size() < MAX_PATROLS: _spawn(me)
	for pt in patrols.duplicate():
		if not is_instance_valid(pt.car):
			_drop(pt)
			continue
		var d := Vector2(pt.car.global_position.x - me.x, pt.car.global_position.z - me.z).length()
		var crew_out := false
		for n in pt.crew:
			if is_instance_valid(n) and not n.dead and n.ride_car == null: crew_out = true
		if d > DROP_R and not crew_out:
			_drop(pt)
			continue
		_tick(pt, dt, d)

func _spawn(me: Vector3, dmin := SPAWN_MIN, dmax := SPAWN_MAX) -> void:
	# a random spot on the network the right distance off
	# the edges with a point in the ring
	var cand := []
	for k in edges.size():
		var pts: PackedVector3Array = edges[k].pts
		for q in [pts[0], pts[pts.size() / 2], pts[pts.size() - 1]]:
			var dd := Vector2(q.x - me.x, q.z - me.z).length()
			if dd > dmin - 300.0 and dd < dmax + 300.0:
				cand.append(k)
				break
	if cand.is_empty(): return
	for tries in 200:
		var ei: int = cand[_rng.randi_range(0, cand.size() - 1)]
		var e: Dictionary = edges[ei]
		var L := _edge_len(e)
		var s := _rng.randf() * L
		var fwd: bool = (not e.oneway and _rng.randf() < 0.5) or bool(e.oneway)
		var ep := _edge_point(e, fwd, s)
		var p: Vector3 = ep[0]
		var dist := Vector2(p.x - me.x, p.z - me.z).length()
		if dist < dmin or dist > dmax: continue
		var pt := Patrol.new()
		pt.edge = ei; pt.fwd = fwd; pt.s = s
		var ute := _rng.randf() < 0.65 or OS.get_environment("BANDIT_UTE") != ""
		var kind: String = (UTES if ute else SEDANS)[_rng.randi() % (UTES if ute else SEDANS).size()]
		var design := VehicleSpecs.default_design(kind)
		design["gearbox"] = "auto3"
		if ute: design["gun_mount"] = true; design["mount_ammo"] = 250
		var car: Car = main.spawn_vehicle(kind, p + Vector3(0, 1.0, 0), atan2((ep[1] as Vector3).x, (ep[1] as Vector3).z), design)
		car.set_meta("bandit", true)
		car.ai = true
		car.gear = 3
		pt.car = car
		car.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		car.freeze = true
		# the crew: a driver, often a passenger, the gunner on a ute
		await get_tree().process_frame
		var seats := [0]
		if _rng.randf() < 0.7 and car.has_seat(1): seats.append(1)
		if car.has_seat(2): seats.append(2)
		for i in seats:
			var n := NPC.new()
			n.kind = "scav"
			n.bandit = true
			main.add_child(n)
			n.global_position = car.seat_world(i)
			n.ride(car, i)
			n.state = "patrol"
			pt.crew.append(n)
		patrols.append(pt)
		print("BANDITS patrol out: %s, %d aboard, %.0f m off on a %s" % [kind, pt.crew.size(), dist, e.cls])
		return

func _drop(pt: Patrol) -> void:
	patrols.erase(pt)
	_plan.erase(pt)
	for n in pt.crew:
		if is_instance_valid(n): n.queue_free()
	if is_instance_valid(pt.car) and not (pt.car.driver is Player) and pt.car.passenger == null and pt.car.gunner == null:
		pt.car.queue_free()

# ------------------------------------------------------------------ driving and minding
func _crew_alive(pt: Patrol) -> Array:
	var out := []
	for n in pt.crew:
		if is_instance_valid(n) and not n.dead: out.append(n)
	return out

func _tick(pt: Patrol, dt: float, d: float) -> void:
	var car := pt.car
	var crew := _crew_alive(pt)
	var drv = car.driver
	if crew.is_empty() or drv is Player:
		# all dead, or you've taken it: it's just a car now
		car.ai = false
		if pt.phys == false: _go_phys(pt, true)
		patrols.erase(pt)
		_plan.erase(pt)
		return
	var nobody_driving: bool = drv == null or not (drv is NPC) or drv.dead
	# what they've seen between them
	var sus := 0.0
	var seen := Vector3.ZERO
	for n in crew:
		if n.suspicion > sus:
			sus = n.suspicion
			seen = n.last_seen
	pt.state_t -= dt
	match pt.state:
		"patrol":
			if sus > 0.35:
				pt.state = "wary"; pt.state_t = 6.0; pt.seen_at = seen
		"wary":
			if sus >= 1.0:
				_fight(pt, crew)
			elif sus > 0.6:
				pt.state = "stop"; pt.state_t = 25.0; pt.seen_at = seen
			elif pt.state_t <= 0.0 and sus < 0.25:
				pt.state = "patrol"
		"stop":
			# pulled up: the passengers get out and look where it was (the driver and gunner stay put)
			if absf(car.linear_velocity.length()) < 1.5:
				for n in crew:
					if n.ride_car and n.ride_seat == 1:
						n.dismount()
						n.state = "search"; n.goal = pt.seen_at; n.goal_t = 20.0; n.last_seen = pt.seen_at
			if sus >= 1.0: _fight(pt, crew)
			elif pt.state_t <= 0.0: _regroup(pt, crew)
		"fight":
			var anyone := false
			for n in crew:
				if n.state == "combat" or n.suspicion > 0.5: anyone = true
			if not anyone and pt.state_t <= 0.0: _regroup(pt, crew)
		"search":
			if sus >= 1.0: _fight(pt, crew)
			elif pt.state_t <= 0.0: _regroup(pt, crew)
	# the gunner: on the gun when there's a fight
	for n in crew:
		if n.ride_car == car and n.ride_seat == 2 and car.mount:
			_gunner(pt, n, dt)
	# the car: virtual far off, a real car near
	var want_phys := d < PHYS_R
	if want_phys != pt.phys: _go_phys(pt, want_phys)
	var e: Dictionary = edges[pt.edge]
	var v_road: float = SPEED.get(e.cls, 14.0)
	if pt.state == "wary": v_road = minf(v_road, 6.0)
	if pt.state in ["stop", "fight", "search"] or nobody_driving: v_road = 0.0
	if not pt.phys:
		_advance(pt, v_road * dt)
		var ep := _edge_point(edges[pt.edge], pt.fwd, pt.s)
		var p := _lane(ep[0], ep[1], edges[pt.edge])
		var dir: Vector3 = ep[1]
		p.y = main.height_at(p.x, p.z) + 0.9
		car.global_transform = Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.z)), p)
		return
	_drive(pt, dt, v_road)

func _fight(pt: Patrol, crew: Array) -> void:
	pt.state = "fight"; pt.state_t = 20.0
	for n in crew:
		if n.state != "combat": n._alert()
		if n.ride_car and n.ride_seat != 2 and n.ride_seat != 0: n.dismount()
	# the driver gets out too once they've stopped (a ute keeps its gunner up)
	var drv = pt.car.driver
	if drv is NPC and pt.car.mount == null:
		get_tree().create_timer(2.5).timeout.connect(func():
			if is_instance_valid(drv) and drv.ride_car: drv.dismount())

func _regroup(pt: Patrol, crew: Array) -> void:
	# back in and on their way: whoever's out walks back and gets in
	var back := true
	for n in crew:
		if n.ride_car == null:
			back = false
			if n.state != "combat":
				n.goal = pt.car.global_position; n.goal_t = 10.0; n.state = "search"
				if n.global_position.distance_to(pt.car.global_position) < 4.0:
					for i in 3:
						if pt.car.has_seat(i) and pt.car.occupant(i) == null and not (i == 0 and pt.car.driver != null):
							n.ride(pt.car, i)
							n.state = "patrol"
							break
	if back:
		pt.state = "patrol"
		for n in crew: n.suspicion = minf(n.suspicion, 0.2)
	else:
		pt.state = "search"; pt.state_t = 8.0

func _gunner(pt: Patrol, n, dt: float) -> void:
	var m: MountedGun = pt.car.mount
	var p = main.player
	if p == null or p.dead: return
	var tgt: Vector3 = (p.vehicle.global_position + Vector3(0, 1.0, 0)) if p.vehicle else p.global_position + Vector3(0, 1.1 if not p.crouching else 0.7, 0)
	var o: Vector3 = m.yaw_pivot.global_position
	if pt.state == "fight" and n.vis > 0.0:
		# lead a moving target a little
		var pv: Vector3 = (p.vehicle as RigidBody3D).linear_velocity if p.vehicle else p.velocity
		var tof := o.distance_to(tgt) / 850.0
		# 0.2.120: as shaky as the gunner's eyes: just spotted you, in the dark, half seen
		m.aim((tgt + pv * tof + n._aim_off * clampf(o.distance_to(tgt) / 20.0, 0.5, 2.2) * 0.7) - o, dt)
		var on: bool = (-m.gun.muzzle.global_basis.z).angle_to((tgt - o).normalized()) < 0.12
		n.burst_t -= dt
		if on and n.burst_t <= 0.0:
			if m.trigger((0.012 + o.distance_to(tgt) * 0.00012) * n.spread_k()):
				n.burst += 1
				if n.burst % 3 == 0: n.aim_wander(o.distance_to(tgt))
				if n.burst > _rng.randi_range(5, 12):
					n.burst = 0
					n.burst_t = _rng.randf_range(0.8, 1.8)
		if m.gun.ammo <= 0: m.belt_in(250)
	else:
		# scanning ahead and to the sides
		var look: Vector3 = pt.car.global_basis.z.rotated(Vector3.UP, sin(Time.get_ticks_msec() * 0.0004 + float(n.look_seed % 100)) * 1.4)
		if pt.state in ["wary", "stop", "search"]: look = pt.seen_at - o
		m.aim(look, dt * 0.4)

func _go_phys(pt: Patrol, on: bool) -> void:
	pt.phys = on
	var car := pt.car
	if on:
		var p := car.global_position
		car.global_position = Vector3(p.x, main.height_at(p.x, p.z) + 1.2, p.z)
		car.freeze = false
		car.set_meta("auto_frozen", false)
		var e: Dictionary = edges[pt.edge]
		var v: float = SPEED.get(e.cls, 14.0) if pt.state == "patrol" else 0.0
		car.linear_velocity = car.global_basis.z * v * 0.8
	else:
		# back to being moved along the road: from the nearest point on its edge
		car.freeze = true
		pt.s = _nearest_s(edges[pt.edge], pt.fwd, car.global_position)

func _nearest_s(e: Dictionary, fwd: bool, p: Vector3) -> float:
	var pts: PackedVector3Array = e.pts
	var cum: PackedFloat32Array = e.cum
	var best := 0.0; var bd := INF
	for i in range(1, pts.size()):
		var q := Geometry3D.get_closest_point_to_segment(p, pts[i - 1], pts[i])
		var dd := q.distance_to(p)
		if dd < bd:
			bd = dd
			best = cum[i - 1] + q.distance_to(pts[i - 1])
	var L := _edge_len(e)
	return best if fwd else L - best

func _drive(pt: Patrol, dt: float, v_road: float) -> void:
	var car := pt.car
	var v := car.linear_velocity.dot(car.global_basis.z)
	# where it is on the route: keep the arc position in step with the car
	var e: Dictionary = edges[pt.edge]
	var ns := _nearest_s(e, pt.fwd, car.global_position)
	if ns > pt.s - 5.0: pt.s = ns
	if pt.s >= _edge_len(e) - 0.5: _advance(pt, 0.6)
	# the bends ahead set the speed: the sharpest turn in the next 30-60 m
	var look := clampf(v * 2.2, 10.0, 60.0)
	var a0: Array = _ahead(pt, 0.0)
	var a1: Array = _ahead(pt, look * 0.5)
	var a2: Array = _ahead(pt, look)
	var turn := (a0[1] as Vector3).angle_to(a2[1] as Vector3)
	var v_curve := sqrt(3.6 * maxf(look, 5.0) / maxf(turn, 0.05))
	var v_t := minf(v_road, v_curve)
	if RoadWrecks.inst and RoadWrecks.inst.blocked(a2[0], 25.0): v_t = minf(v_t, 6.0)      # weaving a roadblock
	# steer for a point in the left lane a little ahead (pure pursuit)
	var la := clampf(6.0 + v * 0.55, 6.0, 22.0)
	var tp: Array = _ahead(pt, la)
	var target := _lane(tp[0], tp[1], e)
	var l := car.to_local(target)
	var ang_full := atan2(l.x, l.z)
	# the road's behind or right round to the side (a dead end, a hairpin, overshot): turn round in a few goes,
	# back up on the opposite lock, then forward on full lock
	if pt.backing > 0.0:
		pt.backing -= dt
		car.gear = 0
		car.ai_steer = -signf(ang_full)
		car.ai_thr = 0.45; car.ai_brk = 0.0
		if pt.backing <= 0.0 or absf(ang_full) < 0.6: pt.backing = 0.0; car.gear = 3
		return
	if absf(ang_full) > 1.4 and v_t > 0.5:
		if v > 2.0:
			car.ai_thr = 0.0; car.ai_brk = 0.8; car.ai_steer = signf(ang_full)
		else:
			pt.backing = 2.2
		return
	car.gear = 3
	var ang := atan2(l.x, maxf(l.z, 0.5))
	car.ai_steer = clampf(ang * 2.2, -1.0, 1.0)
	# speed: throttle and brake on the error; slow right down while it's pointed well off the road
	if absf(ang) > 0.5: v_t = minf(v_t, 5.0)
	var err := v_t - v
	car.ai_thr = clampf(err * 0.22 + 0.05, 0.0, 1.0) if v_t > 0.5 else 0.0
	car.ai_brk = clampf(-err * 0.18, 0.0, 1.0) if v_t > 0.5 else (0.8 if v > 0.3 else 0.3)
	# off the road or stuck against something: back to the road
	var off := Vector2(car.global_position.x - (a0[0] as Vector3).x, car.global_position.z - (a0[0] as Vector3).z).length()
	if v_t > 2.0 and v < 1.0: pt.stuck_t += dt
	else: pt.stuck_t = maxf(pt.stuck_t - dt, 0.0)
	if (pt.stuck_t > 6.0 or off > 25.0) and car.global_position.distance_to(main.player.global_position) > 90.0:
		pt.stuck_t = 0.0
		var p: Vector3 = _lane(a1[0], a1[1], e)
		car.global_transform = Transform3D(Basis(Vector3.UP, atan2((a1[1] as Vector3).x, (a1[1] as Vector3).z)), Vector3(p.x, main.height_at(p.x, p.z) + 1.2, p.z))
		car.linear_velocity = Vector3.ZERO
		car.angular_velocity = Vector3.ZERO
