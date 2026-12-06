extends SceneTree
## One-off: each plant GLB -> one Mesh (every part merged, scaled to its real height, base at y=0, LODs generated),
## saved to res://assets/veg/<key>.res for MultiMesh scattering. Heights are the browser game's VEG_DEF values.
## run: godot --headless --path . --script res://tools/bake_veg.gd

const HEIGHTS := {"jungle": 18.0, "island1": 13.0, "rubberfig": 13.0, "ghostgum": 20.0, "tree2": 11.0, "coconut": 15.0,
	"palms": 12.0, "palm4": 9.0, "banana": 4.5, "bamboo": 10.0, "jacaranda": 12.0, "fern": 1.3, "fern2": 1.1,
	"monstera": 2.4, "elephant": 1.7, "bush1": 1.5, "shrub1": 1.9, "shrub4": 1.4, "weed": 0.9}

# Poly Haven plants (CC0) added 2026-11-13: key -> [model id under assets/ph/nature, height in metres]
const PH := {"pachira": ["pachira_aquatica_01", 3.2], "calathea": ["calathea_orbifolia_01", 0.9],
	"anthurium": ["anthurium_botany_01", 0.8], "fern3": ["fern_02", 1.0], "periwinkle": ["periwinkle_plant", 0.45],
	"shrub2": ["shrub_02", 1.6], "shrub3": ["shrub_03", 1.2], "nettle": ["nettle_plant", 0.7], "stump": ["tree_stump_01", 0.7], "mossrock": ["rock_moss_set_01", 0.8]}

# 0.2.78: Australian trees generated in Blender (tools/trees/gen_trees.py): key -> [glb under assets/veg/gen, height]
const GEN := {"spottedgum0": ["spottedgum_0", 26.0], "spottedgum1": ["spottedgum_1", 23.0],
	"ghostgum0": ["ghostgum_0", 16.0], "ghostgum1": ["ghostgum_1", 14.5],
	"redgum0": ["redgum_0", 22.0], "redgum1": ["redgum_1", 20.0],
	"paperbark0": ["paperbark_0", 12.0], "paperbark1": ["paperbark_1", 10.5],
	# 0.2.82 (one of each: every kind costs draw calls)
	"tallowwood0": ["tallowwood_0", 30.0], "brushbox0": ["brushbox_0", 22.0], "camphor0": ["camphor_0", 16.0],
	"fig0": ["fig_0", 20.0], "poinciana0": ["poinciana_0", 9.0], "jacaranda0": ["jacaranda_0", 12.0],
	"banksia0": ["banksia_0", 9.0], "casuarina0": ["casuarina_0", 14.0], "cottonwood0": ["cottonwood_0", 8.0],
	"bangalow0": ["bangalow_0", 16.0], "cabbagepalm0": ["cabbagepalm_0", 20.0], "coconut0": ["coconut_0", 14.0],
	"treefern0": ["treefern_0", 4.0], "pandanus0": ["pandanus_0", 6.0],
	# 0.2.87
	"scribblygum0": ["scribblygum_0", 14.0], "ironbark0": ["ironbark_0", 22.0], "blackbutt0": ["blackbutt_0", 32.0],
	"swampmahogany0": ["swampmahogany_0", 18.0], "hooppine0": ["hooppine_0", 30.0], "lillypilly0": ["lillypilly_0", 10.0],
	"flametree0": ["flametree_0", 12.0], "mango0": ["mango_0", 12.0], "frangipani0": ["frangipani_0", 5.0],
	"bottlebrush0": ["bottlebrush_0", 6.0], "macadamia0": ["macadamia_0", 9.0], "lantana0": ["lantana_0", 2.2],
	"banana0": ["banana_0", 4.5], "burrawang0": ["burrawang_0", 1.6], "grasstree0": ["grasstree_0", 2.6], "bamboo0": ["bamboo_0", 11.0],
	"tussock0": ["tussock_0", 0.75], "lomandra0": ["lomandra_0", 0.95], "bladygrass0": ["bladygrass_0", 1.2], "spinifex0": ["spinifex_0", 0.4],
	"slashpine0": ["slashpine_0", 26.0], "log0": ["log_0", 0.6],
	"groundfern0": ["groundfern_0", 1.0], "elephantear0": ["elephantear_0", 1.3], "brushshrub0": ["brushshrub_0", 1.8],
	"greymangrove0": ["greymangrove_0", 6.5], "rivermangrove0": ["rivermangrove_0", 3.2], "redmangrove0": ["redmangrove_0", 7.0], "pneu0": ["pneu_0", 0.3],
	# 0.2.102: the island
	"fanpalm0": ["fanpalm_0", 7.5], "blackbean0": ["blackbean_0", 26.0], "beachalmond0": ["beachalmond_0", 13.0],
	"ginger0": ["ginger_0", 2.0], "liana0": ["liana_0", 17.0], "climber0": ["climber_0", 12.0],
	# 0.2.127: Magnetic Island
	"bloodwood0": ["bloodwood_0", 18.0], "moretonash0": ["moretonash_0", 22.0], "kapok0": ["kapok_0", 7.0],
	"burdekinplum0": ["burdekinplum_0", 13.0], "cycad0": ["cycad_0", 2.4], "livistona0": ["livistona_0", 12.0],
	"kangaroograss0": ["kangaroograss_0", 0.9], "speargrass0": ["speargrass_0", 1.0], "samphire0": ["samphire_0", 0.35],
	"saltcouch0": ["saltcouch_0", 0.25]}

