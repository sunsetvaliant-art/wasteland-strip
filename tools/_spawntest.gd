extends Node
## test (0.2.117): what a zombie costs to bring in, step by step
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var main = null
	for i in 600:
		await get_tree().create_timer(0.5).timeout
		main = get_tree().current_scene
		if main and "terrain" in main and main.terrain and main.get("player"): break
	for i in 300: await get_tree().process_frame
	for k in 8:
		var before := Prof.totals.duplicate()
		var t0 := Time.get_ticks_usec()
		var z := NPC.new()
		z.kind = "zombie"
		main.add_child(z)
		z.global_position = main.player.global_position + Vector3(30 + k * 3, 0, 0)
		var t1 := Time.get_ticks_usec()
		await get_tree().process_frame
		var t2 := Time.get_ticks_usec()
		var parts := []
		for j in Prof.totals:
			var d: float = float(Prof.totals[j]) - float(before.get(j, 0.0))
			if j.begins_with("npc ") and d > 0.05: parts.append("%s %.1f" % [j, d])
		print("SP %s: add %.1f ms, next frame %.1f ms | %s" % [z.model_key, (t1 - t0) / 1000.0, (t2 - t1) / 1000.0, ", ".join(parts)])
		for i in 20: await get_tree().process_frame
	get_tree().quit()
