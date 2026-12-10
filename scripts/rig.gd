class_name Rig
extends Node3D
## A Meshy/Mixamo character: the model, its skeleton and every animation clip we have, pooled from all the
## character files (they share the Mixamo skeleton, so a clip from one plays on any of them).
## set_motion(speed) blends idle -> walk -> run. Faces -Z like the player and NPC bodies.

const HEIGHT := 1.78
## Every file with clips worth having. All characters are imported with Godot's humanoid retarget (one bone map,
## rests fixed), so a clip from any of them plays on any body.
const CLIP_SOURCES := ["mocap/st_loco", "mocap/st_more", "mocap/st_sprint", "mocap/st_react", "mocap/bn_loco", "mocap/cmu_loco", "ual_loco", "ual_zombie", "player", "warbringer", "scav_hooded", "warboy", "aclip_army", "aclip_soldier", "zombie_hazmat",
	"zombie_runner", "zombie_soldier", "zombie_mx", "zclip_agony", "zclip_dying", "zombie_hollow"]
## Clip sets: which clip does what for each kind of body
const SETS := {
	# 0.2.96: Mixamo's motion capture (tools/bake_mixamo.gd, the FBX on the user's Drive): a walk, a run (your
	# everyday pace), a sprint, a breathing idle and a crouched walk. UAL's (0.2.92) were goofy: its jog was played at
	# two thirds speed. The speeds are the ground speeds the clips were captured at (tools/_stride.gd) so the feet
	# don't skate: the player's 1.6 / 3.2 / 5.8 m/s plays them at 1.14 / 0.89 / 1.2. The crouched idle is still UAL's.
	# 0.2.143 (the user: the shoulders sat high and awkward; real survivors, nothing cartoony): the standing, walking and
	# crouching are motion capture from the 100STYLE dataset (XSens, CC BY 4.0: tools/mocap/, assets/characters/mocap):
	# a relaxed stand, a wary "being followed" walk, a crouched walk and stand. Mixamo's breathing idle held the
	# collarbones up at T-pose height (a shrug); these sit 10 degrees lower.
	# 0.2.144 (the user: if they're realistic, replace the lot): the jog (your everyday 3.2 m/s) is 100STYLE's
	# "rushed" run (2.59 m/s, played at 1.24) and walking backwards its own backward walk (0.69 m/s; quicker than
	# 1.8 times that it's the walk / jog in reverse).
	# 0.2.145 (the user: the realistic sprint, slower is fine): the sprint is 100STYLE's "angry" run, its fastest
	# steady take (3.16 m/s, played at 1.14: you sprint at 3.6, jog at 2.6)
	# 0.2.147 (the user: 100STYLE's run leans forward like he's on the piss; find a normal one, realistically paced):
	# the walk, jog, sprint and walking backwards are Bandai Namco Research's "normal" style motion capture
	# (assets/characters/mocap/bn_loco.glb, tools/mocap/bnr2st.py): a plain upright walk at 1.23 m/s, jog 2.61, sprint
	# 4.31, backwards 1.20, each played at its own pace (you jog at 2.6, sprint at 4.4)
	"unarmed": {"idle": "st_idle", "walk": "bn_walk", "jog": "bn_jog", "run": "bn_sprint", "crouch_idle": "st_crouch_idle", "crouch_walk": "st_crouch_walk",
		"back": "bn_back", "walk_speed": 1.23, "jog_speed": 2.61, "run_speed": 4.31, "crouch_speed": 0.72, "back_speed": 1.2},
	# 0.2.93: the new legs with the rifle carried (Rig._rifle_mixes); the crouches, the shot and the reloads are the
	# soldier clips still. 0.2.144: the legs and body are 100STYLE's: the "SWAT" stand and walk (a squad's wary
	# gait), the rushed run, the crouches; the arms carrying the rifle are still the soldier clips' (RIFLE_MIX)
	"rifle": {"idle": "rifle_idle_mix", "walk": "rifle_walk_mix", "jog": "rifle_jog_mix", "run": "rifle_run_mix", "crouch_idle": "rifle_crouch_idle_mix",
		"crouch_walk": "rifle_crouch_mix", "shoot": "aclip_army__simple_shoot", "reload": "aclip_army__reload_idle", "reload_walk": "aclip_army__reload_walk",
		"back": "rifle_back_mix", "walk_speed": 1.22, "jog_speed": 2.61, "run_speed": 4.31, "crouch_speed": 0.72, "back_speed": 1.2},
	# Zombies move on the Hollow Walker's clips. Each set is a different kind of zombie, and its speeds match its
	# clips' strides (measured off the clips) so the feet don't skate: wander/chase_speed are how fast it goes.
	# walker: walks with purpose, breaks into a run when it's close
	# 0.2.92: the walkers and shamblers shamble (UAL's zombie walk: dragging feet, lolling, arms hanging), not walk
	# 0.2.146: knocked back, they stagger backwards: 100STYLE's drunk backward walk (0.95 m/s, up to 3.2 x
	# for a big shove) where they used to walk forwards, hips twisted, while sliding back
	# 0.2.144: the standing, walking and lurching are 100STYLE motion capture (a performer acting each style): the
	# walker its "zombie" stand, walk (0.77 m/s) and run (1.36: the last few metres' lurch); the shambler the drunk
	# stand and a leg-dragging walk, the drunk stagger when it's after you; the lurcher a limp. The attacks, the
	# screams, the head-down charge and the crawl are the old clips: 100STYLE has only walking about
	"zombie_a": {"back": "st_stagger_back", "back_speed": 0.95, "back_max": 3.2, "idle": "st_zombie_idle", "walk": "st_zombie_walk", "jog": "st_zombie_run", "run": "hollow__Running", "attack": "Zombie_Scratch",
		"spot": "hollow__Zombie_Scream", "walk_speed": 0.77, "jog_speed": 1.36, "run_speed": 4.2, "wander_speed": 0.55, "chase_speed": 1.0, "close_speed": 1.6},
	# shambler: an unsteady drag when it's wandering, a lurching walk when it's after you
	"zombie_b": {"back": "st_stagger_back", "back_speed": 0.95, "back_max": 3.2, "idle": "st_drunk_idle", "walk": "st_drag_walk", "run": "st_drunk_walk", "attack": "Zombie_Scratch",
		"spot": "hollow__Zombie_Scream", "walk_speed": 0.55, "run_speed": 0.9, "wander_speed": 0.38, "chase_speed": 0.85},
	# lurcher: a limp (0.2.74: was the elderly shaky walk; 0.2.144: was Mixamo's zombie walk), then a head-down charge
	"zombie_c": {"back": "st_stagger_back", "back_speed": 0.95, "back_max": 3.2, "idle": "st_limp_idle", "walk": "st_limp_walk", "run": "hollow__Male_Head_Down_Charge",
		"attack": "zombie_soldier__zombie_02_Attack", "spot": "hollow__Zombie_Scream", "walk_speed": 0.75, "run_speed": 4.8, "wander_speed": 0.3,
		"chase_speed": 2.5},
	# 0.2.131 (the melee spec): a zombie with a leg broken or gone drags itself along on its arms for good. Mixamo's
	# zombie crawl, captured at 0.23 m/s (tools/_stride.gd); standing still it's the same clip barely moving
	"zombie_crawl": {"idle": "mx2_zombie_crawl", "idle_speed": 0.12, "walk": "mx2_zombie_crawl", "run": "mx2_zombie_crawl", "attack": "mx2_zombie_crawl",
		"walk_speed": 0.23, "run_speed": 0.23, "wander_speed": 0.16, "chase_speed": 0.36},
}
# 0.2.115 (the user: "zombies move too fast for you to be able to observe the effects of individual knocks"): the
# walkers' last few metres are a lurch (1.6 m/s, was a 3.0 run), runners charge at 2.5 (was 3.2) and are rarer,
# night only makes them keener, not much quicker (NPC)
## Mixamo names (what the rest of the code asks for) -> Godot humanoid profile names (what the bones are now called)
const PROFILE := {"Spine1": "Chest", "Spine2": "UpperChest", "LeftArm": "LeftUpperArm", "LeftForeArm": "LeftLowerArm",
	"RightArm": "RightUpperArm", "RightForeArm": "RightLowerArm", "LeftUpLeg": "LeftUpperLeg", "LeftLeg": "LeftLowerLeg",
	"RightUpLeg": "RightUpperLeg", "RightLeg": "RightLowerLeg", "LeftToeBase": "LeftToes", "RightToeBase": "RightToes"}
