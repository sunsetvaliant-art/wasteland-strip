extends SceneTree
## 0.2.84: writes heights into res://terrain's regions: /home/claude/qld/apply/<rx>_<rz>.bin (float32 1024 x 1024, NaN
## = leave alone, from tools/qld_main.py). Saves only the regions it changed; the height range is recalculated.
## run: godot --headless --path . -s res://tools/apply_heights.gd   (APPLY_DIR to read elsewhere)
func _init():
	var dir := OS.get_environment("APPLY_DIR") if OS.get_environment("APPLY_DIR") != "" else "/home/claude/qld/apply"
	var t := Terrain3D.new()
	t.vertex_spacing = 5.0
	t.data_directory = "res://terrain"
	root.add_child(t)
	for i in 5: await process_frame
	var da := DirAccess.open(dir)
	var n := 0
	for fn in da.get_files():
		if not fn.ends_with(".bin") or fn.ends_with("_c.bin"): continue
		var p := fn.trim_suffix(".bin").split("_")
		var loc := Vector2i(int(p[0]), int(p[1]))
		var r: Terrain3DRegion = t.data.get_region(loc)
		if r == null:
			print("AH no region ", loc); continue
		var hm: Image = r.get_height_map()
		var cur := hm.get_data().to_float32_array()
		var nw := FileAccess.get_file_as_bytes(dir + "/" + fn).to_float32_array()
		if nw.size() != cur.size():
			print("AH size mismatch ", loc); continue
		var ch := 0
		for i in cur.size():
			var v := nw[i]
			if is_nan(v): continue
			if absf(v - cur[i]) > 0.001: ch += 1
			cur[i] = v
		hm.set_data(hm.get_width(), hm.get_height(), false, hm.get_format(), cur.to_byte_array())
		r.set_height_map(hm)
		r.calc_height_range()
		# the ground textures, where given (0xFFFFFFFF = leave alone)
		var cpath := dir + "/" + fn.trim_suffix(".bin") + "_c.bin"
		if FileAccess.file_exists(cpath):
			var cm: Image = r.get_control_map()
			var cc := cm.get_data()
			var nc := FileAccess.get_file_as_bytes(cpath)
			var nctl := 0
			for i in range(0, nc.size(), 4):
				var v := nc.decode_u32(i)
				if v == 0xFFFFFFFF: continue
				cc.encode_u32(i, v)
				nctl += 1
			cm.set_data(cm.get_width(), cm.get_height(), false, cm.get_format(), cc)
			r.set_control_map(cm)
			print("AH ", loc, " ground textures ", nctl)
		r.modified = true
		n += 1
		print("AH ", loc, " changed ", ch)
	t.data.update_maps(Terrain3DRegion.TYPE_MAX)
	t.data.save_directory("res://terrain")
	print("AH saved ", n, " regions")
	quit()
