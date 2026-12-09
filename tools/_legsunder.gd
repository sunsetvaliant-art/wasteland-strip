extends Node
## 0.2.145: do the legs keep walking under a melee swing? Prints the left knee's bend and the left thigh's swing
## every 0.1 s: locomotion alone, then a swing played over it (SPD env: the ground speed; CLIP env: the swing)
var r: Rig
var t := 0.0
var last := -1.0
func _ready() -> void:
	r = Rig.new(); add_child(r); r.load_model("player")
	r.legs_under = true
	for c in ["mx_swing_side", "mx_two_power", "mx_hook"]: r.ensure_mirror(c)
func _process(dt: float) -> void:
	t += dt
	var spd := float(OS.get_environment("SPD")) if OS.get_environment("SPD") != "" else 3.2
	r.locomote("unarmed", spd, false, 0.0)
	if t > 1.0 and t - dt <= 1.0:
		var c := OS.get_environment("CLIP") if OS.get_environment("CLIP") != "" else "mx_swing_side"
		print("ACT ", c, " ", r.act_seg(c, 0.3, 1.4, 1.0, 0.1))
	if t - last >= 0.1:
		last = t
		var sk := r.skel
		var th: Vector3 = sk.get_bone_pose_rotation(r.bone("LeftUpperLeg")).get_euler()
		var kn: Vector3 = sk.get_bone_pose_rotation(r.bone("LeftLowerLeg")).get_euler()
		var hy := sk.get_bone_global_pose(r.bone("Hips")).origin.y
		print("T %.2f act=%s cur=%s under=%s w=%.2f  thigh %+.0f %+.0f %+.0f knee %+.0f  hips_y %.2f" % [t, r.action, r._cur, r._under_clip, r._under_w, rad_to_deg(th.x), rad_to_deg(th.y), rad_to_deg(th.z), rad_to_deg(kn.x), hy])
	if t > 2.6: get_tree().quit()
