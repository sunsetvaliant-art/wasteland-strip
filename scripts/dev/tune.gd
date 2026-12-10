class_name Tune
extends RefCounted
## 0.2.148 (the user: "a Dev test white room where I can set all the values of the ragdolling effects and the weapon
## strengths"): the numbers the balance brain, the powered bodies, the zombies' hits and the weapons run on, live.
## The dev room's panel (DevRoom) sets them; they're kept in user://dev_tune.json. (0.2.149: two sets, the white
## room's and the game's. In the room the panel sets the room's and only the room uses them; "Use these in the game"
## copies them over when they're right. Out in the world the panel sets the game's.) "Copy all" puts them on the clipboard as text to paste into a chat (the idea is
## GDTuner's "Copy All Values": github.com/Jojogurt, Godot Asset Library 4969).
## Code reads them with Tune.f("key"); a key's default is what the game shipped with, so with nothing changed the
## game plays exactly as it did.

const PATH := "user://dev_tune.json"

## [group, key, label, default, min, max, step]
const DEFS := [
	["Weapons (all of them)", "w_dmg", "Damage  x", 1.0, 0.1, 4.0, 0.05],
	["Weapons (all of them)", "w_push", "Push (the blow's momentum)  x", 1.0, 0.1, 4.0, 0.05],
	["Weapons (all of them)", "w_speed", "Swing speed  x", 1.0, 0.4, 2.5, 0.05],
	["Weapons (all of them)", "w_charge", "Wind-up bonus  x", 1.0, 0.0, 3.0, 0.05],
	["Weapons (all of them)", "w_carry", "Heavy blunt carries on through (1 yes, 0 no)", 1.0, 0.0, 1.0, 1.0],

	["Balance brain: when it stumbles", "st_trigger", "A hit this hard (m/s) puts it off balance", 0.4, 0.05, 3.0, 0.05],
	["Balance brain: when it stumbles", "st_shove", "Shove into the trunk  x", 1.0, 0.0, 3.0, 0.05],
	["Balance brain: when it stumbles", "st_shove_max", "Shove at most (m/s)", 4.5, 0.5, 9.0, 0.1],
	["Balance brain: when it stumbles", "st_sweep_dv", "A leg hit this hard takes the legs out (m/s)", 2.4, 0.5, 8.0, 0.1],

	["Balance brain: stepping", "st_step_t", "Step time (s)", 0.28, 0.12, 0.6, 0.01],
	["Balance brain: stepping", "st_step_max", "Longest step (m)", 0.95, 0.3, 1.6, 0.05],
	["Balance brain: stepping", "st_catch", "Steps when it's this far off (m)", 0.11, 0.03, 0.4, 0.01],
	["Balance brain: stepping", "st_predict", "Looks ahead (step aim)", 0.6, 0.0, 1.5, 0.05],
	["Balance brain: stepping", "st_damp", "Hips and ankles brake it", 0.6, 0.0, 3.0, 0.05],
	["Balance brain: stepping", "st_lift", "Foot lift (m)", 0.13, 0.03, 0.35, 0.01],

	["Balance brain: holding up", "st_hold", "Core holds its height (spring)", 55.0, 10.0, 150.0, 1.0],
	["Balance brain: holding up", "st_core", "Core muscle  x", 1.0, 0.2, 2.5, 0.05],
	["Balance brain: holding up", "st_legs", "Leg muscle  x", 1.0, 0.2, 2.5, 0.05],
	["Balance brain: holding up", "st_arms", "Arms flailing (strength)", 0.45, 0.0, 1.0, 0.05],
	["Balance brain: holding up", "st_flail", "Arms windmill speed", 8.5, 0.0, 20.0, 0.5],
	["Balance brain: holding up", "st_settle", "Steady this long and it's recovered (s)", 0.25, 0.05, 1.5, 0.05],

	["Balance brain: giving up", "st_max_steps", "Steps before it gives up", 9.0, 2.0, 20.0, 1.0],
	["Balance brain: giving up", "st_fold", "Bent over this far and it falls (deg)", 58.0, 20.0, 85.0, 1.0],
	["Balance brain: giving up", "st_past_v", "Going this fast it can't be caught (m/s)", 4.6, 1.5, 9.0, 0.1],
	["Balance brain: giving up", "st_behind_t", "Out of reach this long and it falls (s)", 0.35, 0.1, 1.5, 0.05],
	["Balance brain: giving up", "st_low", "Sunk to this much of its height and it falls", 0.6, 0.3, 0.9, 0.01],

	["Powered body (the muscles)", "rg_regen", "Strength back a second", 0.75, 0.1, 3.0, 0.05],
	["Powered body (the muscles)", "rg_drain", "A blow takes strength  x", 1.0, 0.0, 3.0, 0.05],
	["Powered body (the muscles)", "rg_floor", "Legs and core keep at least", 0.25, 0.0, 0.8, 0.05],
	["Powered body (the muscles)", "rg_max_dv", "A blow moves a part at most (m/s)", 3.5, 0.5, 10.0, 0.1],
	["Powered body (the muscles)", "rg_hit_k", "Blow into the part hit  x", 1.0, 0.0, 3.0, 0.05],
	["Powered body (the muscles)", "rg_limp_damp", "Down, it slides (damping: more stops it sooner)", 1.2, 0.0, 5.0, 0.1],

	["Zombie: taking hits", "z_push", "Push through the body  x", 1.0, 0.0, 3.0, 0.05],
	["Zombie: taking hits", "z_sever", "Limbs come off at  x (lower: easier)", 1.0, 0.2, 3.0, 0.05],
	["Zombie: taking hits", "z_blunt_sever", "Blunt things take limbs off (1 yes, 0 no)", 0.0, 0.0, 1.0, 1.0],
	["Zombie: taking hits", "z_head", "Head blow to finish one, by hand", 125.0, 30.0, 300.0, 5.0],
	["Zombie: taking hits", "z_blunt_cap", "A blunt body blow takes at most (of its health)", 0.4, 0.05, 1.0, 0.05],
	["Zombie: taking hits", "z_wear_blunt", "A blunt blow wears a limb  x", 0.35, 0.0, 1.5, 0.05],

	# 0.2.149 (the user: "strength or resistance of certain body parts"): each part on its own (left and right
	# together). Damage: what a hit there does to its health. Push: how much of the blow goes into knocking it off
	# balance (NPC.PART_PUSH was). Comes off at: the damage worn into the limb that takes it off (NPC.SEVER_AT was;
	# "Limbs come off at x" above still scales the lot). Muscle: how hard the powered body holds that part to its pose
	["Body part: head", "bp_head_dmg", "Damage it takes  x", 1.0, 0.1, 4.0, 0.05],
	["Body part: head", "bp_head_push", "A blow here pushes the body  x", 1.15, 0.0, 3.0, 0.05],
	["Body part: head", "bp_head_mus", "Muscle (holds its pose)  x", 1.0, 0.1, 2.0, 0.05],
	["Body part: chest", "bp_chest_dmg", "Damage it takes  x", 1.0, 0.1, 4.0, 0.05],
	["Body part: chest", "bp_chest_push", "A blow here pushes the body  x", 1.0, 0.0, 3.0, 0.05],
	["Body part: chest", "bp_chest_mus", "Muscle (holds its pose)  x", 1.0, 0.1, 2.0, 0.05],
	["Body part: hips", "bp_hips_dmg", "Damage it takes  x", 1.0, 0.1, 4.0, 0.05],
	["Body part: hips", "bp_hips_push", "A blow here pushes the body  x", 1.1, 0.0, 3.0, 0.05],
	["Body part: hips", "bp_hips_mus", "Muscle (holds its pose)  x", 1.0, 0.1, 2.0, 0.05],
	["Body part: upper arms", "bp_uarm_dmg", "Damage it takes  x", 1.0, 0.1, 4.0, 0.05],
	["Body part: upper arms", "bp_uarm_push", "A blow here pushes the body  x", 0.8, 0.0, 3.0, 0.05],
	["Body part: upper arms", "bp_uarm_sever", "Comes off at (damage worn in)", 42.0, 5.0, 300.0, 1.0],
	["Body part: upper arms", "bp_uarm_mus", "Muscle (holds its pose)  x", 1.0, 0.1, 2.0, 0.05],
	["Body part: forearms", "bp_farm_dmg", "Damage it takes  x", 1.0, 0.1, 4.0, 0.05],
	["Body part: forearms", "bp_farm_push", "A blow here pushes the body  x", 0.65, 0.0, 3.0, 0.05],
	["Body part: forearms", "bp_farm_sever", "Comes off at (damage worn in)", 32.0, 5.0, 300.0, 1.0],
	["Body part: forearms", "bp_farm_mus", "Muscle (holds its pose)  x", 1.0, 0.1, 2.0, 0.05],
	["Body part: thighs", "bp_thigh_dmg", "Damage it takes  x", 1.0, 0.1, 4.0, 0.05],
	["Body part: thighs", "bp_thigh_push", "A blow here pushes the body  x", 0.9, 0.0, 3.0, 0.05],
	["Body part: thighs", "bp_thigh_sever", "Comes off at (damage worn in)", 55.0, 5.0, 300.0, 1.0],
	["Body part: thighs", "bp_thigh_mus", "Muscle (holds its pose)  x", 1.0, 0.1, 2.0, 0.05],
	["Body part: shins", "bp_shin_dmg", "Damage it takes  x", 1.0, 0.1, 4.0, 0.05],
	["Body part: shins", "bp_shin_push", "A blow here pushes the body  x", 0.8, 0.0, 3.0, 0.05],
	["Body part: shins", "bp_shin_sever", "Comes off at (damage worn in)", 42.0, 5.0, 300.0, 1.0],
	["Body part: shins", "bp_shin_mus", "Muscle (holds its pose)  x", 1.0, 0.1, 2.0, 0.05],
]

