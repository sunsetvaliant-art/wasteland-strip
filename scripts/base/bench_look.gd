class_name BenchLook
extends RefCounted
## 0.2.112: what the trade benches you build look like, each one mesh (a draw call per material) built from boxes,
## the working side at +z, the back against -z:
##   bench      the carpenter's: a thick timber top on a trestle frame, a vice at the end, a tool rack along the back
##              with saws, planes and chisels, a saw horse beside it with a board across
##   mech       the mechanic's workstation: a steel bench with a vice, a pegboard of spanners behind it, a red roll
##              cabinet at the end, a drop light, oil and a jerry can under it
##   gunbench   the gunsmith's: a timber bench with a green mat, a red reloading press, powder tins and ammo boxes,
##              a rifle in the cradle, a rack on the back wall with two more
##   weaponbench  0.2.135: the weapon bench: a scarred steel top on a heavy frame, a bench grinder and a vice, a
##              pegboard of bats, a machete and a pipe with coils of barbed wire, a car battery with its leads and a
##              jerry can under it, a rag bin
##   farmbench  the farmer's potting bench: slatted timber with a shelf of pots above, seedling trays, a watering can,
##              hand tools and sacks of potting mix underneath
static var _cache := {}

static func mesh(kind: String) -> ArrayMesh:
	if _cache.has(kind): return _cache[kind]
	var g := BuildGen.Geo.new()
	match kind:
		"bench": _carpenter(g)
		"mech": _mechanic(g)
		"gunbench": _gunsmith(g)
		"farmbench": _farmer(g)
		"weaponbench": _weaponsmith(g)
	var m: ArrayMesh = g.commit()
	_cache[kind] = m
	return m

static func _b(g, m: String, ax: float, ay: float, az: float, bx: float, by: float, bz: float) -> void:
	# 0.2.114: plain colours go to the one vertex-coloured surface (a draw call for the lot, not one per colour)
	var f := BuildGen.flat(m)
	if not f.is_empty():
		g.col = f[1]
		m = f[0]
	g.aabb(m, Vector3(ax, ay, az), Vector3(bx, by, bz), false)

static func _legs(g, m: String, x0: float, x1: float, z0: float, z1: float, h: float, t := 0.07) -> void:
	for x in [x0, x1 - t]:
		for z in [z0, z1 - t]:
			_b(g, m, x, 0.0, z, x + t, h, z + t)

static func _carpenter(g) -> void:
	# the bench: a thick laminated top, a trestle frame with a shelf, the vice on the left end
	_b(g, "timber", -1.0, 0.82, -0.37, 1.0, 0.9, 0.37)
	_b(g, "door", -1.0, 0.86, 0.3, 1.0, 0.9, 0.37)
	_legs(g, "timber", -0.95, 0.95, -0.33, 0.33, 0.82, 0.09)
	_b(g, "timber", -0.95, 0.15, -0.33, 0.95, 0.19, 0.33)
	_b(g, "timber", -0.95, 0.6, -0.33, 0.95, 0.68, -0.25)
	_b(g, "door", -1.08, 0.66, 0.15, -1.0, 0.9, 0.37)              # the vice jaw
	_b(g, "steel", -1.2, 0.74, 0.24, -1.08, 0.76, 0.27)            # its handle
	# the rack along the back: saws, planes, chisels
	_b(g, "timber", -1.0, 0.9, -0.37, 1.0, 1.55, -0.33)
	_b(g, "timber", -1.0, 1.5, -0.37, 1.0, 1.55, -0.27)
	for k in 3:
		var x := -0.85 + k * 0.32
		_b(g, "steel", x, 1.0, -0.33, x + 0.26, 1.38, -0.32)           # saw blades
		_b(g, "door", x + 0.2, 1.3, -0.335, x + 0.28, 1.45, -0.31)     # handles
	for k in 6:
		var x := 0.15 + k * 0.12
		_b(g, "door", x, 1.25, -0.33, x + 0.03, 1.45, -0.3)            # chisel handles
		_b(g, "steel", x + 0.005, 1.1, -0.33, x + 0.025, 1.25, -0.31)
	# on the bench: a plane, a mallet, a square, shavings, a board being worked
	_b(g, "door", 0.2, 0.9, 0.0, 0.48, 0.97, 0.07)
	_b(g, "steel", 0.3, 0.97, 0.02, 0.36, 1.0, 0.05)
	_b(g, "timber:tan", -0.7, 0.9, -0.15, 0.3, 0.92, 0.12)
	_b(g, "door", -0.3, 0.92, 0.18, -0.12, 1.0, 0.26)
	_b(g, "door", -0.13, 0.94, 0.21, 0.12, 0.96, 0.23)
	_b(g, "steel", 0.6, 0.9, -0.1, 0.9, 0.905, -0.07)
	_b(g, "steel", 0.87, 0.9, -0.1, 0.9, 0.905, 0.1)
	for k in 5:
		_b(g, "timber:tan", -0.9 + k * 0.05, 0.0, -0.1 + (k % 2) * 0.1, -0.86 + k * 0.05, 0.03, -0.05 + (k % 2) * 0.1)
	# a saw horse beside it with a board across
	_b(g, "timber", 1.15, 0.72, 0.05, 1.95, 0.8, 0.15)
	for x in [1.2, 1.82]:
		_b(g, "timber", x, 0.0, -0.05, x + 0.06, 0.72, 0.0)
		_b(g, "timber", x, 0.0, 0.2, x + 0.06, 0.72, 0.25)
	_b(g, "timber:tan", 1.1, 0.8, -0.05, 2.0, 0.83, 0.28)
	# offcuts under the bench
	_b(g, "timber:tan", -0.8, 0.19, -0.25, 0.4, 0.27, -0.1)
	_b(g, "timber:tan", -0.6, 0.27, -0.24, 0.6, 0.33, -0.12)

