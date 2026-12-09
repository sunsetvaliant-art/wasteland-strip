class_name Vegetation
extends Node3D
## Streams plants around the camera from the map masks, the same groups as the browser build (forest, open, town,
## beach, wet, understory, edge) plus grass. Trees in 256 m cells out to TREE_R, scrub in 64 m cells, grass in 32 m.
## Everything is deterministic: the same spot always grows the same plants.

const X0 := -8960.0
const Z0 := -16960.0
const MPX := 10.0
var TREE_R := 750.0
var UNDER_R := 110.0
var GRASS_R := 55.0
var SCAN_R := 10.0             # real grass_medium_01 clumps out to here, cards of them beyond

# key, groups it grows in (weight) — from VEG_DEF
const DEF := {
	# the subtropics: rainforest with palms and figs through it, bananas and bamboo wherever it's wet or someone once
	# lived, gums and jacarandas in the open, coconuts on the sand
	"jungle": {}, "island1": {},
	"rubberfig": {}, "ghostgum": {},"tree2": {},
	"coconut": {}, "palms": {}, "palm4": {},
	"banana": {}, "bamboo": {}, "jacaranda": {},
	# 0.2.99: the imported and scanned plants are retired (the user: "remove any non generated foliage or flora"):
	# no group weights, so nothing places them. Generated ones in their places (groundfern0, elephantear0, brushshrub0)
	"fern": {}, "fern2": {}, "monstera": {}, "elephant": {},
	# Poly Haven plants added 2026-11-13 (tools/bake_veg.gd PH): more kinds under the trees and along the edges
	"pachira": {}, "calathea": {}, "fern3": {}, "anthurium": {},
	"shrub2": {}, "shrub3": {}, "nettle": {}, "periwinkle": {},
	"stump": {}, "mossrock": {},
	"groundfern0": {"under": 1.6, "edge": 0.3}, "elephantear0": {"under": 0.6, "wet": 0.3, "edge": 0.2},
	"brushshrub0": {"edge": 1.6, "under": 0.5, "town": 0.15},
	# 0.2.78-82: the generated trees (tools/trees/). Forest: tall gums with brush box and camphor, figs and palms in the
	# gullies, tree ferns under them; open country: ghost and red gums, camphor in the paddocks; towns: poincianas,
	# jacarandas, figs, palms, brush box street trees; wet ground: paperbarks, river she-oaks, ferns, palms; behind the
	# beach: pandanus, coastal she-oak, banksia, cottonwood, the odd coconut
	"spottedgum0": {"forest": 0.4, "open": 0.18, "town": 0.04}, "spottedgum1": {"forest": 0.35, "open": 0.18},
	"redgum0": {"forest": 0.3, "open": 0.25}, "redgum1": {"forest": 0.3, "open": 0.25, "town": 0.04},
	"ghostgum0": {"open": 0.45, "forest": 0.05, "town": 0.08}, "ghostgum1": {"open": 0.4, "forest": 0.05, "town": 0.06},
	"paperbark0": {"wet": 0.6, "forest": 0.05, "beach": 0.12}, "paperbark1": {"wet": 0.55, "forest": 0.04, "beach": 0.08},
	"tallowwood0": {"forest": 0.4, "open": 0.06}, "brushbox0": {"forest": 0.3, "town": 0.35, "open": 0.04},
	"camphor0": {"open": 0.25, "forest": 0.12, "wet": 0.12, "town": 0.12}, "fig0": {"forest": 0.1, "open": 0.05, "town": 0.12, "wet": 0.06},
	"poinciana0": {"town": 0.35, "open": 0.02}, "jacaranda0": {"town": 0.3, "open": 0.03},
	"banksia0": {"beach": 0.45, "open": 0.04}, "casuarina0": {"beach": 0.5, "wet": 0.35, "open": 0.04},
	"cottonwood0": {"beach": 0.3, "wet": 0.08}, "bangalow0": {"forest": 0.2, "wet": 0.35, "town": 0.1},
	"cabbagepalm0": {"forest": 0.12, "wet": 0.12, "open": 0.03}, "coconut0": {"beach": 0.12, "town": 0.1},
	"treefern0": {"forest": 0.25, "wet": 0.2}, "pandanus0": {"beach": 0.55},
	# 0.2.87: the rest of the natives (scribbly gum, ironbark, blackbutt, swamp mahogany, hoop pine, lilly pilly, flame
	# tree), the backyard and orchard trees (mango, frangipani, bottlebrush, macadamia), generated bananas and bamboo
	# (the imported ones retired), and under the trees: lantana, burrawangs, grass trees
	"scribblygum0": {"open": 0.12, "forest": 0.08}, "ironbark0": {"forest": 0.2, "open": 0.12}, "blackbutt0": {"forest": 0.3},
	"swampmahogany0": {"wet": 0.35, "beach": 0.06}, "hooppine0": {"forest": 0.12, "town": 0.03},
	"lillypilly0": {"town": 0.14, "forest": 0.1, "wet": 0.08}, "flametree0": {"forest": 0.05, "town": 0.06},
	"mango0": {"town": 0.18, "open": 0.04}, "frangipani0": {"town": 0.2, "beach": 0.05}, "bottlebrush0": {"town": 0.14, "wet": 0.12},
	"macadamia0": {"open": 0.06}, "banana0": {"wet": 0.8, "town": 0.5, "forest": 0.2, "open": 0.15},
	"bamboo0": {"wet": 1.0, "forest": 0.2, "open": 0.08, "town": 0.12},
	"lantana0": {"edge": 0.6, "under": 0.12}, "burrawang0": {"under": 0.25, "edge": 0.1}, "grasstree0": {"edge": 0.15, "under": 0.08},
	# generated grass clumps: tussocks and blady grass along the edges, lomandra by the creeks and gardens, spinifex on
	# the dunes
	"tussock0": {"edge": 0.7, "dune": 0.15}, "bladygrass0": {"edge": 0.45}, "lomandra0": {"edge": 0.25, "under": 0.1, "dune": 0.2},
	"spinifex0": {"dune": 1.0},
	"slashpine0": {}, "log0": {},
	# 0.2.93: the mangroves, placed by their own map (assets/world/mangrove.png, tools/mangroves.py), not by group
	"greymangrove0": {}, "rivermangrove0": {}, "redmangrove0": {}, "pneu0": {},
	# 0.2.102: the island's own: fan palms, black bean, beach almond, ginger; the vines go with their trees (VINE_HOST)
	"fanpalm0": {"wet": 0.25}, "blackbean0": {}, "beachalmond0": {"beach": 0.35}, "ginger0": {"under": 0.15},
	# 0.2.127: Magnetic Island's own (tools/trees/gen_trees.py; placed by the FOREST "m_*" tables only)
	"bloodwood0": {}, "moretonash0": {}, "kapok0": {}, "burdekinplum0": {}, "cycad0": {}, "livistona0": {},
	"kangaroograss0": {}, "speargrass0": {}, "samphire0": {}, "saltcouch0": {},
	"liana0": {}, "climber0": {},
	"bush1": {}, "shrub1": {}, "shrub4": {}, "weed": {},
}
## 0.2.99: imported and scanned plants no longer used anywhere (not loaded, not in the Forge palette)
const RETIRED := ["jungle", "island1", "rubberfig", "ghostgum", "tree2", "coconut", "palms", "palm4", "banana", "bamboo", "jacaranda",
	"fern", "fern2", "monstera", "elephant", "pachira", "calathea", "fern3", "anthurium", "shrub2", "shrub3", "nettle", "periwinkle",
	"stump", "mossrock", "bush1", "shrub1", "shrub4", "weed"]
