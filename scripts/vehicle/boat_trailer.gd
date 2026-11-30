class_name BoatTrailer
extends RigidBody3D
## 0.2.85: a boat trailer. Small (one axle, tinnies and punts to ~5 m) or big (tandem axles, boats to ~8 m).
## Wheels on rays (springs, dampers, tyre grip sideways, rolling along), a jockey wheel at the front when it's off the
## car, carpeted bunks and keel rollers the boat sits on, and a winch post at the front.
## Towing: a car needs a tow bar and ball (fitted from the inventory or the Forge). Back the ball up to the coupling
## and use the coupling (look at it): it drops on the ball, a ball joint, free to swing and pitch like the real thing.
## The boat: sat on the bunks with its bow at the winch, clip the winch strap on its bow eye (look at the winch): the
## winch winds it up to the post and holds it there, its one point at the front. Tie-down straps (the ratchet straps)
## over the stern hold the rest, wherever you lay them. Back it down a ramp into the water, unclip, and it floats off.

const SIZES := {
	"small": {"L": 4.4, "W": 1.75, "kg": 260.0, "axles": [0.0], "r": 0.29, "bunk": 3.2, "drawbar": 1.5},
	"large": {"L": 7.6, "W": 2.3, "kg": 950.0, "axles": [-0.45, 0.45], "r": 0.33, "bunk": 6.0, "drawbar": 1.8},
}
var size := "small"
var spec: Dictionary
var car: Car = null            # what it's hitched to
var joint: PinJoint3D = null
var boat: Boat = null          # what the winch strap's clipped to
var winch_len := 0.0
var winch_joint: PinJoint3D = null
var wheels: Array = []         # {mount: Vector3 local, r, spin, node}
var coupling := Vector3.ZERO   # local
var winch_pt := Vector3.ZERO   # local, where the strap leaves the winch
var bunk_y := 0.0
var _line: MeshInstance3D
var _im: ImmediateMesh

func _init(sz := "small") -> void:
	size = sz if SIZES.has(sz) else "small"
	spec = SIZES[size]

func _ready() -> void:
	add_to_group("trailers")
	add_to_group("physgun")
	var L: float = spec.L; var W: float = spec.W
	mass = float(spec.kg)
	coupling = Vector3(0, 0.22, L * 0.5 + float(spec.drawbar))
	bunk_y = 0.36 if size == "small" else 0.45
	winch_pt = Vector3(0, bunk_y + 0.55, L * 0.5 + 0.15)
	add_child(make_look())
	# collision: the frame, the two bunks, the drawbar, the winch post
	for b in _shapes():
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new(); bs.size = b[1]
		cs.shape = bs
		cs.position = b[0]
		add_child(cs)
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, 0.15, 0.25)
	continuous_cd = true
	can_sleep = false
	for az in spec.axles:
		for side in [-1.0, 1.0]:
			wheels.append({"mount": Vector3(side * (W * 0.5 + 0.08), 0.35, float(az)), "r": float(spec.r), "spin": 0.0, "node": null, "comp": 0.0})
	var look: Node3D = get_node("Look")
	for w in wheels:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new(); cm.top_radius = w.r; cm.bottom_radius = w.r; cm.height = 0.19; cm.radial_segments = 18
		mi.mesh = cm
		mi.material_override = BoatGen.mat("tyre", Color(0.06, 0.06, 0.06), 0.0, 0.9)
		var hub := MeshInstance3D.new()
		var hm := CylinderMesh.new(); hm.top_radius = w.r * 0.55; hm.bottom_radius = w.r * 0.55; hm.height = 0.2
		hub.mesh = hm
		hub.material_override = BoatGen.mat("rim", Color(0.75, 0.76, 0.78), 0.8, 0.3)
		mi.add_child(hub)
		var holder := Node3D.new()
		holder.position = Vector3(w.mount.x, 0.0, w.mount.z)
		holder.add_child(mi)
		mi.rotation.z = PI * 0.5
		look.add_child(holder)
		w.node = holder
	_im = ImmediateMesh.new()
	_line = MeshInstance3D.new()
	_line.mesh = _im
	_line.top_level = true
	var lm := StandardMaterial3D.new(); lm.albedo_color = Color(0.9, 0.75, 0.1); lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_line.material_override = lm
	add_child(_line)

