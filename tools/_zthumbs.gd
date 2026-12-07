extends Node
## the zombie bodies on the game's rig (retargeted clips), front and side, in a sheet
const KEYS := ["zombie_detective", "zombie_jonatan", "zombie_police", "zombie_scary", "zombie_fuse"]
func _ready() -> void:
	for g in ["veg_wind", "ground_wet"]:
		if not g in RenderingServer.global_shader_parameter_get_list():
			RenderingServer.global_shader_parameter_add(g, RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)
	await get_tree().process_frame
	var sv := SubViewport.new()
	sv.size = Vector2i(256, 384)
	sv.own_world_3d = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.35, 0.38, 0.42)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.6, 0.65)
	we.environment = env
	sv.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.7, 0.5, 0)
	sv.add_child(sun)
	var cam := Camera3D.new()
	cam.position = Vector3(1.2, 1.2, -3.4)
	sv.add_child(cam)
	cam.look_at(Vector3(0, 0.95, 0))
	var sheet := Image.create_empty(256 * KEYS.size(), 384, false, Image.FORMAT_RGB8)
	for i in KEYS.size():
		var r := Rig.new()
		sv.add_child(r)
		r.load_model(KEYS[i])
		r.play("Zombie_Walk_Fwd")
		for f in 30:
			await get_tree().process_frame
			r.anim.advance(0.03)
		await RenderingServer.frame_post_draw
		var img := sv.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(img, Rect2i(0, 0, 256, 384), Vector2i(i * 256, 0))
		print("Z ", KEYS[i], " scale ", r.model.scale.x)
		r.queue_free()
	sheet.save_png("/tmp/zombie_sheet.png")
	print("ZTHUMBS done")
	get_tree().quit()
