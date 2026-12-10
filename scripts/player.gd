class_name Player
extends CharacterBody3D
## On foot: over-the-shoulder or first person (V). Mouse look, sprint, crouch, jump. F gets into a vehicle close by.

signal camera_changed(cam: Camera3D)
signal vehicle_changed(v)

const WALK := 1.6
## 0.2.145 (the user: the realistic sprint, "I don't mind if it's slower paced"): the 100STYLE mocap's paces. The
## everyday run was 3.2 and the sprint 5.8 (Mixamo's); the mocap's fastest steady run is 3.16 m/s
const JOG := 2.6
## (0.2.147: 4.4, Bandai Namco's normal sprint at its own pace; 0.2.145's 3.6 was 100STYLE's "angry" run)
const RUN := 4.4
const CROUCH := 1.1
const JUMP := 4.6
var SENS := 0.0022

var yaw := 0.0
var pitch := -0.1
var first_person := false
var crouching := false
var vehicle = null
var cars: Array = []
var active := true      # false while the Forge Oracle has the controls

var head: Node3D
var arm: SpringArm3D
var cam_tp: Camera3D
var cam_fp: Camera3D
var body_mesh: Node3D
var rig: Rig
var shape: CollisionShape3D
# health and guns
var hp := 100.0
var dead := false
var hurt_flash := 0.0
var guns: Array = []
var gun_i := 0
var holstered := false
var ads := 0.0                         # 0 hip .. 1 down the sights
var recoil := 0.0                      # camera kick still to recover (rad)
var trauma := 0.0                      # 0.2.119: a blow landing: the view shakes with this squared
var kick_yaw := 0.0                    # and kicks round the way the blow went (rad)
var kick := 0.0                        # gun pushed back into the shoulder (m)
var sway_t := 0.0
var aim_point := Vector3.ZERO
var body_yaw := 0.0                    # which way the body faces; the eyes (yaw) can be up to ~70° off it
var low_ready := 0.0
var scope_view: ScopeView
var respawn_t := 0.0
var ragdoll: Ragdoll
var inv: PlayerInv
var interact_hint := ""                # what F would do right now (the HUD shows it)
var interact_target: Node = null
var carried: RigidBody3D = null        # something picked up with the middle mouse button
var carry_dist := 1.5
var melee: Melee
signal hurt(amount: float)
signal died

func _ready() -> void:
	melee = Melee.new()
	melee.name = "Melee"
	add_child(melee)
	melee.setup(self)
	floor_max_angle = deg_to_rad(50)
	floor_snap_length = 0.4
	shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.32
	cap.height = 1.78
	shape.shape = cap
	shape.position.y = 0.89
	add_child(shape)
	# your body: the Meshy survivor on the Mixamo skeleton, seen in shoulder view and when you look down in first person
	rig = Rig.new()
	add_child(rig)
	# 0.2.75: the body you picked (the character screen; Settings "char")
	var ch: Dictionary = Settings.v.get("char", {})
	var bk := str(ch.get("body", "mh_m_young"))
	rig.load_model(bk if ResourceLoader.exists(Rig.path_of(bk)) else "player")
	for mi in rig.model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).layers = 4      # your own body: the scope camera doesn't see it
	body_mesh = rig
	head = Node3D.new()
	head.position.y = 1.62
	add_child(head)
	arm = SpringArm3D.new()
	arm.spring_length = 2.4
	arm.margin = 0.2
	arm.position = Vector3(0.75, 0.12, 0)
	arm.add_excluded_object(get_rid())
	head.add_child(arm)
	cam_tp = Camera3D.new()
	cam_tp.add_to_group("cameras")
	cam_tp.fov = 68
	cam_tp.far = 30000
	cam_tp.near = 0.05
	arm.add_child(cam_tp)
	cam_fp = Camera3D.new()
	cam_fp.add_to_group("cameras")
	cam_fp.fov = 74
	cam_fp.far = 30000
	cam_fp.near = 0.03
	cam_fp.position = Vector3(0, 0.04, -0.12)
	head.add_child(cam_fp)
	cam_tp.current = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	inv = PlayerInv.new()
	inv.name = "Inventory"
	add_child(inv)
	inv.setup(self)

# ---------------------------------------------------------------- straps (0.2.68)
var strap_kind := ""
var strap_a := {}

func strap_start(kind: String) -> void:
	if inv.count(kind) <= 0:
		_toast("You've no %s." % str(Strap.KINDS[kind].name).to_lower())
		return
	strap_kind = kind
	strap_a = {}
	InteractMenu.hold = true
	_toast("%s: click the load where the strap starts, then where it ties off (right-click to stop)" % str(Strap.KINDS[kind].name))

func strap_end(msg := "") -> void:
	strap_kind = ""
	strap_a = {}
	InteractMenu.hold = false
	if msg != "": _toast(msg)

## 0.2.74: take a tool in hand from the inventory (puts the gun away). H puts it back in your pocket.
func hold_tool(id: String) -> void:
	if inv.count(id) < 1: return
	melee.hand_tool = id
	holstered = true
	var what: String = {"build": "build menu", "car": "work on the car you're facing"}.get(str(Melee.TOOL_MENUS.get(id, "")), "")
	_toast("%s in hand%s  ·  H puts it away" % [Items.def(id).name, ("  ·  right-click: " + what) if what != "" else ""])

## 0.2.75: a different body (the character screen)
func set_body(key: String) -> void:
	if rig and rig.model_key == key: return
	if not ResourceLoader.exists(Rig.path_of(key)): return
	var old := rig
	rig = Rig.new()
	add_child(rig)
	rig.load_model(key)
	body_mesh = rig
	for mi in rig.model.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).layers = 4
	if old: old.queue_free()

## 0.2.75: what you're wearing, on you. Called when the clothes slots change (and once the inventory's set up).
func refresh_outfit() -> void:
	if rig == null or inv == null: return
	var ch: Dictionary = Settings.v.get("char", {})
	var base := {"body": rig.model_key, "height": float(ch.get("height", 1.0)), "width": float(ch.get("width", 1.0)),
		"tone": float(ch.get("tone", 1.0)), "wear": 0.15}
	var lk := Outfit.look_from_equip(inv.equip, base)
	lk["skin"] = Outfit.skin_of(rig.model_path) * float(lk.tone) if Outfit.dresses(rig.model_key) else Color.WHITE
	if rig.look.is_empty():
		rig.dress(lk)                     # builds the body's shell the first time (that's when its skin tone's known)
		for mi in rig.model.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).layers = 4
		lk["skin"] = Outfit.skin_of(rig.model_path) * float(lk.tone) if Outfit.dresses(rig.model_key) else Color.WHITE
		rig.restyle(lk)
	else:
		rig.restyle(lk)
		rig.set_build(float(lk.height), float(lk.width))
	head.position.y = 1.62 * float(lk.height)
	var m = get_tree().current_scene
	if m and m.get("net"): m.net.send_look(lk)