## the ragdoll's part names -> the body part groups above
const PART_GRP := {"head": "head", "chest": "chest", "pelvis": "hips", "l_upperarm": "uarm", "r_upperarm": "uarm",
	"l_forearm": "farm", "r_forearm": "farm", "l_thigh": "thigh", "r_thigh": "thigh", "l_shin": "shin", "r_shin": "shin"}

## the weapon numbers you can set one by one: [key, label, min, max, step]
const WEAPON_KEYS := [
	["dmg", "Damage", 1.0, 300.0, 1.0],
	["p", "Push (momentum, N s; also its heft)", 1.0, 150.0, 1.0],
	["force", "Force (how hard a cut limb or gib is thrown)", 0.5, 30.0, 0.5],
]

## the two sets: name -> {"v": key -> value (all of DEFS), "w": weapon id -> {key: value}}
static var _sets := {}
static var _v := {}                  # the set in use (the room's in the room, else the game's)
static var _w := {}
static var _room := false
static var _pk := {}                 # part -> {what -> key}
static var _loaded := false
static var gen := 0                  # bumped on every change (things that cache can look)

static func _fresh() -> Dictionary:
	var v := {}
	for d in DEFS: v[d[1]] = float(d[3])
	return {"v": v, "w": {}}

static func _read_set(into: Dictionary, src) -> void:
	if not (src is Dictionary): return
	var vv = src.get("v", {})
	if vv is Dictionary:
		for k in vv:
			if into.v.has(k): into.v[k] = float(vv[k])
	var ww = src.get("weapons", {})
	if ww is Dictionary:
		for id in ww:
			if ww[id] is Dictionary and Melee.WEAPONS.has(id):
				into.w[id] = {}
				for k in ww[id]: into.w[id][k] = float(ww[id][k])

