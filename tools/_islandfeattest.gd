extends Node
## test (0.2.107): the island's features and road furniture were built: lists them, their meshes and where they sit
## against the ground; moves the player down a road so road-furniture tiles get built, and counts them.
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().create_timer(5.0).timeout
	var main = get_tree().current_scene
	var fe = main.get_node_or_null("IslandFeatures")
	var rf = main.get_node_or_null("IslandRoadFurn")
	print("FT features node %s, road furn %s" % [fe != null, rf != null])
	if fe:
		for c in fe.get_children():
			var tris := 0
			var pos := Vector3.ZERO
			for m in c.get_children():
				if m is MeshInstance3D and m.mesh is ArrayMesh:
					for s in m.mesh.get_surface_count(): tris += m.mesh.surface_get_array_len(s) / 3
					pos = m.get_aabb().get_center()
			print("FT   %s: %d children, %d tris, aabb centre %s" % [c.name, c.get_child_count(), tris, pos])
	if rf:
		print("FT road furn: %d poles, %d signs, %d rails, %d tiles with something" % [rf.poles.size(), rf.signs.size(), rf.rails.size(), rf.by_tile.size()])
		var p := [-3354.59, -1520.72]
		main.player.global_position = Vector3(float(p[0]), main.height_at(float(p[0]), float(p[1])) + 2.0, float(p[1]))
		await get_tree().create_timer(8.0).timeout
		print("FT tiles built near pole 200: %d" % rf.tiles.size())
		for k in rf.tiles:
			var t: Node3D = rf.tiles[k]
			var kinds := []
			for c in t.get_children():
				if c is MultiMeshInstance3D: kinds.append("%s x%d" % [c.multimesh.mesh.resource_name if c.multimesh.mesh.resource_name != "" else "mm", c.multimesh.instance_count])
				else: kinds.append(c.get_class())
			print("FT   tile %s: %s" % [k, ", ".join(kinds)])
	print("FT_DONE")
	get_tree().quit()
