extends SceneTree
## 0.2.143: the motion-capture clips (assets/characters/mocap/*.glb, tools/mocap/bvh2glb.py) as clip sources: a humanoid
## bone map for each skeleton (CMU's, 100STYLE's XSens one) and the same retarget import settings as every character,
## so their clips play on every body. Run once the .glb are in and imported (--editor --quit), then import again.
const CMU := {"Hips": "Hips", "Spine": "LowerBack", "Chest": "Spine", "UpperChest": "Spine1", "Neck": "Neck", "Head": "Head",
	"LeftShoulder": "LeftShoulder", "LeftUpperArm": "LeftArm", "LeftLowerArm": "LeftForeArm", "LeftHand": "LeftHand",
	"RightShoulder": "RightShoulder", "RightUpperArm": "RightArm", "RightLowerArm": "RightForeArm", "RightHand": "RightHand",
	"LeftUpperLeg": "LeftUpLeg", "LeftLowerLeg": "LeftLeg", "LeftFoot": "LeftFoot", "LeftToes": "LeftToeBase",
	"RightUpperLeg": "RightUpLeg", "RightLowerLeg": "RightLeg", "RightFoot": "RightFoot", "RightToes": "RightToeBase"}
const XSENS := {"Hips": "Hips", "Spine": "Chest", "Chest": "Chest2", "UpperChest": "Chest4", "Neck": "Neck", "Head": "Head",
	"LeftShoulder": "LeftCollar", "LeftUpperArm": "LeftShoulder", "LeftLowerArm": "LeftElbow", "LeftHand": "LeftWrist",
	"RightShoulder": "RightCollar", "RightUpperArm": "RightShoulder", "RightLowerArm": "RightElbow", "RightHand": "RightWrist",
	"LeftUpperLeg": "LeftHip", "LeftLowerLeg": "LeftKnee", "LeftFoot": "LeftAnkle", "LeftToes": "LeftToe",
	"RightUpperLeg": "RightHip", "RightLowerLeg": "RightKnee", "RightFoot": "RightAnkle", "RightToes": "RightToe"}
func _init():
	for e in [["cmu", CMU, "res://assets/characters/mocap/cmu_loco.glb"], ["st", XSENS, "res://assets/characters/mocap/st_loco.glb"], ["st", XSENS, "res://assets/characters/mocap/st_more.glb"], ["st", XSENS, "res://assets/characters/mocap/st_sprint.glb"], ["st", XSENS, "res://assets/characters/mocap/st_react.glb"], ["st", XSENS, "res://assets/characters/mocap/bn_loco.glb"]]:
		var bm := BoneMap.new()
		bm.profile = SkeletonProfileHumanoid.new()
		for p in e[1]: bm.set_skeleton_bone_name(p, e[1][p])
		var bmp := "res://assets/characters/mocap/%s_bonemap.tres" % e[0]
		ResourceSaver.save(bm, bmp)
		var f: String = e[2]
		var ps: PackedScene = load(f)
		if ps == null: print("MOCAP skip ", f); continue
		var n := ps.instantiate()
		var sks := n.find_children("*", "Skeleton3D", true, false)
		if sks.is_empty(): print("MOCAP no skeleton ", f); n.free(); continue
		var path := str(n.get_path_to(sks[0]))
		if path.ends_with("GeneralSkeleton"): path = path.trim_suffix("GeneralSkeleton") + "Skeleton3D"
		print("MOCAP ", f, " skeleton ", path, " bones ", (sks[0] as Skeleton3D).get_bone_count())
		n.free()
		var imp := ProjectSettings.globalize_path(f + ".import")
		var txt := FileAccess.get_file_as_string(imp)
		var sub := '_subresources={\n"nodes": {\n"PATH:%s": {\n"retarget/bone_map": Resource("%s"),\n"retarget/bone_renamer/rename_bones": true,\n"retarget/bone_renamer/unique_node/make_unique": true,\n"retarget/bone_renamer/unique_node/skeleton_name": "GeneralSkeleton",\n"retarget/remove_tracks/except_bone_transform": false,\n"retarget/remove_tracks/unimportant_positions": true,\n"retarget/remove_tracks/unmapped_bones": true,\n"retarget/rest_fixer/apply_node_transforms": true,\n"retarget/rest_fixer/normalize_position_tracks": true,\n"retarget/rest_fixer/reset_all_bone_poses_after_import": true,\n"retarget/rest_fixer/overwrite_axis": true,\n"retarget/rest_fixer/fix_silhouette/enable": true\n}\n}\n}' % [path, bmp]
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
	quit()
