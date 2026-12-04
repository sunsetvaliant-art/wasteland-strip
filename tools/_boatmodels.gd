extends Node
## 0.2.106 test: each model-drawn boat side-on from starboard (+X) with its made-in-code hull as a ghost and a red
## ball at the bow (+Z): the model's bow must be at the ball, its keel on the ghost's. BM_HULLS="tinny,punt"
func _ready():
	await get_tree().process_frame
	var we := WorldEnvironment.new(); var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.62, 0.7, 0.78)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.85, 0.85, 0.85)
	we.environment = env; add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-45, 35, 0); add_child(sun)
	var cam := Camera3D.new(); add_child(cam); cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.current = true
	for hk in OS.get_environment("BM_HULLS").split(","):
		var w := Node3D.new(); add_child(w)
		var h: Dictionary = BoatSpecs.HULLS[hk]
		var g := BoatGen.build(BoatSpecs.design(hk))
		w.add_child(g.node)
		for mi in g.node.find_children("*", "GeometryInstance3D", true, false): (mi as GeometryInstance3D).transparency = 0.7
		var m := BoatGen.model(hk)
		if m: w.add_child(m)
		var ball := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = float(h.L) * 0.03; sm.height = sm.radius * 2; ball.mesh = sm
		var bm := StandardMaterial3D.new(); bm.albedo_color = Color.RED; bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; ball.material_override = bm
		ball.position = Vector3(0, float(h.D), float(h.L) * 0.55); w.add_child(ball)
		var wl := MeshInstance3D.new(); var bx := BoxMesh.new(); bx.size = Vector3(0.01, 0.02, float(h.L) * 1.3); wl.mesh = bx
		var wm := StandardMaterial3D.new(); wm.albedo_color = Color.BLUE; wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; wl.material_override = wm
		wl.position = Vector3(float(h.B), float(h.d0), 0); w.add_child(wl)
		cam.size = float(h.L) * 1.4
		cam.position = Vector3(40, float(h.D) * 0.8, 0); cam.look_at(Vector3(0, float(h.D) * 0.8, 0))
		for i in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/shots/bm_%s.png" % hk)
		print("BM ", hk, " model ", m != null)
		w.queue_free(); await get_tree().process_frame
	get_tree().quit()
