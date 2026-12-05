extends Node
## test (0.2.120): a tyre rolled 6 m across soft sand and mud: rut depth, the berms each side, what's conserved; and
## the soil numbers (sink, grip, drag) at a few pressures
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var main = null
	for i in 600:
		await get_tree().create_timer(0.5).timeout
		main = get_tree().current_scene
		if main and "terrain" in main and main.terrain and main.get("player"): break
	for i in 30: await get_tree().process_frame
	for k in ["soft_sand", "packed_sand", "wet_sand", "mud"]:
		for psi in [12.0, 20.0, 32.0]:
			var z := SoftGround.sink_eq(k, 3500.0, psi, 0.265)
			var g := SoftGround.surface_of(k, 0.6, z, 0.39, 3500.0, 0.265, 0.03)
			print("SOIL %-11s %2.0f psi: sink %.3f m  mu %.2f  crr %.3f" % [k, psi, z, g[0], g[2]])
	for k in ["soft_sand", "mud"]:
		SoftPatch.clear()
		var pp: Vector3 = main.player.global_position
		var o := Vector3(floorf(pp.x / 16.0) * 16.0 + 4.0, 0.0, floorf(pp.z / 16.0) * 16.0 + 8.0)
		var prev := o
		var t0 := Time.get_ticks_usec()
		var n := 0
		for st in 70:
			var p := o + Vector3(float(st) * 0.09, 0.0, 0.0)
			SoftPatch.press(k, p, prev, 3500.0, 32.0, 0.39, 0.265, 0.5, 1.0 / 120.0)
			prev = p
			n += 1
		var us := float(Time.get_ticks_usec() - t0) / float(n)
		var sp: SoftPatch = SoftPatch.tiles.values()[0]
		var before := 0.0
		for v in sp.depth: before += v
		var t1 := Time.get_ticks_usec()
		sp._rect = Rect2i(0, 0, SoftPatch.N, SoftPatch.N)
		for r in 4: sp._slump()
		var slump_us := Time.get_ticks_usec() - t1
		var after := 0.0
		for v in sp.depth: after += v
		# a cross-section half way along
		var ci := roundi((o.x + 3.0 - sp.position.x) / SoftPatch.CELL)
		var cj := roundi((o.z - sp.position.z) / SoftPatch.CELL)
		var row := []
		for dj in range(-6, 7): row.append("%+.3f" % -sp.depth[(cj + dj) * SoftPatch.N + ci])
		print("SOIL %s rut: press %.0f us/step, slump(full tile x4) %d us, volume pressed vs heaped: sum %.3f -> %.3f\n   section (height, 10 cm apart): %s" % [k, us, slump_us, before, after, " ".join(row)])
	get_tree().quit()
