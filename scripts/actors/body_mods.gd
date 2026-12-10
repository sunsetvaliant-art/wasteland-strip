class_name BodyMods
extends SkeletonModifier3D
## Everything we do to a character's skeleton on top of its animation, in one modifier so the order is fixed:
##   1. ragdoll: bones follow the physics bodies (nothing else applies once dead, except severing)
##   2. lean: bend the spine (aim pitch for gunmen, a hunch and head loll for zombies)
##   3. hands: analytic two-bone IK for each arm to a target (holding a gun, or a zombie's grasping reach)
##   4. severed limbs: the bone is crushed to nothing at its joint, so the limb disappears into a stump
## In "gib" mode it does the opposite of 4: only one limb chain shows, steered by its own rigid body.

var rig                              # Rig
var ragdoll                          # Ragdoll, when dead
var look_yaw := 0.0                  # where the eyes are pointed relative to the body: + = left (radians)
var look_pitch := 0.0                # + = up
var hip_yaw := 0.0                   # legs swung toward the direction of travel, chest stays put
var hunch := 0.0                     # zombie stoop, radians
var head_tilt := Vector2.ZERO        # zombie head loll (roll, yaw)
var upright := 0.0                   # 0.2.122: 0..1, how much of the clip's forward stoop is taken out (zombies stand up)
var lean_keep := 0.0                 # 0.2.131: radians of the stoop left in when they're stood up (the spec: 5-10 degrees)
var shoulder_roll := 0.0             # 0.2.131: one shoulder up, the other down (radians, about the way it faces)
var arm_reach := 0.0                 # 0.2.131: both arms brought up toward what it's after (radians at the shoulder)
var reach_skip := {}                 # "L"/"R": an arm that doesn't reach (broken, gone, or held by the IK)
var kick := 0.0                      # 0..1: the right leg thrown out in front, the body leaning back off it
var strike := 0.0                    # 0..1 through a swing of the right arm: wound up over the shoulder, then down across
var air := 0.0                       # 0 on the ground .. 1 in the air (0.2.113: the jump pose below, not the old tuck)
const AIR_SIGN := 1.0
# 0.2.113: grounded movement
var near := false                    # close enough to the camera for the finer layers (inertia, feet, shoulders)
var on_ground := true                # standing on something (the feet are put on it)
var vy := 0.0                        # how fast we're going up (+) or down, for the jump pose
var air_t := 0.0                     # seconds off the ground
var land := 0.0                      # 0..1: the knees giving under a landing, decays
var feet_w := 1.0                    # how much the feet follow the ground (eased off when running)
var body: CollisionObject3D          # our own body, left out of the ground checks
var relax_shoulders := true
var ik := {}                         # "L"/"R" -> {"target": Node3D, "pole": Vector3 (world dir), "w": float, "rot": Basis (hand basis offset) or null}
var severed := {}                    # bone index -> true (root of a removed chain)
var crushed := {}                    # every bone index inside a removed chain
# gib mode
var gib_root := -1
var gib_bodies := {}                 # bone index -> [RigidBody3D, Transform3D offset]
var gib_chain := {}

func _process_modification_with_delta(_delta: float) -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	if gib_root >= 0:
		_gib_pose(sk)
		return
	if ragdoll and is_instance_valid(ragdoll) and not ragdoll.powered:
		ragdoll.drive(sk, crushed)
		_blend_t = -1.0
		_last_rot = []
	else:
		_inertia(sk)
		_lean(sk)
		if not _hits.is_empty(): _recoil(sk)
		if near:
			_feet(sk)
			if relax_shoulders: _shoulders(sk)
		for side in ik:
			_arm_ik(sk, side, ik[side])
		if not limp.is_empty(): _limp(sk)
		# 0.2.132: a powered zombie: this pose is where its bodies are pushed; what's shown has the weak parts' bodies
		# over it
		if ragdoll and is_instance_valid(ragdoll):
			ragdoll.capture(sk, _delta)
			ragdoll.drive_blend(sk, crushed)
	for b in severed:
		var g := sk.get_bone_global_pose(b)
		sk.set_bone_global_pose(b, Transform3D(g.basis.scaled(Vector3.ONE * 0.001), g.origin))

func _bone(n: String) -> int:
	return rig.bone(n)

