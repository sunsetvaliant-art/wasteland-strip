class_name Buildings
extends Node3D
## Every house, shed and workshop on the map (assets/world/buildings.json, from tools/place_buildings.py), made by
## BuildGen from each lot's kind, size and seed, so every machine builds the same town.
##   - near you (FULL_R): the whole building, inside and out: rooms, doors, furniture, loot in the cupboards;
##   - further out (to LOD_R): just the outsides, merged a 200 m cell at a time into one mesh;
##   - beyond that: nothing.
## Cupboards remember what you left in them while you're away, and fill up again once you've been gone long enough.
## Trees, grass and camps keep off the lots (Buildings.blocked).

const CELL := 200.0
const FULL_R := 90.0
const FULL_DROP := 120.0
const LOD_R := 1150.0
const LOD_DROP := 1300.0
const RESPAWN_S := 1800.0          # half an hour away and the cupboards fill again

static var inst: Buildings
var main
var lots: Array = []               # [kind, x, z, yaw, w, d, seed]
var towns: Array = []
var lots_ver := ""                 # which lot list this is: a save made on a different one doesn't apply
var cells := {}                    # Vector2i -> [lot indices]
var _q := {}                       # Vector2i (50 m) -> [lot indices] for blocked()
var _yq := {}                      # 0.2.141: Vector2i (50 m) -> [house lot indices] for yard()
## 0.2.141 (the user: head-high scrub round the houses where you'd expect lawns): a house's yard is mown out to
## YARD_R from its walls, going back to the bush over YARD_FADE more
const YARD_KINDS := {"qlder": true, "cottage": true, "brick": true, "two_storey": true, "motel": true, "shop": true, "pub": true,
	"church": true, "post": true, "police": true, "hospital": true, "school": true, "club": true}
const YARD_R := 13.0
const YARD_FADE := 9.0
var full := {}                     # lot index -> Node3D
var lod := {}                      # cell -> MeshInstance3D (or null while queued)
var _floor := {}                   # lot index -> floor height (cached)
var loot_store := {}               # "lot:box" -> {"inv": Dictionary, "t": float, "gen": int}
var boards := {}                   # "lot:d3" / "lot:w2" -> {"n": planks, "side": +1/-1}: boarded-up doors and windows
var broken := {}                   # "lot:w2" -> true: windows someone's put through
var outposts := {}                 # 0.2.109: lot -> true: held by a militia (ScavCamps): windows and outer doors boarded
var cars_taken := {}               # lot -> true: its project car's been driven off (don't make another)
var _lot_cars := {}                # lot -> [Node3D, spawn position]
var _lot_parts := {}               # 0.2.68: lot -> [a part of your own lying about, spawn position]
const DRIVE_CHANCE := {"qlder": 0.16, "cottage": 0.16, "brick": 0.18, "two_storey": 0.2, "shop": 0.05, "workshop": 0.2, "warehouse": 0.15}
const PROJECT_CHANCE := {"shop": 0.0, "qlder": 0.05, "cottage": 0.05, "brick": 0.04, "two_storey": 0.03, "shed": 0.15, "machine_shed": 0.22,
	"workshop": 0.2, "dairy": 0.08, "warehouse": 0.05}
var _dirty := {}                   # cells whose LOD mesh needs rebuilding
var _t := 0.0

static func available() -> bool:
	return FileAccess.file_exists(WorldDef.file("res://assets/world/buildings.json"))

func setup(m) -> void:
	main = m
	inst = self
	var d = JSON.parse_string(FileAccess.get_file_as_string(WorldDef.file("res://assets/world/buildings.json")))
	if typeof(d) != TYPE_DICTIONARY:
		return
	lots = d.lots
	towns = d.get("towns", [])
	lots_ver = str(d.get("ver", ""))
	_clear_roads()
	_clear_cliffs()
	_house_styles()
	_level_malls()
	if WorldDef.tropic(): _fix_overlaps()
	for i in lots.size():
		var l: Array = lots[i]
		var c := Vector2i(floori(float(l[1]) / CELL), floori(float(l[2]) / CELL))
		if not cells.has(c): cells[c] = []
		cells[c].append(i)
		var r := sqrt(float(l[4]) * float(l[4]) + float(l[5]) * float(l[5])) * 0.5 + 6.0
		for gx in range(floori((float(l[1]) - r) / 50.0), floori((float(l[1]) + r) / 50.0) + 1):
			for gz in range(floori((float(l[2]) - r) / 50.0), floori((float(l[2]) + r) / 50.0) + 1):
				var k := Vector2i(gx, gz)
				if not _q.has(k): _q[k] = []
				_q[k].append(i)
		if YARD_KINDS.has(str(l[0])):
			var ry := r - 6.0 + YARD_R + YARD_FADE
			for gx in range(floori((float(l[1]) - ry) / 50.0), floori((float(l[1]) + ry) / 50.0) + 1):
				for gz in range(floori((float(l[2]) - ry) / 50.0), floori((float(l[2]) + ry) / 50.0) + 1):
					var ky := Vector2i(gx, gz)
					if not _yq.has(ky): _yq[ky] = []
					_yq[ky].append(i)
	print("BUILDINGS ", lots.size())
	if main and main.terrain: _car_parks(main.terrain.data)

## 0.2.141: how much (x, z) is someone's mown yard: 1 within YARD_R of a house's (or a shop's, a pub's) walls, down
## to 0 YARD_FADE further out. (Safe off the main thread: it only reads.)
static func yard(x: float, z: float) -> float:
	if inst == null: return 0.0
	var k := Vector2i(floori(x / 50.0), floori(z / 50.0))
	var best := 0.0
	for i in inst._yq.get(k, []):
		var l: Array = inst.lots[i]
		var yaw := float(l[3])
		var dx := x - float(l[1])
		var dz := z - float(l[2])
		var lx := absf(dx * cos(yaw) - dz * sin(yaw)) - float(l[4]) * 0.5
		var lz := absf(dx * sin(yaw) + dz * cos(yaw)) - float(l[5]) * 0.5
		var d := Vector2(maxf(lx, 0.0), maxf(lz, 0.0)).length()
		best = maxf(best, 1.0 - clampf((d - YARD_R) / YARD_FADE, 0.0, 1.0))
		if best >= 1.0: break
	return best

## Is (x, z) on a building's lot (within pad metres of its walls)?
static func blocked(x: float, z: float, pad := 0.0) -> bool:
	# (0.2.107: the extras are found through a 50 m grid, so there can be many and big ones: a footy oval's a blocker)
	var ek := Vector2i(floori(x / 50.0), floori(z / 50.0))
	for ei in _extra_q.get(ek, []):
		var e: Array = _extra[ei]
		if true:
			var dx := x - float(e[0])
			var dz := z - float(e[1])
			var yw := float(e[2])
			if absf(dx * cos(yw) - dz * sin(yw)) < float(e[3]) * 0.5 + pad and absf(dx * sin(yw) + dz * cos(yw)) < float(e[4]) * 0.5 + pad:
				return true
	if inst == null:
		return false
	var k := Vector2i(floori(x / 50.0), floori(z / 50.0))
	if not inst._q.has(k):
		return false
	for i in inst._q[k]:
		var l: Array = inst.lots[i]
		var yaw := float(l[3])
		var dx := x - float(l[1])
		var dz := z - float(l[2])
		# into the lot's frame (Basis(UP, yaw) inverse)
		var lx := dx * cos(yaw) - dz * sin(yaw)
		var lz := dx * sin(yaw) + dz * cos(yaw)
		var hw := float(l[4]) * 0.5 + pad + 0.3
		var hd := float(l[5]) * 0.5 + pad + 0.3
		if l[0] == "qlder": hd += 3.0          # the verandah and its stairs
		if l[0] in ["shop", "mall"]: hd += 3.2          # the awning over the footpath
		if absf(lx) < hw and absf(lz) < hd + 1.5:
			return true
	return false

static var _extra: Array = []          # other things trees and grass keep off: [x, z, yaw, w, d]
static var _extra_q := {}              # 50 m cell -> indices into _extra (each in every cell its rectangle, padded, reaches)

static func _q_extra(i: int) -> void:
	var e: Array = _extra[i]
	var r := Vector2(float(e[3]), float(e[4])).length() * 0.5 + 4.0
	for gx in range(floori((float(e[0]) - r) / 50.0), floori((float(e[0]) + r) / 50.0) + 1):
		for gz in range(floori((float(e[1]) - r) / 50.0), floori((float(e[1]) + r) / 50.0) + 1):
			var k := Vector2i(gx, gz)
			if not _extra_q.has(k): _extra_q[k] = []
			_extra_q[k].append(i)

static func clear_blockers() -> void:
	_extra.clear()
	_extra_q.clear()

static func add_blocker(x: float, z: float, yaw: float, w: float, d: float) -> void:
	_extra.append([x, z, yaw, w, d])
	_q_extra(_extra.size() - 1)

static func remove_blocker(e: Array) -> void:
	for i in _extra.size():
		var x: Array = _extra[i]
		if absf(float(x[0]) - float(e[0])) < 0.01 and absf(float(x[1]) - float(e[1])) < 0.01 and absf(float(x[3]) - float(e[3])) < 0.01:
			_extra.remove_at(i)
			_extra_q.clear()
			for j in _extra.size(): _q_extra(j)
			return

## Is anything built within r of (x, z)?
static func near_any(x: float, z: float, r: float) -> bool:
	for o in [Vector2.ZERO, Vector2(r, 0), Vector2(-r, 0), Vector2(0, r), Vector2(0, -r)]:
		if blocked(x + o.x, z + o.y, r * 0.5):
			return true
	return false

## Keep every building off the roads as they're really painted (the lot list was placed from OSM centrelines, which
## don't always match the painted seal). Each lot's walls are sampled round the outside; if any point is on or within
## a margin of the seal the lot is pushed straight away from the road, a little at a time, up to MAX_SHIFT metres.
## If it still can't clear (squeezed between two roads), it's left out. Same data and same steps on every machine,
## so LAN players get the same town. The lot list's "ver" changes so old saves' cupboards start fresh.
const ROAD_MARGIN := {"house": 1.5, "qlder": 1.5, "shed": 1.0, "shop": 0.2, "mall": 0.5}
const MAX_SHIFT := 9.0
# real, named buildings (and the big ones): if they can't be cleared they stay where OSM puts them; car-park and
# service roads often run through their grounds
const KEEP_KINDS := ["mall", "tower", "hospital", "school", "church", "fire", "police", "post", "club", "motel", "hall",
	"pub", "warehouse", "servo", "bank", "clinic"]
func _clear_roads() -> void:
	if main == null or main.get("roads") == null: return
	if _real and not lots_ver.contains("+roads3"): lots_ver += "+roads3"     # real footprints: cleared against the streets in tools/import_footprints.py
	if lots_ver.contains("+roads3"): return          # already cleared and baked (BAKE_LOTS); roads2: again after the rural roads came in
	var rd = main.roads
	var t0 := Time.get_ticks_msec()
	var kept: Array = []
	var moved := 0; var dropped := 0
	for l in lots:
		if str(l[0]) == "mall":           # the malls and their pavilions are placed by hand (tools/add_malls.py): never moved
			kept.append(l)
			continue
		var margin: float = 0.3 if _real else ROAD_MARGIN.get(str(l[0]), 1.0)
		var shift := 0.0
		var ok := false
		# most lots are nowhere near a road: one look from the middle settles it
		var reach := sqrt(float(l[4]) * float(l[4]) + float(l[5]) * float(l[5])) * 0.5 + margin
		if reach < 29.0 and rd.edge_dist(float(l[1]), float(l[2])) > reach:
			kept.append(l)
			continue
		var orig := [l[1], l[2]]
		for _it in 8:
			var w := _road_worst(rd, l)                      # [min edge distance, x, z]
			if w[0] >= margin: ok = true; break
			# push straight away from the road at the worst point (gradient of the distance field)
			var e := 0.75
			var gx: float = rd.edge_dist(w[1] + e, w[2]) - rd.edge_dist(w[1] - e, w[2])
			var gz: float = rd.edge_dist(w[1], w[2] + e) - rd.edge_dist(w[1], w[2] - e)
			var g := Vector2(gx, gz)
			if g.length() < 0.0001: break
			var step := minf(margin - float(w[0]) + 0.4, MAX_SHIFT - shift)
			if step <= 0.05: break
			g = g.normalized() * step
			l[1] = float(l[1]) + g.x; l[2] = float(l[2]) + g.y
			shift += step
		if ok:
			if shift > 0.0: moved += 1
			kept.append(l)
		elif str(l[0]) in ["shed", "machine_shed", "warehouse", "workshop", "factory"] and _trim_off_road(rd, l, orig, margin):
			moved += 1
			kept.append(l)
		elif str(l[0]) in KEEP_KINDS or float(l[4]) * float(l[5]) > 900.0:
			l[1] = orig[0]; l[2] = orig[1]
			kept.append(l)
		else:
			dropped += 1
	if moved + dropped > 0:
		lots = kept
		lots_ver += "+roads3"
	print("BUILDINGS off the roads: %d moved, %d left out, in %d ms" % [moved, dropped, Time.get_ticks_msec() - t0])
	# BAKE_LOTS=1: write the cleared list back into the project so the shipped file needs no work at load
	if OS.get_environment("BAKE_LOTS") != "" and moved + dropped > 0:
		var d = JSON.parse_string(FileAccess.get_file_as_string(WorldDef.file("res://assets/world/buildings.json")))
		d.lots = lots
		d.ver = lots_ver
		var f := FileAccess.open(ProjectSettings.globalize_path(WorldDef.file("res://assets/world/buildings.json")), FileAccess.WRITE)
		f.store_string(JSON.stringify(d, "", false, true))
		print("BUILDINGS baked the cleared lot list")

