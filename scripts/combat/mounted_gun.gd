class_name MountedGun
extends Node3D
## 0.2.90: a belt-fed machine gun on a pintle post, bolted to a ute's tub or a tray: a Browning M1919 in 7.62 NATO
## (the Australian L3A4) on a swivel, spade grips at the back, a 250-round belt in a can on its left. Whoever's in
## the gunner's spot behind it (you, or a bandit) swings it round with their aim (all the way round, -12 to +45
## degrees up) and holds the trigger down; R feeds a new belt from your 7.62 rounds.

const POST_H := 1.0
var yaw_pivot: Node3D
var pitch_pivot: Node3D
var gun: Gun
var car: Node3D
var _want := Vector3.FORWARD          # world direction wanted

static func model() -> Node3D:
	## the gun itself, procedural: muzzle -Z, length 1.1 m, origin at the trunnion
	var root := Node3D.new()
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.12, 0.12, 0.13); steel.metallic = 0.7; steel.roughness = 0.42
	var olive := StandardMaterial3D.new()
	olive.albedo_color = Color(0.24, 0.26, 0.18); olive.roughness = 0.7
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.75, 0.58, 0.25); brass.metallic = 0.8; brass.roughness = 0.35
	var add := func(m: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> void:
		var mi := MeshInstance3D.new(); mi.mesh = m; mi.material_override = mat
		mi.position = pos; mi.rotation = rot
		root.add_child(mi)
	var bx := func(sz: Vector3) -> BoxMesh:
		var b := BoxMesh.new(); b.size = sz; return b
	var cy := func(r: float, h: float, seg := 10) -> CylinderMesh:
		var c := CylinderMesh.new(); c.top_radius = r; c.bottom_radius = r; c.height = h; c.radial_segments = seg; return c
	add.call(bx.call(Vector3(0.12, 0.16, 0.6)), steel, Vector3(0, 0.02, 0.12))                 # receiver
	add.call(bx.call(Vector3(0.13, 0.03, 0.42)), steel, Vector3(0, 0.115, 0.2))                # feed cover
	add.call(cy.call(0.038, 0.5, 12), steel, Vector3(0, 0.035, -0.42), Vector3(PI * 0.5, 0, 0))  # perforated jacket
	for i in 6:
		add.call(cy.call(0.04, 0.012, 12), olive, Vector3(0, 0.035, -0.22 - i * 0.07), Vector3(PI * 0.5, 0, 0))
	add.call(cy.call(0.016, 0.16, 8), steel, Vector3(0, 0.035, -0.74), Vector3(PI * 0.5, 0, 0))  # muzzle
	add.call(cy.call(0.026, 0.04, 8), steel, Vector3(0, 0.035, -0.82), Vector3(PI * 0.5, 0, 0))  # booster
	# spade grips and the trigger between them
	for s: float in [-1.0, 1.0]:
		add.call(cy.call(0.018, 0.16, 8), olive, Vector3(s * 0.07, -0.02, 0.48))
	add.call(bx.call(Vector3(0.18, 0.03, 0.05)), steel, Vector3(0, 0.07, 0.46))
	add.call(bx.call(Vector3(0.03, 0.04, 0.03)), steel, Vector3(0, 0.0, 0.44))
	# the ammo can and a hanging belt
	add.call(bx.call(Vector3(0.1, 0.18, 0.28)), olive, Vector3(-0.15, -0.06, 0.12))
	for i in 7:
		add.call(cy.call(0.006, 0.07, 5), brass, Vector3(-0.09 + i * 0.012, 0.06 - i * 0.012, 0.1), Vector3(0, 0, PI * 0.5))
	# rear sight
	add.call(bx.call(Vector3(0.02, 0.05, 0.02)), steel, Vector3(0, 0.15, 0.32))
	return root

func setup(c: Node3D, local_pos: Vector3) -> void:
	car = c
	name = "GunMount"
	position = local_pos
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.2, 0.21, 0.2); steel.metallic = 0.6; steel.roughness = 0.5
	# the pintle: a base plate bolted to the floor, a post, the cradle on top
	var plate := MeshInstance3D.new(); var pb := BoxMesh.new(); pb.size = Vector3(0.36, 0.02, 0.36); plate.mesh = pb
	plate.material_override = steel; plate.position = Vector3(0, 0.01, 0)
	add_child(plate)
	var post := MeshInstance3D.new(); var pc := CylinderMesh.new(); pc.top_radius = 0.045; pc.bottom_radius = 0.06; pc.height = POST_H
	post.mesh = pc; post.material_override = steel; post.position = Vector3(0, POST_H * 0.5, 0)
	add_child(post)
	for k in 3:
		var brace := MeshInstance3D.new(); var bb := BoxMesh.new(); bb.size = Vector3(0.03, 0.42, 0.03); brace.mesh = bb
		brace.material_override = steel
		var a := TAU * k / 3.0
		brace.position = Vector3(cos(a) * 0.1, 0.18, sin(a) * 0.1)
		brace.rotation = Vector3(sin(a) * 0.45, 0, -cos(a) * 0.45)
		add_child(brace)
	yaw_pivot = Node3D.new(); yaw_pivot.position = Vector3(0, POST_H + 0.05, 0)
	add_child(yaw_pivot)
	var cradle := MeshInstance3D.new(); var cb := BoxMesh.new(); cb.size = Vector3(0.16, 0.06, 0.2); cradle.mesh = cb
	cradle.material_override = steel
	yaw_pivot.add_child(cradle)
	pitch_pivot = Node3D.new(); pitch_pivot.position = Vector3(0, 0.08, 0)
	yaw_pivot.add_child(pitch_pivot)
	gun = Gun.new()
	pitch_pivot.add_child(gun)
	gun.setup("m1919", car)
	gun.position = Vector3(0, 0, -0.1)
	gun.excludes = [car.get_rid()]
	gun.ammo = int(car.design.get("mount_ammo", gun.def.mag))
	gun.reserve = 0