# ---------------------------------------------------------------- 0.2.120: limp arms
## A hard blow to an arm knocks it loose for a moment: it hangs and swings like a pendulum off the shoulder (with the
## blow, and with the body's own lurching about) and the animation takes it back over. A broken one (BodyMods.hit_arm
## broken) stays loose for good: it dangles and swings as they walk.
var limp := {}                       # "L"/"R" -> {w, broken, sw (hand's swing off hanging straight, world), sv}
const LIMP_BONES := {"L": ["LeftArm", "LeftForeArm", "LeftHand"], "R": ["RightArm", "RightForeArm", "RightHand"]}
var _limp_bv := Vector3.ZERO
func hit_arm(side: String, push: Vector3, broken: bool) -> void:
	var l: Dictionary = limp.get(side, {"w": 0.0, "broken": false, "sw": Vector3.ZERO, "sv": Vector3.ZERO})
	l.w = 1.0
	l.broken = bool(l.broken) or broken
	l.sv = (l.sv as Vector3) + Vector3(push.x, 0.0, push.z) * 2.2
	limp[side] = l

func _limp(sk: Skeleton3D) -> void:
	var dt := clampf(_last_dt, 0.001, 0.05)
	var bv := body.get("velocity") as Vector3 if body and body.get("velocity") != null else Vector3.ZERO
	var acc := (bv - _limp_bv) / dt
	_limp_bv = bv
	var inv := sk.global_transform.basis.inverse()
	for side in limp.keys():
		var l: Dictionary = limp[side]
		if not l.broken:
			l.w = move_toward(float(l.w), 0.0, dt * 1.1)
			if float(l.w) <= 0.0:
				limp.erase(side)
				continue
		# the pendulum: pulled back to hanging, damped, thrown the other way when the body lurches
		var sw: Vector3 = l.sw
		var sv: Vector3 = l.sv
		sv += (-sw * 26.0 - sv * 2.6 - Vector3(acc.x, 0.0, acc.z) * 0.045) * dt
		sw = (sw + sv * dt).limit_length(1.1)
		sw.y = 0.0
		l.sw = sw
		l.sv = sv
		var w := smoothstep(0.0, 1.0, float(l.w))
		var names: Array = LIMP_BONES[side]
		var ua := _bone(names[0])
		var fa := _bone(names[1])
		var hd := _bone(names[2])
		if ua < 0 or fa < 0 or hd < 0 or crushed.has(ua): continue
		var hang: Vector3 = (inv * (Vector3.DOWN + sw)).normalized()
		_point_bone(sk, ua, fa, hang, w)
		var hang2: Vector3 = (inv * (Vector3.DOWN + sw * 1.3 + Vector3(0, 0, 0))).normalized()
		_point_bone(sk, fa, hd, hang2, w)

## Turn bone b (about its own joint) so the line to its child c points along `dir` (skeleton space), by w
func _point_bone(sk: Skeleton3D, b: int, c: int, dir: Vector3, w: float) -> void:
	var gb := sk.get_bone_global_pose(b)
	var gc := sk.get_bone_global_pose(c)
	var cur := gc.origin - gb.origin
	if cur.length() < 0.0001: return
	var q := Quaternion(cur.normalized(), dir.normalized())
	_rotate_global(sk, b, Basis(Quaternion.IDENTITY.slerp(q, w)))

func _rotate_global(sk: Skeleton3D, b: int, q: Basis) -> void:
	var g := sk.get_bone_global_pose(b)
	sk.set_bone_global_pose(b, Transform3D(q * g.basis, g.origin))

## The look: yaw and pitch shared out up the spine so the head points where the eyes are and the chest comes
## round with it. The hips can swing toward the way we're walking (strafing) with the spine unwinding it.
const LOOK_SPLIT := [["Spine", 0.14, 0.18], ["Chest", 0.14, 0.18], ["UpperChest", 0.14, 0.14], ["Neck", 0.24, 0.22], ["Head", 0.34, 0.28]]
func _lean(sk: Skeleton3D) -> void:
	var up := Vector3.UP
	if abs(hip_yaw) > 0.001:
		var hb := _bone("Hips")
		if hb >= 0: _rotate_global(sk, hb, Basis(up, hip_yaw))
		var sb := _bone("Spine")
		if sb >= 0: _rotate_global(sk, sb, Basis(up, -hip_yaw * 0.55))
		var cb := _bone("Spine1")
		if cb >= 0: _rotate_global(sk, cb, Basis(up, -hip_yaw * 0.45))
	if air > 0.001:
		_air_pose(sk)
	if kick > 0.001:
		var hinge := Vector3(1, 0, 0)
		var th := _bone("RightUpLeg")
		var sh := _bone("RightLeg")
		var sp := _bone("Spine")
		if th >= 0: _rotate_global(sk, th, Basis(hinge, -1.45 * kick * AIR_SIGN))
		if sh >= 0: _rotate_global(sk, sh, Basis(hinge, 0.9 * (1.0 - kick) * kick * 4.0 * AIR_SIGN))
		if sp >= 0: _rotate_global(sk, sp, Basis(hinge, 0.28 * kick * AIR_SIGN))
	if strike > 0.001:
		var hinge2 := Vector3(1, 0, 0)
		var ua := _bone("RightArm")
		var fa := _bone("RightForeArm")
		var up2 := 1.0 - smoothstep(0.25, 0.6, strike)          # raised, then brought down
		var a := lerpf(0.9, -2.3 * AIR_SIGN, up2) if strike < 0.98 else 0.0
		if ua >= 0: _rotate_global(sk, ua, Basis(hinge2, a * sin(minf(strike * 1.2, 1.0) * PI) * 0.9))
		if fa >= 0: _rotate_global(sk, fa, Basis(hinge2, -0.5 * up2 * AIR_SIGN))
		var sp2 := _bone("Spine1")
		if sp2 >= 0: _rotate_global(sk, sp2, Basis(Vector3.UP, (0.5 - smoothstep(0.2, 0.7, strike)) * 0.7 * sin(strike * PI)))
	if not (abs(look_yaw) < 0.0005 and abs(look_pitch) < 0.0005 and hunch == 0.0 and head_tilt == Vector2.ZERO and upright == 0.0) \
			and OS.get_environment("NOCHAIN") == "":
		_spine(sk, up)
	_shamble(sk)

