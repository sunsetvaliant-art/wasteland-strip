extends SceneTree
## 0.2.95: which plant meshes have no tangents (their normal maps need them: the log fills with warnings)
func _init():
	var d := DirAccess.open("res://assets/veg")
	for f in d.get_files():
		if not f.ends_with(".res"): continue
		var m = load("res://assets/veg/" + f)
		if not (m is ArrayMesh): continue
		for i in m.get_surface_count():
			if not (m.surface_get_format(i) & Mesh.ARRAY_FORMAT_TANGENT):
				print("NOTAN ", f, " surface ", i)
	quit()