## 0.2.92: the forest is five forests, by where it is (forest_type): rainforest in the gullies and up on the caldera,
## wet sclerophyll (tall blackbutt, tallowwood and brush box over a rainforest understorey) on the mid slopes, dry
## sclerophyll (spotted gum, ironbark, red gum, scribbly gum over grass trees, burrawangs and grass) on the lower
## ridges, paperbark and swamp mahogany swamps on the wet flats, and the pine plantations (hoop and slash pine in
## rows) in blocks here and there. Each has its own trees, understorey and floor.
const FOREST := {
	"rain": {"fig0": 0.35, "bangalow0": 0.4, "treefern0": 0.35, "lillypilly0": 0.35, "flametree0": 0.12, "hooppine0": 0.12,
		"brushbox0": 0.15, "cabbagepalm0": 0.18, "camphor0": 0.08, "tallowwood0": 0.06},
	"wetscl": {"blackbutt0": 0.4, "tallowwood0": 0.4, "brushbox0": 0.3, "treefern0": 0.12, "bangalow0": 0.08, "lillypilly0": 0.1,
		"flametree0": 0.04, "hooppine0": 0.05, "spottedgum1": 0.06},
	"dryscl": {"spottedgum0": 0.35, "spottedgum1": 0.3, "ironbark0": 0.35, "redgum0": 0.2, "redgum1": 0.2, "scribblygum0": 0.25,
		"tallowwood0": 0.08, "ghostgum0": 0.04, "casuarina0": 0.05},
	"swamp": {"fanpalm0": 0.35, "paperbark0": 0.6, "paperbark1": 0.55, "swampmahogany0": 0.45, "casuarina0": 0.18, "cabbagepalm0": 0.15, "bangalow0": 0.08},
	"pine": {"hooppine0": 0.5, "slashpine0": 0.5},
	# 0.2.102: the island (Far North Queensland): lowland rainforest thick with palms, figs and vines; upland
	# rainforest with hoop pines and tree ferns in the cloud; littoral forest and pandanus behind the beaches
	"lowland": {"fanpalm0": 0.5, "blackbean0": 0.3, "fig0": 0.4, "bangalow0": 0.55, "cabbagepalm0": 0.3, "lillypilly0": 0.3, "flametree0": 0.1, "treefern0": 0.12,
		"camphor0": 0.05, "brushbox0": 0.08, "banana0": 0.12, "bamboo0": 0.04},
	"upland": {"blackbean0": 0.15, "hooppine0": 0.3, "treefern0": 0.55, "fig0": 0.2, "lillypilly0": 0.3, "bangalow0": 0.25, "flametree0": 0.12,
		"brushbox0": 0.15, "tallowwood0": 0.06},
	"littoral": {"beachalmond0": 0.5, "pandanus0": 0.5, "casuarina0": 0.45, "cottonwood0": 0.4, "coconut0": 0.35, "cabbagepalm0": 0.15, "fig0": 0.08,
		"lillypilly0": 0.08, "banksia0": 0.1},
	# 0.2.126: Magnetic Island (the dry tropics), from Queensland's regional ecosystem map: open woodland of grey
	# ironbark, bloodwoods and Moreton Bay ash with she-oak, kapok and the weeping fan palm (0.2.127: their own models);
	# low woodland and shrubland on the granite (brush box, acacia scrub); brush box closed forest; semi-evergreen vine
	# thicket in the gullies (figs, kurrajongs, hoop pines over it); hoop pines among the boulders; poplar gum and red
	# gum on the creek flats; Moreton Bay ash, she-oak, pandanus behind the beaches; tea-tree in the swamps
	"m_ironbark": {"ironbark0": 0.45, "bloodwood0": 0.4, "moretonash0": 0.3, "redgum1": 0.1, "casuarina0": 0.12, "livistona0": 0.05,
		"kapok0": 0.04},
	"m_lowwood": {"brushbox0": 0.35, "burdekinplum0": 0.2, "ironbark0": 0.15, "bloodwood0": 0.12, "kapok0": 0.12, "lillypilly0": 0.1,
		"casuarina0": 0.1, "hooppine0": 0.04, "fig0": 0.03},
	"m_brushbox": {"brushbox0": 0.85, "lillypilly0": 0.12, "casuarina0": 0.08, "ironbark0": 0.05},
	"m_vine": {"fig0": 0.35, "burdekinplum0": 0.35, "lillypilly0": 0.3, "flametree0": 0.25, "hooppine0": 0.25, "kapok0": 0.1,
		"livistona0": 0.05, "cottonwood0": 0.04},
	"m_hooppine": {"hooppine0": 0.8, "fig0": 0.15, "brushbox0": 0.12, "burdekinplum0": 0.08, "lillypilly0": 0.08, "flametree0": 0.06},
	"m_alluvial": {"redgum0": 0.35, "redgum1": 0.3, "bloodwood0": 0.3, "moretonash0": 0.3, "paperbark0": 0.15, "casuarina0": 0.15,
		"pandanus0": 0.08, "fig0": 0.04},
	"m_beach": {"moretonash0": 0.4, "casuarina0": 0.45, "pandanus0": 0.35, "beachalmond0": 0.25, "cottonwood0": 0.25, "paperbark1": 0.15,
		"coconut0": 0.04},
	"m_teatree": {"paperbark0": 0.6, "paperbark1": 0.55, "bottlebrush0": 0.25, "pandanus0": 0.2, "casuarina0": 0.1},
	"m_saltmarsh": {"greymangrove0": 0.05},
	"m_grass": {"moretonash0": 0.3, "bloodwood0": 0.2, "ironbark0": 0.15, "mango0": 0.04},
	"m_town": {"mango0": 0.3, "poinciana0": 0.3, "frangipani0": 0.25, "coconut0": 0.2, "fig0": 0.1, "moretonash0": 0.15, "brushbox0": 0.1,
		"bottlebrush0": 0.1},
	# their understoreys: kangaroo and black spear grass tussocks, grass trees, the native cycad, acacia shrubs, lantana;
	# samphire and salt couch on the salt flats
	"under_m_ironbark": {"kangaroograss0": 1.0, "speargrass0": 0.9, "tussock0": 0.3, "grasstree0": 0.4, "cycad0": 0.3, "brushshrub0": 0.25,
		"lantana0": 0.15, "log0": 0.25},
	"under_m_lowwood": {"brushshrub0": 1.0, "speargrass0": 0.6, "kangaroograss0": 0.3, "grasstree0": 0.45, "cycad0": 0.3, "lantana0": 0.2, "log0": 0.2},
	"under_m_brushbox": {"brushshrub0": 0.9, "grasstree0": 0.7, "lomandra0": 0.25, "log0": 0.35},
	"under_m_vine": {"brushshrub0": 0.7, "lomandra0": 0.4, "groundfern0": 0.3, "log0": 0.5, "cycad0": 0.2},
	"under_m_hooppine": {"brushshrub0": 0.6, "grasstree0": 0.4, "speargrass0": 0.4, "cycad0": 0.25, "lomandra0": 0.2, "log0": 0.3},
	"under_m_alluvial": {"speargrass0": 0.8, "kangaroograss0": 0.7, "bladygrass0": 0.6, "lomandra0": 0.25, "lantana0": 0.2, "log0": 0.3},
	"under_m_beach": {"spinifex0": 0.8, "lomandra0": 0.5, "bladygrass0": 0.4, "brushshrub0": 0.3},
	"under_m_teatree": {"lomandra0": 0.8, "tussock0": 0.6, "bladygrass0": 0.5},
	"under_m_saltmarsh": {"samphire0": 1.0, "saltcouch0": 1.2},
	"under_m_grass": {"speargrass0": 1.0, "kangaroograss0": 0.9, "bladygrass0": 0.6, "lantana0": 0.3},
	"under_m_town": {"brushshrub0": 0.4, "lomandra0": 0.3},
	# under the trees
	"under_rain": {"groundfern0": 2.6, "elephantear0": 0.9, "brushshrub0": 0.35, "log0": 0.45, "lomandra0": 0.15},
	"under_wetscl": {"groundfern0": 1.5, "lomandra0": 0.3, "log0": 0.5, "lantana0": 0.15, "elephantear0": 0.2, "brushshrub0": 0.2},
	"under_dryscl": {"grasstree0": 0.5, "burrawang0": 0.45, "tussock0": 0.6, "bladygrass0": 0.45, "lantana0": 0.25, "log0": 0.35,
		"lomandra0": 0.2},
	"under_swamp": {"lomandra0": 0.6, "groundfern0": 0.4, "elephantear0": 0.35, "bladygrass0": 0.3, "log0": 0.15},
	"under_pine": {"log0": 0.45, "groundfern0": 0.15, "lantana0": 0.08},
	"under_lowland": {"ginger0": 0.8, "groundfern0": 2.0, "elephantear0": 1.4, "brushshrub0": 0.45, "log0": 0.4, "lomandra0": 0.15, "burrawang0": 0.2},
	"under_upland": {"ginger0": 0.3, "groundfern0": 2.6, "elephantear0": 0.5, "brushshrub0": 0.35, "log0": 0.45, "lomandra0": 0.2},
	"under_littoral": {"lomandra0": 0.8, "brushshrub0": 0.5, "bladygrass0": 0.4, "elephantear0": 0.2, "groundfern0": 0.2},
}
const TREES := ["jungle", "island1", "rubberfig", "ghostgum", "tree2", "coconut", "palms", "palm4", "banana", "bamboo", "jacaranda",
	"spottedgum0", "spottedgum1", "redgum0", "redgum1", "ghostgum0", "ghostgum1", "paperbark0", "paperbark1",
	"tallowwood0", "brushbox0", "camphor0", "fig0", "poinciana0", "jacaranda0", "banksia0", "casuarina0", "cottonwood0",
	"bangalow0", "cabbagepalm0", "coconut0", "treefern0", "pandanus0",
	"scribblygum0", "ironbark0", "blackbutt0", "swampmahogany0", "hooppine0", "lillypilly0", "flametree0", "mango0",
	"frangipani0", "bottlebrush0", "macadamia0", "banana0", "bamboo0", "greymangrove0", "rivermangrove0", "redmangrove0",
	"fanpalm0", "blackbean0", "beachalmond0", "liana0", "climber0", "bloodwood0", "moretonash0", "kapok0", "burdekinplum0", "livistona0"]
const ISLAND_ONLY := ["fanpalm0", "blackbean0", "beachalmond0", "ginger0", "liana0", "climber0"]
## 0.2.102: trees the island's vines grow on: [trunk radius at the foot, height] of the generated tree (the climber is
## wound round a 0.5 m trunk; the liana's 17 m)
const VINE_HOST := {"fig0": [1.05, 20.0], "lillypilly0": [0.3, 10.0], "flametree0": [0.36, 12.0], "brushbox0": [0.5, 22.0],
	"blackbean0": [0.62, 26.0], "camphor0": [0.62, 16.0], "tallowwood0": [0.6, 30.0], "hooppine0": [0.5, 30.0],
	"bangalow0": [0.0, 16.0], "cabbagepalm0": [0.0, 20.0], "fanpalm0": [0.0, 7.5]}
const TALL_GRASS := ["speargrass0", "kangaroograss0", "bladygrass0", "tussock0"]
const SMALL := ["cycad0", "kangaroograss0", "speargrass0", "samphire0", "saltcouch0", "ginger0", "groundfern0", "elephantear0", "brushshrub0", "lantana0", "burrawang0", "grasstree0", "tussock0", "bladygrass0", "lomandra0", "spinifex0"]

var terrain: Terrain3D
var mask: Image
var mask2: Image
# the strip north of the old map edge has maps of its own (tools/bake_north_veg.py), 10 m a pixel from (XN, ZN)
const XN := 8480.0
const ZN := -19960.0
var mask_n: Image
var mask2_n: Image
var roadmask: Image       # 5 m clearance from the nearest road edge: (m + 10) x 10
var mangmask: Image       # 0.2.93: the mangroves (tools/mangroves.py): r mangrove, g metres to open water, b metres in from the landward edge
var meshes := {}
var groups := {}        # group -> [[key, weight], ...]
var scan_meshes: Array = []     # photogrammetry grass and weed clumps, one mesh per variant
var near_mats: Array = []
var card_mesh: ArrayMesh        # beyond the real clumps: crossed cards showing pictures of them
var card_mat: ShaderMaterial
var cards_ready := false
var layers := {}        # name -> {cell, radius, cells: {}}
var colliders: Array = []

var density := 1.0
var cam_last := Vector3.ZERO

## 0.2.91: the bark keeps its full mesh at any distance. The baked LODs (tools/bake_veg.gd) simplified the trunks and
## limbs too, and the simplifier split them open along their texture seams: at a low render scale (the LODs kick in
## sooner) trunks a few metres off had gaps you could see through. Leaves keep their LODs.
func _solid_trunks(m: Mesh) -> Mesh:
	if not (m is ArrayMesh): return m
	var am := m as ArrayMesh
	var out := ArrayMesh.new()
	for i in am.get_surface_count():
		var mat := am.surface_get_material(i)
		var leaf: bool = mat is ShaderMaterial and bool((mat as ShaderMaterial).get_shader_parameter("leaf"))
		var arr := am.surface_get_arrays(i)
		if leaf:
			# keep the leaves' LODs
			out.add_surface_from_arrays(am.surface_get_primitive_type(i), arr, [], _lods_of(am, i))
		else:
			out.add_surface_from_arrays(am.surface_get_primitive_type(i), arr)
		out.surface_set_material(i, mat)
	out.resource_name = am.resource_name
	return out

func _lods_of(am: ArrayMesh, i: int) -> Dictionary:
	# the surface's LOD index arrays straight from the server (ArrayMesh has no getter for them)
	var sd: Dictionary = RenderingServer.mesh_get_surface(am.get_rid(), i)
	var out := {}
	for l in sd.get("lods", []):
		var idx: PackedByteArray = l.index_data
		out[float(l.edge_length)] = idx.to_int32_array() if int(sd.get("vertex_count", 0)) > 65535 else _u16(idx)
	return out

func _u16(b: PackedByteArray) -> PackedInt32Array:
	var o := PackedInt32Array()
	o.resize(b.size() / 2)
	for k in o.size(): o[k] = b.decode_u16(k * 2)
	return o

var low_shadows := false             # 0.2.96: main sets it from the settings (the scrub casts none then)
var far_shadows := true              # 0.2.100: the shadows reach past BAND_MID (settings: shadow distance)

var _blades_was := true
## Live from the settings menu. A density change regrows the scrub and grass.
func set_ranges(tree_r: float, grass_r: float, dens: float) -> void:
	if OS.get_environment("VEG_TREE_R") != "": tree_r = float(OS.get_environment("VEG_TREE_R"))      # (shots: the sandbox's memory)
	TREE_R = tree_r
	GRASS_R = grass_r
	for lm in litter_mats: lm.set_shader_parameter("fade_to", grass_r)
	UNDER_R = max(grass_r * 1.8, 80.0)
	if layers.is_empty():
		return
	layers.tree.r = TREE_R
	layers.small.r = UNDER_R
	layers.grass.r = GRASS_R
	SCAN_R = clamp(grass_r * 0.22, 7.0, 14.0)
	if layers.has("scan"): layers.scan.r = SCAN_R
	_apply_hand_over()
	# (0.2.147: the blade grass switched on or off regrows the grass too: the clumps and tall grass depend on it)
	var bl := blades_on()
	if abs(dens - density) > 0.01 or bl != _blades_was:
		_blades_was = bl
		density = dens
		_gen += 1
		_pending.clear()
		for n in ["small", "grass", "scan"]:
			if not layers.has(n): continue          # no scanned plants loaded: no scan layer
			for k in layers[n].cells:
				if layers[n].cells[k]: layers[n].cells[k].queue_free()
			layers[n].cells.clear()