func _strap_key() -> void:
	if vehicle: return
	var have2: bool = inv.count("strap_2t") > 0
	var have1: bool = inv.count("strap_250") > 0
	if strap_kind == "":
		if have2: strap_start("strap_2t")
		elif have1: strap_start("strap_250")
		else: _toast("You've no straps (hardware stores and sheds have them).")
	elif strap_kind == "strap_2t" and have1: strap_start("strap_250")
	elif strap_kind == "strap_250" and have2 and strap_a.is_empty(): strap_end("Strap put away.")
	else: strap_end("Strap put away.")

func _strap_click() -> void:
	var cam := active_camera()
	var from := cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from - cam.global_transform.basis.z * 4.5, 0xFFFFFFFF, [get_rid()])
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty():
		_toast("Nothing in reach there.")
		return
	if strap_a.is_empty():
		strap_a = {"node": h.collider, "p": h.position}
		_toast("Now click where it ties off.")
		return
	var an = strap_a.node
	if an != null and not is_instance_valid(an): an = null
	if an == h.collider and an is RigidBody3D:
		_toast("Tie it to something else.")
		return
	var st := Strap.make(get_tree().current_scene, strap_kind, an as Node3D, strap_a.p, h.collider as Node3D, h.position)
	inv.take(strap_kind, 1)
	var tow: bool = (an is Car) and (h.collider is Car)
	var nm := str(Strap.KINDS[strap_kind].name).to_lower()
	strap_end(("%s on: it's a tow strap now (%.1f m)." % [nm, st.length]) if tow else ("%s ratcheted down." % nm if st.length < (strap_a.p as Vector3).distance_to(h.position) - 0.001 else "%s on." % nm))

func active_camera() -> Camera3D:
	if vehicle and seat > 0:
		return cam_fp
	if vehicle:
		return vehicle.active_camera()
	return cam_fp if first_person else cam_tp

func _unhandled_input(e: InputEvent) -> void:
	if not active or get_tree().paused:
		return
	if vehicle:
		if e.is_action_pressed("interact"):
			_get_out()
		elif seat > 0 and e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			# riding: look round from your seat (behind the gun, swing it)
			var sens: float = SENS * float(Settings.get_v("motion_sensitivity"))
			yaw -= e.relative.x * sens
			pitch = clamp(pitch - e.relative.y * sens * (-1.0 if Settings.get_v("invert_y") else 1.0), -1.2, 1.2)
		elif seat == 2 and e.is_action_pressed("reload") and vehicle.mount:
			var have := inv.count("ammo_762") if inv else 0
			var took: int = vehicle.mount.belt_in(have if not Settings.creative() else 250)
			if took > 0 and inv and not Settings.creative(): inv.take("ammo_762", took)
			if took == 0: _toast("No 7.62 rounds to feed it" if have == 0 else "The belt's full")
		return
	# 0.2.131: readying a melee swing (right button held): the mouse aims the swing, not you
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and melee and melee.readying:
		melee.ready_mouse(e.relative)
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if melee: melee.nudge(e.relative)      # 0.2.132: which way a click swings
		var sens: float = SENS * float(Settings.get_v("motion_sensitivity"))
		yaw -= e.relative.x * sens
		pitch = clamp(pitch - e.relative.y * sens * (-1.0 if Settings.get_v("invert_y") else 1.0), -1.45, 1.35)
	if e.is_action_pressed("camera"):
		first_person = not first_person
		_apply_camera()
	if e.is_action_pressed("kick"): melee.kick()
	if e.is_action_pressed("throw") and not BaseBuild.busy: melee.throw()
	if e.is_action_pressed("dodge"): melee.dodge()
	if e.is_action_pressed("crouch") and melee.try_slide():
		return
	if e.is_action_pressed("crouch"):
		crouching = not crouching
	if e.is_action_pressed("interact"):
		if InteractMenu.inst and InteractMenu.inst.shown: InteractMenu.inst.run(InteractMenu.inst.sel)
		else: _interact()
	if e.is_action_pressed("inventory"):
		var ui = get_tree().current_scene.get("inv_ui")
		if ui: ui.toggle(null)
	if e.is_action_pressed("heal"):
		inv.quick_heal()
	if e.is_action_pressed("craft"):
		var cu = get_tree().current_scene.get("craft_ui")
		if cu: cu.toggle()
	if e.is_action_pressed("build"):
		var bb = get_tree().current_scene.get("base")
		if bb: bb.toggle()
	if e.is_action_pressed("carry"):
		_carry_start()
	if e.is_action_released("carry"):
		_carry_drop(false)
	if e.is_action_pressed("aim") and carried:
		_carry_drop(true)
		get_viewport().set_input_as_handled()
		return
	# 0.2.74: a hand tool held and no gun up: right-click opens the tool's own menu (a hammer builds, spanners work on the car)
	if e.is_action_pressed("aim") and not armed() and melee.hand_tool != "" and strap_kind == "" and vehicle == null and not BaseBuild.busy:
		match str(Melee.TOOL_MENUS.get(melee.hand_tool, "")):
			"build":
				var bb = get_tree().current_scene.get("base")
				if bb: bb.toggle()
			"car":
				_work_on_car()
		get_viewport().set_input_as_handled()
		return
	if e.is_action_pressed("torch") and not vehicle:
		_torch_key()
	if e.is_action_pressed("board") and not vehicle:
		_board_up()
	if e.is_action_pressed("work_on_car") and not vehicle:
		_work_on_car()
	if e.is_action_pressed("reload") and gun():
		gun().start_reload()
	# 0.2.68: straps: Use one in the inventory (0.2.74: no J key), click the load, click where it ties off; right-click
	# puts it away
	if strap_kind != "" and e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT:
			_strap_click()
			get_viewport().set_input_as_handled()
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			strap_end("Strap put away.")
			get_viewport().set_input_as_handled()
	if e.is_action_pressed("holster"):
		if melee.hand_tool != "" and holstered:
			melee.hand_tool = ""             # 0.2.74: H with a tool in hand pockets it (and the gun comes back next time)
		elif holstered and melee.slot_weapon != "":
			melee.slot_weapon = ""           # 0.2.120: H with a melee weapon up: down to your fists
		else:
			holstered = not holstered
			melee.slot_weapon = ""           # (H is always bare hands, never a weapon out of your pockets)
	if e.is_action_pressed("weapon_next"): _select(gun_i + 1)
	if e.is_action_pressed("weapon_prev"): _select(gun_i - 1)
	for i in 2:
		if e.is_action_pressed("slot_%d" % (i + 1)):
			# 1 = primary, 2 = secondary
			var sl := "primary" if i == 0 else "secondary"
			var want = inv.equip.get(sl)
			if want and Melee.is_weapon(str(want.id)):
				# 0.2.120: a melee weapon in that slot: guns away, it comes up in your hand
				holstered = true
				melee.hand_tool = ""
				melee.slot_weapon = sl
				continue
			for j in guns.size():
				if guns[j].has_meta("stack") and guns[j].get_meta("stack") == want:
					_select(j)
					melee.slot_weapon = ""

