class_name Melee
extends Node3D
## 0.2.113: "p" on each weapon is its swing's momentum (N s): the head's effective mass (the arm behind it counts)
## times how fast it's moving when it lands. MELEE_K scales it the same way Gun.GUN_K does bullets.
const MELEE_K := 3.0
## Fighting hand to hand, and the body doing it. With no gun up (H puts it away) the left button swings whatever's best
## in your pockets: fists, a knife, a bat, a crowbar, a machete, an axe, a sledgehammer. Q kicks them off you (a
## flying kick off a sprint sends them sprawling), Alt hops out of the way, crouching at a sprint slides, and holding
## jump at a ledge pulls you up it. X throws: a brick, a bottle (they go and look), a petrol bomb, or the weapon itself.
## All of it runs on stamina, and stamina runs on food and water.

## 0.2.120: "time" is the whole swing, wind-up to recovery: a knife flicks (0.32 s), a sledgehammer heaves (1.6 s).
## "mat" is what it sounds like landing; "charge": hold the button to wind it up harder (the heavy ones); "spikes":
## nails in it (it tears: wears a limb through faster than a plain blunt thing); "stab": a jab, not a sweep.
const WEAPONS := {
	"fists": {"name": "Fists", "dmg": 12.0, "reach": 1.5, "time": 0.38, "stam": 6.0, "p": 6.0, "force": 3.0, "blunt": true, "wide": 1},
	"knife": {"name": "Knife", "dmg": 34.0, "reach": 1.5, "time": 0.32, "stam": 5.0, "p": 4.0, "force": 2.0, "blunt": false, "wide": 1, "stab": true},
	"tyre_iron": {"name": "Tyre iron", "dmg": 42.0, "reach": 1.8, "time": 0.6, "stam": 10.0, "p": 18.0, "force": 6.0, "blunt": true, "wide": 1, "mat": "metal"},
	"pipe_wrench": {"name": "Pipe wrench", "dmg": 48.0, "reach": 1.8, "time": 0.72, "stam": 12.0, "p": 22.0, "force": 7.0, "blunt": true, "wide": 1, "mat": "metal"},
	"bat": {"name": "Cricket bat", "dmg": 46.0, "reach": 2.0, "time": 0.78, "stam": 11.0, "p": 30.0, "force": 9.0, "blunt": true, "wide": 2, "mat": "wood", "charge": true},
	"crowbar": {"name": "Crowbar", "dmg": 55.0, "reach": 1.9, "time": 0.7, "stam": 12.0, "p": 24.0, "force": 7.0, "blunt": true, "wide": 1, "mat": "metal"},
	"machete": {"name": "Machete", "dmg": 72.0, "reach": 1.9, "time": 0.5, "stam": 10.0, "p": 14.0, "force": 4.0, "blunt": false, "wide": 2},
	"hatchet": {"name": "Axe", "dmg": 80.0, "reach": 1.9, "time": 0.95, "stam": 15.0, "p": 26.0, "force": 7.0, "blunt": false, "wide": 1, "charge": true},
	"sledge": {"name": "Sledgehammer", "dmg": 130.0, "reach": 2.2, "time": 1.6, "stam": 26.0, "p": 75.0, "force": 16.0, "blunt": true, "wide": 2, "mat": "metal", "charge": true},
	# 0.2.120: made ones and found ones
	"nail_bat": {"name": "Nailed cricket bat", "dmg": 58.0, "reach": 2.0, "time": 0.8, "stam": 12.0, "p": 32.0, "force": 9.0, "blunt": true, "wide": 2, "mat": "wood", "spikes": true, "charge": true},
	"spiked_plank": {"name": "Spiked plank", "dmg": 40.0, "reach": 1.9, "time": 0.74, "stam": 10.0, "p": 20.0, "force": 6.0, "blunt": true, "wide": 1, "mat": "wood", "spikes": true},
	"pipe": {"name": "Steel pipe", "dmg": 44.0, "reach": 1.8, "time": 0.62, "stam": 10.0, "p": 22.0, "force": 7.0, "blunt": true, "wide": 1, "mat": "metal"},
	"golf_club": {"name": "Golf club", "dmg": 38.0, "reach": 1.95, "time": 0.55, "stam": 8.0, "p": 16.0, "force": 5.0, "blunt": true, "wide": 1, "mat": "metal"},
	"shovel": {"name": "Shovel", "dmg": 60.0, "reach": 2.1, "time": 0.95, "stam": 14.0, "p": 34.0, "force": 9.0, "blunt": true, "wide": 2, "mat": "metal", "spikes": true, "charge": true},
	"pitchfork": {"name": "Pitchfork", "dmg": 55.0, "reach": 2.5, "time": 0.75, "stam": 11.0, "p": 18.0, "force": 6.0, "blunt": false, "wide": 1, "stab": true},
	# 0.2.121: more from Sketchfab (CC-BY, assets/sf/melee/CREDITS.txt)
	"post_axe": {"name": "Scrap axe", "dmg": 82.0, "reach": 2.1, "time": 0.9, "stam": 14.0, "p": 30.0, "force": 8.0, "blunt": false, "wide": 2, "charge": true},
	"fire_axe": {"name": "Fire axe", "dmg": 88.0, "reach": 2.2, "time": 0.95, "stam": 15.0, "p": 30.0, "force": 8.0, "blunt": false, "wide": 2, "charge": true},
	"wrench_knife": {"name": "Wrench knife", "dmg": 46.0, "reach": 1.7, "time": 0.45, "stam": 8.0, "p": 12.0, "force": 4.0, "blunt": false, "wide": 1},
	"scrap_knife": {"name": "Scrap knife", "dmg": 40.0, "reach": 1.5, "time": 0.34, "stam": 6.0, "p": 6.0, "force": 2.5, "blunt": false, "wide": 1, "stab": true},
	"kukri": {"name": "Kukri", "dmg": 60.0, "reach": 1.7, "time": 0.46, "stam": 9.0, "p": 12.0, "force": 4.0, "blunt": false, "wide": 2},
	"frying_pan": {"name": "Frying pan", "dmg": 30.0, "reach": 1.7, "time": 0.55, "stam": 9.0, "p": 22.0, "force": 7.0, "blunt": true, "wide": 2, "mat": "metal"},
	"knuckles": {"name": "Knuckle duster", "dmg": 22.0, "reach": 1.5, "time": 0.36, "stam": 6.0, "p": 9.0, "force": 4.0, "blunt": true, "wide": 1, "mat": "metal"},
	"cane_knife": {"name": "Cane knife", "dmg": 68.0, "reach": 1.85, "time": 0.52, "stam": 10.0, "p": 13.0, "force": 4.0, "blunt": false, "wide": 2},
	"spear": {"name": "Spear", "dmg": 50.0, "reach": 2.6, "time": 0.6, "stam": 9.0, "p": 12.0, "force": 4.0, "blunt": false, "wide": 1, "stab": true},
	# 0.2.130: ten more from Sketchfab (CC-BY, assets/sf/melee2/CREDITS.txt), Dead Island-style: blunt ones break
	# bones and knock them about, sharp ones cut and take limbs; and the made ones: nails (they tear), electric (a
	# car battery wired to barbed wire: it locks them up for a second and a half), burning (it sets them alight)
	"baseball_bat": {"name": "Baseball bat", "dmg": 50.0, "reach": 2.0, "time": 0.74, "stam": 11.0, "p": 30.0, "force": 9.0, "blunt": true, "wide": 2, "mat": "wood", "charge": true},
	"nail_baseball": {"name": "Nailed baseball bat", "dmg": 62.0, "reach": 2.0, "time": 0.76, "stam": 12.0, "p": 31.0, "force": 9.0, "blunt": true, "wide": 2, "mat": "wood", "spikes": true, "charge": true},
	"shock_bat": {"name": "Shock bat", "dmg": 60.0, "reach": 2.0, "time": 0.78, "stam": 12.0, "p": 31.0, "force": 9.0, "blunt": true, "wide": 2, "mat": "wood", "spikes": true, "shock": 1.5, "charge": true},
	"baton": {"name": "Police baton", "dmg": 32.0, "reach": 1.7, "time": 0.42, "stam": 6.0, "p": 14.0, "force": 5.0, "blunt": true, "wide": 1},
	"shock_baton": {"name": "Cattle-prod baton", "dmg": 34.0, "reach": 1.7, "time": 0.44, "stam": 7.0, "p": 14.0, "force": 5.0, "blunt": true, "wide": 1, "shock": 1.2},
	"cleaver": {"name": "Meat cleaver", "dmg": 58.0, "reach": 1.55, "time": 0.44, "stam": 8.0, "p": 12.0, "force": 4.0, "blunt": false, "wide": 1},
	"sickle": {"name": "Sickle", "dmg": 52.0, "reach": 1.65, "time": 0.42, "stam": 7.0, "p": 10.0, "force": 3.0, "blunt": false, "wide": 2},
	"pickaxe": {"name": "Pick", "dmg": 96.0, "reach": 2.1, "time": 1.15, "stam": 18.0, "p": 40.0, "force": 10.0, "blunt": false, "wide": 1, "mat": "metal", "charge": true},
	"katana": {"name": "Katana", "dmg": 88.0, "reach": 2.05, "time": 0.55, "stam": 10.0, "p": 14.0, "force": 4.0, "blunt": false, "wide": 2},
	"tomahawk": {"name": "Tomahawk", "dmg": 66.0, "reach": 1.75, "time": 0.58, "stam": 10.0, "p": 16.0, "force": 5.0, "blunt": false, "wide": 1},
	"rebar_machete": {"name": "Rebar machete", "dmg": 74.0, "reach": 1.95, "time": 0.56, "stam": 11.0, "p": 16.0, "force": 5.0, "blunt": false, "wide": 2},
	"fire_machete": {"name": "Burning machete", "dmg": 70.0, "reach": 1.9, "time": 0.5, "stam": 10.0, "p": 14.0, "force": 4.0, "blunt": false, "wide": 2, "burn": 0.35},
	# 0.2.74: hand tools you take in hand from the inventory (right-click > Hold). They swing like anything else, and
	# right-click opens the tool's own menu (TOOL_MENUS). Never picked on their own: only when you're holding one.
	"hammer": {"name": "Hammer", "dmg": 30.0, "reach": 1.6, "time": 0.5, "stam": 8.0, "p": 12.0, "force": 4.0, "blunt": true, "wide": 1, "tool": true, "mat": "metal"},
	"wrench": {"name": "Shifter", "dmg": 22.0, "reach": 1.5, "time": 0.5, "stam": 7.0, "p": 9.0, "force": 3.0, "blunt": true, "wide": 1, "tool": true, "mat": "metal"},
	"spanner": {"name": "Ring spanner", "dmg": 18.0, "reach": 1.5, "time": 0.45, "stam": 6.0, "p": 7.0, "force": 3.0, "blunt": true, "wide": 1, "tool": true, "mat": "metal"},
	"ratchet": {"name": "Socket ratchet", "dmg": 18.0, "reach": 1.5, "time": 0.45, "stam": 6.0, "p": 7.0, "force": 3.0, "blunt": true, "wide": 1, "tool": true, "mat": "metal"},
}
## What right-click does with a hand tool held: "build" = the building menu (M), "car" = work on the car you face (K)
const TOOL_MENUS := {"hammer": "build", "wrench": "car", "spanner": "car", "ratchet": "car", "pipe_wrench": "car", "tyre_iron": "car"}
## the tool in your hand (set from the inventory); "" = whatever's best to hit with
var hand_tool := ""
var dev_weapon := ""             # 0.2.148: what the dev room's panel put in your hands (while you're in it)
# The body's part in it: Mixamo clips (assets/characters/mx_clips.res). [clip, when in the clip the blow lands (s),
# how much of the wind-up before that is played (s of clip)]; the clip's speed is set so the blow lands when the
# weapon's own timing says it does (38% through its swing time), then it follows through and blends back out.
## [clip, the moment it lands (s), how long its wind-up is (s), the height it swings at: h (head), m (body), l (legs),
## d (down from above)]. 0.2.122: the mx2_ clips are new (Mixamo, the user's Drive); a swing's picked by where you're
## looking: up at the head a high one, at the body a body one, down at the legs a low one
const SWINGS := {
	"fists": [["mx_cross", 1.1, 0.4, "h"], ["mx_hook", 1.02, 0.4, "m"]],
	"knife": [["mx_cross", 1.1, 0.4, "h"], ["mx_swing_down", 0.88, 0.45, "d"], ["mx2_torch_stab", 0.86, 0.45, "m"]],
	"one": [["mx_swing_side", 0.94, 0.5, "m"], ["mx_swing_down", 0.88, 0.5, "d"], ["mx_swing_back", 1.04, 0.5, "m"],
		["mx2_axe_360", 1.0, 0.5, "h"], ["mx2_torch_01", 0.83, 0.5, "h"], ["mx2_torch_02", 0.7, 0.45, "l"], ["mx2_sns_power", 1.4, 0.5, "m"]],
	"two": [["mx_two_power", 0.75, 0.5, "h"], ["mx_two_down", 0.7, 0.45, "d"], ["mx2_great_combo", 0.76, 0.5, "m"], ["mx2_great_low", 0.83, 0.5, "l"]],
}
const SWING_CLASS := {"fists": "fists", "knife": "knife", "tyre_iron": "one", "pipe_wrench": "one", "crowbar": "one", "machete": "one",
	"hammer": "one", "wrench": "one", "spanner": "one", "ratchet": "one",
	"hatchet": "two", "bat": "two", "sledge": "two",
	"nail_bat": "two", "spiked_plank": "two", "shovel": "two", "pipe": "one", "golf_club": "one", "cane_knife": "one",
	"pitchfork": "knife", "spear": "knife",
	"post_axe": "two", "fire_axe": "two", "wrench_knife": "one", "scrap_knife": "knife", "kukri": "one", "frying_pan": "one", "knuckles": "fists",
	"baseball_bat": "two", "nail_baseball": "two", "shock_bat": "two", "baton": "one", "shock_baton": "one", "cleaver": "one", "sickle": "one",
	"pickaxe": "two", "katana": "two", "tomahawk": "one", "rebar_machete": "one", "fire_machete": "one"}
