class_name DevPanel
extends CanvasLayer
## 0.2.148: the dev tuning panel (F7, or Esc > Dev options): every number in Tune as a slider, the weapon in your
## hands and its own numbers, and in the dev room its zombies (how many, which kind, can they die, stand still or
## come at you, can they hurt you), slow motion, respawn and clear the gore. Changes apply at once and are saved as
## you go; "Copy all" puts what you've changed on the clipboard to paste into a chat.
## 0.2.149: in the white room it sets the room's numbers (only the room uses them) and "Use these in the game" puts
## them in the game; out in the world it sets the game's. Each section folds up (click its name).

var main
var root: Control
var box: VBoxContainer
var room_box: VBoxContainer
var room_btn: Button
var status: Label
var sliders := {}                        # Tune key -> [HSlider, value Label]
var w_pick: OptionButton
var w_ids: Array = []
var w_sliders := {}                      # weapon key -> [HSlider, value Label]
var w_cur := ""
var _building := false
var _save_t := -1.0
var open := false
var sub: Label
var room_row: HBoxContainer
var pending: Label
var _pend_t := 0.0
static var _unfolded := {"The white room": true, "The weapon": true}

func setup(m) -> void:
	main = m
	layer = 19
	process_mode = Node.PROCESS_MODE_ALWAYS

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and (e as InputEventKey).keycode == KEY_F7:
		if get_tree().paused: return
		if open: close_panel()
		else: open_panel()
		get_viewport().set_input_as_handled()

func _process(dt: float) -> void:
	if _save_t >= 0.0:
		_save_t -= dt
		if _save_t < 0.0: Tune.save()
	if open and pending and DevRoom.on:
		_pend_t -= dt
		if _pend_t <= 0.0:
			_pend_t = 0.4
			var d := Tune.room_differs()
			pending.text = "These aren't in the game yet" if d else "Same as the game's"
			pending.add_theme_color_override("font_color", Color(1.0, 0.75, 0.3) if d else Color(1, 1, 1, 0.5))
	if open and room_box:
		room_box.visible = DevRoom.on
		room_row.visible = DevRoom.on
		pending.visible = DevRoom.on
		room_btn.text = "Leave the white room" if DevRoom.on else "Go to the white room"

func open_panel() -> void:
	if root == null: _build()
	open = true
	root.visible = true
	_refresh()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func close_panel() -> void:
	open = false
	if root: root.visible = false
	Tune.save()
	if not get_tree().paused: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# ------------------------------------------------------------------------------------------------ building it
func _build() -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if main.pause_menu and main.pause_menu.root: root.theme = main.pause_menu.root.theme
	add_child(root)
	var pc := PanelContainer.new()
	pc.anchor_left = 1.0; pc.anchor_right = 1.0; pc.anchor_top = 0.0; pc.anchor_bottom = 1.0
	pc.offset_left = -520.0; pc.offset_right = -12.0; pc.offset_top = 12.0; pc.offset_bottom = -12.0
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.05, 0.88)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 14; sb.content_margin_right = 14; sb.content_margin_top = 10; sb.content_margin_bottom = 10
	pc.add_theme_stylebox_override("panel", sb)
	root.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	pc.add_child(v)
	var t := Label.new()
	t.text = "DEV TUNING   (F7 closes)"
	t.add_theme_font_size_override("font_size", 22)
	t.add_theme_color_override("font_color", PauseMenu.ACCENT)
	v.add_child(t)
	sub = Label.new()
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.add_theme_font_size_override("font_size", 13)
	sub.modulate = Color(1, 1, 1, 0.7)
	v.add_child(sub)
	var row := HBoxContainer.new()
	v.add_child(row)
	room_btn = _button(row, "Go to the white room", func():
		if DevRoom.on: DevRoom.leave()
		else: DevRoom.enter(main)
		_refresh())
	_button(row, "Copy all", func():
		DisplayServer.clipboard_set(Tune.dump())
		status.text = "Copied what you've changed: paste it in the chat")
	_button(row, "Reset all", func():
		Tune.reset()
		Tune.save()
		_refresh()
		status.text = "The room's numbers back as shipped (Use these in the game to put that in too)" if DevRoom.on else "Everything back as shipped")
	# 0.2.149 (the user: "that I can import into the game from the dev room once I'm happy")
	room_row = HBoxContainer.new()
	v.add_child(room_row)
	_button(room_row, "Use these in the game", func():
		Tune.room_to_game()
		_refresh()
		status.text = "In the game now: out in the world it plays with these")
	_button(room_row, "Load the game's", func():
		Tune.game_to_room()
		_refresh()
		status.text = "The room's back to what the game has")
	pending = Label.new()           # (its own line: beside the buttons it pushed the panel off the screen)
	pending.add_theme_font_size_override("font_size", 13)
	v.add_child(pending)
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.add_theme_font_size_override("font_size", 13)
	status.add_theme_color_override("font_color", PauseMenu.ACCENT)
	v.add_child(status)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	box = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 4)
	sc.add_child(box)
	_build_room()
	_build_weapons()
	for g in Tune.groups(): _build_group(g)

