class_name MarineKit
extends RefCounted
## 0.2.85: boat ramps, jetties and marina pontoons, built in the Forge from two clicks (the shore end, then out over
## the water). Each comes out as one mesh with four surfaces (concrete, timber and paint, galvanised steel, the lamp
## glass) and one trimesh to collide with, so a whole ramp with its pontoon, lights, sign, fish-cleaning table and
## car park costs four draw calls.
##
## Kinds:
##   ramp     a grooved concrete ramp from the car park down under the water, a floating pontoon alongside on a
##            hinged gangway, rock armour down both sides, lights, the sign, a fish-cleaning table with its roof, a
##            tap and a bin, and a sealed car-and-trailer park behind it
##   jetty    a timber jetty on piles: headstocks, stringers, plank deck, bollards and cleats, lights, a ladder at the
##            end, a life buoy, a bench and a bin, rails if wanted, a T-head if wanted
##   pontoon  a floating marina walkway on a gangway, held by steel piles, with finger berths off one side, cleats,
##            power pedestals and low lights

const TIMBER := Color(0.42, 0.33, 0.24)
const DECK := Color(0.56, 0.46, 0.34)
const PILE := Color(0.33, 0.26, 0.19)
const PILE_WET := Color(0.16, 0.17, 0.12)
const CONC := Color(1.0, 1.0, 1.0)
const CONC_WET := Color(0.55, 0.62, 0.5)
const PONT := Color(0.66, 0.66, 0.63)
const GALV := Color(0.72, 0.74, 0.75)
const ALU := Color(0.8, 0.82, 0.83)
const RUBBER := Color(0.07, 0.07, 0.07)
const WHITE := Color(0.9, 0.9, 0.87)
const YELLOW := Color(0.95, 0.75, 0.08)
const BLUE := Color(0.08, 0.27, 0.58)
const GREEN := Color(0.12, 0.33, 0.2)
const ORANGE := Color(0.96, 0.38, 0.04)
const ROCK := Color(0.4, 0.38, 0.35)
const STAINLESS := Color(0.78, 0.79, 0.8)
const KINDS := [["Boat ramp", "ramp"], ["Timber jetty", "jetty"], ["Marina pontoon", "pontoon"]]

static var _mats := {}

var st := {}                          # surface -> SurfaceTool
var used := {}
var faces := PackedVector3Array()     # what you collide with
var labels := []                      # [local pos, yaw, text, pixel size, colour]
var blockers := []                    # [world x, z, yaw, w, d]: trees and grass keep off
var grade := []                       # [s0, s1, half width, y at s0, y at s1]: flat ground wanted (local frame)
var park := []                        # [s0, s1, half width]: sealed
var berths := []                      # 0.2.108: a pontoon's finger berths: [world centre, yaw a boat lies at (bow in)]
var org := Vector3.ZERO
var f := Vector3.FORWARD               # along, out over the water
var r := Vector3.RIGHT                 # across
var yaw := 0.0
var rng := RandomNumberGenerator.new()

static func mats(conc: Material) -> Dictionary:
	if _mats.is_empty():
		var vc: Material = IslandFeatures.kit_material()       # 0.2.122: timber, concrete, metal textures
		var me := StandardMaterial3D.new()
		me.vertex_color_use_as_albedo = true
		me.metallic = 0.75
		me.roughness = 0.4
		var gl := StandardMaterial3D.new()
		gl.albedo_color = Color(1.0, 0.95, 0.8)
		gl.emission_enabled = true
		gl.emission = Color(1.0, 0.86, 0.6)
		gl.emission_energy_multiplier = 1.5
		var cc: StandardMaterial3D
		if conc is StandardMaterial3D:
			cc = (conc as StandardMaterial3D).duplicate()
		else:
			cc = StandardMaterial3D.new()
			cc.albedo_color = Color(0.8, 0.79, 0.75)
		cc.vertex_color_use_as_albedo = true
		_mats = {"vc": vc, "metal": me, "glow": gl, "conc": cc}
	return _mats

func _init() -> void:
	for k in ["conc", "vc", "metal", "glow"]:
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		st[k] = s

# ------------------------------------------------------------------ the frame: s along, x across, y up (world height)
func P(s: float, x: float, y: float) -> Vector3:
	return f * s + r * x + Vector3(0, y, 0)

func W(s: float, x: float) -> Vector2:
	var p := org + f * s + r * x
	return Vector2(p.x, p.z)

func xf(s: float, x: float, y: float, turn := 0.0) -> Transform3D:
	var b := Basis(r, Vector3.UP, f)
	if turn != 0.0: b = b * Basis(Vector3.UP, turn)
	return Transform3D(b, P(s, x, y))

