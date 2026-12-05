class_name BuildDoor
extends StaticBody3D
## A hinged door in a generated building. F opens or shuts it; a zombie leaning on a shut one pushes it open.
## The body is the leaf: it swings about its hinge edge (the parent pivot), away from whoever opened it.

var pivot: Node3D
var boards: Boards
var key := ""
var leaf_w := 0.82
var leaf_h := 2.0
var open := false
var _target := 0.0
var _angle := 0.0
var width := 0.82
var _snd: AudioStreamPlayer3D

static var _knob_mat: StandardMaterial3D
static var _glass_cache := {}

func setup(p: Node3D, w: float, h: float, mat: Material, glass := false, ext := true) -> void:
	pivot = p
	width = w
	leaf_w = w
	leaf_h = h
	add_to_group("doors")
	collision_layer = 1
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(w, h, 0.04)
	mi.mesh = bm
	mi.material_override = mat
	mi.position = Vector3(w * 0.5, h * 0.5, 0)
	# 0.2.114 (the processor): an inside door is only drawn close, an outside one to 90 m (was 110 for all)
	mi.visibility_range_end = 90.0 if ext else Buildings.INSIDE_R
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if ext else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("cull_tuned", true)
	add_child(mi)
	if glass:
		# a shop door: a timber frame round a big pane (0.2.114: one mesh, two surfaces; it was six meshes a door)
		var key := Vector2i(roundi(w * 100), roundi(h * 100))
		if not _glass_cache.has(key):
			var g := BuildGen.Geo.new()
			for e in [[Vector3(w * 0.5, 0.18, 0), Vector3(w, 0.36, 0.045)], [Vector3(w * 0.5, h - 0.06, 0), Vector3(w, 0.12, 0.045)],
					[Vector3(0.05, h * 0.5, 0), Vector3(0.1, h, 0.045)], [Vector3(w - 0.05, h * 0.5, 0), Vector3(0.1, h, 0.045)],
					[Vector3(w * 0.5, 1.05, 0), Vector3(w, 0.06, 0.045)]]:
				g.box("frame", Transform3D(Basis(), e[0]), e[1], false)
			g.box("glass", Transform3D(Basis(), Vector3(w * 0.5, 0.36 + (h - 0.48) * 0.5, 0)), Vector3(w - 0.2, h - 0.48, 0.008), false)
			_glass_cache[key] = g.commit(false)
		var am: ArrayMesh = _glass_cache[key]
		mi.mesh = am
		mi.position = Vector3.ZERO
		mi.material_override = null
		for si in am.get_surface_count():
			mi.set_surface_override_material(si, BuildGen.mat("glass") if am.surface_get_name(si) == "glass" else mat)
	var knob := MeshInstance3D.new()
	var km := BoxMesh.new()
	km.size = Vector3(0.05, 0.05, 0.14)
	knob.mesh = km
	if _knob_mat == null:
		_knob_mat = StandardMaterial3D.new()
		_knob_mat.albedo_color = Color(0.55, 0.5, 0.4)
		_knob_mat.metallic = 0.8
		_knob_mat.roughness = 0.4
	knob.material_override = _knob_mat
	knob.position = Vector3(w - 0.08, 1.0, 0)
	knob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	knob.visibility_range_end = 25.0
	add_child(knob)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(w - 0.02, h - 0.02, 0.05)
	cs.shape = bs
	cs.position = mi.position
	add_child(cs)
	set_meta("container_name", "door")

func hint() -> String:
	if boards: return boards.hint()
	return "F  Close door" if open else "F  Open door"

## Swing it from where `from` stands: away from them
func toggle(from := Vector3.INF) -> void:
	if boards:
		return
	if open:
		_target = 0.0
	else:
		var side := 1.0
		if from != Vector3.INF:
			var local := pivot.global_transform.affine_inverse() * from
			side = 1.0 if local.z > 0.0 else -1.0     # +angle swings the leaf toward -z, away from someone at +z
		_target = side * deg_to_rad(95.0)
	open = not open
	set_physics_process(true)

func push_open(from: Vector3) -> void:
	if not open and boards == null:
		toggle(from)

func _physics_process(dt: float) -> void:
	_angle = move_toward(_angle, _target, dt * 3.2)
	pivot.rotation.y = _angle
	if is_equal_approx(_angle, _target):
		set_physics_process(false)
