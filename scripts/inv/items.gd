class_name Items
extends RefCounted
## Every item there is. Size is in grid cells (w x h, can be turned 90°), stack is how many fit in one cell group.
## kind: gun / ammo / med / food / clothing / pack / misc.  slot: which equipment slot it goes in.
## grid: the pockets or bag it brings with it (w, h) when worn.  model: what it looks like on the ground.

const DEFS := {
	# guns: as long as they really are (about 29 cm a cell), one high, never stack. data.ammo = rounds in it
	"gun_enfield": {"name": "Lee-Enfield .303", "w": 5, "h": 1, "stack": 1, "kind": "gun", "gun": "enfield", "slot": "primary"},
	"gun_slr": {"name": "L1A1 SLR", "w": 4, "h": 1, "stack": 1, "kind": "gun", "gun": "slr", "slot": "primary"},
	"gun_rem870": {"name": "Remington 870", "w": 3, "h": 1, "stack": 1, "kind": "gun", "gun": "rem870", "slot": "primary"},
	"gun_dbshotgun": {"name": "Side-by-side 12g", "w": 4, "h": 1, "stack": 1, "kind": "gun", "gun": "dbshotgun", "slot": "primary"},
	"gun_sawnoff": {"name": "Sawn-off 12g", "w": 2, "h": 1, "stack": 1, "kind": "gun", "gun": "sawnoff", "slot": "secondary"},
	"gun_hunter": {"name": "Scoped .308 rifle", "w": 4, "h": 1, "stack": 1, "kind": "gun", "gun": "hunter", "slot": "primary"},
	"gun_magnum45": {"name": ".45 Magnum", "w": 2, "h": 1, "stack": 1, "kind": "gun", "gun": "magnum45", "slot": "secondary"},
	"gun_python": {"name": "Colt Python .357", "w": 2, "h": 1, "stack": 1, "kind": "gun", "gun": "python", "slot": "secondary"},
	"gun_ruger1022": {"name": "Ruger 10/22 .22", "w": 3, "h": 1, "stack": 1, "kind": "gun", "gun": "ruger1022", "slot": "primary"},
	"gun_lever": {"name": "Henry .44 lever action", "w": 4, "h": 1, "stack": 1, "kind": "gun", "gun": "lever", "slot": "primary"},
	"gun_glock": {"name": "Glock 17", "w": 1, "h": 1, "stack": 1, "kind": "gun", "gun": "glock", "slot": "secondary"},
	"gun_sks": {"name": "SKS", "w": 4, "h": 1, "stack": 1, "kind": "gun", "gun": "sks", "slot": "primary"},
	# 0.2.106
	"gun_ak47": {"name": "AK-47", "w": 3, "h": 1, "stack": 1, "kind": "gun", "gun": "ak47", "slot": "primary"},
	"gun_ar15": {"name": "AR-15", "w": 3, "h": 1, "stack": 1, "kind": "gun", "gun": "ar15", "slot": "primary"},
	"gun_mini14": {"name": "Ruger Mini-14", "w": 3, "h": 1, "stack": 1, "kind": "gun", "gun": "mini14", "slot": "primary"},
	"gun_garand": {"name": "M1 Garand", "w": 4, "h": 1, "stack": 1, "kind": "gun", "gun": "garand", "slot": "primary"},
	"gun_mosin": {"name": "Mosin-Nagant", "w": 5, "h": 1, "stack": 1, "kind": "gun", "gun": "mosin", "slot": "primary"},
	"gun_win1873": {"name": "Winchester 1873", "w": 4, "h": 1, "stack": 1, "kind": "gun", "gun": "win1873", "slot": "primary"},
	"gun_mp5": {"name": "HK MP5", "w": 2, "h": 1, "stack": 1, "kind": "gun", "gun": "mp5", "slot": "primary"},
	"gun_thompson": {"name": "Thompson", "w": 3, "h": 1, "stack": 1, "kind": "gun", "gun": "thompson", "slot": "primary"},
	"gun_m1911": {"name": "Colt M1911", "w": 1, "h": 1, "stack": 1, "kind": "gun", "gun": "m1911", "slot": "secondary"},
	"gun_deagle": {"name": "Desert Eagle", "w": 1, "h": 1, "stack": 1, "kind": "gun", "gun": "deagle", "slot": "secondary"},
	# rounds, loose: one cell holds a box's worth
	"ammo_303": {"name": ".303 rounds", "w": 1, "h": 1, "stack": 30, "kind": "ammo", "model": "res://assets/ph/weapons/ammo_box/ammo_box.gltf"},
	"ammo_762": {"name": "7.62 NATO rounds", "w": 1, "h": 1, "stack": 40, "kind": "ammo", "model": "res://assets/ph/weapons/ammo_box/ammo_box.gltf"},
	"ammo_357": {"name": ".357 Magnum rounds", "w": 1, "h": 1, "stack": 36, "kind": "ammo", "model": "res://assets/ph/weapons/ammo_box/ammo_box.gltf"},
	"ammo_45": {"name": ".45 rounds", "w": 1, "h": 1, "stack": 36, "kind": "ammo", "model": "res://assets/ph/weapons/ammo_box/ammo_box.gltf"},
	"ammo_12g": {"name": "12 gauge shells", "w": 1, "h": 1, "stack": 20, "kind": "ammo", "model": "res://assets/ph/weapons/ammo_box/ammo_box.gltf"},
	"ammo_22": {"name": ".22 LR rounds", "w": 1, "h": 1, "stack": 100, "kind": "ammo", "model": "res://assets/ph/weapons/ammo_box/ammo_box.gltf"},
	"ammo_9mm": {"name": "9 mm rounds", "w": 1, "h": 1, "stack": 50, "kind": "ammo", "model": "res://assets/ph/weapons/ammo_box/ammo_box.gltf"},
	"ammo_44": {"name": ".44 Magnum rounds", "w": 1, "h": 1, "stack": 30, "kind": "ammo", "model": "res://assets/ph/weapons/ammo_box/ammo_box.gltf"},
	"ammo_762x39": {"name": "7.62x39 rounds", "w": 1, "h": 1, "stack": 40, "kind": "ammo", "model": "res://assets/ph/weapons/ammo_box/ammo_box.gltf"},
	"ammo_556": {"name": "5.56 rounds", "w": 1, "h": 1, "stack": 60, "kind": "ammo", "model": "res://assets/ph/weapons/ammo_box/ammo_box.gltf"},
	"ammo_3006": {"name": ".30-06 rounds", "w": 1, "h": 1, "stack": 32, "kind": "ammo", "model": "res://assets/ph/weapons/ammo_box/ammo_box.gltf"},
	"ammo_762x54": {"name": "7.62x54R rounds", "w": 1, "h": 1, "stack": 30, "kind": "ammo", "model": "res://assets/ph/weapons/ammo_box/ammo_box.gltf"},
	"ammo_4440": {"name": ".44-40 rounds", "w": 1, "h": 1, "stack": 36, "kind": "ammo", "model": "res://assets/ph/weapons/ammo_box/ammo_box.gltf"},
	# medical and food
	"bandage": {"name": "Bandage", "w": 1, "h": 1, "stack": 10, "kind": "med", "heal": 15.0, "use_time": 2.5},
	"medkit": {"name": "First aid kit", "w": 2, "h": 2, "stack": 1, "kind": "med", "size": 0.35, "heal": 60.0, "use_time": 6.0, "model": "res://assets/ph/survival/medical_box/medical_box.gltf"},
	"food_can": {"name": "Tinned food", "w": 1, "h": 1, "stack": 4, "kind": "food", "heal": 6.0, "eat": 35.0, "drink": 5.0, "use_time": 3.0, "model": "res://assets/ph/survival/russian_food_cans_01/russian_food_cans_01.gltf"},
	"long_life": {"name": "Ration pack", "w": 1, "h": 2, "stack": 2, "kind": "food", "heal": 12.0, "eat": 60.0, "use_time": 4.0, "model": "res://assets/ph/survival/long_life_food/long_life_food.gltf"},
	"thermos": {"name": "Thermos of tea", "w": 1, "h": 2, "stack": 1, "kind": "food", "heal": 8.0, "drink": 55.0, "use_time": 3.0, "model": "res://assets/ph/survival/modified_thermos/modified_thermos.gltf"},
	# clothes: 2 x 2, two to a stack; worn, their pockets join your inventory
	"shirt_flanno": {"name": "Flannelette shirt", "w": 2, "h": 2, "stack": 2, "kind": "clothing", "slot": "top", "grid": [4, 2]},
	"shirt_work": {"name": "Hi-vis work shirt", "w": 2, "h": 2, "stack": 2, "kind": "clothing", "slot": "top", "grid": [5, 2]},
	"jacket_army": {"name": "Army field jacket", "w": 2, "h": 2, "stack": 2, "kind": "clothing", "slot": "top", "grid": [5, 3]},
	"pants_jeans": {"name": "Jeans", "w": 2, "h": 2, "stack": 2, "kind": "clothing", "slot": "bottom", "grid": [3, 2]},
	"pants_cargo": {"name": "Cargo pants", "w": 2, "h": 2, "stack": 2, "kind": "clothing", "slot": "bottom", "grid": [5, 2]},
	"boots_rubber": {"name": "Rubber boots", "w": 2, "h": 2, "stack": 2, "kind": "clothing", "slot": "feet", "model": "res://assets/ph/survival/rubber_boots/rubber_boots.gltf"},
	# 0.2.75: more everyday clothes (they show on you: Outfit.LOOKS), each found in one of a few colours
	"shirt_tee": {"name": "T-shirt", "w": 2, "h": 2, "stack": 2, "kind": "clothing", "slot": "top"},
	"shirt_singlet": {"name": "Singlet", "w": 1, "h": 2, "stack": 2, "kind": "clothing", "slot": "top"},
	"shirt_drill": {"name": "Drill work shirt", "w": 2, "h": 2, "stack": 2, "kind": "clothing", "slot": "top", "grid": [4, 2]},
	"hoodie": {"name": "Hoodie", "w": 2, "h": 2, "stack": 2, "kind": "clothing", "slot": "top", "grid": [4, 1]},
	"shorts_stubbies": {"name": "Stubbies (work shorts)", "w": 2, "h": 1, "stack": 2, "kind": "clothing", "slot": "bottom", "grid": [3, 1]},
	"pants_trackies": {"name": "Trackies", "w": 2, "h": 2, "stack": 2, "kind": "clothing", "slot": "bottom", "grid": [2, 1]},
	"boots_work": {"name": "Work boots", "w": 2, "h": 2, "stack": 2, "kind": "clothing", "slot": "feet"},
	"shoes_runners": {"name": "Runners", "w": 2, "h": 1, "stack": 2, "kind": "clothing", "slot": "feet"},
	"overalls": {"name": "Overalls", "w": 2, "h": 3, "stack": 1, "kind": "clothing", "slot": "bottom", "grid": [4, 2]},
	"shoes_leather": {"name": "Leather shoes", "w": 2, "h": 1, "stack": 2, "kind": "clothing", "slot": "feet"},
	"hat_fedora": {"name": "Hat", "w": 2, "h": 1, "stack": 1, "kind": "clothing", "slot": "head"},
	# 0.2.81
	"hat_cap": {"name": "Cap", "w": 1, "h": 1, "stack": 2, "kind": "clothing", "slot": "head"},
	"hat_beanie": {"name": "Beanie", "w": 1, "h": 1, "stack": 2, "kind": "clothing", "slot": "head"},
	"hat_bucket": {"name": "Bucket hat", "w": 2, "h": 1, "stack": 1, "kind": "clothing", "slot": "head"},
	"shirt_polo": {"name": "Polo shirt", "w": 2, "h": 2, "stack": 2, "kind": "clothing", "slot": "top"},
	"shorts_board": {"name": "Boardies", "w": 2, "h": 1, "stack": 2, "kind": "clothing", "slot": "bottom", "grid": [2, 1]},
	"thongs": {"name": "Thongs", "w": 1, "h": 1, "stack": 2, "kind": "clothing", "slot": "feet"},
	"gas_mask": {"name": "Gas mask", "w": 2, "h": 2, "stack": 2, "kind": "clothing", "slot": "head", "model": "res://assets/ph/survival/old_gas_mask/old_gas_mask.gltf"},
	# bags
	"pack_small": {"name": "Small backpack", "w": 3, "h": 3, "stack": 1, "kind": "pack", "slot": "back", "grid": [5, 10], "model": "res://assets/props/pack.glb"},
	"pack_large": {"name": "Army pack", "w": 4, "h": 4, "stack": 1, "kind": "pack", "slot": "back", "grid": [8, 10], "model": "res://assets/props/pack.glb"},
	# odds and ends
	# held in your hands like a gun (primary or secondary): binoculars look (RMB), the torch lights the way (LMB)
	"binoculars": {"name": "Binoculars", "w": 2, "h": 1, "stack": 1, "kind": "gun", "size": 0.18, "gun": "binoculars", "slot": "secondary", "tool": true,
		"model": "res://assets/ph/survival/vintage_binocular/vintage_binocular.gltf"},
	"torch": {"name": "Torch", "w": 2, "h": 1, "stack": 1, "kind": "gun", "size": 0.18, "gun": "torch", "slot": "secondary", "tool": true,
		"model": "res://assets/ph/survival/small_plastic_torch/small_plastic_torch.gltf"},
	"tape": {"name": "Duct tape", "w": 1, "h": 1, "stack": 3, "kind": "misc", "size": 0.1, "model": "res://assets/props/items/duct_tape.tscn"},
	"hammer": {"name": "Hammer", "w": 2, "h": 1, "stack": 1, "kind": "misc", "size": 0.33, "model": "res://assets/ph/tools/cross_pein_hammer/cross_pein_hammer.gltf"},
	"nails": {"name": "Box of nails", "w": 1, "h": 1, "stack": 5, "kind": "misc", "size": 0.12, "model": "res://assets/props/items/nails_box.tscn"},
	"plank": {"name": "Timber plank", "w": 4, "h": 1, "stack": 6, "kind": "misc", "model": "res://assets/props/items/plank.tscn"},
	"radio": {"name": "Two-way radio", "w": 1, "h": 2, "stack": 1, "kind": "misc", "size": 0.25, "model": "res://assets/ph/survival/vintage_radio_transceiver/vintage_radio_transceiver.gltf"},
	"wrench": {"name": "Shifter", "w": 2, "h": 1, "stack": 1, "kind": "misc", "size": 0.25, "model": "res://assets/ph/tools/adjustable_wrench/adjustable_wrench.gltf"},
	"jerry_fuel": {"name": "Jerry can (fuel)", "w": 2, "h": 3, "stack": 1, "kind": "misc", "size": 0.47, "model": "res://assets/ph/carparts/metal_jerrycan/metal_jerrycan.gltf"},
	# things to hit with (the best one you carry is the one you swing, with the gun put away) and things to throw (X)
	"knife": {"name": "Knife", "w": 1, "h": 2, "stack": 1, "kind": "misc", "size": 0.3, "model": "res://assets/sf/melee2/knife.glb"},
	"tyre_iron": {"name": "Tyre iron", "w": 2, "h": 1, "stack": 1, "kind": "misc", "size": 0.5, "model": "res://assets/sf/melee2/tyre_iron.glb"},
	"pipe_wrench": {"name": "Pipe wrench", "w": 2, "h": 1, "stack": 1, "kind": "misc", "size": 0.35, "model": "res://assets/ph/tools/pipe_wrench/pipe_wrench.gltf"},
	"bat": {"name": "Cricket bat", "w": 3, "h": 1, "stack": 1, "kind": "misc"},
	"crowbar": {"name": "Crowbar", "w": 3, "h": 1, "stack": 1, "kind": "misc", "size": 0.6, "model": "res://assets/ph/weapons/crowbar_01/crowbar_01.gltf"},
	"machete": {"name": "Machete", "w": 3, "h": 1, "stack": 1, "kind": "misc", "size": 0.6, "model": "res://assets/ph/weapons/machete/machete.gltf"},
	"hatchet": {"name": "Axe", "w": 3, "h": 1, "stack": 1, "kind": "misc", "size": 0.7, "model": "res://assets/ph/weapons/wooden_axe/wooden_axe.gltf"},
	# 0.2.120: melee weapons, made and found
	"nail_bat": {"name": "Nailed cricket bat", "w": 3, "h": 1, "stack": 1, "kind": "misc"},
	"spiked_plank": {"name": "Spiked plank", "w": 4, "h": 1, "stack": 1, "kind": "misc"},
	"pipe": {"name": "Steel pipe", "w": 3, "h": 1, "stack": 1, "kind": "misc", "size": 0.75, "model": "res://assets/sf/melee/leadpipe.glb"},
	"golf_club": {"name": "Golf club", "w": 4, "h": 1, "stack": 1, "kind": "misc", "size": 0.95, "model": "res://assets/sf/melee/golf.glb"},
	"shovel": {"name": "Shovel", "w": 4, "h": 1, "stack": 1, "kind": "misc", "size": 1.05, "model": "res://assets/sf/melee/shovel.glb"},
	"pitchfork": {"name": "Pitchfork", "w": 5, "h": 1, "stack": 1, "kind": "misc"},
	"cane_knife": {"name": "Cane knife", "w": 3, "h": 1, "stack": 1, "kind": "misc"},
	"post_axe": {"name": "Scrap axe", "w": 4, "h": 1, "stack": 1, "kind": "misc", "model": "res://assets/sf/melee/post_axe.glb"},
	"fire_axe": {"name": "Fire axe", "w": 4, "h": 1, "stack": 1, "kind": "misc", "model": "res://assets/sf/melee/fire_axe.glb"},
	"wrench_knife": {"name": "Wrench knife", "w": 2, "h": 1, "stack": 1, "kind": "misc"},
	"scrap_knife": {"name": "Scrap knife", "w": 2, "h": 1, "stack": 1, "kind": "misc", "model": "res://assets/sf/melee/scrap_knife.glb"},
	"kukri": {"name": "Kukri", "w": 2, "h": 1, "stack": 1, "kind": "misc"},
	"frying_pan": {"name": "Frying pan", "w": 2, "h": 2, "stack": 1, "kind": "misc", "model": "res://assets/sf/melee/frying_pan.glb"},
	"knuckles": {"name": "Knuckle duster", "w": 1, "h": 1, "stack": 1, "kind": "misc"},
	"spear": {"name": "Spear", "w": 5, "h": 1, "stack": 1, "kind": "misc"},
	"sledge": {"name": "Sledgehammer", "w": 4, "h": 1, "stack": 1, "kind": "misc", "size": 0.9, "model": "res://assets/ph/weapons/sledgehammer_01/sledgehammer_01.gltf"},
	# 0.2.130: ten more (Sketchfab, CC-BY: assets/sf/melee2/CREDITS.txt), and what the made ones are made from
	"baseball_bat": {"name": "Baseball bat", "w": 3, "h": 1, "stack": 1, "kind": "misc", "size": 0.86, "model": "res://assets/sf/melee2/baseball_bat.glb"},
	"nail_baseball": {"name": "Nailed baseball bat", "w": 3, "h": 1, "stack": 1, "kind": "misc", "size": 0.86, "model": "res://assets/sf/melee2/nail_baseball.glb"},
	"shock_bat": {"name": "Shock bat", "w": 3, "h": 1, "stack": 1, "kind": "misc", "size": 0.86, "model": "res://assets/sf/melee2/shock_bat.glb"},
	"baton": {"name": "Police baton", "w": 3, "h": 1, "stack": 1, "kind": "misc", "size": 0.6, "model": "res://assets/sf/melee2/baton.glb"},
	"shock_baton": {"name": "Cattle-prod baton", "w": 3, "h": 1, "stack": 1, "kind": "misc", "size": 0.6, "model": "res://assets/sf/melee2/baton.glb"},
	"cleaver": {"name": "Meat cleaver", "w": 2, "h": 1, "stack": 1, "kind": "misc", "size": 0.33, "model": "res://assets/sf/melee2/cleaver.glb"},
	"sickle": {"name": "Sickle", "w": 2, "h": 2, "stack": 1, "kind": "misc", "size": 0.45, "model": "res://assets/sf/melee2/sickle.glb"},
	"pickaxe": {"name": "Pick", "w": 4, "h": 2, "stack": 1, "kind": "misc", "size": 0.9, "model": "res://assets/sf/melee2/pickaxe.glb"},
	"katana": {"name": "Katana", "w": 4, "h": 1, "stack": 1, "kind": "misc", "size": 1.0, "model": "res://assets/sf/melee2/katana.glb"},
	"tomahawk": {"name": "Tomahawk", "w": 2, "h": 1, "stack": 1, "kind": "misc", "size": 0.48, "model": "res://assets/sf/melee2/tomahawk.glb"},
	"rebar_machete": {"name": "Rebar machete", "w": 3, "h": 1, "stack": 1, "kind": "misc", "size": 0.62, "model": "res://assets/sf/melee2/rebar_machete.glb"},
	"fire_machete": {"name": "Burning machete", "w": 3, "h": 1, "stack": 1, "kind": "misc", "size": 0.6, "model": "res://assets/ph/weapons/machete/machete.gltf"},
	"barbed_wire": {"name": "Barbed wire (coil)", "w": 2, "h": 2, "stack": 2, "kind": "misc", "size": 0.3},
	"bottle": {"name": "Empty bottle", "w": 1, "h": 2, "stack": 3, "kind": "misc"},
	"molotov": {"name": "Petrol bomb", "w": 1, "h": 2, "stack": 3, "kind": "misc"},
	# 0.2.135: what the weapon bench's mods are made of
	"batteries": {"name": "Batteries (D cells)", "w": 1, "h": 1, "stack": 8, "kind": "misc", "size": 0.12},
	"battery_pack": {"name": "Power-tool battery", "w": 1, "h": 1, "stack": 2, "kind": "misc", "size": 0.14},
	"fuel_bottle": {"name": "Bottle of petrol", "w": 1, "h": 2, "stack": 3, "kind": "misc", "size": 0.25},
	# cars
	"car_key": {"name": "Car key", "w": 1, "h": 1, "stack": 1, "kind": "misc"},
	"car_battery": {"name": "Car battery", "w": 2, "h": 2, "stack": 1, "kind": "misc"},
	# water
	"water_bottle": {"name": "Bottle of water", "w": 1, "h": 2, "stack": 3, "kind": "food", "heal": 2.0, "use_time": 2.5, "drink": 45.0},
	"soft_drink": {"name": "Can of soft drink", "w": 1, "h": 1, "stack": 6, "kind": "food", "heal": 1.0, "use_time": 2.0, "drink": 22.0, "eat": 4.0},
	# what things are made of
	"scrap": {"name": "Scrap metal", "w": 2, "h": 1, "stack": 10, "kind": "misc"},
	"cloth": {"name": "Rags", "w": 1, "h": 1, "stack": 10, "kind": "misc"},
	"wire": {"name": "Wire", "w": 1, "h": 1, "stack": 5, "kind": "misc"},
	"rope": {"name": "Rope", "w": 2, "h": 1, "stack": 3, "kind": "misc"},
	"gunpowder": {"name": "Gunpowder", "w": 1, "h": 1, "stack": 5, "kind": "misc"},
	"brass": {"name": "Spent cases", "w": 1, "h": 1, "stack": 10, "kind": "misc"},
	"tin_sheet": {"name": "Sheet of tin", "w": 3, "h": 2, "stack": 6, "kind": "misc"},
	"brick": {"name": "Bricks", "w": 2, "h": 1, "stack": 12, "kind": "misc"},
	# fire, wood, food from the land (0.2.45)
	"lighter": {"name": "Lighter", "w": 1, "h": 1, "stack": 1, "kind": "misc"},
	"flint": {"name": "Flint and steel", "w": 1, "h": 1, "stack": 1, "kind": "misc"},
	"rock": {"name": "Rock", "w": 1, "h": 1, "stack": 8, "kind": "misc"},
	"wood": {"name": "Firewood", "w": 2, "h": 1, "stack": 10, "kind": "misc"},
	"stick": {"name": "Sticks", "w": 2, "h": 1, "stack": 10, "kind": "misc"},
	"meat_raw": {"name": "Raw meat", "w": 1, "h": 1, "stack": 4, "kind": "food", "use_time": 3.0, "eat": 6.0, "heal": -4.0},
	"meat_cooked": {"name": "Cooked meat", "w": 1, "h": 1, "stack": 4, "kind": "food", "use_time": 3.0, "eat": 38.0, "heal": 4.0},
	"water_dirty": {"name": "Creek water", "w": 1, "h": 2, "stack": 3, "kind": "food", "use_time": 2.5, "drink": 30.0, "heal": -6.0},
	"veg": {"name": "Vegies", "w": 1, "h": 1, "stack": 6, "kind": "food", "use_time": 2.5, "eat": 18.0, "heal": 1.0},
	"stew": {"name": "Hot stew", "w": 1, "h": 1, "stack": 2, "kind": "food", "use_time": 4.0, "eat": 55.0, "drink": 10.0, "heal": 8.0},
	"seeds": {"name": "Vegie seeds", "w": 1, "h": 1, "stack": 10, "kind": "misc"},
	# 0.2.68: ratchet straps (J, or Use: click the load, click where it ties off). Tie loads down, tow, pull engines
	"strap_250": {"name": "250 kg ratchet strap (orange)", "w": 1, "h": 1, "stack": 4, "kind": "strap", "size": 0.12},
	"strap_2t": {"name": "2 t ratchet strap (navy)", "w": 2, "h": 1, "stack": 2, "kind": "strap", "size": 0.2},
	# 0.2.85: a tow bar and ball (look at the back of a car: Fit the tow bar). Trailers only hitch to a ball
	"towbar": {"name": "Tow bar and 50 mm ball", "w": 3, "h": 1, "stack": 1, "kind": "misc", "size": 0.5},
	# 0.2.90: a pintle-mounted machine gun to bolt in a ute's tub or on a tray (look at the back: Fit the gun mount)
	"gun_mount": {"name": "M1919 machine gun on a pintle mount", "w": 5, "h": 2, "stack": 1, "kind": "misc", "size": 1.2},
	# 0.2.68: more hand tools to find (real size on the ground)
	"ratchet": {"name": "Socket ratchet", "w": 2, "h": 1, "stack": 1, "kind": "misc", "size": 0.26, "model": "res://assets/ph/tools/ratchet_wrench/ratchet_wrench.gltf"},
	"spanner": {"name": "Ring spanner", "w": 2, "h": 1, "stack": 1, "kind": "misc", "size": 0.22, "model": "res://assets/ph/tools/combination_wrench/combination_wrench.gltf"},
	"pliers": {"name": "Pliers", "w": 1, "h": 1, "stack": 1, "kind": "misc", "size": 0.2, "model": "res://assets/ph/tools/pliers/pliers.gltf"},
	"multigrips": {"name": "Multigrips", "w": 2, "h": 1, "stack": 1, "kind": "misc", "size": 0.25, "model": "res://assets/ph/tools/tongue_groove_pliers/tongue_groove_pliers.gltf"},
	"screwdriver": {"name": "Flat screwdriver", "w": 1, "h": 1, "stack": 1, "kind": "misc", "size": 0.22, "model": "res://assets/ph/tools/flathead_screwdriver/flathead_screwdriver.gltf"},
	"hacksaw": {"name": "Hacksaw", "w": 2, "h": 1, "stack": 1, "kind": "misc", "size": 0.4, "model": "res://assets/ph/tools/rusted_hacksaw/rusted_hacksaw.gltf"},
	"bolt_cutters": {"name": "Bolt cutters", "w": 3, "h": 1, "stack": 1, "kind": "misc", "size": 0.6, "model": "res://assets/ph/tools/bolt_cutters_01/bolt_cutters_01.gltf"},
	"tape_measure": {"name": "Tape measure", "w": 1, "h": 1, "stack": 1, "kind": "misc", "size": 0.08, "model": "res://assets/ph/tools/measuring_tape_01/measuring_tape_01.gltf"},
	"gas_torch": {"name": "Gas torch", "w": 1, "h": 2, "stack": 1, "kind": "misc", "size": 0.3, "model": "res://assets/ph/tools/propane_torch/propane_torch.gltf"},
	"hand_drill": {"name": "Hand drill", "w": 2, "h": 1, "stack": 1, "kind": "misc", "size": 0.35, "model": "res://assets/ph/tools/vintage_hand_drill/vintage_hand_drill.gltf"},
	"oil_can": {"name": "Engine oil", "w": 2, "h": 1, "stack": 2, "kind": "misc", "size": 0.2, "icon_rot": -90, "model": "res://assets/ph/carparts/small_oil_can_01/small_oil_can_01.gltf"},
}

