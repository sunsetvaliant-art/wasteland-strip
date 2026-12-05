class_name ShopFit
extends RefCounted
## 0.2.111: main-street shops fitted out the way a store planner would. Each shop's format comes from its name (a
## FISH AND CHIPS, a BAKERY, a PHARMACY, the IGA...) or its kind, and gets its own plan:
##   * the first couple of metres inside the door kept clear (the decompression zone), the counter next to the door so
##     whoever's on it can see who walks in, the impulse stuff (lollies, ice cream, the spinner) beside it
##   * the destination stock (milk and drinks fridges, the dispensary, the paint) on the back wall, so people walk the
##     length of the shop past everything else
##   * wall shelving down both side walls, gondolas down the middle running front to back, aisles 1.1 m or more
##   * food shops split in three: the customers' side at the front (menu board, drinks fridge, a window bench), the
##     service counter across the shop with a flip-top gap at one end for the staff, and the kitchen line along the
##     back wall behind it (fryers under a canopy, a pizza oven, prep benches, the sink, the freezer)
## Every fixture is built here from boxes and merged into the building's one fixtures mesh (BuildProps batches), so a
## fitted-out shop costs triangles, not draw calls. The shelves, counters and fridges are loot containers of the
## shop's kind. BuildProps.furnish calls fit() for a main-street shop's shop room.

## key: [width (x), depth (z), height, container]: front at +z, built centred, bottom at y = 0
const FIX := {
	# counters
	"sf_counter": [1.8, 0.7, 1.0, "till"], "sf_counter_plain": [1.2, 0.7, 1.0, ""], "sf_servo": [3.0, 0.8, 1.05, "till"],
	"sf_cafe": [2.4, 0.75, 1.05, "till"], "sf_teller": [3.0, 0.8, 1.9, "bank"], "sf_dispensary": [2.4, 0.75, 1.05, "chemist"],
	# food: displays and the kitchen
	"sf_bainmarie": [1.6, 0.8, 1.35, "grocer"], "sf_bakecase": [1.8, 0.8, 1.25, "grocer"], "sf_meatcase": [1.8, 0.9, 1.2, "grocer"],
	"sf_gelatocase": [1.8, 0.85, 1.25, "grocer"], "sf_cakecase": [1.0, 0.7, 1.35, "grocer"], "sf_fryers": [2.4, 0.85, 2.5, "kitchen"],
	"sf_prep": [1.5, 0.7, 0.92, "kitchen"], "sf_sink": [1.2, 0.65, 0.92, ""], "sf_freezer": [1.4, 0.7, 0.88, "fridge"],
	"sf_icecream": [1.4, 0.7, 0.9, "grocer"], "sf_oven": [1.4, 1.0, 1.7, "kitchen"], "sf_pizzaprep": [1.8, 0.8, 1.0, "fridge"],
	"sf_breadrack": [1.2, 0.45, 1.9, "grocer"], "sf_block": [0.9, 0.7, 0.9, ""], "sf_coolroom": [1.1, 0.15, 2.1, ""],
	"sf_coffee": [1.4, 0.6, 1.6, "kitchen"], "sf_menu": [2.2, 0.06, 0.75, ""], "sf_fridge": [0.75, 0.75, 2.0, "grocer"],
	"sf_produce": [1.8, 1.1, 0.9, "grocer"], "sf_producewall": [1.8, 0.6, 1.2, "grocer"], "sf_cartons": [1.2, 0.8, 1.0, "pub"],
	# wall shelving, 1.2 m modules: what's on them says what shop it is
	"sf_shelf_groc": [1.2, 0.45, 2.1, "grocer"], "sf_shelf_chem": [1.2, 0.45, 2.1, "chemist"], "sf_shelf_hard": [1.2, 0.45, 2.1, "hardware"],
	"sf_shelf_news": [1.2, 0.45, 2.0, "newsagent"], "sf_shelf_book": [1.2, 0.4, 2.0, "bookshelf"], "sf_shelf_wine": [1.2, 0.45, 2.0, "pub"],
	"sf_shelf_tackle": [1.2, 0.4, 2.1, "sports"], "sf_shelf_auto": [1.2, 0.45, 2.0, "servo_shelf"], "sf_shelf_gen": [1.2, 0.45, 2.0, "general"],
	"sf_shelf_cloth": [1.2, 0.55, 2.0, "clothes"], "sf_shelf_paint": [1.2, 0.5, 2.1, "hardware"], "sf_smokes": [1.8, 0.35, 1.9, "servo_shelf"],
	# gondolas (both sides), 1.2 m modules run end to end down the shop
	"sf_gond_groc": [1.2, 0.9, 1.5, "grocer"], "sf_gond_chem": [1.2, 0.9, 1.4, "chemist"], "sf_gond_hard": [1.2, 0.9, 1.6, "hardware"],
	"sf_gond_gen": [1.2, 0.9, 1.5, "general"], "sf_gond_book": [1.2, 0.8, 1.4, "bookshelf"], "sf_gond_auto": [1.2, 0.9, 1.5, "servo_shelf"],
	# clothes, hair, sport
	"sf_rack4": [1.2, 1.2, 1.4, "clothes"], "sf_change": [1.2, 1.2, 2.1, ""], "sf_hair": [1.0, 0.5, 1.9, ""], "sf_barberchair": [0.65, 0.75, 1.05, ""],
	"sf_basin": [0.7, 0.6, 1.0, ""], "sf_boards": [2.4, 0.6, 2.2, "sports"], "sf_rods": [1.2, 0.3, 2.0, "sports"],
	# furniture
	"sf_table": [0.75, 0.75, 0.75, ""], "sf_cafechair": [0.42, 0.45, 0.86, ""], "sf_stool": [0.38, 0.38, 0.75, ""], "sf_ledge": [2.0, 0.4, 1.05, ""],
	"sf_chairs3": [1.7, 0.6, 0.85, ""], "sf_desk": [1.5, 0.75, 0.75, "office"], "sf_officechair": [0.55, 0.55, 0.95, ""],
	"sf_brochure": [0.5, 0.35, 1.5, ""], "sf_spinner": [0.5, 0.5, 1.7, "general"], "sf_bin": [0.4, 0.4, 0.8, ""], "sf_light": [1.25, 0.15, 0.07, ""],
}

## what the looking-at menu calls them ("Open the till")
const NICE := {"sf_counter": "till", "sf_servo": "till", "sf_cafe": "till", "sf_teller": "teller's drawer", "sf_dispensary": "dispensary",
	"sf_bainmarie": "hot food cabinet", "sf_bakecase": "bakery case", "sf_meatcase": "meat cabinet", "sf_gelatocase": "gelato cabinet",
	"sf_cakecase": "cake fridge", "sf_fryers": "fryers", "sf_prep": "prep bench", "sf_freezer": "freezer", "sf_icecream": "ice cream freezer",
	"sf_oven": "pizza oven", "sf_pizzaprep": "prep fridge", "sf_breadrack": "bread rack", "sf_coffee": "coffee station", "sf_fridge": "drinks fridge",
	"sf_produce": "produce table", "sf_producewall": "produce bins", "sf_cartons": "cartons", "sf_smokes": "tobacco cabinet",
	"sf_shelf_groc": "shelves", "sf_shelf_chem": "shelves", "sf_shelf_hard": "pegboard", "sf_shelf_news": "magazine rack", "sf_shelf_book": "bookshelf",
	"sf_shelf_wine": "wine rack", "sf_shelf_tackle": "tackle wall", "sf_shelf_auto": "oil and parts shelf", "sf_shelf_gen": "shelves",
	"sf_shelf_cloth": "clothes rail", "sf_shelf_paint": "paint shelf", "sf_gond_groc": "shelves", "sf_gond_chem": "shelves", "sf_gond_hard": "shelves",
	"sf_gond_gen": "shelves", "sf_gond_book": "books", "sf_gond_auto": "shelves", "sf_rack4": "clothes rack", "sf_boards": "board rack",
	"sf_rods": "rod rack", "sf_desk": "desk", "sf_spinner": "spinner rack"}

const STOCK := {
	"groc": ["enamel:red", "enamel:yellow", "enamel:green", "enamel:blue", "enamel:white", "enamel:orange", "enamel:cream", "enamel:teal"],
	"chem": ["enamel:white", "enamel:pink", "enamel:teal", "enamel:blue", "enamel:white", "enamel:green"],
	"hard": ["steel", "enamel:orange", "enamel:red", "enamel:yellow", "steel", "enamel:black", "enamel:green"],
	"news": ["enamel:red", "enamel:blue", "enamel:yellow", "enamel:pink", "enamel:white", "enamel:teal", "enamel:green"],
	"book": ["cloth:maroon", "cloth:navy", "cloth:heritage", "cloth:tan", "cloth:charcoal", "cloth:cream", "cloth:mustard", "cloth:terracotta"],
	"wine": ["glass_dark", "glass_lead", "glass_lead2", "glass_dark", "glass_lead"],
	"tackle": ["enamel:blue", "enamel:yellow", "enamel:red", "enamel:green", "steel", "enamel:orange"],
	"auto": ["enamel:yellow", "enamel:blue", "enamel:red", "enamel:black", "enamel:green", "enamel:white"],
	"gen": ["enamel:red", "enamel:blue", "enamel:yellow", "enamel:white", "enamel:green", "cloth:tan", "enamel:pink"],
	"cloth": ["cloth:blue", "cloth:navy", "cloth:white", "cloth:pink", "cloth:tan", "cloth:teal", "cloth:charcoal", "cloth:red"],
	"food": ["enamel:mustard", "enamel:yellow", "trim:tan", "enamel:orange"],
	"bake": ["trim:tan", "enamel:mustard", "door", "trim:cream", "enamel:tan"],
	"meat": ["enamel:red", "enamel:pink", "enamel:terracotta", "enamel:maroon", "enamel:pink"],
	"gelato": ["enamel:pink", "enamel:yellow", "enamel:green", "enamel:cream", "enamel:teal", "door", "enamel:white"],
	"fruit": ["enamel:green", "enamel:red", "enamel:yellow", "enamel:orange", "enamel:green", "enamel:maroon"],
}

