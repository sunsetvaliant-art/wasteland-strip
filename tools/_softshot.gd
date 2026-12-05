extends Node
## shot (0.2.110): ruts in the terrain's own soft sand. Drives a ute aired down across a sand flat and back, bogs a
## 32 psi one beside it, then pictures it from a few angles to /tmp/shots/soft_*.png
var dummy: StaticBody3D

func _drive(main, c: Car, frames: int, steer: float) -> void:
	c.driver = dummy
	c.running = true
	c.gear = 3 if c.box.auto else 2
	Input.action_press("move_forward")
	if steer > 0.0: Input.action_press("move_right")
	elif steer < 0.0: Input.action_press("move_left")
	for i in frames: await get_tree().physics_frame
	Input.action_release("move_forward"); Input.action_release("move_right"); Input.action_release("move_left")
	for i in 60: await get_tree().physics_frame

func _car(main, at: Vector3, yaw: float, psi: float) -> Car:
	var d := VehicleSpecs.default_design("vhute")
	d["tyre_psi"] = psi
	var c := Car.new(); c.design = d
	main.add_child(c)
	c.global_transform = Transform3D(Basis(Vector3.UP, yaw), at + Vector3(0, 1.4, 0))
	for i in 90: await get_tree().physics_frame
	return c

func _shot(main, nm: String, from: Vector3, to: Vector3) -> void:
	var cam := Camera3D.new()
	main.add_child(cam)
	cam.global_position = from
	cam.look_at(to)
	cam.current = true
	for i in 12: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/shots/soft_%s.png" % nm)
	print("SOFTSHOT saved ", nm)
	cam.queue_free()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var main = null
	for i in 600:
		await get_tree().create_timer(0.5).timeout
		main = get_tree().current_scene
		if main and "terrain" in main and main.terrain and main.get("player"): break
	await get_tree().create_timer(4.0).timeout
	dummy = StaticBody3D.new(); main.add_child(dummy); dummy.position = Vector3(0, -500, 0)
	var at := Vector3(175.0, 0, -303.1)
	at.y = main.height_at(at.x, at.z)
	main.player.global_position = at + Vector3(0, 2, 12)
	main.player.visible = false
	var a := await _car(main, at + Vector3(-8, 0, 0), PI * 0.5, 14.0)
	await _drive(main, a, 300, 0.0)
	var b := await _car(main, at + Vector3(-6, 0, 5), PI * 0.5, 32.0)
	await _drive(main, b, 200, 0.0)
	var n := 0
	for k in SoftPatch.tiles: n += 1
	print("SOFTSHOT tiles ", n)
	var h := at.y
	if OS.get_environment("SOFT_LOW") != "": await _shot(main, "low", at + Vector3(-14, h - at.y + 1.6, -5), at + Vector3(-2, 0, 2))
	await _shot(main, "high", at + Vector3(-2, 6, -5), at + Vector3(0, 0, 1))
	await _shot(main, "rutdown", at + Vector3(-4, 2.2, -3.5), at + Vector3(-4.5, 0, 0))
	await _shot(main, "wheel", b.global_position + Vector3(-1.5, 0.9, -3.2), b.global_position + Vector3(0, -0.3, 0))
	print("SOFTSHOT_DONE")
	get_tree().quit()
