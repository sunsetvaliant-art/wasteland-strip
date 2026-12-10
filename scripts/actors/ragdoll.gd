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
	["l_shin", "LeftLeg", "LeftFoot", 0.058, "l_thigh", 4.5, 1.02, 70, 10],
	["r_thigh", "RightUpLeg", "RightLeg", 0.08, "pelvis", 8.0, 1.0, 60, 20],
	["r_shin", "RightLeg", "RightFoot", 0.058, "r_thigh", 4.5, 1.02, 70, 10],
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
var blen := {}                       # 0.2.147: part -> its bone's own length, joint to joint (the legs' IK)
var pivot_local := {}                # 0.2.147: part -> its joint, in its parent body's space (hips, shoulders, knees...)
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
		blen[p[0]] = (z - a).length()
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
		pivot_local[p[0]] = (bodies[p[4]] as RigidBody3D).global_transform.affine_inverse() * pivot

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

var _world_t := 9.0                  # 0.2.147: since its bodies started touching the world
func _set_world(on: bool) -> void:
	if on == _world: return
	_world = on
	if on: _world_t = 0.0
	for b in bodies.values():
		if is_instance_valid(b):
			(b as RigidBody3D).collision_layer = layer_bits() if on else 0
			(b as RigidBody3D).collision_mask = (1 | layer_bits()) if on else 0

## Knocked flat (true): every part lets go. Getting up (false): the strength comes back from nothing
func go_limp(on: bool) -> void:
	limp = on
	stun = 0.35 if on else 0.0
	# (0.2.147: down, it doesn't skate on across the ground)
	for b in bodies.values():
		if is_instance_valid(b): (b as RigidBody3D).linear_damp = Tune.f("rg_limp_damp") if on else 0.15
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
	# (0.2.147, the user: the muscles stronger: a blow stuns them, it doesn't empty them. Half what it took before,
	# and the legs and the core keep a quarter whatever happens: the balance brain is what decides a fall now)
	var drain := clampf(0.3 + dv * 0.5, 0.2, 1.0) * (1.3 if leg else 1.0) * 0.5 * Tune.f("rg_drain")
	if stag and leg: _sweep_leg(part, impulse, dv)
	# 0.2.133: how much of the blow each other part feels (a blow to the middle throws the head and arms and buckles
	# the knees; one to the head rocks the chest; a leg takes the other leg and the hips with it)
	var spread: Dictionary = SPREAD.get(part, SPREAD.chest)
	_drain(part, drain)
	for q in spread: _drain(q, drain * float(spread[q]))
	var mdv := Tune.f("rg_max_dv")     # (0.2.148: PART_MAX_DV, set in the dev room)
	var imp := (impulse * Tune.f("rg_hit_k")).limit_length(rb.mass * mdv)
	rb.apply_impulse(imp, at - rb.global_position)
	# the parts that went with it get a share of the shove (so the arms fly with a body blow)
	for q in spread:
		if float(spread[q]) >= 0.5 and bodies.has(q) and is_instance_valid(bodies[q]):
			var qb: RigidBody3D = bodies[q]
			qb.apply_central_impulse((impulse * float(spread[q]) * 0.3 * Tune.f("rg_hit_k")).limit_length(qb.mass * mdv * 0.7))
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
	var floor_s := Tune.f("rg_floor") if (p == "pelvis" or p == "chest" or p.ends_with("thigh") or p.ends_with("shin")) else 0.0
	if strength.has(p): strength[p] = maxf(float(strength[p]) - d, minf(floor_s, float(strength[p])))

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

