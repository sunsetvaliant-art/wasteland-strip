class_name Floods
extends Node
## 0.2.86: the Tweed floods. A long storm sends the water up over the flood plain (it drains away again after); the
## Forge's Time & Weather tab can hold it at any height. The water is one sheet at the flood height that follows the
## camera, drawn with the rivers' shader in flood brown, left off the open sea; WaterLevel.flood carries the height to
## everything that floats or gets wet (boats, cars, trailers, people).

const RISE := 0.0055          # m/s the water comes up in a full storm (it slows as it gets higher: it drains)
const DRAIN := 1.0 / 900.0    # how much of the height drains away a second
const MAX := 9.0
const SIZE := 6000.0

static var inst: Floods
var main
var level := 0.0              # metres over the sea now
var hold := -1.0              # the Forge: held at this height (-1: natural)
var sheet: MeshInstance3D
var mat: ShaderMaterial

func setup(m) -> void:
	inst = self
	main = m
	sheet = MeshInstance3D.new()
	sheet.name = "FloodSheet"
	var pm := PlaneMesh.new()
	pm.size = Vector2(SIZE, SIZE)
	pm.subdivide_width = 24
	pm.subdivide_depth = 24
	sheet.mesh = pm
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.extra_cull_margin = 4.0
	if main.water_mat:
		mat = (main.water_mat as ShaderMaterial).duplicate()
		mat.set_shader_parameter("shallow", Color(0.34, 0.27, 0.17))
		mat.set_shader_parameter("deep", Color(0.17, 0.13, 0.08))
		mat.set_shader_parameter("clarity", 0.3)
		mat.set_shader_parameter("flow", 0.5)
		mat.set_shader_parameter("ripple_strength", 0.35)
		mat.set_shader_parameter("foam_max", 0.15)
		mat.set_shader_parameter("rough", 0.22)
		if ResourceLoader.exists(WorldDef.file("res://assets/world/sea_dist.png")):
			var t: Texture2D = load(WorldDef.file("res://assets/world/sea_dist.png"))
			mat.set_shader_parameter("sea_mask", t)
			mat.set_shader_parameter("sea_rect", Vector4(WorldDef.sea_origin().x, WorldDef.sea_origin().y, t.get_width() * 10.0, t.get_height() * 10.0))
			mat.set_shader_parameter("use_sea_mask", true)
		sheet.material_override = mat
	sheet.visible = false
	add_child(sheet)
	if OS.get_environment("FLOOD") != "": set_hold(OS.get_environment("FLOOD").to_float())

## The Forge: hold the water at h metres over the sea (0: dry), or let the weather run it again (h < 0)
func set_hold(h: float) -> void:
	hold = h
	if h >= 0.0: level = h
	_apply()

## 0.2.117: timed (Prof "floods")
func _process(dt: float) -> void:
	var _pt := Prof.t()
	_process_timed(dt)
	Prof.add("floods", _pt)

func _process_timed(dt: float) -> void:
	# 0.2.129: not on the islands: their creeks are short and steep, there's no flood plain, and the sheet (one flat
	# level, cut off the open sea in 10 m squares) showed as a dark still band over the shallows among the waves in
	# a storm (bug_20261207_085116). The Forge can still hold one there
	if WorldDef.tropic() and hold < 0.0:
		level = 0.0
		_apply()
		return
	if hold >= 0.0:
		level = hold
	else:
		var sky = SkyCycle.inst
		var storm := 0.0
		if sky:
			# only a storm (or the heavy end of rain) lifts the river
			storm = clampf((float(sky.rain) - 0.6) / 0.4, 0.0, 1.0)
		level += (RISE * storm - level * DRAIN) * dt
		level = clampf(level, 0.0, MAX)
	_apply()

func _apply() -> void:
	if main.water: main.water.flood = level if level > 0.03 else 0.0
	var show := level > 0.03
	sheet.visible = show
	if not show: return
	var cam := get_viewport().get_camera_3d()
	var c := cam.global_position if cam else Vector3.ZERO
	sheet.global_position = Vector3(snappedf(c.x, 50.0), WaterLevel.SEA + level, snappedf(c.z, 50.0))
