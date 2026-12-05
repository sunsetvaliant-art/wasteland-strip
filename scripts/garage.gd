class_name Garage
extends CanvasLayer
## The vehicle builder. Pick a cab, sit it on a ladder chassis of any length, and spec everything under it: engine,
## gearbox, diff ratio, how many axles and where, independent or live, coils or leaves, spring rate (as ride
## frequency), travel, damping, sway bars, track, tyres, brakes, which axles steer and drive and what diff they've got.
## The preview rebuilds as you change things. Save builds by name, load them back, then drive it out.
## Opened from the pause menu (creative).

const DIR := "user://designs/"
var main
var root: Control
var panel: VBoxContainer
var design: Dictionary
var preview: Car
var cam: Camera3D
var orbit := Vector2(0.7, 0.32)
var dist := 7.5
var spot := Vector3.ZERO
var open := false
var cab_on := true
var name_edit: LineEdit
var load_opt: OptionButton
var axle_tabs: TabContainer
var _rebuild_t := -1.0
var _dragging := false
var target: Car = null            # working on a car that's already out in the world (survival, with a shifter)

func setup(m) -> void:
	main = m
	layer = 15
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	root.theme = main.pause_menu.root.theme
	add_child(root)
	root.visible = false
	cam = Camera3D.new()
	cam.fov = 50
	cam.far = 3000
	main.add_child(cam)
	cam.add_to_group("cameras")

func toggle() -> void:
	if open: close()
	else: show_garage()

func show_garage(from: Dictionary = {}, on_car: Car = null) -> void:
	main.interact_menu.clear()           # 0.2.56: the right-click menu stuck over the garage screen
	if open:
		return
	target = on_car
	open = true
	process_mode = Node.PROCESS_MODE_ALWAYS
	cam.process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true                # the world waits while you build
	main.player.active = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var p: Player = main.player
	var fwd: Vector3 = -p.global_transform.basis.z
	spot = p.global_position + Vector3(fwd.x, 0, fwd.z).normalized() * 9.0
	spot.y = main.ground_at(spot.x, spot.z)
	if target:
		spot = target.global_position
		spot.y = main.ground_at(spot.x, spot.z)
		target.visible = false
		target.freeze = true
	design = (from if not from.is_empty() else VehicleSpecs.default_design("vjwagon")).duplicate(true)
	_build_ui()
	root.visible = true
	cam.current = true
	_rebuild()

func close() -> void:
	open = false
	if target and is_instance_valid(target):
		target.visible = true
		target.freeze = false
	target = null
	get_tree().paused = false
	root.visible = false
	if preview and is_instance_valid(preview):
		preview.queue_free()
	preview = null
	main.player.active = true
	main.player._apply_camera()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func drive() -> void:
	var c := preview
	preview = null
	var old := target
	target = null
	var yaw := 0.0
	if old and is_instance_valid(old):
		if main.player.vehicle == old: main.player._get_out()
		# it replaces the car you worked on, where it stood, with what was in the boot
		yaw = old.rotation.y
		if old.has_meta("inv") and c.has_meta("container"): c.set_meta("inv", old.get_meta("inv"))
		for m in ["player_car", "home_name"]:
			if old.has_meta(m): c.set_meta(m, old.get_meta(m))
		old.queue_free()
	close()
	c.rotation.y = yaw
	c.process_mode = Node.PROCESS_MODE_INHERIT
	c.freeze = false
	c.global_position = spot + Vector3(0, float(design.axles[0].tyre_r) - float(design.ride) + 0.3, 0)
	var p: Player = main.player
	var side := c.global_position + c.global_transform.basis.x * 1.6
	p.global_position = Vector3(side.x, main.height_at(side.x, side.z) + 1.0, side.z)
	# 0.2.56: into THIS car (the old one is still in the world this frame, waiting to be freed: getting into that one
	# left you with no collision when it went, and you fell through the ground)
	p._try_get_in(c, true)

# ---------------------------------------------------------------- preview
func _rebuild() -> void:
	if preview and is_instance_valid(preview):
		preview.queue_free()
	preview = Car.new()
	preview.design = design.duplicate(true)
	preview.freeze = true
	preview.process_mode = Node.PROCESS_MODE_ALWAYS     # so the chassis parts get posed while paused
	main.add_child(preview)
	# body origin sits "ride" above the wheel centres, wheel centres a tyre radius off the ground
	preview.global_position = spot + Vector3(0, float(design.axles[0].tyre_r) - float(design.ride) + 0.02, 0)

	# let the suspension settle onto its static height for the picture: wheels at the static droop
	for w in preview.wheels:
		w.L = 0.6 * float(w.T)