# ------------------------------------------------------------------ primitives
func tri(a: Vector3, b: Vector3, c: Vector3, n: Vector3, col: Color, s: String, solid: bool) -> void:
	if (b - a).cross(c - a).dot(n) > 0.0:
		var t := b; b = c; c = t
	var sf: SurfaceTool = st[s]
	used[s] = true
	for v in [a, b, c]:
		sf.set_color(col); sf.set_normal(n); sf.set_uv(Vector2(v.x, v.z)); sf.add_vertex(v)
	if solid: faces.append_array([a, b, c])

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color, s := "vc", solid := true, n := Vector3.ZERO) -> void:
	if n == Vector3.ZERO:
		n = (b - a).cross(d - a)
		if n.length_squared() < 1e-12: n = (c - b).cross(a - b)
		n = n.normalized()
		if n.y < -0.2: n = -n
	tri(a, b, c, n, col, s, solid)
	tri(a, c, d, n, col, s, solid)

## A box at t (centre), size sz, in t's frame
func box(t: Transform3D, sz: Vector3, col: Color, s := "vc", solid := true, bottom := false) -> void:
	var h := sz * 0.5
	var b := t.basis
	for ax in 3:
		for sg: float in [1.0, -1.0]:
			if ax == 1 and sg < 0.0 and not bottom: continue
			var n := Vector3.ZERO; n[ax] = sg
			var u := Vector3.ZERO; u[(ax + 1) % 3] = 1.0
			var v := Vector3.ZERO; v[(ax + 2) % 3] = 1.0
			var c := n * h[ax]
			var du := u * h[(ax + 1) % 3]; var dv := v * h[(ax + 2) % 3]
			var q := [c - du - dv, c + du - dv, c + du + dv, c - du + dv]
			var w := []
			for p: Vector3 in q: w.append(t * p)
			var nw := (b * n).normalized()
			tri(w[0], w[1], w[2], nw, col, s, solid)
			tri(w[0], w[2], w[3], nw, col, s, solid)

## A box in world-frame axes given its two ends along (for beams that slope)
func beam(p0: Vector3, p1: Vector3, wx: float, hy: float, col: Color, s := "vc", solid := true) -> void:
	var d := p1 - p0
	var L := d.length()
	if L < 0.001: return
	var z := d / L
	var x := Vector3.UP.cross(z)
	if x.length_squared() < 1e-6: x = r
	x = x.normalized()
	var y := z.cross(x).normalized()
	box(Transform3D(Basis(x, y, z), (p0 + p1) * 0.5), Vector3(wx, hy, L), col, s, solid, true)

func cyl(p0: Vector3, p1: Vector3, rad: float, col: Color, s := "vc", sides := 8, solid := true, cap := true) -> void:
	var ax := p1 - p0
	if ax.length_squared() < 1e-8: return
	var u := ax.normalized()
	var a := (Vector3.RIGHT if absf(u.x) < 0.9 else Vector3.FORWARD).cross(u).normalized()
	var b := u.cross(a)
	for i in sides:
		var t0 := TAU * i / sides; var t1 := TAU * (i + 1) / sides
		var o0 := (a * cos(t0) + b * sin(t0)) * rad
		var o1 := (a * cos(t1) + b * sin(t1)) * rad
		var n := (o0 + o1).normalized()
		tri(p0 + o0, p0 + o1, p1 + o1, n, col, s, solid)
		tri(p0 + o0, p1 + o1, p1 + o0, n, col, s, solid)
		if cap: tri(p1, p1 + o0, p1 + o1, u, col, s, false)

## Collision only
func solid_box(t: Transform3D, sz: Vector3) -> void:
	var h := sz * 0.5
	var c := []
	for i in 8: c.append(t * Vector3(h.x * (1 if i & 1 else -1), h.y * (1 if i & 2 else -1), h.z * (1 if i & 4 else -1)))
	for fc in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
		faces.append_array([c[fc[0]], c[fc[1]], c[fc[2]], c[fc[0]], c[fc[2]], c[fc[3]]])

# ------------------------------------------------------------------ furniture
func lamp_pole(s: float, x: float, y: float, h: float, arm: float, arm_dir: float) -> void:
	cyl(P(s, x, y - 0.2), P(s, x, y + h), 0.08, GALV, "metal", 8)
	if arm > 0.0:
		var e := P(s, x + arm * arm_dir, y + h + 0.25)
		beam(P(s, x, y + h - 0.05), e, 0.06, 0.06, GALV, "metal", false)
		box(Transform3D(Basis(r, Vector3.UP, f), e + Vector3(0, -0.08, 0)), Vector3(0.7, 0.14, 0.32), STEEL_DARK(), "metal", false)
		box(Transform3D(Basis(r, Vector3.UP, f), e + Vector3(0, -0.17, 0)), Vector3(0.55, 0.04, 0.24), WHITE, "glow", false, true)
	else:
		box(xf(s, x, y + h + 0.15), Vector3(0.32, 0.3, 0.32), WHITE, "glow", false)
		box(xf(s, x, y + h + 0.34), Vector3(0.42, 0.08, 0.42), STEEL_DARK(), "metal", false)

static func STEEL_DARK() -> Color: return Color(0.22, 0.23, 0.24)

func bollard(s: float, x: float, y: float, col := YELLOW) -> void:
	cyl(P(s, x, y - 0.3), P(s, x, y + 0.95), 0.11, col, "vc", 8)

func timber_bollard(s: float, x: float, y: float) -> void:
	box(xf(s, x, y + 0.3), Vector3(0.26, 0.6, 0.26), TIMBER)
	box(xf(s, x, y + 0.62), Vector3(0.3, 0.04, 0.3), Color(0.3, 0.3, 0.3), "metal", false)

