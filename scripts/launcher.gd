extends Control
## The first screen: checks GitHub Releases for patches you don't have, downloads them into the "patches"
## folder beside the game (with progress), loads them straight in, then Play. Offline? It just lets you play.
## Patches live in the repo's updates/ folder, listed in updates/manifest.json:
##   {"patches": [{"file": "patch_0001.pck", "version": "0.2.1", "date": "2026-11-06", "notes": "..."}]}

const BASE := "https://raw.githubusercontent.com/sunsetvaliant-art/wasteland-strip/main/updates/"
const ACCENT := Color(0.94, 0.65, 0.23)

var status: Label
var bar: ProgressBar
var notes: RichTextLabel
var play: Button
var http: HTTPRequest
var queue: Array = []     # [{name, url, size, notes}]
var dir := ""
var current := {}
var got_new := false      # 0.2.146: a patch came down this time

func _ready() -> void:
	InputSetup.ensure()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	dir = OS.get_executable_path().get_base_dir().path_join("patches")
	if (OS.has_feature("editor") and OS.get_environment("WASTELAND_FORCE_UPDATE") == "") or not _writable(dir):
		dir = ProjectSettings.globalize_path("user://patches")
	DirAccess.make_dir_recursive_absolute(dir)
	_build_ui()
	http = HTTPRequest.new()
	http.timeout = 12.0
	http.max_redirects = 10
	add_child(http)
	if OS.get_environment("WASTELAND_NO_UPDATE") != "" or (OS.has_feature("editor") and OS.get_environment("WASTELAND_FORCE_UPDATE") == ""):
		_ready_to_play("Updates skipped")
		return
	status.text = "Checking for updates…"
	http.request_completed.connect(_on_list, CONNECT_ONE_SHOT)
	var err := http.request(BASE + "manifest.json?t=%d" % Time.get_unix_time_from_system(), ["User-Agent: WastelandLauncher", "Cache-Control: no-cache"])
	if err != OK:
		_ready_to_play("Couldn't check for updates (offline?)")

func _writable(d: String) -> bool:
	DirAccess.make_dir_recursive_absolute(d)
	var f := FileAccess.open(d.path_join(".write_test"), FileAccess.WRITE)
	if f == null:
		return false
	f.close()
	DirAccess.remove_absolute(d.path_join(".write_test"))
	return true

