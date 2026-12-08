class_name ClipMirror
extends RefCounted
## 0.2.141: clips played on the other side (the user: one horizontal swing for each kind of weapon, the left button
## alternating it with its mirror image). Built from the clip and the skeleton once, kept with the clip pool:
## every frame of it posed in the skeleton's own space, reflected through the body's middle (left to right is X
## there), the left and right bones swapped, and turned back into each bone's own rotation.

## the skeleton-space poses of every bone at time t (rotation tracks, the hips' position; rests elsewhere)
static func globals_at(a: Animation, sk: Skeleton3D, t: float, rot_tr: Dictionary, pos_tr: Dictionary) -> Array:
	var n := sk.get_bone_count()
	var out: Array = []
	out.resize(n)
	for b in n:
		var rest := sk.get_bone_rest(b)
		var q: Quaternion = a.rotation_track_interpolate(rot_tr[b], t) if rot_tr.has(b) else rest.basis.get_rotation_quaternion()
		var p: Vector3 = a.position_track_interpolate(pos_tr[b], t) if pos_tr.has(b) else rest.origin
		var local := Transform3D(Basis(q), p)
		var par := sk.get_bone_parent(b)
		out[b] = (out[par] as Transform3D) * local if par >= 0 else local
	return out

static func tracks(a: Animation, sk: Skeleton3D) -> Array:
	var rot := {}
	var pos := {}
	for t in a.get_track_count():
		var p := str(a.track_get_path(t))
		var bn := p.substr(p.rfind(":") + 1)
		var b := sk.find_bone(bn)
		if b < 0: continue
		match a.track_get_type(t):
			Animation.TYPE_ROTATION_3D: rot[b] = t
			Animation.TYPE_POSITION_3D: pos[b] = t
	return [rot, pos]

static func swap_name(n: String) -> String:
	if n.begins_with("Left"): return "Right" + n.substr(4)
	if n.begins_with("Right"): return "Left" + n.substr(5)
	return n

## the reflection through the body's middle, in skeleton space
static func _mx(sk: Skeleton3D) -> float:
	var h := sk.find_bone("Hips")
	return sk.get_bone_global_rest(h).origin.x if h >= 0 else 0.0

static func mirror_xf(x: Transform3D, cx: float) -> Transform3D:
	var M := Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1))
	return Transform3D(M * x.basis * M, Vector3(2.0 * cx - x.origin.x, x.origin.y, x.origin.z))

static func build(a: Animation, sk: Skeleton3D, nm: String) -> Animation:
	var tr: Array = tracks(a, sk)
	var rot: Dictionary = tr[0]
	var pos: Dictionary = tr[1]
	var prefix := ""
	if a.get_track_count() > 0:
		var p0 := str(a.track_get_path(0))
		prefix = p0.substr(0, p0.rfind(":") + 1)
	var n := sk.get_bone_count()
	var sw: Array = []
	sw.resize(n)
	for b in n:
		var o := sk.find_bone(swap_name(sk.get_bone_name(b)))
		sw[b] = o if o >= 0 else b
	# the bones that move (either side): they get a track
	var moving := {}
	for b in rot: moving[b] = true; moving[sw[b]] = true
	var out := Animation.new()
	out.resource_name = nm
	out.length = a.length
	out.loop_mode = a.loop_mode
	var cx := _mx(sk)
	var rt := {}
	for b in moving:
		var t := out.add_track(Animation.TYPE_ROTATION_3D)
		out.track_set_path(t, NodePath(prefix + sk.get_bone_name(b)))
		rt[b] = t
	var hips := sk.find_bone("Hips")
	var ht := -1
	if pos.has(hips):
		ht = out.add_track(Animation.TYPE_POSITION_3D)
		out.track_set_path(ht, NodePath(prefix + "Hips"))
	var fps := 30.0
	var steps := int(ceil(a.length * fps))
	for i in steps + 1:
		var t := minf(i / fps, a.length)
		var g: Array = globals_at(a, sk, t, rot, pos)
		var gm: Array = []
		gm.resize(n)
		for b in n: gm[b] = mirror_xf(g[sw[b]], cx)
		for b in moving:
			var par := sk.get_bone_parent(b)
			var loc: Transform3D = ((gm[par] as Transform3D).affine_inverse() * (gm[b] as Transform3D)) if par >= 0 else gm[b]
			out.rotation_track_insert_key(rt[b], t, loc.basis.get_rotation_quaternion().normalized())
		if ht >= 0:
			var par2 := sk.get_bone_parent(hips)
			var loc2: Transform3D = ((gm[par2] as Transform3D).affine_inverse() * (gm[hips] as Transform3D)) if par2 >= 0 else gm[hips]
			out.position_track_insert_key(ht, t, loc2.origin)
	return out