static func _copy(src: Dictionary) -> Dictionary:
	return {"v": (src.v as Dictionary).duplicate(), "w": (src.w as Dictionary).duplicate(true)}

static func _load() -> void:
	_loaded = true
	_pk.clear()
	for p in PART_GRP:
		_pk[p] = {}
		for what in ["dmg", "push", "sever", "mus"]:
			var k := "bp_%s_%s" % [PART_GRP[p], what]
			if def_of(k) != 0.0: _pk[p][what] = k
	_sets = {"game": _fresh()}
	var j = null
	if FileAccess.file_exists(PATH):
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f: j = JSON.parse_string(f.get_as_text())
	if j is Dictionary and j.has("game"):
		_read_set(_sets.game, j.game)
		if j.has("room"):
			_sets["room"] = _fresh()
			_read_set(_sets.room, j.room)
	elif j is Dictionary:
		_read_set(_sets.game, j)          # (0.2.148's file: one set, the game's)
	if not _sets.has("room"): _sets["room"] = _copy(_sets.game)
	_room = not DevRoom.on                # (_use() picks)
	_use()

static func _use() -> void:
	if _room == DevRoom.on: return
	_room = DevRoom.on
	var st: Dictionary = _sets["room" if _room else "game"]
	_v = st.v
	_w = st.w
	gen += 1

static func f(k: String) -> float:
	if not _loaded: _load()
	if _room != DevRoom.on: _use()
	return float(_v.get(k, 0.0))

static func on(k: String) -> bool:
	return f(k) >= 0.5

## a body part's own number ("dmg", "push", "sever", "mus"), or the fallback for one that hasn't it (the chest
## doesn't come off)
static func part(p: String, what: String, fallback := 1.0) -> float:
	if not _loaded: _load()
	var m = _pk.get(p)
	if m == null: return fallback
	var k = m.get(what)
	if k == null: return fallback
	return f(k)

static func def_of(k: String) -> float:
	for d in DEFS:
		if d[1] == k: return float(d[3])
	return 0.0

