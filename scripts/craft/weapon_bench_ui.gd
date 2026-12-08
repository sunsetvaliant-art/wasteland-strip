class_name WeaponBenchUI
extends CanvasLayer
## 0.2.135: the weapon bench's own screen ("Mod a weapon" at the bench). On the left your melee weapons (the ones in
## your hand slots first, then what you're carrying); in the middle the one picked, turning on the bench, with what
## it does; on the right its two mod slots, EDGE (barbed wire or nails) and ELEMENT (a shock pack or a fuel rag):
## what's on it now, what could go on, what each takes and what you've got, and Fit / Recharge / Strip.
## The parts are made on the bench's crafting tab (Make parts): battery packs, bottles of petrol, wire.

const ACCENT := Color(0.75, 0.42, 0.85)
const OK_COL := Color(0.62, 0.82, 0.45)
const NO_COL := Color(0.86, 0.38, 0.32)
const DIM := Color(0.55, 0.55, 0.52)

var main
var player
var open := false
var root: Control
var list_box: VBoxContainer
var view: SubViewport
var spin: Node3D
var stats: Label
var name_l: Label
var right: VBoxContainer
var sel = null                    # the stack picked
var _model_sig := ""

func setup(m) -> void:
	main = m
	player = m.player
	layer = 21
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.visible = false
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.025, 0.02, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(cc)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(1100, 640)
	panel.add_theme_stylebox_override("panel", _sb(Color(0.075, 0.07, 0.062, 0.97), Color(1, 0.9, 0.75, 0.16), 1, 8, 18))
	cc.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)
	var head := HBoxContainer.new()
	vb.add_child(head)
	var title := Label.new()
	title.text = "WEAPON BENCH"
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", ACCENT)
	head.add_child(title)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	var parts := Button.new()
	parts.text = "Make parts…"
	parts.focus_mode = Control.FOCUS_NONE
	parts.pressed.connect(func():
		close()
		if main.craft_ui: main.craft_ui.open_at("weaponbench"))
	head.add_child(parts)
	var hint := Label.new()
	hint.text = "   Esc to close"
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", DIM)
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(hint)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(body)
	# your weapons
	var lsc := ScrollContainer.new()
	lsc.custom_minimum_size = Vector2(290, 0)
	lsc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(lsc)
	list_box = VBoxContainer.new()
	list_box.add_theme_constant_override("separation", 6)
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lsc.add_child(list_box)
	# the one picked, on the bench
	var mid := VBoxContainer.new()
	mid.custom_minimum_size = Vector2(380, 0)
	mid.add_theme_constant_override("separation", 8)
	body.add_child(mid)
	name_l = Label.new()
	name_l.add_theme_font_size_override("font_size", 20)
	name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mid.add_child(name_l)
	var svc := SubViewportContainer.new()
	svc.custom_minimum_size = Vector2(380, 300)
	svc.stretch = true
	mid.add_child(svc)
	view = SubViewport.new()
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	svc.add_child(view)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.6, 0.64)
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	view.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -30, 0)
	sun.light_energy = 1.4
	view.add_child(sun)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0.25, 1.35)
	cam.fov = 40.0
	view.add_child(cam)
	cam.look_at(Vector3.ZERO)
	spin = Node3D.new()
	view.add_child(spin)
	stats = Label.new()
	stats.add_theme_font_size_override("font_size", 15)
	stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mid.add_child(stats)
	# its mod slots
	var rsc := ScrollContainer.new()
	rsc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rsc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(rsc)
	right = VBoxContainer.new()
	right.add_theme_constant_override("separation", 6)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rsc.add_child(right)

func _sb(bg: Color, border: Color, bw: int, r: int, m: float) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(r)
	s.set_content_margin_all(m)
	return s

func open_bench() -> void:
	if player == null: player = main.player
	if player == null or player.dead or player.vehicle: return
	if main.inv_ui and main.inv_ui.open: main.inv_ui.close()
	if main.craft_ui and main.craft_ui.open: main.craft_ui.close()
	open = true
	root.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var ws := weapons()
	if sel == null or not ws.has(sel): sel = ws[0] if ws.size() > 0 else null
	_refresh()

