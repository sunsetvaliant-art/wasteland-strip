extends SceneTree
## renders the player rig through swing clips (CLIPS env, comma list; MIRROR=1 plays the mirrored clips) with a stick
## for a weapon: a row of frames per clip from the front, to /tmp/sw/<clip>.png
const ClipMirror = preload("res://scripts/clip_mirror.gd")
func _init() -> void:
	_go.call_deferred()
func _go() -> void:
	var sv := SubViewport.new()
	sv.size = Vector2i(320, 360)
	sv.own_world_3d = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(sv)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.5, 0.55, 0.6)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.7, 0.7)
	var we := WorldEnvironment.new(); we.environment = env; sv.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.8, 0.4, 0); sv.add_child(sun)
	var cam := Camera3D.new(); sv.add_child(cam); cam.current = true; cam.fov = 50
	var floor_ := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(6, 6); floor_.mesh = pm; sv.add_child(floor_)
	var r := Rig.new(); sv.add_child(r); r.load_model("player")
	var sk := r.skel
	var att := BoneAttachment3D.new(); sk.add_child(att); att.bone_idx = r.bone("RightHand")
	var attl := BoneAttachment3D.new(); sk.add_child(attl); attl.bone_idx = r.bone("LeftHand")
	var stick := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.04, 0.04, 0.85); stick.mesh = bm
	var sm := StandardMaterial3D.new(); sm.albedo_color = Color(0.9, 0.2, 0.1); stick.material_override = sm
	var head := MeshInstance3D.new(); var hb := BoxMesh.new(); hb.size = Vector3(0.12, 0.12, 0.12); head.mesh = hb; head.position = Vector3(0, 0, -0.85); stick.add_child(head)
	var rest: Transform3D = sk.get_bone_global_rest(r.bone("RightHand"))
	var k: float = 1.0 / maxf(sk.global_transform.basis.get_scale().x, 0.001)
	var g := rest.affine_inverse() * Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * k), rest.origin + Vector3(-0.085, -0.03, 0.02) * k)
	var holder := Node3D.new(); stick.position = Vector3(0, 0, -0.42); holder.add_child(stick)
	var mir := OS.get_environment("MIRROR") == "1"
	var cx: float = sk.get_bone_global_rest(sk.find_bone("Hips")).origin.x
	var restl: Transform3D = sk.get_bone_global_rest(r.bone("LeftHand"))
	var gl := restl.affine_inverse() * ClipMirror.mirror_xf(rest * g, cx)
	if mir:
		attl.add_child(holder); holder.transform = gl
	else:
		att.add_child(holder); holder.transform = g
	r.anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	var lib: AnimationLibrary = r.anim.get_animation_library("pool")
	for nm in OS.get_environment("CLIPS").split(",", false):
		var an: Animation = r.anim.get_animation("pool/" + nm)
		var play := nm
		if mir:
			play = nm + "_mir"
			if not lib.has_animation(play): lib.add_animation(play, ClipMirror.build(an, sk, play))
		var times: Array = []
		var t0 := float(OS.get_environment("T0") if OS.get_environment("T0") != "" else "0.4")
		var n := 8
		for i in n: times.append(t0 + i * 0.075)
		var row := Image.create(320 * n, 360 * 2, false, Image.FORMAT_RGBA8)
		for vi in 2:
			for i in n:
				r.anim.play("pool/" + play, 0.0, 0.0)
				r.anim.seek(minf(times[i], an.length), true)
				# front (the character faces -Z in the world; model rotated PI) and from above
				if vi == 0:
					cam.position = Vector3(0, 1.3, -3.2); cam.look_at(Vector3(0, 1.1, 0))
				else:
					cam.position = Vector3(0, 4.2, -0.6); cam.look_at(Vector3(0, 1.0, -0.1))
				for _f in 3: await RenderingServer.frame_post_draw
				var im := sv.get_texture().get_image(); im.convert(Image.FORMAT_RGBA8)
				row.blit_rect(im, Rect2i(0, 0, 320, 360), Vector2i(320 * i, 360 * vi))
		row.save_png("/tmp/sw/%s%s.png" % [nm, "_mir" if mir else ""])
		print("SW ", nm, " len ", an.length)
	quit()
