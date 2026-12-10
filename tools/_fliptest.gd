extends SceneTree
## test (0.2.150): a zombie's swing over each body's stand / walk / walking back / run (Rig.body_under). The bug
## report had a zombie_female upside down mid-swing. For every zombie body and set: where the head is over the hips
## (up m, and the angle of the hips' up from the world's), the swing on its own and with the trunk under it.
## Run: godot --headless --path . --script tools/_fliptest.gd
var rigs: Array = []
var cases: Array = []
var ci := -1
var fr := 0
var cur: Rig
var cur_case: Array
var worst := {}

func _initialize() -> void:
	var models: Array = []
	for k in NPC.ZOMBIE_MODELS:
		if not models.has(k): models.append(k)
	var only := OS.get_environment("FLIP_MODELS")
	if only != "": models = only.split(",")
	for k in models:
		for st in ["zombie_a", "zombie_b", "zombie_c"]:
			for mv in [["idle", 0.0, 0.0], ["walk", 0.9, 0.0], ["back", 0.8, PI], ["run", 4.5, 0.0]]:
				cases.append([k, st, mv])
	print("FLIP %d cases" % cases.size())

func _process(dt: float) -> bool:
	if ci >= 0 and cur:
		fr += 1
		cur.locomote(cur_case[1], float(cur_case[2][1]), false, float(cur_case[2][2]))
		if fr == 5: cur.act("Zombie_Scratch", 1.3)
		if fr > 20 and cur.action != "":
			var sk := cur.skel
			var hb := sk.find_bone("Hips")
			var head := sk.find_bone("Head")
			var xf := sk.global_transform
			var hp := xf * sk.get_bone_global_pose(hb).origin
			var hd := xf * sk.get_bone_global_pose(head).origin
			var up := (xf.basis * sk.get_bone_global_pose(hb).basis).orthonormalized().y
			var ang := rad_to_deg(up.angle_to(Vector3.UP))
			var key := "%s %s %s" % [cur_case[0], cur_case[1], cur_case[2][0]]
			var w: Array = worst.get(key, [99.0, 0.0, "", 0.0])
			if hd.y - hp.y < w[0]: worst[key] = [hd.y - hp.y, ang, cur._under_clip, cur._under_w]
		if fr > 70:
			cur.queue_free()
			cur = null
	if cur == null:
		ci += 1
		if ci >= cases.size():
			var bad := 0
			for k in worst:
				var w: Array = worst[k]
				var flag := "  <<< UPSIDE DOWN" if w[0] < 0.2 else ("  < bent" if w[0] < 0.45 else "")
				if flag != "": bad += 1
				print("FLIP %-40s head over hips %.2f m, hips tilt %3.0f deg, under %s (w %.2f)%s" % [k, w[0], w[1], w[2], w[3], flag])
			print("FLIP DONE %d bad" % bad)
			return true
		cur_case = cases[ci]
		cur = Rig.new()
		root.add_child(cur)
		cur.load_model(cur_case[0])
		cur.legs_under = true
		cur.body_under = OS.get_environment("FLIP_RAW") == ""
		cur.under_only = ["Zombie_Scratch"]
		fr = 0
	return false
