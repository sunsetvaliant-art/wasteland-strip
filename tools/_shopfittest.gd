extends Node
## test (0.2.111): walk the player down Port Kinsale's main street (or SFT_AT=x,z) so its shops get built and fitted
## out; ShopFit prints each one with SHOPFIT_LOG=1
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var main = null
	for i in 600:
		await get_tree().create_timer(0.5).timeout
		main = get_tree().current_scene
		if main and "terrain" in main and main.terrain and main.get("player"): break
	var pts := [Vector2(-5510, 1590), Vector2(-5600, 1640), Vector2(-5700, 1700), Vector2(-5760, 1730)]
	var at := OS.get_environment("SFT_AT")
	if at != "": pts = [Vector2(float(at.get_slice(",", 0)), float(at.get_slice(",", 1)))]
	for pt in pts:
		main.player.global_position = Vector3(pt.x, main.height_at(pt.x, pt.y) + 1.0, pt.y)
		for i in 400: await get_tree().physics_frame
	print("SFT pending props ", BuildProps.pending.size())
	print("SFT_DONE")
	get_tree().quit()