# the generated trees' textures, shared by all of them (the glbs' own copies are dropped once baked)
const GEN_TEX := {"bloodwood": ["bark_bloodwood", "bloodwood_leaf"], "moretonash": ["bark_moretonash", "eucalypt_leaf"],
	"kapok": ["bark_kapok", "kapok_leaf"], "burdekinplum": ["bark_plum", "plum_leaf"], "cycad": ["bark_grasstree", "palm_frond"],
	"livistona": ["bark_palm", "fan_frond"], "kangaroograss": ["bark_grasstree", "blade_kangaroo"], "speargrass": ["bark_grasstree", "blade_spear"],
	"samphire": ["bark_grasstree", "blade_samphire"], "saltcouch": ["bark_grasstree", "blade_couch"],
"fanpalm": ["bark_palm", "fan_frond"], "blackbean": ["bark_fig", "blackbean_leaf"], "beachalmond": ["bark_mango", "almond_leaf"],
	"ginger": ["bark_banana", "banana_frond"], "liana": ["bark_vine", "vine_leaf"], "climber": ["bark_vine", "vine_leaf"],"spottedgum": ["bark_spotted", "eucalypt_leaf"], "ghostgum": ["bark_ghost", "eucalypt_leaf"],
	"redgum": ["bark_redgum", "eucalypt_leaf"], "paperbark": ["bark_paper", "paperbark_leaf"],
	"tallowwood": ["bark_tallow", "eucalypt_leaf"], "brushbox": ["bark_brushbox", "brushbox_leaf"], "camphor": ["bark_camphor", "camphor_leaf"],
	"fig": ["bark_fig", "fig_leaf"], "poinciana": ["bark_poinciana", "poinciana_leaf"], "jacaranda": ["bark_poinciana", "jacaranda_leaf"],
	"banksia": ["bark_banksia", "banksia_leaf"], "casuarina": ["bark_casuarina", "needle_leaf"], "cottonwood": ["bark_banksia", "cottonwood_leaf"],
	"bangalow": ["bark_palm", "palm_frond"], "cabbagepalm": ["bark_palm", "fan_frond"], "coconut": ["bark_palm", "coconut_frond"],
	"treefern": ["bark_treefern", "fern_frond"], "groundfern": ["bark_treefern", "fern_frond"],
	"elephantear": ["bark_banana", "banana_frond"], "brushshrub": ["bark_camphor", "lillypilly_leaf"], "pandanus": ["bark_pandanus", "strap_leaf"],
	"scribblygum": ["bark_scribbly", "eucalypt_leaf"], "ironbark": ["bark_ironbark", "eucalypt_leaf"], "blackbutt": ["bark_blackbutt", "eucalypt_leaf"],
	"swampmahogany": ["bark_mahogany", "brushbox_leaf"], "hooppine": ["bark_hooppine", "hooppine_leaf"], "lillypilly": ["bark_camphor", "lillypilly_leaf"],
	"flametree": ["bark_poinciana", "flame_leaf"], "mango": ["bark_mango", "mango_leaf"], "frangipani": ["bark_frangipani", "frangipani_leaf"],
	"bottlebrush": ["bark_banksia", "bottlebrush_leaf"], "macadamia": ["bark_mango", "macadamia_leaf"], "lantana": ["bark_banksia", "lantana_leaf"],
	"banana": ["bark_banana", "banana_frond"], "burrawang": ["bark_grasstree", "palm_frond"], "grasstree": ["bark_grasstree", "grass_blade"],
	"bamboo": ["bark_bamboo", "bamboo_leaf"], "tussock": ["bark_grasstree", "grass_blade"], "lomandra": ["bark_grasstree", "grass_blade"],
	"bladygrass": ["bark_grasstree", "grass_blade"], "spinifex": ["bark_grasstree", "grass_blade"],
	"slashpine": ["bark_slashpine", "needle_leaf"], "log": ["bark_redgum", "eucalypt_leaf"],
	"greymangrove": ["bark_greymangrove", "greymangrove_leaf"], "rivermangrove": ["bark_rivermangrove", "rivermangrove_leaf"],
	"redmangrove": ["bark_redmangrove", "redmangrove_leaf"], "pneu": ["bark_greymangrove", "greymangrove_leaf"]}

