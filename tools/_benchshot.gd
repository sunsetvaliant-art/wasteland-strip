extends Node
## shot (0.2.112): the four trade benches and a campfire in a row by the player, then the workshop window on two tabs.
## /tmp/shots/benches.png, craft_mech.png, craft_gun.png
func _shot(nm: String) -> void:
	for i in 10: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/shots/%s.png" % nm)
	print("BENCHSHOT ", nm)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var main = null
	for i in 600:
		await get_tree().create_timer(0.5).timeout
		main = get_tree().current_scene
		if main and "terrain" in main and main.terrain and main.get("player"): break
	await get_tree().create_timer(3.0).timeout
	var p: Vector3 = main.player.global_position
	var fwd := Vector3(0, 0, -1)
	var kinds := ["bench", "mech", "gunbench", "farmbench", "fire"]
	for i in kinds.size():
		var b := BasePiece.new()
		main.add_child(b)
		b.setup(kinds[i], "wood")
		var x := p.x - 5.0 + i * 2.6
		var z := p.z - 4.0
		b.global_position = Vector3(x, main.height_at(x, z), z)
	for it in [["scrap", 12], ["hammer", 1], ["gas_torch", 1], ["wire", 2], ["plank", 4], ["gunpowder", 2], ["brass", 9], ["pliers", 1]]:
		main.player.inv.add(Items.fresh(it[0], it[1]))
	var cam := Camera3D.new()
	main.add_child(cam)
	cam.global_position = Vector3(p.x, main.height_at(p.x, p.z) + 2.1, p.z + 0.2)
	cam.look_at(Vector3(p.x, main.height_at(p.x, p.z - 4.0) + 0.8, p.z - 4.0))
	cam.current = true
	for i in 30: await get_tree().process_frame
	await _shot("benches")
	main.player.global_position = Vector3(p.x - 5.0 + 2.6, main.height_at(p.x - 2.4, p.z - 2.6) + 0.2, p.z - 2.6)
	main.craft_ui.open_at("mech")
	await _shot("craft_mech")
	main.craft_ui.open_at("gunbench")
	await _shot("craft_gun")
	print("BENCHSHOT_DONE")
	get_tree().quit()
