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

var SAVE := WorldDef.user_dir() + "forge/world.json"          # 0.2.102: each world its own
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
var m_kind := 0                # 0.2.85: MarineKit.KINDS
var m_lanes := 1
var m_width := 2.4
var m_rails := false
var m_thead := false
var m_fingers := 4
var m_pontoon := true
var m_park := true
var marine: Array = []         # [{kind, a: [x,y,z], b: [x,y,z], o: {}, node, keys, pieces, blockers}]
var mpts: Array = []           # Vector3
var t_style := 0               # 0.2.88: the town brush (TOWN_STYLES)
var t_density := 1.0
var tpts: Array = []           # Vector3: the zone's corners
# key: name, gap between the long streets, between cross streets, kerb, surface, lot frontage, lot depth, setback,
# kinds ([KINDS index, weight]), extras: main (a main street of shops), civic (pub, hall, church), farm
const TOWN_STYLES := [
	["Suburb (brick and estate homes)", {"gap": 84.0, "cross": 230.0, "gutter": "rolltop", "surface": "seal", "front": 16.0, "deep": 36.0, "setback": 7.0,
		"kinds": [[4, 0.35], [3, 0.3], [1, 0.12], [5, 0.15], [6, 0.08]]}],
	["Old town (Queenslanders, a main street)", {"gap": 100.0, "cross": 200.0, "gutter": "kerb", "surface": "seal", "front": 20.0, "deep": 40.0, "setback": 6.0,
		"kinds": [[0, 0.5], [1, 0.25], [3, 0.15], [5, 0.1]], "main": true}],
	["Beach village (shacks, units)", {"gap": 80.0, "cross": 180.0, "gutter": "rolltop", "surface": "seal", "front": 17.0, "deep": 34.0, "setback": 5.0,
		"kinds": [[2, 0.4], [1, 0.25], [5, 0.15], [6, 0.12], [0, 0.08]]}],
	["Country village (big blocks, a pub, hall and church)", {"gap": 140.0, "cross": 260.0, "gutter": "rural", "surface": "seal", "front": 34.0, "deep": 60.0, "setback": 10.0,
		"kinds": [[0, 0.5], [1, 0.35], [3, 0.15]], "civic": true, "sheds": 0.5}],
	["Farms (gravel roads, farmhouses, sheds, dairies)", {"gap": 450.0, "cross": 1e9, "gutter": "rural", "surface": "gravel", "front": 260.0, "deep": 120.0, "setback": 30.0,
		"kinds": [[0, 0.6], [1, 0.4]], "farm": true}],
]
# what's been made
var my_lots: Array = []        # lot indices in Buildings
var removed_lots: Array = []   # map lots taken away
var roads: Array = []          # [{nodes: [[x, z]], lanes, gutter, surface, piece, piece2, key, node}]
var bridges: Array = []        # [{a: [x,y,z], b: [x,y,z], lanes, rise, node, piece}]
var removed_roads: Array = []  # [[tile x, tile z, x0, z0, x1, z1, points]] map road pieces taken away
var wiped_all := false         # 0.2.84: every one of the map's buildings taken away
var streets_wiped := false     # 0.2.84: every local street (and the town kerbs and footpaths) taken away
static func layouts_dir() -> String: return WorldDef.user_dir() + "forge/layouts"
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
		8:
			pts = tpts.duplicate()
			if have_aim: pts.append(aim)
			col = Color(1.0, 0.6, 0.15)
			closed = pts.size() >= 3
			if closed: _seg(pts[pts.size() - 1], pts[0], col, 0.25)
		7:
			pts = mpts.duplicate()
			if have_aim and mpts.size() < 2: pts.append(aim)
			col = Color(0.3, 0.9, 1.0)
			if pts.size() == 2:
				var a: Vector3 = pts[0]; var b: Vector3 = pts[1]
				var fd := Vector3(b.x - a.x, 0, b.z - a.z).normalized()
				var n := Vector3(fd.z, 0, -fd.x)
				var hs := _marine_hw()
				_seg(a + n * hs, b + n * hs, col, 0.3)
				_seg(a - n * hs, b - n * hs, col, 0.3)
				var wl := WaterLevel.at(b.x, b.z)
				var wet: bool = main.height_at(b.x, b.z) < wl - 0.2
				if not wet: wl = b.y
				_seg(Vector3(b.x, wl, b.z) - n * hs, Vector3(b.x, wl, b.z) + n * hs, Color(0.2, 1.0, 0.4) if wet else Color(1.0, 0.2, 0.2), 0.05)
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
		8:
			t = "TOWN BRUSH   (Tab: all the options)\n%s   [ ] style\nStreet spacing x%.1f   Shift+[ ]\n%d corners  ·  Enter fills the zone" % [TOWN_STYLES[t_style][0], t_density, tpts.size()]
		7:
			t = "BOATS   (Tab: all the options)\n%s   [ ] kind\n%s   Shift+[ ]\n%s" % [MarineKit.KINDS[m_kind][0], _marine_size_txt(),
				"click the shore end" if mpts.is_empty() else "click out over the water (green line: deep enough)"]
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
		8:
			if shift:
				t_density = clampf(t_density + d * 0.1, 0.6, 1.6)
				_ctl_set("tdens", t_density)
			else:
				t_style = posmod(t_style + d, TOWN_STYLES.size())
				_ctl_set("tstyle", t_style)
		7:
			if shift:
				match m_kind:
					0: m_lanes = clampi(m_lanes + d, 1, 3); _ctl_set("mlanes", m_lanes)
					1: m_width = clampf(m_width + d * 0.3, 1.5, 6.0); _ctl_set("mwidth", m_width)
					2: m_fingers = clampi(m_fingers + d, 0, 20); _ctl_set("mfingers", m_fingers)
			else:
				m_kind = posmod(m_kind + d, MarineKit.KINDS.size())
				_ctl_set("mkind", m_kind)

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
		8: return "town brush: %s  ·  %d corners  ·  Enter fills it  ·  Backspace takes one back" % [TOWN_STYLES[t_style][0].to_lower(), tpts.size()]
		7: return "%s, %s  ·  %s" % [MarineKit.KINDS[m_kind][0].to_lower(), _marine_size_txt(), "click the shore end" if mpts.is_empty() else "click out over the water"]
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
		8:
			tpts.append(at)
		7:
			mpts.append(at)
			if mpts.size() == 2:
				_place_marine(mpts[0], mpts[1])
				mpts.clear()