## 0.2.131 (the melee spec's walkers): the shoulders rolled off level, and the arms brought up toward you when it's
## after you (a bit when it's wandering). After the spine, so the arms go up from where the chest has put them
func _shamble(sk: Skeleton3D) -> void:
	if absf(shoulder_roll) > 0.001:
		for n in ["LeftShoulder", "RightShoulder"]:
			var b := _bone(n)
			if b >= 0: _rotate_global(sk, b, Basis(Vector3(0, 0, 1), shoulder_roll))
	if arm_reach > 0.001:
		for e in [["L", "LeftArm"], ["R", "RightArm"]]:
			if reach_skip.has(e[0]) or (ik.has(e[0]) and float(ik[e[0]].w) > 0.05): continue
			var b2 := _bone(e[1])
			if b2 < 0 or crushed.has(b2): continue
			_rotate_global(sk, b2, Basis(Vector3(1, 0, 0), -arm_reach))      # (the body faces +Z: - brings it forward)

func _spine(sk: Skeleton3D, up: Vector3) -> void:
	# 0.2.122: stand them up: how far the clip has the trunk leaning forward (hips to neck, in the skeleton's own
	# space, the body facing +Z), that much taken back out of the spine and chest, the head kept level. A zombie that
	# stands up straight puts its head, chest and legs where you'd expect, so a swing at a height lands there
	var straight := 0.0
	if upright > 0.0:
		var hb := sk.find_bone("Hips")
		var nb := sk.find_bone("Neck")
		if hb >= 0 and nb >= 0:
			var v := sk.get_bone_global_pose(nb).origin - sk.get_bone_global_pose(hb).origin
			straight = clampf(atan2(v.z, v.y) - lean_keep, -0.2, 1.2) * upright
	var cum := 0.0
	for e in LOOK_SPLIT:
		var b: int = sk.find_bone(e[0])
		if b < 0:
			continue
		cum += look_yaw * float(e[1])
		var right := Basis(up, cum) * Vector3(-1, 0, 0)     # the body faces +Z in skeleton space
		var p: float = look_pitch * float(e[2])
		if e[0] in ["Spine", "Chest"]: p -= hunch * 0.5 - straight * 0.5
		if e[0] == "Head": p += hunch * 0.6 - straight * 0.85
		var q := Basis(up, look_yaw * float(e[1])) * Basis(right, p)
		if e[0] == "Head" and head_tilt != Vector2.ZERO:
			q = q * Basis(Vector3(0, 0, 1), head_tilt.x) * Basis(up, head_tilt.y)
		_rotate_global(sk, b, q)