## 0.2.131: aimed swings and the combo (the user's melee spec). A swing has a way it goes, in degrees round the screen:
## 0 left to right, 90 rising, 180 right to left, 270 chopping down, the diagonals between. A click swings the way the
## mouse last moved (0.2.132, was a set combo; nudge_deg). Holding the right button readies the weapon instead: the
## mouse stops turning you and moves a mark round a ring (8 ways), and letting go swings that way.
## the body's clip for each way, by swing class (from SWINGS: the nearest it has)
const DIR_CLIPS := {
	"one": {0: "mx_swing_back", 45: "mx2_torch_02", 90: "mx2_torch_02", 135: "mx2_axe_360", 180: "mx_swing_side", 225: "mx_swing_down", 270: "mx_swing_down", 315: "mx2_torch_01"},
	"two": {0: "mx2_great_combo", 45: "mx2_great_low", 90: "mx2_great_low", 135: "mx2_great_low", 180: "mx_two_power", 225: "mx_two_down", 270: "mx_two_down", 315: "mx_two_down"},
	"knife": {0: "mx2_torch_stab", 45: "mx2_torch_stab", 90: "mx2_torch_stab", 135: "mx_cross", 180: "mx_cross", 225: "mx_swing_down", 270: "mx_swing_down", 315: "mx_swing_down"},
	"fists": {0: "mx_hook", 45: "mx_hook", 90: "mx_hook", 135: "mx_cross", 180: "mx_cross", 225: "mx_cross", 270: "mx_hook", 315: "mx_hook"},
}
## 0.2.141 (the user: "the right click and swipe direction is too complicated"): the left button alternates one
## horizontal swing with its mirror image (tools/_swingscan.gd, _swingview.gd: the flattest sweep of each kind): a
## one-handed weapon (and a knife) the axe's sweep, right to left, then the same from the left hand; a two-handed one
## the baseball swing, left to right, then the other way; fists a hook from either hand. Looking down at the legs (or
## something crawling) it chops down instead; a spear or pitchfork jabs. [clip, lands (s), wind-up (s), way (deg)]
const SIDE := {"one": ["mx_swing_side", 0.94, 0.5, 180], "two": ["mx_two_power", 0.75, 0.5, 0], "fists": ["mx_hook", 1.02, 0.4, 180]}
const CHOP := {"one": ["mx_swing_down", 0.88, 0.5], "two": ["mx_two_down", 0.7, 0.45]}
const JAB := ["mx2_torch_stab", 0.86, 0.45]
const JABBERS := {"spear": true, "pitchfork": true}
const MIRRORED := ["mx_swing_side", "mx_two_power", "mx_hook"]
var _side := 0                   # 0: the clip as captured; 1: its mirror image (the other hand)
var _mir_next := false           # the swing being got ready is a mirrored one
var _mir_hand := false           # the weapon's in the left hand (a mirrored swing, until it's played out)
var hand_att_l: BoneAttachment3D
var _rig_done: Rig
var readying := false            # (0.2.131's right button aiming: gone in 0.2.141, always false)
var swing_buffer := Vector2.ZERO # where the mouse has put the mark (unit circle, screen: x right, y down)
var aim_deg := -1                # the way this swing goes (-1: not aimed)
var _since_swing := 9.0
## 0.2.132 (the powered-ragdoll spec): a plain click swings the way you last moved the mouse: moved right, the swing
## goes left to right; moved left, right to left; pulled down, it chops down. Barely moved, it comes back the other
## way from the last one. How high you're looking still picks the height
var _nudge := Vector2.ZERO
var _last_side := 180
var swing_deg := -1               # the way the swing in hand is going (degrees, as aim_deg)
var _queued := false             # pressed in the last 0.15 s of a swing: the next one goes as this ends
var _tired := false              # out of puff: the swing goes at 0.65 of its speed and lands half as hard
var _tk := 1.0                   # this swing's speed
var _ring: Control
const KICK_CLIP := ["mx_kick", 1.0, 0.36]             # the boot's furthest out a second in
const FLYKICK_CLIP := ["mx_flying_kick", 0.5, 0.3]
const KICK_LANDS := 0.2                               # seconds after Q that the boot arrives
var _swing_n := 0
var _body_clip := false                               # this swing / kick is a clip on the body (not the old bent limb)
var _kick_hit := {}                                   # the kick on its way: {flying, dir}
var hand_att: BoneAttachment3D

const THROWN := {"brick": {"dmg": 45.0, "loud": 22.0}, "bottle": {"dmg": 12.0, "loud": 40.0, "breaks": true}, "molotov": {"dmg": 10.0, "loud": 30.0, "breaks": true, "fire": true}}

var player: Player
var stamina := 100.0
var hunger := 100.0             # 100 full .. 0 starving
var thirst := 100.0
var skills := {}                # "mechanic": xp
var weapon := "fists"
var swing := -1.0               # seconds into the swing, -1 when not
var _hit_done := false
var cool := 0.0
var rest_t := 0.0               # since the last effort: stamina comes back after a moment
var lock_t := 0.0               # the legs are busy (a slide, a dodge, a climb): no steering
var slide_t := 0.0
var grab_t := 0.0               # a zombie's got hold of you
var kick_t := -1.0
var held: Node3D
var _held_id := ""
var _climb: Array = []          # [from, to, t]
var _need_t := 0.0

func setup(p) -> void:
	player = p
	_make_ring()

	if OS.get_environment("MELEE_TEST") != "":
		get_tree().create_timer(9.0).timeout.connect(_selftest)

func _selftest() -> void:
	var fwd := (Basis(Vector3.UP, player.yaw) * Vector3(0, 0, -1)).normalized()
	var zs := []
	for i in 3:
		var z := NPC.new()
		z.kind = "zombie"
		player.get_parent().add_child(z)
		z.global_position = player.global_position + fwd * (1.3 + i * 0.1) + Vector3(i * 0.5 - 0.5, 0.1, 0)
		zs.append(z)
	await get_tree().create_timer(1.0).timeout
	print("PROBE melee breeds ", zs.map(func(z): return [z.breed, int(z.hp)]))
	player.pitch = 0.0
	_strike(WEAPONS.machete)
	print("PROBE after machete ", zs.map(func(z): return [z.dead, int(z.hp)] if is_instance_valid(z) else "freed"))
	cool = 0.0
	kick()
	print("PROBE after kick ", zs.map(func(z): return [z.dead, int(z.hp), snappedf(z.stagger, 0.1), z.velocity.round()] if is_instance_valid(z) else "freed"))
	print("PROBE down ", zs.map(func(z): return snappedf(z.down_t, 0.1) if is_instance_valid(z) else -1.0))
	await get_tree().create_timer(6.5).timeout
	print("PROBE up again ", zs.map(func(z): return [z.dead, snappedf(z.down_t, 0.1), snappedf(z.rise_t, 0.1), z.global_position.round(), z.state] if is_instance_valid(z) else "freed"))
	_strike(WEAPONS.sledge)
	print("PROBE after sledge ", zs.map(func(z): return [z.dead, int(z.hp)] if is_instance_valid(z) else "freed"))
	player.inv.add(Items.fresh("brick", 2))
	player.inv.add(Items.fresh("molotov", 1))
	cool = 0.0
	throw()
	cool = 0.0
	throw()
	dodge()
	print("PROBE dodge v ", player.velocity.round(), " stamina ", int(stamina), " weapon ", weapon, " food ", int(hunger), " water ", int(thirst))
	await get_tree().create_timer(2.5).timeout
	print("PROBE thrown left ", get_tree().get_nodes_in_group("pickups").size(), " pickups, mantle ", try_mantle())

func speed_mul() -> float:
	var m := 1.0
	if grab_t > 0.0: m *= 0.25
	if hunger <= 0.0 or thirst <= 0.0: m *= 0.8
	return m

func can_sprint() -> bool:
	return stamina > 1.0 and grab_t <= 0.0

## The best thing to hit with that you're carrying
## 0.2.120: a weapon you can put in your hands (a slot): everything in WEAPONS but fists and the hand tools
## Whether _model has a real model for it (not the plain stand-in bar)
static func has_model(id: String) -> bool:
	if PROC.has(id) or MODELS.has(id): return true
	var mp := str(Items.def(id).get("model", ""))
	return mp != "" and ResourceLoader.exists(mp)

## 0.2.135: the stack of the weapon in your hands (its mods are on it), if it's one from a hand slot
func held_stack():
	if hand_tool != "" or slot_weapon == "": return null
	var s = player.inv.equip.get(slot_weapon)
	return s if s != null and str(s.id) == weapon else null

## the weapon in your hands with its mods on (WeaponMods.eff); cached for the frame
var _wd_cache := {}
var _wd_frame := -1
func wdef() -> Dictionary:
	var f := Engine.get_process_frames()
	if f != _wd_frame or not _wd_cache.has(weapon):
		_wd_frame = f
		_wd_cache = {weapon: Tune.apply_weapon(weapon, WeaponMods.eff(weapon, WeaponMods.mods_of(held_stack())))}
	return _wd_cache[weapon]

static func is_weapon(id: String) -> bool:
	return WEAPONS.has(id) and id != "fists" and not WEAPONS[id].get("tool", false)

## What's in your hands: a tool you took in hand, else the melee weapon in the slot you took up (1 / 2), else fists.
## (0.2.120: it used to be the best thing in your pockets; H is fists now)
var slot_weapon := ""            # "primary" / "secondary": the slot whose melee weapon is up; "" = fists
func _pick() -> String:
	if DevRoom.on and dev_weapon != "": return dev_weapon     # 0.2.148: the dev room's pick
	if hand_tool != "":
		if player.inv.count(hand_tool) > 0 and WEAPONS.has(hand_tool): return hand_tool
		hand_tool = ""
	if slot_weapon != "":
		var s = player.inv.equip.get(slot_weapon)
		if s and is_weapon(str(s.id)): return str(s.id)
		slot_weapon = ""
	return "fists"

func tick(dt: float) -> void:
	var creative: bool = Settings.creative()
	cool = maxf(cool - dt, 0.0)
	grab_t = maxf(grab_t - dt, 0.0)
	lock_t = maxf(lock_t - dt, 0.0)
	rest_t += dt
	# needs: a day's food in about forty minutes, water in twenty-five
	if not creative:
		hunger = maxf(hunger - dt * 100.0 / 2400.0, 0.0)
		thirst = maxf(thirst - dt * 100.0 / 1500.0, 0.0)
		_need_t -= dt
		if _need_t <= 0.0:
			_need_t = 4.0
			if hunger <= 0.0 or thirst <= 0.0:
				player.take_damage(2.0, player.global_position)
				player._toast("You're starving" if hunger <= 0.0 else "You need water")
	# stamina
	var sprinting: bool = Input.is_action_pressed("sprint") and player.velocity.length() > 3.1 and player.is_on_floor()     # 0.2.145: sprint 3.6, jog 2.6
	if sprinting and not creative:
		stamina = maxf(stamina - dt * 7.0, 0.0)
		rest_t = 0.0
	elif rest_t > 0.9:
		var rate := 16.0 * (0.45 if (hunger < 20.0 or thirst < 20.0) else 1.0)
		stamina = minf(stamina + dt * rate, 100.0)
	# 0.2.141: the mirrored swings made, and the legs kept walking under a swing (once the body's there)
	if _rig_done != player.rig and player.rig and player.rig.anim:
		_rig_done = player.rig
		for c in MIRRORED: player.rig.ensure_mirror(c)
		player.rig.legs_under = true
	weapon = _pick()
	_show_weapon()
	if InputMap.has_action("melee_debug") and Input.is_action_just_pressed("melee_debug"):
		debug_on = not debug_on
		player._toast("Swing view on: the weapon's path, and what it hit" if debug_on else "Swing view off")
	if debug_on: _debug_draw(dt)
	var free: bool = not player.armed() and player.carried == null and player.vehicle == null and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not BaseBuild.busy
	_since_swing += dt
	_ignite_tick(dt)
	_vm_tick(dt)
	_nudge *= exp(-dt * 6.0)          # (the last sixth of a second or so of mouse movement)
	_ready_tick(free, dt)
	# 0.2.131: pressed in the last 0.15 s of a swing, the next one's queued (earlier than that it's ignored: you can't
	# hurry a swing); out of stamina it still swings, slowly and weakly
	# 0.2.147: a weapon in hand swings the arc (ARC below); fists keep their punches
	if weapon != "fists" and OS.get_environment("OLD_MELEE") == "":
		# (0.2.148: first person is back for it: first-person arms, _vm_tick)
		_arc_tick(dt, free)
	elif free and swing >= 0.0 and Input.is_action_just_pressed("fire") and not readying:
		var wq: Dictionary = wdef()
		if (float(wq.time) - swing) / _tk <= 0.15: _queued = true
	if weapon != "fists" and OS.get_environment("OLD_MELEE") == "":
		pass
	elif free and Input.is_action_just_pressed("fire") and swing < 0.0 and cool <= 0.0 and not charging and not readying and not InteractMenu.blocking():
		var w: Dictionary = wdef()
		if true:
			if w.get("charge", false):
				# 0.2.120: a heavy one winds up while the button's held (up to a second: 1.8 times the blow), and
				# goes when you let go; a quick click is an ordinary swing
				charging = true
				_charge_t = 0.0
				_charge_pose(w)
			else:
				_charge_k = 1.0
				start_swing(w)
	if charging:
		_charge_t += dt
		var w2: Dictionary = wdef()
		if not free or not Input.is_action_pressed("fire") or _charge_t > 2.5:
			charging = false
			_charge_k = 1.0 + clampf((_charge_t - 0.18) / 0.9, 0.0, 1.0) * 0.8
			if free:
				start_swing(w2)
				if _charge_k > 1.2: _spend(float(w2.stam) * (_charge_k - 1.0))
		else:
			# held at the top of the wind-up
			var a := player.rig.anim
			if _charge_hold > 0.0 and a and a.current_animation_position > _charge_hold: a.seek(_charge_hold, true)
		if charging and _charge_t > 0.2:
			player.trauma = maxf(player.trauma, clampf((_charge_t - 0.2) / 0.9, 0.0, 1.0) * 0.22)      # the strain
	if hitstop > 0.0:
		hitstop -= dt
		if hitstop <= 0.0: _unfreeze()
	if swing >= 0.0 and _arc.is_empty():
		var w: Dictionary = wdef()
		if hitstop <= 0.0: swing += dt * _tk
		var k := swing / float(w.time)
		# 0.2.119: the weapon does the hitting: through its hit window the edge's path is tested against the bodies
		# in reach each frame (a swing with no clip on the body, the old bent arm, goes by the crosshair at the blow)
		if not _hit_done:
			if _body_clip and k >= WIN0 and _landed < int(w.wide):
				_sweep_tick(w)
			elif not _body_clip:
				_edge_prev = PackedVector3Array()
			# just past the blow with nothing met: the crosshair decides (the edge carries on for a second one)
			if _landed == 0 and not _aimed and k >= (0.46 if _body_clip else LANDS):
				_aimed = true
				_strike(w)
			if k >= (WIN1 if _body_clip else LANDS):
				_hit_done = true
				if _win_n > 0:
					var was: Array = ARCS.get(_arc_key, [_win_f, _win_y / _win_n])
					ARCS[_arc_key] = [lerpf(float(was[0]), _win_f, 0.5), lerpf(float(was[1]), _win_y / _win_n, 0.5)]
				_finish_swing(w)
		if swing >= float(w.time):
			swing = -1.0
			cool = 0.08
			_since_swing = 0.0
			if _queued and free:
				_queued = false
				cool = 0.0
				_charge_k = 1.0
				start_swing(w)
			_queued = false
	if kick_t >= 0.0:
		kick_t += dt
		if not _kick_hit.is_empty() and kick_t >= KICK_LANDS:
			_kick_land()
		if kick_t > 0.45: kick_t = -1.0
	# the body does it too: a clip when we have one, else the old way (the leg thrown out, the arm bent through)
	var km := 0.0 if _body_clip else 1.0
	player.rig.mods.kick = (sin(clampf(kick_t / 0.45, 0.0, 1.0) * PI) if kick_t >= 0.0 else move_toward(player.rig.mods.kick, 0.0, dt * 6.0)) * km
	player.rig.mods.strike = (clampf(swing / float(wdef().time), 0.0, 1.0) if swing >= 0.0 else 0.0) * km
	_climb_tick(dt)
	# a slide: low and fast, bowling over what's in the way
	if slide_t > 0.0:
		slide_t -= dt
		for n in get_tree().get_nodes_in_group("zombies"):
			if is_instance_valid(n) and not n.dead and n.global_position.distance_to(player.global_position) < 1.2 and n.stagger < 0.5:
				_shove(n, Vector3(player.velocity.x, 0, player.velocity.z).normalized(), 5.0, 1.6, {"l_shin": 14.0})
		if slide_t <= 0.0: player.crouching = false