# Making things (N). Everything's known from the start. needs are used up, tools aren't.
const RECIPES := {
	# 0.2.112: by where they're made. No "station": anywhere. "fire": a lit campfire. The benches you build with M:
	# "bench" the carpenter's, "mech" the mechanic's workstation, "gunbench" the gunsmith's, "farmbench" the farmer's
	# potting bench. Tools are needed but not used up.
	# --- anywhere
	"bandage": {"out": "bandage", "n": 2, "needs": {"cloth": 2}, "note": "Torn into strips."},
	"medkit": {"out": "medkit", "needs": {"bandage": 3, "cloth": 2, "tape": 1}},
	"rope": {"out": "rope", "needs": {"cloth": 3}, "note": "Rags twisted and plaited."},
	"flint": {"out": "flint", "needs": {"rock": 1, "scrap": 1}, "note": "Strike the steel on the rock to light a fire."},
	"wood": {"out": "wood", "needs": {"stick": 4}, "note": "A bundle of sticks does for firewood."},
	"plank": {"out": "plank", "n": 2, "needs": {"scrap": 1, "rope": 1}, "note": "Lashed together from offcuts. A carpenter's bench does it properly."},
	"campfire_kit": {"out": "rock", "n": 6, "needs": {"brick": 3}, "tools": ["hammer"], "note": "Broken bricks make fire-ring stones."},
	"pack_small": {"out": "pack_small", "needs": {"cloth": 6, "rope": 1}},
	# 0.2.116: not a new item: the torch is taped along the barrel of a gun you're carrying (the one in your hands first)
	"gun_torch": {"out": "torch", "apply": "gun_torch", "name": "Torch taped to a gun", "needs": {"torch": 1, "tape": 1},
		"note": "Taped along the barrel of the gun in your hands (or the next one you're carrying without one). T switches it on and off."},
	# 0.2.120: melee weapons you can make. Anywhere: what you can do with a hammer and what's in your pockets
	"spiked_plank": {"out": "spiked_plank", "needs": {"plank": 1, "nails": 1, "cloth": 1}, "tools": ["hammer"], "note": "A length of plank, nails through the end, rag round the handle."},
	"spear": {"out": "spear", "needs": {"knife": 1, "stick": 1, "tape": 1}, "note": "A knife taped to the end of a stick. Keeps them at arm's length and then some."},
	"molotov": {"out": "molotov", "needs": {"bottle": 1, "cloth": 1}, "tools": ["jerry_fuel"], "note": "Filled from a jerry can of fuel (the can isn't used up)."},
	# --- the campfire
	"cook_meat": {"out": "meat_cooked", "needs": {"meat_raw": 1}, "station": "fire"},
	"boil_water": {"out": "water_bottle", "needs": {"water_dirty": 1}, "station": "fire", "note": "Boiled, it's safe to drink."},
	"stew": {"out": "stew", "needs": {"veg": 2, "food_can": 1, "water_bottle": 1}, "station": "fire"},
	# --- the carpenter's bench
	"saw_planks": {"out": "plank", "n": 3, "needs": {"wood": 2}, "tools": ["hacksaw"], "station": "bench", "note": "Split and sawn to boards."},
	"axe": {"out": "hatchet", "needs": {"scrap": 3, "stick": 2, "tape": 1}, "station": "bench", "note": "A head ground from scrap on a turned handle."},
	"bat": {"out": "bat", "needs": {"plank": 2}, "tools": ["knife"], "station": "bench", "note": "Shaved down from a couple of boards."},
	"kindling": {"out": "stick", "n": 6, "needs": {"plank": 1}, "tools": ["hatchet"], "station": "bench"},
	"crate_boards": {"out": "plank", "n": 2, "needs": {"wood": 1, "nails": 1}, "tools": ["hammer"], "station": "bench", "note": "Offcuts nailed up into usable boards."},
	# --- the mechanic's workstation
	"nails": {"out": "nails", "needs": {"scrap": 2}, "tools": ["hammer"], "station": "mech"},
	"tin_sheet": {"out": "tin_sheet", "needs": {"scrap": 4}, "tools": ["hammer"], "station": "mech", "note": "Panel-beaten flat."},
	"wire": {"out": "wire", "n": 2, "needs": {"scrap": 1}, "tools": ["pliers"], "station": "mech", "note": "Stripped out of old looms."},
	"torch": {"out": "torch", "needs": {"scrap": 2, "wire": 1}, "station": "mech"},
	"spanner": {"out": "spanner", "needs": {"scrap": 2}, "tools": ["gas_torch"], "station": "mech"},
	"tyre_iron": {"out": "tyre_iron", "needs": {"scrap": 3}, "tools": ["gas_torch"], "station": "mech"},
	"pipe": {"out": "pipe", "needs": {"scrap": 2, "tape": 1}, "tools": ["gas_torch"], "station": "mech", "note": "A length of steel pipe cut off, the grip taped."},
	# 0.2.121
	"post_axe": {"out": "post_axe", "needs": {"hatchet": 1, "scrap": 2, "tape": 1}, "tools": ["gas_torch", "hammer"], "station": "mech", "note": "A hatchet head with a slab of sawblade welded on, on a longer handle wrapped in tape."},
	"wrench_knife": {"out": "wrench_knife", "needs": {"wrench": 1, "knife": 1, "tape": 1}, "note": "A knife blade bound along a ring spanner: the spanner's the handle and the knuckle guard."},
	"scrap_knife": {"out": "scrap_knife", "needs": {"scrap": 1, "cloth": 1, "tape": 1}, "note": "A blade ground out of a strip of scrap on a rock, the grip wound in rag and tape."},
	# 0.2.130: Dead Island-style mods: nails (they tear), electric (they lock up), burning (they catch)
	"rebar_machete": {"out": "rebar_machete", "needs": {"scrap": 3, "tape": 1, "cloth": 1}, "tools": ["gas_torch", "hammer"], "station": "mech", "note": "A blade cut from sheet steel and hammered to an edge, a length of rebar welded on for the handle, wound in rag."},
	"barbed_wire": {"out": "barbed_wire", "needs": {"wire": 3}, "tools": ["pliers"], "note": "Fencing wire twisted with barbs: wind it round a weapon at the weapon bench."},
	# 0.2.135: the weapon bench (the mods themselves are fitted on its own screen: what each weapon takes)
	"battery_pack": {"out": "battery_pack", "needs": {"batteries": 4, "tape": 1, "wire": 1}, "tools": ["pliers"], "station": "weaponbench", "note": "Four D cells taped in a row and soldered up: as good as a drill battery for a shock pack."},
	"fuel_bottle": {"out": "fuel_bottle", "n": 2, "needs": {"bottle": 2}, "tools": ["jerry_fuel"], "station": "weaponbench", "note": "Filled from a jerry can (the can isn't used up), corked with rag. For a weapon's fuel rag."},
	"fuel_bottle_oil": {"out": "fuel_bottle", "needs": {"bottle": 1, "oil_can": 1, "cloth": 1}, "station": "weaponbench", "note": "Engine oil thinned with whatever burns. Not petrol, but it'll do for a rag."},
	"wire_strip": {"out": "wire", "n": 2, "needs": {"scrap": 1}, "tools": ["pliers"], "station": "weaponbench", "note": "Stripped out of old looms and leads."},
	"barbed_wire_fence": {"out": "barbed_wire", "n": 2, "needs": {"wire": 4, "scrap": 1}, "tools": ["pliers"], "station": "weaponbench", "note": "Barbs cut from scrap and twisted into the wire. Two coils at a time."},
	# 0.2.141 (the user couldn't find the fire mod): the mods are on the crafting list too, at the weapon bench and the
	# gunsmith's. Each goes on the melee weapon in your hands if it takes it (else the next you're carrying that does
	# and hasn't one in that slot); the weapon bench's own screen (Mod a weapon) still shows them all on the weapon
	"mod_wire": {"out": "barbed_wire", "apply": "melee_mod", "mod": "wire", "name": "Mod: barbed wire wrap", "needs": {"barbed_wire": 1, "tape": 1}, "tools": ["pliers"], "station": "weaponbench",
		"note": "Wound tight round the head and taped off. It tears: they bleed, and it hits a bit harder. EDGE slot."},
	"mod_nails": {"out": "nails", "apply": "melee_mod", "mod": "nails", "name": "Mod: nails through the head", "needs": {"nails": 1}, "tools": ["hammer"], "station": "weaponbench",
		"note": "A box of nails driven through the head. Tears, and hits a fair bit harder. Wooden weapons only. EDGE slot."},
	"mod_shock": {"out": "battery_pack", "apply": "melee_mod", "mod": "shock", "name": "Mod: shock pack (electric)", "needs": {"battery_pack": 1, "wire": 1, "tape": 1}, "tools": ["pliers"], "station": "weaponbench",
		"note": "A battery pack taped to the handle, wired to bared copper round the head. Every hit locks them up and they shake and go over. 30 hits a battery. ELEMENT slot."},
	"mod_fire": {"out": "lighter", "apply": "melee_mod", "mod": "fire", "name": "Mod: fire lighter (burning)", "needs": {"lighter": 1, "fuel_bottle": 1, "tape": 1}, "tools": ["pliers"], "station": "weaponbench",
		"note": "A flip lighter taped to the handle, a fuel line up to the head, painted in residue it keeps alight while it's in your hand. Hits burn; a third of the time they catch. 24 hits a fill. ELEMENT slot. (Lighters: kitchens, servos, caravans, zombies' pockets; fuel bottles: made here from bottles and a jerry can.)"},
	"mod_battery": {"out": "battery_pack", "apply": "melee_recharge", "mod": "shock", "name": "New battery for a shock weapon", "needs": {"battery_pack": 1}, "station": "weaponbench",
		"note": "Swaps the flat battery on your shock weapon for a fresh one: 30 hits."},
	"mod_refuel": {"out": "fuel_bottle", "apply": "melee_recharge", "mod": "fire", "name": "Refill a fire weapon", "needs": {"fuel_bottle": 1}, "station": "weaponbench",
		"note": "Tops the lighter's fuel back up: 24 hits."},
	"knuckles": {"out": "knuckles", "needs": {"scrap": 1}, "tools": ["gas_torch"], "station": "mech", "note": "Four rings cut out of plate and welded to a bar."},
	"cane_knife": {"out": "cane_knife", "needs": {"scrap": 2, "cloth": 1}, "tools": ["gas_torch"], "station": "mech", "note": "A cane cutter's knife: a heavy blade with a hook on the end, cut from sheet and ground."},
	"shovel": {"out": "shovel", "needs": {"scrap": 2, "stick": 1}, "tools": ["hammer"], "station": "farmbench", "note": "A shovel blade beaten out of scrap on a handle. Digs, and the edge bites."},
	"pitchfork": {"out": "pitchfork", "needs": {"scrap": 2, "stick": 1}, "tools": ["gas_torch"], "station": "farmbench", "note": "Four tines welded to a bar on a long handle."},
	"crowbar": {"out": "crowbar", "needs": {"scrap": 4}, "tools": ["gas_torch", "hammer"], "station": "mech"},
	"machete": {"out": "machete", "needs": {"scrap": 3, "cloth": 1}, "tools": ["gas_torch"], "station": "mech", "note": "Cut from a leaf spring, the handle wrapped in rag."},
	"sledge": {"out": "sledge", "needs": {"scrap": 6, "stick": 2}, "tools": ["gas_torch"], "station": "mech"},
	"towbar": {"out": "towbar", "needs": {"scrap": 8}, "tools": ["gas_torch", "wrench"], "station": "mech"},
	# --- the gunsmith's bench
	"gunpowder": {"out": "gunpowder", "needs": {"wood": 2, "rock": 1}, "station": "gunbench", "note": "Charcoal and what's in the shed, ground fine."},
	"ammo_12g": {"out": "ammo_12g", "n": 6, "needs": {"gunpowder": 1, "brass": 2, "scrap": 1}, "station": "gunbench"},
	"ammo_22": {"out": "ammo_22", "n": 20, "needs": {"gunpowder": 1, "brass": 2}, "station": "gunbench"},
	"ammo_303": {"out": "ammo_303", "n": 8, "needs": {"gunpowder": 1, "brass": 3}, "station": "gunbench"},
	"ammo_762": {"out": "ammo_762", "n": 8, "needs": {"gunpowder": 1, "brass": 3}, "station": "gunbench"},
	"ammo_357": {"out": "ammo_357", "n": 8, "needs": {"gunpowder": 1, "brass": 2}, "station": "gunbench"},
	"ammo_45": {"out": "ammo_45", "n": 8, "needs": {"gunpowder": 1, "brass": 2}, "station": "gunbench"},
	"ammo_9mm": {"out": "ammo_9mm", "n": 10, "needs": {"gunpowder": 1, "brass": 2}, "station": "gunbench"},
	"ammo_44": {"out": "ammo_44", "n": 8, "needs": {"gunpowder": 1, "brass": 2}, "station": "gunbench"},
	"ammo_762x39": {"out": "ammo_762x39", "n": 8, "needs": {"gunpowder": 1, "brass": 3}, "station": "gunbench"},
	"ammo_556": {"out": "ammo_556", "n": 10, "needs": {"gunpowder": 1, "brass": 3}, "station": "gunbench"},
	"ammo_3006": {"out": "ammo_3006", "n": 8, "needs": {"gunpowder": 1, "brass": 3}, "station": "gunbench"},
	"ammo_762x54": {"out": "ammo_762x54", "n": 8, "needs": {"gunpowder": 1, "brass": 3}, "station": "gunbench"},
	"ammo_4440": {"out": "ammo_4440", "n": 8, "needs": {"gunpowder": 1, "brass": 2}, "station": "gunbench"},
	# --- the farmer's potting bench
	"seeds": {"out": "seeds", "n": 3, "needs": {"veg": 1}, "tools": ["knife"], "station": "farmbench", "note": "Saved from the best of the crop, dried on the bench."},
	"preserves": {"out": "food_can", "n": 2, "needs": {"veg": 3, "scrap": 1, "water_bottle": 1}, "station": "farmbench", "note": "Bottled and sealed: it keeps."},
	"jerky": {"out": "long_life", "needs": {"meat_cooked": 2, "veg": 1}, "station": "farmbench", "note": "Dried and packed for the road."},
	"sacking": {"out": "cloth", "n": 3, "needs": {"stick": 6}, "station": "farmbench", "note": "Bark and cane fibre woven rough."},
}
## the stations, in the order the crafting window shows them: [key, name, short name]
## 0.2.141: every melee weapon, and the mods and their parts, can also be made at these (whichever bench they're
## really made at: a crowbar's a mechanic's job, but the gunsmith's and the weapon bench list it and make it too)
const MELEE_BENCHES := ["gunbench", "weaponbench"]
const MOD_PARTS := {"barbed_wire": true, "battery_pack": true, "fuel_bottle": true, "lighter": true}
static func melee_recipe(rc: Dictionary) -> bool:
	if str(rc.get("apply", "")).begins_with("melee_"): return true
	var o := str(rc.get("out", ""))
	if rc.has("apply"): return false
	return Melee.is_weapon(o) or MOD_PARTS.has(o)
