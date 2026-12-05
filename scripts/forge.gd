class_name Forge
extends Node3D
## Forge mode (Z, was O): fly as the Oracle and build the world.
##   hold X     the spawn menu, GMod's Q menu: up while X is held, click a thing and it spawns where you're aiming
##   Tab        palette (vehicles, props, plants, NPCs and spawns)       1 Place   2 Phys gun   3 Delete   4 Terrain
##   WASD fly · Space up · Ctrl down · Shift fast · - / = speed           F inspect what you're looking at · P drop the player here
##   Place:    LMB place · wheel or R rotate · G toggle snap-to-ground
##   Phys gun: hold LMB to grab (it turns with you, like GMod) · wheel pull / push · hold E + mouse rotate (Shift snaps 45°)
##             · RMB freeze where it is · R unfreeze what you aim at
##   Terrain:  LMB raise · RMB lower · Shift+LMB smooth · Ctrl+LMB flatten · wheel brush size · [ ] strength
##   0.2.83 (ForgeWorld, the Builder tab): 5 Building (click 4 corners) · 6 Road (click nodes, Enter lays it)
##             · 7 Bridge (click both ends) · Backspace / RMB takes the last click back · Delete takes buildings, roads
##             and bridges too
##   Ctrl+S save layout (and terrain) · Z undo (hold Z: back to human) · Esc closes the palette, then the pause menu

var LAYOUT := WorldDef.user_dir() + "forge/layout.json"          # 0.2.102: each world its own
const SHIPPED := "res://forge/layout.json"
## Models you can walk into or drive under: their collision follows the mesh (a static trimesh), not a hull round it
const WALK_IN := ["village_hq", "servo_canopy"]
const BIG_PROPS := ["village_hq", "servo_canopy", "hut", "quonset", "boxes", "cont1", "bridge", "cliff1", "cliff2", "bould1", "bould2", "bould3", "rface1", "rface2", "trunk2", "bench"]
const MARKERS := {"scav": Color(0.9, 0.35, 0.2), "zombie": Color(0.45, 0.75, 0.3), "loot": Color(0.95, 0.8, 0.25), "player_spawn": Color(0.3, 0.6, 1.0), "vehicle_spawn": Color(0.7, 0.4, 0.95)}
const TOOLS := ["Place", "Phys gun", "Delete", "Terrain", "Building", "Road", "Bridge", "Boat ramp / jetty", "Town brush"]

var main
var active := false
var palette_open := false
var hold_menu := false        # the palette is up because X is held: clicking spawns, letting go closes it
var cam: Camera3D
var yaw := 0.0
var pitch := 0.0
var speed := 25.0
var tool := 0
var selected := {}            # {"type": "vehicle"/"prop"/"plant"/"marker", "key": ...}
var place_yaw := 0.0
var ghost: Node3D
var snap_ground := true
var objects: Array = []       # everything the Forge placed (saved to the layout)
var undo: Array = []
# phys gun
var held: Node3D = null
var held_dist := 5.0
var held_local := Vector3.ZERO
var held_rot := false
var held_rel := Basis()       # 0.2.74: the held thing's turn relative to which way you face (GMod: it turns with you)
var beam: MeshInstance3D
var beam_mesh: ImmediateMesh
# terrain
var brush := 12.0
var strength := 0.6
var flatten_h := 0.0
var terrain_dirty := false
var edit_t := 0.0
# ui
var ui: CanvasLayer
var hud: Label
var xhair: Label
var palette: PanelContainer
var inspector: PanelContainer
var inspect_target: Node3D
var fw: ForgeWorld            # 0.2.83: buildings, roads and bridges
var pal_tabs: TabContainer
var boat_steer := ""            # 0.2.85: what boats are placed with ("" = the boat's own)
var boat_motor := ""

func setup(m) -> void:
	main = m
	process_mode = Node.PROCESS_MODE_PAUSABLE
	cam = Camera3D.new()
	cam.far = 32000
	cam.near = 0.05
	cam.fov = 75
	cam.add_to_group("cameras")
	add_child(cam)
	beam_mesh = ImmediateMesh.new()
	beam = MeshInstance3D.new()
	beam.mesh = beam_mesh
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.albedo_color = Color(0.35, 0.75, 1.0)
	bm.emission_enabled = true
	bm.emission = Color(0.3, 0.7, 1.0)
	bm.emission_energy_multiplier = 3.0
	beam.material_override = bm
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)
	fw = ForgeWorld.new()
	fw.name = "World"
	add_child(fw)
	fw.setup(self)
	_build_ui()
	load_layout()

# ---------------------------------------------------------------- on / off
func toggle() -> void:
	active = not active
	var p: Player = main.player
	if active:
		if p.vehicle: p._get_out()
		p.active = false
		cam.global_position = p.head.global_position + Vector3(0, 1.0, 0)
		yaw = p.yaw
		pitch = p.pitch
		cam.current = true
		main.terrain.set_camera(cam)
		main.terrain.set_collision_target(cam)
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		_release()
		fw.cancel()
		_set_palette(false)
		inspector.visible = false
		if ghost: ghost.queue_free(); ghost = null
		# drop the human under the Oracle
		var hit := _ray(cam.global_position, Vector3.DOWN, 3000.0)
		var pos: Vector3 = hit.position if hit else cam.global_position
		p.global_position = pos + Vector3(0, 0.2, 0)
		p.velocity = Vector3.ZERO
		p.yaw = yaw
		p.active = true
		p._apply_camera()
		main.terrain.set_collision_target(p)
	ui.visible = active
	beam.visible = false

func _unhandled_input(e: InputEvent) -> void:
	# 0.2.91: in the Forge, Z on its own is undo (Ctrl+Z also dropped you, Ctrl being fly-down); hold it to go
	# back to human. From outside, Z still takes you in.
	if e.is_action_pressed("forge") and not e.is_echo() and not get_tree().paused:
		if not active:
			if not Settings.creative():
				_toast_world("Forge is off in survival mode  ·  Esc  ->  Mode to switch to creative")
				return
			toggle()
		else:
			_z_down = 0.0
		get_viewport().set_input_as_handled()
		return
	if e.is_action_released("forge") and active and _z_down >= 0.0:
		if _z_down < Z_HOLD: _undo()
		_z_down = -1.0
		get_viewport().set_input_as_handled()
		return
	if not active or get_tree().paused:
		return
	if e.is_action_pressed("forge_menu"):
		hold_menu = false
		_set_palette(not palette_open)
		get_viewport().set_input_as_handled()
		return
	# 0.2.74: GMod's Q menu: up while X is held, gone when it's let go (watched in _process, the buttons eat key-ups)
	if e is InputEventKey and e.pressed and not e.echo and e.is_action("spawn_menu") and not inspector.visible:
		if not palette_open:
			hold_menu = true
			_release()
			_set_palette(true)
		get_viewport().set_input_as_handled()
		return
	if e.is_action_pressed("menu") and (palette_open or inspector.visible):
		_set_palette(false)
		inspector.visible = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		get_viewport().set_input_as_handled()
		return
	if palette_open or inspector.visible:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var sens: float = 0.0022 * float(Settings.get_v("motion_sensitivity"))
		if held and held_rot:
			# GMod's E + mouse: left / right turns it about straight up, up / down tips it towards / away from you.
			# It's the target turn that moves; the body's driven to it in _physics_process
			var yb := Basis(Vector3.UP, yaw)
			var b := yb * held_rel
			b = b.rotated(Vector3.UP, e.relative.x * 0.006)
			b = b.rotated(yb.x, e.relative.y * 0.006)
			held_rel = (yb.inverse() * b).orthonormalized()
		else:
			yaw -= e.relative.x * sens
			pitch = clamp(pitch - e.relative.y * sens, -1.5, 1.5)
	if e is InputEventKey and e.pressed and not e.echo:
		var k: Key = e.physical_keycode
		if k >= KEY_1 and k <= KEY_9:
			_set_tool(k - KEY_1)
		elif k == KEY_BACKSPACE and tool >= 4: fw.back(tool)
		elif (k == KEY_ENTER or k == KEY_KP_ENTER) and tool >= 4: fw.enter(tool)
		elif k == KEY_MINUS: speed = max(2.0, speed / 1.5)
		elif k == KEY_EQUAL: speed = min(2000.0, speed * 1.5)
		elif k == KEY_S and e.ctrl_pressed: save_layout()
		elif k == KEY_F: _inspect()
		elif k == KEY_P: _drop_player()
		elif k == KEY_G and tool == 0: snap_ground = not snap_ground
		elif k == KEY_R:
			if tool == 0: place_yaw += PI / 12
			elif tool == 1: _unfreeze_aimed()
		elif k == KEY_E and tool == 1 and held: held_rot = true
		elif k == KEY_BRACKETLEFT and tool == 3: strength = max(0.1, strength - 0.1)
		elif k == KEY_BRACKETRIGHT and tool == 3: strength = min(3.0, strength + 0.1)
		elif (k == KEY_BRACKETLEFT or k == KEY_BRACKETRIGHT) and tool >= 4: fw.quick(tool, -1 if k == KEY_BRACKETLEFT else 1, e.shift_pressed)
	if e is InputEventKey and not e.pressed and e.physical_keycode == KEY_E:
		held_rot = false
	if e is InputEventMouseButton and e.pressed:
		match e.button_index:
			MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
				var d := 1.0 if e.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0
				if tool == 0: place_yaw += d * PI / 24
				elif tool == 1 and held: held_dist = clamp(held_dist + d * max(0.5, held_dist * 0.1), 1.5, 400.0)
				elif tool == 3: brush = clamp(brush + d * 2.0, 3.0, 120.0)
				else: speed = clamp(speed * (1.2 if d > 0 else 1 / 1.2), 2.0, 2000.0)
			MOUSE_BUTTON_LEFT:
				if tool == 0: _place()
				elif tool == 1: _grab()
				elif tool == 2: _delete_aimed()
				elif tool == 3: flatten_h = _aim_point().y if _aim() else 0.0
				elif tool >= 4:
					var gp := ground_aim()
					if gp == Vector3.INF: _toast("Aim at the ground")
					else: fw.click(tool, gp)
			MOUSE_BUTTON_RIGHT:
				if tool == 1 and held: _freeze_held()
				elif tool >= 4: fw.back(tool)
	if e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT and tool == 1:
		_release()