func close() -> void:
	open = false
	root.visible = false
	if not get_tree().paused:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _input(e: InputEvent) -> void:
	if not open: return
	if e.is_action_pressed("ui_cancel") or e.is_action_pressed("inventory") or e.is_action_pressed("craft"):
		close()
		get_viewport().set_input_as_handled()

func _process(dt: float) -> void:
	if open and spin: spin.rotate_y(dt * 0.5)

## your melee weapons: the hand slots first, then your pockets and bags
func weapons() -> Array:
	var out: Array = []
	for sl in ["primary", "secondary"]:
		var s = player.inv.equip.get(sl)
		if s != null and Melee.is_weapon(str(s.id)): out.append(s)
	for pair in player.inv.grids():
		for s in (pair[1] as Dictionary).items:
			if Melee.is_weapon(str(s.id)) and not out.has(s): out.append(s)
	return out

func _refresh() -> void:
	for c in list_box.get_children(): c.queue_free()
	for c in right.get_children(): c.queue_free()
	var ws := weapons()
	if ws.is_empty():
		var l := Label.new()
		l.text = "You've no melee weapon on you. Bring one to the bench: a bat, a pipe, a machete…"
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_color_override("font_color", DIM)
		list_box.add_child(l)
		name_l.text = ""
		stats.text = ""
		_show_model(null)
		return
	for s in ws:
		var b := Button.new()
		b.text = WeaponMods.label(s)
		b.icon = ItemIcons.get_icon(str(s.id))
		b.expand_icon = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(270, 52)
		b.focus_mode = Control.FOCUS_NONE
		b.toggle_mode = true
		b.button_pressed = s == sel
		b.clip_text = true
		b.tooltip_text = WeaponMods.label(s)
		var ss = s
		b.pressed.connect(func(): sel = ss; _refresh())
		list_box.add_child(b)
	if sel == null: return
	var id := str(sel.id)
	var m := WeaponMods.mods_of(sel)
	name_l.text = WeaponMods.label(sel)
	var w := WeaponMods.eff(id, m)
	var tags: Array = ["blunt" if w.blunt else "sharp"]
	if w.get("spikes", false): tags.append("spiked: tears")
	if w.has("bleed"): tags.append("they bleed")
	if w.has("shock"): tags.append("electric: locks them up")
	if w.has("burn"): tags.append("burning: sets them alight")
	stats.text = "Damage %d   ·   Push %d   ·   Swing %.2f s   ·   Reach %.1f m\n%s" % [int(w.dmg), int(float(w.get("p", float(w.force) * 3.0))), float(w.time), float(w.reach), ", ".join(tags).capitalize()]
	_show_model(sel)
	for slot in ["edge", "elem"]:
		_slot(slot, m)

func _show_model(s) -> void:
	var sig := "" if s == null else str(s.id) + WeaponMods.sig(WeaponMods.mods_of(s))
	if sig == _model_sig: return
	_model_sig = sig
	for c in spin.get_children(): c.queue_free()
	if s == null: return
	var mdl := Melee._model(str(s.id), WeaponMods.mods_of(s))
	# lay it across the view, centred
	var hold := Node3D.new()
	hold.add_child(mdl)
	spin.add_child(hold)
	var bb := WorldItem._aabb(hold)
	mdl.position = -bb.get_center()
	var k := 0.95 / maxf(bb.get_longest_axis_size(), 0.05)
	hold.scale = Vector3.ONE * k
	hold.rotation = Vector3(0.25, PI / 2, 0.35)

func _hdr(t: String) -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_color", ACCENT)
	right.add_child(l)

func _line(t: String, col := Color(0.85, 0.83, 0.78), size := 14) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(l)
	return l