## the look (also the Forge's ghost): galvanised frame, drawbar, bunks, rollers, winch post and winch, mudguards
func make_look() -> Node3D:
	var L: float = spec.L; var W: float = spec.W
	var root := Node3D.new()
	root.name = "Look"
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var galv := Color(0.68, 0.7, 0.7)
	var by := 0.36 if size == "small" else 0.45
	var dbl: float = spec.drawbar
	# main rails and cross members
	for side in [-1.0, 1.0]:
		BoatGen._box(st, Vector3(side * W * 0.38, 0.2, 0), Vector3(0.08, 0.1, L), galv)
	for k in 5:
		BoatGen._box(st, Vector3(0, 0.2, lerpf(-L * 0.45, L * 0.45, k / 4.0)), Vector3(W * 0.8, 0.07, 0.07), galv)
	# A-frame drawbar to the coupling
	for side in [-1.0, 1.0]:
		var a := Vector3(side * W * 0.38, 0.2, L * 0.5); var b := Vector3(0, 0.22, L * 0.5 + dbl)
		var m := (a + b) * 0.5
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new(); bm.size = Vector3(0.08, 0.1, a.distance_to(b))
		mi.mesh = bm
		mi.position = m
		mi.rotation.y = atan2(b.x - a.x, b.z - a.z)
		mi.material_override = BoatGen.mat("galv", galv, 0.6, 0.45)
		root.add_child(mi)
	BoatGen._box(st, Vector3(0, 0.21, L * 0.5 + dbl * 0.5), Vector3(0.1, 0.1, dbl), galv)
	BoatGen._box(st, Vector3(0, 0.25, L * 0.5 + dbl), Vector3(0.14, 0.12, 0.32), Color(0.2, 0.2, 0.2))      # the coupling
	# bunks (timber, carpeted) and keel rollers
	for side in [-1.0, 1.0]:
		BoatGen._box(st, Vector3(side * W * 0.22, by, -L * 0.04), Vector3(0.12, 0.08, float(spec.bunk)), Color(0.18, 0.2, 0.24))
		for k in 3:
			BoatGen._box(st, Vector3(side * W * 0.22, (by + 0.2) * 0.5, lerpf(-L * 0.35, L * 0.3, k / 2.0)), Vector3(0.06, by - 0.2, 0.06), galv)
	for k in 4:
		var rl := MeshInstance3D.new()
		var cm := CylinderMesh.new(); cm.top_radius = 0.07; cm.bottom_radius = 0.07; cm.height = 0.26
		rl.mesh = cm
		rl.rotation.z = PI * 0.5
		rl.position = Vector3(0, by - 0.1 + k * 0.02, lerpf(-L * 0.4, L * 0.35, k / 3.0))
		rl.material_override = BoatGen.mat("roller", Color(0.8, 0.4, 0.05), 0.0, 0.6)
		root.add_child(rl)
	# winch post, winch drum and handle
	BoatGen._box(st, Vector3(0, (by + 0.75) * 0.5, L * 0.5 + 0.3), Vector3(0.09, by + 0.75 - 0.2, 0.09), galv)
	BoatGen._box(st, Vector3(0, by + 0.55, L * 0.5 + 0.38), Vector3(0.22, 0.16, 0.18), Color(0.15, 0.15, 0.17))
	BoatGen._box(st, Vector3(0.16, by + 0.55, L * 0.5 + 0.38), Vector3(0.04, 0.04, 0.22), Color(0.1, 0.1, 0.1))
	BoatGen._box(st, Vector3(0, by + 0.45, L * 0.5 + 0.18), Vector3(0.16, 0.14, 0.06), Color(0.1, 0.1, 0.1))         # the bow stop
	# mudguards and tail lights
	for az in spec.axles:
		for side in [-1.0, 1.0]:
			BoatGen._box(st, Vector3(side * (W * 0.5 + 0.08), float(spec.r) + 0.1, float(az)), Vector3(0.28, 0.03, float(spec.r) * 2.4), galv)
	for side in [-1.0, 1.0]:
		BoatGen._box(st, Vector3(side * W * 0.45, 0.3, -L * 0.5 - 0.05), Vector3(0.2, 0.1, 0.05), Color(0.7, 0.05, 0.05))
	BoatGen._box(st, Vector3(0, 0.22, -L * 0.5 - 0.05), Vector3(W * 0.95, 0.06, 0.05), galv)
	# the jockey wheel by the coupling
	BoatGen._box(st, Vector3(0.12, 0.05, L * 0.5 + dbl * 0.55), Vector3(0.06, 0.4, 0.06), galv)
	var mi2 := MeshInstance3D.new()
	mi2.mesh = st.commit()
	mi2.material_override = BoatGen.mat("vc", Color.WHITE, 0.55, 0.45)
	root.add_child(mi2)
	return root

