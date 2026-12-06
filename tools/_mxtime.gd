extends Node
## 0.2.122: when each melee clip's blow lands: the right hand's speed through the clip (the peak = the strike; the
## wind-up starts where it drops below a fifth of that before it), and its height at the strike (to sort high and
## low swings).   godot --headless --path . -s tools/_mxtime.gd   (ONLY=mx2_ prefix filter)
func _ready():
	await get_tree().process_frame
	var root := get_tree().root
	var only := OS.get_environment("ONLY")
	if only == "": only = "mx2_"
	var lib: AnimationLibrary = load("res://assets/characters/mx_clips.res")
	var body := Node3D.new()
	root.add_child(body)
	var rig := Rig.new(); body.add_child(rig); rig.load_model("player")
	rig.set_process(false)
	var sk: Skeleton3D = rig.skel
	var ap: AnimationPlayer = rig.anim
	var hand := rig.bone("RightHand")
	var hips := rig.bone("Hips")
	var names := []
	for a in lib.get_animation_list():
		if a.begins_with(only): names.append(a)
	for a in names:
		var anim := lib.get_animation(a)
		ap.play("pool/" + a)
		var dt := 1.0 / 60.0
		var prev := Vector3.ZERO
		var speeds := []
		var heights := []
		var t := 0.0
		while t <= anim.length:
			ap.seek(t, true)
			var p: Vector3 = sk.get_bone_global_pose(hand).origin - Vector3(sk.get_bone_global_pose(hips).origin.x, 0, sk.get_bone_global_pose(hips).origin.z)
			speeds.append(0.0 if t == 0.0 else (p - prev).length() / dt)
			heights.append(p.y)
			prev = p
			t += dt
		# the first big peak (a combo has several: take the first one over 70 % of the biggest)
		var mx := 0.0
		for v in speeds: mx = maxf(mx, v)
		var pk := 0
		for i in speeds.size():
			if speeds[i] >= mx * 0.7:
				pk = i
				while pk + 1 < speeds.size() and speeds[pk + 1] > speeds[pk]: pk += 1
				break
		var w0 := pk
		while w0 > 0 and speeds[w0] > mx * 0.2: w0 -= 1
		# and the wind-up's real start: the hand starts moving at all
		var w1 := w0
		while w1 > 0 and speeds[w1] > mx * 0.06: w1 -= 1
		print("MXT %-18s len %.2f  strike %.2f s (hand %.1f m/s at %.2f m high)  wind-up from %.2f" % [a, anim.length, pk * dt, mx, heights[pk], w1 * dt])
	get_tree().quit()
