class_name DevRoom
extends Node3D
## 0.2.148 (the user: "Need a Dev test white room (accessible from dev options in pause menu) where I can set all the
## values of the ragdolling effects and the weapon strengths. A white room with me and a single invincible zombie/s
## that can't hurt me will also be useful for watching gore paint and limb detachments"): a white box 250 m up over
## where you were standing (the world stays loaded under it, so going back is instant), with a 1 m grid on the floor
## and walls to judge distances, lit from above. Zombies in it never die (their limbs still come off; their heads
## stay on) and their swings land on nothing; nothing else spawns while you're in it. The tuning panel (DevPanel,
## F7) opens with it.

static var on := false
static var inst: DevRoom = null
static var hurt_me := false              # (the panel: "they can hurt me")
static var last_weapon := "sledge"
static func safe() -> bool: return on and not hurt_me

const W := 24.0                          # the floor, metres square
const H := 6.0                           # the walls
const UP := 250.0

var main
var back_pos := Vector3.ZERO
var back_yaw := 0.0
var back_holstered := false
var c := Vector3.ZERO                    # the floor's middle
var zombies: Array = []
var z_count := 1
var z_type := "random"                   # random / zombie_a (walker) / zombie_b (shambler) / zombie_c (lurcher)
var can_die := false
var hold := false
var _fixed: Array = []                   # the room itself (Clear gore leaves it)

static func enter(m) -> void:
	if on or m == null: return
	var p = m.player
	if p == null or p.dead: return
	if p.vehicle:
		p._toast("Get out of the vehicle first")
		return
	var r := DevRoom.new()
	r.main = m
	r.name = "DevRoom"
	m.add_child(r)
	r._open()

static func leave() -> void:
	if inst and is_instance_valid(inst): inst._close()

func _open() -> void:
	inst = self
	on = true
	var p = main.player
	if p.carried: p._carry_drop(false)
	back_pos = p.global_position
	back_yaw = p.yaw
	back_holstered = p.holstered
	c = back_pos + Vector3.UP * UP
	_build()
	p.global_position = c + Vector3(0, 0.1, 6.0)
	p.velocity = Vector3.ZERO
	p.yaw = 0.0                          # facing down the room at them
	p.holstered = true
	p.melee.dev_weapon = last_weapon
	respawn()
	p._toast("Dev room: F7 for the tuning panel · Esc > Dev options to leave")

func _close() -> void:
	var p = main.player
	_clear_zombies()
	Engine.time_scale = 1.0
	if p and is_instance_valid(p):
		if p.melee.dev_weapon != "": last_weapon = p.melee.dev_weapon
		p.melee.dev_weapon = ""
		p.global_position = back_pos + Vector3.UP * 0.3
		p.velocity = Vector3.ZERO
		p.yaw = back_yaw
		p.holstered = back_holstered
	Tune.save()
	on = false
	inst = null
	queue_free()

func _exit_tree() -> void:
	# (a world reset with the room up: the statics go with it)
	if inst == self:
		on = false
		inst = null
		Engine.time_scale = 1.0

# ------------------------------------------------------------------------------------------------ the room
func _build() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _grid_tex()
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.roughness = 0.95
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_box(c + Vector3(0, -0.5, 0), Vector3(W + 1.0, 1.0, W + 1.0), mat)
	_box(c + Vector3(0, H * 0.5, -W * 0.5 - 0.25), Vector3(W + 1.0, H, 0.5), mat)
	_box(c + Vector3(0, H * 0.5, W * 0.5 + 0.25), Vector3(W + 1.0, H, 0.5), mat)
	_box(c + Vector3(-W * 0.5 - 0.25, H * 0.5, 0), Vector3(0.5, H, W), mat)
	_box(c + Vector3(W * 0.5 + 0.25, H * 0.5, 0), Vector3(0.5, H, W), mat)
	_box(c + Vector3(0, H + 0.25, 0), Vector3(W + 1.0, 0.5, W + 1.0), mat)
	# lit from above: one light with shadows over the middle, four soft ones in the corners (none of the room's own
	# boxes cast shadows: in the day the sun comes in too)
	var sp := SpotLight3D.new()
	sp.position = c + Vector3(0, H - 0.3, 0)
	sp.rotation_degrees = Vector3(-90, 0, 0)
	sp.spot_range = H + 3.0
	sp.spot_angle = 72.0
	sp.light_energy = 2.0
	sp.shadow_enabled = true
	add_child(sp)
	_fixed.append(sp)
	for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var o := OmniLight3D.new()
		o.position = c + Vector3(q.x * W * 0.3, 4.2, q.y * W * 0.3)
		o.omni_range = 13.0
		o.light_energy = 0.6
		o.shadow_enabled = false
		add_child(o)
		_fixed.append(o)

func _box(at: Vector3, size: Vector3, mat: Material) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	sb.position = at
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sb.add_child(mi)
	add_child(sb)
	_fixed.append(sb)

## white with a grey line round each metre (the walls and floor are mapped in world space: one square a metre)
static func _grid_tex() -> Texture2D:
	var n := 128
	var img := Image.create(n, n, false, Image.FORMAT_RGB8)
	img.fill(Color(0.86, 0.86, 0.85))
	var ln := Color(0.6, 0.6, 0.6)
	for i in n:
		for t in 2:
			img.set_pixel(i, t, ln)
			img.set_pixel(t, i, ln)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

# ------------------------------------------------------------------------------------------------ the zombies
func respawn() -> void:
	_clear_zombies()
	var p = main.player
	for i in z_count:
		var z := NPC.new()
		z.kind = "zombie"
		var at := c + Vector3((float(i) - (z_count - 1) * 0.5) * 1.7, 0.05, -5.0)
		z.position = at
		z.rotation.y = PI                # facing you
		z.home = at
		z.goal = at
		add_child(z)
		if z_type != "random":
			z.anim_set = z_type
			z.breed = ""
			z.scale = Vector3.ONE
			z.hit_dmg = 1.0
		z.dev = true
		z.dev_immortal = not can_die
		z.dev_harmless = not hurt_me
		z.dev_hold = hold
		z.state = "chase"
		if p: z.last_seen = p.global_position
		zombies.append(z)

func apply_flags() -> void:
	for z in zombies:
		if not is_instance_valid(z): continue
		z.dev_immortal = not can_die
		z.dev_harmless = not hurt_me
		z.dev_hold = hold

func _clear_zombies() -> void:
	for z in zombies:
		if not is_instance_valid(z): continue
		NPC.powered_set.erase(z)
		var rd = z.get("ragdoll")
		if rd != null and is_instance_valid(rd): rd.queue_free()
		z.queue_free()
	zombies.clear()

## the blood on the floor and walls, the limbs and the bodies (the live ones stay)
func clear_gore() -> void:
	var keep := {}
	for z in zombies:
		if not is_instance_valid(z) or z.dead: continue
		keep[z] = true
		var rd = z.get("ragdoll")
		if rd != null and is_instance_valid(rd) and not z.dead: keep[rd] = true
	for f in _fixed: keep[f] = true
	for ch in get_children():
		if not keep.has(ch): ch.queue_free()
	# (what the swings splashed lands in the world's own node)
	for ch in main.get_children():
		if (ch is Decal or ch is CPUParticles3D) and (ch as Node3D).global_position.distance_to(c) < W:
			ch.queue_free()
	zombies = zombies.filter(func(z): return is_instance_valid(z) and not z.dead)