## is this recipe on that station's tab
static func listed_at(id: String, st: String) -> bool:
	var rc: Dictionary = RECIPES[id]
	if str(rc.get("station", "")) == st: return true
	return st in MELEE_BENCHES and melee_recipe(rc)
const STATIONS := [["", "Anywhere", "ANYWHERE"], ["fire", "a lit campfire", "CAMPFIRE"], ["bench", "a carpenter's bench", "CARPENTER"],
	["mech", "a mechanic's workstation", "MECHANIC"], ["gunbench", "a gunsmith's bench", "GUNSMITH"], ["farmbench", "a farmer's potting bench", "FARMER"],
	["weaponbench", "a weapon bench", "WEAPONS"]]
const GUN_AMMO := {"enfield": "ammo_303", "slr": "ammo_762", "python": "ammo_357", "sawnoff": "ammo_12g", "dbshotgun": "ammo_12g", "rem870": "ammo_12g", "hunter": "ammo_762", "magnum45": "ammo_45",
	"ruger1022": "ammo_22", "lever": "ammo_44", "glock": "ammo_9mm", "sks": "ammo_762x39",
	"ak47": "ammo_762x39", "ar15": "ammo_556", "mini14": "ammo_556", "garand": "ammo_3006", "mosin": "ammo_762x54", "win1873": "ammo_4440",
	"mp5": "ammo_9mm", "thompson": "ammo_45", "m1911": "ammo_45", "deagle": "ammo_44"}