## 0.2.113: the jump (the old pose tucked the knees up under you, and the legs ran on in the air). Off the ground the
## locomotion plays its idle (Rig.locomote), and on top of it: leaving the ground the legs drive straight with the
## toes pointed and the arms swing up; going up, the lead leg comes forward and the trailing one folds; coming down
## both reach for the ground under you, the arms out for balance. The landing itself (the knees giving) is in _feet.
func _air_pose(sk: Skeleton3D) -> void:
	var hinge := Vector3(1, 0, 0)          # body faces +Z: a - angle swings a thigh forward
	var push := (1.0 - smoothstep(0.0, 0.16, air_t)) * air
	var rise := smoothstep(-1.5, 2.5, vy) * air * (1.0 - push)
	var fall := (1.0 - smoothstep(-1.5, 2.5, vy)) * air * (1.0 - push)
	for e in [["Left", 1.0], ["Right", -1.0]]:
		var lead: bool = e[0] == "Left"
		var th := _bone(e[0] + "UpLeg")
		var sh := _bone(e[0] + "Leg")
		var ft := _bone(e[0] + "Foot")
		var thigh := (-0.28 if lead else 0.1) * rise + (-0.18 if lead else -0.1) * fall
		var knee := (0.5 if lead else 0.75) * rise + (0.3 if lead else 0.4) * fall + 0.05 * push
		var foot := 0.45 * push + (0.25 if not lead else 0.1) * rise - 0.12 * fall
		if th >= 0: _rotate_global(sk, th, Basis(hinge, thigh * AIR_SIGN))
		if sh >= 0: _rotate_global(sk, sh, Basis(hinge, knee * AIR_SIGN))
		if ft >= 0: _rotate_global(sk, ft, Basis(hinge, foot * AIR_SIGN))
		var ua := _bone(e[0] + "Arm")
		if ua >= 0 and not ik.has("L" if lead else "R"):
			_rotate_global(sk, ua, Basis(hinge, -0.5 * push - 0.25 * rise) * Basis(Vector3(0, 0, 1), (0.15 * rise + 0.5 * fall) * float(e[1])))
	var sp := _bone("Spine")
	if sp >= 0: _rotate_global(sk, sp, Basis(hinge, (0.12 * rise + 0.08 * fall - 0.05 * push) * AIR_SIGN))

# ------------------------------------------------------------------------------------------------ 0.2.113: inertia
## Switching clips: instead of the old crossfade (half of one pose mixed with half of the next, so stops and turns
## went mushy) the new clip takes over at once and the pose we had carries on with the speed it was moving at, the
## difference dying away over the blend time ("dead blending"): an arm still swinging finishes its swing, the body
## carries into a stop.
var _last_rot: Array = []            # each bone's rotation last frame (what was shown, before the lean and the rest)
var _prev_rot: Array = []
var _last_hips := Vector3.ZERO
var _prev_hips := Vector3.ZERO
var _last_dt := 0.016
var _old_rot: Array = []
var _old_vel: Array = []             # axis * radians a second, in the bone's parent space
var _old_hips := Vector3.ZERO
var _old_hips_v := Vector3.ZERO
var _blend_t := -1.0
var _blend_T := 0.25
var _t_us := 0

## Rig calls this as it switches clips; t: seconds the old pose takes to hand over
func begin_blend(t: float) -> void:
	if _last_rot.is_empty() or _prev_rot.size() != _last_rot.size() or t <= 0.0:
		return
	_old_rot = _last_rot.duplicate()
	_old_vel.resize(_old_rot.size())
	for i in _old_rot.size():
		var dq: Quaternion = (_last_rot[i] as Quaternion) * (_prev_rot[i] as Quaternion).inverse()
		if dq.w < 0.0: dq = -dq
		var ang := 2.0 * acos(clampf(dq.w, -1.0, 1.0))
		var ax := Vector3(dq.x, dq.y, dq.z)
		_old_vel[i] = (ax.normalized() * (ang / maxf(_last_dt, 0.001))) if ax.length() > 1e-6 else Vector3.ZERO
	_old_hips = _last_hips
	_old_hips_v = (_last_hips - _prev_hips) / maxf(_last_dt, 0.001)
	_blend_T = clampf(t * 0.9, 0.12, 0.4)
	_blend_t = 0.0

func _inertia(sk: Skeleton3D) -> void:
	var now := Time.get_ticks_usec()
	var dt := clampf((now - _t_us) / 1e6, 0.0, 0.1) if _t_us > 0 else 0.016
	_t_us = now
	if not near:
		_blend_t = -1.0
		_last_rot = []
		return
	var n := sk.get_bone_count()
	var hb := _bone("Hips")
	if _blend_t >= 0.0 and _old_rot.size() == n:
		_blend_t += dt
		var k := clampf(_blend_t / _blend_T, 0.0, 1.0)
		var w := k * k * k * (k * (k * 6.0 - 15.0) + 10.0)          # quintic: no jolt at either end
		var tau := _blend_T * 0.45
		var travel := tau * (1.0 - exp(-_blend_t / tau))               # how far the old motion has carried, slowing
		for i in n:
			var v: Vector3 = _old_vel[i]
			var q_old: Quaternion = _old_rot[i]
			var sp := v.length()
			if sp > 1e-4:
				q_old = Quaternion(v / sp, minf(sp * travel, 1.2)) * q_old
			sk.set_bone_pose_rotation(i, q_old.slerp(sk.get_bone_pose_rotation(i), w))
		if hb >= 0:
			var p_old := _old_hips + _old_hips_v * travel
			sk.set_bone_pose_position(hb, p_old.lerp(sk.get_bone_pose_position(hb), w))
		if k >= 1.0: _blend_t = -1.0
	# remember what's shown now, for the next switch
	_prev_rot = _last_rot
	_last_rot = []
	_last_rot.resize(n)
	for i in n: _last_rot[i] = sk.get_bone_pose_rotation(i)
	_prev_hips = _last_hips
	if hb >= 0: _last_hips = sk.get_bone_pose_position(hb)
	_last_dt = maxf(dt, 0.001)

