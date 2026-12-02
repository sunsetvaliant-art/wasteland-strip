class_name CoastFix
## 0.2.73: the open coast's beaches, reshaped and sanded (tools/coast_fix.py works it out from the survey; this lays it
## onto the terrain at start, before anything's built on it). Sand bars and lumps that poked up through the surf go
## under, the beach runs up from the water at an even 4.5 % for about 40 m, and it's all sand (half the beach had
## been painted concrete from the aerial colours). Works on Forge-edited terrain too (only those spots change).

const PATH := "res://assets/world/coast_fix.bin"
## 0.2.74: muddy river beds and banks (tools/river_fix.py): textures only, laid down before the coast's
const RIVERS := "res://assets/world/river_fix.bin"
## 0.2.83: the grey splotches (tools/ground_fix.py): thin "concrete" verges to grass, the rock by the sea to slot 11
const GROUND := "res://assets/world/ground_fix.bin"
## 0.2.85: beds under the rivers and creeks deep enough to float a boat (tools/water_beds.py)
const BEDS := "res://assets/world/river_bed.bin"
## 0.2.93: mud under the mangroves (tools/mangrove_floor.py)
const MANGROVES := "res://assets/world/mangrove_floor.bin"

static func apply(terrain: Terrain3D) -> void:
	if terrain == null or terrain.data == null: return
	_ctl_patch(terrain, GROUND, "GFX1", "GROUND fix")
	_rivers(terrain)
	_beds(terrain)
	_ctl_patch(terrain, MANGROVES, "GFX1", "MANGROVE floor")
	if not FileAccess.file_exists(PATH): return
	var t0 := Time.get_ticks_msec()
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f.get_buffer(4).get_string_from_ascii() != "CFX1": return
	var n_all := 0
	while f.get_position() < f.get_length():
		var rx := f.get_32(); var rz := f.get_32(); var n := f.get_32()
		if rx >= 0x80000000: rx -= 0x100000000
		if rz >= 0x80000000: rz -= 0x100000000
		var idx := f.get_buffer(n * 4).to_int32_array()
		var hh := f.get_buffer(n * 4).to_float32_array()
		var cc := f.get_buffer(n * 4).to_int32_array()
		var reg: Terrain3DRegion = terrain.data.get_region(Vector2i(rx, rz))
		if reg == null: continue
		var hm: Image = reg.get_height_map()
		var cm: Image = reg.get_control_map()
		if hm == null or cm == null: continue
		var w := hm.get_width()
		var hd := hm.get_data().to_float32_array()
		var cd := cm.get_data().to_int32_array()
		for i in n:
			var k: int = idx[i]
			if k < hd.size():
				hd[k] = hh[i]
				cd[k] = cc[i]
		hm.set_data(w, hm.get_height(), false, hm.get_format(), hd.to_byte_array())
		cm.set_data(w, cm.get_height(), false, cm.get_format(), cd.to_byte_array())
		reg.set_height_map(hm)
		reg.set_control_map(cm)
		reg.calc_height_range()
		n_all += n
	terrain.data.update_maps(Terrain3DRegion.TYPE_MAX, true, false)
	terrain.data.calc_height_range(true)
	print("COAST fix: %d points in %d ms" % [n_all, Time.get_ticks_msec() - t0])

static func _rivers(terrain: Terrain3D) -> void:
	if OS.get_environment("RIVER_OFF") != "": return
	_ctl_patch(terrain, RIVERS, "RFX1", "RIVER fix", true)

## control-map points from a file: "<tag>", then per region [rx, rz, n], n indices, n control words
## heights from a file: "HFX1", then per region [rx, rz, n], n indices, n heights
static func _beds(terrain: Terrain3D) -> void:
	if not FileAccess.file_exists(BEDS): return
	var t0 := Time.get_ticks_msec()
	var f := FileAccess.open(BEDS, FileAccess.READ)
	if f.get_buffer(4).get_string_from_ascii() != "HFX1": return
	var n_all := 0
	while f.get_position() < f.get_length():
		var rx := f.get_32(); var rz := f.get_32()
		if rx > 0x7FFFFFFF: rx -= 0x100000000
		if rz > 0x7FFFFFFF: rz -= 0x100000000
		var n := f.get_32()
		var idx := f.get_buffer(n * 4).to_int32_array()
		var hh := f.get_buffer(n * 4).to_float32_array()
		var r: Terrain3DRegion = terrain.data.get_region(Vector2i(rx, rz))
		if r == null: continue
		var hm: Image = r.get_height_map()
		var hd := hm.get_data().to_float32_array()
		for i in n:
			var k: int = idx[i]
			if k < hd.size(): hd[k] = minf(hd[k], hh[i])
		hm.set_data(hm.get_width(), hm.get_height(), false, hm.get_format(), hd.to_byte_array())
		r.set_height_map(hm)
		r.calc_height_range()
		n_all += n
	terrain.data.update_maps(Terrain3DRegion.TYPE_HEIGHT)
	print("RIVER beds: %d points in %d ms" % [n_all, Time.get_ticks_msec() - t0])

## skip_north: leave the border strip alone (the river fix was worked out before the strip had its own ground)
static func _ctl_patch(terrain: Terrain3D, path: String, tag: String, what: String, skip_north := false) -> void:
	if not FileAccess.file_exists(path): return
	var t0 := Time.get_ticks_msec()
	var f := FileAccess.open(path, FileAccess.READ)
	if f.get_buffer(4).get_string_from_ascii() != tag: return
	var n_all := 0
	while f.get_position() < f.get_length():
		var rx := f.get_32(); var rz := f.get_32(); var n := f.get_32()
		if rx >= 0x80000000: rx -= 0x100000000
		if rz >= 0x80000000: rz -= 0x100000000
		var idx := f.get_buffer(n * 4).to_int32_array()
		var cc := f.get_buffer(n * 4).to_int32_array()
		var reg: Terrain3DRegion = terrain.data.get_region(Vector2i(rx, rz))
		if reg == null: continue
		var cm: Image = reg.get_control_map()
		if cm == null: continue
		var cd := cm.get_data().to_int32_array()
		var row_n := -1          # rows of this region north of the old map edge (z = -16960)
		if skip_north: row_n = clampi(int((-16960.0 - rz * 5120.0) / 5.0), 0, 1024)
		for i in n:
			var k: int = idx[i]
			if k < row_n * 1024: continue
			if k < cd.size(): cd[k] = cc[i]
		cm.set_data(cm.get_width(), cm.get_height(), false, cm.get_format(), cd.to_byte_array())
		reg.set_control_map(cm)
		n_all += n
	print("%s: %d points in %d ms" % [what, n_all, Time.get_ticks_msec() - t0])