func _on_list(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_ready_to_play("Couldn't reach the update server (code %d), playing what you have" % code)
		return
	var man = JSON.parse_string(body.get_string_from_utf8())
	if typeof(man) != TYPE_DICTIONARY:
		_ready_to_play("Update list unreadable, playing what you have")
		return
	var have := Array(DirAccess.get_files_at(dir)).filter(func(f): return f.ends_with(".pck"))
	var news := ""
	var list: Array = man.get("patches", [])
	for i in range(list.size() - 1, -1, -1):
		var r: Dictionary = list[i]
		var n: String = r.get("file", "")
		if n.begins_with("patch_") and n.ends_with(".pck") and not have.has(n):
			# big patches come in pieces (GitHub's 100 MB file limit): fetch each, then join them
			queue.append({"name": n, "size": int(r.get("size", 0)), "parts": r.get("parts", [n]), "i": 0})
		news += "[b]v%s[/b]  [color=#999]%s[/color]\n%s\n\n" % [r.get("version", "?"), r.get("date", ""), r.get("notes", "")]
	if man.has("full"):
		news = "[b]Latest full download: v%s[/b]\n%s\n\n" % [man.full.get("version", "?"), man.full.get("notes", "")] + news
	notes.text = news if news != "" else "No patch notes yet."
	queue.sort_custom(func(a, b): return a.name < b.name)
	_next()

func _next() -> void:
	if queue.is_empty():
		# 0.2.146: a patch loaded while the game's running doesn't replace scripts the engine has already read in, so
		# the first play after an update ran the old code (0.2.145's report showed 0.2.144's sprint). Start again:
		# at boot every patch goes in before any script is read
		if got_new and OS.get_environment("WASTELAND_NO_RESTART") == "":
			status.text = "Restarting to finish the update…"
			print("LAUNCHER restarting after the update to v%s" % _version())
			await get_tree().create_timer(0.6).timeout
			OS.set_restart_on_exit(true, OS.get_cmdline_args())
			get_tree().quit()
			return
		_ready_to_play("Up to date  ·  v%s" % _version())
		return
	current = queue.pop_front()
	_fetch_part()

func _fetch_part() -> void:
	var parts: Array = current.parts
	var pn: String = parts[current.i]
	var tmp := dir.path_join(pn + ".dl")
	# a piece already fully downloaded on an earlier try is kept
	if parts.size() > 1 and FileAccess.file_exists(dir.path_join(pn)):
		_part_done()
		return
	status.text = "Downloading %s  (%.0f MB)%s" % [current.name, current.size / 1048576.0, ("  ·  piece %d of %d" % [current.i + 1, parts.size()]) if parts.size() > 1 else ""]
	http.download_file = tmp
	http.timeout = 0.0          # big pieces take as long as they take; only the update list has a time limit
	http.request_completed.connect(_on_file, CONNECT_ONE_SHOT)
	http.request(BASE + pn, ["User-Agent: WastelandLauncher"])

func _on_file(result: int, code: int, _h: PackedStringArray, _b: PackedByteArray) -> void:
	http.download_file = ""
	var pn: String = current.parts[current.i]
	var tmp := dir.path_join(pn + ".dl")
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		DirAccess.remove_absolute(tmp)
		_ready_to_play("Download of %s stopped (%s). Open the game again to carry on from where it got to." % [pn, ("code %d" % code) if code else "connection dropped"])
		return
	DirAccess.rename_absolute(tmp, dir.path_join(pn))
	_part_done()

func _part_done() -> void:
	current.i += 1
	if current.i < current.parts.size():
		_fetch_part()
		return
	if current.parts.size() > 1:
		status.text = "Unpacking %s…" % current.name
		var out := FileAccess.open(dir.path_join(current.name + ".join"), FileAccess.WRITE)
		for pn in current.parts:
			var f := FileAccess.open(dir.path_join(pn), FileAccess.READ)
			while f.get_position() < f.get_length():
				out.store_buffer(f.get_buffer(8 * 1048576))
			f.close()
		out.close()
		for pn in current.parts:
			DirAccess.remove_absolute(dir.path_join(pn))
		DirAccess.rename_absolute(dir.path_join(current.name + ".join"), dir.path_join(current.name))
	got_new = true
	if ProjectSettings.load_resource_pack(dir.path_join(current.name), true):
		Boot.patches_loaded.append(current.name)
		if FileAccess.file_exists("res://version.txt"):
			Boot.version = FileAccess.get_file_as_string("res://version.txt").strip_edges()
	_next()

func _process(_dt: float) -> void:
	if not current.is_empty() and http.get_body_size() > 0:
		bar.value = 100.0 * http.get_downloaded_bytes() / max(1, http.get_body_size())

func _version() -> String:
	return Boot.version

func _ready_to_play(msg: String) -> void:
	print("LAUNCHER ", msg, " | version ", Boot.version, " | ", Boot.patches_loaded)
	current = {}
	status.text = msg
	bar.value = 100
	play.disabled = false
	play.grab_focus()
	if OS.get_environment("WASTELAND_AUTOPLAY") != "":
		_play()

func _play() -> void:
	get_tree().change_scene_to_file("res://scenes/main.tscn")

func _unhandled_input(e: InputEvent) -> void:
	if not play.disabled and e is InputEventKey and e.pressed and e.keycode in [KEY_ENTER, KEY_SPACE]:
		_play()

func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.06, 0.05)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_CENTER)
	v.custom_minimum_size = Vector2(900, 640)
	v.position = -v.custom_minimum_size * 0.5
	v.add_theme_constant_override("separation", 14)
	add_child(v)
	var t := Label.new()
	t.text = "WASTELAND"
	t.add_theme_font_size_override("font_size", 64)
	t.add_theme_color_override("font_color", ACCENT)
	v.add_child(t)
	var sub := Label.new()
	sub.text = "The Tweed, a few decades after   ·   v%s" % _version()
	sub.modulate = Color(1, 1, 1, 0.6)
	v.add_child(sub)
	status = Label.new()
	status.add_theme_font_size_override("font_size", 20)
	v.add_child(status)
	bar = ProgressBar.new()
	bar.custom_minimum_size.y = 14
	bar.show_percentage = false
	v.add_child(bar)
	var wn := Label.new()
	wn.text = "What's new"
	wn.add_theme_color_override("font_color", ACCENT)
	v.add_child(wn)
	notes = RichTextLabel.new()
	notes.bbcode_enabled = true
	notes.custom_minimum_size.y = 300
	notes.add_theme_font_size_override("normal_font_size", 16)
	v.add_child(notes)
	play = Button.new()
	play.text = "PLAY"
	play.disabled = true
	play.custom_minimum_size = Vector2(260, 56)
	play.add_theme_font_size_override("font_size", 26)
	play.pressed.connect(_play)
	# 0.2.91: which world: the full towns, or an empty one (no buildings, only the main roads and the tracks)
	var wrow := HBoxContainer.new()
	var wl := Label.new()
	wl.text = "World:"
	wrow.add_child(wl)
	var wo := OptionButton.new()
	# 0.2.102: Kinsale Island (generated, the tropics) first; the Tweed map kept
	wo.add_item("Kinsale Island: tropical rainforest, beaches, four towns")
	wo.add_item("Tweed Valley: full towns")
	wo.add_item("Tweed Valley: empty (main roads and tracks only)")
	wo.add_item("Magnetic Island (real LiDAR, work in progress)")
	var wname := WorldDef.name()
	wo.selected = 0 if wname == "tropic" else (3 if wname == "magnetic" else (2 if str(Settings.get_v("world_kind")) == "empty" else 1))
	wo.item_selected.connect(func(i):
		Settings.set_value("world", ["tropic", "tweed", "tweed", "magnetic"][i])
		if i in [1, 2]: Settings.set_value("world_kind", "empty" if i == 2 else "full"))
	wrow.add_child(wo)
	v.add_child(wrow)
	v.add_child(play)