func _process(dt: float) -> void:
	if not open:
		return
	if _rebuild_t >= 0.0:
		_rebuild_t -= dt
		if _rebuild_t < 0.0:
			_rebuild()
	if not cam.current:
		cam.current = true
	var target := spot + Vector3(0, 0.8, 0)
	var cp := target + Vector3(sin(orbit.x) * cos(orbit.y), sin(orbit.y), cos(orbit.x) * cos(orbit.y)) * dist
	cp.y = max(cp.y, main.ground_at(cp.x, cp.z) + 1.2)       # never inside the hill
	cam.global_position = cp
	cam.look_at(target)

func _unhandled_input(e: InputEvent) -> void:
	if not open:
		return
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_RIGHT or e.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging = e.pressed
		elif e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			dist = max(dist * 0.9, 2.5)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			dist = min(dist * 1.1, 25.0)
	elif e is InputEventMouseMotion and _dragging:
		orbit.x -= e.relative.x * 0.006
		orbit.y = clamp(orbit.y + e.relative.y * 0.004, -0.15, 1.4)
	elif e.is_action_pressed("menu"):
		close()
		get_viewport().set_input_as_handled()

func _changed() -> void:
	_rebuild_t = 0.25          # rebuild once you stop dragging

# ---------------------------------------------------------------- UI
func _build_ui() -> void:
	for c in root.get_children():
		c.queue_free()
	var bg := PanelContainer.new()
	bg.position = Vector2(16, 16)
	bg.custom_minimum_size = Vector2(430, 0)
	bg.size = Vector2(430, root.get_viewport_rect().size.y - 32)
	root.add_child(bg)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bg.add_child(sc)
	panel = VBoxContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_constant_override("separation", 6)
	sc.add_child(panel)
	_title("GARAGE")
	_note("Right-drag to look around · wheel to zoom · Esc to leave")
	# --- cab
	_title("Cab")
	var cabs: Array = Car.catalog().keys()
	cabs.sort_custom(func(a, b): return str(Car.catalog()[a].name) < str(Car.catalog()[b].name))
	_choice("Body", cabs.map(func(k): return Car.catalog()[k].name), cabs.find(design.cab), func(i):
		var k: String = cabs[i]
		var keep := design.duplicate(true)
		design = VehicleSpecs.default_design(k)
		# keep the running gear you'd already picked
		for f in ["engine", "gearbox", "final", "kit"]:
			if keep.has(f): design[f] = keep[f]
		_build_ui()
		_changed())
	var off: Array = design.cab_offset
	_slider("Cab fore / aft", -1.5, 1.5, 0.01, off[2], func(v): off[2] = v; _changed())
	_slider("Cab height on frame", -0.3, 0.8, 0.01, off[1], func(v): off[1] = v; _changed())
	_slider("Cab sideways", -0.3, 0.3, 0.01, off[0], func(v): off[0] = v; _changed())
	_check("Body fitted (off = bare chassis)", not design.get("no_cab", false), func(v):
		design.no_cab = not v
		_changed())
	# --- tub or tray (0.2.55)
	var cut := BodyCut.of(str(Car.catalog().get(design.cab, {}).get("glb", "")))
	# --- respray (0.2.68): the faces marked Respray in Body tools take this colour
	_title("Paint")
	if not cut.has("respray"):
		_note("Mark this body's paintable faces in Body tools (Paint > Respray) and you can pick its colour here.")
	else:
		var cpb := ColorPickerButton.new()
		cpb.custom_minimum_size = Vector2(380, 30)
		cpb.text = "Paint colour"
		cpb.color = Color.html(str(design.paint_col)) if str(design.get("paint_col", "")) != "" else BodyCut.paint_of(str(Car.catalog().get(design.cab, {}).get("glb", "")))
		cpb.color_changed.connect(func(c2: Color):
			design.paint_col = c2.to_html(false)
			_changed())
		panel.add_child(cpb)
		var fb := Button.new(); fb.text = "Factory paint"
		fb.pressed.connect(func():
			design.erase("paint_col")
			_build_ui()
			_changed())
		panel.add_child(fb)
	_title("Tub / tray")
	if not cut.has("tub"):
		_note("This body has no tub line yet: set it in the pause menu's Body tools first.")
	else:
		var tubs := ["stock", "none", "tray"]
		_choice("Back", ["Factory tub", "Nothing (cab-chassis)", "Custom tray"], tubs.find(str(design.get("tub", "stock"))), func(i):
			design.tub = tubs[i]
			_build_ui()
			_changed())
		if str(design.get("tub", "stock")) in ["stock", "swap"]:
			_slider("Tub height (up or down on the rails)", -0.3, 0.6, 0.01, float(design.get("tub_h", 0.0)), func(v): design.tub_h = v; _changed())
		if str(design.get("tub", "")) == "tray":
			var tc := TrayGen.cfg_of(design)
			design.tray = tc
			_choice("Tray", ["Alloy (checker plate)", "Steel (timber deck)"], 0 if tc.type == "alloy" else 1, func(i): tc.type = "alloy" if i == 0 else "steel"; _changed())
			_slider("Length (0 = fit the chassis)", 0.0, 3.2, 0.05, float(tc.len), func(v): tc.len = v; _changed())
			_slider("Width (0 = fit the body)", 0.0, 2.2, 0.02, float(tc.wid), func(v): tc.wid = v; _changed())
			_slider("Height (up or down on the rails)", -0.3, 0.6, 0.01, float(tc.get("height", 0.0)), func(v): tc.height = v; _changed())
			_check("Headboard", tc.head, func(v): tc.head = v; _changed())
			_check("Ladder rack over the cab", tc.rack, func(v): tc.rack = v; _changed())
			_check("Drop sides (they hinge)", tc.sides, func(v): tc.sides = v; _changed())
			_choice("Toolboxes", ["None", "Under-tray boxes", "Double tapered", "Gullwing box"], TrayGen.BOXES.find(str(tc.boxes)), func(i): tc.boxes = TrayGen.BOXES[i]; _changed())
			_check("Marine carpet in the gullwing", tc.carpet, func(v): tc.carpet = v; _changed())
			_check("Spare wheel carrier", tc.spare, func(v): tc.spare = v; _changed())
			_check("Water tank", tc.tank, func(v): tc.tank = v; _changed())
			_check("Jerry can holders", tc.jerry, func(v): tc.jerry = v; _changed())
			_check("Canopy (lift-up doors)", tc.canopy, func(v): tc.canopy = v; _changed())
			_choice("Tail lights", ["Plain round", "Square LED bars", "Sequential indicators", "Recessed in the bar"], TrayGen.LIGHTS.find(str(tc.lights)), func(i): tc.lights = TrayGen.LIGHTS[i]; _changed())
	# --- chassis
	_title("Chassis")
	var fr: Dictionary = design.frame
	_slider("Frame length (m)", 2.5, 10.0, 0.05, fr.len, func(v): fr.len = v; _changed())
	_slider("Frame centre (m)", -3.0, 3.0, 0.05, fr.z, func(v): fr.z = v; _changed())
	_slider("Rail spacing (m)", 0.6, 1.4, 0.01, fr.width, func(v): fr.width = v; _changed())
	_slider("Body height over the axles (m)", -1.2, 0.6, 0.01, design.ride, func(v): design.ride = v; _changed())
	_slider("Kerb mass (kg)", 600.0, 9000.0, 10.0, design.mass, func(v): design.mass = v; _changed())
	_slider("Weight on the front axle", 0.3, 0.75, 0.01, design.front_share, func(v): design.front_share = v; _changed())
	# --- driveline
	_title("Driveline")
	# 0.2.55: the engine is built from the kit
	if not design.has("kit"): design["kit"] = EngineKit.stock(Car.catalog().get(design.cab, {}))
	var k: Dictionary = design.kit
	var pb := EngineKit.parse_block(str(k.get("block", "")))
	if pb.is_empty(): pb = ["i6", false]
	var lays: Array = EngineKit.BLOCKS.keys()
	var ph := EngineKit.parse_head(str((k.get("heads", [""]) as Array)[0])) if not (k.get("heads", []) as Array).is_empty() and str(k.heads[0]) != "" else [6, "push", "med"]
	var fs := str(k.get("fuel", "ef_carby")).trim_prefix("ef_")
	if not EngineKit.FUELS.has(fs): fs = "carby"
	var remake := func(lay: String, big: bool, vt: String, comp: String, fuel: String) -> void:
		var tune: Dictionary = k.get("tune", {})
		design.kit = EngineKit.make(lay, big, vt, comp, fuel, bool(k.get("alt", true)))
		design.kit.tune = tune
		design.kit.rolled = true
		_build_ui()
		_changed()
	_note("Engine: %s  ·  %s" % [EngineKit.describe(k), ("[!] " + EngineKit.fault(k)) if EngineKit.fault(k) != "" else "runs"])
	_choice("Block", lays.map(func(l): return EngineKit.BLOCKS[l].name), lays.find(pb[0]), func(i): remake.call(lays[i], pb[1], ph[1], ph[2], fs))
	_choice("Block size", ["Small", "Big"], 1 if pb[1] else 0, func(i): remake.call(pb[0], i == 1, ph[1], ph[2], fs))
	var vts: Array = EngineKit.VALVETRAIN.keys()
	_choice("Heads", vts.map(func(v): return EngineKit.VALVETRAIN[v].name), vts.find(ph[1]), func(i): remake.call(pb[0], pb[1], vts[i], ph[2], fs))
	var comps: Array = EngineKit.COMP.keys()
	_choice("Compression", comps.map(func(c): return EngineKit.COMP[c].name), comps.find(ph[2]), func(i): remake.call(pb[0], pb[1], ph[1], comps[i], fs))
	var fls: Array = EngineKit.FUELS.keys()
	_choice("Fuel system", fls.map(func(f): return EngineKit.FUELS[f].name), fls.find(fs), func(i): remake.call(pb[0], pb[1], ph[1], ph[2], fls[i]))
	_check("Alternator", bool(k.get("alt", true)), func(v): k.alt = v; _changed())
	var boxes: Array = VehicleSpecs.GEARBOXES.keys()
	_choice("Gearbox", boxes.map(func(k): return VehicleSpecs.GEARBOXES[k].name), boxes.find(design.gearbox), func(i): design.gearbox = boxes[i]; _changed())
	_slider("Diff ratio (final drive)", 2.5, 6.5, 0.01, design.final, func(v): design.final = v; _changed())
	# --- wheels and tyres
	_title("Wheels")
	var wkeys: Array = VehicleRig.WHEEL_MODELS.keys()
	_choice("Wheels", wkeys.map(func(k): return VehicleRig.WHEEL_MODELS[k].name), wkeys.find(str(design.get("wheel_model", "stock"))), func(i):
		# 0.2.65: the whole car's wheels: axles that came with their own (a catalog body's cut-off wheels) follow it
		design.wheel_model = wkeys[i]
		for ax in design.axles: ax.wheel_model = ""
		_changed())
	_slider("Tyre pressure (psi)", 12.0, 50.0, 1.0, float(design.get("tyre_psi", 32.0)), func(v): design.tyre_psi = v; _changed())
	# --- axles
	_title("Axles")
	var row := HBoxContainer.new()
	panel.add_child(row)
	var add := Button.new()
	add.text = "+ Add axle"
	add.pressed.connect(func():
		var last: Dictionary = design.axles[-1].duplicate(true)
		last.z = float(last.z) - 1.35
		last.steer = false
		design.axles.append(last)
		_build_ui()
		_changed())
	row.add_child(add)
	var rem := Button.new()
	rem.text = "- Remove last"
	rem.disabled = design.axles.size() <= 2
	rem.pressed.connect(func():
		design.axles.pop_back()
		_build_ui()
		_changed())
	row.add_child(rem)
	# 0.2.59: match settings across every axle, so they don't all have to be set by hand
	if not design.has("match"): design["match"] = {}
	var mt: Dictionary = design.match
	_note("Same on every axle (tick, then change it on any axle):")
	for g in [["wheels", "Wheels (tyre size and width)"], ["track", "Track width"], ["height", "Ride height"], ["springs", "Springs and dampers"]]:
		var key: String = g[0]
		_check(g[1], bool(mt.get(key, false)), func(v):
			mt[key] = v
			if v:
				# everyone takes the front axle's values
				var a0: Dictionary = design.axles[0]
				for f in MATCH:
					if MATCH[f] == key:
						for b in design.axles: b[f] = a0.get(f, 0.0)
				_build_ui()
				_changed())
	axle_tabs = TabContainer.new()
	axle_tabs.custom_minimum_size = Vector2(0, 680)
	panel.add_child(axle_tabs)
	var tc := axle_tabs
	axle_tabs.tab_changed.connect(func(t: int):
		# 0.2.61: only the live tab strip (the old one fires as it's freed), and never past the last tab
		if tc != axle_tabs or not _match_dirty: return
		_match_dirty = false
		_build_ui()
		if is_instance_valid(axle_tabs) and t >= 0 and t < axle_tabs.get_tab_count(): axle_tabs.current_tab = t)
	for ai in design.axles.size():
		_axle_page(ai)
	# --- save / load / go
	_title("Your builds")
	name_edit = LineEdit.new()
	name_edit.placeholder_text = "name this build"
	name_edit.text = str(design.get("title", ""))
	panel.add_child(name_edit)
	var r2 := HBoxContainer.new()
	panel.add_child(r2)
	var save := Button.new()
	save.text = "Save build"
	save.pressed.connect(_save)
	r2.add_child(save)
	load_opt = OptionButton.new()
	load_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r2.add_child(load_opt)
	_refresh_saves()
	load_opt.item_selected.connect(func(i):
		if i <= 0: return
		var d = JSON.parse_string(FileAccess.get_file_as_string(DIR + load_opt.get_item_text(i) + ".json"))
		if d is Dictionary:
			design = d
			_build_ui()
			_changed())
	var go := Button.new()
	go.text = "DRIVE IT"
	go.custom_minimum_size = Vector2(0, 48)
	go.pressed.connect(drive)
	panel.add_child(go)
	var cl := Button.new()
	cl.text = "Close"
	cl.pressed.connect(close)
	panel.add_child(cl)

