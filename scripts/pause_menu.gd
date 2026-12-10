class_name PauseMenu
extends CanvasLayer
## Esc: pauses the game. Resume, Settings (graphics, display, controls, audio), Reset world, Multiplayer (later), Quit.

var main
var root: Control
var home: VBoxContainer
var settings_panel: Control
var open := false
var _building := false
var widgets := {}
var mode_btn: Button
var world_btn: Button
var forge_btn: Button
var garage_btn: Button
var credits_panel: Control
var layout_panel: Control       # 0.2.84: map layouts (save, load, wipe)
var _lay_list: ItemList
var _lay_name: LineEdit
var _lay_status: Label
var _lay_mine: CheckBox
var _confirm: ConfirmationDialog
var _confirm_fn: Callable
var dev_panel: DevPanel          # 0.2.148: the dev tuning panel (F7) and the white room
var dev_room_btn: Button

const ACCENT := Color(0.94, 0.65, 0.23)

func setup(m) -> void:
	main = m
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.theme = _theme()
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.03, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	# left column: title + main buttons
	# 0.2.111: in a scroller (wheel or the bar) so Quit's never off the bottom of a short window
	var sc := ScrollContainer.new()
	sc.anchor_left = 0.0; sc.anchor_right = 0.0; sc.anchor_top = 0.0; sc.anchor_bottom = 1.0
	sc.offset_left = 80.0; sc.offset_right = 80.0 + 360.0; sc.offset_top = 60.0; sc.offset_bottom = -30.0
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	root.add_child(sc)
	home = VBoxContainer.new()
	home.custom_minimum_size = Vector2(330, 0)
	home.add_theme_constant_override("separation", 10)
	sc.add_child(home)
	var title := Label.new()
	title.text = "WASTELAND"
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", ACCENT)
	home.add_child(title)
	var ver := Label.new()
	ver.text = "v%s%s" % [Boot.version, ("  ·  %d patches" % Boot.patches_loaded.size()) if Boot.patches_loaded.size() else ""]
	ver.modulate = Color(1, 1, 1, 0.6)
	home.add_child(ver)
	home.add_child(_spacer(24))
	_btn(home, "Resume", close)
	_btn(home, "Settings", func(): settings_panel.visible = not settings_panel.visible; layout_panel.visible = false)
	_btn(home, "Your survivor (body and looks)", func(): main.char_screen.show_screen())
	# 0.2.102: how to survive, and the hints on or off (turning them on shows them all again)
	_btn(home, "Field guide: how to survive  (J)", func(): close(); if main.field_guide: main.field_guide.show_guide())
	var hb_ := _btn(home, "", func(): pass)
	var hint_txt := func(): return "Survival hints:  " + ("ON" if Settings.v.get("hints", true) != false else "OFF")
	hb_.text = hint_txt.call()
	hb_.pressed.connect(func():
		var on: bool = Settings.v.get("hints", true) == false
		Settings.v["hints"] = on
		if on: Settings.v["hints_seen"] = []
		Settings.save()
		hb_.text = hint_txt.call())
	mode_btn = _btn(home, "", _toggle_mode)
	# 0.2.91: the full towns or the empty map (reloads the world)
	# 0.2.102: three worlds: Kinsale Island, the Tweed with its towns, the Tweed empty
	world_btn = _btn(home, "", func():
		if WorldDef.magnetic():
			Settings.set_value("world", "tropic")
		elif WorldDef.tropic():
			Settings.set_value("world", "tweed"); Settings.set_value("world_kind", "full")
		elif str(Settings.get_v("world_kind")) != "empty":
			Settings.set_value("world_kind", "empty")
		else:
			Settings.set_value("world", "magnetic")
		main.reset_world())
	forge_btn = _btn(home, "Forge mode  (Z)", func(): close(); main.forge.toggle())
	garage_btn = _btn(home, "Garage: build a vehicle", func():
		close()
		if main.forge.active: main.forge.toggle()
		main.garage.show_garage())
	_btn(home, "Body tools: tub and bonnet lines", func():
		close()
		if main.forge.active: main.forge.toggle()
		main.body_tools.show_tools())
	_btn(home, "Map layout: save, load, wipe", func():
		layout_panel.visible = not layout_panel.visible
		settings_panel.visible = false; credits_panel.visible = false
		_refresh_layouts())
	_btn(home, "Reset world", func(): main.reset_world())
	_btn(home, "Multiplayer (LAN)", func():
		mp_panel.visible = not mp_panel.visible
		main.net.listen_for_games(mp_panel.visible)
		_refresh_mp())
	_btn(home, "Benchmark (about 2 minutes)", func(): close(); main.benchmark.start())
	# 0.2.148 (the user: "a Dev test white room (accessible from dev options in pause menu)")
	var dl := Label.new()
	dl.text = "Dev options"
	dl.add_theme_color_override("font_color", ACCENT)
	home.add_child(dl)
	dev_room_btn = _btn(home, "", func():
		close()
		if DevRoom.on: DevRoom.leave()
		else:
			DevRoom.enter(main)
			if DevRoom.on: dev_panel.open_panel())
	_btn(home, "Tuning: ragdolls, balance, weapons  (F7)", func(): close(); dev_panel.open_panel())
	_btn(home, "Credits", func(): credits_panel.visible = not credits_panel.visible; layout_panel.visible = false)
	_btn(home, "Quit to desktop", func(): get_tree().quit())
	_build_credits()
	_build_layouts()
	_build_settings()
	_build_mp()
	root.visible = false
	dev_panel = DevPanel.new()
	dev_panel.name = "DevPanel"
	dev_panel.setup(m)
	m.add_child(dev_panel)

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("menu"):
		if main.forge.active and main.forge.palette_open:
			return      # Forge closes its own palette first
		if open: close()
		else: show_menu()
		get_viewport().set_input_as_handled()