func cleat(s: float, x: float, y: float, turn := 0.0) -> void:
	var t := xf(s, x, y + 0.06, turn)
	box(t, Vector3(0.08, 0.12, 0.1), GALV, "metal", false)
	box(t.translated_local(Vector3(0, 0.07, 0)), Vector3(0.06, 0.04, 0.38), GALV, "metal", false)

func bin(s: float, x: float, y: float) -> void:
	box(xf(s, x, y + 0.5), Vector3(0.58, 1.0, 0.7), GREEN)
	box(xf(s, x, y + 1.03), Vector3(0.62, 0.06, 0.74), YELLOW, "vc", false)

func tap(s: float, x: float, y: float) -> void:
	box(xf(s, x, y + 0.5), Vector3(0.12, 1.0, 0.12), BLUE, "vc", false)
	cyl(P(s, x, y + 0.8) + f * 0.06, P(s, x, y + 0.8) + f * 0.2, 0.025, GALV, "metal", 6, false)

func signboard(s: float, x: float, y: float, text: String, w := 2.4, h := 1.3, col := BLUE, turn := PI) -> void:
	for sx: float in [-w * 0.4, w * 0.4]:
		var p := xf(s, x, y, turn).translated_local(Vector3(sx, 0, 0))
		cyl(p.origin + Vector3(0, -0.3, 0), p.origin + Vector3(0, 1.4 + h, 0), 0.05, GALV, "metal", 6)
	var t := xf(s, x, y + 1.4 + h * 0.5, turn)
	box(t, Vector3(w, h, 0.05), col, "vc", false)
	labels.append([t.origin + t.basis.z * 0.03, yaw + turn, text, 0.0042 * w / 2.4, Color.WHITE])

func fish_table(s: float, x: float, y: float, roofed := true, turn := 0.0) -> void:
	var t := xf(s, x, y, turn)
	box(t.translated_local(Vector3(0, 0.93, 0)), Vector3(2.4, 0.06, 0.8), STAINLESS, "metal")
	box(t.translated_local(Vector3(0, 0.96, -0.36)), Vector3(2.4, 0.2, 0.05), STAINLESS, "metal", false)
	for lx: float in [-1.1, 1.1]:
		for lz: float in [-0.32, 0.32]:
			box(t.translated_local(Vector3(lx, 0.45, lz)), Vector3(0.05, 0.9, 0.05), STAINLESS, "metal", false)
	cyl(t * Vector3(0.6, 0.96, -0.36), t * Vector3(0.6, 1.3, -0.36), 0.02, GALV, "metal", 6, false)
	cyl(t * Vector3(0.6, 1.3, -0.36), t * Vector3(0.6, 1.3, -0.2), 0.02, GALV, "metal", 6, false)
	if roofed:
		for lx: float in [-1.5, 1.5]:
			for lz: float in [-1.1, 1.1]:
				box(t.translated_local(Vector3(lx, 1.3, lz)), Vector3(0.09, 2.6 + (0.15 if lz < 0 else 0.0), 0.09), GALV, "metal")
		var roof := t.translated_local(Vector3(0, 2.68, 0))
		roof.basis = roof.basis * Basis(Vector3.RIGHT, -0.06)
		box(roof, Vector3(3.6, 0.06, 2.8), Color(0.55, 0.62, 0.58), "metal", false, true)

func bowser(s: float, x: float, y: float, turn := 0.0) -> void:
	var t := xf(s, x, y, turn)
	box(t.translated_local(Vector3(0, 0.1, 0)), Vector3(1.0, 0.2, 0.7), CONC * 0.7, "conc")
	box(t.translated_local(Vector3(0, 1.0, 0)), Vector3(0.8, 1.6, 0.5), WHITE)
	box(t.translated_local(Vector3(0, 1.9, 0)), Vector3(0.84, 0.22, 0.54), Color(0.8, 0.08, 0.06), "vc", false)
	box(t.translated_local(Vector3(0, 1.35, 0.26)), Vector3(0.5, 0.35, 0.02), Color(0.05, 0.06, 0.07), "vc", false)
	box(t.translated_local(Vector3(0.33, 0.95, 0.27)), Vector3(0.1, 0.25, 0.08), STEEL_DARK(), "metal", false)
	cyl(t * Vector3(0.33, 0.85, 0.3), t * Vector3(0.45, 0.2, 0.55), 0.025, RUBBER, "vc", 6, false)
	cyl(t * Vector3(0.45, 0.2, 0.55), t * Vector3(0.1, 0.05, 0.75), 0.025, RUBBER, "vc", 6, false)
	labels.append([t * Vector3(0, 1.9, 0.28), yaw + turn, "MARINE FUEL", 0.004, Color.WHITE])

