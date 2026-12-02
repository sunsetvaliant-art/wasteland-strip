extends SceneTree
## 0.2.92: Quaternius' Universal Animation Library (CC0; UE-mannequin bone names) as clip sources: a humanoid bone
## map for its skeleton and the same retarget import settings as the Mixamo characters (tools/setup_retarget.gd), so
## its clips play on every body. Run after copying ual_*.glb in (tools/ual_trim.py), then --editor --quit.
const MAP := {"Root": "root", "Hips": "pelvis", "Spine": "spine_01", "Chest": "spine_02", "UpperChest": "spine_03", "Neck": "neck_01", "Head": "Head",
	"LeftShoulder": "clavicle_l", "LeftUpperArm": "upperarm_l", "LeftLowerArm": "lowerarm_l", "LeftHand": "hand_l",
	"RightShoulder": "clavicle_r", "RightUpperArm": "upperarm_r", "RightLowerArm": "lowerarm_r", "RightHand": "hand_r",
	"LeftUpperLeg": "thigh_l", "LeftLowerLeg": "calf_l", "LeftFoot": "foot_l", "LeftToes": "ball_l",
	"RightUpperLeg": "thigh_r", "RightLowerLeg": "calf_r", "RightFoot": "foot_r", "RightToes": "ball_r"}
const FINGERS := {"Thumb": ["ThumbMetacarpal", "ThumbProximal", "ThumbDistal"], "Index": ["IndexProximal", "IndexIntermediate", "IndexDistal"],
	"Middle": ["MiddleProximal", "MiddleIntermediate", "MiddleDistal"], "Ring": ["RingProximal", "RingIntermediate", "RingDistal"],
	"Pinky": ["LittleProximal", "LittleIntermediate", "LittleDistal"]}
func _init():
	var bm := BoneMap.new()
	bm.profile = SkeletonProfileHumanoid.new()
	for p in MAP: bm.set_skeleton_bone_name(p, MAP[p])
	for side in ["Left", "Right"]:
		var s := "l" if side == "Left" else "r"
		for f in FINGERS:
			for i in 3: bm.set_skeleton_bone_name(side + FINGERS[f][i], "%s_%02d_%s" % [f.to_lower(), i + 1, s])
	ResourceSaver.save(bm, "res://assets/characters/ual_bonemap.tres")
	for f in ["res://assets/characters/ual_loco.glb", "res://assets/characters/ual_zombie.glb"]:
		var ps: PackedScene = load(f)
		if ps == null: print("UAL skip ", f); continue
		var n := ps.instantiate()
		var sks := n.find_children("*", "Skeleton3D", true, false)
		if sks.is_empty(): print("UAL no skeleton ", f); n.free(); continue
		var path := str(n.get_path_to(sks[0]))
		if path.ends_with("GeneralSkeleton"): path = path.trim_suffix("GeneralSkeleton") + "Skeleton3D"
		n.free()
		var imp := ProjectSettings.globalize_path(f + ".import")
		var txt := FileAccess.get_file_as_string(imp)
		var sub := '_subresources={\n"nodes": {\n"PATH:%s": {\n"retarget/bone_map": Resource("res://assets/characters/ual_bonemap.tres"),\n"retarget/bone_renamer/rename_bones": true,\n"retarget/bone_renamer/unique_node/make_unique": true,\n"retarget/bone_renamer/unique_node/skeleton_name": "GeneralSkeleton",\n"retarget/remove_tracks/except_bone_transform": false,\n"retarget/remove_tracks/unimportant_positions": true,\n"retarget/remove_tracks/unmapped_bones": false,\n"retarget/rest_fixer/apply_node_transforms": true,\n"retarget/rest_fixer/normalize_position_tracks": true,\n"retarget/rest_fixer/reset_all_bone_poses_after_import": true,\n"retarget/rest_fixer/overwrite_axis": true,\n"retarget/rest_fixer/fix_silhouette/enable": true\n}\n}\n}' % path
		var out := []
		var skip := false
		for l in txt.split("\n"):
			if l.begins_with("_subresources="): skip = true
			if skip:
				if l == "}" or l.ends_with("={}"): skip = false
				continue
			out.append(l)
		txt = "\n".join(out).strip_edges() + "\n" + sub + "\n"
		var w := FileAccess.open(imp, FileAccess.WRITE)
		w.store_string(txt)
		w.close()
		print("UAL ", f, " skeleton at ", path)
	quit()