const KIND_COL := {"strap": Color(0.9, 0.45, 0.1), "gun": Color(0.32, 0.3, 0.26), "ammo": Color(0.55, 0.45, 0.18), "med": Color(0.6, 0.18, 0.16), "food": Color(0.35, 0.45, 0.2),
	"clothing": Color(0.22, 0.32, 0.45), "pack": Color(0.3, 0.36, 0.22), "misc": Color(0.36, 0.33, 0.3)}

# what's in each kind of container prop (keys are Forge prop keys); [item, chance, min, max]
const LOOT := {
	"ammo": [["ammo_303", 0.6, 10, 30], ["ammo_762", 0.5, 10, 40], ["ammo_357", 0.5, 6, 36], ["ammo_45", 0.4, 6, 30], ["ammo_12g", 0.6, 6, 20], ["ammo_12g", 0.3, 4, 12],
		["ammo_22", 0.6, 25, 100], ["ammo_9mm", 0.4, 10, 50], ["ammo_44", 0.3, 6, 24], ["ammo_762x39", 0.25, 10, 30],
		["ammo_556", 0.3, 10, 40], ["ammo_3006", 0.2, 8, 24], ["ammo_762x54", 0.2, 5, 20], ["ammo_4440", 0.2, 6, 24]],
	"medical": [["bandage", 0.95, 2, 8], ["bandage", 0.4, 1, 5], ["medkit", 0.35, 1, 1]],
	"food": [["water_bottle", 0.5, 1, 2], ["food_can", 0.8, 1, 4], ["long_life", 0.5, 1, 2], ["thermos", 0.25, 1, 1]],
	"tools": [["battery_pack", 0.2, 1, 1], ["barbed_wire", 0.08, 1, 1], ["pliers", 0.2, 1, 1], ["pickaxe", 0.06, 1, 1], ["barbed_wire", 0.15, 1, 1], ["shovel", 0.12, 1, 1], ["pipe", 0.12, 1, 1], ["car_battery", 0.1, 1, 1], ["tyre_iron", 0.3, 1, 1], ["pipe_wrench", 0.25, 1, 1], ["crowbar", 0.2, 1, 1], ["scrap", 0.5, 1, 3], ["wire", 0.3, 1, 2], ["tape", 0.3, 1, 1], ["hammer", 0.3, 1, 1], ["nails", 0.3, 1, 2], ["wrench", 0.6, 1, 1], ["oil_can", 0.5, 1, 2], ["torch", 0.3, 1, 1], ["radio", 0.15, 1, 1]],
	"crate": [["batteries", 0.2, 1, 4], ["baseball_bat", 0.04, 1, 1], ["barbed_wire", 0.08, 1, 1], ["water_bottle", 0.4, 1, 2], ["machete", 0.05, 1, 1], ["scrap", 0.3, 1, 3], ["cloth", 0.3, 1, 3], ["food_can", 0.5, 1, 4], ["bandage", 0.4, 1, 4], ["ammo_12g", 0.3, 4, 12], ["ammo_303", 0.25, 5, 20], ["ammo_45", 0.15, 4, 12], ["gun_magnum45", 0.03, 1, 1], ["shirt_flanno", 0.2, 1, 1],
		["pants_cargo", 0.15, 1, 1], ["jacket_army", 0.08, 1, 1], ["pack_small", 0.1, 1, 1], ["binoculars", 0.08, 1, 1], ["torch", 0.15, 1, 1]],
	"military": [["batteries", 0.4, 2, 6], ["battery_pack", 0.1, 1, 1], ["tomahawk", 0.1, 1, 1], ["baton", 0.12, 1, 1], ["katana", 0.02, 1, 1], ["machete", 0.25, 1, 1], ["kukri", 0.12, 1, 1], ["knuckles", 0.08, 1, 1], ["water_bottle", 0.5, 1, 3], ["gunpowder", 0.5, 1, 3], ["brass", 0.5, 4, 10], ["ammo_762", 0.7, 15, 40], ["ammo_303", 0.5, 10, 30], ["gun_slr", 0.12, 1, 1], ["gun_enfield", 0.12, 1, 1], ["gun_hunter", 0.08, 1, 1], ["jacket_army", 0.3, 1, 1],
		["pack_large", 0.12, 1, 1], ["medkit", 0.25, 1, 1], ["long_life", 0.5, 1, 2], ["gas_mask", 0.2, 1, 1], ["gun_sks", 0.08, 1, 1], ["ammo_762x39", 0.4, 10, 30]],
	"fuel": [["fuel_bottle", 0.4, 1, 2], ["jerry_fuel", 0.9, 1, 1]],
	# 0.2.93: an air drop's crate: the army's resupply
	"airdrop": [["ammo_762", 0.85, 30, 80], ["ammo_303", 0.5, 20, 50], ["ammo_12g", 0.45, 12, 30], ["ammo_9mm", 0.4, 20, 50],
		["gun_slr", 0.35, 1, 1], ["gun_sks", 0.2, 1, 1], ["gun_rem870", 0.2, 1, 1], ["gun_glock", 0.25, 1, 1], ["gun_ar15", 0.15, 1, 1], ["gun_garand", 0.1, 1, 1], ["gun_thompson", 0.06, 1, 1], ["gun_ak47", 0.1, 1, 1], ["ammo_556", 0.3, 20, 60], ["ammo_3006", 0.2, 8, 24],
		["medkit", 0.8, 1, 3], ["bandage", 0.8, 2, 6], ["long_life", 0.9, 2, 6], ["food_can", 0.6, 2, 5],
		["water_bottle", 0.9, 2, 6], ["torch", 0.4, 1, 1], ["pack_large", 0.2, 1, 1], ["jacket_army", 0.25, 1, 1], ["gas_mask", 0.2, 1, 1]],
	"planks": [["barbed_wire", 0.1, 1, 1], ["barbed_wire", 0.15, 1, 1], ["tin_sheet", 0.4, 1, 3], ["brick", 0.3, 4, 12], ["plank", 1.0, 2, 6], ["nails", 0.25, 1, 1]],
	"none": [],
	# on the dead: what people had on them when it happened (pockets, a belt, a bag)
	# car parts stores, mechanics' shelves, wrecks (0.2.49)
	"carparts": [["batteries", 0.15, 1, 4], ["fuel_bottle", 0.1, 1, 1], ["towbar", 0.25, 1, 1], ["laptop", 0.1, 1, 1], ["strap_250", 0.3, 1, 2], ["strap_2t", 0.2, 1, 1], ["ratchet", 0.25, 1, 1], ["car_battery", 0.4, 1, 1], ["oil_can", 0.7, 1, 3], ["tyre_iron", 0.35, 1, 1], ["wrench", 0.4, 1, 1], ["pipe_wrench", 0.2, 1, 1],
		["tape", 0.5, 1, 2], ["wire", 0.5, 1, 3], ["scrap", 0.5, 1, 4], ["jerry_fuel", 0.12, 1, 1], ["torch", 0.25, 1, 1], ["crowbar", 0.12, 1, 1]],
	"engine_parts": [],          # filled from EngineKit by roll_loot (0.2.55)
	"wreck": [["scrap", 0.9, 2, 6], ["wire", 0.5, 1, 3], ["car_battery", 0.2, 1, 1], ["oil_can", 0.25, 1, 1], ["cloth", 0.3, 1, 2], ["tyre_iron", 0.15, 1, 1], ["jerry_fuel", 0.05, 1, 1]],
	# caravans: holidays interrupted
	"caravan": [["batteries", 0.3, 1, 4], ["fuel_bottle", 0.1, 1, 1], ["baseball_bat", 0.05, 1, 1], ["tomahawk", 0.04, 1, 1], ["food_can", 0.6, 1, 3], ["long_life", 0.4, 1, 2], ["water_bottle", 0.6, 1, 3], ["soft_drink", 0.5, 1, 4], ["lighter", 0.4, 1, 1],
		["torch", 0.35, 1, 1], ["rope", 0.3, 1, 1], ["bandage", 0.35, 1, 2], ["cloth", 0.4, 1, 3], ["knife", 0.2, 1, 1], ["car_key", 0.2, 1, 1],
		["radio", 0.08, 1, 1], ["jerry_fuel", 0.08, 1, 1], ["seeds", 0.05, 1, 2]],
	"zombie": [["nail_bat", 0.01, 1, 1], ["cloth", 0.6, 1, 2], ["lighter", 0.18, 1, 1], ["car_key", 0.07, 1, 1], ["bandage", 0.12, 1, 2], ["soft_drink", 0.08, 1, 1],
		["water_bottle", 0.06, 1, 1], ["food_can", 0.04, 1, 1], ["long_life", 0.04, 1, 1], ["torch", 0.04, 1, 1], ["knife", 0.04, 1, 1], ["tape", 0.03, 1, 1],
		["ammo_12g", 0.02, 2, 6], ["ammo_357", 0.015, 2, 6], ["radio", 0.01, 1, 1], ["seeds", 0.03, 1, 3]],
	"scav": [["nail_baseball", 0.04, 1, 1], ["nail_bat", 0.04, 1, 1], ["fuel_bottle", 0.15, 1, 1], ["batteries", 0.2, 1, 3], ["barbed_wire", 0.06, 1, 1], ["rebar_machete", 0.05, 1, 1], ["baseball_bat", 0.05, 1, 1], ["cleaver", 0.04, 1, 1], ["gun_mount", 0.01, 1, 1], ["cloth", 0.5, 1, 3], ["lighter", 0.35, 1, 1], ["bandage", 0.35, 1, 3], ["water_bottle", 0.3, 1, 1], ["food_can", 0.25, 1, 2],
		["knife", 0.15, 1, 1], ["tape", 0.15, 1, 1], ["scrap", 0.2, 1, 2], ["gunpowder", 0.1, 1, 2], ["brass", 0.15, 2, 6], ["car_key", 0.1, 1, 1], ["flint", 0.08, 1, 1]],
	# house and shed furniture
	"kitchen": [["batteries", 0.3, 1, 4], ["bottle", 0.4, 1, 2], ["cleaver", 0.22, 1, 1], ["frying_pan", 0.25, 1, 1], ["lighter", 0.3, 1, 1], ["car_key", 0.18, 1, 1], ["knife", 0.5, 1, 1], ["bottle", 0.4, 1, 2], ["water_bottle", 0.35, 1, 2], ["tape", 0.08, 1, 1], ["food_can", 0.7, 1, 3], ["long_life", 0.3, 1, 1], ["thermos", 0.15, 1, 1], ["torch", 0.08, 1, 1], ["bandage", 0.1, 1, 2]],
	"fridge": [["meat_raw", 0.2, 1, 2], ["water_bottle", 0.6, 1, 3], ["soft_drink", 0.6, 1, 4], ["food_can", 0.35, 1, 2], ["thermos", 0.12, 1, 1], ["long_life", 0.1, 1, 1]],
	"pantry": [["water_bottle", 0.4, 1, 2], ["soft_drink", 0.4, 1, 3], ["food_can", 0.8, 1, 4], ["long_life", 0.45, 1, 2], ["oil_can", 0.1, 1, 1], ["torch", 0.06, 1, 1]],
	"bathroom": [["bandage", 0.75, 1, 4], ["medkit", 0.1, 1, 1], ["bandage", 0.2, 1, 2]],
	"wardrobe": [["baseball_bat", 0.07, 1, 1], ["katana", 0.006, 1, 1], ["shoes_leather", 0.25, 1, 1], ["hat_fedora", 0.1, 1, 1], ["hat_cap", 0.3, 1, 1], ["hat_bucket", 0.15, 1, 1], ["hat_beanie", 0.15, 1, 1], ["shirt_polo", 0.3, 1, 1], ["shorts_board", 0.25, 1, 1], ["overalls", 0.08, 1, 1], ["bat", 0.08, 1, 1], ["cloth", 0.6, 1, 4], ["shirt_flanno", 0.5, 1, 1], ["pants_jeans", 0.5, 1, 1], ["shirt_tee", 0.6, 1, 2], ["shirt_singlet", 0.3, 1, 1], ["hoodie", 0.3, 1, 1], ["shorts_stubbies", 0.4, 1, 1], ["pants_trackies", 0.3, 1, 1], ["shirt_drill", 0.2, 1, 1], ["shoes_runners", 0.25, 1, 1], ["thongs", 0.3, 1, 1], ["boots_work", 0.15, 1, 1], ["shirt_work", 0.3, 1, 1], ["pants_cargo", 0.22, 1, 1], ["jacket_army", 0.08, 1, 1],
		["boots_rubber", 0.2, 1, 1], ["pack_small", 0.1, 1, 1], ["gun_dbshotgun", 0.02, 1, 1]],
	"drawers": [["batteries", 0.25, 1, 4], ["shirt_tee", 0.4, 1, 2], ["hat_beanie", 0.1, 1, 1], ["shirt_polo", 0.15, 1, 1], ["shirt_singlet", 0.2, 1, 1], ["shorts_stubbies", 0.2, 1, 1],["lighter", 0.15, 1, 1], ["car_key", 0.15, 1, 1], ["cloth", 0.4, 1, 3], ["tape", 0.12, 1, 1], ["shirt_flanno", 0.3, 1, 1], ["pants_jeans", 0.25, 1, 1], ["torch", 0.2, 1, 1], ["binoculars", 0.05, 1, 1], ["ammo_357", 0.1, 6, 18], ["radio", 0.05, 1, 1], ["bandage", 0.15, 1, 2]],
	"nightstand": [["batteries", 0.2, 1, 2], ["car_key", 0.15, 1, 1], ["torch", 0.3, 1, 1], ["bandage", 0.3, 1, 2], ["ammo_357", 0.12, 6, 12], ["ammo_45", 0.1, 6, 12], ["gun_python", 0.03, 1, 1], ["gun_magnum45", 0.02, 1, 1], ["gun_glock", 0.02, 1, 1], ["ammo_9mm", 0.08, 6, 17]],
	"bookshelf": [["binoculars", 0.1, 1, 1], ["radio", 0.08, 1, 1], ["torch", 0.1, 1, 1], ["bandage", 0.1, 1, 1]],
	"office": [["laptop", 0.15, 1, 1], ["car_key", 0.2, 1, 1], ["radio", 0.3, 1, 1], ["torch", 0.3, 1, 1], ["binoculars", 0.1, 1, 1], ["thermos", 0.2, 1, 1], ["ammo_45", 0.05, 4, 12]],
	"shed_shelf": [["battery_pack", 0.15, 1, 1], ["fuel_bottle", 0.15, 1, 1], ["batteries", 0.2, 1, 4], ["sickle", 0.12, 1, 1], ["pickaxe", 0.07, 1, 1], ["barbed_wire", 0.25, 1, 1], ["tomahawk", 0.05, 1, 1], ["baseball_bat", 0.05, 1, 1], ["shovel", 0.15, 1, 1], ["fire_axe", 0.04, 1, 1], ["frying_pan", 0.06, 1, 1], ["pitchfork", 0.08, 1, 1], ["golf_club", 0.06, 1, 1], ["overalls", 0.12, 1, 1], ["boots_work", 0.12, 1, 1], ["shirt_drill", 0.1, 1, 1], ["strap_250", 0.3, 1, 2], ["strap_2t", 0.15, 1, 1], ["spanner", 0.15, 1, 1], ["pliers", 0.15, 1, 1], ["screwdriver", 0.2, 1, 1], ["hacksaw", 0.12, 1, 1], ["hatchet", 0.2, 1, 1], ["flint", 0.08, 1, 1], ["lighter", 0.12, 1, 1], ["seeds", 0.15, 1, 4], ["machete", 0.12, 1, 1], ["crowbar", 0.15, 1, 1], ["sledge", 0.06, 1, 1], ["bottle", 0.3, 1, 3], ["scrap", 0.5, 1, 4], ["wire", 0.3, 1, 2], ["brick", 0.2, 2, 8], ["tin_sheet", 0.2, 1, 2], ["gunpowder", 0.12, 1, 2], ["tape", 0.3, 1, 1], ["hammer", 0.15, 1, 1], ["nails", 0.3, 1, 2], ["plank", 0.2, 1, 3], ["oil_can", 0.5, 1, 2], ["wrench", 0.35, 1, 1], ["jerry_fuel", 0.15, 1, 1], ["torch", 0.15, 1, 1], ["ammo_12g", 0.15, 4, 12], ["ammo_303", 0.08, 5, 15], ["boots_rubber", 0.1, 1, 1], ["gun_ruger1022", 0.03, 1, 1], ["ammo_22", 0.15, 20, 50], ["gun_mini14", 0.015, 1, 1], ["gun_win1873", 0.015, 1, 1], ["ammo_556", 0.06, 10, 30]],
	"workbench": [["battery_pack", 0.25, 1, 1], ["fuel_bottle", 0.12, 1, 1], ["batteries", 0.25, 1, 4], ["pliers", 0.2, 1, 1], ["barbed_wire", 0.12, 1, 1], ["tomahawk", 0.04, 1, 1], ["strap_250", 0.25, 1, 2], ["strap_2t", 0.15, 1, 1], ["ratchet", 0.3, 1, 1], ["spanner", 0.3, 1, 1], ["multigrips", 0.2, 1, 1], ["car_battery", 0.25, 1, 1], ["car_key", 0.15, 1, 1], ["wire", 0.4, 1, 3], ["tyre_iron", 0.3, 1, 1], ["pipe_wrench", 0.25, 1, 1], ["scrap", 0.6, 1, 4], ["wire", 0.3, 1, 2], ["brass", 0.25, 2, 8], ["gunpowder", 0.2, 1, 2], ["tape", 0.35, 1, 1], ["hammer", 0.3, 1, 1], ["nails", 0.35, 1, 2], ["wrench", 0.6, 1, 1], ["oil_can", 0.3, 1, 1], ["torch", 0.2, 1, 1], ["radio", 0.05, 1, 1]],
	"laundry": [["cloth", 0.7, 2, 5], ["shirt_tee", 0.4, 1, 2], ["shorts_stubbies", 0.25, 1, 1], ["shirt_singlet", 0.25, 1, 1], ["shirt_drill", 0.2, 1, 1], ["tape", 0.25, 1, 1], ["bandage", 0.2, 1, 2], ["boots_rubber", 0.2, 1, 1], ["gas_mask", 0.05, 1, 1], ["shirt_work", 0.25, 1, 1]],
	"servo_shelf": [["batteries", 0.45, 2, 6], ["fuel_bottle", 0.15, 1, 1], ["lighter", 0.3, 1, 1], ["lighter", 0.6, 1, 2], ["car_battery", 0.3, 1, 1], ["oil_can", 0.6, 1, 2], ["wire", 0.3, 1, 2], ["soft_drink", 0.8, 1, 5], ["water_bottle", 0.7, 1, 3], ["tyre_iron", 0.2, 1, 1], ["tape", 0.2, 1, 1], ["torch", 0.1, 1, 1], ["food_can", 0.6, 1, 4], ["long_life", 0.35, 1, 2], ["oil_can", 0.5, 1, 2], ["torch", 0.15, 1, 1], ["bandage", 0.25, 1, 3], ["jerry_fuel", 0.1, 1, 1], ["thermos", 0.1, 1, 1]],
	# the mall
	"super": [["batteries", 0.5, 2, 8], ["water_bottle", 0.7, 1, 3], ["soft_drink", 0.7, 2, 6], ["food_can", 0.85, 1, 4], ["long_life", 0.55, 1, 3], ["food_can", 0.5, 1, 3], ["bandage", 0.15, 1, 3], ["tape", 0.1, 1, 1], ["thermos", 0.08, 1, 1]],
	"security": [["shock_baton", 0.05, 1, 1], ["batteries", 0.5, 2, 6], ["battery_pack", 0.08, 1, 1], ["baton", 0.45, 1, 1], ["baseball_bat", 0.15, 1, 1], ["gun_mount", 0.03, 1, 1], ["car_key", 0.3, 1, 1], ["bat", 0.3, 1, 1], ["water_bottle", 0.4, 1, 2], ["torch", 0.6, 1, 1], ["radio", 0.5, 1, 1], ["ammo_45", 0.35, 6, 18], ["gun_magnum45", 0.12, 1, 1], ["bandage", 0.4, 1, 4], ["binoculars", 0.1, 1, 1], ["gun_glock", 0.12, 1, 1], ["ammo_9mm", 0.35, 10, 34], ["gun_m1911", 0.1, 1, 1], ["gun_mp5", 0.04, 1, 1]],
	# main-street shops
	"chemist": [["bandage", 0.9, 2, 8], ["bandage", 0.5, 1, 5], ["medkit", 0.3, 1, 1], ["thermos", 0.05, 1, 1]],
	"hardware": [["battery_pack", 0.3, 1, 1], ["batteries", 0.5, 2, 8], ["barbed_wire", 0.2, 1, 1], ["pickaxe", 0.15, 1, 1], ["sickle", 0.12, 1, 1], ["tomahawk", 0.08, 1, 1], ["barbed_wire", 0.35, 1, 2], ["baseball_bat", 0.06, 1, 1], ["shovel", 0.3, 1, 1], ["fire_axe", 0.1, 1, 1], ["kukri", 0.06, 1, 1], ["pitchfork", 0.15, 1, 1], ["pipe", 0.2, 1, 1], ["towbar", 0.12, 1, 1], ["boots_work", 0.25, 1, 1], ["shirt_work", 0.2, 1, 1], ["boots_rubber", 0.15, 1, 1], ["strap_250", 0.6, 1, 4], ["strap_2t", 0.35, 1, 2], ["ratchet", 0.3, 1, 1], ["spanner", 0.3, 1, 1], ["pliers", 0.3, 1, 1], ["multigrips", 0.25, 1, 1], ["screwdriver", 0.35, 1, 1], ["hacksaw", 0.25, 1, 1], ["bolt_cutters", 0.12, 1, 1], ["tape_measure", 0.3, 1, 1], ["gas_torch", 0.15, 1, 1], ["hand_drill", 0.1, 1, 1], ["car_battery", 0.3, 1, 1], ["seeds", 0.4, 2, 6], ["lighter", 0.3, 1, 2], ["hatchet", 0.35, 1, 1], ["crowbar", 0.35, 1, 1], ["sledge", 0.15, 1, 1], ["machete", 0.2, 1, 1], ["pipe_wrench", 0.3, 1, 1], ["scrap", 0.6, 2, 6], ["wire", 0.5, 1, 3], ["tin_sheet", 0.4, 1, 3], ["brick", 0.4, 4, 12], ["rope", 0.3, 1, 2], ["tape", 0.5, 1, 2], ["hammer", 0.35, 1, 1], ["nails", 0.55, 1, 3], ["plank", 0.35, 1, 4], ["wrench", 0.35, 1, 1], ["torch", 0.3, 1, 1], ["oil_can", 0.3, 1, 2], ["jerry_fuel", 0.08, 1, 1]],
	"grocer": [["water_bottle", 0.8, 1, 3], ["soft_drink", 0.8, 2, 6], ["food_can", 0.9, 1, 4], ["long_life", 0.5, 1, 2], ["food_can", 0.4, 1, 3], ["thermos", 0.1, 1, 1]],
	"newsagent": [["batteries", 0.35, 1, 4], ["radio", 0.2, 1, 1], ["torch", 0.3, 1, 1], ["tape", 0.3, 1, 1], ["binoculars", 0.08, 1, 1], ["thermos", 0.1, 1, 1]],
	"clothes": [["cloth", 0.7, 2, 6], ["hat_cap", 0.4, 1, 2], ["hat_bucket", 0.3, 1, 1], ["hat_beanie", 0.3, 1, 1], ["shirt_polo", 0.4, 1, 1], ["shorts_board", 0.4, 1, 1], ["shirt_flanno", 0.5, 1, 1], ["pants_jeans", 0.45, 1, 1], ["shirt_tee", 0.6, 1, 3], ["hoodie", 0.4, 1, 1], ["shorts_stubbies", 0.4, 1, 2], ["pants_trackies", 0.35, 1, 1], ["shoes_runners", 0.4, 1, 1], ["thongs", 0.4, 1, 2], ["shirt_singlet", 0.3, 1, 2], ["shirt_work", 0.35, 1, 1], ["pants_cargo", 0.3, 1, 1], ["jacket_army", 0.12, 1, 1],
		["boots_rubber", 0.25, 1, 1], ["pack_small", 0.15, 1, 1], ["gas_mask", 0.03, 1, 1]],
	"sports": [["baseball_bat", 0.25, 1, 1], ["golf_club", 0.4, 1, 1], ["bat", 0.6, 1, 1], ["knife", 0.4, 1, 1], ["machete", 0.15, 1, 1], ["water_bottle", 0.4, 1, 2], ["gunpowder", 0.5, 1, 3], ["brass", 0.5, 3, 10], ["ammo_12g", 0.55, 6, 20], ["ammo_303", 0.3, 5, 20], ["ammo_762", 0.15, 5, 20], ["binoculars", 0.25, 1, 1], ["pack_small", 0.3, 1, 1], ["pack_large", 0.06, 1, 1],
		["torch", 0.3, 1, 1], ["boots_rubber", 0.2, 1, 1], ["gun_rem870", 0.04, 1, 1], ["gun_hunter", 0.03, 1, 1], ["gun_ruger1022", 0.05, 1, 1], ["gun_lever", 0.03, 1, 1], ["ammo_22", 0.3, 25, 100], ["ammo_44", 0.15, 6, 20]],
	"general": [["batteries", 0.4, 2, 6], ["water_bottle", 0.5, 1, 2], ["lighter", 0.3, 1, 1], ["soft_drink", 0.5, 1, 4], ["bat", 0.1, 1, 1], ["cloth", 0.4, 1, 3], ["wire", 0.2, 1, 2], ["food_can", 0.6, 1, 3], ["tape", 0.25, 1, 1], ["torch", 0.2, 1, 1], ["bandage", 0.3, 1, 3], ["oil_can", 0.2, 1, 1], ["long_life", 0.25, 1, 1], ["nails", 0.1, 1, 1]],
	"pub": [["bottle", 0.9, 2, 3], ["soft_drink", 0.6, 1, 4], ["water_bottle", 0.4, 1, 2], ["food_can", 0.4, 1, 2], ["thermos", 0.2, 1, 1], ["long_life", 0.2, 1, 1], ["ammo_12g", 0.08, 4, 10]],
	"till": [["car_key", 0.1, 1, 1], ["bandage", 0.2, 1, 2], ["torch", 0.2, 1, 1], ["tape", 0.15, 1, 1], ["radio", 0.06, 1, 1], ["ammo_45", 0.04, 4, 10]],
	"bank": [["ammo_45", 0.4, 6, 24], ["ammo_357", 0.35, 6, 24], ["gun_python", 0.12, 1, 1], ["gun_magnum45", 0.1, 1, 1], ["radio", 0.2, 1, 1], ["torch", 0.2, 1, 1], ["ammo_9mm", 0.3, 10, 34]],
	"rack": [["scrap", 0.4, 1, 4], ["food_can", 0.4, 1, 4], ["long_life", 0.3, 1, 2], ["ammo_762", 0.08, 10, 30], ["jerry_fuel", 0.12, 1, 1], ["pack_small", 0.06, 1, 1], ["oil_can", 0.3, 1, 2]],
}
# which Forge props are containers, the loot table, and the grid size inside
const CONTAINERS := {
	"ammo": ["ammo", [4, 3]], "ammo_box": ["ammo", [4, 3]],
	"medical_box": ["medical", [4, 3]],
	"crate": ["crate", [6, 4]], "wcrate": ["crate", [6, 4]], "mcrate": ["crate", [6, 5]], "wooden_crate_01": ["crate", [6, 4]], "wooden_crate_02": ["crate", [6, 4]],
	"plastic_crate_01": ["crate", [5, 3]], "cardboard_box_01": ["food", [4, 3]],
	"airdrop": ["airdrop", [9, 5]], "old_military_crate": ["military", [8, 4]], "wooden_military_crate": ["military", [8, 4]],
	"toolbox": ["tools", [5, 3]], "htoolbox": ["tools", [4, 2]], "metal_toolbox": ["tools", [5, 3]], "metal_tool_chest": ["tools", [6, 5]], "tool_cart": ["tools", [6, 4]],
	"cabinet": ["crate", [5, 6]], "vintage_cabinet_01": ["food", [5, 5]], "steel_frame_shelves_01": ["crate", [8, 6]], "worn_metal_rack": ["crate", [8, 6]],
	"metal_trash_can": ["food", [4, 4]], "trashbag": ["food", [3, 3]], "pack": ["crate", [5, 6]],
	"jerry": ["fuel", [2, 3]], "metal_jerrycan": ["fuel", [2, 3]],
	"tools": ["tools", [5, 3]], "kitchen": ["kitchen", [6, 3]], "fridge": ["fridge", [4, 5]], "pantry": ["pantry", [5, 4]],
	"bathroom": ["bathroom", [4, 3]], "wardrobe": ["wardrobe", [6, 6]], "drawers": ["drawers", [5, 4]], "nightstand": ["nightstand", [3, 2]],
	"bookshelf": ["bookshelf", [6, 3]], "office": ["office", [5, 3]], "shed_shelf": ["shed_shelf", [7, 4]], "workbench": ["workbench", [6, 2]],
	"laundry": ["laundry", [4, 3]], "rack": ["rack", [8, 5]], "servo_shelf": ["servo_shelf", [7, 4]], "planks": ["planks", [8, 3]],
	"chemist": ["chemist", [7, 4]], "hardware": ["hardware", [8, 4]], "grocer": ["grocer", [7, 4]], "newsagent": ["newsagent", [6, 4]],
	"clothes": ["clothes", [7, 5]], "sports": ["sports", [8, 4]], "general": ["general", [7, 4]], "pub": ["pub", [6, 3]], "till": ["till", [4, 2]],
	"bank": ["bank", [5, 4]], "super": ["super", [8, 4]], "security": ["security", [6, 4]],
	"zombie": ["zombie", [7, 4]], "scav": ["scav", [7, 4]],
	"carparts": ["carparts", [7, 4]], "wreck": ["wreck", [6, 4]], "caravan": ["caravan", [7, 5]],
	"car_boot": ["none", [7, 4]], "car_wagon": ["none", [8, 5]], "car_tray": ["none", [10, 5]],
}
# small enough to pick up and carry (middle mouse) in survival, by Forge key prefix match or mass
const CARRY_MAX_KG := 45.0