func life_buoy(s: float, x: float, y: float, turn := 0.0) -> void:
	var t := xf(s, x, y, turn)
	box(t.translated_local(Vector3(0, 0.8, 0)), Vector3(0.1, 1.6, 0.1), WHITE)
	box(t.translated_local(Vector3(0, 1.1, 0.08)), Vector3(0.8, 0.9, 0.04), Color(0.85, 0.1, 0.08), "vc", false)
	for i in 8:
		var a0 := TAU * i / 8.0; var a1 := TAU * (i + 1) / 8.0
		var c := Vector3(0, 1.15, 0.14)
		beam(t * (c + Vector3(cos(a0), sin(a0), 0) * 0.28), t * (c + Vector3(cos(a1), sin(a1), 0) * 0.28), 0.1, 0.1, ORANGE if i % 2 == 0 else WHITE, "vc", false)

func rock(s: float, x: float, y: float, sz: float) -> void:
	var t := xf(s, x, y, rng.randf() * TAU)
	t.basis = t.basis * Basis(Vector3(rng.randf() - 0.5, 0, rng.randf() - 0.5).normalized() if rng.randf() > 0.2 else Vector3.RIGHT, rng.randf_range(-0.4, 0.4))
	box(t, Vector3(sz * rng.randf_range(0.8, 1.3), sz * rng.randf_range(0.6, 0.9), sz * rng.randf_range(0.8, 1.2)), ROCK * rng.randf_range(0.75, 1.15), "vc", false)

# ------------------------------------------------------------------ the kinds
## a: the shore end (on the ground), b: out over the water. water: the water's height there. hfn(x, z): the ground.
## o: lanes (ramps), width / rails / thead (jetties), fingers (pontoons), pontoon / park (ramps), seed.
static func build(kind: String, a: Vector3, b: Vector3, o: Dictionary, water: float, hfn: Callable) -> MarineKit:
	var k := MarineKit.new()
	k.rng.seed = int(o.get("seed", 1))
	k.org = Vector3(a.x, 0, a.z)
	var d := Vector3(b.x - a.x, 0, b.z - a.z)
	k.f = d.normalized() if d.length() > 0.01 else Vector3.FORWARD
	k.r = Vector3.UP.cross(k.f).normalized()
	k.yaw = atan2(k.f.x, k.f.z)
	var L := d.length()
	match kind:
		"ramp": k._ramp(a, L, o, water, hfn)
		"jetty": k._jetty(a, L, o, water, hfn)
		"pontoon": k._pontoon(a, L, o, water, hfn)
	return k

func gh(s: float, x: float, hfn: Callable) -> float:
	var w := W(s, x)
	return float(hfn.call(w.x, w.y))

func _block(s0: float, s1: float, hw: float) -> void:
	var s := s0
	while s < s1 - 0.01:
		var e := minf(s + 20.0, s1)
		var c := W((s + e) * 0.5, 0.0)
		blockers.append([c.x, c.y, yaw, hw * 2.0, e - s])
		s = e

## Ramp: profile and grading are worked out here; the ground is graded by the Forge (grade / park), then the
## furniture placed on it with ramp_furniture()
func _ramp(a: Vector3, L: float, o: Dictionary, water: float, hfn: Callable) -> void:
	L = maxf(L, 10.0)
	var lanes := clampi(int(o.get("lanes", 1)), 1, 3)
	var hw := 2.1 * lanes
	# the toe always 1.6 m under the water; no steeper than 1 in 6, so a high bank gets a cutting
	var y1 := water - 1.6
	var y0 := clampf(a.y, water + 0.45, y1 + 0.16 * L)
	var g := (y0 - y1) / L
	o["_y0"] = y0; o["_g"] = g; o["_L"] = L; o["_hw"] = hw; o["_cut"] = a.y - y0
	# the slab: an apron at the top, then the grooved slope (every groove a strip; weed-green below the tide line)
	var sl := func(s: float) -> float: return y0 if s <= 0.0 else y0 - g * s
	var aw := hw + 1.5
	quad(P(-6.0, -aw, y0), P(-6.0, aw, y0), P(0.0, aw, y0), P(0.0, -aw, y0), CONC, "conc")
	var s := 0.0
	var i := 0
	while s < L - 0.001:
		var e := minf(s + 0.3, L)
		var ys: float = sl.call(s); var ye: float = sl.call(e)
		var c := CONC if (ys + ye) * 0.5 > water + 0.25 else CONC_WET
		if i % 2 == 1: c = c * 0.86
		quad(P(s, -hw, ys), P(s, hw, ys), P(e, hw, ye), P(e, -hw, ye), c, "conc")
		s = e
		i += 1
	# the slab's edges, deep enough that the 5 m ground never shows a gap under them
	for side: float in [-1.0, 1.0]:
		var xs := hw * side
		quad(P(0.0, xs, y0), P(L, xs, y0 - g * L), P(L, xs, y0 - g * L - 1.2), P(0.0, xs, y0 - 1.2), CONC * 0.8, "conc", true, r * side)
		quad(P(-6.0, aw * side, y0), P(0.0, aw * side, y0), P(0.0, aw * side, y0 - 1.0), P(-6.0, aw * side, y0 - 1.0), CONC * 0.8, "conc", true, r * side)
	quad(P(L, -hw, y1), P(L, hw, y1), P(L, hw, y1 - 1.2), P(L, -hw, y1 - 1.2), CONC * 0.8, "conc", true, f)
	# the ground: flat at the slab's underside out to a cell beyond it, the apron and car park at the top
	grade.append([-6.0, 0.0, hw + 5.5, y0 - 0.05, y0 - 0.05])
	grade.append([0.0, L + 2.0, hw + 5.5, y0 - 0.3, y0 - g * (L + 2.0) - 0.3])
	if bool(o.get("park", true)):
		var ph := maxf(hw + 5.0, 10.0)
		grade.append([-36.0, -6.0, ph + 4.0, y0 - 0.04, y0 - 0.04])
		park.append([-34.0, -6.5, ph])
	_block(-36.0, L + 6.0, hw + 9.0)

