extends Node3D
## Builds the world: sky and light, the real Tweed terrain (Terrain3D), rivers and sea, then drops you at the
## Riverview pub with a VJ wagon parked out front.

## 0.2.102: where you start (the Riverview pub on the Tweed map; the island's port town there)
var PUB := Vector3(4.4, 0, 3.3)
## 0.2.74: slot 2 is still the ground under the cane, but now it's mud with the trash lying on it (cane_mud); 9 is the
## wet sand the swash reaches, 10 wet mud (river beds and wallows). Car reads 2, 7 and 10 as mud, 4 as soft sand and
## 9 as firm wet sand (SoftGround's kinds, without the ruts).
## 0.2.83: the grey splotches: slot 5 (rock on steep ground, the grey seaside rock since 0.2.79) is earth and stones now,
## slot 6 (concrete, read off the aerial photos for every pale paddock and verge) bare ploughed paddock soil, and the
## seaside rock moved to 11, by the water only (tools/ground_fix.py turns the thin verges to grass, the coast's rock to 11)
const GROUND := ["pasture", "forest_floor", "cane_mud", "farm_soil", "sand", "hill_earth", "paddock_soil", "river_mud", "rough_grass", "wet_sand", "wet_mud", "mossy_rock"]
# 0.2.78: 2K photo scans (tools/fetch_ground.py): ambientCG Grass004 lawn, Ground037 rough paddock, Poly Haven leaf
# litter, coast sand, damp sand, red volcanic soil, river and wet mud, seaside rock; cane_mud and concrete kept. The tints
# only nudge them into one family under the game's light
## (0.2.138: the lawn and the rough grass are new scans, untinted)
const TINT := [Color(1.0, 1.0, 1.0), Color(1.0, 1.0, 1.0), Color(1.1, 1.05, 1.0), Color(1.0, 1.0, 1.0), Color(1.0, 1.0, 1.0), Color(1.0, 1.0, 1.0), Color(1, 1, 1), Color(1.0, 1.0, 1.0), Color(0.84, 0.86, 0.8), Color(1.0, 1.0, 1.0), Color(1.0, 1.0, 1.0), Color(1.0, 1.0, 1.0)]
# texture repeats per metre = 1 / the scan's real size (lawn 2.5 m, litter 2 m, cane 2 m, soil 2.5 m, sand 2 m, rock 3 m,
# concrete 3 m, river mud 2 m, paddock 2.5 m, damp sand 2 m, wet mud 2 m)
const UV_SCALE := [0.4, 0.5, 0.5, 0.4, 0.5, 0.4, 0.4, 0.5, 0.4, 0.5, 0.5, 0.333]
## 0.2.128: Magnetic Island's own ground in the slots it doesn't use (lawn, cane trash, red farm soil): dry gum leaf
## litter, bare granite (projected on the steep faces), granite grit (tools/fetch_ground.py, Poly Haven CC0)
const GROUND_MAG := {0: ["mag_litter", 0.5], 2: ["mag_granite", 0.25], 3: ["mag_grit", 0.4]}

var terrain: Terrain3D
var _macro_noise: NoiseTexture2D      # (kept: the terrain material only holds its RID)
var grass_blades: GrassBlades
var player: Player
var car: Car
var sun: DirectionalLight3D
var water_mat: ShaderMaterial
var sea_mat: ShaderMaterial
var hud: Label
var veg: Vegetation
var animals: AnimalDirector
var roadside: Roadside
var roads: Roads
var show_debug := false
var env: Environment
var pause_menu: PauseMenu
var char_screen: CharacterScreen
var forge: Forge
var combat_hud: CombatHUD
var garage: Garage
var body_tools: BodyTools
var camps: ScavCamps
var buildings: Buildings
var sky: SkyCycle
var saves: SaveGame
var landmarks: Landmarks
var net: Net
var rg_roads: RgRoads
var interact_menu: InteractMenu
var servos: ServoGen
var yards: YardGen
var ground_key: GroundKey
var streets: Streets
var water: WaterLevel
var floods: Floods
var bandits: Bandits
var ambience: Ambience
var birds: Birds
var storms: Storms
var road_wrecks: RoadWrecks
var air_drops: AirDrops
var valley_fog: ValleyFog
var cloud_front: CloudFront
var benchmark: Benchmark
var terrain_occ: TerrainOcc
var fine_ground: FineGround
var zombies: ZombieDirector
var inv_ui: InventoryUI
var craft_ui: CraftUI
var weapon_bench_ui: WeaponBenchUI         # 0.2.135
var car_care: CarCare
var engine_view: EngineView
var base: BaseBuild
var field_guide: FieldGuide
var rocks: Rocks
var road_pilot: Node3D        # RoadPilot, loaded by path so a broken road addon can't stop the game starting

## 0.2.80: the weather's wind for every plant (foliage.gdshader's global veg_wind; sky_cycle sets it). Added here at
## run time, not in project.godot: project settings only come from the base build, never from a patch
static func ensure_globals() -> void:
	if not "veg_wind" in RenderingServer.global_shader_parameter_get_list():
		RenderingServer.global_shader_parameter_add("veg_wind", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 1.0)
	# 0.2.98: how wet the ground is (SkyCycle.wet), for the puddles on the roads (roads.gd's terrain blend)
	if not "ground_wet" in RenderingServer.global_shader_parameter_get_list():
		RenderingServer.global_shader_parameter_add("ground_wet", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)
	# 0.2.129: the half-metre ground for the plants' shaders (shaders/fine_lift.gdshaderinc; FineGround fills them in)
	FineGround.ensure_globals()

