class_name CharacterScreen
extends CanvasLayer
## 0.2.75: your survivor. Comes up the first time you play, and from the pause menu any time. Saved in Settings "char".
## 0.2.130: laid out so it makes sense (user: "it doesn't make a lot of sense"): it used to be a grid of a dozen
## buttons ("Bloke (Asian)", "Old fella", "The original survivor"...) beside someone in their underwear. Now:
##   1  Man or woman
##   2  Who: one person at a time, < and > to go through them, named for who they are ("Young bloke", "Old woman")
##   3  Skin tone, height (in metres), build (slim .. solid), each with its value beside it
## with the preview in clothes (what you're wearing, or plain work gear till you've put something on), a Face / Whole
## body view, drag to turn them round, and Random for a quick start.

## who there is: [key, name, man?]. The MakeHuman people (Outfit.MH_PEOPLE), and the original survivor
const PEOPLE := [
	["mh_m_young", "Young bloke", true], ["mh_m_lean", "Lean bloke", true], ["mh_m_african", "Bloke, African family", true],
	["mh_m_asian", "Bloke, Asian family", true], ["mh_m_mid", "Middle-aged bloke", true], ["mh_m_old", "Old fella", true],
	["player", "The weathered one (the original)", true],
	["mh_f_young", "Young woman", false], ["mh_f_african", "Woman, African family", false], ["mh_f_asian", "Woman, Asian family", false],
	["mh_f_mid", "Middle-aged woman", false], ["mh_f_old", "Old woman", false],
]
## (kept for anything that still lists them)
static func bodies() -> Array:
	return PEOPLE.map(func(p): return [p[0], p[1]])

var main
var root: Control
var vp: SubViewport
var cam: Camera3D
var pv_rig: Rig
var pv_holder: Node3D
var ch := {}
var _spin := 0.0
var _drag := false
var _face_view := false
var open := false
var _sex_btn := {}
var _who: Label
var _who_n: Label
var _vals := {}
var _view_btn: Button

