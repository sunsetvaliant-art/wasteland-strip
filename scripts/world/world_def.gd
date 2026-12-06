class_name WorldDef
extends RefCounted
## 0.2.102: which world you're in. "tropic" (the default): Kinsale Island, the generated Far North Queensland high
## island (tools/tropic/gen_island.py: assets/world/tropic/). "tweed": the real Tweed Valley map (switchable in the
## launcher and the Esc menu, its towns full or empty by world_kind). Every system that reads a map file asks for it
## through file(): in the island world that's the island's own copy (or nothing, if the island has none: no servos,
## no traced malls, no Tweed streets), in the Tweed world the file as it always was.

## 0.2.124: a third world, "magnetic": Magnetic Island (Queensland) from the real data (tools/tropic2/), in the same
## frame and with the island systems; its files in assets/world/magnetic/, its saves in user://magnetic/
static var DIR := "res://assets/world/tropic/"
const X0 := -10240.0
const Z0 := -10240.0
const SIZE := 15360.0
const N := 3072
## the island's version: user files laid down for an older island (Forge terrain edits, the save) aren't used
static var VER := "tropic4"      # 0.2.106: the towns resized, the jetty roads

static var _info := {}

## the world can change without the program restarting (the Esc menu reloads the scene): main calls this first
static func refresh() -> void:
	DIR = "res://assets/world/%s/" % ("magnetic" if name() == "magnetic" else "tropic")
	VER = "magnetic1" if name() == "magnetic" else "tropic4"
	_info = {}

## "tropic" (Kinsale Island), "magnetic" (Magnetic Island) or "tweed"
static func name() -> String:
	var w := OS.get_environment("WORLD")
	if w == "" and Settings != null: w = str(Settings.get_v("world"))
	return w if w in ["tweed", "magnetic"] else "tropic"

## an island world (Kinsale or Magnetic): the island systems, not the Tweed's
static func tropic() -> bool:
	return name() != "tweed"

static func magnetic() -> bool:
	return name() == "magnetic"

static func file(tweed_path: String) -> String:
	if not tropic(): return tweed_path
	return DIR + tweed_path.get_file()

## where this world's own saves go (the Tweed's stay where they always were)
static func user_dir() -> String:
	if not tropic(): return "user://"
	var d := "user://%s" % name()
	DirAccess.make_dir_recursive_absolute(d)
	return d + "/"

static func info() -> Dictionary:
	if _info.is_empty() and tropic():
		var d = JSON.parse_string(FileAccess.get_file_as_string(DIR + "world.json"))
		_info = d if d is Dictionary else {}
	return _info

static func towns() -> Array:
	return info().get("towns", [])

## where you start: the island's port town, on its main road
static func spawn(main) -> Vector3:
	if not tropic(): return main.PUB
	var s: Array = info().get("spawn", [0.0, 0.0])
	return Vector3(float(s[0]), 0.0, float(s[1]))

## the sea-distance map's corner (sea_dist.png: 10 m a pixel)
static func sea_origin() -> Vector2:
	return Vector2(X0, Z0) if tropic() else Vector2(12000.0, -20480.0)

## the island's terrain from its height and control maps (one-off, a second or two at the start): Terrain3D regions
## of 1024 at 5 m from (X0, Z0)
static func import_terrain(terrain: Terrain3D) -> bool:
	var t0 := Time.get_ticks_msec()
	var hb := FileAccess.get_file_as_bytes(DIR + "height.bin.gz")
	var cb := FileAccess.get_file_as_bytes(DIR + "control.bin.gz")
	if hb.is_empty() or cb.is_empty():
		push_error("island terrain missing")
		return false
	var hr := hb.decompress(N * N * 4, FileAccess.COMPRESSION_GZIP)
	var cr := cb.decompress(N * N * 4, FileAccess.COMPRESSION_GZIP)
	if hr.size() != N * N * 4 or cr.size() != N * N * 4:
		push_error("island terrain didn't unpack (%d, %d)" % [hr.size(), cr.size()])
		return false
	var hi := Image.create_from_data(N, N, false, Image.FORMAT_RF, hr)
	var ci := Image.create_from_data(N, N, false, Image.FORMAT_RF, cr)
	terrain.data.import_images([hi, ci, null], Vector3(X0, 0.0, Z0), 0.0, 1.0)
	print("ISLAND terrain imported in %d ms (%d regions)" % [Time.get_ticks_msec() - t0, terrain.data.get_region_count()])
	return true