# ------------------------------------------------------------------------------------------------ the shop's format
static func format_of(p: Dictionary) -> String:
	var f: Dictionary = p.get("front", {})
	var nm := str(f.get("name", "")).to_upper()
	var tt := str(f.get("title", "")).to_upper()
	var sub := str(p.get("sub", ""))
	if sub == "servo": return "servo"
	if sub == "pub": return ""
	const KEYS := [["FISH", "fishchips"], ["CHIPS", "fishchips"], ["TAKEAWAY", "fishchips"], ["CHICKEN", "fishchips"], ["BURGER", "fishchips"],
		["KEBAB", "fishchips"], ["PIZZA", "pizza"], ["GELATO", "gelato"], ["ICE CREAM", "gelato"], ["BAKER", "bakery"], ["BREAD", "bakery"],
		["PIE", "bakery"], ["BUTCHER", "butcher"], ["MEATS", "butcher"], ["FRUIT", "grocer"], ["VEG", "grocer"], ["BOTTLE", "bottle"],
		["LIQUOR", "bottle"], ["CELLAR", "bottle"], ["BARBER", "barber"], ["HAIR", "barber"], ["SALON", "barber"], ["OP SHOP", "opshop"], ["BOOK EXCHANGE", "books"], ["NEWS", "news"], ["SURF", "surf"], ["MARINE", "tackle"], ["BOARD", "boardhire"], ["TACKLE", "tackle"], ["GUNS", "tackle"], ["BAIT", "tackle"],
		["PHARMACY", "chemist"], ["CHEMIST", "chemist"], ["BOOK", "books"], ["HARDWARE", "hardware"], ["IRONMONGERY", "hardware"],
		["BANK", "bank"], ["IGA", "market"], ["SUPERMARKET", "market"], ["FOODWORKS", "market"], ["GENERAL", "market"], ["MIXED", "market"],
		["EMPORIUM", "market"], ["MILK BAR", "cafe"], ["CAFE", "cafe"], ["COFFEE", "cafe"], ["REFRESHMENT", "cafe"], ["SWIM", "clothes"],
		["WEAR", "clothes"], ["DRAPERY", "clothes"], ["OUTFITTER", "clothes"], ["FASHION", "clothes"]]
	# its name first (FRUIT AND VEG), then its trade title (a made-up name's "BUTCHER")
	for txt in [nm, tt]:
		for k in KEYS:
			if (k[0] as String) in txt: return k[1]
	match sub:
		"chemist": return "chemist"
		"hardware": return "hardware"
		"grocer": return "grocer"
		"cafe": return "cafe"
		"newsagent": return "news"
		"clothes": return "clothes"
		"sports": return "tackle"
		"bank": return "bank"
	return "market"

# ------------------------------------------------------------------------------------------------ the plan
class Ctx:
	var rm
	var holder: Node3D
	var rng: RandomNumberGenerator
	var boxes: Array
	var p: Dictionary
	var x0: float
	var x1: float
	var z0: float
	var z1: float
	var W: float
	var D: float
	var dc: float              # the front door's middle (x)
	var far := 1.0             # the side away from the door: +1 the x1 wall, -1 the x0 wall
	var n := 0

	func _init(rm_, holder_: Node3D, rng_: RandomNumberGenerator, boxes_: Array, p_: Dictionary) -> void:
		rm = rm_; holder = holder_; rng = rng_; boxes = boxes_; p = p_
		x0 = rm.x0; x1 = rm.x1; z0 = rm.z0; z1 = rm.z1
		W = x1 - x0; D = z1 - z0
		dc = (x0 + x1) * 0.5
		var best := 0.0
		for op in rm.r.ops["S"]:
			if op.kind == "window": continue
			var ow := float(op.b) - float(op.a)
			if ow > best:
				best = ow
				dc = (float(op.a) + float(op.b)) * 0.5
		var mid := (x0 + x1) * 0.5
		if dc < mid - 0.4: far = 1.0
		elif dc > mid + 0.4: far = -1.0
		else: far = 1.0 if rng.randf() < 0.5 else -1.0
		# the decompression zone inside the front door
		rm.taken.append(Rect2(dc - 1.3, z1 - 2.0, 2.6, 2.0))

	func size(key: String) -> Vector3:
		var bb: AABB = BuildProps.dims(key)[1]
		return bb.size

	## Stand `key` with its footprint centred at (x, z), its front turned by yaw (0: facing the street). y: hung there
	## (and not taking floor). Returns whether it went in.
	func put(key: String, x: float, z: float, yaw: float, y := NAN, need_fit := true) -> bool:
		var s := size(key)
		var rot := absf(sin(yaw)) > 0.5
		var ex := s.z if rot else s.x
		var ez := s.x if rot else s.z
		var rc := Rect2(x - ex / 2, z - ez / 2, ex, ez)
		if not is_nan(y): rc = Rect2()
		elif need_fit and not rm.fits(rc): return false
		if OS.get_environment("SHOPFIT_LOG") == "2": print("    put %s at %.2f %.2f yaw %.2f" % [key, x, z, yaw])
		var spot := {"pos": Vector2(x, z), "yaw": yaw, "rect": rc}
		if not is_nan(y): spot["y"] = y
		if BuildProps._put(rm, key, spot, holder, boxes, p, false) != null:
			n += 1
			return true
		return false

	## The spans of a wall taken by its doors and openings (and windows, for anything taller than the sill)
	func blocked(side: String, h: float) -> Array:
		var out := []
		for op in rm.r.ops[side]:
			if op.kind == "window" and h < float(op.y0) - 0.05: continue
			out.append(Vector2(float(op.a) - 0.1, float(op.b) + 0.1))
		return out

	## Modules of `key` side by side along a wall from a to b (x along N/S, z along W/E), backs to it, facing in.
	## from_b: fill from the b end. Returns the [lo, hi] actually used (or an empty array).
	func wall_run(side: String, key: String, a: float, b: float, max_n := 99, from_b := false) -> Array:
		var s := size(key)
		var bl := blocked(side, s.y)
		if OS.get_environment("SHOPFIT_LOG") == "2":
			print("  wall %s %s %.1f..%.1f blocked %s ops %s" % [side, key, a, b, str(bl), str(rm.r.ops[side].map(func(o): return [o.kind, snappedf(float(o.a), 0.1), snappedf(float(o.b), 0.1)]))])
		var t := b - s.x / 2 if from_b else a + s.x / 2
		var got := 0
		var lo := INF; var hi := -INF
		while got < max_n and (t - s.x / 2 >= a - 0.001 if from_b else t + s.x / 2 <= b + 0.001):
			var ok := true
			for sp in bl:
				if t + s.x / 2 > sp.x and t - s.x / 2 < sp.y: ok = false
			if ok:
				var placed := false
				match side:
					"N": placed = put(key, t, z0 + s.z / 2 + 0.01, 0.0)
					"S": placed = put(key, t, z1 - s.z / 2 - 0.01, PI)
					"W": placed = put(key, x0 + s.z / 2 + 0.01, t, PI / 2)
					"E": placed = put(key, x1 - s.z / 2 - 0.01, t, -PI / 2)
				if placed:
					got += 1
					lo = minf(lo, t - s.x / 2); hi = maxf(hi, t + s.x / 2)
			t += -s.x if from_b else s.x
			if not ok: t += -0.1 if from_b else 0.1
		return [lo, hi] if got > 0 else []

	## Gondola runs down the middle (front to back) between xa and xb, from za to zb, aisles at least `aisle`
	func gondolas(key: String, xa: float, xb: float, za: float, zb: float, aisle := 1.1, max_rows := 99, max_mods := 99) -> int:
		var s := size(key)
		var span := xb - xa
		var rows := mini(int(floor((span - aisle) / (s.z + aisle))), max_rows)
		if rows < 1: return 0
		var gap := (span - rows * s.z) / float(rows + 1)
		var count := 0
		for i in rows:
			var cx := xa + gap * (i + 1) + s.z * (i + 0.5)
			var mods := mini(int(floor((zb - za) / s.x)), max_mods)
			if mods < 1: continue
			var zs := (za + zb) * 0.5 - mods * s.x * 0.5
			for m in mods:
				if put(key, cx, zs + s.x * (m + 0.5), PI / 2): count += 1
		return count

	## The counter beside the front door, on the far side, running front to back with room behind it for whoever's
	## serving; what's on the wall behind them. Returns the x of the strip it took (its inside edge).
	func door_counter(key: String, behind := "", length_back := 0.0) -> float:
		var s := size(key)
		var wall_x := x1 if far > 0 else x0
		var staff := 1.25 if behind != "" else 0.9
		var cx := wall_x - far * (staff + s.z / 2)
		var zf := z1 - 1.1
		var cz := zf - s.x / 2
		var yaw := -PI / 2 if far > 0 else PI / 2
		if not put(key, cx, cz, yaw):
			cz -= 0.8
			if not put(key, cx, cz, yaw): return wall_x
		if length_back > 0.0:
			put("sf_counter_plain", cx, cz - s.x / 2 - 0.6, yaw)
		if behind != "":
			var side := "E" if far > 0 else "W"
			wall_run(side, behind, cz - s.x / 2 - length_back, zf + 0.2, 2, true)
		# the staff's way in behind it, kept clear
		rm.taken.append(Rect2(minf(wall_x, wall_x - far * staff), cz - s.x / 2 - length_back - 1.0, staff, s.x + length_back + 1.0))
		return cx - far * s.z / 2

	## A food counter across the shop at z, a flip-top gap at the far end for the staff
	func counter_line(z: float, keys: Array) -> void:
		var gap := 0.9
		var xa := x0 + (gap if far < 0 else 0.0)
		var xb := x1 - (gap if far > 0 else 0.0)
		var t := xa if far > 0 else xb
		var i := 0
		while true:
			var key: String = keys[i] if i < keys.size() else "sf_counter_plain"
			var s := size(key)
			if far > 0 and t + s.x > xb + 0.001: break
			if far < 0 and t - s.x < xa - 0.001: break
			var cx := t + s.x / 2 if far > 0 else t - s.x / 2
			put(key, cx, z, 0.0, NAN, false)
			rm.taken.append(Rect2(cx - s.x / 2, z - s.z / 2, s.x, s.z))
			t += s.x if far > 0 else -s.x
			i += 1
			if i > 12: break
		# staff can't be walked through from the front, and the customers' side keeps clear of the kitchen
		rm.taken.append(Rect2(x0, z - 0.4, W, 0.8))

	## Ceiling battens in rows down the shop
	func lights() -> void:
		var h: float = rm.h
		var rows := 2 if W > 5.5 else 1
		for r in rows:
			var x := x0 + W * (r + 1) / float(rows + 1)
			var k := int(floor((D - 1.0) / 2.6))
			for i in k + 1:
				var z := z0 + 0.8 + (D - 1.6) * (float(i) / maxf(float(k), 1.0))
				put("sf_light", x, z, PI / 2, rm.fy + h - 0.08, false)

	## Small tables with two or four chairs in the floor between za and zb (x0..x1 less margins)
	func tables(za: float, zb: float, xa: float, xb: float, max_n := 8) -> void:
		var pitch := 1.9
		var cols := int(floor((xb - xa) / pitch))
		var rows := int(floor((zb - za) / pitch))
		var got := 0
		for r in rows:
			for c in cols:
				if got >= max_n: return
				var x := xa + pitch * (c + 0.5) + ((xb - xa) - cols * pitch) * 0.5
				var z := za + pitch * (r + 0.5) + ((zb - za) - rows * pitch) * 0.5
				if not put("sf_table", x, z, 0.0): continue
				got += 1
				var four := rng.randf() < 0.4
				for sd in ([[0.0, 0.62, PI], [0.0, -0.62, 0.0], [0.62, 0.0, -PI / 2], [-0.62, 0.0, PI / 2]] if four else [[0.62, 0.0, -PI / 2], [-0.62, 0.0, PI / 2]]):
					put("sf_cafechair", x + float(sd[0]), z + float(sd[1]), float(sd[2]) + rng.randf_range(-0.2, 0.2))

	## A high bench along the front window on the far side, stools at it
	func window_bench() -> void:
		var s := size("sf_ledge")
		var bx := (x1 - 0.2 - s.x / 2) if far > 0 else (x0 + 0.2 + s.x / 2)
		if absf(bx - dc) < 1.3 + s.x / 2: return
		if put("sf_ledge", bx, z1 - s.z / 2 - 0.05, PI):
			for k in 3:
				put("sf_stool", bx - s.x / 2 + 0.35 + k * 0.65, z1 - s.z - 0.35, 0.0)

