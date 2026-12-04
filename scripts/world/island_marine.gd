class_name IslandMarine
extends Node3D
## 0.2.106: the island's jetties, the port's marina pontoon and the boats at them, from marine.json (the generator
## sites them: a jetty off each coastal town out to the depth it wants, a road down to it). Built with the Forge's
## MarineKit (one mesh of four surfaces and one collision shape each). The boats are real ones you can take: tied up
## alongside, in the marina berths, out at anchor; each held to its spot by its lines until someone takes the helm.

var main: Node
var boats: Array = []
var _berths: Array = []

func setup(m: Node) -> void:
	main = m
	var path := WorldDef.file("marine.json")
	if not FileAccess.file_exists(path):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY:
		return
	var hfn := func(x: float, z: float) -> float: return main.height_at(x, z)
	var conc: Material = main.roads.conc_mat if main.get("roads") else null
	for e in data.get("structures", []):
		var a := Vector3(e.a[0], e.a[1], e.a[2]); var b := Vector3(e.b[0], e.b[1], e.b[2])
		a.y = main.height_at(a.x, a.z)
		var k := MarineKit.build(str(e.kind), a, b, e.o, float(e.w), hfn)
		if str(e.kind) == "ramp":
			# 0.2.107: a boat ramp: the ground under it and its car park graded to what it wants, then its furniture
			if not k.grade.is_empty(): _grade(k)
			k.ramp_furniture(e.o, float(e.w), hfn)
		var root := k.node(conc)
		root.name = "%s_%s" % [str(e.get("town", "")).replace(" ", ""), str(e.kind)]
		add_child(root)
		root.global_position = k.org
		for bl in k.blockers: Buildings.add_blocker(bl[0], bl[1], bl[2], bl[3], bl[4])
		if str(e.kind) == "pontoon": _berths.append_array(k.berths)
	if OS.get_environment("BOATS_OFF") != "":
		return
	for bd in data.get("boats", []):
		var hull := str(bd.hull)
		if not BoatSpecs.HULLS.has(hull): continue
		var d := BoatSpecs.design(hull)
		d["seed"] = int(absf(float(bd.x)) * 7.0 + absf(float(bd.z)) * 13.0) % 100000
		var bt := Boat.new(d)
		main.add_child.call_deferred(bt)
		var pos := Vector3(float(bd.x), WaterLevel.SEA - float(BoatSpecs.HULLS[hull].d0) + 0.05, float(bd.z))      # at its own draft (the far ones sleep there)
		var yaw := float(bd.yaw)
		if bd.has("berth"):
			# (0.2.108: in a marina berth: where the pontoon as built put its fingers)
			var bi := int(bd.berth)
			if bi >= _berths.size(): continue
			var bp: Vector3 = _berths[bi][0]
			pos = Vector3(bp.x, pos.y, bp.z)
			yaw = float(_berths[bi][1]) + (PI if int(bd.get("flip", 0)) == 1 else 0.0)
		bt.transform = Transform3D(Basis(Vector3.UP, yaw), pos)
		if bool(bd.get("moor", true)):
			bt.moor = {"pos": pos, "yaw": yaw}
		boats.append(bt)

## the ground under a ramp and its car park (as the Forge does it): flat at the kit's levels, blended out over 8 m
func _grade(k: MarineKit) -> void:
	var data: Terrain3DData = main.terrain.data
	const SP := 5.0
	const BLEND := 8.0
	var want := {}
	for gr in k.grade:
		var s0: float = gr[0]; var s1: float = gr[1]; var hw: float = gr[2]
		var c0 := k.org + k.f * (s0 - BLEND); var c1 := k.org + k.f * (s1 + BLEND)
		var rr := hw + BLEND
		for gx in range(floori((minf(c0.x, c1.x) - rr) / SP), ceili((maxf(c0.x, c1.x) + rr) / SP) + 1):
			for gz in range(floori((minf(c0.z, c1.z) - rr) / SP), ceili((maxf(c0.z, c1.z) + rr) / SP) + 1):
				var p := Vector3(gx * SP, 0, gz * SP) - k.org
				var s := p.dot(k.f); var x := p.dot(k.r)
				var dist := Vector2(maxf(maxf(s0 - s, s - s1), 0.0), maxf(absf(x) - hw, 0.0)).length()
				if dist > BLEND: continue
				var w := 1.0 - smoothstep(0.0, 1.0, dist / BLEND)
				var t := clampf((s - s0) / maxf(s1 - s0, 0.01), 0.0, 1.0)
				var key := Vector2i(gx, gz)
				var cur: Array = want.get(key, [0.0, -1.0])
				if w > float(cur[1]): want[key] = [lerpf(float(gr[3]), float(gr[4]), t), w]
	for key in want:
		var p3 := Vector3(key.x * SP, 0, key.y * SP)
		var h0 := data.get_height(p3)
		if is_nan(h0): continue
		data.set_height(p3, lerpf(h0, float(want[key][0]), float(want[key][1])))
	data.update_maps(Terrain3DRegion.TYPE_HEIGHT)