## 0.2.111: lots the island's generator put overlapping (a fire station half a metre into the IGA, the police station
## 2 m into REEF MARINE): the one of lower standing (a shop before a house before a civic building; the smaller if
## alike) is narrowed along the way they overlap and shifted clear, so no building stands inside another's rooms
func _fix_overlaps() -> void:
	const RANK := {"shop": 1, "qlder": 2, "cottage": 2, "brick": 2, "two_storey": 2, "shed": 2, "machine_shed": 2, "workshop": 2,
		"warehouse": 2}
	var grid := {}
	for i in lots.size():
		var l: Array = lots[i]
		var k := Vector2i(floori(float(l[1]) / 40.0), floori(float(l[2]) / 40.0))
		if not grid.has(k): grid[k] = []
		grid[k].append(i)
	var fixed := 0
	for i in lots.size():
		var a: Array = lots[i]
		var ka := Vector2i(floori(float(a[1]) / 40.0), floori(float(a[2]) / 40.0))
		for gx in range(ka.x - 1, ka.x + 2):
			for gz in range(ka.y - 1, ka.y + 2):
				for j in grid.get(Vector2i(gx, gz), []):
					if j <= i: continue
					var b: Array = lots[j]
					var hit := _lot_overlap(a, b)
					if hit.is_empty(): continue
					var ra := int(RANK.get(str(a[0]), 3)); var rb := int(RANK.get(str(b[0]), 3))
					var mod: Array = a; var other: Array = b
					if rb < ra or (rb == ra and float(b[4]) * float(b[5]) < float(a[4]) * float(a[5])):
						mod = b; other = a
					var n: Vector2 = hit[0]
					var cut: float = float(hit[1]) + 0.15
					var y := float(mod[3])
					var ax := Vector2(cos(y), -sin(y))
					var az := Vector2(sin(y), cos(y))
					var away := Vector2(float(mod[1]) - float(other[1]), float(mod[2]) - float(other[2]))
					var dirv := n if away.dot(n) >= 0.0 else -n
					if absf(n.dot(ax)) >= absf(n.dot(az)):
						mod[4] = maxf(float(mod[4]) - cut / absf(n.dot(ax)), 4.0)
					else:
						mod[5] = maxf(float(mod[5]) - cut / absf(n.dot(az)), 4.0)
					mod[1] = float(mod[1]) + dirv.x * cut * 0.5
					mod[2] = float(mod[2]) + dirv.y * cut * 0.5
					fixed += 1
	if fixed: print("BUILDINGS %d overlapping lots narrowed clear" % fixed)

## How far two lots' rectangles overlap and along which way ([axis, depth]), or [] if they don't
static func _lot_overlap(a: Array, b: Array) -> Array:
	var ra := maxf(float(a[4]), float(a[5])) * 0.75
	var rb := maxf(float(b[4]), float(b[5])) * 0.75
	if Vector2(float(a[1]) - float(b[1]), float(a[2]) - float(b[2])).length() > ra + rb: return []
	var pa := _lot_corners(a)
	var pb := _lot_corners(b)
	var best := INF
	var axis := Vector2.ZERO
	for P in [pa, pb]:
		for e in 2:
			var d: Vector2 = P[e + 1] - P[e]
			var n := Vector2(d.y, -d.x).normalized()
			var amin := INF; var amax := -INF; var bmin := INF; var bmax := -INF
			for q: Vector2 in pa:
				amin = minf(amin, q.dot(n)); amax = maxf(amax, q.dot(n))
			for q: Vector2 in pb:
				bmin = minf(bmin, q.dot(n)); bmax = maxf(bmax, q.dot(n))
			var o := minf(amax, bmax) - maxf(amin, bmin)
			if o < best:
				best = o
				axis = n
	if best <= 0.05: return []
	return [axis, best]

static func _lot_corners(l: Array) -> Array:
	var y := float(l[3])
	var c := cos(y); var s := sin(y)
	var out := []
	for v: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
		var lx := v.x * float(l[4]); var lz := v.y * float(l[5])
		out.append(Vector2(float(l[1]) + lx * c + lz * s, float(l[2]) - lx * s + lz * c))
	return out

## Surface car parks round the big centres: an asphalt apron laid on the ground out to 35 m past the lot, round the
## building (not over it), off the roads and other lots, with rows of white bay lines. One mesh per centre, no
## collision (you drive on the ground under it).
func _car_parks(data: Terrain3DData) -> void:
	var t0 := Time.get_ticks_msec()
	var asph := StandardMaterial3D.new()
	asph.albedo_texture = load("res://assets/ph/tex/asphalt_02/asphalt_02_diffuse.jpg") if ResourceLoader.exists("res://assets/ph/tex/asphalt_02/asphalt_02_diffuse.jpg") else null
	asph.albedo_color = Color(0.36, 0.36, 0.37)
	asph.uv1_triplanar = true
	asph.uv1_world_triplanar = true
	asph.uv1_scale = Vector3.ONE * 0.12
	asph.roughness = 0.9
	var line := StandardMaterial3D.new()
	line.albedo_color = Color(0.92, 0.92, 0.88)
	line.roughness = 0.8
	var made := 0
	for i in lots.size():
		var l: Array = lots[i]
		if str(l[0]) != "mall" or float(l[4]) * float(l[5]) < 6000.0: continue
		var nm := str(l[7]) if l.size() > 7 else ""
		if nm.contains("/V") or nm.contains("/S"): continue
		var outline: Array = []
		if nm == "TWIN CITY": outline = PolyMall.data("twin_city").get("outline", [])
		var b := Basis(Vector3.UP, float(l[3]))
		var org := Vector3(float(l[1]), 0, float(l[2]))
		var hw := float(l[4]) * 0.5; var hd := float(l[5]) * 0.5
		var M := 35.0; var S := 4.0
		var nx := int((hw + M) * 2.0 / S) + 1; var nz := int((hd + M) * 2.0 / S) + 1
		# which grid cells are car park: outside the building, off roads and other buildings
		var ok := PackedByteArray(); ok.resize(nx * nz)
		var hs := PackedFloat32Array(); hs.resize(nx * nz)
		var poly := PackedVector2Array()
		for q in outline: poly.append(Vector2(float(q[0]), float(q[1])))
		for ix in nx:
			for iz in nz:
				var lx := -hw - M + ix * S; var lz := -hd - M + iz * S
				var wp := org + b * Vector3(lx, 0, lz)
				var h := ServoGen._h(data, wp.x, wp.z)
				hs[ix * nz + iz] = h
				var inside_lot := absf(lx) < hw - 1.0 and absf(lz) < hd - 1.0
				if inside_lot and (poly.is_empty() or Geometry2D.is_point_in_polygon(Vector2(lx, lz), poly)): continue
				if is_nan(h) or (Roads.inst and Roads.inst.edge_dist(wp.x, wp.z) < 2.0): continue
				var other := lot_at(wp, 1.0, true)
				if other != -1 and other != i: continue
				ok[ix * nz + iz] = 1
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var ln := SurfaceTool.new(); ln.begin(Mesh.PRIMITIVE_TRIANGLES)
		var quads := 0
		for ix in nx - 1:
			for iz in nz - 1:
				var k := ix * nz + iz
				if not (ok[k] and ok[k + 1] and ok[k + nz] and ok[k + nz + 1]): continue
				var pts := []
				for c in [[0, 0], [1, 0], [1, 1], [0, 1]]:
					var lx: float = -hw - M + (ix + int(c[0])) * S; var lz: float = -hd - M + (iz + int(c[1])) * S
					pts.append(b * Vector3(lx, hs[(ix + int(c[0])) * nz + iz + int(c[1])] + 0.1, lz))
				st.set_normal(Vector3.UP)
				for v in [pts[0], pts[2], pts[1], pts[0], pts[3], pts[2]]: st.add_vertex(v)
				quads += 1
				# bays: rows of lines across the lot's width, every 2.6 m, rows 5.4 m deep with 7 m aisles (a 12.4 m
				# repeat along the depth), drawn on cells whose 4 corners are all car park
				var lz0 := -hd - M + iz * S
				var rz := fposmod(lz0 + hd + M, 12.4)
				if rz < 5.4 - S + 0.01 or true:
					var lx0 := -hw - M + ix * S
					var bx := ceilf(lx0 / 2.6) * 2.6
					while bx < lx0 + S:
						var za := lz0; var zb := lz0 + S
						var r0 := fposmod(za + hd + M, 12.4)
						if r0 < 5.4:
							zb = minf(zb, za + (5.4 - r0))
							var fx := (bx - lx0) / S
							var h0 := lerpf(hs[ix * nz + iz], hs[(ix + 1) * nz + iz], fx) + 0.13
							var h1 := lerpf(hs[ix * nz + iz + 1], hs[(ix + 1) * nz + iz + 1], fx) + 0.13
							var hz := lerpf(h0, h1, (zb - za) / S)
							var a0 := b * Vector3(bx - 0.06, h0, za); var a1 := b * Vector3(bx + 0.06, h0, za)
							var c0 := b * Vector3(bx - 0.06, hz, zb); var c1 := b * Vector3(bx + 0.06, hz, zb)
							ln.set_normal(Vector3.UP)
							for v in [a0, c1, a1, a0, c0, c1]: ln.add_vertex(v)
						bx += 2.6
		if quads == 0: continue
		var mesh := st.commit()
		ln.commit(mesh)
		mesh.surface_set_material(0, asph)
		if mesh.get_surface_count() > 1: mesh.surface_set_material(1, line)
		var mi := MeshInstance3D.new()
		mi.name = "CarPark%d" % i
		mi.mesh = mesh
		mi.position = org
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 1500.0
		add_child(mi)
		made += 1
	print("BUILDINGS car parks round %d centres in %d ms" % [made, Time.get_ticks_msec() - t0])

