class_name ForgeWorld
extends Node3D
## 0.2.83: drawing the world in the Forge.
##   5 Building  click the four corners of the footprint on the ground (the first two are the front, facing the road),
##               and it's built from what's set in the Builder tab: kind, storeys, bedrooms, bathrooms, cladding,
##               colour, roof, verandah, what it stands on. Backspace takes the last corner back.
##   6 Road      click node to node along the road, Enter lays it (lanes, kerb and gutter, surface from the Builder
##               tab), Backspace takes the last node back. Clicking near the end of a road you drew carries it on.
##   7 Bridge    click one end and then the other: a bridge from the bridge kit (deck, barriers, girders, piers, wing
##               walls, the ground shaped to meet it) between them.
##   3 Delete    also takes away buildings, roads and bridges: your own, and the map's own (remembered, so they stay
##               gone; "Bring the map's back" in the Builder tab undoes that).
## Everything here is saved with Ctrl+S to user://forge/world.json and laid down again every time the game starts.

const SAVE := "user://forge/world.json"
## kind list for the generator: [label, BuildGen kind, sub, house?]
const KINDS := [
	["House: Queenslander (high-set)", "qlder", "", true],
	["House: fibro cottage", "cottage", "", true],
	["House: beach shack", "cottage", "shack", true],
	["House: brick", "brick", "", true],
	["House: new estate brick", "brick", "estate:0", true],
	["House: two-storey", "two_storey", "", true],
	["Units: 1970s walk-up", "two_storey", "units70", true],
	["Shed (garden / farm)", "shed", "", false],
	["Machinery shed (open front)", "machine_shed", "", false],
	["Dairy", "dairy", "", false],
	["Workshop", "workshop", "", false],
	["Warehouse", "warehouse", "", false],
	["Shop (main street)", "shop", "", false],
	["Apartment tower", "tower", "", false],
	["Pub", "pub", "", false], ["School", "school", "", false], ["Church", "church", "", false],
	["Hospital", "hospital", "", false], ["Police station", "police", "", false], ["Fire station", "fire", "", false],
	["Post office", "post", "", false], ["Motel", "motel", "", false], ["Club / hall", "club", "", false],
]
const CLADS := [["(the kind's own)", ""], ["Weatherboard", "weatherboard"], ["Fibro", "fibro"], ["Brick", "brick"], ["Rendered", "plaster"], ["Corrugated iron", "tin"]]
const COLOURS := ["", "cream", "white", "green", "blue", "yellow", "pink", "teal", "pale_blue", "sage", "grey", "tan", "terracotta", "heritage", "brick_tan", "brick_dark", "charcoal"]
const ROOFS := [["(the kind's own)", ""], ["Hipped", "hip"], ["Gable", "gable"], ["Skillion", "skillion"]]
const ROOF_MATS := [["(the kind's own)", ""], ["Corrugated iron", "tin"], ["Rusty iron", "tin_rust"], ["Tiles", "roof_tile"]]
const BASES := [["(the kind's own)", ""], ["Slab on the ground", "slab"], ["Low stumps", "low"], ["High-set (room under)", "high"]]
const GUTTERS := [["Barrier kerb and gutter", "kerb"], ["Roll-top kerb (estates)", "rolltop"], ["Kerb and paved footpath (main street)", "footpath"],
	["Gravel shoulders (country road)", "rural"], ["None", "none"]]
const SURFACES := [["Bitumen", "seal"], ["Gravel", "gravel"], ["Dirt track", "dirt"]]
const LANE_W := 3.3

var forge                      # the Forge
var main
# what the Builder tab has set
var b_kind := 0
var b_levels := 1
var b_beds := 3
var b_baths := 1
var b_clad := 0
var b_colour := 0
var b_roof := 0
var b_roof_mat := 0
var b_base := 0
var b_verandah := 1            # 0 none, 1 the kind's own, 2 yes
var b_sign := ""
var b_seed := 1
var r_lanes := 2
var r_gutter := 0
var r_surface := 0
var r_grade := true
var br_lanes := 2
var br_rise := 0.0
var erase_r := 150.0
# what's been made
var my_lots: Array = []        # lot indices in Buildings
var removed_lots: Array = []   # map lots taken away
var roads: Array = []          # [{nodes: [[x, z]], lanes, gutter, surface, piece, piece2, key, node}]
var bridges: Array = []        # [{a: [x,y,z], b: [x,y,z], lanes, rise, node, piece}]
var removed_roads: Array = []  # [[tile x, tile z, x0, z0, x1, z1, points]] map road pieces taken away
var wiped_all := false         # 0.2.84: every one of the map's buildings taken away
var streets_wiped := false     # 0.2.84: every local street (and the town kerbs and footpaths) taken away
const LAYOUTS := "user://forge/layouts"
# tools in progress
var corners: Array = []        # Vector3
var nodes: Array = []          # Vector3
var bpts: Array = []           # Vector3
var last_lot := -1
var lines_mesh: ImmediateMesh
var lines: MeshInstance3D
var _steel: StandardMaterial3D
var _lots_ver := ""
var panel: PanelContainer      # 0.2.84: what's set, on screen while a build tool is in hand
var panel_lbl: Label
var ctl := {}                  # the Builder tab's controls, to keep them in step with [ ] changes

func setup(f) -> void:
	forge = f
	main = f.main
	lines_mesh = ImmediateMesh.new()
	lines = MeshInstance3D.new()
	lines.mesh = lines_mesh
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.no_depth_test = true
	m.render_priority = 10
	lines.material_override = m
	lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(lines)
	_steel = StandardMaterial3D.new()
	_steel.albedo_color = Color(0.62, 0.64, 0.66); _steel.metallic = 0.7; _steel.roughness = 0.45
	_steel.cull_mode = BaseMaterial3D.CULL_DISABLED
	b_seed = randi() % 100000
	load_world()