func back(tool: int) -> void:
	match tool:
		4: if not corners.is_empty(): corners.pop_back()
		5: if not nodes.is_empty(): nodes.pop_back()
		6: if not bpts.is_empty(): bpts.pop_back()
		7: if not mpts.is_empty(): mpts.pop_back()
		8: if not tpts.is_empty(): tpts.pop_back()

func enter(tool: int) -> void:
	if tool == 5 and nodes.size() >= 2:
		_place_road(nodes.duplicate())
		nodes.clear()
	elif tool == 8 and tpts.size() >= 3:
		town_fill(tpts.duplicate(), t_style, t_density)
		tpts.clear()

func cancel() -> void:
	corners.clear(); nodes.clear(); bpts.clear(); mpts.clear(); tpts.clear()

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
	main.terrain.collision.update(true)        # (0.2.99: true: rebuild the shapes; without it only shapes that moved were redone, so a graded patch kept its old collision: bug 070226)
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
			main.terrain.collision.update(true)        # (0.2.99: true: rebuild the shapes; without it only shapes that moved were redone, so a graded patch kept its old collision: bug 070226)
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

# ------------------------------------------------------------------ 0.2.88: the town brush
## Fills the zone (corners in order round it) with streets and lots in a style. Returns [roads, buildings] made.
func town_fill(corners3: Array, style: int, density := 1.0) -> Array:
	var b = main.buildings
	if b == null or main.roads == null:
		forge._toast("No buildings or roads on this map")
		return [0, 0]
	var P := PackedVector2Array()
	for c: Vector3 in corners3: P.append(Vector2(c.x, c.z))
	var area := 0.0
	for i in P.size(): area += P[i].x * P[(i + 1) % P.size()].y - P[(i + 1) % P.size()].x * P[i].y
	area = absf(area) * 0.5
	if area < 4000.0:
		forge._toast("Too small: draw a zone at least ~70 m across")
		return [0, 0]
	if area > 6.0e6:
		forge._toast("Too big (%.1f km2): keep a zone under 6 km2" % (area / 1e6))
		return [0, 0]
	var st: Dictionary = TOWN_STYLES[style][1]
	var rng := RandomNumberGenerator.new()
	rng.seed = randi()
	# the grid runs along the zone's longest side
	var u := Vector2.RIGHT
	var best := 0.0
	for i in P.size():
		var e := P[(i + 1) % P.size()] - P[i]
		if e.length() > best: best = e.length(); u = e.normalized()
	var v := Vector2(-u.y, u.x)
	var u0 := INF; var u1 := -INF; var v0 := INF; var v1 := -INF
	for p in P:
		u0 = minf(u0, p.dot(u)); u1 = maxf(u1, p.dot(u)); v0 = minf(v0, p.dot(v)); v1 = maxf(v1, p.dot(v))
	var gap: float = float(st.gap) * density
	var cross: float = float(st.cross) * density
	var longs := []; var crosses := []
	var clip := func(a: Vector2, c: Vector2) -> Array:
		var out := []
		for seg in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([a, c]), P):
			var sg: PackedVector2Array = seg
			if sg.size() >= 2 and sg[0].distance_to(sg[sg.size() - 1]) > 30.0: out.append([sg[0], sg[sg.size() - 1]])
		return out
	var nl := maxi(1, int((v1 - v0) / gap))
	var off := (v1 - v0 - (nl - 1) * gap) * 0.5
	for k in nl:
		var vv := v0 + off + k * gap
		longs.append_array(clip.call(u * (u0 - 5.0) + v * vv, u * (u1 + 5.0) + v * vv))
	if cross < 1e8:
		var nc := maxi(1, int((u1 - u0) / cross) + 1)
		var offc := (u1 - u0 - (nc - 1) * cross) * 0.5
		for k in nc:
			var uu := u0 + offc + k * cross
			crosses.append_array(clip.call(u * uu + v * (v0 - 5.0), u * uu + v * (v1 + 5.0)))
	# a main street: the long street nearest the middle
	var cen := Vector2.ZERO
	for p in P: cen += p / P.size()
	var main_i := -1
	if st.get("main", false) or st.get("civic", false):
		var bd := INF
		for i in longs.size():
			var q := Geometry2D.get_closest_point_to_segment(cen, longs[i][0], longs[i][1])
			if q.distance_to(cen) < bd: bd = q.distance_to(cen); main_i = i
	# the roads
	var made_roads := []
	var lanes := 2
	var hs := maxf(2.0, lanes * LANE_W * 0.5) if st.surface == "seal" else maxf(1.8, lanes * 1.6)
	var all_streets := longs + crosses
	for i in all_streets.size():
		var a2: Vector2 = all_streets[i][0]; var c2: Vector2 = all_streets[i][1]
		var e := {"nodes": [], "lanes": lanes, "gutter": ("footpath" if i == main_i and st.get("main", false) else str(st.gutter)), "surface": str(st.surface), "grade": true}
		var L := a2.distance_to(c2)
		var n := maxi(1, int(L / 60.0))
		for j in n + 1:
			var q := a2.lerp(c2, float(j) / n)
			e.nodes.append([snappedf(q.x, 0.01), snappedf(q.y, 0.01)])
		_lay_road(e, true)
		roads.append(e)
		made_roads.append(e)
	# lots down both sides of the long streets
	var made_lots := []
	var front: float = st.front
	var deep: float = st.deep
	var pick := func() -> int:
		var tot := 0.0
		for kw in st.kinds: tot += float(kw[1])
		var r := rng.randf() * tot
		for kw in st.kinds:
			r -= float(kw[1])
			if r <= 0.0: return int(kw[0])
		return int(st.kinds[0][0])
	var near_cross := func(c: Vector2, pad: float) -> bool:
		for cs in crosses:
			if Geometry2D.get_closest_point_to_segment(c, cs[0], cs[1]).distance_to(c) < pad: return true
		return false
	var inside := func(c: Vector2) -> bool: return Geometry2D.is_point_in_polygon(c, P)
	var add := func(kind_i: int, c: Vector2, ez: Vector2, w: float, d: float) -> bool:
		if made_lots.size() >= 700: return false
		if Buildings.blocked(c.x, c.y, 1.0): return false
		var k: Array = KINDS[kind_i]
		var sd := rng.randi() % 100000
		var sub := str(k[2])
		if str(k[1]) == "shop": sub = "%s/%d" % [ShopGen.SUBS[sd % ShopGen.SUBS.size()], 1 + int(rng.randf() < 0.35)]
		var l := [str(k[1]), snappedf(c.x, 0.01), snappedf(c.y, 0.01), snappedf(atan2(ez.x, ez.y), 0.0001), snappedf(w, 0.01), snappedf(d, 0.01), sd, sub, {}]
		var i: int = b.add_lot(l)
		my_lots.append(i)
		made_lots.append(i)
		return true
	for li in longs.size():
		var a2: Vector2 = longs[li][0]; var c2: Vector2 = longs[li][1]
		var t := (c2 - a2).normalized()
		var n2 := Vector2(-t.y, t.x)
		var L := a2.distance_to(c2)
		var is_main: bool = li == main_i and st.get("main", false)
		var is_civic: bool = li == main_i and st.get("civic", false)
		for side: float in [1.0, -1.0]:
			var ez := -n2 * side                       # the house faces the street
			if st.get("farm", false):
				var s0 := front * 0.5 + rng.randf_range(0.0, front * 0.3) * (0.5 + 0.5 * side)
				while s0 < L - 40.0:
					var f0 := a2 + t * s0
					var hc := f0 + n2 * side * (hs + float(st.setback) + 8.0)
					if inside.call(hc):
						add.call(pick.call(), hc, ez, rng.randf_range(11.0, 14.0), rng.randf_range(12.0, 15.0))
						add.call(7, hc + n2 * side * 28.0 + t * rng.randf_range(-12.0, 12.0), ez, rng.randf_range(8.0, 12.0), rng.randf_range(10.0, 14.0))
						add.call(8, hc + n2 * side * 30.0 + t * 26.0, ez, rng.randf_range(14.0, 20.0), rng.randf_range(10.0, 14.0))
						if rng.randf() < 0.3: add.call(9, hc + n2 * side * 60.0 - t * 20.0, ez, 24.0, 14.0)
					s0 += front * rng.randf_range(0.8, 1.2)
				continue
			var s := 16.0
			var civic_done := 0
			while s < L - 16.0:
				var f0 := a2 + t * s
				var mid := L * 0.5
				if is_main and absf(s - mid) < 90.0:
					# the main street: shops on the footpath, a pub on the corner, the post office, a church at the end
					var sw := 9.0
					var sc := f0 + t * sw * 0.5 + n2 * side * (hs + 3.2 + 9.0)
					if not near_cross.call(sc, 14.0) and inside.call(sc):
						var kind_i := 12
						if civic_done == 0 and side > 0.0: kind_i = 14
						elif civic_done == 3 and side < 0.0: kind_i = 20
						add.call(kind_i, sc, ez, sw if kind_i == 12 else 18.0, 18.0)
						civic_done += 1
						s += sw if kind_i == 12 else 18.0
					else:
						s += sw
					continue
				if is_civic and civic_done < 1 and absf(s - mid) < 60.0:
					var cc := f0 + n2 * side * (hs + 8.0 + 12.0)
					if inside.call(cc) and not near_cross.call(cc, 20.0):
						add.call(14 if side > 0.0 else 22, cc, ez, 22.0, 20.0)
						add.call(16, cc + t * 34.0, ez, 12.0, 20.0)
						civic_done += 1
						s += 60.0
						continue
				var lc := f0 + n2 * side * (hs + 1.5 + deep * 0.5)
				var ok: bool = inside.call(lc + t * front * 0.5 + n2 * side * deep * 0.5) and inside.call(lc - t * front * 0.5 + n2 * side * deep * 0.5) \
					and inside.call(lc + t * front * 0.5 - n2 * side * deep * 0.5) and inside.call(lc - t * front * 0.5 - n2 * side * deep * 0.5) \
					and not near_cross.call(lc, front * 0.5 + deep * 0.5 + hs)
				if ok:
					var kind_i: int = pick.call()
					var w := minf(front - 4.0, rng.randf_range(10.0, 14.0)) if kind_i != 6 else minf(front - 2.0, 14.0)
					var d := rng.randf_range(11.0, 15.0)
					var hc := f0 + n2 * side * (hs + 1.5 + float(st.setback) + d * 0.5)
					add.call(kind_i, hc, ez, w, d)
					if rng.randf() < float(st.get("sheds", 0.15)):
						add.call(7, f0 + n2 * side * (hs + 1.5 + deep - 5.0) + t * (front * 0.25), ez, 6.0, 7.0)
				s += front
	var c3 := Vector3(cen.x, 0, cen.y)
	main.veg.refresh_area(c3, sqrt(area) * 0.8 + 60.0)
	forge.undo.append({"op": "world", "fn": func():
		for i in made_lots: _remove_my_lot(i)
		for e in made_roads: _remove_road(e)})
	forge._toast("%s: %d streets, %d buildings" % [TOWN_STYLES[style][0].get_slice(" (", 0), made_roads.size(), made_lots.size()])
	return [made_roads.size(), made_lots.size()]