func _ready() -> void:
	WorldDef.refresh()
	ensure_globals()
	# 0.2.61: at a low frame rate don't run up to 8 physics steps a frame (each one more car physics: a spiral down to
	# 4 fps); under 20 fps the game slows a little instead
	Engine.max_physics_steps_per_frame = 6
	NPC.preload_models()
	Animal.preload_all()
	var t_w := Time.get_ticks_msec()
	var wk := {}
	for k in NPC.ZOMBIE_MODELS + NPC.SCAV_MODELS + ["player", "survivor_female"]: wk[k] = true
	Outfit.warm(wk.keys())                      # 0.2.75: everyone's clothes shells, built while loading
	print("OUTFIT shells built in %d ms" % (Time.get_ticks_msec() - t_w))
	InputSetup.ensure()
	# keys added in updates: InputSetup may be the copy Boot loaded from the original install (scripts already in memory
	# aren't replaced when an update's pack is mounted), so register them here too
	for e in [["torch", KEY_T], ["board", KEY_G], ["work_on_car", KEY_K], ["inventory", KEY_I], ["heal", KEY_B], ["craft", KEY_N], ["build", KEY_M], ["kick", KEY_Q], ["throw", KEY_X], ["dodge", KEY_ALT]]:
		if not InputMap.has_action(e[0]):
			InputMap.add_action(e[0])
			var ev := InputEventKey.new()
			ev.physical_keycode = e[1]
			InputMap.action_add_event(e[0], ev)
	_build_environment()
	sky = SkyCycle.new()
	sky.name = "SkyCycle"
	add_child(sky)
	sky.setup(self)
	_build_terrain()
	if WorldDef.tropic():
		# 0.2.102: Kinsale Island: its terrain came whole from the generator (beaches, rivers, roads graded in)
		PUB = WorldDef.spawn(self)
		# 0.2.124: the half-metre LiDAR ground round the player (where the world has some: Magnetic Island)
		fine_ground = FineGround.new()
		fine_ground.name = "FineGround"
		add_child(fine_ground)
		fine_ground.setup(self, PUB)
	else:
		# 0.2.83: the border strip first, then the coast (its beaches are worked out with the strip in place now)
		_extend_north()
		if OS.get_environment("COAST_OFF") == "": CoastFix.apply(terrain)        # 0.2.73: the beaches
	if OS.get_environment("WATER_OFF") == "":
		_build_water()
		_swash_later()
	_build_backdrop()
	roads = Roads.new()
	roads.name = "Roads"
	add_child(roads)
	roads.setup(self)
	if OS.get_environment("RG_ROADS") != "" and RgRoads.available():      # the Road Generator roads (raised, with edges) only on request now
		rg_roads = RgRoads.new()
		rg_roads.name = "RgRoads"
		add_child(rg_roads)
		rg_roads.setup(self)
	elif OS.get_environment("ROAD_PILOT") != "":
		var rps: Script = load("res://scripts/world/road_pilot.gd")
		if rps != null and rps.can_instantiate():
			road_pilot = rps.new()
			road_pilot.name = "RoadPilot"
			add_child(road_pilot)
			road_pilot.call("setup")
		else:
			push_error("Road pilot didn't load; carrying on without it")
	Buildings.clear_blockers()          # (0.2.107: a world switched to doesn't keep the last one's)
	if Buildings.available():
		buildings = Buildings.new()
		buildings.name = "Buildings"
		add_child(buildings)
		buildings.setup(self)
	if OS.get_environment("SOFT_OFF") == "" and not WorldDef.tropic(): SoftGround.test_strips(self)      # 0.2.72: mud and sand by Thornbill Drive
	if WorldDef.tropic():
		rocks = Rocks.new()          # 0.2.102: the island's boulders
		rocks.name = "Rocks"
		add_child(rocks)
		rocks.setup(self)
		var marine := IslandMarine.new()     # 0.2.106: the jetties, the marina and the boats tied up at them
		marine.name = "IslandMarine"
		add_child(marine)
		marine.setup(self)
		var feats := IslandFeatures.new()     # 0.2.107: the oval, parks, cemetery, caravan park, depot, towers, lighthouse, airstrip, tramway
		feats.name = "IslandFeatures"
		add_child(feats)
		feats.setup(self)
		var coral := IslandCoral.new()        # 0.2.109: the bommies on the reef and in the lagoons
		coral.name = "IslandCoral"
		add_child(coral)
		coral.setup(self)
		var rfurn := IslandRoadFurn.new()     # 0.2.107: power poles and wires, road signs, guard rail
		rfurn.name = "IslandRoadFurn"
		add_child(rfurn)
		rfurn.setup(self)
	veg = Vegetation.new()
	veg.name = "Vegetation"
	add_child(veg)
	veg.setup(terrain)
	if OS.get_environment("VEG_OFF") != "":
		veg.layers.clear()
	# 0.2.128: what the wind carries (dust, leaves, blown sand), and the heat haze
	if OS.get_environment("WIND_FX_OFF") == "":
		var wfx := WindFX.new()
		wfx.name = "WindFX"
		add_child(wfx)
		wfx.setup(self)
	# 0.2.128: sound through walls and hills muffled, the room's reverb
	if OS.get_environment("SPATIAL_SOUND_OFF") == "":
		var ss := SpatialSound.new()
		ss.name = "SpatialSound"
		add_child(ss)
		ss.setup(self)
	var hz := HeatHaze.new()
	hz.name = "HeatHaze"
	add_child(hz)
	hz.setup(self)
	# 0.2.129: the forest past the real trees, as impostors
	if OS.get_environment("FAR_TREES_OFF") == "" and OS.get_environment("VEG_OFF") == "":
		var ft := FarTrees.new()
		ft.name = "FarTrees"
		add_child(ft)
		ft.setup(self)
	# 0.2.128: the carpet of grass blades round the camera
	if OS.get_environment("GRASS_BLADES_OFF") == "" and OS.get_environment("VEG_OFF") == "":
		grass_blades = GrassBlades.new()
		grass_blades.name = "GrassBlades"
		add_child(grass_blades)
		grass_blades.setup(self)
	player = Player.new()
	player.name = "Player"
	add_child(player)
	player.global_position = PUB + Vector3(0, height_at(PUB.x, PUB.z) + 1.2, 0)
	var cp := PUB + Vector3(6, 0, 3)
	if Settings.creative():          # in survival you find your own
		car = spawn_vehicle("vjwagon", cp + Vector3(0, height_at(cp.x, cp.z) + 1.0, 0), 0.6)
	player.camera_changed.connect(func(cam): terrain.set_camera(cam))
	terrain.set_camera(player.active_camera())
	terrain.set_collision_target(player)
	player.vehicle_changed.connect(func(v): terrain.set_collision_target(v if v else player))
	_build_hud()
	forge = Forge.new()
	forge.name = "Forge"
	add_child(forge)
	forge.setup(self)
	net = Net.new()
	add_child(net)
	net.setup(self)
	# 0.2.90: bandit patrols on the main roads (the host runs them)
	bandits = Bandits.new()
	bandits.name = "Bandits"
	add_child(bandits)
	bandits.setup(self)
	ambience = Ambience.new()
	ambience.name = "Ambience"
	add_child(ambience)
	ambience.setup(self)
	birds = Birds.new()
	birds.name = "Birds"
	add_child(birds)
	birds.setup(self)
	storms = Storms.new()
	storms.name = "Storms"
	add_child(storms)
	storms.setup(self)
	road_wrecks = RoadWrecks.new()
	road_wrecks.name = "RoadWrecks"
	add_child(road_wrecks)
	road_wrecks.setup(self)
	air_drops = AirDrops.new()
	air_drops.name = "AirDrops"
	add_child(air_drops)
	air_drops.setup(self)
	valley_fog = ValleyFog.new()
	valley_fog.name = "ValleyFog"
	add_child(valley_fog)
	valley_fog.setup(self)
	terrain_occ = TerrainOcc.new()
	terrain_occ.name = "TerrainOcc"
	add_child(terrain_occ)
	terrain_occ.setup(self)
	benchmark = Benchmark.new()
	benchmark.name = "Benchmark"
	add_child(benchmark)
	benchmark.setup(self)
	cloud_front = CloudFront.new()
	cloud_front.name = "CloudFront"
	add_child(cloud_front)
	cloud_front.setup(self)
	pause_menu = PauseMenu.new()
	pause_menu.name = "PauseMenu"
	add_child(pause_menu)
	pause_menu.setup(self)
	garage = Garage.new()
	garage.name = "Garage"
	add_child(garage)
	garage.setup(self)
	body_tools = BodyTools.new()
	body_tools.name = "BodyTools"
	add_child(body_tools)
	body_tools.setup(self)
	char_screen = CharacterScreen.new()      # 0.2.75: your survivor
	char_screen.name = "CharacterScreen"
	add_child(char_screen)
	char_screen.setup(self)
	if not Settings.v.has("char") and OS.get_environment("WASTELAND_AUTOPLAY") == "" and DisplayServer.get_name() != "headless":
		get_tree().create_timer(2.5).timeout.connect(func(): if not char_screen.open: char_screen.show_screen())
	Settings.changed.connect(func(): Settings.apply(self))
	Settings.apply(self)
	# what you're carrying: the lot in creative, a revolver and a handful of rounds in survival
	player.inv.loadout(Settings.creative())
	player.refresh_outfit()
	inv_ui = InventoryUI.new()
	inv_ui.name = "InventoryUI"
	add_child(inv_ui)
	inv_ui.setup(self)
	craft_ui = CraftUI.new()
	craft_ui.name = "CraftUI"
	add_child(craft_ui)
	craft_ui.setup(self)
	weapon_bench_ui = WeaponBenchUI.new()
	weapon_bench_ui.name = "WeaponBenchUI"
	add_child(weapon_bench_ui)
	weapon_bench_ui.setup(self)
	car_care = CarCare.new()
	car_care.name = "CarCare"
	add_child(car_care)
	car_care.setup(self)
	engine_view = EngineView.new()
	engine_view.name = "EngineView"
	add_child(engine_view)
	engine_view.setup(self)
	interact_menu = InteractMenu.new()
	interact_menu.name = "InteractMenu"
	add_child(interact_menu)
	interact_menu.setup(self)
	base = BaseBuild.new()
	base.name = "BaseBuild"
	add_child(base)
	base.setup(self)
	var bug := BugReport.new()
	bug.name = "BugReport"
	add_child(bug)
	bug.setup(self)
	camps = ScavCamps.new()
	camps.name = "ScavCamps"
	add_child(camps)
	camps.setup(self)
	landmarks = Landmarks.new()
	landmarks.name = "Landmarks"
	add_child(landmarks)
	landmarks.setup(self)
	servos = ServoGen.new()
	servos.name = "Servos"
	add_child(servos)
	servos.setup(self)
	yards = YardGen.new()
	yards.name = "Yards"
	add_child(yards)
	yards.setup(self)
	# 0.2.54: the streets are built by the block (Streets) and the photo-read ground key is off unless asked for
	ground_key = GroundKey.new()
	ground_key.name = "GroundKey"
	add_child(ground_key)
	if OS.get_environment("GROUND_KEY") != "": ground_key.setup(self)
	streets = Streets.new()
	streets.name = "Streets"
	add_child(streets)
	streets.setup(self)
	if str(Settings.get_v("world_kind")) == "empty" and not WorldDef.tropic(): _empty_world.call_deferred()
	zombies = ZombieDirector.new()
	zombies.name = "ZombieDirector"
	add_child(zombies)
	zombies.setup(self)
	animals = AnimalDirector.new()          # 0.2.74: wildlife to hunt
	animals.name = "AnimalDirector"
	add_child(animals)
	animals.setup(self)
	roadside = Roadside.new()               # 0.2.74: guide posts, letterboxes, wheelie bins
	roadside.name = "Roadside"
	add_child(roadside)
	roadside.setup(self)
	saves = SaveGame.new()
	saves.name = "SaveGame"
	add_child(saves)
	saves.setup(self)
	# 0.2.102: the Field Guide (J) and the first-time survival hints
	field_guide = FieldGuide.new()
	field_guide.name = "FieldGuide"
	add_child(field_guide)
	field_guide.setup(self)

