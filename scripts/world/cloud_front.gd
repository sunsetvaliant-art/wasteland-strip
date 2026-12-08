class_name CloudFront
extends Node3D
## 0.2.96: the clouds and the rain shafts in front of the hills and the ground (shaders/cloud_front.gdshader). The sky
## only draws them where it shows, so a range on the skyline cut a storm off and from up high the clouds under you
## weren't there over the country (bug 214743). This draws them over everything else in the picture, out as far as
## what's there. It takes the sky's settings (SkyCycle and Storms set those) every frame.
## Env CLOUDFRONT_OFF=1. Not in the compatibility renderer (its sky has no clouds to match).

const SHARED := ["top", "horizon", "cloud_col", "sun_col", "night", "cover", "noise", "shape3d", "detail3d", "drift", "cells", "cellx",
	"caps", "cap_k", "wind_dir", "nubis", "top_now"]
var main
var _mi: MeshInstance3D
var _mat: ShaderMaterial

func setup(m) -> void:
	main = m
	if OS.get_environment("CLOUDFRONT_OFF") != "" or RenderingServer.get_current_rendering_method() == "gl_compatibility":
		set_process(false)
		return
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/cloud_front.gdshader")
	_mat.render_priority = 110            # under the valley fog (120): the fog's nearer
	_mi = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(2.0, 2.0)
	_mi.mesh = q
	_mi.material_override = _mat
	_mi.custom_aabb = AABB(Vector3(-1e6, -1e6, -1e6), Vector3(2e6, 2e6, 2e6))
	_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mi)

func _process(_dt: float) -> void:
	var sky: SkyCycle = SkyCycle.inst
	if _mat == null or sky == null or sky.sky_sh == null: return
	for k in SHARED:
		_mat.set_shader_parameter(k, sky.sky_sh.get_shader_parameter(k))
	if main and main.sun:
		_mat.set_shader_parameter("sun_dir", main.sun.global_basis.z)
	# fewer steps on the lower settings (most of the time there's nothing to march anyway)
	var hi := int(Settings.get_v("shadow_quality")) >= 2
	_mat.set_shader_parameter("steps", 48 if hi else 32)
	_mat.set_shader_parameter("light_steps", 4 if hi else 3)