static func def(id: String) -> Dictionary:
	if DEFS.has(id): return DEFS[id]
	var k := EngineKit.item_def(id)              # engine kit parts (0.2.55)
	if not k.is_empty(): return k
	var t := TrayGen.item_def(id)                # trays, canopies, tubs (0.2.55)
	if not t.is_empty(): return t
	return {"name": id, "w": 1, "h": 1, "stack": 1, "kind": "misc"}

static func stack(id: String, n := 1, data := {}) -> Dictionary:
	return {"id": id, "n": n, "x": 0, "y": 0, "r": false, "data": data.duplicate(true)}

static func size_of(s: Dictionary) -> Vector2i:
	var d := def(s.id)
	return Vector2i(d.h, d.w) if s.get("r", false) else Vector2i(d.w, d.h)

## A new item as it'd come out of a box: guns partly loaded, clothes and bags empty
static func fresh(id: String, n := 1) -> Dictionary:
	var d := def(id)
	var s := stack(id, n)
	if d.kind == "gun":
		s.data["ammo"] = randi_range(0, int(Gun.DEFS[d.gun].mag))
	if d.has("grid"):
		s.data["grid"] = new_grid(d.grid[0], d.grid[1])
	if id == "car_key": s.data["cut"] = randi() % 3          # one key in three fits any one car
	if Outfit.LOOKS.has(id) or Outfit.MH_ITEMS.has(id): s.data["v"] = randi() % 7     # which colour / cut it is
	if id == "car_battery": s.data["charge"] = randf_range(40.0, 100.0)
	return s