func spawn_vehicle(kind: String, pos: Vector3, yaw := 0.0, design := {}) -> Car:
	var c := Car.new()
	c.kind = kind
	if not design.is_empty():
		c.design = design.duplicate(true)
	c.name = kind
	add_child(c)
	c.global_position = pos
	c.rotation.y = yaw
	return c

## 0.2.91: the empty world: no buildings (yours from the Forge stay), no servos, wreckers or caravan parks, no
## Meshy houses, no town kerbs and footpaths; the roads were cut to the main ones and the tracks as they loaded
func _empty_world() -> void:
	var keep: Array = forge.fw.my_lots if forge and forge.get("fw") and forge.fw else []
	if buildings: buildings.wipe_all(keep)
	wipe_extras()
	if streets and streets.has_method("off"): streets.off()
	print("WORLD empty: buildings, servos, yards, landmarks and town streets off")

## 0.2.91: with every building gone, what else was built goes too: the servos (canopies and all), the wreckers'
## yards, the landmarks and the back yard fences (they stood on alone after the Forge's clear-all)
func wipe_extras() -> void:
	for n in [landmarks, servos, yards]:
		if n:
			n.process_mode = Node.PROCESS_MODE_DISABLED
			for ch in n.get_children(): if ch is Node3D: ch.queue_free()
	if streets and streets.has_method("fences_off"): streets.fences_off()