# ------------------------------------------------------------------ per frame: the guide lines
func draw(tool: int, aim: Vector3, have_aim: bool) -> void:
	lines_mesh.clear_surfaces()
	_panel(tool)
	if not forge.active: return
	var pts: Array = []
	var col := Color(1.0, 0.85, 0.2)
	var closed := false
	match tool:
		4:
			pts = corners.duplicate()
			if have_aim and corners.size() < 4: pts.append(aim)
			closed = pts.size() >= 3
			col = Color(1.0, 0.85, 0.2)
			if corners.size() >= 2 or (corners.size() == 1 and have_aim):
				# the front edge in red
				var a: Vector3 = pts[0]; var b: Vector3 = pts[1]
				_seg(a, b, Color(1, 0.3, 0.2), 0.45)
			if pts.size() >= 3:
				var fit := _fit(pts if pts.size() == 4 else pts + [pts[0] + pts[2] - pts[1]])
				if not fit.is_empty():
					var hw: float = fit.w * 0.5; var hd: float = fit.d * 0.5
					var bs := Basis(Vector3.UP, float(fit.yaw))
					var c: Vector3 = fit.c
					var q := [c + bs * Vector3(-hw, 0, hd), c + bs * Vector3(hw, 0, hd), c + bs * Vector3(hw, 0, -hd), c + bs * Vector3(-hw, 0, -hd)]
					for i in 4: _seg(q[i], q[(i + 1) % 4], Color(0.3, 1.0, 0.5), 0.6)
		5:
			pts = nodes.duplicate()
			if have_aim: pts.append(aim)
			col = Color(0.4, 0.8, 1.0)
			if pts.size() >= 2:
				var hs := _road_hs()
				var sm := _smooth_line(pts)
				for i in sm.size() - 1:
					var a: Vector3 = sm[i]; var b: Vector3 = sm[i + 1]
					var t := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
					var n := Vector3(t.z, 0, -t.x)
					_seg(a + n * hs, b + n * hs, Color(0.4, 0.8, 1.0, 0.8), 0.3)
					_seg(a - n * hs, b - n * hs, Color(0.4, 0.8, 1.0, 0.8), 0.3)
		6:
			pts = bpts.duplicate()
			if have_aim and bpts.size() < 2: pts.append(aim)
			col = Color(1.0, 0.5, 0.9)
	for i in pts.size():
		var p: Vector3 = pts[i]
		_seg(p, p + Vector3(0, 4, 0), col, 0.0)
		if i > 0: _seg(pts[i - 1], p, col, 0.25)
	if closed and pts.size() == 4: _seg(pts[3], pts[0], col, 0.25)

## The panel on the right while building: what the next click will make
func _panel(tool: int) -> void:
	if panel == null:
		if forge.ui == null: return
		panel = PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.05, 0.07, 0.09, 0.78)
		sb.set_corner_radius_all(6)
		sb.content_margin_left = 14; sb.content_margin_right = 14; sb.content_margin_top = 10; sb.content_margin_bottom = 10
		panel.add_theme_stylebox_override("panel", sb)
		panel.position = Vector2(-380, 130)
		panel.custom_minimum_size = Vector2(360, 0)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel_lbl = Label.new()
		panel_lbl.add_theme_font_size_override("font_size", 17)
		panel.add_child(panel_lbl)
		forge.ui.add_child(panel)
	var show: bool = forge.active and tool >= 4 and not forge.palette_open
	panel.visible = show
	if not show: return
	panel.position = Vector2(forge.get_viewport().get_visible_rect().size.x - 380.0, 130.0)
	var t := ""
	match tool:
		4:
			var k: Array = KINDS[b_kind]
			t = "BUILDING   (Tab: all the options)\n%s   [ ] change kind\n" % k[0]
			if k[3]: t += "Storeys %d  ·  Bedrooms %d  ·  Bathrooms %d   Shift+[ ] storeys\n" % [b_levels, b_beds, b_baths]
			elif k[1] in ["shop", "tower"]: t += "Storeys %d   Shift+[ ] storeys\n" % b_levels
			t += "Walls: %s  ·  Colour: %s\n" % [CLADS[b_clad][0], COLOURS[b_colour].replace("_", " ") if COLOURS[b_colour] != "" else "(the kind's own)"]
			t += "Roof: %s  ·  %s\n" % [ROOFS[b_roof][0], ROOF_MATS[b_roof_mat][0]]
			if k[3]: t += "Stands on: %s  ·  Verandah: %s\n" % [BASES[b_base][0], ["none", "(the kind's own)", "yes"][b_verandah]]
			t += "Corner %d of 4  (the first two are the front)" % (corners.size() + 1)
		5:
			t = "ROAD   (Tab: all the options)\n%d lanes   [ ] lanes\n%s   Shift+[ ] kerb\n%s\n%d nodes  ·  Enter lays it" % [r_lanes, GUTTERS[r_gutter][0], SURFACES[r_surface][0], nodes.size()]
		6:
			t = "BRIDGE   (Tab: all the options)\n%d lanes   [ ] lanes\nHump %.1f m   Shift+[ ] hump\n%s" % [br_lanes, br_rise, "click the first end" if bpts.is_empty() else "click the other end"]
	if panel_lbl.text != t: panel_lbl.text = t

## [ and ] (Shift for the second setting) while a build tool is in hand
func quick(tool: int, d: int, shift: bool) -> void:
	match tool:
		4:
			if shift:
				b_levels = clampi(b_levels + d, 1, 14)
				_ctl_set("levels", b_levels)
			else:
				b_kind = posmod(b_kind + d, KINDS.size())
				_ctl_set("kind", b_kind)
		5:
			if shift:
				r_gutter = posmod(r_gutter + d, GUTTERS.size())
				_ctl_set("gutter", r_gutter)
			else:
				r_lanes = clampi(r_lanes + d, 1, 6)
				_ctl_set("lanes", r_lanes)
		6:
			if shift:
				br_rise = clampf(br_rise + d * 0.5, 0.0, 8.0)
				_ctl_set("rise", br_rise)
			else:
				br_lanes = clampi(br_lanes + d, 1, 4)
				_ctl_set("blanes", br_lanes)

func _ctl_set(key: String, v) -> void:
	var c = ctl.get(key)
	if c == null or not is_instance_valid(c): return
	if c is OptionButton: (c as OptionButton).selected = int(v)
	elif c is SpinBox: (c as SpinBox).set_value_no_signal(float(v))

func _seg(a: Vector3, b: Vector3, c: Color, lift: float) -> void:
	lines_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	lines_mesh.surface_set_color(c)
	lines_mesh.surface_add_vertex(a + Vector3(0, lift, 0))
	lines_mesh.surface_set_color(c)
	lines_mesh.surface_add_vertex(b + Vector3(0, lift, 0))
	lines_mesh.surface_end()