static func new_grid(w: int, h: int) -> Dictionary:
	return {"w": w, "h": h, "items": []}

static func roll_loot(table: String, rng: RandomNumberGenerator) -> Array:
	var out: Array = []
	# engine kit parts: on mechanics' and wreckers' shelves, workbenches, sheds and in wrecks (0.2.55)
	var ep := {"carparts": 0.45, "workbench": 0.25, "shed_shelf": 0.12, "wreck": 0.3, "hardware": 0.08, "servo_shelf": 0.1}
	if ep.has(table) and rng.randf() < float(ep[table]):
		out.append(fresh(_engine_part(rng), 1))
	for e in LOOT.get(table, []):
		if rng.randf() < float(e[1]):
			out.append(fresh(e[0], rng.randi_range(int(e[2]), int(e[3]))))
	if out.is_empty() and LOOT.has(table):
		var e: Array = LOOT[table][0]
		out.append(fresh(e[0], rng.randi_range(int(e[2]), int(e[3]))))
	return out

## A loose engine part, weighted toward the small stuff (blocks are rare: they're mostly in cars)
static func _engine_part(rng: RandomNumberGenerator) -> String:
	var r := rng.randf()
	if r < 0.16: return "alternator"
	if r < 0.28: return "ign_dizzy"
	if r < 0.38: return EngineKit.fuel_id(["carby", "carby", "tb", "mech", "epump"][rng.randi() % 5])
	if r < 0.50: return EngineKit.ecu_id(rng.randf() < 0.35, [3, 4, 4, 6, 6, 8][rng.randi() % 6])
	if r < 0.62: return EngineKit.exhaust_id([3, 4, 4, 6][rng.randi() % 4])
	if r < 0.72: return EngineKit.intake_id(["i3", "i4", "i6", "v6", "v8"][rng.randi() % 5])
	if r < 0.92: return EngineKit.head_id([3, 4, 4, 6][rng.randi() % 4], ["flat", "push", "push", "sohc", "dohc"][rng.randi() % 5], ["lo", "med", "med", "hi"][rng.randi() % 4])
	if r < 0.97: return "laptop"
	return EngineKit.block_id(["i3", "i4", "i6", "v6", "v8"][rng.randi() % 5], rng.randf() < 0.4)