static func fit(p: Dictionary, r: Dictionary, rm, holder: Node3D, rng: RandomNumberGenerator, boxes: Array) -> bool:
	if OS.get_environment("SHOPFIT_OFF") != "": return false
	var fmt := format_of(p)
	if fmt == "": return false
	var c := Ctx.new(rm, holder, rng, boxes, p)
	if OS.get_environment("SHOPFIT_LOG") == "2":
		print("SHOPFIT room x %.2f..%.2f z %.2f..%.2f  lot w %.2f d %.2f two %s  door %.2f far %d  floors %d" % [c.x0, c.x1, c.z0, c.z1, float(p.w), float(p.d), str(p.get("two", false)), c.dc, int(c.far), p.floors.size()])
		for rr in p.floors[0].rooms: print("   room ", rr.type, " ", snappedf(float(rr.x0), 0.1), " ", snappedf(float(rr.x1), 0.1), " ", snappedf(float(rr.z0), 0.1), " ", snappedf(float(rr.z1), 0.1))
	if c.W < 3.2 or c.D < 4.5: return false
	match fmt:
		"fishchips", "pizza": _takeaway(c, fmt)
		"cafe", "gelato": _cafe(c, fmt)
		"bakery": _bakery(c)
		"butcher": _butcher(c)
		"grocer": _grocer(c)
		"bottle": _bottle(c)
		"chemist": _chemist(c)
		"news", "books": _news(c, fmt)
		"hardware": _hardware(c)
		"clothes", "opshop": _clothes(c, fmt)
		"surf", "boardhire", "tackle": _sport(c, fmt)
		"barber": _barber(c)
		"bank": _bank(c)
		"servo": _servo(c)
		_: _market(c)
	c.lights()
	if OS.get_environment("SHOPFIT_LOG") != "":
		print("SHOPFIT %-10s %-28s %4.1f x %4.1f m  %d things" % [fmt, str(p.get("front", {}).get("name", "")), c.W, c.D, c.n])
	return c.n > 4

# ------------------------------------------------------------------------------------------------ formats
## Fish and chips (or a pizza shop): customers at the front, the counter across with the hot display, the kitchen
## line behind on the back wall
static func _takeaway(c: Ctx, fmt: String) -> void:
	var zc := c.z0 + clampf(c.D * 0.42, 2.5, 3.6)
	if fmt == "fishchips":
		c.counter_line(zc, ["sf_counter", "sf_bainmarie"])
		c.wall_run("N", "sf_fryers", c.x0 + 0.1, c.x1 - 0.1, 1, c.far < 0)
		for k in ["sf_prep", "sf_freezer", "sf_sink", "sf_prep"]:
			c.wall_run("N", k, c.x0 + 0.05, c.x1 - 0.05, 1, c.far < 0)
	else:
		c.counter_line(zc, ["sf_counter", "sf_counter_plain", "sf_counter_plain"])
		c.wall_run("N", "sf_oven", c.x0 + 0.1, c.x1 - 0.1, 1, c.far < 0)
		for k in ["sf_pizzaprep", "sf_sink", "sf_prep", "sf_freezer"]:
			c.wall_run("N", k, c.x0 + 0.05, c.x1 - 0.05, 1, c.far < 0)
	# the menu over the counter, facing the customers
	c.put("sf_menu", (c.x0 + c.x1) * 0.5, zc + 0.1, 0.0, c.rm.fy + c.rm.h - 0.95, false)
	# the customers' side: a drinks fridge or two on the wall away from the door, the waiting chairs, a bench at the window
	var side := "E" if c.far > 0 else "W"
	c.wall_run(side, "sf_fridge", zc + 0.5, c.z1 - 1.0, 2)
	var other := "W" if c.far > 0 else "E"
	c.wall_run(other, "sf_chairs3", zc + 0.6, c.z1 - 1.2, 1)
	c.window_bench()
	if fmt == "pizza" and c.z1 - zc > 5.0:
		c.tables(zc + 1.2, c.z1 - 2.0, c.x0 + 0.6, c.x1 - 0.6, 3)
	c.put("sf_bin", c.dc + (1.5 if c.far > 0 else -1.5), c.z1 - 0.35, 0.0)

## A cafe (or a gelato bar): the counter with the coffee machine and the cake fridge along one side at the back, the
## milk fridge and the dishwashing behind, the floor to tables
static func _cafe(c: Ctx, fmt: String) -> void:
	var zc := c.z0 + clampf(c.D * 0.3, 2.2, 3.0)
	if fmt == "gelato":
		c.counter_line(zc, ["sf_counter", "sf_gelatocase", "sf_gelatocase"])
		c.wall_run("N", "sf_freezer", c.x0 + 0.05, c.x1 - 0.05, 2, c.far < 0)
		c.wall_run("N", "sf_sink", c.x0 + 0.05, c.x1 - 0.05, 1, c.far < 0)
	else:
		c.counter_line(zc, ["sf_cafe", "sf_cakecase"])
		for k in ["sf_fridge", "sf_prep", "sf_sink", "sf_fridge"]:
			c.wall_run("N", k, c.x0 + 0.05, c.x1 - 0.05, 1, c.far < 0)
	c.put("sf_menu", (c.x0 + c.x1) * 0.5, zc + 0.1, 0.0, c.rm.fy + c.rm.h - 0.95, false)
	c.window_bench()
	c.tables(zc + 0.9, c.z1 - 1.0, c.x0 + 0.3, c.x1 - 0.3, 6)
	var side := "E" if c.far > 0 else "W"
	c.wall_run(side, "sf_fridge", zc + 0.5, zc + 2.0, 1)

## A bakery: the glass cases across as the counter, the bread racks on the back wall, the oven
static func _bakery(c: Ctx) -> void:
	var zc := c.z0 + clampf(c.D * 0.38, 2.4, 3.4)
	c.counter_line(zc, ["sf_counter", "sf_bakecase", "sf_bakecase", "sf_cakecase"])
	c.wall_run("N", "sf_breadrack", c.x0 + 0.05, c.x1 - 0.05, 3, c.far > 0)
	c.wall_run("N", "sf_oven", c.x0 + 0.05, c.x1 - 0.05, 1, c.far < 0)
	c.wall_run("N", "sf_prep", c.x0 + 0.05, c.x1 - 0.05, 1, c.far < 0)
	var side := "E" if c.far > 0 else "W"
	c.wall_run(side, "sf_fridge", zc + 0.5, c.z1 - 1.0, 1)
	c.window_bench()

## A butcher: the refrigerated case across, the block and the cool room behind
static func _butcher(c: Ctx) -> void:
	var zc := c.z0 + clampf(c.D * 0.42, 2.6, 3.6)
	c.counter_line(zc, ["sf_counter", "sf_meatcase", "sf_meatcase"])
	c.wall_run("N", "sf_coolroom", c.x0 + 0.05, c.x1 - 0.05, 1, c.far > 0)
	for k in ["sf_prep", "sf_sink", "sf_freezer"]:
		c.wall_run("N", k, c.x0 + 0.05, c.x1 - 0.05, 1, c.far < 0)
	c.put("sf_block", (c.x0 + c.x1) * 0.5, c.z0 + 1.0 + 0.45 + 0.45, 0.0)
	var side := "E" if c.far > 0 else "W"
	c.wall_run(side, "sf_fridge", zc + 0.5, c.z1 - 1.0, 1)

## Fruit and veg: tiered bins down both walls, display tables down the middle, the counter at the door, the cool room
static func _grocer(c: Ctx) -> void:
	var inner := c.door_counter("sf_counter", "sf_shelf_groc")
	c.wall_run("N", "sf_coolroom", c.x0 + 0.05, c.x1 - 0.05, 1)
	c.wall_run("N", "sf_fridge", c.x0 + 0.05, c.x1 - 0.05, 3, true)
	for side in ["W", "E"]:
		c.wall_run(side, "sf_producewall", c.z0 + 1.0, c.z1 - 1.2)
	var xa := c.x0 + 0.6 + 1.1
	var xb := c.x1 - 0.6 - 1.1
	if c.far > 0: xb = minf(xb, inner - 1.1)
	else: xa = maxf(xa, inner + 1.1)
	var s := c.size("sf_produce")
	var rows := int(floor((xb - xa + 1.1) / (s.z + 1.1)))
	for i in rows:
		var cx := xa + (xb - xa) * (i + 0.5) / float(maxi(rows, 1))
		var za := c.z0 + 2.0
		var zb := c.z1 - 2.4
		var k := int(floor((zb - za) / (s.x + 0.6)))
		for j in k:
			c.put("sf_produce", cx, za + (s.x + 0.6) * (j + 0.5), PI / 2)

## A bottle shop: wine racks down the walls, the fridges across the back, stacks of cartons as islands
static func _bottle(c: Ctx) -> void:
	var inner := c.door_counter("sf_counter", "sf_shelf_gen")
	c.wall_run("N", "sf_fridge", c.x0 + 0.05, c.x1 - 0.05)
	for side in ["W", "E"]:
		c.wall_run(side, "sf_shelf_wine", c.z0 + 1.0, c.z1 - 1.0)
	var xa := c.x0 + 0.45 + 1.1
	var xb := c.x1 - 0.45 - 1.1
	if c.far > 0: xb = minf(xb, inner - 1.1)
	else: xa = maxf(xa, inner + 1.1)
	c.gondolas("sf_cartons", xa, xb, c.z0 + 2.0, c.z1 - 2.6, 1.2)

## A chemist: the dispensary across the back (its own shelves behind it), gondolas, wall shelves, the checkout at
## the door, a few chairs to wait on
static func _chemist(c: Ctx) -> void:
	var inner := c.door_counter("sf_counter", "sf_shelf_chem")
	var zd := c.z0 + 1.6
	c.wall_run("N", "sf_shelf_chem", c.x0 + 0.05, c.x1 - 0.05)
	var dl := minf(c.W - 1.8, 4.8)
	var t := (c.x0 + c.x1) * 0.5 - dl * 0.5
	while t + 2.4 <= (c.x0 + c.x1) * 0.5 + dl * 0.5 + 0.01:
		c.put("sf_dispensary", t + 1.2, zd, 0.0, NAN, false)
		t += 2.4
	c.rm.taken.append(Rect2(c.x0, c.z0, c.W, zd + 0.4 - c.z0))
	for side in ["W", "E"]:
		c.wall_run(side, "sf_shelf_chem", zd + 1.4, c.z1 - 1.0)
	var xa := c.x0 + 0.45 + 1.1
	var xb := c.x1 - 0.45 - 1.1
	if c.far > 0: xb = minf(xb, inner - 1.1)
	else: xa = maxf(xa, inner + 1.1)
	c.gondolas("sf_gond_chem", xa, xb, zd + 1.8, c.z1 - 2.6)
	c.wall_run("W" if c.far > 0 else "E", "sf_chairs3", zd + 0.6, zd + 2.6, 1)

