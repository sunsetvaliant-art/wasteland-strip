extends Node
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var main = null
	for i in 600:
		await get_tree().create_timer(0.5).timeout
		main = get_tree().current_scene
		if main and "terrain" in main and main.terrain and main.get("player"): break
	for i in 240: await get_tree().process_frame
	var g = GrassBlades.inst
	if g == null:
		print("GB none"); get_tree().quit(); return
	g._build_data(g._job_origin)
	var img: Image = g._job_img
	var dsum := 0.0; var n := 0; var tl := 0.0
	for j in range(0, 96, 4):
		for i in range(0, 96, 4):
			var c := img.get_pixel(i, j); dsum += c.g; tl += c.b; n += 1
	g._job_img = null
	g._build_data(g._job_origin)
	print("GB direct build: ", g._job_img != null)
	print("GB visible ", g.visible, " near ", g.mm_near.multimesh.instance_count, " far ", g.mm_far.multimesh.instance_count, " dens avg ", dsum / n, " tall avg ", tl / n, " job ", g._job, " centre ", g._centre, " veg R ", main.veg.GRASS_R if main.veg else -1)
	get_tree().quit()
