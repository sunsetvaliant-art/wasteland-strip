extends Node
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var main = null
	for i in 600:
		await get_tree().create_timer(0.5).timeout
		main = get_tree().current_scene
		if main and "terrain" in main and main.terrain and main.get("player"): break
	for i in 200: await get_tree().process_frame
	var g = GrassBlades.inst
	print("GCHK inst ", g != null, " visible ", g.visible if g else false, " job ", g._job if g else -9, " near ", g.mm_near.multimesh.instance_count if g else -1, " GRASS_R ", main.veg.GRASS_R if main.veg else -1)
	if g:
		var p = main.player.global_position
		g._build_data(Vector2(p.x - 48, p.z - 48))
		var img: Image = g._job_img
		var nz := 0
		for j in range(0, 96, 4):
			for i in range(0, 96, 4):
				if img.get_pixel(i, j).g > 0.0: nz += 1
		print("GCHK built ", img != null, " cells with grass ", nz, "/576 yard here ", Buildings.yard(p.x, p.z))
	get_tree().quit()