const MATCH := {"tyre_r": "wheels", "tyre_w": "wheels", "track": "track", "lift": "height", "freq": "springs", "travel": "springs", "zeta_b": "springs", "zeta_r": "springs", "arb": "springs"}
var _match_dirty := false
## Set an axle value; with its group matched, every axle takes it
func _ax(a: Dictionary, key: String, v) -> void:
	var g: String = MATCH.get(key, "")
	if g != "" and bool(design.get("match", {}).get(g, false)):
		for b in design.axles: b[key] = v
		_match_dirty = true
	else:
		a[key] = v
	_changed()

func _axle_page(ai: int) -> void:
	var a: Dictionary = design.axles[ai]
	var page := VBoxContainer.new()
	page.name = ["Front", "Rear", "Third", "Fourth", "Fifth"][min(ai, 4)] if ai < 2 or design.axles.size() > 2 else "Axle %d" % (ai + 1)
	axle_tabs.add_child(page)
	var old := panel
	panel = page
	_slider("Position (m from centre, + = forward)", -6.0, 4.0, 0.01, a.z, func(v): a.z = v; _changed())
	_choice("Suspension", ["Independent (wishbones)", "Live axle"], 0 if a.type == "ifs" else 1, func(i): a.type = "ifs" if i == 0 else "live"; _changed())
	_choice("Springs", ["Coils", "Leaf packs"], 0 if a.spring == "coil" else 1, func(i): a.spring = "coil" if i == 0 else "leaf"; _changed())
	# 0.2.74: what locates a coil-sprung live axle (leaf packs do it themselves)
	if a.type == "live" and a.spring == "coil":
		var lk := ["4link", "3link", "radius"]
		var cur := lk.find(str(a.get("links", "")))
		if cur < 0: cur = 2 if a.get("steer", false) else 0
		_choice("Links", ["Triangulated 4-link", "3-link + panhard", "Radius arms + panhard"], cur, func(i): a["links"] = lk[i]; _changed())
	_slider("Spring rate (ride frequency, Hz)", 0.8, 2.6, 0.01, a.freq, func(v): _ax(a, "freq", v))
	_slider("Wheel travel (m)", 0.08, 0.5, 0.01, a.travel, func(v): _ax(a, "travel", v))
	_slider("Ride height (lift, m: + raises the body)", -0.15, 0.35, 0.01, float(a.get("lift", 0.0)), func(v): _ax(a, "lift", v))
	_slider("Damping, bump", 0.1, 0.9, 0.01, a.zeta_b, func(v): _ax(a, "zeta_b", v))
	_slider("Damping, rebound", 0.2, 1.2, 0.01, a.zeta_r, func(v): _ax(a, "zeta_r", v))
	_slider("Sway bar (N/m, 0 = none)", 0.0, 40000.0, 500.0, a.arb, func(v): _ax(a, "arb", v))
	_slider("Track (half, m)", 0.5, 1.2, 0.01, a.track, func(v): _ax(a, "track", v))
	# 0.2.120: sized like a tyre's sold: the rolling diameter in inches (a 35 is 35 inches tall) and the width in mm
	# shoulder to shoulder (a 285); the model's put to exactly that size
	_slider("Tyre height (rolling diameter, inches)", 20.0, 47.0, 0.5, float(a.tyre_r) * 2.0 / 0.0254, func(v): _ax(a, "tyre_r", v * 0.0254 * 0.5))
	_slider("Tyre width (mm)", 140.0, 420.0, 5.0, float(a.tyre_w) * 1000.0, func(v): _ax(a, "tyre_w", v / 1000.0))
	_slider("Brake torque (Nm)", 300.0, 6000.0, 50.0, a.brake, func(v): a.brake = v; _changed())
	var wk: Array = [""] + VehicleRig.WHEEL_MODELS.keys()
	_choice("Wheels on this axle", wk.map(func(k): return "Same as the car" if k == "" else VehicleRig.WHEEL_MODELS[k].name), maxi(wk.find(str(a.get("wheel_model", ""))), 0), func(i): a.wheel_model = wk[i]; _changed())
	_check("Steers", a.steer, func(v): a.steer = v; _changed())
	_check("Driven", a.drive, func(v): a.drive = v; _changed())
	_choice("Diff", ["Open", "Limited slip", "Locked"], ["open", "lsd", "locked"].find(a.get("diff", "open")), func(i): a.diff = ["open", "lsd", "locked"][i]; _changed())
	panel = old

