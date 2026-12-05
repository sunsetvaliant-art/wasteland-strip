class_name FieldGuide
extends CanvasLayer
## 0.2.102: how to stay alive, in the game. The user: "if I went into survival mode I wouldn't be confident in being
## able to survive due to not knowing what does what. I didn't know you could forage for example."
## Two parts:
##  - the Field Guide (J, or Esc > Field guide): a page for each thing you need, what it does and where to find it
##  - hints: the first time something comes up (hungry, thirsty, by a creek, night falling, near a car, a zombie, the
##    first time you crouch on bare ground...) a note slides in saying what you can do about it, once each. Remembered
##    in the settings (hints_seen); Settings > "Show survival hints" turns them off, "Reset hints" brings them back.

const PAGES := [
	["Staying alive", """[b]Three things run out:[/b] food, water and stamina (the bars at the bottom left).
• [b]Water[/b] lasts about 25 minutes, [b]food[/b] about 40. When either runs out you lose health until you fix it.
• [b]Stamina[/b] is what you run, swing and dodge on. It comes back when you stop, slower when you're hungry or thirsty.
• [b]Health[/b]: [b]B[/b] puts a bandage on. A medkit heals more. Bandages are made from 2 cloth ([b]N[/b], make).

[b]Your first ten minutes[/b]
1. Search the nearest houses ([b]F[/b] on cupboards, fridges, sheds): water bottles, tins, cloth, tools.
2. Pick up an empty bottle and a lighter if you see them.
3. Find a knife, a machete or a hatchet: for hunting, chopping and fighting.
4. Get away from the main roads before dark: bandits drive them and zombies wander the towns."""],
	["Water", """• [b]Bottled water[/b] is in houses, shops, caravans, air drops. Drink from the inventory ([b]I[/b], right-click).
• [b]Creeks and rivers[/b]: stand at the water's edge with an [b]empty bottle[/b], look at the water and press [b]F[/b]: "Fill a bottle". That's dirty water.
• [b]Boil it[/b] before you drink it: at a lit campfire, [b]N[/b] (make) > Boil water. Boiled, it's safe.
• On Kinsale Island every valley has a creek: follow any gully downhill and you'll find one."""],
	["Food", """• [b]Tins, long-life food, soft drinks[/b]: kitchens, shops, caravans, the back of the servo.
• [b]Hunting[/b]: shoot a kangaroo, a pig or a deer, then stand over it with a knife, machete or axe and press [b]F[/b] to butcher it. Raw meat makes you sick: cook it.
• [b]Cooking[/b]: at a lit campfire, [b]N[/b] > Cook meat. Stew (2 vegies, a tin, water) fills you best.
• [b]Growing food[/b]: build a vegie garden ([b]M[/b]), plant seeds (hardware shops, sheds, caravans), come back when it's grown and harvest it. You get seeds back."""],
	["Foraging", """• [b]Crouch[/b] ([b]Ctrl[/b]), look at the bare ground and press [b]F[/b]: [b]Forage for rocks and sticks[/b]. Each patch can be picked over once every ten minutes; walk a bit and try again.
• [b]Sticks[/b] make firewood (4 sticks = 1 bundle) and tool handles; [b]rocks[/b] make a fire ring and flint.
• [b]Chop trees[/b] with a hatchet or machete (swing at the trunk) for wood.
• [b]Wrecks[/b] on the roadside: scrap, wire, batteries, oil. Break a car's tub or bonnet down for scrap with a shifter."""],
	["Fire", """• You need a [b]fire ring[/b]: [b]M[/b] (build) > Campfire, 6 rocks (forage them, or break bricks with a hammer).
• To light it: [b]2 firewood[/b] and a [b]lighter[/b] or [b]flint[/b] (rock + scrap, [b]N[/b]). Look at it, [b]F[/b] > Light fire.
• A lit fire cooks meat, boils water and makes stew. It burns down: feed it more wood.
• At night the light is seen a long way off."""],
	["Making things", """[b]N[/b] opens the workshop: a tab for each place things get made, lit when you're standing at one. Tools are needed but not used up.
• [b]Anywhere[/b]: bandages, first aid kits, rope, flint and steel, firewood, lashed planks, a small pack, petrol bombs
• [b]Campfire[/b]: cooked meat, boiled water, stew
• [b]Carpenter's bench[/b]: sawn planks (a hacksaw), the axe, cricket bats (a knife), kindling (an axe)
• [b]Mechanic's workstation[/b]: nails and tin (a hammer), wire (pliers), torches, and with a gas torch: spanners, tyre irons, crowbars, machetes, sledgehammers, a tow bar
• [b]Gunsmith's bench[/b]: gunpowder, and every calibre reloaded from powder and spent cases
• [b]Farmer's potting bench[/b]: seeds from vegies (a knife), preserves, dried rations, sacking"""],
	["Building a base", """[b]M[/b] opens building: walls, doorways, windows, floors, stairs, and the stations:
• [b]Carpenter's bench[/b] (4 planks, nails, 2 scrap) · [b]Mechanic's workstation[/b] (8 scrap, 2 planks, 2 nails)
• [b]Gunsmith's bench[/b] (4 planks, 4 scrap, nails) · [b]Farmer's potting bench[/b] (5 planks, nails)
• [b]Campfire[/b] (6 rocks): cooking and boiling.
• [b]Vegie garden[/b] (3 planks, nails): grow your own food.
• [b]Storage crate[/b] (4 planks, nails): keep what you can't carry.
• [b]Barricade[/b] a house's doors and windows: a hammer, nails and planks ([b]F[/b] on the door or window).
Pick high ground near a creek: water close, a view of who's coming."""],
	["Danger", """• [b]Zombies[/b] come to noise: gunshots carry a long way, a car engine too. Fight hand to hand when you can ([b]H[/b] puts the gun away, [b]LMB[/b] swings, [b]Q[/b] kicks, [b]Alt[/b] dodges). Brutes hit hard: keep moving.
• [b]Where you swing is where it lands[/b]: put the crosshair on the part you want. Heads go if you hit the head; a blow to the legs takes them off their feet; an arm swings them round, and keep at one arm and it comes off. Heavy weapons stagger them sooner.
• [b]Scavs[/b] hold up in houses, pubs and shops they've taken over: windows boarded, sandbags and razor wire across the front, a wreck across the drive, a lookout out the back. A column of smoke by day, a glow at night. They shoot on sight. Their outposts have loot; the way in is round the back.
• [b]Bandits[/b] drive the main roads in a convoy. Hear an engine? Get off the road and into the trees.
• [b]Storms[/b]: lightning, rivers rising. Don't camp in the creek bed.
• Long grass and scrub hide you; open paddocks and beaches don't."""],
	["Vehicles and boats", """• [b]F[/b] gets in. Cars need [b]fuel[/b] (jerry cans: servos, sheds, wreckers) and a working engine.
• [b]K[/b] under the bonnet: see what's broken, swap parts (car parts stores, wreckers, mechanics' shelves).
• A battery, a fan belt, spark plugs: the usual reasons it won't start.
• Boats are on trailers and at the ramps; [b]F[/b] at the stern to launch. On the island the west side's water is sheltered and calm; the east coast's surf is big."""],
	["Kinsale Island", """A high island in the tropics: rainforest from the peaks to the sand.
• [b]Port Kinsale[/b] (south-west): the biggest town, the estuary, the cane farms and mangroves.
• [b]Cassowary Creek[/b] (the middle): a hill village in the saddle, roads down both sides of the range.
• [b]Rainbow Beach[/b] (south-east): the surf town. Long beaches up the east coast between rocky points.
• [b]Turtle Bay[/b] (north): a fishing village on the bay, the reef out past it.
• [b]Mt Kinsale[/b]: a track climbs from Cassowary Creek to the tops: the view takes in the whole island.
• The main road goes right round; tracks run out to the points.
• [b]Air drops[/b] come down about once a day: follow the red smoke. Others will be heading for it too."""],
	["Keys", """[b]Moving[/b]: WASD, Shift sprint, Ctrl crouch, Space jump, Alt dodge, V camera
[b]Using[/b]: F use / open / pick up, MMB carry, I inventory, N make, M build, B bandage, T torch, X throw, Z Forge (creative)
[b]Fighting[/b]: LMB fire / swing, RMB aim, R reload, H gun away, Q kick
[b]Driving[/b]: W gas (Shift+W floors it), S brake, Space handbrake, Q/E gears, L lights, V cab view, [ ] seat height, K under the bonnet
[b]The rest[/b]: J this guide, Esc menu (the map's in the Forge in creative), F9 send a bug report, F3 frame-rate, F6 the swing view (draws each swing and names the part it hit)"""],
]

