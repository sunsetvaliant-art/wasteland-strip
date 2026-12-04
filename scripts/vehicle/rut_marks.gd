class_name RutMarks
extends MultiMeshInstance3D
## 0.2.109: ruts: the grooves tyres leave in soft sand and mud (on the ground by its texture: the island's beaches, its
## mud flats and the cane country). A multimesh of quads laid on the ground with a groove across them: the middle
## pressed dark, the edges pushed up a little lighter; tinted for the ground (dry sand, wet sand, mud); deeper and darker
## the more the tyre sank. A ring buffer: the oldest go first (the tide and the wind would have them anyway).

const MAX := 9000
var next := 0

func _ready() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	q.orientation = PlaneMesh.FACE_Y
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _groove_tex()
	m.roughness = 0.95
	m.render_priority = -1
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = m
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = q
	multimesh.instance_count = MAX
	multimesh.visible_instance_count = 0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top_level = true

## across the rut: the pushed-up lips light, the bottom dark, a tread pattern faint in it
static func _groove_tex() -> Texture2D:
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var u := (x + 0.5) / 32.0 * 2.0 - 1.0          # -1 .. 1 across
			var lip := exp(-pow((absf(u) - 0.92) / 0.12, 2.0))
			var bottom := 1.0 - smoothstep(0.55, 0.85, absf(u))
			var tread := 0.9 + 0.1 * sin(y / 32.0 * TAU * 4.0 + absf(u) * 3.0)
			var v := 1.0 - 0.55 * bottom * tread + 0.35 * lip
			var a := clampf(bottom * 0.9 + lip * 0.6, 0.0, 1.0)
			img.set_pixel(x, y, Color(v, v, v, a))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func add(a: Vector3, b: Vector3, n: Vector3, width: float, col: Color) -> void:
	var d := b - a
	var L := d.length()
	if L < 0.01:
		return
	var z := d / L
	var x := n.cross(z).normalized()
	var y := z.cross(x).normalized()
	multimesh.set_instance_transform(next, Transform3D(Basis(x * width * 1.25, y, z * (L + 0.04)), (a + b) * 0.5))
	multimesh.set_instance_color(next, col)
	next = (next + 1) % MAX
	multimesh.visible_instance_count = maxi(multimesh.visible_instance_count, next if multimesh.visible_instance_count < MAX else MAX)
