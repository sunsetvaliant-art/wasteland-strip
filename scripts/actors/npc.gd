class_name NPC
extends CharacterBody3D
## Zombies and scavs.
##   Zombie: slow, tanky, arms out, shambling. Wanders until it sees you or hears something (gunfire, engines,
##           running), then comes for you and swings. Headshots drop it; anything less and it keeps coming, minus bits.
##   Scav:   armed and wary. Patrols its camp. Seeing you fills a suspicion meter (crouching, distance and cover slow it):
##           "?" it stops and stares, then comes to look; "!" it shouts to the others close by (0.2.120: the whistle's gone),
##           and they fight: keep their distance, shoot in bursts, close in with shotguns, hunt where you were last seen.
## Both ragdoll when they die, lose limbs to big hits, and turn to paste under a car.

## 0.2.61: every zombie body back in (their stray collision is stripped on load and from the gore copy since 0021), plus
## three new ones; the hollow walker turns up most. Weighted by repeats.
## 0.2.74: present-day people only. The WWII soldier, the stylised ones, the white walker and the hazmat suit are out
## (their clips still feed the animation pool).
const ZOMBIE_MODELS := ["zombie_hollow", "zombie_hollow", "zombie_mx", "zombie_mx", "zombie_fuse", "zombie_female", "zombie_female",
	# 0.2.75: and the MakeHuman people, turned (Outfit.MH_PEOPLE): every sort of person, in everyday clothes
	"mh_m_young", "mh_m_mid", "mh_m_old", "mh_m_lean", "mh_m_african", "mh_m_asian", "mh_f_young", "mh_f_mid", "mh_f_african",
	"mh_f_asian", "mh_f_old",
	# 0.2.130: four more from Sketchfab (CC-BY, assets/characters/ZOMBIES_0130.txt), in their own clothes
	"zombie_detective", "zombie_jonatan", "zombie_police", "zombie_scary"]
## Load every body on a worker thread at the start, so the first of each kind doesn't hitch the game when it walks in
## Loaded up front and held. 0.2.75: these used to be threaded loads, but a plain load() of a model still loading on a
## thread (the player's own body, the clothes shells) deadlocks under Vulkan: the game froze after Play
static var _held: Array = []
static func preload_models() -> void:
	var seen := {}
	for k in ZOMBIE_MODELS + SCAV_MODELS:
		if seen.has(k): continue
		seen[k] = true
		var p := Rig.path_of(k)
		if ResourceLoader.exists(p): _held.append(load(p))
		Rig.warm_lib(k)
const ZOMBIE_SETS := ["zombie_a", "zombie_b", "zombie_c"]
const SCAV_MODELS := ["scav_hooded", "mh_m_young", "mh_m_mid", "mh_m_lean", "mh_m_african", "mh_m_asian", "mh_f_young", "mh_f_african", "mh_f_asian"]
const SCAV_GUNS := ["slr", "enfield", "rem870", "python", "dbshotgun", "sawnoff", "hunter", "magnum45", "ak47", "mini14", "win1873", "mosin", "m1911"]
const LAYER := 1 << 2

var kind := "zombie"
var model_key := ""
var look_seed := 0               # 0.2.75: picks their clothes and build (sent over LAN, so everyone sees the same)
var rig: Rig
var shape: CollisionShape3D
var hp := 160.0
var dead := false
var state := "idle"
var home := Vector3.ZERO
var goal := Vector3.ZERO
var goal_t := 0.0
var face_dir := Vector3.FORWARD
var move_speed := 0.0
var last_seen := Vector3.ZERO
var lost_t := 0.0
var suspicion := 0.0
var vis := 0.0
# 0.2.120 (stealth and aim): how dark it is where you are, to these eyes (0 seen plain .. 1 a shape in the black);
# how settled its aim is on you (1 just spotted you, shaky .. 0.15 settled in); where its aim's wandered to; the
# muzzle flash of your last shot (it gives you away in the dark); its share of the work in a fight
var dark_k := 0.0
var aim_err := 1.0
var _aim_off := Vector3.ZERO
var _flash_t := 0.0
var hp_max := 0.0
## 0.2.148: the dev room's zombies (DevRoom): one that never dies (its limbs still come off; its head stays on), one
## whose swings land on nothing, one that stands where it is
var dev_immortal := false
var dev_harmless := false
var dev_hold := false
var dev := false              # in the dev room (it's 250 m over the map: the buildings under it aren't its)
var flanker := false
var _flank_side := 1.0
var see_t := 0.0
var react_t := 0.0
var attack_t := 0.0
var swing_t := -1.0
var stagger := 0.0
var _mask0 := 1 | (1 << 2)
var knock_t := 0.0             # kicked: flying backwards, not walking
var breed := "walker"          # walker, runner (quick and frail), brute (slow, huge, hits like a truck)
var hit_dmg := 1.0
var groan_t := 3.0
var avoid := Vector3.ZERO
var avoid_t := 0.0
var limp := 0.0
var gait := 1.0
var gun: Gun
var anim_set := "unarmed"
var swing_len := 1.2
var burst := 0
var pausing := false
var patrol_r := 22.0
var look_turn := 0.0
var burst_t := 0.0
var ragdoll: Ragdoll
var label: Label3D
var voice: AudioStreamPlayer3D
var reach_l: Node3D
var reach_r: Node3D
var corpse_dmg := {}
var main
var player                 # the nearest player (you, or someone on the LAN when you're hosting)
# 0.2.129: the scavs' behaviour tree (scripts/ai/scav_brain.gd) and what it keeps
static var _scav_tree: BT.BTNode
var hit_at := -100.0
var cover_hold := 0.0
var cover_pt := Vector3.INF
var cover_until := 0.0
var regroup_to: Node3D
var bt_trace: Array = []
var puppet := false        # LAN client: a copy of the host's NPC that follows its snapshots
var net_id := 0
var puppet_gun := ""
var _net_pos := Vector3.ZERO
var _net_vel := Vector3.ZERO
var _net_yaw := 0.0
var _pick_t := 0.0

func _ready() -> void:
	main = get_tree().current_scene
	player = main.player if main and "player" in main else null
	add_to_group("npcs")
	add_to_group(kind + "s")
	collision_layer = LAYER
	collision_mask = 1 | LAYER
	floor_max_angle = deg_to_rad(55)
	floor_snap_length = 0.5
	shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.75
	shape.shape = cap
	shape.position.y = 0.875
	add_child(shape)
	rig = Rig.new()
	add_child(rig)
	if model_key == "":
		model_key = (ZOMBIE_MODELS if kind == "zombie" else SCAV_MODELS).pick_random()
	var _pt := Prof.t()
	rig.load_model(model_key)
	Prof.add("npc model", _pt)
	if kind == "zombie":
		# 0.2.148 (the user: "when a zombie walks up to you, they duck and bow and go off centre as per their
		# animations... keeps their spine straight and they just use their arms"): a swing or a scream is only its
		# arms and head; the legs, hips and spine stay its stand's or walk's, under it and facing you
		rig.legs_under = true
		rig.body_under = true
		rig.under_only = ["Zombie_Scratch", "zombie_soldier__zombie_02_Attack", "hollow__Zombie_Scream", "Punch_Forward_with_Both_Fists"]
	# 0.2.75: dressed: everyday clothes, filthy and bloody on a zombie; their own height and build
	if look_seed == 0: look_seed = randi() | 1
	_pt = Prof.t()
	if Outfit.dresses(model_key):
		var lr := RandomNumberGenerator.new()
		lr.seed = look_seed
		rig.dress(Outfit.random_look(lr, Outfit.is_female(model_key), kind == "zombie"))
	Prof.add("npc clothes", _pt)
	voice = AudioStreamPlayer3D.new()
	voice.position.y = 1.6
	voice.unit_size = 5.0
	voice.max_distance = 70.0
	if kind == "zombie":
		# zombies were far too loud: quieter, shorter reach, and the groans a bit less often
		voice.unit_size = 2.2
		voice.volume_db = -9.0
		voice.max_distance = 35.0
	add_child(voice)
	home = global_position
	goal = home
	face_dir = -global_transform.basis.z
	_pt = Prof.t()
	if kind == "zombie":
		_setup_zombie()
	else:
		_setup_scav()
	Prof.add("npc setup", _pt)

func _setup_zombie() -> void:
	hp = randf_range(150.0, 210.0)
	anim_set = ZOMBIE_SETS.pick_random()
	# a little grey-green on the real zombie skins; a lot on a survivor who's turned
	var strong: bool = not model_key.begins_with("zombie") and not Outfit.is_mh(model_key)
	# (a MakeHuman person's dead skin is the shader's "pale"; the cast over the lot stays light)
	rig.tint(Color(0.74, 0.82, 0.68) if strong else Color(0.92, 0.95, 0.9), 0.95)
	# 0.2.122: upright, Dead Island style: the stoop taken out of the walk (the swing goes where you aim it), the head
	# lolled over to one side instead
	# 0.2.131 (the melee spec): stood right up (a few degrees of stoop left in), the head over a little (about 6
	# degrees, was up to 22), one shoulder dropped, and the arms come up toward you when it's after you (_animate)
	rig.mods.upright = 1.0
	rig.mods.lean_keep = randf_range(0.09, 0.17)
	var side := -1.0 if randf() < 0.5 else 1.0
	rig.mods.head_tilt = Vector2(side * randf_range(0.08, 0.13), randf_range(-0.06, 0.06))
	rig.mods.shoulder_roll = -side * randf_range(0.11, 0.17)
	gait = randf_range(0.8, 1.15)
	limp = randf_range(0.0, 0.4)
	var roll := randf()
	if roll < 0.08:
		breed = "runner"
		anim_set = "zombie_c"
		hp *= 0.6
		gait = randf_range(1.0, 1.15)
		limp = 0.0
	elif roll < 0.14:
		breed = "brute"
		anim_set = "zombie_a"
		hp *= 2.6
		gait = 0.8
		hit_dmg = 1.9
		scale = Vector3.ONE * 1.16
	rig.anim.speed_scale = 1.0
	hp_max = hp