## A newsagent (or a book exchange): the counter at the door with the spinner beside it, magazines down one wall,
## cards or books down the other, a gondola or two
static func _news(c: Ctx, fmt: String) -> void:
	var inner := c.door_counter("sf_counter", "sf_shelf_gen")
	var a := "sf_shelf_book" if fmt == "books" else "sf_shelf_news"
	var b := "sf_shelf_book" if fmt == "books" else "sf_shelf_gen"
	c.wall_run("W" if c.far > 0 else "E", a, c.z0 + 0.6, c.z1 - 1.0)
	c.wall_run("E" if c.far > 0 else "W", b, c.z0 + 0.6, c.z1 - 3.4)
	c.wall_run("N", a, c.x0 + 0.5, c.x1 - 0.5)
	var xa := c.x0 + 0.45 + 1.1
	var xb := c.x1 - 0.45 - 1.1
	if c.far > 0: xb = minf(xb, inner - 1.1)
	else: xa = maxf(xa, inner + 1.1)
	c.gondolas("sf_gond_book" if fmt == "books" else "sf_gond_gen", xa, xb, c.z0 + 1.7, c.z1 - 2.6)
	c.put("sf_spinner", inner - c.far * 0.7, c.z1 - 1.6, 0.0)

## A main-street hardware: pegboard walls, gondolas, the paint on the back wall, the counter at the door
static func _hardware(c: Ctx) -> void:
	var inner := c.door_counter("sf_counter", "sf_shelf_hard", 1.2)
	c.wall_run("N", "sf_shelf_paint", c.x0 + 0.05, c.x1 - 0.05)
	for side in ["W", "E"]:
		c.wall_run(side, "sf_shelf_hard", c.z0 + 0.6, c.z1 - 1.0)
	var xa := c.x0 + 0.45 + 1.1
	var xb := c.x1 - 0.45 - 1.1
	if c.far > 0: xb = minf(xb, inner - 1.1)
	else: xa = maxf(xa, inner + 1.1)
	c.gondolas("sf_gond_hard", xa, xb, c.z0 + 1.7, c.z1 - 2.6)

## Clothes (or an op shop): hanging rails down both walls, four-way racks on the floor, mannequins at the window, the
## change rooms in a back corner, the counter at the back
static func _clothes(c: Ctx, fmt: String) -> void:
	var near := "W" if c.far > 0 else "E"
	c.put("sf_change", (c.x1 - 0.65) if c.far < 0 else (c.x0 + 0.65), c.z0 + 0.65, 0.0)
	c.put("sf_counter", c.x0 + c.W * (0.72 if c.far > 0 else 0.28), c.z0 + 1.4, 0.0)
	c.put("sf_shelf_cloth" if fmt == "clothes" else "sf_shelf_gen", c.x0 + c.W * (0.72 if c.far > 0 else 0.28), c.z0 + 0.3, 0.0)
	c.wall_run(near, "sf_shelf_cloth", c.z0 + 1.6, c.z1 - 0.9)
	c.wall_run("E" if c.far > 0 else "W", "sf_shelf_cloth" if fmt == "clothes" else "sf_shelf_gen", c.z0 + 2.3, c.z1 - 0.9)
	# the floor racks on a grid, the window kept for the mannequins
	var xa := c.x0 + 0.55 + 1.0
	var xb := c.x1 - 0.55 - 1.0
	var za := c.z0 + 2.6
	var zb := c.z1 - 2.4
	var cols := maxi(1, int(floor((xb - xa) / 2.2)))
	var rows := maxi(1, int(floor((zb - za) / 2.2)))
	for i in cols:
		for j in rows:
			c.put("sf_rack4", xa + (xb - xa) * (i + 0.5) / cols, za + (zb - za) * (j + 0.5) / rows, 0.0)
	for k: float in [-1.0, 1.0]:
		var mx := c.dc + k * 1.8
		if mx > c.x0 + 0.4 and mx < c.x1 - 0.4:
			c.put("mannequin", mx, c.z1 - 0.6, 0.0, NAN, false)

## Surf shop, board hire or a tackle shop
static func _sport(c: Ctx, fmt: String) -> void:
	if fmt == "tackle":
		var inner := c.door_counter("sf_counter", "sf_shelf_tackle")
		c.wall_run("N", "sf_rods", c.x0 + 0.05, c.x1 - 0.05)
		for side in ["W", "E"]:
			c.wall_run(side, "sf_shelf_tackle", c.z0 + 0.6, c.z1 - 1.0)
		var xa := c.x0 + 0.4 + 1.1
		var xb := c.x1 - 0.4 - 1.1
		if c.far > 0: xb = minf(xb, inner - 1.1)
		else: xa = maxf(xa, inner + 1.1)
		c.gondolas("sf_gond_gen", xa, xb, c.z0 + 1.6, c.z1 - 3.2)
		c.put("sf_freezer", inner - c.far * 0.8, c.z1 - 1.6, -PI / 2 if c.far > 0 else PI / 2)       # the bait freezer
		return
	var inner2 := c.door_counter("sf_counter", "sf_shelf_cloth")
	var near := "W" if c.far > 0 else "E"
	c.wall_run(near, "sf_boards", c.z0 + 0.6, c.z1 - 1.0)
	c.wall_run("N", "sf_boards" if fmt == "boardhire" else "sf_shelf_cloth", c.x0 + 0.5, c.x1 - 0.5)
	if fmt == "surf":
		var xa := c.x0 + 0.6 + 1.1
		var xb := inner2 - c.far * 1.1
		if c.far < 0:
			xa = inner2 + 1.1
			xb = c.x1 - 0.6 - 1.1
		var za := c.z0 + 2.0
		var zb := c.z1 - 2.4
		var rows := maxi(1, int(floor((zb - za) / 2.2)))
		for j in rows:
			c.put("sf_rack4", (xa + xb) * 0.5, za + (zb - za) * (j + 0.5) / rows, 0.0)
	else:
		c.wall_run("E" if c.far > 0 else "W", "sf_shelf_cloth", c.z0 + 0.6, c.z1 - 3.4)

## A barber or a hairdresser: the stations down one wall, chairs out from them, the basin at the back, waiting
## chairs at the front, the counter with the products
static func _barber(c: Ctx) -> void:
	var near := "W" if c.far > 0 else "E"
	var wx := c.x0 if c.far > 0 else c.x1
	var s := c.size("sf_hair")
	var t := c.z1 - 2.2
	while t - s.x / 2 > c.z0 + 1.4:
		var hx := wx + c.far * (s.z / 2 + 0.01)
		if c.put("sf_hair", hx, t - s.x / 2, PI / 2 if c.far > 0 else -PI / 2):
			c.put("sf_barberchair", wx + c.far * (s.z + 0.75), t - s.x / 2, PI / 2 if c.far > 0 else -PI / 2)
		t -= s.x + 0.45
	c.wall_run("N", "sf_basin", c.x0 + 0.5, c.x1 - 0.5, 2)
	c.wall_run("E" if c.far > 0 else "W", "sf_chairs3", c.z1 - 3.4, c.z1 - 1.0, 1)
	c.wall_run("E" if c.far > 0 else "W", "sf_shelf_chem", c.z0 + 1.0, c.z1 - 4.0, 1)
	c.put("sf_counter", c.x0 + c.W * (0.68 if c.far > 0 else 0.32), c.z0 + 2.4, PI)

## A bank: the tellers' counter across with its screens, desks behind, chairs and the brochures for the customers
static func _bank(c: Ctx) -> void:
	var zc := c.z0 + clampf(c.D * 0.45, 3.0, 5.0)
	c.counter_line(zc, ["sf_teller", "sf_teller", "sf_teller"])
	c.wall_run("N", "safe", c.x0 + 0.3, c.x1 - 0.3, 1, c.far > 0)
	var dx := c.x0 + 1.4
	while dx < c.x1 - 1.4:
		if c.put("sf_desk", dx, c.z0 + 1.6, 0.0):
			c.put("sf_officechair", dx, c.z0 + 1.0, 0.0)
		dx += 2.4
	var side := "W" if c.far > 0 else "E"
	c.wall_run(side, "sf_chairs3", zc + 1.0, c.z1 - 1.4, 1)
	c.put("sf_brochure", c.dc - c.far * 1.6, c.z1 - 1.6, PI)
	c.put("atm", (c.x1 - 0.5) if c.far > 0 else (c.x0 + 0.5), c.z1 - 1.4, -PI / 2 if c.far > 0 else PI / 2)

## A servo's shop: the counter by the door with the smokes cabinet behind it, the drinks fridges across the back,
## gondolas, the oil and car bits down a wall, the coffee machine, ice cream and the bagged ice near the counter
static func _servo(c: Ctx) -> void:
	var inner := c.door_counter("sf_servo", "sf_smokes")
	c.wall_run("N", "sf_fridge", c.x0 + 0.05, c.x1 - 0.05)
	var near := "W" if c.far > 0 else "E"
	c.wall_run(near, "sf_shelf_auto", c.z0 + 1.0, c.z1 - 3.4, 3)
	c.wall_run(near, "sf_coffee", c.z0 + 1.0, c.z1 - 1.0, 1, true)
	var xa := c.x0 + 0.45 + 1.1
	var xb := c.x1 - 0.45 - 1.1
	if c.far > 0: xb = minf(xb, inner - 1.2)
	else: xa = maxf(xa, inner + 1.2)
	# a servo's floor is open: three short runs at most, wide aisles (people with full hands, a queue at the counter)
	c.gondolas("sf_gond_gen", xa, xb, c.z0 + 2.4, c.z1 - 3.0, 1.6, 3, 4)
	c.put("sf_icecream", inner - c.far * 0.75, c.z1 - 1.5, -PI / 2 if c.far > 0 else PI / 2)
	c.put("sf_freezer", inner - c.far * 0.75, c.z1 - 3.0, -PI / 2 if c.far > 0 else PI / 2)
	c.put("sf_spinner", c.dc - c.far * 1.6, c.z1 - 1.0, 0.0)

## The general store, the IGA, a mixed business: the checkout at the door, groceries down the walls, gondolas, the
## fridges across the back
static func _market(c: Ctx) -> void:
	var inner := c.door_counter("sf_counter", "sf_shelf_gen")
	c.wall_run("N", "sf_fridge", c.x0 + 0.05, c.x1 - 0.05)
	for side in ["W", "E"]:
		c.wall_run(side, "sf_shelf_groc", c.z0 + 1.0, c.z1 - 1.0)
	var xa := c.x0 + 0.45 + 1.1
	var xb := c.x1 - 0.45 - 1.1
	if c.far > 0: xb = minf(xb, inner - 1.1)
	else: xa = maxf(xa, inner + 1.1)
	c.gondolas("sf_gond_groc", xa, xb, c.z0 + 2.0, c.z1 - 2.6)
	c.put("sf_icecream", inner - c.far * 0.75, c.z1 - 1.8, -PI / 2 if c.far > 0 else PI / 2)

