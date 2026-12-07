class_name Ocean
extends Node3D
## 0.2.102: the island's sea in 3D (shaders/ocean.gdshader). A round grid follows the camera, fine near it (about a
## metre) and coarser out to GRID_R; a flat sheet carries the same water on to the horizon. The waves are a sum of six
## Gerstner waves (the trade-wind swell from the east-south-east and what crosses it), smaller in the island's lee,
## plus the surf the shader builds near the shore. height() is the same open-water sum, so boats and swimmers ride
## the waves you see (the surf's breakers are only drawn). Env OCEAN_OFF=1: the old flat sea.

const GRID_R := 2400.0
const RINGS := 170
const SEGS := 224
const SEA := 0.1
## dir (travel, x z), wavelength m, height m (half the trough-to-crest)
const WAVES := [
	[Vector2(-0.94, -0.34), 96.0, 0.42], [Vector2(-0.80, -0.60), 71.0, 0.27], [Vector2(-0.99, 0.10), 53.0, 0.17],
	[Vector2(-0.70, -0.71), 31.0, 0.09], [Vector2(-0.45, -0.89), 19.0, 0.05], [Vector2(-0.97, -0.24), 12.0, 0.03]]

static var inst: Ocean
static var t := 0.0
static var swell := 1.0
var main
var fft: OceanFFT                 # 0.2.121: null on Compatibility (the Gerstner swells instead)
const FFT_K := 1.0                # the spectrum's heights, scaled for an island's coast
var mat: ShaderMaterial
var far_mat: ShaderMaterial
var grid: MeshInstance3D
var far: MeshInstance3D
var _depth_img: Image
var _dist_img: Image

static func active() -> bool:
	return inst != null

func setup(m, sea_mat: ShaderMaterial) -> void:
	inst = self
	main = m
	if not RenderingServer.global_shader_parameter_get_list().has(&"ocean_t"):
		RenderingServer.global_shader_parameter_add("ocean_t", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)
	mat = ShaderMaterial.new()
	mat.shader = load("res://shaders/ocean.gdshader")
	for k in ["ripple_tex", "foam_tex", "dist_tex", "dist_rect"]:
		mat.set_shader_parameter(k, sea_mat.get_shader_parameter(k))
	var st: Texture2D = load(WorldDef.DIR + "sea_depth.png")
	mat.set_shader_parameter("sea_tex", st)
	var wv := []
	for w in WAVES: wv.append(Plane(w[0].x, w[0].y, w[1], w[2]))
	mat.set_shader_parameter("waves", wv)
	mat.set_shader_parameter("grid_r", GRID_R)
	# 0.2.121: the open sea from an FFT of a real wave spectrum, where the GPU can run compute shaders
	if OceanFFT.can() and OS.get_environment("NO_FFT") == "":
		fft = OceanFFT.new()
		fft.name = "OceanFFT"
		add_child(fft)
		fft.bind(mat)
		mat.set_shader_parameter("fft_k", FFT_K)
		fft.failed.connect(_fft_failed)
	_depth_img = st.get_image()
	if _depth_img.is_compressed(): _depth_img.decompress()
	var dt: Texture2D = sea_mat.get_shader_parameter("dist_tex")
	if dt:
		_dist_img = dt.get_image()
		if _dist_img.is_compressed(): _dist_img.decompress()
	grid = MeshInstance3D.new()
	grid.name = "OceanGrid"
	grid.mesh = _polar()
	grid.material_override = mat
	grid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grid.extra_cull_margin = 16384.0
	add_child(grid)
	far_mat = mat.duplicate()
	far_mat.set_shader_parameter("is_far", true)
	far = MeshInstance3D.new()
	far.name = "OceanFar"
	var pm := PlaneMesh.new()
	pm.size = Vector2(90000, 90000)
	far.mesh = pm
	far.material_override = far_mat
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	far.position = Vector3(WorldDef.X0 + WorldDef.SIZE * 0.5, SEA, WorldDef.Z0 + WorldDef.SIZE * 0.5)
	add_child(far)
	print("OCEAN: %d x %d grid to %.0f m" % [RINGS, SEGS, GRID_R])

