extends Node3D
## The sea shader on a patch of the real beach, without the whole world (which won't fit in the sandbox under Vulkan).
## Ground from /tmp/seatest_h.bin + _c.bin (float32 heights / RGB8, 5 m grid; /tmp/seatest.txt = "w h x0 z0"),
## made from tools/coast_fix.py's CF_DEBUG crop. env SEA_CAMS = "name:x:y:z:yaw:pitch;..." -> /tmp/shots/sea_<name>.png
## (two frames 3 s apart: _a and _b)
func _ready() -> void:
	var info := FileAccess.get_file_as_string("/tmp/seatest.txt").split(" ")
	var w := int(info[0]); var h := int(info[1]); var x0 := float(info[2]); var z0 := float(info[3])
	var sp := float(info[4]) if info.size() > 4 else 5.0          # grid spacing (m)
	var hb := FileAccess.get_file_as_bytes("/tmp/seatest_h.bin")
	var cb := FileAccess.get_file_as_bytes("/tmp/seatest_c.bin")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in h:
		for i in w:
			var k := j * w + i
			st.set_color(Color8(cb[k * 3], cb[k * 3 + 1], cb[k * 3 + 2]))
			st.set_uv(Vector2(i, j) * 0.25)
			st.add_vertex(Vector3(x0 + i * sp, hb.decode_float(k * 4), z0 + j * sp))
	for j in h - 1:
		for i in w - 1:
			var a := j * w + i
			st.add_index(a); st.add_index(a + 1); st.add_index(a + w)
			st.add_index(a + 1); st.add_index(a + w + 1); st.add_index(a + w)
	st.generate_normals()
	var gm := MeshInstance3D.new()
	gm.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	var nz := NoiseTexture2D.new(); nz.noise = FastNoiseLite.new(); nz.noise.frequency = 0.2; nz.seamless = true
	mat.detail_enabled = true; mat.detail_albedo = nz; mat.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	gm.material_override = mat
	add_child(gm)
	if OS.get_environment("SWASH") != "":
		# 0.2.92: the ground with the swash on it (scripts/world/swash.gd: what's added to the terrain's own shader)
		var sh := Shader.new()
		sh.code = "shader_type spatial;\nvarying vec3 v_vertex;\n" + Swash.UNIFORMS + "\nvoid vertex() { v_vertex = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }\nvoid fragment() {\n\tALBEDO = COLOR.rgb * (0.85 + 0.3 * _sw_n(v_vertex.xz * 2.0));\n\tROUGHNESS = 0.92;\n\tSPECULAR = 0.3;\n\tNORMAL_MAP = vec3(0.5, 0.5, 1.0);\n" + Swash.BLOCK.replace("SW_Y", "v_vertex.y") + "}\n"
		var swm := ShaderMaterial.new()
		swm.shader = sh
		var sd0: Texture2D = load("res://assets/world/sea_dist.png")
		swm.set_shader_parameter("_sw_dist", sd0)
		swm.set_shader_parameter("_sw_rect", Vector4(12000.0, -20480.0, sd0.get_width() * 10.0, sd0.get_height() * 10.0))
		swm.set_shader_parameter("_sw_on", true)
		gm.material_override = swm
		set_meta("swm", swm)
	var env := Environment.new()
	var sky := Sky.new(); sky.sky_material = ProceduralSkyMaterial.new()
	env.background_mode = Environment.BG_SKY; env.sky = sky
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-35, 70, 0); sun.shadow_enabled = true; add_child(sun)
	if OS.get_environment("VFOG") != "":
		# 0.2.94: the valley fog (shaders/valley_fog.gdshader) over this crop, at VFOG_TOD, the sun where SkyCycle has it
		var tod := float(OS.get_environment("VFOG_TOD")) if OS.get_environment("VFOG_TOD") != "" else 7.0
		var u := (tod - 6.0) / 12.0 * PI
		var el := sin(u) * deg_to_rad(64.0)
		var az := deg_to_rad(90.0) - u
		var s := Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el))
		sun.global_basis = Basis.looking_at(-s, Vector3.UP)
		sun.light_color = Color(1.0, 0.85, 0.7)
		var fq := MeshInstance3D.new()
		var qm := QuadMesh.new(); qm.size = Vector2(2, 2); fq.mesh = qm
		fq.custom_aabb = AABB(Vector3(-1e6, -1e6, -1e6), Vector3(2e6, 2e6, 2e6))
		var fm := ShaderMaterial.new(); fm.shader = load("res://shaders/valley_fog.gdshader")
		var vft: Texture2D = load("res://assets/world/valley_fog.png")
		var nz2 := NoiseTexture2D.new(); var fnz := FastNoiseLite.new(); fnz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH; fnz.frequency = 0.01; fnz.fractal_octaves = 4; nz2.noise = fnz; nz2.seamless = true; nz2.width = 256; nz2.height = 256
		fm.set_shader_parameter("fogmap", vft); fm.set_shader_parameter("noise", nz2)
		fm.set_shader_parameter("amount", float(OS.get_environment("VFOG")))
		fm.set_shader_parameter("tod", tod)
		fm.set_shader_parameter("sun_dir", s)
		fm.set_shader_parameter("sun_col", Color(1.0, 0.85, 0.7))
		fm.set_shader_parameter("amb_col", Color(0.55, 0.62, 0.72))
		fm.render_priority = 120
		fm.set_shader_parameter("y_top", float(OS.get_environment("VFOG_TOP")) if OS.get_environment("VFOG_TOP") != "" else 420.0)
		fq.material_override = fm
		add_child(fq)
	# the sea, as main.gd builds it
	var rn := FastNoiseLite.new(); rn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH; rn.frequency = 0.012; rn.fractal_octaves = 4
	var rt := NoiseTexture2D.new(); rt.width = 512; rt.height = 512; rt.seamless = true; rt.as_normal_map = true; rt.bump_strength = 6.0; rt.noise = rn
	var fn2 := FastNoiseLite.new(); fn2.frequency = 0.03
	var ft := NoiseTexture2D.new(); ft.width = 256; ft.height = 256; ft.seamless = true; ft.noise = fn2
	await rt.changed
	var sea := MeshInstance3D.new()
	var pm := PlaneMesh.new(); pm.size = Vector2(80000, 80000); pm.subdivide_width = 64; pm.subdivide_depth = 64
	sea.mesh = pm
	var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/sea.gdshader")
	sm.set_shader_parameter("ripple_tex", rt); sm.set_shader_parameter("foam_tex", ft)
	if has_meta("swm"): (get_meta("swm") as ShaderMaterial).set_shader_parameter("_sw_foam", ft)
	var sd: Texture2D = load("res://assets/world/sea_dist.png")
	sm.set_shader_parameter("dist_tex", sd)
	sm.set_shader_parameter("dist_rect", Vector4(12000.0, -20480.0, sd.get_width() * 10.0, sd.get_height() * 10.0))
	sea.material_override = sm
	sea.position = Vector3(7040, 0.1, -960)
	add_child(sea)
	var cam := Camera3D.new(); cam.far = 20000.0; add_child(cam); cam.current = true
	for step in OS.get_environment("SEA_CAMS").split(";", false):
		var a := step.split(":")
		cam.position = Vector3(float(a[1]), float(a[2]), float(a[3]))
		cam.rotation = Vector3(float(a[5]), float(a[4]), 0)
		for _i in 20: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("/tmp/shots/sea_%s_a.png" % a[0])
		for k in ["b", "c", "d"]:
			await get_tree().create_timer(float(OS.get_environment("SEA_GAP")) if OS.get_environment("SEA_GAP") != "" else 3.0).timeout
			get_viewport().get_texture().get_image().save_png("/tmp/shots/sea_%s_%s.png" % [a[0], k])
		print("SEA shot ", a[0])
	get_tree().quit()
