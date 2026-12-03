extends Node
## 0.2.102 test: the island's sea moves, and what floats boats agrees with it. Autoload PT, headless, WORLD=tropic.
func _ready() -> void:
	await get_tree().create_timer(2.0).timeout
	var main = get_tree().current_scene
	while main == null or main.get("water") == null or not Ocean.active():
		await get_tree().create_timer(0.5).timeout
		main = get_tree().current_scene
	var pts := [Vector2(2500, -1500), Vector2(-9000, 500), Vector2(600, -1300), Vector2(-3000, -9800)]
	for p in pts:
		var lo := INF; var hi := -INF
		for i in 40:
			await get_tree().create_timer(0.25).timeout
			var h := Ocean.height(p.x, p.y)
			var w := WaterLevel.at(p.x, p.y)
			lo = minf(lo, h); hi = maxf(hi, h)
			if absf(w - h) > 0.001 and i == 0: print("OT mismatch at ", p, " ocean ", h, " water ", w)
		print("OT at %s: sea %.2f .. %.2f m (ground %.1f)" % [p, lo, hi, main.height_at(p.x, p.y)])
	print("OT_DONE")
	get_tree().quit()
