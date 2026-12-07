extends Node
## test (0.2.130): the survivor screen open, a picture of it: as it opens, after > twice, after Woman, the face view
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var main = null
	for i in 600:
		await get_tree().create_timer(0.5).timeout
		main = get_tree().current_scene
		if main and main.get("char_screen") and main.get("player"): break
	for i in 30: await get_tree().process_frame
	var cs = main.char_screen
	cs.show_screen()
	var steps := [["open", func(): pass], ["next2", func(): cs._step(1); cs._step(1)], ["woman", func(): cs._pick_sex("f")], ["face", func(): cs._set_view(true)]]
	for s in steps:
		s[1].call()
		for i in 40: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/shots/char_%s.png" % s[0])
		print("CHARSHOT ", s[0], " ", cs.ch)
	get_tree().quit()