func hud_text(tool: int) -> String:
	match tool:
		4: return "%s  ·  corner %d of 4  ·  first two corners are the front  ·  Backspace takes one back" % [KINDS[b_kind][0], corners.size() + 1]
		5: return "%d lanes, %s, %s  ·  %d nodes  ·  Enter lays it  ·  Backspace takes one back" % [r_lanes, GUTTERS[r_gutter][0].to_lower(), SURFACES[r_surface][0].to_lower(), nodes.size()]
		6: return "bridge, %d lanes  ·  %s" % [br_lanes, "click the first end" if bpts.is_empty() else "click the other end"]
	return ""

# ------------------------------------------------------------------ input from the Forge
func click(tool: int, at: Vector3) -> void:
	match tool:
		4:
			corners.append(at)
			if corners.size() == 4:
				_place_building(corners.duplicate())
				corners.clear()
		5:
			if nodes.is_empty():
				var snap := _road_end_near(at, 10.0)
				if snap != Vector3.INF: at = snap
			nodes.append(at)
		6:
			bpts.append(at)
			if bpts.size() == 2:
				_place_bridge(bpts[0], bpts[1])
				bpts.clear()

func back(tool: int) -> void:
	match tool:
		4: if not corners.is_empty(): corners.pop_back()
		5: if not nodes.is_empty(): nodes.pop_back()
		6: if not bpts.is_empty(): bpts.pop_back()

func enter(tool: int) -> void:
	if tool == 5 and nodes.size() >= 2:
		_place_road(nodes.duplicate())
		nodes.clear()

func cancel() -> void:
	corners.clear(); nodes.clear(); bpts.clear()

# ------------------------------------------------------------------ buildings
## The rectangle for four clicked corners: across the front edge (0 -> 1), deep away from it, centred on them all
func _fit(pts: Array) -> Dictionary:
	if pts.size() < 4: return {}
	var a: Vector3 = pts[0]; var b: Vector3 = pts[1]
	var ex := Vector2(b.x - a.x, b.z - a.z)
	if ex.length() < 0.5: return {}
	ex = ex.normalized()
	var ez := Vector2(-ex.y, ex.x)
	var mid := Vector2((a.x + b.x) * 0.5, (a.z + b.z) * 0.5)
	var cen := Vector2.ZERO
	for p: Vector3 in pts: cen += Vector2(p.x, p.z) / 4.0
	if (mid - cen).dot(ez) < 0.0: ez = -ez          # local +z points out through the front
	var x0 := INF; var x1 := -INF; var z0 := INF; var z1 := -INF
	for p: Vector3 in pts:
		var v := Vector2(p.x, p.z)
		x0 = minf(x0, v.dot(ex)); x1 = maxf(x1, v.dot(ex))
		z0 = minf(z0, v.dot(ez)); z1 = maxf(z1, v.dot(ez))
	var w := x1 - x0; var d := z1 - z0
	var c2 := ex * (x0 + x1) * 0.5 + ez * (z0 + z1) * 0.5
	var yaw := atan2(ez.x, ez.y)
	var y := 0.0
	for p: Vector3 in pts: y += p.y / 4.0
	return {"c": Vector3(c2.x, y, c2.y), "w": w, "d": d, "yaw": yaw}

func _opts() -> Dictionary:
	var o := {}
	var k: Array = KINDS[b_kind]
	if k[3]:
		o["levels"] = b_levels
		o["beds"] = b_beds
		o["baths"] = b_baths
		if BASES[b_base][1] != "": o["base"] = BASES[b_base][1]
		if b_verandah != 1: o["verandah"] = b_verandah == 2
	if CLADS[b_clad][1] != "": o["clad"] = CLADS[b_clad][1]
	if COLOURS[b_colour] != "": o["colour"] = COLOURS[b_colour]
	if ROOFS[b_roof][1] != "": o["roof"] = ROOFS[b_roof][1]
	if ROOF_MATS[b_roof_mat][1] != "": o["roof_mat"] = ROOF_MATS[b_roof_mat][1]
	return o

func _sub() -> String:
	var k: Array = KINDS[b_kind]
	var kind: String = k[1]
	var sign := b_sign.strip_edges().to_upper()
	match kind:
		"shop": return "%s/%d" % [ShopGen.SUBS[b_seed % ShopGen.SUBS.size()], clampi(b_levels, 1, 2)]
		"tower": return str(clampi(maxi(b_levels, 5), 5, 14))
		"workshop": return ("mech:" + sign) if sign != "" else ""
		"warehouse": return ("parts:" + sign) if sign != "" else ""
		"pub", "school", "church", "hospital", "police", "fire", "post", "motel", "club": return sign
	return str(k[2])

func _place_building(pts: Array) -> void:
	var b = main.buildings
	if b == null:
		forge._toast("No buildings on this map")
		return
	var fit := _fit(pts)
	if fit.is_empty():
		forge._toast("Those corners are too close together")
		return
	var kind: String = KINDS[b_kind][1]
	var mins := {"tower": Vector2(16, 12), "shop": Vector2(5, 10), "mall": Vector2(40, 40)}
	var mn: Vector2 = mins.get(kind, Vector2(5.5, 6.0))
	var w: float = maxf(float(fit.w), mn.x)
	var d: float = maxf(float(fit.d), mn.y)
	if w > 90.0 or d > 90.0:
		forge._toast("Too big (%.0f x %.0f m): keep it under 90 m a side" % [w, d])
		return
	var c: Vector3 = fit.c
	var l := [kind, snappedf(c.x, 0.01), snappedf(c.z, 0.01), snappedf(float(fit.yaw), 0.0001), snappedf(w, 0.01), snappedf(d, 0.01), b_seed, _sub(), _opts()]
	var i: int = b.add_lot(l)
	my_lots.append(i)
	last_lot = i
	b_seed = randi() % 100000
	main.veg.refresh_area(c, maxf(w, d) + 12.0)
	forge.undo.append({"op": "world", "fn": func(): _remove_my_lot(i)})
	forge._toast("Built: %s, %.1f x %.1f m" % [KINDS[b_kind][0], w, d])