## 0.2.131: the right button held with a melee weapon out (not a tool with its own menu): the weapon's raised, the mouse
## moves the mark round the ring instead of turning you, and letting go swings the way it points (if it's moved far
## enough: a quarter of the ring)
func _ready_tick(free: bool, _dt: float) -> void:
	readying = false
	if _ring: _ring.visible = false
	if true: return
	var can: bool = free and swing < 0.0 and not charging and grab_t <= 0.0 and not TOOL_MENUS.has(hand_tool) and not InteractMenu.blocking()
	if can and Input.is_action_pressed("aim") and not readying:
		readying = true
		swing_buffer = Vector2.ZERO
		aim_deg = 90
		_charge_pose(wdef())
		aim_deg = -1
	if readying and (not Input.is_action_pressed("aim") or not free):
		readying = false
		_pending = []
		var a := player.rig.anim
		if free and swing_buffer.length() >= 0.25 and swing < 0.0:
			aim_deg = snap_deg(swing_buffer)
			_charge_k = 1.0
			_charge_hold = -1.0
			start_swing(wdef())
		elif a and player.rig.action != "":
			player.rig._action_t = 0.0
	elif readying and _charge_hold > 0.0:
		var a2 := player.rig.anim
		if a2 and a2.current_animation_position > _charge_hold: a2.seek(_charge_hold, true)
	if _ring: _ring.queue_redraw()
	if _ring: _ring.visible = readying

## the mark's way, snapped to the nearest of the 8 (screen: x right, y down; 90 is up)
static func snap_deg(v: Vector2) -> int:
	var a := rad_to_deg(atan2(-v.y, v.x))
	return int(posmod(roundi(a / 45.0) * 45, 360))

## the mouse while you're looking about (player.gd): what a click's swing goes by
func nudge(rel: Vector2) -> void:
	_nudge += rel

## the way a plain click swings, from the last bit of mouse movement
func nudge_deg() -> int:
	if _nudge.length() < 4.0:
		return 0 if _last_side == 180 else 180
	if _nudge.y > absf(_nudge.x) * 1.5: return 270
	return 0 if _nudge.x > 0.0 else 180

## the swing's way as a push in the world: across the camera (left to right is to your right), a chop down and on
func swing_vec() -> Vector3:
	if swing_deg < 0: return Vector3.ZERO
	var cb := player.active_camera().global_transform.basis
	var a := deg_to_rad(float(swing_deg))
	var v := cb.x * cos(a) + Vector3.UP * sin(a)
	return v.normalized()

## the mouse while readying (player.gd sends it here instead of turning)
func ready_mouse(rel: Vector2) -> void:
	swing_buffer = (swing_buffer + rel * 0.006).limit_length(1.0)

func _make_ring() -> void:
	var cl := CanvasLayer.new()
	cl.layer = 5
	add_child(cl)
	_ring = Control.new()
	_ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.visible = false
	cl.add_child(_ring)
	_ring.draw.connect(_draw_ring)

func _draw_ring() -> void:
	var c := _ring.size * 0.5
	var R := 70.0
	_ring.draw_arc(c, R, 0.0, TAU, 64, Color(1, 1, 1, 0.25), 2.0)
	for i in 8:
		var a := deg_to_rad(i * 45.0)
		var d := Vector2(cos(a), -sin(a))
		_ring.draw_line(c + d * (R - 6.0), c + d * (R + 6.0), Color(1, 1, 1, 0.4), 2.0)
	var on := swing_buffer.length() >= 0.25
	if on:
		var a2 := deg_to_rad(float(snap_deg(swing_buffer)))
		var d2 := Vector2(cos(a2), -sin(a2))
		# the swing goes this way: an arrow across the ring
		_ring.draw_line(c - d2 * R * 0.8, c + d2 * R * 0.8, Color(0.95, 0.65, 0.2, 0.9), 4.0)
		_ring.draw_colored_polygon(PackedVector2Array([c + d2 * R, c + d2 * R * 0.7 + Vector2(-d2.y, d2.x) * 12.0, c + d2 * R * 0.7 - Vector2(-d2.y, d2.x) * 12.0]), Color(0.95, 0.65, 0.2, 0.9))
	_ring.draw_circle(c + swing_buffer * R, 5.0, Color(1, 1, 1, 0.9) if on else Color(1, 1, 1, 0.5))

var _ignite_t := 0.0
var _light_at: Array = []
var _click_done := true
var _burn: AudioStreamPlayer3D
func _ignite_tick(dt: float) -> void:
	if _light_at.is_empty() or held == null: return
	if not _click_done:
		_click_done = true
		_snd_mod("lighter_click", held.global_position, -6.0)
	_ignite_t += dt
	if _ignite_t >= float(_light_at[0]):
		_light_at.pop_front()
		var first := _light_at.size() == 1
		for n in held.find_children("*", "Node3D", true, false):
			if not (n.name == "PilotFlame" if first else n.name == "ModFlames"): continue
			for c in n.get_children():
				if c is CPUParticles3D: (c as CPUParticles3D).emitting = true
				if c is FlickerLight: (c as FlickerLight).on = true
		if not first:
			_snd_mod("ignite", held.global_position, -4.0)
			if _burn == null or not is_instance_valid(_burn):
				_burn = AudioStreamPlayer3D.new()
				_burn.stream = load("res://assets/audio/mods/burn_loop.ogg")
				(_burn.stream as AudioStreamOggVorbis).loop = true
				_burn.volume_db = -16.0
				_burn.unit_size = 2.0
				held.add_child(_burn)
				_burn.play()

static var _mod_snd := {}
func _snd_mod(nm: String, pos: Vector3, vol := 0.0) -> void:
	if not _mod_snd.has(nm): _mod_snd[nm] = load("res://assets/audio/mods/%s.ogg" % nm)
	var a := AudioStreamPlayer3D.new()
	a.stream = _mod_snd[nm]
	a.volume_db = vol
	a.unit_size = 4.0
	player.get_tree().current_scene.add_child(a)
	a.global_position = pos
	a.play()
	a.finished.connect(a.queue_free)

func _spend(a: float) -> void:
	if not Settings.creative(): stamina = maxf(stamina - a, 0.0)
	rest_t = 0.0

func _eye() -> Vector3:
	return player.active_camera().global_position if player.first_person else player.head.global_position

func _aim() -> Vector3:
	return -player.active_camera().global_transform.basis.z

## Everything alive in front of you within reach, nearest first
func _targets(reach: float, cone: float) -> Array:
	var out := []
	var eye: Vector3 = player.global_position + Vector3(0, 1.4, 0)
	var dir := _aim()
	var flat := Vector3(dir.x, 0, dir.z).normalized()
	for n in get_tree().get_nodes_in_group("npcs") + get_tree().get_nodes_in_group("animals"):
		if not is_instance_valid(n) or n.dead: continue
		var to: Vector3 = n.global_position - player.global_position
		var d := Vector3(to.x, 0, to.z).length()
		if d > reach + 0.35 or absf(to.y) > 1.8: continue
		if d > 0.4 and flat.dot(Vector3(to.x, 0, to.z).normalized()) < cone: continue
		out.append([d, n])
	out.sort_custom(func(a, b): return a[0] < b[0])
	return out

var charging := false
var _charge_t := 0.0
var _charge_k := 1.0             # this swing's wind-up: 1 .. 1.8 (damage and push)
var _charge_hold := -1.0         # where in the clip the wound-up weapon's held
## Held: the swing's wind-up played slowly and held at the top
func _charge_pose(w: Dictionary) -> void:
	var c: Array = _next_clip()
	if c.is_empty(): return
	_pending = c
	_charge_hold = -1.0
	_mir_hand = str(c[0]).ends_with("_mir")
	if player.rig.has_clip(c[0]):
		var t0: float = float(c[1]) - float(c[2])
		player.rig.act_seg(c[0], t0, float(c[1]) - 0.12, 0.45, 0.1)
		player.rig._action_t = 9.0          # held while the button is
		_charge_hold = float(c[1]) - 0.12

func start_swing(w: Dictionary) -> void:
	# a step in toward who you're swinging at, so the weapon's seen to reach them (0.2.120)
	_lunge(w)
	play_at(self, player.global_position + Vector3(0, 1.3, 0), "whoosh_heavy" if float(w.get("p", float(w.force) * 3.0)) * _charge_k >= 20.0 else "whoosh_light", -6.0)
	swing = 0.0
	_hit_done = false
	_landed = 0
	_aimed = false
	_hit_set.clear()
	_edge_prev = PackedVector3Array()
	debug_edges.clear()
	_win_f = -9.0
	_win_y = 0.0
	_win_n = 0
	# who's under the crosshair (in reach): the body squares up to them. The camera's off your shoulder, so close
	# in the crosshair's line crosses well off the way you face (30 degrees at arm's length)
	_target = null
	var cam := player.active_camera().global_position
	var aim := _aim()
	var bt := 1e9
	for n in get_tree().get_nodes_in_group("npcs"):
		if not is_instance_valid(n) or n.dead or not (n.get("rig") is Rig): continue
		if (n as Node3D).global_position.distance_to(player.global_position) > float(w.reach) + 1.2: continue
		var h: Dictionary = (n.rig as Rig).sweep(cam, cam + aim * (cam.distance_to(player.global_position) + float(w.reach) + 1.2), 0.06)
		if not h.is_empty() and float(h.t) < bt:
			bt = float(h.t)
			_target = n
	face_yaw = player.yaw
	if _target != null:
		var d: Vector3 = (_target as Node3D).global_position - player.global_position
		face_yaw = atan2(-d.x, -d.z)
	player.body_yaw = lerp_angle(player.body_yaw, face_yaw, 0.75)
	# 0.2.131: out of puff: slow and weak
	_tired = not Settings.creative() and not DevRoom.on and stamina < float(w.stam)
	_tk = 0.65 if _tired else 1.0
	_spend(float(w.stam))
	_body_clip = _play_swing(w)
	aim_deg = -1

# ---------------------------------------------------------------- 0.2.147: the arc (the user's melee spec)
## "A physics object swung in a sweeping motion running perfectly horizontal in front of the player, pivoting from
## the player upon a left click, with the speed of the swing naturally dictated by the item size. Looking up and down
## predictably lands it higher or lower on the zombie's body."
## The weapon's head goes round a level circle about you (radius: your arm out to the end of the weapon), at the
## height the crosshair is at that far out: the head of a zombie stood at the end of your weapon if you look at its
## head, its knees if you look at its knees. It comes from one side and goes through to the other (the next one back
## the other way), as fast as its length and weight let it: a knife flicks round in a quarter of a second, a
## sledgehammer takes two thirds. What it meets it meets: each part along the weapon is swept from where it was to
## where it is every physics frame against the bodies (their parts), and against the world (a wall, a car, a post
## stops it with a clang; something loose gets knocked). The push is the weapon's speed there. A heavy blunt one
## carries on through a body (slowed) into the next: a row of them, their legs taken; anything lighter stops in the
## first. The arms hold it by IK, the body turns into the swing, the legs keep walking.
const ARC_A0 := 1.6              # where it starts out to the side (rad from straight ahead, ~90 degrees)
const ARC_A1 := 1.3              # where it's carried through to on the other side (~75 degrees)
const ARC_GRIP_R := 0.42         # the hands out from your middle
var _arc := {}
var _arc_side := 1.0             # +1: from the right across to the left; -1 back
var _arc_queued := false
var _arc_click_t := 0.0          # 0.2.148: a click's kept this long for a swing to start on
var _arc_grips: Array = []       # [right grip, left grip] (Node3Ds on the weapon)
var arc_debug: Array = []        # the head's path this swing [from, to, what] (F9's swing view draws it)

## the weapon's heft: kg, from how hard it pushes (a sledgehammer ~5, a cricket bat ~2, a knife ~0.4)
static func arc_mass(w: Dictionary) -> float:
	return clampf(float(w.get("p", float(w.force) * 3.0)) / 14.0, 0.35, 6.0)

## seconds for the sweep: a turn driven by the arms, so it goes as the weapon's weight out at its length (the
## square root of how hard it is to turn); a wound-up one faster
static func arc_time(w: Dictionary, L: float, charge := 1.0) -> float:
	var R := ARC_GRIP_R + 0.15 + L
	var t := 0.16 + 0.12 * R * sqrt(arc_mass(w) + 1.0)
	return t / (1.0 + (charge - 1.0) * 0.3) / maxf(Tune.f("w_speed"), 0.1)

func _arc_len() -> float:
	return float(LEN.get(weapon, 0.6))

