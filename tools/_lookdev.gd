extends Node3D
## Look-development scene: the game's real sky, sun and post (main.gd's _build_environment) over a patch of Terrain3D
## painted in strips of every ground texture, with plants stood on it, photographed from set cameras. Runs under Vulkan
## in the sandbox (the whole world doesn't fit there). Env:
##   LD_CAMS  = "name:x:y:z:yaw:pitch;..."  -> /tmp/shots/ld_<name>.png
##   LD_PLANTS = "key,key,..." veg keys (assets/veg/<key>.res) stood in a row along x at z = 40, or "" for none
##   LD_GLB    = "path@height,..." extra models (gltf/glb) stood in a row at z = 70
##   LD_TEX    = "0,4,8" texture ids for the strips (default all), strips 24 m wide along x from x = -150
##   LD_TOD    = sun pitch in degrees (default -52)
const M := preload("res://scripts/main.gd")

func _ready() -> void:
	M.ensure_globals()
	var m: Node3D = M.new()
	if OS.get_environment("LD_NOENV") == "": m._build_environment()
	for c in m.get_children():
		m.remove_child(c)
		add_child(c)
	var sun: DirectionalLight3D = null
	for c in get_children():
		if c is DirectionalLight3D: sun = c
	if sun and OS.get_environment("LD_TOD") != "":
		sun.rotation_degrees.x = float(OS.get_environment("LD_TOD"))
	m.free()
	# terrain: the game's textures and material settings
	var terrain := Terrain3D.new()
	terrain.vertex_spacing = 5.0
	var mat := Terrain3DMaterial.new()
	mat.world_background = Terrain3DMaterial.NONE
	mat.auto_shader_enabled = false
	mat.dual_scaling_enabled = true
	mat.macro_variation_enabled = true
	terrain.material = mat
	var assets := Terrain3DAssets.new()
	for i in M.GROUND.size():
		var ta := Terrain3DTextureAsset.new()
		ta.name = M.GROUND[i]
		ta.albedo_texture = load("res://assets/ground/%s_alb_h.png" % M.GROUND[i])
		ta.normal_texture = load("res://assets/ground/%s_nrm_r.png" % M.GROUND[i])
		ta.uv_scale = M.UV_SCALE[i]
		ta.albedo_color = M.TINT[i]
		ta.detiling_rotation = 0.3
		ta.detiling_shift = 0.3
		assets.set_texture_asset(i, ta)
	terrain.assets = assets
	terrain.mesh_size = 48
	terrain.mesh_lods = 7
	DirAccess.make_dir_recursive_absolute("user://ld_terrain")
	terrain.data_directory = "user://ld_terrain"
	add_child(terrain) if OS.get_environment("LD_NOTERR") == "" else null
	print("LD terrain in")
	mat.set_shader_param("blend_sharpness", 0.75)
	mat.set_shader_param("dual_scale_texture", 8)
	mat.set_shader_param("dual_scale_reduction", 0.3)
	mat.set_shader_param("dual_scale_far", 300.0)
	mat.set_shader_param("dual_scale_near", 60.0)
	var ids: Array = []
	if OS.get_environment("LD_TEX") != "":
		for s in OS.get_environment("LD_TEX").split(","): ids.append(int(s))
	else:
		for i in M.GROUND.size(): ids.append(i)
	var hgt := func(x: float, z: float) -> float: return 0.0
	if OS.get_environment("LD_NOTERR") != "":
		# (Vulkan on llvmpipe crashes on Terrain3D's shader: a plain plane instead)
		var pl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(600, 600); pl.mesh = pm
		var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.35, 0.4, 0.2); pl.material_override = gm; add_child(pl)
		_plants(hgt)
		return
	var data: Terrain3DData = terrain.data
	for rx in [-1, 0]:
		for rz in [-1, 0]:
			data.add_region_blankp(Vector3(rx * 1000.0 + 1, 0, rz * 1000.0 + 1), false)
	print("LD regions ", data.get_region_count())
	var nz := FastNoiseLite.new()
	nz.frequency = 0.01
	for xi in range(-60, 80):
		for zi in range(-40, 60):
			var p := Vector3(xi * 5.0, 0, zi * 5.0)
			data.set_height(p, nz.get_noise_2d(p.x, p.z) * 1.5 + 0.02 * p.z)
			var k := clampi(int((p.x + 150.0) / 24.0), 0, ids.size() - 1)
			data.set_control_base_id(p, ids[k])
	print("LD painted")
	data.update_maps(Terrain3DRegion.TYPE_MAX, true, false)
	print("LD maps")
	hgt = func(x: float, z: float) -> float:
		var h := data.get_height(Vector3(x, 0, z))
		return 0.0 if is_nan(h) else h
	_plants(hgt)

func _plants(hgt: Callable) -> void:
	# plants
	var x := -140.0
	for key in OS.get_environment("LD_PLANTS").split(",", false):
		var mesh: Mesh = load("res://assets/veg/%s.res" % key)
		if mesh == null: print("LD no ", key); continue
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		var w := mesh.get_aabb().size.x
		x += max(w * 0.5, 3.0)
		mi.position = Vector3(x, hgt.call(x, 40.0), 40.0)
		x += max(w * 0.5, 3.0) + 2.0
		add_child(mi)
	x = -140.0
	for spec in OS.get_environment("LD_GLB").split(",", false):
		var a := spec.split("@")
		var ps: PackedScene = load(a[0])
		if ps == null: print("LD no ", a[0]); continue
		var n: Node3D = ps.instantiate()
		add_child(n)
		var aabb := AABB()
		var first := true
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			var b: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
			aabb = b if first else aabb.merge(b)
			first = false
		var s: float = (float(a[1]) if a.size() > 1 else 10.0) / maxf(aabb.size.y, 0.01)
		n.scale = Vector3.ONE * s
		x += max(aabb.size.x * s * 0.5, 3.0)
		n.position = Vector3(x - aabb.get_center().x * s, hgt.call(x, 70.0) - aabb.position.y * s, 70.0 - aabb.get_center().z * s)
		x += max(aabb.size.x * s * 0.5, 3.0) + 2.0
	var cam := Camera3D.new()
	cam.far = 8000.0
	add_child(cam)
	cam.current = true
	for i in 30: await get_tree().process_frame
	for step in OS.get_environment("LD_CAMS").split(";", false):
		var a := step.split(":")
		cam.position = Vector3(float(a[1]), float(a[2]), float(a[3]))
		cam.rotation = Vector3(float(a[5]), float(a[4]), 0)
		for _i in 12: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("/tmp/shots/ld_%s.png" % a[0])
		print("LD shot ", a[0])
	get_tree().quit()