# ---------------------------------------------------------------- per frame
const Z_HOLD := 0.45
var _z_down := -1.0                    # seconds Z has been held in the Forge (-1: not held)
var _ui_snd: AudioStreamPlayer
func _process(dt: float) -> void:
	if _z_down >= 0.0:
		_z_down += dt
		if _z_down >= Z_HOLD:
			_z_down = -1.0
			toggle()
	if hold_menu and active and not Input.is_physical_key_pressed(KEY_X):
		hold_menu = false
		if palette_open: _set_palette(false)
	if palette_open and map_rect and map_rect.is_visible_in_tree(): _map_dot_update()
	if not active:
		return
	cam.rotation = Vector3(pitch, yaw, 0)
	if not palette_open and not inspector.visible:
		var inp := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		var up := (1.0 if Input.is_key_pressed(KEY_SPACE) else 0.0) - (1.0 if Input.is_key_pressed(KEY_CTRL) and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) else 0.0)
		var v := cam.global_transform.basis * Vector3(inp.x, 0, inp.y) + Vector3(0, up, 0)
		var sp := speed * (4.0 if Input.is_key_pressed(KEY_SHIFT) and tool != 3 else 1.0)
		cam.global_position += v * sp * dt
		var gh: float = main.height_at(cam.global_position.x, cam.global_position.z)
		cam.global_position.y = max(cam.global_position.y, gh + 0.6)
	_update_ghost()
	_update_beam()
	if tool >= 4 and not palette_open:
		var gp := ground_aim()
		fw.draw(tool, gp, gp != Vector3.INF)
	else:
		fw.draw(-1, Vector3.ZERO, false)
	if tool == 3 and not palette_open and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		edit_t += dt
		if edit_t > 0.05 and (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)):
			_sculpt(edit_t)
			edit_t = 0.0
	var aimed := _aim()
	var aim_txt := ""
	if aimed and aimed.collider and _owner(aimed.collider):
		aim_txt = "  ·  aiming at: " + _label(_owner(aimed.collider))
	var tool_txt: String = TOOLS[tool]
	match tool:
		0: tool_txt += "  ·  " + (selected.get("name", "pick something with Tab")) + ("  ·  snap" if snap_ground else "")
		1: tool_txt += ("  ·  holding %s %.0f m" % [_label(held), held_dist]) if held else ""
		3: tool_txt += "  ·  brush %.0f m  ·  strength %.1f" % [brush, strength]
		4, 5, 6, 7, 8: tool_txt += "  ·  " + fw.hud_text(tool)
	hud.text = "FORGE  ·  %s  ·  fly %d m/s%s\nhold X spawn menu  ·  1 Place  2 Phys gun  3 Delete  4 Terrain  5 Building  6 Road  7 Bridge  8 Ramp/jetty  9 Town  ·  Tab palette  ·  F inspect  ·  P drop player  ·  Ctrl+S save  ·  Z undo  ·  hold Z back to human" % [tool_txt, speed, aim_txt]

func _physics_process(_dt: float) -> void:
	if not active or held == null:
		return
	if not is_instance_valid(held):
		held = null
		return
	var target := cam.global_position + -cam.global_transform.basis.z * held_dist
	# 0.2.74: the turn it should have: what it had when grabbed (or E + mouse made it), carried round as you turn.
	# Shift while turning snaps it to 45° steps, like GMod
	var want := (Basis(Vector3.UP, yaw) * held_rel).orthonormalized()
	if held_rot and Input.is_key_pressed(KEY_SHIFT):
		var eu := want.get_euler()
		var st := PI / 4.0
		want = Basis.from_euler(Vector3(roundf(eu.x / st) * st, roundf(eu.y / st) * st, roundf(eu.z / st) * st))
	if held is RigidBody3D:
		var rb := held as RigidBody3D
		var cur := rb.global_transform.basis.orthonormalized()
		var q := Quaternion(want) * Quaternion(cur).inverse()
		if q.w < 0.0: q = -q
		var ang := q.get_angle()
		var axis := q.get_axis() if ang > 0.0001 else Vector3.UP
		rb.angular_velocity = axis * ang * 12.0
		# the grab point follows the crosshair (the grab point is where the beam was when it was picked up)
		var grab_world := rb.global_transform * held_local
		rb.linear_velocity = (target - grab_world) * 14.0
	else:
		held.global_transform.basis = want
		held.global_position += target - held.global_transform * held_local

# ---------------------------------------------------------------- aiming
func _ray(from: Vector3, dir: Vector3, length: float, exclude: Array = []) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * length)
	q.exclude = exclude
	q.collide_with_areas = true
	var r := get_world_3d().direct_space_state.intersect_ray(q)
	return r

func _aim() -> Dictionary:
	var ex := []
	if held and held is CollisionObject3D: ex.append((held as CollisionObject3D).get_rid())
	return _ray(cam.global_position, -cam.global_transform.basis.z, 3000.0, ex)

## Where the crosshair meets the ground (or anything solid), however far: the terrain only has collision near the
## camera, so past that walk the line of sight down the height map. INF if it never comes down.
func ground_aim() -> Vector3:
	var r := _aim()
	if r: return r.position
	var o := cam.global_position
	var d := -cam.global_transform.basis.z
	var t := 2.0
	while t < 6000.0:
		var q := o + d * t
		var h: float = main.height_at(q.x, q.z)
		if q.y <= h: return Vector3(q.x, h, q.z)
		t += maxf(1.0, t * 0.01)
	return Vector3.INF

func _aim_point() -> Vector3:
	var r := _aim()
	if r: return r.position
	return cam.global_position - cam.global_transform.basis.z * 20.0

## The Forge object a collider belongs to (props, vehicles, markers, plants), or null
func _owner(n: Object) -> Node3D:
	var x := n as Node
	while x and x != main:
		if x.has_meta("forge") or x.is_in_group("vehicles"):
			return x as Node3D
		x = x.get_parent()
	return null

func _label(n: Node3D) -> String:
	if n == null: return ""
	if n.has_meta("forge"): return str(n.get_meta("forge").get("name", n.name))
	if n is Car: return (n as Car).def.get("name", n.name)
	return n.name

# ---------------------------------------------------------------- place
func _update_ghost() -> void:
	if tool != 0 or selected.is_empty() or palette_open:
		if ghost: ghost.visible = false
		return
	if ghost == null or ghost.get_meta("key", "") != selected.key:
		if ghost: ghost.queue_free()
		ghost = _make_visual(selected)
		ghost.set_meta("key", selected.key)
		_ghostify(ghost)
		add_child(ghost)
	ghost.visible = true
	ghost.global_transform = _place_xform()

func _place_xform() -> Transform3D:
	var r := _aim()
	var p: Vector3 = r.position if r else cam.global_position - cam.global_transform.basis.z * 15.0
	var lift := 0.0
	if selected.get("type") == "vehicle": lift = 1.1
	elif selected.get("type") == "trailer": lift = 0.8
	if not snap_ground and not r: lift = 0.0
	return Transform3D(Basis(Vector3.UP, yaw + place_yaw + PI), p + Vector3(0, lift, 0))

func _place() -> void:
	if selected.is_empty():
		_set_palette(true)
		return
	var n := spawn(selected, _place_xform())
	if n: undo.append({"op": "add", "node": n})