func _build_room() -> void:
	room_box = VBoxContainer.new()
	room_box.add_theme_constant_override("separation", 4)
	box.add_child(room_box)
	var rb := _header(room_box, "The white room", func():
		var r := DevRoom.inst
		if r == null: return
		r.z_count = 1; r.z_type = "random"; r.can_die = false; r.hold = false
		DevRoom.hurt_me = false
		Engine.time_scale = 1.0
		r.respawn()
		_refresh())
	var hr := HBoxContainer.new()
	rb.add_child(hr)
	var l := Label.new(); l.text = "Zombies"; hr.add_child(l)
	var cnt := SpinBox.new()
	cnt.name = "count"
	cnt.min_value = 1; cnt.max_value = 6; cnt.step = 1
	cnt.value_changed.connect(func(x):
		if _building or DevRoom.inst == null: return
		DevRoom.inst.z_count = int(x)
		DevRoom.inst.respawn())
	hr.add_child(cnt)
	var ty := OptionButton.new()
	ty.name = "type"
	for it in ["Any kind", "Walker", "Shambler", "Lurcher"]: ty.add_item(it)
	ty.item_selected.connect(func(i):
		if _building or DevRoom.inst == null: return
		DevRoom.inst.z_type = ["random", "zombie_a", "zombie_b", "zombie_c"][i]
		DevRoom.inst.respawn())
	hr.add_child(ty)
	var r2 := HBoxContainer.new()
	rb.add_child(r2)
	_button(r2, "Respawn them", func(): if DevRoom.inst: DevRoom.inst.respawn())
	_button(r2, "Clear the gore", func(): if DevRoom.inst: DevRoom.inst.clear_gore())
	_toggle(rb, "die", "They can die", func(on): if DevRoom.inst: DevRoom.inst.can_die = on; DevRoom.inst.apply_flags())
	_toggle(rb, "hold", "They stand still (they don't come at you)", func(on): if DevRoom.inst: DevRoom.inst.hold = on; DevRoom.inst.apply_flags())
	_toggle(rb, "hurt", "They can hurt me", func(on):
		DevRoom.hurt_me = on
		if DevRoom.inst: DevRoom.inst.apply_flags())
	var ts := _slider_row(rb, "Slow motion (game speed)", 0.05, 1.0, 0.05)
	ts[0].name = "slowmo"
	ts[0].value_changed.connect(func(x):
		ts[1].text = "%.2f" % x
		if not _building and DevRoom.on: Engine.time_scale = x)

func _build_weapons() -> void:
	var wb := _header(box, "The weapon", func():
		if w_cur != "": Tune.reset_weapon(w_cur)
		_save_soon()
		_refresh())
	var hint := Label.new()
	hint.text = "In the room, the one picked is in your hands. Out in the world it's the weapon whose numbers you're setting."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 12)
	hint.modulate = Color(1, 1, 1, 0.65)
	wb.add_child(hint)
	w_pick = OptionButton.new()
	w_ids = Melee.WEAPONS.keys()
	for id in w_ids: w_pick.add_item(str(Melee.WEAPONS[id].name))
	w_pick.item_selected.connect(func(i):
		if _building: return
		w_cur = w_ids[i]
		if DevRoom.on and main.player: main.player.melee.dev_weapon = w_cur
		_refresh())
	wb.add_child(w_pick)
	for k in Tune.WEAPON_KEYS:
		var key: String = k[0]
		var sr := _slider_row(wb, k[1], float(k[2]), float(k[3]), float(k[4]))
		w_sliders[key] = sr
		sr[0].value_changed.connect(func(x):
			sr[1].text = _fmt(x)
			if _building or w_cur == "": return
			Tune.set_weapon(w_cur, key, x)
			main.player.melee._wd_frame = -1
			_save_soon())

