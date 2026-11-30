extends Node
## 0.2.85 check: every boat on the sea: how deep it sits, how level, its speed flat out, a turn
func _ready() -> void:
	await get_tree().create_timer(9.0).timeout
	var main = get_tree().root.get_node_or_null("Main")
	if OS.get_environment("BT_PHASE") == "trailer":
		await _trailer(main)
		get_tree().quit()
		return
	# find open sea east of the coast
	var spot := Vector3(17900.0, 0, -8730.0)        # ~1 km off Kingscliff (sea_dist.png)
	if OS.get_environment("BT_SPOT") != "":
		var a := OS.get_environment("BT_SPOT").split(",")
		spot = Vector3(float(a[0]), 0, float(a[1]))
	print("BT sea spot ", spot, " water ", WaterLevel.at(spot.x, spot.z), " ground ", main.height_at(spot.x, spot.z))
	main.player.global_position = spot + Vector3(0, 30, 0)
	var only := OS.get_environment("BT_ONLY")
	var i := 0
	for k in BoatSpecs.ORDER:
		if only != "" and k != only: continue
		var b := Boat.new(BoatSpecs.design(k))
		main.add_child(b)
		var p := spot + Vector3(i * 70.0, 0, 0)
		b.global_position = Vector3(p.x, WaterLevel.at(p.x, p.z) + 0.5, p.z)
		main.player.global_position = p + Vector3(0, 30, -150 if OS.get_environment("BT_AWAY") != "" else 0)
		main.collision_centre = p
		i += 1
		await get_tree().create_timer(6.0).timeout
		var wl := WaterLevel.at(b.global_position.x, b.global_position.z)
		var rot := b.global_transform.basis.get_euler()
		print("BT %-10s mass %6.0f  draft %.2f (want %.2f)  roll %.1f pitch %.1f" % [k, b.mass, wl - b.global_position.y, float(b.hull.d0), rad_to_deg(rot.z), rad_to_deg(rot.x)])
		b.test_thr = 1.0
		if OS.get_environment("BT_LOG") != "":
			for q in 50:
				await get_tree().create_timer(0.5).timeout
				var bx := b.global_transform.basis
				print("BTR t %.1f tilt %.1f pitch %.1f v %.1f sub %.2f y-wl %.2f" % [q * 0.5, rad_to_deg(acos(clampf(bx.y.dot(Vector3.UP), -1, 1))), rad_to_deg(asin(clampf(bx.z.y, -1, 1))), b.speedo_kmh(), b._sub, b.global_position.y - WaterLevel.at(b.global_position.x, b.global_position.z)])
		else:
			await get_tree().create_timer(25.0).timeout
		var rot2 := b.global_transform.basis.get_euler()
		print("BT %-10s flat out %.1f km/h (want %.0f)  pitch %.1f  draft %.2f" % [k, b.speedo_kmh(), float(b.hull.top), rad_to_deg(rot2.x), WaterLevel.at(b.global_position.x, b.global_position.z) - b.global_position.y])
		b.test_steer = 1.0
		var y0 := b.global_rotation.y
		if OS.get_environment("BT_LOG") != "":
			for q in 16:
				await get_tree().create_timer(0.25).timeout
				var av: Vector3 = b.global_transform.basis.inverse() * b.angular_velocity
				var lv: Vector3 = b.global_transform.basis.inverse() * b.linear_velocity
				print("BTL t %.2f roll %.1f pitch %.1f  av %.2f %.2f %.2f  lv %.1f %.1f %.1f sub %.2f" % [q * 0.25, rad_to_deg(b.global_transform.basis.get_euler().z), rad_to_deg(b.global_transform.basis.get_euler().x), av.x, av.y, av.z, lv.x, lv.y, lv.z, b._sub])
		else:
			await get_tree().create_timer(4.0).timeout
		print("BT    player %.1f m from it, swimming %s, y-water %.2f" % [main.player.global_position.distance_to(b.global_position), main.player.swimming, main.player.global_position.y - WaterLevel.at(main.player.global_position.x, main.player.global_position.z)])
		print("BT %-10s turned %.0f deg in 4 s, tilt %.1f" % [k, rad_to_deg(wrapf(b.global_rotation.y - y0, -PI, PI)), rad_to_deg(acos(clampf(b.global_transform.basis.y.dot(Vector3.UP), -1.0, 1.0)))])
		b.queue_free()
	print("BT done")
	get_tree().quit()