## Makes one Forge object from a palette entry. Used by placing and by loading a saved layout.
func spawn(entry: Dictionary, xf: Transform3D, frozen := false) -> Node3D:
	var n: Node3D
	match entry.type:
		"vehicle":
			var c: Car = main.spawn_vehicle(entry.key, xf.origin, 0.0, entry.get("design", {}))
			c.global_transform = xf
			n = c
		"boat":
			# 0.2.85: placed with the steering and motor picked in the Vehicles tab; remembered with the layout
			var bd: Dictionary = entry.get("design", {})
			if bd.is_empty():
				bd = BoatSpecs.design(str(entry.key), boat_steer, boat_motor)
				entry = entry.duplicate()
				entry["design"] = bd
			var bt := Boat.new(bd)
			main.add_child(bt)
			var bx := xf
			var wl := WaterLevel.at(bx.origin.x, bx.origin.z)
			if wl > bx.origin.y - 0.5: bx.origin.y = wl + 0.3
			bt.global_transform = bx
			n = bt
		"trailer":
			var tr = load("res://scripts/vehicle/boat_trailer.gd").new(str(entry.key))
			main.add_child(tr)
			tr.global_transform = xf
			n = tr
		"prop" when entry.key in WALK_IN:
			var sb := StaticBody3D.new()
			var vis2 := _make_visual(entry)
			sb.add_child(vis2)
			for mi: MeshInstance3D in vis2.find_children("*", "MeshInstance3D", true, false):
				var cs3 := CollisionShape3D.new()
				cs3.shape = mi.mesh.create_trimesh_shape()
				var xf3 := Transform3D()
				var nn: Node = mi
				while nn and nn != vis2:
					if nn is Node3D: xf3 = (nn as Node3D).transform * xf3
					nn = nn.get_parent()
				cs3.transform = xf3
				sb.add_child(cs3)
			sb.add_to_group("physgun")
			main.add_child(sb)
			sb.global_transform = xf
			n = sb
		"prop":
			var rb := RigidBody3D.new()
			var vis := _make_visual(entry)
			rb.add_child(vis)
			var aabb := _aabb(vis)
			var cs := CollisionShape3D.new()
			var hull := _convex(vis)
			if hull:
				cs.shape = hull
			else:
				var b := BoxShape3D.new(); b.size = aabb.size; cs.shape = b; cs.position = aabb.get_center()
			rb.add_child(cs)
			var vol: float = max(0.001, aabb.size.x * aabb.size.y * aabb.size.z)
			rb.mass = clamp(vol * 180.0, 2.0, 8000.0)
			rb.add_to_group("physgun")
			main.add_child(rb)
			rb.global_transform = xf
			if entry.key in BIG_PROPS or frozen:
				rb.freeze = true
			n = rb
		"plant":
			var sb := StaticBody3D.new()
			var mi := MeshInstance3D.new()
			mi.mesh = main.veg.meshes[entry.key]
			sb.add_child(mi)
			var cs := CollisionShape3D.new()
			var cyl := CylinderShape3D.new()
			var big: bool = entry.key in Vegetation.TREES
			cyl.radius = 0.35 if big else 0.25
			cyl.height = 4.0 if big else 1.0
			cs.shape = cyl
			cs.position.y = cyl.height * 0.5
			sb.add_child(cs)
			main.add_child(sb)
			sb.global_transform = xf
			n = sb
		"marker":
			n = _make_marker(entry.key)
			main.add_child(n)
			n.global_transform = xf
		"hoist":
			n = Hoist.new()
			main.add_child(n)
			n.global_transform = xf
		"bodypart":
			# 0.2.68: a part of your own painted in Body tools, or a cut cab / tub
			var bp := BodyCut.part_body(str(entry.glb), str(entry.what), int(entry.get("label", 0)))
			if bp:
				bp.set_meta("forge_name", str(entry.name))
				main.add_child(bp)
				bp.global_transform = xf
				bp.global_position += Vector3.UP * 0.05
			n = bp
		"kitpart":
			# an engine part on the ground, to pick up and bolt on (0.2.59)
			n = WorldItem.spawn(main, [Items.fresh(str(entry.key), 1)], xf.origin + Vector3(0, 0.3, 0))
		"item":
			# 0.2.106: anything you can carry, on the ground to pick up: a gun comes loaded, ammo a box's worth
			var st := Items.fresh(str(entry.key), 1)
			var idf := Items.def(str(entry.key))
			if idf.kind == "gun": st.data["ammo"] = int(Gun.DEFS[idf.gun].mag)
			elif idf.kind == "ammo" or idf.kind == "food" or idf.kind == "med": st.n = mini(int(idf.get("stack", 1)), 30 if idf.kind == "ammo" else 3)
			n = WorldItem.spawn(main, [st], xf.origin + Vector3(0, 0.3, 0))
	if n == null:
		return null
	n.set_meta("forge", entry)
	objects.append(n)
	return n

func _make_visual(entry: Dictionary) -> Node3D:
	match entry.type:
		"boat":
			# 0.2.111: the ghost shows the downloaded model too, as the placed boat does (it showed the coded hull)
			var look: Node3D = BoatGen.build(BoatSpecs.design(str(entry.key), boat_steer, boat_motor)).node
			var mdl := BoatGen.model(str(entry.key))
			if mdl:
				for c in look.get_children():
					if c is Node3D: (c as Node3D).visible = false
				look.add_child(mdl)
			return look
		"trailer":
			var t = load("res://scripts/vehicle/boat_trailer.gd").new(str(entry.key))
			return t.make_look()
		"vehicle":
			var d: Dictionary = Car.catalog()[entry.key]
			var b: Node3D = load("res://assets/vehicles/%s.glb" % d.glb).instantiate()
			var holder := Node3D.new()
			b.rotation_degrees.y = -90
			holder.add_child(b)
			return holder
		"prop":
			var path: String = entry.get("path", "res://assets/props/%s.glb" % entry.key)
			var inst: Node3D = load(path).instantiate()
			if entry.has("scale"):
				# a model made at a unit size (the wheels): put to its real size
				var holder := Node3D.new()
				inst.scale = Vector3.ONE * float(entry.scale)
				holder.add_child(inst)
				return holder
			return inst
		"plant":
			var mi := MeshInstance3D.new()
			mi.mesh = main.veg.meshes[entry.key]
			return mi
		"marker":
			return _make_marker(entry.key)
		"hoist":
			return Hoist.make_visual()
		"bodypart":
			var vroot := Node3D.new()
			var pc := BodyCut.pieces(str(entry.glb), str(entry.what) == "tub" or (str(entry.what) == "cab" and BodyCut.of(str(entry.glb)).has("tub")), false)
			var ms: Array = pc.acc.get(int(entry.get("label", 0)), []) if str(entry.what) == "acc" else pc.get(str(entry.what), [])
			for am in ms:
				var mi := MeshInstance3D.new(); mi.mesh = am
				vroot.add_child(mi)
			return vroot
		"item":
			# 0.2.106: what it'll look like on the ground (the dropped item's own model)
			var tmp := Node3D.new()
			var rb := WorldItem.spawn(tmp, [Items.stack(str(entry.key), 1)], Vector3.ZERO)
			var vroot := Node3D.new()
			if rb:
				for c in rb.get_children():
					if c is Node3D and not (c is CollisionShape3D):
						rb.remove_child(c)
						vroot.add_child(c)
						(c as Node3D).position += Vector3(0, 0.15, 0)
			tmp.free()
			return vroot
		"kitpart":
			var tmv := ToolModels.make(str(entry.key))         # 0.2.69: the laptop, straps (their own models)
			if tmv: return tmv
			return EngineKit.part_node(str(entry.key))
	return Node3D.new()

func _make_marker(kind: String) -> Node3D:
	# Area3D so the Forge can aim at it; invisible to bullets and cars, hidden outside the Forge
	var a := Area3D.new()
	a.add_to_group("forge_markers")
	var mi := MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.35
	cm.height = 1.8
	mi.mesh = cm
	mi.position.y = 0.9
	var m := StandardMaterial3D.new()
	m.albedo_color = MARKERS.get(kind, Color.WHITE)
	m.albedo_color.a = 0.7
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.emission_enabled = true
	m.emission = MARKERS.get(kind, Color.WHITE) * 0.4
	mi.material_override = m
	a.add_child(mi)
	var l := Label3D.new()
	l.text = kind.replace("_", " ").to_upper()
	l.position.y = 2.2
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = 48
	l.outline_size = 10
	a.add_child(l)
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	a.add_child(cs)
	return a

## one convex hull around every mesh in a model (thinned to ~1500 points), in the model's own space
func _convex(vis: Node3D) -> ConvexPolygonShape3D:
	var pts := PackedVector3Array()
	var inv := vis.global_transform.affine_inverse() if vis.is_inside_tree() else Transform3D()
	for mi: MeshInstance3D in vis.find_children("*", "MeshInstance3D", true, false):
		var xf := Transform3D()
		var n: Node = mi
		while n and n != vis:        # the mesh's transform relative to the model root
			if n is Node3D: xf = (n as Node3D).transform * xf
			n = n.get_parent()
		for sidx in mi.mesh.get_surface_count():
			var a: PackedVector3Array = mi.mesh.surface_get_arrays(sidx)[Mesh.ARRAY_VERTEX]
			var stp := maxi(1, a.size() / 1500)
			for i in range(0, a.size(), stp):
				pts.append(xf * a[i])
	if pts.size() < 4:
		return null
	var sh := ConvexPolygonShape3D.new()
	sh.points = pts
	return sh