func _build_group(g: String) -> void:
	var gb := _header(box, g, func():
		Tune.reset(g)
		_save_soon()
		_refresh())
	for d in Tune.DEFS:
		if d[0] != g: continue
		var key: String = d[1]
		var sr := _slider_row(gb, d[2], float(d[4]), float(d[5]), float(d[6]))
		sliders[key] = sr
		sr[0].value_changed.connect(func(x):
			sr[1].text = _fmt(x)
			if _building: return
			Tune.set_v(key, x)
			_save_soon())

# ------------------------------------------------------------------------------------------------ bits
func _header(parent: Control, text: String, reset: Callable) -> VBoxContainer:
	var sp := Control.new()
	sp.custom_minimum_size.y = 8
	parent.add_child(sp)
	var h := HBoxContainer.new()
	parent.add_child(h)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 4)
	body.visible = bool(_unfolded.get(text, false))
	var l := Button.new()
	l.flat = true
	l.alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.text = ("v  " if body.visible else ">  ") + text
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", 17)
	l.add_theme_color_override("font_color", PauseMenu.ACCENT)
	l.pressed.connect(func():
		body.visible = not body.visible
		_unfolded[text] = body.visible
		l.text = ("v  " if body.visible else ">  ") + text)
	h.add_child(l)
	var b := Button.new()
	b.text = "Reset"
	b.pressed.connect(reset)
	h.add_child(b)
	parent.add_child(body)
	return body

func _slider_row(parent: Control, text: String, lo: float, hi: float, step: float) -> Array:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 13)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	var h := HBoxContainer.new()
	parent.add_child(h)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(s)
	var val := Label.new()
	val.custom_minimum_size.x = 64
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(val)
	return [s, val]

func _toggle(parent: Control, nm: String, text: String, fn: Callable) -> void:
	var cb := CheckButton.new()
	cb.name = nm
	cb.text = text
	cb.toggled.connect(func(on): if not _building: fn.call(on))
	parent.add_child(cb)

func _button(parent: Control, text: String, fn: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(fn)
	parent.add_child(b)
	return b

static func _fmt(x: float) -> String:
	return str(snappedf(x, 0.001))

func _save_soon() -> void:
	_save_t = 0.8

func _refresh() -> void:
	if root == null: return
	_building = true
	for k in sliders:
		var sr: Array = sliders[k]
		sr[0].value = Tune.f(k)
		sr[1].text = _fmt(Tune.f(k))
		var changed := not is_equal_approx(Tune.f(k), Tune.def_of(k))
		sr[1].add_theme_color_override("font_color", PauseMenu.ACCENT if changed else Color(1, 1, 1))
	var p = main.player
	if w_cur == "" or (DevRoom.on and p and p.melee.dev_weapon != "" and p.melee.dev_weapon != w_cur):
		w_cur = p.melee.dev_weapon if (DevRoom.on and p and p.melee.dev_weapon != "") else (p.melee.weapon if p else "fists")
	var wi := w_ids.find(w_cur)
	if wi >= 0: w_pick.select(wi)
	for k in w_sliders:
		var sr: Array = w_sliders[k]
		var x := Tune.weapon_v(w_cur, k)
		sr[0].value = x
		sr[1].text = _fmt(x)
		var ch := not is_equal_approx(x, Tune.weapon_v_default(w_cur, k))
		sr[1].add_theme_color_override("font_color", PauseMenu.ACCENT if ch else Color(1, 1, 1))
	var r := DevRoom.inst
	room_row.visible = r != null
	pending.visible = r != null
	if r:
		sub.text = "You're setting the white room's numbers: only the room uses them. When they feel right, Use these in the game. F9 shows the swing's path."
	else:
		sub.text = "You're setting the game's numbers: they're used out in the world straight away. F9 shows the swing's path."
	room_box.visible = r != null
	room_btn.text = "Leave the white room" if r else "Go to the white room"
	if r:
		(room_box.find_child("count", true, false) as SpinBox).value = r.z_count
		(room_box.find_child("type", true, false) as OptionButton).select(["random", "zombie_a", "zombie_b", "zombie_c"].find(r.z_type))
		(room_box.find_child("die", true, false) as CheckButton).button_pressed = r.can_die
		(room_box.find_child("hold", true, false) as CheckButton).button_pressed = r.hold
		(room_box.find_child("hurt", true, false) as CheckButton).button_pressed = DevRoom.hurt_me
		(room_box.find_child("slowmo", true, false) as HSlider).value = Engine.time_scale
	_building = false