# ------------------------------------------------------------------ 0.2.85: boat ramps, jetties, pontoons
func _marine_hw() -> float:
	match m_kind:
		0: return 2.1 * m_lanes
		1: return m_width * 0.5
	return 1.2

func _marine_size_txt() -> String:
	match m_kind:
		0: return "%d lane%s%s%s" % [m_lanes, "" if m_lanes == 1 else "s", ", pontoon" if m_pontoon else "", ", car park" if m_park else ""]
		1: return "%.1f m wide%s%s" % [m_width, ", rails" if m_rails else "", ", T-head" if m_thead else ""]
	return "%d finger berths" % m_fingers

func _mk_index(kind: String) -> int:
	for i in MarineKit.KINDS.size():
		if MarineKit.KINDS[i][1] == kind: return i
	return 0

func _o_clean(o: Dictionary) -> Dictionary:
	var c := {}
	for k in o:
		if not str(k).begins_with("_"): c[k] = o[k]
	return c

func _place_marine(a: Vector3, b: Vector3) -> void:
	var L := Vector2(b.x - a.x, b.z - a.z).length()
	if L < 6.0:
		forge._toast("Click further out: at least 6 m from the shore end")
		return
	var wl := WaterLevel.at(b.x, b.z)
	if main.height_at(b.x, b.z) > wl - 0.2:
		forge._toast("The far end has to be out over the water")
		return
	if L > 250.0:
		forge._toast("Too long (%.0f m): keep it under 250 m" % L)
		return
	var kind: String = MarineKit.KINDS[m_kind][1]
	var o := {"seed": randi() % 100000}
	match kind:
		"ramp": o.merge({"lanes": m_lanes, "pontoon": m_pontoon, "park": m_park})
		"jetty": o.merge({"width": m_width, "rails": m_rails, "thead": m_thead})
		"pontoon": o.merge({"fingers": m_fingers})
	a.y = main.height_at(a.x, a.z)
	var e := {"kind": kind, "a": [snappedf(a.x, 0.01), snappedf(a.y, 0.01), snappedf(a.z, 0.01)], "b": [snappedf(b.x, 0.01), snappedf(b.y, 0.01), snappedf(b.z, 0.01)], "o": o, "w": snappedf(wl, 0.01)}
	_lay_marine(e, true)
	marine.append(e)
	forge.undo.append({"op": "world", "fn": func(): _remove_marine(e)})
	var msg := "%s: %.0f m" % [MarineKit.KINDS[m_kind][0], L]
	if kind == "ramp" and float(e.o.get("_cut", 0.0)) > 0.8: msg += " (cut %.1f m into the bank)" % float(e.o._cut)
	forge._toast(msg)