## how high (above your feet) the crosshair is, that far out in front: where the head goes. On a body under the
## crosshair (in reach), the height of the point it's on: you look at its knees, it's the knees
func _arc_height(R: float) -> float:
	var cam := player.active_camera()
	var c := cam.global_position
	var aim := _aim()
	var far := c.distance_to(player.global_position) + R + 0.8
	var bt := 9.0
	var by := -1.0
	for n in get_tree().get_nodes_in_group("npcs"):
		if not is_instance_valid(n) or n.dead or not (n.get("rig") is Rig): continue
		if (n as Node3D).global_position.distance_to(player.global_position) > R + 0.9: continue
		var h: Dictionary = (n.rig as Rig).sweep(c, c + aim * far, 0.02)
		if not h.is_empty() and float(h.t) < bt:
			bt = float(h.t)
			by = (h.point as Vector3).y - player.global_position.y
	if by > -0.5: return clampf(by, 0.12, 2.05)
	var fwd := Vector3(aim.x, 0.0, aim.z)
	var ah := fwd.length()
	if ah < 0.05: return 1.2
	fwd /= ah
	var pf: Vector3 = player.global_position + fwd * R
	var dh := Vector2(pf.x - c.x, pf.z - c.z).length()
	var y := c.y + aim.y / ah * dh - player.global_position.y
	return clampf(y, 0.12, 2.05)

func _arc_begin(w: Dictionary) -> void:
	var L := _arc_len()
	var R := ARC_GRIP_R + 0.15 + L
	_arc = {"w": w, "phase": "wind", "t": 0.0, "L": L, "R": R, "yaw0": player.yaw, "side": _arc_side,
		"th": _arc_side * 0.7, "H": _arc_height(R), "hits": 0, "vk": 1.0, "prev": PackedVector3Array(), "met": false,
		"charge": 1.0, "hold": 0.0, "ts": arc_time(w, L), "spent": false}
	_arc_side = -_arc_side
	swing = 0.0
	_hit_set.clear()
	_landed = 0
	_target = null
	swing_deg = -1
	arc_debug.clear()
	_tired = not Settings.creative() and not DevRoom.on and stamina < float(w.stam)
	_tk = 0.65 if _tired else 1.0
	_arc_hands(true)

## the grips on the weapon: the right hand at its end, the left (two-handed) a hand's width up
func _arc_hands(on: bool) -> void:
	if held == null: return
	if on:
		if _arc_grips.is_empty() or not is_instance_valid(_arc_grips[0]) or _arc_grips[0].get_parent() != held:
			var gr := Node3D.new(); gr.name = "ArcGripR"; held.add_child(gr)
			var gl := Node3D.new(); gl.name = "ArcGripL"; held.add_child(gl)
			_arc_grips = [gr, gl]
		var two: bool = SWING_CLASS.get(weapon, "one") == "two"
		(_arc_grips[0] as Node3D).position = Vector3(0, 0, -0.17) if two else Vector3(0, 0, -0.02)
		(_arc_grips[1] as Node3D).position = Vector3(0, 0, 0.0)
		var b := player.global_transform.basis
		var ik: Dictionary = player.rig.mods.ik
		ik["R"] = {"target": _arc_grips[0], "pole": -b.y + b.x * 0.8, "w": 0.0, "fingers": Vector3(0.0, -1.0, -0.25), "palm": Vector3(-1.0, 0.0, 0.0), "curl": 1.0}
		if two: ik["L"] = {"target": _arc_grips[1], "pole": -b.y - b.x * 0.8, "w": 0.0, "fingers": Vector3(0.0, -1.0, -0.25), "palm": Vector3(1.0, 0.0, 0.0), "curl": 1.0}
		else: player.rig.mods.ik.erase("L")
		if _vm_shown(): ik.clear()          # (first person: the view's arms hold it, _vm_tick)
	else:
		player.rig.mods.ik.erase("R")
		player.rig.mods.ik.erase("L")

## where the grip and the head are for an angle round (from straight ahead, + to your right)
func _arc_points(th: float) -> Array:
	var a: Dictionary = _arc
	var yaw: float = float(a.yaw0) - th
	var d := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var H: float = a.H
	var hg := clampf(H * 0.55 + 0.6, 0.85, 1.45)
	var o: Vector3 = player.global_position
	var g: Vector3 = o + d * ARC_GRIP_R + Vector3(0, hg, 0)
	var h: Vector3 = o + d * float(a.R) + Vector3(0, H, 0)
	return [g, h, d]

## the weapon put where the arc has it: the grip at the hands, the head out on the circle, its flat level, the edge
## leading
func _arc_place(th: float, lead: float) -> void:
	if held == null: return
	if _vm_shown():
		_vm_place(th)
		return
	var pts := _arc_points(th)
	var g: Vector3 = pts[0]
	var h: Vector3 = pts[1]
	var ax := (h - g).normalized()
	var tang := Vector3.UP.cross(pts[2]) * lead
	var z := -ax
	var x := (tang - z * tang.dot(z)).normalized()
	if x.length() < 0.5: x = Vector3.UP.cross(z).normalized()
	var y := z.cross(x)
	if not held.top_level: held.top_level = true
	held.global_transform = Transform3D(Basis(x, y, z), g)

## the weapon's points to sweep: from a third of the way along out to the end
func _arc_edge() -> PackedVector3Array:
	# (0.2.148: from the arc itself, grip to head, not the model in your hand: no model shown, first person, it still
	# hits; it was the model's, and with none the swing swept nothing)
	var out := PackedVector3Array()
	var pts := _arc_points(float(_arc.th))
	var g: Vector3 = pts[0]
	var h: Vector3 = pts[1]
	var L: float = _arc.L
	var ax := (h - g).normalized()
	for f in [0.35, 0.6, 0.85, 1.05]:
		out.append(g + ax * L * f)
	return out

func _arc_tick(dt: float, free: bool) -> void:
	var w: Dictionary = wdef()
	var pressed: bool = free and Input.is_action_just_pressed("fire") and not InteractMenu.blocking()
	# 0.2.148 (the user: it doesn't reliably swing each time you click): a click while a swing's going is kept (it was
	# dropped unless the swing was already on its way back) and the next one goes the moment this one's through;
	# and it swings whether or not there's a model in your hand
	if pressed: _arc_click_t = 0.6
	_arc_click_t = maxf(_arc_click_t - dt, 0.0)
	if _arc.is_empty():
		if (pressed or _arc_click_t > 0.0) and cool <= 0.0:
			_arc_click_t = 0.0
			_arc_begin(w)
		else:
			return
	elif pressed and str(_arc.phase) != "wind":
		_arc_queued = true
	var a: Dictionary = _arc
	if hitstop > 0.0:
		_arc_place(float(a.th), -float(a.side))
		return
	a.t = float(a.t) + dt
	swing = float(a.t)
	var side: float = a.side
	var ik: Dictionary = player.rig.mods.ik
	for k in ik:
		if ik[k].target in _arc_grips: ik[k].w = minf(float(ik[k].w) + dt * 10.0, 1.0)
	var tw: float = float(a.ts) * 0.4 + 0.06
	match str(a.phase):
		"wind":
			# drawn back out to the side (held there while the button is, for a weapon that winds up)
			var k := clampf(float(a.t) / tw, 0.0, 1.0)
			a.th = lerpf(side * 0.7, side * ARC_A0, 1.0 - (1.0 - k) * (1.0 - k))
			a.H = lerpf(float(a.H), _arc_height(float(a.R)), 0.35)
			var winds: bool = w.get("charge", false) and free and Input.is_action_pressed("fire")
			if k >= 1.0 and winds and float(a.hold) < 1.6:
				a.hold = float(a.hold) + dt
				a.charge = 1.0 + clampf((float(a.hold) - 0.15) / 0.9, 0.0, 1.0) * 0.8 * Tune.f("w_charge")
				player.trauma = maxf(player.trauma, clampf((float(a.hold) - 0.2) / 0.9, 0.0, 1.0) * 0.22)
			elif k >= 1.0:
				a.phase = "sweep"
				a.t = 0.0
				a.ts = arc_time(w, float(a.L), float(a.charge)) / _tk
				a.prev = PackedVector3Array()
				_charge_k = float(a.charge)
				_spend(float(w.stam) * (1.0 + (float(a.charge) - 1.0)))
				play_at(self, player.global_position + Vector3(0, 1.3, 0), "whoosh_heavy" if arc_mass(w) * float(a.charge) >= 1.4 else "whoosh_light", -6.0)
		"sweep":
			if float(a.t) <= dt: _arc_lunge(float(a.R))
			# round to the other side: quickest in the middle; it slows for what it's gone through
			var th0 := side * ARC_A0
			var th1 := -side * ARC_A1
			var u := clampf((float(a.th) - th0) / (th1 - th0), 0.0, 1.0)
			var wpk := 1.5 * (ARC_A0 + ARC_A1) / float(a.ts)
			var om: float = wpk * (0.35 + 0.65 * sin(PI * u)) * float(a.vk)
			a.th = float(a.th) - side * om * dt
			a.H = lerpf(float(a.H), _arc_height(float(a.R)), 0.1)
			_arc_place(float(a.th), -side)
			_arc_sweep(w, om * float(a.R))
			if (side > 0.0 and float(a.th) <= th1) or (side < 0.0 and float(a.th) >= th1) or float(a.vk) < 0.08:
				if not bool(a.met): _try_chop(w, Vector3(-sin(float(a.yaw0)), 0, -cos(float(a.yaw0))))
				a.phase = "recover"
				a.t = 0.0
		"recover":
			var tr: float = float(a.ts) * 0.5 + 0.12
			var k2 := clampf(float(a.t) / tr, 0.0, 1.0)
			a.th = lerpf(float(a.th), -side * 0.3, k2 * 0.25)
			_arc_place(float(a.th), -side)
			for k in ik:
				if ik[k].target in _arc_grips: ik[k].w = 1.0 - smoothstep(0.55, 1.0, k2)
			if k2 >= 1.0 or (_arc_queued and k2 >= 0.35):
				_arc_end()
				if _arc_queued:
					_arc_queued = false
					_arc_click_t = 0.0
					cool = 0.0
					_arc_begin(wdef())
				_arc_queued = false
				return
	if not _arc.is_empty():
		_arc_place(float(a.th), -side)
		# the body turns into it (and the eyes stay where they were)
		face_yaw = float(a.yaw0) - float(a.th) * 0.45

## a step in at whoever's in front, so the weapon's head comes through them (not past their nose): to where they're
## a third of a metre inside its circle
func _arc_lunge(R: float) -> void:
	if not player.is_on_floor() or lock_t > 0.0: return
	var aim := _aim()
	var flat := Vector3(aim.x, 0, aim.z).normalized()
	var best = null
	var bd := 1e9
	for n in get_tree().get_nodes_in_group("npcs"):
		if not is_instance_valid(n) or n.dead or not (n.get("rig") is Rig): continue
		var to: Vector3 = (n as Node3D).global_position - player.global_position
		var d := Vector2(to.x, to.z).length()
		if d > R + 0.8 or d < 0.3: continue
		if flat.dot(Vector3(to.x, 0, to.z).normalized()) < 0.6: continue
		if d < bd:
			bd = d
			best = n
	if best == null: return
	var want := R - 0.33
	if bd <= want: return
	var to2: Vector3 = (best as Node3D).global_position - player.global_position
	var f2 := Vector3(to2.x, 0, to2.z).normalized()
	var v := clampf((bd - want) / 0.2, 0.0, 4.5)
	player.velocity = Vector3(f2.x * v, player.velocity.y, f2.z * v)
	lock_t = maxf(lock_t, 0.18)

# ---------------------------------------------------------------- 0.2.148: first person
## (the user: first person back for melee, "first person animations over a true first person for the sake of
## playability"): in first person with a weapon out your body isn't drawn for your eyes (its shadow still is) and a
## pair of arms is, on the camera: your own model again, everything but the arms folded away to nothing (the hips
## shrunk to a point and the shoulders grown back, so only the arms are left, out from under the view), its hands
## held to the weapon by the same IK. The weapon sweeps across the view on the arc's angle, its head crossing the
## middle of the screen just under the crosshair: what you see go through is what the world arc hits (that's still
## swept round you at the crosshair's height, as in shoulder view).
var _vm: Rig = null
const VM_LAYER := 1 << 10                 # the arms: only the first-person camera draws them

func _vm_shown() -> bool:
	return player.first_person and player.vehicle == null and not player.dead and weapon != "fists" and held != null \
		and OS.get_environment("OLD_MELEE") == ""

func _vm_tick(_dt: float) -> void:
	var want := _vm_shown()
	var cam: Camera3D = player.cam_fp
	if cam:
		cam.cull_mask = (cam.cull_mask & ~4) | VM_LAYER if want else (cam.cull_mask | 4) & ~VM_LAYER
	if player.cam_tp: player.cam_tp.cull_mask &= ~VM_LAYER
	if not want:
		if _vm and _vm.visible: _vm.visible = false
		return
	if _vm == null or not is_instance_valid(_vm) or _vm.model_key != player.rig.model_key:
		if _vm and is_instance_valid(_vm): _vm.queue_free()
		_vm = Rig.new()
		_vm.name = "ViewArms"
		cam.add_child(_vm)
		_vm.load_model(player.rig.model_key)
		for mi in _vm.model.find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).layers = VM_LAYER
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if _vm.has_clip("st_idle"): _vm.play("st_idle", 0.0)
	_vm.visible = true
	# the hips (and with them the body, the legs, the head) to a point; the shoulders, and so the arms, back to size
	var sk := _vm.skel
	var hb := _vm.bone("Hips")
	if hb >= 0:
		sk.set_bone_pose_scale(hb, Vector3.ONE * 0.001)
		for bn in ["LeftShoulder", "RightShoulder"]:
			var b := _vm.bone(bn)
			if b >= 0: sk.set_bone_pose_scale(b, Vector3.ONE * 1000.0)
		# the point the arms come from: a hand under the eyes, a little back
		var now: Vector3 = sk.global_transform * sk.get_bone_global_pose(hb).origin
		var want_at: Vector3 = cam.global_transform * Vector3(0, -0.2, 0.06)
		_vm.global_position += want_at - now
	# the hands on the weapon (at rest too)
	if held.get_parent() != cam and _arc.is_empty():
		held.get_parent().remove_child(held)
		cam.add_child(held)
		held.top_level = false
	if _arc.is_empty(): _vm_place(-0.35)
	if _arc_grips.is_empty() or not is_instance_valid(_arc_grips[0]) or _arc_grips[0].get_parent() != held:
		var gr := Node3D.new(); gr.name = "ArcGripR"; held.add_child(gr)
		var gl := Node3D.new(); gl.name = "ArcGripL"; held.add_child(gl)
		_arc_grips = [gr, gl]
	var two: bool = SWING_CLASS.get(weapon, "one") == "two"
	(_arc_grips[0] as Node3D).position = Vector3(0, 0, -0.17) if two else Vector3(0, 0, -0.02)
	(_arc_grips[1] as Node3D).position = Vector3.ZERO
	var b2 := cam.global_transform.basis
	var ik: Dictionary = _vm.mods.ik
	ik["R"] = {"target": _arc_grips[0], "pole": -b2.y + b2.x * 0.6 + b2.z * 0.3, "w": 1.0, "fingers": Vector3(0.0, -1.0, -0.25), "palm": Vector3(-1.0, 0.0, 0.0), "curl": 1.0}
	if two: ik["L"] = {"target": _arc_grips[1], "pole": -b2.y - b2.x * 0.6 + b2.z * 0.3, "w": 1.0, "fingers": Vector3(0.0, -1.0, -0.25), "palm": Vector3(1.0, 0.0, 0.0), "curl": 1.0}
	else: ik.erase("L")

