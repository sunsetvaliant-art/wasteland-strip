class_name ScavBrain
extends RefCounted
## 0.2.129: the scavs' and bandits' brain as a behaviour tree (scripts/ai/bt.gd). In order of what matters most:
##   fight     (once they've seen you)
##     cover     hurt, reloading or just hit: get behind something solid (a wall, a rock, a tree, a rise in the
##               ground) between it and you, stay down while it reloads, then lean out and shoot from there
##     regroup   alone and hurt with mates close by: fall back toward them
##     engage    the fight as before: keep its distance for its gun, flank (one in three), side-step, shoot, and
##               go looking where it last saw you
##   search    go where the noise or the sighting was, look about
##   suspicious  stop and stare where it thought it saw something
##   patrol    walk round the camp, stop and look about
## The states are kept on the NPC (state = "combat" / "search" / ...) for everything else that reads them (hearing,
## the alarm, the labels); NPC_BT_OFF goes back to the old switch.

static func build() -> BT.BTNode:
	return BT.Selector.new("root", [
		BT.Sequence.new("fight", [
			BT.Cond.new("in combat", func(a): return a.state == "combat"),
			BT.Selector.new("fight how", [
				BT.Sequence.new("cover", [
					BT.Cond.new("needs cover", _needs_cover),
					BT.Act.new("to cover", _to_cover),
				]),
				BT.Sequence.new("regroup", [
					BT.Cond.new("alone and hurt", _alone_hurt),
					BT.Act.new("fall back to mates", _regroup),
				]),
				BT.Act.new("engage", func(a, dt): a._combat(dt); return BT.RUNNING),
			]),
		]),
		BT.Sequence.new("search", [
			BT.Cond.new("searching", func(a): return a.state == "search"),
			BT.Act.new("search", _search),
		]),
		BT.Sequence.new("suspicious", [
			BT.Cond.new("suspicious", func(a): return a.state == "suspicious"),
			BT.Act.new("stare", _suspicious),
		]),
		BT.Act.new("patrol", _patrol),
	])

# ---------------------------------------------------------------- fight: cover
static func _needs_cover(a) -> bool:
	if a.gun == null or a.get("ride_car") != null: return false
	var now := Time.get_ticks_msec() / 1000.0
	var reloading: bool = a.gun.reloading > 0.0 or a.gun.ammo <= 0
	var hurt: bool = a.hp < a.hp_max * 0.5
	var just_hit: bool = now - float(a.hit_at) < 2.5
	# (it keeps to its cover a little while after the reason's gone: not bobbing in and out)
	if reloading or (hurt and a.vis > 0.0) or just_hit:
		a.cover_hold = now + 2.0
	return now < float(a.cover_hold)

static func _to_cover(a, dt: float) -> int:
	var now := Time.get_ticks_msec() / 1000.0
	var tp: Vector3 = a._target_pos()
	if a.cover_pt == Vector3.INF or now > float(a.cover_until) or not _hides(a, a.cover_pt, tp):
		a.cover_pt = _find_cover(a, tp)
		a.cover_until = now + 6.0
		if a.cover_pt == Vector3.INF:
			# nowhere to hide: fight it out where it is
			a.cover_hold = 0.0
			return BT.FAILURE
	a.goal = a.cover_pt
	var there: bool = a._flat_dist(a.cover_pt) < 0.9
	a.move_speed = 0.0 if there else 2.8
	a.face_dir = ((tp - a.global_position) * Vector3(1, 0, 1)).normalized() if not there or a.vis > 0.0 else a.face_dir
	if there:
		# behind it: reload; and when it's loaded and sees you round its cover, it shoots
		if a.gun.ammo <= 0 and a.gun.reloading <= 0.0: a.gun.start_reload()
		if a.gun.reloading <= 0.0 and a.gun.ammo > 0 and a.vis > 0.0:
			a.react_t -= dt
			if a.react_t <= 0.0:
				a._shoot(tp + Vector3(0, 1.1, 0), a._flat_dist(tp))
	if a.vis > 0.0: a.last_seen = tp
	return BT.RUNNING

## the nearest spot within 14 m with something solid between it and you, at crouching height
static func _find_cover(a, tp: Vector3) -> Vector3:
	var main = a.main
	if main == null: return Vector3.INF
	var best := Vector3.INF
	var bd := INF
	var me: Vector3 = a.global_position
	var away := (me - tp) * Vector3(1, 0, 1)
	away = away.normalized() if away.length() > 0.1 else Vector3.FORWARD
	for r in [3.5, 7.0, 11.0, 14.0]:
		for i in 10:
			var ang := TAU * i / 10.0
			var dir := Vector3(cos(ang), 0.0, sin(ang))
			var p: Vector3 = me + dir * r
			var h: float = main.height_at(p.x, p.z) if main.has_method("height_at") else me.y
			if is_nan(h) or absf(h - me.y) > 3.0: continue
			p.y = h
			if not _hides(a, p, tp): continue
			# closer is better, and not toward you
			var cost: float = r - dir.dot(away) * 3.0
			if cost < bd:
				bd = cost
				best = p
		if best != Vector3.INF: break
	return best

