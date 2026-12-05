extends Node
## test (0.2.116): the taped torch from the craft menu, T switching it, and "Drive" taking the driver's seat
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var main = null
	for i in 600:
		await get_tree().create_timer(0.5).timeout
		main = get_tree().current_scene
		if main and "terrain" in main and main.terrain and main.get("player"): break
	for i in 60: await get_tree().process_frame
	var p = main.player
	var g: Gun = p.give_gun("python")
	p.gun_i = p.guns.find(g)
	p.holstered = false
	p.inv.add(Items.fresh("torch", 1))
	p.inv.add(Items.fresh("tape", 1))
	var cu = main.craft_ui
	cu.open_at("")
	await get_tree().process_frame
	print("TT target: ", p.torch_target(), " can: ", cu._can(Items.RECIPES.gun_torch), " card: ", cu.cards.has("gun_torch"))
	cu._select("gun_torch")
	print("TT detail: ", cu.d_name.text, " | ", cu.d_sub.text)
	cu._make(1)
	print("TT taped: ", g.taped != null, " light on: ", g.light_on(), " torch left: ", p.inv.count("torch"), " tape left: ", p.inv.count("tape"))
	print("TT can again: ", cu._can(Items.RECIPES.gun_torch), " | ", cu.d_sub.text)
	cu.close()
	p._torch_key()
	print("TT after T: ", g.light_on())
	p._torch_key()
	print("TT after T again: ", g.light_on())
	# Drive: stand by the passenger's door of a car and pick Drive
	var car: Car = null
	for c in get_tree().get_nodes_in_group("vehicles"):
		if c is Car and c.driver == null and c.has_seat(1):
			car = c
			break
	if car:
		car.wake()
		p.global_position = car.seat_world(1) + car.global_basis.x * (signf(car.to_local(car.seat_world(1)).x) * 1.2)
		await get_tree().physics_frame
		p._try_get_in(car, true)
		print("TT drive: driver is player: ", car.driver == p, " seat ", p.seat)
	get_tree().quit()
