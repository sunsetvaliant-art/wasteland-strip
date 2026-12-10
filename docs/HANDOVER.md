# Wasteland Strip: handover for a new session

Written 2026-11-13 (Fri evening, Perth time). Read this first, then `README.md`, `docs/DESIGN_0.3.md` and
`updates/manifest.json` in the repo. Nothing here is a guess unless it says UNVERIFIED.

## 1. What it is
- Open-world survival + car-building game in Godot 4.7.2 (Terrain3D 1.1, Jolt physics, Windows only). DayZ-like, no
  fantasy: real Tweed Valley terrain (Uki to Kingscliff, now north past the NSW/QLD border), overgrown green
  post-apocalypse, own fictional universe with fictional town names, 80s-era guns, zombies, scavs, base building.
- Repo: https://github.com/sunsetvaliant-art/wasteland-strip (public). Current version **0.2.40** (patch 0040).
- Players get it via a launcher that downloads `updates/patch_0.2.0_####.pck` files listed in `updates/manifest.json`.
  Full base build is 0.2.0 (released 2026-11-05).
- The user plays on a Windows PC with a GTX 1650 Ti. Performance matters (Sunnyvale mall was 28 fps before the
  patch-0025 optimisation). He tests by playing and sending back what he sees; he is the bottleneck, so work in
  big chunks and self-test before handing over.