static func _mechanic(g) -> void:
	var x0 := -1.25
	var x1 := 0.75
	# the steel bench, a shelf under it, a vice on the corner
	_b(g, "steel", x0, 0.86, -0.37, x1, 0.9, 0.37)
	_b(g, "enamel:charcoal", x0, 0.82, -0.37, x1, 0.86, 0.37)
	_legs(g, "enamel:charcoal", x0 + 0.03, x1 - 0.03, -0.34, 0.34, 0.82, 0.06)
	_b(g, "steel", x0 + 0.05, 0.18, -0.33, x1 - 0.05, 0.21, 0.33)
	_b(g, "enamel:blue", x0 + 0.1, 0.9, 0.18, x0 + 0.34, 1.02, 0.33)
	_b(g, "enamel:blue", x0 + 0.1, 0.9, 0.33, x0 + 0.34, 1.05, 0.38)
	_b(g, "steel", x0 + 0.18, 0.98, 0.38, x0 + 0.26, 1.0, 0.5)
	# the pegboard: spanners in a row, sockets, a hammer, pliers
	_b(g, "fibro:tan", x0, 0.9, -0.38, x1, 1.9, -0.34)
	_b(g, "enamel:charcoal", x0, 1.88, -0.38, x1, 1.92, -0.3)
	for k in 10:
		var x := x0 + 0.12 + k * 0.07
		_b(g, "steel", x, 1.35 - k * 0.012, -0.34, x + 0.025, 1.65, -0.33)
	for k in 8:
		var x := x0 + 0.95 + k * 0.08
		_b(g, "steel", x, 1.6, -0.34, x + 0.045, 1.66, -0.3)
	_b(g, "door", x0 + 0.1, 1.05, -0.34, x0 + 0.14, 1.3, -0.32)
	_b(g, "steel", x0 + 0.06, 1.28, -0.34, x0 + 0.18, 1.33, -0.31)
	_b(g, "enamel:red", x0 + 1.0, 1.05, -0.34, x0 + 1.04, 1.25, -0.32)
	_b(g, "enamel:red", x0 + 1.07, 1.05, -0.34, x0 + 1.11, 1.25, -0.32)
	# the drop light
	_b(g, "enamel:orange", x1 - 0.25, 1.75, -0.33, x1 - 0.18, 1.85, -0.25)
	_b(g, "lamp:yellow", x1 - 0.24, 1.7, -0.32, x1 - 0.19, 1.75, -0.26)
	# on the bench: a part being worked, a rag, a socket set
	_b(g, "steel", x0 + 0.7, 0.9, -0.05, x0 + 1.0, 1.05, 0.15)
	_b(g, "cloth:red", x0 + 1.1, 0.9, 0.1, x0 + 1.35, 0.92, 0.28)
	_b(g, "enamel:red", x0 + 1.45, 0.9, -0.2, x0 + 1.85, 0.97, 0.05)
	# the roll cabinet at the end
	var cx := 1.15
	_b(g, "enamel:red", cx - 0.35, 0.1, -0.3, cx + 0.35, 1.1, 0.2)
	for k in 6:
		var y := 0.18 + k * 0.15
		_b(g, "steel", cx - 0.3, y + 0.1, 0.2, cx + 0.3, y + 0.12, 0.215)
		_b(g, "dark", cx - 0.33, y - 0.005, 0.2, cx + 0.33, y, 0.205)
	_b(g, "dark", cx - 0.3, 0.0, -0.25, cx - 0.22, 0.1, -0.17)
	_b(g, "dark", cx + 0.22, 0.0, -0.25, cx + 0.3, 0.1, -0.17)
	_b(g, "dark", cx - 0.3, 0.0, 0.07, cx - 0.22, 0.1, 0.15)
	_b(g, "dark", cx + 0.22, 0.0, 0.07, cx + 0.3, 0.1, 0.15)
	# under the bench: oil, a jerry can, a battery
	_b(g, "enamel:yellow", x0 + 0.1, 0.21, -0.2, x0 + 0.25, 0.48, -0.08)
	_b(g, "enamel:yellow", x0 + 0.28, 0.21, -0.2, x0 + 0.43, 0.48, -0.08)
	_b(g, "enamel:green", x0 + 0.6, 0.21, -0.25, x0 + 0.95, 0.66, -0.08)
	_b(g, "dark", x0 + 1.2, 0.21, -0.2, x0 + 1.5, 0.42, 0.0)
	_b(g, "enamel:red", x0 + 1.22, 0.42, -0.18, x0 + 1.26, 0.45, -0.14)