func _save() -> void:
	var n := name_edit.text.strip_edges().validate_filename()
	if n == "":
		n = "build_%d" % Time.get_unix_time_from_system()
	design.title = n
	DirAccess.make_dir_recursive_absolute(DIR)
	var f := FileAccess.open(DIR + n + ".json", FileAccess.WRITE)
	f.store_string(JSON.stringify(design, "\t"))
	f.close()
	_refresh_saves()

func _refresh_saves() -> void:
	load_opt.clear()
	load_opt.add_item("Load a build…")
	if DirAccess.dir_exists_absolute(DIR):
		for f in DirAccess.get_files_at(DIR):
			if f.ends_with(".json"):
				load_opt.add_item(f.get_basename())

## Saved builds (for the Forge palette and anything else that wants to spawn one)
static func saved_designs() -> Dictionary:
	var out := {}
	if DirAccess.dir_exists_absolute(DIR):
		for f in DirAccess.get_files_at(DIR):
			if f.ends_with(".json"):
				var d = JSON.parse_string(FileAccess.get_file_as_string(DIR + f))
				if d is Dictionary: out[f.get_basename()] = d
	return out

# ---------------------------------------------------------------- widgets
func _title(t: String) -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 22 if t != "GARAGE" else 34)
	l.add_theme_color_override("font_color", PauseMenu.ACCENT)
	panel.add_child(l)