## House styles (0.2.46), set in the lot's sub field (l[7]) and baked like the road pass (BAKE_LOTS=1):
##   cottage / qlder within 350 m of the sea (on the coast, not the river) -> "shack": a 1960s timber beach shack
##   brick / two_storey within 220 m of the sea -> two_storey "units70": 1970s sandstone two-storey walk-up units
##   brick in a run of brick neighbours (8 nearest, 6+ brick, lined up) -> "estate:<palette>": a newer double brick
##     home; the palette is shared by an estate (300 m patch) and varies house to house within it
##   6 Pearl Street, Kingscliff -> a five-storey block, two units long, garages on the ground floor
func _house_styles() -> void:
	if "+styles1" in lots_ver: return
	var t0 := Time.get_ticks_msec()
	var data: Terrain3DData = main.terrain.data if main and main.terrain else null
	if data == null: return
	var seadist := func(x: float, z: float) -> float:
		var best := 9999.0
		for k in 16:
			var a := TAU * k / 16.0
			var r := 20.0
			while r <= 400.0:
				var h := float(data.get_height(Vector3(x + cos(a) * r, 0, z + sin(a) * r)))
				if not is_nan(h) and h < 0.15:
					best = minf(best, r); break
				r += 20.0
		return best
	var houses := []
	for i in lots.size():
		if str(lots[i][0]) in ["qlder", "cottage", "brick", "two_storey"] and lots[i].size() <= 7: houses.append(i)
	_grid50.clear()
	for i in lots.size():
		var c := Vector2i(floori(float(lots[i][1]) / 50.0), floori(float(lots[i][2]) / 50.0))
		if not _grid50.has(c): _grid50[c] = []
		_grid50[c].append(i)
	var counts := {"shack": 0, "units70": 0, "estate": 0}
	var rng := RandomNumberGenerator.new()
	for i in houses:
		var l: Array = lots[i]
		var x := float(l[1]); var z := float(l[2])
		rng.seed = int(l[6]) + 77
		var k := str(l[0])
		# only the beach side of the map is coast (the sea is east of x 14000); the river flats inland stay as they are
		if x > 14000.0:
			var sd: float = seadist.call(x, z)
			if k in ["cottage", "qlder"] and sd < 350.0 and rng.randf() < 0.45:
				l[0] = "cottage"; l.append("shack"); counts.shack += 1; continue
			if k in ["brick", "two_storey"] and sd < 220.0 and rng.randf() < 0.4:
				l[0] = "two_storey"; l.append("units70")
				l[4] = maxf(float(l[4]), 14.0); l[5] = maxf(float(l[5]), 10.0)
				counts.units70 += 1; continue
		if k == "brick":
			var nb := _nearest_lots(x, z, 8, 120.0)
			var brick := 0; var aligned := 0
			for j in nb:
				if str(lots[j][0]) == "brick": brick += 1
				if absf(wrapf(float(lots[j][3]) - float(l[3]), -PI * 0.25, PI * 0.25)) < 0.12: aligned += 1
			if brick >= 6 and aligned >= 5:
				var patch := Vector2i(floori(x / 300.0), floori(z / 300.0))
				l.append("estate:%d" % (absi(hash(patch)) % 4)); counts.estate += 1
	# 6 Pearl Street, Kingscliff: the house lot nearest the low-numbered end of the street
	var bi := -1; var bd := 70.0
	for l in lots:
		if l.size() > 7 and str(l[7]) == "5g": houses = []; break       # already there (kept through the footprint import)
	for i in houses:
		var dd := Vector2(float(lots[i][1]) - 16495.0, float(lots[i][2]) + 8505.0).length()
		if dd < bd: bd = dd; bi = i
	if bi >= 0:
		var l: Array = lots[bi]
		l[0] = "tower"; l[4] = 22.0; l[5] = 14.0
		if l.size() > 7: l[7] = "5g"
		else: l.append("5g")
		print("BUILDINGS 6 Pearl Street: lot %d at %.0f, %.0f" % [bi, l[1], l[2]])
	lots_ver += "+styles1"
	print("BUILDINGS house styles: %d shacks, %d 70s units, %d estate homes in %d ms" % [counts.shack, counts.units70, counts.estate, Time.get_ticks_msec() - t0])
	if OS.get_environment("BAKE_LOTS") != "":
		var d = JSON.parse_string(FileAccess.get_file_as_string(WorldDef.file("res://assets/world/buildings.json")))
		d.lots = lots
		d.ver = lots_ver
		var f := FileAccess.open(ProjectSettings.globalize_path(WorldDef.file("res://assets/world/buildings.json")), FileAccess.WRITE)
		f.store_string(JSON.stringify(d, "", false, true))
		print("BUILDINGS baked the styled lot list")

## the n nearest lots to (x, z) within r (a plain scan of the 50 m buckets once _q exists, else of every lot)
var _grid50 := {}
func _nearest_lots(x: float, z: float, n: int, r: float) -> Array:
	var cand := []
	var ids := []
	var g := ceili(r / 50.0)
	var c0 := Vector2i(floori(x / 50.0), floori(z / 50.0))
	for gx in range(-g, g + 1):
		for gz in range(-g, g + 1):
			ids.append_array(_grid50.get(c0 + Vector2i(gx, gz), []))
	for i in ids:
		var dx := float(lots[i][1]) - x; var dz := float(lots[i][2]) - z
		if absf(dx) > r or absf(dz) > r: continue
		var dd := dx * dx + dz * dz
		if dd < 1.0: continue
		cand.append([dd, i])
	cand.sort_custom(func(a, b): return a[0] < b[0])
	var out := []
	for c in cand.slice(0, n): out.append(c[1])
	return out

## A shed or warehouse a road clips: shorten it from the end the road hits (up to half its length), the far end stays
func _trim_off_road(rd, l: Array, orig: Array, margin: float) -> bool:
	l[1] = orig[0]; l[2] = orig[1]
	var w0 := float(l[4]); var d0 := float(l[5])
	var b := Basis(Vector3.UP, float(l[3]))
	for _it in 10:
		var w := _road_worst(rd, l)
		if w[0] >= margin: return true
		var lp: Vector3 = b.inverse() * Vector3(float(w[1]) - float(l[1]), 0, float(w[2]) - float(l[2]))
		var along_d := absf(lp.z) / maxf(float(l[5]), 0.1) > absf(lp.x) / maxf(float(l[4]), 0.1)
		var cut := 0.1 * (d0 if along_d else w0)
		if along_d:
			if float(l[5]) - cut < d0 * 0.5: break
			l[5] = float(l[5]) - cut
			var sh := b * Vector3(0, 0, -signf(lp.z) * cut * 0.5)
			l[1] = float(l[1]) + sh.x; l[2] = float(l[2]) + sh.z
		else:
			if float(l[4]) - cut < w0 * 0.5: break
			l[4] = float(l[4]) - cut
			var sh := b * Vector3(-signf(lp.x) * cut * 0.5, 0, 0)
			l[1] = float(l[1]) + sh.x; l[2] = float(l[2]) + sh.z
	l[1] = orig[0]; l[2] = orig[1]; l[4] = w0; l[5] = d0
	return false

## No houses on cliffs: where the ground falls more than STEEP metres across a small building's lot nobody could have
## built (the steps down the low side ran to 60 and more, or stopped in mid-air). Those lots are left out. Baked into
## the lot list like the road pass (BAKE_LOTS=1), so it costs nothing at load.
const STEEP := 7.0
## real footprints (lots_ver "fp1..."): the buildings are where they really are, so the road pass only shifts what
## a real road (wider than a track) runs through, and the cliff pass leaves them alone
var _real: bool:
	get: return lots_ver.begins_with("fp")

func _clear_cliffs() -> void:
	if _real and not lots_ver.contains("+steep1"): lots_ver += "+steep1"
	if lots_ver.contains("+steep1") or main == null or not main.has_method("height_at"): return
	var kept: Array = []
	var dropped := 0
	for l in lots:
		if str(l[0]) == "mall" or str(l[0]) in KEEP_KINDS or float(l[4]) * float(l[5]) > 900.0:
			kept.append(l)
			continue
		var c := cos(float(l[3])); var s := sin(float(l[3]))
		var lo := INF; var hi := -INF
		for f in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, 0.5), Vector2.ZERO]:
			var lx: float = f.x * float(l[4]); var lz: float = f.y * float(l[5])
			var gh: float = main.height_at(float(l[1]) + lx * c + lz * s, float(l[2]) - lx * s + lz * c)
			lo = minf(lo, gh); hi = maxf(hi, gh)
		if hi - lo > STEEP: dropped += 1
		else: kept.append(l)
	lots = kept
	lots_ver += "+steep1"
	print("BUILDINGS off the cliffs: %d left out" % dropped)
	if OS.get_environment("BAKE_LOTS") != "":
		var d = JSON.parse_string(FileAccess.get_file_as_string(WorldDef.file("res://assets/world/buildings.json")))
		d.lots = lots
		d.ver = lots_ver
		var f := FileAccess.open(ProjectSettings.globalize_path(WorldDef.file("res://assets/world/buildings.json")), FileAccess.WRITE)
		f.store_string(JSON.stringify(d, "", false, true))
		print("BUILDINGS baked the lot list (cliffs)")

func _road_worst(rd, l: Array) -> Array:
	var x0 := float(l[1]); var z0 := float(l[2]); var yaw := float(l[3])
	var hw := float(l[4]) * 0.5; var hd := float(l[5]) * 0.5
	var c := cos(yaw); var s := sin(yaw)
	var best := [999.0, x0, z0]
	# corners, edge thirds and the middle, in the lot's frame (Basis(UP, yaw)): world = (lx c + lz s, -lx s + lz c)
	for fx in [-1.0, -0.333, 0.333, 1.0]:
		for fz in [-1.0, -0.333, 0.333, 1.0]:
			if absf(fx) < 0.9 and absf(fz) < 0.9 and not (fx == 0.333 and fz == 0.333): continue
			var lx: float = fx * hw; var lz: float = fz * hd
			var x := x0 + lx * c + lz * s
			var z := z0 - lx * s + lz * c
			var dd: float = rd.edge_dist(x, z, 2.0 if _real else 0.0)
			if dd < best[0]: best = [dd, x, z]
	return best

## A mall's too big to sit on sloping ground (its floor ended up metres above one end): level the terrain under each,
## with a 25 m skirt easing back to the lie of the land, before anything's built or grown
func _level_malls() -> void:
	if main == null or main.get("terrain") == null: return
	var data = main.terrain.data
	var changed := false
	for i in lots.size():
		var l: Array = lots[i]
		if str(l[0]) != "mall": continue
		var w := float(l[4])
		var d := float(l[5])
		var basis := Basis(Vector3.UP, float(l[3]))
		var c := Vector3(float(l[1]), 0, float(l[2]))
		var hs := []
		for sx in 7:
			for sz in 7:
				var wp: Vector3 = c + basis * Vector3((sx / 6.0 - 0.5) * w, 0, (sz / 6.0 - 0.5) * d)
				var h := float(data.get_height(wp))
				if not is_nan(h): hs.append(h)
		if hs.is_empty(): continue
		hs.sort()
		var level: float = maxf(hs[hs.size() / 2], 1.2)
		# a village centre built into a hill (sub "/S"): the floor at the lower street behind, the arcade floor level
		# with the main street in front; the ground in front of it is left alone
		var split := l.size() > 7 and str(l[7]).get_slice("/", 1).begins_with("S")
		if split:
			var hb := INF; var hf := -INF
			for sx in 5:
				var bx := (sx / 4.0 - 0.5) * w * 0.8
				hb = minf(hb, float(data.get_height(c + basis * Vector3(bx, 0, -d / 2 - 4.0))))
				hf = maxf(hf, float(data.get_height(c + basis * Vector3(bx, 0, d / 2 + 4.0))))
			level = maxf(hb, 1.2)
			var uy := clampf(hf - level, 3.0, 6.0)
			l[7] = "%s/S%.2f" % [str(l[7]).get_slice("/", 0), uy]
		_floor[i] = level + 0.12 + (0.02 if l.size() > 7 and str(l[7]).contains("/") else 0.0)      # a row standing inside another mall: just proud of its floor
		var r := sqrt(w * w + d * d) * 0.5 + 30.0
		var inv := basis.inverse()
		var x := snappedf(c.x - r, 5.0)
		while x <= c.x + r:
			var z := snappedf(c.z - r, 5.0)
			while z <= c.z + r:
				var lp: Vector3 = inv * (Vector3(x, 0, z) - c)
				var out := maxf(maxf(absf(lp.x) - w / 2, absf(lp.z) - d / 2), 0.0)
				if split and lp.z > d / 2 - 4.0: out = 99.0            # the street side stays as it is
				if out < 29.0:
					var p := Vector3(x, 0, z)
					var h0 := float(data.get_height(p))
					if not is_nan(h0):
						var k := clampf((out - 4.0) / 25.0, 0.0, 1.0)
						data.set_height(p, lerpf(level, h0, k * k * (3.0 - 2.0 * k)))
						changed = true
				z += 5.0
			x += 5.0
	# shops and pubs on a sloping street (0.2.52): the floor at the footpath, not up on a plinth level with the
	# highest ground under the building. The ground under it (and a little either side and behind) is cut down to
	# just under the floor, blending back up behind; the street in front is left alone. Nothing over 6 m of fall.
	var cut_n := 0
	for i in lots.size():
		var l: Array = lots[i]
		var k0 := str(l[0])
		if not (k0 in ["shop", "pub", "workshop", "warehouse"]): continue        # 0.2.59: sheds with roller doors too
		var sub := str(l[7]) if l.size() > 7 else ""
		if sub.begins_with("servo/"): continue
		var w := float(l[4])
		var d := float(l[5])
		var basis := Basis(Vector3.UP, float(l[3]))
		var c := Vector3(float(l[1]), 0, float(l[2]))
		var hf := 0.0
		var nf := 0
		for fx: float in [-0.35, 0.0, 0.35]:
			var h := float(data.get_height(c + basis * Vector3(fx * w, 0, d / 2 + 1.0)))
			if not is_nan(h): hf += h; nf += 1
		if nf == 0: continue
		hf /= nf
		var top := -INF
		for sx in 3:
			for sz in 4:
				var h := float(data.get_height(c + basis * Vector3((sx / 2.0 - 0.5) * w, 0, (sz / 3.0 - 0.5) * d)))
				if not is_nan(h): top = maxf(top, h)
		if top - hf < 0.4 or top - hf > 8.0: continue
		var fl := maxf(hf, 0.3) + 0.15
		_floor[i] = fl
		cut_n += 1
		var r := sqrt(w * w + d * d) * 0.5 + 12.0
		var inv := basis.inverse()
		var x := snappedf(c.x - r, 5.0)
		while x <= c.x + r:
			var z := snappedf(c.z - r, 5.0)
			while z <= c.z + r:
				var lp: Vector3 = inv * (Vector3(x, 0, z) - c)
				if lp.z <= d / 2 + 0.5:
					var out := maxf(maxf(absf(lp.x) - w / 2 - 2.5, -lp.z - d / 2 - 2.5), 0.0)
					if out < 8.0:
						var p := Vector3(x, 0, z)
						var h0 := float(data.get_height(p))
						var want := lerpf(fl - 0.2, h0, smoothstep(0.0, 8.0, out))
						var on_road: bool = main.get("roads") != null and main.roads.edge_dist(x, z) < 1.0
						if not is_nan(h0) and want < h0 - 0.02 and not on_road:
							data.set_height(p, want)
							changed = true
				z += 5.0
			x += 5.0
	if cut_n > 0: print("BUILDINGS shop floors at street level on a slope: ", cut_n)
	if changed: data.update_maps(Terrain3DRegion.TYPE_HEIGHT)
	# traced malls that go underground: holes in the terrain where you go down
	var holes := 0
	for i in lots.size():
		var l: Array = lots[i]
		if str(l[0]) == "mall" and l.size() > 7 and str(l[7]) == "TWIN CITY":
			holes += PolyMall.terrain_holes("twin_city", l, data)
			# its car park is below sea level: no sea drawn over the lot (the water plane showed in the basement)
			if main and main.get("water_mat"):
				var b := Basis(Vector3.UP, float(l[3]))
				var lo := Vector2(INF, INF); var hi := Vector2(-INF, -INF)
				for cx: float in [-0.5, 0.5]:
					for cz: float in [-0.5, 0.5]:
						var wpt: Vector3 = b * Vector3(float(l[4]) * cx, 0, float(l[5]) * cz)
						lo = lo.min(Vector2(wpt.x, wpt.z)); hi = hi.max(Vector2(wpt.x, wpt.z))
				var c := Vector2(float(l[1]), float(l[2]))
				WaterLevel.dry.append(Rect2(c + lo, hi - lo))
				for wm in [main.water_mat, main.get("sea_mat"), main.floods.mat if main.get("floods") else null]:
					if wm == null: continue
					wm.set_shader_parameter("dry", [Vector4(c.x + lo.x, c.y + lo.y, c.x + hi.x, c.y + hi.y), Vector4.ZERO, Vector4.ZERO, Vector4.ZERO])
					wm.set_shader_parameter("dry_n", 1)
	if holes > 0:
		data.update_maps(Terrain3DRegion.TYPE_CONTROL)
		print("BUILDINGS terrain holes for the car park ramps: ", holes)

