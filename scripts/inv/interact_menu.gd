class_name InteractMenu
extends CanvasLayer
## The look-at menu (like Vein's): point the crosshair at something you can use and a small menu, styled like the
## Windows right-click menu, opens beside the crosshair. Mouse wheel moves the highlight, left click does the
## highlighted option (the first one is highlighted to start with). Right click shuts it on that thing for 5 seconds,
## so you can swing or shoot at it without picking an option by accident. F still does the first option.
##   dead body: Open inventory
##   car:       Drive, Repair, Inventory (boot / tray)
##   window:    Open / Close, Barricade (or Remove boards), Climb through
##   door:      Open / Close, Barricade (or Remove boards)
##   box:       Open,  loose item: Pick up,  boards: Remove boards,  lift: Use
const HIDE_MS := 5000
const FIRE_BLOCK_MS := 250

static var inst: InteractMenu
static var _block_until := 0
static var test_any_mouse := false     # headless tests can't capture the mouse

var main
var root: Control
var target: Node = null
var opts: Array = []          # [{label, act: Callable, ok: bool, why: String}]
var sel := 0
var hidden := {}              # instance id -> time (ms) the menu may show on it again
var shown := false

## Gun and melee ask this before acting on a left click: true just after a click went to the menu
static var hold := false          # 0.2.68: the player's laying out a strap: clicks are for that, not the gun or fists
static func blocking() -> bool:
	return hold or Time.get_ticks_msec() < _block_until

func setup(m) -> void:
	main = m
	inst = self
	layer = 6
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.draw.connect(_draw_menu)
	add_child(root)

func _process(_dt: float) -> void:
	var _pt := Prof.t()
	_process_inner(_dt)
	Prof.add("look-at menu", _pt)

## Hide it now (a menu or tool screen opening over the game, which may pause it and stop this updating)
func clear() -> void:
	target = null
	opts = []
	shown = false
	if root: root.queue_redraw()

func _process_inner(_dt: float) -> void:
	var p = main.player if main else null
	var t: Node = null
	var o: Array = []
	if p and _free(p):
		var r := _pick(p)
		t = r[0]; o = r[1]
	if t != target:
		target = t
		sel = 0
	opts = o
	if sel >= opts.size(): sel = 0
	var hid: bool = t != null and Time.get_ticks_msec() < int(hidden.get(t.get_instance_id(), 0))
	shown = t != null and not opts.is_empty() and not hid
	root.queue_redraw()

func _free(p) -> bool:
	if p.dead or p.vehicle or not p.active or get_tree().paused: return false
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not test_any_mouse: return false
	if BaseBuild.busy or p.carried != null: return false
	return true

func _input(e: InputEvent) -> void:
	if not shown or target == null or not is_instance_valid(target):
		return
	if e.is_action_pressed("weapon_next"):
		sel = (sel + 1) % opts.size()
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("weapon_prev"):
		sel = (sel - 1 + opts.size()) % opts.size()
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("fire"):
		_block_until = Time.get_ticks_msec() + FIRE_BLOCK_MS
		get_viewport().set_input_as_handled()
		run(sel)
	elif e.is_action_pressed("aim"):
		hidden[target.get_instance_id()] = Time.get_ticks_msec() + HIDE_MS
		shown = false
		get_viewport().set_input_as_handled()

## Does option i (F calls it with 0)
func run(i: int) -> void:
	if i < 0 or i >= opts.size(): return
	var o: Dictionary = opts[i]
	if not o.ok:
		if o.why != "" and main.player: main.player._toast(o.why)
		return
	(o.act as Callable).call()