## the first-time hints: id -> text
const HINTS := {
	"start": "Survival: food, water and stamina run down. Search houses for water and tins. Press J any time for the Field Guide.",
	"hungry": "Getting hungry. Tins and long-life food are in kitchens and shops. Hunt an animal and butcher it (F with a blade), then cook it on a fire.",
	"thirsty": "Getting thirsty. Bottled water's in houses. Or fill an empty bottle at a creek (F at the water's edge) and boil it on a fire.",
	"creek": "Fresh water: with an empty bottle, look at the water's edge and press F to fill it. Boil it before you drink it.",
	"crouch": "Crouched on open ground: press F looking at the ground to forage for rocks and sticks (firewood, a fire ring, tools).",
	"night": "Night's coming. T switches your torch on. Zombies see a light; a fire's seen a long way off.",
	"car": "A car. F to get in. No go? K under the bonnet shows what's wrong. Fuel comes in jerry cans.",
	"zombie": "Zombie. They follow noise: a shot brings more. H puts your gun away; LMB swings, Q kicks, Alt dodges.",
	"low_stamina": "Out of breath: stamina comes back when you stop. It's slow when you're hungry or thirsty.",
	"hurt": "You're hurt. B puts on a bandage (make them from 2 cloth with N).",
	"forest": "The rainforest: thick enough to lose a pursuer in. Vines, fan palms, figs: and creeks in every gully.",
	"beach": "The beach. The east coast's surf comes in big on the sets. The reef is off the north coast.",
	"camp": "Smoke on the skyline: a scav camp. They shoot first. Their stash is worth it if you can clear them.",
}