func _plan(i: int) -> Dictionary:
	var l: Array = lots[i]
	# 0.2.83: a Forge building carries its choices (levels, rooms, cladding, roof...) as a ninth field
	return BuildGen.plan(str(l[0]), float(l[4]), float(l[5]), int(l[6]), str(l[7]) if l.size() > 7 else "", l[8] if l.size() > 8 and l[8] is Dictionary else {})

# ------------------------------------------------------------------ 0.2.83: buildings added and taken away in the Forge
## Puts a lot on the map now: [kind, x, z, yaw, w, d, seed, sub, opts]. Built in full straight away if you're near.
func add_lot(l: Array) -> int:
	var i := lots.size()
	lots.append(l)
	_index_lot(i)
	_dirty[_cell_of(i)] = true
	_floor.erase(i)
	if _lot_dist(i, _focus()) < FULL_R + 40.0:
		_build_full(i)
	return i

## Takes a lot off the map (its slot stays, emptied, so every other lot keeps its number for the saves)
func remove_lot(i: int) -> void:
	if i < 0 or i >= lots.size() or str(lots[i][0]) == "gone": return
	if full.has(i): _drop_full(i)
	_want_full.erase(i)
	if _boxes.has(i):
		if is_instance_valid(_boxes[i]): (_boxes[i] as Node).queue_free()
		_boxes.erase(i)
	if _occ.has(i):
		if is_instance_valid(_occ[i]): (_occ[i] as Node).queue_free()
		_occ.erase(i)
	var c := _cell_of(i)
	(cells.get(c, []) as Array).erase(i)
	for k in _q_keys(i):
		if _q.has(k): (_q[k] as Array).erase(i)
	_dirty[c] = true
	if lod.has(c) and (cells.get(c, []) as Array).is_empty():
		if lod[c]: (lod[c] as Node).queue_free()
		lod.erase(c)
		_dirty.erase(c)
	var l: Array = lots[i]
	lots[i] = ["gone", l[1], l[2], 0.0, 0.0, 0.0, 0]

func _index_lot(i: int) -> void:
	var c := _cell_of(i)
	if not cells.has(c): cells[c] = []
	cells[c].append(i)
	for k in _q_keys(i):
		if not _q.has(k): _q[k] = []
		_q[k].append(i)

## the 50 m query squares a lot is filed under (generous: its diagonal plus verandahs and awnings)
func _q_keys(i: int) -> Array:
	var l: Array = lots[i]
	var r := sqrt(float(l[4]) * float(l[4]) + float(l[5]) * float(l[5])) * 0.5 + 12.0
	var out := []
	for gx in range(floori((float(l[1]) - r) / 50.0), floori((float(l[1]) + r) / 50.0) + 1):
		for gz in range(floori((float(l[2]) - r) / 50.0), floori((float(l[2]) + r) / 50.0) + 1):
			out.append(Vector2i(gx, gz))
	return out

## 0.2.84: every building off the map at once (bare land to build on), but those in keep. Returns how many went.
func wipe_all(keep: Array = []) -> int:
	var kept := {}
	for i in keep: kept[int(i)] = true
	for i in full.keys():
		if not kept.has(i): _drop_full(i)
	for i in _boxes.keys():
		if not kept.has(i):
			if is_instance_valid(_boxes[i]): (_boxes[i] as Node).queue_free()
			_boxes.erase(i)
	for i in _occ.keys():
		if not kept.has(i):
			if is_instance_valid(_occ[i]): (_occ[i] as Node).queue_free()
			_occ.erase(i)
	for c in lod:
		if lod[c]: (lod[c] as Node).queue_free()
	lod.clear()
	_dirty.clear()
	_want_full.clear()
	_floor.clear()
	cells.clear()
	_q.clear()
	var n := 0
	for i in lots.size():
		var l: Array = lots[i]
		if kept.has(i):
			_index_lot(i)
			_dirty[_cell_of(i)] = true
		elif str(l[0]) != "gone":
			lots[i] = ["gone", l[1], l[2], 0.0, 0.0, 0.0, 0]
			n += 1
	return n

## The lot whose walls (plus pad) take in (x, z), built or not; -1 if none
func lot_under(pt: Vector3, pad := 0.5) -> int:
	return lot_at(pt, pad, true)

## Every lot (map or Forge) within r of p
func lots_near(p: Vector3, r: float) -> Array:
	var out := []
	var c0 := Vector2i(floori((p.x - r) / CELL), floori((p.z - r) / CELL))
	var c1 := Vector2i(floori((p.x + r) / CELL), floori((p.z + r) / CELL))
	for gx in range(c0.x, c1.x + 1):
		for gz in range(c0.y, c1.y + 1):
			for i in cells.get(Vector2i(gx, gz), []):
				if Vector2(float(lots[i][1]) - p.x, float(lots[i][2]) - p.z).length() < r: out.append(i)
	return out

func _xf(i: int, p: Dictionary) -> Transform3D:
	var l: Array = lots[i]
	var basis := Basis(Vector3.UP, float(l[3]))
	if not _floor.has(i):
		var top := -INF
		var low := INF
		var w: float = l[4]
		var d: float = l[5]
		for c in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, 0.5), Vector2.ZERO]:
			var wp := basis * Vector3(c.x * w, 0, c.y * d)
			var gh: float = main.height_at(float(l[1]) + wp.x, float(l[2]) + wp.z)
			top = maxf(top, gh)
			low = minf(low, gh)
		# high-set houses on a hillside: low-set on the uphill side, the full height only on the downhill side (the
		# old way put the whole floor a storey above the HIGHEST ground, so the low side hung 6 m and more in the air
		# and the steps never reached the ground). On the flat nothing changes.
		_floor[i] = maxf(top + minf(float(p.raised), 0.45), low + float(p.raised))
	return Transform3D(basis, Vector3(float(l[1]), float(_floor[i]), float(l[2])))

func _ground_fn(xf: Transform3D) -> Callable:
	var m = main
	return func(lx: float, lz: float) -> float:
		var wp := xf * Vector3(lx, 0, lz)
		return m.height_at(wp.x, wp.z) - xf.origin.y

func _focus() -> Vector3:
	if main.player == null:
		return Vector3.ZERO
	if main.forge and main.forge.active:
		return main.forge.cam.global_position
	return main.player.vehicle.global_position if main.player.vehicle else main.player.global_position

var _perf_t := 0.0
func _process(dt: float) -> void:
	var _pt := Prof.t()
	_process_inner(dt)
	Prof.add("buildings", _pt)
	if not _trash.is_empty():
		_pt = Prof.t()
		_empty_bin()
		Prof.add("buildings bin", _pt)

## 0.2.117: a building left behind is thousands of nodes; freeing it in one go was a 40-90 ms frame flying or driving
## out of a town. It's hidden and switched off at once, then taken apart a piece at a time, 1.5 ms a frame.
var _trash: Array = []
func _bin(n: Node) -> void:
	if n is Node3D: (n as Node3D).visible = false
	n.process_mode = Node.PROCESS_MODE_DISABLED
	for b in n.find_children("*", "CollisionObject3D", true, false):
		(b as CollisionObject3D).collision_layer = 0
		(b as CollisionObject3D).collision_mask = 0
	_trash.append(n)

func _empty_bin() -> void:
	var t0 := Time.get_ticks_usec()
	while not _trash.is_empty() and Time.get_ticks_usec() - t0 < 1500:
		var n: Node = _trash[0]
		if not is_instance_valid(n):
			_trash.pop_front()
			continue
		if n.get_child_count() == 0:
			_trash.pop_front()
			n.free()
			continue
		var c: Node = n.get_child(n.get_child_count() - 1)
		while c.get_child_count() > 48:
			c = c.get_child(c.get_child_count() - 1)
		c.free()

func _process_inner(dt: float) -> void:
	if OS.get_environment("PERF") != "":
		_perf_t += dt
		if _perf_t > 10.0:
			_perf_t = 0.0
			print("PERF fps ", Engine.get_frames_per_second(), " full ", full.size(), " lod ", lod.size(), " props pending ", BuildProps.pending.size(), " t ", Time.get_ticks_msec() / 1000)
	if lots.is_empty() or main == null or main.player == null:
		return
	var me := _focus()
	_track_speed(me, dt)
	_t -= dt
	if _t <= 0.0:
		_t = 0.5
		_update_sets(me)
		_update_boxes(me)
		_update_occluders(_cam_pos(me))
	# one piece of work a frame: the nearest full build that's wanted, else a cell's LOD
	# 0.2.61: not while driving fast (a full build is 40-90 ms: one a frame was 4 fps down a main street at 120 km/h),
	# and spaced out by what the last one cost, unless it's right next to you
	_cool_ms -= dt * 1000.0
	var best := -1
	var bd := INF
	if not fast:
		for i in _want_full:
			if full.has(i): continue
			var d := _lot_dist(i, me)
			if d < bd:
				bd = d
				best = i
	if best >= 0 and (_cool_ms <= 0.0 or bd < 25.0):
		var t0 := Time.get_ticks_usec()
		_build_full(best)
		_want_full.erase(best)
		_cool_ms = minf((Time.get_ticks_usec() - t0) / 1000.0 * 1.3, 400.0)
	BuildProps.work(3500)
	_lod_jobs()

var _want_full := {}

# ------------------------------------------------------------------ driving fast (0.2.61)
## Over ~58 km/h nothing new is built inside: the merged outsides (LOD) show right up close instead and any full
## builds about are hidden (they still collide), lots without a full build get a plain box to hit. Under ~30 km/h
## it all comes back, nearest first.
var fast := false
var _spd := 0.0
var _last_me := Vector3.INF
var _cool_ms := 0.0
var _boxes := {}             # lot -> StaticBody3D
const FAST_ON := 16.0
const FAST_OFF := 8.5

