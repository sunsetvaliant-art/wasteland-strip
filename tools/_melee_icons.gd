extends Node
## 0.2.120: icons for the melee weapons built in code (make_icons.gd runs without the autoloads Melee needs)
const CELL := 128

func _ready() -> void:
	await get_tree().process_frame
	var only := OS.get_environment("ONLY").split(",", false)
	var sv := SubViewport.new()
	sv.transparent_bg = true
	sv.own_world_3d = true
	sv.msaa_3d = Viewport.MSAA_8X
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_tree().root.add_child(sv)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.62, 0.66)
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	sv.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.light_energy = 1.5
	sv.add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 150, 0)
	rim.light_energy = 0.5
	sv.add_child(rim)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	sv.add_child(cam)
	cam.current = true
	for id in only:
		# 0.2.112: no model: the made-in-code one the world shows (ToolModels), or a built stand-in (clothes)
		var d: Dictionary = Items.DEFS[id]
		var holder := Node3D.new()
		sv.add_child(holder)
		var spin := Node3D.new()          # turns the item to lie along the icon
		holder.add_child(spin)
		var vis: Node3D
		vis = Melee._model(id)
		spin.add_child(vis)
		vis.rotation_degrees = Vector3(18, -28, 0)
		await get_tree().process_frame
		# lie the model's long side along the icon's long side
		var bb := WorldItem._aabb(holder)
		var wide: bool = d.w >= d.h
		if d.has("icon_rot"):
			spin.rotation.z = deg_to_rad(float(d.icon_rot))
			await get_tree().process_frame
			bb = WorldItem._aabb(holder)
		elif d.kind != "gun" and d.w != d.h and (bb.size.x >= bb.size.y) != wide:
			spin.rotation.z = PI * 0.5
			await get_tree().process_frame
			bb = WorldItem._aabb(holder)
		# fill the icon: orthographic, framed on the tighter of width and height
		var aspect := float(d.w) / float(d.h)
		sv.size = Vector2i(CELL * int(d.w), CELL * int(d.h))
		cam.keep_aspect = Camera3D.KEEP_HEIGHT
		var margin := 1.06 if d.kind == "gun" else 1.12
		cam.size = max(bb.size.y, bb.size.x / aspect) * margin
		cam.position = bb.get_center() + Vector3(0, 0, 10)
		cam.look_at(bb.get_center())
		for i in 4: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := sv.get_texture().get_image()
		img.save_png(ProjectSettings.globalize_path("res://assets/icons/%s.png" % id))
		print("ICON ", id, " ", img.get_size())
		holder.queue_free()
		await get_tree().process_frame
	get_tree().quit()