## the weapon in view for an angle round: grip out from a point under the eyes, its head reaching up to cross the
## middle of the screen just under the crosshair
func _vm_place(th: float) -> void:
	var cam: Camera3D = player.cam_fp
	if held.get_parent() != cam:
		held.get_parent().remove_child(held)
		cam.add_child(held)
	held.top_level = false
	var L := _arc_len()
	var d := Vector3(sin(th), 0.0, -cos(th))
	var g := Vector3(0.0, -0.24, 0.02) + d * 0.34
	var ax := (d * L + Vector3.UP * 0.2).normalized()
	var z := -ax
	var lead := -float(_arc.get("side", 1.0)) if not _arc.is_empty() else 1.0
	var tang := Vector3.UP.cross(d) * lead
	var x := (tang - z * tang.dot(z)).normalized()
	if x.length() < 0.5: x = Vector3.UP.cross(z).normalized()
	held.transform = Transform3D(Basis(x, z.cross(x), z), g)

func _arc_end() -> void:
	_arc = {}
	swing = -1.0
	cool = 0.05
	_since_swing = 0.0
	_charge_k = 1.0
	_arc_hands(false)
	if held: held.top_level = false

## the sweep this frame: the weapon's points from where they were to where they are, against the bodies and the world
func _arc_sweep(w: Dictionary, tip_v: float) -> void:
	var a: Dictionary = _arc
	var cur := _arc_edge()
	var prev: PackedVector3Array = a.prev
	a.prev = cur
	if prev.size() != cur.size(): return
	if debug_on or OS.get_environment("MELEE_DEBUG") != "": arc_debug.append([prev[prev.size() - 1], cur[cur.size() - 1], ""])
	var v_peak: float = 1.5 * (ARC_A0 + ARC_A1) / float(a.ts) * float(a.R)
	# bodies first (nearest along the way wins)
	var best := {}
	var best_n = null
	var bi := -1
	for n in get_tree().get_nodes_in_group("npcs"):
		if not is_instance_valid(n) or n.dead or _hit_set.has(n) or not (n.get("rig") is Rig): continue
		if (n as Node3D).global_position.distance_to(player.global_position) > float(a.R) + 1.2: continue
		for i in cur.size():
			var h: Dictionary = (n.rig as Rig).sweep(prev[i], cur[i], PAD)
			if not h.is_empty() and (best.is_empty() or float(h.t) < float(best.t)):
				best = h; best_n = n; bi = i
	# the world: a wall, a car, a post in the way stops it (or knocks something loose)
	var space := player.get_world_3d().direct_space_state
	var ex: Array = [player.get_rid()]
	var wh := {}
	for i in [cur.size() - 1, 1]:
		var q := PhysicsRayQueryParameters3D.create(prev[i], cur[i], 1)
		q.exclude = ex
		q.collide_with_areas = false
		var r := space.intersect_ray(q)
		if not r.is_empty() and not (r.collider is NPC):
			var tt: float = prev[i].distance_to(r.position) / maxf(prev[i].distance_to(cur[i]), 0.0001)
			if wh.is_empty() or tt < float(wh.t): wh = {"t": tt, "pos": r.position, "col": r.collider, "n": r.normal}
	if not best.is_empty() and (wh.is_empty() or float(best.t) <= float(wh.t)):
		var motion: Vector3 = cur[bi] - prev[bi]
		a.met = true
		var vk := clampf(tip_v / maxf(v_peak, 0.1), 0.35, 1.1)
		if OS.get_environment("STAG_DBG") != "": print("ARCHIT tip_v %.2f peak %.2f vk %.2f th %.2f charge %.2f" % [tip_v, v_peak, vk, float(a.th), _charge_k])
		_arc_vk = vk
		_land(w, best_n, str(best.part), best.point, motion)
		_arc_vk = 1.0
		if is_instance_valid(best_n): debug_edges.append([best.point, best.point, "@" + str(best.part)])
		if arc_debug.size() > 0: arc_debug[arc_debug.size() - 1][2] = str(best.part)
		# a heavy blunt one goes on through (slowed: it's given a body its push); anything else stops in it
		var heavy: bool = w.blunt and arc_mass(w) >= 2.5 and Tune.on("w_carry")
		if heavy and _landed < int(w.wide) + 2:
			a.vk = float(a.vk) * 0.62
		else:
			a.vk = 0.0
		return
	if not wh.is_empty():
		a.met = true
		var col = wh.col
		if debug_on: print("ARC world hit: %s at %s" % [str(col), str(wh.pos)])
		var mv: Vector3 = (cur[cur.size() - 1] - prev[prev.size() - 1])
		if col is RigidBody3D:
			# something loose: knocked by it (and the swing carries on, slowed)
			(col as RigidBody3D).apply_impulse(mv.normalized() * arc_mass(w) * tip_v * 0.6, (wh.pos as Vector3) - (col as RigidBody3D).global_position)
			a.vk = float(a.vk) * 0.55
		else:
			a.vk = 0.0
			player.trauma = minf(player.trauma + 0.25, 1.0)
		play_at(self, wh.pos, "blunt_metal" if str(w.get("mat", "metal")) == "metal" else "blunt_wood", -2.0, 0.85)
		var t = player.interact_target
		if t is BuildWindow: (t as BuildWindow).glass_hit(wh.pos, mv.normalized())


func _lunge(w: Dictionary) -> void:
	if not player.is_on_floor() or lock_t > 0.0: return
	var aim := _aim()
	var best = null
	var bd := 1e9
	for n in get_tree().get_nodes_in_group("npcs"):
		if not is_instance_valid(n) or n.dead or not (n.get("rig") is Rig): continue
		var to: Vector3 = (n as Node3D).global_position - player.global_position
		var d := Vector2(to.x, to.z).length()
		if d > float(w.reach) + 0.6 or d < 0.3: continue
		var flat := Vector3(aim.x, 0, aim.z).normalized()
		if flat.dot(Vector3(to.x, 0, to.z).normalized()) < 0.75: continue
		if d < bd:
			bd = d
			best = n
	if best == null: return
	var close := ARC_R + 0.35 if not w.get("stab", false) else ARC_R + 0.7
	if bd <= close: return
	var to2: Vector3 = (best as Node3D).global_position - player.global_position
	var flat2 := Vector3(to2.x, 0, to2.z).normalized()
	var v := clampf((bd - close) / 0.22, 0.0, 4.5)
	player.velocity = Vector3(flat2.x * v, player.velocity.y, flat2.z * v)
	lock_t = maxf(lock_t, 0.16)

## The hit window, as parts of the swing's time. 0.2.131 (the melee spec): three phases, wind-up 30 % (it can't hit,
## and it can't be called off), the strike 20 % (the only time it can hit), the follow-through and recovery 50 %
## (the next swing can be queued in its last 0.15 s). The blow lands in the middle of the strike, at 40 %
const WIN0 := 0.3
const WIN1 := 0.5
const LANDS := 0.4
const PAD := 0.05                # every body part thickened this much for the edge (a near thing still counts)
const ARC_R := 0.85              # how far in front of you a swing's arc passes (the body's clip), if not known yet
## Each weapon's swings: how far in front the edge comes [m] and how high on average (from the feet) through the hit
## window. Measured (tools/_meleetest.gd), and kept up to date by every swing.
static var ARCS := {
	"bat:mx_two_down": [0.71, 1.07],
	"bat:mx_two_power": [0.34, 1.45],
	"crowbar:mx_swing_back": [0.67, 1.20],
	"crowbar:mx_swing_down": [0.82, 1.28],
	"crowbar:mx_swing_side": [0.76, 1.19],
	"fists:mx_cross": [0.72, 1.38],
	"fists:mx_hook": [0.75, 1.31],
	"hatchet:mx_two_down": [0.71, 1.29],
	"hatchet:mx_two_power": [0.33, 1.23],
	"knife:mx_cross": [0.73, 1.38],
	"knife:mx_swing_down": [0.84, 1.18],
	"machete:mx_swing_back": [0.69, 1.24],
	"machete:mx_swing_down": [0.83, 1.07],
	"machete:mx_swing_side": [0.75, 1.18],
	"sledge:mx_two_down": [0.72, 1.06],
	"sledge:mx_two_power": [0.34, 1.44]}
var _arc_key := ""
var _arc_vk := 1.0               # 0.2.147: the arc's speed where it landed, as a share of its fastest (scales the blow)
var _win_f := -9.0
var _win_y := 0.0
var _win_n := 0
var _edge_prev := PackedVector3Array()
var _hit_set := {}               # who this swing has hit already (once each)
var _landed := 0
var _aimed := false
var debug_edges: Array = []      # (F9 test yard) the edge's path this swing and what it hit

## The weapon's edge: points along it from the hand out past the end (a little past: the arm's still coming through).
## Fists: the knuckles of both hands.
func _edge_points() -> PackedVector3Array:
	var out := PackedVector3Array()
	if weapon == "fists" or held == null or hand_att == null or (held.get_parent() != hand_att and held.get_parent() != hand_att_l):
		for bn in ["RightHand", "LeftHand"]:
			out.append(player.rig.bone_pos(bn))
		return out
	var L: float = LEN.get(weapon, 0.5)
	var xf := held.global_transform.orthonormalized()
	for f in [0.3, 0.55, 0.8, 1.0]:
		out.append(xf * Vector3(0, 0, -L * f))
	return out

func _sweep_tick(w: Dictionary) -> void:
	var cur := _edge_points()
	if _edge_prev.size() != cur.size():
		_edge_prev = cur
		return
	if OS.get_environment("MELEE_DEBUG") != "" or debug_on:
		for i in cur.size(): debug_edges.append([_edge_prev[i], cur[i], ""])
	var reach := float(w.reach) + 1.5
	# the swing's arc is the body's (a clip): it comes through about 0.8 m in front of you. The weapon's reach is
	# further (a crowbar 1.9 m: you'd step into it), so the arc is carried out to whoever's in front, up to the
	# weapon's reach: its shape (across, down from above, a jab) is what decides the part it meets
	var bf := -player.global_transform.basis.z
	bf = Vector3(bf.x, 0.0, bf.z).normalized()
	# what this arc's like (learnt from the swings before; the first of each guessed): how far out it comes, how high
	for q in cur:
		var lq: Vector3 = q - player.global_position
		_win_f = maxf(_win_f, lq.dot(bf))
		_win_y += lq.y
		_win_n += 1
	var arc: Array = ARCS.get(_arc_key, [ARC_R, 1.35])
	var cam := player.active_camera().global_position
	var aim := _aim()
	var aim_h := Vector2(aim.x, aim.z).length()
	for n in get_tree().get_nodes_in_group("npcs"):
		if _landed >= int(w.wide): break
		if not is_instance_valid(n) or n.dead or _hit_set.has(n) or not (n.get("rig") is Rig): continue
		var to: Vector3 = (n as Node3D).global_position - player.global_position
		if to.length() > reach: continue
		# carried out to them and up or down to where the crosshair's on them (the part it's on, else the height it's
		# at over them): the swing goes where you're looking, and its shape decides what's either side of that
		var front: float = to.dot(bf) - 0.12
		var look_y := float(arc[1])
		var ah: Dictionary = (n.rig as Rig).sweep(cam, cam + aim * (cam.distance_to(player.global_position) + reach), 0.0)
		if not ah.is_empty():
			look_y = (ah.point as Vector3).y - player.global_position.y
			front = minf(front, ((ah.point as Vector3) - player.global_position).dot(bf))
		elif aim_h > 0.05:
			var dh := Vector2((n as Node3D).global_position.x - cam.x, (n as Node3D).global_position.z - cam.z).length()
			look_y = cam.y + aim.y / aim_h * dh - player.global_position.y
		var off := bf * clampf(front - float(arc[0]), 0.0, maxf(float(w.reach) - float(arc[0]) + 0.15, 0.0))
		off.y = clampf(look_y - float(arc[1]), -1.0, 0.7)
		debug_off = [off, look_y, front, str(ah.get("part", "-"))]
		var best := {}
		var bi := -1
		for i in cur.size():
			var h: Dictionary = (n.rig as Rig).sweep(_edge_prev[i] + off, cur[i] + off, PAD)
			if not h.is_empty() and (best.is_empty() or float(h.t) < float(best.t)):
				best = h
				bi = i
		if best.is_empty(): continue
		# 0.2.122, predictable: the blow lands where you're looking. On a part with the crosshair, that part; else
		# the height you're looking at on them (above the neck the head, down to the hips the body, below that the
		# legs). The swing's own path only decides between parts at that height (an arm in the way of a body blow)
		var part := str(best.part)
		var want := ""
		if not ah.is_empty(): want = str(ah.part)
		else:
			var r: Rig = n.rig
			var ly := player.global_position.y + look_y
			want = "head" if ly > r.bone_pos("Neck").y else ("chest" if ly > r.bone_pos("Hips").y else "leg")
		if not ah.is_empty(): part = want
		elif BAND.get(part, "m") != BAND.get(want if want != "leg" else "l_thigh", "m"):
			if want == "leg":
				var r2: Rig = n.rig
				var lt := r2.bone_pos("LeftUpLeg").distance_to(best.point) < r2.bone_pos("RightUpLeg").distance_to(best.point)
				var low := player.global_position.y + look_y < r2.bone_pos("LeftLeg").y
				want = ("l_" if lt else "r_") + ("shin" if low else "thigh")
			part = want
		if debug_edges.size() > 0: debug_edges[debug_edges.size() - cur.size() + bi][2] = part
		_land(w, n, part, best.point, cur[bi] - _edge_prev[bi])
	_edge_prev = cur