static func _hides(a, p: Vector3, tp: Vector3) -> bool:
	var space: PhysicsDirectSpaceState3D = a.get_world_3d().direct_space_state
	var from := p + Vector3(0, 0.9, 0)
	var to := tp + Vector3(0, 1.3, 0)
	var q := PhysicsRayQueryParameters3D.create(from, to)
	var ex: Array[RID] = [a.get_rid()]
	if a.player: ex.append(a.player.get_rid())
	if a.player and a.player.vehicle: ex.append(a.player.vehicle.get_rid())
	q.exclude = ex
	var hit := space.intersect_ray(q)
	if hit.is_empty(): return false
	var c = hit.collider
	if c is CharacterBody3D or c is RigidBody3D or c is PhysicalBone3D: return false
	# solid and close to it (a wall or a rock to crouch behind, not a hill half the way to you)
	return (hit.position as Vector3).distance_to(from) < 3.0

# ---------------------------------------------------------------- fight: regroup
static func _alone_hurt(a) -> bool:
	if a.hp >= a.hp_max * 0.35 or a.get("ride_car") != null: return false
	var mates := 0
	var far_mate: Node3D = null
	for n in a.get_tree().get_nodes_in_group("npcs"):
		if n == a or n.get("dead") or n.get("kind") == "zombie": continue
		var d: float = (n as Node3D).global_position.distance_to(a.global_position)
		if d < 12.0: mates += 1
		elif d < 60.0 and far_mate == null: far_mate = n
	a.regroup_to = far_mate
	return mates == 0 and far_mate != null

static func _regroup(a, dt: float) -> int:
	var m: Node3D = a.regroup_to
	if m == null or not is_instance_valid(m): return BT.FAILURE
	a.goal = m.global_position
	a.move_speed = 2.6
	var tp: Vector3 = a._target_pos()
	if a.vis > 0.0:
		a.face_dir = ((tp - a.global_position) * Vector3(1, 0, 1)).normalized()
		a.react_t -= dt
		if a.react_t <= 0.0: a._shoot(tp + Vector3(0, 1.1, 0), a._flat_dist(tp))
	return BT.RUNNING

# ---------------------------------------------------------------- the rest (as the old switch did them)
static func _patrol(a, dt: float) -> int:
	if a.goal_t <= 0.0 or (not a.pausing and a._flat_dist(a.goal) < 1.2):
		a.pausing = randf() < 0.45
		if a.pausing:
			a.goal = a.global_position
			a.goal_t = randf_range(3.0, 9.0)
			a.look_turn = randf_range(-1.2, 1.2)
		else:
			a.goal = a.home + Vector3(randf_range(-a.patrol_r, a.patrol_r), 0, randf_range(-a.patrol_r, a.patrol_r))
			a.goal_t = randf_range(10.0, 25.0)
	a.move_speed = 0.0 if a.pausing else 1.3
	if a.pausing:
		a.face_dir = Basis(Vector3.UP, a.look_turn * dt * 0.4) * a.face_dir
	if a.suspicion > 0.35:
		a.state = "suspicious"
		a.goal_t = 4.0
		a.rig.act("Alert_Quick_Turn_Right", 1.4)
	return BT.RUNNING

static func _suspicious(a, _dt: float) -> int:
	a.move_speed = 0.0
	a.face_dir = (a.last_seen - a.global_position).normalized()
	if a.goal_t <= 0.0:
		if a.suspicion > 0.45:
			a.state = "search"
			a.goal = a.last_seen
			a.goal_t = 20.0
		elif a.suspicion < 0.15:
			a.state = "patrol"
	return BT.RUNNING

static func _search(a, _dt: float) -> int:
	a.move_speed = 2.0 if a.suspicion > 0.6 else 1.3
	if a._flat_dist(a.goal) < 2.0:
		a.move_speed = 0.0
		a.face_dir = Basis(Vector3.UP, sin(Time.get_ticks_msec() * 0.0012) * 1.6) * a.face_dir
	if a.goal_t <= 0.0:
		a.state = "patrol"
		a.suspicion = min(a.suspicion, 0.5)
		a.goal = a.home
	return BT.RUNNING