# ---------------------------------------------------------------- what's under the crosshair, and what you can do
func _pick(p) -> Array:
	var cam: Camera3D = p.active_camera()
	if cam == null: return [null, []]
	var from := cam.global_position
	var dir := -cam.global_transform.basis.z
	var reach := 3.4 if p.first_person else 5.8
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * reach, 1 | (1 << 2) | (1 << 3) | (1 << 4), [p.get_rid()])
	var h: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty(): return [null, []]
	var hp: Vector3 = h.position
	var n: Node = h.collider
	for _i in 6:
		if n == null: break
		# a dead body: the ragdoll's bones belong to the Ragdoll node, which knows whose body it is
		if n is Ragdoll:
			var who = (n as Ragdoll).owner_actor
			if is_instance_valid(who) and who.get("dead") and InventoryUI.is_container(who) and hp.distance_to(p.global_position) < 3.0:
				return [who, [_o("Open inventory", _open.bind(who))]]
			return [null, []]
		if n is Car:
			var c := n as Car
			if c.has_meta("net_driven") or c.global_position.distance_to(p.global_position) > 5.0: return [null, []]
			if c.driver != null:
				# someone's driving: the other seats
				var oo := []
				if c.has_seat(1) and c.passenger == null: oo.append(_o("Ride in the passenger's seat", func(): p._ride_in(c, 1)))
				if c.has_seat(2) and c.gunner == null: oo.append(_o("Get on the gun", func(): p._ride_in(c, 2)))
				return [c if not oo.is_empty() else null, oo]
			var o := [_o("Drive", func(): p._try_get_in(c, true))]
			if c.has_seat(1): o.append(_o("Ride in the passenger's seat", func(): p._ride_in(c, 1)))
			if c.has_seat(2): o.append(_o("Get on the gun", func(): p._ride_in(c, 2)))
			o.append(_o("Repair", _repair.bind(c)))
			# 0.2.85: the tow bar (needed to tow a trailer), off and on at the back
			if (c.to_local(hp)).z < 0.0:
				if BoatTrailer.has_towbar(c):
					o.append(_o("Take the tow bar off", func():
						BoatTrailer.remove_towbar(c)
						if not Settings.creative(): p.inv.add(Items.fresh("towbar", 1))
						p._toast("Tow bar's off."), p.inv.count("wrench") > 0 or Settings.creative(), "You need a shifter"))
				else:
					o.append(_o("Fit the tow bar", func():
						if not Settings.creative(): p.inv.take("towbar", 1)
						BoatTrailer.fit_towbar(c)
						p._toast("Tow bar and ball on."), (p.inv.count("towbar") > 0 and p.inv.count("wrench") > 0) or Settings.creative(), "You need a tow bar and a shifter"))
			# 0.2.90: the mounted gun in the tub or on the tray, and the other seats
			if (c.to_local(hp)).z < 0.0 and c.can_mount():
				if c.design.get("gun_mount", false):
					o.append(_o("Take the gun mount off", func():
						c.fit_mount(false)
						if not Settings.creative(): p.inv.add(Items.fresh("gun_mount", 1))
						p._toast("Gun's off."), p.inv.count("wrench") > 0 or Settings.creative(), "You need a shifter"))
				else:
					o.append(_o("Fit the gun mount", func():
						if not Settings.creative(): p.inv.take("gun_mount", 1)
						c.fit_mount(true)
						p._toast("Gun's bolted down. F at the back gets you on it; R feeds it 7.62 rounds."), (p.inv.count("gun_mount") > 0 and p.inv.count("wrench") > 0) or Settings.creative(), "You need a gun mount and a shifter"))
			if InventoryUI.is_container(c): o.append(_o("Inventory", _open.bind(c)))
			# 0.2.55: bonnet, tray sides, toolbox and canopy doors
			if c.bonnet_pivot != null and c.bonnet_pivot.visible:
				o.append(_o("Close the bonnet" if c.bonnet_want > 0.5 else "Open the bonnet", c.toggle_bonnet))
			# 0.2.66: body and tub off and on with a spanner, in place: lift them with the forklift or a hoist
			var spanner: bool = p.inv.count("wrench") > 0 or Settings.creative()
			var each := 0.5 if Settings.creative() else 2.5
			var cut := BodyCut.of(str(c.def.glb))
			if not c.design.get("no_cab", false):
				if cut.has("tub") and str(c.design.get("tub", "stock")) in ["stock", "swap"]:
					o.append(_o("Unbolt the tub", func(): c.start_job("Undoing the tub bolts", 4, each, p, func():
						c.unbolt_tub()
						p._toast("Tub's loose: lift it off.")), spanner, "You need a shifter"))
				elif cut.has("tub") and c.loose_tub_seated():
					o.append(_o("Bolt the tub on", func(): c.start_job("Doing up the tub bolts", 4, each, p, func():
						p._toast("Tub's on." if c.bolt_tub() else "It moved: sit it back on square.")), spanner, "You need a shifter"))
				o.append(_o("Unbolt the body", func(): c.start_job("Undoing the body mounts", 6, each, p, func():
					c.unbolt_body()
					p._toast("Body's loose on its mounts: lift it off.")), spanner, "You need a shifter"))
			elif c.loose_body_seated():
				o.append(_o("Bolt the body on", func(): c.start_job("Doing up the body mounts", 6, each, p, func():
					p._toast("Body's on." if c.bolt_body() else "It moved: sit it back on square.")), spanner, "You need a shifter"))
			# 0.2.68: the engine out the top as a lump (a chain or a strap pulls it), or a loose one bolted back in
			if str(c.design.get("kit", {}).get("block", "")) != "":
				var why_e: String = c.engine_out_ok()
				o.append(_o("Unbolt the engine", func(): c.start_job("Undoing the engine mounts", 4, each, p, func():
					c.unbolt_engine()
					p._toast("Engine's loose on its mounts: chain it or strap it out.")), spanner and why_e == "", why_e if why_e != "" else "You need a shifter"))
			else:
				for le in get_tree().get_nodes_in_group("loose_engines"):
					if (le as Node3D).global_position.distance_to(c.global_position) < 4.0:
						o.append(_o("Bolt the engine in", func(): c.start_job("Doing up the engine mounts", 4, each, p, func():
							p._toast("Engine's in." if c.bolt_engine(le) else "Lower it into the bay first.")), spanner, "You need a shifter"))
						break
			for st in get_tree().get_nodes_in_group("straps"):
				if (st as Strap).touches(c):
					var st3: Strap = st
					o.append(_o("Take the %s off" % str(Strap.KINDS[st3.kind].name).to_lower(), func():
						p.inv.add(Items.fresh(st3.kind, 1))
						st3.queue_free()
						p._toast("Strap's off.")))
			if not c.tray.is_empty():
				if not (c.tray.sides as Array).is_empty():
					o.append(_o("Raise the tray sides" if c.sides_down else "Drop the tray sides", func(): c.sides_down = not c.sides_down))
				if not (c.tray.doors as Array).is_empty():
					o.append(_o("Close the doors" if c.doors_open else "Open the doors", func(): c.doors_open = not c.doors_open))
			return [c, o]
		# 0.2.68: straps on whatever you're looking at come off (and back to you)
		var strap_opts := []
		for st in get_tree().get_nodes_in_group("straps"):
			if (st as Strap).touches(n):
				var st2: Strap = st
				strap_opts.append(_o("Take the %s off" % str(Strap.KINDS[st2.kind].name).to_lower(), func():
					p.inv.add(Items.fresh(st2.kind, 1))
					st2.queue_free()
					p._toast("Strap's off.")))
		if n is LooseLump:
			var ol := strap_opts.duplicate()
			var each_e := 0.5 if Settings.creative() else 2.5
			var spanner_e: bool = p.inv.count("wrench") > 0 or Settings.creative()
			for cc in get_tree().get_nodes_in_group("vehicles"):
				if cc is Car and (cc as Car).global_position.distance_to(n.global_position) < 4.0 and str((cc as Car).design.get("kit", {}).get("block", "")) == "":
					var car_e := cc as Car
					ol.append(_o("Bolt the engine in", func(): car_e.start_job("Doing up the engine mounts", 4, each_e, p, func():
						p._toast("Engine's in." if car_e.bolt_engine(n) else "Lower it into the bay first.")), spanner_e, "You need a shifter"))
					break
			for hh in get_tree().get_nodes_in_group("hoists"):
				var ho0 := hh as Hoist
				if ho0.load_rb == n or (ho0.load_rb == null and ho0.candidate() == n):
					for m in ho0.menu(p): ol.append(_o(m[0], m[1], m[2], m[3]))
			if not ol.is_empty(): return [n, ol]
		# 0.2.66: the gantry, or something loose under one: hook the chain on or off
		if n is Hoist:
			var oh := []
			for m in (n as Hoist).menu(p): oh.append(_o(m[0], m[1], m[2], m[3]))
			return [n, oh]
		if n is RigidBody3D and not (n is Car):
			for hh in get_tree().get_nodes_in_group("hoists"):
				var ho := hh as Hoist
				if ho.load_rb == n or (ho.load_rb == null and ho.candidate() == n):
					var oh2 := []
					for m in ho.menu(p): oh2.append(_o(m[0], m[1], m[2], m[3]))
					# a body still sat on its mounts can be bolted down as well
					if n.has_meta("body_of") or n.has_meta("tub_of"): oh2.append_array(_bolt_opts(p, n))
					return [n, oh2]
		if not strap_opts.is_empty() and n is RigidBody3D and not n.is_in_group("pickups"):
			return [n, strap_opts]
		# 0.2.66: a loose body or tub sat on a chassis's mounts: bolt it down from here too
		if n is RigidBody3D and (n.has_meta("body_of") or n.has_meta("tub_of")):
			var each2 := 0.5 if Settings.creative() else 2.5
			var spanner2: bool = p.inv.count("wrench") > 0 or Settings.creative()
			for cc in get_tree().get_nodes_in_group("vehicles"):
				if not (cc is Car) or (cc as Car).global_position.distance_to(n.global_position) > 6.0: continue
				var car2 := cc as Car
				if n.has_meta("body_of") and car2.design.get("no_cab", false) and car2.seated(n, 0.25, 0.15):
					return [n, [_o("Bolt the body on", func(): car2.start_job("Doing up the body mounts", 6, each2, p, func():
						p._toast("Body's on." if car2.bolt_body() else "It moved: sit it back on square.")), spanner2, "You need a shifter")]]
				if n.has_meta("tub_of") and car2.seated(n, 0.3, 0.12) and not car2.design.get("no_cab", false):
					return [n, [_o("Bolt the tub on", func(): car2.start_job("Doing up the tub bolts", 4, each2, p, func():
						p._toast("Tub's on." if car2.bolt_tub() else "It moved: sit it back on square.")), spanner2, "You need a shifter")]]
			if n.has_meta("body_of"): return [null, []]
		if n is RigidBody3D and (n.has_meta("tub_of") or n.has_meta("bonnet_of")):
			var what := "tub" if n.has_meta("tub_of") else "bonnet"
			return [n, [_o("Break the %s down for scrap" % what, func():
				var got := 8 if what == "tub" else 3
				var it := Items.fresh("scrap", got)
				if p.inv.add(it) > 0 and main.inv_ui: main.inv_ui._drop_world([it])
				n.queue_free(), p.inv.count("wrench") > 0 or Settings.creative(), "You need a shifter")]]
		if hp.distance_to(p.global_position + Vector3(0, 1.0, 0)) > 2.8:
			return [null, []]
		if n is BasePiece and n.is_in_group("stations"):
			var o := []
			for m in (n as BasePiece).menu(p): o.append(_o(m[0], m[1], m[2], m[3]))
			return [n, o]
		if n is Terrain3D:
			# crouched and looking at the ground: forage; at the water's edge: fill a bottle
			var o := []
			if p.crouching: o.append(_o("Forage for rocks and sticks", _forage.bind(p, hp)))
			if hp.y < 0.6 and hp.distance_to(p.global_position) < 3.0:
				o.append(_o("Fill a bottle", _fill.bind(p), p.inv.count("bottle") > 0, "You need an empty bottle"))
			if o.is_empty(): return [null, []]
			return [_ground, o]
		if n is BuildWindow or n is BuildDoor:
			var is_open: bool = (n.get("open") == true) if n is BuildDoor else (str(n.get("state")) == "open")
			if n is BuildWindow and (n as BuildWindow).fixed: is_open = false
			var o := []
			if not (n is BuildWindow and ((n as BuildWindow).fixed or str(n.get("state")) == "broken")):
				o.append(_o(("Close" if is_open else "Open"), _toggle.bind(p, n)))
			if n.get("boards") == null:
				var ok: bool = p._can_board(n)
				o.append(_o("Barricade", _board.bind(p, n), ok, "To board it up: a hammer, a box of nails and %d planks" % p._planks_for(n)))
			else:
				var b = n.get("boards")
				o.append(_o("Remove boards", _use.bind(p, b), p.inv.count("hammer") > 0, "You need a hammer to prise the planks off"))
			if n is BuildWindow and (n as BuildWindow).passable():
				o.append(_o("Climb through", func(): (n as BuildWindow).climb(p)))
			return [n, o]
		if n is Boards:
			return [n, [_o("Remove boards", _use.bind(p, n), p.inv.count("hammer") > 0, "You need a hammer to prise the planks off")]]
		# 0.2.85: boats and their trailers
		if n is Boat:
			var bt := n as Boat
			if bt.driver != null: return [null, []]
			return [n, [_o("Take the helm", func(): p._try_get_in(bt, true))]]
		if n is BoatTrailer:
			var tr := n as BoatTrailer
			var o := []
			var near_front: bool = hp.distance_to(tr.coupling_global()) < 1.6
			var near_winch: bool = hp.distance_to(tr.winch_global()) < 1.4
			if tr.car != null:
				o.append(_o("Unhitch from the car", func(): tr.unhitch(); p._toast("Unhitched. The jockey wheel's down.")))
			else:
				var c2: Car = tr.ball_near(1.2)
				o.append(_o("Hitch to the car", func():
					if tr.hitch(tr.ball_near(1.2)): p._toast("Hitched: the coupling's on the ball."),
					c2 != null, "Back a car with a tow ball up to the coupling (within a metre)"))
			if tr.boat != null:
				o.append(_o("Unclip the winch strap", func(): tr.unclip(); p._toast("Winch strap off the bow eye.")))
			else:
				var b2: Boat = tr.boat_near(3.0)
				o.append(_o("Clip the winch strap on the bow", func():
					tr.clip(tr.boat_near(3.0)); p._toast("Clipped on: winding it up to the post."),
					b2 != null, "Get the boat's bow up to the winch first (within 3 m)"))
			return [n, o]
		if n is BuildLift:
			return [n, [_o("Use the lift", func(): (n as BuildLift).use(p))]]
		if n is BuildRoller:
			return [n, [_o("Open / close", func(): n.toggle())]]
		if InventoryUI.is_container(n):
			var nm := "box"
			if n.has_meta("forge"): nm = str(n.get_meta("forge").get("name", "box")).replace(" (old scan)", "")
			elif n.has_meta("container_name"): nm = n.get_meta("container_name")
			return [n, [_o("Open " + nm.to_lower(), _open.bind(n))]]
		if n.is_in_group("pickups") and n.has_meta("items"):
			var st0: Array = n.get_meta("items", [])
			if not st0.is_empty() and Items.def(str(st0[0].id)).get("big", false):
				var heavy: bool = (n as RigidBody3D).mass > Items.CARRY_MAX_KG
				return [n, [_o(WorldItem.label(n), func(): pass, false,
					"Too big to pocket: %s" % ("chain it up (gantry) or strap it onto something" if heavy else "carry it (middle mouse) and set it on a vehicle"))]]
			return [n, [_o("Pick up " + WorldItem.label(n), _use.bind(p, n))]]
		n = n.get_parent()
	return [null, []]