## Builds the last one again with what's set now (and a fresh roll of the dice for what isn't set)
func redo_last() -> void:
	if last_lot < 0 or not (last_lot in my_lots):
		forge._toast("Nothing built yet to change")
		return
	var b = main.buildings
	var old: Array = b.lots[last_lot]
	var l := [KINDS[b_kind][1], old[1], old[2], old[3], old[4], old[5], b_seed, _sub(), _opts()]
	_remove_my_lot(last_lot)
	var i: int = b.add_lot(l)
	my_lots.append(i)
	last_lot = i
	b_seed = randi() % 100000
	forge._toast("Rebuilt as " + KINDS[b_kind][0])

func _remove_my_lot(i: int) -> void:
	if main.buildings == null: return
	main.buildings.remove_lot(i)
	my_lots.erase(i)
	if last_lot == i: last_lot = -1

func erase_map_buildings(at: Vector3, r: float) -> int:
	var b = main.buildings
	if b == null: return 0
	var n := 0
	for i in b.lots_near(at, r):
		if i in my_lots or str(b.lots[i][0]) == "gone": continue
		b.remove_lot(i)
		removed_lots.append(i)
		n += 1
	main.veg.refresh_area(at, r)
	return n

## Local streets (narrow sealed and unsealed roads) within r: the highways and main roads stay
func erase_map_streets(at: Vector3, r: float) -> int:
	var rd = main.roads
	if rd == null: return 0
	var n := 0
	for e in rd.pieces_near(at, r):
		var pc: Dictionary = e[1]
		if pc.has("forge") or float(pc.hs) > 3.4: continue
		var pts: PackedFloat32Array = pc.pts
		# the whole piece must be inside the circle (a street that runs on out of it stays)
		var inside := true
		for k in range(0, pts.size(), 5):
			if Vector2(pts[k] - at.x, pts[k + 1] - at.z).length() > r + 20.0: inside = false; break
		if not inside: continue
		rd.remove_piece(e[0], pc)
		removed_roads.append(_road_sig(e[0], pc))
		n += 1
	return n

func restore_map() -> void:
	removed_lots.clear()
	removed_roads.clear()
	save_world()
	forge._toast("The map's own buildings and roads come back next time the game starts")

# ------------------------------------------------------------------ roads
func _road_hs() -> float:
	return maxf(2.0, r_lanes * LANE_W * 0.5) if SURFACES[r_surface][1] == "seal" else maxf(1.8, r_lanes * 1.6)

## A smooth line through the nodes (Catmull-Rom), a point every 3 m, each on the ground
func _smooth_line(pts: Array) -> Array:
	var out := []
	var n := pts.size()
	if n < 2: return pts.duplicate()
	for i in n - 1:
		var p0: Vector3 = pts[maxi(i - 1, 0)]; var p1: Vector3 = pts[i]; var p2: Vector3 = pts[i + 1]; var p3: Vector3 = pts[mini(i + 2, n - 1)]
		var L := Vector2(p2.x - p1.x, p2.z - p1.z).length()
		var steps := maxi(1, ceili(L / 3.0))
		for s in steps:
			var t := float(s) / steps
			var t2 := t * t; var t3 := t2 * t
			var q := 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)
			out.append(Vector3(q.x, main.height_at(q.x, q.z), q.z))
	var e: Vector3 = pts[n - 1]
	out.append(Vector3(e.x, main.height_at(e.x, e.z), e.z))
	return out

func _road_end_near(p: Vector3, r: float) -> Vector3:
	var best := Vector3.INF
	var bd := r
	for rd in roads:
		for k in [0, (rd.nodes as Array).size() - 1]:
			var q: Array = rd.nodes[k]
			var d := Vector2(q[0] - p.x, q[1] - p.z).length()
			if d < bd:
				bd = d
				best = Vector3(q[0], main.height_at(q[0], q[1]), q[1])
	return best

func _place_road(pts: Array) -> void:
	var e := {"nodes": [], "lanes": r_lanes, "gutter": GUTTERS[r_gutter][1], "surface": SURFACES[r_surface][1], "grade": r_grade}
	for p: Vector3 in pts: e.nodes.append([snappedf(p.x, 0.01), snappedf(p.z, 0.01)])
	_lay_road(e, true)
	roads.append(e)
	forge.undo.append({"op": "world", "fn": func(): _remove_road(e)})
	forge._toast("Road laid: %d lanes, %.0f m" % [int(e.lanes), _road_len(e)])

func _road_len(e: Dictionary) -> float:
	var L := 0.0
	for i in (e.nodes as Array).size() - 1:
		L += Vector2(e.nodes[i + 1][0] - e.nodes[i][0], e.nodes[i + 1][1] - e.nodes[i][1]).length()
	return L

## The road itself: painted into the ground like the map's roads (a gravel piece under it for country shoulders),
## kerbs as real geometry you can hit, and the ground graded across it when it's first laid
func _lay_road(e: Dictionary, first: bool) -> void:
	var pts3 := []
	for q in e.nodes: pts3.append(Vector3(q[0], main.height_at(q[0], q[1]), q[1]))
	var lanes := int(e.lanes)
	var surface := str(e.surface)
	var sealed := surface == "seal"
	var hs := maxf(2.0, lanes * LANE_W * 0.5) if sealed else maxf(1.8, lanes * 1.6)
	if first and bool(e.get("grade", true)):
		_grade(pts3, hs + (2.2 if str(e.gutter) == "footpath" else 1.2))
	var sm := _smooth_line(pts3)
	var L := 0.0
	var acc := []
	for i in sm.size():
		if i > 0: L += Vector2(sm[i].x - sm[i - 1].x, sm[i].z - sm[i - 1].z).length()
		acc.append(L)
	var pf := PackedFloat32Array()
	for i in sm.size():
		pf.append_array(PackedFloat32Array([sm[i].x, sm[i].z, acc[i], minf(acc[i], L - acc[i]), 0.0]))
	var mark := 0.0
	if sealed:
		if lanes == 2: mark = 0.25
		elif lanes >= 3: mark = 0.6 + lanes * 0.04
	var surf := 0.0 if sealed else 0.5
	var wild := 0.4 if sealed else 0.7
	var rd = main.roads
	if rd == null: return
	if str(e.gutter) == "rural" and sealed:
		var pc2 := {"hs": hs + 1.1, "surf": 0.5, "mark": 0.0, "wild": 0.6, "pts": pf, "forge": true}
		e["key2"] = rd.add_piece(pc2)
		e["piece2"] = pc2
	var pc := {"hs": hs, "surf": surf, "mark": mark, "wild": wild, "pts": pf, "forge": true}
	e["key"] = rd.add_piece(pc)
	e["piece"] = pc
	var g := str(e.gutter)
	if sealed and g in ["kerb", "rolltop", "footpath"]:
		e["node"] = _kerbs(sm, hs, g)

