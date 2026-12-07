extends Node
## test (0.2.135): every melee weapon: can it go in a hand slot, does it pick up as the weapon, what model does it
## show in the hand (meshes, size) and on the ground.  As an autoload.
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var main = null
	for i in 600:
		await get_tree().create_timer(0.5).timeout
		main = get_tree().current_scene
		if main and "terrain" in main and main.terrain and main.get("player"): break
	for i in 60: await get_tree().process_frame
	var p = main.player
	var m: Melee = p.melee
	p.holstered = true
	for id in Melee.WEAPONS.keys():
		if not Melee.is_weapon(id): continue
		var s := Items.fresh(id, 1)
		var ce: bool = p.inv.can_equip(s, "primary")
		p.inv.equip["primary"] = s
		m.slot_weapon = "primary"
		m.weapon = m._pick()
		m._show_weapon()
		await get_tree().process_frame
		var meshes := 0
		var ab := AABB()
		if m.held:
			for mi in m.held.find_children("*", "MeshInstance3D", true, false):
				if (mi as MeshInstance3D).mesh == null: continue
				meshes += 1
				var a: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
				ab = a if ab.size == Vector3.ZERO else ab.merge(a)
		var wi := WorldItem.new() if ClassDB.class_exists("WorldItem") else null
		print("MC %-14s equip=%s picked=%-14s held=%s meshes=%d size=%.2f model=%s exists=%s" % [id, ce, m.weapon, m.held != null, meshes, ab.size.length(), Melee.MODELS.get(id, Items.def(id).get("model", "PROC" if Melee.PROC.has(id) else "-")), ResourceLoader.exists(str(Melee.MODELS.get(id, "x")).split("#")[0])])
	p.inv.equip.erase("primary")
	print("MC DONE")
	get_tree().quit()