func _shapes() -> Array:
	var L: float = spec.L; var W: float = spec.W
	var by := bunk_y
	var out := []
	out.append([Vector3(0, 0.2, 0), Vector3(W * 0.84, 0.1, L)])
	for side in [-1.0, 1.0]:
		out.append([Vector3(side * W * 0.22, by, -L * 0.04), Vector3(0.14, 0.1, float(spec.bunk))])
	out.append([Vector3(0, 0.22, L * 0.5 + float(spec.drawbar) * 0.5), Vector3(0.2, 0.12, float(spec.drawbar))])
	out.append([Vector3(0, by + 0.35, L * 0.5 + 0.3), Vector3(0.12, 0.7, 0.12)])
	return out

# ------------------------------------------------------------------ the tow ball on a car
## where a car's tow ball sits (car local): behind its rearmost box, at the chassis
static func tow_ball_local(c: Car) -> Vector3:
	if c.has_meta("tow_ball"): return c.get_meta("tow_ball")
	var minz := 0.0
	for ch in c.get_children():
		if ch is CollisionShape3D and (ch as CollisionShape3D).shape is BoxShape3D:
			var b := (ch as CollisionShape3D).shape as BoxShape3D
			minz = minf(minz, (ch as CollisionShape3D).position.z - b.size.z * 0.5)
	var p := Vector3(0, float(c.design.ride) + 0.18, minz - 0.24)
	c.set_meta("tow_ball", p)
	return p

static func has_towbar(c) -> bool:
	return c is Car and bool((c as Car).design.get("towbar", false))

## bolts a tow bar and ball on (the look; design.towbar says it's there, saved with the car)
static func fit_towbar(c: Car) -> void:
	c.design["towbar"] = true
	if c.get_node_or_null("Towbar"): return
	var p := tow_ball_local(c)
	var n := Node3D.new()
	n.name = "Towbar"
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	BoatGen._box(st, p + Vector3(0, -0.05, 0.2), Vector3(0.07, 0.07, 0.42), Color(0.12, 0.12, 0.12))
	BoatGen._box(st, p + Vector3(0, -0.02, 0.0), Vector3(0.1, 0.03, 0.12), Color(0.15, 0.15, 0.15))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = BoatGen.mat("vc", Color.WHITE, 0.5, 0.5)
	n.add_child(mi)
	var ball := MeshInstance3D.new()
	var sm := SphereMesh.new(); sm.radius = 0.025; sm.height = 0.05
	ball.mesh = sm
	ball.position = p + Vector3(0, 0.03, 0)
	ball.material_override = BoatGen.mat("ball", Color(0.8, 0.8, 0.82), 0.9, 0.2)
	n.add_child(ball)
	c.add_child(n)

static func remove_towbar(c: Car) -> void:
	c.design["towbar"] = false
	var n := c.get_node_or_null("Towbar")
	if n: n.queue_free()

# ------------------------------------------------------------------ hitching and the winch
func coupling_global() -> Vector3:
	return global_transform * coupling

func winch_global() -> Vector3:
	return global_transform * winch_pt

## the car with a tow ball nearest the coupling, within reach
func ball_near(r := 1.0) -> Car:
	var best: Car = null
	var bd := r
	for c in get_tree().get_nodes_in_group("vehicles"):
		if not has_towbar(c): continue
		var d: float = (c.global_transform * tow_ball_local(c)).distance_to(coupling_global())
		if d < bd:
			bd = d
			best = c
	return best

func hitch(c: Car) -> bool:
	if c == null or car != null: return false
	var ball: Vector3 = c.global_transform * tow_ball_local(c)
	# drop the coupling onto the ball
	global_position += ball - coupling_global()
	car = c
	add_collision_exception_with(c)
	c.add_collision_exception_with(self)
	joint = PinJoint3D.new()
	get_tree().current_scene.add_child(joint)
	joint.global_position = ball            # placed first: the joint takes its anchors when the bodies are set
	joint.node_a = c.get_path()
	joint.node_b = get_path()
	return true

func unhitch() -> void:
	if joint: joint.queue_free()
	joint = null
	if car and is_instance_valid(car):
		var c := car
		get_tree().create_timer(1.0).timeout.connect(func():
			if is_instance_valid(c) and is_instance_valid(self):
				remove_collision_exception_with(c)
				c.remove_collision_exception_with(self))
	car = null

## a boat whose bow eye is near the winch
func boat_near(r := 3.0) -> Boat:
	var best: Boat = null
	var bd := r
	for b in get_tree().get_nodes_in_group("boats"):
		var d: float = (b as Boat).bow_eye_global().distance_to(winch_global())
		if d < bd:
			bd = d
			best = b
	return best