func _remove_road(e: Dictionary) -> void:
	var rd = main.roads
	if rd:
		if e.has("piece"): rd.remove_piece(e.key, e.piece)
		if e.has("piece2"): rd.remove_piece(e.key2, e.piece2)
	if e.has("node") and is_instance_valid(e.node): (e.node as Node).queue_free()
	roads.erase(e)

## The ground under the road: the centreline's own heights, smoothed along the road, flat across it out to hw, and
## blended back into the land over the next 8 m
func _grade(pts3: Array, hw: float) -> void:
	var data: Terrain3DData = main.terrain.data
	var sm := _smooth_line(pts3)
	var n := sm.size()
	if n < 2: return
	var hy := PackedFloat32Array()
	for p: Vector3 in sm: hy.append(p.y)
	for _pass in 3:
		var h2 := hy.duplicate()
		for i in range(1, n - 1):
			var k := mini(5, mini(i, n - 1 - i))
			var s := 0.0
			for j in range(i - k, i + k + 1): s += hy[j]
			h2[i] = s / (2 * k + 1)
		hy = h2
	const SP := 5.0
	const BLEND := 8.0
	var want := {}     # Vector2i -> [height, weight]
	for i in n - 1:
		var a := Vector2(sm[i].x, sm[i].z); var b := Vector2(sm[i + 1].x, sm[i + 1].z)
		var r := hw + BLEND
		for gx in range(floori((minf(a.x, b.x) - r) / SP), ceili((maxf(a.x, b.x) + r) / SP) + 1):
			for gz in range(floori((minf(a.y, b.y) - r) / SP), ceili((maxf(a.y, b.y) + r) / SP) + 1):
				var p := Vector2(gx * SP, gz * SP)
				var ab := b - a
				var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
				var dist := p.distance_to(a + ab * t)
				if dist > r: continue
				var w := 1.0 if dist <= hw else 1.0 - smoothstep(0.0, 1.0, (dist - hw) / BLEND)
				var tgt := lerpf(hy[i], hy[i + 1], t) - 0.05
				var key := Vector2i(gx, gz)
				var cur: Array = want.get(key, [0.0, -1.0])
				if w > float(cur[1]): want[key] = [tgt, w]
	for key in want:
		var p3 := Vector3(key.x * SP, 0, key.y * SP)
		var h0 := data.get_height(p3)
		if is_nan(h0): continue
		data.set_height(p3, lerpf(h0, float(want[key][0]), float(want[key][1])))
	data.update_maps(Terrain3DRegion.TYPE_HEIGHT)
	main.terrain.collision.update()
	var c: Vector3 = sm[n / 2]
	main.veg.refresh_area(c, Vector2(sm[0].x - sm[n - 1].x, sm[0].z - sm[n - 1].z).length() * 0.5 + hw + 20.0)
	forge.terrain_dirty = true

## Kerb and gutter both sides as real geometry (Streets' profiles: barrier, roll-top, or up onto a paved footpath)
func _kerbs(sm: Array, hs: float, kind: String) -> Node3D:
	var prof: Array = Streets.PH[1] if kind == "kerb" else (Streets.PH[2] if kind == "rolltop" else Streets.PH[0])
	var sta: Array = Streets.STA.duplicate()
	var ph: Array = prof.duplicate()
	if kind == "footpath":
		sta.append_array([2.8, 2.85]); ph.append_array([0.155, -0.1])
	var org: Vector3 = sm[sm.size() / 2]
	org.y = 0.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()
	var n := sm.size()
	for side: float in [1.0, -1.0]:
		var rows := []
		for i in n:
			var a: Vector3 = sm[maxi(i - 1, 0)]; var b: Vector3 = sm[mini(i + 1, n - 1)]
			var t := Vector2(b.x - a.x, b.z - a.z).normalized()
			var nn := Vector2(t.y, -t.x) * side
			var kp := Vector2(sm[i].x, sm[i].z) + nn * hs
			var h0: float = main.height_at(kp.x, kp.y)
			var row := PackedVector3Array()
			for s in sta.size():
				var p := kp + nn * float(sta[s])
				var hg := h0 if (float(sta[s]) <= 0.2 or kind == "footpath") else float(main.height_at(p.x, p.y))
				row.append(Vector3(p.x - org.x, hg + 0.02 + float(ph[s]), p.y - org.z))
			rows.append(row)
		for i in n - 1:
			var r0: PackedVector3Array = rows[i]; var r1: PackedVector3Array = rows[i + 1]
			for s in sta.size() - 1:
				var q: Array[Vector3] = [r0[s], r1[s], r1[s + 1], r0[s + 1]]
				var nrm := (q[1] - q[0]).cross(q[3] - q[0])
				if nrm.length_squared() < 1e-10: nrm = (q[2] - q[1]).cross(q[3] - q[2])
				nrm = nrm.normalized()
				var order := [q[0], q[2], q[1], q[0], q[3], q[2]]
				if nrm.y < -0.05:
					nrm = -nrm
				if side < 0.0: order = [q[0], q[1], q[2], q[0], q[2], q[3]]
				for v in order:
					st.set_normal(nrm); st.add_vertex(v); faces.append(v)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = main.roads.conc_mat
	mi.visibility_range_end = 450.0
	var root := Node3D.new()
	root.name = "ForgeKerb"
	root.add_child(mi)
	var sb := StaticBody3D.new()
	sb.add_to_group("road")
	var cs := CollisionShape3D.new()
	var cps := ConcavePolygonShape3D.new()
	cps.backface_collision = true
	cps.set_faces(faces)
	cs.shape = cps
	sb.add_child(cs)
	root.add_child(sb)
	add_child(root)
	root.global_position = org
	return root

