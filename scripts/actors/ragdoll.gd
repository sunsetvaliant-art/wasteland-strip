class_name Ragdoll
extends Node3D
## A ragdoll built on the fly from whatever pose the character died in: a capsule rigid body per body part, cone-twist
## joints between them, and the skeleton driven from the bodies every frame (BodyMods calls drive()).
## Parts can be torn off (sever) and keep flying on their own, carrying a copy of the limb mesh (gib).

const PARTS := [
	# name, bone, end bone, radius, parent, mass, length stretch, swing limit deg, twist limit deg
	["pelvis", "Hips", "Spine", 0.14, "", 14.0, 1.6, 0, 0],
	["chest", "Spine1", "Neck", 0.16, "pelvis", 18.0, 1.0, 30, 20],
	["head", "Head", "HeadTop_End", 0.105, "chest", 5.0, 1.0, 40, 40],
	["l_upperarm", "LeftArm", "LeftForeArm", 0.052, "chest", 2.5, 1.0, 80, 40],
	["l_forearm", "LeftForeArm", "LeftHand", 0.045, "l_upperarm", 1.8, 1.4, 70, 20],
	["r_upperarm", "RightArm", "RightForeArm", 0.052, "chest", 2.5, 1.0, 80, 40],
	["r_forearm", "RightForeArm", "RightHand", 0.045, "r_upperarm", 1.8, 1.4, 70, 20],
	["l_thigh", "LeftUpLeg", "LeftLeg", 0.08, "pelvis", 8.0, 1.0, 60, 20],
	["l_shin", "LeftLeg", "LeftFoot", 0.058, "l_thigh", 4.5, 1.15, 70, 10],
	["r_thigh", "RightUpLeg", "RightLeg", 0.08, "pelvis", 8.0, 1.0, 60, 20],
	["r_shin", "RightLeg", "RightFoot", 0.058, "r_thigh", 4.5, 1.15, 70, 10],
]
## which parts go with a cut at each part
const CHAIN := {"head": ["head"], "l_upperarm": ["l_upperarm", "l_forearm"], "l_forearm": ["l_forearm"],
	"r_upperarm": ["r_upperarm", "r_forearm"], "r_forearm": ["r_forearm"], "l_thigh": ["l_thigh", "l_shin"], "l_shin": ["l_shin"],
	"r_thigh": ["r_thigh", "r_shin"], "r_shin": ["r_shin"]}

var rig                              # Rig
var owner_actor                      # whoever this body was (NPC or Player), gets hit() forwarded
var bodies := {}                     # part -> RigidBody3D
var bones := {}                      # part -> bone index
var offsets := {}                    # part -> Transform3D body->bone (world)
var joints := {}                     # part -> Joint3D (to its parent)
var lengths := {}                    # part -> capsule length (m)
var cut := {}                        # part -> true once torn off
var age := 0.0

static func layer_bits() -> int:
	return 1 << 3                    # layer 4: debris / ragdolls