static var clip_pool := {}       # clip name -> Animation

static func path_of(key: String) -> String:
	if key.begins_with("mh_"):          # 0.2.75: the MakeHuman people (tools/mh/gen_people.py)
		return "res://assets/characters/mh/people/%s.gltf" % key
	if ResourceLoader.exists("res://assets/characters/%s.glb" % key):
		return "res://assets/characters/%s.glb" % key
	return "res://assets/characters/%s/%s.gltf" % [key, key]

var model: Node3D
var skel: Skeleton3D
var anim: AnimationPlayer
var head_bone := -1
var _cur := ""
var _speed := 0.0
var model_path := ""
var mods: BodyMods
var frozen := false                  # dead: the ragdoll has the bones now
var tint_mat_cache := {}             # original material -> tinted copy (zombies), shared with gibs
var look := {}                       # 0.2.75: what they're wearing and their build (Outfit); {} = as the model was painted
var model_key := ""

## 0.2.75: put clothes on (and set the build: height and width)
func dress(lk: Dictionary) -> void:
	look = lk
	Outfit.dress(model, model_path, model_key, lk)
	set_build(float(lk.get("height", 1.0)), float(lk.get("width", 1.0)))

## just the clothes changed (the player swapping a shirt): the values, nothing rebuilt
func restyle(lk: Dictionary) -> void:
	look = lk
	if Outfit.is_mh(model_key):
		Outfit.dress_mh(model, model_key, lk)
		return
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh and m.mesh.get_meta("outfit_shell", false):
			Outfit.apply(m, lk, model_path)