static var inst: FieldGuide
var main
var panel: PanelContainer
var text: RichTextLabel
var list: VBoxContainer
var hint_box: PanelContainer
var hint_lbl: RichTextLabel
var _hint_t := 0.0
var _queue: Array = []
var _check_t := 2.0
var _t := 0.0

func setup(m) -> void:
	inst = self
	main = m
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	if not InputMap.has_action("guide"):
		InputMap.add_action("guide")
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_J
		InputMap.action_add_event("guide", ev)
	_build_panel()
	_build_hint()

func _build_panel() -> void:
	panel = PanelContainer.new()
	panel.visible = false
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(980, 620)
	panel.position = Vector2(-490, -310)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.1, 0.08, 0.95)
	sb.border_color = Color(0.55, 0.5, 0.32)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 14)
	panel.add_child(hb)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(230, 0)
	hb.add_child(left)
	var title := Label.new()
	title.text = "FIELD GUIDE"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(0.9, 0.82, 0.55))
	left.add_child(title)
	list = VBoxContainer.new()
	left.add_child(list)
	for i in PAGES.size():
		var b := Button.new()
		b.text = PAGES[i][0]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(220, 36)
		b.pressed.connect(_page.bind(i))
		list.add_child(b)
	var close := Button.new()
	close.text = "Close  (J / Esc)"
	close.custom_minimum_size = Vector2(220, 40)
	close.pressed.connect(func(): show_guide(false))
	left.add_child(close)
	text = RichTextLabel.new()
	text.bbcode_enabled = true
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text.add_theme_font_size_override("normal_font_size", 18)
	text.add_theme_font_size_override("bold_font_size", 18)
	hb.add_child(text)
	add_child(panel)
	_page(0)

func _page(i: int) -> void:
	text.text = "[font_size=26][color=#e6d28c]%s[/color][/font_size]\n\n%s" % [PAGES[i][0], PAGES[i][1]]