func _old_prop_group(k: String) -> String:
	if k in ["hpistol", "hmachete", "hcrowbar", "hhatchet", "hsledge", "ammo"]: return "Weapons"
	if k in ["axle", "alt", "carb", "inj", "blower", "airf", "tbar", "droptank", "rim", "globe", "tyre", "jerry"]: return "Car parts"
	if k in ["toolbox", "htoolbox", "bench"]: return "Tools"
	if k in ["pack", "goggA", "goggW", "propane", "stove"]: return "Survival"
	if k.begins_with("bould") or k.begins_with("cliff") or k.begins_with("rface") or k in ["rocks1", "stones", "trunk2", "dbranch", "shrub3", "shrub2", "cactus"]: return "Nature"
	return "World"

func _pretty(id: String) -> String:
	var fixed := {"bolt_action_rifle_7_62": "Bolt-action rifle .303 (7.62)", "service_pistol": "Service pistol", "stick_grenade": "Stick grenade",
		"picke_dirty_01": "Pick", "old_military_crate": "Military crate", "wooden_military_crate": "Military crate (wood)",
		"engine_holden_202": "Engine: Holden 202 red six", "engine_toyota_22r": "Engine: Toyota 22R", "engine_ford_351": "Engine: Ford 351 Cleveland V8",
		"engine_jeep_40": "Engine: Jeep 4.0 six", "engine_blown_v8": "Engine: blown big-block V8", "engine_hemi_426": "Engine: 426 Hemi and 4-speed",
		"engine_pickup_v8": "Engine: Ford 400 V8 ('79 pickup)", "alternator_202": "Alternator (Holden)", "alternator_22r": "Alternator (Toyota)",
		"alternator_351": "Alternator (Ford)", "alternator_40": "Alternator (Jeep)", "aircleaner_202": "Air cleaner (Holden)",
		"old_tyre": "Old tyre", "covered_car": "Car under a tarp", "Lantern_01": "Lantern", "Barrel_01": "Barrel", "Barrel_02": "Barrel (rusty)",
		"Sofa_01": "Sofa", "Television_01": "Old telly", "overhead_crane": "Engine crane", "tire_pump": "Tyre pump"}
	if fixed.has(id): return fixed[id]
	var s := id.replace("_", " ")
	for d in [" 01", " 02", " 03", " 04"]:
		s = s.trim_suffix(d)
	return s.capitalize()

func _ghostify(n: Node) -> void:
	for mi in n.find_children("*", "GeometryInstance3D", true, false):
		(mi as GeometryInstance3D).transparency = 0.55
		(mi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in n.find_children("*", "CollisionObject3D", true, false):
		(c as CollisionObject3D).collision_layer = 0
		(c as CollisionObject3D).collision_mask = 0
	if n is CollisionObject3D:
		(n as CollisionObject3D).collision_layer = 0

func _aabb(n: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = (mi as MeshInstance3D).get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out

# ---------------------------------------------------------------- phys gun
func _grab() -> void:
	var r := _aim()
	if not r or r.collider == null:
		return
	var o := _owner(r.collider)
	if o == null and r.collider is RigidBody3D:
		o = r.collider
	if o == null:
		return
	held = o
	held_dist = cam.global_position.distance_to(r.position)
	held_local = held.global_transform.affine_inverse() * r.position
	held_rel = (Basis(Vector3.UP, yaw).inverse() * held.global_transform.basis.orthonormalized()).orthonormalized()
	undo.append({"op": "move", "node": held, "xf": held.global_transform, "frozen": held is RigidBody3D and (held as RigidBody3D).freeze and not held.get_meta("lod_parked", false)})
	if held is RigidBody3D:
		(held as RigidBody3D).freeze = false
		(held as RigidBody3D).sleeping = false
	beam.visible = true

func _release() -> void:
	held = null
	held_rot = false
	beam.visible = false

func _freeze_held() -> void:
	if held is RigidBody3D:
		var rb := held as RigidBody3D
		rb.linear_velocity = Vector3.ZERO
		rb.angular_velocity = Vector3.ZERO
		rb.freeze = true
		rb.set_meta("auto_frozen", false)
	_release()

func _unfreeze_aimed() -> void:
	var r := _aim()
	if r and r.collider:
		var o := _owner(r.collider)
		if o is RigidBody3D:
			(o as RigidBody3D).freeze = false
			(o as RigidBody3D).sleeping = false

func _update_beam() -> void:
	beam_mesh.clear_surfaces()
	if held == null or not is_instance_valid(held):
		return
	var a := cam.global_position + cam.global_transform.basis * Vector3(0.25, -0.2, -0.4)
	var b := held.global_transform * held_local
	beam_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	var mid := a.lerp(cam.global_position - cam.global_transform.basis.z * held_dist, 0.5)
	var prev := a
	for i in range(1, 17):
		var t := i / 16.0
		var p := a.lerp(mid, t).lerp(mid.lerp(b, t), t)     # bends towards the object like the GMod beam
		beam_mesh.surface_add_vertex(prev)
		beam_mesh.surface_add_vertex(p)
		prev = p
	beam_mesh.surface_end()

# ---------------------------------------------------------------- delete / inspect / player
func _delete_aimed() -> void:
	var r := _aim()
	var o: Node3D = _owner(r.collider) if r and r.collider else null
	if o == null:
		# 0.2.83: a building, road or bridge (yours or the map's)
		var gp := ground_aim()
		if gp != Vector3.INF: fw.delete_at(gp)
		return
	if o == main.player:
		return
	if o is Car and (o as Car).driver:
		return
	var entry: Dictionary = o.get_meta("forge") if o.has_meta("forge") else {"type": "vehicle", "key": (o as Car).kind}
	undo.append({"op": "del", "entry": entry, "xf": o.global_transform})
	objects.erase(o)
	o.queue_free()

func _drop_player() -> void:
	var p: Player = main.player
	# wherever you're looking, however far: the ground only has collision near the player, so past that walk the
	# line of sight along the height map
	var r := _aim()
	var at: Vector3
	if r:
		at = r.position
	else:
		var o := cam.global_position
		var d := -cam.global_transform.basis.z
		at = Vector3(o.x, main.height_at(o.x, o.z), o.z)
		var t := 2.0
		while t < 30000.0:
			var q := o + d * t
			if q.y <= main.height_at(q.x, q.z):
				at = Vector3(q.x, main.height_at(q.x, q.z), q.z)
				break
			t += maxf(2.0, t * 0.01)
	if main.buildings: main.buildings.build_near_now(at, 30.0)
	p.global_position = at + Vector3(0, 0.5, 0)
	p.velocity = Vector3.ZERO

func _ui_sound(n: String) -> void:
	if _ui_snd == null:
		_ui_snd = AudioStreamPlayer.new()
		add_child(_ui_snd)
	_ui_snd.stream = load("res://assets/audio/sfx/%s.wav" % n)
	_ui_snd.play()

func _undo() -> void:
	if undo.is_empty():
		_ui_sound("ui_nope")
		_toast_world("Nothing to undo")
		return
	_ui_sound("ui_undo")
	var u: Dictionary = undo.pop_back()
	match u.op:
		"world":
			(u.fn as Callable).call()
		"add":
			if is_instance_valid(u.node):
				objects.erase(u.node)
				u.node.queue_free()
		"del":
			spawn(u.entry, u.xf)
		"move":
			if is_instance_valid(u.node):
				u.node.global_transform = u.xf
				if u.node is RigidBody3D:
					(u.node as RigidBody3D).linear_velocity = Vector3.ZERO
					(u.node as RigidBody3D).freeze = u.frozen

func _inspect() -> void:
	var r := _aim()
	if not r or r.collider == null:
		return
	var o := _owner(r.collider)
	if o == null:
		return
	inspect_target = o
	for c in inspector.get_children(): c.queue_free()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	inspector.add_child(v)
	var t := Label.new()
	t.text = _label(o)
	t.add_theme_font_size_override("font_size", 22)
	v.add_child(t)
	var pos := Label.new()
	pos.text = "x %.1f  y %.1f  z %.1f" % [o.global_position.x, o.global_position.y, o.global_position.z]
	pos.modulate = Color(1, 1, 1, 0.7)
	v.add_child(pos)
	if o is RigidBody3D:
		var rb := o as RigidBody3D
		var fz := CheckButton.new()
		fz.text = "Frozen"
		fz.button_pressed = rb.freeze
		fz.toggled.connect(func(on): rb.freeze = on)
		v.add_child(fz)
		var mrow := HBoxContainer.new()
		var ml := Label.new(); ml.text = "Mass"; ml.custom_minimum_size.x = 80
		var ms := SpinBox.new(); ms.min_value = 1; ms.max_value = 40000; ms.value = rb.mass; ms.suffix = "kg"
		ms.value_changed.connect(func(x): rb.mass = x)
		mrow.add_child(ml); mrow.add_child(ms); v.add_child(mrow)
	if o is Car:
		var car := o as Car
		var body := OptionButton.new()
		var keys := Car.catalog().keys()
		for k in keys: body.add_item(Car.catalog()[k].name)
		body.select(keys.find(car.kind))
		body.item_selected.connect(func(i):
			var xf := car.global_transform
			objects.erase(car)
			car.queue_free()
			var n := spawn({"type": "vehicle", "key": keys[i], "name": Car.catalog()[keys[i]].name}, xf)
			inspector.visible = false
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED)
		v.add_child(body)
		var drive := Button.new()
		drive.text = "Drive it"
		drive.pressed.connect(func():
			inspector.visible = false
			toggle()
			main.player.global_position = car.global_position + Vector3(0, 2, 0)
			main.player._try_get_in(car, true))
		v.add_child(drive)
	var flip := Button.new()
	flip.text = "Set upright"
	flip.pressed.connect(func():
		o.global_transform.basis = Basis(Vector3.UP, o.global_rotation.y)
		o.global_position.y += 0.6)
	v.add_child(flip)
	var dup := Button.new()
	dup.text = "Duplicate"
	dup.pressed.connect(func():
		var e: Dictionary = o.get_meta("forge") if o.has_meta("forge") else {"type": "vehicle", "key": (o as Car).kind, "name": _label(o)}
		var xf := o.global_transform
		xf.origin += cam.global_transform.basis.x * 3.0
		var n := spawn(e, xf)
		if n: undo.append({"op": "add", "node": n}))
	v.add_child(dup)
	var del := Button.new()
	del.text = "Delete"
	del.pressed.connect(func():
		objects.erase(o)
		o.queue_free()
		inspector.visible = false
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED)
	v.add_child(del)
	var close := Button.new()
	close.text = "Close (Esc)"
	close.pressed.connect(func(): inspector.visible = false; Input.mouse_mode = Input.MOUSE_MODE_CAPTURED)
	v.add_child(close)
	inspector.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

# ---------------------------------------------------------------- terrain sculpt
func _sculpt(dt: float) -> void:
	var r := _aim()
	if not r:
		return
	var c: Vector3 = r.position
	var data: Terrain3DData = main.terrain.data
	var sp := 5.0
	var raise := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var smooth := Input.is_key_pressed(KEY_SHIFT)
	var flatten := Input.is_key_pressed(KEY_CTRL)
	var n := ceili(brush / sp)
	var amt := strength * dt * 8.0 * (1.0 if raise else -1.0)
	for i in range(-n, n + 1):
		for j in range(-n, n + 1):
			var p := Vector3(roundf(c.x / sp) * sp + i * sp, 0, roundf(c.z / sp) * sp + j * sp)
			var d := Vector2(p.x - c.x, p.z - c.z).length() / brush
			if d > 1.0:
				continue
			var w := 0.5 + 0.5 * cos(d * PI)       # soft falloff
			var h := data.get_height(p)
			if is_nan(h):
				continue
			var nh := h
			if smooth:
				var avg := (data.get_height(p + Vector3(sp, 0, 0)) + data.get_height(p - Vector3(sp, 0, 0)) + data.get_height(p + Vector3(0, 0, sp)) + data.get_height(p - Vector3(0, 0, sp))) * 0.25
				if not is_nan(avg): nh = lerp(h, avg, w * min(1.0, strength * dt * 10.0))
			elif flatten:
				nh = lerp(h, flatten_h, w * min(1.0, strength * dt * 6.0))
			else:
				nh = h + amt * w
			data.set_height(p, nh)
	data.update_maps(Terrain3DRegion.TYPE_HEIGHT)
	main.terrain.collision.update(true)        # (0.2.99: true: rebuild the shapes; without it only shapes that moved were redone, so a graded patch kept its old collision: bug 070226)
	main.veg.refresh_area(c, brush + 10.0)
	terrain_dirty = true

# ---------------------------------------------------------------- save / load
func save_layout() -> void:
	var out := []
	for n in objects:
		if not is_instance_valid(n):
			continue
		var e: Dictionary = n.get_meta("forge").duplicate()
		var xf: Transform3D = n.global_transform
		e["xf"] = [xf.basis.x.x, xf.basis.x.y, xf.basis.x.z, xf.basis.y.x, xf.basis.y.y, xf.basis.y.z, xf.basis.z.x, xf.basis.z.y, xf.basis.z.z, xf.origin.x, xf.origin.y, xf.origin.z]
		e["frozen"] = n is RigidBody3D and (n as RigidBody3D).freeze and not n.get_meta("lod_parked", false)
		out.append(e)
	DirAccess.make_dir_recursive_absolute(WorldDef.user_dir() + "forge")
	var f := FileAccess.open(LAYOUT, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "objects": out}, " "))
	f.close()
	fw.save_world()
	var msg := "Saved %d objects" % out.size()
	if terrain_dirty:
		var td := WorldDef.user_dir() + "terrain"
		DirAccess.make_dir_recursive_absolute(td)
		main.terrain.data.save_directory(td)
		if WorldDef.tropic():
			var vf := FileAccess.open(td + "/island_ver.txt", FileAccess.WRITE)
			vf.store_string(WorldDef.VER)
			vf.close()
		terrain_dirty = false
		msg += " and the terrain"
	_toast(msg + "  ·  " + ProjectSettings.globalize_path(WorldDef.user_dir() + "forge"))