## 2. How we work (from the user)
- Wants big updates in one go, split across sessions only to save tokens. Don't re-ask decided things (section 5).
- Reports bugs in batches, often with F9 bug reports / crash logs (`%APPDATA%\Godot\app_userdata\Wasteland\logs\`).
- Likes the build order he sets himself and a master to-do list kept visible.
- Earlier commits are co-authored "Claude Fable 5.2"; the release tooling expects that workflow.

## 3. Bootstrap a fresh workspace (what I verified on 2026-11-13)
The sandbox is wiped between sessions. Scripts in `tools/` hard-code these paths:
`/home/claude/godot/Godot_v4.7.2-stable_linux.x86_64` (engine), `/home/claude/game` (working copy, where you edit
and test), `/home/claude/wasteland-strip` (git clone used only to publish).

1. Engine (VERIFIED, 78 MB, works through the proxy):
   `mkdir -p /home/claude/godot && cd /home/claude/godot && curl -sSL -o g.zip https://github.com/godotengine/godot-builds/releases/download/4.7.2-stable/Godot_v4.7.2-stable_linux.x86_64.zip && unzip -qo g.zip && chmod +x Godot_v4.7.2-stable_linux.x86_64`
2. Repo: call the `add_repo` tool for `sunsetvaliant-art/wasteland-strip`. Read-only clone works anonymously:
   `GIT_LFS_SKIP_SMUDGE=1 git clone --depth 1 https://github.com/sunsetvaliant-art/wasteland-strip /home/claude/wasteland-strip`.
   To PUBLISH patches, call `add_repo` with `access: "push"` (the clone then lives at `/home/claude/wasteland-strip`).
   `gh` GraphQL is blocked; use `gh api repos/...` REST, and only once the repo is attached.
3. Working copy: `cp -r /home/claude/wasteland-strip /home/claude/game`, then import once:
   `cd /home/claude/game && /home/claude/godot/Godot_v4.7.2-stable_linux.x86_64 --headless --path . --import --quit`
   (VERIFIED: about 1,150 reimport steps, finishes).
4. Missing from git (gitignored, must be restored or the world won't build). The headless boot on a fresh copy
   fails with "Resource file not found" for these:
   - `terrain/` (about 270 MB): README says it is the `terrain-data.zip` asset of the v0.2.0 release. I got a 404
     for `.../releases/download/v0.2.0/terrain-data.zip`, so the asset name or tag differs. UNVERIFIED: list the
     release assets with `gh api repos/sunsetvaliant-art/wasteland-strip/releases` after attaching the repo.
     Otherwise ask the user to upload it (he offered his 50 GB Google Drive) or rebuild with `tools/bake_terrain.gd`.
   - `assets/ph/` (Poly Haven CC0 models and textures): rebuilt by `tools/ph_fetch.py`. UNVERIFIED whether
     polyhaven.com is reachable from the sandbox network allowlist; test first.
   - `assets/roads/*.glb` and `assets/roadmask.png`: rebuilt by `tools/bake_roads.py`, whose inputs live in the
     gitignored `data/` folder (OSM and LiDAR). Also needs restoring from the user.
   - The user's own Meshy models and Sketchfab scans arrive as files he uploads.
5. Windows export (`export-patch`, `export-release`) needs Godot export templates for 4.7.2. UNVERIFIED that they
   can be fetched here (same godot-builds release has `Godot_v4.7.2-stable_export_templates.tpz`). Needs rcedit
   skipping (the scripts already filter that error).

### 3b. What actually worked on 2026-11-14 (patch 0041), use this
- There are NO GitHub releases (no terrain-data.zip, no base build). Everything needed is in the patches: extract
  every `updates/patch_0.2.0_*.pck` in order into an overlay (pck_strip.read_index), then copy it into the working
  copy WITHOUT overwriting git files (`cp -rn overlay/. game/`). That gives terrain/ (from patch 0005), the Poly
  Haven imports, road tiles, etc. THEN delete every `*.remap` and `*.gdc` outside .godot (exported compiled scripts
  that silently override your edited .gd files) and delete `~/.local/share/godot/app_userdata/Wasteland/patches`.
- Building a patch without the base build: (1) put the original files back for everything you changed (keep a tar of
  yours), `godot --headless --path . --export-pack Windows /home/claude/ref.pck` (no export templates needed, about
  900 MB), (2) restore your files, set version.txt, `--export-patch Windows new.pck --patches /home/claude/ref.pck`.
  The patch then holds exactly your changes. Check it by unpacking ref.pck + new.pck into a folder and booting it.
  Copy it to `updates/patch_0.2.0_NNNN.pck`, add the manifest entry, commit only the files you changed.
- Non-resource files (.bin) only ship if listed in export_presets.cfg include_filter. north_h.bin and
  lines_north.bin were missing until 0041, so the north strip never reached players before then.
- Test harnesses added: tools/_zhouse.gd (zombies into houses), tools/_seam.gd, tools/_tptest.gd (map teleport,
  weather), tools/_mallcheck.gd (mall entrances), tools/make_map.gd (bakes the Forge map), tools/bake_north_veg.py.
  Add one as an autoload line under Settings= in project.godot for a run, remove it after.
- Patch 0042 was exported with `--patches /home/claude/ref.pck,/home/claude/new.pck` (the base plus the 0041 patch), so
  it holds only its own changes. Keep each shipped patch file to chain the next one the same way (they are in updates/).
- Scripts run with `-s` can't see autoloads (Settings), so anything touching BuildGen/Melee has to run as a temporary
  autoload Node instead (see tools/_plandump.gd, tools/_mxtest.gd). A parse error in such a test script fails
  silently: the game just runs with no test output. Check the log for "Parse Error" first.
- tools/_mxlab.gd renders the player body in any clip at any moment with a stand-in weapon in hand (fast, a few
  seconds under xvfb): use it to tune animation timing and grips by eye.
- Files on the user's Drive in a link-shared folder download straight into the sandbox with
  `curl -L "https://drive.usercontent.google.com/download?id=FILE_ID&export=download&confirm=t"`; list a shared
  folder's file ids from `https://drive.google.com/embeddedfolderview?id=FOLDER_ID#list`. Don't pull binaries
  through the Drive connector (base64 into the conversation).
- Mixamo: driven through the user's Chrome (he must be signed in); downloads land in his Downloads folder, he drags
  them to Drive.
- Servos (0047): OSM fuel stations, canopies and shop outlines were fetched with Overpass through the user's Chrome
  (the workspace can't reach overpass-api.de; Claude in Chrome: open https://overpass-api.de/, run a POST fetch in
  javascript_tool, read the result back in ~950-character slices). The numbers live in tools/make_servos.py, which
  writes assets/world/servos.json, removes the old ampol_servo landmarks and adds ShopGen "servo/1/0/<brand>" lots.
  ServoGen (scripts/world/servo_gen.gd) builds forecourt, canopies, bowsers, pylon within 900 m.
- COORDINATES (0050): the game's roads and terrain use true metres per degree; the old tool conversion
  x = dlon * 111320 * cos(lat0), z = -dlat * 110574 is 0.075% / 0.227% short (37 m out at Tweed Heads). Use
  `tools/geo.py` ll(lon, lat) for anything new from lat/lon; fix(x, z) converts an old-frame position.
  tools/realign.py moved buildings.json / servos.json / yards.json once (ver "+geo1"); tools/clear_roads.py then
  pushed lots off the painted seals (lines.bin via tools/road_lines.py). EXCEPTION: the north strip (z < -16960:
  lines_north.bin, its terrain, its buildings, tools/bake_north.py) was baked in the old frame and is left as is.
  rg_graph.json (tools/road_graph.py) is also in the old frame: don't clear new lots against it, use lines.bin.
  import_footprints.py and place_trades.py now convert with geo.ll, but both still measure streets with rg_graph
  (old frame): switch those to lines.bin before re-running them. make_servos.py's numbers are old-frame (run
  realign's fix on its output). Never run realign.py on output that already used geo.ll.
- Ground key (0053 pilot): tools/sat_fetch.py X0 Z0 X1 Z1 NAME pulls NSW_Imagery zoom-20 tiles straight from
  maps.six.nsw.gov.au (reachable from the workspace; CC BY 4.0, credit Spatial Services) and reprojects to the game
  frame at 0.125 m (docs/ref/sat, gdignored). tools/sat_key.py NAME: random forest taught by OSM/Overture (seal from
  lines.bin, parking, parks, footways, water; overture extracts in docs/ref/sat/osm) -> assets/world/ground_key/
  NAME_class.bin.gz (R8 0.25 m), NAME_marks.bin.gz (R8 SDF 0.125 m), NAME_kerbs.json. GroundKey injects into the
  terrain shader before Roads' road_paint (which it switches off inside the key) and builds kerb tiles near you.
  Export include_filter carries assets/world/ground_key/*.gz.
- Ground Tagger (artifact slug a0039d09-9574-471d-a9a4-a13b2a635580; page source tools/tagger/index.html, tiles made from docs/ref/sat/NAME_rgb.png):
  the user's tags live in its db collection "tags" (db_list with that slug). Save them as
  docs/ref/sat/NAME_tags.json ([{kind, cls, pts [[x, z]], r, text}], game metres) and re-run tools/sat_key.py NAME.
- Landmarks (0052): scripts/world/herogen.gd builds the user's reference buildings with full interiors (Imperial,
  Austral as ShopGen heroes: sub part 5; Riverview as a CivicGen pub: "NAME|riverview"); tools/place_heroes.py
  puts them on their lots. Buildings._level_malls also drops shop/pub floors to the footpath on a slope and cuts the
  ground under them (not the street in front, not under roads).
- Pubs and motels (0051): tools/place_pubs.py (Overture places, geo.ll) after realign/clear_roads; civic lots take
  their real name as sub (CivicGen uses it for the sign), main-street pubs are shop "pub/2/3.0/NAME".
- Stutter hunting (0051): scripts/prof.gd. Wrap a per-frame job with `var t := Prof.t()` ... `Prof.add("job", t)`
  (or the _process -> _process_inner wrapper used in roads/buildings/servos/yards/camps/sky/cars/npcs); F9 reports
  carry "spikes" (frames over 33 ms and their top jobs) and "slowest" (worst time per job).
- Footprints (0048): `tools/import_footprints.py` turns Overture buildings (docs/ref/2026/overture_*.geojsonl.gz,
  downloaded in the workspace with `pip install overturemaps`; S3 is reachable) into lots; lots_ver starts "fp" and
  Buildings._real skips the old road / cliff passes. Run order after it: `tools/place_trades.py` (0049: hardware,
  parts, mechanics, tyres from Overture places; writes the wreckers / caravan parks to assets/world/yards.json) then
  `tools/dedupe_lots.py` (0049: drops lots standing on each other, joins Mitre 10 through to Cliffords Lane).
  Trade lots: workshop/warehouse sub "trade:NAME" (BuildGen sets p.trade and the sign; BuildProps.TRADE_RULES fits it
  out), shops "hardware/<storeys>/0/NAME". YardGen (scripts/world/yard_gen.gd) builds the wreckers' yards and caravan
  parks within 450 m; what's left in searched wrecks/vans is kept while you're in the session (not saved yet).
- Terrain3D get_height is the nearest 5 m vertex: anything laid on the ground (car parks, forecourts) uses
  ServoGen._h (bilinear) or it sinks under the drawn surface.
- Water: shaders/water.gdshader takes "dry" boxes (x0, z0, x1, z1; up to 4) where no water is drawn; set on both
  main.water_mat and main.sea_mat (Tweed City's basement).
- Write version.txt BEFORE exporting a patch (0046 shipped saying 0.2.45).
- Bridges (0045): `tools/bake_bridges.gd` (headless -s) pulled every deck centreline out of the old baked road tiles
  into assets/world/bridges.json; `BridgeKit` (scripts/world/bridge_kit.gd) rebuilds them at load (Roads._build_bridges)
  and reshapes the terrain at the ends (conform). BRIDGE_OLD=1 brings the old baked decks back for comparison. Test:
  `PT="*res://tools/_bridgetest.gd"` autoload (prints lips at every end; BRT_DUMP=ids dumps profiles). Terrain3D
  get_height returns the nearest 5 m vertex, not the drawn surface: interpolate yourself when measuring.
- 0045 features: InteractMenu (scripts/inv/interact_menu.gd), body loot (NPC._pockets, Items.LOOT zombie/scav),
  stations in BasePiece (bench / fire / garden, `menu()`, state in meta "st", saved), chopping (Vegetation.chop, felled
  saved in world.save), recipes with "station". Feature test: `PT="*res://tools/_featuretest.gd"` (FT lines;
  InteractMenu.test_any_mouse lets headless runs show the menu). tools/fix_sheds.py turned town sheds into houses.
- New class_name scripts need the class cache rebuilt before -s or autoload tests see them:
  `godot --headless --path . --editor --quit`.
- Tweed City v2 (0044): `python3 tools/trace_mall2.py docs/ref/2026/tweed_city_annotated.jpg assets/world/twin_city.json
  [debug.png]` reads the user's hand-coloured plan (key in the picture: red walls, green ways in, yellow toilet
  doors, purple covered, orange travelators down, pink cinema upstairs, grey stairs) and writes JSON v2; PolyMall.build2
  builds it (floor, covered walkways, travelators to the car park at -4, ramp, cinema floor at +5.2). The inside flood
  seeds at pixel row/col (520,480): if a re-annotated plan moves the food court, move the seed. Walk test: add
  `PT="*res://tools/_polytest2.gd"` under `Settings=` in project.godot and boot with
  `WASTELAND_NO_UPDATE=1 WASTELAND_AUTOPLAY=1 VEG_OFF=1` (remove the line afterwards). Floors that meet must abut
  flush: any overlap step of ~17 cm stops the player. `"lamp"` is an unshaded finish for fake lights (no cost).
- Export verify without the base build: chain `--patches /home/claude/ref.pck,new.pck,p42.pck,p43.pck,...`;
  ref.pck lacks the Poly Haven .gltf sources, so ~130 build_props "instantiate on null" errors at boot are expected
  there (players have them from the real base build).
- Traced malls (0043): `python3 tools/trace_mall.py <directory screenshot> assets/world/<name>.json [debug.png]`
  turns a centre's coloured directory plan into polygons; `PolyMall` (scripts/world/polymall.gd) builds from it.
  The colour thresholds and the crop at the top of the script are for the Tweed City screenshot; another centre
  needs its own. `tools/_polylab.tscn` builds one mall on flat ground and photographs it in seconds:
  `MALL="TWIN CITY" W=378.3 D=244.7 SEED=20261112 OUT=/tmp/shots/pl_ SHOTS="top:0,470,0.1:0,0,0:50:top" xvfb-run -a
  -s "-screen 0 1200x900x24" godot --path . --rendering-driver opengl3 --rendering-method gl_compatibility
  res://tools/_polylab.tscn` (a scene run this way has the autoloads, unlike `-s` scripts).
- tools/run_shots.sh adds a Shot autoload to project.godot while it runs: never export or run another Godot job
  against the project until it has finished.
- Screenshots render at about 1 fps here (software GL under xvfb): a two-shot run takes 5 to 10 minutes.

- Streets by the block (0054): `tools/make_streets.py [x0 z0 x1 z1]` (whole map ~100 s, needs shapely, scipy,
  mapbox-earcut, matplotlib via pip) reads lines.bin + lines_north.bin, buildings.json, bridges.json, servos.json and
  Overture extracts in docs/ref/streets (gitignored; `overturemaps download --bbox=153.28215,-28.47565,153.58502,-28.14179
  -f geojsonseq --type=segment|infrastructure|land_use -o docs/ref/streets/<type>.geojsonl`, S3 reachable) and writes
  assets/world/streets.bin (in the export include_filter). Blocks = the map minus the road surface (NOT polygonize:
  the painted centrelines don't always meet), big leftovers cut into 200 m cells. scripts/world/streets.gd streams 128 m
  tiles within 480 m, builds over several frames (2.5 ms slices), collision within 170 m; paint goes into Roads' overlay
  world (road.gdshader style > 0.9 = solid paint). Streets.hard() masks veg. Tests: `PT="*res://tools/_streettest.gd"`
  (counts, kerb heights by ray, build time per tile); `tools/_streetshots.gd` (ST_X, ST_Z, ST_ONLY) photographs a
  shopping / town / estate street, lights, bus stop, car park. GroundKey is off unless GROUND_KEY=1.
- 0055 engine kit / body cuts / trays: scripts/vehicle/engine_kit.gd (EngineKit: parts, item ids eb_/eh_/ex_/ei_/ef_/
  ecu_, faults, stats() in VehicleSpecs.ENGINES shape, code-made meshes; design.kit on every car, old designs get
  EngineKit.stock(def)), body_cut.gd (BodyCut: user://body_cuts.json over res://assets/vehicles/body_cuts.json,
  pieces() splits a model's index arrays into cab/tub/bonnet, bay_node() clipped by a polygon shader), tray_gen.gd
  (design.tray), scripts/body_tools.gd (pause menu). Car: rebuild_body(), take_off_bonnet()/refit_bonnet(),
  unbolt_tub()/bolt_tub(), build_tray(), refresh_engine(). Engine stand = BasePiece kind "stand". Tests:
  PT="*res://tools/_kittest.gd" (480 builds, rules, a pickup cut / tray / bonnet / tub); tools/_kitshots.gd (lineup,
  trays, the F9 spots). Parked-car LOD: meta "lod_parked" (car.gd); NPC LOD past 50 m (npc.gd).
- 0056 world data passes, in this order when redoing: tools/fill_roads.py (adds Overture roads to lines.bin where
  none are painted), tools/fix_footprints.py (houses inside their roof outline, off the roads; marks the file),
  tools/fix_types.py (businesses need proof; school campuses, big traced outlines cut into their own wings; marks the file; rerun from the 0055 buildings.json through fix_footprints first), then tools/make_streets.py (now STR3:
  index entries carry the plant-mask offset; fences per block parcel). Backups of 0055 state: /tmp/buildings_0055.json,
  /tmp/lines_0055.bin (gone in a fresh sandbox; the repo history has them). Buildings._yard fences are off while
  Streets has data.
- 0057 engine view: scripts/vehicle/engine_view.gd (EngineView, main.engine_view; open_for(kit, {title, changed,
  on_close, block_ok})). EngineKit's Mk tags every primitive with a part, so part_meshes(k) gives one mesh per slot
  (block, head0/1, exhaust0/1, intake, fuel, ign, ecu, alt) while commit() still merges by material for the car (same
  draw calls). Slot API: slots / slot_id / slot_label / ghost_kit / slot_for / fit / take_off / cant_take_off /
  part_info / part_mesh. Picking is TriangleMesh.intersect_ray per part in a SubViewport with its own world.
  EngineView.icon(id) renders engine-part pictures on demand and hands them to ItemIcons.put (inventory); WorldItem
  draws dropped engine parts with part_mesh. Test: PT="*res://tools/_engviewtest.gd" under xvfb (e_*.png shots).
- 0059: Car._read_controls has the throttle foot (_thr_lim) and drift assist (Settings traction_foot / drift_assist);
  tools/_tyretest.tscn tests brakes, launches, assist and feathering. BodyCut paint: entry.paint = {n, runs:
  [[start, len, part]]} over the model's triangles in meshes_of order (1 cab, 2 tub, 3 bonnet); BodyCut.of() derives
  a painted bonnet's pts (hull) and a painted tub's front. Catalog entries can carry ride, tyre_r, track, lift,
  wheels (per-axle wheel models), drive_f, gearbox, final, front_share (VehicleSpecs.default_design). Sketchfab
  token in /home/claude/.secrets/sketchfab_token (NOT in git; the user's, from an earlier chat); search/download
  helpers: tools/sketchfab_search.py, tools/sketchfab_dl.py (download to /home/claude/sf/dl/<name>). World data pass order now ends ... fix_types.py,
  fix_overlaps.py, then make_streets.py.
- 0060: tools/import_vehicle.py (src glb, key, glb name, title, length, kg, cls [--flip]) cuts the four wheels off a
  downloaded body (round parts at the corners and everything inside them), writes the body, a wheel model and the
  catalog entry (/tmp/<key>_entry.json). tools/import_wheel.py turns the rim face to +Z; import_jdm_rims.py lines
  the pack's tyres up. Catalog eng_y drops the engine under a low bonnet. Forge props can carry "scale".
- 0061: GDScript gotcha that broke the painter: `(dict[k] as PackedInt32Array).append(x)` appends to a COPY (packed
  arrays are values). Use plain Arrays for lists kept in a Dictionary/Array. BodyTools reads the mouse in _input
  (ahead of the GUI), skipping clicks on its side panel (bg_panel). Painter: AABB grid (PT_CELL 0.25), closest-point
  distance per triangle, hit face always painted, "Fill panel" floods across edges (welded at 1 mm) stopping at
  creases, at 2x the angle from the seed, and at faces painted another part. WHEEL_MODELS "dir": +1/-1 = the side
  that wears the model mirrored (directional lugs). Wheel checks: tools/_wheelface.tscn (WF_ONLY, WF_YAW, WF_TOP)
  and tools/_treadshot.tscn (SHOT_WM); smoke: tools/_smokeshot.tscn. Buildings.fast: over 16 m/s (off under 8.5) no
  full builds, LOD fade switched off (BuildGen.lod_fade, uniforms only), full builds hidden, box colliders per lot
  (_boxes); full builds spaced by _cool_ms. NO_FAST_BUILD=1 env turns that off (for comparing). Stutter test:
  tools/_speedperf.gd via /tmp/runpt.sh-style autoload injection. Engine.max_physics_steps_per_frame = 6 (main).
  Zombies: NPC.ZOMBIE_MODELS has nine bodies (weighted); new Sketchfab Mixamo exports go through
  tools/mixamo_rename.py (bones to mixamorig_X, their clip dropped) then tools/setup_retarget.gd and
  an --editor import; check poses with tools/_zlab.gd (BODIES=..., CLIPS=...). glb material fixes:
  tools/glb_mats.py.
- 0063: body tools LIFT BONNET (pt_lift): pt_base holds the model's triangles, pt_tris what's shown/picked
  (bonnet-labelled faces through _lift_xf: 60 deg about the hinge edge of the painted bonnet); _paint_geom rebuilds
  grid/TriangleMesh; a stroke that changes bonnet faces while lifted sets _lift_dirty and refreshes on release.
  assets/TODOwnload (.gdignore'd, README.md): staged Sketchfab vehicles. Pipeline: gltfpack (local npm install in
  /home/claude/npmtools: `npm i gltfpack`) -si ratio -noq -kn -km, tools/glb_upright.py, tools/glb_slim_post.py;
  tools/_todlshot.tscn renders a .glb straight from disk (GLTFDocument) for checking windows and interiors.
- 0064: importing a TODOwnload vehicle: `python3 tools/import_vehicle.py assets/TODOwnload/X.glb key glbname "Name"
  length kg car [--flip]` (--flip when the nose is -Z: view 0 of _todlshot shows the +Z end), then the WHEEL again
  from the full-detail download (gltfpack -noq -kn -km, glb_upright.py, import_vehicle.py with a tmp key, then
  gltfpack -si to ~3-6k triangles into wheels/<key>.glb) because the slimmed tyres fall apart; then gltfpack -noq
  -km on the body (merges by material: ~15 draw calls); catalog entry from /tmp/<key>_entry.json plus eng_y (engine
  under the bonnet) and seat y; WHEEL_MODELS entry in rig.gd; credits. Check with tools/_carshot.tscn
  (SHOT_CARS=a,b: three outside views and the cab view) and tools/_wheelface.tscn. Body tools free cam: freecam,
  set_freecam(), _freecam_move() (physical keys, so it works while the tree's paused).
- 0065: rig.gd: prof (z, centre y, half width every 5 cm) from _build_profile: kick per axle from its travel and
  lift; rail_y(z) / rail_hw(z) for anything bolted to the frame. Live axle model assets/vehicles/parts/live_axle.glb
  (1 m across, pinion +Z; decoded from the old artifact's P_AXLE). Engine fit: _engine_fit() against
  BodyCut.skin_low() (body_info.json from tools/bonnet_tops.py: re-run it after adding or changing a body);
  catalog "eng_fit": false skips it (tractor). BodyCut.paint_of(glb) colours the engine bay. import_vehicle.py: load
  with process=False and export include_normals=True (trimesh drops normals otherwise: unlit-looking bodies).
- 0066: Car.unbolt_body()/bolt_body()/unbolt_tub()/bolt_tub() (loose RigidBodies with metas body_of / tub_of,
  _loose_shapes: pads 12 cm over the rails), start_job() for timed spanner work. ForkRig (scripts/vehicle/fork_rig.gd,
  catalog "forks": pivot, tines, back in pivot space from tools/import_forklift.py): mast/inner/carriage nodes, fork
  collision boxes on the car moved each physics step; cmd Vector3 drives it from scripts. Hoist
  (scripts/vehicle/hoist.gd, Forge entry type "hoist"): one-way spring chain to a point over the load's centre of
  mass; cmd Vector2 from scripts. specs.gd: steer_rear (rear steer, steer_k -1.75, eased off with speed in car.gd),
  rigid (live axles at 2 Hz: a spring stiffer than the tyre chatters), tyre_psi from the catalog (forklift 120).
  Tests: tools/_forktest.tscn (drive, unbolt, forks in, lift, back out, set down), tools/_hoisttest.tscn,
  tools/_unbolttest.tscn, world check tools/_t66.gd via /tmp/runpt.sh.
- 0067: BodyCut pieces share the whole model's vertex array: use BodyCut.aabb_of(mesh) (custom_aabb from the faces)
  for a piece's size, never mesh.get_aabb(). Suspension damping uses w.Lg (hub travel, d - r) not w.L (which
  includes tyre squat): the squat in the damper made heavy cars chatter. Catalog "kg" is the game's scaled weight
  (mass = kg * 2.3; a real 1.8 t ute is ~780). tools/_drivecheck.tscn (DC_CARS) prints chatter, 0-60, braking,
  turn and kerb numbers; tools/_tubtest.tscn (TT_CAR, TT_RIDE) watches a loose tub on its chassis.
- 0068: BodyCut cut entry keys: paint (labels 1 cab, 2 tub, 3 bonnet, 4+ = parts[i-4]), parts [{name, off}],
  respray {n, runs} (mask), lights [Lamps entries]. pieces(glb, tub, bonnet, col) returns acc {label: meshes} too and
  splits resprayed faces into respray_mat() (shader keeps the texture's luminance). BodyCut.part_body() makes a loose
  part / cut cab / cut tub; custom_parts() lists them; loose_shapes() is the body/tub mount collision. Lamps
  (scripts/vehicle/lamps.gd) build and light them; Car.lamps, _aim_beams(). Strap (scripts/vehicle/strap.gd), player
  strap mode (J / inventory Use, InteractMenu.hold blocks fire), Car._on_tow() frees the brakes. LooseLump
  (scripts/vehicle/loose_lump.gd) = unbolted engine, Car.unbolt_engine()/bolt_engine(). BodyCut.bay_span() finds the
  firewall; rig._engine_fit() returns a Vector3. EngineKit turbo manifolds ex_N_tlow / ex_N_thigh (turbo_of()).
  ToolModels (scripts/inv/tool_models.gd) and Items "size". Prof.totals; tools/_perfprobe.gd (world, via runpt) prints
  draw calls and per-job ms; runpt.sh under a 600 s foreground timeout leaves project.godot patched: run it in the
  background. Tests: tools/_painttest, _straptest, _fittest, _turboshot.
- 0070: LooseLump has its collision exception with its car from the moment it's unbolted and a mount force under it
  while it's over the chassis. Car.own_parts()/take_off_part()/fit_part() (design "parts_off", per car; pieces() takes
  off_extra); loose parts carry metas part_of / part_label. Turbo manifolds ex_N_tlow_s|m|l / ex_N_thigh_s|m|l
  (EngineKit.TURBO_SIZE, turbo_size()); the size-less 0068 ids are hidden but still load. Test: tools/_t70.tscn.
- 0071: body tools pt_hide (hidden label squashed out of reach). 0072: SoftGround (scripts/world/soft_ground.gd):
  strips with a 10 cm depth grid (press(), depth_at(), surface()), 1 m HeightMapShape3D of the untouched surface,
  test strips at SoftGround.TEST_AT (main calls test_strips before Vegetation; SOFT_OFF=1 skips). Car: wheel soft /
  sink / belly, tread_k(), _roost() rooster tails, volumetric soot (_soot_puff/_soot_tick: FogVolume puffs, Forward+
  only; forces env volumetric fog on with zero density while soot's about). Tests: tools/_softtest.tscn (SOFT_ONLY),
  tools/_t72.gd (world, runpt).
- 0073: CoastFix (scripts/world/coast_fix.gd) patches the terrain's height and control maps at start from
  assets/world/coast_fix.bin (COAST_OFF=1 skips). Rebuild it: godot --headless -s res://tools/dump_terrain.gd (needs
  ~400 MB in /tmp/td), then python3 tools/coast_fix.py /tmp/td assets/world/coast_fix.bin [preview.png]. Control map
  bits: base id << 27, overlay << 22, blend << 14. SoftGround beds: cap[] per column, ramps over 6 m. Test: _t73.gd.
- 0074: ground textures 9 wet_sand, 10 wet_mud, slot 2 is cane_mud now (tools/make_ground_tex.py makes them from the
  scans). Car.TERRAIN_SOFT maps texture ids to SoftGround kinds; SoftGround.settle()/surface_of() give the sink and
  grip without a rut grid (w.tsoft / w.tsink). tools/coast_fix.py now also: sinks ground the NSW photos show as sea
  (needs docs/ref/sat/coast_z16_rgb.png: SAT_Z=16 SAT_RES=5 python3 tools/sat_fetch.py 15000 -20480 19500 15360
  coast_z16), lays wet/dry/dune sands and writes assets/world/sea_dist.png (10 m/px from x 12000, z -20480; sqrt of
  metres from land / 4000) for shaders/sea.gdshader. tools/coast_check.py compares the two waterlines.
  tools/river_fix.py -> assets/world/river_fix.bin ("RFX1": control only), applied by CoastFix before the coast
  (RIVER_OFF=1 skips). Veg._riverside() reads those textures for the thick bank grass. Occluders: Buildings
  _update_occluders (OCC_KINDS, OCC_R, OCC_NEAR), Viewport.use_occlusion_culling from Settings "occlusion"
  (OCC_OFF=1 env). Animals: scripts/actors/animal.gd (SPECIES), scripts/world/animal_director.gd (ANIMALS_OFF=1),
  assets/animals/*.glb (gltfpack'd Sketchfab, credits.json); look at a glb's clips with tools/_animshot.tscn
  (ANIM_FILES=path:clip,...). Roadside props: scripts/world/roadside.gd (ROADSIDE_OFF=1). Zombie voices:
  tools/zombie_voice.py. Forge: Z toggles, X held = spawn menu (hold_menu, _pick), physgun held_rel. Hand tools:
  Melee.hand_tool / TOOL_MENUS, Player.hold_tool. LooseLump.bay: any car with an open empty bay. Rig._live_links.
  BuildGen._connect: bath/toilet are pass-through only in the second round. Tests: _t74 (engine into bay),
  _linkshot (axle links), tools/_plans.gd (-s: bathrooms with two doors).
- 0075: people and clothes. The MakeHuman people: tools/mh/gen_people.py runs in Blender's Python module (pip install
  bpy; MPFB2 from github.com/makehumancommunity/mpfb2 installed as an extension; the CC0 system asset pack from
  files.makehumancommunity.org/asset_packs/makehuman_system_assets/makehuman_system_assets_cc0.zip unzipped into the
  extension's user data dir). It makes PEOPLE (macro sliders, skin, hair, brows, eyes, Mixamo rig) with every garment
  fitted as its own mesh, bakes per body vertex which garments hide it (and bit 23: underwear) into a FLOAT vertex
  colour, and writes glTF + one shared texture folder. tools/mh/post_people.py shrinks the textures, installs into
  assets/characters/mh and writes the .imports (Mixamo bone map). After regenerating: delete .godot/imported/mh_* so
  Godot re-imports (it didn't notice the .bin change). Rig.path_of("mh_...") finds them. Outfit.MH_ITEMS: clothing item
  -> garment meshes (per sex, picked by item data "v"), dye for white tees; Outfit.dress_mh shows/hides garments and
  puts body and garments on shaders/mh_cloth.gdshader (instance: worn bits, mul dye, tint, wear, blood, pale = a
  zombie's dead skin). Rig.tint must leave mh_mat meshes alone (it used to swap their shader for a tinted standard
  material). A garment's hide mask is clipped to its own height range (suits whose trousers were dropped still have
  a Delete group down the legs). 11 dressed people: ~200 MB textures, ~8 draw calls each. Under xvfb the whole world
  runs ~2 s a frame and ~4.7 GB: keep runpt tests short (few frames, few NPCs) or the sandbox OOM-kills them.
- 0076: never load() a path that's also a pending ResourceLoader.load_threaded_request: under Vulkan (Forward+) the
  main thread and the worker threads deadlock (0.2.75 froze after Play; compat/xvfb tests didn't show it). NPC models
  are plain loads held in NPC._held. To test Forward+ here: mesa-vulkan-drivers is installed (lavapipe), run with
  --rendering-driver vulkan (the whole world OOMs at 7 GB; getting past the launcher is the check). gdb -p on a hung
  Godot shows whether it's all threads in futex waits (deadlock).
- 0077: tools/coast_fix.py rebuilt the open-coast part: one smooth shoreline (survey ocean blurred 2.5 px, the photo's
  sea blurred 8 px, union; islands < 1000 px under), bed = max(-3, 0.02 - 0.03 * metres out) for the first 200 m,
  beach 0.12 + 0.04 * metres in for 40 m then blended over 35 m (headlands: rock or > 3.5 m at the water, kept),
  hollows < 0.35 m within 250 m of the beach filled, textures in bands (wet 9 to 9 m, sand 4 to 40 m, dune 4/8).
  CF_DEBUG=x0,z0,x1,z1 saves a crop to /tmp/cf_debug.npz. sea_dist.png is 16-bit now (R high byte, G low byte of
  sqrt(m/4000)), filtered by hand in shaders/sea.gdshader (filter_nearest + texelFetch). Sea waves: three trains
  (shoaling swell on the distance field, two crossing ocean swells, chop), each faded by fwidth so it never aliases.
  The compat renderer (xvfb shots) shows the shore foam as a wide white sheet (its depth texture reads wrong): judge
  the sea under Vulkan with tools/_seatest.tscn (a CF_DEBUG crop as a mesh + the real sea; SEA_CAMS), see its header.
  The older single-mesh models (Sketchfab zombies) use the "shell": outfit.gd _shell + shaders/outfit.gdshader (garments
  drawn per pixel from body-position fields). Rig.dress / restyle / set_build; Rig.tint -> shader tint.
  NPC.look_seed (LAN world_state meta) picks the random look; worn clothes go in the body's loot (meta "worn").
  Player.refresh_outfit (from PlayerInv.sync_guns), Player.set_body; Net.look_state. CharacterScreen (Settings "char").
  Tests: tools/_mhshot.tscn (MH_KEYS, MH_SEED, MH_ZOMBIE, MH_RAW), tools/_dressshot.tscn (shell), tools/_charshot.tscn,
  tools/_t75.gd (runpt: crowd, shirt swap, body search, draw calls).
- Release without the base build (0054, check_export.sh / release.sh need ../build/Wasteland.pck which a fresh sandbox
  doesn't have): do 3b's ref.pck route. Restore the repo's versions of every changed file, `--export-pack Windows
  /home/claude/ref.pck`, put yours back, write version.txt, `--export-patch Windows new.pck --patches /home/claude/ref.pck`.

## 4. Test and release loop (all scripts exist in `tools/`)
- `tools/smoke.sh`: boots the game headless 400 frames, prints script errors. Env flags used everywhere:
  `WASTELAND_NO_UPDATE=1 WASTELAND_AUTOPLAY=1 VEG_OFF=1`.
- `tools/check_export.sh`: builds the would-be patch exactly as players load it, runs it under `xvfb-run`
  (OpenGL, 960x540) and prints "EXPORT OK" or "EXPORT BROKEN". Run this before every publish.
- `tools/run_shots.sh` + `tools/shot.gd`: screenshots; `SHOT_PLAN="name:mode:x:z:yaw:pitch;..."`
  (mode foot | car | carcab | drive). Edit the hard-coded `out` path in shot.gd for the new session.
- `tools/mp_test.sh`: two headless copies, one hosts, one joins 127.0.0.1, prints what each sees (LAN sync test).
- Other self-tests: `CAR_TEST=1`, `MELEE_TEST=1` (PROBE lines), `BASE_TEST=1/2`, `tools/combat_test.gd`,
  `tools/test_drive.gd`, lab scenes `_malllab.gd`, `_shoplab.gd`, `_houselab.gd`, `_servolab`.
- Publish a patch: `tools/release.sh patch 0041 "notes"` (diffs against the base build and every earlier patch,
  splits files over 95 MB into 90 MB pieces, updates `updates/manifest.json`, commits and pushes; needs the push
  clone). A new full build: `tools/release.sh full 0.3.0 "notes"`. NOTE the script's commit trailers reference an old
  session URL; update them to the current session's attribution line.
- I have NOT run the headless game with real terrain in this session because the terrain data wasn't present.

## 5. Decisions already made (do not re-ask)
Full list in `docs/DESIGN_0.3.md` (50-question session, 2026-11-07). Headlines:
- Own fictional universe on the real Tweed terrain. Goal = base + car building + loose goals (trader jobs, airdrops).
- Hunger and thirst only. Lose nothing on death; respawn at bed or random. Bites infect (antibiotics).
- Rust-style base building (wood > tin > brick), build anywhere, no claim/upkeep, fortify existing buildings.
- Tools needed but no tiers, no blueprints, no durability. Many melee weapons. Craft ammo only; guns are found.
- 60 min day/night (45/15), more zombies at night, rain/storm/fog. Three zombie types. Scavs on foot and in vehicles.
- Cars: fuel only, parts found and traded, cab + chassis separate, found cars not drivable until fixed.
- LAN co-op only (no friendly fire), host's world save, joiners keep their character. Creative/Forge is a host
  toggle (Settings: game_mode creative or survival). One difficulty.
- Art: realistic, bleached/green-subtropical, eye-level camera; low poly is a no-go. Shoulder and first person only.
- Windows only, local download with the launcher patching it. No touch controls.
- Assets: Meshy for cars and characters (Mixamo skeleton), Poly Haven CC0 for the rest, user makes guns himself later.

## 6. What exists (as of 0.2.40; the docs only run to 0.2.36, the manifest has the rest)
- World: real terrain with painted-flush roads and bridges; about 33k generated buildings (houses incl. Queenslanders,
  sheds, farms, shop rows, pubs, schools, churches, hospitals, police, fire stations, post offices, motels, halls);
  Ampol servos; Sunnyvale Mall (real plans); Twin City (diagonal glass-roofed mall, cinema, supermarkets);
  Bay Mall (real Tweed Mall plan, multi-level drive-up car park); beachfront towers with a lift; map extended 3 km
  north past the border with LiDAR ground (about 60% of the new strip, rest on public elevation data).
  Tropical vegetation, sugar cane, green ground, sky shader (clouds, stars, moon), sea back in.
- Survival and combat: grid inventory with clothing pockets, 8 guns, melee (9 weapons, kicks, dodges, throws),
  stamina/hunger/thirst, zombie breeds with screams, knockdown ragdolls, gore, scav camps.
- Cars: found in states (engine, battery, fuel, keys, hotwire), garage and cab+chassis build, engine audio.
- Building and crafting: crafting menu (N), base build mode (M), boards and windows, roller doors.
- Tools: Forge/Oracle mode, pause menu with graphics presets, bug reporter (F9), save game (autosave 60 s), LAN host/join.

## 7. Outstanding (verify against the code before starting)
From the user's lists and the docs:
- LAN sync of doors, windows, boards, containers, mall shutters and base pieces (not synced). Netcode
  interpolation/prediction for accurate two-client play.
- Half 2 leftovers: work stations, harvesting (trees, rocks, wrecks, animals, plants), doors/gates for base
  doorways, spikes/wire/traps/lights, farming and cooking, infection, traders (2-3 outposts, bottle caps), airdrops,
  bed respawn, scav tactical AI (cover, flank, call help, retreat) and armed vehicles.
- Cars: no damage model yet; custom simulation suspension with visible shocks/springs/arms; project-car chassis
  not appearing (user report, parked); sliding shed doors; general house/shop/servo polish and the generated-house
  pipeline.
- Art/perf: new downloaded plant models and ground textures (user approved downloading); frame-rate cost of dense
  plants and 36k buildings on the GTX 1650 Ti is unmeasured; check Sunnyvale ramp room brown band and black ceiling.
- Known crash: pressing I (inventory) near a car cab/shell (0.2.23); the F9 crash-log zipping on next start (item 9
  in MALLS.md) may not be done.
- Never confirmed in the real game by the user: Sunnyvale ceilings/floors, zombies following up the ramp, the T/G/K key fix.
- Fix the docs: `docs/DESIGN_0.3.md` and `MALLS.md` say Twin City, Tweed Mall and the north extension are TODO, but
  patches 0.2.37 to 0.2.40 shipped them. Append a 0.2.37-0.2.40 section.

## 8. Suggested first moves for a new session
1. Do section 3 steps 1 to 4. Get terrain data and assets restored (ask the user for whatever is blocked).
2. Run `tools/smoke.sh`, then `tools/check_export.sh`. Fix anything red before new work.
3. Pick a big chunk from section 7 (LAN sync + netcode is the most self-testable with `mp_test.sh`).
4. Release with `tools/release.sh patch 0041 "..."` and keep `docs/` updated as you go so this file stays true.
- 0078: graphics pass. Ground: tools/fetch_ground.py (Poly Haven + ambientCG CC0, UA header needed or 403), albedo 2K,
  normals 1K (Terrain3D only needs each kind to match; 2K normals put the patch over GitHub's 100 MB). Trees:
  tools/trees/build_trees.sh (make_tree_tex.py -> gen_trees.py in Blender/bpy -> bake_veg.gd VEG_ONLY=gen); vertex
  colour r = bend, g = phase; the glbs are deleted after baking, textures shared in assets/veg/gen/tex. Every veg mesh
  is on shaders/foliage.gdshader (bake_veg _foliage): wind, translucency, crown normals for old trees' leaves, dark
  leaves brightened. Look-dev: tools/_lookdev.tscn (main's environment + a Terrain3D strip of every texture + plants;
  LD_CAMS / LD_PLANTS / LD_GLB path@height / LD_TEX), run with the compat renderer: Terrain3D's shader crashes
  llvmpipe under Vulkan. Whole-world shots: one location per process (/tmp/shots_each.sh) or the sandbox OOMs.
- 0080: cane card from tools/trees/make_cane_tex.py (assets/veg/cane_alb/nrm.png, import set to VRAM + mipmaps; the
  gen tree textures' .import files too: Godot's default for a plain png is lossless without mipmaps). Wind: global
  shader uniform veg_wind, added at run time by Main.ensure_globals() (NOT project.godot: project settings come from
  the base build only, a patch can't change them), set by sky_cycle.gd from cloud and rain. Anything that renders a
  plant outside main.gd must call Main.ensure_globals() first (tools/_lookdev.gd does).
- 0081: gen_people.py EXTRA (community-pack garments, copied into MPFB data/clothes from the zips on
  files2.makehumancommunity.org; files.* gives 403), gender-filtered (EXTRA m/f/u, DROP_M/DROP_F), dense ones decimated
  to ~3.5k vertices. Garment bits are global (GBIT): 0-22 in the vertex colour, 23 underwear, 24+ in a second UV map
  "hide2" (u, v = 11 bits each as k/2048) -> mh_cloth.gdshader worn2. outfit._bits() merges every person's list.
  post_people.py chokes on some PNGs (PIL can't read them): re-encode with ffmpeg first.
- 0082: gen_trees.py has forms "broad" (default), "palm" (ribbon fronds), "fan" (cabbage palm), "pandanus" (strap
  tufts, stilt roots); per-species keys flare/crown/limbs/card. New species get 1 variant (the first four keep 2); seeds
  are zlib.crc32 (Python hash() is salted per run). Each new species needs: SPECIES in gen_trees.py, a leaf/bark kind in
  make_tree_tex.py, GEN + GEN_TEX in bake_veg.gd, DEF weights + TREES in veg.gd. Imported trees are retired by setting
  their DEF entry to {} (the .res stays so old saves don't break). Cane card: blades kept 3.5% inside the card and alpha
  faded to 0 in the outer 3% (the hard side cuts were blades running off the card).
- 0083: Forge world tools: scripts/world/forge_world.gd (ForgeWorld, child of Forge, the Builder tab), tools 4-6
  (keys 5-7). Buildings go in as lots through Buildings.add_lot / remove_lot ([kind, x, z, yaw, w, d, seed, sub, opts];
  a removed lot stays as "gone" so every index keeps its number); opts go to BuildGen.plan -> _apply_opts /
  _custom_house (levels, beds, baths, clad, colour, roof, roof_mat, verandah, base). Roads through Roads.add_piece /
  remove_piece / pieces_near (painted like the map's, _seg index kept right); road.gdshader style 0.6 + lanes * 0.04 =
  lane lines for 3-6 lanes. Bridges: BridgeKit.make / one_mesh / conform(data, [bridge]). Saved to
  user://forge/world.json (lots, map lots removed (by lots_ver), roads, bridges, map road pieces removed by signature).
  Test: tools/_forgetest.gd (FT_PHASE= / 2 / shot, as an autoload like shot.gd).
  Ground: GROUND slots 5 hill_earth, 6 paddock_soil, 11 mossy_rock (seaside); tools/ground_fix.py -> ground_fix.bin
  (GFX1, control words, CoastFix applies it before rivers and coast). Border strip: tools/qld_lidar.py patches
  north_h.bin from the QLD ImageServer (Web Mercator tiles, cached in /home/claude/qld). main.gd now runs
  _extend_north BEFORE CoastFix; tools/merge_north.py makes /tmp/tdn (the dump with the strip as the game lays it) and
  coast_fix.py / ground_fix.py run on that. River fix skips the strip (worked out before it existed).
- 0084: Queensland ground. tools/qld_main.py (main map, z >= -16960: the GAME frame, SX/SZ from tools/geo.py, not the
  short one the strip uses) and EXT=1 (new ground x -8960..8480, z -19960..-16960) write /home/claude/qld/apply/*.bin;
  tools/apply_heights.gd writes them into res://terrain (backup of the original regions: /home/claude/terrain_bak).
  The QLD ImageServer returns junk (repeated tiles) outside Queensland: keep only the finite area joined to known
  Queensland points (full-res label), check against the old ground (median |d| over 100 m < 15 m), and two junk
  blocks by box. Strip ground textures: tools/merge_north.py writes assets/world/north_c.bin (control words, laid by
  _extend_north with set_control); veg mirrors the main masks west of the strip. Then re-dump (dump_terrain.gd),
  merge_north, coast_fix.py and ground_fix.py on /tmp/tdn. Foliage and grass_scan shaders: no depth_prepass_alpha.
  Pause menu "Map layout" -> ForgeWorld.save_layout / load_layout / wipe_buildings (Buildings.wipe_all) /
  wipe_streets (Streets.off) / restore_original; layouts in user://forge/layouts/<name>.json.
- 0085: Boats, trailer, ramps. WaterLevel (scripts/world/water_level.gd, main.water): WaterLevel.at(x, z) = sea 0.1,
  river surface (river meshes get trimesh bodies on layer 1<<19 lazily; needs a physics frame after the first ask),
  flood (var flood, off the open sea per sea_dist.png). River beds dug at runtime from assets/world/river_bed.bin
  (HFX1, tools/water_beds.py); the sea floor baked into res://terrain (18 regions). Boats: BoatSpecs (hulls, motors,
  design(hull, steer, motor); inboards force cabin steer), BoatGen (procedural hull, deck, cabins, motors, sails;
  buoy points), Boat (RigidBody: buoyancy points, quadratic drag with a planing / displacement wave factor,
  righting torque, thrust and rudder at CoM height, yaw cap; DAMP_MODE_REPLACE or it drags 25 % more). Test:
  tools/_boattest.gd via /tmp/bt.sh (BT_PHASE= / trailer). BoatTrailer (scripts/vehicle/boat_trailer.gd): ray
  wheels, PinJoint hitch (add to tree, set position, THEN node_a/b, or it's offset), winch spring then a PinJoint at
  < 0.18 m; tow ball from the car's rearmost box (Car design "towbar", the towbar item). Straps: _carrier() takes
  the "trailers" group. Forge Vehicles tab: Boats (steering + motor pickers, refit the aimed boat), Trailers, Cars.
  MarineKit (scripts/world/marine_kit.gd): ramp / jetty / pontoon from two clicks, one mesh in 4 surfaces + one
  trimesh, Label3D signs; ForgeWorld tool 7 (key 8), saved as "marine" in world.json with the water height ("w":
  the river bodies aren't there at load). Ramps grade the ground (5 m vertices: slab edges go 1.2 m down to hide
  it) and add a seal road piece for the tyres plus a painted car park. Buildings.add_blocker / remove_blocker keep
  trees off. Test: tools/_forgetest.gd FT_PHASE=marine FT_X=-283 FT_Z=18 (Murwillumbah: finds banks, builds all
  three, boats and a trailer into the Forge layout for screenshots). OSM slipways / piers not placed on the map
  yet (Overpass was down overnight).
- 0086: Floods (scripts/world/floods.gd, main.floods): level rises with SkyCycle.rain above 0.6 (RISE, DRAIN), Forge
  hold (set_hold; env FLOOD=3 for shots), one 6 km sheet following the camera with the river shader (use_sea_mask:
  not drawn on the open sea; `rough` uniform). WaterLevel no longer uses physics bodies for the rivers (their
  triangles are indexed in 8 m cells on first ask: rays from wheels and feet stood on the water); the sea only
  counts seaward of the coast or where the ground is below sea level; WaterLevel.dry rects (Tweed City basement).
  Car._wade (drag, lift, drowned engine), player swimming and riding boats (aboard: carried in the boat's frame with
  a collision exception, ray onto its deck). Tests: _forgetest FT_PHASE=flood; _boattest (BT_AWAY=1 keeps the
  player off the boats).
- 0087: 20 more generated plants. make_tree_tex.py: KINDS alt (odd leaf colours) and fl (flowers: cluster / brush /
  star, placed on drawn pixels), bark_scribbly, fronds "banana" and "blade". gen_trees.py: forms grasstree, bamboo,
  clump (grass; empty bark mesh skipped). Built and baked only the new keys (VEG_ONLY=comma list; the texture script
  is deterministic, existing pngs come out byte-identical); new tex .import files set to VRAM + mipmaps. veg.gd: new
  DEF weights, imported banana/bamboo weights emptied, small layer gets a "dune" group (spinifex, from the beach mask).
  Look-dev: /tmp/ld.sh with LD_PLANTS and LD_CAMS ("name:x:y:z:yaw:pitch", radians).
- 0088: ForgeWorld.town_fill(corners, style, density) (tool 8, key 9; TOWN_STYLES): long streets along the zone's
  longest edge clipped to the polygon (Geometry2D.intersect_polyline_with_polygon), cross streets, lots along the long
  streets (corner tests inside the polygon, skipped near cross streets or on Buildings.blocked), main street / civic /
  farm extras; one undo entry. Test: _forgetest FT_PHASE=town (FT_STYLES=0,1,3,4). Buildings far LOD: _lod_thread
  also builds a one-surface vertex-colour mesh (colours from _flat_col: material colour x texture average, learnt
  on the main thread the first time a key is missing, then the cell rebuilt); near cell mesh to FLAT_R + 30 with
  shadows off, a "Shadow" child (flat mesh, SHADOWS_ONLY), a "Far" child from FLAT_R. shot.gd prints draw calls.
  _forgetest FT_PHASE=census lists visible geometry by owner and surfaces.
- 0089 (sky, seats, bandits, empty map, forests, sounds, birds and cattle all shipped in this one patch), sky and
  puffs: shaders/sky.gdshader rewritten (atmosphere, horizon haze, forward scatter, dusk glow / earth's shadow / belt
  of Venus via the `dusk` uniform SkyCycle sets, limb-darkened sun, Milky Way, domain-warped lit clouds). PuffFX
  (scripts/world/puff_fx.gd + shaders/puff.gdshader): camera-facing CPUParticles quads (INSTANCE_CUSTOM x angle,
  y age, z random), noise lump, pseudo-sphere sun lighting (SkyCycle calls PuffFX.light each frame), soft depth
  fade; kinds soot / dust / spray. Car: roost spray puffs, _dust_p dust per wheel on dry dirt, sand and gravel.
- 0089 seats and bandits: Car seats: occupant(i), has_seat(1 passenger: cab wider than 1.3 m; 2 gunner: a MountedGun), seat_world(i),
  can_mount() (car_tray or a " cab" name), fit_mount(on) (design.gun_mount, mount_ammo). MountedGun
  (scripts/combat/mounted_gun.gd): procedural M1919 on a pintle, Gun def "m1919". Player.seat / _ride, NPC.ride(car,
  i) with its own perception from the seat. Car AI hooks (ai, ai_thr, ai_brk, ai_steer). Bandits
  (scripts/world/bandits.gd): patrols on assets/roads/patrol_graph.json (tools/patrol_graph.py from rg_graph.json),
  virtual far / physical within PHYS_R, pure-pursuit driving, state patrol / wary / stop / fight / search from the
  crew's suspicion. veg.cover_at() for hiding. Env BANDITS_OFF, BANDIT_UTE (always a gun ute). Test: _forgetest
  FT_PHASE=bandit; shot mode "ute".
- 0089 empty map: settings world_kind "empty" (env WORLD_KIND): roads._empty_drop (assets/roads/empty_drop.json from
  tools/empty_map.py) drops town streets; main._empty_world wipes buildings, servos, yards, landmarks, streets.
- 0089 forests: veg.forest_type (rain, wetscl, dryscl, swamp, pine; 32 m cache), pine plantations in rows (_plant_block,
  _plantation), under_<type> understorey groups, forest-floor litter cards (tools/make_litter.py ->
  assets/veg/litter), slashpine0 and log0 baked.
- 0089 sound, birds, cattle: Ambience (scripts/world/ambience.gd): beds (rainforest, day birds, cicadas, night frogs, swamp frogs) from the
  habitat round the camera (veg masks + forest_type), time and rain; calls (kookaburra, whipbird, magpie, crow,
  cockatoo) placed 30-130 m off from windows of the recordings (CALLS w); Ambience.ground_kind for footsteps
  (Player._footsteps, assets/audio/steps). tools/synth_sounds.py makes the whipbirds and the steps. Env AMBIENCE_OFF.
  Cattle: Animal "cow" (three Brahman coats split from the Sketchfab file by Blender; walk only, HeadDown
  SkeletonModifier3D lowers the neck to graze; passive: alert, amble off, run only at a shot; moos), herds from
  AnimalDirector._cattle on pasture (COWS_OFF). Birds (scripts/world/birds.gd): flocks of crows, cockatoos (the
  pigeon model), gulls, a wedge-tailed eagle (the eagle tinted); perch in veg.trees_near crowns or on the ground,
  take off when you come near or at a shot (Hearing.emit tells Birds), flap/glide flight with banking, land; env
  BIRDS_OFF. Shot modes "cows" and "birds".
- 0090: GunAudio (scripts/combat/gun_audio.gd) plays every shot: close / far layers by class (CLASS by gun key),
  delayed d/343, the listener's place tail (tail_open/forest/town/indoor), terrain echoes (_echoes: 12 bearings, the
  first rising face, cached 4 s), pass_by() snap / whiz. Recordings: SSE Library GUNS (archive.org, CC0) cut and
  shaped by tools/guns_audio/cut.py; tails and snaps from tools/guns_audio/tails.py. Storms (scripts/world/storms.gd):
  cells (pos, vel, r, i), local_cloud / local_rain / gust read by SkyCycle, lightning (_bolt meshes, flash, OmniLight
  near), thunder by distance (assets/audio/weather/thunder_close/mid/far, SSE WEATHER). Sky shader draws cells from
  uniform arrays cells[4] / cellx[4]. Env STORMS_OFF. RoadWrecks (scripts/world/road_wrecks.gd): verge wrecks and
  roadblocks off the patrol graph; Bandits._lane / _drive ask blocked(). ScavCamps._beacons: smoke plume and night
  glow per camp within 7 km. Shot modes "storm", "roadblock", "wreck", "plume". Sky shader: no pow() of negatives
  (NaN spread to the sky light: black ground).
- 0091: Forge Z: press = undo (_undo, ui_undo / ui_nope sounds), hold past Z_HOLD (0.45 s) = toggle. main.wipe_extras()
  (servos, yards, landmarks, Streets.fences_off) on clear-all. Veg._solid_trunks: bark LODs stripped (seam cracks).
- 0092: Animations: assets/characters/ual_loco.glb and ual_zombie.glb, trimmed from Quaternius UAL1/UAL2 (CC0, the
  originals in /home/claude/ual) by tools/ual_trim.py (Blender); tools/setup_ual.gd writes ual_bonemap.tres and the
  retarget .import settings. Rig.CLIP_SOURCES starts with them; "unarmed" has a jog tier (locomote). The rifle set is
  still the army pack (UAL has no rifle locomotion).
  Swash (scripts/world/swash.gd): Swash.apply() adds UNIFORMS before fragment() and BLOCK at the very end of
  Terrain3D's generated shader (after the roads' and the ground key's blends), main._swash_later() two frames after
  the terrain's in. Textures go to Terrain3DMaterial.set_shader_param as RIDs (an Object errors in the compat
  renderer). Heights in the block come from interpolated_height() (the triangles zigzag the run-up line); only on
  the open coast (sea_dist: near the line, and 90 m east / north-east well out to sea). SWASH_OFF=1. Look at it
  under Vulkan with tools/_seatest.tscn SWASH=1 (the ground gets the same block; /tmp/seatest.txt can carry a 5th
  number, the grid spacing: a 1 m bicubic crop looks like the terrain's filtered heights). SEA_GAP = seconds between
  the 4 frames.
  Soft water edges: sea.gdshader and water.gdshader ALPHA from the vertical depth (fades over 6 / 8 cm), edge foam a
  band just in from the line.
  Coast: tools/coast_fix.py takes the waterline from the photo wherever it covers the coast band (blur 3 px), the
  survey's only past it; the photo's sea counts as ocean too (the survey's sea surface sits at 0.1-0.3 m in the bay
  north of Fingal Head); creeks the photo shows (pwat_g: a stricter still-water colour test) are never dammed by the
  beach band, never filled as hollows, and are "inland" in sea_dist (dark still water, no surf). tools/water_check.py
  /tmp/tdn name:x0:z0:x1:z1 ... draws the game's water (red) against the photo's (yellow) -> /tmp/wc_<name>.png
  (the yellow blobs inland are trees and roofs the photo test takes for water). tools/coast_check.py reads the 16-bit
  sea_dist now.
- 0093: Mangroves: tools/mangroves.py fetches the Tweed LGA vegetation map (VIS 3912, CC BY) as a raster from
  mapprod3.environment.nsw.gov.au (MapServer export, layer 2, EPSG:4283; rows = N * KX / KZ or the server stretches it
  to square degrees) and writes assets/world/mangrove.png (10 m from (-8960, -20480): r mangrove, g metres to open
  water x4, b metres in from the landward edge x4; imported as Image). Veg: mangrove_at / _mangrove_kind /
  _mangrove_ground; in the mangroves the tree layer places greymangrove0 / rivermangrove0 / redmangrove0 (ground -0.7
  to 2.6 m, not under more than 0.8 m of water), the small layer young ones, no grass. Models: gen_trees.py stems /
  pneu / props / drops keys (grow() split into _grow_one; "stems" draws no random number unless set, so the old trees
  regenerate the same); textures in make_tree_tex.py (0.2.93 section). tools/mangrove_floor.py writes
  assets/world/mangrove_floor.bin (control patch "GFX1": wet mud under river mud) laid by CoastFix after the beds.
  Ground cover on slopes: veg._build shears grass cards, scan clumps, the small layer and the litter by the ground's
  gradient over each one's footprint (Basis columns (1, gx, 0), (0, 1, 0), (0, gz, 1)): the foot follows the slope,
  verticals stay vertical.
  AirDrops (scripts/world/air_drops.gd): _start picks dry open ground 400 m - 1.4 km off, start_at(tgt) flies a
  procedural Hercules (assets/audio/airdrop/plane.ogg from tools/synth_plane.py) over at ALT over the highest ground on
  the track, releases 170 m short, canopy opens, lands -> StaticBody with container "airdrop" (Items LOOT "airdrop"),
  red PuffFX smoke SMOKE_T s, strobe at night, Hearing.emit "crash", Bandits._spawn near it (60 %). Env AIRDROP_NOW,
  AIRDROPS_OFF. Shot mode "airdrop:x:z:cam_off:fall|land" (time runs 8x while it comes).
  Rifle set: Rig._rifle_mixes builds rifle_idle/walk/jog/run_mix in the clip pool: the UAL clip with the soldier
  clip's arm tracks (ARM_BONES) stretched to its length.
  Shots: cam mode hides the player (SHOT_SHOW_PLAYER=1 keeps him); veg-heavy shots with WORLD_KIND=empty (a full
  forest plus a town OOMs the sandbox).
- 0094: Valley fog: tools/valley_fog.py (from /tmp/tdn) writes assets/world/valley_fog.png (20 m from (-10240, -20480),
  1792 px: r top / 2, g hour the morning sun first lights the ground ((h - 5.5) / 6.5 x 255; horizons toward the sun's
  path at 4-degree azimuth steps), b floor / 2, a land; imported lossless, no mipmaps). ValleyFog
  (scripts/world/valley_fog.gd) draws shaders/valley_fog.gdshader on a full-screen quad (POSITION = vec4(VERTEX.xy,
  1, 1), render_priority 120): 28 steps from the eye to the depth buffer inside the slab under y_top (the highest top
  within 9 km, worked out every 0.5 s); burn = (tod - sun_hour - 0.2) / 2.2 h, none while the clock's stopped. at()
  is the same in GDScript; cam_in -> SkyCycle._target_fog (the near fog). SkyCycle.vfog: weather "fog" is now a
  foggy night (often picked on clear evenings, builds from 19:00, ends at noon); the Forge's "Valley fog" slider.
  Test it under Vulkan in tools/_seatest.tscn with VFOG=amount VFOG_TOD=hour VFOG_TOP=m (it works in compat shots
  too). Env VFOG_OFF, MANUAL_WX="amount,fog" (the Forge's sliders), TOD_RATE (the clock's speed).
  Weather in places: sky.gdshader's cloud ceiling is in world space (POSITION + d.xz * (2200 - y) / h) and its cover
  rises toward Storms' cells (cellx.w 1 = a shower: no tower, no lightning); `cover` is the cover between systems
  (SkyCycle.base_cloud / _base_cover), `cover_here` the local one (sun disc, stars). Storms._systems keeps 4 showers
  ("rain": the Forge's 0.55-0.85 or the day's weather) or 3 storms (the Forge's > 0.85), one coming over; rain only
  from the cells when Storms runs. tools/_birdlab.gd renders the bird models side by side.
- 0095: SEE-THROUGH TRUNKS were foliage.gdshader: ALPHA_ANTIALIASING_EDGE / ALPHA_TEXTURE_COORDINATE were only set in
  the leaf branch, so on the bark the edge test divided by the slope of a zero coordinate. All four are set for both
  now (bark: ALPHA 1, edge 0). tools/_trunklab.gd reproduces such things under Vulkan (a tree as veg.gd draws it).
  veg.gd uses the baked meshes as they are again (_solid_trunks unused).
  3D clouds: sky.gdshader render_mode use_quarter_res_pass; in AT_QUARTER_RES_PASS clouds() marches 64 steps from
  POSITION through BASE 1500 .. TOP_MAX 11500 (cover_at: the cover noise + Storms' cells: storms flat-topped at 10.5 km
  with anvils, showers to 4.8 km; cloud_d: shape3d / detail3d NoiseTexture3D from SkyCycle), 5 light steps toward the
  sun; rain_shafts() are cylinders under the cells worked out analytically; the main pass lays QUARTER_RES_COLOR
  (premultiplied) over the sky; the radiance cubemap gets only an overcast tint. SkyCycle.drift moves them. Not in
  the compat renderer (no quarter-res pass: shots show no clouds). tools/_skylab.gd: the sky alone under Vulkan,
  cells placed by hand. Roads.tangents_x / with_tangents for meshes drawn with normal maps.
- 0096: LOCOMOTION is Mixamo (rig.gd SETS unarmed/rifle: loco_idle / loco_walk / loco_run / loco_sprint /
  loco_crouch_walk; crouch idle still UAL's Crouch_Idle). Pipeline: download in the user's Chrome (FBX Binary, Without
  Skin, 30 fps, In Place; the dialog forgets "Without Skin" in a new tab), he drags them to Drive WASTELAND/mixamo
  (folder 1AIOqwyKEiOiNAkAsVMlZB-fGamvPLmqy; the Drive connector's search_files lists the file ids, curl fetches them)
  -> assets/characters/mx_src/*.fbx (git-ignored, export-excluded) with the Mixamo retarget in the .import
  (_subresources "PATH:Skeleton3D", mixamo_bonemap.tres) -> tools/bake_mixamo.gd, which now ADDS to mx_clips.res (the
  melee FBX aren't in the workspace; same name replaces). Clip names starting loco_ loop (Rig._strip_root_motion).
  SETS speeds = the ground speed each clip was captured at: tools/_stride.gd (the planted foot's slide with the hips
  held). Mixamo's "Jogging" was 1.5 m/s (unused, kept out). tools/_mxlab.gd renders poses (Rig works under -s).
  CLOUDS IN FRONT: shaders/clouds.gdshaderinc holds the cloud and rain code (clouds(... tmax, N, NL), rain_shafts(...
  tmax)); sky.gdshader includes it (64 / 5 steps, nearly no dither: the per-pixel one showed as a chequer scaled up
  from the quarter-res pass); scripts/world/cloud_front.gd + shaders/cloud_front.gdshader is a fullscreen quad
  (render_priority 110, under the valley fog's 120) marching only to the scene depth on non-sky pixels, with an early
  out when the line of sight can't reach the cloud layer before the ground. It copies the sky material's uniforms each
  frame (CloudFront.SHARED). Off in compat. tools/_skylab.gd TERRAIN=1 adds a plain, a ridge and the quad.
  VEG: _tri_low() = the lower of the two triangulations of the 5 m terrain square (Terrain3D draws flat triangles,
  get_height is bilinear): ground cover sinks to it. tools/decimate_veg.gd swapped the scanned undergrowth's full
  detail for its own LOD (KEYS=key:target; DRY=1 lists the LODs; leafy plants lose their leaves past ~25%).
  PERF: roads' tiles cast no shadows; Vegetation.low_shadows (shadow_quality 0: no scrub shadows); viewport
  mesh_lod_threshold 4 / 2 / 1 / 1 by shadow_quality. Bug reports' frame_ms is Performance.TIME_PROCESS. Storm dust
  (Storms._dust_tick) only on bare ground.
- 0097: ROADS HD: Roads._setup_overlay's terrain blend lays road_asph_alb / nrm / rgh (the road material's asphalt)
  over the cascade colour at world uv * asph_scale: the albedo as a multiplier round its own top-mip average, skipped
  on bright or saturated pixels (the paint). BOAT DECKS: BoatGen._deck wound its triangles the wrong way (culled from
  above): [0, 2, 1, 0, 3, 2]. tools/_boatlab.gd renders BoatGen's boats (HULLS=..., CAM=top|side|q, OUT=).
- 0098: TREE LOD BANDS (veg.gd): tree cells keep their transforms (meta "tx") and get three MultiMeshInstances per
  kind (meta "mm_<kind>" = [near, mid, far]); _rebucket sorts the trees by distance (BAND_NEAR 45, BAND_MID 130) into
  the multimesh buffers (12 floats a tree); _rebucket_some re-sorts up to 2 cells a frame once you've moved
  BAND_STEP (12 m), only cells near enough to hold near/mid trees. Band meshes: _lod_mesh(mesh, frac) = the baked
  LOD nearest frac of the triangles, keeping the deeper LODs (_bands_of caches, 0.4 and 0.25). Felling re-sorts the
  cell (felled ones skipped). The headless (dummy) renderer doesn't keep multimesh buffers: test under xvfb.
  ROAD WEAR (roads.gd terrain blend): rd_edge Voronoi cracks (0.42 m crocodile plates where dmg is high, 2.6 m
  blocks), rd_pothole (4 m grid, chance by dmg; x depth, y rim, z holds water in the dry), puddles from ground_wet
  (global shader param, SkyCycle.wet; env WET= forces it) in potholes and noise low spots; road_wear uniform scales
  it all. seal = grey (asphalt) vs a saturated dirt track (no cracks there).
- 0099: Vegetation.RETIRED lists the imported / scanned kinds (no weights, not loaded, not in the Forge palette);
  generated groundfern0 / elephantear0 / brushshrub0 (gen_trees.py species groundfern, elephantear, brushshrub) in
  their groups. _load_scans loads grass_medium_01 only. NPC: _physics_process_inner ticks at 60 / 30 / 15 Hz by
  distance to the player (_lod_acc, _step_k: the slide and gun bursts scale by the physics steps skipped);
  _check_cars shares one vehicles list per physics step. Rig._process advances far rigs every 2nd / 4th frame.
  Settings: volumetric fog volume 32/48/64/64 by shadow quality. Backdrop: shaders/backdrop.gdshader discards over a
  160 m mask of where the Terrain3D regions have ground. Forge grading calls collision.update(true) (without true
  only moved shapes were rebuilt). Hi-vis on MH: mh_cloth.gdshader mul2 (a = 1) paints the two-tone and tape off
  the rest-pose position Outfit._rest_coloured bakes into the shirt's vertex colours.
- 0100 (patch file patch_0.2.0_0100.pck: four digits so it sorts after 0099; release.sh pads with printf %04d):
  MEASURE: Prof.perf() (120-frame ring: frame / process / physics / renderer cpu / gpu via
  viewport_set_measure_render_time on Prof.vp_rid, set by main), on the F3 line and in bug reports (perf, primitives,
  benchmark). scripts/benchmark.gd: Esc menu > Benchmark or env BENCH=1; 3 legs (LEGS) of 240 m at 12 m/s after
  SETTLE 15 s, player frozen and dragged under a free camera; user://benchmark.txt. (The sandbox is too slow to
  finish a leg in a dense town: untested end to end.) TERRAIN OCCLUDERS: tools/terrain_occ.py (/tmp/tdn) ->
  assets/world/occ_h40.bin / occ_h160.bin (lowest ground within a step, -1.5 m, so never above the ground);
  scripts/world/terrain_occ.gd streams 1280 m chunks of ArrayOccluder3D to 6 km (40 m within 1.8 km). project.godot
  rendering/occlusion_culling/use_occlusion_culling=true (it was off: the building occluders did nothing). The
  export include_filter lists the .bin data files: a new one must be added there (mangrove_floor.bin wasn't).
  PHYSICS stays 120 Hz: tools/_drivecheck.tscn with PHZ=60 showed 263 N/step settle chatter vs 3 at 120. Animal
  ticks by distance like NPC. Veg: far band no shadows unless shadow distance > BAND_MID + 40 (Vegetation.far_shadows);
  small / grass / scan cells 96 / 24 / 12 m. Car._part_lod: parts < 0.5 m range 30 m no shadow, < 1.2 m range 110 m.
  main._npc_cap: awake NPC cap [16,24,32,40] by shadow quality, beyond 45 m and idle/wander/patrol only.
- 0101: TREES were missing 0098-0100: _rebucket appended to (bufs[b] as PackedFloat32Array), a copy (packed arrays
  are values), so every band was empty. Now each cell keeps "tb_<kind>" (all transforms, 12 floats each) and slices
  into local b0/b1/b2. _rebucket_some: one cell a frame, none while the camera moves over 60 m/s. Valley fog: the
  sun doesn't burn it while SkyCycle.manual and m_fog > 0 (the Forge's slider).
- 0102 Kinsale Island (the default world; the Tweed kept behind Settings "world" = "tweed", WORLD env for tests:
  WORLD=tweed / WORLD=tropic). Generator: tools/tropic/gen_island.py (stages shape erode detail coast rivers towns roads
  out, cached as .npy in /tmp/trop; `python3 tools/tropic/gen_island.py [first [last]]`), kernels in tools/tropic/erode.py
  (numba: pip install --break-system-packages numba). FS_IT (fastscape iterations, 420), DROPS (1.4M). Outputs in
  assets/world/tropic/: height.bin.gz / control.bin.gz (3072^2 float32 heights at 1/64 m, Terrain3D control words; gzip,
  PackedByteArray.decompress GZIP), imported at start by WorldDef.import_terrain (0.5 s, 9 regions of 1024 from
  (-10240, -10240)); vegmask/vegmask2 (10 m, same channels as the Tweed's; vegmask2 alpha = forest type code x20:
  veg.FT_CODE), mangrove.png, roadmask.png (5 m), sea_dist.png (Tweed form, origin WorldDef.sea_origin()),
  sea_depth.png (G sqrt(depth/60), A exposure to swell), lines.bin (Roads' form), bridges.json (BridgeKit's),
  rivers.json (IslandRivers ribbons), buildings.json (lots), patrol_graph.json (Bandits), rocks.bin, world.json (towns,
  spawn, places), map.png (Forge map, 2048 px), valley_fog.png / occ_h40.bin / occ_h160.bin (tools/valley_fog.py and
  tools/terrain_occ.py with OUT_DIR=assets/world/tropic on the dump /tmp/trop/td). After re-running the generator,
  re-run those two. New PNGs need .import files (copy a Tweed one, fix paths; see the 0102 commit).
- 0102 WorldDef (scripts/world/world_def.gd): tropic(), file(tweed_path) (the island's copy or a missing path), user_dir()
  (user://tropic/ for the island's save, forge layout/world/layouts, terrain edits with island_ver.txt = WorldDef.VER),
  spawn(), import_terrain(). main.PUB is a var now (the spawn). Systems with no island data just find no file.
- 0102 Ocean (scripts/world/ocean.gd + shaders/ocean.gdshader, island only, OCEAN_OFF=1): polar grid round the camera
  (170 rings x 224, to 2400 m, snapped 4 m) + flat far sheet; Gerstner WAVES (same in GDScript: Ocean.height(), used by
  WaterLevel for the sea), surf train by sea_dist/sea_depth; global uniform ocean_t. FarCanopy (scripts/world/
  far_canopy.gd): injected into Terrain3D's shader after Swash; paints canopy past 0.6-0.92 of veg.TREE_R.
  Rocks (scripts/world/rocks.gd): 256 m cells, 4 noise rock meshes, spheres within a cell of you. River ribbons:
  scripts/world/island_rivers.gd + shaders/river_flow.gdshader (COLOR.r steepness = white water).
- 0102 New plants (tools/trees/gen_trees.py forms "liana", "climber"; species fanpalm, blackbean, beachalmond, ginger;
  leaf atlases vine/almond/blackbean, bark_vine in make_tree_tex.py). Baked one at a time with
  VEG_ONLY=key0,key1 bake_veg.gd. veg.ISLAND_ONLY keeps them off the Tweed; veg.VINE_HOST: lianas (scaled to the host's
  height) and climbers (to its trunk radius) on rainforest trees.
- 0102 FieldGuide (scripts/field_guide.gd, J): PAGES text, HINTS once each (Settings hints / hints_seen).
- 0104 Island terrain: fastscape's jitter stops 40 iterations before the end and h20 is smoothed (sigma 0.85 cell)
  before upsampling: D8 routing left one-cell diagonal ribbing everywhere (check slopes with a hillshade crop of
  h5d/h5g before shipping). WorldDef.VER tropic2 (old Forge terrain edits ignored). FarCanopy noise at non-dividing,
  rotated scales.
- 0105 Island: fastscape kd_steps (KD_STEPS 5, hillslope creep run five times a step) and TOP 920 m: the old ranges
  were mostly over 60 degrees. Thermal 30 passes at 0.8 rise a cell. A* blocks steps over 1.5x the road's grade (main
  0.095, tracks 0.2). vegmask town channel x0.5 on the island (veg skips everything over 0.55: that's for the Tweed's
  YardGen). Town sites: over 5 m, off mud, 0.9 r from the sea; lots ground > 2.5 m, 35 m inland. Check before shipping:
  road profile grades in /tmp/trop/roads.json, a VC_AT plant count at the spawn (tools/_vegcount.gd).
- 0106 Island marine: gen_island.py site_marine() (in stage_roads, MARINE per town kind) writes marine.json
  {structures: [{kind jetty|pontoon, a, b, o, w, town}], boats: [{hull, x, z, yaw, moor}]}; access roads to each jetty by
  A* (route() closure). Runtime scripts/world/island_marine.gd builds them with MarineKit (same as Forge marine) and
  spawns Boats with Boat.moor {pos, yaw} (lines pull it back; cast off when driven; frozen and physics off past 350 m).
  BOATS_OFF=1 skips the boats. Test: tools/_marinetest.gd autoload (MT lines).
- 0106 Towns: TOWNS radii 560/160/360/240 and GRID per kind (cross streets, back streets); levelling capped at 420 m;
  the port sited 0.45 r from the sea. Houses: HOUSE_MIX / island_house() -> BuildGen subs qlder/tropic, cottage/pole,
  brick/besser, two_storey/highset (and cottage/shack near the water). In BuildGen.plan() guarded branches ("x" when
  sub == ...) must come BEFORE the plain "x": branch (match takes the first that fits).
- 0106 Guns: 10 more in Gun.DEFS (assets/guns/<key>/scene.glb, credits in assets/guns/credits.json); glb_slim_post.py
  --solid for models whose materials are all BLEND. Forge "Weapons & items" tab (forge.gd _items_page, entry type item).
  Boat models: assets/boats/<hull>.glb via BoatGen.model(); BoatSpecs.MODELS yaw/dy; BOAT_CODED=1 for the code hulls.
- 0107 Island infrastructure. Generator: site_strip_rail() (airstrip and cane tramway as lines of kind "strip" / "rail",
  NOT_ROAD: graded and painted like roads but no lots, patrols or streets; rail bridges are trestles, not in
  bridges.json), site_pads() (graded pads -> features.json: oval, park, cemetery, caravan, depot, watertower,
  lighthouse, mast, airstrip apron, tramway with trestle flags and level crossings; Turtle Bay's boat ramp goes into
  marine.json), make_roadfurn() -> roadfurn.json (poles + runs, signs [kind, x, z, yaw, text], guard rail polylines).
  Lots keep off features (make_lots reads features.json). Runtime: scripts/world/island_features.gd (Kit: vertex-
  colour mesh + glow surface + one body per feature; lighthouse beam uses main.sky.night) and
  scripts/world/island_road_furn.gd (256 m tiles near you: multimesh per kind, wires and rail meshes). IslandMarine
  grades the ramp's ground at load (Terrain3D set_height). Streets: ISLAND_DIR=assets/world/tropic
  python3 tools/make_streets.py (no Overture: give-ways/stops/bus stops by rule; its own poles off, the generator's
  have wires). Env offs: FEATURES_OFF, ROADFURN_OFF, BOATS_OFF.
- 0108 Town plans: gen_island.py town_layout() per kind (port grid off its wharf + "mainst"; surf esplanade traced on the
  sea-distance level (_trace) with a mainst middle; bay foreshore traced at 55 m + lanes up the slope + a contour top
  road; hill: contour lanes). Port siting is on the shore (stage_towns: wharf, inland, works side), with a seawall and
  reclaimed land (h >= 2.9 behind it; land5/dl5/ds5/mud5/sandy5 rewritten from *_0 copies so towns can re-run).
  KIND "mainst" hs 8 (angle parking painted by make_streets in island mode). make_lots: main_street_lots() first
  (civic then SHOPS, sub "type/0/3.5/NAME"), corners_clear() keeps every lot off every road edge. grade_profile takes
  the real point spacing. Marina berths: MarineKit.berths (world centre, yaw) and boats with "berth": n.
  Checks: python3 tools/tropic/island_check.py (lots/poles/signs/boats/features/grades), _marinetest.gd,
  _islandfeattest.gd. Streets, Roadside and IslandRoadFurn follow a camera that's > 60 m from the player.
- 0109 Reef: stage_coast W (reef width per bit of shore from exposure, rock, lee, turbidity) carried out to sea
  (reefw5, clear5 saved), crest/flat/slope/moat profile; make_coral -> coral.bin (x, z, y, size, yaw, kind, top);
  scripts/world/island_coral.gd (multimesh per kind per 256 m cell, colours per instance, solid near the top).
  Caustics: scripts/world/caustics.gd patches Terrain3D's shader after the swash (uniform _cau_day from the sky every
  2 s; CAUSTICS_OFF=1). Ruts: (0110: rut_marks.gd removed, see SoftPatch).
- 0109 Outposts: ScavCamps picks lots (HOLD kinds, few neighbours, 600 m apart) and marks Buildings.outposts;
  Buildings._board_outpost boards windows (inside, 3-4 planks) and outer doors but the rearmost when the full
  building is made. Dressing: scripts/world/outpost_kit.gd (sandbags multimesh from assets/props/sandbag.glb, razor
  wire lines, tin fence, lookout tower, plywood signs). Camps, streets, road furniture build where a far camera is.
- 0110: SoftPatch (scripts/world/soft_patch.gd): SoftGround's depth grid on the terrain's own soft ground, both worlds.
  Car: on terrain with w.tsoft (Car.TERRAIN_SOFT by texture id), the ray adds SoftPatch.depth_at(hit) and the press
  step calls SoftPatch.press(kind, point, w.lastp, ...) (swept from last step's contact so fast tyres leave a solid rut);
  -1 back from either = no tile / too far from the camera (NEAR 220 m) and it falls back to SoftGround.settle().
  Tiles: 16 m, 161x161 at 10 cm (edge rows shared and pressed in both), static dict SoftPatch.tiles, MAX 32, oldest
  touched recycled. One shared grid ArrayMesh; per tile a depth RF texture (uploaded every 0.08 s while dirty), a 17x17
  base-height texture (main.height_at every metre) and a 16x16 texture-id map. Drawing: transparent, depth_test
  disabled; untouched cells discard so the terrain shows; a pressed fragment is depth-tested by hand against the depth
  buffer at the point where the eye ray crosses the untouched surface (anything nearer hides it; anything between that
  and the rut floor, i.e. a tyre in the rut, shows through). Colour from the terrain's own albedo array
  (assets.get_albedo_array_rid via RenderingServer.material_set_param), darker and (mud) glossier with depth.
  SOFT_OFF=1 turns it off. Tests: tools/_softpatchtest.gd (autoload X, WASTELAND_AUTOPLAY; drives a ute 32/14 psi on
  sand and on mud), tools/_softshot.gd (pictures, /tmp/shots/soft_*.png). The 0072 test strips are unchanged.
- 0111: ShopFit (scripts/world/shop_fit.gd): BuildProps.furnish hands a main-street shop's "shop" room (p.kind "shop",
  servos included) to ShopFit.fit before the old rules. Format from p.front.name then p.front.title (KEYS), else p.sub.
  Ctx (per room): door centre from the widest non-window S op, `far` = the side away from it, a decompression rect
  inside the door; helpers put / wall_run (modules along a wall, skipping ops) / gondolas (rows front to back) /
  door_counter (counter along the far wall by the door, staff room behind) / counter_line (food counter across, flip-top
  gap at the far end) / tables / window_bench / lights. ShopFit.FIX fixtures are merged into BuildProps.FIX (static var,
  FIX0 is the old table) and built by ShopFit.fixture (boxes, deterministic per key: they're cached and batched);
  NICE names them for the look-at menu. Batches holding sf_ fixtures are drawn to 45 m (each stock colour is a
  surface). SHOPFIT_OFF=1 = the old rules; SHOPFIT_LOG=1 prints each shop, =2 every placement. Test:
  tools/_shopfittest.gd (SFT_AT=x,z).
- 0111: Buildings._fix_overlaps (island only): the generator's overlapping lots (10, e.g. the fire station 0.5 m into
  the IGA) narrowed along the separating axis and shifted clear at load; lots_ver unchanged (saves still apply).
- 0111: Benchmark: Performance TIME_PROCESS is Godot's max over the last second, not the frame; the verdict is now the
  GPU time against the frame time (Prof.perf too). Per-leg game jobs from Prof.totals; then _gpu_survey toggles each
  environment effect, sun shadows and the 10 biggest children of Main, 45 frames each, and lists the ms each saves.
- 0111: tyre screech removed (TyreFX); pause menu buttons in a ScrollContainer; Forge boat ghost uses BoatGen.model.
- 0112: Workshop. Items.RECIPES carry "station": "" (anywhere), "fire", "bench" (carpenter's, the old workbench key),
  "mech", "gunbench", "farmbench"; Items.STATIONS lists them in tab order with names. BasePiece.BENCHES are drawn by
  BenchLook.mesh(kind) (scripts/base/bench_look.gd, one cached Geo mesh each; boxes() are collision only) and their
  look-at menu calls CraftUI.open_at(kind). CraftUI (scripts/craft/craft_ui.gd): tabs, recipe cards with ItemIcons,
  detail panel, Make / Make 5. tools/make_icons.gd now renders modelless items from ToolModels.make or its stand-ins
  (ONLY=id,id). Shots: tools/_benchshot.gd (autoload X; benches.png, craft_mech.png, craft_gun.png).
- 0113: BodyMods order: ragdoll | _inertia (dead blending: Rig._switch plays the new clip with no crossfade and calls
  begin_blend; per-bone rotations and the hips carry their last velocity, quintic blend; only when mods.near, i.e.
  within 30 m of the camera) -> _lean (incl. _air_pose, the jump: air, vy, air_t from Player) -> _recoil (react():
  per-part bone kicks, REACT table, a bump curve) -> _feet (ray per foot, mask 1, own body excluded; hips drop for the
  lower foot and for `land`; _leg_ik) -> _shoulders (collarbone elevation clamped to rest - 0.09 rad while the arm's
  below 0.45 up; off for zombies) -> arm IK. Rig.airborne makes locomote play the idle. Hits: take_hit(..., impulse);
  Gun.momentum() = BULLET_P[calibre] * GUN_K (12) / pellets, per pellet that hit; Melee WEAPONS "p" * MELEE_K (3);
  NPC._react: dv = J / MASS (72), balance (2.2, back at 0.9/s, legs count 1.8x) -> knock_down below 0 or dv >= 2.4,
  stumble (knock_t, push, mx_z_stumble / mx_z_flinch) from 0.3. Tests: tools/_poseshot.gd, tools/_zhittest.gd.
- 0114 (CPU in town): Buildings.INSIDE_R 40 / INSIDE_SMALL_R 25 for anything under a building's Props (BuildProps.work
  sets it on indoor props as they load, Buildings._cull_tune catches the rest), no sun shadows indoors; indoor fixture
  batches 45 m (shop fit-outs 35), batches with anything outdoors 150; BuildDoor.setup(..., ext): inside doors 40 m,
  outside 90; glass shop doors one cached mesh; window sashes 90 m. BuildGen "vc" / "vcm" / "vcl": vertex-coloured
  plain / metal / unshaded materials, Geo.col sets the colour, BuildGen.flat(key) maps a plain finish to one (ShopFit
  and BenchLook use it). tools/_cpuprobe.gd (PROBE_AT=x,z): frame times, ticking nodes (PROBE_SPLIT=1 times them),
  meshes within draw distance and who owns them.
- 0115: BuildWindow.merge_all(building) (called at the end of Buildings._build_full): closed, unbroken windows' sash
  and pane meshes appended into one "WindowsMerged" MeshInstance3D (frame + glass surfaces, 90 m), their own hidden;
  BuildWindow._wake (toggle, _smash) shows its own and re-merges the rest. tyre_dirt.wav regenerated (low-passed noise
  and gravel knocks, ~450 Hz). Zombie speeds: Rig.SETS zombie_a close_speed 1.6, zombie_c chase 2.5; NPC runners 8%,
  brutes 6%, night x1.1; _react stumble knock_t 0.35-1.4 s.
- 0116: Items.RECIPES "gun_torch" has "apply": "gun_torch" (no item made: CraftUI._target / player.torch_target(),
  player.tape_torch(g) sets stack data torch / torch_on); recipes may carry "name". player._torch_key only switches.
  player._try_get_in(car, driver_only): the look-at menu's Drive / Take the helm, garage and Forge pass true.
  Veg: cells are built by _build_async (a coroutine): _build yields (_over / _slice) once the frame's PLANT_US (1600 us)
  is spent; `budget` is cells on the go per layer; _rush (the cell you're in missing, not driving fast) lifts it to
  12 ms; _gen drops builds from before a density change / refresh_area. Driving fast (budget 1) the scan layer isn't
  built and the cards' near_hide is 0 until the clumps round you are all up. Prof jobs "plants <layer>".
  Car._active_near ignores players on foot (parked cars stay frozen); Car._part_lod: everything under the VehicleRig
  but the wheels 40 m, no shadow; VehicleRig._process sets a frozen car once; TyreFX hides spent particles and
  returns early on a frozen car. Buildings.INSIDE_R 30, INSIDE_SMALL_R 20. Tests: tools/_vegdrive.gd (100 km/h
  through the forest, plant time per layer), tools/_carmesh.gd, tools/_torchtest.gd.
- 0117: Veg._left_us: budget clamp(delta x 0.1, PLANT_US 1.6 ms, 4 ms); _rush (12 ms) only within 4 s of a camera jump
  over 150 m; fast = budget 1 or camera speed (_cam_v) over 10 m/s. Veg._rebucket is a coroutine (sliced per kind and
  every 384 trees, Prof "plants bands"), one at a time (_rb_busy), every 330 ms when fast; _tree_bands awaits it.
  Rig._lib_for(skel_path): retargeted "pool" AnimationLibrary cached per skeleton path and shared; Rig.warm_lib(key)
  from NPC.preload_models. ZombieDirector / AnimalDirector queue spawns, one a frame. Animal.preload_all from main.
  Buildings._bin(node) (from _drop_full): hidden, process off, collision layers 0, freed 1.5 ms a frame by _empty_bin
  (Prof "buildings bin"). New Prof jobs: npc model / clothes / setup, zombie spawns, animal spawns, birds, bandits,
  air drops, floods, storms, rocks, road furniture, coral, terrain occluders, wrecks, roadside, island features.
  tools/_vegdrive.gd: VD_X / VD_Z / VD_DX / VD_DZ / VD_V, VD_FLY (no fast flag), VD_NOCOLL; prints slow frames with
  node-count change. tools/_spawntest.gd: a zombie's cost step by step.
- 0118: Car._surface terrain branch caches the texture id and road-mask result per wheel (w.gk = point on a 25 cm grid,
  w.g_id, w.g_road). Car._driveline builds `pairs` (driven wheels by axle) and w.I_w once per tick. Prof
  "car driveline"; ZombieDirector Prof "zombie spawn one" / "zombie spawn drop". Tests: tools/_cartime.gd (CT_KIND:
  a car driven in circles at Turtle Bay with the player in it, cost per tick; gtute / redpickup don't pull away in it,
  vhute does), tools/_goodtest.gd (the spawner's ground checks: all microseconds).
- 0119 melee: Melee.start_swing(w) (click and tests). Hit window WIN0 0.2 .. WIN1 0.62 of w.time; _sweep_tick: edge
  points (_edge_points: along `held` -Z at 0.3/0.55/0.8/1.0 L, or both hands for fists) prev->cur against each NPC's
  Rig.sweep(a0, a1, pad) (capsules HIT_BONES/HIT_ENDS/HIT_RADIUS; pad full on head/chest/pelvis, a fifth on limbs; the
  chest capsule stops short of the neck). The arc is offset per NPC: forward to its front (ARCS[weapon:clip] = [how
  far out, mean height], seeded from tools/_meleetest.gd and relearnt each swing) and up/down to the crosshair's point
  on it. No contact by k 0.46: _strike, the camera ray (the crosshair) against the capsules. _land -> _impact (sound,
  player.trauma / kick_yaw view shake, hit-stop: Rig.frozen on both rigs for 0.04-0.14 s, swing clock paused) ->
  NPC.hit_kind "blunt" -> take_hit. Player body faces melee.face_yaw (the target under the crosshair) while swinging.
  NPC: wear[part] accumulates (blunt x0.35) toward SEVER_AT; PART_PUSH scales the push per part; legs x2.2 off
  balance. F6 (action "melee_debug"): swing view (ImmediateMesh lines, toast with the part). Tests:
  tools/_meleetest.gd (MT_W weapons, MT_AIM Face/Spine2/Hips/LeftLeg, MT_V, MT_TRACE), tools/_weartest.gd.

- 0120 melee: Melee._pick(): hand_tool, else the held hand slot's melee weapon (melee.slot_weapon "primary" /
  "secondary", set by slot_1 / slot_2 in player.gd; H clears it), else fists. Melee.is_weapon(id) (WEAPONS minus fists
  and tools); PlayerInv.can_equip lets them into primary/secondary. Charge: weapons with "charge" hold the wind-up
  (_charge_pose, held at _charge_hold) while LMB is down; release -> _charge_k 1..1.8 scales dmg, p and hit-stop;
  _play_swing starts a charged swing at swing = time*0.3 from the hold. _lunge(w) at swing start. Sounds:
  Melee.play_at(parent, pos, set) from assets/audio/melee/<set>_<i>.ogg (SND_N). New weapons: PROC models
  (_proc_model) and Sketchfab glbs (MODELS, "#Object_8" sub-mesh, MODEL_FLIP). NPC: hit_kind "spiked" (wear x0.5),
  blunt single-blow sever needs dmg >= need * 2.5; BodyMods.hit_arm / _limp (pendulum, after arm IK), npc.broken
  {Larm, Rarm, Lleg, Rleg} (legs: half speed). Tests: tools/_weartest.gd (limp/broken columns), tools/_meleetest.gd
  (equips through the primary slot now).
- 0120 AI: NPC._perceive computes dark_k (night minus _lit(): car lights, gun torch, _flash_t after the player's
  shot, which hear() sets); range x0.28 and stance x0.35 in full dark. aim_err (1 just seen .. 0.15 settled,
  _settle_aim), spread_k(), aim_wander(d) (_aim_off, a random walk); _combat: flanker (one in three by instance id),
  retreat under 35% hp, suppressing fire at last_seen for 2.5 s after losing you. bandits.gd _gunner uses n.spread_k()
  and n._aim_off. _alert no longer plays the whistle; Hearing "alarm" 35 m. Test: tools/_aitest.gd.
- 0120 soil: SoftGround.SOIL (Bekker n/kc/kphi, Mohr-Coulomb c/phi, Janosi-Hanamoto K, bulk, repose);
  sink_eq(k, N, psi, b), soil_grip() -> (mu, compaction crr), surface_of(k, tread, sink, r, N, b, defl). Car: tyre_b(w)
  (axle tyre_w), w.jl = patch length / K drives the shear curve in the driveline instead of the rubber one. SoftPatch:
  _press pushes `moved * bulk` into berms 1-3 cells each side (square to travel), capped per step; wheelspin's dig only
  30% to berms; _slump() in _process over the touched rect (3 passes to the angle of repose); depth_at is signed
  (berms down to -0.15) and -9 means no tile. The rut shader writes DEPTH (just in front of the untouched ground,
  ordered by real distance) instead of depth_test_disabled. Test: tools/_soiltest.gd; shots tools/_softshot.gd
  (SOFT_LOW=1 adds "low"; "rutdown" looks down a rut).
- 0120 tyres: garage sliders show inches (rolling diameter) and mm (width), stored as tyre_r / tyre_w in metres.
  VehicleRig._native_size measures a wheel model once; scale = diameter / its height, width / its across-axle size.
  TyreDeform: wheel materials copied into a shader (albedo, normal, roughness/metal channels, uv1) with a vertex
  flatten-and-bulge (tyre_h hub+R, tyre_n ground+loaded radius, tyre_a axle+bulge), per wheel, posed each frame in
  rig.gd. See-through or custom-shader materials are left alone. kt = 2.2 psi*6895*width + 40000*(r/0.33).
- 0120 water: IslandRivers._join_levels (tributary ends to the main river's level), COLOR.b mouth fade (river shader
  ALPHA *= 1 - b). Ocean: wider shore alpha (0.18 m), edge foam band, run-up swash in the vertex shader.
- 0121 FFT ocean: scripts/world/fft (GodotOceanWaves via ManickYoj, MIT; changed for Godot 4.7: push constants not
  padded to 16, no `readonly` on images/buffers shared between pipelines). OceanFFT (scripts/world/ocean_fft.gd) runs
  the generator (3 cascades, 256 px, 30 Hz), binds fft_disp/fft_nrm/fft_scales on Ocean.mat, sets fft_on once the
  async read-back (texture_get_data_async, layer 0) shows waves; flat after 4 s -> failed -> Ocean._fft_failed (the
  Gerstner WAVES again). Ocean._height uses fft.sample() when ok. NO_FFT=1 turns it off. On the cloud box's
  llvmpipe the compute runs without errors but the maps stay zero (even on a local device with submit/sync):
  unverified on real hardware. Test scripts were /tmp only (OceanFFT.new() under -s with forward_plus works).
- 0121 roads: tools/tropic/level_roads.py rewrites assets/world/tropic/height.bin.gz (marker roads_levelled.txt;
  --force to run again on an already levelled map would widen nothing new). Uses erode.stamp, lines.bin, rivers.json,
  buildings.json lots and features.json (kept). WorldDef.VER not bumped (Forge-saved island terrain still wins).
- 0121 melee: post_axe, fire_axe, wrench_knife, scrap_knife, kukri, frying_pan, knuckles (WEAPONS, SWING_CLASS,
  MODELS with "#node" parts, LEN; Items defs, recipes, loot). tools/_meleetest.gd takes MT_W=id,id.
- 0122: Ragdoll.resting (still 1.2 s -> bodies put to sleep, drive() poses once; wake() on push/sever or when the
  physics wakes the pelvis). shaders/kit.gdshader via IslandFeatures.kit_material() for IslandFeatures/_vc,
  OutpostKit._vc, MarineKit "vc", IslandRoadFurn._mat (timber/metal/concrete by vertex colour, triplanar, no normal
  maps). Melee: SWINGS entries [clip, strike, wind-up, band h/m/l/d], aim_band() by camera pitch, _swing_opts();
  _sweep_tick: crosshair part wins, else Melee.BAND of the look height. BodyMods.upright (zombies 0.8): straighten
  the clip's hips->neck lean in _lean. WorldItem uses Melee._model for melee weapons (Melee.has_model).
  Mixamo mx2_* baked into mx_clips.res (FBX in mx_src, git-ignored; ids in Drive WASTELAND/mixamo); tools/_mxtime.gd
  (autoload) measures strike times. River shader: no solid white.
- 0123: assets/characters/mx_src now holds only the mx2_* FBX (the loco_* sources were removed from the workspace; their originals are on Drive WASTELAND/mixamo and their clips stay baked in mx_clips.res).
- 0124 worlds: WorldDef.name() is "tropic" (Kinsale), "magnetic" or "tweed"; tropic() means any island world;
  DIR/VER are static vars set by WorldDef.refresh() (main._ready calls it first, the Esc menu reloads the scene).
  Magnetic files: tools/tropic2/real_base.py (5 m base from QLD LiDAR, GBR30, WorldCover; WORK=/home/claude/geo/work,
  WORK/centre.json = map centre lon/lat), tools/tropic2/out_magnetic.py (assets/world/magnetic/*: terrain, plant and
  sea maps, empty roads/towns/rivers files). The PNG .import files there are copies of tropic's (vegmask* etc. import
  as Image). Game frame: vertex j at X0+5j stands for the 5 m cell centred at (j+0.5)*5 from the map corner.
- 0124 fine ground: tools/tropic2/fine_tiles.py X0 Z0 X1 Z1 (game metres) fetches QLD 0.5 m, resamples to the game
  frame, eases into the 5 m map 8 m in from no-data and 24 m in from the area's edge, writes fine.pak (FIN1, zstd
  float32 128x128 tiles). "fine_tiles.py feather X1 Z1" re-feathers an existing pak. FineGround
  (scripts/world/fine_ground.gd): 7x7-tile window (RF ImageTexture + R8 tile mask) round the collision target,
  built on a worker thread; patches Terrain3D's generated shader at run time (finds "v_vertex.y = h;" and the
  w_tangent line; prints "FINE shader patch failed" and switches itself off if they're not there), sets its uniforms
  through Terrain3DMaterial.set_shader_param. Terrain tessellation_level 3 and displacement_scale 0 in Magnetic only.
  Collision: per physics frame (priority 10, after Terrain3D) Terrain3D's dynamic shapes whose 80 m square has a fine
  chunk are disabled; fine chunks are one static body each (161x161 heights, scale 0.5, instance id = the terrain).
  height_at(x, z) for main.height_at and Vegetation._height/_tri_low. FINE_OFF=1, FINE_TESS=n, FINE_FORCE=1 (keep it
  on headless), FINE_DEBUG=1, FINE_DUMP=path (the terrain shader before/after). Test: tools/_finetest.gd (autoload).
  Shots: tools/run_shots.sh "cam" mode now keeps its camera (force_cam). Forward+ under xvfb crashed in the Magnetic
  world (a thread calling propagate_notification on /root, also with FINE_OFF) - the gl_compatibility shots work.
- 0125 Magnetic features: tools/tropic2/qld_vectors.py (the state's ArcGIS layers to /home/claude/geo/vec/*.geojson),
  tools/tropic2/features_magnetic.py build() (called by out_magnetic.py: lines.bin, roadmask, patrol graph, rivers,
  coral, rocks, buildings.json lots from LiDAR outlines; returns masks for the ground/sea/plant maps),
  tools/tropic2/rock_kit.py /tmp/phrock (Poly Haven 1k glTFs -> assets/ph/rocks/mag_rock_N(_far).glb, 8 kinds:
  0-5 boulders, 6-7 faces). Rocks.gd uses them in Magnetic only (near < 120 m, far copy beyond, convex hulls).
  Rebuild the world: python3 tools/tropic2/out_magnetic.py (needs /home/claude/geo/work and /home/claude/geo/vec).
- 0126 Magnetic plants: features_magnetic.communities() rasterises the state's regional ecosystems (re.geojson,
  fetched with qld_vectors.py's LAYERS={"re": "Biota/RegionalEcosystemMapping/MapServer/2"}) into codes COMM 1-12 in
  vegmask2.a (x20); veg.gd FT_MAG / FOREST["m_*"] / "under_m_*" / GRASS_MAG (grass density and height per community),
  and on Magnetic its "wet", "open", "beach", "town" groups are replaced. F9 state.json: world, vram_mb, terrain,
  fine_ground, plants_here, town_here, buildings.

- 0127: new species in tools/trees (make_tree_tex.py KINDS bloodwood/kapok/plum, BLADES grass tints; gen_trees.py
  SPECIES bloodwood..saltcouch), baked via bake_veg.gd GEN (VEG_ONLY=gen after copying /tmp/trees_out/*.glb into
  assets/veg/gen). Ground sand/wet_sand now Poly Haven sand_03 / damp_beach_sand; dg_gravel (roads.gd dirt on
  Magnetic). Road overlay alpha 0.955 for unsealed pieces = "no seal" for the terrain's crack code. FineGround also
  patches the far canopy (CANOPY/CANOPY_FRAG; vegmask.r; CANOPY_OFF=1). Ocean: v_swash run-up phase, edge foam from it.
  Sun shadow_normal_bias 2.6 (the "0.5 m grid" was shadow acne at a low sun); SUN_SHADOW_OFF / SUN_NBIAS for tests.
- 0128: FineGround's patch also wets the sand from the waves (WET / WET_FRAG: the ocean's run-up phase and height
  from ocean_t, sea_depth.png's exposure, sea_dist.png's inland metres; WET_OFF=1); out_magnetic.py no longer paints
  wet_sand on land. Textures go to Terrain3D's set_shader_param as RIDs (an object there logs material_set_param
  errors). Ambience: surf (3 AudioStreamPlayer3D on the nearest shore, from Ocean._out every 30 m to 420 m), beds
  surf_far / wind / gust (SSE Library, CC0). Ocean's swell now follows sky._wind (it read a "wind" that wasn't there).
  Magnetic ground slots 0/2/3 = mag_litter / mag_granite / mag_grit (main.gd GROUND_MAG, Car.set_world_ground,
  out_magnetic.py GROUND); their .import files must match sand_*'s (VRAM s3tc, mipmaps) or Terrain3D shows a
  checkerboard. Terrain3D projection_enabled (steep faces) and macro variation (noise_texture RID + two tints;
  MACRO_OFF / PROJ_OFF). GrassBlades (scripts/world/grass_blades.gd + shaders/grass_blade.gdshader: two MultiMeshes of
  4 m blade patches, data texture 96 m round the camera from a worker: height, density by ground kind/community/roads/
  lots, tall, dry; GRASS_BLADES_OFF). WindFX (dust, leaves, blown sand GPU particles; WIND_FX_OFF), HeatHaze (canvas
  layer -20, horizon band; setting heat_haze, HEAT_HAZE_OFF), SpatialSound (Muffled bus with a low-pass for anything
  behind walls or hills, Master reverb from 14 rays; SPATIAL_SOUND_OFF). F9: sound, grass_blades, heat_haze.
- 0129: plants are put on the 5 m ground (veg._height / _tri_low no longer read FineGround) and lifted in their shaders
  onto the half-metre ground where the terrain draws it: shaders/fine_lift.gdshaderinc (global uniforms fine_g_tex,
  fine_g_mask, fine_g_rect, fine_g_par: FineGround.ensure_globals() from main.ensure_globals(), set in _globals() and
  _process; included by foliage, grass_scan, grass_card, litter). Litter cards are shaders/litter.gdshader, 3x3.
  GrassBlades rebuilds on FineGround.win_ver. FarTrees (scripts/world/far_trees.gd, shaders/impostor.gdshader):
  impostors baked by tools/bake_impostors.gd (needs xvfb GL: assets/veg/imp/trees.png + trees.json, 8 kinds x 8x8
  hemi-octahedral views); 512 m squares on a worker, TREE_R .. 4 x TREE_R (1.8-4.5 km); FAR_TREES_OFF.
  Astronomy (scripts/world/astronomy.gd, Sky3D's TimeOfDay maths): SkyCycle.astro, date0 (today's date) + day_n;
  sky.gdshader astro_on: assets/sky/milkyway.jpg (ESO, CC BY 4.0) via sky_eq (Astronomy.sky_to_equatorial) and the
  galactic matrix, moon.jpg (GPoSM, MIT) lit by sun_w (phases); ASTRO_OFF. Tropic fair-weather cumulus builds in the
  afternoon (_base_cover). BT (scripts/ai/bt.gd: Selector/Sequence/Cond/Act) and ScavBrain (scripts/ai/scav_brain.gd)
  replace the scavs' match in npc._think_scav (NPC_BT_OFF goes back); cover via rays from candidate spots (3.5-14 m)
  to the target's head; F9 npcs_near.brain / in_cover; test tools/_covertest.gd (as an autoload). LimboAI not used: a
  GDExtension needs a new base build. Floods are off on the tropic worlds (the sheet showed over the shallows).
- 0130: slope sinks: fine_lift_sunk(org, base, r) in shaders/fine_lift.gdshaderinc (the half-metre ground's steepness
  under it: foliage r = 0.55 x scale, grass clumps 0.4 x scale); veg.gd trees/canes sink 0.08 + 0.55 sc tg + 0.35 of
  the drop over 1.2 sc; grass/scan/small add 0.25-0.3 sc gl; grass blades sink 0.05 + 0.3 slope (from the data).
  Melee: 12 new WEAPONS (melee.gd: "shock" s stagger + _spark, "burn" chance Fire.light; burning ones get flames on
  the held model), models assets/sf/melee2 (tools/glb_repack.py --max 512; tools/glb_prune.py keeps/drops nodes and
  zeroes a root's matrix), Items defs, RECIPES (barbed_wire, nail_baseball, shock_bat, shock_baton, fire_machete,
  rebar_machete), LOOT rows; tooltip shows Blunt/Sharp/spiked/electric/burning. Thumbnails: res://tools/_melee_thumbs.tscn.
  Zombies: zombie_detective / _jonatan / _police / _scary (tools/mixamo_rename.py, glb_repack --prefix, tools/
  glb_specgloss.py: spec-gloss materials drew black, BLEND -> OPAQUE except hair; .import retarget subresource with
  the Skeleton3D path, copied from zombie_fuse's), in Outfit.UNDRESSED. Thumbnails: res://tools/_zthumbs.tscn.
  CharacterScreen rewritten (PEOPLE: key, name, man?); test tools/_charshot.gd (as an autoload).
- 0131 (the user's melee spec, the parts he picked): melee.gd swing phases WIN0 0.3 / LANDS 0.4 / WIN1 0.5; a click in
  the last 0.15 s queues (_queued); out of stamina _tired: _tk 0.65 (swing advances dt*_tk, clip lands stretched),
  half damage and push; hit-freeze 0.035 s edged / 0.065 s blunt (still the local freeze). COMBO [180,0,315] by
  _combo_i (reset after 1.2 s idle); DIR_CLIPS class -> degrees -> clip; _next_clip() picks aimed > low band > combo
  (the charge pose stores it in _pending). Right button held (not a TOOL_MENUS tool): readying, player.gd sends mouse
  motion to melee.ready_mouse, swing_buffer (unit circle), snap_deg() to 8, released at >= 0.25 swings that way;
  the ring is _ring (CanvasLayer 5). NPC crawler: _crawl_look() (anim_set "zombie_crawl" in Rig.SETS, idle_speed
  0.12, capsule 0.7 m) after a broken (blunt) or severed leg, knocked down, _stand_up doesn't rise; attack is an
  act_seg of the crawl, 0.45 damage, 8 % grab; net.gd turns a puppet into one from the host's anim_set. BodyMods
  lean_keep (residual stoop), shoulder_roll (both clavicles about +Z), arm_reach (upper arms about -X after the
  spine; reach_skip / IK / crushed skipped), set in npc._animate by state. Test: tools/_crawltest.gd as an autoload
  (CRAWL_SHOTS=1 GL pictures; CRAWL_MELEE_ONLY=1 headless timing).
- 0132 (the user's powered-ragdoll spec): melee: a click's way is nudge_deg() from _nudge (player.gd feeds every mouse
  motion through melee.nudge; decays over ~0.17 s): right 0, left 180, down 270, still = the other way from _last_side;
  swing_deg / swing_vec() turn it into the push in _land (55 % swing way, 30 % facing, 15 % edge motion). The tap
  combo is gone. Ragdoll powered mode: power_up / go_limp / go_dead / drop / hit / legs_gone / capture / drive_blend /
  _power_tick (velocity matching: v = target vel + gap / FOLLOW_T, lerped by strength; same for spin). BodyMods runs
  the normal pose then capture() + drive_blend() when its ragdoll is powered. Standing bodies are on no layer (the
  capsule and the bone sweep do hits); limp or getting up they're on the ragdoll layer (npc.corpse_hit sends those
  hits to take_hit). NPC: powered_set, MAX_POWERED 6, POWER_R 6 m, UNPOWER_R 9 m (_power_lod, nearest win);
  knock_down / _stand_up / die reuse the powered body; _react: Ragdoll.hit instead of mods.react and the
  stumble/flinch clips, knock-down also when legs_gone(). NO_POWERED=1 turns it off (tests). Test tools/_powtest.gd
  (autoload; POW_SHOTS=1 pictures; prints Ragdoll.pow_us, the cost of driving the bodies).
- 0133 (the user's bug report on 0132): npc.take_hit: a leg cut no longer sets killing for zombies (they crawl);
  blunt non-head blows on zombies capped at 40 % of hp_max. _react: powered zombies fall on balance <= 0 (torso
  blows take dv * 0.6, legs dv * 2.0) or Ragdoll.legs_gone() (legs average < 0.08 or the pelvis empty; the chest no
  longer counts), not on dv >= 2.4; the stumble clip plays as the pose the body's pushed toward (dv >= 0.9).
  Ragdoll.hit spreads the drain by SPREAD and shoves the parts that went with it; any hit puts the bodies on the
  ragdoll layer until core and legs are back over 0.85. Overgrowth (Apache 2.0) aschar.as read for reference:
  knocked over -> GoLimp with limp_stun 0.9 decaying 1/s, strength = 0.1 x body speed (max 0.8) toward flail/
  catch-fall poses, wake after recovery_time 1 s once slow, ragdoll_fade_speed 1-4 for the blend back. Test:
  tools/_powswing.gd (autoload; PS_CASES sledge, sledge_charged, machete_leg, bat_head, sledge_direct,
  charged_direct; PS_D distance; PS_SHOTS=1).
- 0134: Ragdoll._active_fall (limp, not dead): k = clamp(pelvis speed x 0.15, 0, 0.7) - stun (0.35 at go_limp, 1.5/s),
  x (0.45 + 0.55 x near the ground by a ray from the chest); facing the ground (chest +Z . down > -0.25) the arms are
  aimed out ahead and down (catch), else up over the face with the forearms folded (protect), head tucked, knees up
  a little when near. Targets built from the bodies (_aim: least turn of the capsule onto a direction from its top);
  lengths[] kept at build. knock_down powers any NPC that wasn't (added to powered_set; _power_lod lets it go when it's
  up and > 9 m off; only zombies are powered up by distance). Powered knock-down launch capped at 3.5 m/s.
  Tests: PS_CASES charged_direct (over backwards), charged_behind_direct (forwards onto its hands).
- 0135 weapon mods: scripts/combat/weapon_mods.gd (WeaponMods: MODS, RECHARGE, why_not, eff, label, fit/strip/
  recharge/use_charge, decorate: wire coil + barbs, nails, copper coil + battery + leads + sparks, rag + flames from
  the head region measured off the mesh). Stored on the stack: data.mods {edge, elem, charge}. Melee.wdef() (the held
  stack's eff, cached a frame) replaced WEAPONS[weapon] in the swing; held_stack(); _model(id, mods); add_flames();
  _land runs bleed (NPC.bleed_for / _bleed) and use_charge. WeaponBenchUI (scripts/craft/weapon_bench_ui.gd,
  main.weapon_bench_ui) opened from the bench's "Mod a weapon"; station "weaponbench" (Items.STATIONS, recipes for
  parts), BasePiece kind weaponbench, BenchLook._weaponsmith. New items batteries, battery_pack, fuel_bottle
  (ToolModels). Icons made for them and the 0.2.130 weapons (make_icons.gd -s for plain items; _melee_icons.gd as an
  autoload with the main scene for weapons). MODEL_FLIP fixed for 7 (tools/_melee_thumbs.tscn with ONLY=..., a red
  ball at the hand; the business end goes right). Tests: tools/_wbtest.gd (WB_SHOTS=1), tools/_meleecheck.gd,
  tools/_ends.gd.
- 0136: WeaponMods._head measures 20 slices along the held model: a head (the slices from the tip wider than 2.4x the
  grip-half median, at most 7 of 20) puts the mods on the shaft just below it, otherwise on the business end. NO_EDGE
  (pan, tonfas), edge mods need LEN >= 0.45, THIN caps the tonfas' cross-section. Melee.MODEL_TILT (post_axe -0.44).
  Check sheet: tools/_melee_thumbs.tscn with ONLY=<ids> MODS=wire,shock (or nails,fire) SHEET=/tmp/x.png (a red ball
  at the hand, the business end to the right).
- 0137: assets/mods: <name>_alb/_nrm/_orm.jpg (ambientCG CC0, packed by /tmp/pack_mods.py's recipe: 512, ORM =
  white AO, roughness, metalness) and flame_16x4.png (Unity Labs SmallFlame01, CC0). WeaponMods.tex(name, tint)
  (ORMMaterial3D, METAL scales the metalness), _section(h, z) (the shaft's cross-section anywhere), _box, _band (tape
  round shaft + part), _loft (the residue skin), flames(root, at, half, width, lit, size) -> "ModFlames" node
  (CPUParticles flipbook + FlickerLight). Fire mod = lighter + fuel_bottle + tape; decorate(..., lit). Melee._model
  (id, mods, lit); _show_weapon builds it cold and _ignite_tick lights it (click, PilotFlame at 0.18 s, ModFlames +
  ignite + burn loop at 0.45 s). Sounds assets/audio/mods (Zippo click CC0, others synthesised). Electrocution:
  NPC.electrocute(secs) (powers the body if it wasn't) -> Ragdoll.shock (rigid pose, 40 ms jitter + jolts) ->
  _shock_tick (arcs, FlickerLight) -> knock_down. scripts/combat/flicker_light.gd. Test tools/_shocktest.gd
  (SH_SHOTS=1). Thumbs: LIT=1 lights them.
- 0138 grass: shaders/grass_blade.gdshader rewritten (cubic Bezier p0..p3 with tilt / bend, wind and pushers on p2/p3,
  t^0.78 vertex spacing, Voronoi clumps of clump_size 0.55 m: c_h height, c_a lean, c_d dryness, roots pulled 22 % to
  the clump centre, side-on widening toward the camera, rounded normal eased to up with distance, col_base / col_green
  / col_tip / col_dry / col_far). GrassBlades NEAR_PER_M2 180 (4 segments), FAR_PER_M2 55 (1 segment, widen 2.2).
  Ground: fetch_ground.py pasture = ambientCG Grass003, rough_grass = Poly Haven grass_ground; main.TINT white for both.
  Spots to picture grass near the tropic spawn: tools/_grassfind.gd (autoload, prints open lawn / rough grass); e.g.
  SHOT_PLAN="g1:foot:-5602:1667:0:-0.3".
- 0139 bark: tools/trees/fetch_bark.py PICK maps each bark kind to an ambientCG / Poly Haven scan (2K), resizes colour
  to 1024 and normal to 512, matches the colour's mean to the old drawn texture in linear light (gain^0.6) and stacks
  it twice up (v runs 2 tiles for the trunk's bark_v) into assets/veg/gen/tex/bark_<kind>_alb/_nrm.png in place (the
  baked .res meshes point at them by uid: no rebake). Not done: bamboo, banana, grasstree. Patch size: bark is ~63 MB
  of S3TC, so bark and leaves ship as two patches.
- 0140 leaves: python3 tools/trees/make_tree_tex.py assets/veg/gen/tex --photo --leaves [kinds]: LEAF_SETS maps a kind
  to an ambientCG LeafSet (downloaded to /tmp/leafscan; delete after), scan_leaves() cuts each leaf out of the
  Opacity map and turns it base-left along its long axis, stamp() puts it in place of the drawn leaf polygon in
  _twig (tinted to base, scan luminance kept, a domed height for the normal). Leaf normals written at half size
  (512) to keep the patch down. Same seeds as before, so the spray layouts and cards are unchanged.
- 0141 melee: Melee.dmg_of() (20 + 55 % over 20) in _land; NPC.melee_hit flag (Melee sets it) makes a zombie's head need
  125 in one blow by hand (need/killing). Swings: Melee.SIDE / CHOP / JAB / MIRRORED; _next_clip picks the side clip,
  its "_mir" twin on alternate swings (_side toggles in _play_swing), _chop_wanted() for a chop; _mir_hand puts the
  weapon on hand_att_l with grip_xf_l. Right-button readying is off (_ready_tick returns). Mirrored clips:
  scripts/clip_mirror.gd (skeleton-space reflection through the hips' x, L/R swap), Rig.ensure_mirror(clip) adds
  "<clip>_mir" to the shared pool library. Clip finding: tools/_swingscan.gd (hand paths), tools/_swingview.gd
  (renders a clip with a stick weapon, MIRROR=1), tools/_legview.gd. Test: tools/_swing141.gd (S141_ONLY, S141_FREEZE).
- 0141 legs: Rig.legs_under (the player): during an action Rig.locomote picks the clip it would play (_pick_under) and
  _legs_tick (after anim.advance) poses the leg bones from it, thighs re-based on the walk's hips; skipped for kicks.
- 0141 benches: Items.MELEE_BENCHES, melee_recipe(), listed_at(); mod recipes "mod_*" with apply "melee_mod" /
  "melee_recharge" (CraftUI.melee_target picks the weapon). Lawns: Buildings.yard(x, z) (YARD_KINDS, YARD_R 13, FADE
  9, its own _yq grid) used by veg.gd (grass/scan/small layers) and GrassBlades._build_data (short, green).
- 0141 first person: player._process moves cam_fp forward/up with the downward look and raises cam_fp.near.
- 0142 grass: Vegetation.blades_on() (GRASS_R > 32 and blades not off): no "scan" clumps; cards' near_hide = the blades'
  radius - 3 (_card_near). Yards: GrassBlades tall 0.7.
- 0142 sky: assets/sky/stars.png (tools/sky/make_stars.py from BSC5 bsc5-short.json; its .import must keep
  fix_alpha_border=false and detect_3d off or every cell gets a star), sky.gdshader cat_stars() (px_ang from
  SkyCycle); milkyway.jpg is ESO eso0932a large (6000 x 3000, VRAM, mipmaps, textureLod by galactic latitude).
  Moon: SkyCycle._moon_now() (LUNAR_K 3.69: a month in 8 game days; placed where the sun was phase x 24.84 h ago).
  Clouds: assets/sky/cloud_shape.png / cloud_detail.png (Texture3D imports, 128 / 32 vertical slices) with nubis=1;
  top_now caps the march; caps[6] / cap_k / wind_dir (SkyCycle._find_peaks, CAP_MIN 260 m; CAP_K env to force);
  caps_march in the sky and in CloudFront. SKY_HALF / SKY_QUARTER env, Ultra = half-res. Test: tools/_skyview.tscn
  under Vulkan (SKY_CASES "tod,cover,pitch,yaw|M,label;...", SKY_CAP=1 puts a cone mountain under a cap).
- 0143 mocap: 100STYLE BVH (www.ianxmason.com/100style, per-file Google Drive links) -> tools/mocap/bvh_loop.py
  (finds a seamless steady loop, takes out the hips' x/z and turn; MIN_SPD env) -> tools/mocap/bvh2glb.py (bpy:
  clips as NLA tracks on one armature plus a skinned speck so Godot makes a Skeleton3D) ->
  assets/characters/mocap/st_loco.glb; tools/mocap/setup_mocap.gd writes st_bonemap.tres (XSens names) and the
  retarget import. Rig.CLIP_SOURCES has "mocap/st_loco"; SETS.unarmed uses st_idle / st_walk / st_crouch_*.
  tools/_shoulderview.gd renders clips on a body and prints the collarbone angles (CLIPS env).
- 0144 mocap everywhere it fits: assets/characters/mocap/st_more.glb (tools/mocap/st_more.sh: takes, loop windows,
  the GLB; bvh_loop.py now ramps the seam out so the last pose is the first). Rig.CLIP_SOURCES has "mocap/st_more";
  setup_mocap.gd lists it. SETS: unarmed jog st_jog (Rushed_FR, 2.59 m/s), "back" / "back_speed" (st_back, used by
  locomote / _pick_under going backwards slower than 1.8 x back_speed); rifle via RIFLE_MIX (st_swat_idle / walk,
  st_jog, st_back, st_crouch_* legs + soldier arms); zombie_a st_zombie_*, zombie_b st_drunk_idle / st_drag_walk /
  st_drunk_walk, zombie_c st_limp_*. Sprint, attacks, deaths, reloads, screams, charge, crawl stay the old clips.
  tools/_clipsheet.tscn (CLIPS, MODEL, FRONT env; xvfb opengl3) renders 4 phases of each clip: /tmp/sh/sheet_<model>.png.
- 0145 sprint: assets/characters/mocap/st_sprint.glb (Angry_FR loop: MIN_SPD=2.9 bvh_loop.py Angry_FR.bvh out.bvh 0.5 0.9
  0.8 0.01 -> 3.16 m/s; bvh2glb.py ... st_sprint=out.bvh; setup_mocap.gd lists it). Player.JOG 2.6 / RUN 3.6 (were
  WALK*2 3.2 / 5.8); melee sprint stamina drain over 3.1 m/s; slide needs 3.3, goes 7. SETS run "st_sprint",
  run_speed 3.16; Rig._jog_top: jog up to min(1.4 x jog, halfway to the run). Every st_* clip loops
  (_strip_root_motion; 0144's st_jog / st_back didn't). Legs under swings (Rig._pick_under / _legs_tick): the idle
  when standing, the hips' height from the walk clip (x Skeleton3D.motion_scale: the tracks are normalised), and
  _under_hold keeps the legs on 0.35 s after the swing ends. Test: tools/_legsunder.tscn (SPD, CLIP env; headless).
- 0146 zombie hit reactions: Rig.act / act_seg set anim.speed_scale = 1.0 (one-shots inherited the walk's rate,
  ran out early and froze); Rig.end_action(); NPC._react ends the zombie's clip on a stumble (not a getting-up one),
  shove min(dv * 1.6, 2.8) m/s, knock grip 2.6 (was 1.5); _animate passes the real angle while knock_t > 0 so locomote
  reads backwards; zombie SETS "back": st_stagger_back (assets/characters/mocap/st_react.glb: 100STYLE Drunk_BW loop,
  MIN_SPD=0.8 bvh_loop.py Drunk_BW.bvh out.bvh 0.7 1.8 1.6 0.01, 0.95 m/s) with "back_max" 3.2 (locomote's back clip
  limit, default 1.8). _react powers up a hit zombie in POWER_R (via _power_lod); the animated balance cost is the
  powered one's (legs dv x 2, body dv x 0.6), the animated instant knock-down needs dv >= 4 (was 2.4). Test:
  tools/_powswing.gd (prints the clip, action, speed, knock, stagger, playback rate).
- 0146 launcher: got_new; when patches came down, OS.set_restart_on_exit + quit before Play (WASTELAND_NO_RESTART).
- 0146 veg: Magnetic open-ground under plants honour density; TALL_GRASS kinds at 17 % and scale 0.5-0.95 while
  blades_on().
- 0147 Bandai Namco mocap: tools/mocap/bnr2st.py (IN.bvh OUT.bvh TEMPLATE.bvh, the template any 100STYLE take for its
  hierarchy) aims each 100STYLE bone at where the Bandai bone points (Bandai's rest pose isn't a pose); forearm and
  hand twist from the palm (+Z in 100STYLE's rest), knees/elbows from the bend, head/feet carried from frame 0.
  bvh_loop.py: FORCE=a,b for takes that are one cycle already, and drops the loop's last frame (it equals the first).
  assets/characters/mocap/bn_loco.glb: bn_walk (d2 walk_normal_001 90-123, 1.23 m/s), bn_jog (d1 run_normal 0-23,
  2.61), bn_run (d2 run_normal_002, 3.34, unused), bn_sprint (d1 dash_normal 0-19, 4.31), bn_back (d1 walk-back 0-30,
  1.20). Clone the dataset with --filter=blob:none --no-checkout and sparse-checkout only the files (never
  `git ls-tree -l` on it: it fetches every blob). Player JOG 2.6, RUN 4.4.
- 0147 melee arc (Melee._arc_*; OLD_MELEE=1 env for the clip swings): weapons only (fists keep the punches). State
  _arc {phase wind/sweep/recover, th (rad from ahead, + right), H (head height over your feet: Melee._arc_height, the
  crosshair's point on a body in reach, else its height at R), R = ARC_GRIP_R 0.42 + 0.15 + LEN, ts = arc_time:
  0.16 + 0.12 R sqrt(mass + 1), mass = p / 14}. _arc_place puts the held weapon (top_level) grip at the hands' circle,
  head on the head circle; ArcGripR/L nodes on it take the IK (BodyMods.ik). _arc_sweep: 4 points along the weapon
  swept prev->cur vs Rig.sweep on every NPC in reach, rays vs layer 1 (static stops it; RigidBody3D knocked); _land
  with _arc_vk (speed there / peak). Heavy blunt (mass >= 2.5) carries on through at 0.62 speed. _arc_lunge steps in
  to R - 0.33. (0148: first person allowed again, see below.) Test: tools/_arctest.gd as an autoload (ARC_CASES
  "weapon:height:charge:Bone", ARC_DBG=1/2/3, ARC_SHOTS=1).
- 0147 balance brain (Ragdoll stagger: stag, _stag_tick; NPC.stag, _stag_start, _stag_follow, stagger_over,
  bumped): NPC._react on a powered zombie with dv x PART_PUSH >= 0.4 starts it (Ragdoll.stagger_begin), hit + shove
  (dvp x 0.8, max 4 m/s, onto the brain's pendulum st_v too). The brain: trunk COM (pelvis, chest, head), its own
  pendulum st_c / st_v pulled to the bodies' (6/s, 2/s), capture point xi = c + v / w0 (w0 = sqrt(g / h0)), cop the
  support (feet segment) point nearest xi + 0.12, a = w0^2 (c - cop) - 0.6 v; trunk velocity driven to it, height
  held (PD). Steps: when xi is > 0.11 off the support, the trailing foot (never the same twice) to the capture point
  predicted at touchdown (exp(w0 T 0.6)), max 0.4-0.95 m from the other foot, T 0.15-0.28 s; legs by IK from the hip
  joints (pivot_local: joints in the parent body's space), driven at full strength. A step held back (> 0.22 m, 0.1 s)
  with a ray finding something between = trip. Leg hit dv >= 2.4 = legs out (0.15 s). Falls: tripped and off
  balance, tilt > 58 deg, trunk < 0.6 of its height, 9 steps, outrun its feet 0.35 s (after the first 0.4 s), both
  feet off. Up: settled 0.25 s. Bodies on the world: upward speed held to 1 m/s for 0.25 s, all to 7 m/s; limp
  linear_damp 1.2. Shin capsules stretch 1.02 (were 1.15: through the ground). STAG_DBG=1 prints the steps.
- 0147 blade grass: Settings "grass_blades" (presets: Low off), Veg.blades_on() reads it; a change regrows.
- 0148 Tune (scripts/dev/tune.gd, class_name, statics, no autoload): DEFS [group, key, label, default, min, max,
  step]; code reads Tune.f("key") (defaults = the old constants, so nothing changes unless set). Weapons: Tune.apply_
  weapon in Melee.wdef() puts per-weapon dmg / p / force in; w_dmg, w_push in _land, w_speed in arc_time, w_charge on
  the wind-up, w_carry on heavy blunt carry-through. Balance brain st_* in Ragdoll._stag_tick / _ik_leg / _sweep_leg,
  NPC._react (st_trigger, st_shove, st_shove_max); muscles rg_* (REGEN, PART_MAX_DV, drain, floor, limp damp); zombie
  hits z_* in NPC.take_hit (sever x, blunt sever, head blow 125, blunt cap 0.4, blunt wear 0.35). Saved to
  user://dev_tune.json (only what's changed; the file's removed when nothing is). Tune.dump() = the Copy all text.
- 0148 DevRoom (scripts/dev/dev_room.gd): static on / inst / hurt_me / safe(). A Node3D child of main at identity,
  room built 250 m over the player (statics on layer 1, no shadows from the room; a shadowed spot over the middle).
  Zombies are its children (so their ragdolls, gibs and splats are too): dev_immortal (take_hit drops the head cut
  and the kill, hp >= 1; die() returns), dev_harmless (the swing lands on nothing), dev_hold (move_speed 0). While
  on: main._npc_director, ZombieDirector, AnimalDirector, camps skip; Player.take_damage returns (DevRoom.safe());
  Melee._pick returns dev_weapon; no tiredness. _exit_tree resets the statics (a world reset with it up). DevPanel
  (scripts/dev/dev_panel.gd, CanvasLayer 19, made by PauseMenu.setup as main's child): F7; built on first open.
  Test: tools/_devroomtest.gd as an autoload (DEV_SHOTS=1, DEV_FP=1).
- 0149 Tune has two sets, "game" and "room" (_sets; _v / _w point at the one in use: the room's while DevRoom.on).
  room_to_game() / game_to_room(); the file is {"game": {v, weapons}, "room": {...}} (0148's one-set file is read as
  the game's; the room starts as a copy). Body parts: DEFS "Body part: ..." bp_<head|chest|hips|uarm|farm|thigh|shin>_
  <dmg|push|sever|mus>; Tune.part(part, what, fallback) maps the ragdoll's part names (PART_GRP). NPC.take_hit scales
  each part's damage (on a copy of the dict), PART_PUSH / SEVER_AT are only the fallbacks now, Ragdoll's follow k is
  times the part's mus. DevPanel sections fold (_unfolded, static). Test: tools/_tunetest.gd (headless; DEV_SHOTS=1).
- 0150 NPC._down_tick: _face_up from the chest's body (body transform * Ragdoll.offsets = the bone in the world); the
  skeleton read back outside BodyMods' pass is the frozen animation's pose, not the bodies'. Ragdoll._power_tick:
  on its feet (src = targets, no stag / shock, owner not down or rising) with the pelvis body's up > 100 deg off the
  target's for 0.25 s -> snap_to_targets() (Ragdoll.snaps counts). Tests: tools/_fliphunt.gd (autoload: plays the
  white room like you, logs upside-down spells and wrong face guesses), tools/_fliptest.gd (--script: every zombie
  body and set, the swing over each under-clip).
- 0148 zombie attacks arms-only: Rig.body_under (with legs_under) poses hips (rotation and position), Spine, Spine1,
  Spine2, Neck, Head from the under-clip (the stand or walk _pick_under picks); Rig.under_only limits the under-blend
  to those actions (zombies: Zombie_Scratch, zombie_soldier__zombie_02_Attack, hollow__Zombie_Scream,
  Punch_Forward_with_Both_Fists), so stumbles, falls and get-ups keep their whole-body clips.
- 0148 melee clicks: _arc_click_t keeps a click 0.6 s; a click in the sweep / recover queues the next swing and the
  recover ends early (k >= 0.35) when one's queued. First person: no forced third person; Melee._vm (a second Rig
  of the player's model under cam_fp, meshes on VM_LAYER 1 << 10, no shadows, Hips scaled to 0.001 and the shoulders
  1000 so only the arms show) holds the weapon (_vm_place: the arc in camera space), IK on its hands; cam_fp's
  cull_mask drops layer 4 (your body) and adds VM_LAYER while it's shown; cam_tp never draws VM_LAYER.
