extends Node
## test (0.2.135): each melee model as it's held: how fat it is at the tip end (-z, the business end) and at the grip
## end. A bat or a hammer the wrong way round shows up fat at the grip.  As an autoload.
func _ready() -> void:
	await get_tree().process_frame
	for id in Melee.MODELS.keys():
		var root := Melee._model(id)
		var bb := WorldItem._aabb(root)
		var z0 := bb.position.z
		var span := bb.size.z
		var res := []
		for band in [[0.1, 0.35], [0.65, 0.9]]:
			var lo := Vector2(1e9, 1e9); var hi := Vector2(-1e9, -1e9)
			for mi in root.find_children("*", "MeshInstance3D", true, false):
				if (mi as MeshInstance3D).mesh == null: continue
				var xf := Transform3D(); var p: Node = mi
				while p and p != root:
					if p is Node3D: xf = (p as Node3D).transform * xf
					p = p.get_parent()
				var f: PackedVector3Array = (mi as MeshInstance3D).mesh.get_faces()
				for i in range(0, f.size(), maxi(1, f.size() / 4000)):
					var v: Vector3 = xf * f[i]
					var t := (v.z - z0) / span
					if t < band[0] or t > band[1]: continue
					lo = Vector2(minf(lo.x, v.x), minf(lo.y, v.y)); hi = Vector2(maxf(hi.x, v.x), maxf(hi.y, v.y))
			res.append(maxf(hi.x - lo.x, hi.y - lo.y))
		print("ENDS %-14s tip %.3f grip %.3f %s" % [id, res[0], res[1], "<-- fatter at the grip" if res[1] > res[0] * 1.15 else ""])
		root.free()
	get_tree().quit()