## A blow lands on a part: the damage there, shoved the way the weapon was going (and a little the way you face)
func _land(w: Dictionary, n, part: String, pt: Vector3, motion: Vector3) -> void:
	_hit_set[n] = true
	_landed += 1
	last_part = part
	if debug_on:
		player._toast("Hit: %s%s" % [PART_NAMES.get(part, part), "" if _aimed else ""])
		debug_edges.append([pt, pt, "@" + part])
	var dmg := dmg_of(float(w.dmg)) * Tune.f("w_dmg") * randf_range(0.9, 1.15) * (0.5 if _tired else 1.0) * _charge_k * lerpf(0.6, 1.0, clampf(_arc_vk, 0.0, 1.0))
	var parts := {}
	if w.blunt:
		# a blunt thing breaks rather than cuts: spread it so limbs stay on (0.2.141: the sledge too; a wound-up blow
		# to the head still finishes one)
		parts[part] = dmg * (0.75 if part != "head" else 1.3)
		parts["chest" if part != "chest" else "pelvis"] = dmg * 0.25
	else:
		parts[part] = dmg * (1.6 if part == "head" else 1.0)
	var aim := _aim()
	var fwd := Vector3(aim.x, 0.0, aim.z).normalized()
	var mv := Vector3(motion.x, 0.0, motion.z)
	var push := (mv.normalized() * 0.6 + fwd * 0.4).normalized() if mv.length() > 0.001 else fwd
	# 0.2.132: a swing with a known way pushes that way (and on, away from you): the force vector the body takes
	var sv := swing_vec()
	if sv != Vector3.ZERO: push = (sv * 0.55 + fwd * 0.3 + (mv.normalized() if mv.length() > 0.001 else fwd) * 0.15).normalized()
	_impact(w, pt, push, n)
	if w.blunt: n.set("hit_kind", "spiked" if w.get("spikes", false) else "blunt")
	n.set("melee_hit", true)
	n.take_hit(parts, push, pt, float(w.force) * (0.5 if _tired else 1.0), player, float(w.get("p", float(w.force) * 3.0)) * MELEE_K * Tune.f("w_push") * _charge_k * (0.5 if _tired else 1.0) * _arc_vk)
	# 0.2.130: the made ones' extras: electric locks them up where they stand; burning sets them alight
	if w.has("shock") and is_instance_valid(n) and not n.get("dead"):
		# 0.2.137: it locks up and shakes (its powered body), then goes over (NPC.electrocute)
		if n.has_method("electrocute"): n.electrocute(float(w.shock))
		else: n.stagger = maxf(float(n.stagger), float(w.shock))
		_spark(pt)
	if w.has("burn") and is_instance_valid(n) and randf() < float(w.burn):
		Fire.light(n.get_parent(), n.global_position, player)
	# 0.2.135: barbed wire tears: it bleeds; the battery / the rag runs down a hit at a time
	if w.has("bleed") and is_instance_valid(n) and not n.get("dead") and n.has_method("bleed_for"):
		n.bleed_for(float(w.bleed), 5.0)
	var hs = held_stack()
	if hs != null and (w.has("shock") or w.has("burn")) and WeaponMods.mods_of(hs).has("elem"):
		if WeaponMods.use_charge(hs):
			player._toast("The battery's flat: a new one at the weapon bench" if WeaponMods.mods_of(hs).elem == "shock" else "Out of fuel: refill it at the weapon bench")
		_wd_frame = -1

## 0.2.141 (the user: "melee weapons are too powerful, I instantly kill a zombie with a sledge hammer"): what a
## weapon's listed damage comes to: the first 20 as it is, past that a bit over half (a sledgehammer's 130 lands as
## 80, a machete's 72 as 49, a knife's 34 as 28). With NPC's melee head rule (125 to finish a zombie in one blow) a
## plain swing to the head never does; a wound-up sledge, axe or pick does
static func dmg_of(d: float) -> float:
	return d if d <= 20.0 else 20.0 + (d - 20.0) * 0.55

## a blue crack of sparks and light where the shock weapon lands
func _spark(pt: Vector3) -> void:
	var l := OmniLight3D.new()
	l.light_color = Color(0.55, 0.75, 1.0)
	l.light_energy = 4.0
	l.omni_range = 4.0
	get_tree().current_scene.add_child(l)
	l.global_position = pt
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 24
	p.lifetime = 0.25
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 5.0
	p.scale_amount_min = 0.02
	p.scale_amount_max = 0.04
	var q := SphereMesh.new()
	q.radius = 0.5; q.height = 1.0; q.radial_segments = 4; q.rings = 2
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.7, 0.85, 1.0)
	m.emission_enabled = true
	m.emission = Color(0.6, 0.8, 1.0)
	m.emission_energy_multiplier = 4.0
	q.material = m
	p.mesh = q
	l.add_child(p)
	p.emitting = true
	var tw := l.create_tween()
	tw.tween_property(l, "light_energy", 0.0, 0.3)
	tw.tween_callback(l.queue_free)

## Sound, the camera, the noise it makes (each blow that lands), and the hit-stop: you and what you hit stop dead
## for a few hundredths of a second (longer the heavier the weapon: 0.04 s a punch, 0.14 s the sledge) while the
## camera kicks the way the blow went. Only the two of you stop, never the whole game.
var hitstop := 0.0
var _frozen: Array = []
## F6, the swing view (for testing the fighting): each swing's edge drawn where it went (yellow) and the blow (red),
## and the part it hit named
var _dbg_mesh: MeshInstance3D
var _dbg_t := 0.0
## which height each part's at, for aiming (h head, m body and arms, l legs)
const BAND := {"head": "h", "chest": "m", "pelvis": "m", "l_upperarm": "m", "r_upperarm": "m", "l_forearm": "m", "r_forearm": "m",
	"l_thigh": "l", "r_thigh": "l", "l_shin": "l", "r_shin": "l"}
const PART_NAMES := {"head": "head", "chest": "chest", "pelvis": "hips", "l_upperarm": "left upper arm",
	"r_upperarm": "right upper arm", "l_forearm": "left forearm", "r_forearm": "right forearm", "l_thigh": "left thigh",
	"r_thigh": "right thigh", "l_shin": "left shin", "r_shin": "right shin"}
func _debug_draw(dt: float) -> void:
	if _dbg_mesh == null or not is_instance_valid(_dbg_mesh):
		_dbg_mesh = MeshInstance3D.new()
		_dbg_mesh.top_level = true
		_dbg_mesh.mesh = ImmediateMesh.new()
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.no_depth_test = true
		_dbg_mesh.material_override = m
		_dbg_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		get_tree().current_scene.add_child(_dbg_mesh)
	_dbg_t = 2.5 if swing >= 0.0 else _dbg_t - dt
	var im := _dbg_mesh.mesh as ImmediateMesh
	im.clear_surfaces()
	if _dbg_t <= 0.0 or debug_edges.is_empty(): return
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	for e in debug_edges:
		var a: Vector3 = e[0]
		var b: Vector3 = e[1]
		if str(e[2]).begins_with("@"):
			im.surface_set_color(Color(1, 0.1, 0.1))
			for ax in [Vector3(0.08, 0, 0), Vector3(0, 0.08, 0), Vector3(0, 0, 0.08)]:
				im.surface_add_vertex(a - ax)
				im.surface_add_vertex(a + ax)
		else:
			im.surface_set_color(Color(1, 0.85, 0.1) if str(e[2]) == "" else Color(1, 0.3, 0.1))
			im.surface_add_vertex(a)
			im.surface_add_vertex(b)
	im.surface_end()

func _impact(w: Dictionary, _pt: Vector3, dir: Vector3, n = null) -> void:
	play_at(self, _pt, hit_sound(weapon), 0.0, 1.0)
	var p := float(w.get("p", float(w.force) * 3.0))
	player.recoil += 0.008 + p * 0.0003
	player.trauma = minf(player.trauma + 0.18 + p * 0.006, 1.0)
	var side: Vector3 = player.global_transform.basis.x
	player.kick_yaw += clampf(-dir.dot(side), -1.0, 1.0) * (0.01 + p * 0.0003)
	Hearing.emit(get_tree(), player.global_position, 9.0, "fight", player)
	if OS.get_environment("NO_HITSTOP") == "":
		# 0.2.131: the spec's: 0.035 s an edge, 0.065 s a blunt thing (a wound-up blow a little longer)
		var hs := (0.065 if w.blunt else 0.035) * (1.0 + (_charge_k - 1.0) * 0.6)
		if hitstop <= 0.0:
			_freeze(player.rig)
			if n != null and n.get("rig") is Rig: _freeze(n.rig)
		hitstop = maxf(hitstop, hs)

func _freeze(r: Rig) -> void:
	if r == null or r.frozen: return
	r.frozen = true
	_frozen.append(r)

func _unfreeze() -> void:
	for r in _frozen:
		if is_instance_valid(r):
			var owner_npc = r.get_parent()
			# (a body that went down in the meantime stays as it is: its ragdoll froze it)
			if not (owner_npc is NPC and (owner_npc.dead or owner_npc.down_t > 0.0)): r.frozen = false
	_frozen.clear()

func _finish_swing(_w: Dictionary) -> void:
	pass

var debug_on := false
var _target = null               # who the swing's at (under the crosshair when it started)
var face_yaw := 0.0              # which way the body turns for this swing
var debug_off: Array = []
var last_part := ""

## Nothing met the edge (or there's no clip on the body): the blow goes where the crosshair is. The line from your
## eye through the crosshair against the bodies in reach: the first part it meets is what's hit (it used to be
## whatever height you were looking at, so a glance up took heads). Animals: the nearest in front, as before.
func _strike(w: Dictionary) -> void:
	var dir := _aim()
	var eye: Vector3 = player.active_camera().global_position          # the crosshair's own line (from the camera)
	var reach := float(w.reach) + 0.6 + eye.distance_to(player.global_position + Vector3(0, 1.5, 0))
	var hit := 0
	var best_n = null
	var best := {}
	for n in get_tree().get_nodes_in_group("npcs"):
		if not is_instance_valid(n) or n.dead or _hit_set.has(n) or not (n.get("rig") is Rig): continue
		if (n as Node3D).global_position.distance_to(player.global_position) > float(w.reach) + 0.9: continue
		var h: Dictionary = (n.rig as Rig).sweep(eye, eye + dir * reach, PAD)
		if not h.is_empty() and (best.is_empty() or float(h.t) < float(best.t)):
			best = h
			best_n = n
	if best_n != null:
		_land(w, best_n, str(best.part), best.point, dir)
		hit += 1
	if hit == 0:
		for e in _targets(float(w.reach), 0.55):
			var n = e[1]
			if n.is_in_group("npcs"): continue
			var pt: Vector3 = n.global_position + Vector3(0, 0.6, 0)
			n.take_hit({"chest": float(w.dmg)}, Vector3(dir.x, 0, dir.z).normalized(), pt, float(w.force), player, float(w.get("p", float(w.force) * 3.0)) * MELEE_K)
			_impact(w, pt, dir)
			hit += 1
			break
	if hit == 0:
		# glass in the way goes
		var t = player.interact_target
		if t is BuildWindow: (t as BuildWindow).glass_hit(t.global_position, dir)
		_try_chop(w, dir)

## A swing at a tree trunk: wood with an axe (or a machete, slower)
func _try_chop(w: Dictionary, dir: Vector3) -> void:
	var cam: Camera3D = player.active_camera()
	var from: Vector3 = cam.global_position if cam else player.global_position + Vector3(0, 1.5, 0)
	var d: Vector3 = -cam.global_transform.basis.z if cam else dir
	var reach := float(w.reach) + (0.6 if player.first_person else 3.2)
	var h := player.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + d * reach, 1, [player.get_rid()]))
	if h.is_empty() or not (h.collider is StaticBody3D) or not (h.collider as Node).has_meta("trees"): return
	if (h.position as Vector3).distance_to(player.global_position + Vector3(0, 1.0, 0)) > float(w.reach) + 1.2: return
	var body: StaticBody3D = h.collider
	var cs := body.shape_owner_get_owner(body.shape_find_owner(int(h.shape))) as CollisionShape3D
	var veg = get_tree().current_scene.get("veg")
	if cs == null or veg == null: return
	_sfx("hit_blunt", 0.55 + randf() * 0.1)
	Hearing.emit(get_tree(), player.global_position, 18.0, "chopping", player)
	var r: String = veg.chop(cs, weapon, player)
	if r == "felled":
		var left: int = player.inv.add(Items.fresh("wood", randi_range(3, 5)))
		player.inv.add(Items.fresh("stick", randi_range(1, 3)))
		player._toast("Timber! Firewood and sticks" + (" (no room for all of it)" if left > 0 else ""))
	elif r != "":
		player._toast(r)

## Q: a boot in the chest. Off a sprint and off the ground it's a flying kick.
func kick() -> void:
	if kick_t >= 0.0 or cool > 0.0 or player.vehicle or player.dead: return
	if stamina < 6.0 and not Settings.creative(): return
	var flying: bool = not player.is_on_floor() and Vector3(player.velocity.x, 0, player.velocity.z).length() > 4.0
	kick_t = 0.0
	cool = 0.35
	_spend(22.0 if flying else 12.0)
	grab_t = 0.0
	_sfx("whoosh", 0.7)
	var kc: Array = FLYKICK_CLIP if flying else KICK_CLIP
	_body_clip = player.rig.has_clip(kc[0])
	if _body_clip:
		var sp: float = float(kc[2]) / KICK_LANDS
		player.rig.act_seg(kc[0], float(kc[1]) - float(kc[2]), float(kc[1]) + 0.45, sp, 0.08)
	_kick_hit = {"flying": flying, "dir": Vector3(_aim().x, 0, _aim().z).normalized()}

## The boot arrives (a moment after Q, when the leg's out)
func _kick_land() -> void:
	var flying: bool = _kick_hit.flying
	var dir: Vector3 = _kick_hit.dir
	_kick_hit = {}
	var n_hit := 0
	for e in _targets(2.4 if flying else 1.9, 0.5):
		var n = e[1]
		# a standing kick is a shove: back a step or two and off balance, now and then off its feet; the flying
		# kick is the one that puts them down (2026-11-14: the old kick sent everything flying)
		var down := flying or randf() < 0.25
		_shove(n, dir, 7.5 if flying else 3.0, 1.8 if flying else 0.8, {"chest": 22.0 if flying else 10.0}, down)
		n_hit += 1
		if n_hit >= (3 if flying else 2): break
	if n_hit > 0:
		_sfx("hit_blunt", 0.8)
		if flying:
			player.velocity = -dir * 2.5 + Vector3(0, 2.0, 0)

## Start the body's clip for this weapon's swing. False if there's none (then the old bent arm does it).
## Where you're looking: h at a head, m at a body, l at the legs (by the camera's pitch)
func aim_band() -> String:
	var p := asin(clampf(_aim().y, -1.0, 1.0))
	return "h" if p > -0.12 else ("m" if p > -0.45 else "l")