func _setup_scav() -> void:
	hp = 100.0
	gun = Gun.new()
	add_child(gun)
	gun.setup(puppet_gun if puppet_gun != "" else SCAV_GUNS.pick_random(), self)
	gun.reserve = 9999
	# (0.2.75: a scav's gun is up to 18 meshes; their shadows were most of a scav's draw calls)
	for g in gun.find_children("*", "GeometryInstance3D", true, false):
		(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gun.excludes = [get_rid()]
	gun.top_level = true
	label = Label3D.new()
	label.position.y = 2.15
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 72
	label.outline_size = 14
	label.no_depth_test = true
	label.fixed_size = true
	label.pixel_size = 0.0009
	add_child(label)
	state = "patrol"

# ---------------------------------------------------------------- brain
var _lod_acc := 0.0
var _lod_phase := randi() % 3
var _step_k := 1.0                # 0.2.99: physics steps this tick stands for (the slide moves that much further)

func _physics_process(dt: float) -> void:
	var _pt := Prof.t()
	_physics_process_inner(dt)
	Prof.add("npcs", _pt)

func _physics_process_inner(dt: float) -> void:
	if dead:
		return
	if bleed_t > 0.0: _bleed(dt)
	if dead:
		return
	if shock_t > 0.0:
		_shock_tick(dt)
		return
	if down_t > 0.0:
		_down_tick(dt)
		return
	if stag:
		_stag_follow(dt)
		return
	if rise_t > 0.0:
		# coming back up off the floor: stiff as a board, then it's after you again
		rise_t -= dt
		if not _rise_clip:
			rig.rotation.x = -PI / 2 * smoothstep(0.0, 1.0, clampf(rise_t / 0.9, 0.0, 1.0))
		else:
			_animate(dt)          # keeps the clip turning over
		velocity = Vector3.ZERO
		if rise_t <= 0.0:
			rig.rotation.x = 0.0
			stagger = 0.4
		return
	if puppet:
		_puppet_step(dt)
		return
	if ride_car != null:
		_ride_tick(dt)
		return
	_pick_t -= dt
	if _pick_t <= 0.0 and main and main.net and main.net.online():
		_pick_t = 0.5
		var best = main.player
		var bd := 1e12
		for pl in main.net.all_players():
			if is_instance_valid(pl) and not pl.dead:
				var dd := global_position.distance_squared_to(pl.global_position)
				if dd < bd:
					bd = dd
					best = pl
		player = best
	var pd: float = 1e9 if player == null else global_position.distance_to(player.global_position)
	var far: bool = pd > 160.0
	# 0.2.99: physics runs at 120 a second (for the cars), and at 25 fps that's five steps a frame: every NPC thought,
	# cast its rays and slid five times a frame (4-8 ms of the frame in the user's bug reports). Now each one ticks at
	# 60 a second within 15 m of you, 30 out to 60 m, 15 beyond (the steps between do nothing), staggered so they
	# don't all land on the same step; a tick moves it as far as the steps it skipped
	var rate := 60.0 if pd < 15.0 else (30.0 if pd < 60.0 else 15.0)
	_lod_acc += dt
	if _lod_acc < 1.0 / rate - 0.0001 or (_lod_acc < 2.0 / rate and (Engine.get_physics_frames() + _lod_phase) % 2 != 0 and rate < 60.0):
		return
	dt = minf(_lod_acc, 0.25)
	_lod_acc = 0.0
	_step_k = dt / get_physics_process_delta_time()
	_check_cars()
	if dead:
		return
	_power_lod(pd)
	if not far:
		_perceive(dt)
	_think(dt)
	if dev_hold: move_speed = 0.0
	_move(dt)
	_animate(dt)

# ---------------------------------------------------------------- 0.2.90: riding in a car (bandit patrols)
var ride_car = null
var ride_seat := 0
var bandit := false

func ride(c, i: int) -> void:
	ride_car = c
	ride_seat = i
	c.set_occupant(i, self)
	shape.disabled = true
	add_collision_exception_with(c)
	c.add_collision_exception_with(self)
	if gun: gun.visible = i != 2

func dismount() -> void:
	var c = ride_car
	if c == null: return
	ride_car = null
	if is_instance_valid(c):
		if c.occupant(ride_seat) == self: c.set_occupant(ride_seat, null)
		var side := -1.0 if ride_seat == 0 else 1.0
		var spot: Vector3 = (c as Node3D).global_transform * Vector3(side * 1.6, 0.0, 0.0)
		if ride_seat == 2: spot = (c as Node3D).global_transform * Vector3(0.0, 0.0, float(c.seat_local(2).z) - 1.8)
		global_position = Vector3(spot.x, main.height_at(spot.x, spot.z) + 0.1, spot.z)
		get_tree().create_timer(0.8).timeout.connect(func():
			if is_instance_valid(self) and is_instance_valid(c):
				remove_collision_exception_with(c); c.remove_collision_exception_with(self))
	shape.disabled = false
	if gun: gun.visible = true
	home = global_position
	velocity = Vector3.ZERO

func _ride_tick(dt: float) -> void:
	var c = ride_car
	if not is_instance_valid(c):
		ride_car = null
		shape.disabled = false
		return
	var cb: Basis = (c as Node3D).global_basis
	var feet: Vector3 = c.seat_world(ride_seat)
	if ride_seat != 2: feet += cb.y * (0.75 - 1.62)
	global_position = feet
	velocity = Vector3.ZERO
	var fwd := cb.z
	if ride_seat == 2 and c.mount: fwd = -(c.mount.gun.muzzle.global_basis.z)
	if state == "combat" and player: fwd = (_target_pos() - global_position)
	fwd.y = 0.0
	if fwd.length() > 0.01:
		face_dir = fwd.normalized()
		rotation.y = atan2(-face_dir.x, -face_dir.z)
	# the eyes still work from the car: they see you as the scavs do (cover, crouching, the dark), a little further
	see_t -= dt
	if see_t <= 0.0 and player:
		_perceive(0.15)
		see_t = 0.2
	_settle_aim(dt)
	if vis > 0.0:
		suspicion = min(suspicion + vis * 1.0 * dt, 1.2)
		last_seen = _target_pos()
	else:
		suspicion = max(suspicion - dt * 0.08, 0.0)
	if state == "combat" and suspicion < 0.3: state = "patrol"
	rig.locomote("unarmed" if ride_seat != 2 else "rifle", 0.0, false, 0.0)
	if gun and ride_seat != 2:
		gun.global_transform = Transform3D(cb, global_position + cb.y * 1.0)

## What can it see of you right now (0..1)
func _perceive(dt: float) -> void:
	see_t -= dt
	if see_t > 0.0:
		return
	see_t = 0.15
	vis = 0.0
	var p = player
	if p == null or p.dead:
		return
	var tgt: Vector3 = p.global_position + Vector3(0, 1.2 if not p.crouching else 0.8, 0)
	var in_car: bool = p.vehicle != null
	if in_car:
		tgt = p.vehicle.global_position + Vector3(0, 1.0, 0)
	var eye := global_position + Vector3(0, 1.6, 0)
	var to := tgt - eye
	var d := to.length()
	var rng := 32.0 if kind == "zombie" else (130.0 if ride_car else 75.0)
	if in_car: rng *= 2.0
	# 0.2.120: the dark. Past dusk you're a shape at best, seen only close, unless something lights you up: a car's
	# lights, the torch on your gun, the flash of your shots
	_flash_t = maxf(_flash_t - 0.15, 0.0)
	dark_k = 0.0
	if SkyCycle.inst:
		dark_k = clampf((SkyCycle.inst.night - 0.15) / 0.7, 0.0, 1.0) * (1.0 - _lit(p, in_car))
	rng *= lerpf(1.0, 0.28, dark_k)
	if d > rng:
		return
	var fwd := face_dir.normalized()
	var ang := rad_to_deg(fwd.angle_to(Vector3(to.x, 0, to.z).normalized()))
	var fov := 140.0 if kind == "zombie" else 150.0
	var close := d < 3.5
	if ang > fov * 0.5 and not close:
		return
	var ex: Array = [get_rid(), p.get_rid()]
	if in_car: ex.append(p.vehicle.get_rid())
	var q := PhysicsRayQueryParameters3D.create(eye, tgt, 1, ex)
	if not get_world_3d().direct_space_state.intersect_ray(q).is_empty():
		return
	var stance := 1.0
	if p.crouching: stance = 0.38
	elif Input.is_action_pressed("sprint") and p.velocity.length() > 3.0: stance = 1.35
	if in_car: stance = 2.2
	if p.velocity.length() < 0.3 and not in_car: stance *= 0.7      # keeping still helps
	# 0.2.90: cover (in the cane, the scrub, long grass) hides you, crouched far better; the dark hides you unless
	# you've a light on
	if not in_car and main and main.get("veg") and main.veg.has_method("cover_at"):
		var cv: float = main.veg.cover_at(p.global_position.x, p.global_position.z)
		stance *= lerpf(1.0, 0.18 if p.crouching else 0.55, cv)
	stance *= lerpf(1.0, 0.35, dark_k)
	var periph: float = 1.0 if ang < fov * 0.3 else (0.55 if dark_k < 0.5 else 0.3)      # (the corner of the eye's no good in the dark)
	vis = clamp(pow(1.0 - d / rng, 0.6) * stance * periph, 0.0, 1.0)
	if close: vis = max(vis, lerpf(0.8, 0.35, dark_k))

## How lit up you are (0 nothing .. 1 plain to see in the dark)
func _lit(p, in_car: bool) -> float:
	if in_car:
		var v = p.vehicle
		return 1.0 if v.get("lights") != null and not (v.lights as Array).is_empty() and (v.lights[0] as Node3D).visible else 0.15
	if _flash_t > 0.0: return 1.0
	var g = p.gun() if p.has_method("gun") else null
	if g and is_instance_valid(g) and g.light and g.light.visible and not p.holstered: return 0.9
	return 0.0

## 0.2.120: its aim on you: settles in while it can see you (quicker the better it sees you), goes back to shaky
## when it loses you
func _settle_aim(dt: float) -> void:
	if vis > 0.0:
		aim_err = move_toward(aim_err, 0.15, dt * (0.2 + vis * 0.35))
	else:
		aim_err = move_toward(aim_err, 1.0, dt * 0.25)
	if player and player.velocity.length() > 4.5: aim_err = maxf(aim_err, 0.35)       # running: hard to stay on

## How much wider than its best it shoots right now (bandit gunners use it too)
func spread_k() -> float:
	return (1.0 + aim_err * 2.5) * (1.0 + dark_k * 1.6) * lerpf(1.8, 1.0, clampf(vis * 1.6, 0.0, 1.0))

## Where its aim's wandered to, off the point it means to hit: a near miss more often than not until it settles
func aim_wander(d: float) -> Vector3:
	var r := Vector3(randf_range(-1, 1), randf_range(-0.6, 0.6), randf_range(-1, 1))
	_aim_off = _aim_off * 0.55 + r * (aim_err * 0.9 + dark_k * 0.6 + 0.08)
	return _aim_off * clampf(d / 20.0, 0.5, 2.2)

func hear(pos: Vector3, loud: float, what: String, source: Node) -> void:
	if dead:
		return
	if kind == "zombie":
		if state != "chase" and loud > 0.05:
			state = "investigate"
			goal = pos + Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
			goal_t = 25.0
	else:
		if what == "gunshot" and source == player:
			_flash_t = 1.4         # the flash: they can see where that came from for a moment
		if what == "alarm" or (what == "gunshot" and source is NPC and source.kind == "scav"):
			# a mate's in a fight: go help
			if state != "combat":
				suspicion = max(suspicion, 0.85)
				last_seen = pos
				state = "search"
				lost_t = 0.0
				goal = pos
				goal_t = 30.0
		elif what == "gunshot" or loud > 0.4:
			suspicion = max(suspicion, 0.4 + loud * 0.5)
			if state in ["patrol", "suspicious"]:
				state = "search"
				goal = pos
				goal_t = 20.0
				last_seen = pos
		elif loud > 0.15 and state == "patrol":
			suspicion = max(suspicion, 0.36)
			last_seen = pos
			state = "suspicious"

func _think(dt: float) -> void:
	attack_t = max(attack_t - dt, 0.0)
	stagger = max(stagger - dt, 0.0)
	goal_t -= dt
	if kind == "zombie":
		_think_zombie(dt)
	else:
		_think_scav(dt)

func _target_pos() -> Vector3:
	if player == null:
		return global_position
	return player.vehicle.global_position if player.vehicle else player.global_position

func _think_zombie(dt: float) -> void:
	groan_t -= dt
	if groan_t <= 0.0:
		groan_t = randf_range(7.0, 16.0) if state != "chase" else randf_range(3.5, 7.0)
		_say("zgroan_%d" % (randi() % 8) if randf() < 0.8 else "zbreath_%d" % (randi() % 2))
	if vis > 0.12 and player and not player.dead:
		if state != "chase" and randf() < 0.6 and not crawler:
			rig.act(Rig.SETS[anim_set].get("spot", ""), 1.2)
			stagger = 1.2
			_say("zattack_%d" % (randi() % 3))
			# the scream brings the others
			for n in get_tree().get_nodes_in_group("zombies"):
				if n != self and is_instance_valid(n) and not n.dead and n.state != "chase" and n.global_position.distance_to(global_position) < 28.0:
					n.state = "investigate"
					n.goal = _target_pos() + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
					n.goal_t = 25.0
		state = "chase"
		last_seen = _target_pos()
		lost_t = 0.0
	match state:
		"idle":
			move_speed = 0.0
			if goal_t <= 0.0:
				state = "wander"
				goal = home + Vector3(randf_range(-18, 18), 0, randf_range(-18, 18))
				goal_t = randf_range(8.0, 20.0)
		"wander", "investigate":
			var zs: Dictionary = Rig.SETS[anim_set]
			move_speed = float(zs.get("wander_speed", 0.55)) * gait if state == "wander" else float(zs.get("wander_speed", 0.55)) * 1.4 * gait
			if _flat_dist(goal) < 1.5 or goal_t <= 0.0:
				state = "idle"
				goal_t = randf_range(3.0, 9.0)
		"chase":
			var tp := _target_pos()
			# you went into a building it was chasing you to: it knows where you went and follows you in, through
			# the doors and up the stairs (Buildings.route), for a good while before it gives up
			var inside := Buildings.inst != null and not dev and Buildings.inst.lot_at(tp, 0.5) >= 0
			if vis > 0.0:
				last_seen = tp
				lost_t = 0.0
			else:
				lost_t += dt
				if inside and _flat_dist(tp) < 45.0 and lost_t < 40.0:
					last_seen = tp
			goal = last_seen
			var d := _flat_dist(tp)
			var reach := 2.4 if (player and player.vehicle) else 1.35
			if d < reach and vis > 0.0 and _can_reach(tp):
				move_speed = 0.0
				face_dir = (tp - global_position).normalized()
				if attack_t <= 0.0:
					var clip: String = Rig.SETS[anim_set].get("attack", "Punch_Forward_with_Both_Fists")
					if crawler: swing_len = rig.act_seg(clip, 0.6, 1.9, 1.8, 0.1)      # an arm thrown out at your ankles
					else: swing_len = rig.act(clip, 1.3)
					attack_t = max(swing_len, 1.2) + 0.3
					swing_t = 0.0
					_say("zattack_%d" % (randi() % 3))
			else:
				var zs: Dictionary = Rig.SETS[anim_set]
				move_speed = float(zs.get("chase_speed", 1.25)) * gait
				if d < 6.0 and zs.has("close_speed"):
					move_speed = float(zs.close_speed) * gait      # the last few metres at a run
				# after dark they're quicker and they don't give up
				if SkyCycle.inst and SkyCycle.inst.night > 0.5:
					move_speed *= 1.1
				if lost_t > (40.0 if inside else 12.0):
					state = "wander"
					goal_t = 15.0
	# the swing lands partway through the punch
	if swing_t >= 0.0:
		swing_t += dt
		if swing_t > swing_len * 0.45:
			swing_t = -1.0
			if dev_harmless: pass
			elif player and not player.dead and _flat_dist(_target_pos()) < 2.0 and player.vehicle == null and _can_reach(_target_pos()):
				player.take_damage(randf_range(14.0, 22.0) * hit_dmg * (0.45 if crawler else 1.0), global_position)
				# sometimes it gets hold of you (a crawler only now and then: an ankle)
				if player.get("melee") and randf() < (0.08 if crawler else (0.5 if breed == "brute" else 0.22)): player.melee.grabbed(self)
			elif player and player.vehicle and _flat_dist(_target_pos()) < 3.0:
				_say("hit_metal")
				player.vehicle.apply_central_impulse((player.vehicle.global_position - global_position).normalized() * 120.0)

## Can it actually get its hands on you: about the same height (not the floor below or above) and nothing in the
## way (a wall, a window frame). 0.2.59: zombies were grabbing through walls and up through floors
var _reach_t := 0.0
var _reach_ok := false
func _can_reach(tp: Vector3) -> bool:
	if absf(tp.y - global_position.y) > 1.5: return false
	var now := Time.get_ticks_msec() / 1000.0
	if now - _reach_t < 0.25: return _reach_ok
	_reach_t = now
	var from := global_position + Vector3(0, 1.3, 0)
	var to := tp + Vector3(0, 1.2, 0)
	var ex: Array[RID] = [get_rid()]
	if player and player is CollisionObject3D: ex.append((player as CollisionObject3D).get_rid())
	if player and player.get("vehicle") and player.vehicle is CollisionObject3D: ex.append((player.vehicle as CollisionObject3D).get_rid())
	var q := PhysicsRayQueryParameters3D.create(from, to, 1, ex)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	_reach_ok = hit.is_empty()
	return _reach_ok

func _think_scav(dt: float) -> void:
	# suspicion: seeing you fills it, losing you drains it
	if vis > 0.0:
		suspicion = min(suspicion + vis * (1.7 if state in ["search", "combat"] else 1.1) * dt, 1.2)
		last_seen = _target_pos()
	else:
		suspicion = max(suspicion - dt * (0.06 if state == "combat" else 0.12), 0.0)
	if suspicion >= 1.0 and state != "combat":
		_alert()
	if OS.get_environment("NPC_BT_OFF") == "":
		if _scav_tree == null: _scav_tree = ScavBrain.build()
		bt_trace.clear()
		_scav_tree.tick(self, dt)
		_scav_label()
		return
	match state:
		"patrol":
			# walk to a spot round the camp, or stop a while and have a look about
			if goal_t <= 0.0 or (not pausing and _flat_dist(goal) < 1.2):
				pausing = randf() < 0.45
				if pausing:
					goal = global_position
					goal_t = randf_range(3.0, 9.0)
					look_turn = randf_range(-1.2, 1.2)
				else:
					goal = home + Vector3(randf_range(-patrol_r, patrol_r), 0, randf_range(-patrol_r, patrol_r))
					goal_t = randf_range(10.0, 25.0)
			move_speed = 0.0 if pausing else 1.3
			if pausing:
				face_dir = Basis(Vector3.UP, look_turn * dt * 0.4) * face_dir
			if suspicion > 0.35:
				state = "suspicious"
				goal_t = 4.0
				rig.act("Alert_Quick_Turn_Right", 1.4)
		"suspicious":
			move_speed = 0.0
			face_dir = (last_seen - global_position).normalized()
			if goal_t <= 0.0:
				if suspicion > 0.45:
					state = "search"
					goal = last_seen
					goal_t = 20.0
				elif suspicion < 0.15:
					state = "patrol"
		"search":
			move_speed = 2.0 if suspicion > 0.6 else 1.3
			if _flat_dist(goal) < 2.0:
				move_speed = 0.0
				face_dir = Basis(Vector3.UP, sin(Time.get_ticks_msec() * 0.0012) * 1.6) * face_dir
			if goal_t <= 0.0:
				state = "patrol"
				suspicion = min(suspicion, 0.5)
				goal = home
		"combat":
			_combat(dt)
	_scav_label()

func _scav_label() -> void:
	if label:
		if state == "combat":
			label.text = "!"
			label.modulate = Color(1, 0.2, 0.15)
		elif suspicion > 0.12:
			label.text = "?"
			label.modulate = Color(1, 0.85, 0.2, clamp(suspicion * 1.5, 0.3, 1.0))
		else:
			label.text = ""

func _alert() -> void:
	state = "combat"
	react_t = randf_range(0.6, 1.2) + dark_k * 0.8
	aim_err = 1.0
	_aim_off = Vector3.ZERO
	flanker = (get_instance_id() / 7) % 3 == 0
	_flank_side = 1.0 if (get_instance_id() / 13) % 2 == 0 else -1.0
	suspicion = 1.0
	lost_t = 0.0
	# 0.2.120: no whistle (the user: "about 6 million decibel"; it called every scav for 140 m): it calls out to the
	# ones close by instead (in shouting distance), and the shooting brings the rest
	Hearing.emit(get_tree(), global_position, 35.0, "alarm", self)

func _combat(dt: float) -> void:
	var tp := _target_pos()
	var d := _flat_dist(tp)
	var aim_pt: Vector3 = tp + Vector3(0, 1.25 if player and not player.crouching else 0.85, 0)
	if player and player.vehicle: aim_pt = player.vehicle.global_position + Vector3(0, 1.1, 0)
	_settle_aim(dt)
	if hp_max <= 0.0: hp_max = maxf(hp, 1.0)
	var want_lo := 8.0 if gun.def.pellets == 1 else 3.0
	var want_hi: float = min(float(gun.def.range) * 0.6, 45.0)
	# 0.2.120: badly hurt, it backs off out of it (and shoots if it gets the chance)
	var hurt := hp < hp_max * 0.35
	if vis > 0.0:
		lost_t = 0.0
		last_seen = tp
		face_dir = (tp - global_position).normalized()
		if hurt:
			if goal_t <= 0.0 or _flat_dist(goal) < 1.5:
				var away := (global_position - tp)
				away.y = 0.0
				goal = global_position + (away.normalized() if away.length() > 0.1 else -face_dir).rotated(Vector3.UP, randf_range(-0.8, 0.8)) * 14.0
				goal_t = 5.0
			move_speed = 2.6
		elif d > want_hi:
			goal = tp
			move_speed = 2.4
		elif d < want_lo:
			goal = global_position + (global_position - tp).normalized() * 4.0
			move_speed = 1.6
		elif flanker:
			# 0.2.120: one in three works round your side while the others keep you busy
			if goal_t <= 0.0 or _flat_dist(goal) < 1.5:
				var from := global_position - tp
				from.y = 0.0
				var r := clampf(d, want_lo + 4.0, want_hi)
				goal = tp + from.normalized().rotated(Vector3.UP, 0.9 * _flank_side) * r
				goal_t = randf_range(4.0, 7.0)
			move_speed = 2.2
		else:
			# side-step every so often so it's not a shooting gallery
			if goal_t <= 0.0:
				var side := face_dir.cross(Vector3.UP).normalized() * (1.0 if randf() < 0.5 else -1.0)
				goal = global_position + side * randf_range(2.0, 5.0)
				goal_t = randf_range(2.0, 4.0)
			move_speed = 1.2 if _flat_dist(goal) > 0.8 else 0.0
		react_t -= dt
		if react_t <= 0.0 and d < float(gun.def.range) * 0.9:
			_shoot(aim_pt, d)
	else:
		lost_t += dt
		# 0.2.120: lost you: a few rounds where you were (it knows roughly), then it goes to look, carefully
		if lost_t < 2.5 and not hurt and _flat_dist(last_seen) < float(gun.def.range) * 0.8:
			move_speed = 0.0
			face_dir = (last_seen - global_position).normalized()
			if lost_t > 0.4:
				aim_err = maxf(aim_err, 0.6)
				_shoot(last_seen + Vector3(0, 1.0, 0), _flat_dist(last_seen))
		else:
			goal = last_seen
			move_speed = 1.6 if not hurt else 0.0
		if lost_t > 9.0:
			state = "search"
			goal_t = 18.0
			suspicion = 0.8
	if gun.ammo <= 0 and gun.reloading <= 0.0:
		gun.start_reload()

func _shoot(aim_pt: Vector3, d: float) -> void:
	burst_t -= get_physics_process_delta_time() * _step_k        # (0.2.99: a tick can stand for several physics steps)
	if burst_t > 0.0:
		return
	var semi: bool = gun.def.action in ["semi", "revolver"]
	var pspeed: float = player.velocity.length() if player else 0.0
	var spread := (0.014 + d * 0.0004 + pspeed * 0.005) * spread_k()
	if player and player.crouching: spread *= 1.2
	var o: Vector3 = gun.muzzle.global_position
	aim_pt += aim_wander(d)
	if gun.fire(o, (aim_pt - o).normalized(), spread):
		burst += 1
		if semi and burst < randi_range(2, 4):
			burst_t = float(gun.def.interval) + randf_range(0.1, 0.35)
		else:
			burst = 0
			burst_t = randf_range(0.9, 2.2)

# ---------------------------------------------------------------- moving
func _flat_dist(p: Vector3) -> float:
	return Vector2(p.x - global_position.x, p.z - global_position.z).length()

var _route: Array = []
var _route_t := 0.0
var _stuck_t := 0.0

## Can we walk straight to q (nothing solid at knee height in between; doors count as clear, they push open)?
func _clear_to(q: Vector3) -> bool:
	# a metre up at both ends: clears beds and chairs, and runs parallel to a flight of stairs, but not a wall
	var o := global_position + Vector3(0, 1.0, 0)
	var t := q + Vector3(0, 1.0, 0)
	var rq := PhysicsRayQueryParameters3D.create(o, t, 1, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(rq)
	return hit.is_empty() or hit.collider is BuildDoor

func _move(dt: float) -> void:
	# through a building's doors and up its stairs, when you're inside one (or it is)
	var g := goal
	if Buildings.inst and not dev and state in ["chase", "investigate", "combat"]:
		_route_t -= dt
		if _route_t <= 0.0:
			_route_t = 0.6
			_route = Buildings.inst.route(global_position, goal)
			# a fresh route starts back at the first door: skip what's already behind us (up to the waypoint we're
			# nearest, and that one too if we're on it), so we don't turn round to touch it again
			var near_i := -1; var near_d := 1e9
			for k in _route.size():
				var q: Vector3 = _route[k]
				var dd := Vector2(q.x - global_position.x, q.z - global_position.z).length() + absf(q.y - global_position.y) * 0.5
				if dd < near_d: near_d = dd; near_i = k
			# ... but only one we can actually walk straight to (the nearest can be on the other side of a wall)
			if near_i > 0 and (not _clear_to(_route[near_i]) or absf((_route[near_i] as Vector3).y - global_position.y) > 0.6): near_i = 0; near_d = 1e9
			if near_i > 0 or (near_i == 0 and near_d < 1.0):
				_route = _route.slice(near_i + (1 if near_d < 1.0 else 0))
		while not _route.is_empty():
			var q: Vector3 = _route[0]
			var here := Vector2(global_position.x, global_position.z)
			var qa := Vector2(q.x, q.z)
			var passed := false
			if _route.size() > 1:
				# already between this waypoint and the next (on the stairs past the bottom step, through the door)
				var qb := Vector2((_route[1] as Vector3).x, (_route[1] as Vector3).z)
				var seg := qb - qa
				var tt := clampf((here - qa).dot(seg) / maxf(seg.length_squared(), 0.01), 0.0, 1.0)
				var want_y := lerpf(q.y, (_route[1] as Vector3).y, tt)      # on a flight we should have climbed this far
				passed = seg.length() > 0.3 and (here - qa).dot(seg) > 0.0 and here.distance_to(qa) < seg.length() + 0.5 \
					and global_position.y > want_y - 0.8 and absf(seg.normalized().cross(here - qa)) < 0.9 and _clear_to(_route[1])
			if (here.distance_to(qa) < 0.9 and absf(q.y - global_position.y) < 1.6) or passed:
				_route.remove_at(0)
			else:
				break
		if not _route.is_empty():
			g = _route[0]
	var to := g - global_position
	to.y = 0.0
	var spd := move_speed
	if (broken.has("Lleg") or broken.has("Rleg")) and not crawler: spd *= 0.5      # 0.2.120: a broken leg: it drags itself along
	if stagger > 0.0 or swing_t >= 0.0: spd = 0.0
	knock_t = maxf(knock_t - dt, 0.0)
	balance = move_toward(balance, BALANCE, dt * 0.9)
	if gun and gun.reloading > 0.0: spd = min(spd, 1.0)
	var dir := Vector3.ZERO
	# wanting to move but not getting anywhere (a chair, a bed, the corner of a wall): steer round it for a bit
	if spd > 0.0 and to.length() > 0.4 and Vector2(velocity.x, velocity.z).length() < spd * 0.25:
		_stuck_t += dt
	else:
		_stuck_t = maxf(_stuck_t - dt * 2.0, 0.0)
	# a doorstep or the bottom of a flight of stairs left up off the ground on a slope: clamber up onto it
	var indoors := state == "chase" and not dev and Buildings.inst != null and Buildings.inst.lot_at(global_position, 0.3) >= 0
	if _stuck_t > 0.4 and (not _route.is_empty() or indoors):
		var q: Vector3 = _route[0] if not _route.is_empty() else g
		var dy := q.y - global_position.y
		if dy > 0.25 and dy < 2.2 and Vector2(q.x - global_position.x, q.z - global_position.z).length() < 1.8 and _clear_to(q):
			var fl := Vector3(q.x - global_position.x, 0, q.z - global_position.z)
			global_position += fl.limit_length(0.6)
			global_position.y = q.y + 0.08
			velocity = Vector3.ZERO
			_stuck_t = 0.0
		# wedged on furniture in a hall (the way's clear above waist height, so it isn't a wall): shove past it
		elif _stuck_t > 1.5 and _clear_to(q) and absf(dy) < 0.5:
			var fl := Vector3(q.x - global_position.x, 0, q.z - global_position.z)
			global_position += fl.limit_length(0.35)
			_stuck_t = 1.0
	if spd > 0.0 and to.length() > 0.4:
		dir = to.normalized()
		dir = _steer(dir, dt, to.length() if not _route.is_empty() and _stuck_t < 0.6 else -1.0)
		if kind == "zombie" or state != "combat" or vis <= 0.0:
			face_dir = face_dir.slerp(dir, clamp(dt * 3.0, 0.0, 1.0)) if face_dir.length() > 0.1 else dir
	if kind == "zombie" and limp > 0.0:
		spd *= 1.0 - limp * 0.5 * (0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.006 * gait))
	var grip := 2.6 if knock_t > 0.0 else 8.0      # (0.2.146: was 1.5: metres of sliding)
	velocity.x = move_toward(velocity.x, dir.x * spd, grip * dt)
	velocity.z = move_toward(velocity.z, dir.z * spd, grip * dt)
	# is there ground under it (terrain collision only exists near you)? if not, walk on the heightmap
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 1.0, global_position + Vector3.DOWN * 3.0, 1, [get_rid()])
	if space.intersect_ray(q).is_empty() and main and main.has_method("height_at"):
		global_position.x += velocity.x * dt
		global_position.z += velocity.z * dt
		global_position.y = main.height_at(global_position.x, global_position.z)
		velocity.y = 0.0
	else:
		if not is_on_floor():
			velocity.y -= 9.8 * dt
		# (0.2.99: one slide for the steps it skipped)
		if _step_k > 1.01: velocity *= _step_k
		StepUp.slide(self)
		if _step_k > 1.01: velocity = velocity / _step_k
		# leaning on a shut door pushes it open
		for ci in get_slide_collision_count():
			var col := get_slide_collision(ci).get_collider()
			if col is BuildDoor:
				(col as BuildDoor).push_open(global_position)
			elif col is Boards and kind == "zombie":
				(col as Boards).hit(dt * 9.0)          # beating on the planks
			elif col is BasePiece and kind == "zombie":
				(col as BasePiece).hit(dt * 9.0)       # ... or on what you built
	if face_dir.length() > 0.1:
		var yaw := atan2(-face_dir.x, -face_dir.z)
		rotation.y = lerp_angle(rotation.y, yaw, clamp(dt * 6.0, 0.0, 1.0))

