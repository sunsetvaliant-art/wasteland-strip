class_name BT
extends RefCounted
## 0.2.129: a small behaviour tree (the idea LimboAI and Beehave are built on; LimboAI itself is a native library,
## which the game's patches can't deliver: it would need a new base build). A tree of nodes ticked every think:
## a Selector tries its children in order until one doesn't fail, a Sequence runs them in order until one fails, a
## Cond is a yes/no question, an Act does something (and says whether it's still at it). Each node is a few lines,
## so the bandits' brains are written as trees of their own actions and questions (scripts/ai/scav_brain.gd), easy to
## add to: a new behaviour is a new branch, in its place in the priorities.

enum {SUCCESS, FAILURE, RUNNING}

class BTNode:
	var name := ""
	func tick(_a, _dt: float) -> int: return FAILURE

class Selector extends BTNode:
	var kids: Array
	func _init(n: String, k: Array) -> void: name = n; kids = k
	func tick(a, dt: float) -> int:
		for c in kids:
			var r: int = c.tick(a, dt)
			if r != FAILURE:
				a.bt_trace.append(c.name)
				return r
		return FAILURE

class Sequence extends BTNode:
	var kids: Array
	func _init(n: String, k: Array) -> void: name = n; kids = k
	func tick(a, dt: float) -> int:
		for c in kids:
			var r: int = c.tick(a, dt)
			if r != SUCCESS: return r
		return SUCCESS

class Cond extends BTNode:
	var f: Callable
	func _init(n: String, fn: Callable) -> void: name = n; f = fn
	func tick(a, _dt: float) -> int: return SUCCESS if f.call(a) else FAILURE

class Act extends BTNode:
	var f: Callable
	func _init(n: String, fn: Callable) -> void: name = n; f = fn
	func tick(a, dt: float) -> int: return f.call(a, dt)