static func _gunsmith(g) -> void:
	# the bench with its green mat
	_b(g, "timber", -0.9, 0.82, -0.35, 0.9, 0.9, 0.35)
	_legs(g, "timber", -0.86, 0.86, -0.32, 0.32, 0.82, 0.07)
	_b(g, "timber", -0.86, 0.2, -0.32, 0.86, 0.24, 0.32)
	_b(g, "cloth:heritage", -0.75, 0.9, -0.25, 0.55, 0.905, 0.3)
	# the reloading press bolted to the right end, the handle up
	_b(g, "enamel:red", 0.62, 0.9, -0.05, 0.82, 0.96, 0.15)
	_b(g, "enamel:red", 0.66, 0.96, -0.02, 0.78, 1.32, 0.06)
	_b(g, "enamel:red", 0.64, 1.25, -0.02, 0.8, 1.36, 0.14)
	_b(g, "steel", 0.7, 1.0, 0.06, 0.74, 1.24, 0.1)
	_b(g, "steel", 0.78, 1.28, 0.05, 1.02, 1.3, 0.07)
	_b(g, "dark", 1.0, 1.25, 0.04, 1.06, 1.33, 0.08)
	# a rifle in the cradle on the mat
	_b(g, "door:dark", -0.65, 0.98, -0.02, 0.0, 1.03, 0.04)
	_b(g, "door:dark", -0.7, 0.93, -0.02, -0.5, 1.04, 0.04)
	_b(g, "dark", -0.05, 1.0, -0.005, 0.5, 1.02, 0.025)
	_b(g, "enamel:red", -0.6, 0.905, -0.06, -0.52, 0.98, 0.08)
	_b(g, "enamel:red", 0.0, 0.905, -0.06, 0.08, 0.99, 0.08)
	# powder tins, a scale, ammo boxes, cases in a tray
	for k in 3:
		var x := -0.8 + k * 0.12
		_b(g, "enamel:" + ["black", "maroon", "navy"][k], x, 0.9, -0.3, x + 0.1, 1.05, -0.2)
	_b(g, "steel", -0.35, 0.9, -0.3, -0.15, 0.93, -0.18)
	_b(g, "steel", -0.3, 0.93, -0.27, -0.26, 1.02, -0.24)
	for k in 4:
		var x := 0.1 + (k % 2) * 0.15
		_b(g, "enamel:" + ["green", "yellow", "red", "blue"][k], x, 0.9 + (k / 2) * 0.06, -0.3, x + 0.13, 0.96 + (k / 2) * 0.06, -0.2)
	_b(g, "timber:tan", -0.1, 0.9, 0.12, 0.25, 0.93, 0.28)
	for k in 12:
		_b(g, "enamel:mustard", -0.08 + (k % 6) * 0.055, 0.93, 0.14 + (k / 6) * 0.07, -0.06 + (k % 6) * 0.055, 0.98, 0.16 + (k / 6) * 0.07)
	# the back board: a rack with two rifles, cleaning rods, a lamp
	_b(g, "timber", -0.9, 0.9, -0.35, 0.9, 2.0, -0.31)
	for k in 2:
		var y := 1.25 + k * 0.38
		_b(g, "timber", -0.85, y - 0.04, -0.31, -0.7, y, -0.22)
		_b(g, "timber", 0.55, y - 0.04, -0.31, 0.7, y, -0.22)
		_b(g, "door:dark", -0.8, y, -0.27, -0.2, y + 0.07, -0.23)
		_b(g, "dark", -0.2, y + 0.02, -0.26, 0.65, y + 0.045, -0.24)
	for k in 4:
		_b(g, "steel", 0.75 + k * 0.03, 1.0, -0.31, 0.765 + k * 0.03, 1.85, -0.3)
	_b(g, "enamel:charcoal", -0.1, 1.92, -0.31, 0.1, 1.97, -0.2)
	_b(g, "lamp:white", -0.08, 1.91, -0.3, 0.08, 1.92, -0.21)
	# ammo crates under it
	_b(g, "timber:tan", -0.75, 0.24, -0.25, -0.25, 0.5, 0.15)
	_b(g, "enamel:heritage", -0.15, 0.24, -0.25, 0.3, 0.45, 0.15)