# ------------------------------------------------------------------ bridges
func _place_bridge(a: Vector3, b: Vector3) -> void:
	if Vector2(b.x - a.x, b.z - a.z).length() < 8.0:
		forge._toast("A bridge needs its ends at least 8 m apart")
		return
	# an end clicked low (in the water, down a bank) comes up so the deck climbs no steeper than 6 %
	var L := Vector2(b.x - a.x, b.z - a.z).length()
	var ya := maxf(a.y, b.y - 0.06 * L); var yb := maxf(b.y, a.y - 0.06 * L)
	ya = maxf(ya, 1.0); yb = maxf(yb, 1.0)
	var e := {"a": [a.x, ya, a.z], "b": [b.x, yb, b.z], "lanes": br_lanes, "rise": br_rise}
	_lay_bridge(e, true)
	bridges.append(e)
	forge.undo.append({"op": "world", "fn": func(): _remove_bridge(e)})
	forge._toast("Bridge: %.0f m, %d lanes" % [Vector2(b.x - a.x, b.z - a.z).length(), br_lanes])

func _lay_bridge(e: Dictionary, first: bool) -> void:
	var a := Vector3(e.a[0], e.a[1], e.a[2]); var b := Vector3(e.b[0], e.b[1], e.b[2])
	var hw := maxf(2.0, int(e.lanes) * LANE_W * 0.5)
	var br := BridgeKit.make(a + Vector3(0, 0.15, 0), b + Vector3(0, 0.15, 0), hw, float(e.get("rise", 0.0)), 0.25 if int(e.lanes) == 2 else 0.0)
	var data: Terrain3DData = main.terrain.data
	if first:
		if BridgeKit.conform(data, [br]) > 0:
			data.update_maps(Terrain3DRegion.TYPE_HEIGHT)
			main.terrain.collision.update()
			forge.terrain_dirty = true
	var P: PackedVector3Array = br.P
	var org := P[P.size() / 2]
	org.y = 0.0
	var am := BridgeKit.one_mesh(br, data, [main.roads.road_mat, main.roads.conc_mat, _steel], org)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.visibility_range_end = Roads.DRAW
	var root := Node3D.new()
	root.name = "ForgeBridge"
	root.add_child(mi)
	var sb := StaticBody3D.new()
	sb.add_to_group("road")
	var cs := CollisionShape3D.new()
	cs.shape = am.create_trimesh_shape()
	sb.add_child(cs)
	root.add_child(sb)
	add_child(root)
	root.global_position = org
	e["node"] = root
	# the tyres know it's seal (nothing painted on the ground under it)
	var pf := PackedFloat32Array()
	var s := 0.0
	for i in P.size():
		if i > 0: s += Vector2(P[i].x - P[i - 1].x, P[i].z - P[i - 1].z).length()
		pf.append_array(PackedFloat32Array([P[i].x, P[i].z, s, 9.0, 0.0]))
	var pc := {"hs": hw, "surf": 0.0, "mark": 0.0, "wild": 0.0, "pts": pf, "forge": true}
	e["key"] = main.roads.add_piece(pc, false)
	e["piece"] = pc
	main.veg.refresh_area(org + Vector3(0, 0, 0), Vector2(a.x - b.x, a.z - b.z).length() * 0.5 + 30.0)

func _remove_bridge(e: Dictionary) -> void:
	if e.has("node") and is_instance_valid(e.node): (e.node as Node).queue_free()
	if e.has("piece") and main.roads: main.roads.remove_piece(e.key, e.piece, false)
	bridges.erase(e)

# ------------------------------------------------------------------ delete
## The Delete tool, before the Forge's own objects: a bridge, a road (yours first, then the map's) or a building
## under where you're aiming. True if it took something away.
func delete_at(p: Vector3) -> bool:
	for e in bridges:
		var a := Vector2(e.a[0], e.a[2]); var b := Vector2(e.b[0], e.b[2])
		var q := Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), a, b)
		if q.distance_to(Vector2(p.x, p.z)) < maxf(2.0, int(e.lanes) * LANE_W * 0.5) + 1.5:
			var keep: Dictionary = e.duplicate()
			_remove_bridge(e)
			forge.undo.append({"op": "world", "fn": func():
				keep.erase("node"); _lay_bridge(keep, false); bridges.append(keep)})
			forge._toast("Bridge taken away")
			return true
	var b = main.buildings
	if b:
		var i: int = b.lot_under(p, 0.8)
		if i >= 0:
			var l: Array = (b.lots[i] as Array).duplicate(true)
			var mine := i in my_lots
			if mine: _remove_my_lot(i)
			else:
				b.remove_lot(i)
				removed_lots.append(i)
			forge.undo.append({"op": "world", "fn": func():
				var j: int = b.add_lot(l)
				if mine: my_lots.append(j)
				else: removed_lots.erase(i)})
			forge._toast("Building taken away" + ("" if mine else " (the map's: Ctrl+S keeps it gone)"))
			return true
	var rd = main.roads
	if rd:
		for e in roads:
			var pc: Dictionary = e.get("piece", {})
			if pc.is_empty(): continue
			var pts: PackedFloat32Array = pc.pts
			for k in range(0, pts.size() - 5, 5):
				var q := Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), Vector2(pts[k], pts[k + 1]), Vector2(pts[k + 5], pts[k + 6]))
				if q.distance_to(Vector2(p.x, p.z)) < float(pc.hs) + 1.0:
					var keep: Dictionary = e.duplicate()
					_remove_road(e)
					forge.undo.append({"op": "world", "fn": func():
						for kk in ["piece", "piece2", "key", "key2", "node"]: keep.erase(kk)
						_lay_road(keep, false); roads.append(keep)})
					forge._toast("Road taken away")
					return true
		var near: Array = rd.pieces_near(p, 1.0)
		for en in near:
			var pc: Dictionary = en[1]
			if pc.has("forge"): continue
			var pts: PackedFloat32Array = pc.pts
			rd.remove_piece(en[0], pc)
			var rec := _road_sig(en[0], pc)
			removed_roads.append(rec)
			forge.undo.append({"op": "world", "fn": func(): rd.add_piece(pc); removed_roads.erase(rec)})
			forge._toast("The map's road taken away (Ctrl+S keeps it gone)")
			return true
	return false

# ------------------------------------------------------------------ 0.2.84: wiping the map, layouts
## Every one of the map's buildings off (and yours too if mine), at once. Saved straight away.
func wipe_buildings(mine := false) -> int:
	var b = main.buildings
	if b == null: return 0
	if mine:
		my_lots.clear()
		last_lot = -1
	var n: int = b.wipe_all(my_lots)
	wiped_all = true
	removed_lots.clear()
	save_world()
	return n

