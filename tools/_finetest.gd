extends Node
## FineGround check (autoload, WORLD=magnetic FINE_FORCE=1): chunks built, Terrain3D squares off, rays hit the fine ground
func _ready() -> void:
	await get_tree().create_timer(1.0).timeout
	var main = get_tree().current_scene
	while main == null or not ("fine_ground" in main) or main.fine_ground == null or main.player == null:
		await get_tree().create_timer(0.5).timeout
		main = get_tree().current_scene
	var fg: FineGround = main.fine_ground
	for i in 40: await get_tree().physics_frame
	var body: RID = main.terrain.collision.get_rid()
	var off: int = fg._off_shapes.size()
	print("FINETEST chunks %d, terrain shapes %d (%d off), player at %s" % [fg._chunks.size(), PhysicsServer3D.body_get_shape_count(body), off, main.player.global_position])
	var p: Vector3 = main.player.global_position
	var worst := 0.0
	var n := 0
	for k in 60:
		var x := p.x + randf_range(-100, 100); var z := p.z + randf_range(-100, 100)
		var hf := fg.height_at(x, z)
		var hc: float = main.terrain.data.get_height(Vector3(x, 0, z))
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, 400, z), Vector3(x, -50, z))
		q.collision_mask = main.terrain.collision_layer
		var hit: Dictionary = main.get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty(): print("FINETEST no hit at %d %d" % [x, z]); continue
		n += 1
		worst = maxf(worst, absf(hit.position.y - hf))
		if k < 6: print("FINETEST %d %d fine %.2f coarse %.2f ray %.2f (%s)" % [x, z, hf, hc, hit.position.y, hit.collider])
	print("FINETEST %d rays, worst fine-vs-ray %.3f m" % [n, worst])
	get_tree().quit()