## 0.2.78: every plant on the foliage shader (wind, translucent leaves, soft alpha edges)
func _foliage(m3: BaseMaterial3D, height: float, has_cols: bool) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/foliage.gdshader")
	if m3.albedo_texture: sm.set_shader_parameter("albedo_tex", m3.albedo_texture)
	sm.set_shader_parameter("albedo", m3.albedo_color)
	if m3.normal_enabled and m3.normal_texture:
		sm.set_shader_parameter("normal_tex", m3.normal_texture)
		sm.set_shader_parameter("has_normal", true)
	var lf := m3.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	sm.set_shader_parameter("leaf", lf)
	if lf and not has_cols and height > 2.5: sm.set_shader_parameter("has_normal", false)     # (crown normals, no tangents)
	# 0.2.78: leaves that are near black (the rubber fig's, one of the palms') brought up to a sunlit leaf's brightness
	if lf and not has_cols and m3.albedo_texture:
		var img := m3.albedo_texture.get_image()
		if img:
			if img.is_compressed(): img.decompress()
			var sum := Vector3.ZERO
			var n := 0
			for y in range(0, img.get_height(), 4):
				for x in range(0, img.get_width(), 4):
					var c := img.get_pixel(x, y)
					if c.a > 0.5:
						sum += Vector3(c.r, c.g, c.b); n += 1
			if n > 50:
				var mean := sum / n
				var lum := mean.dot(Vector3(0.3, 0.59, 0.11))
				if lum < 0.27:
					var k: float = clampf(0.3 / maxf(lum, 0.05), 1.0, 2.4)
					sm.set_shader_parameter("albedo", m3.albedo_color * Color(k, k, k, 1.0))
					print("  brightened ", m3.resource_path.get_file(), " x", snapped(k, 0.01))
	sm.set_shader_parameter("alpha_cut", m3.alpha_scissor_threshold if lf else 0.0)
	sm.set_shader_parameter("rough", m3.roughness)
	sm.set_shader_parameter("flex_from_height", not has_cols)
	sm.set_shader_parameter("height", height)
	sm.set_shader_parameter("sway", 0.18 if height > 5.0 else 0.08)
	if has_cols:
		var sp := m3.resource_name.get_slice("_", 0)
		if GEN_TEX.has(sp):
			var tn: String = GEN_TEX[sp][1 if lf else 0]
			sm.set_shader_parameter("albedo_tex", load("res://assets/veg/gen/tex/%s_alb.png" % tn))
			sm.set_shader_parameter("normal_tex", load("res://assets/veg/gen/tex/%s_nrm.png" % tn))
			sm.set_shader_parameter("has_normal", true)
			sm.set_shader_parameter("albedo", Color(1, 1, 1))
	return sm

