extends SceneTree
## the player rig swinging (mx_swing_side) standing still vs walking (legs_under): side view frames to /tmp/sw/legs.png
func _init() -> void:
	_go.call_deferred()
func _go() -> void:
	var sv := SubViewport.new(); sv.size = Vector2i(240, 320); sv.own_world_3d = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS; get_root().add_child(sv)
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.5, 0.55, 0.6)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.7, 0.7, 0.7)
	var we := WorldEnvironment.new(); we.environment = env; sv.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.8, 0.4, 0); sv.add_child(sun)
	var cam := Camera3D.new(); sv.add_child(cam); cam.current = true; cam.fov = 50
	cam.position = Vector3(3.0, 1.1, 0); cam.look_at(Vector3(0, 0.95, 0))
	var r := Rig.new(); sv.add_child(r); r.load_model("player")
	r.anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var img := Image.create(240 * 8, 320 * 2, false, Image.FORMAT_RGBA8)
	for row in 2:
		r.legs_under = row == 1
		r.act_seg("mx_swing_side", 0.44, 1.44, 1.0, 0.0)
		for i in 8:
			for f in 4:
				r.locomote("unarmed", 1.6 if row == 1 else 0.0, false, 0.0)
				r._process(1.0 / 30.0)
			for _f in 2: await RenderingServer.frame_post_draw
			var im := sv.get_texture().get_image(); im.convert(Image.FORMAT_RGBA8)
			img.blit_rect(im, Rect2i(0, 0, 240, 320), Vector2i(240 * i, 320 * row))
		print("LEG row ", row, " under ", r._under_clip, " w ", r._under_w, " action ", r.action)
	img.save_png("/tmp/sw/legs.png")
	quit()
