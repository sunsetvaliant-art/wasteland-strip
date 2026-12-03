extends Node
## 0.2.102 test: how long a plant cell takes to build and what's in it, at VC_AT="x,z" (autoload PT, headless)
func _ready() -> void:
	await get_tree().create_timer(3.0).timeout
	var main = get_tree().current_scene
	while main == null or main.get("veg") == null or main.veg == null:
		await get_tree().process_frame
		main = get_tree().current_scene
	var v: Vegetation = main.veg
	var xs := OS.get_environment("VC_AT").split(",")
	var x := float(xs[0]); var z := float(xs[1])
	for layer in ["tree", "small", "grass"]:
		var cs: float = {"tree": 256.0, "small": 96.0, "grass": 24.0}[layer]
		var key := Vector2i(floori(x / cs), floori(z / cs))
		var t0 := Time.get_ticks_msec()
		var node: Node3D = v._build(layer, key, cs)
		var dt := Time.get_ticks_msec() - t0
		var counts := {}
		var tot := 0
		for mi in node.find_children("*", "MultiMeshInstance3D", true, false):
			var mm: MultiMesh = (mi as MultiMeshInstance3D).multimesh
			if mm == null: continue
			var k := mm.mesh.resource_path.get_file() if mm.mesh else str(mi.name)
			counts[k] = counts.get(k, 0) + mm.instance_count
			tot += mm.instance_count
		var ft := v.forest_type(x, z)
		print("VC %s cell %s: %d ms, %d instances in %d multimeshes, forest %s" % [layer, key, dt, tot, node.find_children("*", "MultiMeshInstance3D", true, false).size(), ft])
		var top := counts.keys()
		top.sort_custom(func(a, b): return counts[a] > counts[b])
		for k in top.slice(0, 14): print("VC    ", k, " ", counts[k])
	print("VC_DONE")
	get_tree().quit()