var _base_scale := 1.0
var _base_y := 0.0
func set_build(h: float, w: float) -> void:
	model.scale = Vector3(_base_scale * w, _base_scale * h, _base_scale * w)
	model.position.y = _base_y * h
var _bone_cache := {}

static var _lib_cache := {}
static func _lib_for(skel_path: NodePath) -> AnimationLibrary:
	var lib: AnimationLibrary = _lib_cache.get(str(skel_path))
	if lib != null: return lib
	lib = AnimationLibrary.new()
	for name in _pool():
		var clip: Animation = clip_pool[name].duplicate()
		for t in clip.get_track_count():
			var p := str(clip.track_get_path(t))
			var colon := p.find(":")
			if colon >= 0:
				clip.track_set_path(t, NodePath(str(skel_path) + p.substr(colon)))
		lib.add_animation(name, clip)
	_lib_cache[str(skel_path)] = lib
	return lib

## 0.2.117: while loading: each model's animations, so the first of them to walk in later doesn't hitch
static func warm_lib(key: String) -> void:
	var p := path_of(key)
	if not ResourceLoader.exists(p): return
	var m: Node = (load(p) as PackedScene).instantiate()
	var sk := m.find_children("*", "Skeleton3D", true, false)
	if not sk.is_empty():
		var aps := m.find_children("*", "AnimationPlayer", true, false)
		var root: Node = m
		if aps.size():
			var ap := aps[0] as AnimationPlayer
			root = ap.get_node_or_null(ap.root_node)
		if root: _lib_for(root.get_path_to(sk[0]))
	m.free()
static func _pool() -> Dictionary:
	if clip_pool.is_empty():
		for src in CLIP_SOURCES:
			var ps: PackedScene = load(path_of(src)) if ResourceLoader.exists(path_of(src)) else null
			if ps == null: continue
			var n := ps.instantiate()
			var ap: AnimationPlayer = n.find_children("*", "AnimationPlayer", true, false)[0] if n.find_children("*", "AnimationPlayer", true, false).size() else null
			if ap:
				for a in ap.get_animation_list():
					if a != "RESET" and not clip_pool.has(a):
						var clip: Animation = ap.get_animation(a).duplicate()
						clip.resource_name = a
						_strip_root_motion(clip)
						clip_pool[a] = clip
			n.free()
		# the Mixamo melee clips (tools/bake_mixamo.gd): kicks, swings, punches, zombie hit reactions and get-ups
		if ResourceLoader.exists("res://assets/characters/mx_clips.res"):
			var lib: AnimationLibrary = load("res://assets/characters/mx_clips.res")
			for a in lib.get_animation_list():
				var clip: Animation = lib.get_animation(a).duplicate()
				clip.resource_name = a
				_strip_root_motion(clip)
				clip_pool[a] = clip
		_rifle_mixes()
	return clip_pool

## 0.2.93: the rifle moves on the new legs: the motion-captured walk, jog, sprint and idle (UAL) from the waist down
## and through the body, the soldier clips' arms carrying the rifle (they had a stiff marching walk and a stilted run)
const ARM_BONES := ["Shoulder", "UpperArm", "LowerArm", "Hand", "Thumb", "Index", "Middle", "Ring", "Little"]
## (0.2.96: the legs are Mixamo's now, like the unarmed set's)
const RIFLE_MIX := {"rifle_idle_mix": ["st_swat_idle", "aclip_army__idle_simple"], "rifle_walk_mix": ["st_swat_walk", "aclip_army__simple_walk"],
	"rifle_jog_mix": ["bn_jog", "aclip_soldier__Rifle_run"], "rifle_run_mix": ["bn_sprint", "aclip_soldier__Rifle_run"],
	"rifle_back_mix": ["bn_back", "aclip_army__simple_walk"], "rifle_crouch_mix": ["st_crouch_walk", "aclip_army__walk_crouch"],
	"rifle_crouch_idle_mix": ["st_crouch_idle", "aclip_army__crouch_idle"]}

static func _rifle_mixes() -> void:
	for nm in RIFLE_MIX:
		var lo: Animation = clip_pool.get(RIFLE_MIX[nm][0])
		var up: Animation = clip_pool.get(RIFLE_MIX[nm][1])
		if lo == null or up == null: continue
		clip_pool[nm] = _mix(lo, up, nm)

static func _is_arm(path: String) -> bool:
	var bone := path.substr(path.find(":") + 1)
	for b in ARM_BONES:
		if bone.contains(b): return true
	return false