var _over_t := 0.0
static var snaps := 0                # (how often that's happened: the test counts)
## every body where the animation has it, still (0.2.150)
func snap_to_targets() -> void:
	snaps += 1
	for p in bodies:
		var rb: RigidBody3D = bodies[p]
		if not is_instance_valid(rb) or cut.has(p) or not targets.has(p): continue
		var T: Transform3D = targets[p]
		rb.global_transform = Transform3D(T.basis.orthonormalized(), T.origin)
		rb.linear_velocity = tvel.get(p, Vector3.ZERO)
		rb.angular_velocity = Vector3.ZERO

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
	elif stag:
		_stag_tick(dt)
		src = _stag_t
		if not stag:           # (it's just decided: on its feet again, or going over)
			src = targets
	# 0.2.150: on its feet (not falling, getting up or staggering) with its hips' body turned over from where the
	# animation has them for a quarter of a second: put back where they belong. A body the weak muscles can't haul
	# over stays upside down under a zombie that's walking and swinging (the bug report's)
	if src == targets and not stag and shock_t <= 0.0 and bodies.has("pelvis") and targets.has("pelvis") \
			and float(owner_actor.get("rise_t")) <= 0.0 and float(owner_actor.get("down_t")) <= 0.0:
		var pb: RigidBody3D = bodies["pelvis"]
		var off := (targets["pelvis"] as Transform3D).basis.orthonormalized().y.angle_to(pb.global_transform.basis.orthonormalized().y) if is_instance_valid(pb) else 0.0
		_over_t = (_over_t + dt) if off > deg_to_rad(100.0) else 0.0
		if _over_t > 0.25:
			_over_t = 0.0
			snap_to_targets()
	var core := 1.0
	for p in bodies:
		var rb: RigidBody3D = bodies[p]
		if not is_instance_valid(rb) or cut.has(p): continue
		var s: float = 0.0 if limp else minf(float(strength.get(p, 1.0)) + dt * Tune.f("rg_regen"), 1.0)
		strength[p] = s
		if limp: s = float(_fall_s.get(p, 0.0))
		elif shock_t > 0.0: s = 1.0
		elif stag: s = float(_stag_s.get(p, 0.0))
		if p == "pelvis" or p == "chest": core = minf(core, s)
		var want_show := 1.0 if (limp or shock_t > 0.0 or stag) else clampf((1.0 - s) * 1.7, 0.0, 1.0)
		var sh: float = show.get(p, 0.0)
		show[p] = move_toward(sh, want_show, dt * (14.0 if want_show > sh else 2.5))
		if s <= 0.01 or not src.has(p): continue
		var T: Transform3D = src[p]
		var gap := T.origin - rb.global_position
		# teleported (or a long way off after a get-up): there, not dragged there
		if gap.length() > 1.5 and not _world:
			rb.global_transform = Transform3D(T.basis.orthonormalized(), T.origin)     # (0.2.148: a sheared pose set on a body: Jolt complained)
			rb.linear_velocity = Vector3.ZERO
			rb.angular_velocity = Vector3.ZERO
			continue
		# (0.2.147: stronger: 0.85 / 0.65 of the gap's velocity a step, were 0.75 / 0.5)
		var k := clampf(s * (0.85 if p == "pelvis" or shock_t > 0.0 else 0.65), 0.0, 1.0)
		if stag and (p.ends_with("thigh") or p.ends_with("shin")): k = clampf(s, 0.0, 1.0)      # (the stepping legs: right there)
		k = clampf(k * Tune.part(p, "mus"), 0.0, 1.0)     # (0.2.149: the dev room's "Muscle" for that part)
		# staggering, the trunk isn't dragged anywhere: the balance brain pushes it (_stag_tick), it's only turned
		if not (stag and (p == "pelvis" or p == "chest")):
			rb.linear_velocity = rb.linear_velocity.lerp((tvel.get(p, Vector3.ZERO) + gap / FOLLOW_T).limit_length(20.0), k)
		var q := (T.basis.orthonormalized() * rb.global_transform.basis.orthonormalized().inverse()).get_rotation_quaternion()
		var ang := q.get_angle()
		if ang > PI: ang -= 2.0 * PI
		var av := Vector3.ZERO
		if absf(ang) > 0.0005: av = (q.get_axis() * ang / FOLLOW_T).limit_length(40.0)
		rb.angular_velocity = rb.angular_velocity.lerp(av, k)
		if rb.sleeping: rb.sleeping = false
	# 0.2.147: nothing flies: a body switched onto the world inside the ground (a foot through it in the animation)
	# was shoved out at 6-15 m/s and the whole zombie went with it, "ragdolled completely". Held for a
	# quarter second after to 1 m/s upwards, and to 7 m/s ever
	_world_t += dt
	for p2 in bodies:
		var rb2: RigidBody3D = bodies[p2]
		if not is_instance_valid(rb2): continue
		var lv := rb2.linear_velocity
		if _world_t < 0.25 and lv.y > 1.0: lv.y = 1.0          # (pushed up out of the ground: not launched)
		if lv.length() > 7.0: lv = lv.limit_length(7.0)
		rb2.linear_velocity = lv
	# back on its feet with the core and legs strong again: off the ragdoll layer (the capsule's the body again)
	if not limp and not stag and _world and core > 0.85 and _legs_min() > 0.85: _set_world(false)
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

