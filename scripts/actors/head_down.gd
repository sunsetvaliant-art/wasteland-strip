class_name HeadDown
extends RefCounted
## 0.2.93: lowers an animal's neck and head to the grass on top of whatever it's playing (the Brahman cows have only a
## walk: standing still with this they graze). `amount` 0 head up .. 1 nose in the grass. Animal drives its
## AnimationPlayer by hand (advance) and calls apply() straight after, so the bend always sits on this frame's pose.
var bones: Array[int] = []
var bend: Array[float] = []      # radians per bone at amount 1 (the neck swings down from the withers, the head tips
                                 # back so the muzzle meets the grass rather than tucking under)
var amount := 0.0
var axis := Vector3.RIGHT
var _base := {}                  # bone -> the pose under our bend (for bones the clip doesn't key)
var _set := {}                   # bone -> what we last set

func setup_bones(sk: Skeleton3D, names: Array, w: Array) -> void:
	bones.clear()
	bend.clear()
	for k in names.size():
		var i := sk.find_bone(str(names[k]))
		if i >= 0:
			bones.append(i)
			bend.append(float(w[k]) if k < w.size() else 0.3)

func apply(sk: Skeleton3D) -> void:
	var a := smoothstep(0.0, 1.0, amount)
	for k in bones.size():
		var i := bones[k]
		var cur := sk.get_bone_pose_rotation(i)
		if _set.has(i) and cur.is_equal_approx(_set[i]): cur = _base[i]      # the clip left it: what was under us
		else: _base[i] = cur
		var q := cur * Quaternion(axis, bend[k] * a) if a > 0.001 else cur
		sk.set_bone_pose_rotation(i, q)
		_set[i] = q