## Reset (pause menu): reload the whole world as it was saved
func reset_world() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

## Ground collision only exists near whoever the terrain is following, so anything physical left far away is put to
## sleep (frozen) until someone comes back, instead of falling through the world.
var _sleep_t := 0.0
var collision_centre := Vector3.ZERO
func _physics_process(dt: float) -> void:
	_sleep_t -= dt
	if _sleep_t > 0.0:
		return
	_sleep_t = 0.25
	for b in get_tree().get_nodes_in_group("physgun"):
		if not (b is RigidBody3D) or b == forge.held:
			continue
		var rb := b as RigidBody3D
		var near := Vector2(rb.global_position.x - collision_centre.x, rb.global_position.z - collision_centre.z).length() < 350.0
		if not near and not rb.freeze:
			rb.freeze = true
			rb.set_meta("auto_frozen", true)
		elif near and rb.get_meta("auto_frozen", false):
			rb.set_meta("auto_frozen", false)
			rb.freeze = false

# ---------------------------------------------------------------- zombies and scavs
## If the saved layout has no zombie or scav spawns yet, put a few round the pub (they show and save in the Forge)
func _default_spawns() -> void:
	for o in forge.objects:
		var e: Dictionary = o.get_meta("forge", {})
		if e.get("type") == "marker" and e.get("key") in ["zombie", "scav"]:
			return
	var spots := [["zombie", Vector3(70, 0, 45)], ["zombie", Vector3(-85, 0, 95)], ["zombie", Vector3(130, 0, -70)],
		["zombie", Vector3(-40, 0, -120)], ["scav", Vector3(210, 0, 140)], ["scav", Vector3(-190, 0, -60)]]
	for sp in spots:
		var p: Vector3 = PUB + sp[1]
		p.y = height_at(p.x, p.z)
		if p.y < 1.0:
			continue          # that's in the river
		forge.spawn({"type": "marker", "key": sp[0], "name": sp[0].capitalize() + " spawn"}, Transform3D(Basis(), p))

## Spawns come alive when you're near and go back to sleep when you leave
var _npc_t := 0.0
func _npc_director(dt: float) -> void:
	_npc_t -= dt
	if _npc_t > 0.0:
		return
	_npc_t = 1.0
	if forge.active or OS.get_environment("NPC_OFF") != "" or DevRoom.on:
		return
	var me: Vector3 = player.vehicle.global_position if player.vehicle else player.global_position
	_npc_cap(me)
	for o in forge.objects:
		if not is_instance_valid(o):
			continue
		var e: Dictionary = o.get_meta("forge", {})
		if e.get("type") != "marker" or not (e.get("key") in ["zombie", "scav"]):
			continue
		var d: float = (o as Node3D).global_position.distance_to(me)
		var live: Array = o.get_meta("npcs", [])
		live = live.filter(func(n): return is_instance_valid(n))
		if d < 190.0 and not o.get_meta("spawned", false):
			o.set_meta("spawned", true)
			var count := 4 if e.key == "zombie" else 3
			for i in count:
				var n := NPC.new()
				n.kind = e.key
				var off := Vector3(randf_range(-8, 8), 0, randf_range(-8, 8))
				var p: Vector3 = (o as Node3D).global_position + off
				p.y = height_at(p.x, p.z) + 0.1
				add_child(n)
				n.global_position = p
				n.rotation.y = randf() * TAU
				n.home = p
				n.goal = p
				live.append(n)
		elif d > 300.0 and o.get_meta("spawned", false):
			for n in live:
				if not n.dead: n.free_body()
			live = []
			o.set_meta("spawned", false)
		o.set_meta("npcs", live)