# ------------------------------------------------------------------------------------------------ the fixtures
static func fixture(key: String) -> Node3D:
	var f: Array = FIX[key]
	var w: float = f[0]
	var dd: float = f[1]
	var h: float = f[2]
	var g := BuildGen.Geo.new()
	var hw := w / 2
	var hd := dd / 2
	var seed := absi(hash(key))
	match key:
		"sf_counter", "sf_counter_plain":
			_counter_body(g, hw, hd, h, "door:dark")
			if key == "sf_counter":
				_register(g, hw * 0.35, -hd + 0.22)
				_box(g, "dark", -0.12, h, hd - 0.28, 0.0, h + 0.06, hd - 0.12)                      # the EFTPOS machine
				_box(g, "lamp:green", -0.1, h + 0.06, hd - 0.25, -0.02, h + 0.061, hd - 0.18)
				_box(g, "dark", -hw + 0.12, h, -hd + 0.08, -hw + 0.38, h + 0.05, -hd + 0.3)          # the phone
				_box(g, "dark", -hw + 0.13, h + 0.05, -hd + 0.1, -hw + 0.18, h + 0.09, -hd + 0.28)
				# lollies at the front
				_box(g, "enamel:red", -hw + 0.08, h, hd - 0.3, -hw + 0.62, h + 0.03, hd - 0.02)
				_stock(g, -hw + 0.1, -hw + 0.6, h + 0.03, hd - 0.28, hd - 0.04, STOCK.news, seed, 0.06, 0.04, 0.09)
		"sf_servo":
			_counter_body(g, hw, hd, h, "enamel:red")
			_register(g, -hw + 0.6, -hd + 0.22, h)
			_register(g, hw - 0.9, -hd + 0.22, h)
			# the pie warmer
			_box(g, "steel", -0.25, h, -0.2, 0.35, h + 0.05, 0.25)
			_box(g, "glass", -0.24, h + 0.05, -0.19, 0.34, h + 0.42, 0.24)
			_box(g, "lamp:yellow", -0.24, h + 0.4, -0.19, 0.34, h + 0.42, 0.24)
			_stock(g, -0.2, 0.3, h + 0.06, -0.12, 0.18, STOCK.bake, seed, 0.1, 0.05, 0.07)
			_stock(g, -0.2, 0.3, h + 0.22, -0.12, 0.18, STOCK.bake, seed + 7, 0.1, 0.05, 0.07)
			_box(g, "steel", -0.25, h + 0.2, -0.19, 0.34, h + 0.215, 0.24)
			# the slushie machine
			_box(g, "steel", hw - 0.45, h, hd - 0.4, hw - 0.05, h + 0.25, hd - 0.05)
			_box(g, "enamel:blue", hw - 0.43, h + 0.25, hd - 0.38, hw - 0.27, h + 0.6, hd - 0.08)
			_box(g, "enamel:red", hw - 0.24, h + 0.25, hd - 0.38, hw - 0.08, h + 0.6, hd - 0.08)
			_box(g, "steel", hw - 0.45, h + 0.6, hd - 0.4, hw - 0.05, h + 0.68, hd - 0.05)
			# scratchies and the gum at the front
			_box(g, "enamel:yellow", -hw + 0.1, h, hd - 0.12, -hw + 0.7, h + 0.35, hd - 0.04)
			_box(g, "enamel:black", -hw + 0.05, 0.25, hd, -hw + 1.1, 0.95, hd + 0.18)
			_stock(g, -hw + 0.08, -hw + 1.05, 0.3, hd + 0.02, hd + 0.16, STOCK.news, seed, 0.07, 0.05, 0.08)
			_stock(g, -hw + 0.08, -hw + 1.05, 0.6, hd + 0.02, hd + 0.16, STOCK.groc, seed + 3, 0.07, 0.05, 0.08)
		"sf_cafe":
			_counter_body(g, hw, hd, h, "timber")
			_register(g, -hw + 0.4, -hd + 0.22, h)
			# the espresso machine, the grinder, cups on top
			_box(g, "steel", 0.0, h, -hd + 0.08, 0.8, h + 0.42, -hd + 0.55)
			_box(g, "enamel:red", 0.02, h + 0.3, -hd + 0.06, 0.78, h + 0.4, -hd + 0.09)
			for k in 2:
				_box(g, "dark", 0.15 + k * 0.4, h + 0.1, -hd + 0.55, 0.25 + k * 0.4, h + 0.2, -hd + 0.62)
			_box(g, "enamel:white", 0.05, h + 0.42, -hd + 0.15, 0.75, h + 0.5, -hd + 0.45)
			_box(g, "dark", 0.9, h, -hd + 0.15, 1.08, h + 0.22, -hd + 0.33)
			_box(g, "glass", 0.92, h + 0.22, -hd + 0.17, 1.06, h + 0.42, -hd + 0.31)
			_box(g, "enamel:white", hw - 0.3, h, hd - 0.25, hw - 0.1, h + 0.25, hd - 0.05)
		"sf_teller":
			_counter_body(g, hw, hd, 1.15, "timber")
			_box(g, "dark", -hw, 1.15, -0.03, hw, 1.2, 0.03)
			_box(g, "glass", -hw + 0.03, 1.2, -0.01, hw - 0.03, h, 0.01)
			for sx in [-hw, -0.02, hw - 0.04]:
				_box(g, "steel", sx, 1.15, -0.03, sx + 0.04, h, 0.03)
			for k in 2:
				var mx := -hw * 0.5 + k * hw
				_box(g, "dark", mx - 0.25, 1.15, -hd + 0.1, mx + 0.25, 1.5, -hd + 0.14)
				_box(g, "lamp:blue", mx - 0.23, 1.17, -hd + 0.141, mx + 0.23, 1.48, -hd + 0.145)
				_box(g, "steel", mx - 0.12, 1.15, 0.0, mx + 0.12, 1.17, 0.35)                     # the slot under the glass
		"sf_dispensary":
			_counter_body(g, hw, hd, h, "enamel:teal")
			_register(g, -hw + 0.5, -hd + 0.22, h)
			_box(g, "enamel:white", 0.2, h, -hd + 0.1, 1.0, h + 0.3, -hd + 0.4)
			_stock(g, -0.2, hw - 0.1, h, hd - 0.3, hd - 0.05, STOCK.chem, seed, 0.06, 0.08, 0.15)
		"sf_bainmarie":
			_box(g, "steel", -hw, 0.08, -hd, hw, 0.9, hd)
			_box(g, "dark", -hw + 0.03, 0.0, -hd + 0.05, hw - 0.03, 0.08, hd - 0.05)
			_box(g, "steel", -hw, 0.9, -hd, hw, 0.95, hd)
			_box(g, "glass", -hw + 0.02, 0.95, hd - 0.3, hw - 0.02, h - 0.05, hd - 0.02)
			_box(g, "glass", -hw + 0.02, 0.95, -hd + 0.02, -hw + 0.04, h - 0.05, hd - 0.02)
			_box(g, "glass", hw - 0.04, 0.95, -hd + 0.02, hw - 0.02, h - 0.05, hd - 0.02)
			_box(g, "steel", -hw, h - 0.05, -hd, hw, h, hd)
			_box(g, "lamp:yellow", -hw + 0.05, h - 0.06, -hd + 0.1, hw - 0.05, h - 0.05, hd - 0.1)
			for k in 4:
				var tx := -hw + 0.08 + k * (w - 0.16) / 4.0
				_box(g, "steel", tx, 0.95, -hd + 0.1, tx + (w - 0.16) / 4.0 - 0.03, 1.0, hd - 0.35)
				_stock(g, tx + 0.02, tx + (w - 0.16) / 4.0 - 0.05, 1.0, -hd + 0.12, hd - 0.38, STOCK.food, seed + k, 0.08, 0.04, 0.07)
		"sf_bakecase", "sf_meatcase", "sf_gelatocase", "sf_cakecase":
			var pal: Array = STOCK.bake if key == "sf_bakecase" else (STOCK.meat if key == "sf_meatcase" else (STOCK.gelato if key == "sf_gelatocase" else STOCK.gelato))
			var base_m := "enamel:white" if key != "sf_bakecase" else "timber"
			_box(g, base_m, -hw, 0.08, -hd, hw, 0.8, hd)
			_box(g, "dark", -hw + 0.03, 0.0, -hd + 0.05, hw - 0.03, 0.08, hd - 0.05)
			_box(g, "steel", -hw, 0.8, -hd, hw, 0.84, hd)
			_box(g, "glass", -hw + 0.02, 0.84, hd - 0.12, hw - 0.02, h - 0.05, hd - 0.02)
			_box(g, "glass", -hw + 0.02, 0.84, -hd + 0.02, -hw + 0.04, h - 0.05, hd - 0.1)
			_box(g, "glass", hw - 0.04, 0.84, -hd + 0.02, hw - 0.02, h - 0.05, hd - 0.1)
			_box(g, base_m, -hw, h - 0.05, -hd, hw, h, hd)
			_box(g, "lamp:white", -hw + 0.05, h - 0.06, -hd + 0.1, hw - 0.05, h - 0.05, hd - 0.2)
			_stock(g, -hw + 0.08, hw - 0.08, 0.84, -hd + 0.1, hd - 0.18, pal, seed, 0.14, 0.05, 0.1)
			if h > 1.2:
				_box(g, "glass", -hw + 0.05, 1.06, -hd + 0.08, hw - 0.05, 1.075, hd - 0.15)
				_stock(g, -hw + 0.08, hw - 0.08, 1.075, -hd + 0.1, hd - 0.2, pal, seed + 5, 0.14, 0.05, 0.1)
		"sf_fryers":
			_box(g, "enamel:white", -hw, 0.9, -hd, hw, 1.95, -hd + 0.03)                          # the splashback
			for k in 3:
				var fx := -hw + k * (w / 3.0)
				_box(g, "steel", fx + 0.02, 0.0, -hd + 0.05, fx + w / 3.0 - 0.02, 0.9, hd)
				_box(g, "dark", fx + 0.06, 0.9, -hd + 0.12, fx + w / 3.0 - 0.06, 0.91, hd - 0.18)
				_box(g, "enamel:mustard", fx + 0.08, 0.905, -hd + 0.14, fx + w / 3.0 - 0.08, 0.912, hd - 0.2)   # the oil
				for b in 2:
					var bx := fx + 0.1 + b * (w / 3.0 - 0.2) / 2.0
					_box(g, "steel", bx, 0.92, -hd + 0.2, bx + (w / 3.0 - 0.24) / 2.0, 1.02, hd - 0.25)
					_box(g, "dark", bx + 0.05, 0.98, hd - 0.25, bx + 0.09, 1.0, hd + 0.05)
				_box(g, "dark", fx + 0.1, 0.6, hd, fx + w / 3.0 - 0.1, 0.65, hd + 0.02)
			# the canopy over them
			_box(g, "steel", -hw - 0.05, 1.95, -hd, hw + 0.05, h - 0.25, hd + 0.15)
			_box(g, "steel", -hw + 0.3, h - 0.25, -hd, hw - 0.3, h, hd - 0.3)
			_box(g, "dark", -hw, 1.94, -hd + 0.05, hw, 1.95, hd + 0.1)
		"sf_prep", "sf_sink":
			_box(g, "steel", -hw, h - 0.04, -hd, hw, h, hd)
			_box(g, "steel", -hw, h, -hd, hw, h + 0.12, -hd + 0.02)
			for lx in [-hw + 0.04, hw - 0.08]:
				for lz in [-hd + 0.04, hd - 0.08]:
					_box(g, "steel", lx, 0.0, lz, lx + 0.04, h - 0.04, lz + 0.04)
			_box(g, "steel", -hw + 0.04, 0.18, -hd + 0.04, hw - 0.04, 0.2, hd - 0.04)
			if key == "sf_sink":
				_box(g, "dark", -hw + 0.15, h - 0.035, -hd + 0.12, hw - 0.15, h + 0.001, hd - 0.1)
				_box(g, "steel", -0.03, h, -hd + 0.03, 0.03, h + 0.32, -hd + 0.08)
				_box(g, "steel", -0.03, h + 0.28, -hd + 0.05, 0.03, h + 0.32, -hd + 0.25)
			else:
				_box(g, "enamel:white", -hw + 0.15, h, -0.15, -hw + 0.6, h + 0.02, 0.2)
				_stock(g, 0.0, hw - 0.1, h, -hd + 0.1, -hd + 0.3, STOCK.gen, seed, 0.12, 0.08, 0.14)
				_stock(g, -hw + 0.1, hw - 0.1, 0.2, -hd + 0.1, hd - 0.1, STOCK.gen, seed + 3, 0.18, 0.12, 0.2)
		"sf_freezer", "sf_icecream":
			_box(g, "enamel:white", -hw, 0.05, -hd, hw, h - 0.06, hd)
			_box(g, "dark", -hw + 0.03, 0.0, -hd + 0.03, hw - 0.03, 0.05, hd - 0.03)
			if key == "sf_icecream":
				_box(g, "glass", -hw + 0.04, h - 0.06, -hd + 0.04, hw - 0.04, h, hd - 0.04)
				_stock(g, -hw + 0.08, hw - 0.08, h - 0.22, -hd + 0.08, hd - 0.08, STOCK.gelato, seed, 0.12, 0.04, 0.12)
				_box(g, "enamel:blue", -hw, h - 0.3, hd, hw, h - 0.12, hd + 0.01)
			else:
				_box(g, "enamel:white", -hw, h - 0.06, -hd, hw, h, hd)
				_box(g, "dark", -hw, h - 0.07, -hd, hw, h - 0.06, hd + 0.003)
				_box(g, "steel", -0.15, h - 0.12, hd, 0.15, h - 0.08, hd + 0.04)
		"sf_oven":
			_box(g, "steel", -hw, 0.0, -hd, hw, 0.5, hd)
			for k in 2:
				var oy := 0.5 + k * 0.55
				_box(g, "steel", -hw, oy, -hd, hw, oy + 0.55, hd - 0.04)
				_box(g, "dark", -hw + 0.1, oy + 0.1, hd - 0.04, hw - 0.1, oy + 0.42, hd)
				_box(g, "steel", -hw + 0.2, oy + 0.43, hd, hw - 0.2, oy + 0.46, hd + 0.05)
			_box(g, "steel", -0.12, 1.6, -hd + 0.1, 0.12, h, -hd + 0.34)
		"sf_pizzaprep":
			_box(g, "steel", -hw, 0.08, -hd, hw, h - 0.12, hd)
			for k in 2:
				_box(g, "steel", -hw + 0.06 + k * hw, 0.15, hd, -0.06 + k * hw, h - 0.2, hd + 0.02)
			_box(g, "timber", -hw, h - 0.12, -0.05, hw, h - 0.08, hd)
			_box(g, "steel", -hw, h - 0.12, -hd, hw, h, -0.05)
			_stock(g, -hw + 0.06, hw - 0.06, h - 0.1, -hd + 0.05, -0.1, STOCK.fruit, seed, 0.16, 0.06, 0.12)
		"sf_breadrack":
			for lx in [-hw, hw - 0.04]:
				_box(g, "timber", lx, 0.0, -hd, lx + 0.04, h, hd)
			for k in 5:
				var sy := 0.15 + k * 0.36
				_box(g, "timber", -hw, sy, -hd, hw, sy + 0.02, hd)
				_stock(g, -hw + 0.06, hw - 0.06, sy + 0.02, -hd + 0.05, hd - 0.05, STOCK.bake, seed + k, 0.2, 0.08, 0.14)
		"sf_block":
			_box(g, "timber", -hw, 0.62, -hd, hw, h, hd)
			for lx in [-hw + 0.05, hw - 0.13]:
				for lz in [-hd + 0.05, hd - 0.13]:
					_box(g, "timber", lx, 0.0, lz, lx + 0.08, 0.62, lz + 0.08)
		"sf_coolroom":
			_box(g, "enamel:white", -hw, 0.0, -hd, hw, h, hd - 0.05)
			_box(g, "steel", -hw + 0.05, 0.05, hd - 0.05, hw - 0.05, h - 0.1, hd)
			_box(g, "steel", hw - 0.22, 0.95, hd, hw - 0.12, 1.25, hd + 0.08)
			_box(g, "steel", -hw + 0.1, 0.25, hd, hw - 0.1, 0.3, hd + 0.01)
		"sf_coffee":
			_box(g, "enamel:charcoal", -hw, 0.0, -hd, hw, 0.9, hd)
			_box(g, "timber", -hw, 0.9, -hd, hw, 0.94, hd)
			_box(g, "dark", -hw + 0.1, 0.94, -hd + 0.05, -hw + 0.6, 1.55, hd - 0.1)
			_box(g, "lamp:white", -hw + 0.15, 1.3, hd - 0.1, -hw + 0.55, 1.5, hd - 0.099)
			_box(g, "enamel:white", 0.0, 0.94, -hd + 0.1, 0.12, 1.3, hd - 0.2)
			_box(g, "enamel:white", 0.2, 0.94, -hd + 0.1, 0.32, 1.25, hd - 0.2)
			_box(g, "enamel:red", 0.45, 0.94, -hd + 0.1, hw - 0.1, 1.05, hd - 0.15)
		"sf_menu":
			_box(g, "dark", -hw, 0.0, -hd, hw, h, hd)
			_box(g, "enamel:red", -hw, h - 0.14, hd, hw, h, hd + 0.005)
			for col in 3:
				for row in 5:
					var mx := -hw + 0.12 + col * (w - 0.2) / 3.0
					var ln := (w - 0.2) / 3.0 * (0.45 + 0.4 * float((seed >> (col * 5 + row)) & 1))
					_box(g, "lamp:white", mx, h - 0.24 - row * 0.1, hd, mx + ln, h - 0.21 - row * 0.1, hd + 0.004)
			_box(g, "steel", -hw + 0.2, h, -0.005, -hw + 0.21, h + 0.5, 0.005)
			_box(g, "steel", hw - 0.21, h, -0.005, hw - 0.2, h + 0.5, 0.005)
		"sf_fridge":
			_box(g, "enamel:white", -hw, 0.0, -hd, hw, h, hd - 0.04)
			_box(g, "lamp:white", -hw + 0.05, h - 0.3, -hd + 0.05, hw - 0.05, h - 0.28, hd - 0.06)
			for k in 5:
				var sy := 0.2 + k * 0.33
				_box(g, "steel", -hw + 0.04, sy, -hd + 0.05, hw - 0.04, sy + 0.015, hd - 0.06)
				_stock(g, -hw + 0.06, hw - 0.06, sy + 0.015, -0.1, hd - 0.08, STOCK.groc, seed + k, 0.07, 0.17, 0.08)
			_box(g, "glass", -hw + 0.03, 0.08, hd - 0.04, hw - 0.03, h - 0.12, hd)
			_box(g, "steel", hw - 0.08, 0.7, hd, hw - 0.05, 1.4, hd + 0.04)
			_box(g, "enamel:red", -hw, h - 0.12, hd - 0.04, hw, h, hd)
		"sf_produce":
			for lx in [-hw + 0.05, hw - 0.1]:
				for lz in [-hd + 0.05, hd - 0.1]:
					_box(g, "timber", lx, 0.0, lz, lx + 0.05, 0.7, lz + 0.05)
			for row in 2:
				for col in 3:
					var cx := -hw + 0.05 + col * (w - 0.1) / 3.0
					var cz := -hd + 0.05 + row * (dd - 0.1) / 2.0
					var cy := 0.6 + (0.12 if row == 0 else 0.0)
					_box(g, "timber:tan", cx, cy, cz, cx + (w - 0.1) / 3.0 - 0.04, cy + 0.14, cz + (dd - 0.1) / 2.0 - 0.04)
					_box(g, STOCK.fruit[(row * 3 + col + seed) % STOCK.fruit.size()], cx + 0.03, cy + 0.14, cz + 0.03, cx + (w - 0.1) / 3.0 - 0.07, cy + 0.2, cz + (dd - 0.1) / 2.0 - 0.07)
		"sf_producewall":
			for k in 3:
				var ty := 0.3 + k * 0.32
				var tz0 := -hd + k * 0.0
				var tz1 := hd - k * 0.17
				_box(g, "timber:tan", -hw, 0.0 if k == 0 else ty - 0.02, tz0, hw, ty + 0.1, tz1)
				for col in 4:
					var cx := -hw + 0.04 + col * (w - 0.08) / 4.0
					_box(g, STOCK.fruit[(k * 4 + col + seed) % STOCK.fruit.size()], cx, ty + 0.1, tz1 - 0.2, cx + (w - 0.08) / 4.0 - 0.04, ty + 0.17, tz1 - 0.03)
			_box(g, "timber:tan", -hw, 0.0, -hd, hw, h, -hd + 0.03)
		"sf_cartons":
			for k in 4:
				var cx := -hw + (k % 2) * hw
				var cz := -hd + (k / 2) * hd
				var ht := 0.6 + float((seed >> k) & 3) * 0.13
				_box(g, ["cloth:tan", "enamel:green", "enamel:blue", "enamel:red"][(k + seed) % 4], cx + 0.03, 0.0, cz + 0.03, cx + hw - 0.03, ht, cz + hd - 0.03)
		"sf_shelf_groc", "sf_shelf_chem", "sf_shelf_hard", "sf_shelf_news", "sf_shelf_book", "sf_shelf_wine", "sf_shelf_tackle", "sf_shelf_auto", "sf_shelf_gen", "sf_shelf_paint", "sf_smokes":
			_wall_shelf(g, key, hw, hd, h, seed)
		"sf_shelf_cloth":
			_box(g, "steel:white", -hw, 0.0, -hd, hw, h, -hd + 0.03)
			_box(g, "steel", -hw, 1.55, -hd + 0.03, hw, 1.58, -hd + 0.3)
			for k in int(w / 0.08):
				if ((seed >> (k % 24)) & 3) == 0: continue
				var cx := -hw + 0.05 + k * 0.08
				_box(g, STOCK.cloth[(k + seed) % STOCK.cloth.size()], cx, 0.7, -hd + 0.06, cx + 0.03, 1.52, hd - 0.02)
			_box(g, "steel:white", -hw, 1.75, -hd + 0.03, hw, 1.77, -hd + 0.4)
			_stock(g, -hw + 0.05, hw - 0.05, 1.77, -hd + 0.06, -hd + 0.38, STOCK.cloth, seed + 2, 0.25, 0.1, 0.18)
			_box(g, "steel:white", -hw, 0.0, -hd + 0.03, hw, 0.3, hd - 0.1)
			_stock(g, -hw + 0.05, hw - 0.05, 0.3, -hd + 0.06, hd - 0.15, STOCK.cloth, seed + 4, 0.25, 0.06, 0.12)
		"sf_gond_groc", "sf_gond_chem", "sf_gond_hard", "sf_gond_gen", "sf_gond_book", "sf_gond_auto":
			_gondola(g, key, hw, hd, h, seed)
		"sf_rack4":
			_box(g, "steel", -0.03, 0.0, -0.03, 0.03, h, 0.03)
			_box(g, "steel", -0.25, 0.0, -0.25, 0.25, 0.04, 0.25)
			_box(g, "steel", -hw, h - 0.04, -0.015, hw, h - 0.02, 0.015)
			_box(g, "steel", -0.015, h - 0.04, -hd, 0.015, h - 0.02, hd)
			for arm in 4:
				for k in 6:
					if ((seed >> (arm * 6 + k)) & 3) == 0: continue
					var t := 0.12 + k * 0.08
					var col: String = STOCK.cloth[(arm * 6 + k + seed) % STOCK.cloth.size()]
					match arm:
						0: _box(g, col, t, h - 0.85, -0.2, t + 0.03, h - 0.06, 0.2)
						1: _box(g, col, -t - 0.03, h - 0.85, -0.2, -t, h - 0.06, 0.2)
						2: _box(g, col, -0.2, h - 0.85, t, 0.2, h - 0.06, t + 0.03)
						3: _box(g, col, -0.2, h - 0.85, -t - 0.03, 0.2, h - 0.06, -t)
		"sf_change":
			_box(g, "timber", -hw, 0.0, -hd, hw, h, -hd + 0.04)
			_box(g, "timber", -hw, 0.0, -hd, -hw + 0.04, h, hd)
			_box(g, "timber", hw - 0.04, 0.0, -hd, hw, h, hd)
			_box(g, "steel", -hw, h - 0.12, hd - 0.03, hw, h - 0.1, hd)
			_box(g, "cloth:maroon", -hw + 0.05, 0.2, hd - 0.04, 0.1, h - 0.12, hd - 0.01)
			_box(g, "mirror", -hw + 0.05, 0.4, -hd + 0.04, -hw + 0.06, 1.9, -hd + 0.6)
		"sf_hair":
			_box(g, "trim:white", -hw, 0.0, -hd, hw, 0.85, hd)
			_box(g, "enamel:black", -hw - 0.01, 0.85, -hd, hw + 0.01, 0.88, hd + 0.01)
			_box(g, "mirror", -hw + 0.08, 1.0, -hd, hw - 0.08, h, -hd + 0.02)
			_box(g, "dark", -hw + 0.06, 0.98, -hd, hw - 0.06, h + 0.02, -hd + 0.015)
			_stock(g, -hw + 0.1, hw - 0.1, 0.88, -hd + 0.05, -hd + 0.2, STOCK.chem, seed, 0.06, 0.1, 0.18)
		"sf_barberchair":
			_box(g, "steel", -0.22, 0.0, -0.25, 0.22, 0.04, 0.25)
			_box(g, "steel", -0.05, 0.04, -0.05, 0.05, 0.45, 0.05)
			_box(g, "enamel:red", -hw, 0.45, -hd + 0.1, hw, 0.58, hd - 0.05)
			_box(g, "enamel:red", -hw, 0.58, -hd + 0.05, hw, h, -hd + 0.18)
			_box(g, "steel", -hw - 0.03, 0.62, -hd + 0.15, -hw + 0.03, 0.7, hd - 0.1)
			_box(g, "steel", hw - 0.03, 0.62, -hd + 0.15, hw + 0.03, 0.7, hd - 0.1)
			_box(g, "steel", -0.15, 0.15, hd - 0.05, 0.15, 0.18, hd + 0.1)
		"sf_basin":
			_box(g, "enamel:black", -hw, 0.0, -hd, hw, 0.75, hd)
			_box(g, "enamel:white", -hw + 0.05, 0.75, -hd, hw - 0.05, h, -hd + 0.35)
			_box(g, "steel", -0.02, h, -hd + 0.05, 0.02, h + 0.2, -hd + 0.09)
		"sf_boards":
			_box(g, "timber", -hw, 0.0, -hd, hw, 0.12, hd)
			_box(g, "timber", -hw, 1.2, -hd, hw, 1.26, -hd + 0.08)
			for k in 9:
				var bx := -hw + 0.15 + k * (w - 0.3) / 8.0
				var bh := 1.8 + float((seed >> k) & 3) * 0.12
				_box(g, ["enamel:white", "enamel:yellow", "enamel:teal", "enamel:pink", "enamel:blue", "enamel:white"][(k + seed) % 6], bx - 0.03, 0.12, -hd + 0.08, bx + 0.03, bh, hd - 0.05)
		"sf_rods":
			_box(g, "timber", -hw, 0.0, -hd, hw, 0.1, hd)
			_box(g, "timber", -hw, 1.3, -hd, hw, 1.35, hd)
			for k in 12:
				var rx := -hw + 0.06 + k * (w - 0.12) / 11.0
				_box(g, "dark", rx - 0.008, 0.1, -0.01, rx + 0.008, 1.9 + float(k % 3) * 0.05, 0.01)
				_box(g, ["enamel:yellow", "enamel:blue", "steel"][k % 3], rx - 0.02, 0.35, -0.02, rx + 0.02, 0.45, 0.02)
		"sf_table":
			_box(g, "timber", -hw, h - 0.04, -hd, hw, h, hd)
			_box(g, "steel", -0.03, 0.03, -0.03, 0.03, h - 0.04, 0.03)
			_box(g, "steel", -0.22, 0.0, -0.22, 0.22, 0.03, 0.22)
		"sf_cafechair", "sf_stool":
			var sy := 0.45 if key == "sf_cafechair" else h
			for lx in [-hw + 0.02, hw - 0.05]:
				for lz in [-hd + 0.02, hd - 0.05]:
					_box(g, "steel", lx, 0.0, lz, lx + 0.03, sy, lz + 0.03)
			_box(g, "timber", -hw, sy - 0.03, -hd, hw, sy, hd)
			if key == "sf_cafechair":
				_box(g, "steel", -hw + 0.02, sy, -hd + 0.02, -hw + 0.05, h, -hd + 0.05)
				_box(g, "steel", hw - 0.05, sy, -hd + 0.02, hw - 0.02, h, -hd + 0.05)
				_box(g, "timber", -hw, h - 0.14, -hd, hw, h - 0.02, -hd + 0.03)
		"sf_ledge":
			_box(g, "timber", -hw, h - 0.04, -hd, hw, h, hd)
			for lx in [-hw + 0.1, 0.0, hw - 0.14]:
				_box(g, "steel", lx, 0.0, -hd + 0.02, lx + 0.04, h - 0.04, -hd + 0.06)
		"sf_chairs3":
			_box(g, "steel", -hw, 0.0, -0.03, -hw + 0.06, 0.42, 0.03)
			_box(g, "steel", hw - 0.06, 0.0, -0.03, hw, 0.42, 0.03)
			_box(g, "steel", -hw, 0.36, -0.04, hw, 0.4, 0.04)
			for k in 3:
				var cx := -hw + 0.05 + k * (w - 0.1) / 3.0
				_box(g, "enamel:navy", cx + 0.03, 0.4, -hd + 0.05, cx + (w - 0.1) / 3.0 - 0.03, 0.46, hd)
				_box(g, "enamel:navy", cx + 0.03, 0.46, -hd + 0.02, cx + (w - 0.1) / 3.0 - 0.03, h, -hd + 0.08)
		"sf_desk":
			_box(g, "timber", -hw, h - 0.04, -hd, hw, h, hd)
			_box(g, "trim:grey", -hw, 0.0, -hd, -hw + 0.45, h - 0.04, hd)
			_box(g, "trim:grey", hw - 0.04, 0.0, -hd, hw, h - 0.04, hd)
			_box(g, "dark", -0.25, h, -hd + 0.1, 0.25, h + 0.35, -hd + 0.14)
			_box(g, "lamp:blue", -0.23, h + 0.02, -hd + 0.141, 0.23, h + 0.33, -hd + 0.145)
			_box(g, "dark", -0.2, h, -hd + 0.3, 0.2, h + 0.02, -hd + 0.45)
		"sf_officechair":
			_box(g, "dark", -0.25, 0.0, -0.25, 0.25, 0.05, 0.25)
			_box(g, "steel", -0.03, 0.05, -0.03, 0.03, 0.45, 0.03)
			_box(g, "fabric:black", -hw + 0.03, 0.45, -hd + 0.05, hw - 0.03, 0.52, hd - 0.03)
			_box(g, "fabric:black", -hw + 0.05, 0.52, -hd + 0.03, hw - 0.05, h, -hd + 0.1)
		"sf_brochure":
			_box(g, "steel", -0.03, 0.0, -0.03, 0.03, h, 0.03)
			_box(g, "steel", -0.2, 0.0, -0.15, 0.2, 0.03, 0.15)
			for k in 4:
				_box(g, "glass_dark", -hw, 0.6 + k * 0.22, -0.02, hw, 0.62 + k * 0.22, hd)
				_stock(g, -hw + 0.03, hw - 0.03, 0.62 + k * 0.22, 0.02, hd - 0.02, STOCK.news, seed + k, 0.1, 0.15, 0.17)
		"sf_spinner":
			_box(g, "steel", -0.03, 0.0, -0.03, 0.03, h, 0.03)
			_box(g, "steel", -0.2, 0.0, -0.2, 0.2, 0.04, 0.2)
			for k in 4:
				var y := 0.5 + k * 0.28
				_box(g, "steel:white", -hw, y, -0.02, hw, y + 0.24, 0.02)
				_stock(g, -hw + 0.03, hw - 0.03, y + 0.02, 0.02, 0.06, STOCK.news, seed + k, 0.08, 0.18, 0.2)
				_stock(g, -hw + 0.03, hw - 0.03, y + 0.02, -0.06, -0.02, STOCK.news, seed + k + 9, 0.08, 0.18, 0.2)
		"sf_bin":
			_box(g, "enamel:charcoal", -hw, 0.0, -hd, hw, h, hd)
			_box(g, "dark", -hw + 0.05, h, -hd + 0.05, hw - 0.05, h + 0.005, hd - 0.05)
		"sf_light":
			_box(g, "steel:white", -hw, 0.03, -hd, hw, h, hd)
			_box(g, "lamp:white", -hw + 0.03, 0.0, -0.03, hw - 0.03, 0.03, 0.03)
	var mi := MeshInstance3D.new()
	mi.mesh = g.commit()
	var holder := Node3D.new()
	holder.add_child(mi)
	return holder

