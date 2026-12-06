extends Node
## test (0.2.118): a car doing donuts in Turtle Bay (the F9 report's spot): what its physics costs per tick
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var main = null
	for i in 600:
		await get_tree().create_timer(0.5).timeout
		main = get_tree().current_scene
		if main and "terrain" in main and main.terrain and main.get("player"): break
	var pt := Vector2(-3188.7, -7996.9)
	main.player.global_position = Vector3(pt.x, main.height_at(pt.x, pt.y) + 0.5, pt.y)
	for i in 300: await get_tree().process_frame
	var kind := OS.get_environment("CT_KIND") if OS.get_environment("CT_KIND") != "" else "redpickup"
	var car: Car = main.spawn_vehicle(kind, main.player.global_position + Vector3(0, 0.8, 4))
	if car == null:
		print("CT no spawn_car; vehicles: ", get_tree().get_nodes_in_group("vehicles").size())
		get_tree().quit()
		return
	for i in 30: await get_tree().physics_frame
	car.wake()
	main.player.global_position = car.global_position + car.global_basis.x * 1.5
	await get_tree().physics_frame
	main.player._try_get_in(car, true)
	for i in 150: await get_tree().physics_frame
	print("CT driver ", car.driver == main.player, " running ", car.running)
	car.test_thr = 1.0
	car.test_steer = 0.6
	car.gear = 2 if not car.box.auto else 3
	car.running = true
	var awake := 0
	var cars := 0
	for c in get_tree().get_nodes_in_group("vehicles"):
		if c is Car:
			cars += 1
			if not c.get_meta("lod_parked", false) and not c.freeze: awake += 1
	print("CT cars %d awake %d" % [cars, awake])
	var before := Prof.totals.duplicate()
	var t0 := Time.get_ticks_usec()
	var ticks := 0
	for i in 600:
		await get_tree().physics_frame
		ticks += 1
	var t1 := Time.get_ticks_usec()
	print("CT gear %d R %.2f rpm %.0f thr %.2f pos %s hb %s" % [car.gear, car.ratio(), car.w_eng * 60.0 / TAU, car.throttle, car.global_position, car.handbrake])
	for w in car.wheels: print("CT wheel contact ", w.contact, " omega %.1f N %.0f steer %.2f" % [w.omega, w.N, float(w.get("steer", 0.0))])
	print("CT yaw rate %.2f rad/s, steer input %.2f" % [car.angular_velocity.y, car.test_steer])
	print("CT %s: %d ticks in %.0f ms, %.1f km/h" % [kind, ticks, (t1 - t0) / 1000.0, car.linear_velocity.length() * 3.6])
	var ks: Array = Prof.totals.keys()
	ks.sort_custom(func(a, b): return float(Prof.totals[a]) - float(before.get(a, 0.0)) > float(Prof.totals[b]) - float(before.get(b, 0.0)))
	for k in ks.slice(0, 16):
		var d: float = float(Prof.totals[k]) - float(before.get(k, 0.0))
		print("CT %-20s %.3f ms per tick" % [k, d / ticks])
	get_tree().quit()