# ------------------------------------------------------------------------------------------------ 0.2.113: hits
## Where a hit lands, the body gives: the bones around it are knocked the way the blow was going and swing back, a
## quick rise and a slower settle with a little overshoot, harder the bigger the change in speed (dv, m/s). A blow
## off the body's centre line also turns the chest (the torque of it: r x F). Several can stack.
const REACT := {"head": [["Head", 1.0], ["Neck", 0.6], ["UpperChest", 0.25]],
	"chest": [["UpperChest", 0.8], ["Chest", 0.6], ["Spine", 0.35], ["Neck", -0.3]],
	"pelvis": [["Spine", 0.5], ["Hips", 0.25], ["Chest", 0.2]],
	"l_upperarm": [["LeftShoulder", 0.6], ["LeftArm", 1.0], ["UpperChest", 0.2]], "r_upperarm": [["RightShoulder", 0.6], ["RightArm", 1.0], ["UpperChest", 0.2]],
	"l_forearm": [["LeftArm", 0.5], ["LeftForeArm", 1.0]], "r_forearm": [["RightArm", 0.5], ["RightForeArm", 1.0]],
	"l_thigh": [["LeftUpLeg", 0.9], ["Spine", 0.2]], "r_thigh": [["RightUpLeg", 0.9], ["Spine", 0.2]],
	"l_shin": [["LeftLeg", 0.8], ["LeftUpLeg", 0.4]], "r_shin": [["RightLeg", 0.8], ["RightUpLeg", 0.4]]}
var _hits: Array = []                # [[bone index, axis (skeleton space), peak radians], ...], t, tau

func react(part: String, dir_w: Vector3, point_w: Vector3, dv: float) -> void:
	var sk := get_skeleton()
	if sk == null or ragdoll or dv < 0.03: return
	var inv := sk.global_transform.affine_inverse()
	var up := Vector3.UP
	var d: Vector3 = (inv.basis * dir_w).normalized()
	var ax := up.cross(d)
	if ax.length() < 0.01: ax = Vector3(1, 0, 0)
	ax = ax.normalized()
	var peak := clampf(0.18 + dv * 0.32, 0.0, 0.95)
	var bones := []
	for e in REACT.get(part, REACT.chest):
		var b := _bone(str(e[0])) if str(e[0]) != "LeftShoulder" and str(e[0]) != "RightShoulder" else sk.find_bone(str(e[0]))
		if b >= 0: bones.append([b, ax, peak * float(e[1])])
	# off-centre: the chest turns with it
	var sb := _bone("Spine1")
	if sb >= 0:
		var r: Vector3 = inv * point_w - sk.get_bone_global_pose(sb).origin
		var tw := clampf(r.cross(d).y * 3.0, -1.0, 1.0)
		if absf(tw) > 0.05: bones.append([sb, Vector3.UP, peak * 0.55 * tw])
	_hits.append([bones, 0.0, clampf(0.07 + dv * 0.02, 0.07, 0.13)])
	if _hits.size() > 6: _hits.pop_front()

func _recoil(sk: Skeleton3D) -> void:
	var dt := clampf(_last_dt, 0.0, 0.05) if near else 0.033
	var i := 0
	while i < _hits.size():
		var h: Array = _hits[i]
		h[1] = float(h[1]) + dt
		var t: float = h[1]
		var tau: float = h[2]
		# up to the peak at tau, then back down with a small swing past
		var x := t / tau
		var k := x * exp(1.0 - x) - 0.12 * sin(clampf((t - tau * 2.0) / (tau * 4.0), 0.0, 1.0) * PI) * exp(-maxf(t - tau * 2.0, 0.0) / (tau * 3.0))
		if t > tau * 9.0:
			_hits.remove_at(i)
			continue
		for e in h[0]:
			_rotate_global(sk, int(e[0]), Basis(e[1] as Vector3, float(e[2]) * k))
		i += 1