func build(r, vel: Vector3) -> void:
	rig = r
	var sk: Skeleton3D = rig.skel
	var sxf := sk.global_transform
	for p in PARTS:
		var b: int = rig.bone(p[1])
		var e: int = rig.bone(p[2])
		if b < 0 or (e < 0 and p[0] != "head"):
			continue
		var a: Vector3 = sxf * sk.get_bone_global_pose(b).origin
		# 0.2.132: some models have no head-top bone: the head runs 20 cm on up its own bone (it was left without a
		# body, so a head blow could only move the chest)
		var z: Vector3 = sxf * sk.get_bone_global_pose(e).origin if e >= 0 else a + (sxf.basis * sk.get_bone_global_pose(b).basis.y).normalized() * 0.2
		var axis := (z - a)
		var L: float = max(axis.length() * float(p[6]), float(p[3]) * 2.2)
		axis = axis.normalized() if axis.length() > 0.001 else Vector3.UP
		var rb := RigidBody3D.new()
		rb.mass = p[5]
		rb.collision_layer = layer_bits()
		rb.collision_mask = 1 | layer_bits()
		rb.continuous_cd = true
		rb.linear_damp = 0.15
		rb.angular_damp = 1.2
		rb.add_to_group("ragdoll_parts")
		rb.set_meta("ragdoll", self)
		rb.set_meta("part", p[0])
		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = p[3]
		cap.height = L
		cs.shape = cap
		rb.add_child(cs)
		add_child(rb)
		# body frame: Y along the bone, centred halfway down it
		var x := axis.cross(Vector3.FORWARD if abs(axis.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
		var bx := Transform3D(Basis(x, axis, x.cross(axis)), a + axis * L * 0.5)
		rb.global_transform = bx
		rb.linear_velocity = vel
		bodies[p[0]] = rb
		bones[p[0]] = b
		lengths[p[0]] = L
		offsets[p[0]] = bx.affine_inverse() * (sxf * sk.get_bone_global_pose(b))
	# keep a body's own parts from fighting each other
	var list := bodies.values()
	for i in list.size():
		for j in range(i + 1, list.size()):
			(list[i] as RigidBody3D).add_collision_exception_with(list[j])
	for p in PARTS:
		if p[4] == "" or not bodies.has(p[0]) or not bodies.has(p[4]):
			continue
		var j := ConeTwistJoint3D.new()
		var child: RigidBody3D = bodies[p[0]]
		var pivot: Vector3 = sxf * sk.get_bone_global_pose(bones[p[0]]).origin
		# the joint's X axis is the twist axis: along the child bone
		var ax: Vector3 = child.global_transform.basis.y
		var jx := Vector3.UP.cross(ax)
		if jx.length() < 0.1: jx = Vector3.RIGHT.cross(ax)
		j.global_transform = Transform3D(Basis(ax, jx.normalized(), ax.cross(jx.normalized())), pivot)
		add_child(j)
		j.global_transform = Transform3D(Basis(ax, jx.normalized(), ax.cross(jx.normalized())), pivot)
		j.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN, deg_to_rad(p[7]))
		j.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN, deg_to_rad(p[8]))
		j.set_param(ConeTwistJoint3D.PARAM_SOFTNESS, 0.8)
		j.node_a = j.get_path_to(bodies[p[4]])
		j.node_b = j.get_path_to(child)
		joints[p[0]] = j

## 0.2.122: come to rest (every part all but still for a second and a bit), it's put to sleep where it lies and the
## skeleton posed once more and left alone. A hit, a kick or a car wakes it (push / wake, or the physics itself).
var resting := false
var _still := 0.0
var _posed := false

func _physics_process(dt: float) -> void:
	age += dt
	if powered:
		_power_tick(dt)
		return
	if not resting and age > 1.5:
		var moving := false
		for b in bodies.values():
			if is_instance_valid(b) and not (b as RigidBody3D).freeze and ((b as RigidBody3D).linear_velocity.length() > 0.12 or (b as RigidBody3D).angular_velocity.length() > 0.5):
				moving = true
				break
		_still = 0.0 if moving else _still + dt
		if _still > 1.2:
			resting = true
			_posed = false
	# far from the player there's no ground under it: put it to sleep where it lies
	var main = get_tree().current_scene
	var far := false
	if main and "collision_centre" in main and bodies.has("pelvis"):
		far = (bodies["pelvis"] as Node3D).global_position.distance_to(main.collision_centre) > 85.0
	for b in bodies.values():
		if is_instance_valid(b) and (b as RigidBody3D).freeze != far: b.freeze = far
	# at rest it's put to sleep (not frozen solid: a car running over it, a kick, a shot wakes it, and it's a body
	# again); asleep it costs the physics next to nothing
	if resting:
		var pel = bodies.get("pelvis")
		if not _posed or (pel != null and is_instance_valid(pel) and (pel as RigidBody3D).sleeping):
			for b in bodies.values():
				if is_instance_valid(b) and not (b as RigidBody3D).sleeping: (b as RigidBody3D).sleeping = true
		elif pel != null and is_instance_valid(pel) and not (pel as RigidBody3D).sleeping:
			wake()

## Something's moved it: back to a live body
func wake() -> void:
	if not resting: return
	resting = false
	_still = 0.0
	_posed = false
	for b in bodies.values():
		if is_instance_valid(b): (b as RigidBody3D).sleeping = false

## Pose the skeleton from the bodies. Bones inside a cut chain are left for the stump to crush.
func drive(sk: Skeleton3D, skip: Dictionary) -> void:
	# (posed every frame even at rest: the modifier stack starts from the animation's pose each frame, so skipping it
	# stood the dead back up in their last clip: 0.2.122's bug)
	if resting: _posed = true
	var inv := sk.global_transform.affine_inverse()
	for p in PARTS:
		var n: String = p[0]
		if not bodies.has(n) or cut.has(n) or skip.has(bones[n]):
			continue
		var rb: RigidBody3D = bodies[n]
		if not is_instance_valid(rb):
			continue
		sk.set_bone_global_pose(bones[n], inv * (rb.global_transform * offsets[n]))