static func _box(g, m: String, ax: float, ay: float, az: float, bx: float, by: float, bz: float) -> void:
	# 0.2.114: plain colours go to the one vertex-coloured surface (a draw call for the lot, not one per colour)
	var f := BuildGen.flat(m)
	if not f.is_empty():
		g.col = f[1]
		m = f[0]
	g.aabb(m, Vector3(ax, ay, az), Vector3(bx, by, bz), false)

## Rows of things on a shelf from xa to xb at height y, front to back za..zb: widths about wd, heights hmin to hmax
static func _stock(g, xa: float, xb: float, y: float, za: float, zb: float, pal: Array, seed: int, wd: float, hmin: float, hmax: float) -> void:
	var x := xa
	var i := 0
	while x + wd * 0.6 < xb:
		var s := absi(hash(seed * 131 + i))
		var ww := wd * (0.7 + float(s % 5) * 0.12)
		if x + ww > xb: ww = xb - x
		if s % 9 != 0:          # a gap here and there: it's been picked over
			var hh := lerpf(hmin, hmax, float((s >> 4) % 7) / 6.0)
			_box(g, pal[(s >> 8) % pal.size()], x, y, za + 0.01, x + ww - 0.01, y + hh, zb - 0.01)
		x += ww
		i += 1

static func _counter_body(g, hw: float, hd: float, h: float, front: String) -> void:
	_box(g, "trim:cream", -hw, 0.08, -hd, hw, h - 0.04, hd - 0.02)
	_box(g, "dark", -hw + 0.03, 0.0, -hd + 0.05, hw - 0.03, 0.08, hd - 0.06)
	_box(g, front, -hw, 0.1, hd - 0.02, hw, h - 0.06, hd + 0.01)
	_box(g, "trim:grey", -hw - 0.02, h - 0.04, -hd - 0.02, hw + 0.02, h, hd + 0.05)
	# the staff side: a shelf under the top
	_box(g, "dark", -hw + 0.05, h - 0.35, -hd - 0.001, hw - 0.05, h - 0.1, -hd + 0.002)