## which set the panel's setting: "room" or "game"
static func editing() -> String:
	if not _loaded: _load()
	_use()
	return "room" if _room else "game"

static func set_v(k: String, x: float) -> void:
	if not _loaded: _load()
	_use()
	_v[k] = x
	gen += 1

## a weapon's own number (what's set for it, else what it shipped with)
static func weapon_v(id: String, k: String) -> float:
	if not _loaded: _load()
	_use()
	if _w.has(id) and _w[id].has(k): return float(_w[id][k])
	return weapon_v_default(id, k)

static func set_weapon(id: String, k: String, x: float) -> void:
	if not _loaded: _load()
	_use()
	if not _w.has(id): _w[id] = {}
	_w[id][k] = x
	gen += 1

## the weapon's dictionary with what's been set for it put in (WeaponMods.eff's result, a copy if anything changed)
static func apply_weapon(id: String, w: Dictionary) -> Dictionary:
	if not _loaded: _load()
	if _room != DevRoom.on: _use()
	if not _w.has(id) or (_w[id] as Dictionary).is_empty(): return w
	var o := w.duplicate()
	for k in _w[id]: o[k] = float(_w[id][k])
	return o

static func _differs(a: Dictionary, b: Dictionary) -> bool:
	for d in DEFS:
		if not is_equal_approx(float(a.v[d[1]]), float(b.v[d[1]])): return true
	return JSON.stringify(a.w) != JSON.stringify(b.w)

## the room's numbers aren't the game's
static func room_differs() -> bool:
	if not _loaded: _load()
	return _differs(_sets.room, _sets.game)

## the room's numbers into the game (what the room's panel's "Use these in the game" does)
static func room_to_game() -> void:
	if not _loaded: _load()
	_sets["game"] = _copy(_sets.room)
	_room = not DevRoom.on
	_use()
	save()

## the game's numbers back into the room (throwing away what was tried there)
static func game_to_room() -> void:
	if not _loaded: _load()
	_sets["room"] = _copy(_sets.game)
	_room = not DevRoom.on
	_use()
	save()

static func reset(group := "") -> void:
	if not _loaded: _load()
	_use()
	for d in DEFS:
		if group == "" or d[0] == group: _v[d[1]] = float(d[3])
	if group == "" or group == "weapons": _w.clear()
	gen += 1

static func reset_weapon(id: String) -> void:
	if not _loaded: _load()
	_use()
	_w.erase(id)
	gen += 1

static func _changed_of(st: Dictionary) -> Dictionary:
	var vv := {}
	for d in DEFS:
		if not is_equal_approx(float(st.v[d[1]]), float(d[3])): vv[d[1]] = st.v[d[1]]
	return vv

static func save() -> void:
	if not _loaded: _load()
	var g := _changed_of(_sets.game)
	var r := _changed_of(_sets.room)
	if g.is_empty() and r.is_empty() and _sets.game.w.is_empty() and _sets.room.w.is_empty():
		if FileAccess.file_exists(PATH): DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
		return
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify({"game": {"v": g, "weapons": _sets.game.w}, "room": {"v": r, "weapons": _sets.room.w}}, "  "))

## what's been changed from the shipped numbers in the set in use, as text (for pasting into a chat)
static func dump() -> String:
	if not _loaded: _load()
	_use()
	var s := "Wasteland Strip v%s dev tuning, the %s numbers (changed from default):\n" % [Boot.version, "white room's" if _room else "game's"]
	var n := 0
	var grp := ""
	for d in DEFS:
		if is_equal_approx(float(_v[d[1]]), float(d[3])): continue
		if d[0] != grp:
			grp = d[0]
			s += "[%s]\n" % grp
		s += "  %s = %s   (default %s)  %s\n" % [d[1], _num(float(_v[d[1]])), _num(float(d[3])), d[2]]
		n += 1
	for id in _w:
		s += "[weapon %s]\n" % id
		for k in _w[id]:
			s += "  %s = %s   (default %s)\n" % [k, _num(float(_w[id][k])), _num(weapon_v_default(id, k))]
			n += 1
	if n == 0: s += "  (nothing: all as shipped)\n"
	return s

static func weapon_v_default(id: String, k: String) -> float:
	var w: Dictionary = Melee.WEAPONS.get(id, {})
	if k == "p": return float(w.get("p", float(w.get("force", 3.0)) * 3.0))
	return float(w.get(k, 0.0))

static func _num(x: float) -> String:
	return str(snappedf(x, 0.001))

static func groups() -> Array:
	var g: Array = []
	for d in DEFS:
		if not g.has(d[0]): g.append(d[0])
	return g