func setup(m) -> void:
	main = m
	layer = 22
	process_mode = Node.PROCESS_MODE_ALWAYS
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.03, 0.9)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var hb := HBoxContainer.new()
	hb.set_anchors_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 60; hb.offset_top = 40; hb.offset_right = -60; hb.offset_bottom = -40
	hb.add_theme_constant_override("separation", 40)
	root.add_child(hb)
	# ---- the preview
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 8)
	hb.add_child(left)
	var svc := SubViewportContainer.new()
	svc.stretch = true
	svc.custom_minimum_size = Vector2(460, 560)
	svc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	svc.mouse_filter = Control.MOUSE_FILTER_STOP
	svc.gui_input.connect(_drag_input)
	left.add_child(svc)
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	svc.add_child(vp)
	var we := WorldEnvironment.new(); var env := Environment.new()
	env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.15, 0.16, 0.14)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.75, 0.75, 0.72); env.ambient_light_energy = 0.7
	we.environment = env; vp.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-35, 30, 0); sun.light_energy = 1.2; vp.add_child(sun)
	var fill := DirectionalLight3D.new(); fill.rotation_degrees = Vector3(-20, 200, 0); fill.light_energy = 0.4; vp.add_child(fill)
	cam = Camera3D.new(); cam.fov = 30; vp.add_child(cam)
	var floor_m := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.7; cm.bottom_radius = 0.7; cm.height = 0.02
	floor_m.mesh = cm; floor_m.position.y = -0.01; vp.add_child(floor_m)
	pv_holder = Node3D.new(); vp.add_child(pv_holder)
	var under := HBoxContainer.new()
	under.add_theme_constant_override("separation", 10)
	left.add_child(under)
	_view_btn = _button("Face", func(): _set_view(not _face_view))
	_view_btn.custom_minimum_size = Vector2(130, 34)
	under.add_child(_view_btn)
	var hint := Label.new()
	hint.text = "Drag to turn them round"
	hint.modulate = Color(1, 1, 1, 0.55)
	under.add_child(hint)
	# ---- the choices
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(420, 0)
	col.add_theme_constant_override("separation", 12)
	hb.add_child(col)
	var title := Label.new(); title.text = "YOUR SURVIVOR"; title.add_theme_font_size_override("font_size", 38)
	title.add_theme_color_override("font_color", Color(0.94, 0.65, 0.23)); col.add_child(title)
	# 1  man or woman
	col.add_child(_head("1   Man or woman"))
	var sx := HBoxContainer.new(); sx.add_theme_constant_override("separation", 8); col.add_child(sx)
	for s in [["m", "Man"], ["f", "Woman"]]:
		var b := _button(s[1], func(): _pick_sex(s[0]))
		b.toggle_mode = true
		b.custom_minimum_size = Vector2(150, 40)
		_sex_btn[s[0]] = b
		sx.add_child(b)
	# 2  who
	col.add_child(_head("2   Who"))
	var wr := HBoxContainer.new(); wr.add_theme_constant_override("separation", 8); col.add_child(wr)
	var prev := _button("<", func(): _step(-1)); prev.custom_minimum_size = Vector2(48, 44); wr.add_child(prev)
	var wv := VBoxContainer.new(); wv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; wr.add_child(wv)
	_who = Label.new(); _who.add_theme_font_size_override("font_size", 22); _who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wv.add_child(_who)
	_who_n = Label.new(); _who_n.modulate = Color(1, 1, 1, 0.55); _who_n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wv.add_child(_who_n)
	var nxt := _button(">", func(): _step(1)); nxt.custom_minimum_size = Vector2(48, 44); wr.add_child(nxt)
	# 3  the rest
	col.add_child(_head("3   Looks"))
	col.add_child(_slider("Skin tone", "tone", 0.8, 1.2, func(v): return "lighter" if v > 1.06 else ("darker" if v < 0.94 else "as born")))
	col.add_child(_slider("Height", "height", 0.92, 1.08, func(v): return "%.2f m" % (1.78 * v)))
	col.add_child(_slider("Build", "width", 0.92, 1.14, func(v): return "slim" if v < 0.97 else ("solid" if v > 1.07 else "average")))
	var note := Label.new(); note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.text = "Clothes: you wear what's in your clothes slots (I). Till you've put something on, it's plain work gear."
	note.modulate = Color(1, 1, 1, 0.6); col.add_child(note)
	var bot := HBoxContainer.new(); bot.add_theme_constant_override("separation", 10); col.add_child(bot)
	var rnd := _button("Random", _randomise); rnd.custom_minimum_size = Vector2(140, 44); bot.add_child(rnd)
	var done := _button("Done", close); done.custom_minimum_size = Vector2(200, 44); bot.add_child(done)
	root.visible = false
	_set_view(false)

func _button(t: String, f: Callable) -> Button:
	var b := Button.new(); b.text = t
	b.pressed.connect(f)
	return b

func _head(t: String) -> Label:
	var l := Label.new(); l.text = t; l.add_theme_font_size_override("font_size", 20)
	l.add_theme_color_override("font_color", Color(0.94, 0.8, 0.55))
	return l

func _slider(t: String, key: String, lo: float, hi: float, fmt: Callable) -> Control:
	var v := VBoxContainer.new()
	var row := HBoxContainer.new(); v.add_child(row)
	var l := Label.new(); l.text = t; l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; row.add_child(l)
	var val := Label.new(); val.modulate = Color(1, 1, 1, 0.7); row.add_child(val)
	_vals[key] = [val, fmt]
	var s := HSlider.new(); s.min_value = lo; s.max_value = hi; s.step = 0.005
	s.custom_minimum_size = Vector2(380, 24)
	s.set_meta("key", key)
	s.value_changed.connect(func(x): _choose(key, x))
	v.add_child(s)
	return v

func show_screen() -> void:
	ch = (Settings.v.get("char", {}) as Dictionary).duplicate()
	for k in [["body", "mh_m_young"], ["height", 1.0], ["width", 1.0], ["tone", 1.0]]:
		if not ch.has(k[0]): ch[k[0]] = k[1]
	if _index(str(ch.body)) < 0: ch.body = "mh_m_young"
	_sync()
	open = true
	root.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_preview(true)

