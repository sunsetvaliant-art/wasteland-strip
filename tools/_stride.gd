extends SceneTree
## 0.2.96: ground speed each Mixamo locomotion clip was captured at (with the hips held in place the planted foot slides
## back at it): the SETS speeds come from this so the feet don't skate.  CLIPS=a,b  godot --headless -s tools/_stride.gd
func _init() -> void:
	await process_frame
	var m: Node3D = (load("res://assets/characters/player.glb") as PackedScene).instantiate()
	root.add_child(m)
	var ap := AnimationPlayer.new(); m.add_child(ap); ap.root_node = NodePath("..")
	var lib: AnimationLibrary = load("res://assets/characters/mx_clips.res")
	for a in lib.get_animation_list():
		var c: Animation = lib.get_animation(a)
		for t in c.get_track_count():
			if c.track_get_type(t) == Animation.TYPE_POSITION_3D and str(c.track_get_path(t)).ends_with(":Hips"):
				for k in c.track_get_key_count(t):
					var v: Vector3 = c.track_get_key_value(t, k); c.track_set_key_value(t, k, Vector3(0, v.y, 0))
	ap.add_animation_library("mx", lib)
	var u: Node = (load("res://assets/characters/ual_loco.glb") as PackedScene).instantiate()
	var uap: AnimationPlayer = u.find_children("*", "AnimationPlayer", true, false)[0]
	var ul := AnimationLibrary.new()
	for a in uap.get_animation_list():
		var c: Animation = uap.get_animation(a).duplicate()
		for t in c.get_track_count():
			if c.track_get_type(t) == Animation.TYPE_POSITION_3D and str(c.track_get_path(t)).ends_with(":Hips"):
				for k in c.track_get_key_count(t):
					var v: Vector3 = c.track_get_key_value(t, k); c.track_set_key_value(t, k, Vector3(0, v.y, 0))
		ul.add_animation(a, c)
	ap.add_animation_library("ual", ul)
	var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
	for c in OS.get_environment("CLIPS").split(","):
		ap.play(c if c.contains("/") else "mx/" + c); ap.advance(0)
		var L: float = ap.current_animation_length
		var n := int(L * 60.0)
		var feet := {"LeftFoot": [], "RightFoot": [], "LeftToes": [], "RightToes": []}
		for i in n + 1:
			ap.seek(L * i / n, true)
			for f in feet:
				feet[f].append((sk.global_transform * sk.get_bone_global_pose(sk.find_bone(f))).origin)
		var sp := []
		for f in feet:
			var a: Array = feet[f]
			var lo := 1e9
			for v in a: lo = minf(lo, v.y)
			for i in range(1, a.size()):
				if a[i].y < lo + 0.03 and a[i - 1].y < lo + 0.03:
					sp.append(Vector2(a[i].x - a[i - 1].x, a[i].z - a[i - 1].z).length() * n / L)
		sp.sort()
		print("STRIDE %s len %.2f s  planted speed median %.2f m/s (n %d)" % [c, L, sp[sp.size() / 2] if sp.size() else -1.0, sp.size()])
	quit()