## Whiskers: if something's in the way, pick the clearer side and hold it for a moment
## to_wp >= 0: following a building route, the next waypoint is that far: only look that far ahead (a doorway's
## frame and the walls beyond it aren't in the way), and walk into a shut door rather than round it (it pushes open)
func _steer(dir: Vector3, dt: float, to_wp := -1.0) -> Vector3:
	avoid_t -= dt
	if to_wp >= 0.0:
		avoid_t = 0.0
	if avoid_t > 0.0:
		return (dir + avoid * 1.5).normalized()
	var space := get_world_3d().direct_space_state
	var o := global_position + Vector3(0, 0.6, 0)
	var look := 1.6 if to_wp < 0.0 else clampf(to_wp - 0.1, 0.2, 1.6)
	var q := PhysicsRayQueryParameters3D.create(o, o + dir * look, 1 | LAYER, [get_rid()])
	var hit := space.intersect_ray(q)
	if hit.is_empty() or (player and hit.collider == player) or hit.collider is BuildDoor or hit.collider is Boards:
		return dir
	if to_wp >= 0.0:
		return dir          # on a route the waypoints already go round things; sliding along the wall does the rest
	for a in [0.9, -0.9, 1.6, -1.6]:
		var d2 := dir.rotated(Vector3.UP, a)
		var q2 := PhysicsRayQueryParameters3D.create(o, o + d2 * 1.8, 1 | LAYER, [get_rid()])
		if space.intersect_ray(q2).is_empty():
			avoid = d2
			avoid_t = 0.8
			return d2
	return dir

