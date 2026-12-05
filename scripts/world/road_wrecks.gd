class_name RoadWrecks
extends Node3D
## 0.2.90: the main roads show what's out there. Fixed for every game (seeded off the patrol road graph):
##   wrecks       burnt-out cars pushed off onto the verge every km or so, charred and rusting, some on their roofs
##   roadblocks   bandit checkpoints: burnt cars dragged across one lane, then the other lane 25 m on (a chicane
##                you have to weave through slowly), drums and tyres stacked between, mostly near the camps
## Built only near you (BUILD_R), dropped when you leave. The patrols know the roadblocks: they slow down and weave
## through the gap (Bandits asks blocked()).

static var inst: RoadWrecks
var main
const BUILD_R := 650.0
const DROP_R := 850.0
const ROADBLOCKS := 10
var sites: Array = []                  # {pos, yaw, kind: "wreck"/"block", seed, built}
var _blocks: Array = []                # [Vector3 centre, radius] of every piece across a lane
var _t := 0.0
var _picked := false
var _wait := 0
static var _burnt: StandardMaterial3D

func setup(m) -> void:
	main = m
	inst = self

func _pick() -> void:
	var B: Bandits = main.bandits
	if B == null or B.edges.is_empty(): return
	var rng := RandomNumberGenerator.new()
	rng.seed = 4114
	var camps: Array = []
	if main.camps: for s in main.camps.sites: camps.append(s.pos)
	var cands: Array = []        # roadblock candidates: [score, edge, s]
	for ei in B.edges.size():
		var e: Dictionary = B.edges[ei]
		var cum: PackedFloat32Array = e.cum
		var L: float = cum[cum.size() - 1]
		if L < 120.0: continue
		var s := rng.randf_range(200.0, 900.0)
		while s < L - 60.0:
			var pd := _at(e, s)
			var p: Vector3 = pd[0]
			var d: Vector3 = pd[1]
			var left := Vector3.UP.cross(d).normalized()
			if rng.randf() < 0.3:
				# a wreck on the verge, either side, nose off at an angle
				var side := 1.0 if rng.randf() < 0.5 else -1.0
				var q := p + left * side * rng.randf_range(6.0, 8.5)
				sites.append({"pos": q, "yaw": atan2(d.x, d.z) + rng.randf_range(-0.6, 0.6) + (PI if rng.randf() < 0.5 else 0.0),
					"kind": "wreck", "seed": rng.randi(), "built": null})
			# roadblock candidates: straight-ish, not one-way, near a camp best
			if not e.oneway and s > 80.0 and s < L - 80.0:
				var d2: Vector3 = _at(e, s + 30.0)[1]
				if d.angle_to(d2) < 0.15:
					var near := 1e9
					for c in camps: near = minf(near, Vector2(c.x - p.x, c.z - p.z).length())
					cands.append([near + rng.randf() * 1500.0, ei, s])
			s += rng.randf_range(700.0, 1500.0)
	cands.sort_custom(func(a, b): return a[0] < b[0])
	var picked: Array = []
	for c in cands:
		if picked.size() >= ROADBLOCKS: break
		var e: Dictionary = B.edges[c[1]]
		var pd := _at(e, float(c[2]))
		var p: Vector3 = pd[0]
		var ok := true
		for q in picked: if q.distance_to(p) < 3000.0: ok = false
		if not ok: continue
		picked.append(p)
		var d: Vector3 = pd[1]
		var left := Vector3.UP.cross(d).normalized()
		var p2: Vector3 = _at(e, float(c[2]) + 25.0)[0]
		sites.append({"pos": p, "p2": p2, "dir": d, "left": left, "kind": "block", "seed": rng.randi(), "built": null})
		# the pieces across the lanes (for the patrols): the first in the left lane (a->b), the second in the right
		_blocks.append([p + left * 1.8, 3.2])
		_blocks.append([p2 - left * 1.8, 3.2])
	print("ROADSIDE %d wrecks, %d roadblocks" % [sites.filter(func(x): return x.kind == "wreck").size(), picked.size()])

func _at(e: Dictionary, s: float) -> Array:
	var pts: PackedVector3Array = e.pts
	var cum: PackedFloat32Array = e.cum
	for i in range(1, pts.size()):
		if cum[i] >= s:
			var t := (s - cum[i - 1]) / maxf(cum[i] - cum[i - 1], 0.001)
			return [pts[i - 1].lerp(pts[i], t), (pts[i] - pts[i - 1]).normalized()]
	return [pts[pts.size() - 1], (pts[pts.size() - 1] - pts[pts.size() - 2]).normalized()]