## Bolt-on options for a loose body or tub sat square on a chassis close by
func _bolt_opts(p, n: Node3D) -> Array:
	var each2 := 0.5 if Settings.creative() else 2.5
	var spanner2: bool = p.inv.count("wrench") > 0 or Settings.creative()
	for cc in get_tree().get_nodes_in_group("vehicles"):
		if not (cc is Car) or (cc as Car).global_position.distance_to(n.global_position) > 6.0: continue
		var car2 := cc as Car
		if n.has_meta("body_of") and car2.design.get("no_cab", false) and car2.seated(n, 0.25, 0.15):
			return [_o("Bolt the body on", func(): car2.start_job("Doing up the body mounts", 6, each2, p, func():
				p._toast("Body's on." if car2.bolt_body() else "It moved: sit it back on square.")), spanner2, "You need a shifter")]
		if n.has_meta("tub_of") and car2.seated(n, 0.3, 0.12) and not car2.design.get("no_cab", false):
			return [_o("Bolt the tub on", func(): car2.start_job("Doing up the tub bolts", 4, each2, p, func():
				p._toast("Tub's on." if car2.bolt_tub() else "It moved: sit it back on square.")), spanner2, "You need a shifter")]
	return []

var _ground := Node.new()        # stands in for "the ground" as a menu target
var _foraged := {}               # Vector2i (8 m) -> when it was last picked over (ms)

