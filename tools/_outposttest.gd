extends Node
## test (0.2.109): go to each scav outpost, let it build, report what's there (and any errors in the log)
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().create_timer(5.0).timeout
	var main = get_tree().current_scene
	var c = main.camps
	await get_tree().create_timer(2.0).timeout
	print("OT sites %d" % c.sites.size())
	for s in c.sites:
		var p: Vector3 = s.pos
		main.player.global_position = Vector3(p.x + 30, main.height_at(p.x + 30, p.z) + 2.0, p.z)
		await get_tree().create_timer(4.0).timeout
		var b = s.built
		var info := "not built"
		if b and is_instance_valid(b):
			var kinds := {}
			for n in b.find_children("*", "", true, false):
				var k: String = n.get_class()
				kinds[k] = kinds.get(k, 0) + 1
			info = str(kinds)
		var boarded := 0
		var bl = main.buildings
		if bl.full.has(int(s.lot)):
			for n in bl.full[int(s.lot)].find_children("*", "Boards", true, false): boarded += 1
		print("OT %s lot %d: scavs %d, boards %d, %s" % [bl.lots[int(s.lot)][0], int(s.lot), s.scavs.size(), boarded, info])
	print("OT_DONE")
	get_tree().quit()