## Is there a roadblock piece within r of p (Bandits: pick the other lane)
func blocked(p: Vector3, r := 0.0) -> bool:
	for b in _blocks:
		var c: Vector3 = b[0]
		if Vector2(c.x - p.x, c.z - p.z).length() < float(b[1]) + r: return true
	return false

## 0.2.117: timed (Prof "wrecks")
func _process(dt: float) -> void:
	var _pt := Prof.t()
	_process_timed(dt)
	Prof.add("wrecks", _pt)

func _process_timed(dt: float) -> void:
	_t -= dt
	if _t > 0.0 or main == null or main.player == null: return
	_t = 1.0
	if not _picked:
		# after the camps have their sites (the roadblocks go near them) and the patrols their roads
		_wait += 1
		if (main.camps and main.camps.sites.is_empty() and _wait < 12) or (main.bandits == null or main.bandits.edges.is_empty()) and _wait < 12: return
		_picked = true
		_pick()
	var me: Vector3 = main.player.vehicle.global_position if main.player.vehicle else main.player.global_position
	# 0.2.91: flying the Forge, it's where the camera is (the camps and roadblocks never came up under you)
	if main.forge and main.forge.active and main.get_viewport().get_camera_3d():
		me = main.get_viewport().get_camera_3d().global_position
	for s in sites:
		var d: float = Vector2(s.pos.x - me.x, s.pos.z - me.z).length()
		if d < BUILD_R and s.built == null:
			_build(s)
		elif d > DROP_R and s.built != null:
			(s.built as Node).queue_free()
			s.built = null

func _build(s: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(s.seed)
	var root := Node3D.new()
	add_child(root)
	s.built = root
	var cat: Dictionary = Car.catalog()
	var keys: Array = cat.keys().filter(func(k): return not str(k).begins_with("boat") and cat[k].has("glb"))
	if s.kind == "wreck":
		var w: Node3D = _wreck(str(keys[rng.randi() % keys.size()]), s.pos, float(s.yaw), rng.randf() < 0.15)
		if w: root.add_child(w)
		return
	# a roadblock: a burnt car across each lane in turn, drums and tyres filling round them
	var d: Vector3 = s.dir
	var left: Vector3 = s.left
	var cross := atan2(left.x, left.z)
	for k in 2:
		var c: Vector3 = (s.pos as Vector3) + left * 1.8 if k == 0 else (s.p2 as Vector3) - left * 1.8
		var w: Node3D = _wreck(str(keys[rng.randi() % keys.size()]), c, cross + rng.randf_range(-0.3, 0.3), false)
		if w: root.add_child(w)
		var sd := left if k == 0 else -left
		# out onto the verge so nobody goes round the outside
		for j in 3:
			main.camps._place(root, ["props:drum1", "props:drum2", "props:tyre"][rng.randi() % 3], c + sd * (3.6 + j * 1.1) + d * rng.randf_range(-0.6, 0.6), rng.randf() * TAU, true)
		for lvl in rng.randi_range(2, 4):
			main.camps._place(root, "props:tyre", c + sd * 7.5, rng.randf() * TAU, true, lvl - 1)
	main.camps._place(root, "props:barrier", (s.pos as Vector3).lerp(s.p2, 0.5) + left * 6.5, cross, true)

## A burnt-out car: the body shell sat on its belly (or its roof), black and rust
func _wreck(kind: String, p: Vector3, yaw: float, roof: bool) -> Node3D:
	var w: Node3D = main.camps._wreck(kind, p, yaw)
	if w == null: return null
	if _burnt == null:
		_burnt = StandardMaterial3D.new()
		var nt := NoiseTexture2D.new()
		var fn := FastNoiseLite.new()
		fn.frequency = 0.04
		fn.fractal_octaves = 4
		nt.noise = fn
		var gr := Gradient.new()
		gr.set_color(0, Color(0.03, 0.028, 0.026))
		gr.set_color(1, Color(0.34, 0.16, 0.07))
		gr.add_point(0.45, Color(0.09, 0.075, 0.065))
		gr.add_point(0.7, Color(0.22, 0.1, 0.05))
		nt.color_ramp = gr
		nt.width = 256; nt.height = 256
		nt.seamless = true
		_burnt.albedo_texture = nt
		_burnt.uv1_triplanar = true
		_burnt.uv1_scale = Vector3(0.7, 0.7, 0.7)
		_burnt.roughness = 0.95
		_burnt.metallic = 0.35
	for mi in w.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = _burnt
	if roof:
		# turned over about its length: lifted so the roof sits on the ground where its belly did
		var bb := Gun._aabb(w)
		w.transform = Transform3D(w.transform.basis * Basis(Vector3.FORWARD, PI), w.transform.origin + Vector3(0, bb.end.y + bb.position.y + 0.15, 0))
	return w