func _track_speed(me: Vector3, dt: float) -> void:
	if dt <= 0.0: return
	if _last_me != Vector3.INF:
		var v := minf(Vector2(me.x - _last_me.x, me.z - _last_me.z).length() / dt, 90.0)
		_spd = lerpf(_spd, v, clampf(dt * 2.5, 0.0, 1.0))
	_last_me = me
	if OS.get_environment("NO_FAST_BUILD") != "": return
	if not fast and _spd > FAST_ON: _set_fast(true)
	elif fast and _spd < FAST_OFF: _set_fast(false)

func _set_fast(on: bool) -> void:
	fast = on
	BuildGen.lod_fade(not on)
	for i in full:
		var b = full[i]
		if is_instance_valid(b): (b as Node3D).visible = not on
	if not on: _update_boxes(_focus())

func _update_boxes(me: Vector3) -> void:
	for i in _boxes.keys():
		if full.has(i) or _lot_dist(i, me) > 110.0 or not fast:
			if not fast and not full.has(i) and _lot_dist(i, me) < FULL_R: continue     # keep it till the real one's up
			var bx = _boxes[i]
			if is_instance_valid(bx): (bx as Node).queue_free()
			_boxes.erase(i)
	if not fast: return
	var mc := Vector2i(floori(me.x / CELL), floori(me.z / CELL))
	for gx in range(mc.x - 1, mc.x + 2):
		for gz in range(mc.y - 1, mc.y + 2):
			for i in cells.get(Vector2i(gx, gz), []):
				if full.has(i) or _boxes.has(i) or _lot_dist(i, me) > 80.0: continue
				_boxes[i] = _lot_box(i)

func _lot_box(i: int) -> StaticBody3D:
	var l: Array = lots[i]
	var kind := str(l[0])
	var h := 4.0
	if kind in ["two_storey", "flats", "hotel", "pub"]: h = 7.0
	elif kind in ["mall", "warehouse", "workshop", "shed"]: h = 6.5
	var w := float(l[4]); var d := float(l[5])
	var x := float(l[1]); var z := float(l[2])
	var g: float = main.height_at(x, z)
	var sb := StaticBody3D.new()
	sb.name = "Box%d" % i
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new(); bs.size = Vector3(maxf(w - 0.4, 1.0), h + 2.0, maxf(d - 0.4, 1.0))
	cs.shape = bs
	sb.add_child(cs)
	add_child(sb)
	sb.global_transform = Transform3D(Basis(Vector3.UP, float(l[3])), Vector3(x, g - 1.0 + (h + 2.0) * 0.5, z))
	return sb

func _update_sets(me: Vector3) -> void:
	# full builds in and out
	var cr := int(ceil(FULL_DROP / CELL)) + 1
	var mc := Vector2i(floori(me.x / CELL), floori(me.z / CELL))
	for gx in range(mc.x - cr, mc.x + cr + 1):
		for gz in range(mc.y - cr, mc.y + cr + 1):
			for i in cells.get(Vector2i(gx, gz), []):
				var d := _lot_dist(i, me)
				if d < FULL_R and not full.has(i):
					_want_full[i] = true
	for i in full.keys():
		var d := _lot_dist(i, me)
		if d > FULL_DROP:
			_drop_full(i)
	for i in _want_full.keys():
		var d := _lot_dist(i, me)
		if d > FULL_DROP:
			_want_full.erase(i)
	# LOD cells in and out
	var lr := int(ceil(LOD_DROP / CELL)) + 1
	for gx in range(mc.x - lr, mc.x + lr + 1):
		for gz in range(mc.y - lr, mc.y + lr + 1):
			var c := Vector2i(gx, gz)
			if not cells.has(c): continue
			var d := Vector2((gx + 0.5) * CELL - me.x, (gz + 0.5) * CELL - me.z).length()
			if d < LOD_R and not lod.has(c):
				lod[c] = null
				_dirty[c] = true
	for c in lod.keys():
		var d := Vector2((c.x + 0.5) * CELL - me.x, (c.y + 0.5) * CELL - me.z).length()
		if d > LOD_DROP:
			if lod[c]: (lod[c] as Node).queue_free()
			lod.erase(c)
			_dirty.erase(c)

# ------------------------------------------------------------------ occlusion culling (0.2.74)
## Each closed building within OCC_R gets a box occluder a little inside its walls (from the floor to under the eaves),
## so the renderer skips what's behind it: the houses down a street, the town past the first row. Switched off when
## the camera's close (inside it, or near enough to see in through a door or window).
const OCC_R := 420.0
const OCC_NEAR := 26.0
const OCC_KINDS := {"qlder": [2.4, 2.2], "cottage": [0.6, 2.2], "brick": [0.35, 2.3], "two_storey": [0.35, 5.0], "warehouse": [0.15, 4.5],
	"church": [0.4, 3.5], "hall": [0.4, 3.0], "flats": [0.35, 5.0]}
var _occ := {}              # lot -> OccluderInstance3D

func _cam_pos(me: Vector3) -> Vector3:
	var c := get_viewport().get_camera_3d() if is_inside_tree() else null
	return c.global_position if c else me

func _update_occluders(cam: Vector3) -> void:
	if not get_viewport().use_occlusion_culling:
		for i in _occ.keys():
			(_occ[i] as Node).queue_free()
		_occ.clear()
		return
	var mc := Vector2i(floori(cam.x / CELL), floori(cam.z / CELL))
	var cr := int(ceil(OCC_R / CELL)) + 1
	for gx in range(mc.x - cr, mc.x + cr + 1):
		for gz in range(mc.y - cr, mc.y + cr + 1):
			for i in cells.get(Vector2i(gx, gz), []):
				if _occ.has(i) or not OCC_KINDS.has(str(lots[i][0])): continue
				if _lot_dist(i, cam) < OCC_R: _occ[i] = _make_occ(i)
	for i in _occ.keys():
		var d := _lot_dist(i, cam)
		var oi: OccluderInstance3D = _occ[i]
		if d > OCC_R + 60.0:
			oi.queue_free()
			_occ.erase(i)
			continue
		# up close (or in it) it's off: the camera inside a box hides the whole world
		oi.visible = d > OCC_NEAR and not (fast and d < 60.0)

func _make_occ(i: int) -> OccluderInstance3D:
	var l: Array = lots[i]
	var k: Array = OCC_KINDS[str(l[0])]
	var w := float(l[4]); var d := float(l[5])
	var x := float(l[1]); var z := float(l[2])
	var basis := Basis(Vector3.UP, float(l[3]))
	# the floor: off the highest corner, as the house sits (a raised one: the walls start up on its stumps)
	var top := -INF
	for c in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(-0.5, 0.5), Vector2(0.5, 0.5)]:
		var wp := basis * Vector3(c.x * w, 0, c.y * d)
		top = maxf(top, float(main.height_at(x + wp.x, z + wp.z)))
	var fy: float = float(_floor[i]) if _floor.has(i) else top + float(k[0])
	var h := float(k[1])
	var bo := BoxOccluder3D.new()
	bo.size = Vector3(maxf(w * 0.82 - 0.6, 1.0), h, maxf(d * 0.82 - 0.6, 1.0))     # well inside: verandahs and eaves aren't walls
	var oi := OccluderInstance3D.new()
	oi.occluder = bo
	oi.name = "Occ%d" % i
	add_child(oi)
	oi.global_transform = Transform3D(basis, Vector3(x, fy + 0.15 + h * 0.5, z))
	return oi

## Build everything within r of a point right now (loading a save inside a house)
func build_near_now(pos: Vector3, r: float) -> void:
	var c := Vector2i(floori(pos.x / CELL), floori(pos.z / CELL))
	for gx in range(c.x - 1, c.x + 2):
		for gz in range(c.y - 1, c.y + 2):
			for i in cells.get(Vector2i(gx, gz), []):
				if not full.has(i) and Vector2(float(lots[i][1]) - pos.x, float(lots[i][2]) - pos.z).length() < r + 10.0:
					_build_full(i)

func _cell_of(i: int) -> Vector2i:
	return Vector2i(floori(float(lots[i][1]) / CELL), floori(float(lots[i][2]) / CELL))

# far-off buildings: each cell's merged outside-only mesh is made on a worker thread (two at a time), the nearest
# wanted cell first; the main thread then gives it its (faded-near) materials and puts it in
# 0.2.88: past FLAT_R a cell's far version is one surface in vertex colours (each material's own colour, its
# texture averaged), no shadows: a far cell was ~22 draw calls (one per material), now one
const FLAT_R := 420.0
var _flat_cols := {}         # material key -> Color (sRGB)
var _flat_mat: StandardMaterial3D
var _lod_task := {}          # cell -> WorkerThreadPool task id
var _lod_done := {}          # cell -> ArrayMesh
var _lod_mutex := Mutex.new()

func _lod_jobs() -> void:
	var me := _focus()
	# collect finished
	for c in _lod_task.keys():
		if WorkerThreadPool.is_task_completed(_lod_task[c]):
			WorkerThreadPool.wait_for_task_completion(_lod_task[c])
			_lod_task.erase(c)
			_lod_mutex.lock()
			var res = _lod_done.get(c)
			_lod_done.erase(c)
			_lod_mutex.unlock()
			if res == null or not lod.has(c):
				continue
			var am: ArrayMesh = res[0]
			var flat: ArrayMesh = res[1]
			var missing: Array = res[2]
			for si in am.get_surface_count():
				am.surface_set_material(si, BuildGen.mat_lod(am.surface_get_name(si)))
			if lod[c]: (lod[c] as Node).queue_free()
			var mi := MeshInstance3D.new()
			mi.name = "LOD_%d_%d" % [c.x, c.y]
			mi.mesh = am
			add_child(mi)
			lod[c] = mi
			if flat and flat.get_surface_count() > 0:
				mi.visibility_range_end = FLAT_R + 30.0
				mi.visibility_range_end_margin = 30.0
				var fm := MeshInstance3D.new()
				fm.name = "Far"
				fm.mesh = flat
				fm.material_override = _flat_material()
				fm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				fm.visibility_range_begin = FLAT_R
				fm.visibility_range_begin_margin = 30.0
				mi.add_child(fm)
				# and the near one's shadow comes from the one-surface version too (the same shape: 22 materials
				# drawn into each of the 4 shadow splits was the biggest single cost in a town)
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var sh := MeshInstance3D.new()
				sh.name = "Shadow"
				sh.mesh = flat
				sh.material_override = _flat_material()
				sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				sh.visibility_range_end = FLAT_R + 30.0
				sh.visibility_range_end_margin = 30.0
				mi.add_child(sh)
			if not missing.is_empty():
				for k in missing: _flat_cols[k] = _flat_col(str(k))
				_dirty[c] = true          # (the first few cells, while the colours are learnt)
	if _lod_task.size() >= 2 or _dirty.is_empty():
		return
	var c: Vector2i = _dirty.keys()[0]
	var bdc := INF
	for k in _dirty:
		var dd := Vector2((k.x + 0.5) * CELL - me.x, (k.y + 0.5) * CELL - me.z).length()
		if dd < bdc:
			bdc = dd
			c = k
	_dirty.erase(c)
	# what the thread needs: plans, transforms and ground heights worked out here (the terrain's read on this thread)
	var jobs := []
	for i in cells.get(c, []):
		var p := _plan(i)
		var xf := _xf(i, p)
		jobs.append([p, xf, _ground_table(xf, p)])
	_lod_task[c] = WorkerThreadPool.add_task(_lod_thread.bind(c, jobs, _flat_cols.duplicate()))

## Ground heights under a building on a 2.4 m grid in its own frame, so the thread needn't touch the terrain
func _ground_table(xf: Transform3D, p: Dictionary) -> Dictionary:
	var w: float = p.w
	var d: float = p.d + (6.0 if p.verandah != null else 0.0)
	var t := {}
	var nx := int(ceil(w / 2.4)) + 2
	var nz := int(ceil(d / 2.4)) + 2
	for ix in nx + 1:
		for iz in nz + 1:
			var lx := -w / 2 - 1.2 + ix * 2.4
			var lz: float = -float(p.d) / 2 - 1.2 + iz * 2.4
			var wp := xf * Vector3(lx, 0, lz)
			t[Vector2i(ix, iz)] = main.height_at(wp.x, wp.z) - xf.origin.y
	return {"t": t, "x0": -w / 2 - 1.2, "z0": -float(p.d) / 2 - 1.2, "nx": nx, "nz": nz}