## Every local street (sealed or not, under ~7 m across) off the map, and the town kerbs, footpaths and driveways
## with them; highways and main roads stay. Saved straight away.
func wipe_streets() -> int:
	var rd = main.roads
	if rd == null: return 0
	var n := _strip_streets()
	if main.streets: main.streets.off()
	streets_wiped = true
	save_world()
	return n

func _strip_streets() -> int:
	var rd = main.roads
	var n := 0
	for td in rd.tiles:
		var keep := []
		for pc in td.lines:
			if pc.has("forge") or float(pc.hs) > 3.4: keep.append(pc)
			else: n += 1
		if keep.size() != (td.lines as Array).size():
			td.lines = keep
			if td.flush != null:
				(td.flush as Node).queue_free()
				td.flush = null
	# the tyres' road index again from what's left
	rd._seg.clear()
	for td in rd.tiles:
		for pc in td.lines: rd._seg_add(pc)
	for e in bridges:
		if e.has("piece"): rd._seg_add(e.piece)
	for c in rd._cascades: c.dirty = true
	return n

## Saves what's on the map now (the map's own as you've left it, and everything you've built and placed in the
## Forge) under a name, to load again later
func save_layout(name: String) -> String:
	name = name.strip_edges().replace("/", "-").replace("\\", "-").replace(":", "-")
	if name == "": name = Time.get_datetime_string_from_system().replace(":", "-")
	forge.save_layout()          # writes world.json and the placed objects
	DirAccess.make_dir_recursive_absolute(LAYOUTS)
	var d := {"name": name, "date": Time.get_datetime_string_from_system(), "world": JSON.parse_string(FileAccess.get_file_as_string(SAVE)),
		"objects": JSON.parse_string(FileAccess.get_file_as_string(forge.LAYOUT)) if FileAccess.file_exists(forge.LAYOUT) else null}
	var f := FileAccess.open(LAYOUTS + "/" + name + ".json", FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	return name

static func layouts() -> Array:
	var out := []
	var da := DirAccess.open(LAYOUTS)
	if da == null: return out
	for f in da.get_files():
		if f.ends_with(".json"): out.append(f.trim_suffix(".json"))
	out.sort()
	return out

## Puts a saved layout back: written as the current Forge files, then the world starts again from them
func load_layout(name: String) -> bool:
	var p := LAYOUTS + "/" + name + ".json"
	if not FileAccess.file_exists(p): return false
	var d = JSON.parse_string(FileAccess.get_file_as_string(p))
	if typeof(d) != TYPE_DICTIONARY: return false
	_write_json(SAVE, d.get("world") if d.get("world") != null else {})
	if d.get("objects") != null: _write_json(forge.LAYOUT, d.objects)
	elif FileAccess.file_exists(forge.LAYOUT): DirAccess.remove_absolute(ProjectSettings.globalize_path(forge.LAYOUT))
	main.reset_world()
	return true

## The map as it came: everything built and placed, and everything taken away, forgotten (saved first as "before
## going back to the original", in case)
func restore_original() -> void:
	save_layout("before going back to the original")
	for p in [SAVE, forge.LAYOUT]:
		if FileAccess.file_exists(p): DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	main.reset_world()

func _write_json(p: String, d) -> void:
	DirAccess.make_dir_recursive_absolute("user://forge")
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string(JSON.stringify(d, " "))
	f.close()

## What a map road piece is known by in the save: its tile, both ends and how many points
func _road_sig(key: Vector2i, pc: Dictionary) -> Array:
	var pts: PackedFloat32Array = pc.pts
	var n := pts.size() / 5
	return [key.x, key.y, snappedf(pts[0], 0.1), snappedf(pts[1], 0.1), snappedf(pts[(n - 1) * 5], 0.1), snappedf(pts[(n - 1) * 5 + 1], 0.1), n]

func _same_sig(a: Array, b: Array) -> bool:
	if a.size() != b.size(): return false
	for i in a.size():
		if absf(float(a[i]) - float(b[i])) > 0.06: return false
	return true

# ------------------------------------------------------------------ save / load
func save_world() -> void:
	var b = main.buildings
	var lots := []
	if b:
		for i in my_lots: lots.append(b.lots[i])
	var rs := []
	for e in roads: rs.append({"nodes": e.nodes, "lanes": e.lanes, "gutter": e.gutter, "surface": e.surface})
	var bs := []
	for e in bridges: bs.append({"a": e.a, "b": e.b, "lanes": e.lanes, "rise": e.get("rise", 0.0)})
	var d := {"version": 1, "lots": lots, "removed": {"ver": b.lots_ver if b else "", "ids": removed_lots, "all": wiped_all}, "roads": rs, "bridges": bs,
		"removed_roads": removed_roads, "streets_wiped": streets_wiped}
	DirAccess.make_dir_recursive_absolute("user://forge")
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify(d, " "))
	f.close()

func load_world() -> void:
	if not FileAccess.file_exists(SAVE): return
	var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	if typeof(d) != TYPE_DICTIONARY: return
	var t0 := Time.get_ticks_msec()
	var b = main.buildings
	if b:
		var rm: Dictionary = d.get("removed", {})
		for l in d.get("lots", []):
			var la: Array = l
			la[6] = int(la[6])
			my_lots.append(b.add_lot(la))
		if bool(rm.get("all", false)):
			b.wipe_all(my_lots)
			wiped_all = true
		elif str(rm.get("ver", "")) == str(b.lots_ver):
			for i in rm.get("ids", []):
				var ii := int(i)
				if ii >= 0 and ii < b.lots.size():
					b.remove_lot(ii)
					removed_lots.append(ii)
	var rd = main.roads
	if rd and bool(d.get("streets_wiped", false)):
		_strip_streets()
		if main.streets: main.streets.off()
		streets_wiped = true
	if rd:
		for rec in d.get("removed_roads", []):
			var key := Vector2i(int(rec[0]), int(rec[1]))
			var td: Dictionary = rd._by_key.get(key, {})
			if td.is_empty(): continue
			if rec.size() < 7: continue
			for pc in (td.lines as Array).duplicate():
				if _same_sig(_road_sig(key, pc), rec):
					rd.remove_piece(key, pc)
					removed_roads.append(rec)
					break
	for e in d.get("roads", []):
		var ed: Dictionary = e
		_lay_road(ed, false)
		roads.append(ed)
	for e in d.get("bridges", []):
		var ed: Dictionary = e
		_lay_bridge(ed, false)
		bridges.append(ed)
	print("FORGE world: %d buildings, %d map lots away, %d roads, %d bridges in %d ms" % [my_lots.size(), removed_lots.size(), roads.size(), bridges.size(), Time.get_ticks_msec() - t0])