func close() -> void:
	open = false
	root.visible = false
	Settings.v["char"] = ch
	Settings.save()
	if main and main.player:
		main.player.set_body(str(ch.body))
		main.player.refresh_outfit()
	if pv_rig: pv_rig.queue_free(); pv_rig = null
	if main and main.pause_menu and main.pause_menu.open: return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _index(key: String) -> int:
	for i in PEOPLE.size():
		if PEOPLE[i][0] == key: return i
	return -1

func _female() -> bool:
	var i := _index(str(ch.get("body", "")))
	return i >= 0 and not PEOPLE[i][2]

## the people of the chosen sex, in order
func _list() -> Array:
	var man := not _female()
	return PEOPLE.filter(func(p): return p[2] == man)

func _pick_sex(s: String) -> void:
	if (s == "f") == _female():
		_sync(); return
	var l := PEOPLE.filter(func(p): return p[2] == (s == "m"))
	_choose("body", l[0][0])

func _step(d: int) -> void:
	var l := _list()
	var i := 0
	for k in l.size():
		if l[k][0] == str(ch.body): i = k
	_choose("body", l[posmod(i + d, l.size())][0])

func _randomise() -> void:
	var p: Array = PEOPLE.pick_random()
	ch.tone = randf_range(0.88, 1.12)
	ch.height = randf_range(0.95, 1.05)
	ch.width = randf_range(0.94, 1.1)
	_choose("body", p[0], true)

func _choose(k: String, val, force := false) -> void:
	var body_changed: bool = force or (k == "body" and val != ch.get("body"))
	ch[k] = val
	_sync()
	_preview(body_changed)

## the buttons, the name and the values as they are
func _sync() -> void:
	var fem := _female()
	(_sex_btn["m"] as Button).set_pressed_no_signal(not fem)
	(_sex_btn["f"] as Button).set_pressed_no_signal(fem)
	var l := _list()
	var i := 0
	for k in l.size():
		if l[k][0] == str(ch.body): i = k
	_who.text = l[i][1]
	_who_n.text = "%d of %d" % [i + 1, l.size()]
	for s in root.find_children("*", "HSlider", true, false):
		var key := str(s.get_meta("key"))
		(s as HSlider).set_value_no_signal(float(ch.get(key, 1.0)))
		if _vals.has(key): (_vals[key][0] as Label).text = str((_vals[key][1] as Callable).call(float(ch.get(key, 1.0))))

func _set_view(face: bool) -> void:
	_face_view = face
	_view_btn.text = "Whole body" if face else "Face"
	if face: cam.look_at_from_position(Vector3(0, 1.62, 1.15), Vector3(0, 1.58, 0))
	else: cam.look_at_from_position(Vector3(0, 1.15, 4.4), Vector3(0, 0.95, 0))

## the preview's you: your body and build, in your clothes (or plain work gear till you've put some on)
func _preview(rebuild: bool) -> void:
	if rebuild or pv_rig == null:
		if pv_rig: pv_rig.queue_free()
		pv_rig = Rig.new()
		pv_holder.add_child(pv_rig)
		pv_rig.load_model(str(ch.body))
		pv_rig.play("loco_idle")
	var eq: Dictionary = main.player.inv.equip if main and main.player and main.player.inv else {}
	var lk := Outfit.look_from_equip(eq, {"body": ch.body, "height": ch.height, "width": ch.width, "tone": ch.tone, "wear": 0.15})
	var plain := {"top": "shirt_work", "bottom": "pants_jeans", "feet": "boots_work"}
	for sl in plain:
		if str(lk.get(sl, "")) == "":
			lk[sl] = plain[sl]
			lk[sl + "_v"] = 1
			if Outfit.LOOKS.has(plain[sl]):
				lk[sl + "_c"] = (Outfit.LOOKS[plain[sl]].pal as Array)[0]
	if pv_rig.look.is_empty(): pv_rig.dress(lk)
	lk["skin"] = Outfit.skin_of(pv_rig.model_path) * float(ch.tone)
	pv_rig.restyle(lk)
	pv_rig.set_build(float(ch.height), float(ch.width))

func _drag_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_drag = e.pressed
	elif e is InputEventMouseMotion and _drag:
		_spin += (e as InputEventMouseMotion).relative.x * 0.01

func _process(dt: float) -> void:
	if not open or pv_holder == null: return
	if not _drag: _spin += dt * 0.4
	pv_holder.rotation.y = _spin
