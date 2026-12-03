extends Node
## test: start in one world, switch to the island from the menu (reload), check the island's ground is there
var stage := 0
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().create_timer(4.0).timeout
	_report("first load")
	if OS.get_environment("SW_SWITCH") != "":
		Settings.set_value("world", "tropic")
		get_tree().current_scene.reset_world()
		await get_tree().create_timer(8.0).timeout
		_report("after switching")
	print("SW_DONE")
	get_tree().quit()

func _report(what: String) -> void:
	var main = get_tree().current_scene
	if main == null or main.get("terrain") == null:
		print("SW ", what, ": no main"); return
	var t: Terrain3D = main.terrain
	print("SW %s: tropic %s, regions %d, region size %d, spacing %.1f" % [what, WorldDef.tropic(), t.data.get_region_count(), t.region_size, t.vertex_spacing])
	for tw in WorldDef.towns():
		print("SW   %s ground %.2f" % [tw.name, main.height_at(float(tw.x), float(tw.z))])
	print("SW   spawn ", main.PUB, " ground ", main.height_at(main.PUB.x, main.PUB.z))
