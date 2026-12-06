class_name TyreDeform
## 0.2.120: the tyre sat down on the ground the way BeamNG's do: the tread under the hub flattened to the loaded
## radius (a patch on the ground, longer the softer the tyre), and the sidewalls either side of the patch bulged out
## by about half what it's sat down. It's done in the vertex shader, against the ground's way (not the wheel's), so
## the flat stays at the bottom while the wheel turns. Each wheel's materials are swapped for copies of this shader
## that carry the original's colour, textures and finish (each wheel its own copies: they're told where its hub,
## axle and ground are every frame).

static var _sh := {}

static func _shader(cull_off: bool, nrm := true) -> Shader:
	var key := ("off" if cull_off else "back") + ("_n" if nrm else "")
	if _sh.has(key): return _sh[key]
	var s := Shader.new()
	s.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, %s, diffuse_burley, specular_schlick_ggx;
uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D tex_albedo : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float normal_scale = 1.0;
uniform bool use_normal = false;
uniform float roughness = 1.0;
uniform sampler2D tex_rough : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 rough_ch = vec4(1.0, 0.0, 0.0, 0.0);
uniform float metallic = 0.0;
uniform sampler2D tex_metal : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 metal_ch = vec4(1.0, 0.0, 0.0, 0.0);
uniform float specular = 0.5;
uniform vec3 uv1_scale = vec3(1.0);
uniform vec3 uv1_offset = vec3(0.0);
// the tyre: hub (world) and its free radius; the way to the ground (world) and the loaded radius (0: off); the axle
// (world) and the bulge (m)
uniform vec4 tyre_h = vec4(0.0);
uniform vec4 tyre_n = vec4(0.0, -1.0, 0.0, 0.0);
uniform vec4 tyre_a = vec4(1.0, 0.0, 0.0, 0.0);
void vertex() {
	UV = UV * uv1_scale.xy + uv1_offset.xy;
	if (tyre_n.w > 0.0) {
		vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		vec3 rel = wp - tyre_h.xyz;
		float lat = dot(rel, tyre_a.xyz);
		vec3 radial = rel - tyre_a.xyz * lat;
		float rr = length(radial);
		float down = dot(radial, tyre_n.xyz);
		float R = tyre_h.w;
		float rl = tyre_n.w;
		// the tread under the hub: flat on the ground
		if (down > rl) wp -= tyre_n.xyz * (down - rl);
		// the sidewalls round the patch: out, most at the bottom, nothing at the rim
		float near = smoothstep(rl - R * 0.45, rl, down);
		float rub = smoothstep(R * 0.58, R * 0.86, rr);
		wp += tyre_a.xyz * sign(lat) * tyre_a.w * near * rub * clamp(abs(lat) / 0.06, 0.0, 1.0);
		VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
	}
}
void fragment() {
	vec4 a = texture(tex_albedo, UV) * albedo;
	ALBEDO = a.rgb;
	ROUGHNESS = roughness * dot(texture(tex_rough, UV), rough_ch);
	METALLIC = metallic * dot(texture(tex_metal, UV), metal_ch);
	SPECULAR = specular;
	%s
}
""" % ["cull_disabled" if cull_off else "cull_back", "if (use_normal) { NORMAL_MAP = texture(tex_normal, UV).rgb; NORMAL_MAP_DEPTH = normal_scale; }" if nrm else ""]
	_sh[key] = s
	return s

const CH := [Vector4(1, 0, 0, 0), Vector4(0, 1, 0, 0), Vector4(0, 0, 1, 0), Vector4(0, 0, 0, 1), Vector4(0.333, 0.333, 0.333, 0)]

## The shader's copy of a material (null if it's one we can't carry over: see-through ones, or shaders of its own)
static func copy_of(src: Material, nrm := true) -> ShaderMaterial:
	if not (src is StandardMaterial3D) and not (src is ORMMaterial3D): return null
	var b := src as BaseMaterial3D
	if b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: return null
	var m := ShaderMaterial.new()
	m.shader = _shader(b.cull_mode == BaseMaterial3D.CULL_DISABLED, nrm)
	m.set_shader_parameter("albedo", b.albedo_color)
	if b.albedo_texture: m.set_shader_parameter("tex_albedo", b.albedo_texture)
	if b.normal_enabled and b.normal_texture:
		m.set_shader_parameter("use_normal", true)
		m.set_shader_parameter("tex_normal", b.normal_texture)
		m.set_shader_parameter("normal_scale", b.normal_scale)
	m.set_shader_parameter("roughness", b.roughness)
	m.set_shader_parameter("metallic", b.metallic)
	m.set_shader_parameter("specular", b.metallic_specular)
	if b is ORMMaterial3D:
		if b.orm_texture:
			m.set_shader_parameter("tex_rough", b.orm_texture)
			m.set_shader_parameter("rough_ch", CH[1])
			m.set_shader_parameter("tex_metal", b.orm_texture)
			m.set_shader_parameter("metal_ch", CH[2])
	else:
		if b.roughness_texture:
			m.set_shader_parameter("tex_rough", b.roughness_texture)
			m.set_shader_parameter("rough_ch", CH[clampi(int(b.roughness_texture_channel), 0, 4)])
		if b.metallic_texture:
			m.set_shader_parameter("tex_metal", b.metallic_texture)
			m.set_shader_parameter("metal_ch", CH[clampi(int(b.metallic_texture_channel), 0, 4)])
	m.set_shader_parameter("uv1_scale", b.uv1_scale)
	m.set_shader_parameter("uv1_offset", b.uv1_offset)
	return m

## Swap a wheel model's materials for its own deforming copies; returns them (to be told where the ground is)
static func fit(model: Node) -> Array:
	var mats: Array = []
	var seen := {}
	for n in model.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null or mi.material_override != null: continue
		for i in mi.mesh.get_surface_count():
			var src := mi.get_active_material(i)
			if src == null: continue
			# (a mesh without tangents can't take a normal map: Godot warns every frame and it shades wrong)
			var tan: bool = not (mi.mesh is ArrayMesh) or ((mi.mesh as ArrayMesh).surface_get_format(i) & Mesh.ARRAY_FORMAT_TANGENT) != 0
			var key := "%d_%s" % [src.get_instance_id(), tan]
			var m: ShaderMaterial = seen.get(key)
			if m == null:
				m = copy_of(src, tan)
				if m == null: continue
				seen[key] = m
				mats.append(m)
			mi.set_surface_override_material(i, m)
	return mats

## This frame: hub (world), free radius, the way down to the ground (world), how far it's sat down, the axle (world)
static func pose(mats: Array, hub: Vector3, r: float, down: Vector3, defl: float, axle: Vector3) -> void:
	var on := defl > 0.002
	for m in mats:
		var sm := m as ShaderMaterial
		sm.set_shader_parameter("tyre_h", Vector4(hub.x, hub.y, hub.z, r))
		sm.set_shader_parameter("tyre_n", Vector4(down.x, down.y, down.z, r - defl if on else 0.0))
		sm.set_shader_parameter("tyre_a", Vector4(axle.x, axle.y, axle.z, defl * 0.55))
