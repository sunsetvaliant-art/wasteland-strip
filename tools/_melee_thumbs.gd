extends Node
## thumbnails of the melee weapons as they're held (Melee._model): the grip at the origin, the business end along -z
const IDS := ["baseball_bat", "nail_baseball", "shock_bat", "baton", "cleaver", "sickle", "pickaxe", "katana", "tomahawk", "rebar_machete", "fire_machete", "knife", "tyre_iron", "bat"]
func _ready() -> void:
	for g in ["veg_wind", "ground_wet"]:
		if not g in RenderingServer.global_shader_parameter_get_list():
			RenderingServer.global_shader_parameter_add(g, RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)
	_run()
func _run() -> void:
	await get_tree().process_frame
	var sv := SubViewport.new()
	sv.size = Vector2i(256, 256)
	sv.own_world_3d = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.35, 0.38, 0.42)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.7, 0.75)
	we.environment = env
	sv.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.6, 0)
	sv.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.25
	cam.position = Vector3(1.5, 0.4, -0.45)
	sv.add_child(cam)
	cam.look_at(Vector3(0, 0, -0.45))
	var rows := int(ceil(float(IDS.size() if OS.get_environment("ONLY") == "" else OS.get_environment("ONLY").split(",").size()) / 7.0))
	var sheet := Image.create_empty(256 * 7, 256 * maxi(rows, 1), false, Image.FORMAT_RGB8)
	var ids: Array = IDS
	if OS.get_environment("ONLY") != "": ids = Array(OS.get_environment("ONLY").split(","))
	# the grip: a red ball where the hand is (the business end goes off to the right)
	var ball := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.03; sm.height = 0.06
	ball.mesh = sm
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color(1, 0, 0)
	ball.material_override = bm
	sv.add_child(ball)
	for i in ids.size():
		# MODS=wire,shock (or nails,fire): fitted, to check where they sit
		var mods := {}
		if OS.get_environment("MODS") != "":
			for k in OS.get_environment("MODS").split(","):
				if WeaponMods.why_not(ids[i], k) == "": mods[WeaponMods.MODS[k].slot] = k
			if mods.has("elem"): mods["charge"] = 5
		var m := Melee._model(ids[i], mods, OS.get_environment("LIT") != "")
		sv.add_child(m)
		for f in (40 if OS.get_environment("LIT") != "" else 4): await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := sv.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(img, Rect2i(0, 0, 256, 256), Vector2i((i % 7) * 256, (i / 7) * 256))
		m.queue_free()
	sheet.save_png(OS.get_environment("SHEET") if OS.get_environment("SHEET") != "" else "/tmp/melee_sheet.png")
	print("THUMBS done")
	get_tree().quit()