func _note(t: String) -> void:
	var l := Label.new()
	l.text = t
	l.modulate = Color(1, 1, 1, 0.6)
	l.add_theme_font_size_override("font_size", 13)
	panel.add_child(l)

func _slider(label: String, lo: float, hi: float, step: float, val, cb: Callable) -> void:
	var l := Label.new()
	panel.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = float(val)
	s.custom_minimum_size = Vector2(380, 22)
	var fmt := func(v): l.text = "%s:  %s" % [label, ("%.0f" % v) if step >= 1.0 else ("%.2f" % v)]
	fmt.call(float(val))
	s.value_changed.connect(func(v):
		fmt.call(v)
		cb.call(v))
	panel.add_child(s)

func _choice(label: String, items: Array, sel: int, cb: Callable) -> void:
	var h := HBoxContainer.new()
	var l := Label.new()
	l.text = label
	l.custom_minimum_size = Vector2(110, 0)
	h.add_child(l)
	var o := OptionButton.new()
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for it in items:
		o.add_item(str(it))
	o.select(max(sel, 0))
	o.item_selected.connect(cb)
	h.add_child(o)
	panel.add_child(h)

func _check(label: String, val: bool, cb: Callable) -> void:
	var c := CheckBox.new()
	c.text = label
	c.button_pressed = val
	c.toggled.connect(cb)
	panel.add_child(c)