var ready_t := 0.0
func _animate(dt: float) -> void:
	var hv := Vector3(velocity.x, 0, velocity.z)
	var lv := global_transform.basis.inverse() * hv
	var ang := atan2(-lv.x, -lv.z)
	var spd := hv.length()
	# 0.2.113: feet on the ground under them (eased off at a run); a zombie shrugs its own way (its clips), so its
	# shoulders are left as they are
	rig.mods.on_ground = is_on_floor()
	rig.mods.feet_w = 1.0 - smoothstep(2.2, 4.5, spd)
	if kind == "zombie":
		rig.mods.relax_shoulders = false
		if anim_set == "zombie_crawl" and not crawler: _crawl_look()
		# 0.2.131: the arms up toward you when it's coming for you (35 degrees), a little when it's wandering, none
		# while it's in a clip of its own (a swing, a flinch, getting up) or crawling
		var want := 0.0
		if not crawler and rig.action == "":
			var after: bool = state == "chase" if not puppet else spd > 0.9
			want = 0.61 if after else (0.2 if spd > 0.1 else 0.1)
		rig.mods.arm_reach = move_toward(rig.mods.arm_reach, want, dt * 1.5)
		# (0.2.146: stumbling back the real way it's going, so its feet step back under it: the angle scaled to 0.3
		# never read as backwards, the legs walked or ran forwards while it slid back)
		rig.locomote(anim_set, spd, false, ang if knock_t > 0.0 else ang * 0.3)
		return
	# scavs: rifle set when they've got a long gun, and the gun in their hands the same way you hold yours
	var pistol: bool = gun != null and gun.def.get("pistol", false)
	rig.locomote("unarmed" if (pistol or gun == null) else "rifle", spd, false, ang)
	if gun == null:
		return
	var up := state == "combat" or (state == "suspicious" and suspicion > 0.6)
	ready_t = move_toward(ready_t, 1.0 if up else 0.0, dt * 3.0)
	var eye := rig.head_position() + global_transform.basis * Vector3(0, 0.07, -0.08)
	var look := global_transform.basis
	if player and state in ["combat", "suspicious", "search"]:
		var tp := _target_pos() + Vector3(0, 1.2 if not (player and player.crouching) else 0.8, 0)
		if player.vehicle: tp = player.vehicle.global_position + Vector3(0, 1.0, 0)
		var to := (tp - eye)
		var local := global_transform.basis.inverse() * to
		var yaw_off: float = clamp(atan2(-local.x, -local.z), -0.9, 0.9)
		var pit: float = clamp(atan2(local.y, Vector2(local.x, local.z).length()), -0.8, 0.8)
		rig.mods.look_yaw = lerpf(rig.mods.look_yaw, yaw_off, dt * 6.0)
		rig.mods.look_pitch = lerpf(rig.mods.look_pitch, pit * 0.85, dt * 6.0)
		look = global_transform.basis * Basis(Vector3.UP, yaw_off) * Basis(Vector3.RIGHT, pit)
	else:
		rig.mods.look_yaw = lerpf(rig.mods.look_yaw, 0.0, dt * 3.0)
		rig.mods.look_pitch = lerpf(rig.mods.look_pitch, -0.1, dt * 3.0)
	gun.global_transform = WeaponHold.place(gun, Transform3D(look.orthonormalized(), eye), {"low": 1.0 - ready_t, "reload": gun.reload_phase(), "ads": 0.0})
	WeaponHold.hands(rig, gun, global_transform.basis)

