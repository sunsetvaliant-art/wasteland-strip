extends SceneTree
## the player rig in rest and in each idle / walk clip, front view, with the shoulder numbers: /tmp/sh/shoulders.png
const ClipMirror = preload("res://scripts/clip_mirror.gd")
func _init() -> void:
	_go.call_deferred()
func _go() -> void:
	var sv := SubViewport.new(); sv.size = Vector2i(220, 300); sv.own_world_3d = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS; get_root().add_child(sv)
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.5, 0.55, 0.6)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.75, 0.75, 0.75)
	var we := WorldEnvironment.new(); we.environment = env; sv.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.6, 0.3, 0); sv.add_child(sun)
	var cam := Camera3D.new(); sv.add_child(cam); cam.current = true; cam.fov = 40
	var model := OS.get_environment("MODEL") if OS.get_environment("MODEL") != "" else "player"
	var r := Rig.new(); sv.add_child(r); r.load_model(model)
	r.anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	r.mods.set_process(false); r.mods.set_physics_process(false)
	var sk := r.skel
	var clips := OS.get_environment("CLIPS").split(",", false)
	var img := Image.create(220 * clips.size(), 300 * 2, false, Image.FORMAT_RGBA8)
	for ci in clips.size():
		var c: String = clips[ci]
		if c == "REST":
			r.anim.stop(); sk.reset_bone_poses()
		else:
			r.anim.play("pool/" + c, 0.0, 1.0); r.anim.seek(r.anim.current_animation_length * 0.3, true)
		# shoulder numbers: how far the clavicle is raised (Shoulder -> UpperArm, degrees above level) and the upper arm
		var nums := ""
		for side in ["Left", "Right"]:
			var s: Vector3 = sk.get_bone_global_pose(r.bone(side + "Shoulder")).origin
			var u: Vector3 = sk.get_bone_global_pose(r.bone(side + "Arm")).origin
			var f: Vector3 = sk.get_bone_global_pose(r.bone(side + "ForeArm")).origin
			var n: Vector3 = sk.get_bone_global_pose(r.bone("Neck")).origin
			var cl := u - s
			nums += "%s clav %+.0f° arm-neck dy %.3f  " % [side[0], rad_to_deg(atan2(cl.y, Vector2(cl.x, cl.z).length())), u.y - n.y]
		print("SH %-28s %s" % [c, nums])
		for vi in 2:
			if vi == 0: cam.position = Vector3(0, 1.45, -1.6); cam.look_at(Vector3(0, 1.3, 0))
			else: cam.position = Vector3(1.6, 1.45, 0); cam.look_at(Vector3(0, 1.3, 0))
			for _f in 2: await RenderingServer.frame_post_draw
			var im := sv.get_texture().get_image(); im.convert(Image.FORMAT_RGBA8)
			img.blit_rect(im, Rect2i(0, 0, 220, 300), Vector2i(220 * ci, 300 * vi))
	img.save_png("/tmp/sh/%s.png" % model)
	quit()