func _apply_camera() -> void:
	var c := active_camera()
	c.current = true
	body_mesh.visible = vehicle == null
	rig.hide_head(first_person)
	camera_changed.emit(c)

func _physics_process(dt: float) -> void:
	hurt_flash = max(hurt_flash - dt * 1.5, 0.0)
	if dead:
		respawn_t -= dt
		if respawn_t <= 0.0:
			_respawn()
		return
	if not active:
		return
	if vehicle and seat > 0:
		_ride(dt)
		return
	if vehicle:
		global_position = vehicle.seat_position()
		return
	_carry_tick(dt)
	if hp < 100.0:
		hp = min(hp + dt * (2.0 if Settings.creative() else 0.4), 100.0)
	# the body follows the eyes: straight away when moving or holding a gun up, otherwise only once you've
	# looked more than ~70° round (it shuffles round to keep up)
	var inp0 := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var diff := wrapf(yaw - body_yaw, -PI, PI)
	var limit := deg_to_rad(35.0 if armed() else 70.0)
	if melee and melee.swing >= 0.0:
		# 0.2.119: a swing goes where you're looking: the body turns square to it straight away (it went where the
		# body happened to be facing, up to 70 degrees off)
		if melee._target != null and is_instance_valid(melee._target) and not melee._target.dead:
			var d: Vector3 = (melee._target as Node3D).global_position - global_position
			melee.face_yaw = atan2(-d.x, -d.z)
		body_yaw = lerp_angle(body_yaw, melee.face_yaw, clamp(dt * 22.0, 0.0, 1.0))
	elif inp0.length() > 0.1 or (armed() and (ads > 0.1 or Input.is_action_pressed("fire"))):
		body_yaw = lerp_angle(body_yaw, yaw, clamp(dt * 9.0, 0.0, 1.0))
	elif abs(diff) > limit:
		body_yaw = lerp_angle(body_yaw, yaw - sign(diff) * limit * 0.85, clamp(dt * 7.0, 0.0, 1.0))
		turning = 0.3
	turning = max(turning - dt, 0.0)
	rotation.y = body_yaw
	# 0.2.119: a blow landing shakes the view a little (trauma, squared: a punch barely, the sledge plenty) and kicks it
	# the way the weapon went
	trauma = maxf(trauma - dt * 1.6, 0.0)
	kick_yaw = move_toward(kick_yaw, 0.0, dt * (0.08 + absf(kick_yaw) * 10.0))
	var tr2 := trauma * trauma
	var tt := Time.get_ticks_msec() * 0.001
	head.rotation = Vector3(pitch + tr2 * 0.025 * sin(tt * 47.0), wrapf(yaw - body_yaw, -PI, PI) + kick_yaw + tr2 * 0.02 * sin(tt * 39.0 + 1.3), tr2 * 0.03 * sin(tt * 31.0 + 2.1))
	rig.mods.look_yaw = clamp(wrapf(yaw - body_yaw, -PI, PI), -1.3, 1.3)
	rig.mods.look_pitch = clamp(pitch, -1.1, 1.0) * 0.85
	var target_h := 1.1 if crouching else 1.62
	head.position.y = lerp(head.position.y, target_h, 10 * dt)
	var inp := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if InventoryUI.typing: inp = Vector2.ZERO          # typing in the inventory search box (0.2.58)
	var speed := CROUCH if crouching else (RUN if (Input.is_action_pressed("sprint") and melee.can_sprint()) else JOG)
	if ads > 0.5: speed = min(speed, WALK * 1.3)
	speed *= melee.speed_mul()
	# 0.2.86: water (floods, rivers, the sea): wading slows you, past chest deep you swim
	_wet_t -= dt
	if _wet_t <= 0.0:
		_wet_t = 0.2
		_wet_h = WaterLevel.at(global_position.x, global_position.z)
	var wd := _wet_h - global_position.y
	var was := swimming
	swimming = wd > 1.3
	# swimming you pass under and alongside hulls instead of shoving them over (a moving character is an immovable
	# wall to a boat: one surfacing under a hull flipped it)
	if swimming != was or (swimming and _wet_t >= 0.19):
		_boat_exceptions(swimming)
	if wd > 0.4: speed *= lerpf(1.0, 0.4, clampf((wd - 0.4) / 0.9, 0.0, 1.0))
	melee.tick(dt)
	if melee.climbing():
		return
	_noise_t -= dt
	if _noise_t <= 0.0 and velocity.length() > 0.5:
		_noise_t = 0.5
		Hearing.emit(get_tree(), global_position, 14.0 if speed >= RUN else (6.0 if not crouching else 1.5), "steps", self)
	# (0.2.91: the footstep sounds are gone: the user didn't want them)
	var dir := (Basis(Vector3.UP, yaw) * Vector3(inp.x, 0, inp.y)).normalized()
	var accel := 10.0 if is_on_floor() else 2.0
	if melee.lock_t > 0.0:
		# a slide or a hop: it carries, you don't steer
		velocity.x = move_toward(velocity.x, 0.0, 4.0 * dt)
		velocity.z = move_toward(velocity.z, 0.0, 4.0 * dt)
	else:
		velocity.x = move_toward(velocity.x, dir.x * speed, accel * speed * dt)
		velocity.z = move_toward(velocity.z, dir.z * speed, accel * speed * dt)
	if (Input.is_action_just_pressed("jump") or (not is_on_floor() and Input.is_action_pressed("jump") and velocity.y < 1.5)) and melee.try_mantle():
		return
	if aboard != null and _aboard_step(dt):
		pass
	elif swimming:
		# float with the head out; Space swims up, crouch dives
		var want := clampf((_wet_h - 1.35 - global_position.y) * 2.0, -1.5, 1.5)
		if Input.is_action_pressed("jump"): want = 1.6
		elif crouching: want = -1.6
		velocity.y = move_toward(velocity.y, want, 6.0 * dt)
	elif not is_on_floor():
		velocity.y -= 9.8 * dt
	elif Input.is_action_just_pressed("jump") and interact_target is BuildWindow and (interact_target as BuildWindow).passable():
		(interact_target as BuildWindow).climb(self)          # through the window
	elif Input.is_action_just_pressed("jump") and not crouching:
		velocity.y = JUMP
	if aboard == null:
		StepUp.slide(self)
		_aboard_check()
	# legs: which clip set, how fast, and which way we're going relative to the body
	var hv := Vector3(velocity.x, 0, velocity.z)
	var lv := Basis(Vector3.UP, body_yaw).inverse() * hv
	var ang := atan2(-lv.x, -lv.z)
	var spd := hv.length()
	if turning > 0.0 and spd < 0.2: spd = 0.6                 # shuffle the feet round
	var set_name := "unarmed"
	if armed() and not gun().def.get("pistol", false): set_name = "rifle"
	rig.locomote(set_name, spd, crouching, ang)
	# off the ground for more than a moment (a jump, a drop): the jump pose (BodyMods._air_pose), no running legs;
	# 0.2.113: the knees give on landing by how hard it was, the feet are put on the ground (eased off running)
	var was_air := air_t
	air_t = 0.0 if is_on_floor() else air_t + dt
	if air_t > 0.0: _fall_v = minf(_fall_v, velocity.y)
	if air_t == 0.0 and was_air > 0.2:
		rig.mods.land = clampf(-_fall_v / 9.0, 0.25, 1.0)
	if air_t == 0.0: _fall_v = 0.0
	rig.airborne = air_t > 0.08 and not swimming
	rig.mods.air = move_toward(rig.mods.air, 1.0 if rig.airborne else 0.0, dt * (8.0 if rig.airborne else 12.0))
	rig.mods.vy = velocity.y
	rig.mods.air_t = air_t
	rig.mods.on_ground = is_on_floor() and not swimming
	rig.mods.land = move_toward(rig.mods.land, 0.0, dt * 2.6)
	rig.mods.feet_w = 1.0 - smoothstep(2.2, 4.5, spd)
	if global_position.y < -50:
		global_position.y = 50