func part_of(body: Node) -> String:
	return str(body.get_meta("part", ""))

func push(part: String, impulse: Vector3, at: Vector3) -> void:
	if bodies.has(part) and is_instance_valid(bodies[part]):
		wake()
		var rb: RigidBody3D = bodies[part]
		rb.freeze = false
		rb.apply_impulse(impulse, at - rb.global_position)

## Tear a limb (or the head) off: unhook its joint, hand its bodies to a gib that carries a copy of that limb.
func sever(part: String, impulse: Vector3) -> Node3D:
	if not CHAIN.has(part) or cut.has(part) or not bodies.has(part):
		return null
	wake()
	var chain: Array = CHAIN[part]
	if joints.has(part) and is_instance_valid(joints[part]):
		joints[part].queue_free()
		joints.erase(part)
	var gib_bodies := {}
	for c in chain:
		cut[c] = true
		if bodies.has(c):
			var rb: RigidBody3D = bodies[c]
			# no more ignoring the rest of the body: the limb can land on its old owner
			for o in bodies.values():
				if o != rb and not (chain.has(part_of(o))):
					rb.remove_collision_exception_with(o)
			rb.apply_central_impulse(impulse)
			rb.apply_torque_impulse(Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 2.0)
			gib_bodies[bones[c]] = [rb, offsets[c]]
	return Gore.make_gib(rig, bones[part], gib_bodies, get_parent())

# ---------------------------------------------------------------- 0.2.132: powered (the user's spec)
## A zombie near you is a body all the time: these same capsules and joints, each part pushed every physics step
## toward where the animation has that part (velocity matching: the gap closed over FOLLOW_T, a PD drive that can't wind
## itself up and blow apart on Jolt), as hard as that part's strength. What you see is the animation where a part's
## strong and the body where it isn't, so a blow that drains the head's strength lets the head go with the blow and
## then the neck pulls it back as the strength comes back. Legs and the core gone: it falls (limp, every part's
## strength nil, the old knock-down) and gets up with the strength coming back while the get-up clip plays.
## Standing, the parts collide with nothing (the zombie's capsule does that and the weapons find the bones); limp or
## getting up they're on the ragdoll layer like any body.
var powered := false
var limp := false
var strength := {}                   # part -> 0..1
var show := {}                       # part -> 0..1: how much of what you see is the body (the rest the animation)
var targets := {}                    # part -> Transform3D (world): where the animation has this body
var _world := true
var tvel := {}                       # part -> how fast its pose is moving (m/s): followed, not chased
static var pow_us := 0               # (tests: microseconds spent driving the bodies)
const REGEN := 0.75                  # strength back a second (none to full in 1.3 s)
const FOLLOW_T := 1.0 / 30.0       # how quickly a part closes the gap to its pose (s)
const PART_MAX_DV := 3.5             # a blow moves a part at most this fast (m/s) before its joint takes it

func power_up() -> void:
	powered = true
	limp = false
	for p in bodies:
		strength[p] = 1.0
		show[p] = 0.0
		(bodies[p] as RigidBody3D).angular_damp = 4.0
	_set_world(false)

func _set_world(on: bool) -> void:
	if on == _world: return
	_world = on
	for b in bodies.values():
		if is_instance_valid(b):
			(b as RigidBody3D).collision_layer = layer_bits() if on else 0
			(b as RigidBody3D).collision_mask = (1 | layer_bits()) if on else 0

## Knocked flat (true): every part lets go. Getting up (false): the strength comes back from nothing
func go_limp(on: bool) -> void:
	limp = on
	stun = 0.35 if on else 0.0
	for p in strength: strength[p] = 0.0
	_set_world(true)
	wake()

## Dead: an ordinary ragdoll from here (it comes to rest, it can be cut up)
func go_dead() -> void:
	powered = false
	limp = true
	_set_world(true)
	age = 0.0
	for b in bodies.values():
		if is_instance_valid(b): (b as RigidBody3D).angular_damp = 1.2