## A cash register on the counter top at (x, z), its screen facing the staff (-z)
static func _register(g, x: float, z: float, y := 1.0) -> void:
	_box(g, "dark", x - 0.2, y, z - 0.15, x + 0.2, y + 0.1, z + 0.18)
	_box(g, "dark", x - 0.16, y + 0.1, z - 0.1, x + 0.16, y + 0.32, z - 0.07)
	_box(g, "lamp:blue", x - 0.14, y + 0.12, z - 0.101, x + 0.14, y + 0.3, z - 0.098)
	_box(g, "dark", x - 0.08, y + 0.1, z + 0.05, x + 0.08, y + 0.2, z + 0.09)            # the customer's display
	_box(g, "lamp:green", x - 0.07, y + 0.12, z + 0.091, x + 0.07, y + 0.18, z + 0.093)

static func _wall_shelf(g, key: String, hw: float, hd: float, h: float, seed: int) -> void:
	var kind := key.trim_prefix("sf_shelf_")
	if key == "sf_smokes":
		# the tobacco cabinet: closed grey doors (it's the law), the prices up top
		_box(g, "enamel:charcoal", -hw, 0.0, -hd, hw, h, hd)
		for k in 6:
			var dx := -hw + 0.03 + (k % 3) * (hw * 2 - 0.06) / 3.0
			var dy := 0.5 + (k / 3) * 0.65
			_box(g, "steel", dx + 0.01, dy, hd, dx + (hw * 2 - 0.06) / 3.0 - 0.01, dy + 0.6, hd + 0.01)
		_box(g, "enamel:white", -hw, h - 0.15, hd, hw, h - 0.03, hd + 0.01)
		return
	var back := "steel:white"
	if kind in ["book", "wine"]: back = "timber"
	if kind in ["hard", "tackle"]: back = "fibro:tan"          # pegboard
	_box(g, back, -hw, 0.0, -hd, hw, h, -hd + 0.03)
	for lx in [-hw, hw - 0.03]:
		_box(g, "steel" if back != "timber" else "timber", lx, 0.0, -hd, lx + 0.03, h, hd)
	_box(g, back, -hw, 0.0, -hd, hw, 0.12, hd)
	var pal: Array = STOCK.get(kind, STOCK.gen)
	match kind:
		"hard", "tackle":
			# pegboard: hooks with packets down the top, boxed stock on two low shelves
			for row in 4:
				var y := 1.0 + row * 0.26
				for k in 7:
					var s := absi(hash(seed * 7 + row * 13 + k))
					if s % 5 == 0: continue
					var cx := -hw + 0.1 + k * (hw * 2 - 0.2) / 7.0
					_box(g, "steel", cx + 0.06, y + 0.18, -hd + 0.03, cx + 0.07, y + 0.19, -hd + 0.2)
					_box(g, pal[s % pal.size()], cx + 0.02, y, -hd + 0.06, cx + 0.12, y + 0.18, -hd + 0.12 + float(s % 3) * 0.02)
			for k in 2:
				var sy := 0.12 + k * 0.42
				_box(g, "steel", -hw, sy + 0.38, -hd, hw, sy + 0.4, hd)
				_stock(g, -hw + 0.05, hw - 0.05, sy, -hd + 0.05, hd - 0.03, pal, seed + k, 0.22, 0.15, 0.32)
		"news":
			# angled magazine racks
			for k in 5:
				var sy := 0.3 + k * 0.33
				_box(g, "steel:white", -hw, sy, -hd + 0.03, hw, sy + 0.02, hd - 0.15)
				_stock(g, -hw + 0.04, hw - 0.04, sy + 0.02, -hd + 0.12, -hd + 0.16, pal, seed + k, 0.21, 0.26, 0.29)
				_box(g, "glass", -hw, sy, hd - 0.17, hw, sy + 0.12, hd - 0.15)
		"wine":
			for k in 6:
				var sy := 0.15 + k * 0.29
				_box(g, "timber", -hw, sy, -hd, hw, sy + 0.02, hd)
				var nb := 9
				for b in nb:
					var s := absi(hash(seed + k * 11 + b))
					if s % 6 == 0: continue
					var bx := -hw + 0.08 + b * (hw * 2 - 0.16) / nb
					_box(g, pal[s % pal.size()], bx, sy + 0.02, -hd + 0.06, bx + 0.075, sy + 0.1, hd - 0.04)
		"paint":
			for k in 5:
				var sy := 0.12 + k * 0.38
				_box(g, "steel", -hw, sy, -hd, hw, sy + 0.02, hd)
				for b in 6:
					var s := absi(hash(seed + k * 7 + b))
					if s % 7 == 0: continue
					var bx := -hw + 0.06 + b * (hw * 2 - 0.12) / 6.0
					_box(g, "steel:white", bx, sy + 0.02, -hd + 0.08, bx + 0.16, sy + 0.24, -hd + 0.26)
					_box(g, ["enamel:red", "enamel:blue", "enamel:green", "enamel:yellow", "enamel:white", "enamel:sage"][s % 6], bx, sy + 0.24, -hd + 0.08, bx + 0.16, sy + 0.26, -hd + 0.26)
		_:
			var n := 5 if h >= 2.0 else 4
			for k in n:
				var sy := 0.12 + k * (h - 0.3) / float(n)
				_box(g, "steel" if back != "timber" else "timber", -hw, sy, -hd, hw, sy + 0.02, hd - (0.0 if kind != "book" else 0.05))
				var tall := (h - 0.3) / float(n) - 0.06
				if kind == "book":
					_stock(g, -hw + 0.04, hw - 0.04, sy + 0.02, -hd + 0.05, hd - 0.08, pal, seed + k, 0.035, tall * 0.65, tall * 0.92)
				else:
					_stock(g, -hw + 0.04, hw - 0.04, sy + 0.02, -hd + 0.06, hd - 0.03, pal, seed + k, 0.1, tall * 0.45, tall * 0.85)
	_box(g, "enamel:" + ["red", "blue", "green", "yellow"][seed % 4], -hw, h - 0.1, hd - 0.02, hw, h, hd)          # the header