var _noise_t := 0.0
## 0.2.93: footsteps, by what's underfoot (Ambience.ground_kind): leaf litter crunching in the forest, grit on dirt,
## a swish through grass, gravel, sand, a tap on the seal and floors. A step every stride (longer running), softer
## crouched; splashing through water instead past ankle deep.
var _step_d := 0.0
var _step_snd: AudioStreamPlayer3D
var _step_i := 0
func _footsteps(dt: float, speed: float) -> void:
	var hv := Vector2(velocity.x, velocity.z).length()
	if (not is_on_floor() and aboard == null) or hv < 0.4 or swimming:
		_step_d = minf(_step_d, 0.3)
		return
	_step_d += hv * dt
	var stride := 1.5 if speed >= RUN else (0.55 if crouching else 0.8)
	if _step_d < stride: return
	_step_d = 0.0
	if _step_snd == null:
		_step_snd = AudioStreamPlayer3D.new()
		_step_snd.unit_size = 3.0
		_step_snd.max_distance = 40.0
		_step_snd.max_polyphony = 3
		add_child(_step_snd)
		_step_snd.position = Vector3(0, 0.05, 0)
	var col: Object = null
	for i in get_slide_collision_count():
		var sc := get_slide_collision(i)
		if sc.get_normal().y > 0.6: col = sc.get_collider(); break
	var kind := "seal" if aboard != null else Ambience.ground_kind(get_tree().current_scene, global_position, col)
	_step_i = (_step_i + 1 + randi() % 4) % 5
	_step_snd.stream = Ambience.step_stream(kind, _step_i)
	_step_snd.volume_db = (-14.0 if crouching else (-3.0 if speed >= RUN else -8.0)) + (2.0 if kind == "leaves" else 0.0)
	_step_snd.pitch_scale = randf_range(0.9, 1.1)
	_step_snd.play()

var swimming := false
## 0.2.86: standing on a boat's deck you ride it: carried in the boat's own frame, walking on its deck, and not
## colliding with it (a character is an immovable wall to a rigid body: standing on a yacht in a hard turn laid it
## over 35 degrees). Jump, walk off its edge or onto something else and you're off.
var aboard: Node3D = null
var _ab_local := Vector3.ZERO
var _ab_yaw := 0.0
func _aboard_check() -> void:
	if not is_on_floor(): return
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var b := c.get_collider()
		if b is Boat and c.get_normal().y > 0.6:
			aboard = b
			add_collision_exception_with(b)
			_ab_local = (b as Node3D).global_transform.affine_inverse() * global_position
			_ab_yaw = (b as Node3D).global_rotation.y
			return

func _aboard_off(keep_v: bool) -> void:
	if aboard and is_instance_valid(aboard):
		remove_collision_exception_with(aboard)
		if keep_v: velocity += (aboard as RigidBody3D).linear_velocity
	aboard = null