## 0.2.100: no more than so many people awake at once (16 / 24 / 32 / 40 by shadow quality, as a stand-in for how
## strong the machine is): past that, the furthest (beyond 45 m) go still and unseen until they're among the
## nearest again. Every spawner (camps, hordes, buildings, bandits, markers) adds to the same crowd.
func _npc_cap(me: Vector3) -> void:
	var cap: int = [16, 24, 32, 40][clampi(int(Settings.get_v("shadow_quality")), 0, 3)]
	var live := []
	for n in get_tree().get_nodes_in_group("npcs"):
		if not is_instance_valid(n) or n.dead or n.puppet or n.ride_car != null: continue
		live.append([(n as Node3D).global_position.distance_squared_to(me), n])
	live.sort_custom(func(a, b): return a[0] < b[0])
	for i in live.size():
		var n: NPC = live[i][1]
		var sleep: bool = i >= cap and float(live[i][0]) > 45.0 * 45.0 and n.state in ["idle", "wander", "patrol"]
		if sleep and n.process_mode != Node.PROCESS_MODE_DISABLED:
			n.process_mode = Node.PROCESS_MODE_DISABLED
			n.visible = false
		elif not sleep and n.process_mode == Node.PROCESS_MODE_DISABLED and n.get_meta("capped", true):
			n.process_mode = Node.PROCESS_MODE_INHERIT
			n.visible = true

## The real ground (roads, bridges, anything solid) under a point, falling back to the heightmap
func ground_at(x: float, z: float) -> float:
	var h := height_at(x, z)
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, h + 60.0, z), Vector3(x, h - 5.0, z), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return max(h, hit.position.y) if hit else h

func height_at(x: float, z: float) -> float:
	if fine_ground and fine_ground.ok:
		var hf := fine_ground.height_at(x, z)
		if not is_nan(hf): return hf
	var h := terrain.data.get_height(Vector3(x, 0, z))
	return 0.0 if is_nan(h) else h

# ---------------------------------------------------------------- sky, sun, post
func _build_environment() -> void:
	env = Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.13, 0.36, 0.78)
	sm.sky_horizon_color = Color(0.62, 0.76, 0.9)
	sm.sky_curve = 0.12
	sm.ground_bottom_color = Color(0.16, 0.2, 0.15)
	sm.ground_horizon_color = Color(0.62, 0.76, 0.9)
	sm.sun_angle_max = 30.0
	sm.sun_curve = 0.08
	sky.sky_material = sm
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	# Half the fill light from the sky, half a neutral grey: all-sky ambient tinted anything grey or pale (roads,
	# concrete, dry ground) sky blue
	env.ambient_light_sky_contribution = 0.5
	env.ambient_light_color = Color(0.58, 0.6, 0.58)
	env.ambient_light_energy = 1.0
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0
	env.ssao_enabled = true
	env.ssao_radius = 1.6
	env.ssao_intensity = 2.2
	env.ssao_power = 1.4
	env.glow_enabled = true
	env.glow_intensity = 0.35
	env.glow_bloom = 0.04
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.68, 0.78, 0.92)
	env.fog_depth_begin = 1500.0
	env.fog_depth_end = 26000.0
	env.fog_depth_curve = 1.6
	env.fog_aerial_perspective = 0.75
	env.fog_sky_affect = 0.25
	env.ssil_radius = 4.0
	env.ssil_intensity = 0.8
	env.sdfgi_use_occlusion = true
	env.sdfgi_cascades = 6
	env.sdfgi_max_distance = 800.0
	env.ssr_max_steps = 48
	env.volumetric_fog_density = 0.0035
	env.volumetric_fog_albedo = Color(0.85, 0.9, 1.0)
	env.volumetric_fog_length = 160.0
	env.volumetric_fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.04
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -35, 0)
	sun.light_energy = 1.35
	sun.light_color = Color(1.0, 0.96, 0.9)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 450.0
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.04
	# (0.2.127: 2.6 from 1.2: at a low sun the terrain shadowed itself in a fine lattice of stripes, "the textures
	# are stuck to a .5 m grid")
	sun.shadow_normal_bias = 2.6
	sun.light_angular_distance = 0.6
	if OS.get_environment("SUN_SHADOW_OFF") != "": sun.shadow_enabled = false          # (tests)
	if OS.get_environment("SUN_NBIAS") != "": sun.shadow_normal_bias = float(OS.get_environment("SUN_NBIAS"))
	add_child(sun)

## North of the old map edge (z = -16960): three kilometres more, the border towns and their beaches. The heights
## come from assets/world/north_h.bin (tools/bake_north.py: public elevation tiles until the lidar for it is in hand),
## written into the terrain as the game starts; the region files already reach that far.
func _extend_north() -> void:
	var data = terrain.data
	var f := FileAccess.open("res://assets/world/north_h.bin", FileAccess.READ)
	if data == null or f == null: return
	var t0 := Time.get_ticks_msec()
	var xa := f.get_float()
	var zn := f.get_float()
	var w := f.get_32()
	var h := f.get_32()
	var sp := f.get_float()
	var buf := f.get_buffer(w * h * 2)
	var sand: bool = data.has_method("set_control_base_id")
	# Stitch: the strip's southern rows must meet the ground that's really in the terrain at the old edge (the bake
	# matched a copy of it that has since drifted). Per column, the step between the old edge and the strip's last
	# row is carried north and faded out with a smoothstep over STITCH metres, so the join has no lip.
	const STITCH := 220.0
	var edge_z := zn + h * sp                      # the old map's first row (the strip ends 5 m north of it)
	var step := PackedFloat32Array(); step.resize(w)
	var worst := 0.0; var mean := 0.0
	for c in w:
		var last := (float(buf.decode_u16(((h - 1) * w + c) * 2)) - 1000.0) * 0.01
		var x := xa + c * sp
		# the old ground a step further south too, so the slope carries on rather than just the level
		var e0: float = data.get_height(Vector3(x, 0, edge_z))
		var e1: float = data.get_height(Vector3(x, 0, edge_z + sp))
		var want := e0 + (e0 - e1)                 # where the old slope says the next row north should be
		if is_nan(e0) or is_nan(e1): want = last
		step[c] = want - last
		worst = maxf(worst, absf(step[c])); mean += absf(step[c])
	# 0.2.84: the strip's ground textures, worked out offline (tools/merge_north.py): mud under water, sand on the
	# beaches, forest litter in the bush, earth on the steep ground, grass and rough grass in drifts, fading into the
	# old map's own across the seam. (Was: mirrored from the cane country south of the seam, on the plant map's 10 m
	# pixels: brown blocks with stepped edges all over Kirra and the airport.)
	var ctl := FileAccess.get_file_as_bytes("res://assets/world/north_c.bin")
	var has_ctl := sand and ctl.size() == w * h * 4
	var vm: Image = null
	if not has_ctl and ResourceLoader.exists("res://assets/vegmask_north.png"): vm = load("res://assets/vegmask_north.png")
	var i := 0
	for r in h:
		var z := zn + r * sp
		var t := clampf((edge_z - z) / STITCH, 0.0, 1.0)
		var keep := 1.0 - t * t * (3.0 - 2.0 * t)   # 1 at the seam, 0 by STITCH north
		for c in w:
			var v := (float(buf.decode_u16(i)) - 1000.0) * 0.01 + step[c] * keep
			i += 2
			var p := Vector3(xa + c * sp, 0, z)
			data.set_height(p, v)
			if has_ctl: data.set_control(p, ctl.decode_u32(i * 2 - 4))
			elif sand: data.set_control_base_id(p, _north_ground(data, p, v, edge_z, vm))
	data.update_maps(Terrain3DRegion.TYPE_HEIGHT)
	if sand: data.update_maps(Terrain3DRegion.TYPE_CONTROL)
	print("PROBE terrain north: ", w * h, " points in ", Time.get_ticks_msec() - t0, " ms, at the mall ", data.get_height(Vector3(13798, 0, -17250)),
		" seam step mean %.2f m worst %.2f m (now stitched)" % [mean / maxf(w, 1), worst])