func _init() -> void:
	await process_frame
	var only := OS.get_environment("VEG_ONLY")
	var todo := {}
	for key in HEIGHTS: todo[key] = ["", HEIGHTS[key]]
	for key in PH: todo[key] = PH[key]
	for key in GEN: todo[key] = GEN[key]
	for key in todo:
		if only == "new" and not PH.has(key): continue
		if only == "gen" and not GEN.has(key): continue
		if only != "" and only != "new" and only != "gen" and not key in only.split(","): continue
		var src: String = "res://assets/veg/%s.glb" % key if str(todo[key][0]) == "" else "res://assets/ph/nature/%s/%s.gltf" % [todo[key][0], todo[key][0]]
		if GEN.has(key): src = "res://assets/veg/gen/%s.glb" % todo[key][0]
		var ps: PackedScene = load(src) if ResourceLoader.exists(src) else null
		if ps == null:
			print("missing ", key); continue
		var inst := ps.instantiate()
		root.add_child(inst)
		await process_frame
		var by_mat := {}     # material -> SurfaceTool
		var aabb := AABB()
		var first := true
		var mis := inst.find_children("*", "MeshInstance3D", true, false)
		for mi: MeshInstance3D in mis:
			var xf := mi.global_transform
			for s in mi.mesh.get_surface_count():
				var mat := mi.get_active_material(s)
				var arr := mi.mesh.surface_get_arrays(s)
				var st: SurfaceTool = by_mat.get(mat)
				if st == null:
					st = SurfaceTool.new()
					st.begin(Mesh.PRIMITIVE_TRIANGLES)
					st.set_material(mat)
					by_mat[mat] = st
				var tmp := ArrayMesh.new()
				tmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
				st.append_from(tmp, 0, xf)
				var b := xf * tmp.get_aabb()
				aabb = b if first else aabb.merge(b)
				first = false
		var scale: float = float(todo[key][1]) / max(aabb.size.y, 0.001)
		var fix := Transform3D(Basis.from_scale(Vector3.ONE * scale), Vector3(-aabb.get_center().x * scale, -aabb.position.y * scale, -aabb.get_center().z * scale))
		var im := ImporterMesh.new()
		for mat in by_mat:
			var st: SurfaceTool = by_mat[mat]
			var m2 := st.commit()
			var st2 := SurfaceTool.new()
			st2.begin(Mesh.PRIMITIVE_TRIANGLES)
			st2.append_from(m2, 0, fix)
			st2.index()
			var a := st2.commit_to_arrays()
			# 0.2.78: an older tree's leaves lit as one soft crown (normals out from the middle of it), as the generated
			# ones are: their own normals left crowns like the rubber fig nearly black
			if not GEN.has(key) and float(todo[key][1]) > 2.5 and mat is BaseMaterial3D and (mat as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
				var pv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var nv := PackedVector3Array(); nv.resize(pv.size())
				var hgt := float(todo[key][1])
				var cc := Vector3(0, hgt * 0.62, 0)
				for vi in pv.size():
					var dn := pv[vi] - cc
					dn.y *= 0.6
					nv[vi] = dn.normalized() if dn.length() > 0.01 else Vector3.UP
				a[Mesh.ARRAY_NORMAL] = nv
				a[Mesh.ARRAY_TANGENT] = null
			var m3: Material = mat
			if m3 is BaseMaterial3D:
				m3 = m3.duplicate()
				m3.cull_mode = BaseMaterial3D.CULL_DISABLED
				if m3.albedo_texture is ImageTexture:      # spec-gloss materials (the fern) come in as a baked white texture: use the diffuse image
					var idx := 0
					var alt := "res://assets/veg/%s_%d.png" % [key, idx]
					if ResourceLoader.exists(alt):
						m3.albedo_texture = load(alt)
				m3.emission_enabled = false           # some fronds carry a full-white emissive factor
				if m3.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
					var cut: float = m3.alpha_scissor_threshold if m3.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR else 0.3
					m3.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
					m3.alpha_scissor_threshold = clamp(cut, 0.2, 0.35)
				if m3.albedo_texture and m3.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
					m3.backlight_enabled = true
					m3.backlight = Color(0.22, 0.28, 0.12)
				m3.roughness = max(m3.roughness, 0.7)
				m3.metallic = 0.0
				m3.vertex_color_use_as_albedo = false
				if GEN.has(key): print("  gen ", key, " mat ", m3.resource_name, " cols ", a[Mesh.ARRAY_COLOR] != null)
				m3 = _foliage(m3, float(todo[key][1]), GEN.has(key) and a[Mesh.ARRAY_COLOR] != null)
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, m3)
		im.generate_lods(25.0, 60.0, [])
		var mesh := im.get_mesh()
		ResourceSaver.save(mesh, "res://assets/veg/%s.res" % key, ResourceSaver.FLAG_COMPRESS)
		var tris := 0
		for s in mesh.get_surface_count():
			tris += mesh.surface_get_array_index_len(s) / 3
		print(key, " parts ", mis.size(), " surfaces ", mesh.get_surface_count(), " tris ", tris, " raw height ", snapped(aabb.size.y, 0.01))
		inst.queue_free()
	quit()