## what something takes and whether you've got it: "Barbed wire 1/1 · Duct tape 0/1 · needs pliers"
func _needs_text(needs: Dictionary, tools: Array) -> Array:
	var ok := true
	var bits: Array = []
	var creative: bool = Settings.creative()
	for k in needs:
		var have: int = player.inv.count(k)
		if have < int(needs[k]) and not creative: ok = false
		bits.append("%s %d/%d" % [Items.def(k).name, have, int(needs[k])])
	for t in tools:
		var got: bool = player.inv.count(t) > 0 or creative
		if not got: ok = false
		bits.append("needs %s%s" % [Items.def(t).name.to_lower(), "" if got else " (you've none)"])
	return [ok, "  ·  ".join(bits)]

func _slot(slot: String, m: Dictionary) -> void:
	_hdr(WeaponMods.SLOT_NAMES[slot])
	var id := str(sel.id)
	var cur := str(m.get(slot, ""))
	if cur != "":
		var md: Dictionary = WeaponMods.MODS[cur]
		var row := HBoxContainer.new()
		right.add_child(row)
		var l := Label.new()
		l.text = "On it: " + str(md.name) + ((" (%d left)" % int(m.get("charge", 0))) if slot == "elem" else "")
		l.add_theme_color_override("font_color", OK_COL if (slot == "edge" or int(m.get("charge", 0)) > 0) else NO_COL)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		if slot == "elem" and int(m.get("charge", 0)) < int(md.charges):
			var rc: Array = _needs_text(WeaponMods.RECHARGE[cur], md.tools)
			var b := Button.new()
			b.text = "New battery" if cur == "shock" else "Refill fuel"
			b.disabled = not rc[0]
			b.tooltip_text = rc[1]
			b.focus_mode = Control.FOCUS_NONE
			b.pressed.connect(func(): _recharge(cur))
			row.add_child(b)
		var sb := Button.new()
		sb.text = "Strip"
		sb.tooltip_text = "Take it off (what it was made of is spoilt)"
		sb.focus_mode = Control.FOCUS_NONE
		sb.pressed.connect(func(): WeaponMods.strip(sel, slot); _changed())
		row.add_child(sb)
		if slot == "elem" and int(m.get("charge", 0)) < int(md.charges):
			_line("A new one takes: " + str(_needs_text(WeaponMods.RECHARGE[cur], md.tools)[1]), DIM, 13)
	for k in WeaponMods.MODS:
		var md: Dictionary = WeaponMods.MODS[k]
		if md.slot != slot or k == cur: continue
		var why := WeaponMods.why_not(id, k)
		var nt: Array = _needs_text(md.needs, md.tools)
		var row := HBoxContainer.new()
		right.add_child(row)
		var l := Label.new()
		l.text = str(md.name)
		l.add_theme_font_size_override("font_size", 16)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var b := Button.new()
		b.text = "Swap to this" if cur != "" else "Fit"
		b.disabled = why != "" or not nt[0]
		b.focus_mode = Control.FOCUS_NONE
		var kk: String = k
		b.pressed.connect(func(): _fit(kk))
		row.add_child(b)
		_line(str(md.note), DIM, 13)
		if why != "": _line(why, NO_COL, 13)
		else: _line(str(nt[1]), OK_COL if nt[0] else NO_COL, 13)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 10)
	right.add_child(gap)

func _pay(needs: Dictionary) -> void:
	if Settings.creative(): return
	for k in needs: player.inv.take(k, int(needs[k]))

func _fit(mod: String) -> void:
	if sel == null: return
	var md: Dictionary = WeaponMods.MODS[mod]
	if WeaponMods.why_not(str(sel.id), mod) != "" or not _needs_text(md.needs, md.tools)[0]: return
	_pay(md.needs)
	WeaponMods.fit(sel, mod)
	Melee.play_at(player, player.global_position + Vector3(0, 1.0, 0), "blunt_metal", -10.0)
	_changed()

func _recharge(mod: String) -> void:
	var md: Dictionary = WeaponMods.MODS[mod]
	if not _needs_text(WeaponMods.RECHARGE[mod], md.tools)[0]: return
	_pay(WeaponMods.RECHARGE[mod])
	WeaponMods.recharge(sel)
	_changed()

func _changed() -> void:
	player.inv.changed.emit()
	_refresh()
