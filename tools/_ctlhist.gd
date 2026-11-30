extends Node
## Debug: the terrain's texture ids on a grid -> /tmp/ctl/base.png, overlay.png (blend in alpha) and a histogram.
## env CTL="x0,z0,x1,z1,step" (default: the whole map at 10 m)
func _ready() -> void:
	await get_tree().create_timer(10.0).timeout
	var main = get_tree().root.get_node_or_null("Main")
	var data: Terrain3DData = main.terrain.data
	var a := OS.get_environment("CTL").split(",") if OS.get_environment("CTL") != "" else PackedStringArray()
	var x0 := -8960.0; var z0 := -19960.0; var x1 := 11520.0; var z1 := 7000.0; var st := 10.0
	if a.size() == 5:
		x0 = float(a[0]); z0 = float(a[1]); x1 = float(a[2]); z1 = float(a[3]); st = float(a[4])
	var nx := int((x1 - x0) / st); var nz := int((z1 - z0) / st)
	var base := Image.create(nx, nz, false, Image.FORMAT_RGBA8)
	var ov := Image.create(nx, nz, false, Image.FORMAT_RGBA8)
	var hist := {}
	for j in nz:
		for i in nx:
			var p := Vector3(x0 + i * st, 0, z0 + j * st)
			var h := data.get_height(p)
			if is_nan(h): continue
			var b := data.get_control_base_id(p)
			var o := data.get_control_overlay_id(p)
			var bl := data.get_control_blend(p)
			var k := "%d/%d/%s" % [b, o, "b" if bl > 0.05 else "-"]
			hist[k] = int(hist.get(k, 0)) + 1
			base.set_pixel(i, j, Color8(b * 8, 0, 0, 255))
			ov.set_pixel(i, j, Color8(o * 8, int(bl * 255.0), 0, 255))
	base.save_png("/tmp/ctl/base.png")
	ov.save_png("/tmp/ctl/overlay.png")
	var ks := hist.keys()
	ks.sort_custom(func(p, q): return hist[p] > hist[q])
	for k in ks.slice(0, 40): print("CTL ", k, " ", hist[k])
	get_tree().quit()