func _say(n: String) -> void:
	if voice.playing and (n.begins_with("zgroan") or n.begins_with("zbreath")):
		return
	voice.stream = Gun.sfx(n)
	voice.pitch_scale = randf_range(0.85, 1.12)
	voice.play()

# ---------------------------------------------------------------- getting hurt
var wear := {}                 # 0.2.119: part -> damage it's taken so far (see take_hit)
var broken := {}               # 0.2.120: "Larm"/"Rarm"/"Lleg"/"Rleg" -> true
var crawler := false           # 0.2.131: a leg broken or gone: it crawls for good
# 0.2.137: electrocuted (a shock weapon's hit that lands): its powered body locks rigid and shakes where it stands
# (Ragdoll.shock), sparks crawling over it, then it goes over and lies there a few seconds before it gets up
var shock_t := 0.0
var _zap_light: FlickerLight
static var _zap_snd: AudioStream
func electrocute(secs: float) -> void:
	if dead or puppet or ride_car != null: return
	if down_t > 0.0 or rise_t > 0.0:
		# on the floor already: it just jerks
		if powered(): ragdoll.hit("chest", Vector3.UP * 30.0, global_position + Vector3(0, 0.3, 0), 1.0)
		return
	if not powered():
		ragdoll = Ragdoll.new()
		ragdoll.name = "Powered"
		get_parent().add_child(ragdoll)
		ragdoll.owner_actor = self
		ragdoll.build(rig, velocity)
		ragdoll.power_up()
		rig.mods.ragdoll = ragdoll
		powered_set.append(self)
	# (the first frame of it captures the pose it locks in)
	if ragdoll.targets.is_empty(): ragdoll.capture(rig.skel)
	shock_t = maxf(shock_t, secs)
	ragdoll.shock(shock_t)
	rig.frozen = true
	rig.mods.ik.clear()
	velocity = Vector3.ZERO
	swing_t = -1.0
	if _zap_light == null or not is_instance_valid(_zap_light):
		_zap_light = FlickerLight.new()
		_zap_light.kind = "spark"
		_zap_light.light_color = Color(0.5, 0.75, 1.0)
		_zap_light.base = 2.2
		_zap_light.omni_range = 4.0
		add_child(_zap_light)
		_zap_light.position = Vector3(0, 1.2, 0)
	_zap_light.on = true
	if _zap_snd == null: _zap_snd = load("res://assets/audio/mods/zap.ogg")
	var a := AudioStreamPlayer3D.new()
	a.stream = _zap_snd
	a.volume_db = -2.0
	a.unit_size = 6.0
	add_child(a)
	a.position = Vector3(0, 1.2, 0)
	a.play()
	a.finished.connect(a.queue_free)

var _arc_t := 0.0
func _shock_tick(dt: float) -> void:
	shock_t -= dt
	velocity = Vector3(0, velocity.y - 9.8 * dt, 0) if not is_on_floor() else Vector3.ZERO
	move_and_slide()
	# arcs crawling over it: a spark at a part now and then
	_arc_t -= dt
	if _arc_t <= 0.0 and powered():
		_arc_t = randf_range(0.05, 0.14)
		var ks: Array = ragdoll.bodies.keys()
		var b = ragdoll.bodies[ks[randi() % ks.size()]]
		if is_instance_valid(b): _arc(b.global_position)
	if shock_t <= 0.0 or not powered():
		shock_t = 0.0
		if _zap_light: _zap_light.on = false
		rig.frozen = false
		# over it goes, stiff, the way it was leaning
		var dir := -global_transform.basis.z if randf() < 0.5 else global_transform.basis.z
		knock_down(dir * 0.8 + Vector3.UP * 0.1, 2.2 + randf() * 1.5)

static var _arc_mat: Material
func _arc(at: Vector3) -> void:
	if _arc_mat == null:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_texture = Melee._flame_dot()
		m.albedo_color = Color(0.55, 0.8, 1.0)
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_arc_mat = m
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 10
	p.lifetime = 0.16
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 180.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 3.0
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.0
	var q := QuadMesh.new()
	q.size = Vector2(0.04, 0.04)
	q.material = _arc_mat
	p.mesh = q
	get_parent().add_child(p)
	p.global_position = at
	p.emitting = true
	get_tree().create_timer(0.4).timeout.connect(p.queue_free)

# 0.2.135: torn by barbed wire: it bleeds (hp a second) for a while, dripping
var bleed_t := 0.0
var bleed_rate := 0.0
var _drip := 0.0
func bleed_for(rate: float, secs: float) -> void:
	if dead or puppet: return
	bleed_rate = maxf(bleed_rate if bleed_t > 0.0 else 0.0, rate)
	bleed_t = maxf(bleed_t, secs)

func _bleed(dt: float) -> void:
	bleed_t -= dt
	hp -= bleed_rate * dt
	_drip -= dt
	if _drip <= 0.0:
		_drip = randf_range(0.25, 0.5)
		Gore.spray(get_parent(), global_position + Vector3(randf_range(-0.15, 0.15), randf_range(0.6, 1.3), randf_range(-0.15, 0.15)), Vector3.DOWN, 0.4)
	if hp <= 0.0:
		bleed_t = 0.0
		die(Vector3.ZERO, global_position + Vector3(0, 1.0, 0), "chest", [])

## 0.2.131 (the melee spec): on its belly from now on: the crawl set, a low body (so you swing down at it, and a
## swing at head height goes over), nothing stood up or reaching. On a co-op guest the host's crawl set brings it
func _crawl_look() -> void:
	crawler = true
	anim_set = "zombie_crawl"
	breed = "walker" if breed == "runner" else breed
	rig.mods.upright = 0.0
	rig.mods.lean_keep = 0.0
	rig.mods.head_tilt = Vector2.ZERO
	rig.mods.shoulder_roll = 0.0
	rig.mods.arm_reach = 0.0
	var cap := shape.shape as CapsuleShape3D if shape else null
	if cap:
		cap.radius = 0.32
		cap.height = 0.7
		shape.position.y = 0.35
var hit_kind := ""             # set just before a take_hit by what's hitting ("blunt"): one hit only
const SEVER_AT := {"head": 95.0, "l_upperarm": 42.0, "r_upperarm": 42.0, "l_forearm": 32.0, "r_forearm": 32.0,
	"l_thigh": 55.0, "r_thigh": 55.0, "l_shin": 42.0, "r_shin": 42.0}

## LAN client: where the host says this one is
func net_target(pos: Vector3, yaw: float, vel: Vector3, action: String) -> void:
	_net_pos = pos
	_net_yaw = yaw
	_net_vel = vel
	if action != "" and rig.action == "":
		rig.act(action, 1.2 if kind == "zombie" else 1.0)

func _puppet_step(dt: float) -> void:
	if _net_pos == Vector3.ZERO:
		return
	if global_position.distance_to(_net_pos) > 8.0:
		global_position = _net_pos
	else:
		global_position = global_position.lerp(_net_pos + _net_vel * 0.05, clamp(dt * 8.0, 0.0, 1.0))
	velocity = _net_vel
	face_dir = Vector3(sin(_net_yaw), 0, cos(_net_yaw))
	rotation.y = lerp_angle(rotation.y, atan2(-face_dir.x, -face_dir.z), clamp(dt * 8.0, 0.0, 1.0))
	_animate(dt)