func _toggle_mode() -> void:
	Settings.set_value("game_mode", "survival" if Settings.creative() else "creative")
	if not Settings.creative():
		Settings.set_value("god_mode", false)
		if main.forge.active:
			main.forge.toggle()
	_refresh_mode()

func _refresh_mode() -> void:
	mode_btn.text = "Mode:  " + ("CREATIVE  (Forge on)" if Settings.creative() else "SURVIVAL  (no Forge)")
	if world_btn:
		if WorldDef.magnetic(): world_btn.text = "World:  MAGNETIC ISLAND  ->  switch to Kinsale Island"
		elif WorldDef.tropic(): world_btn.text = "World:  KINSALE ISLAND  ->  switch to the Tweed Valley (towns)"
		elif str(Settings.get_v("world_kind")) == "empty": world_btn.text = "World:  TWEED, EMPTY  ->  switch to Magnetic Island"
		else: world_btn.text = "World:  TWEED, FULL TOWNS  ->  switch to the Tweed empty"
	forge_btn.disabled = not Settings.creative()
	garage_btn.disabled = not Settings.creative()

func show_menu() -> void:
	_refresh_mode()
	if dev_panel and dev_panel.open: dev_panel.close_panel()
	if dev_room_btn: dev_room_btn.text = "Leave the white test room" if DevRoom.on else "White test room (invincible zombies)"
	open = true
	root.visible = true
	settings_panel.visible = false
	layout_panel.visible = false
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func close() -> void:
	open = false
	root.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Settings.save()

