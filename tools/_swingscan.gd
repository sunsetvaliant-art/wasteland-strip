extends SceneTree
const ClipMirror = preload("res://scripts/clip_mirror.gd")
func _init() -> void:
	var r := Rig.new()
	get_root().add_child(r)
	r.load_model("player")
	var sk := r.skel
	var rh := r.bone("RightHand")
	for a in r.anim.get_animation_list():
		var nm := a.substr(5)
		if not (nm.begins_with("mx_") or nm.begins_with("mx2_")): continue
		var an := r.anim.get_animation(a)
		var tr: Array = ClipMirror.tracks(an, sk)
		var pts := []
		var t := 0.0
		while t <= an.length:
			pts.append((ClipMirror.globals_at(an, sk, t, tr[0], tr[1])[rh] as Transform3D).origin)
			t += 1.0 / 30.0
		var spd := 0.0; var ti := 0
		for i in range(1, pts.size()):
			var v: float = (pts[i] - pts[i - 1]).length() * 30.0
			if v > spd: spd = v; ti = i
		var i0 := maxi(0, ti - 6); var i1 := mini(pts.size() - 1, ti + 6)
		var d: Vector3 = pts[i1] - pts[i0]
		var path := ""
		for i in range(i0, i1 + 1, 3): path += "(%.2f,%.2f,%.2f) " % [pts[i].x, pts[i].y, pts[i].z]
		print("%-20s len %.2f peak %.2fs %.1fm/s  d x%+.2f y%+.2f z%+.2f | %s" % [nm, an.length, ti / 30.0, spd, d.x, d.y, d.z, path])
	quit()
