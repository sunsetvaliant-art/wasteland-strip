class_name Tune
extends RefCounted
## 0.2.148 (the user: "a Dev test white room where I can set all the values of the ragdolling effects and the weapon
## strengths"): the numbers the balance brain, the powered bodies, the zombies' hits and the weapons run on, live.
## The dev room's panel (DevRoom) sets them; they're kept in user://dev_tune.json and apply everywhere (out in the
## world too) until they're reset. "Copy all" puts them on the clipboard as text to paste into a chat (the idea is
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
]

## the weapon numbers you can set one by one: [key, label, min, max, step]
const WEAPON_KEYS := [
	["dmg", "Damage", 1.0, 300.0, 1.0],
	["p", "Push (momentum, N s; also its heft)", 1.0, 150.0, 1.0],
	["force", "Force (how hard a cut limb or gib is thrown)", 0.5, 30.0, 0.5],
]

static var _v := {}
static var _w := {}                  # weapon id -> {key: value}
static var _loaded := false
static var gen := 0                  # bumped on every change (things that cache can look)

static func _load() -> void:
	_loaded = true
	_v.clear()
	for d in DEFS: _v[d[1]] = float(d[3])
	if not FileAccess.file_exists(PATH): return
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null: return
	var j = JSON.parse_string(f.get_as_text())
	if not (j is Dictionary): return
	var vv = j.get("v", {})
	if vv is Dictionary:
		for k in vv:
			if _v.has(k): _v[k] = float(vv[k])
	var ww = j.get("weapons", {})
	if ww is Dictionary:
		for id in ww:
			if ww[id] is Dictionary and Melee.WEAPONS.has(id):
				_w[id] = {}
				for k in ww[id]: _w[id][k] = float(ww[id][k])

static func f(k: String) -> float:
	if not _loaded: _load()
	return float(_v.get(k, 0.0))

static func on(k: String) -> bool:
	return f(k) >= 0.5

static func def_of(k: String) -> float:
	for d in DEFS:
		if d[1] == k: return float(d[3])
	return 0.0

static func set_v(k: String, x: float) -> void:
	if not _loaded: _load()
	_v[k] = x
	gen += 1

## a weapon's own number (what's set for it, else what it shipped with)
static func weapon_v(id: String, k: String) -> float:
	if not _loaded: _load()
	if _w.has(id) and _w[id].has(k): return float(_w[id][k])
	var w: Dictionary = Melee.WEAPONS.get(id, {})
	if k == "p": return float(w.get("p", float(w.get("force", 3.0)) * 3.0))
	return float(w.get(k, 0.0))

static func set_weapon(id: String, k: String, x: float) -> void:
	if not _loaded: _load()
	if not _w.has(id): _w[id] = {}
	_w[id][k] = x
	gen += 1

## the weapon's dictionary with what's been set for it put in (WeaponMods.eff's result, a copy if anything changed)
static func apply_weapon(id: String, w: Dictionary) -> Dictionary:
	if not _loaded: _load()
	if not _w.has(id) or (_w[id] as Dictionary).is_empty(): return w
	var o := w.duplicate()
	for k in _w[id]: o[k] = float(_w[id][k])
	return o

static func changed() -> bool:
	if not _loaded: _load()
	if not _w.is_empty(): return true
	for d in DEFS:
		if not is_equal_approx(float(_v[d[1]]), float(d[3])): return true
	return false

static func reset(group := "") -> void:
	if not _loaded: _load()
	for d in DEFS:
		if group == "" or d[0] == group: _v[d[1]] = float(d[3])
	if group == "" or group == "weapons": _w.clear()
	gen += 1

static func reset_weapon(id: String) -> void:
	_w.erase(id)
	gen += 1

static func save() -> void:
	if not _loaded: _load()
	var vv := {}
	for d in DEFS:
		if not is_equal_approx(float(_v[d[1]]), float(d[3])): vv[d[1]] = _v[d[1]]
	if vv.is_empty() and _w.is_empty():
		if FileAccess.file_exists(PATH): DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
		return
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify({"v": vv, "weapons": _w}, "  "))

## what's been changed from the shipped numbers, as text (for pasting into a chat)
static func dump() -> String:
	if not _loaded: _load()
	var s := "Wasteland Strip v%s dev tuning (changed from default):\n" % Boot.version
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