func _lod_thread(c: Vector2i, jobs: Array, cols: Dictionary = {}) -> void:
	var g := BuildGen.Geo.new()
	for j in jobs:
		var gt: Dictionary = j[2]
		var ground := func(lx: float, lz: float) -> float:
			var ix := clampi(roundi((lx - float(gt.x0)) / 2.4), 0, int(gt.nx))
			var iz := clampi(roundi((lz - float(gt.z0)) / 2.4), 0, int(gt.nz))
			return float(gt.t.get(Vector2i(ix, iz), 0.0))
		g.xf = j[1]
		BuildGen.build_lod(j[0], g, ground)
	var am := g.commit(false)
	# the far version: every surface into one, coloured by its material
	var missing := []
	var V := PackedVector3Array(); var N := PackedVector3Array(); var C := PackedColorArray()
	for si in am.get_surface_count():
		var key := am.surface_get_name(si)
		var col: Color = cols.get(key, Color(0.6, 0.6, 0.58))
		if not cols.has(key): missing.append(key)
		var a := am.surface_get_arrays(si)
		var sv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var sn = a[Mesh.ARRAY_NORMAL]
		var ix = a[Mesh.ARRAY_INDEX]
		var n0 := V.size()
		if ix != null and (ix as PackedInt32Array).size() > 0:
			var ii: PackedInt32Array = ix
			V.resize(n0 + ii.size()); N.resize(n0 + ii.size())
			for k in ii.size():
				V[n0 + k] = sv[ii[k]]
				N[n0 + k] = sn[ii[k]] if sn != null else Vector3.UP
		else:
			V.append_array(sv)
			if sn != null: N.append_array(sn)
			else:
				N.resize(V.size())
				for k in range(n0, V.size()): N[k] = Vector3.UP
		var c0 := C.size()
		C.resize(V.size())
		for k in range(c0, V.size()): C[k] = col
	var flat := ArrayMesh.new()
	if V.size() > 0:
		var fa := []
		fa.resize(Mesh.ARRAY_MAX)
		fa[Mesh.ARRAY_VERTEX] = V; fa[Mesh.ARRAY_NORMAL] = N; fa[Mesh.ARRAY_COLOR] = C
		flat.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, fa)
	_lod_mutex.lock()
	_lod_done[c] = [am, flat, missing]
	_lod_mutex.unlock()

func _flat_material() -> StandardMaterial3D:
	if _flat_mat == null:
		_flat_mat = StandardMaterial3D.new()
		_flat_mat.vertex_color_use_as_albedo = true
		_flat_mat.vertex_color_is_srgb = true
		_flat_mat.roughness = 0.9
		_flat_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _flat_mat

var _tex_avg := {}
## A material's colour from a long way off: its colour times its texture's average
func _flat_col(key: String) -> Color:
	var m = BuildGen.mat(key)
	if not (m is StandardMaterial3D): return Color(0.6, 0.6, 0.58)
	var sm := m as StandardMaterial3D
	if sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: return Color(0.22, 0.26, 0.27)
	var c := sm.albedo_color
	c.a = 1.0
	var t := sm.albedo_texture
	if t:
		var path := t.resource_path if t.resource_path != "" else str(t.get_rid())
		if not _tex_avg.has(path):
			var avg := Color(1, 1, 1)
			var img := t.get_image()
			if img:
				if img.is_compressed(): img.decompress()
				while img.get_width() > 8 and img.get_height() > 8: img.shrink_x2()
				var acc := Color(0, 0, 0, 0)
				var n := 0
				for y in img.get_height():
					for x in img.get_width():
						acc += img.get_pixel(x, y); n += 1
				if n > 0: avg = acc / float(n)
				avg.a = 1.0
			_tex_avg[path] = avg
		var a2: Color = _tex_avg[path]
		c = Color(c.r * a2.r, c.g * a2.g, c.b * a2.b, 1.0)
	return c

## 0.2.68 (frame rate): the little things in a building that had no draw distance get one, by size, and the smallest
## stop casting shadows. A town was ~3700 draw calls, half of them shadow passes of furniture nobody could see.
## 0.2.114 (frame rate, a laptop's processor): what's inside a building (its Props) is only drawn close: every mesh
## in draw distance is checked and queued on the processor each frame, walls or no walls, and a street of houses had
## ~2000 of them out to 110 m (266 of them stoves). Furniture now 40 m, the small things 25 m, and none of it casts
## the sun's shadow (it's under a roof).
const INSIDE_R := 30.0          # 0.2.116: was 40 (a laptop in town: 650 interior parts within reach)
const INSIDE_SMALL_R := 20.0
static func _cull_tune(root: Node) -> void:
	for nd in root.find_children("*", "GeometryInstance3D", true, false):
		var gi := nd as GeometryInstance3D
		if gi.has_meta("cull_tuned"): continue
		var inside := false
		var up: Node = gi.get_parent()
		for k in 5:
			if up == null or up == root: break
			if str(up.name) == "Props":
				inside = true
				break
			up = up.get_parent()
		if inside:
			gi.set_meta("cull_tuned", true)
			var ab0 := gi.get_aabb()
			var sc0 := gi.global_basis.get_scale()
			var big0 := maxf(ab0.size.x * sc0.x, maxf(ab0.size.y * sc0.y, ab0.size.z * sc0.z))
			var r := INSIDE_SMALL_R if big0 < 0.5 else INSIDE_R
			if gi.visibility_range_end <= 0.0 or gi.visibility_range_end > r:
				gi.visibility_range_end = r
				gi.visibility_range_end_margin = 4.0
			gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			continue
		if gi.visibility_range_end > 0.0: continue
		gi.set_meta("cull_tuned", true)
		var ab := gi.get_aabb()
		var sc := gi.global_basis.get_scale()
		var big := maxf(ab.size.x * sc.x, maxf(ab.size.y * sc.y, ab.size.z * sc.z))
		if big < 0.8:
			gi.visibility_range_end = 45.0
			gi.visibility_range_end_margin = 5.0
			if big < 0.4: gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif big < 3.0:
			gi.visibility_range_end = 110.0
			gi.visibility_range_end_margin = 10.0

func _build_full(i: int) -> void:
	var p := _plan(i)
	var xf := _xf(i, p)
	var b := BuildGen.build(p, _ground_fn(xf))
	b.name = "B%d" % i
	b.transform = xf
	add_child(b)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(lots[i][6])
	var boxes := BuildProps.furnish(p, b, rng)
	BuildWindow.merge_all(b)          # 0.2.115: its closed windows as one mesh
	var now := Time.get_unix_time_from_system()
	for bi in boxes.size():
		var box: Node3D = boxes[bi]
		var key := "%d:%d" % [i, bi]
		box.set_meta("loot_key", key)
		var st: Dictionary = loot_store.get(key, {})
		var gen := int(st.get("gen", 0))
		if not st.is_empty() and now - float(st.t) < RESPAWN_S:
			box.set_meta("inv", st.inv)
		elif not st.is_empty():
			gen += 1                         # been away long enough: a fresh lot of loot
			loot_store.erase(key)
		box.set_meta("loot_seed", int(lots[i][6]) * 31 + bi * 7919 + gen * 104729)
		# further from the pub you started at, the riskier it is and the better the odd find
		box.set_meta("loot_bonus", clampf((Vector2(float(lots[i][1]), float(lots[i][2])).length() - 1500.0) / 6000.0, 0.0, 1.0))
		box.set_meta("loot_gen", gen)
	full[i] = b
	b.set_meta("plan", p)
	_cull_tune(b)
	get_tree().create_timer(2.0).timeout.connect(func(): if is_instance_valid(b): _cull_tune(b))    # the props that come a moment later
	if _boxes.has(i):
		if is_instance_valid(_boxes[i]): (_boxes[i] as Node).queue_free()
		_boxes.erase(i)
	if fast: b.visible = false
	if str(lots[i][0]) in ["qlder", "cottage", "brick", "two_storey"]:
		_yard(i, p, b, xf)
	_project_car(i, p, b)
	if p.kind == "mall":
		_mall_life(i, p, b)
	# doors and windows as they were left
	for n in b.find_children("*", "", true, false):
		if n is BuildDoor or n is BuildWindow:
			n.key = "%d:%s" % [i, n.key]
			if n is BuildWindow and broken.has(n.key):
				(n as BuildWindow)._smash(false)
			if boards.has(n.key):
				board(n, int(boards[n.key].side), int(boards[n.key].n))
	if outposts.has(i): _board_outpost(i, p, b)
	_nav.erase(i)

## 0.2.109: a militia's holed up in here: every window boarded over outside (gaps left between the planks to
## shoot through), the outer doors nailed shut but one (round the back: their way in and out). Planks a zombie or a
## hammer can take off like any others.
func _board_outpost(i: int, p: Dictionary, b: Node3D) -> void:
	var hw := float(p.w) * 0.5; var hd := float(p.d) * 0.5
	var doors := []
	for n in b.find_children("*", "", true, false):
		if not (n is BuildDoor or n is BuildWindow): continue
		if (n as Node3D).has_method("get") and n.get("boards") != null: continue
		var lp := b.to_local((n as Node3D).global_position)
		var outer := absf(absf(lp.x) - hw) < 0.8 or absf(absf(lp.z) - hd) < 0.8
		if not outer: continue
		if n is BuildDoor: doors.append([n, lp]); continue
		# (nailed on the outside: what you see from the street is planks, not glass)
		var frame: Node3D = n
		var side := -1 if frame.to_local(b.global_position + Vector3(0, 1.5, 0)).z > 0.0 else 1
		_board_quiet(n, side, 3 + (hash(n.key) % 2))
	if doors.is_empty(): return
	# the way in: the outer door furthest back
	doors.sort_custom(func(a, c): return a[1].z < c[1].z)
	for k in range(1, doors.size()):
		var d: BuildDoor = doors[k][0]
		var side := -1 if d.pivot.to_local(b.global_position + Vector3(0, 1.0, 0)).z > 0.0 else 1
		_board_quiet(d, side, 6)

## boarded without going into the save (the outpost boards itself again next time it's built)
func _board_quiet(host: Node3D, side: int, n: int) -> void:
	var had := boards.has(str(host.get("key")))
	board(host, side, n)
	if not had: boards.erase(str(host.get("key")))