# ---------------------------------------------------------------- 0.2.147: the balance brain (the user's spec)
## "Their feet need to stay animated and their core hold them up, but the rest of their body parts flail and fight
## the direction of movement as they try to right themselves; whatever direction they were sent in they stumble in
## until they right themselves. If they find a gutter or an edge or a fence or a car or a pool whilst stumbling, it
## has its consequences."
## Knocked off balance, a powered body stops following its animation and this takes over, every physics step:
## - The centre of mass and its speed, from the bodies. Treated as a pendulum on its feet (the linear inverted
##   pendulum of the robotics balance work: SIMBICON, Kenwright's stepping, the capture point), the point it has to
##   put a foot on to stop (the capture point) is where it is plus its speed x sqrt(height / g).
## - The core holds it up: the trunk's held at its standing height over its feet and pushed by the pendulum's own
##   physics (it accelerates away from the foot it's over, pulled back by one stepped past it), and turned upright.
##   That's the only made-up force; everything else is the bodies.
## - The feet: planted where they are, until the capture point's out of reach of where they stand; then one steps
##   (the one on that side, or the trailing one), lifted and put down a little past the capture point, as far as the
##   leg reaches. The legs are posed by IK from the hips to the feet and their bodies driven there, so they're
##   physical: a foot that meets a kerb, a fence, a car or another body is stopped by it, and a step that's stopped
##   is a trip. A step off an edge goes down to whatever's there (a gutter drops it; nothing there, a pool, and it
##   goes in).
## - The arms flail out and up, thrown against the way it's going, and windmill; the head's loose.
## - It decides: settled over its feet and still (a quarter second) and it's back on its animation; over-balanced
##   past what a step can catch, tripped, folded too far over, sunk too low or nine steps on and still going, and it
##   goes limp (the old active fall: hands out, head tucked) and down.
## A blow while it's staggering knocks it on; one to a leg it's standing on sweeps that foot out from under it.
var stag := false
var _stag_t := {}
var _stag_s := {}
var st_feet := {}                    # "l"/"r" -> {pos, swing, from, to, s, T, lag, swept, want, drop}
var st_h0 := 0.95
var st_gy := 0.0
var st_steps := 0
var st_age := 0.0
var st_ok := 0.0
var st_trip := false
var st_last := 9.0
var st_result := ""                  # (tests) "up" / "fell: why"
var st_xi := Vector3.ZERO            # (tests) the capture point
var _st_ray_t := 0.0
var _st_bump_t := 0.0
var st_behind := 0.0
var st_legs_out := -1.0
var st_last_foot := ""
var st_c := Vector3.ZERO             # the brain's own pendulum: where it has the trunk (xz) and how fast
var st_v := Vector3.ZERO
const ST_G := 9.8
const LEGS := {"l": ["l_thigh", "l_shin", 1.0], "r": ["r_thigh", "r_shin", -1.0]}

func com_state(trunk := false) -> Array:
	var m := 0.0
	var c := Vector3.ZERO
	var v := Vector3.ZERO
	for p in (["pelvis", "chest", "head"] if trunk else bodies.keys()):
		if not bodies.has(p): continue
		if cut.has(p): continue
		var rb: RigidBody3D = bodies[p]
		if not is_instance_valid(rb): continue
		m += rb.mass
		c += rb.global_position * rb.mass
		v += rb.linear_velocity * rb.mass
	if m <= 0.0: return [Vector3.ZERO, Vector3.ZERO, 0.0]
	return [c / m, v / m, m]

