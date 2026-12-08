class_name CraftUI
extends CanvasLayer
## Making things (N). 0.2.112: a workshop window. Along the top, a tab for each place things get made (anywhere, the
## campfire and the four trade benches), each lit when you're standing at one; under it the recipes as cards with
## their pictures (dimmed when you're short of something); on the right the one picked: what it takes and what you've
## got, the tools, where, and Make / Make 5. Tools are needed but not used up. What won't fit in your pockets lands at
## your feet. Opening it at a bench (its look-at menu) starts on that bench's tab.

const ACCENT := Color(0.94, 0.65, 0.23)
const OK_COL := Color(0.62, 0.82, 0.45)
const NO_COL := Color(0.86, 0.38, 0.32)
const DIM := Color(0.55, 0.55, 0.52)
const STATION_COL := {"": Color(0.75, 0.72, 0.62), "fire": Color(0.95, 0.5, 0.2), "bench": Color(0.78, 0.6, 0.38),
	"mech": Color(0.85, 0.3, 0.25), "gunbench": Color(0.5, 0.65, 0.42), "farmbench": Color(0.55, 0.75, 0.3),
	"weaponbench": Color(0.75, 0.42, 0.85)}

var main
var player
var open := false
var root: Control
var tabs_box: HBoxContainer
var tab_btns: Array = []
var grid: GridContainer
var scroll: ScrollContainer
var d_icon: TextureRect
var d_name: Label
var d_sub: Label
var d_body: VBoxContainer
var d_note: Label
var btn: Button
var btn5: Button
var tab := 0
var sel_id := ""
var ids: Array = []
var cards := {}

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
	panel.custom_minimum_size = Vector2(1060, 640)
	panel.add_theme_stylebox_override("panel", _sb(Color(0.075, 0.07, 0.062, 0.97), Color(1, 0.9, 0.75, 0.16), 1, 8, 18))
	cc.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)
	# the header
	var head := HBoxContainer.new()
	vb.add_child(head)
	var title := Label.new()
	title.text = "WORKSHOP"
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", ACCENT)
	head.add_child(title)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	var hint := Label.new()
	hint.text = "double-click a card to make it  ·  N or Esc to close"
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", DIM)
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(hint)
	# the station tabs
	tabs_box = HBoxContainer.new()
	tabs_box.add_theme_constant_override("separation", 6)
	vb.add_child(tabs_box)
	for i in Items.STATIONS.size():
		var b := Button.new()
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(160, 46)
		b.add_theme_font_size_override("font_size", 15)
		var ii := i
		b.pressed.connect(func(): _tab(ii))
		tabs_box.add_child(b)
		tab_btns.append(b)
	vb.add_child(_rule())
	# the cards and the detail
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	vb.add_child(body)
	scroll = ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	grid = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(grid)
	var det := PanelContainer.new()
	det.custom_minimum_size = Vector2(360, 0)
	det.add_theme_stylebox_override("panel", _sb(Color(0.11, 0.1, 0.085, 1.0), Color(1, 0.9, 0.75, 0.1), 1, 6, 16))
	body.add_child(det)
	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 8)
	det.add_child(dv)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	dv.add_child(top)
	d_icon = TextureRect.new()
	d_icon.custom_minimum_size = Vector2(96, 96)
	d_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	d_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	top.add_child(d_icon)
	var tv := VBoxContainer.new()
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(tv)
	d_name = Label.new()
	d_name.add_theme_font_size_override("font_size", 22)
	d_name.add_theme_color_override("font_color", Color(0.96, 0.92, 0.84))
	d_name.autowrap_mode = TextServer.AUTOWRAP_WORD
	tv.add_child(d_name)
	d_sub = Label.new()
	d_sub.add_theme_font_size_override("font_size", 14)
	d_sub.add_theme_color_override("font_color", DIM)
	tv.add_child(d_sub)
	d_note = Label.new()
	d_note.add_theme_font_size_override("font_size", 14)
	d_note.add_theme_color_override("font_color", Color(0.8, 0.76, 0.66))
	d_note.autowrap_mode = TextServer.AUTOWRAP_WORD
	dv.add_child(d_note)
	dv.add_child(_rule())
	d_body = VBoxContainer.new()
	d_body.add_theme_constant_override("separation", 4)
	d_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dv.add_child(d_body)
	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 8)
	dv.add_child(bh)
	btn = _make_btn("MAKE", true)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.pressed.connect(func(): _make(1))
	bh.add_child(btn)
	btn5 = _make_btn("MAKE 5", false)
	btn5.custom_minimum_size.x = 110
	btn5.pressed.connect(func(): _make(5))
	bh.add_child(btn5)

