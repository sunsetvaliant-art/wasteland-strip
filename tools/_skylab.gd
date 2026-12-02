extends SceneTree
## 0.2.95: the sky shader on its own (no world: fits the sandbox under Vulkan): the volumetric clouds, a storm cell and
## a shower placed by hand. env: COVER (0..1), CELL ("dist:bearing_deg:radius:strength:shower;..."), TOD (hour),
## CAMS ("name:yaw_deg:pitch_deg:height;..."), OUT dir
func _init():
	await process_frame
	var w := Node3D.new(); root.add_child(w)
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ShaderMaterial.new(); sm.shader = load("res://shaders/sky.gdshader")
	sky.sky_material = sm
	sky.process_mode = Sky.PROCESS_MODE_REALTIME
	env.background_mode = Environment.BG_SKY; env.sky = sky
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new(); we.environment = env; w.add_child(we)
	var fn := FastNoiseLite.new(); fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH; fn.fractal_octaves = 5; fn.frequency = 0.006
	var nt := NoiseTexture2D.new(); nt.width = 512; nt.height = 512; nt.seamless = true; nt.noise = fn
	sm.set_shader_parameter("noise", nt)
	var f3 := FastNoiseLite.new(); f3.noise_type = FastNoiseLite.TYPE_PERLIN; f3.fractal_octaves = 4; f3.frequency = 0.045
	var s3 := NoiseTexture3D.new(); s3.width = 64; s3.height = 64; s3.depth = 64; s3.seamless = true; s3.normalize = true; s3.noise = f3
	var c3 := FastNoiseLite.new(); c3.noise_type = FastNoiseLite.TYPE_CELLULAR; c3.cellular_return_type = FastNoiseLite.RETURN_DISTANCE; c3.fractal_octaves = 2; c3.frequency = 0.12
	var d3 := NoiseTexture3D.new(); d3.width = 32; d3.height = 32; d3.depth = 32; d3.seamless = true; d3.invert = true; d3.normalize = true; d3.noise = c3
	sm.set_shader_parameter("shape3d", s3); sm.set_shader_parameter("detail3d", d3)
	await s3.changed
	sm.set_shader_parameter("cover", float(OS.get_environment("COVER")) if OS.get_environment("COVER") != "" else 0.3)
	sm.set_shader_parameter("cover_here", 0.3)
	var cells: Array = []; var cellx: Array = []
	for st in OS.get_environment("CELL").split(";", false):
		var a := st.split(":")
		var b := deg_to_rad(float(a[1]))
		cells.append(Vector4(sin(b), -cos(b), float(a[0]), float(a[2])))
		cellx.append(Vector4(float(a[3]), 0.0, 0.37, float(a[4])))
	while cells.size() < 4:
		cells.append(Vector4(1, 0, 1e9, 1)); cellx.append(Vector4.ZERO)
	sm.set_shader_parameter("cells", cells); sm.set_shader_parameter("cellx", cellx)
	var tod := float(OS.get_environment("TOD")) if OS.get_environment("TOD") != "" else 15.0
	var u := (tod - 6.0) / 12.0 * PI
	var el := sin(u) * deg_to_rad(64.0); var az := deg_to_rad(90.0) - u
	var s := Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el))
	var sun := DirectionalLight3D.new(); w.add_child(sun); sun.global_basis = Basis.looking_at(-s, Vector3.UP)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(4000, 4000); g.mesh = pm; w.add_child(g)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.3, 0.42, 0.2); g.material_override = gm
	# 0.2.96 TERRAIN=1: a 60 km plain and a ridge 12 km off to the north, with the cloud quad over them (CloudFront)
	if OS.get_environment("TERRAIN") != "":
		pm.size = Vector2(120000, 120000)
		var rg := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(40000, 1600, 3000); rg.mesh = bm
		rg.position = Vector3(0, 0, -12000); rg.rotation.x = 0.0; w.add_child(rg)
		var rm := StandardMaterial3D.new(); rm.albedo_color = Color(0.25, 0.33, 0.22); rg.material_override = rm
		var fm := ShaderMaterial.new(); fm.shader = load("res://shaders/cloud_front.gdshader"); fm.render_priority = 110
		for k in ["top", "horizon", "cloud_col", "sun_col", "night", "cover", "noise", "shape3d", "detail3d", "drift", "cells", "cellx"]:
			var v = sm.get_shader_parameter(k)
			if v != null: fm.set_shader_parameter(k, v)
		fm.set_shader_parameter("sun_dir", s)
		var fq := MeshInstance3D.new(); var qm := QuadMesh.new(); qm.size = Vector2(2, 2); fq.mesh = qm; fq.material_override = fm
		fq.custom_aabb = AABB(Vector3(-1e6, -1e6, -1e6), Vector3(2e6, 2e6, 2e6)); w.add_child(fq)
		if OS.get_environment("NOFRONT") != "": fq.visible = false
	var cam := Camera3D.new(); cam.far = 60000.0; w.add_child(cam); cam.current = true
	var out := OS.get_environment("OUT") if OS.get_environment("OUT") != "" else "/tmp/shots"
	for c in OS.get_environment("CAMS").split(";", false):
		var a := c.split(":")
		cam.position = Vector3(0, float(a[3]), 0)
		cam.rotation = Vector3(deg_to_rad(float(a[2])), deg_to_rad(float(a[1])), 0)
		for _f in 12: await process_frame
		root.get_texture().get_image().save_png("%s/sky_%s.png" % [out, a[0]])
		print("SKY ", a[0])
	quit()