func _aboard_step(dt: float) -> bool:
	if not is_instance_valid(aboard):
		aboard = null
		return false
	var b := aboard as RigidBody3D
	if Input.is_action_just_pressed("jump") and not crouching:
		_aboard_off(true)
		velocity.y = JUMP
		return false
	var bx := b.global_transform
	# turn with the boat
	var dy := wrapf(b.global_rotation.y - _ab_yaw, -PI, PI)
	_ab_yaw = b.global_rotation.y
	yaw += dy; body_yaw += dy
	# walk across the deck: the walking velocity, in the boat's frame
	var walk := Vector3(velocity.x, 0, velocity.z)
	var lw := bx.basis.inverse() * walk
	lw.y = 0.0
	var loc := _ab_local + lw * dt
	var p := bx * loc
	# feet on the deck under you (not some other thing): or you've stepped off
	var q := PhysicsRayQueryParameters3D.create(p + bx.basis.y * 1.0, p - bx.basis.y * 1.2, 0xFFFFFFFF, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or hit.collider != b:
		_aboard_off(true)
		global_position = p
		return false
	p = hit.position
	_ab_local = bx.affine_inverse() * p
	global_position = p
	return true
var _boat_ex: Array = []
func _boat_exceptions(on: bool) -> void:
	for b in _boat_ex:
		if is_instance_valid(b): remove_collision_exception_with(b)
	_boat_ex.clear()
	if not on: return
	for b in get_tree().get_nodes_in_group("boats"):
		if (b as Node3D).global_position.distance_to(global_position) < 40.0:
			add_collision_exception_with(b)
			_boat_ex.append(b)
var _wet_t := 0.0
var _wet_h := -INF
var turning := 0.0
var air_t := 0.0
var _fall_v := 0.0
func _process(dt: float) -> void:
	if first_person and vehicle == null and rig and not dead:
		# eyes: just in front of the head bone, so looking down shows your own body. 0.2.141 (the user: looking straight
		# down showed the inside of the collar, "the player's back down to the waist"): looking down the eyes come
		# forward and up out over the chest, the way a real neck bends (the "true first person" fix: an offset forward
		# with the downward look), and anything within a hand's width of them (the collar, the shoulders) isn't drawn
		var dn := clampf(-pitch / 1.25, 0.0, 1.0)
		cam_fp.global_position = rig.head_position() + Basis(Vector3.UP, yaw) * Vector3(0, 0.07 + 0.05 * dn, -0.11 - 0.16 * dn)
		cam_fp.near = lerpf(0.03, 0.17, smoothstep(0.15, 0.7, dn))
	inv.tick(dt)
	_hold_gun(dt)
	_update_interact()

# ---------------------------------------------------------------- guns
func gun() -> Gun:
	return guns[gun_i] if gun_i < guns.size() else null

func give_gun(k: String, rounds := -1) -> Gun:
	for g in guns:
		if g.key == k:
			g.reserve += rounds if rounds > 0 else int(g.def.mag) * 3
			return g
	var g := Gun.new()
	add_child(g)
	g.setup(k, self)
	g.excludes = [get_rid()]
	g.reserve = rounds if rounds >= 0 else int(g.def.mag) * 4
	g.visible = false
	guns.append(g)
	if guns.size() == 1:
		_select(0)
	return g

func _select(i: int) -> void:
	if guns.is_empty():
		return
	gun_i = posmod(i, guns.size())
	holstered = false
	for j in guns.size():
		guns[j].visible = j == gun_i

## Is a gun out and in the hands?
func armed() -> bool:
	return gun() != null and vehicle == null and active and not dead and not holstered and carried == null and inv.using.is_empty()

## Where the gun sits and points this frame, and what the hands do about it
func _hold_gun(dt: float) -> void:
	var g := gun()
	var show := armed()
	for x in guns:
		x.visible = show and x == g
	var ik: Dictionary = rig.mods.ik
	if not show:
		ik.clear()
		return
	var sprinting := Input.is_action_pressed("sprint") and velocity.length() > 3.2 and not crouching    # (RUN 4.4, JOG 2.6)
	var aiming := Input.is_action_pressed("aim") and not sprinting and not get_tree().paused
	ads = move_toward(ads, 1.0 if aiming else 0.0, dt * 6.0)
	low_ready = move_toward(low_ready, 1.0 if sprinting else 0.0, dt * 5.0)
	recoil = move_toward(recoil, 0.0, dt * (0.6 + recoil * 8.0))
	kick = move_toward(kick, 0.0, dt * 0.9)
	sway_t += dt * (1.0 + velocity.length() * 0.9)
	var pistol: bool = g.def.get("pistol", false)
	# the eye and where it's looking
	var cam := active_camera()
	var eye_pos: Vector3 = cam_fp.global_position if first_person else rig.head_position() + Basis(Vector3.UP, yaw) * Vector3(0, 0.07, -0.08)
	var look := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch + recoil)
	if not first_person:
		# shoulder view: the gun points at whatever's under the crosshair
		var c_from := cam.global_position
		var c_dir := -cam.global_transform.basis.z
		var q := PhysicsRayQueryParameters3D.create(c_from, c_from + c_dir * 600.0, Gun.MASK, [get_rid()])
		var h := get_world_3d().direct_space_state.intersect_ray(q)
		aim_point = h.position if h else c_from + c_dir * 600.0
		var to := (aim_point - eye_pos).normalized()
		if to.length() > 0.5:
			look = Basis.looking_at(to, Vector3.UP)
	else:
		aim_point = eye_pos - look.z * 100.0
	var bob := Vector3(sin(sway_t * 1.1) * 0.006, abs(sin(sway_t * 1.1)) * 0.008, 0) * (1.0 - ads * 0.8)
	var cyc: float = g.cycling / 0.9 if g.cycling > 0.0 else 0.0
	g.global_transform = WeaponHold.place(g, Transform3D(look, eye_pos), {"ads": ads, "low": low_ready, "reload": g.reload_phase(), "cycle": cyc, "kick": kick, "bob": bob})
	WeaponHold.hands(rig, g, global_transform.basis)
	# scope: the magnified window while aiming down a scoped rifle
	if scope_view:
		scope_view.set_active(ads > 0.85 and g.def.get("scope", 0.0) > 0.0, g, look, eye_pos)
	# pulling the trigger
	var auto: bool = g.def.action in ["semi", "revolver"]
	var want := Input.is_action_just_pressed("fire") and not BaseBuild.busy and not InteractMenu.blocking()
	if want and low_ready < 0.3 and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not get_tree().paused:
		var origin := eye_pos
		var dir := (aim_point - eye_pos).normalized()
		var spread := (0.012 if not pistol else 0.008) * (1.0 - ads) + velocity.length() * 0.003 + (0.0 if is_on_floor() else 0.03)
		if crouching: spread *= 0.7
		if g.fire(origin, dir, spread):
			var m = get_tree().current_scene
			if m and "net" in m and m.net: m.net.shot(origin, dir, g.key)
			recoil += float(g.def.recoil) * randf_range(0.8, 1.2) * (0.6 if crouching else 1.0)
			yaw += randf_range(-0.3, 0.3) * float(g.def.recoil) * 0.4
			kick = float(g.def.kick)
	if g.ammo <= 0 and g.reserve > 0 and g.reloading <= 0.0 and Input.is_action_just_pressed("fire") and not InteractMenu.blocking():
		g.start_reload()