## rings whose spacing grows with distance: ~0.8 m at the camera, ~35 m at the edge
func _polar() -> ArrayMesh:
	var g := 0.0255
	var vs := PackedVector3Array(); var idx := PackedInt32Array()
	var rs := PackedFloat32Array()
	for i in RINGS + 1:
		var r := 0.8 * (pow(1.0 + g, i) - 1.0) / g
		rs.append(r)
	var k := GRID_R / rs[RINGS]
	vs.append(Vector3.ZERO)
	for i in range(1, RINGS + 1):
		var r := rs[i] * k
		for j in SEGS:
			var a := TAU * j / SEGS
			vs.append(Vector3(cos(a) * r, 0.0, sin(a) * r))
	for j in SEGS:
		idx.append_array(PackedInt32Array([0, 1 + (j + 1) % SEGS, 1 + j]))
	for i in range(1, RINGS):
		var b0 := 1 + (i - 1) * SEGS; var b1 := 1 + i * SEGS
		for j in SEGS:
			var j1 := (j + 1) % SEGS
			idx.append_array(PackedInt32Array([b0 + j, b0 + j1, b1 + j, b0 + j1, b1 + j1, b1 + j]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	var ns := PackedVector3Array(); ns.resize(vs.size()); ns.fill(Vector3.UP)
	arr[Mesh.ARRAY_NORMAL] = ns
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.custom_aabb = AABB(Vector3(-GRID_R, -8, -GRID_R), Vector3(GRID_R * 2, 16, GRID_R * 2))
	return am

func _process(dt: float) -> void:
	t = fmod(t + dt, 3600.0 * 8.0)
	RenderingServer.global_shader_parameter_set("ocean_t", t)
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var c := cam.global_position
	# the grid snapped to 4 m (it's sampled in world space: the waves don't slide when it moves)
	grid.global_position = Vector3(snappedf(c.x, 4.0), SEA, snappedf(c.z, 4.0))
	mat.set_shader_parameter("cam", c)
	far_mat.set_shader_parameter("cam", c)
	# the weather lifts the sea
	var sw := 1.0
	# (0.2.128: the sky's wind is _wind; this read "wind", never there, so the swell never followed the weather)
	if main and main.get("sky") and main.sky.get("_wind") != null: sw = clampf(0.7 + float(main.sky.get("_wind")) * 0.5, 0.6, 1.8)
	swell = lerpf(swell, sw, clampf(dt * 0.1, 0.0, 1.0))
	mat.set_shader_parameter("swell", swell)

## how deep and how open to the swell, from sea_depth.png
func _sea(x: float, z: float) -> Vector2:
	if _depth_img == null: return Vector2(60.0, 1.0)
	var px := int((x - WorldDef.X0) / 10.0); var pz := int((z - WorldDef.Z0) / 10.0)
	if px < 0 or pz < 0 or px >= _depth_img.get_width() or pz >= _depth_img.get_height(): return Vector2(60.0, 1.0)
	var c := _depth_img.get_pixel(px, pz)
	return Vector2(c.g * c.g * 60.0, c.a)

func _out(x: float, z: float) -> float:
	if _dist_img == null: return 4000.0
	var px := int((x - WorldDef.X0) / 10.0); var pz := int((z - WorldDef.Z0) / 10.0)
	if px < 0 or pz < 0 or px >= _dist_img.get_width() or pz >= _dist_img.get_height(): return 4000.0
	var c := _dist_img.get_pixel(px, pz)
	var e := (roundf(c.r * 255.0) * 256.0 + roundf(c.g * 255.0)) / 65535.0
	return e * e * 4000.0

## the open water's surface here, as the shader moves it (the Gerstner sum at the point whose crest is over x, z:
## one step back along the horizontal push)
static func height(x: float, z: float) -> float:
	if inst == null: return SEA
	return inst._height(x, z)

func _fft_failed() -> void:
	mat.set_shader_parameter("fft_on", false)
	if fft: fft.queue_free()
	fft = null

func _height(x: float, z: float) -> float:
	var sa := _sea(x, z)
	var d := _out(x, z)
	var open := smoothstep(4.0, 14.0, sa.x) * smoothstep(60.0, 260.0, d)
	var expo := lerpf(0.25, 1.0, sa.y)
	if fft == null or not fft.ok:
		if open <= 0.0: return SEA
	if fft != null and fft.ok:
		# the swell cascade's height (the shorter ones are a few tens of cm: left out), a step back along its push
		# (in to the beach, as the shader carries it)
		var A := swell * expo * expo * clampf(sa.x / 8.0, 0.12, 1.0) * smoothstep(2.0, 30.0, d) * lerpf(0.4, 1.0, smoothstep(0.0, 1.0, sa.x / (0.1 * float(OceanFFT.TILES[0])))) * FFT_K
		var d0 := fft.sample(x, z)
		var d1 := fft.sample(x - d0.x * A, z - d0.z * A)
		return SEA + d1.y * A
	var q := Vector2(x, z)
	for pass_i in 2:
		var dx := Vector2.ZERO
		var y := 0.0
		for i in WAVES.size():
			var w: Array = WAVES[i]
			var k := TAU / float(w[1])
			var om := sqrt(9.81 * k)
			var A := float(w[2]) * swell * expo * open
			var th := k * (w[0] as Vector2).dot(q) - om * t + float(i) * 1.7
			dx += -0.55 * A * (w[0] as Vector2) * sin(th)
			y += A * cos(th)
		if pass_i == 1: return SEA + y
		q = Vector2(x, z) - dx
	return SEA