## A limb taken off a living zombie: its bodies go (the gib carries the limb)
func drop(part: String) -> void:
	if not CHAIN.has(part): return
	if joints.has(part) and is_instance_valid(joints[part]):
		joints[part].queue_free()
		joints.erase(part)
	for c in CHAIN[part]:
		cut[c] = true
		if bodies.has(c) and is_instance_valid(bodies[c]): bodies[c].queue_free()
		bodies.erase(c)

## A blow: the part's knocked the way the weapon went and loses its strength (the legs' going is the balance going)
func hit(part: String, impulse: Vector3, at: Vector3, dv: float) -> void:
	if not bodies.has(part) or not is_instance_valid(bodies[part]): part = "chest"
	if not bodies.has(part) or not is_instance_valid(bodies[part]): return
	var rb: RigidBody3D = bodies[part]
	var leg := part.ends_with("thigh") or part.ends_with("shin")
	var drain := clampf(0.3 + dv * 0.5, 0.2, 1.0) * (1.3 if leg else 1.0)
	# 0.2.133: how much of the blow each other part feels (a blow to the middle throws the head and arms and buckles
	# the knees; one to the head rocks the chest; a leg takes the other leg and the hips with it)
	var spread: Dictionary = SPREAD.get(part, SPREAD.chest)
	_drain(part, drain)
	for q in spread: _drain(q, drain * float(spread[q]))
	var imp := impulse.limit_length(rb.mass * PART_MAX_DV)
	rb.apply_impulse(imp, at - rb.global_position)
	# the parts that went with it get a share of the shove (so the arms fly with a body blow)
	for q in spread:
		if float(spread[q]) >= 0.5 and bodies.has(q) and is_instance_valid(bodies[q]):
			var qb: RigidBody3D = bodies[q]
			qb.apply_central_impulse((impulse * float(spread[q]) * 0.3).limit_length(qb.mass * PART_MAX_DV * 0.7))
	_set_world(true)

const SPREAD := {
	"head": {"chest": 0.45, "l_upperarm": 0.3, "r_upperarm": 0.3},
	"chest": {"head": 0.7, "pelvis": 0.4, "l_upperarm": 0.6, "r_upperarm": 0.6, "l_forearm": 0.6, "r_forearm": 0.6, "l_thigh": 0.3, "r_thigh": 0.3, "l_shin": 0.25, "r_shin": 0.25},
	"pelvis": {"chest": 0.6, "head": 0.4, "l_thigh": 0.5, "r_thigh": 0.5, "l_shin": 0.4, "r_shin": 0.4},
	"l_upperarm": {"l_forearm": 0.9, "chest": 0.35}, "r_upperarm": {"r_forearm": 0.9, "chest": 0.35},
	"l_forearm": {"l_upperarm": 0.6}, "r_forearm": {"r_upperarm": 0.6},
	"l_thigh": {"l_shin": 0.9, "pelvis": 0.45, "r_thigh": 0.3, "r_shin": 0.3, "chest": 0.25},
	"r_thigh": {"r_shin": 0.9, "pelvis": 0.45, "l_thigh": 0.3, "l_shin": 0.3, "chest": 0.25},
	"l_shin": {"l_thigh": 0.7, "pelvis": 0.3, "r_shin": 0.25, "chest": 0.2},
	"r_shin": {"r_thigh": 0.7, "pelvis": 0.3, "l_shin": 0.25, "chest": 0.2},
}
func _legs_min() -> float:
	var m := 1.0
	for p in ["l_thigh", "l_shin", "r_thigh", "r_shin"]:
		if strength.has(p) and not cut.has(p): m = minf(m, float(strength[p]))
	return m

func _drain(p: String, d: float) -> void:
	if strength.has(p): strength[p] = maxf(float(strength[p]) - d, 0.0)

## Out on its feet: the legs (or the core) have nothing left
func legs_gone() -> bool:
	var legs := 0.0
	var n := 0
	for p in ["l_thigh", "l_shin", "r_thigh", "r_shin"]:
		if strength.has(p) and not cut.has(p):
			legs += float(strength[p])
			n += 1
	# (0.2.133: the hips, not the chest: a body blow that empties the chest is the upper body thrown back, a stagger,
	# not a fall)
	return (n > 0 and legs / n < 0.08) or float(strength.get("pelvis", 1.0)) < 0.05