func _ankle(leg: String) -> Vector3:
	var sh: String = LEGS[leg][1]
	if not _ok(sh): return _top(LEGS[leg][0])
	var rb: RigidBody3D = bodies[sh]
	return _top(sh) + rb.global_transform.basis.y.normalized() * float(blen.get(sh, 0.42))

func _ground(at: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.9, at + Vector3.DOWN * 2.6, 1)
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return (r.position as Vector3).y if not r.is_empty() else NAN

func _chest_frame() -> Basis:
	var ch: RigidBody3D = bodies["chest"]
	return (ch.global_transform * (offsets["chest"] as Transform3D)).basis.orthonormalized()

## Off balance: the brain takes the body. False if it can't (a leg gone, already down)
func stagger_begin() -> bool:
	if not powered or limp or shock_t > 0.0: return false
	for p in ["pelvis", "chest", "l_thigh", "l_shin", "r_thigh", "r_shin"]:
		if not _ok(p): return false
	if stag: return true
	stag = true
	st_age = 0.0
	st_steps = 0
	st_ok = 0.0
	st_trip = false
	st_last = 9.0
	st_behind = 0.0
	st_legs_out = -1.0
	st_last_foot = ""
	st_result = ""
	var cs := com_state(true)
	var com: Vector3 = cs[0]
	var gy := _ground(com)
	var al := _ankle("l")
	var ar := _ankle("r")
	st_gy = gy if not is_nan(gy) else minf(al.y, ar.y) - 0.08
	st_h0 = clampf(com.y - st_gy, 0.72, 1.25)
	st_c = Vector3(com.x, 0.0, com.z)
	var v0: Vector3 = cs[1]
	st_v = Vector3(v0.x, 0.0, v0.z).limit_length(2.2)
	for leg in LEGS:
		var a := _ankle(leg)
		st_feet[leg] = {"pos": a, "swing": false, "from": a, "to": a, "s": 0.0, "T": 0.3, "lag": 0.0, "swept": 0.0, "want": a, "drop": 0.0}
	_set_world(true)
	wake()
	return true

## the trunk given a shove (on top of what the blow did to the part it landed on)
func shove(dv: Vector3) -> void:
	for p in ["pelvis", "chest"]:
		if _ok(p): (bodies[p] as RigidBody3D).linear_velocity += dv
	if stag: st_v += Vector3(dv.x, 0.0, dv.z)

## a blow to a leg while it's staggering: a planted foot's knocked from under it
func _sweep_leg(part: String, impulse: Vector3, dv: float) -> void:
	var leg := "l" if part.begins_with("l_") else "r"
	if not st_feet.has(leg): return
	var f: Dictionary = st_feet[leg]
	var flat := Vector3(impulse.x, 0.0, impulse.z)
	if flat.length() < 0.01: return
	if not bool(f.swing):
		f.pos = (f.pos as Vector3) + flat.normalized() * clampf(dv * 0.14, 0.06, 0.45)
		f.swept = clampf(dv * 0.12, 0.12, 0.4)
	# a heavy one (a sledgehammer, a wound-up bat) takes the legs out: half a stumbling step and it's going over
	if dv >= Tune.f("st_sweep_dv"):
		st_trip = true
		st_legs_out = 0.15

## where a part's joint is now: on its parent body (so the legs and arms go where the hips and chest take them; from
## the part's own end they hung back where they'd been, and held the body there)
func _jtop(p: String) -> Vector3:
	var par := ""
	for e in PARTS:
		if e[0] == p: par = e[4]
	if par != "" and _ok(par) and pivot_local.has(p): return (bodies[par] as RigidBody3D).global_transform * (pivot_local[p] as Vector3)
	return _top(p)

