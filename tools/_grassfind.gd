extends Node
## (0.2.138) prints open lawn / rough grass spots round the spawn: a 16 m square that's nearly all grass and nothing
## standing on it (a ray down from 40 m hits the ground first)
func _ready() -> void:
	var main = null
	for i in 600:
		await get_tree().create_timer(0.5).timeout
		main = get_tree().current_scene
		if main and "terrain" in main and main.terrain and main.get("player"): break
	await get_tree().create_timer(3.0).timeout
	var t3 = main.terrain.data
	var o := Vector2(main.player.global_position.x, main.player.global_position.z)
	print("GF spawn ", o)
	var space = main.get_world_3d().direct_space_state
	var found := 0
	for r in range(40, 600, 20):
		for k in 32:
			var a := TAU * k / 32.0
			var c := o + Vector2(cos(a), sin(a)) * r
			var good := 0
			for j in 5:
				for i in 5:
					var tv: Vector3 = t3.get_texture_id(Vector3(c.x - 8 + i * 4, 0, c.y - 8 + j * 4))
					if not is_nan(tv.x) and (int(tv.x) == 0 or int(tv.x) == 8) and tv.z < 0.5: good += 1
			if good < 24: continue
			var y: float = t3.get_height(Vector3(c.x, 0, c.y))
			var clear := true
			for q in [Vector2(0, 0), Vector2(6, 0), Vector2(0, -10), Vector2(-6, -18), Vector2(6, -18)]:
				var hit = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(c.x + q.x, y + 40, c.y + q.y), Vector3(c.x + q.x, y - 2, c.y + q.y)))
				if hit and hit.position.y > y + 0.6: clear = false
			if clear:
				print("GF spot %.0f %.0f slot %d" % [c.x, c.y, int(t3.get_texture_id(Vector3(c.x, 0, c.y)).x)])
				found += 1
				if found >= 6:
					get_tree().quit()
					return
	get_tree().quit()