## Where the animation has each body (BodyMods, from the finished pose, before it's shown)
func capture(sk: Skeleton3D, dt := 0.0) -> void:
	var sxf := sk.global_transform
	for p in bodies:
		if cut.has(p): continue
		var t: Transform3D = sxf * sk.get_bone_global_pose(bones[p]) * (offsets[p] as Transform3D).affine_inverse()
		if dt > 0.0005 and targets.has(p):
			tvel[p] = ((t.origin - (targets[p] as Transform3D).origin) / dt).limit_length(10.0)
		targets[p] = t

## What you see: the animation, with the bodies of the weak parts blended over it
func drive_blend(sk: Skeleton3D, skip: Dictionary) -> void:
	var sxf := sk.global_transform
	var inv := sxf.affine_inverse()
	for p in PARTS:
		var n: String = p[0]
		if not bodies.has(n) or cut.has(n) or skip.has(bones[n]): continue
		var w: float = show.get(n, 0.0)
		if w < 0.01: continue
		var rb: RigidBody3D = bodies[n]
		if not is_instance_valid(rb): continue
		var b: int = bones[n]
		var at := sxf * sk.get_bone_global_pose(b)
		var bt: Transform3D = rb.global_transform * (offsets[n] as Transform3D)
		var g: Transform3D = at.interpolate_with(bt, w) if w < 0.99 else bt
		sk.set_bone_global_pose(b, inv * g)

func _power_tick(dt: float) -> void:
	if owner_actor == null or not is_instance_valid(owner_actor):
		queue_free()
		return
	if targets.is_empty(): return
	var _t0 := Time.get_ticks_usec()
	var src: Dictionary = targets
	if limp:
		_active_fall(dt)
		src = _fall_t
	elif shock_t > 0.0:
		src = _shock_tick(dt)
	var core := 1.0
	for p in bodies:
		var rb: RigidBody3D = bodies[p]
		if not is_instance_valid(rb) or cut.has(p): continue
		var s: float = 0.0 if limp else minf(float(strength.get(p, 1.0)) + dt * REGEN, 1.0)
		strength[p] = s
		if limp: s = float(_fall_s.get(p, 0.0))
		elif shock_t > 0.0: s = 1.0
		if p == "pelvis" or p == "chest": core = minf(core, s)
		var want_show := 1.0 if (limp or shock_t > 0.0) else clampf((1.0 - s) * 1.7, 0.0, 1.0)
		var sh: float = show.get(p, 0.0)
		show[p] = move_toward(sh, want_show, dt * (14.0 if want_show > sh else 2.5))
		if s <= 0.01 or not src.has(p): continue
		var T: Transform3D = src[p]
		var gap := T.origin - rb.global_position
		# teleported (or a long way off after a get-up): there, not dragged there
		if gap.length() > 1.5 and not _world:
			rb.global_transform = T
			rb.linear_velocity = Vector3.ZERO
			rb.angular_velocity = Vector3.ZERO
			continue
		var k := clampf(s * (0.75 if p == "pelvis" or shock_t > 0.0 else 0.5), 0.0, 1.0)
		rb.linear_velocity = rb.linear_velocity.lerp((tvel.get(p, Vector3.ZERO) + gap / FOLLOW_T).limit_length(20.0), k)
		var q := (T.basis.orthonormalized() * rb.global_transform.basis.orthonormalized().inverse()).get_rotation_quaternion()
		var ang := q.get_angle()
		if ang > PI: ang -= 2.0 * PI
		var av := Vector3.ZERO
		if absf(ang) > 0.0005: av = (q.get_axis() * ang / FOLLOW_T).limit_length(40.0)
		rb.angular_velocity = rb.angular_velocity.lerp(av, k)
		if rb.sleeping: rb.sleeping = false
	# back on its feet with the core and legs strong again: off the ragdoll layer (the capsule's the body again)
	if not limp and _world and core > 0.85 and _legs_min() > 0.85: _set_world(false)
	pow_us += Time.get_ticks_usec() - _t0