func _ik_leg(leg: String, F: Vector3, fwd: Vector3) -> void:
	var th: String = LEGS[leg][0]
	var sh: String = LEGS[leg][1]
	var H := _jtop(th)
	var a: float = blen.get(th, 0.42)
	var b: float = blen.get(sh, 0.42)
	var to := F - H
	var d := clampf(to.length(), absf(a - b) + 0.02, a + b - 0.01)
	var dir := to.normalized() if to.length() > 0.001 else Vector3.DOWN
	var pole := fwd - dir * fwd.dot(dir)
	pole = pole.normalized() if pole.length() > 0.01 else fwd
	var ca := clampf((a * a + d * d - b * b) / (2.0 * a * d), -1.0, 1.0)
	var K := H + dir * a * ca + pole * a * sqrt(1.0 - ca * ca)
	var Fd := H + dir * d
	_stag_t[th] = _aim(bodies[th], H, (K - H).normalized(), float(lengths[th]))
	_stag_t[sh] = _aim(bodies[sh], K, (Fd - K).normalized(), float(lengths[sh]))
	var ls := clampf((float(strength.get(th, 1.0)) + float(strength.get(sh, 1.0))) * 0.5 + 0.35, 0.55, 1.0)
	ls = clampf(ls * Tune.f("st_legs"), 0.1, 1.5)
	_stag_s[th] = ls
	_stag_s[sh] = ls

