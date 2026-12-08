class_name FlickerLight
extends OmniLight3D
## 0.2.137: a light that flickers: fire (slow, warm wander) or a spark gap (sharp random flashes). Fades in with
## `on` (and out when it's cleared), so a weapon catching or going out isn't a switch.
@export var base := 0.9
@export var kind := "fire"
var on := true
var _k := 0.0
var _t := 0.0
var _goal := 1.0

func _process(dt: float) -> void:
	_k = move_toward(_k, 1.0 if on else 0.0, dt * 2.5)
	_t -= dt
	if _t <= 0.0:
		if kind == "fire":
			_t = randf_range(0.05, 0.12)
			_goal = randf_range(0.7, 1.15)
		else:
			_t = randf_range(0.02, 0.07)
			_goal = 1.6 if randf() < 0.35 else randf_range(0.0, 0.35)
	var cur := light_energy / maxf(base * maxf(_k, 0.001), 0.001)
	cur = lerpf(cur, _goal, minf(dt * (12.0 if kind == "fire" else 40.0), 1.0))
	light_energy = base * _k * cur
	visible = _k > 0.01