func _lay_marine(e: Dictionary, first: bool) -> void:
	var a := Vector3(e.a[0], e.a[1], e.a[2]); var b := Vector3(e.b[0], e.b[1], e.b[2])
	var wl := float(e.w) if e.has("w") else WaterLevel.at(b.x, b.z)      # kept: the river surfaces aren't there to ask at load
	var o: Dictionary = e.o
	var hfn := func(x: float, z: float) -> float: return main.height_at(x, z)
	var k := MarineKit.build(str(e.kind), a, b, o, wl, hfn)
	if first and not k.grade.is_empty():
		_grade_marine(k)
	if str(e.kind) == "ramp": k.ramp_furniture(o, wl, hfn)
	var root := k.node(main.roads.conc_mat if main.roads else null)
	add_child(root)
	root.global_position = k.org
	e["node"] = root
	e["keys"] = []
	e["pieces"] = []
	# the tyres know a ramp's concrete and its car park's seal (the car park is painted on the ground too)
	var rd = main.roads
	if rd and str(e.kind) == "ramp":
		var lines := [[-6.0, float(o._L), float(o._hw), false]]
		for pk in k.park: lines.append([float(pk[0]), float(pk[1]), float(pk[2]), true])
		for ln in lines:
			var pf := PackedFloat32Array()
			var n := 6
			for i in n + 1:
				var s := lerpf(float(ln[0]), float(ln[1]), float(i) / n)
				var w := k.W(s, 0.0)
				var acc := s - float(ln[0])
				pf.append_array(PackedFloat32Array([w.x, w.y, acc, minf(acc, float(ln[1]) - s), 0.0]))
			var pc := {"hs": float(ln[2]), "surf": 0.0, "mark": 0.0, "wild": 0.3, "pts": pf, "forge": true}
			e.keys.append(rd.add_piece(pc, bool(ln[3])))
			e.pieces.append([pc, bool(ln[3])])
	e["blockers"] = k.blockers
	for bl in k.blockers: Buildings.add_blocker(bl[0], bl[1], bl[2], bl[3], bl[4])
	main.veg.refresh_area(Vector3((a.x + b.x) * 0.5, 0, (a.z + b.z) * 0.5), Vector2(a.x - b.x, a.z - b.z).length() * 0.5 + 45.0)