func load_layout() -> void:
	var path := LAYOUT if FileAccess.file_exists(LAYOUT) else ("" if WorldDef.tropic() else SHIPPED)
	if not FileAccess.file_exists(path):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(d) != TYPE_DICTIONARY:
		return
	for e in d.get("objects", []):
		var a: Array = e.xf
		var xf := Transform3D(Basis(Vector3(a[0], a[1], a[2]), Vector3(a[3], a[4], a[5]), Vector3(a[6], a[7], a[8])), Vector3(a[9], a[10], a[11]))
		var entry: Dictionary = e.duplicate()
		entry.erase("xf"); entry.erase("frozen")
		spawn(entry, xf, e.get("frozen", false))

# ---------------------------------------------------------------- ui
## A palette button. Held open on X: spawn it there and then where the crosshair is (GMod), stay open for more.
## Opened with Tab: pick it up for the Place tool as before.
func _pick(it: Dictionary) -> void:
	selected = it
	place_yaw = 0.0
	if hold_menu:
		var n := spawn(it, _place_xform())
		if n:
			undo.append({"op": "add", "node": n})
			_toast("Spawned " + str(it.get("name", "")))
		return
	_set_tool(0)
	_set_palette(false)

func _set_tool(t: int) -> void:
	if t >= 4 and t != tool: _toast("Tab: the Builder options  ·  [ ] quick change")
	tool = t
	_release()

func _set_palette(on: bool) -> void:
	palette_open = on
	palette.visible = on
	# 0.2.84: with a build tool in hand, open on the Builder tab
	if on and tool >= 4 and pal_tabs:
		var b := pal_tabs.get_node_or_null("Builder")
		if b: pal_tabs.current_tab = b.get_index()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED

## a message even when the Forge UI isn't up
func _toast_world(t: String) -> void:
	ui.visible = true
	hud.text = ""
	_toast(t)
	get_tree().create_timer(3.5).timeout.connect(func(): if not active: ui.visible = false)

func _toast(t: String) -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 5)
	l.position = Vector2(20, 120)
	ui.add_child(l)
	get_tree().create_timer(3.5).timeout.connect(l.queue_free)