## 0.2.102: where the plant maps start (the Tweed's or the island's), and the mangrove map's corner
var mx0 := X0
var mz0 := Z0
var mg0 := Vector2(-8960.0, -20480.0)
var island := false
var magnetic := false        # 0.2.126: Magnetic Island's own plants (FT_MAG, GRASS_MAG)
## the island's forest types, by the code in vegmask2's alpha (tools/tropic/gen_island.py FT)
const FT_CODE := {1: "rain", 2: "wetscl", 3: "dryscl", 4: "swamp", 6: "lowland", 7: "upland", 8: "littoral"}
## 0.2.126: Magnetic Island's plant communities (tools/tropic2/features_magnetic.py COMM)
const FT_MAG := {1: "m_ironbark", 2: "m_lowwood", 3: "m_brushbox", 4: "m_vine", 5: "m_hooppine", 6: "m_alluvial", 7: "m_beach",
	8: "m_teatree", 9: "m_saltmarsh", 10: "m_grass", 11: "m_mangrove", 12: "m_town"}
## and their grass: how much of it (x the usual) and how tall: tall tussock grass under the open woodland and on the
## cleared flats, little under the closed forests, short lawns in town, sparse on the salt flats
const GRASS_MAG := {"m_ironbark": Vector2(1.15, 1.45), "m_lowwood": Vector2(0.8, 1.25), "m_brushbox": Vector2(0.2, 0.9),
	"m_vine": Vector2(0.05, 0.8), "m_hooppine": Vector2(0.35, 1.1), "m_alluvial": Vector2(1.2, 1.5), "m_beach": Vector2(0.45, 0.9),
	"m_teatree": Vector2(1.0, 1.3), "m_saltmarsh": Vector2(0.4, 0.45), "m_grass": Vector2(1.4, 1.6), "m_mangrove": Vector2(0.0, 1.0),
	"m_town": Vector2(1.0, 0.55)}

func setup(t: Terrain3D) -> void:
	island = WorldDef.tropic()
	magnetic = WorldDef.magnetic()
	terrain = t
	if OS.get_environment("VEG_TREE_R") != "": TREE_R = float(OS.get_environment("VEG_TREE_R"))
	if island:
		mask = load(WorldDef.DIR + "vegmask.png")
		mask2 = load(WorldDef.DIR + "vegmask2.png")
		roadmask = load(WorldDef.DIR + "roadmask.png")
		mangmask = load(WorldDef.DIR + "mangrove.png")
		mx0 = WorldDef.X0; mz0 = WorldDef.Z0; mg0 = Vector2(WorldDef.X0, WorldDef.Z0)
	else:
		mask = load("res://assets/vegmask.png")
		mask2 = load("res://assets/vegmask2.png")
	if island: pass
	elif ResourceLoader.exists("res://assets/vegmask_north.png"):
		mask_n = load("res://assets/vegmask_north.png")          # imported as Image, like the others
		mask2_n = load("res://assets/vegmask2_north.png")
	if not island and ResourceLoader.exists("res://assets/roadmask.png"):
		roadmask = load("res://assets/roadmask.png")
	if not island and ResourceLoader.exists("res://assets/world/mangrove.png"):
		mangmask = load("res://assets/world/mangrove.png")
	var t_solid := Time.get_ticks_msec()
	for k in DEF:
		if k in RETIRED: continue
		# (the mangroves keep their bark's LODs: their trunks are hidden in the crowns and their roots are most of them)
		# (0.2.95: the bark keeps its LODs again: the see-through trunks were the shader's (foliage.gdshader), not seams)
		meshes[k] = load("res://assets/veg/%s.res" % k)
		if not island and k in ISLAND_ONLY: continue          # (loaded for the Forge, placed on the island only)
		for g in DEF[k]:
			if not groups.has(g):
				groups[g] = []
			groups[g].append([k, DEF[k][g]])
	print("VEG solid trunks in %d ms" % (Time.get_ticks_msec() - t_solid))
	for g in FOREST:
		groups[g] = []
		for k in FOREST[g]:
			if meshes.get(k) != null: groups[g].append([k, FOREST[g][k]])
	if magnetic:
		# 0.2.126: the trees out of the forest on Magnetic: no bananas and bamboo in its swamps, its own open and beach trees
		var mg := {"wet": {"paperbark0": 0.6, "paperbark1": 0.55, "pandanus0": 0.3, "bottlebrush0": 0.2, "casuarina0": 0.2},
			"open": {"moretonash0": 0.4, "bloodwood0": 0.3, "redgum0": 0.2, "redgum1": 0.2, "ironbark0": 0.15, "casuarina0": 0.06},
			"beach": {"casuarina0": 0.5, "pandanus0": 0.45, "beachalmond0": 0.35, "cottonwood0": 0.3, "moretonash0": 0.25, "paperbark0": 0.12, "coconut0": 0.06},
			"town": {"mango0": 0.3, "poinciana0": 0.3, "frangipani0": 0.25, "coconut0": 0.2, "fig0": 0.1, "brushbox0": 0.15, "bottlebrush0": 0.12, "moretonash0": 0.1}}
		for g in mg:
			groups[g] = []
			for k in mg[g]:
				if meshes.get(k) != null: groups[g].append([k, mg[g][k]])
	_make_litter()
	_load_scans()
	layers = {
		"tree": {"cell": 256.0, "r": TREE_R, "cells": {}},
		# (0.2.100: bigger cells for the small layers, 96 / 24 / 12 m from 64 / 16 / 8: about half the draws, one per
		# kind per cell, for the same plants)
		"small": {"cell": 96.0, "r": UNDER_R, "cells": {}},
		"grass": {"cell": 24.0, "r": GRASS_R + 8.0, "cells": {}},
		"cane": {"cell": 32.0, "r": 210.0, "cells": {}},
	}
	_make_cane()
	if scan_meshes.size():
		layers["scan"] = {"cell": 12.0, "r": SCAN_R, "cells": {}}
		_make_cards()
	_apply_hand_over()