# ---------------------------------------------------------------- 0.2.134: the fall (Overgrowth's active ragdoll)
## Overgrowth (aschar.as, SetActiveRagdollFallPose): a body that's been knocked over isn't dead weight. Its strength
## is its speed x 0.1 (at most 0.8) less a stun that fades off the blow (0.9 there, 1 a second), so it's limp at the
## hit, braces while it's tumbling, and goes slack once it's stopped. The pose it's after depends on what's coming:
## facing the ground, the arms go out ahead to catch it (r_catchfallfront); otherwise it curls up to protect itself
## (r_fetal), the more so the nearer the ground. We've no such clips, so the pose is built here from the bodies
## themselves: the arms aimed, the head tucked, the knees drawn up. Our zombies fall shorter and slower than
## Overgrowth's rabbits, so the stun is shorter (0.35, 1.5 a second) and the speed counts for more (0.15).
var stun := 0.0
var fall_k := 0.0                    # (tests: the strength it's falling with)
var _fall_t := {}                    # part -> where the fall pose wants it (world)
var _fall_s := {}                    # part -> how hard

## a body's transform pointed along dir from top (its joint end): the least turn from where it is now
func _aim(rb: RigidBody3D, top: Vector3, dir: Vector3, L: float) -> Transform3D:
	var y := rb.global_transform.basis.y.normalized()
	var b := rb.global_transform.basis.orthonormalized()
	if y.dot(dir) < 0.9999:
		var ax := y.cross(dir)
		if ax.length() < 0.0001: ax = b.x
		b = Basis(ax.normalized(), y.angle_to(dir)) * b
	return Transform3D(b, top + dir * L * 0.5)

func _top(p: String) -> Vector3:
	var rb: RigidBody3D = bodies[p]
	return rb.global_position - rb.global_transform.basis.y.normalized() * float(lengths.get(p, 0.3)) * 0.5

func _ok(p: String) -> bool:
	return bodies.has(p) and not cut.has(p) and is_instance_valid(bodies[p])

