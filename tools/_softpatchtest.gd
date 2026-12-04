extends Node
## test (0.2.110): deformable ground on the terrain's own soft ground. Finds a stretch of soft beach sand (and some
## mud) on the map, drops a road-tyred ute on it at 32 psi, holds the throttle for 8 s and reports the tiles woken,
## how deep the ruts are, how deep the tyres sat and how far it got. SPT_CAM=1 leaves a camera on it for a shot.
var dummy: StaticBody3D

func _find(main, ids: Array) -> Vector3:
	# a spot 20 m square that's all one of the ids and nearly flat, scanning outward from the map's middle
	var t = main.terrain
	for r in range(200, 9000, 150):
		for a in range(0, 360, 6):
			var x := cos(deg_to_rad(a)) * r; var z := sin(deg_to_rad(a)) * r
			var ok := true
			var h0 := float(main.height_at(x, z))
			if h0 < 0.6: continue
			for dz in [0.0]:
				for dx in [-8.0, 0.0, 8.0]:
					var tv: Vector3 = t.data.get_texture_id(Vector3(x + dx, 0, z + dz))
					if is_nan(tv.x): ok = false; break
					var id := int(tv.y) if tv.z > 0.5 else int(tv.x)
					if not id in ids or absf(float(main.height_at(x + dx, z + dz)) - h0) > 1.2: ok = false; break
					if main.roads and main.roads.has_method("on_road") and main.roads.on_road(x + dx, z + dz): ok = false; break
				if not ok: break
			if ok: return Vector3(x, h0, z)
	return Vector3.INF

func run(main, at: Vector3, label: String, psi: float) -> void:
	var d := VehicleSpecs.default_design("vhute")
	d["tyre_psi"] = psi
	var c := Car.new(); c.design = d
	main.add_child(c)
	c.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5), at + Vector3(-8.0, 1.4, 0.0))
	main.player.global_position = at + Vector3(0, 3, 6)
	for i in 120: await get_tree().physics_frame
	var p0 := c.global_position
	c.driver = dummy
	c.running = true
	c.gear = 3 if c.box.auto else 2
	Input.action_press("move_forward")
	var maxsink := 0.0
	for i in 960:
		await get_tree().physics_frame
		for w in c.wheels: maxsink = maxf(maxsink, float(w.sink))
	Input.action_release("move_forward")
	c.driver = null
	var deep := 0.0; var heap := 0.0; var cells := 0
	for k in SoftPatch.tiles:
		var sp: SoftPatch = SoftPatch.tiles[k]
		for v in sp.depth:
			if v > 0.01: cells += 1
			deep = maxf(deep, v); heap = minf(heap, v)
	print("SPT %-10s %4.0f psi: %5.1f m in 8 s, tyres sat %.2f m deep, %d tiles, %d rut cells, deepest rut %.2f, heaped %.2f, kinds %s" % [label, psi, (c.global_position - p0).length(), maxsink, SoftPatch.tiles.size(), cells, deep, -heap, _kinds(c)])
	if OS.get_environment("SPT_CAM") == "":
		c.queue_free()
	for i in 5: await get_tree().physics_frame

func _kinds(c) -> String:
	var s := ""
	for w in c.wheels: s += str(w.tsoft) + " "
	return s

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var main = null
	for i in 600:
		await get_tree().create_timer(0.5).timeout
		main = get_tree().current_scene
		if main and "terrain" in main and main.terrain and main.get("player"): break
	await get_tree().create_timer(4.0).timeout
	dummy = StaticBody3D.new(); main.add_child(dummy); dummy.position = Vector3(0, -500, 0)
	var sand := _find(main, [4])
	print("SPT soft sand at %s" % sand)
	if sand != Vector3.INF:
		await run(main, sand, "soft_sand", 32.0)
		SoftPatch.clear()
		await get_tree().process_frame
		await run(main, sand + Vector3(0, 0, 6), "soft_sand", 14.0)
	var mud := _find(main, [2, 7, 10])
	print("SPT mud at %s" % mud)
	if mud != Vector3.INF:
		await run(main, mud, "mud", 32.0)
	print("SPT_DONE")
	get_tree().quit()