## Where the gunner's feet go (local to the car): standing behind the grips
func stand_local() -> Vector3:
	return position + (Basis(Vector3.UP, yaw_pivot.rotation.y) * Vector3(0, 0, 0.75)) * Vector3(1, 0, 1)

## Point it toward a world direction (swings at a gunner's pace, not instantly)
func aim(dir: Vector3, dt: float) -> void:
	_want = dir.normalized()
	var l := (car.global_basis.inverse() * _want)
	var yw := atan2(-l.x, -l.z)
	var pt := clampf(asin(clampf(l.y, -1.0, 1.0)), deg_to_rad(-12.0), deg_to_rad(45.0))
	yaw_pivot.rotation.y = lerp_angle(yaw_pivot.rotation.y, yw, clampf(dt * 9.0, 0.0, 1.0))
	pitch_pivot.rotation.x = lerpf(pitch_pivot.rotation.x, pt, clampf(dt * 9.0, 0.0, 1.0))

## Hold the trigger: fires along the barrel (where it actually points), a little spread from the swaying tray
func trigger(extra_spread := 0.0) -> bool:
	var o: Vector3 = gun.muzzle.global_position
	var d: Vector3 = -gun.muzzle.global_basis.z
	var sway := 0.0
	if car is RigidBody3D: sway = (car as RigidBody3D).angular_velocity.length() * 0.01
	var fired := gun.fire(o, d, extra_spread + sway)
	if fired: car.design["mount_ammo"] = gun.ammo
	return fired

func belt_in(rounds: int) -> int:
	## a new belt from loose rounds: how many it took
	var take := mini(rounds, int(gun.def.mag) - gun.ammo)
	if take <= 0: return 0
	gun.ammo += take
	car.design["mount_ammo"] = gun.ammo
	gun._mech("mag_in")
	return take