## the trailer: tow bar on, hitch, a tinny winched on, tow it round, unhitch
func _trailer(main) -> void:
	var P: Vector3 = Vector3(640.0, 0, -4960.0)          # flat paddocks east of town
	main.player.global_position = P + Vector3(0, 3, 6)
	main.collision_centre = P
	await get_tree().create_timer(3.0).timeout
	P.y = main.height_at(P.x, P.z) + 1.0
	var car: Car = main.spawn_vehicle(OS.get_environment("BT_CAR") if OS.get_environment("BT_CAR") != "" else "vjwagon", P, 0.0)
	await get_tree().create_timer(2.5).timeout
	BoatTrailer.fit_towbar(car)
	var ball: Vector3 = car.global_transform * BoatTrailer.tow_ball_local(car)
	var tr := BoatTrailer.new("small")
	main.add_child(tr)
	var back: Vector3 = -car.global_transform.basis.z
	tr.global_transform = Transform3D(car.global_transform.basis, Vector3.ZERO)
	tr.global_position += ball + back * 0.3 - tr.coupling_global()
	await get_tree().create_timer(2.0).timeout
	print("BTT ball ", ball, " coupling ", tr.coupling_global(), " near car: ", tr.ball_near(1.2) != null)
	if OS.get_environment("BT_NOHITCH") == "": print("BTT hitched: ", tr.hitch(tr.ball_near(1.2)))
	else: tr.global_position += Vector3(0, 0, -30)
	await get_tree().create_timer(1.0).timeout
	var b := Boat.new(BoatSpecs.design("tinny"))
	main.add_child(b)
	b.global_transform = Transform3D(tr.global_transform.basis, tr.global_transform * Vector3(0, tr.bunk_y + 0.35, -0.3))
	await get_tree().create_timer(2.0).timeout
	print("BTT boat on bunks: y above trailer %.2f, bow to winch %.2f" % [b.global_position.y - tr.global_position.y, b.bow_eye_global().distance_to(tr.winch_global())])
	tr.clip(tr.boat_near(3.0))
	await get_tree().create_timer(8.0).timeout
	print("BTT winched: joint ", tr.winch_joint != null, " bow to winch %.2f" % b.bow_eye_global().distance_to(tr.winch_global()))
	main.player.global_position = car.global_position + Vector3(2, 0.5, 0)
	main.player._try_get_in(car)
	await get_tree().create_timer(2.0).timeout
	car.gear = 3 if car.box.auto else 2
	car.test_thr = 0.5
	await get_tree().create_timer(2.0).timeout
	print("BTT car state: running ", car.running, " gear ", car.gear, " auto ", car.box.auto, " throttle %.2f rpm %.0f freeze " % [car.throttle, car.rpm], car.freeze, " parked ", car.get_meta("lod_parked", false), " handbrake ", car.handbrake)
	await get_tree().create_timer(6.0).timeout
	print("BTT towing: car %.1f km/h, coupling to ball %.2f m, boat to trailer %.2f m, trailer tilt %.1f" % [car.speed_kmh(), tr.coupling_global().distance_to(car.global_transform * BoatTrailer.tow_ball_local(car)), b.global_position.distance_to(tr.global_position), rad_to_deg(acos(clampf(tr.global_transform.basis.y.dot(Vector3.UP), -1, 1)))])
	car.test_steer = 0.6
	await get_tree().create_timer(5.0).timeout
	print("BTT turning: car %.1f km/h, coupling to ball %.2f, boat to trailer %.2f, trailer yaw vs car %.0f deg" % [car.speed_kmh(), tr.coupling_global().distance_to(car.global_transform * BoatTrailer.tow_ball_local(car)), b.global_position.distance_to(tr.global_position), rad_to_deg(wrapf(tr.global_rotation.y - car.global_rotation.y, -PI, PI))])
	car.test_thr = 0.0; car.test_steer = 0.0
	await get_tree().create_timer(4.0).timeout
	tr.unhitch()
	await get_tree().create_timer(3.0).timeout
	print("BTT unhitched: trailer tilt %.1f, speed %.2f" % [rad_to_deg(acos(clampf(tr.global_transform.basis.y.dot(Vector3.UP), -1, 1))), tr.linear_velocity.length()])