## lower's clip with upper's arms in it (upper's timing stretched to lower's length, so both loop together)
static func _mix(lower: Animation, upper: Animation, nm: String) -> Animation:
	var out: Animation = lower.duplicate()
	out.resource_name = nm
	for t in range(out.get_track_count() - 1, -1, -1):
		if _is_arm(str(out.track_get_path(t))): out.remove_track(t)
	var k := lower.length / maxf(upper.length, 0.01)
	for t in upper.get_track_count():
		var path := str(upper.track_get_path(t))
		if not _is_arm(path): continue
		var ty := upper.track_get_type(t)
		if ty != Animation.TYPE_ROTATION_3D and ty != Animation.TYPE_POSITION_3D: continue
		var nt := out.add_track(ty)
		out.track_set_path(nt, upper.track_get_path(t))
		out.track_set_interpolation_type(nt, upper.track_get_interpolation_type(t))
		for i in upper.track_get_key_count(t):
			out.track_insert_key(nt, minf(upper.track_get_key_time(t, i) * k, out.length), upper.track_get_key_value(t, i))
	out.loop_mode = Animation.LOOP_LINEAR
	return out

## Mixamo clips walk the hips forward; we move the body ourselves, so keep the hips over the feet
static func _strip_root_motion(a: Animation) -> void:
	for t in a.get_track_count():
		var p := str(a.track_get_path(t))
		if a.track_get_type(t) == Animation.TYPE_POSITION_3D and p.ends_with(":Hips"):
			for k in a.track_get_key_count(t):
				var v: Vector3 = a.track_get_key_value(t, k)
				a.track_set_key_value(t, k, Vector3(0, v.y, 0))
	var n := a.resource_name.to_lower()
	for w in ["run", "walk", "idle", "crouch", "stagger", "charge", "head_hold", "crawl"]:
		# (0.2.145: and every mocap loop: st_jog and st_back weren't caught by the words and played once, then froze)
		if (n.contains(w) or n.begins_with("loco_") or n.begins_with("st_")) and not n.contains("death") and not n.contains("to_") and not n.contains("reload"):
			a.loop_mode = Animation.LOOP_LINEAR

func load_model(key: String) -> void:
	model_key = key
	model_path = path_of(key)
	var ps: PackedScene = load(model_path)
	model = ps.instantiate()
	# some exports bring collision of their own (a box frozen in the rest pose that outlives the body): none of that
	for co in model.find_children("*", "CollisionObject3D", true, false):
		co.get_parent().remove_child(co)
		co.free()
	add_child(model)
	skel = model.find_children("*", "Skeleton3D", true, false)[0]
	var aps := model.find_children("*", "AnimationPlayer", true, false)
	anim = aps[0] if aps.size() else AnimationPlayer.new()
	if anim.get_parent() == null: model.add_child(anim)
	# every clip in the pool, retargeted by path: the tracks point at Skeleton3D:<bone>
	# 0.2.117: built once per skeleton path and shared (every zombie that came in copied and re-pathed the whole pool:
	# 45-75 ms each, a hitch every time one turned up)
	var skel_path := anim.get_node(anim.root_node).get_path_to(skel)
	var lib := _lib_for(skel_path)
	if anim.has_animation_library("pool"): anim.remove_animation_library("pool")
	anim.add_animation_library("pool", lib)
	# scale to a real person's height, feet on the ground, facing -Z
	# size from the skeleton, not the mesh (some exports carry odd mesh bounds): head bone to foot bone is about
	# 1.52 m on a 1.78 m person, and the ankle sits ~9 cm off the ground
	var into := model.global_transform.affine_inverse() * skel.global_transform if model.is_inside_tree() else _chain_xf(model, skel)
	var hb := skel.find_bone("Head")
	var fb := skel.find_bone("LeftFoot")
	if hb >= 0 and fb >= 0:
		var hy: float = (into * skel.get_bone_global_rest(hb).origin).y
		var fy: float = (into * skel.get_bone_global_rest(fb).origin).y
		var s: float = 1.52 / max(hy - fy, 0.01)
		model.scale = Vector3.ONE * s
		model.position.y = -fy * s + 0.09
	else:
		var aabb := _aabb()
		var s: float = HEIGHT / max(aabb.size.y, 0.01)
		model.scale = Vector3.ONE * s
		model.position.y = -aabb.position.y * s
	model.rotation.y = PI
	_base_scale = model.scale.x
	_base_y = model.position.y
	head_bone = skel.find_bone("Head")
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	play("Idle")
	mods = BodyMods.new()
	mods.rig = self
	skel.add_child(mods)