static func _farmer(g) -> void:
	# a slatted top on a frame, a lower shelf of slats
	_legs(g, "timber", -0.9, 0.9, -0.32, 0.32, 0.86, 0.07)
	for k in 6:
		var z := -0.32 + k * 0.11
		_b(g, "timber:tan", -0.9, 0.82, z, 0.9, 0.86, z + 0.09)
	for k in 4:
		var z := -0.3 + k * 0.15
		_b(g, "timber:tan", -0.86, 0.22, z, 0.86, 0.25, z + 0.12)
	# the back with a shelf of pots
	_b(g, "timber:tan", -0.9, 0.86, -0.33, 0.9, 1.7, -0.29)
	_b(g, "timber:tan", -0.9, 1.32, -0.33, 0.9, 1.35, -0.15)
	for k in 7:
		var x := -0.82 + k * 0.24
		_b(g, "brick", x, 1.35, -0.3, x + 0.14, 1.5, -0.17)
		_b(g, "dirt", x + 0.01, 1.5, -0.29, x + 0.13, 1.51, -0.18)
		if k % 2 == 0:
			_b(g, "enamel:green", x + 0.04, 1.51, -0.27, x + 0.1, 1.62, -0.2)
	# seedling trays and a few pots on the bench, the trowel and fork, a watering can, a bag of seed
	for t in 2:
		var x := -0.8 + t * 0.55
		_b(g, "enamel:black", x, 0.86, -0.2, x + 0.48, 0.92, 0.12)
		_b(g, "dirt", x + 0.02, 0.92, -0.18, x + 0.46, 0.925, 0.1)
		for k in 12:
			_b(g, "enamel:green", x + 0.04 + (k % 6) * 0.07, 0.925, -0.15 + (k / 6) * 0.12, x + 0.08 + (k % 6) * 0.07, 0.99, -0.11 + (k / 6) * 0.12)
	_b(g, "brick", 0.4, 0.86, 0.05, 0.56, 1.02, 0.21)
	_b(g, "dirt", 0.41, 1.02, 0.06, 0.55, 1.025, 0.2)
	_b(g, "steel", 0.62, 0.86, -0.25, 0.65, 0.88, 0.0)
	_b(g, "door", 0.6, 0.86, 0.0, 0.67, 0.89, 0.1)
	_b(g, "enamel:green", 0.7, 0.86, -0.2, 0.86, 1.08, -0.04)
	_b(g, "enamel:green", 0.66, 1.0, -0.13, 0.7, 1.03, -0.11)
	_b(g, "cloth:tan", -0.2, 0.86, 0.15, 0.0, 0.98, 0.28)
	# sacks of potting mix and a bucket underneath
	_b(g, "cloth:tan", -0.8, 0.25, -0.25, -0.35, 0.55, 0.05)
	_b(g, "cloth:tan", -0.3, 0.25, -0.22, 0.15, 0.5, 0.06)
	_b(g, "steel", 0.4, 0.25, -0.15, 0.62, 0.5, 0.07)
	_b(g, "dirt", 0.42, 0.48, -0.13, 0.6, 0.49, 0.05)