func _active_fall(dt: float) -> void:
	stun = maxf(stun - dt * 1.5, 0.0)
	_fall_t.clear()
	_fall_s.clear()
	fall_k = 0.0
	if not (_ok("pelvis") and _ok("chest")): return
	var pel: RigidBody3D = bodies["pelvis"]
	var ch: RigidBody3D = bodies["chest"]
	var v := pel.linear_velocity
	var k := clampf(v.length() * 0.15, 0.0, 0.7) - stun
	# how near the ground the chest is (the closer, the harder it braces)
	var near := 1.0
	var q := PhysicsRayQueryParameters3D.create(ch.global_position, ch.global_position + Vector3.DOWN * 3.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit: near = 1.0 - smoothstep(0.3, 1.4, ch.global_position.y - (hit.position as Vector3).y)
	else: near = 0.3
	k *= 0.45 + 0.55 * near
	if k <= 0.02: return
	fall_k = k
	var cb: Transform3D = ch.global_transform * (offsets["chest"] as Transform3D)
	var fwd := cb.basis.z.normalized()           # the way the chest faces (the skeleton's +Z)
	var up := cb.basis.y.normalized()            # up the spine
	var left := cb.basis.x.normalized()          # (the skeleton's +X is the body's left)
	var flat := Vector3(v.x, 0.0, v.z)
	flat = flat.normalized() if flat.length() > 0.2 else Vector3.ZERO
	var catch := fwd.dot(Vector3.DOWN) > -0.25   # facing the ground (or falling on its side): hands out to catch it
	for side in [["l_upperarm", "l_forearm", 1.0], ["r_upperarm", "r_forearm", -1.0]]:
		var ua: String = side[0]
		var fa: String = side[1]
		if not _ok(ua): continue
		var out: Vector3 = left * float(side[2])
		var rd: Vector3
		var fd: Vector3
		if catch:
			# out ahead and down at the ground, a little wide, the elbows nearly straight
			rd = (fwd * 0.55 + Vector3.DOWN * 0.85 + flat * 0.35 + out * 0.3).normalized()
			fd = (rd + Vector3.DOWN * 0.25).normalized()
		else:
			# up in front of the face and chest, the forearms folded in across
			rd = (fwd * 0.85 + up * 0.35 + out * 0.15).normalized()
			fd = (rd * 0.5 + up * 0.55 - out * 0.5).normalized()
		var top := _top(ua)
		_fall_t[ua] = _aim(bodies[ua], top, rd, float(lengths[ua]))
		_fall_s[ua] = k
		if _ok(fa):
			_fall_t[fa] = _aim(bodies[fa], top + rd * float(lengths[ua]), fd, float(lengths[fa]))
			_fall_s[fa] = k * 0.8
	# the head tucked down onto the chest
	if _ok("head"):
		var hd := (up * 0.75 + fwd * 0.6).normalized()
		_fall_t["head"] = _aim(bodies["head"], _top("head"), hd, float(lengths["head"]))
		_fall_s["head"] = k * 0.8
	# on its back or side, near the ground: the knees come up a little (Overgrowth's fetal layer; any more and a body
	# going over backwards flips heels over head)
	if not catch and near > 0.5:
		for e in [["l_thigh", "l_shin"], ["r_thigh", "r_shin"]]:
			if not _ok(e[0]): continue
			var td := (-up * 0.55 + fwd * 0.75).normalized()
			var top2 := _top(e[0])
			_fall_t[e[0]] = _aim(bodies[e[0]], top2, td, float(lengths[e[0]]))
			_fall_s[e[0]] = k * 0.3 * near
			if _ok(e[1]):
				_fall_t[e[1]] = _aim(bodies[e[1]], top2 + td * float(lengths[e[0]]), (-up * 0.9 - fwd * 0.2).normalized(), float(lengths[e[1]]))
				_fall_s[e[1]] = k * 0.25 * near

# ---------------------------------------------------------------- 0.2.137: electrocuted
## A shock that lands: every muscle locks at once. The body's held hard (strength all the way up, what you see is the
## body) in a rigid pose: the arms thrown out and up and bent at the elbow, the head snapped back, the back arched;
## and it shakes: every 40 ms each part's pose is twisted a little a different way and it's given a jolt. When it
## ends the NPC lets it fall (go_limp: the active fall, then the get-up).
var shock_t := 0.0
var _shock_pose := {}
var _jit := {}
var _jit_t := 0.0

func shock(secs: float) -> void:
	shock_t = secs
	limp = false
	stun = 0.0
	for p in strength: strength[p] = 1.0
	_shock_pose.clear()
	for p in bodies:
		if targets.has(p) and _ok(p): _shock_pose[p] = targets[p]
	if not (_ok("chest")): return
	var ch: RigidBody3D = bodies["chest"]
	var cb: Transform3D = ch.global_transform * (offsets["chest"] as Transform3D)
	var fwd := cb.basis.z.normalized()
	var up := cb.basis.y.normalized()
	var left := cb.basis.x.normalized()
	for side in [["l_upperarm", "l_forearm", 1.0], ["r_upperarm", "r_forearm", -1.0]]:
		if not _ok(side[0]): continue
		var out: Vector3 = left * float(side[2])
		var rd := (out * 0.75 + up * 0.4 + fwd * 0.4).normalized()
		var fd := (rd * 0.3 + up * 0.8 + fwd * 0.35 - out * 0.25).normalized()
		var top := _top(side[0])
		_shock_pose[side[0]] = _aim(bodies[side[0]], top, rd, float(lengths[side[0]]))
		if _ok(side[1]): _shock_pose[side[1]] = _aim(bodies[side[1]], top + rd * float(lengths[side[0]]), fd, float(lengths[side[1]]))
	if _ok("head"):
		_shock_pose["head"] = _aim(bodies["head"], _top("head"), (up * 0.85 - fwd * 0.5).normalized(), float(lengths["head"]))
	if _shock_pose.has("chest"):
		var T: Transform3D = _shock_pose["chest"]
		_shock_pose["chest"] = Transform3D(Basis(left, -0.22) * T.basis, T.origin)
	wake()

func _shock_tick(dt: float) -> Dictionary:
	shock_t -= dt
	_jit_t -= dt
	if _jit_t <= 0.0:
		_jit_t = 0.04
		for p in _shock_pose:
			var amp := 0.07 if (p.ends_with("thigh") or p.ends_with("shin") or p == "pelvis") else 0.2
			var ax := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1))
			if ax.length() < 0.01: ax = Vector3.UP
			_jit[p] = Basis(ax.normalized(), randf_range(-amp, amp))
			if _ok(p) and p != "pelvis":
				var rb: RigidBody3D = bodies[p]
				rb.apply_central_impulse(Vector3(randf_range(-1, 1), randf_range(-0.5, 1), randf_range(-1, 1)) * rb.mass * (0.25 if amp > 0.1 else 0.08))
	var out := {}
	for p in _shock_pose:
		var T: Transform3D = _shock_pose[p]
		out[p] = Transform3D((_jit.get(p, Basis()) as Basis) * T.basis, T.origin)
	return out