# ------------------------------------------------------------------ the Builder tab
func page(tabs: TabContainer) -> void:
	var sc := ScrollContainer.new()
	sc.name = "Builder"
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(vb)
	tabs.add_child(sc)
	var head := func(t: String) -> void:
		var l := Label.new()
		l.text = t
		l.add_theme_font_size_override("font_size", 19)
		l.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0))
		vb.add_child(l)
	var row := func(label: String) -> HBoxContainer:
		var hb := HBoxContainer.new()
		var l := Label.new()
		l.text = label
		l.custom_minimum_size = Vector2(150, 36)
		hb.add_child(l)
		vb.add_child(hb)
		return hb
	var opt := func(label: String, items: Array, cur: int, set_fn: Callable) -> OptionButton:
		var ob := OptionButton.new()
		for it in items: ob.add_item(str(it[0]) if it is Array else (str(it).replace("_", " ").capitalize() if str(it) != "" else "(the kind's own)"))
		ob.selected = cur
		ob.custom_minimum_size = Vector2(330, 36)
		ob.item_selected.connect(set_fn)
		row.call(label).add_child(ob)
		return ob
	var spin := func(label: String, lo: float, hi: float, cur: float, step: float, set_fn: Callable) -> SpinBox:
		var sp := SpinBox.new()
		sp.min_value = lo; sp.max_value = hi; sp.step = step; sp.value = cur
		sp.custom_minimum_size = Vector2(130, 36)
		sp.value_changed.connect(set_fn)
		row.call(label).add_child(sp)
		return sp
	var btn := func(t: String, fn: Callable, hb: HBoxContainer = null) -> Button:
		var bt := Button.new()
		bt.text = t
		bt.custom_minimum_size = Vector2(0, 38)
		bt.pressed.connect(fn)
		if hb: hb.add_child(bt)
		else: vb.add_child(bt)
		return bt
	# ---- buildings
	head.call("Building  (key 5: click the 4 corners, front edge first)")
	ctl["kind"] = opt.call("Kind", KINDS, b_kind, func(i): b_kind = i)
	ctl["levels"] = spin.call("Storeys", 1, 14, b_levels, 1, func(v): b_levels = int(v))
	spin.call("Bedrooms", 1, 8, b_beds, 1, func(v): b_beds = int(v))
	spin.call("Bathrooms", 1, 4, b_baths, 1, func(v): b_baths = int(v))
	opt.call("Walls", CLADS, b_clad, func(i): b_clad = i)
	opt.call("Colour", COLOURS, b_colour, func(i): b_colour = i)
	opt.call("Roof", ROOFS, b_roof, func(i): b_roof = i)
	opt.call("Roof sheeting", ROOF_MATS, b_roof_mat, func(i): b_roof_mat = i)
	opt.call("Stands on", BASES, b_base, func(i): b_base = i)
	opt.call("Verandah", [["None"], ["(the kind's own)"], ["Yes"]], b_verandah, func(i): b_verandah = i)
	var le := LineEdit.new()
	le.placeholder_text = "sign / name (workshops, pubs, schools...)"
	le.custom_minimum_size = Vector2(330, 36)
	le.text_changed.connect(func(t): b_sign = t)
	row.call("Name").add_child(le)
	var note := Label.new()
	note.text = "Storeys: houses 1-3 (stairs need ~8 m across), shops 1-2, towers 5-14. Bedrooms and bathrooms are for houses; the rest lay out their own rooms."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(500, 0)
	vb.add_child(note)
	var hb1 := HBoxContainer.new(); vb.add_child(hb1)
	btn.call("Use the building tool", func(): forge._set_tool(4); forge._set_palette(false), hb1)
	btn.call("Rebuild the last one with these", func(): redo_last(), hb1)
	# ---- roads
	head.call("Road  (key 6: click node to node, Enter lays it)")
	ctl["lanes"] = spin.call("Lanes", 1, 6, r_lanes, 1, func(v): r_lanes = int(v))
	ctl["gutter"] = opt.call("Kerb and gutter", GUTTERS, r_gutter, func(i): r_gutter = i)
	opt.call("Surface", SURFACES, r_surface, func(i): r_surface = i)
	var gc := CheckBox.new()
	gc.text = "Grade the ground flat across it"
	gc.button_pressed = r_grade
	gc.toggled.connect(func(on): r_grade = on)
	row.call("").add_child(gc)
	btn.call("Use the road tool", func(): forge._set_tool(5); forge._set_palette(false))
	# ---- bridges
	head.call("Bridge  (key 7: click one end, then the other)")
	ctl["blanes"] = spin.call("Lanes", 1, 4, br_lanes, 1, func(v): br_lanes = int(v))
	ctl["rise"] = spin.call("Hump in the middle (m)", 0, 8, br_rise, 0.5, func(v): br_rise = v)
	btn.call("Use the bridge tool", func(): forge._set_tool(6); forge._set_palette(false))
	# ---- clearing the map
	head.call("Clearing the map's own")
	spin.call("Radius (m)", 25, 3000, erase_r, 25, func(v): erase_r = v)
	var hb2 := HBoxContainer.new(); vb.add_child(hb2)
	btn.call("Erase buildings round me", func():
		var n := erase_map_buildings(forge._aim_point() if forge._aim() else forge.cam.global_position, erase_r)
		forge._toast("%d of the map's buildings taken away (Ctrl+S keeps them gone)" % n), hb2)
	btn.call("Erase local streets round me", func():
		var n := erase_map_streets(forge._aim_point() if forge._aim() else forge.cam.global_position, erase_r)
		forge._toast("%d local streets taken away; highways and main roads stay (Ctrl+S keeps them gone)" % n), hb2)
	btn.call("Bring the map's own buildings and roads back", func(): restore_map())
	var note2 := Label.new()
	note2.text = "Round where you're aiming (or the camera). Delete (3) takes away one at a time. Ctrl+Z undoes, Ctrl+S saves it all."
	note2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note2.custom_minimum_size = Vector2(500, 0)
	vb.add_child(note2)