var _head_hidden := false
var _anim_acc := 0.0
var _anim_ph := randi() % 4
func _process(dt: float) -> void:
	if action != "":
		_action_t -= dt
		if _action_t <= 0.15:
			# 0.2.145: the walking legs stay on while the swing fades out (else its own crouched legs show through)
			if legs_under and _under_ok(action): _under_hold = 0.35
			action = ""
	if anim and not frozen:
		# 0.2.99: people further off are posed less often (every 2nd frame past 35 m, every 4th past 80 m), with the
		# time they missed: a whole skeleton's animation blended for each of them every frame added up
		_anim_acc += dt
		var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
		if cam:
			var d2 := cam.global_position.distance_squared_to(global_position)
			if mods:
				mods.near = d2 < 900.0
				if mods.body == null and get_parent() is CollisionObject3D: mods.body = get_parent()
			var every := 1 if d2 < 1225.0 else (2 if d2 < 6400.0 else 4)
			if every > 1 and (Engine.get_process_frames() + _anim_ph) % every != 0: return
		var adv := _anim_acc
		anim.advance(_anim_acc)
		_anim_acc = 0.0
		if legs_under: _legs_tick(adv)
		if _head_hidden and head_bone >= 0:
			skel.set_bone_pose_scale(head_bone, Vector3.ONE * 0.001)

static func _chain_xf(top: Node3D, n: Node) -> Transform3D:
	var xf := Transform3D()
	var p: Node = n
	while p != top and p != null:
		if p is Node3D: xf = (p as Node3D).transform * xf
		p = p.get_parent()
	return xf

func _aabb() -> AABB:
	var out := AABB()
	var first := true
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (mi as MeshInstance3D).get_aabb()
		b = (model.global_transform.affine_inverse() * (mi as MeshInstance3D).global_transform) * b if mi.is_inside_tree() else b
		out = b if first else out.merge(b)
		first = false
	return out

## Mixamo bone by short name ("Hips", "LeftForeArm"), whichever prefix this export used
func bone(n: String) -> int:
	if _bone_cache.has(n):
		return _bone_cache[n]
	var i := skel.find_bone(PROFILE.get(n, n))
	if i < 0: i = skel.find_bone("mixamorig_" + n)
	if i < 0: i = skel.find_bone(n)
	_bone_cache[n] = i
	return i

## World position of a bone
func bone_pos(n: String) -> Vector3:
	var b := bone(n)
	return skel.global_transform * skel.get_bone_global_pose(b).origin if b >= 0 else global_position

## Every body part's bone, for working out what a bullet hit (nearest bone to the hit point)
const HIT_BONES := {"head": "Head", "chest": "Spine2", "pelvis": "Hips", "l_upperarm": "LeftArm", "l_forearm": "LeftForeArm",
	"r_upperarm": "RightArm", "r_forearm": "RightForeArm", "l_thigh": "LeftUpLeg", "l_shin": "LeftLeg", "r_thigh": "RightUpLeg", "r_shin": "RightLeg"}
const HIT_ENDS := {"head": "HeadTop_End", "chest": "Neck", "pelvis": "Spine", "l_upperarm": "LeftForeArm", "l_forearm": "LeftHand",
	"r_upperarm": "RightForeArm", "r_forearm": "RightHand", "l_thigh": "LeftLeg", "l_shin": "LeftFoot", "r_thigh": "RightLeg", "r_shin": "RightFoot"}
const HIT_RADIUS := {"head": 0.11, "chest": 0.17, "pelvis": 0.15, "l_upperarm": 0.055, "r_upperarm": 0.055, "l_forearm": 0.045,
	"r_forearm": 0.045, "l_thigh": 0.085, "r_thigh": 0.085, "l_shin": 0.06, "r_shin": 0.06}
## Which body part a shot hit: the bullet's path through the body (entry point p, direction dir) against each part
## as a capsule round its bone; the first part the line actually passes through wins.
func part_at(p: Vector3, dir := Vector3.ZERO) -> String:
	var best := "chest"
	var bd := 1e9
	var through := dir.length() > 0.01
	var a0 := p - dir.normalized() * 0.4 if through else p
	var a1 := p + dir.normalized() * 0.9 if through else p
	var first_t := 1e9
	for part in HIT_BONES:
		if mods and mods.crushed.has(bone(HIT_BONES[part])):
			continue
		var a := bone_pos(HIT_BONES[part])
		var b := bone_pos(HIT_ENDS[part])
		var r: float = HIT_RADIUS[part]
		var cp := Geometry3D.get_closest_points_between_segments(a0, a1, a, b)
		var d: float = cp[0].distance_to(cp[1]) - r
		if through and d <= 0.0:
			var t: float = a0.distance_to(cp[0])
			if t < first_t:
				first_t = t
				best = part
				bd = -1.0
		elif first_t == 1e9 and d < bd:
			bd = d
			best = part
	return best

