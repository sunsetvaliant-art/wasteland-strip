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
	if OS.get_environment("FT_PHASE") == "marine":
		# 0.2.85: a ramp, a jetty and a pontoon on a river bank near (FT_X, FT_Z): finds deep water with ground 25-40 m
		# away, builds them, prints what came out and saves the world for the screenshots
		var c0: Vector3 = Vector3(OS.get_environment("FT_X").to_float(), 0, OS.get_environment("FT_Z").to_float())
		main.player.global_position = c0 + Vector3(0, 40, 0)
		main.collision_centre = c0
		await get_tree().create_timer(4.0).timeout
		var found := []
		var rng := RandomNumberGenerator.new(); rng.seed = 7
		for pass_i in 2:
			for i in 1600:
				var q := c0 + Vector3(rng.randf_range(-700, 700), 0, rng.randf_range(-700, 700))
				WaterLevel.at(q.x, q.z)
			await get_tree().physics_frame
			await get_tree().physics_frame
		for i in 4000:
			if found.size() >= 3: break
			var q := c0 + Vector3(rng.randf_range(-700, 700), 0, rng.randf_range(-700, 700))
			var w := WaterLevel.at(q.x, q.z)
			if main.height_at(q.x, q.z) > w - 2.0: continue
			var far := false
			for f in found: if Vector2(f[1].x - q.x, f[1].z - q.z).length() < 90.0: far = true
			if far: continue
			for k in 16:
				var dv := Vector3(cos(k * TAU / 16), 0, sin(k * TAU / 16))
				var lp := q - dv * 35.0
				if main.height_at(lp.x, lp.z) > w + 0.6 and main.height_at(lp.x - dv.x * 15, lp.z - dv.z * 15) > w + 0.6:
					found.append([Vector3(lp.x, main.height_at(lp.x, lp.z), lp.z), Vector3(q.x, main.height_at(q.x, q.z), q.z), w])
					break
		print("FT marine spots ", found.size())
		var kinds := [0, 1, 2]
		for j in found.size():
			var sp: Array = found[j]
			fw.m_kind = kinds[j]
			fw.m_thead = true; fw.m_rails = j == 1; fw.m_lanes = 2; fw.m_fingers = 4
			fw.click(7, sp[0]); fw.click(7, sp[1])
			print("FT marine ", MarineKit.KINDS[kinds[j]][0], " a ", sp[0], " b ", sp[1], " water ", sp[2], " built ", fw.marine.size())
		for e in fw.marine:
			var mi: MeshInstance3D = (e.node as Node).get_child(0)
			print("FT  ", e.kind, " surfaces ", mi.mesh.get_surface_count(), " verts ", (mi.mesh as ArrayMesh).surface_get_array_len(0), " node at ", (e.node as Node3D).global_position, " o ", e.o)
		print("FT delete: ", fw.delete_at(Vector3(fw.marine[0].b[0], 0, fw.marine[0].b[2])) if fw.marine.size() > 0 else "none", " left ", fw.marine.size())
		main.forge._undo()
		print("FT undo -> ", fw.marine.size())
		fw.save_world()
		# boats along the jetty and pontoon, a trailer with a tinny at the ramp: written as the Forge layout (not the
		# terrain) for the screenshots
		var objs := []
		var put := func(entry: Dictionary, p: Vector3, yaw: float) -> void:
			var n: Node3D = main.forge.spawn(entry, Transform3D(Basis(Vector3.UP, yaw), p))
			if n == null: print("FT spawn failed ", entry)
		if found.size() >= 3:
			var jb: Vector3 = found[1][1]; var ja: Vector3 = found[1][0]
			var fj := Vector3(jb.x - ja.x, 0, jb.z - ja.z).normalized(); var rj := Vector3.UP.cross(fj)
			var yj := atan2(fj.x, fj.z)
			var wl: float = found[1][2]
			put.call({"type": "boat", "key": "fishing", "name": "f"}, ja + fj * 22.0 + rj * 4.5 + Vector3(0, wl - ja.y + 0.3, 0), yj)
			put.call({"type": "boat", "key": "tinny", "name": "t"}, ja + fj * 14.0 - rj * 2.6 + Vector3(0, wl - ja.y + 0.3, 0), yj + 0.2)
			put.call({"type": "boat", "key": "yacht_l", "name": "y"}, ja + fj * 30.0 - rj * 6.0 + Vector3(0, wl - ja.y + 0.3, 0), yj + PI)
			var pb: Vector3 = found[2][1]; var pa: Vector3 = found[2][0]
			var fp := Vector3(pb.x - pa.x, 0, pb.z - pa.z).normalized(); var rp := Vector3.UP.cross(fp)
			var yp := atan2(fp.x, fp.z)
			var gl := 13.0
			for q in 2:
				var fs: float = gl + 5.0 + 7.0 * q + 3.5
				put.call({"type": "boat", "key": ["houseboat", "punt"][q], "name": "h"}, pa + fp * fs + rp * 6.0 + Vector3(0, wl - pa.y + 0.3, 0), yp + PI * 0.5)
			var ra: Vector3 = found[0][0]; var rb: Vector3 = found[0][1]
			var fr := Vector3(rb.x - ra.x, 0, rb.z - ra.z).normalized()
			put.call({"type": "trailer", "key": "small", "name": "tr"}, ra - fr * 14.0 + Vector3(0, 0.8, 0), atan2(fr.x, fr.z))
		await get_tree().create_timer(3.0).timeout
		for n in main.forge.objects:
			if not is_instance_valid(n) or not n.has_meta("forge"): continue
			var e: Dictionary = n.get_meta("forge").duplicate()
			var xf: Transform3D = n.global_transform
			e["xf"] = [xf.basis.x.x, xf.basis.x.y, xf.basis.x.z, xf.basis.y.x, xf.basis.y.y, xf.basis.y.z, xf.basis.z.x, xf.basis.z.y, xf.basis.z.z, xf.origin.x, xf.origin.y, xf.origin.z]
			objs.append(e)
			print("FT obj ", e.get("type"), " ", e.get("key"), " at ", xf.origin)
		var lf := FileAccess.open(main.forge.LAYOUT, FileAccess.WRITE)
		lf.store_string(JSON.stringify({"version": 1, "objects": objs}))
		lf.close()
		var spots := []
		for f in found: spots.append("%.0f,%.0f,%.0f,%.0f" % [f[0].x, f[0].z, f[1].x, f[1].z])
		print("FT spots ", ";".join(spots))
		get_tree().quit()
		return
	if OS.get_environment("FT_PHASE") == "plume":
		await get_tree().create_timer(8.0).timeout
		var C = main.camps
		print("FT plume sites ", C.sites.size(), " beacons ", C._bk.size())
		for k in C._bk:
			var b: Dictionary = C._bk[k]
			var pl: CPUParticles3D = b.plume
			print("FT plume ", k, " at ", pl.global_position, " emitting ", pl.emitting, " amount ", pl.amount, " vis ", pl.is_visible_in_tree(), " glow ", b.glow.visible)
		print("FT roadside ", main.road_wrecks.sites.size(), " blocks ", main.road_wrecks._blocks.size())
		get_tree().quit()
		return
	if OS.get_environment("FT_PHASE") == "cow":
		# 0.2.93: does the grazing head go down?
		var me: Vector3 = main.player.global_position + Vector3(40, 0, 0)
		var an := Animal.new(); an.setup(main, "cow"); main.add_child(an)
		an.global_position = Vector3(me.x, main.ground_at(me.x, me.z) + 0.3, me.z)
		for k in 6:
			for _i in 60: await get_tree().physics_frame
			var sk: Skeleton3D = an.model.find_children("*", "Skeleton3D", true, false)[0]
			var hb := -1
			for b in sk.get_bone_count():
				if sk.get_bone_name(b).begins_with("head"): hb = b
			var hp := sk.global_transform * sk.get_bone_global_pose(hb).origin
			print("FT cow t%d state %s amt %.2f head y above feet %.2f  pose rot %s" % [k, an.state, an.head.amount, hp.y - an.global_position.y, sk.get_bone_pose_rotation(an.head.bones[1])])
		get_tree().quit()
		return
	if OS.get_environment("FT_PHASE") == "bandit":
		# 0.2.90: a patrol spawned close; watch it drive; then stand in the open in its way and see if it notices
		var c0: Vector3 = Vector3(OS.get_environment("FT_X").to_float(), 0, OS.get_environment("FT_Z").to_float())
		main.player.global_position = c0 + Vector3(0, main.height_at(c0.x, c0.z) + 1.0, 0)
		await get_tree().create_timer(6.0).timeout
		var B: Bandits = main.bandits
		B._spawn_t = 9999.0
		await B._spawn(main.player.global_position, 60.0, 180.0)
		if B.patrols.is_empty():
			print("FT bandit: no spawn"); get_tree().quit(); return
		var pt = B.patrols[0]
		for k in 30:
			await get_tree().create_timer(1.0).timeout
			if not is_instance_valid(pt.car): break
			var e: Dictionary = B.edges[pt.edge]
			var ep: Array = B._edge_point(e, pt.fwd, pt.s)
			var off := Vector2(pt.car.global_position.x - ep[0].x, pt.car.global_position.z - ep[0].z).length()
			var sus := 0.0
			for n in pt.crew: if is_instance_valid(n): sus = maxf(sus, n.suspicion)
			var nb: int = (B.edges[pt.edge].b if pt.fwd else B.edges[pt.edge].a)
			var a3: Array = B._ahead(pt, 15.0)
			var lt: Vector3 = pt.car.to_local(a3[0])
			print("FT    edge %d fwd %s s %.0f/%.0f end-node degree %d  target local (%.1f, %.1f)  mount ammo %s" % [pt.edge, pt.fwd, pt.s, B._edge_len(B.edges[pt.edge]), (B.node_edges.get(nb, []) as Array).size(), lt.x, lt.z, str(pt.car.mount.gun.ammo) if pt.car.mount else "-"])
			print("FT bandit t%2d phys %s %s %5.1f km/h off-road-line %.1f m  state %s sus %.2f  dist %.0f  thr %.2f brk %.2f steer %.2f gear %d running %s" % [k, pt.phys, e.cls, pt.car.speed_kmh(), off, pt.state, sus, pt.car.global_position.distance_to(main.player.global_position), pt.car.ai_thr, pt.car.ai_brk, pt.car.ai_steer, pt.car.gear, pt.car.running])
			if k == 14:
				# out in the open, right beside the road ahead of it
				var ah: Array = B._ahead(pt, 40.0)
				main.player.global_position = (ah[0] as Vector3) + Vector3.UP.cross(ah[1]).normalized() * 6.0 + Vector3(0, 1.0, 0)
				main.player.crouching = false
		print("FT bandit mount ammo left: ", str(pt.car.mount.gun.ammo) if is_instance_valid(pt.car) and pt.car.mount else "-", "  player hp ", main.player.hp if "hp" in main.player else "?")
		print("FT bandit crew: ", pt.crew.map(func(n): return "%s seat %d state %s" % [n.model_key, n.ride_seat if n.ride_car else -1, n.state] if is_instance_valid(n) else "gone"))
		get_tree().quit()
		return
	if OS.get_environment("FT_PHASE") == "census":
		# what's drawn round (FT_X, FT_Z): every visible geometry instance within 1.5 km, by owner, with its surfaces
		var c0: Vector3 = Vector3(OS.get_environment("FT_X").to_float(), 0, OS.get_environment("FT_Z").to_float())
		main.player.global_position = c0 + Vector3(0, main.height_at(c0.x, c0.z) + 2, 0)
		await get_tree().create_timer(20.0).timeout
		var by := {}
		for gi in main.find_children("*", "GeometryInstance3D", true, false):
			if not (gi as GeometryInstance3D).is_visible_in_tree(): continue
			var g := gi as GeometryInstance3D
			var ab := g.get_aabb()
			var wc: Vector3 = g.global_transform * ab.get_center()
			var vr := g.visibility_range_end
			var dist := Vector2(wc.x - c0.x, wc.z - c0.z).length() - ab.size.length() * 0.5
			if dist > 1500.0 or (vr > 0.0 and dist > vr): continue
			var n: Node = g
			var path := []
			while n and n != main:
				path.push_front(n.name)
				n = n.get_parent()
			var key: String = str(path[0]) if path.size() > 0 else "?"
			if key.begins_with("@"): key = g.get_class()
			if key == "Buildings" and path.size() > 1:
				var sub := str(path[1])
				key = "Bld:" + ("full" if sub.begins_with("B") and sub.substr(1).is_valid_int() else sub.rstrip("0123456789").left(14))
				if dist > 400.0: key += ">400"
			var surf := 1
			if g is MeshInstance3D and (g as MeshInstance3D).mesh: surf = (g as MeshInstance3D).mesh.get_surface_count()
			elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh and (g as MultiMeshInstance3D).multimesh.mesh: surf = (g as MultiMeshInstance3D).multimesh.mesh.get_surface_count()
			if not by.has(key): by[key] = [0, 0, 0]
			by[key][0] += 1; by[key][1] += surf
			if g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: by[key][2] += surf
		var keys := by.keys()
		keys.sort_custom(func(a, b): return by[a][1] > by[b][1])
		for k in keys.slice(0, 20): print("FT census %-24s instances %5d surfaces %5d shadow-casting %5d" % [k, by[k][0], by[k][1], by[k][2]])
		get_tree().quit()
		return
	if OS.get_environment("FT_PHASE") == "town":
		# 0.2.88: the town brush: each style in its own zone east of (FT_X, FT_Z), the map's buildings cleared first
		var c0: Vector3 = Vector3(OS.get_environment("FT_X").to_float(), 0, OS.get_environment("FT_Z").to_float())
		var gg := func(x: float, z: float) -> Vector3: return Vector3(x, main.height_at(x, z), z)
		var styles := OS.get_environment("FT_STYLES").split(",", false) if OS.get_environment("FT_STYLES") != "" else PackedStringArray(["0", "1", "3"])
		var i := 0
		for st in styles:
			var o := c0 + Vector3(i * 700.0, 0, 0)
			print("FT cleared ", fw.erase_map_buildings(o, 420.0), " buildings ", fw.erase_map_streets(o, 420.0), " streets")
			var zone := [gg.call(o.x - 260, o.z - 180), gg.call(o.x + 250, o.z - 200), gg.call(o.x + 280, o.z + 170), gg.call(o.x - 240, o.z + 200)]
			var t0 := Time.get_ticks_msec()
			var r: Array = fw.town_fill(zone, int(st), 1.0)
			print("FT town style ", st, " ", ForgeWorld.TOWN_STYLES[int(st)][0], ": ", r[0], " streets, ", r[1], " buildings in ", Time.get_ticks_msec() - t0, " ms at ", o)
			i += 1
		var nlots := fw.my_lots.size()
		main.forge._undo()
		print("FT undo last town: lots ", nlots, " -> ", fw.my_lots.size())
		fw.save_world()
		get_tree().quit()
		return
	if OS.get_environment("FT_PHASE") == "flood":
		# 0.2.86: hold a 3 m flood at Murwillumbah; how deep it is round town, and a car parked in it
		var c0: Vector3 = Vector3(OS.get_environment("FT_X").to_float(), 0, OS.get_environment("FT_Z").to_float())
		main.player.global_position = c0 + Vector3(0, 30, 0)
		Floods.inst.set_hold(3.0)
		await get_tree().create_timer(2.0).timeout
		var wet := 0; var n := 0
		var low := Vector3.INF
		for i in 400:
			var q := c0 + Vector3(randf_range(-800, 800), 0, randf_range(-800, 800))
			var h: float = main.height_at(q.x, q.z)
			var w := WaterLevel.at(q.x, q.z)
			n += 1
			if w > h:
				wet += 1
				if w - h > 0.8 and w - h < 1.4 and low == Vector3.INF: low = Vector3(q.x, h, q.z)
		print("FT flood 3 m: %d of %d points round town under water, sheet at %.2f visible %s" % [wet, n, Floods.inst.sheet.global_position.y, Floods.inst.sheet.visible])
		if low != Vector3.INF:
			main.player.global_position = low + Vector3(0, 3, 4)
			main.collision_centre = low
			await get_tree().create_timer(1.5).timeout
			var car: Car = main.spawn_vehicle("vjwagon", low + Vector3(0, 1.5, 0), 0.0)
			await get_tree().create_timer(1.0).timeout
			main.player._try_get_in(car)
			await get_tree().create_timer(4.0).timeout
			print("FT car in %.2f m of water: wet_depth %.2f running %s (player swimming %s)" % [WaterLevel.at(low.x, low.z) - low.y, car.wet_depth, car.running, main.player.swimming])
			main.player._get_out()
			await get_tree().create_timer(3.0).timeout
			print("FT out of the car: swimming %s y-water %.2f" % [main.player.swimming, main.player.global_position.y - WaterLevel.at(main.player.global_position.x, main.player.global_position.z)])
			print("FT spot ", low)
		Floods.inst.set_hold(-1.0)
		await get_tree().create_timer(1.0).timeout
		print("FT natural again: level %.2f" % Floods.inst.level)
		get_tree().quit()
		return
	if OS.get_environment("FT_PHASE") == "2":
		print("FT phase 2 loaded: marine ", fw.marine.size(), " lots ", fw.my_lots.size(), " roads ", fw.roads.size(), " bridges ", fw.bridges.size(), " removed lots ", fw.removed_lots.size(), " removed roads ", fw.removed_roads.size())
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
