extends Node
## test (0.2.106): the island's jetties and boats: built, the boats afloat and still at their moorings after a while.
## Moves the player next to the port jetty so those boats are awake (the far ones sleep).
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().create_timer(5.0).timeout
	var main = get_tree().current_scene
	var mar = main.get_node_or_null("IslandMarine")
	if mar == null:
		print("MT no IslandMarine"); get_tree().quit(); return
	print("MT structures %d, boats %d" % [mar.get_child_count(), mar.boats.size()])
	for c in mar.get_children(): print("MT   ", c.name, " at ", c.global_position)
	var b0: Boat = mar.boats[0]
	main.player.global_position = b0.global_position + Vector3(0, 6, 0)
	await get_tree().create_timer(20.0).timeout
	for b: Boat in mar.boats:
		var mp: Vector3 = b.moor.get("pos", Vector3.ZERO)
		var off := Vector2(b.global_position.x - mp.x, b.global_position.z - mp.z).length()
		var fwd := b.global_transform.basis.z
		var yerr := rad_to_deg(absf(angle_difference(atan2(fwd.x, fwd.z), float(b.moor.get("yaw", 0.0)))))
		print("MT %-10s y %.2f (water %.2f) off its spot %.1f m, heading off %.0f deg, frozen %s, upright %.2f" % [b.design.hull, b.global_position.y, WaterLevel.at(b.global_position.x, b.global_position.z), off, yerr, b.freeze, b.global_transform.basis.y.y])
	print("MT_DONE")
	get_tree().quit()