func _forage(p, at: Vector3) -> void:
	var k := Vector2i(floori(at.x / 8.0), floori(at.z / 8.0))
	if Time.get_ticks_msec() < int(_foraged.get(k, 0)):
		p._toast("Nothing more here. Try somewhere else")
		return
	_foraged[k] = Time.get_ticks_msec() + 600000
	var got := []
	if randf() < 0.7: got.append(Items.fresh("rock", randi_range(1, 2)))
	if randf() < 0.6: got.append(Items.fresh("stick", randi_range(1, 3)))
	if got.is_empty():
		p._toast("Nothing useful")
		return
	var names := []
	for g in got:
		p.inv.add(g)
		names.append("%d %s" % [int(g.n), Items.def(g.id).name.to_lower()])
	p._toast("Found " + ", ".join(names))

func _fill(p) -> void:
	p.inv.take("bottle", 1)
	p.inv.add(Items.fresh("water_dirty", 1))
	p._toast("Filled a bottle. Boil it on a fire before you drink it")

func _open(n: Node) -> void:
	var ui = main.get("inv_ui")
	if ui: ui.show_with(n)

func _repair(c: Car) -> void:
	if main.get("car_care"): main.car_care.show_for(c)

func _board(p, n: Node) -> void:
	p.interact_target = n
	p._board_up()