# ------------------------------------------------------------------------------------------------ style
func _sb(bg: Color, border: Color, bw: int, r: int, m: float) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(r)
	s.set_content_margin_all(m)
	return s

func _rule() -> Control:
	var c := ColorRect.new()
	c.color = Color(1, 0.9, 0.75, 0.1)
	c.custom_minimum_size = Vector2(0, 1)
	return c

func _make_btn(t: String, main_btn: bool) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 50)
	b.add_theme_font_size_override("font_size", 18)
	var bg := ACCENT if main_btn else Color(0.2, 0.18, 0.15)
	b.add_theme_stylebox_override("normal", _sb(bg.darkened(0.15), bg, 1, 6, 8))
	b.add_theme_stylebox_override("hover", _sb(bg, bg.lightened(0.2), 1, 6, 8))
	b.add_theme_stylebox_override("pressed", _sb(bg.darkened(0.3), bg, 1, 6, 8))
	b.add_theme_stylebox_override("disabled", _sb(Color(0.15, 0.14, 0.12), Color(1, 1, 1, 0.06), 1, 6, 8))
	b.add_theme_color_override("font_color", Color(0.1, 0.07, 0.03) if main_btn else Color(0.92, 0.88, 0.8))
	b.add_theme_color_override("font_hover_color", Color(0.05, 0.03, 0.0) if main_btn else Color(1, 1, 1))
	b.add_theme_color_override("font_disabled_color", Color(0.45, 0.43, 0.4))
	return b

func _icon(id: String) -> Texture2D:
	var t := ItemIcons.get_icon(id)
	if t: return t
	# no picture rendered for it: a swatch in its kind's colour
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(Items.KIND_COL.get(str(Items.def(id).get("kind", "misc")), Color(0.4, 0.38, 0.34)))
	return ImageTexture.create_from_image(img)

# ------------------------------------------------------------------------------------------------ open / close
func toggle() -> void:
	if open:
		close()
		return
	_open(_nearest_tab())

## opened from a bench or the fire's look-at menu: that one's tab
func open_at(station: String) -> void:
	var t := 0
	for i in Items.STATIONS.size():
		if Items.STATIONS[i][0] == station: t = i
	if open: close()
	_open(t)

func _open(t: int) -> void:
	if player == null: player = main.player
	if player == null or player.dead or player.vehicle: return
	if main.inv_ui and main.inv_ui.open: main.inv_ui.close()
	open = true
	root.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_tab(t)

func close() -> void:
	open = false
	root.visible = false
	if not get_tree().paused:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _input(e: InputEvent) -> void:
	if not open: return
	if e.is_action_pressed("ui_cancel") or e.is_action_pressed("craft") or e.is_action_pressed("inventory"):
		close()
		get_viewport().set_input_as_handled()

## the tab of the station you're standing at, if any (a bench before the fire before anywhere)
func _nearest_tab() -> int:
	for i in range(Items.STATIONS.size() - 1, 0, -1):
		if _here(str(Items.STATIONS[i][0])): return i
	return 0

func _here(station: String) -> bool:
	if station == "": return true
	return BasePiece.near(get_tree(), station, player.global_position) != null

# ------------------------------------------------------------------------------------------------ the tabs and cards
func _tab(t: int) -> void:
	tab = t
	for i in tab_btns.size():
		var b: Button = tab_btns[i]
		var st: String = Items.STATIONS[i][0]
		var col: Color = STATION_COL.get(st, ACCENT)
		var here := _here(st)
		var n := 0
		for id in Items.RECIPES:
			if Items.listed_at(id, st): n += 1
		b.text = "%s  %s\n%d to make" % ["●" if here else "○", Items.STATIONS[i][2], n]
		b.button_pressed = i == t
		var on := i == t
		b.add_theme_stylebox_override("normal", _sb(col.darkened(0.55) if on else Color(0.12, 0.11, 0.095), col if on else Color(1, 1, 1, 0.07), 2 if on else 1, 6, 6))
		b.add_theme_stylebox_override("hover", _sb(col.darkened(0.45), col, 1, 6, 6))
		b.add_theme_stylebox_override("pressed", _sb(col.darkened(0.55), col, 2, 6, 6))
		b.add_theme_color_override("font_color", col.lightened(0.3) if here else DIM)
		b.add_theme_color_override("font_pressed_color", Color(1, 0.97, 0.9))
		b.add_theme_color_override("font_hover_color", Color(1, 0.97, 0.9))
	_fill()