func _build_ui() -> void:
	ui = CanvasLayer.new()
	ui.layer = 10
	ui.visible = false
	add_child(ui)
	hud = Label.new()
	hud.position = Vector2(20, 44)
	hud.add_theme_font_size_override("font_size", 16)
	hud.add_theme_color_override("font_color", Color(0.75, 0.9, 1.0))
	hud.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	hud.add_theme_constant_override("outline_size", 5)
	ui.add_child(hud)
	xhair = Label.new()
	xhair.text = "+"
	xhair.add_theme_font_size_override("font_size", 26)
	xhair.set_anchors_preset(Control.PRESET_CENTER)
	xhair.position -= Vector2(7, 18)
	ui.add_child(xhair)
	var theme := Theme.new()
	theme.default_font_size = 16
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.08, 0.1, 0.9)
	sb.border_color = Color(0.4, 0.7, 1.0, 0.35)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(12)
	theme.set_stylebox("panel", "PanelContainer", sb)
	palette = PanelContainer.new()
	palette.theme = theme
	palette.position = Vector2(20, 110)
	palette.custom_minimum_size = Vector2(560, 860)
	palette.visible = false
	ui.add_child(palette)
	var tabs := TabContainer.new()
	pal_tabs = tabs
	palette.add_child(tabs)
	var cat := Car.catalog()
	var veh := []
	var builds := Garage.saved_designs()
	for b in builds: veh.append({"type": "vehicle", "key": builds[b].cab, "name": "★ " + b + " (your build)", "design": builds[b]})
	for k in cat: veh.append({"type": "vehicle", "key": k, "name": cat[k].name})
	_vehicles_page(tabs, veh)
	# every placeable model, sorted into tabs: the browser build's scans, Poly Haven (CC0) and the engines
	var groups := {"Weapons": [], "Car parts": [], "Tools": [], "Survival": [], "World": [], "Nature": []}
	for f in DirAccess.get_files_at("res://assets/props"):
		var fn := f.trim_suffix(".import").trim_suffix(".remap")
		if not fn.ends_with(".glb"): continue
		var k := fn.get_basename()
		var g := _old_prop_group(k)
		if not groups[g].any(func(x): return x.key == k):
			groups[g].append({"type": "prop", "key": k, "name": _prop_name(k) + " (old scan)", "path": "res://assets/props/%s.glb" % k})
	for f in DirAccess.get_files_at("res://assets/engines"):
		var fn := f.trim_suffix(".import").trim_suffix(".remap")
		if fn.ends_with(".glb") and not groups["Car parts"].any(func(x): return x.key == fn.get_basename()):
			groups["Car parts"].append({"type": "prop", "key": fn.get_basename(), "name": _pretty(fn.get_basename()), "path": "res://assets/engines/" + fn})
	# models made in Meshy (assets/meshy, put at real size by tools/glb_place.py)
	# (the Meshy engines live in assets/engines and the guns in assets/guns, so they show up there)
	const MESHY_TAB := {"oil_cans": "Car parts", "village_hq": "World", "servo_canopy": "World"}
	const MESHY_NAME := {"oil_cans": "Vintage oil cans", "village_hq": "Old two-storey house", "servo_canopy": "Servo canopy and pumps"}
	for f in DirAccess.get_files_at("res://assets/meshy"):
		var fn := f.trim_suffix(".import").trim_suffix(".remap")
		if not fn.ends_with(".glb"): continue
		var k := fn.get_basename()
		var g: String = MESHY_TAB.get(k, "World")
		if not groups[g].any(func(x): return x.key == k):
			groups[g].append({"type": "prop", "key": k, "name": MESHY_NAME.get(k, _pretty(k)), "path": "res://assets/meshy/" + fn})
	# 0.2.60: every wheel in the garage's list, to stand about the place (a car wheel's size: 0.66 m)
	for wk in VehicleRig.WHEEL_MODELS:
		var wp: String = str(VehicleRig.WHEEL_MODELS[wk].path)
		if wp == "": continue
		groups["Car parts"].append({"type": "prop", "key": "wheel_" + str(wk), "name": "Wheel: " + str(VehicleRig.WHEEL_MODELS[wk].name), "path": wp,
			"scale": 1.6 if str(wk).begins_with("r6_rear") or str(wk) == "tractor_lug" else (1.2 if str(wk).begins_with("r6") else 0.66)})
	var ph_tab := {"weapons": "Weapons", "carparts": "Car parts", "tools": "Tools", "survival": "Survival", "world": "World", "nature": "Nature"}
	for d in ph_tab:
		var base: String = "res://assets/ph/" + d
		if not DirAccess.dir_exists_absolute(base): continue
		for id in DirAccess.get_directories_at(base):
			groups[ph_tab[d]].append({"type": "prop", "key": id, "name": _pretty(id), "path": "%s/%s/%s.gltf" % [base, id, id]})
	groups["Tools"].append({"type": "hoist", "key": "gantry", "name": "Gantry and chain hoist (lifts bodies, engines)"})   # 0.2.66
	groups["Tools"].append({"type": "kitpart", "key": "laptop", "name": "Laptop and tuning cable (ECU tunes)"})            # 0.2.69
	for tid in ["strap_250", "strap_2t", "wrench", "ratchet", "spanner", "multigrips"]:
		groups["Tools"].append({"type": "kitpart", "key": tid, "name": str(Items.def(tid).name)})
	for g in groups:
		groups[g].sort_custom(func(a, b): return a.name < b.name)
	for g in ["Weapons", "Car parts", "Tools", "Survival", "World", "Nature"]:
		var items: Array = groups[g]
		if g == "Nature":
			for k in Vegetation.DEF:
				if not k in Vegetation.RETIRED: items.append({"type": "plant", "key": k, "name": k.capitalize() + " (plant)"})
		_palette_page(tabs, g, items)
	_items_page(tabs)
	_engine_page(tabs)
	_my_parts_page(tabs)
	var mk := []
	for k in MARKERS: mk.append({"type": "marker", "key": k, "name": k.replace("_", " ").capitalize() + (" spawn" if not k.ends_with("spawn") else "")})
	_palette_page(tabs, "NPCs & spawns", mk)
	_world_page(tabs)
	_map_page(tabs)
	fw.page(tabs)
	# open on the World tab (time, weather), where people look first
	tabs.move_child(tabs.get_node("Time & Weather"), 0)
	tabs.move_child(tabs.get_node("Map"), 1)
	tabs.move_child(tabs.get_node("Builder"), 2)
	tabs.current_tab = 0
	inspector = PanelContainer.new()
	inspector.theme = theme
	inspector.position = Vector2(1460, 110)
	inspector.custom_minimum_size = Vector2(380, 0)
	inspector.visible = false
	ui.add_child(inspector)

## Fly speed, the time of day and the weather
func _world_page(tabs: TabContainer) -> void:
	var vb := VBoxContainer.new()
	vb.name = "Time & Weather"
	tabs.add_child(vb)
	var row := func(label: String) -> HBoxContainer:
		var hb := HBoxContainer.new()
		var l := Label.new()
		l.text = label
		l.custom_minimum_size = Vector2(170, 40)
		hb.add_child(l)
		vb.add_child(hb)
		return hb
	var r1: HBoxContainer = row.call("Fly speed (m/s)")
	var sp := SpinBox.new()
	sp.min_value = 1
	sp.max_value = 5000
	sp.step = 1
	sp.value = speed
	sp.custom_minimum_size = Vector2(160, 40)
	sp.value_changed.connect(func(v): speed = v)
	r1.add_child(sp)
	for v in [5, 25, 100, 400, 1500]:
		var b := Button.new()
		b.text = str(v)
		b.custom_minimum_size = Vector2(60, 40)
		b.pressed.connect(func():
			speed = float(v)
			sp.set_value_no_signal(v))
		r1.add_child(b)
	var r2: HBoxContainer = row.call("Time of day")
	var tl := Label.new()
	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 23.95
	sl.step = 0.05
	sl.value = SkyCycle.inst.tod if SkyCycle.inst else 12.0
	sl.custom_minimum_size = Vector2(280, 40)
	tl.text = "%02d:%02d" % [int(sl.value), int(fmod(sl.value, 1.0) * 60.0)]
	sl.value_changed.connect(func(v):
		if SkyCycle.inst: SkyCycle.inst.tod = v
		tl.text = "%02d:%02d" % [int(v), int(fmod(v, 1.0) * 60.0)])
	r2.add_child(sl)
	r2.add_child(tl)
	var fz := CheckBox.new()
	fz.text = "Stop the clock"
	fz.button_pressed = SkyCycle.inst.frozen if SkyCycle.inst else false
	fz.toggled.connect(func(on): if SkyCycle.inst: SkyCycle.inst.frozen = on)
	row.call("").add_child(fz)
	# the weather: one slider from clear through cloudy and rain to a storm, and one for fog; changes at once
	var r3: HBoxContainer = row.call("Weather")
	var wl := Label.new()
	var ws := HSlider.new()
	ws.min_value = 0.0; ws.max_value = 1.0; ws.step = 0.01
	ws.value = SkyCycle.inst.m_amt if SkyCycle.inst and SkyCycle.inst.manual else 0.0
	ws.custom_minimum_size = Vector2(280, 40)
	# 0.2.94: the fog's in the valleys (ValleyFog): with the clock running the sun burns it off where it reaches it
	var r4: HBoxContainer = row.call("Valley fog")
	var fl := Label.new()
	var fs := HSlider.new()
	fs.min_value = 0.0; fs.max_value = 1.0; fs.step = 0.01
	fs.value = SkyCycle.inst.m_fog if SkyCycle.inst and SkyCycle.inst.manual else 0.0
	fs.custom_minimum_size = Vector2(280, 40)
	var wname := func(v: float) -> String:
		return "Storms about" if v > 0.85 else "Showers" if v > 0.55 else "Cloudy" if v > 0.25 else "Clear"
	wl.text = wname.call(ws.value)
	fl.text = "%d%%" % int(fs.value * 100.0)
	var apply := func():
		if SkyCycle.inst: SkyCycle.inst.set_manual(ws.value, fs.value)
		wl.text = wname.call(ws.value)
		fl.text = "%d%%" % int(fs.value * 100.0)
	ws.value_changed.connect(func(_v): apply.call())
	fs.value_changed.connect(func(_v): apply.call())
	r3.add_child(ws); r3.add_child(wl)
	r4.add_child(fs); r4.add_child(fl)
	# 0.2.86: the flood
	var r5: HBoxContainer = row.call("Flood (m over the sea)")
	var fdl := Label.new()
	var fds := HSlider.new()
	fds.min_value = 0.0; fds.max_value = Floods.MAX; fds.step = 0.1
	fds.value = Floods.inst.level if Floods.inst else 0.0
	fds.custom_minimum_size = Vector2(280, 40)
	fdl.text = "%.1f m" % fds.value
	fds.value_changed.connect(func(v):
		if Floods.inst: Floods.inst.set_hold(v)
		fdl.text = "%.1f m" % v)
	r5.add_child(fds); r5.add_child(fdl)
	var nat := Button.new()
	nat.text = "Back to natural weather"
	nat.custom_minimum_size = Vector2(220, 40)
	nat.pressed.connect(func():
		if SkyCycle.inst: SkyCycle.inst.natural_weather()
		if Floods.inst: Floods.inst.set_hold(-1.0))
	row.call("").add_child(nat)
	var note := Label.new()
	note.text = "Weather and flood you set hold until you go back to natural (a long storm floods the low ground by itself; it drains away after). P drops the player wherever you're looking, any distance. The Map tab teleports."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size = Vector2(520, 60)
	vb.add_child(note)