func ramp_furniture(o: Dictionary, water: float, hfn: Callable) -> void:
	var y0: float = o._y0; var g: float = o._g; var L: float = o._L; var hw: float = o._hw
	var side := 1.0                       # the pontoon's side; the furniture's on the other
	# rock armour down both sides of the slope
	var s := 1.0
	while s < L:
		for sd: float in [-1.0, 1.0]:
			if sd == side and bool(o.get("pontoon", true)) and s > 2.0: continue
			var x := (hw + 0.7 + rng.randf() * 0.6) * sd
			rock(s, x, y0 - g * s - 0.25, rng.randf_range(0.7, 1.2))
		s += rng.randf_range(0.9, 1.4)
	# bollards along the apron edge, the sign, lights, the fish-cleaning table, a tap and a bin
	var aw := hw + 1.5
	for bs: float in [-5.5, -3.5, -1.5]:
		bollard(bs, -(aw + 0.3), y0)
		bollard(bs, aw + 0.3, y0)
	signboard(-8.0, -(aw + 2.5), gh(-8.0, -(aw + 2.5), hfn), "PUBLIC BOAT RAMP\n4 KNOTS · NO WASH\nNO PARKING ON RAMP", 2.6, 1.4)
	lamp_pole(-2.0, -(aw + 0.9), y0, 8.0, 2.4, 1.0)
	if hw > 3.0: lamp_pole(-2.0, aw + 0.9, y0, 8.0, 2.4, -1.0)
	var fx := -(aw + 6.5)
	fish_table(-10.0, fx, gh(-10.0, fx, hfn), true, PI * 0.5)
	bin(-13.0, fx + 1.0, gh(-13.0, fx + 1.0, hfn))
	tap(-1.0, -(aw + 1.6), y0)
	# the pontoon, on a hinged gangway from an abutment where the slope meets the water
	if bool(o.get("pontoon", true)):
		var pw := 2.0
		var px := (hw + 0.5 + pw * 0.5) * side
		var yd := water + 0.42
		var sg := clampf((y0 - (water + 1.0)) / maxf(g, 0.01), 0.0, L * 0.6)
		var ya := y0 - g * sg
		var ab0 := P(sg - 1.2, px, ya)
		box(Transform3D(Basis(r, Vector3.UP, f), ab0 + Vector3(0, -0.6, 0)), Vector3(pw + 0.3, 1.2, 2.4), CONC * 0.9, "conc")
		var gl := clampf(absf(ya - yd) / 0.22, 4.0, 10.0)
		var g0 := P(sg, px, ya); var g1 := P(sg + gl, px, yd)
		beam(g0, g1, pw - 0.2, 0.1, ALU, "metal")
		for sx: float in [-1.0, 1.0]:
			var off := r * (pw * 0.5 - 0.12) * sx
			beam(g0 + off + Vector3(0, 0.95, 0), g1 + off + Vector3(0, 0.95, 0), 0.05, 0.05, ALU, "metal", false)
			for t in 5:
				var q := g0.lerp(g1, t / 4.0) + off
				cyl(q, q + Vector3(0, 0.95, 0), 0.025, ALU, "metal", 6, false)
		var p0 := sg + gl
		var p1 := maxf(L + 4.0, p0 + 8.0)
		var sm := p0
		while sm < p1 - 0.01:
			var e := minf(sm + 4.0, p1)
			box(xf((sm + e) * 0.5, px, yd - 0.25), Vector3(pw, 0.5, e - sm - 0.04), PONT, "conc", true, true)
			sm = e
		for sx: float in [-1.0, 1.0]:
			beam(P(p0, px + (pw * 0.5 + 0.05) * sx, yd - 0.12), P(p1, px + (pw * 0.5 + 0.05) * sx, yd - 0.12), 0.1, 0.16, RUBBER, "vc", false)
		var c := p0 + 1.5
		while c < p1 - 0.5:
			cleat(c, px + (pw * 0.5 - 0.15) * side, yd)
			c += 4.0
		for ps: float in [p0 + 2.0, (p0 + p1) * 0.5, p1 - 1.0]:
			var x := px + (pw * 0.5 + 0.35) * side
			var gb := gh(ps, x, hfn)
			cyl(P(ps, x, minf(gb, water) - 1.0), P(ps, x, water + 3.4), 0.2, GALV, "metal", 10)
			cyl(P(ps, x, water + 3.4), P(ps, x, water + 3.6), 0.21, YELLOW, "vc", 10, false)
			box(xf(ps, x - 0.05 * side, yd - 0.1), Vector3(0.65, 0.3, 0.65), STEEL_DARK(), "metal", false)
		lamp_pole(p1 - 1.0, px - (pw * 0.5 - 0.2) * side, yd, 3.2, 0.0, 0.0)