## 0.2.119: a moving point (a weapon's edge from where it was last frame to where it is now) against the body: the
## first part it passes into, where, and how far along (0..1). {} if it misses. pad thickens every part a little.
func sweep(a0: Vector3, a1: Vector3, pad := 0.0) -> Dictionary:
	var out := {}
	var best_t := 2.0
	var L := a0.distance_to(a1)
	for part in HIT_BONES:
		if mods and mods.crushed.has(bone(HIT_BONES[part])):
			continue
		var a := bone_pos(HIT_BONES[part])
		var b := bone_pos(HIT_ENDS[part])
		# (the pad's for the trunk and head: arms and legs are what they are, or they'd catch every blow at the body)
		var r: float = float(HIT_RADIUS[part]) + (pad if part == "head" or part == "chest" or part == "pelvis" else pad * 0.2)
		if part == "chest":
			# the chest's round top stops at the base of the neck (it reached up past the jaw, so a blow at the face
			# went in the chest)
			b = a + (b - a).limit_length(maxf(a.distance_to(b) - r, 0.0))
		var cp := Geometry3D.get_closest_points_between_segments(a0, a1, a, b)
		if cp[0].distance_to(cp[1]) > r: continue
		var t: float = a0.distance_to(cp[0]) / L if L > 0.0001 else 0.0
		if t < best_t:
			best_t = t
			out = {"part": part, "point": cp[1] + (cp[0] - cp[1]).limit_length(r), "t": t}
	return out

## Remove a body part's bone chain from this skeleton (it's become a gib); leaves a stump
func sever(part: String) -> bool:
	if not Ragdoll.CHAIN.has(part):
		return false
	var b := bone(HIT_BONES[part])
	if b < 0 or mods.crushed.has(b):
		return false
	mods.severed[b] = true
	mods.crushed[b] = true
	for i in skel.get_bone_count():
		var pa := skel.get_bone_parent(i)
		if pa >= 0 and mods.crushed.has(pa):
			mods.crushed[i] = true
	Gore.stump(self, b, skel.get_bone_parent(b))
	return true

## Zombie skin: every material tinted grey-green and dirtied (copies, shared with this body's gibs). A dressed body
## (Outfit) takes it as a value.
func tint(c: Color, rough := 0.9) -> void:
	look["tint"] = c
	Outfit.set_tint(model, c)
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.get_meta("mh_mat", false): continue      # the MakeHuman cloth shader takes the tint as an instance colour
		for s in m.mesh.get_surface_count():
			var src: Material = m.mesh.surface_get_material(s)
			if not (src is BaseMaterial3D):
				continue
			if not tint_mat_cache.has(src):
				var t: BaseMaterial3D = src.duplicate()
				t.albedo_color = t.albedo_color * c
				t.roughness = rough
				tint_mat_cache[src] = t
			m.set_surface_override_material(s, tint_mat_cache[src])

## 0.2.141: the clip's mirror image as "<clip>_mir" (ClipMirror), made once and kept with the shared clips
func ensure_mirror(n: String) -> void:
	if not has_clip(n) or has_clip(n + "_mir"): return
	var lib := anim.get_animation_library("pool")
	if lib == null: return
	lib.add_animation(n + "_mir", ClipMirror.build(anim.get_animation("pool/" + n), skel, n + "_mir"))

func has_clip(n: String) -> bool:
	return anim.has_animation("pool/" + n)

func play(n: String, blend := 0.25, speed_scale := 1.0) -> void:
	if not has_clip(n):
		return
	if _cur != n:
		_switch(n, blend, 1.0)
		_cur = n
	anim.speed_scale = speed_scale

## 0.2.113: close to the camera a new clip takes over at once and BodyMods carries the old pose's motion into it
## (inertia blending); further off the plain crossfade (cheaper)
func _switch(n: String, blend: float, speed: float) -> void:
	if mods and mods.near and not frozen:
		anim.play("pool/" + n, 0.0, speed)
		mods.begin_blend(blend)
	else:
		anim.play("pool/" + n, blend, speed)
	# 0.2.141: out of a swing into the walk the legs were already doing: carry on from where they'd got to
	if legs_under and n == _under_clip and _under_w > 0.3:
		anim.seek(_under_t, true)     # (0.2.145: and the legs stay on, in step, while the swing fades: _under_hold)

## speed in m/s: 0 idle, ~1.6 walk, ~5.8 run (old callers; uses the unarmed set)
func set_motion(speed: float) -> void:
	locomote("unarmed", speed, false, 0.0)

