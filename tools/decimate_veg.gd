extends SceneTree
## 0.2.96: the Poly Haven undergrowth (tools/bake_veg.gd PH) came in at full scan detail: an anthurium was 67k triangles,
## a mossy rock 63k, a stump 41k. They're in the scrub layer, drawn as one MultiMesh per kind per 64 m cell, and a
## MultiMesh picks its level of detail for the whole cell at once, so in the cell you're standing in every one of them
## was drawn at full detail: millions of triangles in the bush, most of a slow card's frame. This swaps each mesh's
## full detail for its own simplified version (the importer's LODs) of about TARGET triangles, and makes new LODs
## under that.   KEYS=a,b TARGET=4000  godot --headless --path . -s tools/decimate_veg.gd
func _init() -> void:
	var target := int(OS.get_environment("TARGET")) if OS.get_environment("TARGET") != "" else 4000
	var keys := OS.get_environment("KEYS").split(",", false)
	for kk in keys:
		# "key:target" sets that one's own target (the leafy ones lose their leaves if taken too far)
		var key := kk.get_slice(":", 0)
		target = int(kk.get_slice(":", 1)) if kk.contains(":") else int(OS.get_environment("TARGET")) if OS.get_environment("TARGET") != "" else 4000
		var path := "res://assets/veg/%s.res" % key
		var m: ArrayMesh = load(path)
		if m == null:
			print("DECIM missing ", key); continue
		var tris := 0
		for s in m.get_surface_count(): tris += m.surface_get_array_index_len(s) / 3
		if tris <= target:
			print("DECIM ", key, " already ", tris); continue
		# first pass: the importer's LODs of the full mesh
		var im := ImporterMesh.new()
		for s in m.get_surface_count():
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, m.surface_get_arrays(s), [], {}, m.surface_get_material(s), m.surface_get_name(s))
		im.generate_lods(25.0, 60.0, [])
		# the LOD whose whole-mesh count is nearest the target from above (same LOD index on every surface)
		var lod_n := 99
		for s in im.get_surface_count(): lod_n = mini(lod_n, im.get_surface_lod_count(s))
		if OS.get_environment("DRY") != "":
			var sizes := []
			for l in lod_n:
				var n2 := 0
				for s in im.get_surface_count(): n2 += im.get_surface_lod_indices(s, l).size() / 3
				sizes.append(n2)
			print("DECIM ", key, " ", tris, " lods ", sizes, " surfaces ", im.get_surface_count())
			continue
		var pick := -1
		for l in lod_n:
			var n := 0
			for s in im.get_surface_count(): n += im.get_surface_lod_indices(s, l).size() / 3
			pick = l
			if n <= target: break
		var out := ImporterMesh.new()
		var after := 0
		for s in im.get_surface_count():
			var a: Array = im.get_surface_arrays(s)
			if pick >= 0: a[Mesh.ARRAY_INDEX] = im.get_surface_lod_indices(s, pick)
			after += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			out.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, im.get_surface_material(s), im.get_surface_name(s))
		out.generate_lods(25.0, 60.0, [])
		var mesh := out.get_mesh()
		var err := ResourceSaver.save(mesh, path, ResourceSaver.FLAG_COMPRESS)
		print("DECIM %s %d -> %d tris (lod %d of %d) saved %d" % [key, tris, after, pick, lod_n, err])
	quit()