## Pull every clump out of the Poly Haven grass sets (they come as a scene of variants), bake each one's transform
## into its own mesh, and give it the wind / translucency shader with its own photo textures.
func _load_scans() -> void:
	# grass sets are a scene of separate clumps; the weeds are one plant made of pieces (merge them)
	# (0.2.99: the scanned weeds are gone: the dandelions were 23,000 triangles a plant, over the 4000 limit below, so
	# they were loaded every start and never placed; the weed plant goes with the other non-generated plants)
	var sets := {"grass_medium_01": [1.0, false]}
	for id in sets:
		var path := "res://assets/ph/grass/%s/%s.gltf" % [id, id]
		if not ResourceLoader.exists(path):
			continue
		var root: Node3D = load(path).instantiate()
		var mis := root.find_children("*", "MeshInstance3D", true, false)
		var groups: Array = [mis] if sets[id][1] else mis.map(func(m): return [m])
		for grp in groups:
			var faces := 0
			for m in grp: faces += (m as MeshInstance3D).mesh.get_faces().size() / 3
			if faces > (4000 if sets[id][1] else 1600) or faces < 100:
				continue          # too heavy to scatter by the thousand, or a stray scrap
			var surfs: Array = []
			var lo := Vector3(1e9, 1e9, 1e9)
			var hi := -lo
			for mi in grp:
				var m := mi as MeshInstance3D
				var xf := Transform3D()
				var p: Node = m
				while p != root and p != null:
					xf = (p as Node3D).transform * xf
					p = p.get_parent()
				var st := SurfaceTool.new()
				for si in m.mesh.get_surface_count():
					st.clear()
					st.create_from(m.mesh, si)
					var arr := st.commit_to_arrays()
					var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
					var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
					for i in v.size():
						v[i] = xf * v[i]
						lo = lo.min(v[i])
						hi = hi.max(v[i])
						if nrm.size(): nrm[i] = (xf.basis * nrm[i]).normalized()
					arr[Mesh.ARRAY_VERTEX] = v
					if nrm.size(): arr[Mesh.ARRAY_NORMAL] = nrm
					surfs.append([arr, m.get_active_material(si)])
			# sit it on the ground at its footprint centre
			var c := Vector3((lo.x + hi.x) * 0.5, lo.y, (lo.z + hi.z) * 0.5)
			var out := ArrayMesh.new()
			for sf in surfs:
				var arr: Array = sf[0]
				var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				for i in v.size(): v[i] -= c
				arr[Mesh.ARRAY_VERTEX] = v
				out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
				var src := sf[1] as BaseMaterial3D
				var sm := ShaderMaterial.new()
				sm.shader = load("res://shaders/grass_scan.gdshader")
				if src:
					sm.set_shader_parameter("albedo_tex", src.albedo_texture)
					sm.set_shader_parameter("normal_tex", src.normal_texture)
					sm.set_shader_parameter("rough_tex", src.roughness_texture)
				sm.set_shader_parameter("height", max(hi.y - lo.y, 0.05))
				out.surface_set_material(out.get_surface_count() - 1, sm)
			var nf := 0
			for sf in surfs: nf += (sf[0][Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if sf[0][Mesh.ARRAY_INDEX] != null else (sf[0][Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
			scan_meshes.append({"mesh": out, "w": float(sets[id][0]), "h": hi.y - lo.y, "weed": sets[id][1], "faces": nf})
			for si in out.get_surface_count(): near_mats.append(out.surface_get_material(si))
		root.free()

## 0.2.74: how much this is a river bank: 1 on the grassy band 5-15 m from the water, 0.5 on the bare mud right at the
## edge (weeds and the odd tussock), 0 elsewhere. Read off the ground textures river_fix laid down (river mud, 7).
func _riverside(x: float, z: float) -> float:
	if terrain == null or terrain.data == null: return 0.0
	var t: Vector3 = terrain.data.get_texture_id(Vector3(x, 0.0, z))
	if is_nan(t.x) or int(t.x) != 7: return 0.0
	return 1.0 if int(t.y) == 8 else 0.5

## 0.2.90: how well the ground cover hides someone here (0 open .. 1 in the cane or thick scrub): for the scavs' and
## bandits' eyes
func cover_at(x: float, z: float) -> float:
	var m := sample(x, z)
	var m2 := sample2(x, z)
	if m.b > 0.5: return 0.0                        # in town: nothing growing to hide in
	var cane := clampf((m2.g - 0.35) / 0.3, 0.0, 1.0)
	var scrub := clampf(m.r, 0.0, 1.0) * 0.75
	var long_grass := clampf(1.0 - m2.r, 0.0, 1.0) * 0.4 * (1.0 - m.g)
	return clampf(maxf(cane, maxf(scrub, long_grass)), 0.0, 1.0)

func sample(x: float, z: float) -> Color:
	if z < Z0 and mask_n != null:
		return _north(mask_n, x, z)
	var px := int((x - mx0) / MPX)
	var pz := int((z - mz0) / MPX)
	if island and (px < 0 or pz < 0 or px >= mask.get_width() or pz >= mask.get_height()): return Color(0, 0, 0, 0)
	return mask.get_pixel(clampi(px, 0, mask.get_width() - 1), clampi(pz, 0, mask.get_height() - 1))

func sample2(x: float, z: float) -> Color:
	if z < Z0 and mask2_n != null:
		return _north(mask2_n, x, z)
	var px := int((x - mx0) / MPX)
	var pz := int((z - mz0) / MPX)
	if island and (px < 0 or pz < 0 or px >= mask2.get_width() or pz >= mask2.get_height()): return Color(0, 0, 1, 0)
	return mask2.get_pixel(clampi(px, 0, mask2.get_width() - 1), clampi(pz, 0, mask2.get_height() - 1))

func _north(img: Image, x: float, z: float) -> Color:
	var px := int((x - XN) / MPX)
	var pz := int((z - ZN) / MPX)
	# 0.2.84: west of the strip (the Queensland ground north of the old map, tools/qld_main.py EXT): the old map's own
	# plants mirrored across its edge, the bush and the open country, without the towns, the cane or the rivers
	if px < 0 and x >= X0 and z >= ZN:
		var mz := clampi(int((Z0 + (Z0 - z) + 5.0 - Z0) / MPX), 0, mask.get_height() - 1)
		var mx := clampi(int((x - X0) / MPX), 0, mask.get_width() - 1)
		if img == mask_n:
			var m := mask.get_pixel(mx, mz)
			return Color(m.r, 0.0, 0.0, m.a * 0.5)
		var m2 := mask2.get_pixel(mx, mz)
		return Color(m2.r, 0.0, 0.0, m2.a)
	if px < 0 or px >= img.get_width() or pz < 0:
		return Color(0, 0, 0, 0) if img == mask_n else Color(0, 0, 1, 1)       # off the strip: nothing grows (water)
	return img.get_pixel(px, mini(pz, img.get_height() - 1))

## metres from the nearest road's outer edge (negative = on the road); 15 when there's no road about
## 0.2.120: is (x, z) under a bridge deck (within its half-width plus `margin`)? Bridges from bridges.json, on a
## 32 m grid
static var _br_grid := {}
static var _br_segs: Array = []
static var _br_loaded := false
static func under_bridge(x: float, z: float, margin: float) -> bool:
	if not _br_loaded:
		_br_loaded = true
		var path := WorldDef.file("res://assets/world/bridges.json")
		if FileAccess.file_exists(path):
			var d = JSON.parse_string(FileAccess.get_file_as_string(path))
			if typeof(d) == TYPE_DICTIONARY:
				for b in d.get("bridges", []):
					var pts: Array = b.get("pts", [])
					var hw := float(b.get("hw", 4.0))
					for i in pts.size() - 1:
						var a := Vector2(float(pts[i][0]), float(pts[i][2]))
						var c := Vector2(float(pts[i + 1][0]), float(pts[i + 1][2]))
						var si := _br_segs.size()
						_br_segs.append([a, c, hw])
						var lo := Vector2i(floori((minf(a.x, c.x) - hw - 8.0) / 32.0), floori((minf(a.y, c.y) - hw - 8.0) / 32.0))
						var hi := Vector2i(floori((maxf(a.x, c.x) + hw + 8.0) / 32.0), floori((maxf(a.y, c.y) + hw + 8.0) / 32.0))
						for gx in range(lo.x, hi.x + 1):
							for gz in range(lo.y, hi.y + 1):
								var k := Vector2i(gx, gz)
								if not _br_grid.has(k): _br_grid[k] = []
								(_br_grid[k] as Array).append(si)
	var cell: Array = _br_grid.get(Vector2i(floori(x / 32.0), floori(z / 32.0)), [])
	if cell.is_empty(): return false
	var p := Vector2(x, z)
	for si in cell:
		var sg: Array = _br_segs[si]
		if Geometry2D.get_closest_point_to_segment(p, sg[0], sg[1]).distance_to(p) <= float(sg[2]) + margin:
			return true
	return false

func road_clearance(x: float, z: float) -> float:
	if roadmask == null:
		return 15.0
	if not island and z < Z0 and x < XN:
		return 15.0          # 0.2.84: the Queensland ground west of the strip has no roads (the mask would repeat its edge)
	var fx := (x - mx0) / 5.0
	var fz := (z - mz0) / 5.0
	var ix := clampi(int(fx), 0, roadmask.get_width() - 2)
	var iz := clampi(int(fz), 0, roadmask.get_height() - 2)
	var tx := clampf(fx - ix, 0, 1)
	var tz := clampf(fz - iz, 0, 1)
	var a := lerpf(roadmask.get_pixel(ix, iz).r, roadmask.get_pixel(ix + 1, iz).r, tx)
	var b := lerpf(roadmask.get_pixel(ix, iz + 1).r, roadmask.get_pixel(ix + 1, iz + 1).r, tx)
	return lerpf(a, b, tz) * 25.5 - 10.0

# ---------------------------------------------------------------- 0.2.93: mangroves
## The mangrove map here: Color(in the mangroves 0/1, metres to open water, metres in from the landward edge, 0), or
## r = 0 off them. 10 m pixels from (-8960, -20480).
func mangrove_at(x: float, z: float) -> Color:
	if mangmask == null: return Color(0, 0, 0, 0)
	var px := int((x - mg0.x) / 10.0)
	var pz := int((z - mg0.y) / 10.0)
	if px < 0 or pz < 0 or px >= mangmask.get_width() or pz >= mangmask.get_height(): return Color(0, 0, 0, 0)
	var c := mangmask.get_pixel(px, pz)
	if c.r < 0.5: return Color(0, 0, 0, 0)
	return Color(1.0, c.g * 63.0, c.b * 63.0, 0.0)

## Which mangrove: red (stilt) mangroves out on the water's edge, grey everywhere through the forest, river mangroves
## along the landward edge and up the creeks, away from the open water
func _mangrove_kind(rng: RandomNumberGenerator, mg: Color) -> String:
	var dw := mg.g
	var de := mg.b
	var w_red := 0.55 if dw < 14.0 else (0.15 if dw < 30.0 else 0.02)
	var w_river := 0.12 + (0.55 if de < 14.0 else 0.0) + (0.25 if dw > 45.0 else 0.0)
	var w_grey := 1.0
	var r := rng.randf() * (w_red + w_river + w_grey)
	if r < w_red: return "redmangrove0"
	if r < w_red + w_river: return "rivermangrove0"
	return "greymangrove0"

## Ground a mangrove can stand on: the mud between the tides (a little under the sea sheet to a metre or two over it),
## not out in a channel
func _mangrove_ground(x: float, z: float) -> float:
	var h := _height(x, z)
	if is_nan(h) or h < -0.7 or h > 2.6: return NAN
	var w := WaterLevel.at(x, z)
	if w > h + 0.8: return NAN
	return h

# ---------------------------------------------------------------- 0.2.92: forest types, plantations, litter
var _ft_cache := {}
var _no_shear := OS.get_environment("VEG_NO_SHEAR") != ""          # (tests)
var _ft_noise: FastNoiseLite
## Which forest grows here: by height, whether it's a gully, the wet, a slow noise for patchiness; pine plantations
## are 600 m blocks (a few percent of them in forest country), each with its own row direction
func forest_type(x: float, z: float, m := Color(-1, 0, 0, 0)) -> String:
	var key := Vector2i(floori(x / 32.0), floori(z / 32.0))
	if _ft_cache.has(key): return _ft_cache[key]
	if m.r < 0.0: m = sample(x, z)
	if _ft_noise == null:
		_ft_noise = FastNoiseLite.new()
		_ft_noise.seed = 4242
		_ft_noise.frequency = 1.0 / 1400.0
	var h := _height(x, z)
	if is_nan(h): h = 20.0
	var t := ""
	if island:
		# 0.2.102: the island says which forest it is (lowland and upland rainforest, littoral behind the beaches,
		# paperbark swamp, open woodland on the lee ridges)
		var code := roundi(sample2(x, z).a * 255.0 / 20.0)
		t = FT_MAG.get(code, "m_lowwood") if magnetic else FT_CODE.get(code, "lowland")
		if _ft_cache.size() > 60000: _ft_cache.clear()
		_ft_cache[key] = t
		return t
	if _plant_block(x, z, h) != Vector3.ZERO: t = "pine"
	elif m.a > 0.35 and h < 12.0: t = "swamp"
	else:
		var around := 0.0
		for o in [Vector2(90, 0), Vector2(-90, 0), Vector2(0, 90), Vector2(0, -90)]:
			var hh := _height(x + o.x, z + o.y)
			around += (h if is_nan(hh) else hh) * 0.25
		var gully := h - around < -7.0
		var n := _ft_noise.get_noise_2d(x, z)
		if h > 260.0 or (gully and h > 30.0) or n > 0.42: t = "rain"
		elif h > 90.0 or n > 0.12: t = "wetscl"
		else: t = "dryscl"
	if _ft_cache.size() > 60000: _ft_cache.clear()
	_ft_cache[key] = t
	return t

## A plantation block here? (angle of the rows, 1, spacing) or ZERO
func _plant_block(x: float, z: float, h: float) -> Vector3:
	if h < 25.0 or h > 480.0: return Vector3.ZERO
	var b := Vector2i(floori(x / 600.0), floori(z / 600.0))
	var hv := hash(Vector3i(b.x, b.y, 77))
	if hv % 100 >= 6: return Vector3.ZERO
	# inset from the block's edges a little (firebreaks), a road-edge strip left
	var lx := x - b.x * 600.0
	var lz := z - b.y * 600.0
	var inset := 40.0 + float(hv % 37)
	if lx < inset or lz < inset or lx > 600.0 - inset or lz > 600.0 - inset: return Vector3.ZERO
	return Vector3(float(hv % 628) * 0.01, 1.0, 3.6 + float((hv / 7) % 9) * 0.1)

## The rows of a plantation inside one sample cell: even-aged pines on a grid at the block's angle
func _plantation(per: Dictionary, cx: float, cz: float, step: float, rng: RandomNumberGenerator) -> void:
	var pb := _plant_block(cx + step * 0.5, cz + step * 0.5, _height(cx + step * 0.5, cz + step * 0.5))
	if pb == Vector3.ZERO: return
	var ang := pb.x
	var sp := pb.z
	var ux := Vector2(cos(ang), sin(ang)); var vx := Vector2(-sin(ang), cos(ang))
	var blk := hash(Vector2i(floori(cx / 600.0), floori(cz / 600.0)))
	var kind := "hooppine0" if blk % 2 == 0 or meshes.get("slashpine0") == null else "slashpine0"
	var age := 0.7 + float(blk % 50) * 0.01            # every block planted the same year
	# lattice points whose world position falls in this cell
	var c := [Vector2(cx, cz), Vector2(cx + step, cz), Vector2(cx, cz + step), Vector2(cx + step, cz + step)]
	var u0 := INF; var u1 := -INF; var v0 := INF; var v1 := -INF
	for q: Vector2 in c:
		u0 = minf(u0, q.dot(ux)); u1 = maxf(u1, q.dot(ux)); v0 = minf(v0, q.dot(vx)); v1 = maxf(v1, q.dot(vx))
	for iu in range(ceili(u0 / sp), floori(u1 / sp) + 1):
		for iv in range(ceili(v0 / (sp * 1.25)), floori(v1 / (sp * 1.25)) + 1):
			var p := ux * iu * sp + vx * iv * sp * 1.25
			if p.x < cx or p.x >= cx + step or p.y < cz or p.y >= cz + step: continue
			if rng.randf() < 0.06: continue                  # the odd gap where one died
			if road_clearance(p.x, p.y) < 5.0 or Buildings.blocked(p.x, p.y, 3.0): continue
			if felled.has(Vector3i(roundi(p.x * 2.0), 0, roundi(p.y * 2.0))): continue
			var h := _height(p.x, p.y)
			if is_nan(h) or h < 0.4: continue
			if not per.has(kind): per[kind] = []
			per[kind].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * age * rng.randf_range(0.93, 1.07)), Vector3(p.x, h - 0.05, p.y)))

func _normal(x: float, z: float) -> Vector3:
	var hx := _height(x + 1.0, z) - _height(x - 1.0, z)
	var hz := _height(x, z + 1.0) - _height(x, z - 1.0)
	if is_nan(hx) or is_nan(hz): return Vector3.UP
	return Vector3(-hx * 0.5, 1.0, -hz * 0.5).normalized()

var litter_meshes := {}
var litter_mats: Array = []
## Flat cards of leaf litter, bark and twigs, or pine needles (tools/make_litter.py)
func _make_litter() -> void:
	for k in ["rain", "dry", "pine"]:
		var p := "res://assets/veg/litter/litter_%s.png" % k
		if not ResourceLoader.exists(p): continue
		var pm := PlaneMesh.new()
		pm.size = Vector2(0.95, 0.95)      # 0.2.90: was 1.7 m (big flat cards stood off any bend in the ground)
		# 0.2.129: cut 3 x 3 and laid corner by corner on the half-metre ground (shaders/litter.gdshader)
		pm.subdivide_width = 2
		pm.subdivide_depth = 2
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/litter.gdshader")
		mat.set_shader_parameter("albedo_tex", load(p))
		mat.set_shader_parameter("fade_to", GRASS_R)
		litter_mats.append(mat)
		pm.material = mat
		litter_meshes[k] = pm

func _pick(rng: RandomNumberGenerator, g: String) -> String:
	var L: Array = groups.get(g, [])
	if L.is_empty():
		return ""
	var tot := 0.0
	for e in L: tot += e[1]
	var r := rng.randf() * tot
	for e in L:
		r -= e[1]
		if r <= 0: return e[0]
	return L[0][0]

## 0.2.116: cells are built a slice at a time: each frame the plants get PLANT_US microseconds between them and a
## cell that runs over carries on next frame (a 256 m cell of trees was 40 ms in one go here, a grass cell more; on a
## laptop driving at 100 km/h that was frames of 50-80 ms). `budget` is how many cells a layer may have on the go.
const PLANT_US := 1600          # (0.2.117: the floor; it's a tenth of the last frame, up to 4 ms)
var _sf := -1
var _su := 0
var _gen := 0                   # bumped when every cell's thrown away (density change): builds from before are dropped
var _pending := {}              # layer -> {key: true} being built
var _scan_full := true

var _cam_t := 0
var _cam_p := Vector3(1e9, 0, 1e9)
var _cam_v := 0.0
var _rush_until := 0
var _rush := false              # the trees or scrub you're standing in aren't there (loading in, a teleport): go faster

func _left_us() -> int:
	var f := Engine.get_process_frames()
	if f != _sf:
		_sf = f
		_su = 0
	# 0.2.117: a tenth of the frame, whatever the computer (1.6 ms was 7 ms and more on a laptop, on top of a 40 ms
	# frame); a hurry only when there's nothing round you at all (loading in, a teleport)
	var b := clampi(int(get_process_delta_time() * 100000.0), PLANT_US, 4000)
	return (12000 if _rush else b) - _su

func _use(us: int) -> void:
	_left_us()
	_su += us

## Out of this frame's time? Then wait for the next one with time left. (call: if _over(t): t = await _slice(layer, t))
func _over(t_run: int) -> bool:
	return Time.get_ticks_usec() - t_run > _left_us()

func _slice(layer: String, t_run: int) -> int:
	_use(Time.get_ticks_usec() - t_run)
	Prof.add("plants " + layer, t_run)
	await get_tree().process_frame
	while _left_us() <= 0:
		await get_tree().process_frame
	return Time.get_ticks_usec()

func _cell_wanted(L: Dictionary, key: Vector2i) -> bool:
	var cs: float = L.cell
	var ox: float = key.x * cs + cs * 0.5
	var oz: float = key.y * cs + cs * 0.5
	return Vector2(ox - cam_last.x, oz - cam_last.z).length() - cs * 0.71 <= float(L.r) + cs

func _build_async(name: String, key: Vector2i, cs: float) -> void:
	var gen := _gen
	var node: Node3D = await _build(name, key, cs)
	if _pending.has(name): (_pending[name] as Dictionary).erase(key)
	var L: Dictionary = layers.get(name, {})
	if gen != _gen or L.is_empty() or L.cells.has(key) or not _cell_wanted(L, key):
		if node: node.queue_free()
		return
	L.cells[key] = node

func update(cam_pos: Vector3, budget := 3) -> void:
	cam_last = cam_pos
	# 0.2.117: fast is by how fast the camera's going (driving, or flying the Forge), not just a car's speed
	var now := Time.get_ticks_msec()
	var dt := maxf((now - _cam_t) / 1000.0, 0.001)
	var jump := cam_pos.distance_to(_cam_p)
	if _cam_t > 0 and jump < 150.0: _cam_v = lerpf(_cam_v, jump / dt, clampf(dt * 3.0, 0.0, 1.0))
	if jump >= 150.0: _rush_until = now + 4000          # a teleport (or the first look round)
	_cam_t = now
	_cam_p = cam_pos
	var fast := budget <= 1 or _cam_v > 10.0
	if fast: budget = 1
	var scan_missing := false
	var rush := false
	for name in layers:
		if name == "grass" and not cards_ready: continue
		var L: Dictionary = layers[name]
		var cs: float = L.cell
		var r: float = L.r
		var cx := floori(cam_pos.x / cs)
		var cz := floori(cam_pos.z / cs)
		var n := ceili(r / cs) + 1
		if not _pending.has(name): _pending[name] = {}
		var pend: Dictionary = _pending[name]
		var want := []
		for i in range(-n, n + 1):
			for j in range(-n, n + 1):
				var ox := (cx + i) * cs + cs * 0.5
				var oz := (cz + j) * cs + cs * 0.5
				var d := Vector2(ox - cam_pos.x, oz - cam_pos.z).length() - cs * 0.71
				if d < r:
					var key := Vector2i(cx + i, cz + j)
					if not L.cells.has(key) and not pend.has(key):
						want.append([d, key])
					if d < 0.0 and (name == "tree" or name == "small") and not L.cells.has(key): rush = true
		# 0.2.116: driving fast, the real grass clumps round you (out to SCAN_R) aren't built: the cards come right in
		# instead (a new 12 m cell of clumps every few frames at 100 km/h was half the plants' time)
		if name == "scan":
			scan_missing = not want.is_empty() or not pend.is_empty()
			if fast: want.clear()
		want.sort_custom(func(a, b): return a[0] < b[0])
		for w in want:
			if pend.size() >= budget: break
			pend[w[1]] = true
			_build_async(name, w[1], cs)
		if name == "tree":
			var _rt := Prof.t()
			_rebucket_some(L, cam_pos)
			Prof.add("plants bands", _rt)
		for key in L.cells.keys():
			var ox: float = key.x * cs + cs * 0.5
			var oz: float = key.y * cs + cs * 0.5
			if Vector2(ox - cam_pos.x, oz - cam_pos.z).length() - cs * 0.71 > r + cs:
				var node: Node3D = L.cells[key]
				if node: node.queue_free()
				L.cells.erase(key)
	_rush = rush and not fast and now < _rush_until
	# the cards hide inside SCAN_R only once the clumps there are all up
	var full := layers.has("scan") and not scan_missing and not fast
	if full != _scan_full:
		_scan_full = full
		if card_mat and OS.get_environment("GRASS_NOHIDE") == "":
			card_mat.set_shader_parameter("near_hide", _card_near(full))

## (0.2.129: on the 5 m ground always: the shaders lift them onto the half-metre ground where the terrain draws it,
## shaders/fine_lift.gdshaderinc. Put on the half-metre ground they floated once you'd walked away and the terrain
## went back to drawing the 5 m ground there: bug_20261207_085116)
func _height(x: float, z: float) -> float:
	var h := terrain.data.get_height(Vector3(x, 0, z))
	return h

## 0.2.96: the ground as Terrain3D draws it: its squares (vertex_spacing across) are two flat triangles each, and
## which diagonal depends on its mesh; the lower of the two (get_height is the smooth surface through the corners)
func _tri_low(x: float, z: float) -> float:
	var vs: float = terrain.vertex_spacing
	var i := floorf(x / vs)
	var j := floorf(z / vs)
	var fx := x / vs - i
	var fz := z / vs - j
	var h00 := terrain.data.get_height(Vector3(i * vs, 0, j * vs))
	var h10 := terrain.data.get_height(Vector3((i + 1.0) * vs, 0, j * vs))
	var h01 := terrain.data.get_height(Vector3(i * vs, 0, (j + 1.0) * vs))
	var h11 := terrain.data.get_height(Vector3((i + 1.0) * vs, 0, (j + 1.0) * vs))
	if is_nan(h00) or is_nan(h10) or is_nan(h01) or is_nan(h11): return 1e9
	# split 00-11
	var a := (h00 + (h10 - h00) * fx + (h11 - h10) * fz) if fx >= fz else (h00 + (h11 - h01) * fx + (h01 - h00) * fz)
	# split 10-01
	var b := (h00 + (h10 - h00) * fx + (h01 - h00) * fz) if fx + fz <= 1.0 else (h11 + (h01 - h11) * (1.0 - fx) + (h10 - h11) * (1.0 - fz))
	return minf(a, b)

func _build(layer: String, key: Vector2i, cs: float) -> Node3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(key.x, key.y, layer.hash()))
	var x0 := key.x * cs
	var z0 := key.y * cs
	var per := {}     # key -> Array[Transform3D]
	var step: float = {"tree": 8.0, "small": 2.6, "grass": 0.42, "scan": 0.34, "cane": 1.55}[layer]
	var nn := int(cs / step)
	var t_run := Time.get_ticks_usec()
	for i in nn:
		if _over(t_run): t_run = await _slice(layer, t_run)
		for j in nn:
			var x: float = x0 + (i + rng.randf()) * step
			var z: float = z0 + (j + rng.randf()) * step
			var m := sample(x, z)          # r canopy, g sand, b town, a wet
			var m2 := sample2(x, z)        # r short grass, g cane, b water
			# 0.2.93: in the mangroves: their own trees, seedlings under them, no grass or cane
			var mg := mangrove_at(x, z) if layer != "cane" else Color(0, 0, 0, 0)
			if mg.r > 0.5:
				if layer == "grass" or layer == "scan": continue
				if layer == "small" and rng.randf() > 0.16: continue
				var mh := _mangrove_ground(x, z)
				if is_nan(mh): continue
				if Buildings.blocked(x, z, 3.0) or road_clearance(x, z) < 3.5: continue
				if layer == "tree" and felled.has(Vector3i(roundi(x * 2.0), 0, roundi(z * 2.0))): continue
				var mk := _mangrove_kind(rng, mg)
				var msc := rng.randf_range(0.75, 1.25)
				if layer == "small":
					if rng.randf() < 0.75 and meshes.get("pneu0") != null:
						mk = "pneu0"                                 # a patch of the grey mangroves' pencil roots
						msc = rng.randf_range(0.8, 1.25)
					else:
						mk = "rivermangrove0" if rng.randf() < 0.6 else "greymangrove0"
						msc = rng.randf_range(0.22, 0.45)            # young ones coming up through the pencil roots
				elif rng.randf() > 0.5: continue
				if not per.has(mk): per[mk] = []
				per[mk].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * msc), Vector3(x, mh - 0.04, z)))
				if layer == "tree" and rng.randf() < 0.12:
					# a closed canopy: another in this spot's cell
					var x2 := x0 + (i + rng.randf()) * step
					var z2 := z0 + (j + rng.randf()) * step
					var mg2 := mangrove_at(x2, z2)
					var h2 := _mangrove_ground(x2, z2) if mg2.r > 0.5 else NAN
					if not is_nan(h2) and not Buildings.blocked(x2, z2, 3.0):
						var k2 := _mangrove_kind(rng, mg2)
						if not per.has(k2): per[k2] = []
						per[k2].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.2)), Vector3(x2, h2 - 0.04, z2)))
				continue
			if m2.b > 0.45 or m.b > 0.55:
				continue
			var kind := ""
			var sc := 1.0
			match layer:
				"cane":
					# the cane paddocks: stools in rows a pace and a half apart, standing three metres
					if m2.g < 0.4: continue
					x = x0 + (i + 0.5) * step + rng.randf_range(-0.12, 0.12)
					# 0.2.74: never on the beach (the mask's 10 m pixels ran the paddocks over the dunes)
					if terrain and terrain.data:
						var tid: Vector3 = terrain.data.get_texture_id(Vector3(x, 0.0, z))
						if not is_nan(tid.x) and int(tid.x) in [4, 9]: continue
					kind = "_cane"
					sc = rng.randf_range(0.82, 1.2)
				"tree":
					var p := m.r * 0.95 + m.g * 0.26 + m.b * 0.14 + m.a * 0.42 + 0.05
					if m2.g > 0.4: p *= 0.05      # cane paddocks stay open
					if island: p *= 0.8           # 0.2.102: (the palms come in clumps and the vines with their trees: as many again)
					if rng.randf() > p: continue
					var gw := {"forest": m.r, "beach": m.g * 1.5, "town": m.b * 0.8, "wet": m.a * 0.7, "open": 0.12 * (1.0 - m.r)}
					var tot := 0.0
					for g in gw: tot += gw[g]
					var r := rng.randf() * tot
					var grp := "open"
					for g in gw:
						r -= gw[g]
						if r <= 0: grp = g; break
					var ft := ""
					if grp == "forest":
						ft = forest_type(x, z, m)
						grp = ft
						if ft == "pine":
							_plantation(per, x0 + i * step, z0 + j * step, step, rng)
							continue
						if ft in ["rain", "lowland", "upland", "m_vine", "m_brushbox", "m_hooppine"] and rng.randf() < (0.35 if ft == "rain" else 0.22):
							# the rainforest closes over: more trees (a second one in this spot's cell)
							var x2 := x0 + (i + rng.randf()) * step
							var z2 := z0 + (j + rng.randf()) * step
							var h2 := _height(x2, z2)
							if not is_nan(h2) and h2 > 0.4 and road_clearance(x2, z2) > 4.0 and not Buildings.blocked(x2, z2, 3.0):
								var k2 := _pick(rng, ft)
								if k2 != "":
									if not per.has(k2): per[k2] = []
									per[k2].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.35)), Vector3(x2, h2 - 0.05, z2)))
					kind = _pick(rng, grp)
					sc = rng.randf_range(0.65, 1.4)
					if ft in ["rain", "wetscl", "lowland", "upland", "m_vine", "m_hooppine"]: sc = rng.randf_range(0.85, 1.5)          # tall closed forest
					elif ft in ["m_lowwood", "m_brushbox"]: sc = rng.randf_range(0.5, 1.0)        # (low woodland, low closed forest)
					if rng.randf() < 0.06 and grp in ["forest", "open", "rain", "wetscl", "dryscl"]: sc = rng.randf_range(1.6, 2.1)      # the odd giant standing over the rest
				"small":
					var pu := m.r * 0.7
					var pe := (1.0 - m.r) * 0.11 * (1.0 - m.b * 0.6) + m.a * 0.28
					var rr := rng.randf()
					rr /= max(density, 0.1)
					var pd := clampf((m.g - 0.3) * 0.6, 0.0, 0.35)          # 0.2.87: the dunes: spinifex
					if m.r > 0.35 and forest_type(x, z, m) in ["rain", "lowland", "upland", "m_vine", "m_brushbox"]: pu = minf(pu * 1.5, 0.95)      # a thick understorey
					if magnetic and m.r <= 0.35:
						# 0.2.126: Magnetic's open ground still has its community's tussocks, grass trees and shrubs
						var ftu := forest_type(x, z, m)
						# (0.2.146: and the grass setting's density counts here too: at 0.4 the blades thinned out and these
						# didn't)
						if ftu != "m_mangrove" and rng.randf() < 0.5 * minf(density, 1.0):
							kind = _pick(rng, "under_" + ftu)
							# 0.2.146 (the user: a dark green taller grass hides the blade grass): with the blades on, the
							# tall grass plants (speargrass, kangaroo grass, blady grass, tussocks) are one in six of what
							# they were, and no more than waist high; the grass trees, cycads and shrubs stay
							if kind in TALL_GRASS and blades_on():
								if rng.randf() > 0.17: continue
								sc = rng.randf_range(0.5, 0.95)
							elif kind != "":
								sc = rng.randf_range(0.6, 1.5)
							if kind != "":
								pd = -1.0
					if pd < -0.5: pass                     # (picked above)
					elif rr < pd: kind = _pick(rng, "dune")
					elif rr < pd + pu: kind = _pick(rng, "under_" + forest_type(x, z, m) if m.r > 0.35 else "under")
					elif rr < pd + pu + pe: kind = _pick(rng, "edge")
					else: continue
					if pd >= -0.5: sc = rng.randf_range(0.6, 1.7)
				"grass":
					# 0.2.92: the forest floor: litter under the trees (its forest's kind), little grass under a closed one
					if m.r > 0.3 and m.b < 0.4:
						var ftg := forest_type(x, z, m)
						if rng.randf() < m.r * (0.55 if ftg in ["rain", "pine", "lowland", "upland"] else 0.35):
							kind = "_litter_" + {"rain": "rain", "wetscl": "rain", "swamp": "rain", "pine": "pine", "lowland": "rain", "upland": "rain", "littoral": "rain",
								"m_vine": "rain", "m_brushbox": "rain", "m_hooppine": "pine", "m_teatree": "rain"}.get(ftg, "dry")
							sc = rng.randf_range(0.8, 1.3)
						elif ftg in ["rain", "pine", "lowland", "upland"] and rng.randf() < 0.85:
							continue
					# cards: pictures of the grass_medium_01 clumps, dense and cheap
					var pg := (1.0 - m.r * 0.6) * (1.0 - m.g) * (1.0 - m.b) * 0.9
					var gm := Vector2.ONE
					if magnetic:
						gm = GRASS_MAG.get(forest_type(x, z, m), Vector2.ONE) as Vector2
						pg = clampf(pg * gm.x, 0.0, 0.97)
					# 0.2.74: by the water (the river banks' mud, tools/river_fix.py) it grows thick and rank
					var rs := _riverside(x, z)
					if rs > 0.0: pg = maxf(pg, 0.55 + 0.45 * rs)
					if kind == "" and rng.randf() > pg * density: continue
					if kind == "": kind = "_card"
					if kind == "_card": sc = rng.randf_range(0.7, 1.25) * (1.0 + m2.g * 0.7 + (1.0 - m2.r) * 0.35) * (1.0 + 0.8 * rs) * gm.y
				"scan":
					if blades_on(): continue
					var pg := (1.0 - m.r * 0.5) * (1.0 - m.g) * (1.0 - m.b * 0.8) * 0.9
					var gms: Vector2 = GRASS_MAG.get(forest_type(x, z, m), Vector2.ONE) if magnetic else Vector2.ONE
					pg = clampf(pg * gms.x, 0.0, 0.97)
					var rs2 := _riverside(x, z)
					if rs2 > 0.0: pg = maxf(pg, 0.6 + 0.4 * rs2)
					if rng.randf() > pg * density: continue
					var tot := 0.0
					for e in scan_meshes: tot += e.w
					var r := rng.randf() * tot
					var pick := 0
					for si in scan_meshes.size():
						r -= scan_meshes[si].w
						if r <= 0.0:
							pick = si
							break
					kind = "_scan%d" % pick
					# scale each clump to a real height: 25-70 cm, longer in the rank paddocks
					if rs2 > 0.3 and rng.randf() < 0.45:
						# riverside weeds: the weed plants, more of them and bigger
						for si in scan_meshes.size():
							if scan_meshes[si].weed and rng.randf() < 0.6:
								pick = si
								kind = "_scan%d" % pick
								break
					if scan_meshes[pick].weed:
						sc = rng.randf_range(0.8, 1.3) * (1.0 + 0.5 * rs2)
					else:
						var want := rng.randf_range(0.25, 0.5) * (1.0 + m2.g * 0.8 + (1.0 - m2.r) * 0.4) * (1.0 + 0.9 * rs2) * gms.y
						sc = want / max(float(scan_meshes[pick].h), 0.05)
			if kind == "":
				continue
			# 0.2.120: nothing tall under a bridge (the plants' road map leaves the bridges out: trees grew up through
			# the decks)
			if layer != "grass" and layer != "scan" and under_bridge(x, z, 4.0 if layer == "tree" else 2.0):
				continue
			var clear := road_clearance(x, z)
			if clear < 8.0 and Roads.inst:
				clear = Roads.inst.edge_dist(x, z)        # near a road: the exact distance from its seal
			# 0.2.61: cane stands back off the road (headland and a drain): it was a wall right at the edge of the seal
			if clear < {"tree": 3.5, "small": 1.2, "grass": 0.2, "scan": 0.3, "cane": 6.5}[layer]:
				continue
			if Buildings.blocked(x, z, {"tree": 3.0, "small": 0.8, "grass": 0.0, "scan": 0.0, "cane": 1.5}[layer]):
				continue
			# 0.2.141 (the user: head-high grass and scrub round the houses where you'd expect lawns): the yards are
			# mown (the blade carpet is the lawn there): no tall clumps or cards, only the odd garden shrub; the bush
			# comes back past the yard's edge, raggedly
			if layer == "grass" or layer == "scan" or layer == "small":
				var yd := Buildings.yard(x, z)
				if yd > 0.0:
					if layer == "small":
						if rng.randf() < yd * (0.6 if kind in ["lomandra0", "brushshrub0", "bottlebrush0"] else 0.97): continue
						if kind == "brushshrub0": sc = minf(sc, 0.8)
					elif not kind.begins_with("_litter") and rng.randf() < yd * 0.97: continue
					elif kind == "_card": sc *= lerpf(1.0, 0.45, yd)
			if GroundKey.hard(x, z):          # paved or gravelled in the ground key: nothing grows there
				continue
			if Streets.hard(x, z):            # footpaths, kerbs, car parks, driveways
				continue
			var h := _height(x, z)
			if is_nan(h):
				continue
			# 0.2.83: nothing grows at sea level (the border strip's plant map still had the old shoreline, 100-300 m out
			# in the surf where the satellite heights stood up out of the sea)
			if h < 0.4:
				continue
			var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc)
			if layer == "grass" or layer == "scan":
				basis = basis.rotated(Vector3(rng.randf() - 0.5, 0, rng.randf() - 0.5).normalized(), rng.randf() * 0.15)
			if not per.has(kind): per[kind] = []
			var sink := 0.05
			# 0.2.93: everything that sits on the ground follows its slope: the grass cards and clumps, the scrub and the
			# forest floor's litter are sheared so their foot lies on the plane through the ground round them (they
			# stood level, so on a slope the downhill side hung out over the ground). A shear, not a tilt: stems and
			# trunks stay upright, only the base follows the ground. The plane's from the ground at the corners of each
			# one's own footprint.
			if layer != "tree" and layer != "cane" and not _no_shear:
				var fr: float = float({"grass": 0.32, "scan": 0.3, "small": 0.55}.get(layer, 0.3)) * sc
				if kind.begins_with("_litter_"): fr = 0.5 * 0.95 * sc
				var hx0: float = _height(x - fr, z)
				var hx1: float = _height(x + fr, z)
				var hz0: float = _height(x, z - fr)
				var hz1: float = _height(x, z + fr)
				if is_nan(hx0) or is_nan(hx1) or is_nan(hz0) or is_nan(hz1): continue
				var gx: float = (hx1 - hx0) / (2.0 * fr)
				var gz: float = (hz1 - hz0) / (2.0 * fr)
				var gl := Vector2(gx, gz).length()
				if kind.begins_with("_litter_") and gl > 0.75: continue          # too steep for leaves to lie (37 deg)
				if gl > 1.2:                    # (cliffs: as far as 50 deg)
					gx *= 1.2 / gl
					gz *= 1.2 / gl
				basis = Basis(Vector3(1.0, gx, 0.0), Vector3(0.0, 1.0, 0.0), Vector3(0.0, gz, 1.0)) * basis
				# bent ground (a ridge or a gully under it): the plane through the corners misses the middle; sit it by
				# whichever's lower
				var mid := (hx0 + hx1 + hz0 + hz1) * 0.25
				# 0.2.96: and the terrain's drawn in flat triangles 5 m across, which on a bending hillside lie as much as
				# half a metre under the smooth surface the heights are read off (bug 215302: leaves and grass floating):
				# sit it by the lower of the two ways the square it's in can be split
				var low := minf(0.0, minf(mid - h, _tri_low(x, z) - h))
				match layer:
					"grass": sink = (0.015 if kind.begins_with("_litter_") else 0.06 + 0.02 * sc + 0.25 * sc * gl) - low
					"scan": sink = 0.05 + 0.02 * sc + 0.25 * sc * gl - low
					"small": sink = 0.08 + 0.3 * sc * gl - low
				if kind.begins_with("_litter_") and absf(h - mid) > 0.08 * sc: basis = basis.scaled(Vector3(0.6, 1.0, 0.6))
			if layer == "tree" and felled.has(Vector3i(roundi(x * 2.0), 0, roundi(z * 2.0))): continue
			# 0.2.130: trees and canes sunk by the slope too (their trunks' downhill side hung off it: "they need to go
			# further down into the ground if they're on a slope"), by the steepness over their trunk's reach
			if layer == "tree" or layer == "cane":
				var tr: float = 1.2 * sc
				var ax0: float = _height(x - tr, z); var ax1: float = _height(x + tr, z)
				var az0: float = _height(x, z - tr); var az1: float = _height(x, z + tr)
				if not (is_nan(ax0) or is_nan(ax1) or is_nan(az0) or is_nan(az1)):
					var tg := minf(Vector2(ax1 - ax0, az1 - az0).length() / (2.0 * tr), 1.5)
					sink = 0.08 + 0.55 * sc * tg + maxf(0.0, h - minf(minf(ax0, ax1), minf(az0, az1))) * 0.35
			per[kind].append(Transform3D(basis, Vector3(x, h - sink, z)))
			# 0.2.102: vines in the island's rainforest: lianas hanging out of the crowns, climbers wound up the trunks
			if island and layer == "tree" and VINE_HOST.has(kind) and forest_type(x, z, m) in ["lowland", "upland", "rain"]:
				var vh: Array = VINE_HOST[kind]
				if rng.randf() < 0.11 and meshes.get("liana0") != null:
					if not per.has("liana0"): per["liana0"] = []
					per["liana0"].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc * float(vh[1]) / 17.0 * rng.randf_range(0.8, 1.02)), Vector3(x, h - 0.1, z)))
				if float(vh[0]) > 0.0 and rng.randf() < 0.2 and meshes.get("climber0") != null:
					if not per.has("climber0"): per["climber0"] = []
					var cxz := sc * float(vh[0]) / 0.5
					var cy := sc * minf(float(vh[1]) * 0.55, 14.0) / 12.0
					per["climber0"].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(cxz, cy, cxz)), Vector3(x, h - 0.05, z)))
			# bananas, bamboo and palms come in clumps; ferns in drifts
			var extra := 0
			if layer == "tree" and kind in ["banana", "bamboo", "banana0", "bamboo0", "bangalow0", "cabbagepalm0", "coconut0", "treefern0", "pandanus0", "fanpalm0"]: extra = rng.randi_range(0, 2) if island else rng.randi_range(1, 3)
			elif layer == "small" and kind in ["groundfern0", "elephantear0", "ginger0"]: extra = rng.randi_range(0, 2)
			for _c in extra:
				var ca := rng.randf() * TAU
				var cr := rng.randf_range(1.6, 4.2) if layer == "tree" else rng.randf_range(0.5, 1.4)
				var cx := x + cos(ca) * cr
				var cz := z + sin(ca) * cr
				if road_clearance(cx, cz) < (4.5 if layer == "tree" else 1.5) or Buildings.blocked(cx, cz, 3.0 if layer == "tree" else 0.8): continue
				if layer == "tree" and felled.has(Vector3i(roundi(cx * 2.0), 0, roundi(cz * 2.0))): continue
				var ch := _height(cx, cz)
				if is_nan(ch) or ch < 0.4: continue
				per[kind].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * sc * rng.randf_range(0.7, 1.15)), Vector3(cx, ch - 0.05, cz)))
	if _over(t_run): t_run = await _slice(layer, t_run)
	var node := Node3D.new()
	if layer == "tree":
		_use(Time.get_ticks_usec() - t_run)
		Prof.add("plants tree", t_run)
		await _tree_bands(node, per)
		t_run = Time.get_ticks_usec()
	for kind in per:
		if layer == "tree": continue          # (0.2.98: _tree_bands made them)
		if _over(t_run): t_run = await _slice(layer, t_run)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		if kind.begins_with("_scan"):
			mm.mesh = scan_meshes[int(kind.substr(5))].mesh
		else:
			if kind.begins_with("_litter_"): mm.mesh = litter_meshes[kind.substr(8)]
			else: mm.mesh = card_mesh if kind == "_card" else (cane_mesh if kind == "_cane" else meshes[kind])
		var xs: Array = per[kind]
		mm.instance_count = xs.size()
		for k in xs.size():
			if k % 512 == 511 and _over(t_run): t_run = await _slice(layer, t_run)
			mm.set_instance_transform(k, xs[k])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.visibility_range_end = layers[layer].r + 40.0
		mmi.visibility_range_end_margin = 30.0
		mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if layer == "cane": mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# 0.2.96: on the lowest shadows the scrub and ferns don't cast (the trees still do): their shadow draws for
		# both cascades were most of the plants' on a slow card
		if layer == "small" and low_shadows: mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if kind == "pneu0":
			# the pencil roots only close up
			mmi.visibility_range_end = 70.0
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if layer == "grass" or layer == "scan":
			# no cell-by-cell cut-off (that made rings): the shaders thin the grass out clump by clump
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mmi.visibility_range_end = 0.0
		node.add_child(mmi)
		if layer == "tree": node.set_meta("mm_" + kind, mmi)
	# trunks you can't drive through: simple cylinders for the trees near the ground the player is on
	if layer == "tree":
		var body := StaticBody3D.new()
		body.set_meta("trees", true)
		for kind in per:
			if kind == "liana0" or kind == "climber0": continue          # (vines: no trunk of their own)
			for ki in (per[kind] as Array).size():
				if ki % 64 == 63 and _over(t_run): t_run = await _slice(layer, t_run)
				var xf: Transform3D = per[kind][ki]
				var cs2 := CollisionShape3D.new()
				cs2.set_meta("tree", [kind, ki, xf])
				var cyl := CylinderShape3D.new()
				cyl.radius = 0.3 * xf.basis.get_scale().x
				cyl.height = 4.0
				cs2.shape = cyl
				cs2.position = xf.origin + Vector3(0, 2, 0)
				body.add_child(cs2)
		node.add_child(body)
	add_child(node)
	_use(Time.get_ticks_usec() - t_run)
	Prof.add("plants " + layer, t_run)
	return node

