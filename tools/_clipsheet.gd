extends Node
## 0.2.144: clips on a body, side view, full height, PHASES poses each (CLIPS env, MODEL env): /tmp/sh/sheet_<model>.png
func _ready() -> void:
	_go.call_deferred()
func _go() -> void:
	var W := 160; var H := 260
	var sv := SubViewport.new(); sv.size = Vector2i(W, H); sv.own_world_3d = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS; get_tree().root.add_child(sv)
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.5, 0.55, 0.6)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.75, 0.75, 0.75)
	var we := WorldEnvironment.new(); we.environment = env; sv.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.6, 0.9, 0); sv.add_child(sun)
	var cam := Camera3D.new(); sv.add_child(cam); cam.current = true; cam.fov = 40
	var model := OS.get_environment("MODEL") if OS.get_environment("MODEL") != "" else "player"
	var r := Rig.new(); sv.add_child(r); r.load_model(model)
	r.anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	r.mods.set_process(false); r.mods.set_physics_process(false)
	var clips := OS.get_environment("CLIPS").split(",", false)
	var ph := 4
	var img := Image.create(W * ph, H * clips.size(), false, Image.FORMAT_RGBA8)
	var side := OS.get_environment("FRONT") == ""
	for ci in clips.size():
		var c: String = clips[ci]
		if not r.has_clip(c): print("CLIP missing ", c); continue
		r.anim.play("pool/" + c, 0.0, 1.0)
		var L := r.anim.current_animation_length
		print("CLIP %-24s %.2f s" % [c, L])
		for pi in ph:
			r.anim.seek(L * pi / ph, true)
			if side: cam.position = Vector3(2.6, 0.95, 0.0)
			else: cam.position = Vector3(0, 0.95, -2.6)
			cam.look_at(Vector3(0, 0.9, 0))
			for _f in 2: await RenderingServer.frame_post_draw
			var im := sv.get_texture().get_image(); im.convert(Image.FORMAT_RGBA8)
			img.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(W * pi, H * ci))
	DirAccess.make_dir_recursive_absolute("/tmp/sh")
	img.save_png("/tmp/sh/sheet_%s.png" % model)
	get_tree().quit()