func _swing_opts() -> Array:
	var opts: Array = SWINGS.get(SWING_CLASS.get(weapon, "one"), [])
	var b := aim_band()
	var fit := []
	for c in opts:
		if player.rig.has_clip(c[0]) and (str(c[3]) == b or (b == "h" and str(c[3]) == "d")): fit.append(c)
	if fit.is_empty():
		for c in opts:
			if player.rig.has_clip(c[0]): fit.append(c)
	return fit

## 0.2.131: the clip for this swing: the way it was aimed; else low if you're looking at their legs (or at one
## crawling); else the next in the combo (right to left, left to right, overhead)
func _next_clip() -> Array:
	var cls: String = SWING_CLASS.get(weapon, "one")
	if cls == "knife": cls = "fists" if weapon == "fists" else "one"
	_mir_next = false
	if JABBERS.has(weapon) and player.rig.has_clip(JAB[0]):
		swing_deg = -1
		return [JAB[0], JAB[1], JAB[2], "m"]
	if CHOP.has(cls) and _chop_wanted() and player.rig.has_clip(CHOP[cls][0]):
		swing_deg = 270
		return [CHOP[cls][0], CHOP[cls][1], CHOP[cls][2], "l"]
	if SIDE.has(cls):
		var b: Array = SIDE[cls]
		var nm: String = b[0]
		if _side == 1:
			player.rig.ensure_mirror(nm)
			if player.rig.has_clip(nm + "_mir"):
				nm += "_mir"
				_mir_next = true
		if player.rig.has_clip(nm):
			swing_deg = (180 - int(b[3])) if _mir_next else int(b[3])
			return [nm, b[1], b[2], "m"]
	return _next_clip_old()

## 0.2.141: a chop down instead of the swing across: the one in front of you is down or crawling, or there's no one
## standing in front and you're looking well down (at something on the ground)
func _chop_wanted() -> bool:
	var aim := _aim()
	var fl := Vector2(aim.x, aim.z).normalized()
	var reach := float(wdef().reach) + 0.8
	var best = null
	var bd := 1e9
	for n in get_tree().get_nodes_in_group("npcs"):
		if not is_instance_valid(n) or n.dead: continue
		var to: Vector3 = (n as Node3D).global_position - player.global_position
		var d := Vector2(to.x, to.z).length()
		if d > reach or d < 0.05 or fl.dot(Vector2(to.x, to.z) / d) < 0.6: continue
		if d < bd:
			bd = d
			best = n
	if best != null:
		return bool(best.get("crawler")) or float(best.get("down_t")) > 0.0
	return asin(clampf(aim.y, -1.0, 1.0)) < -0.75

func _next_clip_old() -> Array:
	var opts: Array = _swing_opts()
	if opts.is_empty(): return []
	var cls: String = SWING_CLASS.get(weapon, "one")
	var all: Array = SWINGS.get(cls, [])
	var deg := aim_deg
	if deg < 0:
		deg = nudge_deg()
		if aim_band() == "l":
			swing_deg = deg
			return opts[_swing_n % opts.size()]
	swing_deg = deg
	var want: String = (DIR_CLIPS.get(cls, DIR_CLIPS.one) as Dictionary).get(deg, "")
	for c in all:
		if c[0] == want and player.rig.has_clip(c[0]): return c
	return opts[_swing_n % opts.size()]

var _pending: Array = []
func _play_swing(w: Dictionary) -> bool:
	var c: Array = _pending if not _pending.is_empty() else _next_clip()
	_pending = []
	if c.is_empty(): return false
	_swing_n += 1
	# 0.2.141: the next one comes from the other side (a chop or a jab doesn't change sides)
	_mir_hand = str(c[0]).ends_with("_mir")
	if str(c[3]) == "m" and not JABBERS.has(weapon): _side = 1 - _side
	if swing_deg == 0 or swing_deg == 180: _last_side = swing_deg
	_arc_key = weapon + ":" + str(c[0])
	if not player.rig.has_clip(c[0]): return false
	var lands: float = float(w.time) * LANDS / _tk
	if _charge_k > 1.05 and _charge_hold > 0.0:
		# let go after a wind-up: it's already up there, so the swing starts most of the way in and comes down fast
		swing = float(w.time) * 0.3
		var sp2: float = (float(c[1]) - _charge_hold) / maxf(float(w.time) * 0.08, 0.04)
		player.rig.act_seg(c[0], _charge_hold, float(c[1]) + 0.5, sp2, 0.04)
		_charge_hold = -1.0
		return true
	_charge_hold = -1.0
	var sp: float = float(c[2]) / maxf(lands, 0.05)          # (slower when tired: lands is stretched by 1/_tk)
	player.rig.act_seg(c[0], float(c[1]) - float(c[2]), float(c[1]) + 0.5, sp, 0.07)
	return true

## Where a held weapon sits in the right hand, in the hand bone's own space. In the skeleton's rest pose (a T, facing
## +Z, the right arm out along -X, palm down) a gripped handle runs fore and aft with the business end forward.
static func grip_xf(rig: Rig) -> Transform3D:
	var sk := rig.skel
	var rest: Transform3D = sk.get_bone_global_rest(rig.bone("RightHand"))
	var k: float = 1.0 / maxf(sk.global_transform.basis.get_scale().x, 0.001)
	var t := Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * k), rest.origin + Vector3(-0.085, -0.03, 0.02) * k)
	return rest.affine_inverse() * t

## 0.2.141: the grip mirrored into the left hand (for the mirrored swings)
static func grip_xf_l(rig: Rig) -> Transform3D:
	var sk := rig.skel
	var rr: Transform3D = sk.get_bone_global_rest(rig.bone("RightHand"))
	var lr: Transform3D = sk.get_bone_global_rest(rig.bone("LeftHand"))
	var cx: float = sk.get_bone_global_rest(rig.bone("Hips")).origin.x
	return lr.affine_inverse() * ClipMirror.mirror_xf(rr * grip_xf(rig), cx)

func _shove(n, dir: Vector3, speed: float, stun: float, parts: Dictionary, down := true) -> void:
	n.take_hit(parts, dir, n.global_position + Vector3(0, 1.1, 0), 4.0, player)
	if is_instance_valid(n) and not n.dead:
		# off its feet: it goes down in a heap and has to get up again (a brute only staggers unless it's a flying kick)
		if down and n.has_method("knock_down") and (n.breed != "brute" or speed > 7.0):
			n.knock_down(dir * speed + Vector3(0, 1.6, 0), stun + 1.0)
		else:
			n.stagger = maxf(n.stagger, stun)
			n.velocity = dir * speed + Vector3(0, 1.0, 0)
			n.set("knock_t", stun * 0.6)
			# booted back but still on its feet: it stumbles (when we kicked it from the front)
			if n.kind == "zombie" and n.rig.has_clip("mx_z_stumble") and n.face_dir.dot(dir) < 0.2:
				n.rig.act_seg("mx_z_stumble", 0.25, 1.9, 1.5, 0.08)

## Alt: a quick hop the way you're moving (back if you're standing still)
func dodge() -> void:
	if lock_t > 0.0 or not player.is_on_floor() or player.vehicle: return
	if stamina < 14.0 and not Settings.creative(): return
	_spend(14.0)
	var inp := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if inp.length() < 0.2: inp = Vector2(0, 1)
	var dir := (Basis(Vector3.UP, player.yaw) * Vector3(inp.x, 0, inp.y)).normalized()
	player.velocity = dir * 8.5 + Vector3(0, 1.6, 0)
	lock_t = 0.32
	grab_t = 0.0

## Crouch at a sprint: slide
func try_slide() -> bool:
	if slide_t > 0.0 or not player.is_on_floor() or not Input.is_action_pressed("sprint"): return false
	var hv := Vector3(player.velocity.x, 0, player.velocity.z)
	if hv.length() < 3.6 or (stamina < 10.0 and not Settings.creative()): return false     # (0.2.147: the sprint is 4.4)
	_spend(10.0)
	player.velocity = hv.normalized() * 7.0
	player.crouching = true
	slide_t = 0.75
	lock_t = 0.75
	return true

## Jump at a wall with a top you can reach: up you go. true if it's taken the jump.
func try_mantle() -> bool:
	if not _climb.is_empty() or player.vehicle: return false
	var sp := player.get_world_3d().direct_space_state
	var fwd := (Basis(Vector3.UP, player.yaw) * Vector3(0, 0, -1)).normalized()
	var base: Vector3 = player.global_position
	var wall := sp.intersect_ray(PhysicsRayQueryParameters3D.create(base + Vector3(0, 0.9, 0), base + Vector3(0, 0.9, 0) + fwd * 0.9, 1, [player.get_rid()]))
	if wall.is_empty(): return false
	var top_from: Vector3 = base + fwd * 0.95 + Vector3(0, 2.75, 0)
	var top := sp.intersect_ray(PhysicsRayQueryParameters3D.create(top_from, top_from - Vector3(0, 2.2, 0), 1, [player.get_rid()]))
	if top.is_empty(): return false
	var rise: float = top.position.y - base.y
	if rise < 0.75 or rise > 2.45 or (top.normal as Vector3).y < 0.7: return false
	# room to stand up there?
	var head := sp.intersect_ray(PhysicsRayQueryParameters3D.create(top.position + Vector3(0, 0.1, 0), top.position + Vector3(0, 1.7, 0), 1, [player.get_rid()]))
	if not head.is_empty(): return false
	if stamina < 8.0 and not Settings.creative(): return false
	_spend(8.0 + rise * 4.0)
	_climb = [base, top.position + Vector3(0, 0.05, 0), 0.0, 0.3 + rise * 0.18]
	lock_t = float(_climb[3]) + 0.05
	return true

func _climb_tick(dt: float) -> void:
	if _climb.is_empty(): return
	_climb[2] = float(_climb[2]) + dt
	var k := clampf(float(_climb[2]) / float(_climb[3]), 0.0, 1.0)
	var a: Vector3 = _climb[0]
	var b: Vector3 = _climb[1]
	# up first, then over
	var up := clampf(k / 0.65, 0.0, 1.0)
	var over := clampf((k - 0.45) / 0.55, 0.0, 1.0)
	player.global_position = Vector3(lerpf(a.x, b.x, over), lerpf(a.y, b.y, up), lerpf(a.z, b.z, over))
	player.velocity = Vector3.ZERO
	if k >= 1.0: _climb.clear()

func climbing() -> bool:
	return not _climb.is_empty()

## X: throw something. A brick, a bottle, a petrol bomb; failing those, the weapon in your hand.
func throw() -> void:
	if cool > 0.0 or player.vehicle or player.dead: return
	var id := ""
	for t in ["molotov", "brick", "bottle"]:
		if player.inv.count(t) > 0:
			id = t
			break
	if id == "" and weapon != "fists": id = weapon
	if id == "":
		player._toast("Nothing to throw")
		return
	if player.inv.take(id, 1) < 1 and not Settings.creative(): return
	cool = 0.5
	_spend(6.0)
	_sfx("whoosh", 1.1)
	var dir := _aim()
	var from: Vector3 = player.head.global_position + dir * 0.6
	var rb: RigidBody3D = WorldItem.spawn(player.get_parent(), [Items.fresh(id, 1)], from, dir * 17.0 + Vector3(0, 2.5, 0) + player.velocity * 0.5)
	if rb == null: return
	rb.angular_velocity = Vector3(randf_range(-8, 8), randf_range(-4, 4), randf_range(-8, 8))
	var th := Thrown.new()
	rb.add_child(th)
	var spec: Dictionary = THROWN.get(id, {"dmg": float(WEAPONS.get(id, {"dmg": 20.0}).dmg) * 1.3, "loud": 14.0, "blade": WEAPONS.has(id) and not WEAPONS[id].blunt})
	th.arm(rb, player, spec)

## A zombie's got you: you can barely move until you kick it off
func grabbed(by) -> void:
	if lock_t > 0.0: return
	grab_t = 1.6
	player._toast("It's got hold of you: Q to kick it off")

# ------------------------------------------------------------------------------------------------ what's in the hand
const MODELS := {"machete": "res://assets/ph/weapons/machete/machete.gltf", "crowbar": "res://assets/ph/weapons/crowbar_01/crowbar_01.gltf",
	"sledge": "res://assets/ph/weapons/sledgehammer_01/sledgehammer_01.gltf", "hatchet": "res://assets/ph/weapons/wooden_axe/wooden_axe.gltf",
	"pipe_wrench": "res://assets/ph/tools/pipe_wrench/pipe_wrench.gltf",
	# 0.2.120: Sketchfab, CC-BY (assets/sf/melee/CREDITS.txt). "#Name": just that part of the file
	"shovel": "res://assets/sf/melee/shovel.glb", "golf_club": "res://assets/sf/melee/golf.glb", "pipe": "res://assets/sf/melee/leadpipe.glb",
	"pitchfork": "res://assets/sf/melee/farmtools.glb#Object_8",
	"post_axe": "res://assets/sf/melee/post_axe.glb", "fire_axe": "res://assets/sf/melee/fire_axe.glb",
	"wrench_knife": "res://assets/sf/melee/wrench_knives.glb#defaultMaterial", "scrap_knife": "res://assets/sf/melee/scrap_knife.glb",
	"kukri": "res://assets/sf/melee/kukri.glb#defaultMaterial", "frying_pan": "res://assets/sf/melee/frying_pan.glb",
	"knuckles": "res://assets/sf/melee/knuckles.glb#Brass_Knuckles_Brass_Knuckle_0",
	# 0.2.130: Sketchfab, CC-BY (assets/sf/melee2/CREDITS.txt); the knife and the tyre iron get proper ones too
	"baseball_bat": "res://assets/sf/melee2/baseball_bat.glb", "nail_baseball": "res://assets/sf/melee2/nail_baseball.glb",
	"shock_bat": "res://assets/sf/melee2/shock_bat.glb", "baton": "res://assets/sf/melee2/baton.glb", "shock_baton": "res://assets/sf/melee2/baton.glb",
	"cleaver": "res://assets/sf/melee2/cleaver.glb", "sickle": "res://assets/sf/melee2/sickle.glb", "pickaxe": "res://assets/sf/melee2/pickaxe.glb",
	"katana": "res://assets/sf/melee2/katana.glb", "tomahawk": "res://assets/sf/melee2/tomahawk.glb", "rebar_machete": "res://assets/sf/melee2/rebar_machete.glb",
	"fire_machete": "res://assets/ph/weapons/machete/machete.gltf",
	"knife": "res://assets/sf/melee2/knife.glb", "tyre_iron": "res://assets/sf/melee2/tyre_iron.glb"}