## What's in front of you that F does something with: a box to open, something to pick up
func _look_target() -> Node:
	var cam := active_camera()
	if cam == null: return null
	var from := cam.global_position
	var dir := -cam.global_transform.basis.z
	var reach := 3.2 if first_person else 5.6           # the shoulder camera sits back behind you
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * reach, 1 | (1 << 2) | (1 << 3) | (1 << 4), [get_rid()])
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty(): return null
	if (h.position as Vector3).distance_to(global_position + Vector3(0, 1.0, 0)) > 2.8: return null
	var n: Node = h.collider
	for _i in 4:
		if n == null: break
		if n is Car:
			var lz := (n as Car).to_local(h.position).z
			var mn: Array = (n as Car).def.min
			var ext: Array = (n as Car).def.ext
			if InventoryUI.is_container(n) and lz < float(mn[0]) + float(ext[0]) * 0.3:
				return n                       # at the back: the boot / tray
			return null
		if n is RigidBody3D and n.get_meta("carryable", false) and not InventoryUI.is_container(n): return n
		if n is BasePiece and (n as BasePiece).kind != "crate": return null
		if n is Animal: return n if (n as Animal).dead and not (n as Animal).butchered else null      # 0.2.74: a carcass
		if n is BuildLift: return n
		if n is Boards or n is BuildDoor or n is BuildWindow or n is BuildRoller or InventoryUI.is_container(n) or (n.is_in_group("pickups") and n.has_meta("items")): return n
		n = n.get_parent()
	return null

func _update_interact() -> void:
	interact_hint = ""
	interact_target = null
	if vehicle or dead or not active: return
	var t := _look_target()
	if t == null:
		# anything lying right at your feet
		for pk in get_tree().get_nodes_in_group("pickups"):
			if pk.has_meta("items") and (pk as Node3D).global_position.distance_to(global_position + Vector3(0, 0.4, 0)) < 1.4:
				t = pk
				break
	if t:
		interact_target = t
		if t is RigidBody3D and t.get_meta("carryable", false) and not InventoryUI.is_container(t):
			interact_hint = "Middle mouse  pick it up"
			return
		if t is BuildLift:
			interact_hint = (t as BuildLift).hint()
			return
		if t is Animal:
			interact_hint = (t as Animal).hint()
			return
		if t is BuildDoor or t is BuildWindow or t is BuildRoller or t is Boards:
			interact_hint = t.hint()
			if (t is BuildDoor or t is BuildWindow) and t.boards == null and _can_board(t):
				interact_hint += "   ·   G  board it up"
			return
		if InventoryUI.is_container(t):
			var nm := "box"
			if t.has_meta("forge"): nm = str(t.get_meta("forge").get("name", "box")).replace(" (old scan)", "")
			elif t.has_meta("container_name"): nm = t.get_meta("container_name")
			interact_hint = "F  Open %s" % nm.to_lower()
		else:
			interact_hint = "F  Pick up %s" % WorldItem.label(t)
		return
	for c in get_tree().get_nodes_in_group("vehicles"):
		if c.global_position.distance_to(global_position) < 4.0 and c.driver == null:
			interact_hint = "F  Get in"
			return

func _interact() -> void:
	var t := interact_target
	var ui = get_tree().current_scene.get("inv_ui")
	if t and is_instance_valid(t):
		if t is RigidBody3D and t.get_meta("carryable", false) and not InventoryUI.is_container(t):
			return
		if t is BuildDoor:
			(t as BuildDoor).toggle(global_position)
			return
		if t is BuildWindow or t is BuildRoller:
			t.toggle()
			return
		if t is BuildLift:
			(t as BuildLift).use(self)
			return
		if t is Animal:
			(t as Animal).butcher(self)
			return
		if t is Boards:
			if inv.count("hammer") < 1:
				_toast("You need a hammer to prise the planks off")
				return
			var n := (t as Boards).pry()
			var left := inv.add(Items.fresh("plank", n))
			if left > 0: WorldItem.spawn(get_parent(), [Items.fresh("plank", left)], global_position + Vector3(0, 0.8, 0))
			return
		if InventoryUI.is_container(t):
			if ui: ui.show_with(t)
			return
		var items: Array = t.get_meta("items", [])
		for s in items.duplicate():
			var left := inv.add(s)
			if left > 0:
				s.n = left
			else:
				items.erase(s)
		if items.is_empty():
			t.queue_free()
		elif ui:
			ui.flash("No room for all of it")
			ui.show_with(null)
		return
	_try_get_in()

# ---------------------------------------------------------------- working on a car (K): a shifter opens the garage on it
func _nearest_car(r: float) -> Car:
	var best: Car = null
	var bd := r
	for c in get_tree().get_nodes_in_group("vehicles"):
		if c is Car and c.driver == null and not c.has_meta("net_driven"):
			var d: float = (c as Car).global_position.distance_to(global_position)
			if d < bd:
				bd = d
				best = c
	return best

func _work_on_car() -> void:
	var c := _nearest_car(5.0)
	if c == null:
		return
	var main_node = get_tree().current_scene
	if main_node and main_node.get("car_care"):
		main_node.car_care.show_for(c)

# ---------------------------------------------------------------- boarding up (G): hammer, nails, planks
func _planks_for(t: Node) -> int:
	return 3 if t is BuildDoor else 2

func _can_board(t: Node) -> bool:
	return inv.count("hammer") > 0 and inv.count("nails") > 0 and inv.count("plank") >= _planks_for(t)

var nail_uses := 0                    # a box of nails does three jobs