## The ground texture for a point of the north strip: the texture of the ground the same distance south of the seam
## (mirrored, so the pattern runs straight across the join with no line), then beach sand along the ocean, forest
## litter under thick bush, and mud under water, from the strip's own vegetation map (tools/bake_north_veg.py).
func _north_ground(data, p: Vector3, v: float, edge_z: float, vm: Image) -> int:
	var id: int = data.get_control_base_id(Vector3(p.x, 0, edge_z + (edge_z - p.z) + 5.0))
	if v < 0.25: return 7
	if vm == null: return 4 if v < 2.2 else id
	var px := clampi(int((p.x - 8480.0) / 10.0), 0, vm.get_width() - 1)
	var pz := clampi(int((p.z + 19960.0) / 10.0), 0, vm.get_height() - 1)
	var m := vm.get_pixel(px, pz)
	if m.g > 0.35: return 4
	if m.r > 0.5: return 1
	if id == 4: return 8                 # mirrored beach sand from down south isn't beach up here
	return id

# ---------------------------------------------------------------- terrain
func _build_terrain() -> void:
	terrain = Terrain3D.new()
	terrain.name = "Terrain"
	terrain.vertex_spacing = 5.0
	var mat := Terrain3DMaterial.new()
	mat.world_background = Terrain3DMaterial.NONE
	mat.auto_shader_enabled = false
	mat.dual_scaling_enabled = true
	mat.macro_variation_enabled = true
	terrain.material = mat
	var assets := Terrain3DAssets.new()
	Car.set_world_ground(WorldDef.magnetic())
	for i in GROUND.size():
		var ta := Terrain3DTextureAsset.new()
		var gname: String = GROUND[i]
		var uvs: float = UV_SCALE[i]
		var tint: Color = TINT[i]
		if WorldDef.magnetic() and GROUND_MAG.has(i):
			gname = GROUND_MAG[i][0]; uvs = GROUND_MAG[i][1]; tint = Color(1, 1, 1)
		ta.name = gname
		ta.albedo_texture = load("res://assets/ground/%s_alb_h.png" % gname)
		ta.normal_texture = load("res://assets/ground/%s_nrm_r.png" % gname)
		ta.uv_scale = uvs
		ta.albedo_color = tint
		ta.detiling_rotation = 0.3
		ta.detiling_shift = 0.3
		assets.set_texture_asset(i, ta)
	terrain.assets = assets
	terrain.collision_radius = 96
	terrain.mesh_size = 48
	terrain.mesh_lods = 7
	# 0.2.124: Magnetic Island's half-metre ground needs the mesh fine near the camera (0.625 m within ~60 m)
	if WorldDef.magnetic() and OS.get_environment("FINE_OFF") == "":
		terrain.tessellation_level = int(OS.get_environment("FINE_TESS")) if OS.get_environment("FINE_TESS") != "" else 3
		terrain.displacement_scale = 0.0          # no texture bumps standing off the collision
	if WorldDef.tropic():
		# 0.2.102: the island: Forge edits saved for this island's version, or the generated maps imported
		var ud := WorldDef.user_dir() + "terrain"
		var edited := FileAccess.get_file_as_string(ud + "/island_ver.txt").strip_edges() == WorldDef.VER
		if edited: terrain.data_directory = ud
		add_child(terrain)
		if not edited:
			terrain.region_size = Terrain3D.SIZE_1024
			WorldDef.import_terrain(terrain)
	else:
		# Forge terrain edits are saved to user://terrain; use them when they exist
		terrain.data_directory = "user://terrain" if FileAccess.file_exists("user://terrain/terrain3d_00_00.res") else "res://terrain"
		add_child(terrain)
	if OS.get_environment("TERRAIN_DEBUG") != "":
		mat.set("show_" + OS.get_environment("TERRAIN_DEBUG"), true)
	mat.set_shader_param("blend_sharpness", 0.75)
	mat.set_shader_param("dual_scale_texture", 8)
	mat.set_shader_param("dual_scale_reduction", 0.3)
	mat.set_shader_param("dual_scale_far", 300.0)
	mat.set_shader_param("dual_scale_near", 60.0)
	# 0.2.128: macro variation: two big soft noises tint the ground over hundreds of metres (a cooler, greener cast and
	# a warmer, drier one), so the tiled scans don't repeat the same colour mile after mile. The noise's RID: Terrain3D
	# hands its params straight to the server
	if OS.get_environment("MACRO_OFF") == "":
		var nt := NoiseTexture2D.new()
		nt.width = 512; nt.height = 512
		nt.seamless = true
		nt.generate_mipmaps = true
		var fn := FastNoiseLite.new()
		fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		fn.frequency = 0.006
		fn.fractal_octaves = 4
		nt.noise = fn
		_macro_noise = nt
		mat.set_shader_param("noise_texture", nt.get_rid())
		mat.set_shader_param("macro_variation1", Color(0.80, 0.86, 0.76))
		mat.set_shader_param("macro_variation2", Color(0.97, 0.90, 0.80))
		mat.set_shader_param("macro_variation_slope", 0.4)
	# 0.2.128: steep faces textured from the side (Terrain3D's projection), not stretched down the slope
	if OS.get_environment("PROJ_OFF") == "":
		mat.projection_enabled = true