# ------------------------------------------------------------------ yards: fences down the sides and across the back
## Australian suburbia: a fence down each side and across the back yard, shared with the neighbours (it stands half
## way between); no front fence, or now and then a low brick wall. Colorbond on brick and estate homes, timber palings
## on the old weatherboard and fibro houses, a low brick wall round 70s units. Only in town (houses close by).
const COLORBOND := ["tin:woodland", "tin:monument", "tin:surfmist", "tin:grey", "tin:basalt"]
func _yard(i: int, p: Dictionary, b: Node3D, xf: Transform3D) -> void:
	# 0.2.56: back yard fences are built by the block now (Streets, tools/make_streets.py), shared between neighbours
	if Streets.inst != null and not Streets.inst._index.is_empty(): return
	var l: Array = lots[i]
	var x := float(l[1]); var z := float(l[2])
	var near_houses := 0
	var nbs := []
	var c0 := Vector2i(floori(x / 50.0), floori(z / 50.0))
	for gx in range(-1, 2):
		for gz in range(-1, 2):
			for j in _q.get(c0 + Vector2i(gx, gz), []):
				if j == i or nbs.has(j): continue
				nbs.append(j)
				if str(lots[j][0]) in ["qlder", "cottage", "brick", "two_storey"] and Vector2(float(lots[j][1]) - x, float(lots[j][2]) - z).length() < 60.0:
					near_houses += 1
	if near_houses < 3: return
	var w: float = float(p.w); var d: float = float(p.d)
	var vd: float = float(p.verandah.depth) if p.verandah != null else 0.0
	# which way is the street: the side whose outside is closest to a road
	var dirs := [Vector2(0, 1), Vector2(0, -1), Vector2(1, 0), Vector2(-1, 0)]
	var best := 0; var bd := INF
	for k in 4:
		var dv: Vector2 = dirs[k]
		var lp := Vector3(dv.x * (w * 0.5 + 6.0), 0, dv.y * (d * 0.5 + 6.0))
		var wp := xf * lp
		var ed: float = Roads.inst.edge_dist(wp.x, wp.z) if Roads.inst else 99.0
		if ed < bd: bd = ed; best = k
	var f: Vector2 = dirs[best]                     # front, in the lot's frame
	var sd := Vector2(f.y, -f.x)                    # across
	var half_w := (w * 0.5) if absf(f.x) < 0.5 else (d * 0.5)
	var half_d := (d * 0.5) if absf(f.x) < 0.5 else (w * 0.5)
	if absf(f.x) < 0.5 and f.y > 0: half_d += vd
	# how far to the neighbours each side and behind
	var gap := [3.5, 3.5]; var back := 9.0
	var nb := [-1, -1, -1]                 # the house next door each side and behind
	for j in nbs:
		var lj: Array = lots[j]
		var lp: Vector3 = xf.affine_inverse() * Vector3(float(lj[1]), xf.origin.y, float(lj[2]))
		var v := Vector2(lp.x, lp.z)
		var a := v.dot(f); var c := v.dot(sd)
		var nh := minf(float(lj[4]), float(lj[5])) * 0.5
		if absf(a) < half_d + 6.0 and absf(c) > half_w:
			var g := clampf((absf(c) - half_w - nh) * 0.5, 0.8, 6.0)
			var k := 0 if c > 0.0 else 1
			if g < gap[k]:
				gap[k] = g
				if str(lj[0]) in ["qlder", "cottage", "brick", "two_storey"]: nb[k] = j
		elif a < -half_d and absf(c) < half_w + 4.0:
			var bk := clampf((-a - half_d - nh) * 0.5, 3.0, 12.0)
			if bk < back:
				back = bk
				if str(lj[0]) in ["qlder", "cottage", "brick", "two_storey"]: nb[2] = j
	var rng := RandomNumberGenerator.new()
	rng.seed = int(l[6]) + 5150
	var sub := str(l[7]) if l.size() > 7 else ""
	var mk: String; var hgt := 1.8
	if sub == "units70": mk = "brick"; hgt = 1.0
	elif str(l[0]) in ["qlder", "cottage"]: mk = "timber"; hgt = 1.5
	else: mk = COLORBOND[rng.randi() % COLORBOND.size()]
	var gfn := _ground_fn(xf)
	var g := BuildGen.Geo.new()
	var to_l := func(a: float, c: float) -> Vector2: return f * a + sd * c
	var front_a := half_d - 0.3
	var rear_a := -half_d - back
	var segs := [[to_l.call(front_a, half_w + gap[0]), to_l.call(rear_a, half_w + gap[0])],
		[to_l.call(front_a, -half_w - gap[1]), to_l.call(rear_a, -half_w - gap[1])],
		[to_l.call(rear_a, half_w + gap[0]), to_l.call(rear_a, -half_w - gap[1])]]
	# a fence between two houses is built once, by the one with the higher lot number (both used to build it)
	for k in 3:
		if nb[k] != -1 and nb[k] > i: continue
		_fence(g, i, xf, gfn, segs[k][0], segs[k][1], mk, hgt)
	# now and then a low brick wall across the front, a gap for the driveway
	if (str(l[0]) == "brick" or sub == "units70") and rng.randf() < 0.3 and bd > 3.0:
		var fa := half_d + clampf(bd + 6.0 - 1.5 - (half_d - (d * 0.5 if absf(f.x) < 0.5 else w * 0.5)), 2.0, 7.0)
		var c1: float = half_w + float(gap[0]); var c2: float = -half_w - float(gap[1])
		var drive_left := rng.randf() < 0.5
		var a0: float = c1 - (3.2 if drive_left else 0.0); var a1: float = c2 + (0.0 if drive_left else 3.2)
		_fence(g, i, xf, gfn, to_l.call(fa, a0), to_l.call(fa, a1), "brick", 0.6, 0.2)
	if g.sts.is_empty(): return
	var mi := MeshInstance3D.new()
	mi.mesh = g.commit()
	mi.visibility_range_end = 140.0
	b.add_child(mi)
	var body := StaticBody3D.new()
	for sh in g.shapes:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = sh[1]
		cs.shape = bs
		cs.transform = sh[0]
		body.add_child(cs)
	b.add_child(body)

## one run of fence in the lot's frame, panel by panel on the ground; panels over a road or in another building's way
## are left out
func _fence(g: BuildGen.Geo, i: int, xf: Transform3D, gfn: Callable, a: Vector2, c: Vector2, mk: String, hgt: float, thick := 0.05) -> void:
	var L := a.distance_to(c)
	if L < 0.5: return
	var n := maxi(1, ceili(L / 2.4))
	var dir := (c - a) / L
	var yaw := atan2(dir.x, dir.y)
	for k in n:
		var p0 := a.lerp(c, float(k) / n); var p1 := a.lerp(c, float(k + 1) / n)
		var m := (p0 + p1) * 0.5
		var clear := true
		for q in [p0, m, p1]:
			var wq := xf * Vector3(q.x, 0, q.y)
			if Roads.inst and Roads.inst.edge_dist(wq.x, wq.z) < 1.2: clear = false; break
			var other := lot_at(wq, 1.2, true)
			if other != -1 and other != i: clear = false; break
		if not clear: continue
		var gy: float = gfn.call(m.x, m.y)
		var plen := p0.distance_to(p1)
		g.box(mk, Transform3D(Basis(Vector3.UP, yaw), Vector3(m.x, gy - 0.1 + hgt * 0.5, m.y)), Vector3(thick, hgt + 0.2, plen))
		if mk.begins_with("tin") or mk == "timber":
			g.box("steel" if mk.begins_with("tin") else "timber", Transform3D(Basis(Vector3.UP, yaw), Vector3(p0.x, gy - 0.1 + hgt * 0.5 + 0.05, p0.y)), Vector3(0.09, hgt + 0.3, 0.09), false)

# ------------------------------------------------------------------ getting about inside (for zombies and scavs)
var _nav := {}       # lot -> {"edges": [[a, b, [local points a->b]]], "rooms": {id: room}, "floors": [y]}

## Which full-built building (lot index) a point is in or right by, else -1
func lot_at(pt: Vector3, pad := 1.0, any := false) -> int:
	var k := Vector2i(floori(pt.x / 50.0), floori(pt.z / 50.0))
	for i in _q.get(k, []):
		if not any and not full.has(i): continue
		var l: Array = lots[i]
		var yaw := float(l[3])
		var dx := pt.x - float(l[1])
		var dz := pt.z - float(l[2])
		var lx := dx * cos(yaw) - dz * sin(yaw)
		var lz := dx * sin(yaw) + dz * cos(yaw)
		var extra := 3.5 if l[0] == "qlder" else 0.0
		if absf(lx) < float(l[4]) * 0.5 + pad and lz > -float(l[5]) * 0.5 - pad and lz < float(l[5]) * 0.5 + pad + extra:
			return i
	return -1

func _room_of(p: Dictionary, lp: Vector3) -> String:
	var best_f := -1
	for fi in p.floors.size():
		if float(p.floors[fi].y) <= lp.y + 0.8: best_f = fi
	if best_f < 0:
		return "out"
	for r in p.floors[best_f].rooms:
		if lp.x >= float(r.x0) - 0.05 and lp.x <= float(r.x1) + 0.05 and lp.z >= float(r.z0) - 0.05 and lp.z <= float(r.z1) + 0.05:
			return r.id
	return "out"

func _nav_of(i: int) -> Dictionary:
	if _nav.has(i):
		return _nav[i]
	var p: Dictionary = full[i].get_meta("plan")
	var edges := []
	var flights: Array = p.get("flights", [])
	for fi in p.floors.size():
		var fy := float(p.floors[fi].y)
		for r in p.floors[fi].rooms:
			for side in ["N", "S", "W", "E"]:
				for op in r.ops[side]:
					if op.kind not in ["door", "open", "arch", "roller", "bay"]: continue
					var c := (float(op.a) + float(op.b)) * 0.5
					var pt: Vector3
					var outv: Vector3
					match side:
						"N": pt = Vector3(c, fy, float(r.z0)); outv = Vector3(0, 0, -1)
						"S": pt = Vector3(c, fy, float(r.z1)); outv = Vector3(0, 0, 1)
						"W": pt = Vector3(float(r.x0), fy, c); outv = Vector3(-1, 0, 0)
						_: pt = Vector3(float(r.x1), fy, c); outv = Vector3(1, 0, 0)
					var inside := pt - outv * (0.6 + float(op.get("recess", 0.0)))
					if op.get("ext", false):
						# out the door, and down the steps if there are any
						var pts := [inside, pt, pt + outv * 0.7]
						if op.kind == "bay": pts = [inside, pt - outv * (float(op.recess) - 0.2), pt, pt + outv * 0.7]
						var best := {}
						var bd := 4.4
						for fl in flights:
							var dd := Vector2(fl.top.x - pt.x, fl.top.z - pt.z).length()
							if dd < bd and absf(float(fl.top.y) - fy) < 0.5:
								bd = dd
								best = fl
						if not best.is_empty():
							pts.append(best.top)
							pts.append(best.foot)
						else:
							pts.append(pt + outv * 1.6 + Vector3(0, -float(p.raised), 0))
						edges.append([r.id, "out", pts])
					else:
						var nb := _room_of_floor(p, fi, pt + outv * 0.3)
						if nb != "" and nb != r.id:
							edges.append([r.id, nb, [inside, pt, pt + outv * 0.6]])
			if r.type == "stair" and fi + 1 < p.floors.size():
				var cx := (float(r.x0) + float(r.x1)) * 0.5
				var up := _room_of_floor(p, fi + 1, Vector3(cx, 0, float(r.z0) - 0.4))
				if up != "":
					edges.append([r.id, up, [Vector3(cx, fy, float(r.z1) + 0.3), Vector3(cx, fy, float(r.z1) - 0.2),
						Vector3(cx, float(p.floors[fi + 1].y), float(r.z0) + 0.1), Vector3(cx, float(p.floors[fi + 1].y), float(r.z0) - 0.5)]])
	for e in p.get("nav_extra", []):
		edges.append(e)
	_nav[i] = {"edges": edges}
	return _nav[i]

func _room_of_floor(p: Dictionary, fi: int, lp: Vector3) -> String:
	for r in p.floors[fi].rooms:
		if lp.x >= float(r.x0) and lp.x <= float(r.x1) and lp.z >= float(r.z0) and lp.z <= float(r.z1):
			return r.id
	return ""

## Waypoints (world) from a to b through a building's doors and stairs, when either end is in one; else empty
func route(a: Vector3, b: Vector3) -> Array:
	var ib := lot_at(b)
	var ia := lot_at(a)
	var i := ib if ib >= 0 else ia
	if i < 0:
		return []
	var p: Dictionary = full[i].get_meta("plan")
	var xf: Transform3D = full[i].global_transform
	var inv := xf.affine_inverse()
	var ra := _room_of(p, inv * a) if ia == i else "out"
	var rb := _room_of(p, inv * b) if ib == i else "out"
	if ra == rb:
		return []
	var nav := _nav_of(i)
	# shortest walk over the rooms (Dijkstra on path length). From outside, each way in costs the walk round the
	# outside of the house to it, so the zombie takes the nearest door and goes round the corners to get there
	var la: Vector3 = inv * a
	var l: Array = lots[i]
	var X := float(l[4]) * 0.5 + 1.1
	var Zn := -float(l[5]) * 0.5 - 1.1
	var Zs := float(l[5]) * 0.5 + 1.1 + (3.5 if l[0] == "qlder" else 0.0)
	var dist := {ra: 0.0}
	var prev := {ra: null}
	var open := [ra]
	while not open.is_empty():
		var bi := 0
		for k in open.size():
			if dist[open[k]] < dist[open[bi]]: bi = k
		var cur: String = open[bi]
		open.remove_at(bi)
		if cur == rb: break
		for e in nav.edges:
			var nxt := ""
			var pts: Array
			if e[0] == cur: nxt = e[1]; pts = e[2]
			elif e[1] == cur: nxt = e[0]; pts = (e[2] as Array).duplicate(); pts.reverse()
			else: continue
			var cost := 0.0
			for k in range(1, pts.size()): cost += (pts[k] as Vector3).distance_to(pts[k - 1])
			var lead := []
			if cur == "out" and ia != i or (cur == "out" and ra == "out"):
				var r := _round_house(la, pts[0], X, Zn, Zs)
				cost += r[0]; lead = r[1]
			var nd: float = dist[cur] + cost
			if dist.has(nxt) and nd >= dist[nxt]: continue
			dist[nxt] = nd
			prev[nxt] = [cur, lead + pts]
			if not open.has(nxt): open.append(nxt)
	if not prev.has(rb):
		return []
	var out := []
	var n = rb
	while prev[n] != null:
		var pts: Array = prev[n][1]
		var w := []
		for lp in pts: w.append(xf * (lp as Vector3))
		out = w + out
		n = prev[n][0]
	return out

## The walk round the outside of a house (its footprint padded out to a rectangle) from a to the door's outside
## point o, the shorter way round: [metres, corner waypoints in the house's frame]
func _round_house(a: Vector3, o: Vector3, X: float, Zn: float, Zs: float) -> Array:
	var cs := [Vector3(-X, a.y, Zn), Vector3(X, a.y, Zn), Vector3(X, a.y, Zs), Vector3(-X, a.y, Zs)]
	var lens := [2.0 * X, Zs - Zn, 2.0 * X, Zs - Zn]
	var per := 4.0 * X + 2.0 * (Zs - Zn)
	var sa := _perim_s(a, X, Zn, Zs)
	var so := _perim_s(o, X, Zn, Zs)
	var fwd := fposmod(so - sa, per)
	var back := per - fwd
	var along := minf(fwd, back)
	if along < 1.5 or a.distance_to(o) < 2.0:
		return [a.distance_to(o), []]
	# corners passed on the way: corner k sits at perimeter distance S[k]
	var S := [0.0, lens[0], lens[0] + lens[1], lens[0] + lens[1] + lens[2]]
	var pts := []
	if fwd <= back:
		for k in 4:
			var dk := fposmod(S[k] - sa, per)
			if dk > 0.05 and dk < fwd: pts.append([dk, cs[k]])
	else:
		for k in 4:
			var dk := fposmod(sa - S[k], per)
			if dk > 0.05 and dk < back: pts.append([dk, cs[k]])
	pts.sort_custom(func(p1, p2): return p1[0] < p2[0])
	var way := []
	for e in pts: way.append(e[1])
	return [along + 1.0, way]