var action := ""                     # a one-shot playing over the locomotion (attack, reload, scream)
var airborne := false                # 0.2.113: off the ground: the legs stand (the jump pose goes on top), no running on air
var _action_t := 0.0
## Pick the right clip from a set for how fast and which way we're going (move_angle: radians from the body's
## facing, + = to the left). Sideways the hips swing round toward the direction of travel and the chest stays
## facing forward; going backwards the walk runs in reverse.
func locomote(set_name: String, speed: float, crouch: bool, move_angle: float) -> void:
	_speed = speed
	var st: Dictionary = SETS.get(set_name, SETS.unarmed)
	if action != "":
		mods.hip_yaw = lerpf(mods.hip_yaw, 0.0, 0.2)
		if legs_under: _pick_under(st, speed, crouch, move_angle)
		return
	var back: bool = abs(move_angle) > deg_to_rad(110.0) and speed > 0.3
	var hip := 0.0
	if speed > 0.3:
		hip = move_angle if not back else wrapf(move_angle - PI, -PI, PI)
		hip = clamp(hip, -1.2, 1.2)
	mods.hip_yaw = lerpf(mods.hip_yaw, hip, 0.15)
	var dir := -1.0 if back else 1.0
	if airborne:
		play(st.idle, 0.15)
		return
	if crouch:
		if speed < 0.2: play(st.get("crouch_idle", st.idle), 0.3)
		else: play(st.get("crouch_walk", st.walk), 0.3, dir * clamp(speed / float(st.get("crouch_speed", 1.1)), 0.5, 1.6))
	elif speed < 0.2 and not (st.walk == st.idle and speed > 0.05):
		play(st.idle, 0.3, float(st.get("idle_speed", 1.0)))
	elif back and st.has("back") and has_clip(st.back) and speed < float(st.back_speed) * float(st.get("back_max", 1.8)):
		play(st.back, 0.2, clamp(speed / float(st.back_speed), 0.5, float(st.get("back_max", 1.8))))
	elif speed < float(st.walk_speed) * 1.9:
		play(st.walk, 0.3, dir * clamp(speed / float(st.walk_speed), 0.4, 1.7))
	elif st.has("jog") and speed < _jog_top(st):
		play(st.jog, 0.3, dir * clamp(speed / float(st.jog_speed), 0.6, 1.5))
	else:
		play(st.run, 0.3, dir * clamp(speed / float(st.run_speed), 0.6, 1.5))

## 0.2.145: the jog plays up to 1.4 x its pace, or halfway to the sprint's when that's close (the mocap sprint is)
static func _jog_top(st: Dictionary) -> float:
	var top := float(st.jog_speed) * 1.4
	if st.has("run_speed"): top = minf(top, (float(st.jog_speed) + float(st.run_speed)) * 0.5)
	return top

## 0.2.141 (the user: "when you attack and move, the legs are fixed as per the attack animation"): with legs_under
## on (the player), a one-shot played while you're moving keeps the legs walking: the walk (jog, run, crouched walk)
## goes on underneath at its own pace, and from the hips down the body's posed from it, the thighs turned to the walk's
## hips rather than the swing's (so a swing's twist doesn't drag the feet round). Kicks keep their own legs.
var legs_under := false
var _under_clip := ""
var _under_speed := 0.0
var _under_t := 0.0
var _under_w := 0.0
static var _under_tracks := {}       # clip -> [{bone: rotation track}, {bone: position track}]
## 0.2.148: with body_under, the trunk too (a zombie's attack is only its arms: the user, "they duck and bow and go off
## centre as per their animations"; its spine, hips and head stay its walk's or stand's)
const BODY_BONES := ["Spine", "Spine1", "Spine2", "Neck", "Head"]
var body_under := false
## and only under these one-shots when it's set (a zombie's swings and scream: its stumbles, falls and getting up are
## whole-body clips and keep their own legs and trunk)
var under_only: Array = []
func _under_ok(a: String) -> bool:
	if a.contains("kick"): return false
	return under_only.is_empty() or a in under_only