func _board_up() -> void:
	var t := interact_target
	if not (t is BuildDoor or t is BuildWindow) or t.get("boards") != null:
		return
	if not _can_board(t):
		_toast("To board it up: a hammer, a box of nails and %d planks" % _planks_for(t))
		return
	var n := _planks_for(t)
	inv.take("plank", n)
	nail_uses += 1
	if nail_uses >= 3:
		nail_uses = 0
		inv.take("nails", 1)
	# on your side of it
	var frame: Node3D = (t as BuildDoor).pivot if t is BuildDoor else t
	var side := 1 if frame.to_local(global_position).z > 0.0 else -1
	if Buildings.inst:
		Buildings.inst.board(t, side, n)
	var a := AudioStreamPlayer3D.new()
	a.stream = Gun.sfx("hammer_nails")
	add_child(a)
	a.play()
	get_tree().create_timer(1.5).timeout.connect(a.queue_free)
	Hearing.emit(get_tree(), global_position, 25.0, "hammering", self)

# ---------------------------------------------------------------- torch on the gun (T)
## T: the gun in your hands has a torch taped on? switch it. Taping one on is a recipe in the craft menu (0.2.116).
func _torch_key() -> void:
	var g := gun()
	if g == null or holstered or g.def.has("tool"):
		return
	if g.light:
		g.toggle_light()
		var st = g.get_meta("stack") if g.has_meta("stack") else null
		if st: st.data["torch_on"] = g.light.visible
		return
	_toast("No torch on this gun: tape one on in the craft menu (N)")

## Which gun a taped torch would go on: the one in your hands, else the first one you're carrying without one
func torch_target() -> Gun:
	var g := gun()
	if g and not g.def.has("tool") and g.taped == null:
		return g
	for o in guns:
		var q := o as Gun
		if q and is_instance_valid(q) and not q.def.has("tool") and q.taped == null:
			return q
	return null

func tape_torch(g: Gun) -> void:
	if g == null: return
	var st = g.get_meta("stack") if g.has_meta("stack") else null
	if st:
		st.data["torch"] = true
		st.data["torch_on"] = true
	g.add_taped_torch()
	g.toggle_light()
	_toast("Torch taped to the %s. T switches it." % g.def.get("name", g.key))

var _toast_t := 0.0
var toast_text := ""
func _toast(t: String) -> void:
	toast_text = t
	_toast_t = 3.0

# ---------------------------------------------------------------- carrying things (middle mouse)
func _carry_start() -> void:
	if vehicle or dead or carried: return
	var cam := active_camera()
	var from := cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from - cam.global_transform.basis.z * (3.0 if first_person else 5.5), 0xFFFF, [get_rid()])
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	if h.is_empty() or not (h.collider is RigidBody3D): return
	var rb := h.collider as RigidBody3D
	if rb.freeze and rb.get_meta("carryable", false):
		rb.freeze = false                      # furniture: asleep till you pick it up
	if rb is VehicleBody3D or rb.is_in_group("vehicles") or rb.freeze or rb.mass > Items.CARRY_MAX_KG: return
	if (h.position as Vector3).distance_to(global_position + Vector3(0, 1.0, 0)) > 2.6: return
	carried = rb
	carry_dist = clamp(from.distance_to(rb.global_position), 1.1, 1.9) if first_person else 1.6
	add_collision_exception_with(rb)
	rb.sleeping = false
	rb.gravity_scale = 0.0

func _carry_drop(throw: bool) -> void:
	if carried == null: return
	var rb := carried
	carried = null
	if not is_instance_valid(rb): return
	rb.gravity_scale = 1.0
	if throw:
		var dir := -active_camera().global_transform.basis.z
		rb.linear_velocity = velocity + dir * clamp(260.0 / max(rb.mass, 1.0), 4.0, 16.0) + Vector3(0, 1.5, 0)
		rb.angular_velocity = Vector3(randf_range(-4, 4), randf_range(-4, 4), randf_range(-4, 4))
	get_tree().create_timer(0.5).timeout.connect(func():
		if is_instance_valid(rb): remove_collision_exception_with(rb))

func _carry_tick(dt: float) -> void:
	if carried == null: return
	if not is_instance_valid(carried) or vehicle or dead:
		carried = null
		return
	var cam := active_camera()
	var eye: Vector3 = head.global_position
	var target := eye - cam.global_transform.basis.z * carry_dist + Vector3(0, -0.25, 0)
	var err := target - carried.global_position
	if err.length() > 2.5:
		_carry_drop(false)           # snagged on something
		return
	carried.linear_velocity = err * 14.0 + velocity * 0.5
	carried.angular_velocity = carried.angular_velocity.lerp(Vector3.ZERO, clamp(dt * 8.0, 0.0, 1.0))

# ---------------------------------------------------------------- getting hurt
## Bullets (Gun) call this with damage per body part
func take_hit(parts: Dictionary, dir: Vector3, point: Vector3, force: float, attacker: Node, _impulse := -1.0) -> void:
	var total := 0.0
	for k in parts:
		total += float(parts[k]) * (0.55 if k != "head" else 0.8)
	take_damage(total, point - dir, dir * force, point)

func take_damage(amount: float, from: Vector3, impulse := Vector3.ZERO, point := Vector3.ZERO) -> void:
	if dead or Settings.get_v("god_mode") or DevRoom.safe():
		return
	if vehicle:
		amount *= 0.5
	hp -= amount
	hurt_flash = clamp(hurt_flash + amount / 40.0, 0.0, 1.0)
	hurt.emit(amount)
	if hp <= 0.0:
		_die(impulse, point)

func _die(impulse: Vector3, point: Vector3) -> void:
	if vehicle:
		_get_out()
	dead = true
	hp = 0.0
	respawn_t = 5.0
	shape.disabled = true
	rig.mods.ik.clear()
	rig.frozen = true
	rig.hide_head(false)
	ragdoll = Ragdoll.new()
	get_parent().add_child(ragdoll)
	ragdoll.owner_actor = self
	ragdoll.build(rig, velocity)
	rig.mods.ragdoll = ragdoll
	if impulse != Vector3.ZERO:
		ragdoll.push(rig.part_at(point), impulse * 8.0, point)
	for g in guns: g.visible = false
	# watch yourself drop from the shoulder camera
	first_person = false
	cam_tp.current = true
	camera_changed.emit(cam_tp)
	died.emit()