## the player's own F action on n (pick up, prise boards off)
func _use(p, n: Node) -> void:
	p.interact_target = n
	p._interact()

func _toggle(p, n: Node) -> void:
	if n is BuildDoor: (n as BuildDoor).toggle(p.global_position)
	else: n.toggle()

func _o(label: String, act: Callable, ok := true, why := "") -> Dictionary:
	return {"label": label, "act": act, "ok": ok, "why": why}

# ---------------------------------------------------------------- drawing: a Windows-style context menu
const ROW_H := 24.0
const PAD := 3.0
func _draw_menu() -> void:
	if not shown: return
	var font := ThemeDB.fallback_font
	var fs := 14
	var w := 120.0
	for o in opts: w = maxf(w, font.get_string_size(o.label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 46.0)
	var c := root.get_viewport_rect().size * 0.5
	var pos := c + Vector2(26, -6)
	var size := Vector2(w, opts.size() * ROW_H + PAD * 2)
	# shadow, body, border
	root.draw_rect(Rect2(pos + Vector2(3, 3), size), Color(0, 0, 0, 0.25))
	root.draw_rect(Rect2(pos, size), Color(0.95, 0.95, 0.95))
	root.draw_rect(Rect2(pos, size), Color(0.6, 0.6, 0.6), false, 1.0)
	for i in opts.size():
		var o: Dictionary = opts[i]
		var r := Rect2(pos + Vector2(PAD, PAD + i * ROW_H), Vector2(w - PAD * 2, ROW_H))
		var col := Color(0.08, 0.08, 0.08) if o.ok else Color(0.55, 0.55, 0.55)
		if i == sel:
			root.draw_rect(r, Color(0.0, 0.47, 0.84) if o.ok else Color(0.8, 0.85, 0.9))
			if o.ok: col = Color.WHITE
		root.draw_string(font, r.position + Vector2(28, ROW_H * 0.5 + fs * 0.36), o.label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		if i == 0:
			root.draw_string(font, r.position + Vector2(10, ROW_H * 0.5 + fs * 0.36), "›", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	var tip := "wheel: choose · left click: do · right click: hide"
	root.draw_string(font, pos + Vector2(0, size.y + 15), tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.75))
