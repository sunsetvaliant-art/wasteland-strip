extends Node
## shot (0.2.113): the player's pose close up: front and side with the rifle, front unarmed, then a jump caught at
## take-off, the top, coming down and landing. /tmp/shots/pose_*.png  (POSE_TAG=x adds _x to the names)
var tag := ""
func _shot(nm: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/shots/pose_%s%s.png" % [nm, tag])
	print("POSESHOT ", nm)

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	tag = ("_" + OS.get_environment("POSE_TAG")) if OS.get_environment("POSE_TAG") != "" else ""
	var main = null
	for i in 600:
		await get_tree().create_timer(0.5).timeout
		main = get_tree().current_scene
		if main and "terrain" in main and main.terrain and main.get("player"): break
	await get_tree().create_timer(3.0).timeout
	var p = main.player
	var cam := Camera3D.new()
	main.add_child(cam)
	cam.fov = 40.0
	cam.current = true
	var at := func(off: Vector3, look_y := 1.1):
		cam.global_position = p.global_position + off
		cam.look_at(p.global_position + Vector3(0, look_y, 0))
	p.yaw = 0.0; p.body_yaw = 0.0; p.pitch = 0.0
	for i in 60: await get_tree().physics_frame
	at.call(Vector3(0, 1.35, -3.0))
	for i in 20: await get_tree().process_frame
	await _shot("front_rifle")
	at.call(Vector3(3.0, 1.35, 0))
	for i in 10: await get_tree().process_frame
	await _shot("side_rifle")
	p.holstered = true
	for i in 40: await get_tree().physics_frame
	at.call(Vector3(0, 1.35, -3.0))
	for i in 10: await get_tree().process_frame
	await _shot("front_unarmed")
	# the jump, from the side
	at.call(Vector3(3.6, 1.2, 0), 1.0)
	for i in 10: await get_tree().process_frame
	Input.action_press("jump")
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release("jump")
	var shots := [[8, "jump_takeoff"], [26, "jump_top"], [44, "jump_falling"]]
	var f := 0
	for s in shots:
		while f < int(s[0]):
			await get_tree().physics_frame
			f += 1
		at.call(Vector3(3.6, 1.2 - (p.global_position.y - p.global_position.y), 0), 1.0)
		await _shot(s[1])
	while not p.is_on_floor() and f < 200:
		await get_tree().physics_frame
		f += 1
	for i in 4: await get_tree().physics_frame
	await _shot("jump_land")
	print("POSESHOT_DONE")
	get_tree().quit()