## 0.2.113: a hit's push is an impulse J (N s, Gun.momentum / the melee swing's "p"); what it does to the body is
## J over its mass (dv = J / m, Newton's second law over the instant of the hit): a twitch at the spot that was hit,
## a stumble back a few steps, or (when it's big, it's taken in the legs, or the zombie's balance is already gone
## from the hits before) off its feet. Balance comes back over a couple of seconds.
const MASS := 72.0
const BALANCE := 2.2
var balance := BALANCE

var melee_hit := false           # 0.2.141: the blow being taken is a hand-to-hand one (Melee._land sets it)
func take_hit(parts: Dictionary, dir: Vector3, point: Vector3, force: float, attacker: Node, impulse := -1.0) -> void:
	var blunt := hit_kind == "blunt" or hit_kind == "spiked"
	var spiked := hit_kind == "spiked"
	var by_hand := melee_hit
	melee_hit = false
	hit_kind = ""
	if dead:
		return
	var J := impulse if impulse > 0.0 else force * 10.0
	if puppet:
		# the host does the damage; here it just flinches
		if main and main.net: main.net.hit_npc(self, parts, dir, point, force)
		stagger = 0.2
		return
	var total := 0.0
	var cuts: Array = []
	var killing := false
	# 0.2.149: each body part takes its own share (the dev room's "Damage it takes")
	parts = parts.duplicate()
	for part in parts.keys(): parts[part] = float(parts[part]) * Tune.part(part, "dmg")
	for part in parts:
		var dmg: float = parts[part]
		total += dmg
		var need: float = Tune.part(part, "sever", float(SEVER_AT.get(part, 1e9))) * Tune.f("z_sever")
		if kind == "zombie" and part == "head": need = Tune.f("z_head") if by_hand else 70.0
		# 0.2.119: limbs wear through: every blow to the same part counts toward taking it off (a blade all of it, a
		# blunt thing a third: it breaks before it comes away), so three or four machete hits on one arm have it off
		var wb := Tune.f("z_wear_blunt")
		wear[part] = float(wear.get(part, 0.0)) + dmg * ((wb * 1.43 if spiked else wb) if blunt else 1.0)
		var worn: bool = part != "head" and float(wear[part]) >= need
		# (0.2.120: one blow from a blunt thing breaks a limb rather than taking it off, unless it's a sledge-sized one)
		var one := need * (2.5 if blunt and part != "head" else 1.0)
		# 0.2.147 (the user: most of the time a limb comes off): a blunt thing never takes a limb off, it breaks it
		# (it dangles; a leg, it crawls); a sledgehammer's 130 was over the arm's 105
		var bs := Tune.on("z_blunt_sever")     # (0.2.148: the dev room can let them)
		if blunt and part != "head" and not bs: worn = false
		if (dmg >= one or worn) and not (blunt and part != "head" and not bs) and not rig.mods.crushed.has(rig.bone(Rig.HIT_BONES[part])):
			cuts.append(part)
		# (0.2.141: by hand a zombie's head takes 125 in one blow to finish it: a wound-up heavy one; bullets as before)
		if part == "head" and dmg >= ((Tune.f("z_head") if by_hand else 60.0) if kind == "zombie" else 40.0):
			killing = true
	# 0.2.133 (the user: a sledgehammer to the middle should stagger it, not kill it): a blunt blow to a zombie's body
	# or limbs takes at most 40 % of what it had; the head's still the way to finish one
	if kind == "zombie" and blunt and not parts.has("head"):
		total = minf(total, hp_max * Tune.f("z_blunt_cap"))
	hp -= total
	hit_at = Time.get_ticks_msec() / 1000.0
	var main_part: String = parts.keys()[0]
	for c in cuts:
		# 0.2.133: a zombie that loses a leg isn't dead: it goes down and crawls (0.2.131's crawlers only came from
		# broken legs; a cut one killed it outright since 0.2.120)
		if c == "head" or (kind != "zombie" and (c.ends_with("thigh") or c.ends_with("shin"))):
			killing = true
	if dev_immortal:
		cuts.erase("head")
		killing = false
		hp = maxf(hp, 1.0)
	var biggest := main_part
	for pp in parts:
		if float(parts[pp]) > float(parts[biggest]): biggest = pp
	# 0.2.120: what it sounds like when something gives: a head going, a limb coming away
	if cuts.has("head") or (killing and parts.has("head") and float(parts["head"]) >= 60.0):
		Melee.play_at(self, rig.bone_pos(Rig.HIT_BONES["head"]), "head_burst", 2.0)
	elif not cuts.is_empty():
		Melee.play_at(self, point, "limb_off", 0.0)
	if hp <= 0.0 or killing:
		die(dir * maxf(J, force * 12.0), point, biggest, cuts)
		return
	# still up: a zombie loses an arm and keeps walking
	for c in cuts:
		if rig.sever(c):
			if powered(): ragdoll.drop(c)
			Gore.sever_live(rig, c, dir * force * 3.0 + Vector3.UP * 2.0, get_parent())
			if rig.mods.ik.has("L") and c.begins_with("l_"): rig.mods.ik["L"].w = 0.0
			if rig.mods.ik.has("R") and c.begins_with("r_"): rig.mods.ik["R"].w = 0.0
	# 0.2.120: arms and legs that took it: a hard blow knocks an arm loose for a moment (it hangs and swings); worn
	# past half way by a blunt thing it's broken (it dangles for good, and stops reaching for you); a broken leg makes
	# it limp
	for pp in parts:
		var arm: bool = pp.ends_with("arm")
		var leg: bool = pp.ends_with("thigh") or pp.ends_with("shin")
		if not (arm or leg) or cuts.has(pp) or rig.mods.crushed.has(rig.bone(Rig.HIT_BONES[pp])): continue
		var side := "L" if pp.begins_with("l_") else "R"
		# (0.2.147: a leg takes twice that: one sledgehammer to the shins trips it, it doesn't make a crawler of it)
		var broke: bool = float(wear.get(pp, 0.0)) >= Tune.part(pp, "sever", float(SEVER_AT.get(pp, 1e9))) * Tune.f("z_sever") * (1.0 if leg else 0.5)
		if broke and blunt and not broken.has(side + ("arm" if arm else "leg")):
			Melee.play_at(self, point, "bone_break", 0.0)
		if arm and (J / MASS >= 0.35 or broke):
			rig.mods.hit_arm(side, dir * clampf(J / MASS, 0.3, 2.0), broke)
			if broke and rig.mods.ik.has(side): rig.mods.ik[side].w = 0.0
			if broke: broken[side + "arm"] = true
		elif leg and broke:
			broken[side + "leg"] = true
	var to_crawl := false
	if kind == "zombie" and not crawler:
		var leg_gone := false
		for c in cuts:
			if str(c).ends_with("thigh") or str(c).ends_with("shin"): leg_gone = true
		to_crawl = leg_gone or broken.has("Lleg") or broken.has("Rleg")
	_react(biggest, dir, point, J / MASS)
	if to_crawl:
		_crawl_look()
		if down_t <= 0.0: knock_down(Vector3(dir.x, 0.0, dir.z).normalized() * 1.5 + Vector3.UP * 0.2, 0.9 + randf() * 0.6)
	if kind == "scav":
		suspicion = 1.0
		if attacker:
			last_seen = (attacker as Node3D).global_position
		if state != "combat":
			_alert()
	elif state != "chase" and attacker:
		state = "chase"
		last_seen = (attacker as Node3D).global_position

## 0.2.119: how much of a blow's push each part passes to the whole body. An arm takes it and the body turns (the
## arm swings, the chest comes round) rather than going back; the head and hips carry it straight through; a leg
## knocks the balance out from under it (below, twice as much off the balance)
## (0.2.147: an arm a zombie's holding out in front takes a sledgehammer into its chest: 0.8 / 0.65, were 0.55 / 0.45)
const PART_PUSH := {"head": 1.15, "chest": 1.0, "pelvis": 1.1, "l_upperarm": 0.8, "r_upperarm": 0.8, "l_forearm": 0.65,
	"r_forearm": 0.65, "l_thigh": 0.9, "r_thigh": 0.9, "l_shin": 0.8, "r_shin": 0.8}