func _build_hint() -> void:
	hint_box = PanelContainer.new()
	hint_box.visible = false
	hint_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	hint_box.custom_minimum_size = Vector2(620, 0)
	hint_box.position = Vector2(-310, 70)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.08, 0.06, 0.82)
	sb.border_color = Color(0.85, 0.72, 0.35, 0.9)
	sb.border_width_left = 4
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(12)
	hint_box.add_theme_stylebox_override("panel", sb)
	hint_lbl = RichTextLabel.new()
	hint_lbl.bbcode_enabled = true
	hint_lbl.fit_content = true
	hint_lbl.scroll_active = false
	hint_lbl.add_theme_font_size_override("normal_font_size", 17)
	hint_box.add_child(hint_lbl)
	add_child(hint_box)

func show_guide(on := true) -> void:
	panel.visible = on
	if on:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_tree().paused = true
	else:
		get_tree().paused = main.pause_menu.open if main.pause_menu and main.pause_menu.get("open") != null else false
		if not get_tree().paused: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("guide"):
		show_guide(not panel.visible)
		get_viewport().set_input_as_handled()
	elif panel.visible and e is InputEventKey and (e as InputEventKey).pressed and (e as InputEventKey).keycode == KEY_ESCAPE:
		show_guide(false)
		get_viewport().set_input_as_handled()

## a hint, the first time only
func hint(id: String) -> void:
	if Settings.v.get("hints", true) == false or OS.get_environment("WASTELAND_AUTOPLAY") != "": return
	var seen: Array = Settings.v.get("hints_seen", [])
	if id in seen or id in _queue or not HINTS.has(id): return
	_queue.append(id)

func _process(dt: float) -> void:
	_t += dt
	if _hint_t > 0.0:
		_hint_t -= dt
		hint_box.modulate.a = clampf(minf(_hint_t, 11.0 - _hint_t) * 2.0, 0.0, 1.0)
		if _hint_t <= 0.0: hint_box.visible = false
	elif not _queue.is_empty() and not get_tree().paused:
		var id: String = _queue.pop_front()
		var seen: Array = Settings.v.get("hints_seen", []).duplicate()
		seen.append(id)
		Settings.v["hints_seen"] = seen          # (not set_value: that re-applies every setting)
		Settings.save()
		hint_lbl.text = "[color=#e6d28c]TIP[/color]   %s   [color=#9a9a8a](J: Field Guide)[/color]" % HINTS[id]
		hint_box.visible = true
		_hint_t = 11.0
	_check_t -= dt
	if _check_t > 0.0 or get_tree().paused: return
	_check_t = 1.0
	_watch()

## what's going on round you that's worth a hint
func _watch() -> void:
	var p = main.player
	if p == null or p.dead: return
	if not Settings.creative() and _t > 4.0: hint("start")
	var m = p.melee
	if m:
		if m.hunger < 60.0: hint("hungry")
		if m.thirst < 55.0: hint("thirsty")
		if m.stamina < 15.0: hint("low_stamina")
	if float(p.hp) < 60.0: hint("hurt")
	if main.sky and float(main.sky.tod) > 17.4 and float(main.sky.tod) < 18.5: hint("night")
	var me: Vector3 = p.global_position
	if p.crouching and p.vehicle == null and main.height_at(me.x, me.z) > 1.0: hint("crouch")
	if main.water and p.vehicle == null:
		var w := WaterLevel.at(me.x + 3.0, me.z)
		if w > -INF and w > 0.5 and absf(w - me.y) < 3.0: hint("creek")
	if p.vehicle == null:
		for v in get_tree().get_nodes_in_group("vehicles"):
			if (v as Node3D).global_position.distance_to(me) < 7.0: hint("car"); break
	for n in get_tree().get_nodes_in_group("npcs"):
		if is_instance_valid(n) and not n.dead and str(n.kind) == "zombie" and (n as Node3D).global_position.distance_to(me) < 35.0:
			hint("zombie"); break
	if main.veg and WorldDef.tropic():
		var c: Color = main.veg.sample(me.x, me.z)
		if c.r > 0.7: hint("forest")
		if c.g > 0.6: hint("beach")
	if main.camps and not main.camps.sites.is_empty():
		for s in main.camps.sites:
			if (s.pos as Vector3).distance_to(me) < 600.0: hint("camp"); break