# ------------------------------------------------------------------------------------------------ 0.2.113: the feet
## Each foot put on the ground under it: the clips were made on the flat, so each foot is raised or lowered by how
## far the ground under it is from the ground under us, the hips drop for the lower one (a leg can't stretch), and
## the knees bend to suit (two-bone IK); the foot turned to lie on the slope. A landing drops the hips the same way,
## the feet held where they were, so the knees give. Eased off while running (the feet are mostly in the air).
func _feet(sk: Skeleton3D) -> void:
	var w := feet_w * (1.0 if on_ground else 0.0)
	var lw := land
	if w <= 0.01 and lw <= 0.01: return
	var xf := sk.global_transform
	var inv := xf.affine_inverse()
	var up_s := (inv.basis * Vector3.UP).normalized()
	var sc := xf.basis.get_scale().y
	var base_y: float = rig.global_position.y
	var space := sk.get_world_3d().direct_space_state if sk.is_inside_tree() else null
	var legs := []
	var drop := 0.0
	for pre in ["Left", "Right"]:
		var th := _bone(pre + "UpLeg")
		var kn := _bone(pre + "Leg")
		var ft := _bone(pre + "Foot")
		if th < 0 or kn < 0 or ft < 0: return
		var F := xf * sk.get_bone_global_pose(ft).origin
		var delta := 0.0
		var nrm := Vector3.UP
		if space and w > 0.01:
			var q := PhysicsRayQueryParameters3D.create(F + Vector3.UP * 0.55, F + Vector3.DOWN * 0.7, 1)
			if body: q.exclude = [body.get_rid()]
			var h := space.intersect_ray(q)
			if not h.is_empty():
				delta = clampf(float(h.position.y) - base_y, -0.4, 0.4) * w
				nrm = h.normal
				if nrm.y < 0.6: nrm = Vector3.UP
		legs.append([th, kn, ft, F, delta, nrm])
		drop = minf(drop, delta)
	drop -= 0.2 * lw          # the landing
	var hb := _bone("Hips")
	if hb >= 0 and drop < -0.001:
		var g := sk.get_bone_global_pose(hb)
		sk.set_bone_global_pose(hb, Transform3D(g.basis, g.origin + up_s * (drop / maxf(sc, 0.0001))))
	for L in legs:
		var target: Vector3 = L[3] + Vector3.UP * float(L[4])
		_leg_ik(sk, L[0], L[1], L[2], inv * target)
		if w > 0.01 and (L[5] as Vector3).y < 0.999:
			var n_s: Vector3 = (inv.basis * (L[5] as Vector3)).normalized()
			var fg := sk.get_bone_global_pose(L[2])
			var tilt := _swing(up_s, n_s).slerp(Basis(), 1.0 - w * 0.8)
			sk.set_bone_global_pose(L[2], Transform3D(tilt * fg.basis, fg.origin))

## Two-bone IK for a leg (thigh, knee, foot) to a target in skeleton space, the knee bending the way it already is
func _leg_ik(sk: Skeleton3D, a: int, e: int, h: int, T: Vector3) -> void:
	var S := sk.get_bone_global_pose(a).origin
	var E := sk.get_bone_global_pose(e).origin
	var H := sk.get_bone_global_pose(h).origin
	if H.distance_to(T) < 0.0005: return
	var la := S.distance_to(E)
	var lb := E.distance_to(H)
	var d: float = clamp(S.distance_to(T), abs(la - lb) + 0.001, la + lb - 0.001)
	var dir := (T - S).normalized()
	var bend := E - (S + H) * 0.5
	var perp := (bend - dir * bend.dot(dir))
	if perp.length() < 0.001: perp = Vector3(0, 0, 1)            # straight leg: the knee goes forward (body faces +Z)
	perp = perp.normalized()
	var cos_a: float = clamp((la * la + d * d - lb * lb) / (2.0 * la * d), -1.0, 1.0)
	var E2 := S + dir * la * cos_a + perp * la * sqrt(1.0 - cos_a * cos_a)
	var fb := sk.get_bone_global_pose(h).basis
	_rotate_global(sk, a, _swing(E - S, E2 - S))
	var E_now := sk.get_bone_global_pose(e).origin
	var H_now := sk.get_bone_global_pose(h).origin
	_rotate_global(sk, e, _swing(H_now - E_now, T - E_now))
	# the foot keeps the way it was pointing (not swung round with the shin)
	var hg := sk.get_bone_global_pose(h)
	sk.set_bone_global_pose(h, Transform3D(fb, hg.origin))