func _fill() -> void:
	for c in grid.get_children(): c.queue_free()
	cards.clear()
	ids.clear()
	var st: String = Items.STATIONS[tab][0]
	for id in Items.RECIPES:
		if Items.listed_at(id, st): ids.append(id)
	# the ones you can make first
	ids.sort_custom(func(a, b): return int(_can(Items.RECIPES[a])) > int(_can(Items.RECIPES[b])))
	for id in ids:
		grid.add_child(_card(id))
	if not sel_id in ids: sel_id = ids[0] if ids.size() else ""
	_select(sel_id)

func _card(id: String) -> Control:
	var rc: Dictionary = Items.RECIPES[id]
	var can := _can(rc)
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(150, 132)
	b.toggle_mode = true
	var col: Color = STATION_COL.get(str(rc.get("station", "")), ACCENT)
	b.add_theme_stylebox_override("normal", _sb(Color(0.13, 0.12, 0.1), Color(1, 1, 1, 0.06) if not can else col.darkened(0.3), 1, 6, 6))
	b.add_theme_stylebox_override("hover", _sb(Color(0.17, 0.155, 0.13), col, 1, 6, 6))
	b.add_theme_stylebox_override("pressed", _sb(Color(0.2, 0.17, 0.12), ACCENT, 2, 6, 6))
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 2)
	b.add_child(v)
	var ic := TextureRect.new()
	ic.texture = _icon(str(rc.out))
	ic.custom_minimum_size = Vector2(0, 76)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.modulate = Color(1, 1, 1) if can else Color(0.55, 0.55, 0.55, 0.8)
	v.add_child(ic)
	var l := Label.new()
	var n := int(rc.get("n", 1))
	l.text = "%s%s" % [_title(rc), ("  x%d" % n) if n > 1 else ""]
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Color(0.93, 0.9, 0.82) if can else DIM)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(l)
	b.pressed.connect(func(): _select(id))
	b.gui_input.connect(func(e): _card_input(e, id))
	cards[id] = b
	return b

func _card_input(e: InputEvent, id: String) -> void:
	if e is InputEventMouseButton and (e as InputEventMouseButton).double_click and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_select(id)
		_make(1)

# ------------------------------------------------------------------------------------------------ the detail
func _select(id: String) -> void:
	sel_id = id
	for k in cards: (cards[k] as Button).button_pressed = k == id
	for c in d_body.get_children(): c.queue_free()
	if id == "":
		d_name.text = "Nothing made here yet"
		d_sub.text = ""
		d_note.text = ""
		d_icon.texture = null
		btn.disabled = true
		btn5.disabled = true
		return
	var rc: Dictionary = Items.RECIPES[id]
	var n := int(rc.get("n", 1))
	d_icon.texture = _icon(str(rc.out))
	d_name.text = _title(rc)
	d_sub.text = ("makes %d" % n) if n > 1 else "makes one"
	if str(rc.get("apply", "")).begins_with("melee_"):
		var g2 = _target(rc)
		if g2 != null: d_sub.text = "goes on your %s" % WeaponMods.label(g2)
		elif rc.apply == "melee_recharge": d_sub.text = "needs a weapon with a %s on it" % ("shock pack" if rc.mod == "shock" else "fire lighter")
		else: d_sub.text = "needs a melee weapon that takes it (in your hands or carried)"
	elif rc.has("apply"):
		var g = _target(rc)
		d_sub.text = ("goes on your %s" % g.def.get("name", g.key)) if g else "needs a gun without a torch on it"
	d_note.text = str(rc.get("note", ""))
	d_note.visible = d_note.text != ""
	_section("TAKES")
	for k in rc.needs:
		var have: int = player.inv.count(k)
		var need := int(rc.needs[k])
		_row(k, "%d / %d" % [have, need], have >= need or Settings.creative())
	if rc.get("tools", []).size() > 0:
		_section("TOOLS (kept)")
		for k in rc.tools:
			var has: bool = player.inv.count(k) > 0
			_row(k, "got it" if has else "need one", has or Settings.creative())
	if rc.has("station"):
		_section("WHERE")
		var st := str(rc.station)
		var here := _here(st)
		var nm := ""
		for s in Items.STATIONS:
			if s[0] == st: nm = s[1]
		# 0.2.141: weapons and mods can be made at the gunsmith's or the weapon bench as well
		if Items.melee_recipe(rc) and not here:
			for mb in Items.MELEE_BENCHES:
				if _here(mb):
					here = true
					for s2 in Items.STATIONS:
						if s2[0] == mb: nm = s2[1]
			if not here: nm += " (or a gunsmith's bench / weapon bench)"
		var l := Label.new()
		l.text = ("at %s" % nm) if here else ("needs %s  (build one with M)" % nm)
		l.add_theme_color_override("font_color", OK_COL if here or Settings.creative() else NO_COL)
		l.add_theme_font_size_override("font_size", 15)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
		d_body.add_child(l)
	var can := _can(rc)
	btn.disabled = not can
	btn5.disabled = not can