## 0.2.93: trees standing near p (for the birds to perch in): [[top of the crown, height, kind], ...], up to `most`
func trees_near(p: Vector3, r: float, most := 12) -> Array:
	var out: Array = []
	if not layers.has("tree"): return out
	var L: Dictionary = layers["tree"]
	var cs: float = L.cell
	var n := ceili(r / cs)
	var cx := floori(p.x / cs)
	var cz := floori(p.z / cs)
	for i in range(-n, n + 1):
		for j in range(-n, n + 1):
			var node: Node3D = L.cells.get(Vector2i(cx + i, cz + j))
			if node == null: continue
			for c in node.get_children():
				if not (c is StaticBody3D and c.has_meta("trees")): continue
				for cs2 in c.get_children():
					var t: Array = cs2.get_meta("tree")
					var xf: Transform3D = t[2]
					if Vector2(xf.origin.x - p.x, xf.origin.z - p.z).length() > r: continue
					var m: Mesh = meshes.get(t[0])
					var h := 8.0
					if m: h = m.get_aabb().end.y * xf.basis.get_scale().y
					out.append([xf.origin + Vector3(0, h, 0), h, t[0]])
					if out.size() >= most * 3: break
	out.shuffle()
	return out.slice(0, most)

# ---------------------------------------------------------------- 0.2.98: the trees' level of detail, tree by tree
## A MultiMesh picks one level of detail for all of it, by how near its box comes to the camera, and a tree cell is
## 256 m across: so every tree in the cell you're in (and the ones round it) was drawn at full detail out to 250 m,
## millions of triangles in a forest. Each kind in each cell is now three MultiMeshes, near / middle / far, and
## the trees are sorted into them by their own distance as you move (a few cells a frame): full detail to BAND_NEAR,
## a simpler mesh to BAND_MID, the simplest beyond (and those keep their deeper LODs for the distance).
const BAND_NEAR := 45.0
const BAND_MID := 130.0
const BAND_STEP := 12.0            # sort again once you've moved this far
var _band_meshes := {}            # kind -> [near, mid, far]

