extends Node3D
## the sky on its own (SkyCycle with a stand-in main): SKY_CASES="tod,cover,pitch,yaw_deg,label;..." to /tmp/sky/<label>.png
var env: Environment
var sun: DirectionalLight3D
var net = null
func _ready() -> void:
	env = Environment.new()
	var sky := Sky.new(); sky.sky_material = ProceduralSkyMaterial.new(); env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	sun = DirectionalLight3D.new(); add_child(sun)
	var g := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(400, 400); g.mesh = pm; add_child(g)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.3, 0.35, 0.22); g.material_override = gm
	var box := MeshInstance3D.new(); box.mesh = BoxMesh.new(); box.position = Vector3(0, 0.5, -6); add_child(box)
	var sc := SkyCycle.new(); add_child(sc); sc.setup(self)
	if OS.get_environment("SKY_CAP") != "":
		var cs: Array[Vector4] = [Vector4(0, -2600, 480, 650), Vector4(0, 0, 0, 0), Vector4(0, 0, 0, 0), Vector4(0, 0, 0, 0), Vector4(0, 0, 0, 0), Vector4(0, 0, 0, 0)]
		sc.sky_sh.set_shader_parameter("caps", cs)
		sc._peaks_done = true
		# a mountain under it: a cone 480 m high, 1.6 km round
		var mt := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 60.0; cm.bottom_radius = 1600.0; cm.height = 480.0
		cm.radial_segments = 48; mt.mesh = cm; mt.position = Vector3(0, 240.0, -2600); add_child(mt)
		var mm := StandardMaterial3D.new(); mm.albedo_color = Color(0.22, 0.3, 0.16); mt.material_override = mm
		pm.size = Vector2(12000, 12000)
		var cf := CloudFront.new(); add_child(cf); cf.setup(self)
	var cam := Camera3D.new(); add_child(cam); cam.fov = 74; cam.current = true; cam.position = Vector3(0, 1.7, 0)
	for c in OS.get_environment("SKY_CASES").split(";", false):
		var a := c.split(",")
		sc.tod = float(a[0]); sc.cloud = float(a[1]); sc.base_cloud = float(a[1])
		cam.rotation = Vector3(float(a[2]), deg_to_rad(float(a[3])), 0)
		for f in 20:
			sc._apply_light(1.0 / 30.0)
			if a[3] == "M" and not sc._moon.is_empty():
				var md: Vector3 = sc._moon.moon
				cam.look_at(cam.global_position + md.lerp(Vector3(md.x, 0, md.z).normalized(), float(a[2])), Vector3.UP)
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/sky/%s.png" % a[4])
		print("SKY px ", sc.sky_sh.get_shader_parameter("px_ang"), " ", a[4], " night ", snappedf(sc.night, 0.01), " moon E ", snappedf(sc.moon.light_energy, 0.001), " lit ", snappedf(sc.moon_lit, 0.01))
	get_tree().quit()