# ---------------------------------------------------------------- the country past the map edge
## Wollumbin (Mt Warning), the caldera rim and the ranges round it, out to 26 km past the edge of the map, so the
## skyline is the real one (tools/bake_backdrop.py). Seen from a long way off only: no collision, no shadows.
func _build_backdrop() -> void:
	if WorldDef.tropic(): return            # (the island's horizon is the sea)
	if not ResourceLoader.exists("res://assets/backdrop/backdrop.glb"):
		return
	var n: Node3D = (load("res://assets/backdrop/backdrop.glb") as PackedScene).instantiate()
	n.name = "Backdrop"
	# 0.2.99: not over any of the map's own terrain (the Queensland ground came after its hole was cut: bug 065759)
	var locs: Array = terrain.data.get_region_locations()
	var lo := Vector2i(100000, 100000); var hi := Vector2i(-100000, -100000)
	for l: Vector2i in locs:
		lo = Vector2i(mini(lo.x, l.x), mini(lo.y, l.y)); hi = Vector2i(maxi(hi.x, l.x), maxi(hi.y, l.y))
	# (a region is 5 km: the mask is finer, 160 m, and only where the region has ground, not holes)
	var rgn := float(terrain.region_size) * terrain.vertex_spacing
	var rm := 160.0
	var per := int(rgn / rm)
	var have_img := Image.create(maxi((hi.x - lo.x + 1) * per, 1), maxi((hi.y - lo.y + 1) * per, 1), false, Image.FORMAT_R8)
	for l: Vector2i in locs:
		for iy in per:
			for ix in per:
				var wx := (l.x * per + ix + 0.5) * rm
				var wz := (l.y * per + iy + 0.5) * rm
				if not is_nan(terrain.data.get_height(Vector3(wx, 0, wz))):
					have_img.set_pixel((l.x - lo.x) * per + ix, (l.y - lo.y) * per + iy, Color(1, 0, 0))
	var have_tex := ImageTexture.create_from_image(have_img)
	lo *= per
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m: Material = (mi as MeshInstance3D).mesh.surface_get_material(0)
		var bm := ShaderMaterial.new()
		bm.shader = load("res://shaders/backdrop.gdshader")
		if m is StandardMaterial3D: bm.set_shader_parameter("albedo_tex", (m as StandardMaterial3D).albedo_texture)
		bm.set_shader_parameter("have", have_tex)
		bm.set_shader_parameter("region_m", rm)
		bm.set_shader_parameter("grid0", Vector2(lo))
		bm.set_shader_parameter("grid_n", Vector2(have_img.get_width(), have_img.get_height()))
		(mi as MeshInstance3D).material_override = bm
	print("BACKDROP masked over %d regions at %.0f m" % [locs.size(), rm])
	add_child(n)

# ---------------------------------------------------------------- rivers and sea
func _build_water() -> void:
	# 0.2.85: the water's height anywhere (boats, floods)
	water = WaterLevel.new()
	water.name = "WaterLevel"
	add_child(water)
	water.setup(self)
	water_mat = ShaderMaterial.new()
	water_mat.shader = load("res://shaders/water.gdshader")
	var rn := FastNoiseLite.new()
	rn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	rn.frequency = 0.012
	rn.fractal_octaves = 4
	var rt := NoiseTexture2D.new()
	rt.width = 512
	rt.height = 512
	rt.seamless = true
	rt.as_normal_map = true
	rt.bump_strength = 6.0
	rt.noise = rn
	water_mat.set_shader_parameter("ripple_tex", rt)
	var fn2 := FastNoiseLite.new()
	fn2.frequency = 0.03
	var ft := NoiseTexture2D.new()
	ft.width = 256
	ft.height = 256
	ft.seamless = true
	ft.noise = fn2
	water_mat.set_shader_parameter("foam_tex", ft)
	# 0.2.74: the rivers and creeks lie still: the ripples barely drift and are faint, the water's the brown-green of a
	# muddy bed under a metre of it
	water_mat.set_shader_parameter("flow", 0.12)
	water_mat.set_shader_parameter("ripple_strength", 0.22)
	water_mat.set_shader_parameter("shallow", Color(0.36, 0.33, 0.22))
	water_mat.set_shader_parameter("deep", Color(0.05, 0.08, 0.06))
	water_mat.set_shader_parameter("clarity", 1.1)
	water_mat.set_shader_parameter("foam_max", 0.12)
	if WorldDef.tropic(): IslandRivers.build(self, water_mat)
	for f: String in (PackedStringArray() if WorldDef.tropic() else DirAccess.get_files_at("res://assets/water")):
		var fn := f.trim_suffix(".import").trim_suffix(".remap")
		if not fn.ends_with(".glb") or (f != fn and FileAccess.file_exists("res://assets/water/" + fn)):
			continue
		var scene: PackedScene = load("res://assets/water/" + fn)
		if scene == null:
			continue
		var n := scene.instantiate()
		add_child(n)
		for mi in n.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = water_mat
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			water.add_river(mi)
	# the sea: one big flat sheet at 0 m, out past the map edge
	var sea := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80000, 80000)
	pm.subdivide_width = 64
	pm.subdivide_depth = 64
	sea.mesh = pm
	# 0.2.74: its own shader: clear turquoise shallows to deep blue by how far out it is (assets/world/sea_dist.png),
	# swell lines running in, the waterline lapping up and back the beach, foam at the edge
	sea_mat = ShaderMaterial.new()
	sea_mat.shader = load("res://shaders/sea.gdshader")
	sea_mat.set_shader_parameter("ripple_tex", rt)
	sea_mat.set_shader_parameter("foam_tex", ft)
	if ResourceLoader.exists(WorldDef.file("res://assets/world/sea_dist.png")):
		var sd: Texture2D = load(WorldDef.file("res://assets/world/sea_dist.png"))
		var so := WorldDef.sea_origin()
		sea_mat.set_shader_parameter("dist_tex", sd)
		sea_mat.set_shader_parameter("dist_rect", Vector4(so.x, so.y, sd.get_width() * 10.0, sd.get_height() * 10.0))
	sea.material_override = sea_mat
	sea.position = Vector3(7040, 0.1, -960)
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sea)
	# 0.2.102: the island's sea moves: 3D waves and surf (scripts/world/ocean.gd); the flat sheet stays for the Tweed
	if WorldDef.tropic() and OS.get_environment("OCEAN_OFF") == "" and ResourceLoader.exists(WorldDef.DIR + "sea_depth.png"):
		var oc := Ocean.new()
		oc.name = "Ocean"
		add_child(oc)
		oc.setup(self, sea_mat)
		sea.visible = false
	# 0.2.86: floods (storms lift the river over the flood plain; the Forge can hold it)
	floods = Floods.new()
	floods.name = "Floods"
	add_child(floods)
	floods.setup(self)