# ---------------------------------------------------------------- settings
func _build_settings() -> void:
	settings_panel = PanelContainer.new()
	settings_panel.position = Vector2(460, 90)
	settings_panel.custom_minimum_size = Vector2(760, 820)
	root.add_child(settings_panel)
	var tabs := TabContainer.new()
	settings_panel.add_child(tabs)
	var g := _page(tabs, "Graphics")
	var row := HBoxContainer.new()
	var lab := Label.new()
	lab.text = "Preset"
	lab.custom_minimum_size.x = 240
	row.add_child(lab)
	for p in ["Low", "Medium", "High", "Ultra"]:
		var b := Button.new()
		b.text = p
		b.toggle_mode = true
		b.pressed.connect(func(): Settings.apply_preset(p); _refresh())
		row.add_child(b)
		widgets["preset_" + p] = b
	g.add_child(row)
	_slider(g, "render_scale", "Render scale", 0.5, 1.0, 0.05, "%d%%", 100.0)
	_option(g, "upscaler", "Upscaler", ["Bilinear", "AMD FSR 1", "AMD FSR 2 (sharp TAA)"])
	_option(g, "aa", "Anti-aliasing", ["Off", "FXAA", "TAA", "TAA + FXAA"])
	_slider(g, "view_distance", "View distance", 4000, 32000, 1000, "%d km", 0.001)
	_slider(g, "tree_distance", "Tree distance", 300, 1500, 50, "%d m")
	_slider(g, "grass_distance", "Grass distance", 20, 120, 5, "%d m")
	_slider(g, "grass_density", "Grass and scrub density", 0.25, 1.5, 0.05, "%d%%", 100.0)
	_check(g, "grass_blades", "Blade grass (0.2.147: its own switch, whatever the grass distance)")
	_option(g, "shadow_quality", "Shadow quality", ["Low", "Medium", "High", "Ultra"])
	_slider(g, "shadow_distance", "Shadow distance", 100, 800, 20, "%d m")
	_check(g, "ssao", "Ambient occlusion (SSAO)")
	_check(g, "ssil", "Bounce light (SSIL)")
	_check(g, "gi", "Global illumination (SDFGI, heavy)")
	_check(g, "ssr", "Screen-space reflections")
	_check(g, "volumetric_fog", "Volumetric fog and light shafts")
	_check(g, "glow", "Bloom")
	_check(g, "heat_haze", "Heat haze")
	_slider(g, "brightness", "Brightness", 0.6, 1.6, 0.05, "%d%%", 100.0)
	var d := _page(tabs, "Display")
	_option(d, "window_mode", "Window", ["Windowed", "Borderless fullscreen", "Fullscreen"])
	_check(d, "vsync", "V-sync")
	_option(d, "fps_cap", "Frame-rate cap", ["Unlimited", "30", "60", "120", "144"], [0, 30, 60, 120, 144])
	_slider(d, "fov", "Field of view", 55, 100, 1, "%d°")
	_check(d, "show_fps", "Show FPS and position")
	_check(d, "occlusion", "Occlusion culling (houses hide what's behind them: fewer draw calls in town)")
	var c := _page(tabs, "Controls")
	_slider(c, "motion_sensitivity", "Mouse sensitivity", 0.2, 3.0, 0.05, "%.2f", 1.0, true)
	_check(c, "invert_y", "Invert mouse Y")
	_check(c, "traction_foot", "Feather the throttle (W won't spin the tyres; Shift+W floors it)")
	_check(c, "drift_assist", "Drift assist (the front wheels follow a slide)")
	var keys := Label.new()
	keys.text = "On foot: WASD · Shift sprint · Ctrl/C crouch · Space jump · V shoulder / first person · F get in or out\nDriving: W gas (Shift+W floors it) · S brake (Shift+S stomps) · Space handbrake · Q / E gears (P R N D) · L lights · V cab view · [ ] seat height\nForge: Z in · in the Forge Z undo, hold Z back out · hold X spawn menu (click to spawn where you aim) · Tab palette stays open · 1 place · 2 phys gun (hold E + mouse turns it, Shift snaps) · 3 delete · 4 terrain · Ctrl+S save"
	keys.autowrap_mode = TextServer.AUTOWRAP_WORD
	keys.modulate = Color(1, 1, 1, 0.75)
	c.add_child(keys)
	var a := _page(tabs, "Audio")
	_slider(a, "master_volume", "Master volume", 0.0, 1.0, 0.05, "%d%%", 100.0)
	settings_panel.visible = false
	_refresh()

func _page(tabs: TabContainer, name: String) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.name = name
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	sc.add_child(v)
	tabs.add_child(sc)
	return v