static func _gondola(g, key: String, hw: float, hd: float, h: float, seed: int) -> void:
	var kind := key.trim_prefix("sf_gond_")
	var pal: Array = STOCK.get(kind, STOCK.gen)
	var back := "fibro:tan" if kind == "hard" else "steel:white"
	_box(g, back, -hw, 0.0, -0.03, hw, h, 0.03)
	_box(g, "steel:white", -hw, 0.0, -hd, hw, 0.12, hd)
	if kind == "hard":
		# a hardware gondola: two shelves of boxed stock low, pegboard with hooks of packets above
		for lx in [-hw, hw - 0.03]:
			_box(g, "steel:white", lx, 0.0, -hd, lx + 0.03, h, hd)
		for sd: float in [-1.0, 1.0]:
			for k in 2:
				var sy := 0.12 + k * 0.4
				var za := minf(sd * 0.03, sd * (hd - 0.03))
				var zb := maxf(sd * 0.03, sd * (hd - 0.03))
				_box(g, "steel:white", -hw, sy + 0.38, za, hw, sy + 0.4, zb)
				_stock(g, -hw + 0.04, hw - 0.04, sy, za + 0.02, zb - 0.02, pal, seed + k + int(sd * 10), 0.2, 0.14, 0.3)
			for row in 2:
				var y := 0.95 + row * 0.27
				for k in 6:
					var hs := absi(hash(seed * 5 + row * 17 + k + int(sd * 31)))
					if hs % 5 == 0: continue
					var cx := -hw + 0.08 + k * (hw * 2 - 0.16) / 6.0
					_box(g, "steel", cx + 0.06, y + 0.18, minf(sd * 0.03, sd * 0.2), cx + 0.07, y + 0.19, maxf(sd * 0.03, sd * 0.2))
					_box(g, pal[hs % pal.size()], cx + 0.02, y, minf(sd * 0.06, sd * 0.13), cx + 0.13, y + 0.18, maxf(sd * 0.06, sd * 0.13))
		_box(g, "steel:white", -hw, h - 0.03, -0.1, hw, h, 0.1)
		return
	for lx in [-hw, hw - 0.03]:
		_box(g, "steel:white", lx, 0.0, -hd, lx + 0.03, h, hd)
	for sd in [-1.0, 1.0]:
		var n := 4
		for k in n:
			var sy := 0.12 + k * (h - 0.25) / float(n)
			var dep := hd - 0.03 - k * 0.05
			var za := minf(sd * 0.03, sd * dep)
			var zb := maxf(sd * 0.03, sd * dep)
			_box(g, "steel:white", -hw, sy, za, hw, sy + 0.02, zb)
			var tall := (h - 0.25) / float(n) - 0.05
			if kind == "book":
				_stock(g, -hw + 0.04, hw - 0.04, sy + 0.02, za + 0.02, zb - 0.02, pal, seed + k + int(sd * 10), 0.035, tall * 0.65, tall * 0.92)
			else:
				_stock(g, -hw + 0.04, hw - 0.04, sy + 0.02, za + 0.02, zb - 0.02, pal, seed + k + int(sd * 10), 0.11, tall * 0.4, tall * 0.85)
	_box(g, "steel:white", -hw, h - 0.03, -0.1, hw, h, 0.1)
