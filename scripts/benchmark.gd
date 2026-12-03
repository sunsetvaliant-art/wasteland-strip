class_name Benchmark
extends Node
## 0.2.100: the same flight every time over three kinds of country (a town, the bush, the coast), timed frame by frame:
## frames a second, the slowest 1%, and where each frame went (the game's scripts, physics, the renderer's work on
## the processor, the graphics card). The result is written to user://benchmark.txt and goes with every bug report,
## so a change can be checked against the user's own machine. Esc menu > Benchmark; env BENCH=1 runs it at start.

const OUT := "user://benchmark.txt"
## name, start (x, z), heading (x, z): each leg flies 240 m at 12 m/s, 22 m up, after 15 s for the area to load
const TWEED_LEGS := [
	["town (Murwillumbah)", Vector2(-760, -89), Vector2(1, 0)],
	["bush", Vector2(6581, -4), Vector2(0, -1)],
	["coast (the Heads)", Vector2(14063, -16910), Vector2(0, 1)],
]
## 0.2.102: Kinsale Island's: Port Kinsale, the rainforest on the range road, the east coast's surf beach
const ISLAND_LEGS := [
	["town (Port Kinsale)", Vector2(-6520, 430), Vector2(1, 0)],
	["rainforest", Vector2(-4041, -1513), Vector2(0.9, 0.44)],
	["coast (the east beach)", Vector2(330, -1450), Vector2(0.1, -1)],
]
var LEGS: Array = ISLAND_LEGS if WorldDef.tropic() else TWEED_LEGS
const SPEED := 12.0
const LEG_M := 240.0
const SETTLE := 15.0

var main
var running := false
var _cam: Camera3D
var _old_cam: Camera3D
var _label: Label
var _leg := 0
var _t := 0.0
var _samples: Array = []
var _results: Array = []
var _player_pos := Vector3.ZERO
var _player_pm := 0

func setup(m) -> void:
	main = m
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.get_environment("BENCH") != "":
		get_tree().create_timer(20.0).timeout.connect(start)

func start() -> void:
	print("BENCH start (player %s)" % str(main.player != null if main else false))
	if running or main == null or main.player == null: return
	running = true
	get_tree().paused = false
	_results.clear()
	_old_cam = get_viewport().get_camera_3d()
	_player_pos = main.player.global_position
	_player_pm = main.player.process_mode
	main.player.process_mode = Node.PROCESS_MODE_DISABLED
	_cam = Camera3D.new()
	_cam.far = 48000.0
	main.add_child(_cam)
	_cam.current = true
	var cl := CanvasLayer.new()
	cl.layer = 60
	add_child(cl)
	_label = Label.new()
	_label.position = Vector2(24, 24)
	_label.add_theme_font_size_override("font_size", 20)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 6)
	cl.add_child(_label)
	_begin_leg(0)

func _begin_leg(i: int) -> void:
	print("BENCH leg ", i)
	_leg = i
	_t = -SETTLE
	_samples.clear()
	_place(0.0)

func _place(dist: float) -> void:
	var L: Array = LEGS[_leg]
	var s: Vector2 = L[1]
	var h: Vector2 = (L[2] as Vector2).normalized()
	var p := s + h * dist
	var gy: float = main.height_at(p.x, p.y)
	main.player.global_position = Vector3(p.x, gy + 0.1, p.y)
	var eye := Vector3(p.x, gy + 22.0, p.y)
	var ahead := Vector3(p.x + h.x * 60.0, gy, p.y + h.y * 60.0)
	_cam.look_at_from_position(eye, ahead, Vector3.UP)

func _process(dt: float) -> void:
	if not running: return
	_t += dt
	if get_tree().paused:
		if OS.get_environment("BENCH") != "": get_tree().paused = false
		else:
			_finish()                   # (the menu came up: stop)
			return
	if _t < 0.0:
		_label.text = "Benchmark: %s, loading (%d s)" % [LEGS[_leg][0], ceili(-_t)]
		return
	var dist := minf(_t * SPEED, LEG_M)
	_place(dist)
	var vp: RID = get_viewport().get_viewport_rid()
	_samples.append([dt * 1000.0, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu(),
		RenderingServer.viewport_get_measured_render_time_gpu(vp),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)])
	_label.text = "Benchmark: %s  %d / %d m   (Esc to stop)" % [LEGS[_leg][0], int(dist), int(LEG_M)]
	if dist >= LEG_M:
		_results.append(_sum(LEGS[_leg][0], _samples))
		if _leg + 1 < LEGS.size(): _begin_leg(_leg + 1)
		else: _finish()

func _unhandled_input(e: InputEvent) -> void:
	if running and e.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_finish()

func _sum(name: String, ss: Array) -> Dictionary:
	if ss.is_empty(): return {"leg": name, "frames": 0}
	var n := float(ss.size())
	var s := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	var walls := []
	for r in ss:
		for i in 7: s[i] += float(r[i])
		walls.append(float(r[0]))
	walls.sort()
	var d := {"leg": name, "frames": ss.size(), "fps": snappedf(1000.0 / (s[0] / n), 0.1),
		"low_1pc_fps": snappedf(1000.0 / maxf(float(walls[mini(int(walls.size() * 0.99), walls.size() - 1)]), 0.1), 0.1),
		"scripts_ms": snappedf(s[1] / n, 0.01), "physics_ms": snappedf(s[2] / n, 0.01), "renderer_ms": snappedf(s[3] / n, 0.01),
		"gpu_ms": snappedf(s[4] / n, 0.01), "draws": int(s[5] / n), "triangles": int(s[6] / n)}
	var cpu: float = d.scripts_ms + d.physics_ms + d.renderer_ms
	d.held_back_by = "graphics card" if d.gpu_ms > cpu * 1.1 else ("processor" if cpu > d.gpu_ms * 1.1 else "both")
	return d

func _finish() -> void:
	if not running: return
	if _t > 2.0 and _results.size() == _leg: _results.append(_sum(LEGS[_leg][0], _samples))
	running = false
	var lines := ["Wasteland benchmark  v%s  %s" % [Boot.version, Time.get_datetime_string_from_system()],
		"%s  ·  window %s  ·  render scale %s  ·  shadows %s  ·  volumetric fog %s" % [RenderingServer.get_video_adapter_name(),
			str(get_viewport().size), str(Settings.get_v("render_scale")), str(Settings.get_v("shadow_quality")), str(Settings.get_v("volumetric_fog"))]]
	for r in _results:
		if int(r.frames) == 0: continue
		lines.append("%-20s %5.1f fps (1%% low %5.1f) · scripts %5.1f ms · physics %5.1f · renderer %5.1f · graphics card %5.1f · %d draws · %dk triangles · held back by the %s" % [
			r.leg, r.fps, r.low_1pc_fps, r.scripts_ms, r.physics_ms, r.renderer_ms, r.gpu_ms, r.draws, r.triangles / 1000, r.held_back_by])
	var txt := "\n".join(lines)
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	if f:
		f.store_string(txt + "\n")
		f.close()
	print("BENCH\n", txt)
	_label.text = txt + "\n\n(saved; it goes with your next F9 bug report)"
	get_tree().create_timer(25.0).timeout.connect(func(): if is_instance_valid(_label) and not running: _label.text = "")
	main.player.global_position = _player_pos
	main.player.process_mode = _player_pm
	if is_instance_valid(_old_cam): _old_cam.current = true
	_cam.queue_free()