func _section(t: String) -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", ACCENT.darkened(0.15))
	d_body.add_child(l)

func _row(id: String, right: String, ok: bool) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var ic := TextureRect.new()
	ic.texture = _icon(id)
	ic.custom_minimum_size = Vector2(30, 30)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	h.add_child(ic)
	var l := Label.new()
	l.text = str(Items.def(id).name)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", Color(0.9, 0.87, 0.8))
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	var r := Label.new()
	r.text = right
	r.add_theme_font_size_override("font_size", 15)
	r.add_theme_color_override("font_color", OK_COL if ok else NO_COL)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(r)
	d_body.add_child(h)

# ------------------------------------------------------------------------------------------------ making
func _title(rc: Dictionary) -> String:
	return str(rc.get("name", Items.def(rc.out).name))

## A recipe that changes something you've got instead of making an item: which one it would go on
func _target(rc: Dictionary):
	match str(rc.get("apply", "")):
		"gun_torch": return player.torch_target()
		"melee_mod", "melee_recharge": return melee_target(rc)
	return null

## 0.2.141: the melee weapon a mod recipe goes on: the one in your hands first, then the hand slots, then your bags;
## one without anything in that slot before one that has (it'd be swapped)
func melee_target(rc: Dictionary):
	var ws: Array = []
	var hs = player.melee.held_stack() if player.get("melee") else null
	if hs != null: ws.append(hs)
	for sl in ["primary", "secondary"]:
		var s = player.inv.equip.get(sl)
		if s != null and Melee.is_weapon(str(s.id)) and not ws.has(s): ws.append(s)
	for pair in player.inv.grids():
		for s in (pair[1] as Dictionary).items:
			if Melee.is_weapon(str(s.id)) and not ws.has(s): ws.append(s)
	var mod := str(rc.mod)
	if rc.apply == "melee_recharge":
		for s in ws:
			var m: Dictionary = WeaponMods.mods_of(s)
			if str(m.get("elem", "")) == mod and int(m.get("charge", 0)) < int(WeaponMods.MODS[mod].charges): return s
		return null
	var slot: String = WeaponMods.MODS[mod].slot
	var second = null
	for s in ws:
		if WeaponMods.why_not(str(s.id), mod) != "": continue
		var m2: Dictionary = WeaponMods.mods_of(s)
		if str(m2.get(slot, "")) == mod: continue
		if not m2.has(slot): return s
		if second == null: second = s
	return second

func _can(rc: Dictionary) -> bool:
	if rc.has("apply") and _target(rc) == null: return false
	if Settings.creative(): return true
	for k in rc.needs:
		if player.inv.count(k) < int(rc.needs[k]): return false
	for t in rc.get("tools", []):
		if player.inv.count(t) < 1: return false
	if rc.has("station") and not _here(str(rc.station)):
		var ok := false
		if Items.melee_recipe(rc):
			for mb in Items.MELEE_BENCHES: ok = ok or _here(mb)
		if not ok: return false
	return true

func _make(times: int) -> void:
	if sel_id == "": return
	var rc: Dictionary = Items.RECIPES[sel_id]
	var made := 0
	for i in times:
		if not _can(rc): break
		if not Settings.creative():
			for k in rc.needs:
				player.inv.take(k, int(rc.needs[k]))
		if rc.has("apply"):
			match str(rc.apply):
				"gun_torch": player.tape_torch(_target(rc))
				"melee_mod":
					var mw = _target(rc)
					WeaponMods.fit(mw, str(rc.mod))
					player.inv.changed.emit()
					player._toast("Fitted: %s" % WeaponMods.label(mw))
				"melee_recharge":
					var mw2 = _target(rc)
					WeaponMods.recharge(mw2)
					player.inv.changed.emit()
					player._toast("Good as new: %s" % WeaponMods.label(mw2))
			made += 1
			continue
		var s := Items.fresh(rc.out, int(rc.get("n", 1)))
		var left: int = player.inv.add(s)
		if left > 0 and main.inv_ui:
			main.inv_ui._drop_world([Items.fresh(rc.out, left)])
			player._toast("No room: the rest is at your feet")
		made += 1
	if made > 0 and rc.has("apply"):
		pass
	elif made > 0 and player.has_method("_toast"):
		player._toast("Made %s%s" % [Items.def(rc.out).name, (" x%d" % (made * int(rc.get("n", 1)))) if made * int(rc.get("n", 1)) > 1 else ""])
	var keep := sel_id
	_tab(tab)
	_select(keep)