## 0.2.92: the little waves running up the beaches (scripts/world/swash.gd): Terrain3D makes its shader a frame after
## it's in the tree, and the swash goes into that
func _swash_later() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(terrain) or sea_mat == null: return
	var ok := Swash.apply(self, terrain.material, sea_mat.get_shader_parameter("foam_tex"))
	if ok: print("swash: on")
	if FarCanopy.apply(self, terrain.material): print("far canopy: on")
	if WorldDef.tropic() and Caustics.apply(terrain.material):
		print("caustics: on")
		var tm := Timer.new()          # the light on the sea floor follows the sun and the cloud
		tm.wait_time = 2.0
		tm.autostart = true
		tm.timeout.connect(func(): if is_instance_valid(terrain): Caustics.update(terrain.material))
		add_child(tm)
		Caustics.update(terrain.material)

# ---------------------------------------------------------------- hud
func _build_hud() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	hud = Label.new()
	hud.position = Vector2(14, 10)
	hud.add_theme_font_size_override("font_size", 15)
	hud.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	hud.add_theme_constant_override("outline_size", 4)
	cl.add_child(hud)
	if OS.get_environment("NO_SCOPE") == "":
		var scope := ScopeView.new()
		cl.add_child(scope)
		player.scope_view = scope
	combat_hud = CombatHUD.new()
	cl.add_child(combat_hud)
	combat_hud.setup(self)
	# 0.2.111: the white key list along the bottom left is gone (the user asked); the keys are in the field guide (J)
	# and the pause menu's Settings > Controls

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("debug"):
		show_debug = not show_debug

var _coll_tgt: Node3D = null
func _process(_dt: float) -> void:
	if not Prof.vp_rid.is_valid():
		Prof.vp_rid = get_viewport().get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(Prof.vp_rid, true)
	Prof.frame()
	var _pt := Prof.t()
	_npc_director(_dt)
	Prof.add("npc director", _pt)
	var cam := get_viewport().get_camera_3d()
	if cam:
		_pt = Prof.t()
		veg.update(cam.global_position, 1 if (buildings and buildings.fast) else 3)     # 0.2.61: one cell a frame when driving fast
		Prof.add("plants", _pt)
		var tgt: Node3D = forge.cam if forge.active else (player.vehicle if is_instance_valid(player.vehicle) else player)
		collision_centre = tgt.global_position
		# the terrain only has collision round its target: never leave that on a car that's been swapped or freed
		# (0.2.51: after DRIVE IT nothing had ground under it)
		if tgt != _coll_tgt:
			_coll_tgt = tgt
			terrain.set_collision_target(tgt)
	var s := "WASTELAND  v%s  ·  %s" % [Boot.version, "creative" if Settings.creative() else "survival"]
	if sky:
		s += "  ·  %s %s" % [sky.clock(), sky.weather if sky.weather != "clear" else ""]
	if buildings and player:
		var tn: String = buildings.town_at(player.global_position.x, player.global_position.z, 1600.0)
		if tn != "": s += "  ·  " + tn
	if Boot.patches_loaded.size():
		s += "  ·  %d patches" % Boot.patches_loaded.size()
	if player.vehicle:
		s += "\n%s  %d km/h" % [player.vehicle.gear_name(), roundi(player.vehicle.speedo_kmh())]
	if show_debug or Settings.get_v("show_fps"):
		var p: Vector3 = player.global_position if not player.vehicle else player.vehicle.global_position
		s += "\n%d fps · x %.0f z %.0f · h %.1f m" % [Engine.get_frames_per_second(), p.x, p.z, p.y]
	if show_debug:
		# 0.2.100: where the frame goes (Prof.perf: the last 120 frames)
		var pf := Prof.perf()
		if not pf.is_empty():
			s += "\nframe %.1f ms · scripts %.1f · physics %.1f · renderer %.1f · graphics card %.1f ms · held back by the %s · %d draws" % [
				pf.frame_ms, pf.process_ms, pf.physics_ms, pf.render_cpu_ms, pf.gpu_ms, pf.limit,
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)]
	hud.text = s