func _respawn() -> void:
	dead = false
	hp = 100.0
	melee.hunger = maxf(melee.hunger, 50.0)
	melee.thirst = maxf(melee.thirst, 50.0)
	melee.stamina = 100.0
	if ragdoll and is_instance_valid(ragdoll):
		ragdoll.queue_free()
	ragdoll = null
	rig.mods.ragdoll = null
	rig.frozen = false
	shape.disabled = false
	var main = get_tree().current_scene
	var spot: Vector3 = main.PUB if main and "PUB" in main else Vector3.ZERO
	for m in get_tree().get_nodes_in_group("forge_markers"):
		if m.has_meta("forge") and m.get_meta("forge").key == "player_spawn":
			spot = m.global_position
	var gy: float = main.height_at(spot.x, spot.z) if main and main.has_method("height_at") else spot.y
	global_position = Vector3(spot.x, gy + 1.0, spot.z)
	velocity = Vector3.ZERO
	_apply_camera()

## 0.2.90: riding as passenger or gunner: carried in the seat, turning with the car, looking round; the gunner
## swings the mounted gun with their aim and holds fire to shoot it
var seat := 0
var _ride_yaw := 0.0
func _ride(dt: float) -> void:
	var c = vehicle
	if not is_instance_valid(c) or c.occupant(seat) != self:
		vehicle = null
		seat = 0
		shape.disabled = false
		_apply_camera()
		return
	var cy: float = (c as Node3D).global_rotation.y
	yaw += wrapf(cy - _ride_yaw, -PI, PI)
	_ride_yaw = cy
	var feet: Vector3 = c.seat_world(seat)
	if seat == 1: feet += (c as Node3D).global_basis.y * (0.75 - 1.62)     # sat down: the eyes about 75 cm over the cushion
	global_position = feet
	velocity = Vector3.ZERO
	body_yaw = yaw
	rotation.y = yaw
	head.rotation = Vector3(pitch, 0.0, 0.0)
	if seat == 2 and c.mount:
		var fwd := -cam_fp.global_basis.z
		c.mount.aim(fwd, dt)
		if Input.is_action_pressed("fire"):
			if not c.mount.trigger(0.0) and c.mount.gun.ammo <= 0 and Input.is_action_just_pressed("fire"):
				_toast("Out of belt: R feeds 7.62 rounds in")

## Into a given seat of a given car (the interact menu)
func _ride_in(c, i: int) -> void:
	if c.occupant(i) != null or not c.has_seat(i): return
	if strap_kind != "": strap_end()
	_aboard_off(false)
	vehicle = c
	seat = i
	c.set_occupant(i, self)
	_ride_yaw = (c as Node3D).global_rotation.y
	add_collision_exception_with(c)
	c.add_collision_exception_with(self)
	shape.disabled = true
	_apply_camera()
	body_mesh.visible = false
	vehicle_changed.emit(c)
	_toast("In the passenger's seat" if i == 1 else "On the gun: aim, hold fire, R feeds a belt")

func _try_get_in(only: Node = null, driver_only := false) -> void:
	# 0.2.90: the free seat nearest you (the driver's door, the passenger's, or up behind the mounted gun).
	# 0.2.116: the menu's "Drive" skips this and goes straight to the wheel.
	for c in get_tree().get_nodes_in_group("vehicles"):
		if driver_only: break
		if only != null and c != only: continue
		if c.global_position.distance_to(global_position) >= (5.5 if only else 4.5): continue
		if not c.has_method("occupant"): continue
		var best := -1
		var bd := INF
		for i in 3:
			if not c.has_seat(i) or c.occupant(i) != null: continue
			var d: float = (c.seat_world(i) as Vector3).distance_to(global_position)
			if d < bd: bd = d; best = i
		if best <= 0: continue
		if strap_kind != "": strap_end()
		_aboard_off(false)
		vehicle = c
		seat = best
		c.set_occupant(best, self)
		_ride_yaw = (c as Node3D).global_rotation.y
		add_collision_exception_with(c)
		c.add_collision_exception_with(self)
		shape.disabled = true
		_apply_camera()
		body_mesh.visible = false
		vehicle_changed.emit(c)
		_toast("In the passenger's seat" if best == 1 else "On the gun: aim, hold fire, R feeds a belt")
		return
	for c in get_tree().get_nodes_in_group("vehicles"):
		if only != null and c != only: continue
		if c.global_position.distance_to(global_position) < (5.0 if only else 4.0) and c.driver == null:
			if strap_kind != "": strap_end()
			c.set_meta("player_car", true)          # saved with the world from now on
			_aboard_off(false)
			vehicle = c
			c.driver = self
			add_collision_exception_with(c)
			c.add_collision_exception_with(self)
			shape.disabled = true
			body_mesh.visible = false
			# 0.2.68: the chase camera starts where your own camera was and swings round behind the car (it used to
			# fly in from wherever it was left, often the other side of the map)
			var from_cam := get_viewport().get_camera_3d()
			if from_cam and c.cam_chase: c.cam_chase.global_transform = from_cam.global_transform
			c.active_camera().current = true
			camera_changed.emit(c.active_camera())
			vehicle_changed.emit(c)
			return

func _get_out() -> void:
	var c = vehicle
	var was := seat
	if seat > 0 and c.has_method("set_occupant"): c.set_occupant(seat, null)
	else: c.driver = null
	vehicle = null
	seat = 0
	# step out the driver's side if it's clear, else the other side, else over the roof
	var spot: Vector3 = c.global_position + Vector3(0, 2.4, 0)
	var sides := [-1.0, 1.0] if was != 1 else [1.0, -1.0]
	if was == 2: sides = []
	if was == 2: spot = c.global_transform * Vector3(0.0, 0.0, float(c.seat_local(2).z) - 1.6) + Vector3(0, 0.3, 0)     # off the back
	if c.has_method("exit_spot"):
		spot = c.exit_spot()          # 0.2.85: boats (on deck, or over the side of a small one)
		sides = []
	for side in sides:
		var p: Vector3 = c.global_transform * Vector3(side * 1.55, 0.0, 0.05)
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = shape.shape
		q.transform = Transform3D(Basis(), p + Vector3(0, 0.95, 0))
		q.exclude = [get_rid(), c.get_rid()]
		if get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			spot = p
			break
	global_position = spot
	velocity = Vector3.ZERO
	get_tree().create_timer(0.6).timeout.connect(func():
		remove_collision_exception_with(c)
		c.remove_collision_exception_with(self))
	yaw = c.rotation.y
	shape.disabled = false
	_apply_camera()
	vehicle_changed.emit(null)