func _react(part: String, dir: Vector3, point: Vector3, dv: float) -> void:
	var flat := Vector3(dir.x, 0.0, dir.z)
	flat = flat.normalized() if flat.length() > 0.01 else -global_transform.basis.z
	var legs := part.ends_with("thigh") or part.ends_with("shin")
	# 0.2.146: one hit in reach that isn't a powered body yet becomes one now (it can stumble and catch itself):
	# a zombie that hadn't been powered up went straight over from one sledgehammer
	if not powered() and kind == "zombie" and not puppet and down_t <= 0.0 and rise_t <= 0.0 and player:
		var pd := global_position.distance_to((player as Node3D).global_position)
		if pd < POWER_R: _power_lod(pd)
	var pw := powered()
	if pw and kind == "zombie" and not crawler and rise_t <= 0.0 and down_t <= 0.0:
		# 0.2.147: the balance brain (Ragdoll._stag_tick): a blow that moves it at all puts it off balance and it's the
		# brain that catches it or doesn't; no balance number, no stumble clip
		var dvp := dv * Tune.part(part, "push", float(PART_PUSH.get(part, 1.0))) * Tune.f("z_push")
		var flat0 := Vector3(dir.x, 0.0, dir.z)
		flat0 = flat0.normalized() if flat0.length() > 0.01 else -global_transform.basis.z
		if dvp >= Tune.f("st_trigger") or stag:
			if stag or _stag_start():
				ragdoll.hit(part, dir.normalized() * dv * MASS * 0.35, point, dvp)
				ragdoll.shove(flat0 * minf(dvp * Tune.f("st_shove"), Tune.f("st_shove_max")))
				if OS.get_environment("STAG_DBG") != "": print("REACT %s dv %.2f dvp %.2f brain_v %.2f" % [part, dv, dvp, ragdoll.st_v.length()])
				swing_t = -1.0
				return
		ragdoll.hit(part, dir.normalized() * dv * MASS * 0.35, point, dv)
		stagger = maxf(stagger, 0.3)
		return
	if pw:
		# 0.2.132: the part's knocked the way the blow went and goes weak (it shows the body till it's back)
		ragdoll.hit(part, dir.normalized() * dv * MASS * 0.35, point, dv)
	else:
		rig.mods.react(part, dir, point, dv * (1.4 if part.ends_with("arm") else 1.0))      # (the arm itself swings hard)
	dv *= Tune.part(part, "push", float(PART_PUSH.get(part, 1.0))) * Tune.f("z_push")
	# (the body gives where it was hit, above: BodyMods: the head snaps back, a shoulder spins the chest round, a leg
	# kicks out)
	# 0.2.133: a powered one is knocked off its feet by its legs giving (Ragdoll strength) or its balance going, not
	# by one big number: a sledgehammer to the middle staggers it (its body thrown, its knees going, a stumble back),
	# a wound-up one or a second soon after puts it down
	# (0.2.146: an animated one loses balance as a powered one does: a sledgehammer to the body staggers either, a
	# wound-up one (dv 4 and over) or a second soon after puts it down)
	balance -= dv * (2.0 if legs else 0.6)
	if kind == "zombie" and (balance <= 0.0 or (dv >= 4.0 and not pw) or (pw and ragdoll.legs_gone())):
		balance = BALANCE * 0.6
		# (0.2.134: a powered one's thrown no faster than 3.5 m/s: a wound-up sledgehammer had them flying 5 m)
		knock_down(flat * clampf(dv * 1.5, 1.5, 3.5 if pw else 6.0) + Vector3.UP * (0.6 if not legs else 0.2), 1.4 + randf() * 1.2)
		return
	if dv >= 0.3:
		# a stumble: carried back a step or a few, its feet trying to catch up (the walk plays backwards off the speed)
		knock_t = maxf(knock_t, clampf(dv * 0.7, 0.35, 1.4))
		# the blow takes the run out of it before it shoves it back (a charging zombie doesn't skid on at you)
		velocity *= clampf(1.0 - dv * 0.8, 0.0, 1.0)
		velocity += flat * minf(dv * 1.6, 2.8)            # (0.2.146: was up to 4.5 m/s: an ice slide)
		stagger = maxf(stagger, knock_t * 0.85)          # it isn't walking at you while it's catching its feet
		swing_t = -1.0                                     # and a hit knocks it out of a swing
		# 0.2.146: and out of the swing's clip, so the stagger shows (the clip played on, then stood frozen)
		if rig.action != "" and rise_t <= 0.0 and down_t <= 0.0 and not rig.action.contains("_up_"): rig.end_action()
		if kind == "zombie" and rise_t <= 0.0 and not crawler and pw:
			# 0.2.133: the legs stumble back (the clip's the pose the body's pushed toward; the weak parts are the body)
			if dv >= 0.9 and rig.has_clip("mx_z_stumble"):
				rig.act_seg("mx_z_stumble", 0.15, 1.6, 1.35, 0.06)
		elif kind == "zombie" and rise_t <= 0.0 and not crawler:
			if dv >= 1.1 and rig.has_clip("mx_z_stumble"):
				rig.act_seg("mx_z_stumble", 0.15, 1.6, 1.35, 0.06)
			elif dv >= 0.55 and rig.has_clip("mx_z_flinch"):
				rig.act_seg("mx_z_flinch", 0.3, 1.2, 1.6, 0.06)
	else:
		stagger = maxf(stagger, 0.3)
		velocity *= 0.5
		velocity += flat * dv

# ---------------------------------------------------------------- 0.2.132: powered ragdolls (the user's spec)
## The zombies near you (6 m) are bodies all the time (Ragdoll, powered): a handful at once (MAX_POWERED, the nearest
## win), the rest just animated. Hits knock their parts about and take the strength out of them (Ragdoll.hit); it
## falls when the legs or the core have nothing left, and gets up as it comes back.
static var powered_set: Array = []
const MAX_POWERED := 6
const POWER_R := 6.0
const UNPOWER_R := 9.0

func powered() -> bool:
	return ragdoll != null and is_instance_valid(ragdoll) and ragdoll.powered

func _power_lod(pd: float) -> void:
	if puppet or ride_car != null or down_t > 0.0 or rise_t > 0.0 or stag: return
	if powered():
		if pd > UNPOWER_R: _power_down()
		return
	if kind != "zombie" or pd > POWER_R or OS.get_environment("NO_POWERED") != "": return
	powered_set = powered_set.filter(func(n): return is_instance_valid(n) and n.powered())
	if powered_set.size() >= MAX_POWERED:
		# full: the one furthest off gives its place to this nearer one
		var far_n = null
		var fd := pd + 1.0
		for n in powered_set:
			var d: float = (n as Node3D).global_position.distance_to(player.global_position) if player else 0.0
			if d > fd and n.down_t <= 0.0 and n.rise_t <= 0.0:
				fd = d
				far_n = n
		if far_n == null: return
		far_n._power_down()
	_power_up()

func _power_up() -> void:
	ragdoll = Ragdoll.new()
	ragdoll.name = "Powered"
	get_parent().add_child(ragdoll)
	ragdoll.owner_actor = self
	ragdoll.build(rig, velocity)
	for part in Ragdoll.CHAIN:
		if rig.mods.crushed.has(rig.bone(Rig.HIT_BONES[part])): ragdoll.drop(part)
	ragdoll.power_up()
	rig.mods.ragdoll = ragdoll
	powered_set.append(self)

func _power_down() -> void:
	powered_set.erase(self)
	if ragdoll and is_instance_valid(ragdoll): ragdoll.queue_free()
	ragdoll = null
	rig.mods.ragdoll = null

var down_t := 0.0              # knocked off its feet: a ragdoll for this long, then it gets up
var rise_t := 0.0
var _rise_clip := false        # getting up is a Mixamo clip (else the old stiff tilt)
var _face_up := false          # how it ended up lying

## Knocked flat: the body goes limp and tumbles, and after a while it picks itself up where it ended
func knock_down(vel: Vector3, secs: float) -> void:
	if dead or puppet or down_t > 0.0: return
	if stag:
		stag = false
		if ragdoll and is_instance_valid(ragdoll): ragdoll.stag = false
	if rise_t > 0.0:
		rise_t = 0.0
		rig.rotation.x = 0.0
	down_t = secs
	velocity = vel
	collision_layer = 0
	collision_mask = 0
	shape.disabled = true
	rig.frozen = true
	rig.mods.ik.clear()
	if not powered():
		# 0.2.134: anyone knocked flat gets a powered body for the fall (it braces and catches itself), whatever the
		# count near you; it's let go again once it's back up and away from you
		ragdoll = Ragdoll.new()
		ragdoll.name = "Powered"
		get_parent().add_child(ragdoll)
		ragdoll.owner_actor = self
		ragdoll.build(rig, vel)
		ragdoll.power_up()
		rig.mods.ragdoll = ragdoll
		powered_set.append(self)
	# 0.2.132: no new body: the one it has lets go (0.2.134: and falls the way Overgrowth's do: GoLimp)
	ragdoll.go_limp(true)
	ragdoll.push("chest" if ragdoll.bodies.has("chest") else "pelvis", vel * 14.0, global_position + Vector3(0, 1.2, 0))
	_say("zattack_%d" % (randi() % 3))

# ---------------------------------------------------------------- 0.2.147: staggering (the balance brain)
var stag := false

## off balance: the capsule's put away and the body's the brain's (Ragdoll.stagger_begin)
func _stag_start() -> bool:
	if dead or puppet or not powered() or down_t > 0.0 or rise_t > 0.0: return false
	if not ragdoll.stagger_begin(): return false
	stag = true
	collision_layer = 0
	collision_mask = 0
	shape.disabled = true
	rig.frozen = true
	rig.mods.ik.clear()
	if rig.action != "": rig.end_action()
	swing_t = -1.0
	return true

## where it's got to: the NPC goes with its hips (so blades and boots find it, and the AI knows where it is)
func _stag_follow(_dt: float) -> void:
	if not (ragdoll and is_instance_valid(ragdoll) and ragdoll.stag and ragdoll.bodies.has("pelvis")):
		stagger_over(false, Vector3.ZERO)
		return
	var pel: RigidBody3D = ragdoll.bodies["pelvis"]
	global_position = Vector3(pel.global_position.x, ragdoll.st_gy, pel.global_position.z)

## the brain's call: back on its feet (its animation again, from where it ended up) or going over
func stagger_over(fell: bool, v: Vector3) -> void:
	if not stag: return
	stag = false
	if fell:
		# (the body's already going: knock_down's shove on top of that is a small one)
		knock_down(v * 0.2 + Vector3.UP * 0.05, 1.1 + randf() * 1.0)
		return
	rig.frozen = false
	if ragdoll and is_instance_valid(ragdoll) and ragdoll.bodies.has("pelvis"):
		var pel: RigidBody3D = ragdoll.bodies["pelvis"]
		var gy: float = ragdoll.st_gy
		global_position = Vector3(pel.global_position.x, gy, pel.global_position.z)
		var cb := rig.bone("Spine2")
		if cb >= 0:
			var f: Vector3 = rig.skel.global_transform.basis * rig.skel.get_bone_global_pose(cb).basis.z
			f.y = 0.0
			if f.length() > 0.05:
				face_dir = f.normalized()
				rotation.y = atan2(-face_dir.x, -face_dir.z)
	velocity = Vector3(v.x, 0.0, v.z) * 0.4
	collision_layer = LAYER
	collision_mask = _mask0
	shape.disabled = false
	stagger = 0.35
	rig.mods.begin_blend(0.3)

## another staggering body's run into this one
func bumped(v: Vector3, at: Vector3) -> void:
	if dead or down_t > 0.0 or rise_t > 0.0 or crawler: return
	_react("chest", v.normalized(), at, v.length())

func _down_tick(dt: float) -> void:
	down_t -= dt
	if not (ragdoll and is_instance_valid(ragdoll) and ragdoll.bodies.has("pelvis")):
		down_t = 0.0
		_stand_up(global_position, face_dir)
		return
	var pel: RigidBody3D = ragdoll.bodies["pelvis"]
	global_position = Vector3(pel.global_position.x, global_position.y, pel.global_position.z)      # so a boot or a blade can find it
	# stay down while it's still rolling
	if down_t <= 0.0 and pel.linear_velocity.length() > 1.2 and down_t > -3.0:
		return
	if down_t <= 0.0:
		var head_p: Vector3 = (ragdoll.bodies["head"] as Node3D).global_position if ragdoll.bodies.has("head") and is_instance_valid(ragdoll.bodies["head"]) else pel.global_position + Vector3(0, 0, -0.6)
		var lie := head_p - pel.global_position
		lie.y = 0.0
		lie = lie.normalized() if lie.length() > 0.05 else Vector3(0, 0, -1)
		# on its back or its front? the chest bone's forward axis (it follows the ragdoll) pointing up or down
		# 0.2.150 (the bug report's zombie standing on its head): asked of the chest's body, not the skeleton. The
		# skeleton read back here is the frozen animation's (the bodies are put on it after), so this was wrong about
		# two times in three, and one lying on its back got up with the face-down clip: its body was hauled over through
		# a shoulder stand, and was still upside down after it had got up and come at you
		var cbody = ragdoll.bodies.get("chest")
		if cbody != null and is_instance_valid(cbody) and ragdoll.offsets.has("chest"):
			_face_up = ((cbody as Node3D).global_transform * (ragdoll.offsets["chest"] as Transform3D)).basis.z.y > 0.0
		else:
			var cb := rig.bone("Spine2")
			_face_up = cb >= 0 and (rig.skel.global_transform.basis * rig.skel.get_bone_global_pose(cb).basis.z).y > 0.0
		_stand_up(pel.global_position - lie * 0.9, lie)