func _row(parent: Control, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = text
	l.custom_minimum_size.x = 300
	row.add_child(l)
	parent.add_child(row)
	return row

func _slider(parent: Control, key: String, text: String, lo: float, hi: float, step: float, fmt: String, mul := 1.0, floaty := false) -> void:
	var row := _row(parent, text)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.custom_minimum_size.x = 300
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var val := Label.new()
	val.custom_minimum_size.x = 80
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	s.value_changed.connect(func(x):
		val.text = fmt % (x * mul) if floaty else fmt % roundi(x * mul)
		if not _building: Settings.set_value(key, x); _refresh_presets())
	row.add_child(s)
	row.add_child(val)
	widgets[key] = s

func _option(parent: Control, key: String, text: String, items: Array, values: Array = []) -> void:
	var row := _row(parent, text)
	var o := OptionButton.new()
	for it in items: o.add_item(it)
	o.custom_minimum_size.x = 300
	o.item_selected.connect(func(i): if not _building: Settings.set_value(key, values[i] if values.size() else i); _refresh_presets())
	row.add_child(o)
	widgets[key] = [o, values]

func _check(parent: Control, key: String, text: String) -> void:
	var cb := CheckButton.new()
	cb.text = text
	cb.toggled.connect(func(on): if not _building: Settings.set_value(key, on); _refresh_presets())
	parent.add_child(cb)
	widgets[key] = cb

func _refresh() -> void:
	_building = true
	for k in widgets:
		if k.begins_with("preset_"): continue
		var w = widgets[k]
		var val = Settings.get_v(k)
		if w is HSlider: w.value = float(val); w.value_changed.emit(w.value)
		elif w is CheckButton: w.button_pressed = bool(val)
		elif w is Array:
			var vals: Array = w[1]
			w[0].select(vals.find(int(val)) if vals.size() else int(val))
	_building = false
	_refresh_presets()

func _refresh_presets() -> void:
	for p in ["Low", "Medium", "High", "Ultra"]:
		widgets["preset_" + p].set_pressed_no_signal(Settings.get_v("preset") == p)

# ---------------------------------------------------------------- LAN multiplayer
var mp_panel: PanelContainer
var mp_status: Label
var mp_games: VBoxContainer
var mp_name: LineEdit
var mp_ip: LineEdit
var mp_leave: Button

func _build_mp() -> void:
	mp_panel = PanelContainer.new()
	mp_panel.position = Vector2(440, 140)
	mp_panel.custom_minimum_size = Vector2(560, 0)
	mp_panel.visible = false
	root.add_child(mp_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	mp_panel.add_child(v)
	var t := Label.new()
	t.text = "MULTIPLAYER  ·  LAN"
	t.add_theme_color_override("font_color", ACCENT)
	v.add_child(t)
	var r1 := _row(v, "Your name")
	mp_name = LineEdit.new()
	mp_name.text = main.net.my_name
	mp_name.custom_minimum_size = Vector2(260, 0)
	mp_name.text_changed.connect(func(x): main.net.my_name = x if x.strip_edges() != "" else "Survivor")
	r1.add_child(mp_name)
	_btn(v, "Host a game on this network", func(): main.net.my_name = mp_name.text; main.net.host(); _refresh_mp())
	var gl := Label.new()
	gl.text = "Games on your network (click to join):"
	gl.modulate = Color(1, 1, 1, 0.7)
	v.add_child(gl)
	mp_games = VBoxContainer.new()
	v.add_child(mp_games)
	var r2 := _row(v, "Or join by address")
	mp_ip = LineEdit.new()
	mp_ip.placeholder_text = "192.168.1.20"
	mp_ip.custom_minimum_size = Vector2(200, 0)
	r2.add_child(mp_ip)
	var jb := Button.new()
	jb.text = "Join"
	jb.pressed.connect(func(): main.net.my_name = mp_name.text; main.net.join(mp_ip.text); _refresh_mp())
	r2.add_child(jb)
	mp_leave = _btn(v, "Leave / stop hosting", func(): main.net.leave(); _refresh_mp())
	mp_status = Label.new()
	mp_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mp_status.custom_minimum_size = Vector2(520, 0)
	v.add_child(mp_status)
	var note := Label.new()
	note.text = "Everyone needs the same version (the launcher keeps you up to date). The host runs the zombies and scavs; loot and inventories stay your own. Windows may ask to let Wasteland through the firewall: allow it on private networks."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(520, 0)
	note.modulate = Color(1, 1, 1, 0.55)
	v.add_child(note)
	main.net.changed.connect(_refresh_mp)

func _refresh_mp() -> void:
	if mp_panel == null:
		return
	for c in mp_games.get_children(): c.queue_free()
	for ip in main.net.found:
		var g: Dictionary = main.net.found[ip]
		var b := Button.new()
		b.text = "%s's game  ·  %d playing  ·  v%s  ·  %s" % [g.name, g.players, g.version, ip]
		b.disabled = main.net.online() or str(g.version) != Boot.version
		b.pressed.connect(func(): main.net.my_name = mp_name.text; main.net.join(ip); _refresh_mp())
		mp_games.add_child(b)
	if main.net.found.is_empty():
		var l := Label.new()
		l.text = "  (none heard yet)"
		l.modulate = Color(1, 1, 1, 0.45)
		mp_games.add_child(l)
	var who := ""
	if main.net.online():
		var ns: Array = [main.net.my_name + " (you)"]
		for id in main.net.names: ns.append(main.net.names[id])
		who = "\nPlaying: " + ", ".join(ns)
	mp_status.text = main.net.status + who
	mp_leave.disabled = not main.net.online()

func _build_credits() -> void:
	credits_panel = PanelContainer.new()
	credits_panel.position = Vector2(460, 140)
	credits_panel.custom_minimum_size = Vector2(760, 500)
	credits_panel.visible = false
	root.add_child(credits_panel)
	var t := RichTextLabel.new()
	t.bbcode_enabled = true
	t.fit_content = false
	t.scroll_active = true
	t.custom_minimum_size = Vector2(740, 480)
	var s := "[b]Credits[/b]\n\nGuns, zombies, animals and animations from Sketchfab (CC BY 4.0):\n"
	var c = JSON.parse_string(FileAccess.get_file_as_string("res://assets/credits.json"))
	if c is Dictionary:
		for k in c:
			s += "  • %s by %s\n" % [c[k].title, c[k].author]
	s += "\nTextures, grass and props: Poly Haven (CC0).\nCharacters: Meshy, animated with Mixamo.\nEngine: Godot (MIT), terrain: Terrain3D (MIT), physics: Jolt (MIT).\nEngine, gun and creature sounds: synthesised for this game.\n\nMap data: roads, towns and buildings © OpenStreetMap contributors (ODbL); building outlines from Microsoft Global ML Building Footprints via Overture Maps Foundation (ODbL)."
	t.text = s
	credits_panel.add_child(t)

# ---------------------------------------------------------------- 0.2.84: map layouts
func _build_layouts() -> void:
	layout_panel = PanelContainer.new()
	layout_panel.position = Vector2(460, 140)
	layout_panel.custom_minimum_size = Vector2(700, 0)
	layout_panel.visible = false
	root.add_child(layout_panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	layout_panel.add_child(vb)
	var head := func(t: String) -> void:
		var l := Label.new(); l.text = t
		l.add_theme_font_size_override("font_size", 22)
		l.add_theme_color_override("font_color", ACCENT)
		vb.add_child(l)
	head.call("Save the map as it is now")
	var note := Label.new()
	note.text = "Everything: the map's own buildings and roads as you've left them, and all you've built and placed in the Forge."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(680, 0)
	note.modulate = Color(1, 1, 1, 0.75)
	vb.add_child(note)
	var hb := HBoxContainer.new(); vb.add_child(hb)
	_lay_name = LineEdit.new()
	_lay_name.placeholder_text = "name (e.g. original map, my town v1)"
	_lay_name.custom_minimum_size = Vector2(420, 44)
	hb.add_child(_lay_name)
	var sv := Button.new(); sv.text = "Save layout"; sv.custom_minimum_size = Vector2(200, 44)
	sv.pressed.connect(func():
		var n: String = main.forge.fw.save_layout(_lay_name.text)
		_lay_status.text = "Saved as \"%s\"" % n
		_refresh_layouts())
	hb.add_child(sv)
	head.call("Saved layouts")
	_lay_list = ItemList.new()
	_lay_list.custom_minimum_size = Vector2(680, 150)
	vb.add_child(_lay_list)
	var hb2 := HBoxContainer.new(); vb.add_child(hb2)
	var ld := Button.new(); ld.text = "Load it (the world starts again)"; ld.custom_minimum_size = Vector2(330, 44)
	ld.pressed.connect(func():
		var sel := _lay_list.get_selected_items()
		if sel.is_empty(): _lay_status.text = "Pick one in the list first"; return
		var n := _lay_list.get_item_text(sel[0])
		_ask("Load \"%s\"? What's on the map now is replaced (save it first if you want to keep it)." % n, func():
			close(); main.forge.fw.load_layout(n)))
	hb2.add_child(ld)
	var dl := Button.new(); dl.text = "Delete it"; dl.custom_minimum_size = Vector2(160, 44)
	dl.pressed.connect(func():
		var sel := _lay_list.get_selected_items()
		if sel.is_empty(): return
		var n := _lay_list.get_item_text(sel[0])
		_ask("Delete the saved layout \"%s\"?" % n, func():
			DirAccess.remove_absolute(ProjectSettings.globalize_path(ForgeWorld.layouts_dir() + "/" + n + ".json"))
			_refresh_layouts()))
	hb2.add_child(dl)
	head.call("Wipe the slate")
	_lay_mine = CheckBox.new()
	_lay_mine.text = "and the buildings I made in the Forge"
	vb.add_child(_lay_mine)
	var hb3 := HBoxContainer.new(); vb.add_child(hb3)
	var wb := Button.new(); wb.text = "Wipe all the buildings"; wb.custom_minimum_size = Vector2(330, 44)
	wb.pressed.connect(func():
		_ask("Take every one of the map's buildings away%s? Save a layout first if you might want them back (\"Back to the original map\" also brings them back)." % (" and yours" if _lay_mine.button_pressed else ""), func():
			var n: int = main.forge.fw.wipe_buildings(_lay_mine.button_pressed)
			_lay_status.text = "%d buildings taken away. Bare land to build on." % n))
	hb3.add_child(wb)
	var ws := Button.new(); ws.text = "Wipe the local streets"; ws.custom_minimum_size = Vector2(330, 44)
	ws.pressed.connect(func():
		_ask("Take away every local street, with the town kerbs, footpaths and driveways? Highways and main roads stay.", func():
			var n: int = main.forge.fw.wipe_streets()
			_lay_status.text = "%d local streets taken away; highways and main roads stay." % n))
	hb3.add_child(ws)
	var og := Button.new(); og.text = "Back to the original map"; og.custom_minimum_size = Vector2(330, 44)
	og.pressed.connect(func():
		_ask("Go back to the map as it came? Everything you've built, placed and taken away goes (it's saved first as the layout \"before going back to the original\").", func():
			close(); main.forge.fw.restore_original()))
	vb.add_child(og)
	_lay_status = Label.new()
	_lay_status.modulate = Color(0.7, 1.0, 0.7)
	vb.add_child(_lay_status)
	_confirm = ConfirmationDialog.new()
	_confirm.process_mode = Node.PROCESS_MODE_ALWAYS
	_confirm.confirmed.connect(func(): if _confirm_fn.is_valid(): _confirm_fn.call())
	root.add_child(_confirm)

func _ask(text: String, fn: Callable) -> void:
	_confirm.dialog_text = text
	_confirm.dialog_autowrap = true
	_confirm.size = Vector2i(560, 200)
	_confirm_fn = fn
	_confirm.popup_centered()

func _refresh_layouts() -> void:
	if _lay_list == null: return
	_lay_list.clear()
	for n in ForgeWorld.layouts(): _lay_list.add_item(n)

func _btn(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(300, 46)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func _spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = h
	return c

func _theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 18
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.07, 0.06, 0.88)
	sb.border_color = Color(1, 0.9, 0.75, 0.18)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(14)
	t.set_stylebox("panel", "PanelContainer", sb)
	var bn := StyleBoxFlat.new()
	bn.bg_color = Color(0.12, 0.1, 0.08, 0.85)
	bn.border_color = Color(1, 0.9, 0.75, 0.2)
	bn.set_border_width_all(1)
	bn.set_corner_radius_all(3)
	bn.content_margin_left = 16
	bn.content_margin_right = 16
	var bh := bn.duplicate()
	bh.bg_color = Color(0.22, 0.16, 0.1, 0.95)
	bh.border_color = ACCENT
	var bp := bn.duplicate()
	bp.bg_color = ACCENT.darkened(0.25)
	for cls in ["Button", "OptionButton"]:
		t.set_stylebox("normal", cls, bn)
		t.set_stylebox("hover", cls, bh)
		t.set_stylebox("pressed", cls, bp)
		t.set_stylebox("focus", cls, bh)
	t.set_color("font_color", "Label", Color(0.98, 0.93, 0.85))
	return t
