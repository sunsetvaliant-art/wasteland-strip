extends SceneTree
## 0.2.129: bakes the far trees' impostors (after wojtekpil's Godot-Octahedral-Impostors / godot-imposter, MIT): each
## tree drawn from 8 x 8 directions over the upper hemisphere (hemi-octahedral layout), 64 px a view, under flat
## light (so it's the tree's own colour: the game lights it), into one atlas row: assets/veg/imp/trees.png
## (one 512 x 512 block per kind, left to right) and trees.json (each kind's centre height and radius, metres).
## Needs a real renderer: xvfb-run ... --rendering-driver opengl3 --rendering-method gl_compatibility -s tools/bake_impostors.gd

const KINDS := ["ironbark0", "bloodwood0", "moretonash0", "brushbox0", "hooppine0", "fig0", "paperbark0", "casuarina0"]
const G := 8
const PX := 64

func _initialize() -> void:
	for g in ["veg_wind", "ground_wet"]:
		if not g in RenderingServer.global_shader_parameter_get_list():
			RenderingServer.global_shader_parameter_add(g, RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)
	_run()

## the view direction (from the tree to the camera) for atlas cell (i, j): hemi-octahedral
static func cell_dir(i: int, j: int) -> Vector3:
	var u := (i + 0.5) / G * 2.0 - 1.0
	var v := (j + 0.5) / G * 2.0 - 1.0
	var ox := (u + v) * 0.5
	var oz := (u - v) * 0.5
	return Vector3(ox, 1.0 - absf(ox) - absf(oz), oz).normalized()

func _run() -> void:
	await process_frame
	var sv := SubViewport.new()
	sv.size = Vector2i(PX, PX)
	sv.transparent_bg = true
	sv.own_world_3d = true
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.msaa_3d = Viewport.MSAA_4X
	root.add_child(sv)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 1, 1)
	env.ambient_light_energy = 0.85
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	we.environment = env
	sv.add_child(we)
	# a little light from above so the crowns aren't flat cut-outs
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-1.2, 0.3, 0.0)
	sun.light_energy = 0.35
	sv.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	sv.add_child(cam)
	var atlas := Image.create_empty(G * PX * KINDS.size(), G * PX, false, Image.FORMAT_RGBA8)
	var info := {}
	for ki in KINDS.size():
		var k: String = KINDS[ki]
		var mesh: Mesh = load("res://assets/veg/%s.res" % k)
		if mesh == null:
			print("IMP missing ", k); continue
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		sv.add_child(mi)
		var ab := mesh.get_aabb()
		var c := ab.get_center()
		var r := maxf(ab.size.y, maxf(ab.size.x, ab.size.z)) * 0.5 * 1.04
		cam.size = r * 2.0
		cam.near = 0.05
		cam.far = r * 8.0
		for j in G:
			for i in G:
				var d := cell_dir(i, j)
				cam.global_position = c + d * r * 3.0
				var up := Vector3.UP if absf(d.y) < 0.98 else Vector3(0, 0, -1)
				cam.look_at(c, up)
				await process_frame
				await process_frame
				await RenderingServer.frame_post_draw
				var img := sv.get_texture().get_image()
				img.convert(Image.FORMAT_RGBA8)
				atlas.blit_rect(img, Rect2i(0, 0, PX, PX), Vector2i(ki * G * PX + i * PX, j * PX))
		info[k] = {"index": ki, "centre_y": c.y, "radius": r}
		mi.queue_free()
		print("IMP ", k, " r ", snappedf(r, 0.1), " centre ", snappedf(c.y, 0.1))
	atlas.fix_alpha_edges()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/veg/imp"))
	atlas.save_png("res://assets/veg/imp/trees.png")
	var f := FileAccess.open("res://assets/veg/imp/trees.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"grid": G, "px": PX, "kinds": info}, " "))
	f.close()
	print("IMP done")
	quit()