func _stand_up(at: Vector3, lie: Vector3) -> void:
	down_t = 0.0
	if powered():
		ragdoll.go_limp(false)          # 0.2.132: the strength comes back while it gets up
	else:
		if ragdoll and is_instance_valid(ragdoll): ragdoll.queue_free()
		ragdoll = null
		rig.mods.ragdoll = null
	rig.frozen = false
	var gy: float = main.height_at(at.x, at.z) if main and main.has_method("height_at") else at.y
	global_position = Vector3(at.x, maxf(at.y - 0.25, gy) if absf(at.y - gy) > 0.6 else gy, at.z)
	face_dir = lie
	rotation.y = atan2(-lie.x, -lie.z)
	_rise_clip = false
	var clip := "mx_z_up_back" if _face_up else "mx_z_up_front"
	if crawler:
		# it doesn't get up: it rolls over and drags itself on
		rise_t = 0.0
		rig.rotation.x = 0.0
		global_position += lie * 0.9          # (where its hips were) heading off the way its head lay
		rig.play("mx2_zombie_crawl", 0.4)
	elif kind == "zombie" and rig.has_clip(clip):
		# get up the way it fell: the clip starts flat on the ground with the hips over our feet, so stand where the
		# hips were and turn until the clip's head lies where the body's head did
		var sp := 1.5 if _face_up else 2.6
		rise_t = rig.act_seg(clip, 0.0, 99.0, sp, 0.0)
		_rise_clip = true
		global_position += lie * 0.9
		rotation.y = 0.0
		var d: Vector3 = rig.bone_pos("Head") - rig.bone_pos("Hips")
		d.y = 0.0
		if d.length() > 0.05:
			rotation.y = atan2(lie.x, lie.z) - atan2(d.x, d.z)
		face_dir = Basis(Vector3.UP, rotation.y) * Vector3(0, 0, -1)
	else:
		rig.rotation.x = -PI / 2
		rise_t = 0.9
	velocity = Vector3.ZERO
	collision_layer = LAYER
	collision_mask = _mask0
	shape.disabled = false
	state = "chase"

func die(impulse: Vector3, point: Vector3, part: String, cuts: Array, launch := Vector3.ZERO) -> void:
	if dead:
		return
	if dev_immortal:
		hp = maxf(hp, hp_max * 0.5)
		return
	if stag and ragdoll and is_instance_valid(ragdoll):
		# 0.2.147: killed mid-stagger: the body it is goes from there (as if it were down)
		stag = false
		ragdoll.stag = false
		down_t = 1.0
	if down_t > 0.0 and ragdoll and is_instance_valid(ragdoll):
		# killed on the floor: the heap it already is stays where it is
		down_t = 0.0
		dead = true
		if not puppet and main and main.net: main.net.npc_died(self, impulse, point, part, cuts)
		remove_from_group("npcs")
		if label: label.text = ""
		_say("zdie" if kind == "zombie" else "hit_flesh")
		_pockets()
		if ragdoll.powered:
			ragdoll.go_dead()
			powered_set.erase(self)
		ragdoll.push(part if ragdoll.bodies.has(part) else "chest", impulse, point)
		for c in cuts:
			_cut_corpse(c, impulse * 0.08 + Vector3.UP * 3.0)
		add_to_group("corpses")
		_cull_corpses()
		return
	if rise_t > 0.0:
		rise_t = 0.0
		rig.rotation.x = 0.0
	if launch != Vector3.ZERO:
		velocity = launch
	if not puppet and main and main.net: main.net.npc_died(self, impulse, point, part, cuts)
	dead = true
	remove_from_group("npcs")
	collision_layer = 0
	collision_mask = 0
	shape.disabled = true
	if label: label.text = ""
	_say("zdie" if kind == "zombie" else "hit_flesh")
	rig.frozen = true
	rig.mods.ik.clear()
	rig.mods.look_yaw = 0.0
	rig.mods.look_pitch = 0.0
	if powered():
		# 0.2.132: it's already a body: that's the corpse (moving the way the blow had it going)
		ragdoll.go_dead()
		powered_set.erase(self)
		for b in ragdoll.bodies.values():
			if is_instance_valid(b): (b as RigidBody3D).linear_velocity += velocity * 0.5
	else:
		ragdoll = Ragdoll.new()
		ragdoll.name = "Ragdoll"
		get_parent().add_child(ragdoll)
		ragdoll.owner_actor = self
		ragdoll.build(rig, velocity)
		rig.mods.ragdoll = ragdoll
	ragdoll.push(part if ragdoll.bodies.has(part) else "chest", impulse, point)
	for c in cuts:
		_cut_corpse(c, impulse * 0.08 + Vector3.UP * 3.0)
	if gun:
		_drop_gun()
	_pockets()
	add_to_group("corpses")
	_cull_corpses()

## The body can be searched (look at it): what this one had on them
func _pockets() -> void:
	if has_meta("container"): return
	set_meta("container", "zombie" if kind == "zombie" else "scav")
	set_meta("container_name", "body")
	set_meta("loot_seed", randi())
	# 0.2.75: and the clothes they had on, for the taking
	if not rig.look.is_empty():
		var lr := RandomNumberGenerator.new()
		lr.seed = look_seed + 17
		set_meta("worn", Outfit.worn_stacks(rig.look, lr))

func _cut_corpse(part: String, imp: Vector3) -> void:
	if ragdoll == null or ragdoll.cut.has(part):
		return
	if rig.sever(part):
		ragdoll.sever(part, imp)
		Gore.spray(get_parent(), rig.bone_pos(Rig.HIT_BONES[part]), imp.normalized() + Vector3.UP, 2.0)

## Shooting a body that's already down: it moves, and enough of it comes apart
func corpse_hit(part: String, dmg: float, dir: Vector3) -> void:
	if not dead and (down_t > 0.0 or rise_t > 0.0 or powered()):
		# hit while it's on the floor (or getting up, its powered body still on the ragdoll layer): it's still alive
		# and it still hurts
		take_hit({part: dmg}, dir, global_position, 2.0, null)
		return
	corpse_dmg[part] = float(corpse_dmg.get(part, 0.0)) + dmg
	if SEVER_AT.has(part) and corpse_dmg[part] >= Tune.part(part, "sever", float(SEVER_AT[part])) * Tune.f("z_sever") * 0.8:
		_cut_corpse(part, dir * 5.0 + Vector3.UP * 2.0)
	if part == "chest" and corpse_dmg[part] > 160.0:
		for p in ["head", "l_upperarm", "r_upperarm"]:
			_cut_corpse(p, (dir + Vector3(randf_range(-1, 1), 1.0, randf_range(-1, 1))).normalized() * 6.0)
		corpse_dmg[part] = -9999.0

func _drop_gun() -> void:
	var rb := RigidBody3D.new()
	rb.mass = 4.0
	rb.collision_layer = Ragdoll.layer_bits()
	rb.collision_mask = 1
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.08, 0.15, float(gun.def.len))
	cs.shape = bs
	rb.add_child(cs)
	get_parent().add_child(rb)
	rb.global_transform = gun.global_transform
	gun.top_level = false
	gun.reparent(rb, true)
	gun.excludes = []
	rb.linear_velocity = velocity + Vector3(randf_range(-1, 1), 2.0, randf_range(-1, 1))
	rb.add_to_group("pickups")
	var gs := Items.stack("gun_" + gun.key, 1, {"ammo": gun.ammo})
	var items: Array = [gs]
	var aid: String = Items.GUN_AMMO.get(gun.key, "")
	if aid != "": items.append(Items.stack(aid, randi_range(4, 14)))
	if randf() < 0.35: items.append(Items.fresh(["bandage", "food_can", "shirt_flanno", "pants_cargo"][randi() % 4], 1 + randi() % 2))
	rb.set_meta("items", items)
	gun.set_process(false)
	gun = null

## Keep the dead from piling up forever
func _cull_corpses() -> void:
	var c := get_tree().get_nodes_in_group("corpses")
	if c.size() > 24:
		var old = c[0]
		if is_instance_valid(old) and old != self:
			old.free_body()

func free_body() -> void:
	if ragdoll and is_instance_valid(ragdoll):
		ragdoll.queue_free()
	queue_free()

## Cars: anything faster than a walk knocks it down, fast enough and it comes apart
static var _veh_frame := -1
static var _veh: Array = []
func _check_cars() -> void:
	# (0.2.99: the list once a physics step for everyone, not once each)
	if _veh_frame != Engine.get_physics_frames():
		_veh_frame = Engine.get_physics_frames()
		_veh = get_tree().get_nodes_in_group("vehicles")
	for c in _veh:
		if not is_instance_valid(c): continue
		if not (c is Car): continue          # (boats have no car def)
		var car := c as RigidBody3D
		if car.global_position.distance_squared_to(global_position) > 49.0:
			continue
		var d: Dictionary = car.def
		var mn: Array = d.min
		var ex: Array = d.ext
		var hit := false
		for h in [0.35, 1.1]:
			var lp := car.to_local(global_position + Vector3(0, h, 0))
			if abs(lp.x) < float(ex[2]) * 0.5 + 0.3 and lp.z > float(mn[0]) - 0.3 and lp.z < float(mn[0]) + float(ex[0]) + 0.3 and lp.y > float(mn[1]) - 0.2 and lp.y < float(mn[1]) + float(ex[1]):
				hit = true
		if not hit:
			continue
		var rel: Vector3 = car.linear_velocity - velocity
		var v := rel.length()
		if v < 3.0:
			# just leaning on you: get shoved out of the way
			var away := global_position - car.global_position
			away.y = 0
			velocity += away.normalized() * 2.0
			continue
		var cuts: Array = []
		if v > 10.0:
			var limbs := ["l_upperarm", "r_upperarm", "l_thigh", "r_thigh", "l_forearm", "r_shin", "head"]
			limbs.shuffle()
			cuts = limbs.slice(0, randi_range(1, 3 if v < 20.0 else 5))
		hp -= v * v * 3.0
		Gore.spray(get_parent(), global_position + Vector3(0, 1.0, 0), rel.normalized() + Vector3.UP * 0.6, 3.0)
		var a := AudioStreamPlayer3D.new()
		a.stream = Gun.sfx("splat")
		get_parent().add_child(a)
		a.global_position = global_position
		a.play()
		a.finished.connect(a.queue_free)
		car.apply_central_impulse(-rel.normalized() * min(v, 16.0) * 25.0)
		if hp <= 0.0 or v > 6.0:
			die(rel * 6.0, global_position + Vector3(0, 0.9, 0), "pelvis", cuts, car.linear_velocity * 0.85 + Vector3.UP * min(v * 0.3, 5.0))
		else:
			stagger = 1.0
			velocity = rel * 0.6
		return
