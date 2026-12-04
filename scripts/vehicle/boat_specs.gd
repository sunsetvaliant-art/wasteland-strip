class_name BoatSpecs
extends RefCounted
## 0.2.85: the boats and their motors.
## Hull: L length, B beam, D keel to gunwale, d0 design draft (how deep it sits with its own motor), kg empty hull,
## form (vee / flat / round / keel / pontoon), open (no deck: a tinny or punt), planing (gets up and skims), top: km/h
## flat out with its own motor, steer: tiller (steered at the motor) or cabin (a wheel at the helm), motor: its own.
## yaw: how fast it'll turn at most (degrees a second). Any motor goes on any boat; an inboard can't have a tiller (it's steered from the helm, on a rudder).

const HULLS := {
	"tinny": {"yaw": 70.0, "name": "Tinny (3.7 m)", "L": 3.7, "B": 1.55, "D": 0.62, "d0": 0.16, "kg": 95.0, "form": "vee", "dead": 10.0,
		"open": true, "planing": true, "top": 32.0, "steer": "tiller", "motor": "15hp", "alu": true, "col": Color(0.72, 0.74, 0.76)},
	"punt": {"yaw": 65.0, "name": "Punt (4.6 m, flat bottom)", "L": 4.6, "B": 1.85, "D": 0.55, "d0": 0.13, "kg": 170.0, "form": "flat",
		"open": true, "planing": true, "top": 40.0, "steer": "tiller", "motor": "40hp", "alu": true, "col": Color(0.42, 0.5, 0.38)},
	"houseboat": {"yaw": 14.0, "name": "Houseboat (11 m)", "L": 11.0, "B": 4.3, "D": 1.15, "d0": 0.38, "kg": 3600.0, "form": "pontoon",
		"open": false, "planing": false, "top": 13.0, "steer": "cabin", "motor": "40hp", "col": Color(0.93, 0.92, 0.86)},
	"fishing": {"yaw": 24.0, "name": "Deep sea fishing boat (11.5 m)", "L": 11.5, "B": 3.9, "D": 2.0, "d0": 0.85, "kg": 7600.0, "form": "vee",
		"dead": 18.0, "open": false, "planing": true, "top": 52.0, "steer": "cabin", "motor": "twinv8", "col": Color(0.95, 0.95, 0.93)},
	"yacht_s": {"yaw": 28.0, "name": "Yacht, trailer sailer (7.5 m)", "L": 7.5, "B": 2.5, "D": 1.15, "d0": 0.45, "kg": 1500.0, "form": "keel",
		"keel": 1.0, "mast": 9.0, "open": false, "planing": false, "top": 12.0, "steer": "tiller", "motor": "15hp", "col": Color(0.96, 0.96, 0.95)},
	"yacht_l": {"yaw": 18.0, "name": "Yacht, cruising (12 m)", "L": 12.0, "B": 3.9, "D": 1.7, "d0": 0.7, "kg": 7800.0, "form": "keel",
		"keel": 1.6, "mast": 16.0, "open": false, "planing": false, "top": 15.0, "steer": "cabin", "motor": "v8", "col": Color(0.15, 0.22, 0.36)},
	"ferry": {"yaw": 8.0, "name": "Ferry (24 m)", "L": 24.0, "B": 7.0, "D": 2.7, "d0": 1.25, "kg": 58000.0, "form": "round", "open": false,
		"planing": false, "top": 24.0, "steer": "cabin", "motor": "twinv8", "col": Color(0.94, 0.94, 0.92)},
	"tug": {"yaw": 13.0, "name": "Tug (18 m)", "L": 18.0, "B": 7.2, "D": 3.2, "d0": 1.9, "kg": 88000.0, "form": "round", "open": false,
		"planing": false, "top": 19.0, "steer": "cabin", "motor": "twinv8", "col": Color(0.12, 0.13, 0.15)},
	# 0.2.106: four more, drawn from downloaded models (gen: whose made-in-code fittings and seat they borrow)
	"inflatable": {"yaw": 75.0, "name": "Inflatable (3.9 m)", "L": 3.9, "B": 1.8, "D": 0.5, "d0": 0.12, "kg": 70.0, "form": "flat", "open": true,
		"planing": true, "top": 34.0, "steer": "tiller", "motor": "15hp", "col": Color(0.9, 0.45, 0.1), "gen": "tinny"},
	"runabout": {"yaw": 48.0, "name": "Classic runabout (8.4 m)", "L": 8.4, "B": 2.6, "D": 1.1, "d0": 0.42, "kg": 1800.0, "form": "vee", "dead": 16.0,
		"open": true, "planing": true, "top": 72.0, "steer": "cabin", "motor": "v8", "col": Color(0.5, 0.25, 0.12), "gen": "tinny"},
	"cruiser": {"yaw": 22.0, "name": "Motor cruiser (15 m)", "L": 15.0, "B": 4.4, "D": 2.4, "d0": 0.95, "kg": 16000.0, "form": "vee", "dead": 16.0,
		"open": false, "planing": true, "top": 55.0, "steer": "cabin", "motor": "twinv8", "col": Color(0.95, 0.95, 0.95), "gen": "fishing"},
	"superyacht": {"yaw": 7.0, "name": "Superyacht (40 m)", "L": 40.0, "B": 8.2, "D": 4.6, "d0": 2.2, "kg": 420000.0, "form": "round", "open": false,
		"planing": false, "top": 30.0, "steer": "cabin", "motor": "twinv8", "col": Color(0.96, 0.96, 0.96), "gen": "ferry"},
}
const ORDER := ["inflatable", "tinny", "punt", "runabout", "houseboat", "fishing", "cruiser", "yacht_s", "yacht_l", "ferry", "tug", "superyacht"]
## 0.2.106: the hulls drawn from downloaded models (assets/boats/<hull>.glb, credits.json): yaw turns the model's bow
## to +Z, dy lifts it (its waterline to the made-in-code hull's)
const MODELS := {"tinny": {"yaw": 0.0, "dy": 0.0}, "punt": {"yaw": 0.0, "dy": 0.0}, "fishing": {"yaw": 0.0, "dy": 0.0},
	"yacht_s": {"yaw": 0.0, "dy": 0.0}, "inflatable": {"yaw": 0.0, "dy": 0.0}, "runabout": {"yaw": 180.0, "dy": 0.0},
	"cruiser": {"yaw": 0.0, "dy": 0.0}, "superyacht": {"yaw": 0.0, "dy": 0.0}}