func clip(b: Boat) -> void:
	if b == null: return
	boat = b
	winch_len = b.bow_eye_global().distance_to(winch_global())

func unclip() -> void:
	if winch_joint: winch_joint.queue_free()
	winch_joint = null
	boat = null
	_im.clear_surfaces()

# ------------------------------------------------------------------ simulation
func _physics_process(dt: float) -> void:
	var xf := global_transform
	var space := get_world_3d().direct_space_state
	var n_w := wheels.size()
	var share := mass / float(n_w + 1)
	var k := share * 9.8 / 0.06
	var c := 2.0 * 0.35 * sqrt(k * share)
	var supports: Array = wheels.duplicate()
	if car == null:
		supports.append({"mount": Vector3(0.12, 0.35, float(spec.L) * 0.5 + float(spec.drawbar) * 0.55), "r": 0.1, "jockey": true})
	for w in supports:
		var mp: Vector3 = xf * (w.mount as Vector3)
		var down := -xf.basis.y
		var reach: float = 0.35 + float(w.r) + 0.15
		var q := PhysicsRayQueryParameters3D.create(mp, mp + down * reach, 1, [get_rid()] + ([car.get_rid()] if car else []) + ([boat.get_rid()] if boat else []))
		var h := space.intersect_ray(q)
		if h.is_empty():
			if w.has("comp"): w.comp = 0.0
			continue
		var dist := mp.distance_to(h.position)
		var comp: float = 0.35 + float(w.r) - dist
		if comp <= 0.0: continue
		if w.has("comp"): w.comp = comp
		var off: Vector3 = (h.position as Vector3) - xf.origin
		var pv := linear_velocity + angular_velocity.cross(off)
		var nrm: Vector3 = h.normal
		var f := maxf(0.0, k * comp - c * pv.dot(nrm))
		apply_force(nrm * f, off)
		# the tyre: holds sideways, rolls along (a jockey wheel drags a bit more)
		var side := xf.basis.x
		var fwd := xf.basis.z
		var vlat := pv.dot(side)
		var vlong := pv.dot(fwd)
		var grip := 0.9 * f
		var flat := clampf(-vlat * share * 30.0, -grip, grip)
		var roll := 0.02 if not w.has("jockey") else 0.6
		if car == null and not w.has("jockey"): roll = 0.05
		var flong := clampf(-vlong * share * 8.0, -roll * f, roll * f)
		apply_force(side * flat + fwd * flong, off)
		if w.has("spin"): w.spin = vlong / float(w.r)
	# the winch: draws the boat's bow eye in to the post, then holds it there
	if boat != null:
		if not is_instance_valid(boat):
			unclip()
		else:
			var bp := boat.bow_eye_global()
			var wp := winch_global()
			var d := bp.distance_to(wp)
			if winch_joint == null:
				winch_len = maxf(0.08, winch_len - dt * 0.45)
				if d > winch_len:
					var dir := (wp - bp) / maxf(d, 0.001)
					var kk := boat.mass * 60.0
					var rel := (linear_velocity - boat.linear_velocity).dot(dir)
					var f2 := minf(kk * (d - winch_len) + rel * boat.mass * 4.0, boat.mass * 9.8 * 3.0)
					boat.apply_force(dir * maxf(f2, 0.0), bp - boat.global_position)
					apply_force(-dir * maxf(f2, 0.0), wp - global_position)
				if d < 0.18:
					winch_joint = PinJoint3D.new()
					get_tree().current_scene.add_child(winch_joint)
					winch_joint.global_position = bp
					winch_joint.node_a = get_path()
					winch_joint.node_b = boat.get_path()
					add_collision_exception_with(boat)
					boat.add_collision_exception_with(self)
					get_tree().create_timer(0.3).timeout.connect(func():
						if is_instance_valid(boat):
							remove_collision_exception_with(boat)
							boat.remove_collision_exception_with(self))
			_im.clear_surfaces()
			_im.surface_begin(Mesh.PRIMITIVE_LINES)
			_im.surface_add_vertex(wp)
			_im.surface_add_vertex(bp)
			_im.surface_end()

func _process(dt: float) -> void:
	for w in wheels:
		if w.node:
			var mi: Node3D = (w.node as Node3D).get_child(0)
			mi.rotate_object_local(Vector3.UP, -float(w.spin) * dt)
			(w.node as Node3D).position.y = float(w.comp) - 0.0 if float(w.comp) > 0.0 else 0.0