func _bands_of(kind: String) -> Array:
	if _band_meshes.has(kind): return _band_meshes[kind]
	var m: Mesh = meshes[kind]
	var out := [m, m, m]
	if m is ArrayMesh:
		out = [m, _lod_mesh(m as ArrayMesh, 0.4), _lod_mesh(m as ArrayMesh, 0.25)]
	_band_meshes[kind] = out
	return out

## the mesh's own simpler version with about `frac` of its triangles (the baked LOD nearest that from above),
## carrying the LODs below it
func _lod_mesh(am: ArrayMesh, frac: float) -> Mesh:
	var out := ArrayMesh.new()
	var any := false
	for i in am.get_surface_count():
		var arr := am.surface_get_arrays(i)
		var full: int = (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size()
		var lods := _lods_of(am, i)
		var ks := lods.keys()
		ks.sort()
		var pick := -1.0
		for e in ks:
			if (lods[e] as PackedInt32Array).size() >= full * frac: pick = e
		var deeper := {}
		if pick >= 0.0:
			arr[Mesh.ARRAY_INDEX] = lods[pick]
			any = true
			for e in ks:
				if e > pick: deeper[e] = lods[e]
		else:
			deeper = lods
		out.add_surface_from_arrays(am.surface_get_primitive_type(i), arr, [], deeper)
		out.surface_set_material(i, am.surface_get_material(i))
	out.resource_name = am.resource_name
	return out if any else am

func _tree_bands(node: Node3D, per: Dictionary) -> void:
	node.set_meta("tx", per)
	for kind in per:
		var bm := _bands_of(kind)
		var trio := []
		for b in 3:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = bm[b]
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.visibility_range_end = layers.tree.r + 40.0
			mmi.visibility_range_end_margin = 30.0
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			if kind == "pneu0":
				mmi.visibility_range_end = 70.0
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# 0.2.100: the far band (past 130 m) casts no shadow when the shadows don't reach that far: its MultiMesh
			# spans the whole cell, so the shadow pass drew every tree in it for both cascades, though none of their
			# shadows were in the picture
			if b == 2 and not far_shadows: mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(mmi)
			trio.append(mmi)
		node.set_meta("mm_" + kind, trio)
	await _rebucket(node, cam_last)

## sort a cell's trees into its near / middle / far MultiMeshes by their distance from p
## (0.2.101: the transforms are kept as one packed buffer per kind ("tb_<kind>"), copied in 12-float slices. The
## first go appended to copies of the band buffers (packed arrays are values in GDScript), so every band was empty:
## no trees at all in 0.2.98-0.2.100, and a lot of work every frame for nothing: bug 220018)
## 0.2.117: a slice at a time like the cells (a rainforest cell is thousands of trees, sorted one by one in script)
func _rebucket(node: Node3D, p: Vector3) -> void:
	var t_run := Time.get_ticks_usec()
	var per: Dictionary = node.get_meta("tx")
	var mixed := false
	for kind in per:
		if _over(t_run):
			t_run = await _slice("bands", t_run)
			if not is_instance_valid(node): return
		var xs: Array = per[kind]
		var trio: Array = node.get_meta("mm_" + kind)
		var all: PackedFloat32Array = node.get_meta("tb_" + kind, PackedFloat32Array())
		if all.size() != xs.size() * 12:
			all.resize(xs.size() * 12)
			var o := 0
			for xf: Transform3D in xs:
				var bs: Basis = xf.basis
				all[o] = bs.x.x; all[o + 1] = bs.y.x; all[o + 2] = bs.z.x; all[o + 3] = xf.origin.x
				all[o + 4] = bs.x.y; all[o + 5] = bs.y.y; all[o + 6] = bs.z.y; all[o + 7] = xf.origin.y
				all[o + 8] = bs.x.z; all[o + 9] = bs.y.z; all[o + 10] = bs.z.z; all[o + 11] = xf.origin.z
				o += 12
			node.set_meta("tb_" + kind, all)
		var b0 := PackedFloat32Array(); var b1 := PackedFloat32Array(); var b2 := PackedFloat32Array()
		var n := xs.size()
		var chk := not felled.is_empty()
		for i in n:
			if i % 384 == 383 and _over(t_run):
				t_run = await _slice("bands", t_run)
				if not is_instance_valid(node): return
			var o := i * 12
			var x := all[o + 3]; var z := all[o + 11]
			if chk and felled.has(Vector3i(roundi(x * 2.0), 0, roundi(z * 2.0))): continue
			var d := Vector2(x - p.x, z - p.z).length()
			var sl := all.slice(o, o + 12)
			if d < BAND_NEAR: b0.append_array(sl); mixed = true
			elif d < BAND_MID: b1.append_array(sl); mixed = true
			else: b2.append_array(sl)
		var bufs := [b0, b1, b2]
		for b in 3:
			var mm: MultiMesh = (trio[b] as MultiMeshInstance3D).multimesh
			var buf: PackedFloat32Array = bufs[b]
			mm.instance_count = buf.size() / 12
			if buf.size() > 0: mm.buffer = buf
			(trio[b] as MultiMeshInstance3D).visible = buf.size() > 0
	node.set_meta("bk", p)
	node.set_meta("mixed", mixed)
	_use(Time.get_ticks_usec() - t_run)
	Prof.add("plants bands", t_run)

var _rb_last := Vector3.ZERO
var _rb_busy := false
var _rb_t := 0
func _rebucket_some(L: Dictionary, p: Vector3, most := 1) -> void:
	# (0.2.101: not while you're flying fast in the Forge: every cell came due every frame)
	var spd := p.distance_to(_rb_last) / maxf(get_process_delta_time(), 0.001)
	_rb_last = p
	if spd > 60.0: return
	# 0.2.117: one at a time (it may take a few frames), and no more than three a second when you're moving quickly
	if _rb_busy: return
	if _cam_v > 10.0 and Time.get_ticks_msec() - _rb_t < 330: return
	var cs: float = L.cell
	var due := []
	for key in L.cells:
		var node: Node3D = L.cells[key]
		if node == null or not node.has_meta("bk"): continue
		var moved: float = (node.get_meta("bk") as Vector3).distance_to(p)
		if moved < BAND_STEP: continue
		var d := Vector2(key.x * cs + cs * 0.5 - p.x, key.y * cs + cs * 0.5 - p.z).length() - cs * 0.71
		# only the cells that have (or could now have) trees inside the middle distance
		if d > BAND_MID + BAND_STEP and not bool(node.get_meta("mixed")): continue
		due.append([d, node])
	due.sort_custom(func(a, b): return a[0] < b[0])
	for e in due.slice(0, most): _rebucket_job(e[1], p)

func _rebucket_job(node: Node3D, p: Vector3) -> void:
	_rb_busy = true
	_rb_t = Time.get_ticks_msec()
	await _rebucket(node, p)
	_rb_busy = false

# ---------------------------------------------------------------- chopping trees
## felled trees (x*2, 0, z*2 rounded): they don't grow back, saved with the world
var felled := {}
var _chops := {}                 # felled key -> hits so far

const CHOPS := {"hatchet": 4, "machete": 8, "knife": 20}

## A melee swing that hit a trunk shape: an axe takes a few goes, a machete more. Returns a message or ""
func chop(cs: CollisionShape3D, weapon: String, who: Node3D) -> String:
	if not cs.has_meta("tree") or not CHOPS.has(weapon):
		return "You need an axe to chop that down"
	var info: Array = cs.get_meta("tree")
	var xf: Transform3D = info[2]
	var key := Vector3i(roundi(xf.origin.x * 2.0), 0, roundi(xf.origin.z * 2.0))
	_chops[key] = int(_chops.get(key, 0)) + 1
	if int(_chops[key]) < int(CHOPS[weapon]):
		return ""
	_chops.erase(key)
	felled[key] = true
	# out of the multimesh and the collision, and over it goes
	var cell: Node = cs.get_parent().get_parent()
	var mesh: Mesh = meshes.get(str(info[0]))
	if cell.has_meta("tx"): _rebucket(cell, cam_last)      # (0.2.98: the felled one's left out of the bands)
	cs.disabled = true
	if mesh: _topple(mesh, xf, who.global_position)
	return "felled"

func _topple(mesh: Mesh, xf: Transform3D, from: Vector3) -> void:
	var pivot := Node3D.new()
	add_child(pivot)
	pivot.global_position = xf.origin
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.transform = Transform3D(xf.basis, Vector3.ZERO)
	pivot.add_child(mi)
	var away := Vector3(xf.origin.x - from.x, 0, xf.origin.z - from.z).normalized()
	if away.length() < 0.1: away = Vector3.FORWARD
	var axis := Vector3.UP.cross(away).normalized()
	var tw := pivot.create_tween()
	tw.tween_method(func(k: float): pivot.basis = Basis(axis, k * k * PI * 0.48), 0.0, 1.0, 2.2)
	tw.tween_interval(8.0)
	tw.tween_method(func(k: float): pivot.position.y = xf.origin.y - k * 3.0, 0.0, 1.0, 4.0)
	tw.tween_callback(pivot.queue_free)

func save_felled() -> Array:
	var out := []
	for k in felled: out.append([k.x, k.z])
	return out

func load_felled(a: Array) -> void:
	for e in a: felled[Vector3i(int(e[0]), 0, int(e[1]))] = true

func _apply_hand_over() -> void:
	if OS.get_environment("GRASS_NOHIDE") != "": return
	for m in near_mats: (m as ShaderMaterial).set_shader_parameter("far_hide", SCAN_R)
	if card_mat:
		card_mat.set_shader_parameter("near_hide", _card_near(layers.has("scan")))
		card_mat.set_shader_parameter("far_hide", GRASS_R)

## 0.2.142 (the user: the blade grass is the grass; the old clumps and cards over it have to go): while the blades are
## on (GrassBlades: not on the Low setting) the photographed clumps aren't placed at all and the cards only show past
## the blades' reach, as the far fill; on Low it's the clumps and cards as before
func blades_on() -> bool:
	# (0.2.147: its own setting; it went off below 32 m of grass distance, so turning that down took the blades away
	# and brought the old cards and clumps back, popping in and out round you)
	return bool(Settings.v.get("grass_blades", true)) and OS.get_environment("GRASS_BLADES_OFF") == ""
func _card_near(full: bool) -> float:
	if blades_on(): return maxf(clampf(GRASS_R * 0.5, 14.0, 34.0) - 3.0, 11.0)
	return SCAN_R if full else 0.0

## Photograph four of the fuller grass_medium_01 clumps side by side (flat ambient light, so the scene lights the
## cards later), then make the crossed-card mesh that shows them. Takes a couple of frames; the card layer waits.
## Sugar cane: a painted stool of it (jointed stalks, long arching leaves) on two crossed cards three metres tall
var cane_mesh: ArrayMesh
func _make_cane() -> void:
	# 0.2.80: the card drawn offline (tools/trees/make_cane_tex.py: jointed stalks, arching blades with a midrib,
	# trash hanging lower down), three crossed planes, on the foliage shader (sways, lit through, soft edges). Before,
	# it was drawn here a pixel line at a time: up close the blades were blocky and the edges hard
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/foliage.gdshader")
	m.set_shader_parameter("albedo_tex", load("res://assets/veg/cane_alb.png"))
	m.set_shader_parameter("normal_tex", load("res://assets/veg/cane_nrm.png"))
	m.set_shader_parameter("has_normal", false)
	m.set_shader_parameter("leaf", true)
	m.set_shader_parameter("alpha_cut", 0.4)
	m.set_shader_parameter("rough", 0.8)
	m.set_shader_parameter("translucency", 0.4)
	m.set_shader_parameter("flex_from_height", true)
	m.set_shader_parameter("height", 3.1)
	m.set_shader_parameter("sway", 0.35)
	m.set_shader_parameter("flutter", 0.05)
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	for a in [0.3, 0.3 + PI / 3.0, 0.3 + PI * 2.0 / 3.0]:
		var d := Vector3(cos(a), 0, sin(a)) * 1.25
		var q := [[-d, Vector2(0, 1)], [d, Vector2(1, 1)], [d + Vector3(0, 3.1, 0), Vector2(1, 0)], [-d + Vector3(0, 3.1, 0), Vector2(0, 0)]]
		for idx in [0, 1, 2, 0, 2, 3]:
			# normals out of the stool's middle and up (one soft clump, no sun glinting off whole paddocks)
			var p: Vector3 = q[idx][0]
			st2.set_normal((Vector3(p.x, 0, p.z) * 0.6 + Vector3(0, 1.0, 0)).normalized())
			st2.set_uv(q[idx][1])
			st2.add_vertex(p)
	st2.set_material(m)
	cane_mesh = st2.commit()

func _make_cards() -> void:
	var picks: Array = []
	for i in scan_meshes.size():
		if not scan_meshes[i].weed and scan_meshes[i].faces >= 600: picks.append(i)
	if picks.is_empty():
		return
	while picks.size() < 4: picks.append(picks[picks.size() % picks.size()])
	picks = picks.slice(0, 4)
	var sv := SubViewport.new()
	sv.size = Vector2i(1024, 256)
	sv.transparent_bg = true
	sv.own_world_3d = true
	sv.msaa_3d = Viewport.MSAA_4X
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 1, 1)
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	we.environment = env
	sv.add_child(we)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.size = 1.0
	cam.position = Vector3(2.0, 0.5, 5.0)
	sv.add_child(cam)
	cam.current = true
	for f in 4:
		var sm: Dictionary = scan_meshes[picks[f]]
		var mesh: ArrayMesh = sm.mesh.duplicate()
		for si in mesh.get_surface_count():
			var mt: ShaderMaterial = mesh.surface_get_material(si).duplicate()
			mt.set_shader_parameter("wind", 0.0)
			mt.set_shader_parameter("dry", Color(1, 1, 1))
			mesh.surface_set_material(si, mt)
		var aabb := mesh.get_aabb()
		var fit: float = 0.94 / max(aabb.size.y, max(aabb.size.x, aabb.size.z) * 0.6)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.scale = Vector3.ONE * fit
		mi.position = Vector3(0.5 + f, -aabb.position.y * fit + 0.02, 0)
		sv.add_child(mi)
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := sv.get_texture().get_image()
	sv.queue_free()
	if img == null or img.is_empty():
		return
	img.convert(Image.FORMAT_RGBA8)
	img.fix_alpha_edges()
	img.generate_mipmaps()
	card_mat = ShaderMaterial.new()
	card_mat.shader = load("res://shaders/grass_card.gdshader")
	card_mat.set_shader_parameter("atlas", ImageTexture.create_from_image(img))
	# two crossed quads, 0.6 m tall, frame chosen per clump in the shader
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for a in [0.0, PI * 0.5, PI * 0.25 + PI * 0.5]:
		var d := Vector3(cos(a), 0, sin(a)) * 0.3
		var n := Vector3(-d.z, 0, d.x).normalized()
		var q := [[-d, Vector2(0, 1)], [d, Vector2(1, 1)], [d + Vector3(0, 0.6, 0), Vector2(1, 0)], [-d + Vector3(0, 0.6, 0), Vector2(0, 0)]]
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_normal(n)
			st.set_uv(q[idx][1])
			st.add_vertex(q[idx][0])
	st.set_material(card_mat)
	card_mesh = st.commit()
	_apply_hand_over()
	cards_ready = true

## After a terrain edit: drop the cells over that ground so they regrow on the new heights
func refresh_area(c: Vector3, r: float) -> void:
	_gen += 1                     # (builds under way were on the old heights)
	_pending.clear()
	for name in layers:
		var L: Dictionary = layers[name]
		var cs: float = L.cell
		for key in L.cells.keys():
			var ox: float = key.x * cs + cs * 0.5
			var oz: float = key.y * cs + cs * 0.5
			if Vector2(ox - c.x, oz - c.z).length() < r + cs * 0.71:
				if L.cells[key]: L.cells[key].queue_free()
				L.cells.erase(key)