## kW, kg (all of them), outboard or inboard, how many, sound, pitch, size (outboard cowling scale)
const MOTORS := {
	"2hp": {"name": "2 hp outboard", "kw": 1.5, "kg": 13.0, "out": true, "n": 1, "sound": "i4_22r", "pitch": 2.1, "size": 0.42},
	"15hp": {"name": "15 hp outboard", "kw": 11.0, "kg": 45.0, "out": true, "n": 1, "sound": "i4_22r", "pitch": 1.7, "size": 0.66},
	"40hp": {"name": "40 hp outboard", "kw": 30.0, "kg": 90.0, "out": true, "n": 1, "sound": "i4_22r", "pitch": 1.45, "size": 0.82},
	"90hp": {"name": "90 hp outboard", "kw": 67.0, "kg": 160.0, "out": true, "n": 1, "sound": "i4_22r", "pitch": 1.25, "size": 0.98},
	"150hp": {"name": "150 hp outboard", "kw": 112.0, "kg": 215.0, "out": true, "n": 1, "sound": "i6_202", "pitch": 1.3, "size": 1.1},
	"250hp": {"name": "250 hp V6 outboard", "kw": 186.0, "kg": 260.0, "out": true, "n": 1, "sound": "i6_202", "pitch": 1.2, "size": 1.22},
	"twin250": {"name": "Twin 250 hp outboards", "kw": 372.0, "kg": 520.0, "out": true, "n": 2, "sound": "i6_202", "pitch": 1.2, "size": 1.22},
	"v8": {"name": "V8 inboard", "kw": 300.0, "kg": 480.0, "out": false, "n": 1, "sound": "v8_351", "pitch": 1.0, "size": 1.0},
	"twinv8": {"name": "Twin V8 inboards", "kw": 600.0, "kg": 960.0, "out": false, "n": 2, "sound": "v8_351", "pitch": 0.95, "size": 1.0},
}
const MOTOR_ORDER := ["2hp", "15hp", "40hp", "90hp", "150hp", "250hp", "twin250", "v8", "twinv8"]

static func design(hull: String, steer := "", motor := "") -> Dictionary:
	var h: Dictionary = HULLS.get(hull, HULLS.tinny)
	var m := motor if MOTORS.has(motor) else str(h.motor)
	var s := steer if steer in ["tiller", "cabin"] else str(h.steer)
	if not bool(MOTORS[m].out): s = "cabin"           # an inboard's steered from the helm
	return {"hull": hull if HULLS.has(hull) else "tinny", "steer": s, "motor": m, "seed": randi() % 100000}