## The Map tab: the whole valley; click anywhere to go there (the Oracle in Forge, the player too)
var MAP_X0 := WorldDef.X0 if WorldDef.tropic() else -8960.0          # 0.2.102: the island's map: 2048 px over 15.36 km
var MAP_Z0 := WorldDef.Z0 if WorldDef.tropic() else -19960.0
var MAP_MPX := WorldDef.SIZE / 2048.0 if WorldDef.tropic() else 20.0
var map_rect: TextureRect
var map_dot: ColorRect
func _map_page(tabs: TabContainer) -> void:
	var vb := VBoxContainer.new()
	vb.name = "Map"
	tabs.add_child(vb)
	var tip := Label.new()
	tip.text = "Click anywhere to teleport there. Red dot: you."
	vb.add_child(tip)
	map_rect = TextureRect.new()
	map_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	map_rect.custom_minimum_size = Vector2(530, 760)
	map_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	if ResourceLoader.exists(WorldDef.file("res://assets/world/map.png")):
		map_rect.texture = load(WorldDef.file("res://assets/world/map.png"))
	vb.add_child(map_rect)
	map_dot = ColorRect.new()
	map_dot.color = Color(1, 0.15, 0.1)
	map_dot.size = Vector2(8, 8)
	map_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_rect.add_child(map_dot)
	map_rect.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			var w := _map_to_world(ev.position)
			if w != Vector3.INF: teleport_to(w))
	vb.visibility_changed.connect(_map_dot_update)

## map rect pixel <-> world, allowing for the picture being letterboxed in the rect
func _map_frame() -> Rect2:
	if map_rect == null or map_rect.texture == null: return Rect2()
	var ts := map_rect.texture.get_size()
	var rs := map_rect.size
	var k := minf(rs.x / ts.x, rs.y / ts.y)
	var sz := ts * k
	return Rect2((rs - sz) * 0.5, sz)

func _map_to_world(px: Vector2) -> Vector3:
	var fr := _map_frame()
	if fr.size.x <= 0 or not fr.has_point(px): return Vector3.INF
	var ts := map_rect.texture.get_size()
	var u := (px - fr.position) / fr.size * ts
	return Vector3(MAP_X0 + u.x * MAP_MPX, 0, MAP_Z0 + u.y * MAP_MPX)

func _map_dot_update() -> void:
	if map_rect == null or map_dot == null or map_rect.texture == null: return
	var fr := _map_frame()
	var ts := map_rect.texture.get_size()
	var pp: Vector3 = cam.global_position if active else main.player.global_position
	var u := Vector2((pp.x - MAP_X0) / MAP_MPX, (pp.z - MAP_Z0) / MAP_MPX) / ts * fr.size + fr.position
	map_dot.position = u - map_dot.size * 0.5

## Go there: the Oracle (when flying) a little above the ground, and the player on it
func teleport_to(w: Vector3) -> void:
	var gy: float = main.height_at(w.x, w.z)
	var at := Vector3(w.x, gy, w.z)
	if main.buildings: main.buildings.build_near_now(at, 30.0)
	var p: Player = main.player
	if p.vehicle: p._get_out()
	p.global_position = at + Vector3(0, 1.0, 0)
	p.velocity = Vector3.ZERO
	if active:
		cam.global_position = at + Vector3(0, 40.0, 0)
	_map_dot_update()
	_toast("Teleported to %d, %d" % [int(w.x), int(w.z)])

## 0.2.85: the Vehicles tab in sections: cars and trucks, trailers, boats (with the steering and motor to put on them)
func _vehicles_page(tabs: TabContainer, cars: Array) -> void:
	var sc := ScrollContainer.new()
	sc.name = "Vehicles"
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(vb)
	var head := func(t: String) -> void:
		var l := Label.new(); l.text = t
		l.add_theme_font_size_override("font_size", 19)
		l.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0))
		vb.add_child(l)
	var grid := func(items: Array) -> void:
		var g := GridContainer.new()
		g.columns = 2
		g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for it in items:
			var b := Button.new()
			b.text = it.name
			b.custom_minimum_size = Vector2(260, 40)
			b.clip_text = true
			b.pressed.connect(func(): _pick(it))
			g.add_child(b)
		vb.add_child(g)
	head.call("Boats")
	var hb := HBoxContainer.new(); vb.add_child(hb)
	var l1 := Label.new(); l1.text = "Steering"; hb.add_child(l1)
	var so := OptionButton.new()
	for it in ["(the boat's own)", "Tiller (on the outboard)", "Cabin / console wheel"]: so.add_item(it)
	so.item_selected.connect(func(i): boat_steer = ["", "tiller", "cabin"][i])
	hb.add_child(so)
	var hb2 := HBoxContainer.new(); vb.add_child(hb2)
	var l2 := Label.new(); l2.text = "Motor"; hb2.add_child(l2)
	var mo := OptionButton.new()
	mo.add_item("(the boat's own)")
	for k in BoatSpecs.MOTOR_ORDER: mo.add_item(str(BoatSpecs.MOTORS[k].name))
	mo.item_selected.connect(func(i): boat_motor = "" if i == 0 else BoatSpecs.MOTOR_ORDER[i - 1])
	hb2.add_child(mo)
	var ap := Button.new()
	ap.text = "Put this steering and motor on the boat I'm aiming at"
	ap.custom_minimum_size = Vector2(0, 38)
	ap.pressed.connect(func(): _refit_aimed_boat())
	vb.add_child(ap)
	var boats := []
	for k in BoatSpecs.ORDER: boats.append({"type": "boat", "key": k, "name": str(BoatSpecs.HULLS[k].name)})
	grid.call(boats)
	head.call("Trailers")
	grid.call(_trailer_items())
	head.call("Cars and trucks")
	grid.call(cars)
	tabs.add_child(sc)

func _trailer_items() -> Array:
	var out := []
	if ClassDB.class_exists("BoatTrailer") or ResourceLoader.exists("res://scripts/vehicle/boat_trailer.gd"):
		for k in ["small", "large"]:
			out.append({"type": "trailer", "key": k, "name": "Boat trailer, %s" % ("small (tinnies, punts)" if k == "small" else "big (to 8 m)")})
	return out

## the boat under the crosshair, rebuilt with the steering and motor picked above (same place, same way up)
func _refit_aimed_boat() -> void:
	var r := _aim()
	var b = _owner(r.collider) if r and r.collider else null
	if not (b is Boat):
		_toast("Aim at a boat")
		return
	var d: Dictionary = BoatSpecs.design(str(b.design.hull), boat_steer if boat_steer != "" else str(b.design.steer), boat_motor if boat_motor != "" else str(b.design.motor))
	d.seed = int(b.design.get("seed", 1))
	var xf: Transform3D = b.global_transform
	var e: Dictionary = (b.get_meta("forge", {}) as Dictionary).duplicate()
	if e.is_empty(): e = {"type": "boat", "key": str(b.design.hull), "name": str(BoatSpecs.HULLS[b.design.hull].name)}
	e["design"] = d
	objects.erase(b)
	b.queue_free()
	var n := spawn(e, xf)
	if n: _toast("%s: %s, %s" % [BoatSpecs.HULLS[d.hull].name, BoatSpecs.MOTORS[d.motor].name, "tiller" if d.steer == "tiller" else "wheel"])

## 0.2.106: everything you can carry or use, to put down for pickup: guns (loaded), ammo, melee and tools, medical,
## food and water, clothes, packs. A section each.
const ITEM_SECTIONS := [["gun", "Guns"], ["ammo", "Ammunition"], ["misc", "Melee, tools and gear"], ["strap", "Straps"],
	["med", "Medical"], ["food", "Food and water"], ["clothing", "Clothes"], ["pack", "Packs"]]