# ------------------------------------------------------------------------------------------------ 0.2.113: shoulders
## The clips came over with the collarbones lifted, so everyone stood with their shoulders shrugged up round their
## ears and the arms hanging out from the sides. Each collarbone is brought back down to sit no higher than the
## skeleton's own relaxed rest, while the arm's down or forward (raising an arm over the head still lifts it).
var _clav_rest := {}
func _shoulders(sk: Skeleton3D) -> void:
	for pre in ["Left", "Right"]:
		var c := sk.find_bone(pre + "Shoulder")
		var u := _bone(pre + "Arm")
		var f := _bone(pre + "ForeArm")
		if c < 0 or u < 0 or f < 0: continue
		if not _clav_rest.has(c):
			var d0 := sk.get_bone_global_rest(u).origin - sk.get_bone_global_rest(c).origin
			_clav_rest[c] = asin(clampf(d0.normalized().y, -1.0, 1.0)) - 0.09   # a touch below the T-pose: arms down
		var C := sk.get_bone_global_pose(c).origin
		var U := sk.get_bone_global_pose(u).origin
		var F := sk.get_bone_global_pose(f).origin
		if (F - U).normalized().y > 0.45: continue          # the arm's up: the shoulder goes with it
		var d := U - C
		var el := asin(clampf(d.normalized().y, -1.0, 1.0))
		var over: float = el - float(_clav_rest[c])
		if over <= 0.01: continue
		var ax := d.cross(Vector3.UP)
		if ax.length() < 1e-4: continue
		_rotate_global(sk, c, Basis(ax.normalized(), over * 0.9))
		# the upper arm turned back half as much: the arm comes in to the side instead of hanging out from it
		_rotate_global(sk, u, Basis(ax.normalized(), -over * 0.45))

## Two-bone IK in skeleton space: shoulder (Arm) - elbow (ForeArm) - wrist (Hand). Elbow bends towards the pole.
func _arm_ik(sk: Skeleton3D, side: String, s: Dictionary) -> void:
	var t0 = s.get("target")
	if t0 == null or not is_instance_valid(t0) or float(s.w) <= 0.0:
		return              # (0.2.148: untyped till it's checked: a grip on a weapon just put away had been freed)
	var t: Node3D = t0
	var pre := "Left" if side == "L" else "Right"
	var a := _bone(pre + "Arm")
	var e := _bone(pre + "ForeArm")
	var h := _bone(pre + "Hand")
	if a < 0 or e < 0 or h < 0:
		return
	var inv := sk.global_transform.affine_inverse()
	var T: Vector3 = inv * t.global_position
	# the target is the grip itself: back the wrist off so the palm sits on it and the fingers wrap round
	if s.has("fingers"):
		var tb: Basis = (inv.basis * t.global_transform.basis).orthonormalized()
		var sc: float = sk.global_transform.basis.get_scale().x
		var fw: Vector3 = (tb * (s.fingers as Vector3)).normalized()
		var pw: Vector3 = (tb * (s.palm as Vector3)).normalized()
		T -= (fw * float(s.get("reach", 0.085)) + pw * float(s.get("thick", 0.035))) / max(sc, 0.0001)
	var S := sk.get_bone_global_pose(a).origin
	var E := sk.get_bone_global_pose(e).origin
	var H := sk.get_bone_global_pose(h).origin
	var la := S.distance_to(E)
	var lb := E.distance_to(H)
	T = H.lerp(T, clamp(float(s.w), 0.0, 1.0))
	var d: float = clamp(S.distance_to(T), abs(la - lb) + 0.001, la + lb - 0.001)
	var dir := (T - S).normalized()
	var pole: Vector3 = (inv.basis * (s.pole as Vector3)).normalized()
	var perp := (pole - dir * pole.dot(dir)).normalized()
	if perp.length() < 0.5:
		perp = Vector3.DOWN
	var cos_a: float = clamp((la * la + d * d - lb * lb) / (2.0 * la * d), -1.0, 1.0)
	var E2 := S + dir * la * cos_a + perp * la * sqrt(1.0 - cos_a * cos_a)
	# upper arm: swing so it points at the new elbow
	_rotate_global(sk, a, _swing(E - S, E2 - S))
	# forearm: swing so it points at the target (positions re-read after the parent moved)
	var E_now := sk.get_bone_global_pose(e).origin
	var H_now := sk.get_bone_global_pose(h).origin
	_rotate_global(sk, e, _swing(H_now - E_now, T - E_now))
	# hand: turn it so the fingers and the palm face the way the grip wants (given in the target's own space)
	if s.has("fingers"):
		var t_basis: Basis = (inv.basis * t.global_transform.basis).orthonormalized()
		var f_w: Vector3 = (t_basis * (s.fingers as Vector3)).normalized()
		var p_w: Vector3 = (t_basis * (s.palm as Vector3)).normalized()
		p_w = (p_w - f_w * p_w.dot(f_w)).normalized()
		var hl := _hand_axes(sk, h, pre)
		var L := Basis(hl[0], hl[1], hl[0].cross(hl[1]))
		var W := Basis(f_w, p_w, f_w.cross(p_w))
		var want := (W * L.inverse()).orthonormalized()
		var hg := sk.get_bone_global_pose(h)
		var blend: float = clamp(float(s.w), 0.0, 1.0)
		var b := hg.basis.orthonormalized().slerp(want, blend)
		sk.set_bone_global_pose(h, Transform3D(b.scaled(hg.basis.get_scale()), hg.origin))
		if s.has("curl"): _curl(sk, pre, h, float(s.curl) * blend)