static func _weaponsmith(g) -> void:
	var x0 := -1.0
	var x1 := 1.0
	# the bench: a thick steel top, scarred, on a heavy frame with a shelf
	_b(g, "steel", x0, 0.85, -0.37, x1, 0.9, 0.37)
	_b(g, "enamel:charcoal", x0, 0.8, -0.37, x1, 0.85, 0.37)
	_legs(g, "enamel:charcoal", x0 + 0.03, x1 - 0.03, -0.34, 0.34, 0.8, 0.08)
	_b(g, "timber", x0 + 0.05, 0.2, -0.33, x1 - 0.05, 0.24, 0.33)
	# the vice on the left corner, the bench grinder on the right, sparks' guard
	_b(g, "enamel:green", x0 + 0.08, 0.9, 0.18, x0 + 0.32, 1.03, 0.33)
	_b(g, "enamel:green", x0 + 0.08, 0.9, 0.33, x0 + 0.32, 1.06, 0.38)
	_b(g, "steel", x0 + 0.16, 0.99, 0.38, x0 + 0.24, 1.01, 0.5)
	_b(g, "enamel:grey", x1 - 0.45, 0.9, -0.05, x1 - 0.2, 1.08, 0.1)
	_b(g, "dark", x1 - 0.5, 0.95, -0.03, x1 - 0.45, 1.13, 0.08)
	_b(g, "dark", x1 - 0.2, 0.95, -0.03, x1 - 0.15, 1.13, 0.08)
	_b(g, "steel", x1 - 0.52, 1.1, -0.02, x1 - 0.43, 1.15, 0.07)
	# the pegboard: two bats, a machete, a pipe, coils of barbed wire, a roll of tape
	_b(g, "fibro:tan", x0, 0.9, -0.39, x1, 2.0, -0.33)
	_b(g, "enamel:charcoal", x0, 1.97, -0.39, x1, 2.0, -0.3)
	_b(g, "timber:tan", x0 + 0.12, 1.1, -0.33, x0 + 0.2, 1.85, -0.28)
	_b(g, "dark", x0 + 0.14, 1.0, -0.33, x0 + 0.18, 1.12, -0.3)
	_b(g, "timber", x0 + 0.32, 1.12, -0.33, x0 + 0.4, 1.86, -0.28)
	for k in 7:
		_b(g, "steel", x0 + 0.3, 1.5 + k * 0.045, -0.29, x0 + 0.42, 1.51 + k * 0.045, -0.27)
	_b(g, "steel", x0 + 0.55, 1.35, -0.33, x0 + 0.62, 1.85, -0.31)
	_b(g, "dark", x0 + 0.56, 1.2, -0.33, x0 + 0.61, 1.35, -0.3)
	_b(g, "steel", x0 + 0.78, 1.15, -0.33, x0 + 0.83, 1.85, -0.3)
	for k in 3:
		var cx := x0 + 1.1 + k * 0.25
		for j in 6:
			var a := TAU * j / 6.0
			_b(g, "steel", cx + cos(a) * 0.09 - 0.012, 1.55 + sin(a) * 0.09 - 0.012, -0.33, cx + cos(a) * 0.09 + 0.012, 1.55 + sin(a) * 0.09 + 0.012, -0.29)
	_b(g, "enamel:grey", x1 - 0.3, 1.2, -0.33, x1 - 0.15, 1.3, -0.25)
	# on the bench: a bat being wired, a rag, a box of nails, pliers
	_b(g, "timber:tan", x0 + 0.5, 0.9, 0.0, x0 + 1.25, 0.96, 0.06)
	for k in 6:
		_b(g, "steel", x0 + 0.95 + k * 0.04, 0.89, -0.005, x0 + 0.96 + k * 0.04, 0.97, 0.065)
	_b(g, "cloth:red", x0 + 0.55, 0.9, 0.15, x0 + 0.8, 0.915, 0.32)
	_b(g, "enamel:red", x1 - 0.7, 0.9, 0.12, x1 - 0.58, 0.96, 0.22)
	_b(g, "dark", x1 - 0.95, 0.9, 0.2, x1 - 0.8, 0.92, 0.24)
	# under it: a car battery with leads, a jerry can, a bin of rags
	_b(g, "dark", x0 + 0.1, 0.24, -0.2, x0 + 0.4, 0.45, 0.0)
	_b(g, "enamel:red", x0 + 0.12, 0.45, -0.18, x0 + 0.16, 0.48, -0.14)
	_b(g, "enamel:red", x0 + 0.16, 0.36, 0.0, x0 + 0.7, 0.38, 0.02)
	_b(g, "enamel:green", x0 + 0.85, 0.24, -0.25, x0 + 1.2, 0.69, -0.08)
	_b(g, "enamel:grey", x1 - 0.45, 0.24, -0.25, x1 - 0.1, 0.55, 0.1)
	_b(g, "cloth:red", x1 - 0.42, 0.55, -0.2, x1 - 0.14, 0.6, 0.05)
