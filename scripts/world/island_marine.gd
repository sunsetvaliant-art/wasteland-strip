class_name IslandMarine
extends Node3D
## 0.2.106: the island's jetties, the port's marina pontoon and the boats at them, from marine.json (the generator
## sites them: a jetty off each coastal town out to the depth it wants, a road down to it). Built with the Forge's
## MarineKit (one mesh of four surfaces and one collision shape each). The boats are real ones you can take: tied up
## alongside, in the marina berths, out at anchor; each held to its spot by its lines until someone takes the helm.

var main: Node
var boats: Array = []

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
		var root := k.node(conc)
		root.name = "%s_%s" % [str(e.get("town", "")).replace(" ", ""), str(e.kind)]
		add_child(root)
		root.global_position = k.org
		for bl in k.blockers: Buildings.add_blocker(bl[0], bl[1], bl[2], bl[3], bl[4])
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
		bt.transform = Transform3D(Basis(Vector3.UP, yaw), pos)
		if bool(bd.get("moor", true)):
			bt.moor = {"pos": pos, "yaw": yaw}
		boats.append(bt)