func _stag_tick(dt: float) -> void:
	st_age += dt
	st_last += dt
	_stag_t.clear()
	_stag_s.clear()
	if not (_ok("pelvis") and _ok("chest") and _ok("l_shin") and _ok("r_shin")):
		_stag_end(true, Vector3.ZERO, "a leg gone")
		return
	# the pendulum is the trunk (hips, chest, head): the legs are what's stepping under it (counted in, their stepping
	# pushed it on)
	var cs := com_state(true)
	var com: Vector3 = cs[0]
	var v: Vector3 = cs[1]
	_st_ray_t -= dt
	if _st_ray_t <= 0.0:
		_st_ray_t = 0.033
		var g := _ground(com)
		if not is_nan(g): st_gy = lerpf(st_gy, g, 0.5)
	var h := com.y - st_gy
	var w0 := sqrt(ST_G / maxf(st_h0, 0.5))
	# the pendulum's the brain's own (what it thinks it's doing), kept honest by the bodies: where they really are
	# and how fast they're going pull it back (a wall it's run into stops it)
	var cm := Vector3(com.x, 0.0, com.z)
	st_c = st_c.lerp(cm, clampf(dt * 6.0, 0.0, 1.0))
	st_v = st_v.lerp(Vector3(v.x, 0.0, v.z), clampf(dt * 0.8, 0.0, 1.0))
	var fv := st_v
	var c2 := st_c
	var xi := c2 + fv / w0
	st_xi = xi
	var legs_s := 0.0
	for p in ["l_thigh", "l_shin", "r_thigh", "r_shin"]: legs_s += float(strength.get(p, 1.0)) * 0.25
	var core_s := minf(float(strength.get("pelvis", 1.0)), float(strength.get("chest", 1.0)))
	var cb := _chest_frame()
	var fwd := Vector3(cb.z.x, 0.0, cb.z.z)
	fwd = fwd.normalized() if fwd.length() > 0.05 else Vector3.FORWARD
	var left := Vector3(cb.x.x, 0.0, cb.x.z)
	left = left.normalized() if left.length() > 0.05 else fwd.cross(Vector3.UP)
	# the feet it's standing on
	var stance: Array = []
	var swinging := ""
	for leg in st_feet:
		var f: Dictionary = st_feet[leg]
		f.swept = maxf(float(f.swept) - dt, 0.0)
		if bool(f.swing): swinging = leg
		elif float(f.swept) <= 0.0: stance.append(leg)
	var sup_c := c2
	var cop := c2
	if stance.size() == 2:
		var A: Vector3 = st_feet.l.pos
		var B: Vector3 = st_feet.r.pos
		A.y = 0.0
		B.y = 0.0
		var ab := B - A
		var t := clampf((xi - A).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var Q := A + ab * t
		cop = Q + (xi - Q).limit_length(0.12)
		# (the support's the line between the feet: a capture point anywhere along it is caught, however wide the
		# stance; measured from the middle it kept stepping, stood still in a long stride)
		sup_c = Q
	elif stance.size() == 1:
		var A1: Vector3 = st_feet[stance[0]].pos
		A1.y = 0.0
		cop = A1 + (xi - A1).limit_length(0.12)
		sup_c = A1
	# the core holds it up and the pendulum carries it
	var support := (1.0 if stance.size() > 0 else 0.3) * clampf(legs_s * 1.3, 0.35, 1.0)
	# (the damping's the hips and ankles fighting it, the brakes a real body has that a point on a stick doesn't)
	var a_xz := ((c2 - cop) * (w0 * w0) - fv * Tune.f("st_damp")) if stance.size() > 0 else Vector3.ZERO
	st_v += a_xz * dt
	st_c += st_v * dt
	var a_y := clampf((ST_G + Tune.f("st_hold") * (st_h0 - h) - 9.0 * v.y) * support, 0.0, 24.0)
	# the trunk driven along the pendulum (across the ground) and held up (the height)
	var want_v := st_v + (st_c - cm) / 0.12
	for p in ["pelvis", "chest"]:
		var rbt: RigidBody3D = bodies[p]
		var lv := rbt.linear_velocity
		var hv := Vector3(lv.x, 0.0, lv.z).lerp(want_v, 0.5)
		rbt.linear_velocity = Vector3(hv.x, lv.y + a_y * dt, hv.z)
	# a step: when where it has to be is out of reach of where it stands
	var e := xi - sup_c
	var smax := Tune.f("st_step_max")
	var max_step := lerpf(smax * 0.42, smax, clampf(legs_s, 0.0, 1.0))
	if swinging == "" and st_last > 0.05 and (e.length() > Tune.f("st_catch") or stance.size() < 2):
		var pick := ""
		for leg in st_feet:
			if float(st_feet[leg].swept) > 0.0: pick = leg
		if pick == "":
			# the trailing foot (the one further from where it has to be); never the same one twice running
			# unless it's going sideways that way (a side-shuffle: the leading foot first)
			var lat := e.dot(left)
			var dl: float = Vector3(st_feet.l.pos.x, 0, st_feet.l.pos.z).distance_to(xi)
			var dr: float = Vector3(st_feet.r.pos.x, 0, st_feet.r.pos.z).distance_to(xi)
			pick = "l" if dl > dr else "r"
			if absf(lat) > e.length() * 0.75 and st_last_foot == "": pick = "l" if lat > 0.0 else "r"
			if pick == st_last_foot: pick = "r" if pick == "l" else "l"
		var other := "r" if pick == "l" else "l"
		var op: Vector3 = st_feet[other].pos
		op.y = 0.0
		var side: float = LEGS[pick][2]
		var T0 := Tune.f("st_step_t")
		var T := clampf(T0 - e.length() * 0.12, T0 * 0.54, T0) / clampf(legs_s, 0.5, 1.0)
		# where the capture point will be when the foot comes down: it runs away from the foot it's over at e^(w t)
		# (aiming at where it is now, every step fell short and the stagger ran away with it)
		var xi_t := cop + (xi - cop) * exp(w0 * T * Tune.f("st_predict"))
		var e_t := xi_t - sup_c
		var tgt := xi_t + (e_t.normalized() if e_t.length() > 0.01 else fwd) * 0.05 + left * side * 0.08
		var rel := tgt - op
		var lw := rel.dot(left) * side
		if lw < 0.12: tgt += left * side * (0.12 - lw)
		rel = tgt - op
		if rel.length() > max_step: tgt = op + rel.normalized() * max_step
		var gy2 := _ground(Vector3(tgt.x, com.y, tgt.z))
		var drop := st_gy - (gy2 if not is_nan(gy2) else st_gy - 2.0)
		tgt.y = (gy2 if not is_nan(gy2) else st_gy - 2.0) + 0.1
		var f2: Dictionary = st_feet[pick]
		f2.from = _ankle(pick)
		f2.to = tgt
		f2.s = 0.0
		f2.swing = true
		f2.lag = 0.0
		f2.drop = drop
		f2.T = T
		swinging = pick
		st_last_foot = pick
		if OS.get_environment("STAG_DBG") != "":
			print("STEP %s t %.2f c %s v %s xi %s cop %s sup %s -> %s (other %s, max %.2f, T %.2f)" % [pick, st_age, str(c2.snapped(Vector3.ONE * 0.01)), str(fv.snapped(Vector3.ONE * 0.01)), str(xi.snapped(Vector3.ONE * 0.01)), str(cop.snapped(Vector3.ONE * 0.01)), str(sup_c.snapped(Vector3.ONE * 0.01)), str(tgt.snapped(Vector3.ONE * 0.01)), str(op.snapped(Vector3.ONE * 0.01)), max_step, T])
	# the swinging foot along its way: up and over, down past the capture point
	for leg in st_feet:
		var f3: Dictionary = st_feet[leg]
		if not bool(f3.swing):
			f3.want = f3.pos
			continue
		f3.s = float(f3.s) + dt / float(f3.T)
		var k := minf(float(f3.s), 1.0)
		var u := k * k * (3.0 - 2.0 * k)
		var fr: Vector3 = f3.from
		var tt: Vector3 = f3.to
		var want := fr.lerp(tt, u) + Vector3.UP * Tune.f("st_lift") * sin(PI * k) * clampf(fr.distance_to(tt) * 2.0, 0.3, 1.0)
		f3.want = want
		var act := _ankle(leg)
		# (across the ground: a foot that can't get as low as it was put, the shin's capsule on the ground, is no trip)
		var gap := Vector2(act.x - want.x, act.z - want.z).length()
		f3.lag = (float(f3.lag) + dt) if (gap > 0.22 and k > 0.25) else maxf(float(f3.lag) - dt, 0.0)
		if float(f3.lag) > 0.1:
			# held back: by something (a kerb, a fence, a car, a body: it's tripped over it, the foot stays caught there)
			# or only by its own legs (the step's cut short where it got to)
			var q := PhysicsRayQueryParameters3D.create(act + Vector3.UP * 0.05, want + Vector3.UP * 0.05, 1 | layer_bits())
			q.exclude = bodies.values().map(func(b): return (b as RigidBody3D).get_rid())
			var blocked := not get_world_3d().direct_space_state.intersect_ray(q).is_empty()
			f3.swing = false
			f3.pos = Vector3(act.x, tt.y, act.z)
			st_last = 0.0
			st_steps += 1
			if blocked:
				st_trip = true
				var ch: RigidBody3D = bodies["chest"]
				if fv.length() > 0.1: ch.apply_torque_impulse(Vector3.UP.cross(fv.normalized()) * 9.0)
		elif float(f3.s) >= 1.0:
			f3.swing = false
			# down where it was put (the leg's body a step behind it is still on its way there)
			f3.pos = tt if Vector2(act.x - tt.x, act.z - tt.z).length() < 0.25 else Vector3(act.x, tt.y, act.z)
			st_last = 0.0
			st_steps += 1
			# a step down off an edge: lower from here (a gutter); nothing there (a pool, a drop) and it's going in
			if float(f3.drop) > 0.22: st_h0 = maxf(st_h0 - float(f3.drop) * 0.5, 0.62)
			if float(f3.drop) > 0.7:
				_stag_end(true, fv, "stepped off an edge")
				return
	for leg in st_feet: _ik_leg(leg, st_feet[leg].want, fwd)
	# the limbs carried along with the trunk (their drive's from where it's going, not just where it is)
	var pv: Vector3 = (bodies["pelvis"] as RigidBody3D).linear_velocity
	for p2 in bodies:
		if p2 == "pelvis" or p2 == "chest": continue
		var keep := 0.35 if (p2.ends_with("shin") and not bool(st_feet.get("l" if p2.begins_with("l_") else "r", {}).get("swing", false))) else (0.8 if p2.ends_with("thigh") else 1.0)
		tvel[p2] = pv * keep
	# the trunk turned upright (it leans a little into its stagger), the head loose on it
	var up := (Vector3.UP - a_xz * 0.012).normalized()
	_stag_t["pelvis"] = _aim(bodies["pelvis"], _top("pelvis"), up, float(lengths["pelvis"]))
	_stag_t["chest"] = _aim(bodies["chest"], _top("chest"), up, float(lengths["chest"]))
	var ck := Tune.f("st_core")
	_stag_s["pelvis"] = (0.45 + 0.4 * core_s) * ck
	_stag_s["chest"] = (0.35 + 0.4 * core_s) * ck
	if _ok("head"):
		_stag_t["head"] = _aim(bodies["head"], _jtop("head"), (cb.y + fwd * 0.1).normalized(), float(lengths["head"]))
		_stag_s["head"] = 0.35
	# the arms: out, up and thrown against the way it's going, windmilling
	var away := -fv.normalized() if fv.length() > 0.2 else Vector3.ZERO
	for sd in [["l_upperarm", "l_forearm", 1.0], ["r_upperarm", "r_forearm", -1.0]]:
		var ua: String = sd[0]
		var fa: String = sd[1]
		if not _ok(ua): continue
		var sg: float = sd[2]
		var ph := st_age * Tune.f("st_flail") + sg * 1.3
		var out := left * sg
		var rd := (out * 0.75 + Vector3.UP * (0.25 + 0.2 * cos(ph)) + away * 0.45 + fwd * 0.35 * sin(ph)).normalized()
		var fd := (rd + Vector3.UP * 0.35 + fwd * 0.3).normalized()
		var top := _jtop(ua)
		_stag_t[ua] = _aim(bodies[ua], top, rd, float(lengths[ua]))
		_stag_s[ua] = Tune.f("st_arms") * clampf(float(strength.get(ua, 1.0)) + 0.3, 0.2, 1.0)
		if _ok(fa):
			_stag_t[fa] = _aim(bodies[fa], top + rd * float(blen.get(ua, 0.28)), fd, float(lengths[fa]))
			_stag_s[fa] = Tune.f("st_arms") * 0.78 * clampf(float(strength.get(fa, 1.0)) + 0.3, 0.2, 1.0)
	# knocking into the others
	_st_bump_t -= dt
	if _st_bump_t <= 0.0 and fv.length() > 0.8:
		_st_bump_t = 0.1
		var chp: Vector3 = (bodies["chest"] as Node3D).global_position
		for n in get_tree().get_nodes_in_group("zombies"):
			if n == owner_actor or not is_instance_valid(n) or n.dead or not n.has_method("bumped"): continue
			var to: Vector3 = (n as Node3D).global_position - chp
			to.y = 0.0
			if to.length() < 0.6 and to.dot(fv) > 0.0:
				n.bumped(fv * 0.7, chp)
				shove(-fv * 0.35)
	# the decision
	if st_legs_out >= 0.0:
		st_legs_out -= dt
		if st_legs_out < 0.0:
			_stag_end(true, fv + Vector3(0, -0.5, 0), "legs taken out")
			return
	var tilt := cb.y.angle_to(Vector3.UP)
	if st_trip and e.length() > 0.3:
		_stag_end(true, fv, "tripped")
		return
	if tilt > deg_to_rad(Tune.f("st_fold")):
		_stag_end(true, fv, "folded over")
		return
	if h < st_h0 * Tune.f("st_low"):
		_stag_end(true, fv, "legs went")
		return
	if st_steps >= int(Tune.f("st_max_steps")):
		_stag_end(true, fv, "nine steps and still going")
		return
	# outrunning its feet: the capture point's further than a step for a third of a second (it's had a go), or it's
	# going far too fast to be caught at all
	st_behind = (st_behind + dt) if e.length() > max_step * 1.5 else 0.0
	# (not in its first moments: it always gets a step or two in before it's decided)
	if st_age > 0.4 and (st_behind > Tune.f("st_behind_t") or fv.length() > Tune.f("st_past_v")):
		_stag_end(true, fv, "past catching")
		return
	if stance.is_empty() and swinging == "":
		_stag_end(true, fv, "both feet out from under it")
		return
	st_trip = st_trip and e.length() > 0.12
	if swinging == "" and e.length() < 0.13 and fv.length() < 0.32: st_ok += dt
	else: st_ok = 0.0
	if st_ok > Tune.f("st_settle"):
		_stag_end(false, fv, "up")
		return
	if st_age > 5.0: _stag_end(true, fv, "too long")

func _stag_end(fell: bool, v: Vector3, why: String) -> void:
	stag = false
	tvel.clear()
	_stag_t.clear()
	st_result = ("fell: " + why) if fell else "up"
	if owner_actor and is_instance_valid(owner_actor) and owner_actor.has_method("stagger_over"):
		owner_actor.stagger_over(fell, v)