const LEG_BONES := ["LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "LeftToes", "RightUpperLeg", "RightLowerLeg", "RightFoot", "RightToes"]

func _pick_under(st: Dictionary, speed: float, crouch: bool, move_angle: float) -> void:
	var back: bool = abs(move_angle) > deg_to_rad(110.0) and speed > 0.3
	var dir := -1.0 if back else 1.0
	var c := ""
	var sp := 0.0
	if airborne:
		c = ""
	elif speed < 0.25:
		# 0.2.145 (the user: the 100STYLE legs under every swing): standing still, the legs stand as the idle does
		c = st.get("crouch_idle", st.idle) if crouch else st.idle
		sp = 1.0
	elif crouch:
		c = st.get("crouch_walk", st.walk)
		sp = dir * clampf(speed / float(st.get("crouch_speed", 1.1)), 0.5, 1.6)
	elif back and st.has("back") and speed < float(st.back_speed) * float(st.get("back_max", 1.8)):
		c = st.back
		sp = clampf(speed / float(st.back_speed), 0.5, 1.8)
	elif speed < float(st.walk_speed) * 1.9:
		c = st.walk
		sp = dir * clampf(speed / float(st.walk_speed), 0.4, 1.7)
	elif st.has("jog") and speed < _jog_top(st):
		c = st.jog
		sp = dir * clampf(speed / float(st.jog_speed), 0.6, 1.5)
	else:
		c = st.run
		sp = dir * clampf(speed / float(st.run_speed), 0.6, 1.5)
	if c != "" and not has_clip(c): c = ""
	if c != "":
		if c != _under_clip and _under_w <= 0.01: _under_t = 0.0
		_under_clip = c
	_under_speed = sp if c != "" else 0.0
	if c == "": _under_target = 0.0
	else: _under_target = 1.0
var _under_target := 0.0
var _under_hold := 0.0

func _legs_tick(dt: float) -> void:
	_under_hold = maxf(_under_hold - dt, 0.0)
	var on := legs_under and ((action != "" and _under_ok(action)) or _under_hold > 0.0)
	_under_w = move_toward(_under_w, _under_target if on else 0.0, dt * 6.0)
	if not on: _under_target = 0.0
	if _under_w <= 0.0 or _under_clip == "" or not has_clip(_under_clip): return
	var a := anim.get_animation("pool/" + _under_clip)
	_under_t = fposmod(_under_t + dt * _under_speed, maxf(a.length, 0.01))
	var tt: Array = _under_tracks.get(_under_clip, [])
	if tt.is_empty():
		tt = ClipMirror.tracks(a, skel)
		_under_tracks[_under_clip] = tt
	var tr: Dictionary = tt[0]
	var hips := bone("Hips")
	if hips < 0 or not tr.has(hips): return
	# 0.2.145: and the hips' height is the walk's, so the walking legs reach the ground (a swing that dips the hips
	# would sink the feet)
	if tt[1].has(hips):
		var hp: Vector3 = a.position_track_interpolate(tt[1][hips], _under_t) * skel.motion_scale     # (normalised tracks)
		var cp := skel.get_bone_pose_position(hips)
		skel.set_bone_pose_position(hips, Vector3(cp.x, lerpf(cp.y, hp.y, _under_w), cp.z))
	var q_lh: Quaternion = a.rotation_track_interpolate(tr[hips], _under_t)
	var q_ah: Quaternion = skel.get_bone_pose_rotation(hips)
	if body_under:
		# the whole trunk's the walk's: the hips turned and placed as the walk has them, the spine, neck and head on them
		skel.set_bone_pose_rotation(hips, q_ah.slerp(q_lh.normalized(), _under_w))
		if tt[1].has(hips):
			var hp2: Vector3 = a.position_track_interpolate(tt[1][hips], _under_t) * skel.motion_scale
			skel.set_bone_pose_position(hips, skel.get_bone_pose_position(hips).lerp(hp2, _under_w))
		for nm in BODY_BONES:
			var bb := bone(nm)
			if bb < 0 or not tr.has(bb): continue
			var qb: Quaternion = a.rotation_track_interpolate(tr[bb], _under_t)
			skel.set_bone_pose_rotation(bb, skel.get_bone_pose_rotation(bb).slerp(qb.normalized(), _under_w))
		q_ah = q_lh
	for nm in LEG_BONES:
		var b := bone(nm)
		if b < 0 or not tr.has(b): continue
		var q: Quaternion = a.rotation_track_interpolate(tr[b], _under_t)
		if nm.ends_with("UpperLeg"): q = q_ah.inverse() * q_lh * q
		skel.set_bone_pose_rotation(b, skel.get_bone_pose_rotation(b).slerp(q.normalized(), _under_w))

## A one-shot clip (attack, reload, scream): plays once, then locomotion takes over again
func act(clip: String, speed := 1.0, blend := 0.2) -> float:
	if not has_clip(clip):
		return 0.0
	action = clip
	_cur = ""
	# 0.2.146: at its own speed: the walk's playback rate stayed on, so a zombie's swing or stumble ran at up to
	# 1.7 x, finished early and stood frozen (sliding with the shove) till the action timed out
	anim.speed_scale = 1.0
	_switch(clip, blend, speed)
	_action_t = anim.current_animation_length / max(speed, 0.01)
	return _action_t

## 0.2.146: drop the one-shot now (a zombie knocked out of its swing goes straight into its stumble)
func end_action() -> void:
	action = ""
	_action_t = 0.0
	_cur = ""

## Part of a clip as a one-shot: from t0 to t1 (seconds in the clip) at this speed. Returns how long it takes.
func act_seg(clip: String, t0: float, t1: float, speed := 1.0, blend := 0.1) -> float:
	if not has_clip(clip):
		return 0.0
	action = clip
	_cur = ""
	anim.speed_scale = 1.0          # (0.2.146: see act)
	_switch(clip, blend, speed)
	anim.seek(t0, true)
	_action_t = (minf(t1, anim.current_animation_length) - t0) / max(speed, 0.01) + 0.15
	return _action_t - 0.15

## First person: shrink the head so the camera sits inside an empty skull (the body still casts its full shadow)
func hide_head(on: bool) -> void:
	_head_hidden = on
	if head_bone >= 0 and not on:
		skel.set_bone_pose_scale(head_bone, Vector3.ONE)

func head_position() -> Vector3:
	if head_bone < 0:
		return global_position + Vector3(0, 1.65, 0)
	return skel.global_transform * skel.get_bone_global_pose(head_bone).origin