## which end's the business end, when the file has it the other way round (flipped end for end)
## (0.2.135: checked with tools/_melee_thumbs.gd and a red ball at the hand: the baseball bat, the shock bat, the
## frying pan, the fire axe, the cleaver, the pick and the sickle were all being held by the wrong end)
## 0.2.136: models that lie crooked in their files (radians about x, the head brought down onto the line)
const MODEL_TILT := {"post_axe": -0.44}
const MODEL_FLIP := {"shovel": true, "pitchfork": true, "golf_club": false, "pipe": false, "sickle": false,
	"baseball_bat": true, "shock_bat": true, "frying_pan": true, "fire_axe": true, "cleaver": true, "pickaxe": true}
const LEN := {"hammer": 0.33, "wrench": 0.26, "spanner": 0.22, "ratchet": 0.26, "knife": 0.3, "tyre_iron": 0.5, "pipe_wrench": 0.45, "bat": 0.85, "crowbar": 0.7, "machete": 0.6, "hatchet": 0.7, "sledge": 0.95,
	"nail_bat": 0.85, "spiked_plank": 0.9, "pipe": 0.75, "golf_club": 0.95, "shovel": 1.05, "pitchfork": 1.35, "cane_knife": 0.65, "spear": 1.55,
	"post_axe": 0.85, "fire_axe": 0.9, "wrench_knife": 0.38, "scrap_knife": 0.32, "kukri": 0.45, "frying_pan": 0.5, "knuckles": 0.12,
	"baseball_bat": 0.86, "nail_baseball": 0.86, "shock_bat": 0.86, "baton": 0.6, "shock_baton": 0.6, "cleaver": 0.33, "sickle": 0.45,
	"pickaxe": 0.9, "katana": 1.0, "tomahawk": 0.48, "rebar_machete": 0.62, "fire_machete": 0.6}

func _show_weapon() -> void:
	var want: String = weapon if (not player.armed() and player.carried == null and player.vehicle == null and not player.dead and weapon != "fists") else ""
	var hm: Dictionary = WeaponMods.mods_of(held_stack()) if want != "" else {}
	if want + WeaponMods.sig(hm) != _held_id:
		_held_id = want + WeaponMods.sig(hm)
		if held:
			held.queue_free()
			held = null
		if want != "":
			held = _model(want, hm, false)
			_light_at = []
			if held.find_child("ModFlames", true, false) != null:
				# 0.2.137: it comes out cold: the lid's flicked (click), the lighter catches, then the residue goes up
				_ignite_t = 0.0
				_light_at = [0.18, 0.45]
				_click_done = false
			player.head.add_child(held)
	if held == null: return
	# in the hand: always in shoulder view, and in first person while the body's swinging (the arm comes through in
	# front of you); at rest in first person it's the weapon held up in view, as before
	var in_hand: bool = player.rig.has_clip("mx_swing_side") and (not player.first_person or (swing >= 0.0 and _body_clip) or player.rig.action.begins_with("mx_"))
	# 0.2.141: a mirrored swing's played out (or there's none): back in the right hand
	if _mir_hand and swing < 0.0 and not charging and not player.rig.action.ends_with("_mir"): _mir_hand = false
	if in_hand:
		if hand_att == null or not is_instance_valid(hand_att):
			hand_att = BoneAttachment3D.new()
			hand_att.name = "MeleeHand"
			player.rig.skel.add_child(hand_att)
			hand_att.bone_idx = player.rig.bone("RightHand")
		if hand_att_l == null or not is_instance_valid(hand_att_l):
			hand_att_l = BoneAttachment3D.new()
			hand_att_l.name = "MeleeHandL"
			player.rig.skel.add_child(hand_att_l)
			hand_att_l.bone_idx = player.rig.bone("LeftHand")
		var att: BoneAttachment3D = hand_att_l if _mir_hand else hand_att
		if held.get_parent() != att:
			held.get_parent().remove_child(held)
			att.add_child(held)
		held.transform = grip_xf_l(player.rig) if _mir_hand else grip_xf(player.rig)
		return
	if _vm_shown(): return          # (0.2.148: first person with a weapon: the view's arms have it, _vm_tick)
	if held.get_parent() != player.head:
		held.get_parent().remove_child(held)
		player.head.add_child(held)
		held.transform = Transform3D(Basis.from_euler(Vector3(-0.5, 0.25, -0.15)), Vector3(0.3, -0.34, -0.45))
	# at rest low on the right; a swing comes across from up on the right to down on the left
	var w: Dictionary = wdef()
	var k := clampf(swing / float(w.time), 0.0, 1.0) if swing >= 0.0 else 0.0
	var rest := Transform3D(Basis.from_euler(Vector3(-0.5, 0.25, -0.15)), Vector3(0.3, -0.34, -0.45))
	if swing < 0.0:
		held.transform = held.transform.interpolate_with(rest, 0.25)
	else:
		var a := sin(k * PI)                 # out and back
		var sw := lerpf(-0.9, 1.3, smoothstep(0.1, 0.6, k))
		held.transform = Transform3D(Basis.from_euler(Vector3(-0.3 - 1.1 * smoothstep(0.15, 0.55, k) + 0.9 * (1.0 - a) * 0.0, sw * 0.9, -sw * 0.8)),
			Vector3(0.3 - 0.45 * smoothstep(0.1, 0.6, k), -0.18 - 0.1 * k, -0.5 - 0.25 * a))

## 0.2.120: weapons built here (a proper cricket bat at last, and the made ones): parts laid along -z from the grip
## (the origin) out to the business end at -0.88 L
const PROC := {"bat": true, "nail_bat": true, "spiked_plank": true, "spear": true, "cane_knife": true}
static func _proc_model(id: String, L: float) -> Node3D:
	var n := Node3D.new()
	var wood := BuildGen.mat("timber")
	var steel := BuildGen.mat("steel")
	var tape := BuildGen.mat("rubber")
	var willow := StandardMaterial3D.new()
	willow.albedo_color = Color(0.86, 0.74, 0.52)
	willow.roughness = 0.7
	match id:
		"bat", "nail_bat":
			_cyl(n, Vector3(0, 0, 0.1 * L), Vector3(0, 0, -0.3 * L), 0.017, tape)          # the grip
			_box(n, Vector3(0, 0, -0.6 * L), Vector3(0.108, 0.045, 0.56 * L), willow)       # the blade
			_box(n, Vector3(0, -0.018, -0.66 * L), Vector3(0.06, 0.03, 0.4 * L), willow)    # the spine behind
			if id == "nail_bat":
				var rng := RandomNumberGenerator.new()
				rng.seed = 7
				for i in 14:
					var z := -0.45 * L - rng.randf() * 0.42 * L
					var side := rng.randi() % 3
					var o := Vector3(rng.randf_range(-0.045, 0.045), 0.02, z) if side == 0 else Vector3(0.054 * (1 if side == 1 else -1), rng.randf_range(-0.01, 0.015), z)
					var dir := Vector3(0, 1, 0) if side == 0 else Vector3(1 if side == 1 else -1, 0, 0)
					_cyl(n, o, o + (dir + Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))).normalized() * 0.05, 0.003, steel)
		"spiked_plank":
			_box(n, Vector3(0, 0, -0.38 * L), Vector3(0.09, 0.028, L), wood)
			_box(n, Vector3(0, 0, 0.05 * L), Vector3(0.095, 0.035, 0.22 * L), tape)          # rag round the handle
			for i in 9:
				var o := Vector3((i % 3 - 1) * 0.03, 0.014, -0.62 * L - (i / 3) * 0.08)
				_cyl(n, o, o + Vector3(0, 0.055, 0), 0.003, steel)
		"spear":
			_cyl(n, Vector3(0, 0, 0.12 * L), Vector3(0, 0, -0.75 * L), 0.016, wood)
			_box(n, Vector3(0, 0, -0.82 * L), Vector3(0.028, 0.006, 0.2), steel)            # the knife's blade
			_cyl(n, Vector3(0, 0, -0.7 * L), Vector3(0, 0, -0.76 * L), 0.022, tape)          # taped on
		"cane_knife":
			_cyl(n, Vector3(0, 0, 0.12 * L), Vector3(0, 0, -0.12 * L), 0.017, wood)
			_box(n, Vector3(0, 0, -0.5 * L), Vector3(0.075, 0.004, 0.72 * L), steel)
			_box(n, Vector3(0.025, 0, -0.86 * L), Vector3(0.05, 0.004, 0.06), steel)          # the hook on the end
	return n

static func _box(n: Node3D, c: Vector3, size: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = c
	mi.material_override = m
	n.add_child(mi)

static func _cyl(n: Node3D, a: Vector3, b: Vector3, r: float, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = a.distance_to(b)
	cm.radial_segments = 8
	cm.rings = 1
	mi.mesh = cm
	mi.material_override = m
	var d := (b - a).normalized()
	var up := Vector3.UP if absf(d.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	var basis := Basis.looking_at(d, up) * Basis(Vector3.RIGHT, PI / 2)
	mi.transform = Transform3D(basis, (a + b) * 0.5)
	n.add_child(mi)

static func _model(id: String, mods := {}, lit := false) -> Node3D:
	var root := Node3D.new()
	var L: float = LEN.get(id, 0.5)
	var mp: String = MODELS.get(id, str(Items.def(id).get("model", "")))
	var part := ""
	if mp.contains("#"):
		part = mp.get_slice("#", 1)
		mp = mp.get_slice("#", 0)
	if PROC.has(id):
		root.add_child(_proc_model(id, L))
	elif mp != "" and ResourceLoader.exists(mp):
		var raw: Node3D = (load(mp) as PackedScene).instantiate()
		if part != "":
			# one piece out of a file of several: its mesh alone
			var keep := raw.find_child(part, true, false) as MeshInstance3D
			var one := Node3D.new()
			if keep:
				var mi1 := MeshInstance3D.new()
				mi1.mesh = keep.mesh
				one.add_child(mi1)
			raw.free()
			raw = one
		var bb := WorldItem._aabb(raw)
		var longest := maxf(bb.size.x, maxf(bb.size.y, bb.size.z))
		var k := L / maxf(longest, 0.01)
		# stand it along -z (pointing away), held near one end
		var piv := Node3D.new()
		if bb.size.x >= bb.size.y and bb.size.x >= bb.size.z: piv.rotation.y = PI / 2
		elif bb.size.y >= bb.size.z: piv.rotation.x = -PI / 2
		raw.scale = Vector3.ONE * k
		raw.position = -bb.get_center() * k
		piv.add_child(raw)
		if MODEL_FLIP.get(id, false):
			var fl := Node3D.new()
			fl.rotation.x = PI
			fl.add_child(piv)
			piv = fl
		piv.position = Vector3(0, 0, -L * 0.35)
		if MODEL_TILT.has(id):
			# 0.2.136: a model that lies crooked in its file, straightened along the way it's held
			var tl := Node3D.new()
			tl.rotation.x = float(MODEL_TILT[id])
			tl.add_child(piv)
			piv = tl
		root.add_child(piv)
	else:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.09 if id == "bat" else 0.03, 0.03, L)
		mi.mesh = bm
		mi.position = Vector3(0, 0, -L * 0.35)
		mi.material_override = BuildGen.mat("timber" if id == "bat" else "steel")
		root.add_child(mi)
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# 0.2.130: the burning one: fuel-soaked rag round the blade, alight
	# (0.2.137: the HD flames, and only alight in your hand)
	if WEAPONS.has(id) and WEAPONS[id].has("burn"):
		WeaponMods.flames(root, Vector3(0, 0, -L * 0.62), L * 0.28, 0.02, lit)
	# 0.2.135: what's been done to it at the weapon bench
	WeaponMods.decorate(root, id, mods, lit)
	return root

static var _flame_tex: Texture2D
static func _flame_dot() -> Texture2D:
	if _flame_tex: return _flame_tex
	var im := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			var d := Vector2(x - 7.5, y - 7.5).length() / 7.5
			im.set_pixel(x, y, Color(1, 1, 1, clampf(1.0 - d, 0.0, 1.0) ** 1.5))
	_flame_tex = ImageTexture.create_from_image(im)
	return _flame_tex

## 0.2.120: the melee sounds (assets/audio/melee, CC0 mixes): a set per kind of weapon, and the gore ones. A random
## one of the set, at the point, a touch of pitch either way
const SND_N := {"fist": 4, "blunt_wood": 4, "blunt_metal": 4, "blade": 4, "stab": 3, "head_burst": 3, "limb_off": 3,
	"bone_break": 3, "whoosh_light": 3, "whoosh_heavy": 3}
static var _snd := {}
static func play_at(parent: Node, pos: Vector3, set_name: String, vol := 0.0, pitch := 1.0) -> void:
	if parent == null or not parent.is_inside_tree(): return
	var n: int = SND_N.get(set_name, 0)
	if n <= 0: return
	var key := "%s_%d" % [set_name, randi() % n]
	if not _snd.has(key):
		var path := "res://assets/audio/melee/%s.ogg" % key
		_snd[key] = load(path) if ResourceLoader.exists(path) else null
	if _snd[key] == null: return
	var a := AudioStreamPlayer3D.new()
	a.stream = _snd[key]
	a.volume_db = vol
	a.unit_size = 6.0
	a.max_distance = 60.0
	a.pitch_scale = pitch * randf_range(0.93, 1.07)
	parent.get_tree().current_scene.add_child(a)
	a.global_position = pos
	a.play()
	a.finished.connect(a.queue_free)

## What a weapon sounds like landing
static func hit_sound(id: String) -> String:
	if id == "fists": return "fist"
	if id == "knife": return "stab"
	var w: Dictionary = WEAPONS.get(id, {})
	if not w.get("blunt", true): return "blade"
	return "blunt_wood" if str(w.get("mat", "wood")) == "wood" else "blunt_metal"

func _sfx(n: String, pitch := 1.0) -> void:
	if n == "hit_blunt":
		n = "splat"
		pitch *= 0.7
	if not ResourceLoader.exists("res://assets/audio/sfx/%s.wav" % n): return
	var st: AudioStream = Gun.sfx(n)
	var a := AudioStreamPlayer3D.new()
	a.stream = st
	a.pitch_scale = pitch
	a.volume_db = -4.0
	add_child(a)
	a.play()
	a.finished.connect(a.queue_free)

func state() -> Dictionary:
	return {"hunger": hunger, "thirst": thirst, "stamina": stamina, "skills": skills}

func take_state(d: Dictionary) -> void:
	hunger = float(d.get("hunger", 100.0))
	thirst = float(d.get("thirst", 100.0))
	stamina = float(d.get("stamina", 100.0))
	skills = d.get("skills", {})