func _jetty(a: Vector3, L: float, o: Dictionary, water: float, hfn: Callable) -> void:
	L = maxf(L, 6.0)
	var Wd: float = clampf(float(o.get("width", 2.4)), 1.5, 6.0)
	var hw := Wd * 0.5
	var yd := maxf(water + 1.3, a.y + 0.05)
	var thead := bool(o.get("thead", false))
	var head_l := 4.0 if thead else 0.0
	var head_w := maxf(8.0, Wd + 4.0)
	var S := L + head_l
	# piles in pairs every 3 m, the outer ones up past the deck as mooring piles
	var n := maxi(2, ceili(L / 3.0))
	var sp := L / n
	var pile := func(s: float, x: float, tall: bool) -> void:
		var gb := gh(s, x, hfn)
		var bot := gb - 0.8
		var top := yd - 0.3 + (1.1 if tall else 0.0)
		if bot < water - 0.3:
			cyl(P(s, x, bot), P(s, x, water - 0.3), 0.17, PILE_WET, "vc", 8, true, false)
			cyl(P(s, x, water - 0.3), P(s, x, top), 0.16, PILE, "vc", 8)
		else:
			cyl(P(s, x, bot), P(s, x, top), 0.16, PILE, "vc", 8)
		if tall: cyl(P(s, x, top), P(s, x, top + 0.04), 0.17, WHITE, "vc", 8, false)
	for i in n + 1:
		var s := sp * i
		for sx: float in [-1.0, 1.0]:
			pile.call(s, (hw - 0.12) * sx, i == n and not thead)
		box(xf(s, 0, yd - 0.42), Vector3(Wd + 0.3, 0.25, 0.25), TIMBER, "vc", false, true)
	if thead:
		for hs: float in [L + 2.0, L + 4.0]:
			for hx: float in [-head_w * 0.5 + 0.12, -hw + 0.12, hw - 0.12, head_w * 0.5 - 0.12]:
				pile.call(hs, hx, hs > L + 3.0 and absf(hx) > hw)
			box(xf(hs, 0, yd - 0.42), Vector3(head_w + 0.3, 0.25, 0.25), TIMBER, "vc", false, true)
	# stringers, the plank deck (collision as one slab), fascia boards
	for sx: float in [-0.85, 0.0, 0.85]:
		box(xf(L * 0.5, (hw - 0.15) * sx, yd - 0.175), Vector3(0.12, 0.25, L), TIMBER, "vc", false, true)
	var s := 0.0
	while s < S - 0.001:
		var e := minf(s + 0.15, S)
		var half := head_w * 0.5 if s >= L - 0.001 else hw
		var c := DECK * rng.randf_range(0.86, 1.08)
		quad(P(s + 0.005, -half, yd), P(s + 0.005, half, yd), P(e - 0.005, half, yd), P(e - 0.005, -half, yd), c, "vc", false, Vector3.UP)
		s = e
	solid_box(xf(L * 0.5, 0, yd - 0.15), Vector3(Wd, 0.3, L))
	if thead:
		for hx: float in [-0.75, 0.0, 0.75]:
			box(xf(L + 2.0, (head_w * 0.5 - 0.15) * hx, yd - 0.175), Vector3(0.12, 0.25, 4.0), TIMBER, "vc", false, true)
		solid_box(xf(L + 2.0, 0, yd - 0.15), Vector3(head_w, 0.3, 4.0))
	for sx: float in [-1.0, 1.0]:
		box(xf(L * 0.5, (hw + 0.02) * sx, yd - 0.14), Vector3(0.04, 0.26, L), TIMBER * 0.85, "vc", false, true)
		if thead:
			box(xf(L + 2.0, (head_w * 0.5 + 0.02) * sx, yd - 0.14), Vector3(0.04, 0.26, 4.0), TIMBER * 0.85, "vc", false, true)
	# the shore end: a concrete abutment, steps up to it if the deck's above the ground
	var ga := gh(-0.75, 0, hfn)
	box(xf(-0.75, 0, (yd + ga - 0.6) * 0.5), Vector3(Wd + 0.6, yd - ga + 0.6, 1.5), CONC, "conc", true)
	var rise := yd - a.y
	if rise > 0.25:
		var nst := ceili(rise / 0.18)
		for j in nst:
			var top := yd - (j + 1) * rise / nst
			box(xf(-1.5 - 0.3 * j - 0.15, 0, (top + a.y - 0.4) * 0.5), Vector3(Wd, top - a.y + 0.4, 0.3), CONC, "conc", true)
	# rails (with a gap near the end both sides to step on and off boats)
	var end_gap := Vector2(L - 6.0, L - 2.5)
	if bool(o.get("rails", false)):
		for sx: float in [-1.0, 1.0]:
			var x := (hw - 0.06) * sx
			for seg in [[0.0, end_gap.x], [end_gap.y, L]]:
				var a0: float = maxf(float(seg[0]), 0.0); var a1: float = float(seg[1])
				if a1 - a0 < 1.0: continue
				var m := ceili((a1 - a0) / 2.0)
				for j in m + 1:
					var ps := a0 + (a1 - a0) * j / m
					box(xf(ps, x, yd + 0.5), Vector3(0.08, 1.0, 0.08), GALV, "metal")
				for hy: float in [0.5, 1.0]:
					beam(P(a0, x, yd + hy), P(a1, x, yd + hy), 0.05, 0.05, GALV, "metal")
	# bollards and cleats along the edges, lamps every 15 m, a ladder, a life buoy, bench, bin, sign
	var bs := 4.0
	while bs < S - 1.0:
		for sx: float in [-1.0, 1.0]:
			var half := head_w * 0.5 if bs >= L else hw
			if not bool(o.get("rails", false)) or (bs > end_gap.x and bs < end_gap.y) or bs >= L:
				timber_bollard(bs, (half - 0.18) * sx, yd)
				cleat(bs + 1.5, (half - 0.12) * sx, yd)
		bs += 6.0
	var ls := 7.5
	var lside := 1.0
	while ls < S:
		var half := head_w * 0.5 if ls >= L else hw
		lamp_pole(ls, (half - 0.2) * lside, yd, 3.4, 0.0, 0.0)
		lside = -lside
		ls += 15.0
	var lx := hw + 0.12
	if thead: lx = head_w * 0.5 + 0.12
	var lad_s := S - 1.5
	for off: float in [-0.25, 0.25]:
		cyl(P(lad_s + off, lx, water - 1.4), P(lad_s + off, lx, yd + 0.9), 0.025, GALV, "metal", 6, false)
	var ry := water - 1.2
	while ry < yd:
		cyl(P(lad_s - 0.25, lx, ry), P(lad_s + 0.25, lx, ry), 0.018, GALV, "metal", 6, false)
		ry += 0.3
	life_buoy(clampf(L * 0.5, 2.0, L), -(hw - 0.15), yd, PI * 0.5)
	fish_table(S - 1.3, -(hw if not thead else head_w * 0.5) + 0.55, yd, false, PI * 0.5)
	bin(1.5, hw - 0.45, yd)
	if thead: bowser(L + 2.0, head_w * 0.5 - 1.2, yd, -PI * 0.5)
	signboard(-2.6, hw + 1.2, a.y, "NO DIVING\nNO JUMPING\nFISHING OK", 1.6, 1.0, Color(0.75, 0.08, 0.06))
	_block(-3.0, S + 1.0, maxf(head_w if thead else Wd, Wd) * 0.5 + 1.5)