## 0.2.148: the fingers closed round a grip (a weapon's handle): each finger bent about its own knuckle line toward
## the palm, the middle joint most; the thumb across a little. The first-person arms held the handle between two flat
## hands
const CURL_SEGS := [["Proximal", "Intermediate", 1.15], ["Intermediate", "Distal", 1.45], ["Distal", "", 0.85]]
func _curl(sk: Skeleton3D, pre: String, h: int, k: float) -> void:
	if k <= 0.01: return
	var hg := sk.get_bone_global_pose(h)
	var pal: Vector3 = (hg.basis.orthonormalized() * (_hand_axes(sk, h, pre)[1] as Vector3)).normalized()
	for fn in ["Index", "Middle", "Ring", "Little", "Thumb"]:
		var thumb: bool = fn == "Thumb"
		var segs: Array = [["Proximal", "Distal", 0.5], ["Distal", "", 0.6]] if thumb else CURL_SEGS
		var b0 := sk.find_bone(pre + fn + str(segs[0][0]))
		var b1 := sk.find_bone(pre + fn + str(segs[0][1]))
		if b0 < 0 or b1 < 0: continue
		var d0: Vector3 = sk.get_bone_global_pose(b1).origin - sk.get_bone_global_pose(b0).origin
		var ax := d0.cross(pal)
		if ax.length() < 1e-5: continue
		ax = ax.normalized()
		for sg in segs:
			var b := sk.find_bone(pre + fn + str(sg[0]))
			if b < 0: break
			_rotate_global(sk, b, Basis(ax, float(sg[2]) * k))

## The hand bone's own finger direction and palm normal (in its local space), from the rest pose:
## fingers = toward the middle knuckle, palm = straight down in the T-pose.
var _axes := {}
func _hand_axes(sk: Skeleton3D, h: int, pre: String) -> Array:
	if _axes.has(h):
		return _axes[h]
	var rest := sk.get_bone_global_rest(h)
	var m := sk.find_bone(pre + "MiddleProximal")
	var f := Vector3.UP
	if m >= 0:
		f = (rest.basis.inverse() * (sk.get_bone_global_rest(m).origin - rest.origin)).normalized()
	var p := (rest.basis.inverse() * Vector3.DOWN).normalized()
	p = (p - f * p.dot(f)).normalized()
	_axes[h] = [f, p]
	return _axes[h]

static func _swing(from: Vector3, to: Vector3) -> Basis:
	var f := from.normalized()
	var t := to.normalized()
	var ax := f.cross(t)
	if ax.length() < 1e-5:
		return Basis()
	return Basis(ax.normalized(), f.angle_to(t))

# ---------------------------------------------------------------- gib mode
func setup_gib(root_bone: int, bodies: Dictionary) -> void:
	gib_root = root_bone
	gib_bodies = bodies
	var sk := get_skeleton()
	gib_chain = {root_bone: true}
	for i in sk.get_bone_count():
		var p := sk.get_bone_parent(i)
		if p >= 0 and gib_chain.has(p):
			gib_chain[i] = true

func _gib_pose(sk: Skeleton3D) -> void:
	var inv := sk.global_transform.affine_inverse()
	var first: Array = gib_bodies[gib_root]
	var root_world: Transform3D = (first[0] as Node3D).global_transform * (first[1] as Transform3D)
	var anchor := (inv * root_world).origin
	# everything outside the chain shrinks to nothing at the cut
	for i in sk.get_bone_count():
		if sk.get_bone_parent(i) < 0 and not gib_chain.has(i):
			sk.set_bone_global_pose(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), anchor))
	for b in gib_bodies:
		var e: Array = gib_bodies[b]
		if not is_instance_valid(e[0]):
			continue
		sk.set_bone_global_pose(b, inv * ((e[0] as Node3D).global_transform * (e[1] as Transform3D)))