func _perim_s(p: Vector3, X: float, Zn: float, Zs: float) -> float:
	# nearest side of the rectangle, then how far round from the north-west corner (clockwise: N, E, S, W)
	var x := clampf(p.x, -X, X); var z := clampf(p.z, Zn, Zs)
	var dn := absf(p.z - Zn); var ds := absf(p.z - Zs); var dw := absf(p.x + X); var de := absf(p.x - X)
	var m := minf(minf(dn, ds), minf(dw, de))
	var W := 2.0 * X; var D := Zs - Zn
	if m == dn: return x + X
	if m == de: return W + (z - Zn)
	if m == ds: return W + D + (X - x)
	return W + D + W + (Zs - z)

## Now and then a rolling chassis or a loose body: in the shed, or out the back of the house
func _project_car(i: int, p: Dictionary, b: Node3D) -> void:
	if cars_taken.has(i) or main == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = int(lots[i][6]) + 991
	var cat: Dictionary = Car.catalog()
	var keys: Array = cat.keys().filter(func(k): return not (cat[k] as Dictionary).has("forks"))   # no forklifts in the drive
	if rng.randf() > float(PROJECT_CHANCE.get(p.kind, 0.0)):
		# no project in the shed: perhaps the family car's still in the drive, in whatever state it was left
		if rng.randf() < float(DRIVE_CHANCE.get(p.kind, 0.0)):
			var side := -1.0 if rng.randf() < 0.5 else 1.0
			var dl := Vector3(side * (float(p.w) / 2 + 2.3), 0.0, float(p.d) / 2 - rng.randf_range(2.5, 5.0))
			var dw: Vector3 = b.global_transform * dl
			if not Buildings.blocked(dw.x, dw.z, 1.6) and (main.veg == null or main.veg.road_clearance(dw.x, dw.z) > 2.5):
				var dk: String = keys[rng.randi() % keys.size()]
				var dn: Car = main.spawn_vehicle(dk, Vector3(dw.x, main.height_at(dw.x, dw.z) + 0.9, dw.z), b.rotation.y + rng.randf_range(-0.12, 0.12) + (PI if rng.randf() < 0.3 else 0.0), VehicleSpecs.default_design(dk))
				_lot_cars[i] = [dn, dn.global_position]
		return
	var kind: String = keys[rng.randi() % keys.size()]
	var shedlike: bool = p.kind in ["shed", "machine_shed", "workshop", "warehouse", "dairy"]
	var lp := Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.5, 1.5)) if shedlike else Vector3(rng.randf_range(-2.0, 2.0), 0.0, -float(p.d) / 2 - 5.0)
	var wp: Vector3 = b.global_transform * lp
	var yaw: float = b.rotation.y + (PI * 0.5 if p.kind == "machine_shed" else 0.0) + rng.randf_range(-0.3, 0.3)
	var gy: float = main.height_at(wp.x, wp.z) if not shedlike else b.global_position.y
	var node: Node3D
	if p.kind in ["warehouse", "workshop"] and cat.has("forklift") and rng.randf() < 0.35:
		node = main.spawn_vehicle("forklift", Vector3(wp.x, gy + 1.0, wp.z), yaw, VehicleSpecs.default_design("forklift"))   # 0.2.66
	elif rng.randf() < 0.55:
		var design := VehicleSpecs.default_design(kind)
		design["no_cab"] = true
		node = main.spawn_vehicle(kind, Vector3(wp.x, gy + 1.0, wp.z), yaw, design)
	else:
		node = _shell(kind, Vector3(wp.x, gy, wp.z), yaw, rng)
	_lot_cars[i] = [node, node.global_position]
	# 0.2.68: a part of your own (painted in Body tools) left lying by the project now and then
	var own := BodyCut.custom_parts()
	if not own.is_empty() and rng.randf() < 0.45:
		var cp: Dictionary = own[rng.randi() % own.size()]
		var pb := BodyCut.part_body(str(cp.glb), "acc", int(cp.label))
		if pb:
			pb.set_meta("forge_name", str(cp.name))
			main.add_child(pb)
			var pp: Vector3 = b.global_transform * (lp + Vector3(2.4, 0, rng.randf_range(-1.0, 1.0)))
			pb.global_transform = Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(pp.x, gy + 0.4, pp.z))
			_lot_parts[i] = [pb, pb.global_position]

## A car body off its chassis, sat on the ground (not drivable: put it on a chassis in the garage)
func _shell(kind: String, pos: Vector3, yaw: float, rng: RandomNumberGenerator) -> Node3D:
	var d: Dictionary = Car.catalog()[kind]
	var sb := StaticBody3D.new()
	sb.set_meta("shell", kind)
	add_child(sb)
	var body: Node3D = load("res://assets/vehicles/%s.glb" % d.glb).instantiate()
	body.rotation_degrees.y = -90
	sb.add_child(body)
	var mn: Array = d.min
	var ext: Array = d.ext
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(float(ext[2]) * 0.95, float(ext[1]) * 0.9, float(ext[0]) * 0.97)
	cs.shape = bs
	cs.position = Vector3(0, float(mn[1]) + float(ext[1]) * 0.45, float(mn[0]) + float(ext[0]) * 0.5)
	sb.add_child(cs)
	sb.global_transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, rng.randf_range(-0.04, 0.04)) * Basis(Vector3.BACK, rng.randf_range(-0.04, 0.04)),
		pos + Vector3(0, -float(mn[1]) - 0.12, 0))
	return sb

## A mall's crowd and the cars left in its car park: the dead in their dozens, shuffling about the concourse, the
## supermarket, the food court and the car park, until they hear you. Killed off, they stay gone a good while.
var _hordes := {}           # lot -> [zombies]
var _mall_cars := {}        # lot -> [wrecks]
var horde_cleared := {}     # lot -> when the last of them went down
const HORDE := 26

func _mall_life(i: int, p: Dictionary, b: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(lots[i][6]) + 4242
	var xf := b.global_transform
	# wrecks in the bays
	var wrecks := []
	var cat: Dictionary = Car.catalog()
	var keys: Array = cat.keys()
	for r in p.floors[0].rooms:
		if r.type != "carpark" or (float(r.x1) - float(r.x0)) * (float(r.z1) - float(r.z0)) < 200.0: continue
		for k in rng.randi_range(2, 5):
			var lp := Vector3(rng.randf_range(float(r.x0) + 3.0, float(r.x1) - 3.0), 0.0, rng.randf_range(float(r.z0) + 3.0, float(r.z1) - 3.0))
			var yaw := xf.basis.get_euler().y + (PI / 2 if rng.randf() < 0.5 else -PI / 2) + rng.randf_range(-0.15, 0.15)
			wrecks.append(_shell(keys[rng.randi() % keys.size()], xf * lp, yaw, rng))
	_mall_cars[i] = wrecks
	# the crowd
	if main.net and not main.net.runs_world(): return
	if OS.get_environment("NPC_OFF") != "": return
	if horde_cleared.has(i) and Time.get_unix_time_from_system() - float(horde_cleared[i]) < RESPAWN_S * 4.0: return
	var spots := []
	for fi in p.floors.size():
		for r in p.floors[fi].rooms:
			if r.type in ["concourse", "super", "foodcourt", "carpark", "bigbox", "lobby", "super_store"]:
				spots.append([r, float(p.floors[fi].y)])
	var crowd := []
	if spots.is_empty(): return
	for k in HORDE:
		var e: Array = spots[rng.randi() % spots.size()]
		var r: Dictionary = e[0]
		var lp := Vector3(rng.randf_range(float(r.x0) + 1.0, float(r.x1) - 1.0), float(e[1]) + 0.15, rng.randf_range(float(r.z0) + 1.0, float(r.z1) - 1.0))
		var z := NPC.new()
		z.kind = "zombie"
		main.add_child(z)
		z.global_position = xf * lp
		z.rotation.y = rng.randf() * TAU
		z.home = z.global_position
		z.goal = z.global_position
		crowd.append(z)
	_hordes[i] = crowd

## How far a lot is, for deciding whether to build it in full: to its middle, less most of its half-size for a big one
## (a mall's edge is a long way from its middle)
func _lot_dist(i: int, me: Vector3) -> float:
	var l: Array = lots[i]
	return Vector2(float(l[1]) - me.x, float(l[2]) - me.z).length() - maxf(0.0, maxf(float(l[4]), float(l[5])) * 0.5 - 12.0)

func _drop_full(i: int) -> void:
	_nav.erase(i)
	for n in _mall_cars.get(i, []):
		if is_instance_valid(n): n.queue_free()
	_mall_cars.erase(i)
	if _hordes.has(i):
		var left := 0
		for z in _hordes[i]:
			if is_instance_valid(z) and not z.dead:
				left += 1
				z.free_body()
		if left == 0: horde_cleared[i] = Time.get_unix_time_from_system()
		_hordes.erase(i)
	if _lot_parts.has(i):
		var ep: Array = _lot_parts[i]
		_lot_parts.erase(i)
		if is_instance_valid(ep[0]) and (ep[0] as Node3D).global_position.distance_to(ep[1]) < 3.0: (ep[0] as Node3D).queue_free()
	if _lot_cars.has(i):
		var e: Array = _lot_cars[i]
		_lot_cars.erase(i)
		var n = e[0]
		if is_instance_valid(n):
			if n is Car and ((n as Car).has_meta("player_car") or (n as Car).global_position.distance_to(e[1]) > 6.0):
				cars_taken[i] = true            # someone's had it: it's theirs now
			else:
				n.queue_free()
	var b: Node3D = full[i]
	full.erase(i)
	_save_boxes(b)
	_bin(b)

func _save_boxes(b: Node) -> void:
	var now := Time.get_unix_time_from_system()
	for n in b.find_children("*", "", true, false):
		if n.has_meta("loot_key") and n.has_meta("inv"):
			var key: String = n.get_meta("loot_key")
			loot_store[key] = {"inv": n.get_meta("inv"), "t": now, "gen": int(n.get_meta("loot_gen", 0))}   # t: when you left it

## Nail planks across a door or window (side: which face, +1 / -1 along its z); remembered for next time
func board(host: Node3D, side: int, n: int) -> Boards:
	var bd := Boards.new()
	bd.key = str(host.get("key"))
	if host is BuildDoor:
		var d: BuildDoor = host
		if d.open: d.toggle()
		d.pivot.rotation.y = 0.0
		d._angle = 0.0
		d._target = 0.0
		d.open = false
		var frame := Node3D.new()
		d.pivot.get_parent().add_child(frame)
		frame.transform = d.pivot.transform
		frame.add_child(bd)
		bd.setup(d.leaf_w, d.leaf_h, d.leaf_w * 0.5, d.leaf_h * 0.5, side, n)
	else:
		var w: BuildWindow = host
		w.add_child(bd)
		bd.setup(w.w, w.h, 0.0, 0.0, side, n)
	bd.host = host
	host.set("boards", bd)
	boards[bd.key] = {"n": n, "side": side}
	return bd

## For the world save: what's been taken out of which cupboards, what's boarded up, which windows are smashed
func save_state() -> Dictionary:
	for i in full:
		_save_boxes(full[i])
	return {"loot": loot_store, "boards": boards, "broken": broken, "cars_taken": cars_taken, "lots_ver": lots_ver, "hordes": horde_cleared}

func load_state(d: Dictionary) -> void:
	if str(d.get("lots_ver", "")) != lots_ver:
		print("SAVE buildings from a different town layout: cupboards and boards start fresh")
		return
	loot_store = d.get("loot", {})
	boards = d.get("boards", {})
	broken = d.get("broken", {})
	cars_taken = d.get("cars_taken", {})
	horde_cleared = d.get("hordes", {})

## The nearest town's name to a point (fictional names on the real towns)
func town_at(x: float, z: float, r := 2500.0) -> String:
	var best := ""
	var bd := r
	for t in towns:
		var d := Vector2(float(t.x) - x, float(t.z) - z).length()
		if d < bd:
			bd = d
			best = t.name
	return best