func _pontoon(a: Vector3, L: float, o: Dictionary, water: float, hfn: Callable) -> void:
	L = maxf(L, 10.0)
	var pw := 2.4
	var yd := water + 0.45
	var ya := maxf(a.y, water + 0.6)
	# the abutment and the gangway (hinged at the shore, resting on the pontoon)
	box(xf(-0.6, 0, ya - 0.5), Vector3(pw + 0.6, 1.0, 1.2), CONC, "conc")
	var gl := clampf(absf(ya - yd) / 0.22, 5.0, 14.0)
	gl = minf(gl, L - 6.0)
	var g0 := P(0.0, 0, ya); var g1 := P(gl, 0, yd)
	beam(g0, g1, 1.4, 0.1, ALU, "metal")
	for sx: float in [-1.0, 1.0]:
		var off := r * 0.66 * sx
		beam(g0 + off + Vector3(0, 1.0, 0), g1 + off + Vector3(0, 1.0, 0), 0.05, 0.05, ALU, "metal", false)
		beam(g0 + off + Vector3(0, 0.5, 0), g1 + off + Vector3(0, 0.5, 0), 0.04, 0.04, ALU, "metal", false)
		for t in 6:
			var q := g0.lerp(g1, t / 5.0) + off
			cyl(q, q + Vector3(0, 1.0, 0), 0.025, ALU, "metal", 6, false)
	# the walkway: 6 m units with rubber fenders
	var s := gl
	while s < L - 0.01:
		var e := minf(s + 6.0, L)
		box(xf((s + e) * 0.5, 0, yd - 0.3), Vector3(pw, 0.6, e - s - 0.05), PONT, "conc", true, true)
		s = e
	for sx: float in [-1.0, 1.0]:
		beam(P(gl, (pw * 0.5 + 0.05) * sx, yd - 0.15), P(L, (pw * 0.5 + 0.05) * sx, yd - 0.15), 0.1, 0.18, RUBBER, "vc", false)
	box(xf(L + 0.05, 0, yd - 0.15), Vector3(pw + 0.2, 0.18, 0.1), RUBBER, "vc", false)
	# finger berths off the right side, every 7 m, 8 m long; a pile at each finger's end
	var nf := clampi(int(o.get("fingers", 4)), 0, 20)
	var fs := gl + 5.0
	var made := 0
	while made < nf and fs < L - 1.0:
		var fl := 8.0
		box(xf(fs, pw * 0.5 + fl * 0.5, yd - 0.3), Vector3(fl, 0.6, 1.0), PONT, "conc", true, true)
		if fs + 7.0 < L - 1.0:
			var bc := org + P(fs + 3.5, pw * 0.5 + 4.4, water)
			berths.append([bc, atan2(-r.x, -r.z)])
		for sz: float in [-1.0, 1.0]:
			beam(P(fs + 0.55 * sz, pw * 0.5, yd - 0.15), P(fs + 0.55 * sz, pw * 0.5 + fl, yd - 0.15), 0.1, 0.18, RUBBER, "vc", false)
		for cx: float in [pw * 0.5 + 2.5, pw * 0.5 + fl - 0.6]:
			for sz: float in [-1.0, 1.0]:
				cleat(fs + 0.38 * sz, cx, yd, PI * 0.5)
		var px := pw * 0.5 + fl + 0.45
		var gb := gh(fs, px, hfn)
		cyl(P(fs, px, minf(gb, water) - 1.0), P(fs, px, water + 3.8), 0.2, GALV, "metal", 10)
		cyl(P(fs, px, water + 3.8), P(fs, px, water + 4.0), 0.21, WHITE, "vc", 10, false)
		# a power and water pedestal at the root of each finger
		box(xf(fs, pw * 0.5 - 0.3, yd + 0.55), Vector3(0.3, 1.1, 0.3), WHITE, "vc")
		box(xf(fs, pw * 0.5 - 0.3, yd + 0.85), Vector3(0.31, 0.12, 0.31), BLUE, "vc", false)
		box(xf(fs, pw * 0.5 - 0.3, yd + 1.14), Vector3(0.22, 0.06, 0.22), WHITE, "glow", false)
		fs += 7.0
		made += 1
	# piles down the walkway's left side, cleats both sides, low lights
	var ps := gl + 2.0
	while ps < L:
		var x := -(pw * 0.5 + 0.45)
		var gb := gh(ps, x, hfn)
		cyl(P(ps, x, minf(gb, water) - 1.0), P(ps, x, water + 3.8), 0.22, GALV, "metal", 10)
		cyl(P(ps, x, water + 3.8), P(ps, x, water + 4.0), 0.23, WHITE, "vc", 10, false)
		box(xf(ps, x + 0.05, yd - 0.1), Vector3(0.7, 0.3, 0.7), STEEL_DARK(), "metal", false)
		ps += 12.0
	var c := gl + 3.5
	while c < L - 0.5:
		cleat(c, -(pw * 0.5 - 0.15), yd)
		c += 3.5
	var lt := gl + 1.0
	while lt < L:
		box(xf(lt, -(pw * 0.5 - 0.2), yd + 0.45), Vector3(0.16, 0.9, 0.16), STEEL_DARK(), "metal", false)
		box(xf(lt, -(pw * 0.5 - 0.2), yd + 0.95), Vector3(0.18, 0.12, 0.18), WHITE, "glow", false)
		lt += 10.0
	life_buoy(gl + 1.5, pw * 0.5 - 0.15, yd, -PI * 0.5)
	if bool(o.get("fuel", true)): bowser(L - 1.5, -(pw * 0.5 - 0.55), yd, PI * 0.5)
	bin(-2.2, pw * 0.5 + 0.8, float(hfn.call(W(-2.2, pw * 0.5 + 0.8).x, W(-2.2, pw * 0.5 + 0.8).y)))
	signboard(-2.4, -(pw * 0.5 + 1.2), float(hfn.call(W(-2.4, -(pw * 0.5 + 1.2)).x, W(-2.4, -(pw * 0.5 + 1.2)).y)), "MARINA\nPRIVATE BERTHS\n4 KNOTS", 1.8, 1.1)
	_block(-3.0, L + 1.0, pw * 0.5 + 10.0)