func _remove_marine(e: Dictionary) -> void:
	if e.has("node") and is_instance_valid(e.node): (e.node as Node).queue_free()
	var rd = main.roads
	if rd and e.has("pieces"):
		for i in (e.pieces as Array).size():
			rd.remove_piece(e.keys[i], e.pieces[i][0], e.pieces[i][1])
	for bl in e.get("blockers", []): Buildings.remove_blocker(bl)
	marine.erase(e)

## The ground under a ramp and its car park: flat at what the kit wants, blended back into the land over 8 m
func _grade_marine(k: MarineKit) -> void:
	var data: Terrain3DData = main.terrain.data
	const SP := 5.0
	const BLEND := 8.0
	var want := {}
	for gr in k.grade:
		var s0: float = gr[0]; var s1: float = gr[1]; var hw: float = gr[2]
		var c0 := k.org + k.f * (s0 - BLEND) ; var c1 := k.org + k.f * (s1 + BLEND)
		var rr := hw + BLEND
		var x0 := minf(c0.x, c1.x) - rr; var x1 := maxf(c0.x, c1.x) + rr
		var z0 := minf(c0.z, c1.z) - rr; var z1 := maxf(c0.z, c1.z) + rr
		for gx in range(floori(x0 / SP), ceili(x1 / SP) + 1):
			for gz in range(floori(z0 / SP), ceili(z1 / SP) + 1):
				var p := Vector3(gx * SP, 0, gz * SP) - k.org
				var s := p.dot(k.f); var x := p.dot(k.r)
				var ds := maxf(maxf(s0 - s, s - s1), 0.0)
				var dx := maxf(absf(x) - hw, 0.0)
				var dist := Vector2(ds, dx).length()
				if dist > BLEND: continue
				var w := 1.0 - smoothstep(0.0, 1.0, dist / BLEND)
				var t := clampf((s - s0) / maxf(s1 - s0, 0.01), 0.0, 1.0)
				var tgt := lerpf(float(gr[3]), float(gr[4]), t)
				var key := Vector2i(gx, gz)
				var cur: Array = want.get(key, [0.0, -1.0])
				if w > float(cur[1]): want[key] = [tgt, w]
	for key in want:
		var p3 := Vector3(key.x * SP, 0, key.y * SP)
		var h0 := data.get_height(p3)
		if is_nan(h0): continue
		data.set_height(p3, lerpf(h0, float(want[key][0]), float(want[key][1])))
	data.update_maps(Terrain3DRegion.TYPE_HEIGHT)
	main.terrain.collision.update(true)        # (0.2.99: true: rebuild the shapes; without it only shapes that moved were redone, so a graded patch kept its old collision: bug 070226)
	forge.terrain_dirty = true