func _items_page(tabs: TabContainer) -> void:
	var sc := ScrollContainer.new()
	sc.name = "Weapons & items"
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(vb)
	for sec in ITEM_SECTIONS:
		var ids := []
		if sec[0] == "gun":
			for gk in Gun.ORDER: ids.append("gun_" + gk)
		else:
			for id in Items.DEFS:
				if str(Items.DEFS[id].kind) == sec[0]: ids.append(id)
			ids.sort_custom(func(a, b): return str(Items.DEFS[a].name) < str(Items.DEFS[b].name))
		if ids.is_empty(): continue
		var head := Label.new()
		head.text = sec[1]
		head.add_theme_font_size_override("font_size", 18)
		head.add_theme_color_override("font_color", Color(0.95, 0.85, 0.55))
		vb.add_child(head)
		var g := GridContainer.new()
		g.columns = 2
		vb.add_child(g)
		for id in ids:
			if not Items.DEFS.has(id): continue
			var nm := str(Items.DEFS[id].name)
			if sec[0] == "gun": nm = str(Gun.DEFS[Items.DEFS[id].gun].name)
			var it := {"type": "item", "key": id, "name": nm}
			var b := Button.new()
			b.text = nm
			b.custom_minimum_size = Vector2(260, 36)
			b.clip_text = true
			b.pressed.connect(func(): _pick(it))
			g.add_child(b)
	tabs.add_child(sc)

func _palette_page(tabs: TabContainer, title: String, items: Array) -> void:
	var sc := ScrollContainer.new()
	sc.name = title
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var g := GridContainer.new()
	g.columns = 2
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(g)
	for it in items:
		var b := Button.new()
		b.text = it.name
		b.custom_minimum_size = Vector2(260, 40)
		b.clip_text = true
		b.pressed.connect(func(): _pick(it))
		g.add_child(b)
	tabs.add_child(sc)

## Your own parts (0.2.68): every part named and painted in Body tools, a section per name; and every cut cab and tub.
## Refilled each time the tab's opened, so a part saved a minute ago is there.
func _my_parts_page(tabs: TabContainer) -> void:
	var sc := ScrollContainer.new()
	sc.name = "My parts"
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(vb)
	sc.visibility_changed.connect(func(): if sc.visible: _fill_my_parts(vb))
	tabs.add_child(sc)
	_fill_my_parts(vb)

func _model_name(glb: String) -> String:
	for k in Car.catalog():
		if str(Car.catalog()[k].glb) == glb: return str(Car.catalog()[k].name)
	return glb

func _fill_my_parts(vb: VBoxContainer) -> void:
	for c in vb.get_children(): c.queue_free()
	var secs := {}
	for cp in BodyCut.custom_parts():
		var nm := str(cp.name)
		if not secs.has(nm): secs[nm] = []
		(secs[nm] as Array).append({"type": "bodypart", "what": "acc", "glb": cp.glb, "label": cp.label, "key": "acc:%s:%d" % [cp.glb, cp.label],
			"name": "%s (%s)" % [nm, _model_name(str(cp.glb))]})
	var cabs := []; var tubs := []
	for g in BodyCut.all():
		if BodyCut.of(str(g)).has("tub") and _model_name(str(g)) != str(g):
			cabs.append({"type": "bodypart", "what": "cab", "glb": g, "key": "cab:" + str(g), "name": _model_name(str(g)) + " cab"})
			tubs.append({"type": "bodypart", "what": "tub", "glb": g, "key": "tub:" + str(g), "name": _model_name(str(g)) + " tub"})
	if secs.is_empty() and cabs.is_empty():
		var l := Label.new()
		l.text = "Nothing here yet. In Body tools (pause menu), Paint: type a part name (side steps, bull bar, spotlights), Add part, paint its faces and SAVE. Cut a tub off a model and its cab and tub turn up here too."
		l.autowrap_mode = TextServer.AUTOWRAP_WORD; l.custom_minimum_size = Vector2(520, 0)
		vb.add_child(l)
		return
	var names := secs.keys(); names.sort()
	for nm in names: _parts_section(vb, str(nm), secs[nm])
	if not cabs.is_empty(): _parts_section(vb, "Cut cabs", cabs)
	if not tubs.is_empty(): _parts_section(vb, "Cut tubs", tubs)

func _parts_section(vb: VBoxContainer, title: String, items: Array) -> void:
	var h := Label.new(); h.text = title.to_upper(); h.add_theme_font_size_override("font_size", 15)
	vb.add_child(h)
	var g := GridContainer.new(); g.columns = 2
	vb.add_child(g)
	for it in items:
		var b := Button.new()
		b.text = it.name
		b.custom_minimum_size = Vector2(260, 40)
		b.clip_text = true
		b.pressed.connect(func(): _pick(it))
		g.add_child(b)

## Engines and their parts (0.2.59): every part of the modular kit, in categories that open and close
func _engine_page(tabs: TabContainer) -> void:
	var sc := ScrollContainer.new()
	sc.name = "Engines & parts"
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var vb := VBoxContainer.new()
	vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(vb)
	var cats := {"Blocks": [], "Heads: 3 cylinder": [], "Heads: 4 cylinder": [], "Heads: 6 cylinder": [], "Exhaust manifolds": [],
		"Intake manifolds": [], "Fuel systems": [], "Ignition and ECUs": [], "Alternator and tools": []}
	for id: String in EngineKit.all_items():
		var d := EngineKit.item_def(id)
		var c := ""
		match str(d.get("part", "")):
			"block": c = "Blocks"
			"head": c = "Heads: %d cylinder" % int(EngineKit.parse_head(id)[0])
			"exhaust": c = "Exhaust manifolds"
			"intake": c = "Intake manifolds"
			"fuel": c = "Fuel systems"
			"ign", "ecu": c = "Ignition and ECUs"
			_: c = "Alternator and tools"
		(cats[c] as Array).append({"type": "kitpart", "key": id, "name": str(d.name)})
	for c in cats:
		var items: Array = cats[c]
		items.sort_custom(func(a, b): return a.name < b.name)
		var head := Button.new()
		head.toggle_mode = true
		head.alignment = HORIZONTAL_ALIGNMENT_LEFT
		head.text = "▸  %s  (%d)" % [c, items.size()]
		vb.add_child(head)
		var g := GridContainer.new()
		g.columns = 2
		g.visible = false
		vb.add_child(g)
		var cname: String = c
		var cnt := items.size()
		head.toggled.connect(func(on: bool):
			g.visible = on
			head.text = "%s  %s  (%d)" % ["▾" if on else "▸", cname, cnt]
			if on:
				# the pictures are drawn the first time a category's opened
				for b2 in g.get_children():
					if (b2 as Button).icon == null:
						var bb := b2 as Button
						EngineView.icon(str(bb.get_meta("kit")), func(tex: Texture2D) -> void:
							if is_instance_valid(bb) and tex: bb.icon = tex))
		for it in items:
			var b := Button.new()
			b.text = it.name
			b.custom_minimum_size = Vector2(260, 36)
			b.clip_text = true
			b.set_meta("kit", it.key)
			b.add_theme_constant_override("icon_max_width", 48)
			b.pressed.connect(func(): _pick(it))
			g.add_child(b)
	tabs.add_child(sc)

func _prop_name(k: String) -> String:
	var names := {"airf": "Air filter", "alt": "Alternator", "ammo": "Ammo box", "axle": "Axle", "barrier": "Road barrier", "bench": "Work bench",
		"blower": "Supercharger", "boom": "Boom gate", "boxes": "Shipping containers", "bridge": "Footbridge", "cabinet": "Filing cabinet",
		"cactus": "Cactus", "carb": "Carburettor", "cliff1": "Cliff face", "cliff2": "Cliff face (big)", "cont1": "Container", "crate": "Crate",
		"dbranch": "Dead branch", "droptank": "Drop tank", "drum1": "Fuel drum", "drum2": "Fuel drum (rusty)", "globe": "Globe mag wheel",
		"goggA": "Goggles", "goggW": "Welding goggles", "hcrowbar": "Crowbar", "hhatchet": "Hatchet", "hmachete": "Machete", "hpistol": "Pistol",
		"hsledge": "Sledgehammer", "htoolbox": "Toolbox (small)", "hut": "Tin hut", "inj": "Fuel injectors", "jerry": "Jerry can",
		"mcrate": "Metal crate", "pack": "Backpack", "propane": "Gas bottle", "quonset": "Quonset hut", "rim": "Steel rim", "rocks1": "Rocks",
		"shrub3": "Dry shrub", "stones": "Stones", "stove": "Pot-belly stove", "tbar": "Torsion bar", "toolbox": "Toolbox", "trunk2": "Fallen log",
		"tyre": "Tyre", "wcrate": "Wooden crate"}
	if names.has(k): return names[k]
	if k.begins_with("bould"): return "Boulder " + k.substr(5)
	return k.capitalize()
