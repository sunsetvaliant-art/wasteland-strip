class_name IslandRivers
extends RefCounted
## 0.2.102: the island's rivers and creeks (assets/world/tropic/rivers.json from tools/tropic/gen_island.py): a ribbon
## of water down each reach at its level, a little wider than the bed so it meets the banks. Where the level drops fast
## the water runs white (rapids, cascades): the river shader reads how steep it is from the vertex colour and how far
## downstream from UV.y. Cut into ~600 m pieces so each is culled on its own; WaterLevel reads their triangles.

const PIECE := 60          # points (10 m apart) to a mesh

static func build(main, base_mat: ShaderMaterial) -> int:
	var d = JSON.parse_string(FileAccess.get_file_as_string(WorldDef.DIR + "rivers.json"))
	if not (d is Array): return 0
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/river_flow.gdshader")
	for k in ["ripple_tex", "foam_tex"]:
		mat.set_shader_parameter(k, base_mat.get_shader_parameter(k))
	_join_levels(d)
	var n := 0
	for r in d:
		var pts: Array = r.pts
		var i0 := 0
		while i0 < pts.size() - 1:
			var i1 := mini(i0 + PIECE, pts.size() - 1)
			var mi := _ribbon(pts, i0, i1)
			if mi:
				mi.material_override = mat
				main.add_child(mi)
				main.water.add_river(mi)
				n += 1
			i0 = i1
	print("ISLAND rivers: %d water pieces" % n)
	return n

## 0.2.120: a creek that runs into a river meets it at the river's level there (they were a metre or more apart at
## some junctions: a step in the water). Its last 200 m are eased down (or up) to it, never running uphill.
static func _join_levels(d: Array) -> void:
	for r in d:
		var pts: Array = r.pts
		if pts.size() < 3: continue
		var e: Array = pts[pts.size() - 1]
		if float(e[2]) <= Ocean.SEA + 0.05: continue            # runs out to sea
		var best := INF
		var lvl := float(e[2])
		for o in d:
			if o == r: continue
			for q in o.pts:
				var dd := Vector2(float(q[0]) - float(e[0]), float(q[1]) - float(e[1])).length()
				if dd < best and dd < float(q[3]) + 25.0:
					best = dd
					lvl = float(q[2])
		if best == INF or absf(lvl - float(e[2])) < 0.05: continue
		var dl := lvl - float(e[2])
		var span := mini(20, pts.size() - 1)
		for k in span + 1:
			var i := pts.size() - 1 - k
			var f := 1.0 - float(k) / float(span)                   # 1 at the end
			(pts[i] as Array)[2] = float(pts[i][2]) + dl * f * f * (3.0 - 2.0 * f)
		for i in range(pts.size() - 2, -1, -1):                     # downhill all the way
			if float(pts[i][2]) < float(pts[i + 1][2]): (pts[i] as Array)[2] = float(pts[i + 1][2])

static func _ribbon(pts: Array, i0: int, i1: int) -> MeshInstance3D:
	var vs := PackedVector3Array(); var uv := PackedVector2Array(); var cs := PackedColorArray(); var idx := PackedInt32Array()
	var org := Vector3(float(pts[i0][0]), float(pts[i0][2]), float(pts[i0][1]))
	var along := 0.0
	for i in range(i0, i1 + 1):
		var p: Array = pts[i]
		var a: Array = pts[maxi(i - 1, 0)]; var b: Array = pts[mini(i + 1, pts.size() - 1)]
		var t := Vector2(float(b[0]) - float(a[0]), float(b[1]) - float(a[1]))
		var tl := t.length()
		t = Vector2(1, 0) if tl < 0.001 else t / tl
		var nrm := Vector2(-t.y, t.x)
		var w := float(p[3]) + 1.6
		# how steep: the drop over the 20 m round this point
		var drop := (float(a[2]) - float(b[2])) / maxf(tl, 1.0)
		if i > i0: along += Vector2(float(p[0]) - float(pts[i - 1][0]), float(p[1]) - float(pts[i - 1][1])).length()
		# 0.2.120: B: the mouth. Where it reaches the sea the ribbon fades out over its last stretch at sea level and
		# the sea itself (its waves, its tide) carries on up the channel: a flat sheet over a moving sea was a step
		var mouth := 0.0
		var last: Array = pts[pts.size() - 1]
		if float(last[2]) <= Ocean.SEA + 0.05:
			var to_end := 0.0
			for j in range(i, mini(i + 30, pts.size() - 1)):
				to_end += Vector2(float(pts[j + 1][0]) - float(pts[j][0]), float(pts[j + 1][1]) - float(pts[j][1])).length()
			if i + 30 >= pts.size() - 1 and float(p[2]) < Ocean.SEA + 0.6:
				mouth = 1.0 - smoothstep(20.0, 160.0, to_end)
		var c := Color(clampf(drop * 6.0, 0.0, 1.0), clampf(float(p[3]) / 30.0, 0.0, 1.0), mouth, 1)
		for s in [-1.0, 1.0]:
			vs.append(Vector3(float(p[0]) + nrm.x * w * s, float(p[2]), float(p[1]) + nrm.y * w * s) - org)
			uv.append(Vector2(s * w, along))
			cs.append(c)
	for i in range(i1 - i0):
		var v := i * 2
		idx.append_array(PackedInt32Array([v, v + 2, v + 1, v + 1, v + 2, v + 3]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	var ns := PackedVector3Array(); ns.resize(vs.size()); ns.fill(Vector3.UP)
	arr[Mesh.ARRAY_NORMAL] = ns
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_COLOR] = cs
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.position = org
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 2500.0
	return mi