# ------------------------------------------------------------------ delete
## The Delete tool, before the Forge's own objects: a bridge, a road (yours first, then the map's) or a building
## under where you're aiming. True if it took something away.
func delete_at(p: Vector3) -> bool:
	for e in marine:
		var a := Vector2(e.a[0], e.a[2]); var b := Vector2(e.b[0], e.b[2])
		var q := Geometry2D.get_closest_point_to_segment(Vector2(p.x, p.z), a, b)
		if q.distance_to(Vector2(p.x, p.z)) < 6.0:
			var keep: Dictionary = {"kind": e.kind, "a": e.a, "b": e.b, "o": e.o, "w": e.get("w", WaterLevel.SEA)}
			_remove_marine(e)
			forge.undo.append({"op": "world", "fn": func(): _lay_marine(keep, false); marine.append(keep)})
			forge._toast(MarineKit.KINDS[_mk_index(str(keep.kind))][0] + " taken away")
			return true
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
	main.wipe_extras()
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
	DirAccess.make_dir_recursive_absolute(layouts_dir())
	var d := {"name": name, "date": Time.get_datetime_string_from_system(), "world": JSON.parse_string(FileAccess.get_file_as_string(SAVE)),
		"objects": JSON.parse_string(FileAccess.get_file_as_string(forge.LAYOUT)) if FileAccess.file_exists(forge.LAYOUT) else null}
	var f := FileAccess.open(layouts_dir() + "/" + name + ".json", FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	return name

static func layouts() -> Array:
	var out := []
	var da := DirAccess.open(layouts_dir())
	if da == null: return out
	for f in da.get_files():
		if f.ends_with(".json"): out.append(f.trim_suffix(".json"))
	out.sort()
	return out

## Puts a saved layout back: written as the current Forge files, then the world starts again from them
func load_layout(name: String) -> bool:
	var p := layouts_dir() + "/" + name + ".json"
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
	DirAccess.make_dir_recursive_absolute(WorldDef.user_dir() + "forge")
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
	var ms := []
	for e in marine: ms.append({"kind": e.kind, "a": e.a, "b": e.b, "o": _o_clean(e.o), "w": e.get("w", WaterLevel.SEA)})
	var d := {"version": 1, "lots": lots, "removed": {"ver": b.lots_ver if b else "", "ids": removed_lots, "all": wiped_all}, "roads": rs, "bridges": bs,
		"removed_roads": removed_roads, "streets_wiped": streets_wiped, "marine": ms}
	DirAccess.make_dir_recursive_absolute(WorldDef.user_dir() + "forge")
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
			main.wipe_extras.call_deferred()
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
	for e in d.get("marine", []):
		var ed: Dictionary = e
		_lay_marine(ed, false)
		marine.append(ed)
	print("FORGE world: %d buildings, %d map lots away, %d roads, %d bridges, %d ramps and jetties in %d ms" % [my_lots.size(), removed_lots.size(), roads.size(), bridges.size(), marine.size(), Time.get_ticks_msec() - t0])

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
	# ---- boat ramps, jetties, pontoons
	head.call("Boat ramp / jetty / pontoon  (key 8: click the shore end, then out over the water)")
	ctl["mkind"] = opt.call("Kind", MarineKit.KINDS, m_kind, func(i): m_kind = i)
	ctl["mlanes"] = spin.call("Ramp lanes", 1, 3, m_lanes, 1, func(v): m_lanes = int(v))
	var pc := CheckBox.new()
	pc.text = "Floating pontoon beside the ramp"
	pc.button_pressed = m_pontoon
	pc.toggled.connect(func(on): m_pontoon = on)
	row.call("").add_child(pc)
	var kc := CheckBox.new()
	kc.text = "Car and trailer park behind the ramp"
	kc.button_pressed = m_park
	kc.toggled.connect(func(on): m_park = on)
	row.call("").add_child(kc)
	ctl["mwidth"] = spin.call("Jetty width (m)", 1.5, 6.0, m_width, 0.3, func(v): m_width = v)
	var rc := CheckBox.new()
	rc.text = "Jetty hand rails"
	rc.button_pressed = m_rails
	rc.toggled.connect(func(on): m_rails = on)
	row.call("").add_child(rc)
	var tc := CheckBox.new()
	tc.text = "T-head at the jetty's end"
	tc.button_pressed = m_thead
	tc.toggled.connect(func(on): m_thead = on)
	row.call("").add_child(tc)
	ctl["mfingers"] = spin.call("Pontoon finger berths", 0, 20, m_fingers, 1, func(v): m_fingers = int(v))
	btn.call("Use the boat ramp / jetty tool", func(): forge._set_tool(7); forge._set_palette(false))
	var note3 := Label.new()
	note3.text = "Ramps run down at 1 in 6 or gentler to 1.6 m under the water (a high bank gets cut into), with rock armour, lights, a sign, a fish-cleaning table, a tap and a bin. Jetties sit 1.3 m over the water on timber piles. Pontoons float, on a gangway, with finger berths and power pedestals."
	note3.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note3.custom_minimum_size = Vector2(500, 0)
	vb.add_child(note3)
	# ---- 0.2.88: the town brush
	head.call("Town brush  (key 9: click round a zone, Enter fills it with streets and houses)")
	ctl["tstyle"] = opt.call("Style", TOWN_STYLES, t_style, func(i): t_style = i)
	ctl["tdens"] = spin.call("Street spacing (x)", 0.6, 1.6, t_density, 0.1, func(v): t_density = v)
	btn.call("Use the town brush", func(): forge._set_tool(8); forge._set_palette(false))
	var note4 := Label.new()
	note4.text = "Streets on a grid along the zone's longest side (graded, with the style's kerbs), lots down both sides of the long streets with houses facing the street; the old town gets a main street of shops with a pub, church and post office, the country village a pub, hall and church, farms a farmhouse with sheds. Z takes the whole lot away again. Clear the map's own first (below) if the zone's already built on: lots that would land on a building are skipped."
	note4.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note4.custom_minimum_size = Vector2(500, 0)
	vb.add_child(note4)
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
	note2.text = "Round where you're aiming (or the camera). Delete (3) takes away one at a time. Z undoes, Ctrl+S saves it all."
	note2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note2.custom_minimum_size = Vector2(500, 0)
	vb.add_child(note2)
