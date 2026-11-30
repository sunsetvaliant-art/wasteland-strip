extends Node
## 0.2.83 check: the Forge's building generator, road painter, bridge placer, delete, save and load, headless
func _ready() -> void:
	await get_tree().create_timer(9.0).timeout
	var main = get_tree().root.get_node_or_null("Main")
	var fw: ForgeWorld = main.forge.fw
	if OS.get_environment("FT_PHASE") == "ui":
		# the palette, open on a tab (FT_TAB), and the building tool's on-screen panel -> /tmp/shots/ui_*.png
		main.forge.toggle()
		await get_tree().create_timer(1.0).timeout
		main.forge._set_tool(4)
		await get_tree().create_timer(1.5).timeout
		get_viewport().get_texture().get_image().save_png("/tmp/shots/ui_tool.png")
		main.forge._set_palette(true)
		var tabs: TabContainer = main.forge.palette.get_node_or_null("Tabs") if main.forge.palette else null
		if tabs == null: tabs = main.forge.palette.find_children("*", "TabContainer", true, false)[0]
		var want := OS.get_environment("FT_TAB")
		for c in tabs.get_child_count():
			if tabs.get_child(c).name == want: tabs.current_tab = c
		await get_tree().create_timer(1.5).timeout
		get_viewport().get_texture().get_image().save_png("/tmp/shots/ui_palette.png")
		print("FT ui shots saved")
		get_tree().quit()
		return
	if OS.get_environment("FT_PHASE") == "shot":
		# a little street for the screenshots: the map's buildings and streets cleared round it, a road with kerbs,
		# houses along it (one, two and three storeys), a country road off it and a bridge
		var c0: Vector3 = Vector3(OS.get_environment("FT_X").to_float(), 0, OS.get_environment("FT_Z").to_float())
		var gg := func(x: float, z: float) -> Vector3: return Vector3(x, main.height_at(x, z), z)
		print("FT cleared ", fw.erase_map_buildings(c0, 160.0), " buildings ", fw.erase_map_streets(c0, 200.0), " streets")
		fw.r_lanes = 2; fw.r_gutter = 0
		for c in [gg.call(c0.x - 120, c0.z), gg.call(c0.x, c0.z + 6), gg.call(c0.x + 120, c0.z)]: fw.click(5, c)
		fw.enter(5)
		var kinds := [[0, 1], [3, 1], [5, 2], [5, 3], [1, 1], [4, 1]]
		for k in kinds.size():
			fw.b_kind = kinds[k][0]; fw.b_levels = kinds[k][1]; fw.b_beds = 4; fw.b_baths = 2
			var x: float = c0.x - 75 + k * 28.0
			var zf: float = c0.z - 12.0 + (6.0 if absf(x - c0.x) < 40.0 else 0.0) * (1.0 - absf(x - c0.x) / 40.0)
			for c in [gg.call(x - 6, zf), gg.call(x + 6, zf), gg.call(x + 6, zf - 12), gg.call(x - 6, zf - 12)]: fw.click(4, c)
		fw.r_lanes = 4; fw.r_gutter = 2
		for c in [gg.call(c0.x, c0.z + 12), gg.call(c0.x + 10, c0.z + 80), gg.call(c0.x + 40, c0.z + 160)]: fw.click(5, c)
		fw.enter(5)
		fw.click(6, gg.call(c0.x + 40, c0.z + 165)); fw.click(6, gg.call(c0.x + 60, c0.z + 225))
		fw.save_world()
		print("FT shot world saved")
		get_tree().quit()
		return
	if OS.get_environment("FT_PHASE") == "2":
		print("FT phase 2 loaded: lots ", fw.my_lots.size(), " roads ", fw.roads.size(), " bridges ", fw.bridges.size(), " removed lots ", fw.removed_lots.size(), " removed roads ", fw.removed_roads.size())
		DirAccess.remove_absolute(ProjectSettings.globalize_path(ForgeWorld.SAVE))
		get_tree().quit()
		return
	var P: Vector3 = main.player.global_position
	print("FT player at ", P)
	var o := P + Vector3(40, 0, 25)
	var g := func(x: float, z: float) -> Vector3: return Vector3(x, main.height_at(x, z), z)
	# a three-storey house, 5 bedrooms, 2 bathrooms
	fw.b_kind = 5; fw.b_levels = 3; fw.b_beds = 5; fw.b_baths = 2; fw.b_clad = 1; fw.b_colour = 4; fw.b_roof = 2; fw.b_base = 1
	var n0: int = main.buildings.lots.size()
	for c in [g.call(o.x - 6, o.z + 5), g.call(o.x + 6, o.z + 5), g.call(o.x + 6, o.z - 6), g.call(o.x - 6, o.z - 6)]:
		fw.click(4, c)
	var i: int = main.buildings.lots.size() - 1
	print("FT lots ", n0, " -> ", main.buildings.lots.size(), " lot ", main.buildings.lots[i])
	var p: Dictionary = main.buildings._plan(i)
	for f in p.floors:
		var t := []
		for r in f.rooms: t.append(r.type)
		print("FT floor y ", f.y, " ", t)
	print("FT built full: ", main.buildings.full.has(i), " levels ", p.get("levels"), " clad ", p.clad, " roof ", p.roof)
	# every kind builds
	for k in ForgeWorld.KINDS.size():
		fw.b_kind = k; fw.b_levels = 2
		var q := o + Vector3(-60 - k * 3.0, 0, 80 + k * 30.0)
		for c in [g.call(q.x - 7, q.z + 7), g.call(q.x + 7, q.z + 7), g.call(q.x + 7, q.z - 7), g.call(q.x - 7, q.z - 7)]:
			fw.click(4, c)
		var j: int = main.buildings.lots.size() - 1
		main.buildings._build_full(j)
		print("FT kind ", ForgeWorld.KINDS[k][0], " ok, floors ", main.buildings._plan(j).floors.size())
	# a road: 4 lanes, kerbs
	fw.r_lanes = 4; fw.r_gutter = 0
	for c in [g.call(o.x - 80, o.z + 40), g.call(o.x - 20, o.z + 60), g.call(o.x + 50, o.z + 50)]:
		fw.click(5, c)
	fw.enter(5)
	var mid: Vector3 = g.call(o.x - 20, o.z + 60)
	print("FT roads ", fw.roads.size(), " on_road at a node: ", main.roads.on_road(mid.x, mid.z), " kerb node: ", fw.roads[0].has("node"))
	# country road, 2 lanes, gravel shoulders
	fw.r_lanes = 2; fw.r_gutter = 3
	for c in [g.call(o.x + 50, o.z + 50), g.call(o.x + 120, o.z + 80)]: fw.click(5, c)
	fw.enter(5)
	# a bridge
	fw.br_lanes = 2
	fw.click(6, g.call(o.x + 120, o.z + 80)); fw.click(6, g.call(o.x + 170, o.z + 100))
	print("FT bridges ", fw.bridges.size(), " node ", fw.bridges[0].has("node"))
	# delete the house, a map building, a map road
	print("FT delete house: ", fw.delete_at(g.call(o.x, o.z)), " lot now ", main.buildings.lots[i][0])
	var near: Array = main.buildings.lots_near(P, 300.0)
	var mapi := -1
	for k in near:
		if not (k in fw.my_lots) and str(main.buildings.lots[k][0]) != "gone": mapi = k; break
	if mapi >= 0:
		var l: Array = main.buildings.lots[mapi]
		print("FT delete map lot ", mapi, ": ", fw.delete_at(Vector3(l[1], 0, l[2])), " removed ", fw.removed_lots)
	var rd_before: int = 0
	for t in main.roads.tiles: rd_before += (t.lines as Array).size()
	print("FT erase streets: ", fw.erase_map_streets(P, 400.0), "  erase buildings: ", fw.erase_map_buildings(P + Vector3(300, 0, 300), 120.0))
	# undo twice
	main.forge._undo(); main.forge._undo()
	fw.save_world()
	var txt := FileAccess.get_file_as_string(ForgeWorld.SAVE)
	print("FT saved bytes ", txt.length())
	print("FT phase 1 saved: lots ", fw.my_lots.size(), " roads ", fw.roads.size(), " bridges ", fw.bridges.size(), " removed lots ", fw.removed_lots.size(), " removed roads ", fw.removed_roads.size())
	await get_tree().create_timer(2.0).timeout
	print("FT done")
	get_tree().quit()