# ------------------------------------------------------------------ out
## The mesh, the collision and the signs' lettering, under one node placed at org
func node(conc: Material, draw_dist := 900.0) -> Node3D:
	var m := mats(conc)
	var am := ArrayMesh.new()
	for k in ["conc", "vc", "metal", "glow"]:
		if not used.has(k): continue
		var sf: SurfaceTool = st[k]
		sf.commit(am)
		am.surface_set_material(am.get_surface_count() - 1, m[k])
	var root := Node3D.new()
	root.name = "ForgeMarine"
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.visibility_range_end = draw_dist
	root.add_child(mi)
	if faces.size() > 0:
		var sb := StaticBody3D.new()
		sb.add_to_group("road")
		var cs := CollisionShape3D.new()
		var cps := ConcavePolygonShape3D.new()
		cps.backface_collision = true
		cps.set_faces(faces)
		cs.shape = cps
		sb.add_child(cs)
		root.add_child(sb)
	for l in labels:
		var lb := Label3D.new()
		lb.text = l[2]
		lb.pixel_size = float(l[3])
		lb.font_size = 64
		lb.outline_size = 0
		lb.modulate = l[4]
		lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lb.position = l[0]
		lb.rotation.y = float(l[1])
		lb.visibility_range_end = 120.0
		root.add_child(lb)
	return root
