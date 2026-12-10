# Wasteland: master to-do list

This is the one list. Every Claude session reads it first and updates it before releasing a patch.
Tick `[x]` when shipped (with the patch number), never delete a line without the user saying so.
Newest requests at the top of each section. Last updated: patch 0143, 2026-12-08.

## Asked 2026-12-08 night: the grass came back wrong, clouds, the night sky
User: "The ghost of tsushima grass is now gone in the game, and theres still the super old grass" / "Can you fix the
clouds with that info above (Nubis, clayjohn's v2)... Also the night sky is very low quality. And the moon doesn't
light anything up."
- [x] (0142: with the blade grass on, the old photographed clumps aren't placed and the card grass only shows past the
  blades' reach as distant fill; the yards' lawns 70 % height, not 42 %) The blade grass back as THE grass
- [x] (0142: the clouds after Guerrilla's Nubis: Perlin-Worley shapes eroded by Worley FBM (generated, tiling 128^3 /
  32^3: tools/sky/make_cloud_noise.py), multiple-scattering light, grey bases; the march stops at today's cloud tops
  (it used to run up to 11.5 km: the steps banded the clouds); a half-resolution cloud pass on Ultra) Better clouds
- [x] (0142: cloud caps on the windward peaks: the highest summits found from the ground (Magnetic: Mt Cook and two
  more), a cap sitting on each, streaming off downwind with the wind blowing through it, thick of a morning and evening,
  when it's humid and cloudy, gone on a dry clear afternoon) Cloud caps on the peaks
- [x] (0142: the 9,000 naked-eye stars from the Yale Bright Star Catalogue drawn as sharp points by brightness and colour,
  the ESO Milky Way at 6000 x 3000 (was 2048), a second bright "moon" opposite the real one removed (a sign bug), the
  moon bigger with its face showing, a halo round it) Night sky quality
- [x] (0142: the moon keeps its own quick month, full every eight game days, starting waxing gibbous; brighter moonlight
  and a bluer moonlit sky; ambient light up under a bright moon. The real calendar had it new this week) Moonlight
- [ ] Clouds: temporal reprojection (clayjohn v2) would let the cloud pass run at full detail for less
- [ ] Check the cloud cost on the GTX 1650 Ti (Ultra's half-resolution pass especially)

## Asked 2026-12-08 evening: melee balance, simpler swings, the gun bench, first person, lawns
User: "Melee weapons are too powerful, and I cant seem to find the flame weapon mod. Can you make the gun workbench
also have all of the recipes for the melee weapons and elemental + physical mods... I instantly kill a zombie with a
sledge hammer. Also can we just have the left click of a melee weapon just alternate between a left and right hand
horizontal swing... one for one hand and one for two hand and just mirror them... The right click and swipe direction
is too complicated... is it possible to have the legs still animated walking of the player during an attack
animation?... I look straight down in first person and I can see the player back down to their waist... Is there a
good rigged player and animations set... the new grass looks wicked... head high untamed grass or scrub/bush around
houses... you might expect there to be lawns"
- [x] (0141: a weapon's listed damage now lands as the first 20 plus 55 % of the rest (sledge 130 -> 80, machete 72 ->
  49, knife 34 -> 28), the sledge no longer skips the blunt spread, and by hand a zombie's head needs 125 in one blow
  to finish it (bullets unchanged): a plain sledge swing to the head takes two, to the body three; a wound-up one to
  the head still drops it) Melee toned down, no more one-hit sledge kills
- [x] (0141: the gunsmith's bench and the weapon bench list every melee weapon recipe and the mods as recipes: "Mod:
  fire lighter (burning)", shock pack, barbed wire, nails, new battery, refill fuel. A mod goes on the weapon in your
  hands (else the next carried one that takes it); the gunsmith's bench also has "Mod a melee weapon") Melee + mods at
  the gun bench
- [x] (0141: the left button alternates one horizontal swing with its mirror image, the weapon changing hands with it:
  one-handed weapons and knives the flattest sweep in the Mixamo set (mx_swing_side), two-handed the baseball swing
  (mx_two_power), fists a hook; mirrored clips are built in game from the originals (scripts/clip_mirror.gd). The
  right-button aiming ring and the mouse-flick direction are gone. It chops down only at someone down or crawling (or
  looking well down at nothing); spears and pitchforks jab) Alternating left/right swings
- [x] (0141: while you move, a swing plays from the hips up and the walk / jog / run / crouch-walk carries on in the
  legs, thighs turned to the walk's hips; kicks keep their own legs) Legs keep walking during attacks
- [x] (0141: looking down in first person the eyes come forward and up over the chest and the near clip opens out, so
  you see your chest and legs, not the inside of your collar) First person looking down
- [x] (0141: round houses, shops and pubs the yard is mown out to 13 m from the walls (fading back to the bush over
  9 m): the grass blades go short, green and thick, the tall grass cards and clumps and the tussocks are left out, the
  odd garden shrub kept low) Lawns round the houses
- [x] (0143: measured on the body with no code posing: the Mixamo breathing idle held the collarbones at T-pose height,
  the shrug. The stand, the walk and the crouch are now real motion capture from 100STYLE (XSens, CC BY 4.0): a
  relaxed stand, a wary "being followed" walk, a crouched walk and stand, collarbones 10-15 degrees lower. CMU's
  mocap was tried and dropped (its rig retargets shrugged). The jog and sprint stay Mixamo's) Better player animations
  (user: "try what we haven't... not cartoony, move like real life survivors")
- [ ] More of 100STYLE for people: tired / hurt / sneaking walks for scavs and survivors (Depressed, InTheDark,
  Heavyset, LimpLeft are downloaded-able, same pipeline: tools/mocap/)
- [x] (0144: everything 100STYLE has is in. Player and scavs: the jog you run at by default is its "rushed" run, a
  backward walk when you back off slowly; with a rifle the stand and walk are its SWAT style (a squad's wary gait),
  the run and crouches 100STYLE's too, the arms holding the rifle still the soldier clips'. Zombies: walkers use its
  zombie stand / walk / lurch, shamblers a drunk stand and a leg-dragging walk that turns into a drunk stagger when
  they're after you, lurchers a limp. 100STYLE is only walking about, so the attacks, swings, kicks, reloads, deaths,
  screams, climbing, the head-down charge and the crawl keep their clips, and so does the sprint: no 100STYLE take
  goes faster than 3.4 m/s) Replace the lot with 100STYLE (user: "if they're realistic, replace the lot")
- [x] (0145: the sprint is 100STYLE's "angry" run, its fastest steady take (3.16 m/s). As the user OK'd, the pace
  comes down to it: you sprint at 3.6 m/s (was 5.8) and run at 2.6 (was 3.2); the slide needs 3.3 m/s and goes
  7 m/s. Also fixed: 0144's jog and backward walk played once then froze, they weren't set to loop) Realistic sprint
  (user: "I don't mind if it's slower paced")
- [x] (0145: under every melee swing the legs are the 100STYLE ones: the stand when you're still, the walk / jog /
  sprint / crouch when moving, hips at the walk's height so the feet reach the ground, held on while the swing fades
  out so the swing's own crouched legs don't flash through; kicks keep their own legs) 100STYLE legs under melee attacks
- [x] (0146: what was wrong: a one-shot clip (a zombie's swing, its stumble) kept the walk's playback speed, so it
  played up to 1.7 x, ran out early and the zombie stood frozen while the shove slid it back; pushed backwards its
  legs walked forwards (the angle it read was scaled down to a third, so it never counted as backwards); the shove
  ran up to 4.5 m/s with almost no grip. Now: a hit stops its swing, it staggers back on 100STYLE's drunk backward
  walk, the shove is at most 2.8 m/s and stops within about a metre. A zombie you hit that wasn't a powered body yet
  becomes one there and then, and an animated one keeps its balance like a powered one: a sledgehammer to the body
  staggers it, a wound-up one or a second soon after puts it down) Zombies hit: freezing / sliding on ice, a
  sledgehammer ragdolling them outright, where did the stumble-and-catch go
- [x] (0146: the launcher restarts the game when it has downloaded a patch: a patch loaded while the game runs
  doesn't replace scripts already read, so the first play after an update was the old code. 0.2.145's report showed
  0.2.144's sprint) First play after an update ran the old version
- [x] (0146: Magnetic's open ground: with the blade grass on, the tall grass plants (speargrass, kangaroo grass,
  blady grass, tussocks) are a sixth as many and waist high at most, and the grass density setting thins them too)
  Dark green taller grass hiding the blade grass
- [x] (0147: Bandai Namco Research's motion capture (CC BY-NC 4.0: fine while the game's free), "normal" style, put on
  the 100STYLE skeleton by tools/mocap/bnr2st.py: a plain upright walk 1.23 m/s, jog 2.61, sprint 4.31, walking
  backwards 1.20, each played at its own pace. You jog at 2.6 and sprint at 4.4) Why can't we find a normal unarmed
  walk and run (100STYLE's leaned forward like he was on the piss)
- [x] (0147: Melee is the user's spec. Left click swings the weapon round a level arc in front of you, pivoting on
  you, side to side (each swing back the other way). Its height is where the crosshair is on the zombie (or that far
  out): look at the knees, it goes through the knees. It's as fast as the weapon's length and weight let it (a knife a
  quarter second, a sledgehammer two thirds), you step in so the head comes through them, the hands hold it by IK and
  the body turns into it. It's swept against every body part each physics step, and against the world: a wall, car or
  post stops it with a clang, something loose gets knocked. A heavy blunt weapon carries on through one zombie into
  the next. Holding the button still winds up a heavy one. Third person while a weapon's out) Melee swings land
  exactly where you aim; move on from first person for melee
- [x] (0147: the balance brain. Hit hard enough to move it, a zombie's body leaves its animation: its centre of mass
  and speed say where a foot must go to stop it (the capture point from the robotics balance work), its core holds it
  up and turns it upright, its feet step there one after the other (physical legs: a kerb, fence, car or another body
  stops a step and it trips), its arms flail against the way it's going, and it bumps into the others. It decides:
  settled over its feet it's back on its animation; outrun its feet, tripped, folded over or legs gone and it falls
  (hands out). A heavy blow to the legs takes them out. Blows stun the muscles instead of emptying them) Powered
  ragdoll with a brain that stumbles and tries to catch itself
- [x] (0147: blunt weapons never take a limb off, they break it; a leg takes two sledgehammer hits to break. Bodies
  switched onto the world no longer get launched out of the ground) Limbs coming off / ragdolling outright
- [x] (0147: Graphics > Blade grass is its own switch, on unless you pick Low; it went off below 32 m of grass
  distance and the old grass popped in and out round you) Blade grass gone, the old grass popping
- [x] (0148: Esc > Dev options > White test room: a white room with a 1 m grid, 250 m up over where you were (the
  world stays loaded under it, so back out is instant). One zombie to start (up to six, any kind or one kind), it
  can't die (limbs still come off, the head stays on) and its swings do nothing to you; nothing else spawns in there.
  The tuning panel (F7 anywhere, or Esc > Dev options > Tuning) has every number of the balance brain, the powered
  bodies' muscles, how zombies take hits (push, limbs off, blunt limbs on or off, the head blow) and the weapons (all
  of them: damage, push, swing speed, wind-up; and each weapon's own damage, push and force), plus in the room: how
  many zombies, which kind, they can die, they stand still, they can hurt you, slow motion, respawn, clear the gore.
  Saved as you go and used out in the world too; Copy all puts what you changed on the clipboard to paste to me;
  Reset puts a section or the lot back) Dev test white room with all the ragdoll and weapon values
- [x] (0148: a zombie's swing and scream are only its arms and head now: its legs, hips and spine stay its stand's or
  walk's, so it stays upright and square on to you; the chest leans about half as far as the clip had it) Zombies
  duck, bow and go off centre when they attack
- [x] (0148: a click is kept for 0.6 s and starts the swing as soon as it can; a click while a swing is recovering
  starts the next one straight away) Left click doesn't reliably swing every time
- [x] (0148: first person is back for melee: your arms and the weapon in front of the camera, swung round the same
  level arc (still where the crosshair is), with your body hidden. V still goes to third person) First person back
  for melee, first-person arms over a true first-person body
- [x] (0149: the tuning panel has every body part on its own now (head, chest, hips, upper arms, forearms, thighs,
  shins): the damage it takes, how much a blow there knocks the balance, what it comes off at, and how hard its
  muscle holds it. In the white room the panel sets the room's own numbers and only the room uses them; "Use these
  in the game" puts them in the game when they feel right ("Load the game's" throws the room's away). Out in the
  world the panel sets the game's. Each section folds up) Per-body-part strength / resistance sliders, and tuning
  you can import into the game from the dev room once you're happy
- [x] (0150: when one went down, whether it was lying on its back or its front was read off the frozen animation
  instead of its body, so it guessed wrong about two times in three and got up with the wrong clip: its body was
  hauled over through a shoulder stand and could still be upside down after it had got up and come at you. It's read
  off the body now, and a body still turned over after it's back on its feet is put back the right way up)
  Zombie standing on its head while it swings (bug report 18:41)
- [ ] Balance brain tuning from play: how far a bat / sledgehammer sends them, how often they go down (the dev room's
  panel can do it now: Copy all and paste me what feels right)
- [ ] Strafing mocap (Bandai Namco has walk-left / walk-right)
- [ ] The dark green grass "flashes in and out as I turn the camera" (bug 20261209_210545): not reproduced here (the
  sandbox can't run Forward+ with the whole world); check with Occlusion culling off in Graphics
- [ ] Mocap strafes: 100STYLE has side walks / runs (SW / SR) for each style; strafing still swings the hips round
- [ ] Hand-off of the weapon between hands mid-swing is a snap (third person); a blend would be nicer

## Asked 2026-12-08: HD trees
User: "Want to do the foliage and branches and trucks of trees now in hd with a bump map?"
- [x] (0139: 30 kinds' bark swapped for CC0 photo scans from ambientCG and Poly Haven (ghost gum, scribbly gum,
  plane, eucalypt, bluegum, pine, palm, cedar, camphor and more), each matched to its kind's old colour, at 1024x2048
  with a 512x1024 normal map; bamboo, banana and grass tree keep their drawn bark) HD bark with bump maps
- [x] (0140: the leaves in 26 kinds' sprays are real scanned leaves (ambientCG LeafSets): cut out, laid
  along each twig, tinted to the kind's colour with the scan's veins and texture kept, and domed for the normal map;
  fronds, needles and the pinnate kinds stay drawn) HD leaves with bump maps
- [ ] Far-tree impostors (assets/veg/imp) re-baked from the new bark and leaves

## Asked 2026-12-08 morning: the grass
User: "make a new revision of the ghost of Tsushima inspired grass, they are low quality fat blades of grass spread
thin. Can you also find a grass texture that suits a mood better suited to our game. It is currently lime green,
entirely contrasting against the dark green grass sat on top. Make the artistic decisions needed to make the ground
more realistic." And: "If there's any place you can learn from to make realistic grass, or any projects worth
looking at, use them for inspo."
- [x] (0138, from the Ghost of Tsushima GDC talk, 2Retr0's GodotGrass and Cain Rademan's Unity-Grass: thin blades
  (8-14 mm, were 4-5 cm) packed 180 a square metre near you (was 48), 55 further out drawn twice as wide (was 22);
  each blade a Bezier curve with its vertices bunched toward the tip; Voronoi clumps sharing height, lean and shade;
  side-on blades turned toward you; rounded normals eased flat further off) Grass blades, second go
- [x] (0138: the lime lawn scan (ambientCG Grass004) swapped for a muted olive one with dry blades through it
  (Grass003); the yellow-green rough grass for Poly Haven's olive-brown thatch with dirt showing (grass_ground); the
  blades coloured to match the lawn: dark at the root, olive up the blade, straw where dry, easing to the ground's
  colour at the grass's edge so there's no line) Ground and grass colours

## Asked 2026-12-08 morning: fire lighter, mounted batteries, HD mod textures, electrocution
User: "Can we change it from a rag for the fire weapons to a modified flip lighter stuck to the base of the weapon,
with the business end of the weapon having a hd fire lit effect on some flammable residue the modified lighter keep
lits. Also make sure it lights up when you equip it, and when it's loose in the world it's off. Please also make sure
the battery packs are mounted to handles and not floating. Please make sure all of the weapon mods use HD textures,
and not basic coded solid boring colours. If an enemy gets hit, zombies don't mind flames but if they get shocked
successfully, can you make the powered ragdoll have an electrical shock for where they go stiff and shake their
limbs and fall over for a few seconds?"
- [x] (0137: the fire mod is a flip lighter taped to the handle, lid open, a fuel line up to the head painted in sticky
  residue; HD flames (Unity Labs' SmallFlame01 flipbook, CC0, 64 frames) up the head with a flickering light and a
  burning loop; takes a lighter, a bottle of petrol and tape; refill with petrol) Fire lighter
- [x] (0137: comes out cold, the lid clicks, the lighter catches, then the residue goes up; out when it's on the
  ground or on the bench; the pre-made burning machete the same) Lights on equip, off in the world
- [x] (0137: the battery sits against the underside of the handle, measured off the weapon, taped round both at
  each end, leads taped down the shaft) Battery mounted
- [x] (0137: photo-scanned PBR sets from ambientCG (CC0): galvanised wire, nails, copper, brushed chrome, scuffed
  plastic, duct tape, rubber leads, tar) HD textures on the mods
- [x] (0137: a shock that lands locks the body rigid where it stands, arms thrown out and up, head back, every part
  shaking, sparks crawling over it with a zap, then it goes over stiff and lies a few seconds before it gets up)
  Electrocution

## Asked 2026-12-08 morning: "The baseball bat in the first picture for this update has the barbed wire on the handle end. Want to verify and fix this with the rest of the weapons too?"
- [x] (0136: every melee weapon rendered with each mod on and a marker at the hand. The bat in that picture was from
  before 0135's flip fix; now right. Also fixed: on a cricket bat the wire went mid-handle (it's on the blade now);
  on axes, sledges, picks, shovels and the like the wire goes on the shaft just under the head, not round the head;
  the scrap axe lay crooked in the hand (straightened); the fuel rag was a fat sleeve (it hugs the weapon now, wired
  on at both ends); the tonfas' mods sat huge. Wire and nails don't go on the knives, the cleaver, the frying pan or
  the tonfas) Mods in the right place on every weapon

## Asked 2026-12-07 night: melee weapon crafting
User: "I want a decent melee weapon crafting system. Should be able to wrap barbwire or fix nails, fix batteries to
weapons to make electric shock effects and a fire effect weapon that burn zombies. Think that means we need some more
appropriate loot to support this system. Makes sense to have a crafting bench just for this. Some of the new melee
weapons don't show up as 3d models, and aren't equippable to a hand slot."
- [x] (0135: build it with M (3 planks, 6 scrap, a box of nails): Mod a weapon opens its own screen, your weapons on
  the left, the one picked turning on the bench with its numbers, its two mod slots on the right with what each takes
  and what you've got) Weapon bench
- [x] (0135: EDGE: barbed wire (any weapon: tears, they bleed 6 a second for 5 s, +12 % damage) or nails (wood only:
  tears, +20 %). ELEMENT: shock pack (a power-tool battery: every hit locks them up, 30 hits a battery) or fuel rag
  (petrol: hits burn, a third catch, 24 hits a rag). New battery / new rag at the bench; Strip takes one off. On the
  weapon itself, and you see it: the wire coil with barbs, the nails, the battery taped to the handle with its leads,
  the rag alight) Wire, nails, shock, fire
- [x] (0135: batteries (D cells) in houses, servos, shops, security; power-tool batteries in hardware, sheds,
  workbenches, toolboxes; bottles of petrol in sheds, workbenches, servos, fuel stores, scavs; more barbed wire and
  pliers. Made at the bench: a battery pack from 4 D cells, petrol bottles from a jerry can, oil rags, wire, barbed
  wire. The old one-off recipes (nailed bats, shock bat, shock baton, burning machete) went into the bench; the
  nailed bats and the shock baton turn up as finds) Loot and parts
- [x] (0135: the 0.2.130 weapons had no pictures in the inventory (the icons were never made), and seven were held by
  the wrong end: baseball bat, shock bat, frying pan, fire axe, cleaver, pick, sickle (the swing's edge was the
  handle). Every melee weapon checked: it goes in a hand slot and shows in the hand. If one still won't, say which)
  Missing models, hand slots

## Asked 2026-12-07 night: "Yes we need the catch and fall"
- [x] (0134: Overgrowth's active fall: a zombie knocked over braces as it goes (strength from how fast it's moving,
  less a short stun off the blow), facing the ground it throws its hands out ahead and catches itself, going over
  backwards it brings its arms up over its face and tucks its head, knees up a little near the ground; once it's
  stopped it goes slack. Every knocked-down zombie gets it, not just the nearest six. A powered one is thrown no
  faster than 3.5 m/s) Catch and fall

## Bug reports 2026-12-07 late (after 0132)
User: "They're not powered ragdolls OR they're dying immediately and just staying ragdolls. Upon a leg removal, they
don't crawl. And when I hit them with a sledgehammer in the mid body they just go lying instead of a powered ragdoll
half animated stagger." Also asked whether Overgrowth's code was looked at (it hadn't been: the web fetch was blocked;
0133 cloned its aschar.as from GitHub and read the ragdoll/recovery code).
- [x] (0133: cutting a leg off killed the zombie outright (a rule from 0120); now it goes down and crawls) Leg off: crawl
- [x] (0133: one big blow always knocked a zombie flat (anything over a set push), and emptying its chest counted as its
  legs going; now a powered zombie only falls when its legs or hips run out or its balance goes. A sledgehammer to the
  middle throws its upper body and arms, buckles its knees and stumbles it back; a wound-up one or a second soon after
  puts it down) Sledgehammer stagger
- [x] (0133: a blunt blow to a zombie's body or limbs takes at most 40 % of its health, so sledges and bats stagger
  and break things and the head finishes it) Dying from one body blow
- [x] (0133: a blow now spreads through the body (a body blow throws the head and arms; a head blow rocks the chest; a
  leg takes the hips and the other leg), and weak legs stand on the ground instead of through it) Fuller reactions

## Asked 2026-12-07 late: powered ragdolls (the user's spec)
User picked: a click swings the way the mouse last moved; replace outright (no toggle).
- [x] (0132: a click swings the way you last moved the mouse (right: left to right, left: right to left, pulled down:
  a chop); barely moved, it comes back the other way. Looking high or low still picks the height. Right-click aiming
  stays. Each swing pushes along its own way) Swing direction (replaces 0131's tap combo)
- [x] (0132: the nearest 6 zombies within 6 m are bodies all the time, every part pushed toward the animation as
  hard as its strength; already on Jolt) Powered ragdolls
- [x] (0132: a blow knocks the part the way the swing went and drains its strength (legs most); it comes back in about
  1.3 s; you see the body where a part's weak. Legs or core drained: it falls with no switch-over, and gets up with
  the strength returning during the get-up clip. The flinch/stumble clips and the fake recoil are gone for these)
  Hits, knockdown, get-up
- [x] (0132: zombies further off stay plain animated; driving 6 bodies costs about 0.2 ms a physics step) LOD

## Asked 2026-12-07 night: the physics-driven melee spec (the parts picked)
User picked: weightier timing, crawlers + flinches, upright walkers, aimed swings + combo; hit-stop: keep ours.
- [x] (0131: every swing is 30 % wind-up, 20 % strike (the only part that can hit), 50 % follow-through; a click in
  the last 0.15 s queues the next swing; out of stamina you still swing, at 0.65 speed and half the damage and push)
- [x] (0131: our hit-freeze (only you and what you hit stop, so co-op isn't held up) set to the spec's 0.035 s for
  a blade and 0.065 s for a blunt thing) Hit-stop
- [x] (0131: tapping runs a combo, right-to-left, left-to-right, overhead; it resets after 1.2 s. Holding right-click
  with a weapon raises it: the mouse moves a mark round a ring (8 ways) instead of turning you, letting go swings
  that way. Looking at legs or a crawler still swings low) Aimed swings + combo
- [x] (0131: a leg broken by a blunt blow or taken off: the zombie goes down and crawls at you for good (Mixamo's
  zombie crawl), low to the ground, weaker bite, now and then it grabs an ankle; flinches stay directional) Crawlers
- [x] (0131: stood fully up with a few degrees of stoop left, head over about 6 degrees, one shoulder dropped about
  8 degrees, arms raised about 35 degrees when it's after you, a little when wandering) Upright walkers

## Island map to-do: an accurate tropical island, summit to reef (asked 2026-12-06)
User: "Put it on a map to do list. We need that. The current generator is too weak for all of that."
How: a real island as the template (Hinchinbrook / Magnetic Island / Whitsundays logic); landforms from processes
(trade wind from the south-east, wave exposure, rainfall, drainage, rock hardness); the heightmap for big forms,
meshes for anything steep, decals and scatter for detail; every stretch of coast checked against reference photos.
Tools to look at: Badlands (GPL, Python: rivers to coast, longshore drift, reef growth), Landlab (Python process
components: stream power, hillslope, landslides, tidal flow), AeoLiS (coastal dunes: foredunes, parabolic dunes,
blowouts), the Coastal Dune Model (CSDMS), real data: Copernicus 30 m DEM, GEBCO bathymetry, Allen Coral Atlas
(reef zones at 5 m, CC BY 4.0) for the reef's shape.
- [x] Generator 2 stage 1: the real island under it: Magnetic Island at true scale (tools/tropic2/real_base.py):
      Queensland Government LiDAR (bare earth, the state's elevation service, 0.5 m native, taken at 5 m: real
      gullies, creeks, beach ridges, tracks), Copernicus 30 m only as a fallback, Geoscience Australia GBR 30 m bathymetry (the real sea floor, to -24 m
      round it, the shipping channel and all), ESA WorldCover 10 m land cover (real mangroves, grass, forest, towns)
- [x] Half-metre ground streamed round the player (0124): real 0.5 m LiDAR in 64 m tiles (tools/tropic2/fine_tiles.py,
      assets/world/magnetic/fine.pak), Terrain3D tessellated near the camera and its shader patched to take the fine
      heights and normals; 0.5 m collision squares swapped in for the terrain's 5 m ones within 150 m. First area:
      Horseshoe Bay (3.2 x 2 km: the beach, the dune ridges, the creeks, the streets)
- [x] Magnetic Island as its own world (0124): a third world in the launcher and the Esc menu (Kinsale Island kept
      as it was), its own saves; ground textures blended softly from the land cover (no hard edges between kinds)
- [x] Fixed (0124): the 5 m Magnetic map was stretched 2% (200 m out at the far side) and its lowlands clamped to 2 m
- [ ] Half-metre ground for the whole island: stream it from disk by region (about 400-500 MB to download); after
      the frame rate check on the 1650 Ti (user, 0125: "put 5 in to do")
- [x] Magnetic: granite boulders and rock faces (0125): Poly Haven's scanned Namaqualand granite (CC0), a full and a
      far copy of each, placed from the LiDAR: heaped on the rocky shores, tors on rough steep ground, faces on the
      steepest, through the bush, in the creeks
- [x] Magnetic: coast kinds (0125): rocky / sand / mangrove mud from the LiDAR's shore slope and roughness, the land
      cover and the state's marine swamps; the ground and the waves follow
- [x] Magnetic: creeks (0125): the state's watercourses, dry sandy beds, water in the tidal lower reaches
- [x] Magnetic: reef zones (0125): the GBRMPA fringing reefs on the bathymetry: reef flat, front slope, coral heads
- [x] Magnetic: real roads and towns (0125): Queensland Roads and Tracks (main road, streets, tracks), every building
      from the state's 2025 LiDAR outlines as a lot of its real size and heading, towns from the state's place names
- [ ] Magnetic: jetties, the Nelly Bay marina and breakwaters, boat ramps (the state's marine layer has all 42)
- [ ] Magnetic: plants and buildings on the half-metre ground where it differs from the 5 m
- [ ] Plants, rocks and anything placed before the fine window arrives sit on the 5 m ground (up to ~0.5 m off)
- [ ] Generator 2 next: detail to 5 m (erosion, rock, creeks), coast types by wave exposure on the real coastline,
      dunes on the windward bays, reef zones from the bathymetry, rock-face kit placed, rivers, towns and roads
      re-laid, soft texture blending, then the out stage and the coast review tour
- [ ] Generator 2: a coast-review map and screenshot tour (the whole coast, every few hundred metres)
- [ ] 2.5 m terrain grid (finer coast, banks, dunes, road edges)
- [ ] Summit and ranges: granite/volcanic peaks, bare rock domes and slabs, cloud forest (moss, mist), escarpment
      waterfalls; wet windward gullies, dry leeward ridges with open woodland and grass balds
- [ ] Slopes and valleys: rainforest in the gullies, eucalypt on the ridges with a hard edge; boulder creek beds,
      plunge pools, rock bars; landslide scars
- [ ] Lowlands: river flats, paperbark swamps, freshwater lagoons, oxbows, old cane; point bars on the bends
- [ ] Estuaries: sand bar / spit across the mouth, tidal channels, mangroves on the inner banks, mud flats ONLY
      inside estuaries and sheltered bays, tannin/turbid plume
- [ ] Windward coast: surf beaches in bays between rocky headlands; beach face, berm, 5-15 m foredune with blowouts,
      swale, older vegetated dunes; spinifex, pandanus, she-oak, then forest
- [ ] Headlands: granite boulder fields, rock slopes and vertical cliffs (meshes), rock platforms with rock pools at
      tide level, sea caves, sea stacks
- [ ] Leeward coast: calm bays, coarse sand / coral rubble beaches, mangrove fringes, oyster-crusted rocky points
- [ ] The waterline: wet sand band, wrack line (seaweed, driftwood), shells, pumice, beachrock, crab holes, ripples
- [ ] Reef: fringing reef (lagoon with seagrass, reef flat, crest breaking the swell, slope to blue), passes off river
      mouths, bommies, sand cays and islets; water colour by depth
- [ ] Weather and light: cloud caps on the windward peaks, rain shadow on the lee, sea haze
- [ ] Rock-face kit: scanned cliff, boulder and stack meshes (CC0/CC-BY) and a tool that places them on steep,
      exposed coast and escarpments

## Asked 2026-12-07 evening
User: "The game is looking pretty swimmingly. The key is the render scale. 50% baller."
- [x] (0130: trees, scrub, grass clumps and the new grass blades sunk deeper the steeper the ground, on both the
      5 m and the half-metre ground) The new grass still floats, trees still float: "they need to go further down into the ground if they're on a
      slope. Same with grass"
- [x] (0130: 10 new from Sketchfab: baseball bat, nailed baseball bat, shock bat, police baton, cattle-prod baton,
      meat cleaver, sickle, pick, katana, tomahawk, rebar machete, burning machete; proper models for the knife and the
      tyre iron. Blunt/sharp/spiked/electric/burning shown on each; made ones from barbed wire, car batteries, wire,
      nails, rags and fuel, found in sheds, hardware shops, kitchens, security rooms and the army's) More craftable melee items, their base ingredients spawning in containers in the right places, "sorta like dead
      island where there's Blunt and sharp weapons"; make the weapons look good; 10 more melee weapons from Sketchfab
- [x] (0130: four more: a detective, a shirtless one, a cop, one in a jacket and jeans) More zombie models
- [x] (0130: man or woman, then who (one at a time, < >), then skin tone, height in metres and build; plain work
      gear on till you've got clothes; a face view; Random) The player model selection screen "doesn't make a lot of sense": fix it

## Bug reports 2026-12-07
- [x] (0129) Leaf litter, the new grass and almost all the trees floating up to a metre on slopes (user, with
      bug_20261207_085116): they were put on the half-metre ground near you, and floated once the terrain went back to
      drawing the 5 m ground there. Now they're put on the 5 m ground and the shaders lift them onto whichever ground
      is drawn; litter lies corner by corner; the grass rebuilds when new half-metre ground loads
- [x] (0129) A dark unmoving band in the shallows among the waves (bug_20261207_085116; user: "I think the dark band is
      actually a fixed water line level"): it was, the Tweed's flood sheet (one flat level, rising in a storm) showing
      over the shallows; no floods on the islands now. Also the wet-sand effect no longer darkens the sea floor

## Realism and immersion, approved 2026-12-06 night
User: "I'm gonna be greedy and get you to do all of it tonight" (with the bug reports below and the four projects)
- [x] Terrain3D features (0128): 3D projection on now (faces steeper than 45 degrees textured from the side). Height
      blending and AO from the height textures were already on
- [x] Macro variation (0128): two big soft noises tint the ground (a cooler greener cast, a warmer drier one)
- [x] More scanned ground (0128): Magnetic's own: dry gum leaf litter under the open woodland, granite grit and stones
      on the hillsides, bare granite on the steep faces (Poly Haven, CC0; the car and footsteps know them)
- [x] Grass (0128): our own Ghost of Tsushima-style blades (after GodotGrass): a carpet of single blades to the grass
      distance, bending in the gusts, pushed aside by you and the cars, by ground kind and plant community, none on
      sand, rock, roads or lots. (GrassPro: its price couldn't be checked; it would need buying)
- [x] Surf and wind sound (0128): the waves breaking on the nearest beach from where it is (bigger on open beaches and
      in a swell, lapping in a sheltered bay), the sea from further off, the wind in the open and up high
- [ ] Later (user: "Forget the animals for now"): Magnetic's own animals: koalas, rock wallabies (Geoffrey Bay /
      Arthur Bay rocks), bush stone-curlews at night
- [x] Wind effects (0128): dust motes in the open and town, leaves torn off under the trees, sand skimming the beach in
      a strong wind. Our own: the Vefects pack's licence forbids putting it in a public repository
- [x] Heat haze (0128): the shimmer along the ground near the horizon on a hot clear still day; Esc > Graphics > Heat haze
- (not wanted: footprints and tyre ruts in sand; motion blur)

## Bug reports after 0127 (2026-12-06)
- [x] (0128: the waves wet the sand themselves now; no painted band) Wet sand: dark brown blotches up the beach at
      Horseshoe Bay (bug_20261206_223351, Magnetic, v0.2.127). User: "These dark brown splotches of sand probably don't need to be here if the water is painting the dry sand
      texture wet and dark by itself." The waves are better now (user, after 0127). Fix: drop the painted wet_sand
      band (or keep only a narrow, clean-edged strip at the swash line) and darken the sand from the ocean's run-up
      instead, so it's wet exactly where the water reaches, drying as it drains; no noisy blotchy edge
- [x] (0128) Same report's log: repeated "material_set_param: p_value.get_type() == Variant::OBJECT" errors, most likely a
      texture handed to the terrain material as an object instead of its RID (fine ground / far canopy params)

## Projects for the game 2026-12-06
User: "What other projects do you think our game deserves?" ... "1-4 can go on the list."
- [x] (0129) Far trees as octahedral impostors (one card that looks 3D from any angle): godot-imposter (Godot 4 port of
      wojtekpil's Godot-Octahedral-Impostors, MIT). Bake our trees; draw them island-wide beyond the real trees
- [x] (0129: its astronomy, star map and moon; our own clouds and storms kept) Sky3D (TokisanGames, MIT; the Terrain3D makers): sky, sun, moon and stars, clouds and atmosphere through the
      day; tropical cloud build-ups and storms for Magnetic
- [x] Spatial sound (0128, our own): anything behind a wall, a house or a hill is heard muffled; a room's reverb from
      rays round your head (the hills' echoes were already there since 0.2.90). Was: SpatialAudio3D (MIT, from the level's geometry: delays, reverb, occlusion) or Steam Audio
      (godot-steam-audio): shots echoing off the hills, sound muffled through walls
- [x] (0129: our own behaviour trees, scripts/ai: LimboAI is a native library the patches can't deliver, it needs a
      new base build) LimboAI (MIT): behaviour trees and state machines with an editor and debugger, for the bandits and zombies.
      The scavs and bandits are a tree now: they take cover behind walls, rocks and rises when hurt, hit or reloading
      and shoot from it, a lone hurt one falls back to its mates; the zombies keep their old brain for now

## Grid on the sand, beaches and surf, all species, far canopy, tracks 2026-12-06 (0127)
User (bug reports 212904, 213329, 213518, 213813): "the textures are stuck to a .5m grid"; "Make sure we have generated
models for all species"; "The white foam just sits there. The wet sand is just straight up brown mud. The material
under the water is splotchy. The sand that is dry looks like gravel. Look into unity's Crest for the waves"; "Splotches
of grass leading up to the wet sand. Waves dont even touch the sand that is supposedly wet"; "brown splotches
everywhere ... cheaply cover the parts of the terrain that do have a canopy at a distance? The island is naked";
"Cracked mossy dirt texture for a path? Its not really working". Also asked about GMod addons.
- [x] All the missing species modelled (see the island list)
- [x] Beach sand: fine pale sand (Poly Haven sand_03) and damp sand of the same grain (damp_beach_sand), the wet band
      only as high as the run-up reaches; no grass, lawn or litter speckled over the beach (0127)
- [x] Surf (after Crest's shoreline foam): each wave's bore runs up the sand and drains back; the edge foam is made as
      it arrives and thins to lace and fades as it drains; the lace over the shallows comes and goes with the
      broken waves (0127)
- [x] Under the water: no speckle noise on the sea floor, softer reef flats (0127)
- [x] Far canopy (0127): past where trees are drawn, forested ground takes the canopy's colour and clumpy crowns
- [x] Tracks (0127): no asphalt cracks on unsealed tracks; Magnetic's tracks are decomposed granite (gravelly_sand)
- [x] The grid lines on the sand (0127): the sun's shadow map on the terrain at a low sun (shadow acne); the sun's
      normal bias 2.6 from 1.2 clears it
- [ ] GMod addons: can port one by hand (read its Lua, rebuild the behaviour in our systems, convert its models)
      if its licence allows

## Magnetic Island's real plants, ground cover by community, F9 2026-12-06 (0126)
User asked: full HD ground textures; grass and ground cover tied to ground types and flora; dunes LiDAR or
generated; bandits, roads, shops still there; "if you were a botanist, does the island have all of its species";
"if you were an architect, do interiors and exteriors make sense"; F9 diagnostics; GMod mods. Then "Go with your
suggestion".
- [x] Magnetic's plant communities from Queensland's regional ecosystem map (0126): grey ironbark / bloodwood /
      Moreton Bay ash woodland, low woodland and acacia shrubland on the granite, brush box closed forest, vine
      thicket in the gullies, hoop pines among the boulders below 200 m, poplar gum and red gum on the creek flats,
      she-oak and pandanus behind the beaches, tea-tree swamps, saltmarsh, mangroves, town gardens; no more bananas,
      bamboo and bangalow palms there (stand-in models where we have no model of the species yet)
- [x] Ground cover by community (0126): tall tussock grass under the woodland and on the flats, litter and little
      grass under the closed forests, short lawns in town, sparse on the salt flats; grass trees, cycads, acacia
      shrubs and lantana in the woodland; the ground texture follows (grass and bare granite soil under the open
      woodland, not leaf litter)
- [x] F9 report adds (0126): the world, the half-metre ground's state (on, shader patched, tiles, collision squares,
      fine vs 5 m height where you stand), terrain tessellation, video and texture memory, the plant community and
      town where you stand, the building count
- [x] Models for the missing species (0127): coastal bloodwood, Moreton Bay ash, kapok, Burdekin plum, the native
      cycad, the weeping fan palm (Livistona), kangaroo grass, black spear grass, samphire, salt couch (generated in
      Blender like the rest, tools/trees/gen_trees.py), and placed in their communities in place of the stand-ins
- [ ] Architect pass on Magnetic's buildings: walk them inside and out; resorts and odd footprints, hillside houses
      on stilts
- [ ] Ground textures: more kinds and large-scale colour variation (the tiling shows more than the resolution)
- [ ] Our own Lua mod support (GMod-style hooks and spawn menu; Lua GDExtension, MIT); GMod mods themselves can't
      run (GMod's API, Source formats, licences)

## Magnetic Island's features from the real data 2026-12-06 (0125)
User: "Do all but 5, put 5 in to do" (rocks and rock faces, coast types, creeks, reef zones, roads and towns; the
whole-island half-metre ground to the list)
- [x] All five (see the island map list above); found the state's open vector services (roads, creeks, buildings,
      parcels, reefs) - OpenStreetMap isn't reachable from here and isn't needed
- [ ] Check on the 1650 Ti: Magnetic has ~2,800 buildings (Kinsale ~960) and ~25,000 rocks

## The half-metre ground following you, Magnetic Island world 2026-12-06 (0124)
User: "Build the streaming patch, I want to see .5 following me around. Always remember to look for projects on the
internet that can contextually give us advice and code to aid us in our game making!"; earlier "are we able to save
kinsale island and put magnetic in seperate".
- [x] Streaming 0.5 m ground round the player (see the island map list above)
- [x] Magnetic Island world, separate from Kinsale Island
- [x] Looked first: Terrain3D 1.1's tessellation and dynamic collision (what this rides on), the Godot forum's
      chunk-streaming thread, the moving-clipmap approach
- [ ] Check on the GTX 1650 Ti: frame rate in Magnetic Island with tessellation 3 (FINE_TESS=2 or 0 to compare)

## Corpses stood back up, harbour water, island geography 2026-12-06 (0123)
User: bugs 113729 "Frozen zombies?", 113753 "Theyre standing upright after they've been killed", 114022 "Boats are
just under it and the jetties realistically would snap in half if the water was actually like this", 110802 "This car
won't steer", 110947 "Why can't I hit him?"; and "Where are the sand dunes? Why is there mud leading into the ocean?
Where are the rock faces on the appropriate sides of the island ... how do we insert ACCURATE and REALISTIC
geographical features to our tropical island?"
- [x] 0123 Dead zombies standing back up (my 0122 bug): a resting corpse skipped posing its skeleton, and the
      skeleton fell back to the last clip. Posed every frame again (the physics still sleeps)
- [x] 0123 Harbour water: the FFT waves take the shelter into account twice as hard and never stand taller than
      the water's depth allows (an eighth of full height in a metre of water); 0122's extra strength taken back
- [ ] The relic wagon that wouldn't steer (110802): the steering angles do reach its wheels in a test; not found yet
- [ ] Shooting at a scav behind a picket fence (110947): the fence's collision is a solid box, so bullets stop at
      it. Fences to let shots through the gaps
- [ ] Island geography (asked): see the plan in chat: coast types by exposure, real dunes, rock faces as meshes,
      mud only in the estuaries and mangrove bays

## Bigger FFT waves, corpses at rest, textured coded structures 2026-12-06 (0122)
User: bug 101711 "Can't really see the waves FFT"; bug 095623 "Can we freeze the corpses after they have come to rest
so we aren't using physics on them all?"; bug 101137 "Can we please sort out all texture on coded models such as this
board walk? Theres a metal pole there with a light on it too"; "download those anims for me on browser".
- [x] 0122 FFT waves: it was running on the 1650 Ti (its foam was the blotchy white in the shallows) but the swell
      was damped away near the coast. Heights up 1.7 times, the bottom only damps a cascade in water shallower than
      a fifth of its tile (was a third), a stronger wind for the swell; its foam only where waves really fold
- [x] 0122 Corpses: once every part's been still for a second and a bit, the ragdoll's put to sleep and its
      skeleton posed once and left (no physics, no bone updates). A kick, shot, cut or car wakes it
- [x] 0122 Coded structures (jetties and boardwalks, sea walls, lamp poles, outposts, road furniture): timber,
      concrete or rusty metal by their colour, laid in world space and tinted by it (shaders/kit.gdshader)
- [x] 0122 Tyres: no normal map on wheel meshes without tangents (the log filled with warnings); no tyre pose for a
      car not yet in the world (get_global_transform errors)
- [x] 0122 Mixamo: 15 clips downloaded in your Chrome and baked from Drive (mx2_*). Five were the ones the game
      already had (the old set came from the same clips); new swings in use: axe 360 (high), torch 01 (high), torch 02
      (low), sword-and-shield power slash, great sword combo (body) and low slash (legs), torch stab (knife class).
      Each strike timed off the hand's peak speed (tools/_mxtime.gd). Zombie Crawl is baked, not used yet
User (11:34): "find a zombie walk anim that present them upright, with maybe just their head on a tilt, so when you
have a melee weapon that swings with a horizontal sweep, you can accurately place a hit ... the players camera tilt
angle deciphers where the hit lands ... Predictability is fun. Some of the new melee weapons are just a tiny box when
you spawn them from the forge menu. Also can you make the FFT waves work all the way up to the shore as a real set of
waves???"; bug 103916 "Is this supposed to be water? its flying uphill slowly"
- [x] 0122 Aim decides the hit: crosshair on a part, that part; otherwise the height you're looking at on them (above
      the neck head, down to the hips body, below legs, the nearer leg, shin if lower than the knee). The swing's
      own path only picks between parts at that height (an arm in the way of a body blow). And the swing's picked by
      where you look: high swings at heads, body swings at bodies, low swings at legs (overheads at heads too)
- [x] 0122 Zombies stand up: the clips' forward stoop is mostly taken out of the spine (done on top of the walk, so
      every zombie walk gets it), the head kept level and lolled over to one side. (Not a new Mixamo walk: this works
      on all nine zombie bodies and every walk they have)
- [x] 0122 Melee weapons dropped or spawned from the Forge show their real model at real length (the made-in-code
      ones were a small box; the Sketchfab ones were shrunk to 30 cm)
- [x] 0122 FFT waves carried in to the beach: they shoal (smaller in the shallows but they keep coming) and run on in
      under our breaking surf instead of stopping 30 m out
- [x] 0122 River rapids: broken white streaks instead of a solid white sheet on long steep reaches (bug 103916: that
      was a river in the hills, running downhill: the solid white made it look like snow moving)
- [ ] Zombie Crawl for zombies with both legs broken (baked, waiting on the crawl locomotion)

## FFT ocean, level roads, seven more melee weapons 2026-12-06 (0121)
User (05:06): "Let's do manic yoj's fork for the ocean, and see if we can learn about the beach waves from crest.
Could you find any more crafted melee weapons on sketchfab? Can you also do the level roads now. And find the weapon
specific mixamo animations and I'll put them in the drive folder."
- [x] 0121 Ocean: the open sea from an FFT of a wave spectrum (GodotOceanWaves by 2Retr0 via ManickYoj's fork, MIT,
      scripts/world/fft): three cascades (330 m swell, 97 m wind sea, 23 m chop) at 256 px, 30 steps a second, read
      by our own sea shader, so our surf, shore foam and run-up stay. Swimming and floating things ride the swell
      cascade (read back from the GPU without stalling). From Crest: each cascade feels the bottom once the water's
      shallower than half its waves' length, so the long swell dies coming onto the shelf and the chop lasts into
      the shallows; and the surf's ours (Crest's own docs call shoreline waves an open problem and suggest Gerstner
      along the shore, which is what our surf model is)
- [x] 0122 FFT ocean confirmed running on the 1650 Ti (bug 101711). (Was: NOT seen running here: the cloud
      machine's software Vulkan runs the compute shaders but they come out flat.) It checks itself: if the maps are still flat 4 s in, it prints "OCEAN fft: the wave maps stayed flat"
      and goes back to the old swells; "OCEAN fft running" in the log means it's working. Needs a look on the 1650 Ti
      (Forward+ only; Compatibility keeps the old swells)
- [x] 0121 Level roads (island): the cut-and-fill bench widened to the seal plus 5.5 m each side, so every 5 m triangle
      under the bitumen is level across; batters re-cut from the new edge (1:1 cut with a table drain, 1:2 fill).
      46,000 ground points moved, at most 4 m; rivers, town lots and features (houses, oval, airstrip) left alone.
      tools/tropic/level_roads.py on height.bin.gz. If you've saved Forge edits to the island, those load instead
- [ ] Level roads on the Tweed map (its own terrain files): not done
- [x] 0121 Seven more melee weapons (Sketchfab, CC-BY, credits): scrap axe (hatchet + scrap + tape, mech bench),
      wrench knife (wrench + knife + tape, anywhere), scrap knife (scrap + cloth + tape, anywhere), knuckle duster
      (scrap, gas torch, mech bench), and found: fire axe (sheds, hardware), kukri (military, hardware), frying pan
      (kitchens, sheds). All 12 test swings land with each
- [ ] Mixamo melee animations: the list is below; drop them in Drive WASTELAND/mixamo and they get baked and timed
      to their weapons. FBX Binary, Without Skin, 30 fps, In Place where it's offered, file named as listed:
      mx2_great_slash (Great Sword Slash), mx2_great_high_spin (Great Sword High Spin Attack), mx2_great_jump
      (Great Sword Jump Attack), mx2_melee_down (Standing Melee Attack Downward), mx2_melee_horiz (Standing Melee
      Attack Horizontal), mx2_melee_backhand (Standing Melee Attack Backhand), mx2_melee_360 (Standing Melee Attack
      360 High), mx2_sword_inward (Stable Sword Inward Slash), mx2_sword_outward (Stable Sword Outward Slash),
      mx2_stab (Stabbing), mx2_zombie_crawl (Zombie Crawl, for broken legs), mx2_zombie_punch (Zombie Punching)
      (I couldn't reach Chrome to check these names on Mixamo: search the words if one's called something else)

## Melee weapons in hand slots, charge-ups, sand that moves, tyres to size, stealth in the dark 2026-12-05 (0120)
User (23:40-23:53, going to bed, all in one update): the road surface, trees off bridges and the driveline; bug
225422 "replace this untexture sea wall with a nicer HD texture of pavement"; "make it so the H key just makes it
hands/fists"; "Melee weapons need to go in primary or secondary slots to be equipped only"; more Sketchfab melee models;
"Cricket bat with nails should be craftable anywhere with a cricket bat and nails and hammer"; craftable melee
weapons; impact sounds per weapon and for a part exploding or going limp; "Did you add that part of the physics limbs
too for the zombies?" (no: floppy limbs weren't in 0119); a long press to charge a heavy swing; animations per weapon;
swings slower or faster by weapon; check 0119 actually works; "The enemy radio sound is about 6 million decibel. Can you
get rid of that sound and its trigger"; replace the cockatoo screech; AI: "In the dark, you are hidden. Currently
enemies can see good night or day and basically have aimbot", the driving scavs too. Then (23:40): "a spintires style
terramechanics sand and mud driving system ... matter shifted to the side of tyres"; beach ruts you could see through;
tyre sliders in real units with bulge and deflection "how beamng does it"; waves and beaches ("Are there any projects
that emulate beaches or waves realistically?"); beach edges on the 5 m grid; a creek mouth not at the sea's height.
- [x] 0120 H goes to fists (never a random melee weapon). Melee weapons only come up from the primary / secondary
      slots: right click one in the bag puts it in a free hand slot, then 1 / 2 takes it up like a gun
- [x] 0120 Swing speed by weapon: knife 0.32 s, fists 0.38, machete 0.5, tyre iron 0.6, crowbar 0.7, bat 0.78,
      hatchet 0.95, sledge 1.6 (the clip's played to the weapon's timing)
- [x] 0120 Charge-up: hold the button with a heavy weapon (bat, nail bat, hatchet, shovel, sledge): it winds up and
      holds; let go for up to 1.8 times the blow (damage, push, hit-stop), more stamina. A click is a normal swing
- [x] 0120 A step in toward the zombie under the crosshair at the start of a swing, so the weapon's seen to reach it
- [x] 0120 Floppy limbs (missing from 0119, sorry): a hard blow to an arm knocks it loose and it swings like a
      pendulum off the body's movement for a second; worn past half way by a blunt weapon it's broken and dangles for
      good (and stops reaching for you); a broken leg makes them limp at half speed. One blunt blow breaks a limb rather
      than taking it off (unless it's sledge-sized); blades still cut. Nails tear (wear half way between blunt and blade)
- [x] 0120 Sounds per weapon (fist, wood, metal, blade, stab), whooshes light and heavy, a head bursting, a limb
      coming off, a bone breaking (OpenGameArt CC0 packs, credits in assets/audio/melee/CREDITS.txt)
- [x] 0120 New weapons: nail bat (bat + nails + hammer, anywhere), spiked plank, spear (knife + stick + tape), lead
      pipe and cane knife (mechanic's bench), shovel and pitchfork (farm bench); found in sheds, hardware and sports
      shops. Sketchfab models (CC-BY: shovel, golf club, lead pipe, pitchfork; credits in assets/sf/melee/CREDITS.txt),
      the cricket bat and the made-up ones built in code. Icons for all of them
- [x] 0120 Checked 0119 here: every weapon's swing lands (84 swings, none missed); wear, breaks and severs per weapon
- [x] 0120 The scav whistle's gone; a scav that spots you calls out to the ones within 35 m, and gunfire does the rest
- [x] 0120 Cockatoos: a real recording (xeno-canto XC517536, Kuranda, CC BY-NC-SA) instead of the screech, quieter
- [x] 0120 Stealth: after dusk you're a shape seen only close (a scav's sight drops from 75 m to about 20, and what it
      makes of you to a third), unless you're lit: a car's lights, the torch on your gun, the flash of your own shots.
      Crouched in the dark at 15 m: almost nothing. Its aim's shaky when it first sees you and settles over a couple of
      seconds; worse in the dark, at range, when you only half show, and when you run; it wanders off you, so it's
      near misses more than hits until it's settled. Lost you: a few rounds where you were, then it comes looking. One
      in three works round your side; badly hurt, they back off. The bandit gunners on the utes use the same eyes and aim
- [x] 0120 Sea wall promenade at Port Kinsale paved (Poly Haven square concrete pavers, CC0)
- [x] 0120 Trees and bushes kept off bridges
- [x] 0120 Terramechanics: Bekker sinkage (each soil's n, kc, kphi against the tyre's width and pressure),
      Mohr-Coulomb grip (c + p tan phi over the patch), Janosi-Hanamoto shear (sand bites as it slips, never lets go
      past a peak like rubber, it digs instead), Bekker compaction drag. Soft sand at 32 psi sinks 20 cm and bogs;
      aired down to 12-15 it floats on 10. Wet clay (river mud) has grip from cohesion but almost none from friction:
      it walks you sideways on a slope
- [x] 0120 Sand moves: what a tyre presses out goes up into berms either side of the rut (most of it in loose sand
      and mud); the walls and heaps slump to the soil's angle of repose; a tyre rides up on a berm. Wheelspin throws
      most of what it digs clear as spray
- [x] 0120 Ruts you could see into: the rut layer had no depth test of its own, so you saw its floor and far wall
      through its near wall. It now writes its own depth
- [x] 0120 Tyre sliders: height is the rolling diameter in inches, width in mm shoulder to shoulder, and the model's
      put to exactly that size. Deflection from pressure (the air carries load over the patch's width, the carcass the
      rest), the tread flat on the ground and the sidewalls bulged, drawn in the tyre's own shader (the old squash
      scaled the whole wheel, rim and all)
- [x] 0120 Creeks run into rivers at the river's level (eased over the last 200 m); at the sea the river's water fades
      out over its mouth and the sea runs up the channel (a flat sheet sat over a moving sea)
- [x] 0120 Beach edges: a wider soft edge with thin foam, and run-up that washes up and drains back down the sand,
      so the waterline doesn't trace the ground's 5 m facets
- [x] 0121 Roads on steep side slopes: levelled (island), by widening the road's bench in the ground itself rather
      than a ribbon over it
- [ ] Car physics: the driveline onto plain arrays: NOT done this time (0.17 ms a tick here, about a third of the
      car). Next with the roads
- [x] 0121 Waves: FFT open sea (ManickYoj's fork of GodotOceanWaves); see the 0121 section
- [ ] Per-weapon animations (Mixamo): waiting on the downloads (0121 list). (Correction: no Blender needed; the
      import retargets them, as with the other Mixamo clips)
- [ ] Ruts: a tile is 16 m and only near the camera; a clay soil of its own (the cane fields and river mud are "mud")

## Melee that hits what it touches 2026-12-05 (0119)
User (22:35-22:49): "When I click and the animation plays of my player swinging whatever they have, the melee weapon
doesnt physically hit the collision model of the zombie, and the zombie doesn't really mind where it gets hit, half the
time its head explodes unintentionally. The predictability of the dead island zombies and melee system makes the combat
enjoyable." Studied (MIT / Unlicense, ideas and methods, no code copied): CodingQuests hitbox-hurtbox and Game Feel Lab,
Axis (no licence: read only), the souls-like templates; Dead Island 2 / Last of Us / Dead Rising talks. Go-ahead on
steps 1-4.
- [x] 0119 Step 1: the weapon does the hitting. Through the swing's hit window the edge's path (points along the weapon
      from the hand to past its end) is tested against each zombie's body parts every frame; the first part it goes
      into is the hit, once per zombie per swing. The arc is carried out to the zombie (up to the weapon's reach) and
      up or down to where the crosshair is on them, so the swing goes where you look and its shape decides the rest.
      Nothing met: the crosshair's own line decides (from the camera now: it used to take the height you were looking
      at, so looking a little up took heads). The body squares up to who's under the crosshair (the shoulder camera
      put it 30 degrees off at arm's length). Test here, crosshair on: head -> head 8 of 12; chest -> chest 15/21
      (arms the rest); hips -> hips 20/33
- [x] 0119 Step 2: hit-stop (you and what you hit stop dead 0.04 s for a punch up to 0.14 s for the sledge; only the
      two of you, never the game) and the view shakes and kicks the way the blow went
- [x] 0119 Step 3: each part passes on its own share of a blow: an arm swings hard and turns them, the head and hips
      carry it straight back, a leg takes twice as much off their balance (a bat to the thigh drops them). Balance
      is the poise meter: it runs down with hits, comes back over a couple of seconds, down at zero
- [x] 0119 Step 4: limbs wear through: every blow on the same part adds up (a blade all of it, blunt a third), so a
      knife takes an arm in two or three, a bat breaks a leg off in four or five
- [x] 0119 F6 the swing view: each swing's edge drawn, the blow marked and the part named. Field guide updated
- [ ] Next for melee (from the list): combos and cancelling out of a swing; a stagger/get-up animation set (Quaternius
      CC0). (The lunge toward the zombie: done in 0120)

## Car physics cost, roads on steep ground 2026-12-05 (0118)
User (22:00): bug report 211257 "Caught it mid stutter, whats killing us here?" (donuts in Turtle Bay: "car physics"
13-21 ms a frame, 19 fps) and 212018 "These roads are suffering from bad placement over polygon terrainitis. What can
we do?" (Cassowary Creek, the road leaning hard across a steep hillside). Asked about using Dead Island's zombies,
animations and physics (own copy, personal use only): not lifting its files; build the feel ourselves instead.
- [x] 0118 Car physics a third cheaper: what's under each tyre (terrain texture, road mask) looked up when it's rolled
      onto new ground instead of every wheel every tick (was a third of the car's time); the driveline's axle pairs
      worked out once a tick, not in each of its eight sub-steps. 0.85 -> 0.59 ms a tick here (120 ticks a second)
- [x] 0118 F9 reports split the zombie spawner ("zombie spawn one", "zombie spawn drop"): a 115-150 ms spike in
      "zombie spawns" on your laptop that doesn't show here
- [ ] Roads on steep side slopes: the island's ground is 5 m triangles and the road's painted onto them, so across a
      hillside the seal leans with the facets. Fix: a level road surface of its own (a ribbon at the road's graded
      level, with collision) over ground cut a little below it. Go-ahead given 2026-12-05; moved to the next patch
- [ ] Car physics: the driveline (eight sub-steps a tick) is the other half: move it off dictionaries onto plain arrays
- [x] 0120 Dead Island-style zombies, our own way: limbs that go floppy where they're hit (arms swing loose, broken
      ones dangle, broken legs limp). Hit zones, poise and wear-through done in 0119

## Frame rate flying the Forge and driving: more hitches found 2026-12-05 (0117)
User (19:34, bug reports 184610 "What about now? fps?" 8 fps, and 184637 "FPS here, im flying at 25m/s" 9 fps, both
flying the Forge low over the rainforest north of Port Kinsale; "plants" 30-98 ms a frame in both)
- [x] 0117 Plants: the trees' near/middle/far sorting (thousands of trees one by one, whenever you'd moved 20 m) is
      done a slice at a time now too, and only three times a second when you're moving fast; the plants' time a frame
      is a tenth of the last frame (1.6-4 ms) instead of a fixed amount; the hurry mode (12 ms) only right after
      loading or a teleport (it was on most of the time flying); fast (no close-up grass clumps) is by the camera's
      speed, so the Forge counts
- [x] 0117 Zombies coming in: each one copied the whole animation set (45-75 ms, 140 ms for a group of three). Now
      shared, made while the world loads: 1-5 ms each. Groups and animals come in one a frame
- [x] 0117 Towns left behind: a building's thousands of parts are hidden at once and taken apart 1.5 ms a frame (was
      one 40-90 ms frame flying or driving out of town). Animal models loaded with the world
- [x] 0117 Flying the same line here: worst frame 170 ms -> 63, 1% worst 48 -> 20 ms; driving the forest at 100 km/h
      worst 124 -> 34 ms. F9 reports now name more jobs (plants by layer and "plants bands", zombie and animal spawns,
      birds, rocks, coral, road furniture, buildings bin)

## Taped torch in the craft menu, Drive, frame rate in town and the forest 2026-12-05 (0116)
User (18:12, bug reports 172258 "framerate here" in town and 172409 "Forest framerate here dawg" at 100 km/h): "Need
to add the torch and duct tape thing in the new craft menu, and be able to turn the flash on and off with t with the
gun that has it taped to. When I select Drive on a car from the right click menu that shows up, it puts me in the
closest seat instead of the drivers."
- [x] 0116 "Torch taped to a gun" in the craft menu (Anywhere tab): a torch and duct tape, goes on the gun in your
      hands (or the next one you carry without one), comes on lit. T switches it on and off; it stays on or off
      through swapping guns and reloading the save
- [x] 0116 Drive (and Take the helm, the garage's and the Forge's Drive it) puts you behind the wheel, not in the
      nearest seat. F still takes the nearest free seat
- [x] 0116 Forest at speed: the plants were built a whole cell at a time (a 256 m cell of trees 40 ms here, a grass
      cell more; your report: plants 50-57 ms in a frame). They're built a slice at a time now, 1.6 ms a frame between
      them, and the real grass clumps right round you aren't built when you're driving fast (the cards come in
      instead). Worst 1% frame driving through the forest here: 49 ms -> 17 ms
- [x] 0116 Town: parked cars stay asleep when you walk round them (every car within 20 m of you was running its
      tyres: "car physics" 7 ms a frame in your report); the chassis under a car (54 parts: springs, shocks, arms,
      the frame) drawn to 40 m with no shadow (was 110 m); the tyre smoke and dirt spray hidden when they're not
      throwing anything (8 draw calls a car); furniture inside buildings to 30 m (was 40), small things 20 m

## Tyres, zombie speed 2026-12-05 (0115)
User (16:58): "also the tyres still screech, and I strongly believe that zombies move too fast for you to be able to
observe the effects of individual knocks"
- [x] 0115 The "screech" left was the dirt scrub: a hissy sample (centred ~2.5 kHz) played sliding on grass and dirt.
      Replaced with a low gravel-and-dirt rumble (~450 Hz)
- [x] 0115 Zombies slower: walkers' last few metres are a lurch (1.6 m/s, was a 3 m/s run), runners charge at 2.5 m/s
      (was 3.2) and are rarer (8%, was 14%), night makes them 10% quicker (was 30%); a stumble holds them up longer
      (to 1.4 s) and a small knock checks them properly

## Frame rate in town (the processor) 2026-12-05 (0114)
User (16:06 and 16:11, bug reports from Port Kinsale's main street): "Lag on pretty mch lowest setting and 60% render
scale", "frames stuck tanked" (27 fps, then 10; graphics card 11-24 ms of 39-71 ms frames: the processor)
- [x] 0114 Found it: every mesh within its draw distance is checked and queued on the processor every frame, walls
      or not, and on that street it was 2,619 of them, 2,067 inside buildings: the furniture of every house and shop
      out to 110 m (266 of them stoves), every door to 110 m, every window's two sashes to 140 m. Now: furniture inside
      a building is drawn within 40 m (small things 25 m) and casts no sun shadow, inside doors 40 m, outside doors and
      windows 90 m, a shop's glass door is one mesh (was six), and a shop fit-out's colours ride in its vertices so the
      lot is a draw call or three (was one per colour of stock). Same spot: 1,464 (-44%), 893 in buildings (-57%)
- [x] 0115 The windows (user: "Do the windows"): every closed, whole window in a building is drawn as one mesh for
      the building; one that's opened or smashed takes its own sashes back. Main street: 1,464 -> 1,055 meshes in
      draw distance (2,619 before 0114: -60%)

## Movement that sits on the ground, a real jump, zombies that stumble 2026-12-05 (0113)
User (12:46): "Yeah let's do those then [inertia blending, stride matching, foot placement], can you also look into
why the shoulders of your player are pulled awkwardly up. Also there was a jump animation that lifts the feet, that's
gotta go. The legs also run mid air which isn't right. A new jump anim would be good timing right now with this
update. I think zombies physics stumbling like dead island would be awesome. Different weapons have a different
amount of force because f=ma. How far off are our zombies from the dead island zombies?"
- [x] 0113 Inertia blending: close to the camera a new clip takes over at once and the old pose carries its own motion
      into it and dies away (dead blending), instead of the half-and-half crossfade; stops and turns have weight
- [x] 0113 Feet on the ground: each foot set on the ground under it on slopes and steps, the hips dropping for the
      lower one, the knees bending to suit, the foot tilted to the slope (player and everyone near you; eased off at a
      run). Stride matching was already in (the clips play at the speed you're really moving)
- [x] 0113 Shoulders: the clips came over with the collarbones lifted; they're brought back down to the skeleton's
      relaxed rest while the arms are down or holding a gun, so the shoulders sit and the arms hang in at the sides
      (zombies keep their own hunch)
- [x] 0113 Jump: the knee-tuck pose is gone and the legs no longer run in the air. Leaving the ground the legs drive
      straight and the arms swing up; going up the lead leg comes through and the other trails; coming down both
      reach for the ground; landing the knees give by how far you fell
- [ ] A Mixamo "Jump" clip (and "Falling Idle", "Hard Landing") on the Drive would replace the posed one
- [x] 0113 Hits carry momentum (J = m v): every gun by its bullet (mass x muzzle speed, a shotgun's load shared over
      the pellets that hit), every melee weapon by its swing; a zombie's change of speed is J over its 72 kg. The body
      gives where it's hit (head snaps back, a shoulder hit spins the chest round, a leg kicks out), then: a rock
      (punch, 9 mm), a stumble back with the stumble clip (bat, crowbar, .303, buckshot), or off its feet (a .303 to
      the leg, a sledgehammer, or when its balance is gone from the hits before; it comes back over a few seconds).
      A hit knocks a zombie out of its swing and takes the run out of a charge
- [ ] Dead Island's FLESH-style wounds still to come: layered damage you can see (cuts through to muscle and bone),
      arms that break and hang, crawlers when the legs go

## The workshop: a better crafting window and the trade benches 2026-12-05 (0112)
User (12:18): "Can you also improve the crafting menu so it is more easthetically pleasing? And I think we need the
different crafting stations, like the mechanic work station, a farmers work bench, a gun work bench and a carpenters
bench for all the appropriate tools in the game."
- [x] 0112 Crafting window (N) redone as a workshop: a tab for each place things are made (anywhere, campfire,
      carpenter, mechanic, gunsmith, farmer), lit when you're standing at one; the recipes as cards with pictures
      (dimmed when you're short), the ones you can make first; on the right the picked one with what it takes against
      what you've got, the tools, where, and Make / Make 5. Using a bench opens it on that bench's tab
- [x] 0112 Four trade benches to build (M): the carpenter's bench (the old workbench, so any you've built become one),
      the mechanic's workstation, the gunsmith's bench and the farmer's potting bench, each drawn with its trade's
      gear (vice and saws and chisels; pegboard of spanners and a red roll cabinet; reloading press, powder tins and a
      rifle rack; seedling trays, pots and a watering can)
- [x] 0112 Recipes sorted by trade, with new ones: sawn planks, cricket bats, kindling (carpenter); wire, spanners,
      tyre irons, crowbars, machetes, sledgehammers, a tow bar (mechanic, most needing a gas torch); gunpowder, .22 and
      every other calibre (gunsmith); seeds from vegies, preserves, dried rations, sacking (farmer)
- [x] 0112 Inventory pictures for the 86 items that never had one (the newer guns and ammo, tools, materials, food,
      clothes)

## Shop fit-outs, boats, pause menu, the benchmark 2026-12-05 (0111)
User (11:11, with a bug report and a benchmark): "No sketchfab boat models replace the coded ones you put in the first
boat update. I need a scroll button for the pause menu, cant hit exit becuase its hidden. Building internals need cheap
funitures and layouts designed. When I walk into a fish and chip shop theres two seats and a set of shelves. Can you
pretend your job is making the insides of shops work well layout wise, as a professional, and add appropriate code built
furniture such as cash registers, front desks, phones, racks, appropriate store items per store, checkouts etc.. When I
walk into a servo or hardware shop or fish and chip shop, I want it to feel as if the shop layout have been copied from
real store layout designs. Also the tyre screech can go! It sounds bad."
- [x] 0111 Shop fit-outs (scripts/world/shop_fit.gd): every main-street shop and servo shop gets a plan for its kind,
      read off its name: fish and chips / takeaway, pizza, cafe, gelato, bakery, butcher, fruit and veg, bottle shop,
      chemist, newsagent, book exchange, hardware, clothes, op shop, surf shop, board hire, tackle / marine, barber,
      bank, servo, and the general store / IGA. Laid out like real stores: the entry kept clear, the counter by the door,
      fridges and the dispensary on the back wall, wall shelving and gondolas with walkable aisles; food shops have the
      customers' side, the counter across with a flip-top gap, and the kitchen line behind (fryers under a canopy, pizza
      oven, prep benches, sink, freezers). About 60 new code-built fixtures: registers with screens, EFTPOS, phones,
      bain-marie, glass bakery / meat / gelato / cake cases, menu boards, servo counter with pie warmer and slushie,
      the smokes cabinet, coffee station, teller counter with glass, barber stations and chairs, surfboard and rod
      racks, four-way clothes racks, change rooms, stocked shelves for each trade. Merged into one mesh per building
      and drawn only within 45 m
- [x] 0111 Buildings no longer stand inside each other on the island: the generator had put 10 lots overlapping (the
      fire station half a metre into the IGA, its brick wall and window standing in front of the shelves; the police
      station 2 m into REEF MARINE); they're narrowed clear when the map loads
- [x] 0111 Boats: the Forge's ghost (the preview before you place one) now shows the downloaded model too. Placed
      boats and the island's moored ones already use the models (checked at the Port Kinsale jetty); say if you're
      still seeing coded hulls and where
- [x] 0111 Pause menu scrolls (mouse wheel or the bar), so Quit is always reachable; the version line no longer lists
      all 110 patches
- [x] 0111 Tyre screech removed (the dirt scrub stays)
- [x] 0111 The white key list along the bottom left is gone (user, 12:07: "did you want to get rid of those white text
      control prompts that are down the bottom left?"); the keys are in the field guide (J), Keys page
- [x] 0111 Benchmark fixed: its "scripts" figure was Godot's worst frame each second, not the average, so it said
      "held back by the processor" when your graphics card was the limit (37 ms of a 38 ms frame in town). It now
      judges by the graphics card's time, lists the game's own jobs in ms a frame, and ends with a test of what each
      effect and each big part of the world costs your card (about 40 s more). Run it again and send it: that says
      what to cut first
- [ ] Frame rate on the 1650 Ti (24-31 fps at 0.67 render scale): GPU-bound; the new benchmark's cost list decides the fix

## Real ruts everywhere the ground's soft 2026-12-04 (0110)
User (21:40): "I thought out deformable mud and sand already did ruts with tyres?" and: "Yeah bugger the painted ruts
off and used the deformable surface everywhere instead"
- [x] 0110 The painted rut marks (0109) are gone
- [x] 0110 The deformable ground from the Thornbill Drive test strips (0072: tyres press it down to where they settle by
      pressure and load, spinning ones dig, the sides heap up, the ruts stay) now works on all the soft ground on both
      maps: island beach sand and wet sand, mud flats, river mud and the cane paddocks on the Tweed. The ground wakes up
      in 16 m tiles under the tyres; the tyres ride down in the ruts (yours and anyone's), so you can follow tracks or
      drop a wheel into an old one. Up to 32 tiles are kept, the longest-untouched recycled first; past ~220 m from the
      camera it's the old sink-without-ruts so the far-off traffic costs nothing
- [ ] Ruts saved with the game (they go when you load, and when the tile's recycled)
- [ ] MAYBE (2026-12-05, parked by user): real terramechanics. Mohr-Coulomb grip (cohesion x contact patch + load x
      tan friction angle, so airing down grabs more in mud and clay and heavy rigs slide on greasy side slopes), Bekker
      sinkage with tyre width (wide tyres float), wet and dry clay ground on the island hill tracks and creek banks.
      Bigger extras: rut walls that grab the tyre (MudRunner feel), soil pushed aside into berms and a bow wave

## The reef, the sea floor, ruts; scav outposts in real buildings 2026-12-04 (0109)
User (17:45): "Go ahead on the water changes" (reef and bommies, sunlight ripples on the sea floor, ruts in the sand)
and: "the camps that currently exist need work ... A hoop of barrels on the ground with all the bad guys in the middle
is sub par. Can we make them board up a house or establishment militia style?"
- [x] 0109 The fringing reef grown by the rules real ones follow: corals where the water's clear and moving, none off
      the mangroves, the mud and the estuary, none in front of the windward surf beaches; a narrow reef with a crest
      on the windward rocky points, broad reef flats with a moat behind on the sheltered north and north-west (where
      broken coral washes round and builds up). The surf breaks on the reef crest (it's shallow there)
- [x] 0109 Bommies: ~3,800 coral heads (round porites, tables, branching staghorn) in the lagoons, down the reef
      front and on the clear floor of the sheltered bays, their tops a metre or two under; the high ones are solid
- [x] 0109 Sunlight caustics: the moving net of light on the sea floor in shallow water, by day only, softer under
      cloud and rain, gone by ~10 m deep
- [x] 0109 Ruts: tyres leave grooves in soft sand, wet sand and mud on the island (deeper and darker the more they
      sink), as well as bogging in it. (0110: these were painted marks; replaced by the real deformable ground)
- [x] 0109 Scav outposts in real buildings instead of the barrel-ring camps: a house, a pub, a shop or a station they've
      taken over: windows boarded from inside with gaps to shoot through, the outer doors nailed shut but the back
      one, a sandbag wall with razor wire across the front yard, a sandbagged fighting position at the corner, a wreck
      dragged across the drive for a gate, corrugated iron round the sides and back, a timber lookout with a
      sandbagged platform, tin roof and flag in the back corner, painted warnings ("LOOTERS WILL BE SHOT"), the fire
      drum out the back, stores along the fence, loot; scavs up the lookout, on the gate, behind the sandbags and
      round the fire. Sandbag model from Sketchfab (capus.design, CC-BY)
- [ ] Outposts, next: scavs moving inside the building (they hold the yard and the lookout for now); roadblocks of
      the same kit on the roads near them

## Town plans with their own character, the island checked over 2026-12-04 (0108)
User (13:36): "Fix it better and fix it good. Please give each town plan its own shape and character. Double check
everything you just did with the island."
- [x] 0108 Port Kinsale is on the water now: a 580 m concrete seawall with a reclaimed front behind it, the esplanade
      along it (railing, lamps), the jetty and the marina off the wall at the foot of the main street; the main
      street runs 380 m straight up from the wharf (16 m wide, angle parking both sides, the pub, post office,
      police, hospital, fire station and 20-odd shops shoulder to shoulder with awnings over the footpath); a grid
      square to the shore behind it; the works (warehouses, marine workshop, fuel depot) at the north end of the
      esplanade where the cane tramway comes in. About 390 buildings
- [x] 0108 Rainbow Beach is strung along its beach: the esplanade follows the back of the dunes for a kilometre, its
      middle the main street with the shops on the land side and the surf club on the sand; short streets up from it,
      a back street along the contour, courts off that. About 250 buildings
- [x] 0108 Turtle Bay curls round its bay: the foreshore road along the water, lanes winding up the slope, a top road
      on the contour; the tavern and store by the jetty and the boat ramp. About 110 buildings
- [x] 0108 Cassowary Creek is a ribbon village: houses along the roads through it, two lanes along the contour from
      the crossroads, no grid. About 30 buildings
- [x] 0108 Checked over (tools: scratch island_check.py, tools/_marinetest.gd, tools/_islandfeattest.gd):
      buildings that stood on a road edge (13, the main street's corners: fixed), power poles on a road (35: fixed),
      road grades over their limits where pieces were joined (5: graded by the real spacing now), the marina's boats
      sitting on the pontoon fingers (now placed in the berths the pontoon actually builds), big blockers that let
      trees grow on the ovals (fixed in 0107), road furniture and streets now built where a camera's looking too
- [ ] Frame rate in Port Kinsale's main street on the GTX 1650 Ti: the screenshot rig counts ~3,450 draw calls there
      (the jungle spawn was ~2,900). Road furniture and boat models now cull sooner; if it's slow, next is merging
      the shop rows and the houses' far versions into fewer meshes
- [ ] Island, next (user 15:08): coral bommies and a living reef (fringing reef in the right places: corals grow best
      on the windward side, reef flats build up in the lee), sunlight caustics rippling on the sea floor, ruts in the
      beach sand (cars already sink and bog in soft sand and mud by the ground texture, but leave no ruts yet)

## Island infrastructure and furniture 2026-12-04 (0107)
User (10:16): "Any other infrastructure? Road furniture? Town furniture?" Asked to do all four: town streets, power
and road signs, island infrastructure, town features.
- [x] 0107 Town streets: kerb and gutter, footpaths, driveway crossovers, fences, give-way and stop signs and lines at
      the junctions, bus stops and shelters in each town (tools/make_streets.py now runs for the island too)
- [x] 0107 Power: 950 timber poles with crossarms and three sagging wires down the roads and streets, a street light on
      every other pole in town, power out the tracks to the radio mast and the lighthouse
- [x] 0107 Road signs: town name boards and 50 / 100 signs where the main roads come into the towns, curve warnings
      with their advisory speeds before the bends, chevron boards round the tight ones, W-beam guard rail where the
      ground drops away (1.2 km)
- [x] 0107 Infrastructure: Cape Kinsale lighthouse (its beam turns at night) with the keeper's cottage, the port's
      water tower, a 45 m radio mast on the range with red lights, a boat ramp with pontoon and car park at Turtle
      Bay, the port's fuel depot (three tanks in a bund), an 800 m gravel airstrip with a hangar, markers and a
      windsock
- [x] 0107 Town features: footy ovals at Port Kinsale (with lights) and Rainbow Beach (goals, clubrooms, scoreboard),
      a park in every town (playground, picnic shelter, BBQ; the war memorial and flagpole at the port), Port Kinsale
      cemetery, Rainbow Beach caravan park, a 3.8 km cane tramway through the cane with trestles over the rivers, a
      siding of cane bins and the loco, cross-bucks at the road crossings
- [x] 0107 User 11:35: "From a town planners perspective, does the placement of everything in plan view make sense?"
      Checked each town in plan. Fixed: the airstrip sat at the port's edge with its approach over the houses (now
      2.5 km west, no town within 2 km of either end's flight path, its own road); the port's warehouses and workshops
      were dotted among the houses (now a works precinct down the jetty road by the fuel depot); the tramway started
      nowhere (now from a loading siding by the wharf, round the town, out to the cane); the port had no police, post
      office, fire station or hospital (now on the main street with the pub and shops)
- [ ] Planning, next: Port Kinsale sits 1 km back from its jetty (the shore by the town is mangrove mud): a real
      waterfront would need a seawall and reclaimed wharf, or the town sited on the next bay
- [ ] Planning, next: a proper main street (shops both sides, angle parking, awnings) in Port Kinsale and Rainbow Beach

## Jetties, boats, island houses, guns 2026-12-04 (0106)
User (08:33): "Put out some piers and jetties and some boats! And make some new house styles to suit islands. Make sure
the town's are proportional to the island size. Find some models to replace the coded boats. Also add 10 firearms using
sketchfab and make a tab for equippable weapons and items in forge."
- [x] 0106 Jetties: a 240 m timber jetty with a T-head at Port Kinsale (out across the shallow shelf to 3.4 m of water)
      with a marina pontoon beside it (six finger berths, power posts, a fuel bowser), a 105 m railed jetty off Rainbow
      Beach, a 95 m T-head jetty at Turtle Bay. The generator picks each spot (shortest run to deep enough water, near
      town, off the rocks and the river mouths) and finds a road down to each one by grade
- [x] 0106 Boats: 22 real, drivable boats around them: tied up alongside the jetties, in the marina berths, out at
      anchor (a superyacht off the port); held by their lines until you take the helm; the far ones sleep (no cost)
- [x] 0106 Boat models from Sketchfab replace the made-in-code hulls (tinny, punt, deep-sea fishing boat, trailer
      sailer) and four new boats: inflatable, classic Riva-style runabout, 15 m motor cruiser, 40 m superyacht. The
      code hulls stay underneath for the floating and the collision (BOAT_CODED=1 shows them)
- [x] 0106 Island houses: FNQ high-sets (tall stumps, wrap-round verandah, steep pyramid roof, pale colours), pole
      houses (tall posts, skillion roof, big deck), 70s besser-block houses (white render, low tin roof), built-in
      high-sets (block below, boards and verandah above), beach shacks near the water; the old Queenslanders and brick
      houses are fewer now
- [x] 0106 Towns sized to the island: Port Kinsale is the real town (6 cross streets, back streets, about 560
      buildings), Rainbow Beach a beach town (~210), Turtle Bay a village (~95), Cassowary Creek a handful at a
      crossroads (~50)
- [x] 0106 Ten new guns from Sketchfab: AK-47, AR-15, Ruger Mini-14, M1 Garand, Mosin-Nagant, Winchester 1873, MP5,
      Thompson, Colt M1911, Desert Eagle; new ammo (5.56, .30-06, 7.62x54R, .44-40) with recipes; found in loot crates,
      sheds, security, air drops and carried by scavs
- [x] 0106 Forge > Weapons & items tab: every gun, ammo, tool, med, food, clothing and pack, placed in the world
      (guns come loaded)
- [ ] Not yet checked in a real hand: the new guns' hold and sights (checked side-on only)

## Kinsale Island: Far Cry 3, Aus tropics edition 2026-12-03 (0102)
User (22:53, going to sleep): "Tropical mountains with spectacular views, big long beaches that the waves take advantage
of, a river or two and heaps of jungle. Some good spots for 3-4 villages/towns to go with good terrain to traverse in
between with realistic Earthmoved terrain for road implementation. Mangroves, shallows. Some more plant variety would be
cool! Vines in forests would be a good touch, generated. Can we get water to have a 3d wave? And make it super
realistic? Basically far cry 3 Aus tropics edition map. Rocky points at the beach". Also: "lock away the tvw [Tweed]
for the moment" and "I didn't know you could forage" (survival know-how).
- [x] 0102 Kinsale Island, a new world, the default: a 15 km generated high island in the Far North Queensland style
      (tools/tropic/gen_island.py). The ranges are worn by real erosion physics (stream-power, like landscape-evolution
      research models) so ridges and gullies branch the way real ones do, then rain-drop erosion for the small gullies,
      scree and fans; Mt Kinsale about 1,000 m
- [x] 0102 The coast: long surf beaches on the weather (east) side built out across the bays between rocky points, with
      dunes, a berm, a sand bar the waves break on and the shelf beyond; cliffs and rock platforms on the points;
      mud flats and mangroves on the sheltered west round the estuary; a coral reef flat and lagoon off the north
- [x] 0102 Two rivers and their creeks traced from the drainage: beds dug, flood plains laid along the big ones,
      meanders where they cross the flats, an estuary where the west river meets the sea; the water runs white where
      it drops fast (rapids, cascades)
- [x] 0102 Four towns on sites picked for flat ground: Port Kinsale (the port, south-west, cane farms and mangroves),
      Cassowary Creek (a hill village in the saddle of the range), Rainbow Beach (the surf town, south-east), Turtle Bay
      (a fishing village on the north bay): Queenslanders on stumps, cottages, sheds, a pub, shops, servos, a church,
      a school, the port's warehouses (856 buildings: a fraction of the Tweed's 41,000)
- [x] 0102 Roads found across the country by grade: a main road right round the island and two over the range (one
      zig-zags down to the coast), tracks to the summit and the points, streets in the towns. Every road is earthmoved
      into the ground: the formation at the road's level, cuttings at 1:1 with a table drain, fill batters at 1:2, bare
      earth in the cuts, grass on the fills; nine bridges where they cross the rivers and estuaries
- [x] 0102 Rocks: 56,000 boulders heaped on the points (some awash on the platforms), on the cliffs and the tops,
      choking the steep creeks; the big ones are solid
- [x] 0102 Jungle: lowland rainforest (fan palms, figs, black bean, Bangalow palms, lilly pillies), upland rainforest
      (hoop pines, tree ferns), littoral forest behind the beaches (beach almond, pandanus, coconuts, she-oaks), paperbark
      swamps, open woodland on the lee ridges, the cane gone wild on the plain, mangroves on the mud
- [x] 0102 New generated plants: Licuala fan palm, black bean (buttressed), beach almond (tiered branches, red leaves),
      ginger on the forest floor, and vines: lianas (woody stems twisting up into the crowns, cords and loops hanging
      back down) and climbers wound up the trunks, on a share of the rainforest trees
- [x] 0102 The forest to the skyline: past where trees are drawn the ground's painted as canopy, so a range of
      rainforest reads as rainforest from the summit
- [x] 0102 The sea in 3D: real wave shapes (six Gerstner waves: the trade-wind swell from the east-south-east, a
      crossing swell, wind chop) on a grid round you; the surf near the shore follows the coast (wraps round the
      points), grows as it shoals, peaks and leans forward, breaks where it's as deep as it is high (on the bar, then
      at the beach), white water rolling in behind; smaller in the island's lee; boats and swimmers ride the same swell
- [x] 0102 The Tweed's locked away, not lost: launcher and Esc menu > World: Kinsale Island / Tweed full / Tweed empty;
      each world keeps its own save, Forge layout and terrain edits
- [x] 0102 Field Guide (J, or Esc > Field guide): staying alive, water, food, foraging, fire, making things, building a
      base, danger, vehicles and boats, the island, the keys. And tips the first time things happen (hungry, thirsty,
      by a creek, crouched on open ground, night coming, a car, a zombie, a scav camp's smoke): once each, Esc menu
      turns them off or back on
- [x] 0103 Roads that share a corridor are joined, not laid twice (two road surfaces on one strip flickered and two
      bridges stood in one place); the bandits' road map is joined at those junctions too (they patrol the island)
- [x] 0104 The dotted ribbing over every hillside (user, 06:45: "dotted noise on every part of the heightmap"): it
      was in the heightmap: the erosion model's eight-way flow routing left a one-cell striping on every slope, and its
      last shake of random noise was left in. Both gone (smoothed out at that stage); the slopes now show only the real
      gullies. The distant painted canopy no longer repeats in a grid either
- [x] 0105 User 08:09: "NO trees, houses in water, roads at 80 degree inclines". Three real faults:
      the towns had no plants at all (the plant map marked them as town, and the game clears town ground for the
      Tweed's own yards: the island's towns now get gardens, mangoes and palms); Port Kinsale sat on the estuary mud
      at 3 m with houses at the water's edge (towns now need ground over 5 m, off the mud, back from the sea; houses
      over 2.5 m and 35 m from the water); the ranges were far too steep (much of the high ground over 60 degrees) and
      a road cut down to stay near the ground broke its own grade limit (the summit track hit 97%). Now: rounder
      ranges (peak 910 m, a third of the land over 20 degrees, 8% over 35), roads that can't make the grade wind round
      instead, main roads 10% at most, tracks about 20, the clip that broke them removed
- [ ] Island, next: a cassowary; bandit patrols and wrecks on the island roads (they're wired, untested in a long run);
      a lighthouse on the south-east point; distant islands on the horizon (jetties at Port Kinsale and Turtle Bay:
      done 0106)
- [ ] Island, next: the waves' breaking crest as a real curl (now a peaked, leaning crest and white water)

## Trees back 2026-12-03 (0101)
User bug 22:00: "Theres no trees or forests or valley fog anymore." (6 fps, the plants job 50-115 ms a frame)
- [x] 0101 Trees are back: the tree-detail bands (0098) were filled through copies, so every one came out empty, and
      the re-sorting ran every frame while you flew. Sorting's now cheap and waits while you fly fast
- [x] 0101 Valley fog set in the Forge stays whatever the hour (at 5 pm the sun had burnt it off)

## Frame rate, all of it 2026-12-03 (0100)
User: "Any thing else the game needs to get better framerate?" ... "Do it all boss"
- [x] 0100 Measuring: F3 shows where the frame goes (scripts, physics, the renderer, the graphics card) and which half
      of the computer is holding it back; every bug report carries it. Esc menu > Benchmark: the same 2-minute
      flight over a town, the bush and the coast every time, results saved and sent with the next bug report
- [x] 0100 The hills hide what's behind them from the renderer (occlusion culling had only the buildings, and it
      was never switched on in the project: on now)
- [x] 0100 Physics: tried 60 a second; the cars' suspension went jittery (90 times the chatter), so it stays at 120
      and the other things in it tick less: animals now as well as NPCs (60/30/15 a second by distance)
- [x] 0100 Forest shadows: trees past 130 m cast none when your shadows don't reach that far (the whole cell's trees
      were drawn into both shadow layers)
- [x] 0100 Fewer draws: the scrub and grass in bigger blocks (about half the draws); a car's small parts drawn only
      within 30 m and casting no shadow (a parked wagon was 80 draws)
- [x] 0100 No more than 16 / 24 / 32 / 40 people awake at once (by shadow quality); the furthest idle ones wait unseen
- [x] 0100 The mangrove mud (0093) never shipped in a patch: it does now
- [ ] Frame rate, next: whatever the benchmark on the user's PC says

## Generated plants only, frame rate, bugs 2026-12-03 (0099)
User: "Please also fix dandelion grass clumps, and remove any non generated foliage or flora. Keep optimising FPS
today." / bug 06:57 "qld terrain pokes through our main terrain" / bug 07:02 "road node builder flattened terrain, no
collision" / bug 07:04 "hi vis shirt from zombie is just solid orange on me"
- [x] 0099 Every imported and scanned plant retired (not placed, not loaded, not in the Forge): the scanned
      undergrowth, the imported ferns, shrubs, palms and trees, the scanned weeds and the dandelions (23,000 triangles
      each; they were loaded every start and never placed). Three new generated plants take their places: a ground
      fern, an elephant ear and a rainforest shrub. The scanned grass clumps stay (ask if those should go too)
- [x] 0099 NPCs think and move at 60 a second near you, 30 out to 60 m, 15 beyond (they were doing it 120 times a
      second with the physics: five times a frame at 25 fps); people further off are animated every 2nd / 4th frame
- [x] 0099 Volumetric fog on a coarser grid on the lower shadow settings
- [x] 0099 The country past the map isn't drawn over the map's own ground any more (the Queensland ground added
      since its hole was cut)
- [x] 0099 Ground the Forge's road tool grades gets its collision rebuilt (you sank into it)
- [x] 0099 The hi-vis shirt on a MakeHuman body: fluoro shoulders and sleeves, dark body, reflective tape
- [x] 0100 Frame rate, next: cars' physics (kept at 120: see 0100); shadow casters in the forest

## Tree detail, worn roads 2026-12-03 (0098)
User: "Fix the tree lod. Make the roads look not real with cracks, pot holes and puddles"
- [x] 0098 Trees: each tree drawn at the detail its own distance calls for (full up to 45 m, simpler to 130 m,
      simplest beyond). Before, every tree in the 256 m block you were in was drawn at full detail
- [x] 0098 Roads worn out: crocodile cracking where a stretch is bad, long cracks everywhere, potholes (gravel in
      the bottom, a bowl to them), and puddles: a third of the potholes hold water even in the dry, all of them and the
      low spots fill when it rains, and the whole seal goes darker and shiny when it's wet, with ripples in the rain

## HD roads, boat floors 2026-12-02 (0097)
User (22:32, going to sleep): "Can you make the roads look HD as last. Also can you make sure boat models have
floors, they appear to be missing."
- [x] 0097 Roads up close: the asphalt's own photo, bumps and shine laid over the painted roads at full resolution
      (they were a picture at 8 cm a pixel at best: a soft smear with no relief); the paint lines stay clean
- [x] 0097 Boat decks: the fishing boat's, the yachts', the ferry's and the tug's decks faced down (you looked
      straight through to the inside of the hull); the tinny and punt floors were fine
- [x] 0098 Roads: potholes, cracks, puddles in the rain
- [ ] Roads, more: worn wheel tracks, weeds growing in the cracks up close

## Mixamo walk and run, clouds in front of the hills, frame rate 2026-12-02 (0096)
User: "I'm logged into mixamo" / bug 21:47 "storms are masked by terrain ... clouds cannot go in front of terrain" /
bug 21:51 "What are these random puffs?" / bug 21:53 "Floating leaf piles arent fixed on slopes yet. Same with grass." /
"my framerate is just so ass. Any ideas? ... Im on low low low and 60% render"
- [x] 0096 Walk, run, sprint, idle and crouched walk are Mixamo motion capture (downloaded through the user's Chrome,
      on his Drive in WASTELAND/mixamo, baked into mx_clips.res): the everyday pace is a proper run now, Shift a real
      sprint; speeds matched to each clip's stride so the feet don't skate. The rifle moves use the same legs
- [x] 0096 Clouds and rain shafts drawn in front of the hills and the ground: a storm past a range isn't cut off by
      the skyline any more, and from up high the clouds under you are there over the country
- [x] 0096 The coarse chequer pattern over the clouds is gone
- [x] 0096 The grey puffs were the storm's gust-front dust: only on bare ground now (beach, dirt, open paddock), never
      in the bush, and fainter
- [x] 0096 Leaf litter and grass sit down into the ground: the terrain is drawn in flat 5 m triangles that lay up to
      half a metre under the smooth surface they were placed on
- [x] 0096 Frame rate: the scanned undergrowth (anthurium, pachira, mossy rock, stump, nettle, periwinkle, calathea,
      shrubs) was full scan detail, up to 77,000 triangles a plant, millions in the bush: cut 7x with no visible
      change; roads no longer cast shadows (400+ shadow draws); on the lowest shadows the scrub casts none and every
      model drops to its simpler versions sooner
- [x] 0098 Frame rate, next: the trees' level of detail per tree (was per 256 m block)
- [x] 0099 Frame rate: the dandelion scans (23,000 triangles a clump) are gone

## See-through trees, 3D clouds 2026-12-02 (0095)
User (bug report 20:05, Medium settings): "this tree is clearly still see through" / "the weather systems need to be
3d big dog. Like, need! Also the new walk and run animation are goofy asf"
- [x] 0095 Tree trunks solid at last: the bark's material worked out leaf-edge softening from nothing (a divide by
      zero) and drew every trunk half see-through, on every setting, since 0.2.84. The trunks get their far-off simple
      versions back too (0.2.91 had thrown them away chasing the wrong cause): a bit more frame rate
- [x] 0095 The clouds are 3D: volumes out in the world with depth and parallax, lit through themselves: fair-weather
      cumulus with flat grey bases, storms as towers up to 10 km with their anvils spread downwind and dark bases,
      showers as greyer heaps, rain shafts under them, lightning lighting them from inside; they drift with the wind
- [x] 0095 Roads, kerbs and paint marks get tangents (the log was full of warnings about them)
- [x] 0096 Walk and run: Mixamo's motion capture in place of the cartoony library
- [x] 0096 Clouds drawn in front of mountains

## Valley fog, weather in places 2026-12-02 (0094)
User: "Volumetric valley fog??? Also when I drag the weather slider to storm, it just fills the whole sky with cloud.
... how do we have isolated weather systems underneath clouds?? They are already volumetric. Will fog be volumetric
too? Will you use sun direction to burn the fog out of the valley, so hidden fog stays unvaporated if it's out of
line of sight of sun? Do you see what I'm getting at here?"
Also: "The bird models would be better if they weren't just coloured models of other birds or 'good enough from a
distance' even though it's the wrong bird model."
- [x] 0094 Valley fog with depth: after a clear, still evening the valleys fill (the Tweed floodplain, its side valleys,
      the creek flats; deeper where the hills round about are higher), the hills standing out of it; a sea of it from
      the ridges, 50-60 m sight inside it
- [x] 0094 The sun burns it off where it reaches it: from the real terrain's horizon, the hour the morning sun first
      gets onto each spot; sunny slopes clear first, valley floors under the eastern ridges last, thinning from the top
      down; it glows where the sun's on it and stays cold blue-grey where it isn't yet
- [x] 0094 Weather in places: the clouds sit over the country where they are (thick and dark over a shower or a storm,
      broken or clear between); "rain" is showers drifting across, "storm" is storms about with sky between them, one
      on its way over you; rain only falls under them (the Forge's slider: Clear, Cloudy, Showers, Storms about)
- [ ] Birds: the real species (sulphur-crested cockatoo, galah, kookaburra, magpie, ibis, pelican, a dark wedge-tailed
      eagle) instead of other birds' models recoloured: perched models of the real birds, a wings-spread one for flight
- [ ] Sound muffled in the fog
- [x] 0095 Clouds you can fly up into (3D now)

## Real vegetation and land use, gone wild (asked 2026-12-02; Tweed map, on hold while it's locked away)
User: "You know how you've just found the mangroves map somehow? Can you do that for other tree types? Or anything
else real world that is worth translating into an overgrown believable game version of the Tweed?"
- [ ] Forest types from the Tweed vegetation map (VIS 3912, 57 classes) instead of the guess: rainforest, wet and dry
      sclerophyll, paperbark / swamp she-oak swamps, littoral rainforest, camphor laurel, heath, foredune scrub,
      saltmarsh, sedgeland, freshwater wetlands, plantations, cleared paddocks
- [ ] Farms from the NSW land use map (2017, tertiary classes with commodities), all gone feral: banana plantations
      on the hillsides, macadamia / avocado / stone fruit / pecan orchards in rows, cane, tea tree, turf farms, dams
- [ ] Places from it worth making wild: quarries, landfill, sewage works, the airport, golf courses and sports fields
      gone to scrub and long grass, glasshouses and shadehouses, dairies, poultry sheds, horse studs

## Mangroves, ground cover on slopes, air drops, rifle moves 2026-12-02 (0093)
User: "I want various mangroves, and I want them placed in realistic locations. Can you do that? Also can you make
grass and forest floor decals please stick to the ground. They're stuck horizontal which means that float out on
sloped terrain. I also want air drops please. Please also fix gun animations. Fanks."
- [x] 0093 Mangroves, three kinds: grey mangroves (low spreading trees, several stems, a carpet of pencil roots round
      them), river mangroves (dense many-stemmed shrubs on the creek banks and the landward edge) and red / stilt
      mangroves (on arching prop roots at the water's edge, aerial roots hanging from the branches), with young ones
      coming up under them and mud underfoot
- [x] 0093 Placed where they really grow, from the Tweed Shire vegetation map (its "Mangrove Open Forest" areas):
      Terranora Broadwater and Inlet, the lower Tweed (Chinderah, Fingal, Barneys Point), Cudgen, Cudgera and Mooball
      creeks; red ones out on the water's edge, grey through the forest, river mangroves on the landward side
- [x] 0093 Grass, scrub and the forest floor's litter follow the slope (they stood level, so the downhill side hung
      out over the ground); stems and trunks still stand upright
- [x] 0093 Air drops, about once a game day: a transport plane drones over, a crate comes down on a parachute, red
      smoke pours off it (a strobe at night), and it's full of army supplies (rifles, ammo, medkits, rations, water);
      the HUD says where it came down; the thump draws zombies and often a bandit patrol
- [x] 0093 Rifle walk, jog, sprint and idle: the new motion-captured legs with the arms carrying the rifle (the old
      hunched march and stilted run are gone)
- [ ] Air drop crates aren't saved with the world (a drop you haven't opened is gone after a reload)
- [ ] Rifle crouch, shoot and reload moves are still the old soldier clips
- [ ] Saltmarsh (the Tweed map has it too: low succulents behind the mangroves) not done

## Animations, Kingscliff coast, soft water edges, beach swash 2026-12-02 (0092)
User: "Need better walk, run and idles animations for player. And zombie walk needs to be a proper zombie shamble, it's
just an old man walk animation. Reckon we can also HAVE A LOOK AGAIN at the Kingscliff satellite, cudgen creek. It's
just not matching reality. The shape of the waters edge doesn't match satellite. Same goes for the rest of coast. Also,
is there a way to get rid of the hard edges of any body of water? And can we get some realistic small tumbling waves on
beaches that dashes to the sand and leaves a wet shiny mark then retreats?"
- [x] 0092 Player on foot (gun away): new idle, walk, jog and sprint, crouch idle and crouch walk (Quaternius
      Universal Animation Library, CC0); a jog between the walk and the sprint
- [x] 0093 Player with a rifle out: the new legs with the rifle carried (walk, jog, sprint, idle)
- [x] 0092 Zombies shamble (a proper zombie walk, a zombie idle and a scratching attack), slower
- [x] 0092 The coast follows the NSW aerial photos' waterline wherever they cover it (the whole NSW coast): Kingscliff's
      wide beach in front of the town was under the sea, the beaches south of Cudgen Creek were 30-60 m too wide, and
      a half-kilometre slab of flat "sand" stood out in the bay north of Fingal Head
- [x] 0092 Cudgen Creek: the beach no longer dams its mouth (the lower creek was filled in to 0.6 m); the creek and its
      lake read as still water, not surf
- [x] 0092 Soft edges on the sea, rivers, creeks and lakes: the water fades in over its first few cm of depth, no hard
      line where it meets the ground
- [ ] Check in game (renderer here can't draw the sea): the swash, the wet sand's shine at low sun, the soft edges
- [ ] Inland of Bogangar / Cabarita the game shows a big patch of still water where the photo shows swamp forest
      (the survey's ground is under sea level there); left as it is for now
- [x] 0092 Little waves running up the beaches: a sheet of clear water rushes up the sand with foam at its front,
      stops, drains back, and leaves the sand it covered dark and shiny, drying over half a minute; every wave reaches
      a different height and they're out of step along the beach

## Forge undo, clear-all leftovers, trunks, wet sand 2026-12-02 (0091)
User: "When I have cleared all buildings, fences and sero canopies remain. Tree trunks are still see through. When I
press ctrl+z in forge to undo it also makes me go down. Can you make it just Z, and make a little noise to let you know
it worked." "Also those footprint sounds can go entirely." "And theres no badit infrastructure at the smoke stacks. Or
bandits" "Wet sand also looks like mud on beaches"
- [x] 0091 Forge: Z undoes (with a click; a dull blip when there's nothing left), hold Z to go back to human; Ctrl+Z
      gone (Ctrl is fly-down)
- [x] 0091 Clearing all buildings takes the servos (canopies and all), wreckers' yards, landmarks and back yard fences
      too (and the empty map the fences)
- [x] 0091 Tree trunks keep their full mesh at any distance (the baked LODs opened gaps along their seams)
- [x] 0091 Footstep sounds removed
- [x] 0091 Camps and roadblocks build under the Forge camera too (they only came up round the player on foot)
- [x] 0091 Wet beach sand: the dry sand darkened and smoothed with a sheen (the old scan read as mud)

## Gunshots, echoes, storms, bandit camps and wrecks 2026-12-01 (0090)
User: "2. But also with new more realistic gunshots. ... Thunder also implies weather beyond rain clouds. 6. I like the
visual presence options best." / "I can also only see the bald eagle model, he flies at 90°. I haven't seen any other
bird." Bug reports: "The land is flickering black and the sun is moving super fast by itself" / "Leaf piles float off
the ground when on a slope, and trees are still see through"
- [x] 0090 Gunshots from real recordings (SSE Library, CC0), six classes (rifle, carbine, .22, pistol, magnum,
      shotgun), layered by distance: the close bang, the far thump and roll; sound arrives late with distance
      (343 m/s); the place answers (open paddock roll, forest scatter, town slaps, indoor boom); echoes off the real
      hills round you; a supersonic snap when a rifle round passes close, a whizz from a slow one
- [x] 0090 Storm cells you can watch coming: towers with anvils on the horizon where they really are, rain curtains
      under them, lightning bolts striking real spots (close ones light the land), thunder delayed by distance from
      the strike's direction (crack close, clap mid, roll far), the gust front bending the trees and blowing dust
      before the rain. "Storm" weather now sends a cell; tropical afternoons build their own
- [x] 0090 Camps seen from afar: a column of wood smoke by day, the fire's glow at night
- [x] 0090 Burnt-out wrecks on the verges of the main roads and tracks; bandit roadblocks (a chicane of burnt cars,
      drums and tyres), mostly near camps; the patrols slow and weave through them
- [x] 0090 Birds: the eagle (and the gulls) faced the right way; birds spawn closer and move about more, and in the
      Forge too
- [x] 0090 Black flickering land and a white blob opposite the sun at dawn and dusk (and NaNs across half the night
      sky): fixed in the sky shader
- [x] 0090 Leaf litter fitted to the ground under each piece (smaller pieces, none on steep slopes); tree crowns keep
      their leaves further off (no more see-through canopies at a low render scale)
- [ ] Sonniss gun recordings to replace the old SSE ones, if the user links the desktop app or drops them in Drive
- [ ] Camps: building one near you can stall a frame for about a second (Prof "camps" 1047 ms in a bug report)
- [ ] "The sun is moving super fast by itself": not changed. The day is a 60 minute cycle by design (45 min of
      daylight, 15 of night), so the sun crosses the sky in 45 minutes. Longer days if wanted: the user's call
- [x] 0095 Tree trunks no longer see-through (it was the bark's shader); the other birds (crows, cockatoos, gulls) showing up
      as well as the eagle (0090)

## Sky, smoke, bandits, empty map, forests, birds, cows 2026-12-01
User: "Can you make the Skybox more believable? Whilst still working with the clouds we have? Also noticed soot and
rooster tails are not volumetric clouds, just square particles. ... we need bandit patrols! Cars need a second seat,
and a third for fitted mounted weapons to trays and tubs. ... a bandit patrol that will realistically not realise a
player is nearby if the player is hidden, or not in line of site. They need to follow main roads. ... wipe the
buildings on the map and to only keep main roads. ... make sure forests are realistic? It's a tropical environment but
there are some pine plantations here and there. Dress each type of forest up with believe forest floors and canopies.
Sounds too? Leaf crunches, whip birds, magpies, crows, kookaburras etc. only in realistic locations. Can you find a cow
model that is rigged and have passive random cows with a realistic model?" "Wanna find some birds to that follow a
realistic flight and perching movements?"
- [x] 0089 A more believable sky over the same clouds: an atmosphere (pale hazy horizon, deep blue overhead, brighter
      round the sun), sunset glow along the horizon with the earth's shadow and pink band opposite, a limb-darkened
      sun, the Milky Way at night; the clouds lit (silver edges, grey bases, self-shadowed, warm at dusk, hazed far off)
- [x] 0089 Soot and rooster tails as soft lit puffs instead of square particles; a billowing dust cloud off dry dirt,
      sand and gravel that hangs and drifts (none off mud or wet ground)
- [x] 0089 A passenger seat in every car with a cab wide enough; a gunner's spot behind a mounted M1919 (7.62 NATO)
      on utes and trays (fit the gun mount at the back; R feeds it 7.62 rounds); F gets you into the nearest free seat
- [x] 0089 Bandit patrols on the main roads and tracks: driver, often a passenger, a gunner on a ute. They only see you
      down their line of sight; cover (cane, scrub, long grass), crouching and the dark hide you; they slow and stare,
      pull up and look, then fight (the gunner from the tub); they search, get back in and drive on
- [x] 0089 New-game choice "Empty map" (launcher, or the pause menu: reloads): no buildings, servos, yards or town
      streets; the main roads and the country tracks stay (your own Forge buildings stay)
- [x] 0089 Forests by type: rainforest (gullies, the caldera), wet sclerophyll, dry sclerophyll, paperbark swamps and
      pine plantations in rows (hoop and slash pine); each with its own understorey and forest floor (leaf litter,
      bark and gumnuts, pine needles, fallen logs)
- [x] 0089 Bush sounds by habitat and time: rainforest, day birds, cicadas in the gums at midday, frogs at night and
      in the wet; calls placed out in the bush: whipbirds in the rainforest and wet forest, magpies and crows over the
      paddocks, roadsides and towns, kookaburras at dawn and dusk, cockatoos; quiet in the rain, muffled indoors and
      in a car. Footsteps by what's underfoot: leaf litter crunch in the forest, dirt, grass, gravel, sand, seal
- [x] 0089 Birds you can see: crows (perch in the trees or walk the ground, fly off to other trees, cawing), mobs of
      white cockatoos, gulls wheeling over the beach and water, a wedge-tailed eagle soaring; flap and glide, bank
      into turns, drop in to land, flush when you come near or fire (no wires to sit on: the empty map has none)
- [x] 0089 Cattle: mobs of Brahman cows (three coats) on the open paddocks: graze head down, look up at you, amble
      off if you walk right up, run at a shot, moo now and then
- [ ] Bandit patrols: check them in game (driving quality round junctions, how quick they spot you)

## Overnight 2026-11-30: boats, floods, town brush, instanced buildings, grass
User: "do 1, 2, 3, 4, 5 all at once ... I want some houseboats, deep sea fishing boats, some tinnies, some punts, a
couple different sized yachts all with interchangeable cabin steer or rear motor steer. 2hp outboard to twin V8 motor
types. This means boat ramps and jetties with their appropriate furniture and infrastructure are necessary. I also want
a boat trailer. And you need a tow ball to tow anything. A boat on a trailer is secured by one point in the front of the
trailer, and a tie down strap thing can be used to further secure the boat to the trailer as per player placement."
"Reckon you can add a ferry and a tug boat too? I want them to be listed in their own sub category under vehicles. All
the boats that is."
- [x] 0085 Boats: tinny, punt, houseboat, deep sea fishing boat, two yachts (sails, G), ferry, tug; cabin steer or
      tiller (rear motor) steer, swappable on any boat (Forge Vehicles tab -> Boats: pick, then "put this on the boat
      I'm aiming at"); motors 2, 15, 40, 90, 150, 250 hp and twin 250 outboards, V8 and twin V8 inboards; their own
      Boats list under Vehicles. W/S throttle lever, Space neutral, A/D steer, L lights, V camera; "Take the helm"
- [x] 0085 Boat trailers (small single axle, large tandem), tow bar (fit it from the car's back end, or the tow bar
      item in car-parts loot), hitch / unhitch, the winch strap clipped on the bow eye holds it at the front, your
      tie-down straps hold the rest
- [x] 0085 Boat ramps (1-3 lanes, rock armour, floating pontoon on a gangway, lights, sign, fish-cleaning table
      with roof, tap, bin, bollards, sealed car-and-trailer park), timber jetties (piles, bollards, cleats, lights,
      ladder, life buoy, bench, bin, rails and a T-head with a fuel bowser if wanted) and marina pontoons (finger
      berths, power pedestals, fuel bowser): Forge key 8, shore end then out over the water
- [ ] The real boat ramps and jetties (OSM slipways and piers) placed on the map by themselves
- [ ] Check in game: backing a trailer down a ramp and floating the boat off; jack-knife angle when turning tight
- [x] 0086 Floods: a long storm sends the water up over the flood plain (about 2-3 m after a 10-minute storm) and it
      drains away slowly after; Forge -> Time & Weather -> Flood holds it at any height up to 9 m. Boats float on it,
      cars are held back and lifted by it and drown their engine when it's over the air intake (no restarting till
      it's out), you wade and then swim (Space up, crouch down)
- [x] 0086 Standing on a boat you ride it (walk its deck while it moves); no more boats flipped by someone standing on
      them or swimming up under them
- [ ] Floods: the river running fast and carrying things; debris lines after
- [x] 0088 Town brush in the Forge (key 9): click round a zone, Enter: streets on a grid (graded, kerbed by style)
      and houses down both sides facing the street. Styles: suburb, old town (Queenslanders and a main street of shops
      with a pub, church and post office), beach village, country village (big blocks, pub, hall, church), farms
      (gravel roads, farmhouse, sheds, dairy). Street spacing adjustable; one Ctrl+Z takes it all away
- [x] 0088 Cheaper far buildings: past 420 m each 200 m block of buildings is one mesh in one colour per material
      (one draw call instead of ~22), and the nearer blocks cast their shadows from that one-surface version. A street
      view in Murwillumbah went from ~2,560 draw calls to ~1,930 (measured in the sandbox renderer)
- [ ] A real instanced building kit for the near buildings (walls, windows, roofs as shared pieces)
- [x] 0087 Generated grass, and the rest of the native trees (see the 0082 list below)

## Forge fixes, layouts, trees, Queensland ground 2026-11-30 (0084)
User: "ctrl + z just turns me back to a human instead of undoing a building. And can you make a menu show in the
pallette for the building variation options. And any chance you can save the current map layout with all the
buildings, and in the pause menu give me an option to wipe the building pallete clean? Also please take a look at the
drawing layering for the new generated trees, they're opaque and the parts of the trees that are infront of billboards
are completely see through from the player pov." / "Also on the queensland side it appears as if the satellite
heightmap and textures are still in existence ... The terrain is a totally different colour. Please fix ... whatever
it takes to obtain the lidar for that, and to match it to the terrain that we currently have on the nsw side"
- [x] 0084 Ctrl+Z undoes in the Forge (Z with Ctrl held no longer leaves the Forge)
- [x] 0084 Building options: Tab opens straight on the Builder tab while a build tool is in hand; a panel on screen
      shows what the next click makes; [ ] changes kind / lanes, Shift+[ ] storeys / kerb / hump
- [x] 0084 Pause menu -> "Map layout": save the map as it is under a name, load or delete saved layouts, wipe all the
      buildings (the map's, optionally yours too), wipe the local streets (and town kerbs and footpaths; highways and
      main roads stay), back to the original map
- [x] 0084 Generated trees drew in the transparent pass (sorted by whole chunks against the cane and grass cards, so
      cards behind showed through the leaves): back in the opaque pass, alpha-tested with soft edges
- [x] 0084 Queensland LiDAR across the whole north: the main map's Queensland hills (Currumbin, Tallebudgera,
      Tomewin), the border strip (junk the service returns outside Queensland filtered out this time), and new ground
      where there was none (west of the strip, north of the old map edge: Currumbin Valley, Elanora) with plants and
      ground textures. The strip's ground textures by rule (no more cane-paddock blocks mirrored from down south)
- [ ] The new Queensland ground west of the strip has no roads, towns or buildings yet (the Forge can add them)
- [ ] Two small patches near Currumbin / Bilambil where the LiDAR service only had junk are smoothed over

## Forge: draw your own world 2026-11-30 (0083)
User: "In forge mode, I want a building generator where I select the 4 corners of a building footprint on the ground,
then select what kind of building it is, room counts, levels, and other variations. I also want a road node painter
where I can select point to point, then choose the gutter type, the lane count. I also want a bridge placer too that
uses the bridge generator. Also, the painter terrain that we have has random splotches of grey through it everywhere.
Please fix that. Also fix the entire coast, and can you grab the lidar of Queensland too?"
- [x] 0083 Building generator (Forge key 5): click the four corners (the first two are the front); kind (23: houses,
      Queenslander, shack, estate brick, two-storey, 70s units, sheds, dairy, workshop, warehouse, shop, tower, pub,
      school, church, hospital, police, fire, post office, motel, club), storeys (houses 1-3 with real stairs, shops
      1-2, towers 5-14), bedrooms, bathrooms, walls, colour, roof, roof sheeting, verandah, slab / low stumps / high-set,
      a name for the sign. Built like the map's own: rooms, doors, windows, furniture, loot. "Rebuild the last one"
- [x] 0083 Road painter (key 6): click node to node, Enter lays it; 1-6 lanes (lane lines for 3-6), barrier kerb,
      roll-top kerb, kerb and paved footpath, gravel shoulders or none; bitumen, gravel or dirt; grades the ground
- [x] 0083 Bridge placer (key 7): click both ends; the bridge kit (deck, barriers, girders, piers, wing walls, the
      ground shaped to meet it); lanes, a hump in the middle
- [x] 0083 Delete (3) takes away buildings, roads and bridges, yours and the map's; "Erase buildings round me" and
      "Erase local streets round me" (highways and main roads stay) in the Builder tab; it's all saved with Ctrl+S
- [x] 0083 The grey splotches: the ground read off the aerial photos had every pale paddock, verge and yard as concrete
      and the steep hills as grey sea rock. Paddocks are bare ploughed soil now, verges grass, the hills earth and
      stones, the grey rock only by the sea (tools/ground_fix.py)
- [x] 0083 Queensland LiDAR for the border strip (the Queensland Government's DEM, tools/qld_lidar.py): bare earth now
      where 40% of it was public satellite heights (roofs and treetops)
- [x] 0083 The coast: the border strip's beaches (Kirra, Coolangatta, Greenmount, Point Danger) get the same smooth
      shoreline, sand and shelving bed as the rest; no more trees standing in the surf there (the old plant map had the
      old shoreline); the fake beaches round the Terranora broadwater are gone
- [ ] THE MAP (still the user's call): the Forge can now clear the map's buildings and streets and draw new ones; the
      proposal stands to clear every house and local street map-wide and keep highways and main roads
- [ ] Forge buildings on any 4-sided shape (they're squared up to the best rectangle for now)
- [ ] Junctions where Forge roads meet (they overlap cleanly but there's no kerb return round the corner)

## Our own trees, grass and map 2026-11-30 (0082)
User: "More generated tree types please. The older cane texture was good, the new texture has hard vertical cuts at the
sides of the billboards. Maybe use some reference photos to make them. ... Maybe it's time to get rid of any 3d tree
model we've had to import and just generate our own trees. ... Can you generate grass? ... Next big call. The map. ...
Our biggest issue is the frame rates and stuttering from all of the buildings. ... We must either make our own terrain
or erase all house placements and roads on the TV map we currently have and draw our own ones on."
- [x] 0082 Cane: the hard vertical cuts at the card sides are gone (blades kept inside the card, edges fade out); the
      blades are back to the old card's long arching shape, on the new jointed stalks
- [x] 0082 14 more generated species: tallowwood, brushbox, camphor laurel, strangler fig, poinciana, jacaranda, coast
      banksia, she-oak (casuarina), cottonwood (beach hibiscus), Bangalow palm, cabbage-tree palm, coconut palm, tree
      fern, pandanus. Same wind/backlight shader and shared textures as the gums
- [x] 0082 Imported tree models retired from the world (jungle tree, island tree, rubber fig, tree2, coconut, palms,
      jacaranda, ghost gum); banana and bamboo still imported
- [x] 0087 Generated the rest: hoop pine, lilly pilly, flame tree, scribbly gum, ironbark, blackbutt, swamp mahogany,
      grass tree, burrawang, lantana, mango, frangipani, bottlebrush, macadamia, banana, bamboo (the imported banana and
      bamboo retired: nothing imported is left in the bush)
- [x] 0087 Generated grass clumps on the wind shader: tussock, blady grass, lomandra, spinifex on the dunes
- [ ] Macadamia orchards in rows (they're scattered singly in the open country for now); kikuyu clumps
- [ ] Check the frame rate in town and the forest with the 20 new kinds (each kind in a 256 m cell is two draw calls)
- [ ] THE MAP (waiting on the user's call): proposed to keep the real terrain, clear every house and the local street
      grid, keep highways and main roads, and build a few towns, villages and farmhouses of our own (2-4k buildings
      instead of ~33k) from an instanced kit, with a page to draw roads and zones on

## Graphics overhaul: Australian flora, ground textures 2026-11-29 (0078)
User: "Whats up with the square edges of the water on the beach?" / "make the game have AAA graphics. Australian/tropical
flora overhaul. Make the textures look like they are AAA. ... Take photos of everything and critique it as if you are a
game lead artist, and make changes till its right."
- [x] 0078 Square water edges on the beach: the beach and the shelf met in 5 m steps along the pixels, and the shader
      called the swash "inland" water in 10 m squares. Both now come off one smooth line (heights and sea_dist.png)
- [x] 0078 Australian trees, made for the game (tools/trees/): spotted gum, ghost gum, forest red gum and paperbark, two
      of each; pale smooth trunks, open drooping crowns. Gums through the forest and paddocks, paperbarks on wet ground
      and behind the beach; fewer coconut palms on the beach, fewer jacarandas
- [x] 0078 Every tree and big plant sways in the wind (gusts, fluttering leaves), leaves lit through from behind and lit
      as one soft crown (the rubber fig and a palm were near black), soft leaf edges
- [x] 0079 Ground textures from 2K photo scans: kikuyu lawn, rough paddock, rainforest leaf litter, pale beach sand, damp
      sand, the red volcanic soil of the Cudgen plateau, river and wet mud, seaside rock
- [x] 0082 (most of it; frangipani, hibiscus, bottlebrush, spinifex still to come) More of the coast and gardens: pandanus, coastal she-oak (casuarina), banksia, spinifex on the dunes, Bangalow
      palms, poincianas, frangipani, hibiscus, bottlebrush (Sketchfab candidates found: PlantCatalog's Alexander palm,
      royal poinciana, frangipani, bottlebrush, hibiscus; all CC-BY, need cutting down to game budget)
- [x] 0080 Sugar cane: drawn properly (jointed stalks, narrow arching blades with a midrib, dead trash lower down),
      three crossed planes instead of two, swaying in the wind, soft edges
- [ ] Buildings: the industrial sheds and many houses are flat untextured boxes (the weakest thing in the photos now)
- [x] 0080 The weather drives the wind: trees and cane barely move on a still clear day, sway in the rain, thrash in a
      storm
- [x] 0080 The new trees' textures had no mipmaps (0078): they shimmered in the distance. Fixed (and compressed)
- [x] (0129: from where the real trees stop, out to 1.8-4.5 km by the tree distance) Far trees: impostor cards past ~300 m (draw calls)

## Beach shape and waves 2026-11-24 (0077)
User (bug report at Kings Reef): "Whats wrong with the coastline? its not a smooth beach. Also the waves are so uniform
that they look like wrinkles."
- [x] 0077 The beaches rebuilt from one smooth waterline (the survey's and the aerial photo's, smoothed): an even sand
      beach up from it (wet sand at the water, dry sand to ~40 m, then dune grass into the dunes), no pools of sea
      left lying on the beach, no mud or paddock patches on it, sand bars and lumps offshore put under, the sea bed
      shelving evenly so it doesn't show dark and pale blotches through the water. Rocky headlands kept
- [x] 0077 Waves: a swell that comes in from deep water and shortens as it reaches the beach, with bent crests, sets
      and broken lengths, breaking white in the last ~45 m; a cross swell from the east-south-east out deep; a short
      wind chop; darker and lighter wind patches. The distance-from-land map behind it is 16-bit now (it stepped
      before, which made the swell lines jump into evenly spaced wrinkles)
- [ ] Behind the beach south of Cabarita the survey has big triangles of ground at sea level joined to Cudgera Creek
      (0080: looked at; they sit outside the coast fix's zone and join the creek, and the photo can't tell bush from
      creek water there by colour or texture: needs hand-drawn outlines or a better land/water source);
      they still show as still water (the photos show bush there)

## Game froze after Play 2026-11-24 (0076)
User: "I hit play now and the game freezes at the change log screen where the play button is"
- [x] 0076 Fixed: the zombie and scav models were loading on background threads while the game also loaded the same
      models straight away (your new body, the clothes), which locked up under Vulkan. They load up front now
- [x] 0081 More clothes from MakeHuman's community packs: a button-up work shirt (the hi-vis), a real hoodie, a singlet,
      a polo, a camo tee, work shorts, boardies, cargo pants, mechanic's coveralls, ankle boots, caps, a beanie, a bucket
      hat (new items: cap, beanie, bucket hat, polo, boardies; found in wardrobes, drawers and clothes shops; NPCs wear
      hats now). Was: (Shirts 01-03, Pants 01/03, Shoes 01-03, Hats 01/03): a real
      flanno, hi-vis, hoodies, caps, beanies (CC-BY ones go in the credits)

## Clothes you can see, generated people, random outfits, character screen 2026-11-24 (0075)
User: rigged clothing (equip a flanno and it shows on the player model); random combinations of clothing on
players, zombies and scavs; generated player bodies that can wear different clothes; a character screen. Then: don't
reuse the main player model for anyone else; use the Blender add-on (MakeHuman's MPFB2).
- [x] 0075 Eleven people generated with MakeHuman's own Blender add-on (MPFB2) and its CC0 assets: young, middle-aged
      and old men and women of different builds and backgrounds, each with their own skin, hair, brows and eyes, on
      the Mixamo skeleton (so every animation in the game fits). tools/mh/gen_people.py + post_people.py
- [x] 0075 Real rigged clothes: every garment MakeHuman has (shirts, tees, a check shirt, a denim shirt, a jacket, a
      crop top, five cuts of jeans, denim shorts, leggings, overalls, boots, runners, leather shoes, a hat) fitted to
      each person's own body as its own mesh on the same skeleton. Wearing one shows it, and the skin under it drops
      away (baked per vertex), so nothing pokes through. Underwear when nothing's on
- [x] 0075 Your clothes slots are what you wear (on you, and on you over LAN). Clothing items map to the garments, in
      cuts and colours (white tees dyed: hi-vis yellow, orange, black, navy...), with dirt, and blood on the dead
- [x] 0075 New clothing items: T-shirt, singlet, drill work shirt, hoodie, stubbies, trackies, overalls, work boots,
      runners, leather shoes, thongs, a hat, in wardrobes, drawers, laundries, clothes shops, hardware and sheds
- [x] 0075 Zombies and scavs are these people, in random everyday outfits (the zombies grey, filthy and bloody), with
      their own height and build; nobody else uses your model. Same outfits on every LAN screen. Search a body and
      its clothes are there to take
- [x] 0075 Character screen (comes up the first time, and Pause > Your survivor): pick one of the eleven people (or
      the original survivor), your height and build, with you turning round in your clothes
- [x] 0075 The older Sketchfab zombies get clothes painted on by a shader instead (they're one painted mesh each)
- [x] 0075 Draw calls (your 1650 Ti): each person casts one shadow (their bare body) instead of one per hair, eye and
      garment, and scavs' guns cast none: a dressed person ~10 draw calls, a scav ~17 (was ~39)
- [ ] Clothes: more garments (MakeHuman's community packs: hoodies, hi-vis, workwear, hats, caps, beanies); a
      backpack on your back; a gas mask on the face; hair styles to pick; torn clothes from damage
- [ ] Zombie looks on the MakeHuman people: proper wounds in the skin (0075 has grey-green dead skin, bruising, blood)

## Coast, water, mud, Forge menu, links, animals, guns 2026-11-24 (0074)
User (all in one go): occlusion culling; gentle lapping waves on the beaches with the right sands in the right
places; clear light-blue shallows fading to deep blue; check the beach outlines against real satellite photos;
still water in the creeks and rivers with muddy beds and banks; thick grass and weeds on the riversides; mud under
the cane; house floor plans that make sense (no bedroom through a bathroom); only present-day zombies (drop the
unrealistic and WWII ones), better zombie sounds, a better zombie walk (the old-man walk looks funny); Forge like
GMod's Q menu on X (held open, click to spawn where you aim), a GMod physgun (hold E + mouse to turn what you hold),
O too far away, no J key (straps from the inventory), right-click with a tool in hand opens its build menu; more
free Sketchfab guns; proper links on live axles (arms on fixed pivots that articulate); engines going down into
bays; wild animals to hunt for meat; more street props, placed sensibly, that don't cost frame rate.
- [x] 0074 Occlusion culling: every closed building within ~420 m (houses, sheds, churches, halls, flats) gets a box
      occluder inside its walls, so the renderer skips what's behind the first row of a town. Off within ~26 m (so
      you can see in through doors and windows) and when driving fast past it. Setting: Occlusion culling
- [x] 0074 The sea has its own shader: see-through turquoise over the sand in the shallows, going to deep blue a few
      hundred metres out (from how far out each point is, assets/world/sea_dist.png); swell lines running in to the
      beach that break white in the last 40 m; the whole sheet rises and falls a few cm every ~8 s so the waterline
      laps up and back over the wet sand; foam at the edge. Pools behind the dunes are still, brown water
- [x] 0074 The sands in their places: wet sand (new texture, darker, glossy) where the swash runs and under the
      shallows; dry soft sand up the beach; dune grass coming through the sand 30-75 m back; cane ground left on
      the coast turned to sandy grass. Cane no longer grows on the beach
- [x] 0074 Coastline checked against the NSW aerial photos (Spatial Services, tools/sat_fetch.py at 5 m,
      tools/coast_check.py): it was right to within ~10 m (median) except Bogangar-Cabarita-Hastings Point, where the
      survey had ground standing 150-400 m out into the surf. That ground's now under water (144k points). The
      overlay: docs/ref/sat/coast_check.jpg (red = the game's waterline, yellow = the photo's)
- [ ] Coast: a few short stretches still differ by 100-250 m (south of Cabarita, Fingal); the north extension's
      coast isn't in the fix; adding land where the photo has it and the survey doesn't
- [x] 0074 Rivers and creeks lie still (the ripples barely drift), brown-green over a muddy bed; the beds under the
      water are wet mud, the banks bare river mud for 5 m then mud through rough grass to 15 m (tools/river_fix.py,
      301k points), with thick, tall grass and weeds growing on the banks
- [x] 0074 Mud under the cane: the cane paddocks' ground is wet mud with the trash lying on it, and it drives like
      the test strip's mud (sinks to the pan, tread and tyre height count). Beach sand drives soft above the swash
      (aired-up tyres dig in), wet sand firm, river banks muddy: the terrain gives like SoftGround's kinds, without
      keeping ruts
- [x] 0074 House plans: a bathroom (or toilet) is a dead end: no room is reached through one unless there's no other
      way in at all. Pass-through bathrooms went from 25-50 % of cottages and brick houses to none
- [x] 0074 Zombies: present-day people only (the WWII soldier, the stylised runner, the white walker and the hazmat
      suit are out); the lurcher walks with a dragging zombie walk instead of the elderly shaky one; new voices:
      a real throat model (glottal pulses dropping into vocal fry, wet gurgle, formants, breath): 8 groans, 3
      attack screams, a death rattle and ragged breathing (tools/zombie_voice.py)
- [x] 0074 Forge: Z toggles it (was O); hold X for the spawn menu (GMod's Q menu): up while X is held, gone when you
      let go, click a thing and it spawns where your crosshair is (and again, as many as you like); Tab still opens
      it to stay. Phys gun like GMod's: what you hold turns with you, hold E and move the mouse to turn it, Shift
      while turning snaps to 45 degrees
- [x] 0074 J's gone: straps are used from the inventory (right-click > use). Hand tools: right-click a hammer, shifter,
      spanner or ratchet in the inventory to hold it; with it in hand right-click opens its menu (hammer: build,
      spanners: work on the car you're facing); it swings as a weapon too; H puts it away
- [x] 0074 Four more Sketchfab guns (CC BY): Ruger 10/22 (.22, farm sheds and sports stores), Henry lever action
      (.44), Glock 17 (9 mm, security and bedside drawers), SKS (7.62x39, military); new ammo (.22, 9 mm, .44,
      7.62x39) with loot and reloading
- [ ] More guns: the M1911 and Mossberg 590 downloads were dropped (junk baked into the M1911's mesh, the Mossberg
      came in on the wrong axis): find better ones
- [x] 0074 Live axle links: coil axles get a triangulated 4-link (rear), a 3-link with a panhard, or radius arms with
      a panhard (front), on fixed chassis pivots, swinging as the axle moves (Garage: Links); leaf axles get their
      hangers and swinging shackles
- [x] 0074 Engines go down into an open bay (bonnet off, or no cab): coming over a car whose bay is empty, a loose
      engine stops catching on its body and settles on the mounts at the height an engine sits, ready to bolt in
      (it used to only get in from underneath)
- [x] 0074 Wild animals: fallow deer on the paddocks and at the bush edge, feral pigs in the scrub and the wet,
      rabbits on the grass (Sketchfab, CC BY), 130-320 m round you. They graze and wander, look up at a
      noise, bolt when you come close (crouch and go slow to get nearer) and clear off at a shot; a hit pig may
      charge. Shot, it drops; F with a knife, machete or axe butchers it for raw meat to cook at a fire
- [x] 0074 Roadside: white guide posts with red reflectors both sides of the country roads every ~50 m; a letterbox
      (brick pier or post box) at the front boundary of every house; red- and yellow-lid wheelie bins out on the
      verge in front of about a third. Multimeshes per 128 m tile, no collision, drawn only up close
- [ ] Kangaroos: the only free animated roo on Sketchfab is broken (its body skins wrong); need a decent one
- [ ] Animals over LAN (not shared yet: none spawn while online); death animations; a skin or hide off the carcass

## Beaches reshaped, raised test beds 2026-11-23 (0073)
User: soft ground around the map is a wicked idea, but how is mud decided? The beaches are out of shape: bits of
terrain poke through the surf and the beach edges are out of shape. On the test strips, where the tyres push the sand
aside the grass shows underneath.
- [x] 0073 The open coast (within ~550 m of open sea, so the rivers and flood plain are left alone): sand bars and
      lumps that poked up through the surf put under; the beach runs up from the water at an even 4.5 % for ~40 m,
      taking the low ground behind the waterline down to it and fading out before the dunes; sand over the beach,
      the shallows, the dune faces and anything painted concrete within 100 m (the aerial colours made half the
      beach concrete). tools/dump_terrain.gd + tools/coast_fix.py -> assets/world/coast_fix.bin, laid on at start
- [x] 0073 The test strips are raised beds as deep as each ground goes soft, ramped on and off over 6 m, with sides:
      the ruts can't go below the grass any more
- [ ] Where soft ground goes across the map (the answer given 0073): sand on the beach band and dunes from the coast
      fix; mud where the ground's low, flat and wet: creek and river flats under ~2 m beside the water, cane drains,
      swampy paddocks, the "river mud" ground texture; more of it, and deeper, after rain; firm where it's dried out.
      The terrain would need its own soft layer (the strips are separate meshes on top of the grass)
- [ ] The north extension's coast (the 3 km added on top) isn't in the coast fix yet

## Mud and sand test strips, rooster tails, volumetric soot 2026-11-23 (0072)
User: a test run away from houses (a paddock by Thornbill Drive, Murwillumbah industrial estate): a 100 m strip of
mud beside 100 m strips of the sand types; test an aired-up and an aired-down tyre on each for realism (aired up in
sand digs down till the axle bottoms out; mud cares less about pressure, more about tread pattern and tyre size and
height so the axle stays clear); realistic mud and sand rooster tails; make the soot volumetric.
- [x] 0072 Four 100 m x 5 m strips side by side in the paddock north of Thornbill Drive (signs at the start): MUD,
      SOFT SAND, PACKED SAND, WET SAND. They give: a 10 cm grid the tyres press down and spinning tyres dig, ruts
      that stay, the sides heaping up; grass and trees keep off
- [x] 0072 Sand sinkage from contact pressure (inflation plus carcass) and load: a road tyre at 32 psi sinks ~20 cm
      in soft sand and bellies the diff (stuck: 0.3 m in 10 s); at 14 psi it floats ~6-9 cm and drives off (60 m in
      10 s). A 4x4 on mud terrains bogs at 26 psi and goes at 15 (82 m). Packed sand gives a little, wet sand is firm
- [x] 0072 Mud: sinks to a hard pan whatever the pressure; the tread bites (mud terrains about twice a road tyre's
      grip) and tall tyres keep the axle clear: road tyres crawl through at ~14 km/h, the 4x4 on mud terrains does 43
- [x] 0072 Bellying out: once the ruts are deeper than the axle's clearance (live axle: tyre radius less 13 cm) the
      diff carries the weight: the tyres lose most of their bite and it drags
- [x] 0072 Rooster tails: clods off mud tyres, a finer spray off sand, dirt off loose ground, thrown up and back as
      hard as the tyre's spinning
- [x] 0072 Volumetric diesel soot: puffs of real fog that billow, drift up and thin out (Forward+; the world's
      volumetric fog switches itself on while there's soot about, with no fog of its own if it's off in the settings)
- [ ] Soft ground across the map (beaches, creek flats, wet paddocks after rain), and saving the ruts (0074: beach sand,
      river banks and the cane paddocks now give, without ruts; 0110: with real ruts; still to come: wet paddocks after
      rain, saved ruts)
- [ ] Winching out, recovery tracks, snatch straps (stretchy) for a bogged car

## Hide a part in Body tools 2026-11-23 (0071)
User: a toggle to hide the accessory you're painting in the body tools, so you can grab all the mesh under it, like
the bonnet lift.
- [x] 0071 HIDE <part> under LIFT BONNET (Parts and Respray layers): the faces painted as the part you've picked
      (yours, tub, bonnet or cab) disappear and can't be brushed or clicked, so you paint what's under them; faces you
      paint into it vanish when you let go; SHOW puts them back

## Engine unbolt collision, parts off the car, turbo sizes 2026-11-23 (0070)
User: an unbolted engine dropped through to the ground and the car lifted up over it; side steps painted and saved as
a part of the Ranger couldn't be taken off from the repair menu; three turbos, physically small, medium and large.
- [x] 0070 An unbolted engine never touches its own car while it's in the bay (it sat inside the body's collision box
      and shoved the car up), and the mounts hold it up while it's dragged about in there till it's out
- [x] 0070 Your own parts come off and go back on in the repair window (K): SHIFTER: take off the side steps (they
      land beside the car), SHIFTER: bolt on the side steps (bring them over). Per car
- [x] 0070 Turbo manifolds come with a small, medium or large turbo (low or high mount, 3, 4 and 6 cylinders):
      small ~22% from 1500 rpm, medium ~36% from 2100, large ~60% from 3000; the snail's size to match

## Laptop 2026-11-23 (0069)
User: can't find a laptop in the palette; the laptop menu won't open from the repair screen.
- [x] 0069 LAPTOP in the under-the-bonnet window opened its tune panel and wiped it straight away: it stays open now
- [x] 0069 Laptop in the Forge's Tools tab (with straps and spanners), its own model, and in parts stores and offices

## Straps, respray, your own parts, lamps, turbos, engines out 2026-11-23 (0068)
User: forklift first and reverse super low; the camera flies in from far away getting in a car; make the game run
better; an accessories paint (name your own kind of part: side steps, bumpers, tub racks, spotlights; paint it, save
it, it spawns in the world, its own palette section; same for cabs and tubs cut by hand); paint the cars (pick the
paintable faces with the mesh painter); a bulb / light placer body tool (generic round or rectangle headlights, or a
bulb to light a housing the model has); engines not merged into firewalls; low and high mount manifolds. Then: a
model for every tool you find; too big to pocket = lift it and put it on a vehicle, loose or strapped; straps by two
clicks (load, then tie-off point), they tow too; orange 250 kg and navy 2 t straps in hardwares and sheds; once
engines are centred, a strap pulls an unbolted engine out of the bay.
- [x] 0068 Forklift box: crawl (7:1) and drive (2:1) with a 7:1 reverse: about 1 km/h at idle in crawl (manual,
      Q / E)
- [x] 0068 Getting in a car the chase camera starts where your own camera was (it flew in from wherever it was left)
- [x] 0068 Frame rate: low and medium shadows use two cascades (every shadow caster was drawn four times); small
      things in buildings get a draw distance (45 m under 80 cm, 110 m under 3 m) and the smallest stop casting
      shadows; only your own headlights throw shadows; the bonnet hinge lookup hashed every body's paint every frame
- [x] 0068 Body tools Paint has three layers: Parts (cab, tub, bonnet and parts of your own: type a name, Add part,
      paint it; tick Take it off to leave it off the car), Respray (the faces that take the car's colour) and Lights
- [x] 0068 Your parts, and every model's cut cab and tub, are in the Forge's palette under My parts (a section per
      name; refreshed when you open it); your parts turn up now and then beside the projects in sheds and yards; a
      cut cab or tub sits on its mounts and bolts onto a chassis
- [x] 0068 Respray: Garage > Paint colour (Factory paint puts it back); the old paint's light, shade and grime stay,
      the colour changes; the engine bay and an unbolted tub follow it
- [x] 0068 Lamps: round or rectangle headlights stuck on, or bulbs sunk into the model's own housings, head or tail;
      mirror to the other side; they glow with L, tail bulbs flare on the brakes, the beams come from the outermost
      headlights
- [x] 0068 Engines sit centred in the bay between the radiator and the firewall (each body's firewall found from its
      skin: where the windscreen climbs away), tight to the firewall's clearance if too long to centre; the
      tailshaft starts behind it
- [x] 0068 Turbo manifolds for 3, 4 and 6 cylinder heads: low mount (beside the block at the collector, about a third
      more torque from ~2000 rpm) and high mount (up over the manifold, a bit more, from ~2300); in the Forge's
      engine parts and the parts loot
- [x] 0068 Ratchet straps: orange 250 kg and navy 2 t (hardwares, sheds, workbenches, parts stores). J (or Use it in
      the inventory): click the load where it starts, click where it ties off. A load tied to a vehicle is ratcheted
      tight; between two vehicles it's a tow strap (the towed car rolls free, no handbrake); twice its rating and it
      snaps; F on the strapped thing takes it off and gives it back
- [x] 0068 Unbolt the engine (F on the car, bonnet off or body off, a shifter): it sits loose in the bay; a strap or
      the gantry's chain pulls it out (it doesn't catch on the car it came out of till it's clear); lower one back
      into the bay and Bolt the engine in
- [x] 0068 Models on the ground at real size for the tools (Poly Haven ones resized) and made-in-code models for the
      rest (straps, knife, tyre iron, bat, battery, wire, rope, lighter, flint, key, bottle, scrap, brick...); new
      tools to find: socket ratchet, ring spanner, pliers, multigrips, screwdriver, hacksaw, bolt cutters, tape
      measure, gas torch, hand drill
- [x] 0068 Engine blocks are too big to pocket: on the ground they weigh what they weigh, so chain or strap them
- [ ] Gearbox as its own part (unbolt it from the bellhousing with the cab off, chain it out)
- [ ] Straps and loose engines aren't saved with the world yet; a strap is a straight line (doesn't wrap round)
- [ ] Forklift jib (a hook on the forks for engines)
- [ ] Occlusion culling for buildings (interiors still draw from outside)

## Loose tub shoved up on the Ranger 2026-11-23 (0067)
User: unbolted the tub on the new Ranger dual cab (lowered on its suspension) and it rose up by itself, as if
something was pushing it.
- [x] 0067 Cut pieces (tub, bonnet, cab) measured their size from the whole model, so a loose tub's collision box was
      as big as the whole car and the cab shoved it up. Each piece is now sized from its own faces
- [x] 0067 The car's roof collision stops at the back of the cab once the tub's off (it hung out over the rails)
- [x] 0067 Parked cars chattered: the dampers took every change in tyre squat as a jolt, and on the heavy new utes
      the load flipped between the axles every physics step, so anything loose on the chassis walked off. Damping
      now reads the hub's travel alone (the older cars drive the same; the new utes stopped shaking)
- [x] 0067 The new utes weighed about 4 t (catalog weights were real kg, the game's are scaled): now 1.6-1.8 t real,
      so they pull like the rest (0-60 in about 7.5 s, the Hilux couldn't make 60 before)
- [ ] The new utes hop a lot harder than the old cars over a 12 cm kerb (vertical kick about 1.3 m/s vs 0.4)

## Mud, sand and beaches 2026-11-23
User: MudRunner-style mud for 4x4 rigs at some stage. Then: sand and mud tyre physics; the beaches need some love: the
ground textures leading up to the beach are patchy and pocky. Asked whether the sea sheet under all the terrain
costs frame rate (it barely does: it's one draw call in the see-through pass, so wherever the ground is in front of it
the depth test throws it away before it's shaded; the screen copy the water reads costs a little, and the rivers need
that anyway).
- [ ] Beaches: a clean dune > dry sand > wet sand > surf blend down to the water instead of the patchy texture mix;
      dune grass, driftwood, a foam line on the sand
- [ ] Sand tyre physics: soft sand bogs a road tyre at road pressure; air down (the garage's tyre pressure) and keep
      the revs up; wet sand by the water is firm
- [ ] Trim the sea sheet to the coast so it isn't drawn under the whole map (small win)
- [ ] Deformable mud: wheels sink and dig ruts that stay, drag and wheelspin by depth, mud on the tyres and body;
      tyre tread (MT vs road) and pressure matter; diff locks and low range earn their keep; winching out

## Real chassis, suspension, engines under bonnets, physical lifting 2026-11-22 (0065+)
User: physically take vehicles apart: cabs, tubs, engines, gearboxes; lift a cab off with a block and tackle hung
somewhere decent, or straps on hydraulic gear (loader, tractor, forklift); suspension parts are cartoonish and too
big (the diff from the old artifact); a real ladder chassis (kicks up over the axles, widens); motors poke through
bonnets (maybe too big for them); engine bay sheet metal in the body's colour; a forklift with a mast and forks on
dialled-in controls to pluck a cab off an unbolted chassis (no teleport button); can a loader be rigged. Then: the
new Ranger and B2500 paint looks unlit; their wheels can't be changed; hubs left floating / coming away with the
body; do the forklift, block and tackle, unbolting and bolting tub/cab/chassis; finish 0.2.65.
- [x] 0065 Ladder chassis: rails kick up over each axle (clear of the housing at full bump), stay up behind the back
      axle, pinch in ahead of the cab; crossmembers at the front, engine, gearbox, ahead of the rear axle and the
      back; one mesh. Springs, leaf hangers, shocks and wishbone mounts bolt to it where it is
- [x] 0065 The live axle is the textured housing from the old game (diff centre, tubes, backing plates, perches),
      pinion to the gearbox; leaf packs 5 leaves on one line; coils 13-15 cm, slim sway bars, dull paint
- [x] 0065 Engines drop until they clear the bonnet (each body's skin measured, tools/bonnet_tops.py ->
      body_info.json). The Meshy bodies needed 30-49 cm: their bonnets sit low over the wheels
- [x] 0065 Engine bay walls in the body's own paint (sampled off its texture)
- [x] 0065 New utes: normals were lost on import (the flat, unlit look); wheels now swap from the garage's Wheels;
      hubs, brake discs and leftover tyre wall cut out of the bodies
- [x] 0066 Forklift (Mathieu Godard's ForkLift GameReady, CC BY): drives on the front wheels, steers the back ones
      (the lock comes off above walking pace so it doesn't tip), solid tyres, about 20 km/h. Mast tilts, inner channel
      and carriage run up 1.75 m, forks side-shift. Up/down arrows lift (needs the engine on), left/right tilt,
      comma/full stop side-shift, Alt for a quarter speed; taps move it millimetres, holding speeds it up. The tines
      and backrest really collide: slide them in between the rails and the body and lift. In the Forge's Vehicles,
      and sometimes in warehouses and workshops (never in a driveway)
- [x] 0066 Unbolt / bolt the body and the tub with a shifter (F menu on the car, 2.5 s a mount, 0.5 in creative): the
      body stays sat on four mount pads with a 12 cm gap over the rails for forks or strops; no teleporting. Sit it
      back square on the rails and Bolt on (from the car or the body). Another chassis's body bolted on makes that car
- [x] 0066 Gantry and chain hoist (Forge > Tools): straddle the car, push the load under the beam, F > Hook the chain
      on; on foot near it up/down arrows work the chain (10 cm/s), left/right run the trolley, Alt slow. The chain
      only pulls, the load hangs from over its middle so it comes up level; 2 t limit. Lifts bodies, tubs, engines,
      any loose prop
- [ ] Block and tackle from shed trusses and big branches (the gantry's chain, other anchors)
- [ ] Straps on the loader / tractor; a forklift jib for engines
- [ ] Engines and gearboxes as loose physical lumps: unbolt them (bonnet off, or body off), then lift them out with the
      gantry, a forklift or a block and tackle and drop them in another car. Today the engine is part of the car and
      only the engine stand's "Pull the engine out" moves it (a click); the gearbox isn't a part on its own yet
- [ ] Forks and the hoist in multiplayer: other players don't see the mast move or the chain yet
- [ ] Hoist strops clip through the bodywork (they run from the hook to four points on top of the load); a spreader
      bar, or strops to the body mounts
- [ ] Forklift parts each carry their own copy of the textures (0066 patch about 12 MB): share one set
- [ ] A loader rigged from a Sketchfab model (arms and bucket as separate parts, like the forklift's mast)

## Modern utes in, body tools free cam 2026-11-22 (0064)
User: put the modern utes into the game; every imported vehicle gets its wheels cut off and put in the game for
every car; the body panels menu needs a very slow free cam to fly in and out of each vehicle's mesh.
- [x] 0064 New bodies: Toyota Hilux dual cab (2001), Mazda B-Series dual cab (2004), Ford Ranger dual cab (2003),
      Holden VZ Commodore ute (2004). 37-47k triangles, 14-15 draw calls each, clear glass and their interiors;
      they turn up in driveways like the rest and are in the garage's Body list and the Forge
- [x] 0064 Their wheels cut off as wheel models (Hilux alloys, B-Series alloys, Ranger alloys, VZ steelies), from the
      full-detail downloads so the tyres stay whole; fit any car, spawn in the Forge. Import fixes: a mesh holding
      two tyres is split; a tyre with no sidewall gets one made, and the body's leftover ring round the wheel is cut
- [x] 0064 Body tools FREE CAM (F): WASD, Q/E down/up, right-drag looks, wheel sets speed (starts at 0.35 m/s),
      Shift x4; the near clip is 1 cm so you can fly inside the mesh
- [ ] Mazdas and the 1988 Hilux from TODOwnload (sedans, wagons, MX-5s, RX-7s) when wanted

## Lift bonnet, TODOwnload utes 2026-11-22 (0063)
User: a LIFT BONNET button in body tools so the Meshy junk under the bonnet skin can be painted (the paint tool
works fantastic); get rid of some triangles; vehicles MUST have clear windows and either no interior or an accurate
one, nothing in between; put his links (VZ ute, Mazda B-Series dual cab, Res1n's Mazdas, Hiluxes, Ranger Mk1, truck
wheels, LIAZ fire truck, a low-poly pickup) in a TODOwnload asset folder.
- [x] 0063 LIFT BONNET: the faces painted bonnet swing 60 degrees up on the hinge; paint what's under them (Bonnet
      to lift with it, Cab to stay) and they move when you let go of the mouse
- [x] 0063 assets/TODOwnload: 31 models cut from 0.5-3.5 million triangles to ~45-55k, stood upright in metres,
      glass see-through, textures capped at 1024; every one looked at (README.md has the table and verdicts).
      Fails the window rule: the LIAZ (a photo scan) and the low-poly pickup (black windows)
- [x] 0064 Bring TODOwnload utes into the game: Hilux Mk6 dual cab, Mazda B-Series dual cab, Ranger Mk1 dual cab,
      VZ ute

## Body tools clicks, textures, wheels on the axle 2026-11-22 (0062)
User: can't left click in the F9 window; in body tools left click does nothing and the tub paint is stuck on; turn
the model textures back on for the cars; make sure wheels are fixed to their axle so they stay flat to the diff
flange. He's looking for 2000s and 2010s dual cab utes.
- [x] 0062 Body tools took every click before the rest of the screen (0061): no side-panel button worked (stuck on
      Tub) and the F9 form couldn't be clicked. Back to clicks after the screen's own buttons
- [x] 0062 Painting shows over the textured model (see-through tint) instead of plain grey; an Erase button
- [x] 0062 Wheels: the hub no longer drops off the axle end by half the tyre squash; live-axle wheels stay square
      to the housing (checked with one wheel up a block, tools/_flexshot.tscn)
- [x] 0063 2000s/2010s dual cab utes: user found Hilux, Ranger, B-Series, VZ links; staged in assets/TODOwnload

## Bonnet painter, wheels, zombies, stutter, F9 reports 2026-11-22 (0061)
User: the bonnet painter doesn't paint when you click and drag (the points method worked well; keep it); find more
zombie models; most of the wheels are backwards; make sure the Sketchfab tyre links are in; still stuttering badly
(4 fps at 123 km/h down Mount Ruin's main street); go through the TODO and do some.
- [x] 0061 Painter: the brush never painted (its lookup grid was filled through a copy and stayed empty). Fixed, and
      the face under the cursor always takes the paint, big low-poly faces included; "Fill panel" paints a whole
      panel in one click up to its shut line (stops at bends sharper than the slider). Bonnet line / tub line
      point tools are still there. The mouse is read ahead of the rest of the screen now
- [x] 0061 Wheels: lugged tractor tyres (tractor lugs, R6 front and rear) ran their chevrons backwards on one side:
      each side now wears its own hand, lugs pointing forward from above. Every wheel checked from both faces
      (tools/_wheelface.tscn, tools/_treadshot.tscn); the F100 steelies were drawing black (no material) and are fixed
- [x] 0061 The user's Sketchfab wheel links (wire, Nissan alloys, mud terrains, the JDM pack) went in with 0060
- [x] 0061 Zombies: nine bodies now (was one): the five Sketchfab ones are back (their stray collision has been
      stripped since 0021) plus three new (Zombie Walk Test, a Fuse female, a WWI-style screamer); loaded on a
      worker thread at the start so the first of each doesn't hitch
- [x] 0061 Stutter: over ~58 km/h no new building interiors are built (each was 40-90 ms, one a frame was the 4 fps):
      the far-off outsides show right up close and lots get a plain box to hit; under ~30 km/h the full builds
      come back, spaced out by what each one cost. Plants build one cell a frame when fast. At a low frame rate
      the physics no longer runs up to 8 steps a frame (the spiral down to 4 fps)
- [x] 0061 Garage: "set_current_tab out of bounds" error when an axle tab changed with matched settings
- [x] 0061 Cane: no more sun glint off whole paddocks; it stands 6.5 m back from the seal instead of right on it
- [x] 0061 Diesel smoke: a turned-up pump (or rich tune) blows black smoke out the back on the throttle, a haze at idle

## Wheel packs and the F100 (0060)
User: download these wheels (some packs have several in one file) as wheels to fit and spawnable models; add the
1976 F100 (orange) with its wheels cut off.
- [x] 0060 Wheels: wire spokes, Nissan factory alloys, mud terrains, and the JDM pack split into four (each tyre
      lined up on its rim); all in the garage's wheel list and in the Forge (Car parts > "Wheel: ...")
- [x] 0060 Ford F100: the 1976 "New Orange" one is Editorial-only on Sketchfab and the API won't download it, so the
      low-poly 1970s F100 (CC BY) went in instead: wheels cut off into "F100 steelies", factory V8, RHD
      (tools/import_vehicle.py works for other downloaded bodies too)
- [ ] A better F100: if the user downloads the orange 1976 one himself (Editorial licence: personal use), drop it in
      Drive and run tools/import_vehicle.py on it

## Driving aids, garage, body painter, Sketchfab, F9 reports 2026-11-22 (0059)
User: W should feather so the rear doesn't break traction unless Shift's held; a BeamNG-style drift assist; tub and
tray height; axle ride height and ticks to match axles; wheels square to the axle when it flexes; a mesh painter in
place of the point-to-point bonnet line; can't drag heads onto the engine; Forge tab for engines and parts with
categories; find more wheels; forklift and tractor with separate wheels (with the Sketchfab key).
- [x] 0059 W feathers the throttle short of wheelspin (and feels for more as speed comes up); Shift+W floors it.
      Pause menu > Controls has the switch
- [x] 0059 Drift assist: once the car's sliding the front wheels follow the way the front's travelling and your
      steering adds on top (pause menu > Controls, on by default)
- [x] 0059 Engine view: drops onto the engine work (the view handed drags to its own viewport)
- [x] 0059 Garage: tub height slider (factory or swapped tub); ride height (lift) per axle; "same on every axle"
      ticks for wheels, track, ride height, springs and dampers; wheels on each axle can differ
- [x] 0059 Live axle wheels stay square to the housing as it articulates
- [x] 0059 Body tools: a mesh painter (brush the model's own faces as tub, bonnet or cab; paint through both
      skins; start from the old lines). Saved with the cut; a painted bonnet's hinge and bay come from the paint
- [x] 0059 Forge palette: "Engines & parts" tab, categories that open and close, pictures of each part
- [x] 0059 Wheels from Sketchfab: 20-spoke mags, wide 13 inch steelies, turbine alloys, five-spoke alloys,
      tractor lugs (tools/import_wheel.py; credits in assets/credits.json)
- [x] 0059 Tractor: Lamborghini R6 (Sketchfab, CC BY) with its own front and rear wheels, 4WD farm diesel
      (tools/import_tractor.py)
- [x] 0066 Forklift: the free ones on Sketchfab have the wheels baked into the body; split them out (connected parts)
      or find one with separate wheels; rear steer and a working mast
- [x] 0059 Zombies can't grab you through a wall or up through a floor (they need a clear line and the same level)
- [x] 0059 Lots standing inside each other (the shed with a house in it): 26 dropped (tools/fix_overlaps.py)
- [x] 0059 Servo shops were turned 90 degrees into their canopies (the bowsers at the door): 17 fixed, and the
      script (tools/make_servos.py)
- [x] 0059 Roller-door workshops and warehouses on a slope get their floor at the street like shops (the garage
      door hung a storey up); a doorstep up to 0.5 m walks up without a jump

## Brakes, tyres, diffs, F9 reports 2026-11-22 (0058)
User: brakes lock every tyre the instant you press S; a RWD car with an LSD or locked diff should power-skid and wiggle
until wheel speed matches road speed; an open diff spins one wheel and the car goes where it's steered.
- [x] 0058 Brakes: S is a driver's foot (squeezes on, eases off the moment a wheel locks: firm stops near the limit
      on any ground, 80-0 in ~37 m); Shift+S stomps and locks. Proportioning by load so the rears don't lock first
- [x] 0058 Tyres: combined slip (one grip budget for spin and slide; a spinning or locked tyre has little left
      sideways); bitumen slides at 76% of its peak grip (was 85%)
- [x] 0058 Live axles: pinion torque loads one rear tyre and lifts the other, so an open diff spins the light side
      and goes straight; LSD / locked spin both and the tail steps out (tools/_tyretest.tscn)
- [x] 0058 Inventory search: a box in the middle; matches light up in the grids and list underneath, drag one out
      or shift + click to send it across
- [x] 0058 Fences: lanes and car parks come out of the yards first (no fences across back lanes or through Auto One's
      car park), fences stop 35 m behind a house, keep clear of verandahs; on a step between yards the fence is a
      retaining wall with the fence on top (the high yard's plants looked like they floated along it)
- [x] 0058 Pasture grass: a photo-scanned Poly Haven grass (sparse_grass, greened) instead of the cartoon blades
- [x] 0058 Standing on a parked truck's tray can't fling it any more (the AA-160 flipped); ENGINE VIEW is the first
      button under the bonnet
- [ ] Kingscliff (F9 "Kingscliff mainland ????"): in a fresh test the town loads; ask the user what's wrong there
      (the grass headland at the creek mouth? buildings not loaded after a long Forge flight?)
- [x] 0066 Forklift and tractor models with separate wheels: the user grabs them (Sketchfab needs a login) and drops
      them in the Drive folder; then add them as vehicles (forklift mast and forks to work)

## Houses, fences, building types, F9 reports 2026-11-22 (0056)
User: "why buildings have such massive footprints in the game, so large they sit on the road"; "fences really need to
share corners, with houses that use the same side fence"; "huge concrete footings"; "random business establishments
where a house sits irl"; "Murwillumbah high school ... just a massive shed. It's multiple buildings from varying decades
strung across a hill".
- [x] 0056 House footprints: the satellite outline is the roof edge now (walls inside it, less eaves; the verandah out
      of it, not added to it); real sizes by kind; the house at the street end; the back of long outlines becomes a
      shed / carport (1,065); checked with verandah + stairs against the painted roads (1,244 pushed back, 134 left
      out). Houses average 128 m2 of walls, down from 211 (tools/fix_footprints.py)
- [x] 0056 Back yard fences by the block: property parcels per block, one fence per shared boundary, shared corner
      posts, along side streets and open ground, never across the front (tools/make_streets.py, Streets)
- [x] 0056 Sloping blocks: brick piers and battens under the downhill side instead of a giant concrete plinth
- [x] 0056 Building types checked: businesses with no storefront, commercial footprint, name or business land under
      them, in among houses, are houses again (119)
- [x] 0056 Schools are campuses: every building in the grounds (36 schools, 251 buildings) from an era (1920s timber
      high-set, 1960s brick two-storey, 1970s besser block, modern), the name over the biggest (tools/fix_types.py).
      Where OSM traced a whole campus as one shape (Murwillumbah High was a 205 x 142 m shed), it's cut back into its
      own wings along the traced walls, long wings broken into separate buildings with walkway gaps
- [x] 0056 Missing roads filled from Overture: 164 km (Tweed Heads South, Banora Point, Chinderah...) (tools/fill_roads.py)
- [x] 0056 Falling through the ground after DRIVE IT (you were put into the old car as it was deleted)
- [x] 0056 Distant mountains gone through the scope / binoculars (the scope camera stopped at 6 km)
- [x] 0056 Driving frame drops: parked cars only wake for what will reach them; plant masks read straight from the
      index; street detail draws nearer (kerbs 260 m, furniture 160-380 m, fences 120 m)
- [x] 0056 Bonnet line not taking all the mesh inside it (workhorse); right-click menu stuck over the garage / tools
- [x] 0056 A tub off one model bolts onto another (the workhorse tub on the AA-160); the AA-160 scaled to size (6.5 m)
- [x] 0056 Tray height slider
- [x] 0057 Engine view (user's idea, 2026-11-22): the engine floats and turns; hover a part to light it up, click for
      its name and what it does, double-click for your engine parts on the right (what fits first); empty spots are
      see-through ghosts; drag a part onto the engine to fit it (onto a taken spot swaps them), drag a selected part
      onto the list to take it off. From under the bonnet (ENGINE VIEW button) and the engine stand
- [x] 0057 Engine parts have inventory pictures (drawn from the same code, on the fly) and look like themselves on the ground
- [ ] North strip (old frame) road gaps: check Tweed Heads CBD against Overture once the frames agree
- [ ] Shops in the main streets with no proof they're shops (399) stay shops for now: check against photos

## F9 reports 2026-11-21 (fixed in 0055)
- [x] 0055 Footpath / car park paint streaky (texture was stretched one way)
- [x] 0055 Paint and shopping-street footpaths climbing banks; footpath rising into a big ramp / wall behind the shops
      (the paved footpath now keeps the kerb's level; nothing painted up steep banks)
- [x] 0055 Wide paving in front of houses ("house on the road"): the 8 m paving only runs in front of shops now
- [x] 0055 Stairs into the water / into the road / long stairs on the ambulance depot: long flights are switchbacks now
- [x] 0055 Bridge turning both lanes 90 degrees at its ends (7 bridge ends had a hook baked in)
- [x] 0055 FPS drop near the main street (38 NPCs 16 ms, 10 parked cars 8 ms): far idle NPCs think every third frame,
      still cars nobody's near are parked out of the physics
- [x] 0056 Tall buildings on steep blocks: piers and battens instead of the high concrete base wall
- [x] 0061 Diesel smoke from a turned-up pump
- [ ] Turbos next (low-comp heads pay off then)

## Streets by the block (asked 2026-11-21: "gutters, road islands, road markings, parking lot logic, footpath infrastructure")
User: bracket each block with hard-edge gutters instead of reading the street off the photos; estates flush-ish.
- [x] 0054 Every block the sealed roads close off is found (the map with the road surface cut out; big leftovers in
      200 m cells) and given a profile from what's in it: MAIN (shops / retail), TOWN (older houses), EST (estate
      homes), IND, ISL (medians, traffic islands), RBT (roundabout centres), or rural (no kerb). Whole map: 5,027 town,
      354 estate, 126 shopping, 120 industrial blocks, 370 islands, 157 roundabouts (tools/make_streets.py)
- [x] 0054 Kerb and gutter as real geometry you can hit: barrier kerb in town and shopping streets, roll-top in the
      estates, mountable concrete on small roundabouts; kerb returns rounded at the corners (3-9 m by profile) with the
      corner sealed; turning bulbs at town dead ends; no kerb on bridges, gravel roads or where there's no building
      within 60 m (scripts/world/streets.gd)
- [x] 0054 Shopping streets: footpath paved at kerb height out to the shop fronts (up to 8 m), street lights every 26 m,
      bins and benches
- [x] 0054 Town and estate streets: grass nature strip and a concrete path (1.2-1.5 m); 14,074 driveway laybacks with a
      concrete crossover to the house; laybacks where every OSM driveway / service road / car park aisle meets the kerb
      (2,198); power poles along one side (OSM's where it has them), some with a street light
- [x] 0054 Crossings: kerb ramps both sides (1,811), zebras in shopping streets (200), stop-line pairs at the lights
      (170); traffic light poles on the junction corners (358); stop lines and signs (34), give-way lines and signs (122)
- [x] 0054 Bus stops: sign at the kerb, shelter behind it where there's room (362)
- [x] 0054 Car parks: every OSM car park sealed and laid out in 2.5 x 5.4 m bays with 6.4 m aisles, or painted from
      OSM's own bays (314 car parks, 10,617 bays); nothing grows on paths, kerbs, drives or car parks
- [x] 0054 The photo ground key is off (its kerbs up the middle of streets and the roundabout garden went with it);
      GROUND_KEY=1 brings it back
- [ ] Town footpaths at kerb height (only shopping-street paths are raised; town paths are painted on the ground)
- [ ] Car parks: kerbs round the edges and islands, wheel stops, disabled bays, trolley bays, entry/exit arrows
- [ ] Lane arrows, turn bays and painted medians; bus zone and no-standing markings; school zones
- [ ] Pedestrian fencing at the big intersections; guard rails on the highway; street name signs
- [ ] Check in game: kerbs on steep streets (Murwillumbah hills), roundabout shapes, laybacks lining up with drives
- [ ] Old-centre streets with angle parking down the middle or both sides (Murwillumbah main street)

## Modular engine kit, made in code (asked 2026-11-21: "my 3D engine models are absolute shite")
User: put the old engine models away. Every part is generated in code from one shared spacing so ports, decks and
bolt patterns always line up and everything interchanges. Decided so far: the FUEL SYSTEM decides diesel vs petrol
(heads only set compression: low / med / high, no exact ratios); engines are built both in the car (bolt-ons, click
install/remove for now) and on an engine stand at base (full rebuild, then drop it in).
- [x] 0055 Blocks: i3, i4, i6, V6, V8, small and big (all banks share one deck / bolt pattern) (scripts/vehicle/engine_kit.gd)
- [x] 0055 Heads: 3, 4, 6 cylinder, each as flathead, pushrod, SOHC, DOHC, low/med/high compression; any head on any block bank of the same count.
      V6 = two 3-cyl heads, V8 = two 4-cyl heads, mirrored (intake ports to the valley, exhaust out)
- [x] 0055 Exhaust manifolds: 3, 4, 6 cylinder (V6 uses a 3 per bank, V8 a 4 per bank, same parts as the inlines)
- [x] 0055 Intake manifolds: inline 3, inline 4, inline 6, V6 valley, V8 valley
- [x] 0055 Carby (no ECU, needs a distributor + coil) or EFI throttle body (needs ECU), bolts on any intake
- [x] 0055 Diesel: mechanical injection pump (no ECU, turn it up with a spanner) or electronic pump (needs ECU, tuneable); needs a high-compression head
- [x] 0055 ECU: silver box up top in the engine bay; must match fuel type and cylinder count; laptop tune (fuel, timing, rev limit)
- [x] 0055 Front of the engine: one belt crank > water pump > alternator; no alternator = battery drains, injected engines die
- [x] 0055 Head type shows (finned flathead, rocker cover, single-cam, wide twin-cam) and sets the rev range / power band; sound by layout
- [x] 0055 Engine stand (base building): pull an engine out (bonnet off first), strip and build it part by part, drop it
      into another car (click to move for now; the block and tackle replaces that when it's built)
Decisions (2026-11-21 Q&A):
- Build both this batch and the cab/tub tools in one go
- Blocks: i3, i4, i6, V6, V8, each in a SMALL and a BIG size; big = taller deck and wider sump, same bolt pattern, so
  heads still swap within a cylinder count. Universal engine mounts (any engine fits any car), and every engine bolts
  to every gearbox (no bellhousing rules)
- Head power: clear but fair. Flathead ~70% of DOHC power with the most low-down torque, pushrod torquey, SOHC middle,
  DOHC top end; rev limits about 4.5k / 5.5k / 6.5k / 7.5k
- Petrol on a high-compression head: more power, but it pings under load and wears the engine unless an ECU tune backs
  it off (carbies can't)
- Sound: tweak the existing engine sound by head type, cylinder count and V vs inline (V8 burble, i6 smooth, diesel
  clatter)
- Parts come from wrecks (strip them), sheds and wreckers' shelves, traders, and raider rigs
- NO condition on engine parts
- ECU tuning: a few sliders (fuel, timing, rev limit; boost later), too aggressive pings or smokes; needs a laptop
  item to plug in
- Diesel pumps: mechanical is tough (runs with no ECU or battery once going, turn it up with a spanner = smoke);
  electronic makes more power with a tune but needs the right ECU
- Carby engines need a distributor + coil; EFI's ECU does the spark
- Battery to start (flat or missing = no start; push start a manual); no alternator = battery drains, lights dim,
  ECU cars die
- Stock engines: era-correct from the kit (old US pickups pushrod V8 + carby, Falcons i6, Japanese 4x4s diesel...)
- Wrecks: engines are either missing a few parts (carby, ECU, alternator, battery) or complete but dead
- Turbos later (turbo manifolds, dump, intercooler pipe); low-comp heads pay off then

## Cab / tub cutting, bonnet tool, custom trays (asked 2026-11-21)
User's models (Drive, link-shared): all models folder 12PKYCZ4V7Hwj_KWWWw5breIX_AeXGvFe (Bare Bones Muscle, Rustbelt /
Rustbound relics, Rusty Blue Wagon, bikes); ute folder 1icHx0xIwXpd2HGmXcPZ18tq6WidFUxxx = vehicles that can be cut at
the C/B pillar to remove the styleside tub, or already have a clear cab / chassis line (Rustbound Cab, Rustbound
Chevy Relic, two Rustbound Relics, Rusty Pickup Bo, Rusty Red Pickup, Rusty White Pickup, Rusty Yellow Workhorse).
- [x] 0055 Pause-menu Body tools to do each model in game, set and forget: TUB line (plane or clicked seam) and BONNET shut line per model.
      Lines save to a file on his PC; he drops it in the Drive folder and it ships in the next patch for everyone
- [x] 0055 Cut tubs come off as their own part (unbolt, bolt back on, scrap); bonnet hinges open and comes off as a panel; engine bay
      under it is clipped to the bonnet's outline (user's idea)
- [ ] Cut faces aren't capped yet (the cab's back wall and the tub's front wall are open where Meshy fused them)
- [ ] No model has its lines yet: set them in Body tools, drop user://body_cuts.json in the Drive folder to ship them
- [x] 0055 Custom trays generated in code to fit the chassis: alloy / steel, headboard + ladder rack, drop sides that hinge,
      under-tray / double tapered / marine-carpet gullwing boxes, spare carrier, water tank, jerry holders, canopy with
      lift-up doors, round / LED / sequential / recessed tail lights (garage, or 12 scrap from the K menu)
- [ ] Dual cab ute: none in the game yet; user to make one in Meshy (cab-chassis photo) plus a tub on its own
Decisions (2026-11-21 Q&A):
- Tub cut: a see-through plane you slide and tilt (preview in two colours), or click points along the seam for odd ones
- Bonnet: click points round the shut line on the body; it cuts, thickens and hinges. Rear hinge to open it at the front
  for repairs; for an engine swap the bonnet unbolts and comes off as its own physics piece, then bolts back on
- Trays: steel (painted, timber or steel deck) and alloy (bare, checker-plate); fit the chassis behind the cab by
  default with length / width sliders. Custom Aussie tray builds: headboard + ladder rack, under-tray toolboxes,
  double tapered toolbox, marine-carpet lined with one gullwing box, spare wheel carrier, water tank and jerry
  holders, tray sides that hinge
- Canopies generated in code NOW (box canopy, lift-up doors, fits any tray)
- Tail lights: plain round, square LED bars, sequential indicators, recessed in the tray
- Cut-off tubs are real parts: keep, swap onto another ute, sell to traders, or scrap for metal

## Bikes (asked 2026-11-21: rideable, later)
- [ ] Rideable bikes from the user's models: Rustbound Scooter, Rusty Kawasaki Mini Bike, Rusty Mini Chopper
      (balance and lean; after the engines and the cab / tub work)

## Vehicles: the mechanic's dream (asked 2026-11-21, after the streets)
User: "a physics based block and tackle system allowing you to pull engines, gearboxes, cabs, tray or tubs and loads
to and from vehicles"; e.g. a BT-50 single cab on an 80 Series chassis keeping the 3.0 CRD, the 80's gearbox, transfer
and diffs, with a single cab tub and canopy.
- [ ] Modules: chassis, body (cab + front clip), tub / tray / canopy, engine, gearbox, transfer, diffs/axles,
      suspension. Bolted on they're one body (mass and centre of gravity recomputed); unbolted each is its own
- [ ] Block and tackle: anchor points on gantries, shed trusses, strong branches; hook lift points; chain it up and down;
      load limits; it swings (0066: the gantry and chain hoist do this; trusses and branches still to come)
- [ ] Pull a chassis out from under a hoisted cab with a tow rope / snatch strap from any vehicle; forklift and tractor
- [ ] Wireframe ghost of the body while lowering, red where the engine or gearbox would foul it
- [ ] Compatibility: bellhousing patterns and adapter plates, wheelbase vs tub length (cut / stretch the chassis at the
      welder), body mounts that don't line up need fabricated mounts, common-rail diesels need their loom and ECU
- [x] 0055 Under the bonnet: click to remove / install every engine part (K menu)
- [ ] Physical engine lifts first on cars that come without a bonnet (the Monaro project)
- [ ] Bonnet cut tool (Forge): draw the shut line on any car, it cuts the bonnet off as a hinged panel (thickened, with an
      underside), and a generic engine bay fills the hole. USER'S IDEA: never draw any of the bay outside the bonnet,
      guard and grille shell (stencil mask / clip to the body), so it can't poke through anywhere. Pilot on 2-3 cars
- [ ] Tyres: road / AT / MT, pressures (air down for sand and mud), punctures, plug kits, spare carrier; alignment

## Landmark buildings from the user's pictures (2026-11-15 night: "you don't get interiors" from Meshy)
- [x] 0052 Imperial Hotel (pink, three Dutch gables, arched verandah upstairs, the long lettered awning, stone piers;
      gelato shop, restaurant, bar, bottle shop, kitchen and cool rooms, stairs up to hotel rooms) (scripts/world/herogen.gd)
- [x] 0052 Austral Cafe & Bakery (art deco: tiled parapet band, steel window row under a hood, fluted panel, arched
      sign on the awning, tables out the front)
- [x] 0052 Riverview Hotel (on posts with a deck all round, solar panels, BREW WITH A VIEW, Bottlemart drive-through)
- [ ] Riverview: second storey over part of it, ramps and the stair up the side as in the picture
- [x] 0053 Ground key PILOT (1 km round Murwillumbah's main street): NSW imagery (~13 cm) read into a key, our own
      PBR textures painted where it says (road asphalt, car park asphalt, concrete, pavers, lawn, dirt, gravel; trees
      and water left to the terrain), painted lines traced from the photo and drawn sharp (white and yellow), kerb and
      gutter as real geometry along the streets, islands raised with grass/concrete/pavers, no grass on the paved
      ground (tools/sat_fetch.py, tools/sat_key.py, scripts/world/ground_key.gd)
- [x] Ground Tagger (artifact https://claude.ai/artifact/Lm32vhtFM7ebA9Pbvo2ZV1): paint/outline what the ground really
      is over the imagery, draw kerbs, "no kerb", painted lines, drop points (speed hump, crossing, roundabout
      garden, give way, stop) and notes; saved for Claude. tools/sat_key.py now learns from the tags and obeys them
- [ ] Ground key: pull the user's tags, re-run, ship; then the whole map (streamed tiles), the Queensland side
      (0054: the key is OFF by default; the streets are built by the block now. Kept for reference)
- [x] 0054 (key off, streets by the block) Ground key bugs (2026-11-16 F9s): kerbs up the middle of streets; the roundabout at Wollumbin/Main (about
      -757, -108) has a garden in the middle; hard edges on the water
- [ ] Ground key: speed humps and raised crossings as bumps (OSM traffic calming), footpaths at kerb height,
      kerb ramps at crossings

## Back to the grassroots: rigs and raiders (asked 2026-11-15 evening)
User: "invest in the grassroots of what this game was ... making the sick rigs and how modular they were and the random
enemy patrol encounters. The ranged and melee is now up to scratch for some enemies other than the filler zombies."
Answers: enemies = raider gangs (local survivors in built utes / 4x4s, scav look), not War Boys. First rig parts:
engine bay parts, bolt-on accessories, mounted guns + crew. (Armour panels not picked for the first round.)
Patrol rate: not answered yet (default taken: a patrol every 10-15 min on main roads, more at night, plus roadblocks).
Reference: the three.js build (artifact "Wasteland Strip", HANDOVER.md there: u-wargen, r-attach, v-engbay, z2-brain,
owSpawnPatrol) still has the code; its strip game is still in it behind ?strip.
- [ ] Raider gangs in rigs: generated raider machines (cab + chassis + bolt-ons + a gun mount), a driver and 1-3
      gunners/passengers; they drive the real roads (road graph), spot you, chase, ram, shoot from the vehicle, bail
      out and fight on foot with guns and melee when stopped; loot the wreck
- [ ] Roadblocks on the main roads (wrecks across the road, raiders, a lookout)
- [ ] Mounted guns + crew: roof / tray mounts on any rig, a seat to man it, swap seats, NPC gunners
- [ ] Engine bay: blower, carbies, filters, injectors, alternator as fittable parts that change power and starting
- [ ] Bolt-ons: bull bars, side steps, drop tanks, roof racks, spare wheel carriers, roof chops
- [ ] The garage in survival (a garage work station, parts found and traded), not just creative

## Bug reports 2026-11-16 morning (9 reports)
- [x] 0061 STUTTER FOUND: every slow frame in the F9 logs is the building streamer (Buildings._process: 26-60 ms in one
      frame when a building is built near you). 0061: none built while driving fast, spaced out when slow
- [ ] Build interiors off the main thread (or over several frames): still a 40-90 ms hitch walking up to a new one,
      and a big mall is ~2 s
- [ ] Prospero St, Murwillumbah: put in each business; J&J Tyres was there, and a Toyota dealership on the same block
- [ ] Servo bowsers right on top of the entry: cars can't drive through between them
- [ ] Murwillumbah bridge (the town bridge, about -283, 18) needs straightening, both sides
- [x] 0054 Wollumbin/Main roundabout: garden in the middle (ground key off; small roundabouts are a concrete dome now)

## Bug reports 2026-11-15 (evening, 14 reports)
- [x] 0051 The home pub (Riverview Hotel) was a plain generated shop; the pub generator was only used for two OSM pubs.
      Every real hotel and tavern (Overture places) is now a pub with its name: CivicGen's pub (bar under a verandah,
      lounge, kitchen, cool room) or, on a main street, the two-storey shop pub. 14 pubs + 3 main-street pubs, 14
      motels by name (tools/place_pubs.py)
- [x] 0051 No terrain collision after DRIVE IT: the terrain's collision followed the car the garage had just
      replaced; it now always follows what you're in, and you're taken out of the old car first
- [x] 0051 A parked car's wheel slowly turning by itself: a car with nobody in it now has its handbrake on
- [x] 0051 Road flickers every second or two at speed: the painted-road picture was redrawn in place and showed a
      frame in the wrong spot each time it moved on; now drawn behind and swapped, and redrawn half as often
- [x] 0051 Error spam every frame in the log (a car's "care"/"inv" looked up when it had none)
- [x] 0051 Stutter at speed: not found yet; every F9 report now lists the slow frames (over 33 ms) and which jobs
      (buildings, plants, roads, NPCs, cars...) they were spent on. F9 at a stutter please
- [ ] Bowsers placed 1.5 m from a shop's front door; servo forecourt ground is grass (wants to talk about it)
- [ ] Tweed City: a mesh over the travelator entry seen from underneath; travelators not flush with the top; a wall
      in the middle of the cinema; the cinema lobby should look like one (roof, walls)
- [ ] Sexton Hill: the highway should run through the cutting under the connecting bridge (the mound has the road
      painted over it); terrain coming onto the highway further south
- [ ] Water over Tweed Valley Way
- [x] 0061 Cane billboards go shiny; cane beside the road too distracting

## Bug reports 2026-11-15 (afternoon, 20 reports) and "paint the satellite onto the lidar"
- [x] 0050 Houses, sheds and shops on the roads and in the water round Tweed Heads, Kingscliff and the coast: the cause
      was the lat/long conversion every building tool used, 0.08% short east-west and 0.23% short north-south against
      the frame the roads and terrain are in (nothing at Murwillumbah, 10 m east and 37 m north out at Tweed Heads).
      Fitted against OpenStreetMap's roads over the whole map (median 0.5 m after) and checked against the coastline
      in the terrain. Every building, servo, wreckers' yard and caravan park moved onto the right ground
      (tools/realign.py, tools/geo.py); then the few still over a painted road pushed off it (tools/clear_roads.py).
      Buildings over a road seal: 6,455 before, about 100 after
- [x] 0050 Tweed City "terrain and mesh intertwining": the mall stood 30 m off its own flat ground (same cause)
- [x] 0050 Long stairs from a high shop door straight out across the footpath into the road: on a slope the door now
      gets a landing and the flight turns to run down along the wall
- [x] 0050 Caravan park: vans across the fence (each van, drawbar and annexe now fits inside); chain-wire fence with
      a top rail instead of solid panels
- [ ] Satellite imagery painted on the ground (user's idea): NSW Spatial Services imagery is CC BY (Google/Bing
      can't be used); as colour from mid-distance blended into the ground textures up close, 2-4 m a pixel (the
      1650 Ti can't hold 1 m). Needs a way to fetch it (the user's Chrome)
- [x] 0052 Shops on sloping streets float on a tall plinth above the footpath (Murwillumbah): front floor now at
      street level with the back cut into the hill (retaining wall, terrain conformed like the bridge ends)
- [ ] North strip (Queensland side, Coolangatta): ground has no texture (flat grey/white "blurry stuff"), towers lean
- [ ] North strip roads/buildings were baked in the old short lat/long frame; the main map's frame differs by up to
      38 m at the seam (z = -16960): re-bake the north strip in the game frame
- [ ] Draw calls: up to 4,700 in Murwillumbah's main street (22 fps, 17 fps at Tweed Heads) since the real footprints
      added buildings; needs merging / shorter detail range
- [ ] Wrong identities: a TAFE shown as a 100 m butcher (Murwillumbah); "The Ivory" pub/restaurant on the water
      (Tweed Heads); a two-screen multi-level cinema missing (Murwillumbah main street)
- [ ] Bridges: one section dips into the water (Tweed Heads); the bridge there has a footpath; a split carriageway
      shown as two separate bridges
- [ ] Grey untextured plant (a garden plant model missing its texture, Murwillumbah)
- [ ] Multi-storey buildings with one small stair as the entrance: proper entries (foyer, ramp, double doors)

## Survival buildings (asked 2026-11-15: "caravan parks, hardwares and car wreckers and mechanics are gonna do it")
- [x] 0049 Hardware stores from the real places (Overture Maps): Bunnings (big warehouse, red sign), Mitre 10, True
      Value, Brims, Village Hardware. hardware racks and shelves, pallet racking, trolleys; a roller door and loading dock
      out the back
- [x] 0049 Mitre 10 Murwillumbah: double storey, one building from Wollumbin St through to Cliffords Lane (49 m)
- [x] 0049 Main-street shops on deep lots (24 m or more) have a back store with a loading dock roller door or a back
      door onto the lane, as the Wollumbin St / Murwillumbah St shops do to Cliffords Lane
- [x] 0049 Mechanics, tyre shops and car parts shops (Repco, Supercheap, Autobarn, Burson...) at their real places:
      tool chests, tyres, parts shelves (search them for car parts)
- [x] 0049 Car wreckers' yards (6, real places): corrugated iron fence, the yard's sign, rows of wrecked cars, some
      stacked, every bottom one searchable for parts and scrap
- [x] 0049 Caravan parks (20, real places): fence, boom gate and sign at the road, the loop road, caravans with
      annexes on the sites (searchable), the cabins are real roofs
- [x] 0049 Two buildings stood in one place in about 450 spots (a named OSM shop put back on a roof another shop
      already had). One of each pair taken out; the shop type or the school / police station moved onto the real roof
- [ ] Wreck yards: wrecks look like clean cars (no rust, panels, missing wheels yet)
- [ ] Caravan parks: amenities block, camp kitchen

## Neighbourhoods from real footprints (asked 2026-11-15: "make neighbourhoods and buildings look believable")
- [x] 0048 Every building is now a real roof: 40,501 footprints from Overture Maps (OpenStreetMap merged with Microsoft's
      satellite-traced roofs, imagery about 2018-2023, so it's the valley as you left it in 2021), each at its real
      place and size, turned to face its street, storeys from the satellite height (tools/import_footprints.py).
      Named places (shops, schools, pubs, clubs, churches...) keep their identity on their real footprint; malls,
      servos and the Pearl Street block stay as built. Unnamed roofs are worked out from size, height and the
      neighbourhood (house / two-storey / units / garden shed / farm shed / warehouse / shop); the shacks, 70s units
      and estates are styled on top again. 40,730 buildings (was 34,003 mostly generated)
- [ ] Roofs the satellite traced as one shape where two buildings touch (a house and garage, a row of shops):
      split the obviously-too-long ones
- [ ] Yard dressing: driveways, letterboxes, wheelie bins, a car in the drive, Hills hoists, water tanks on rural
      blocks
- [ ] Malls: user will send annotated JPGs for the other centres (Tweed Mall etc.), like Tweed City

## Bug reports 2026-11-15 (morning, 9 reports)
- [x] 0047 Tweed City: couldn't drive in under it. The terrain hole for the car ramp ran 3 m out past the door, so
      cars fell through into nothing at the entrance. The hole now stops inside the building; a test drives a car from
      the street down the ramp into the car park (tools/_tcdrive.gd)
- [x] 0047 Tweed City: water showing downstairs. The car park is below sea level and the sea is one big plane; the
      water shader now skips "dry" boxes and Tweed City's lot is one
- [x] 0047 Tweed City: "concrete road in the cinema lobby": the Hoyts unit's roof at 7 m ran through the cinema
      lobby (1.8 m above the cinema floor). The cinema unit has no roof of its own now (the cinema building has one)
- [x] 0047 Tweed City: no car parks outside. Asphalt car parks with bay lines round Tweed City and the other big
      centres, laid on the ground out to 35 m, off the roads
- [ ] Tweed City: "terrain colliding visually with the mesh" outside the east side: should be gone with the dry box
      (it was the sea showing at the wall foot). Check in game
- [x] 0047 Fences: overlapping (both neighbours built the same fence) and running into houses. A shared fence is
      built once now, and panels keep 1.2 m clear of any building at both ends and the middle
- [x] 0047 Sheds on the road: big sheds and warehouses were left where OSM had them even when a road clipped them;
      now they're shortened off the road (7 trimmed), and the road clearing pass ran again for the newer roads
- [x] 0047 Servos generated from OpenStreetMap (asked: "paint some concrete and generate an accurate servo"; then
      "get rid of the Ampol model servo and generate servos now instead"). 24 servos: concrete forecourt on the real
      outline, canopies at their real size in brand colours with the name, bowsers, a pylon sign with prices, and a
      generated shop (ShopGen "servo") on the real shop footprint with shelves and loot. The Chinderah Ampol truck
      stop has its truck canopy, a 14 m sign and the whole site in concrete. The Ampol model is gone
- [ ] Servos: the "huge truck" at the Chinderah truck stop (needs a semi-trailer model)
- [x] 0047 Kingscliff centre moved onto the real Kingscliff Shopping Village footprint from OSM (about 64 x 104 m)
- [ ] Terrain poking through the ocean (report 08:15). The report didn't say where the camera was: bug reports now
      record the camera position, please F9 it again
- [x] 0047 Bug reports record the camera position and look direction (the Forge camera flies away from the player)
- [x] 0047 The in-game version said 0.2.45 on 0.2.46 (version.txt was written after the export)

## Requested 2026-11-14 (late)
### Bugs
- [x] 0045 Bridges: terrain doesn't meet the decks, cars get stuck in the gap (bug report 2026-11-14 17:57 at x 474,
      z -469). All 232 bridges rebuilt by the modular kit (scripts/world/bridge_kit.gd); the ground is reshaped to meet
      each end and a 12 m approach slab runs down into the road. tools/_bridgetest.gd: lips over 8 cm at 27 of 464 ends
      (was 163; the bug-report end 0.46 m -> 0.01 m). The 27 left are motorway interchanges, mostly where another
      bridge passes overhead
- [x] 0045 Driving: steering lock now falls with speed to what the tyres can use (0.30 rad at 36 km/h, 0.12 at
      90+), winds on slower at speed and comes back quicker; throttle goes down over about half a second; Shift + W
      floors it at once for a burnout. User to try it and say if it wants more or less
- [x] 0045 Too many sheds where houses should be: 311 sheds in town streets turned into houses like their neighbours
      (tools/fix_sheds.py). Rural sheds and garden sheds stay
- [ ] Sheds: check 107 Commercial Road, Murwillumbah in game (should be a real house now, from its footprint); user will F9 any more
### Features
- [x] 0045 Interaction menu like Vein (scripts/inv/interact_menu.gd), also on work stations and the ground: aim the crosshair at something and a small Windows-style right-click menu shows;
      mouse wheel picks, left click does the highlighted (default) option; right click hides it on that object for 5
      seconds so you can swing or shoot. Dead zombie: Open inventory. Car: Drive, Repair (opens the menu),
      Inventory. Window: Barricade, Open / Close
- [x] 0045 Zombies and scavs carry loot (rags, lighters, the odd key, bandage, drink, ammo); search the body
- [ ] More guns (2020-era, free or licensed models, good sounds). WAITING ON USER: this workspace can't download
      from model sites by itself. Like the Mixamo run: with your Chrome open, Claude picks the models and sounds on
      Sketchfab / freesound, you drop the downloads into Drive WASTELAND/guns, then they get built in
- [x] 0045 Work stations you build with M: workbench (axe recipe), campfire (light with a lighter or flint and steel
      plus 2 firewood; cook meat, boil creek water, hot stew), vegie garden (plant seeds, harvest vegies and seeds in
      20 minutes). Saved with the base
- [ ] More stations and recipes: kitchen stove, forge/welder, ammo press, water tank; animals for meat
- [x] 0045 Chop trees with an axe (4 hits, machete 8): firewood and sticks, the tree falls, stays down (saved).
      Crouch and look at the ground to forage rocks and sticks; flint and steel from a rock and scrap; lighters in
      kitchens, servos, drawers, on bodies; fill a bottle at the water's edge
- [x] 0046 House types (scripts/world/buildgen.gd styles, placed by Buildings._house_styles): 1,078 1960s beach
      shacks and 624 1970s sandstone-coloured two-storey units within a few hundred metres of the beach, 546 newer double
      brick estate homes where brick houses run in lined-up streets (each estate keeps a palette and Colorbond fascia
      colours, houses vary within it). No building height data in hand, so storeys aren't from real heights yet
      Asked for: House types: 0-20 year old double brick estate homes (style variations within an estate, "council approved
      fascia", shared fences); 1970s sandstone two-storey units along the beach (use building height data where
      there is some to place single and two storey); 1960s timber beach shacks
- [x] 0046 Fences: side and back yard fences between town houses, half way to the neighbour (Colorbond on brick and
      estate homes, timber palings on old houses, low brick round 70s units); a low brick front wall on some brick
      homes; none in the country
      Asked for: Fences: side and back yard fences between houses; most Australian houses have no front fence, some a low
      brick wall
- [x] 0046 Small centres: CABA VILLAGE on the west side of Tweed Coast Road (arcade level with the main street,
      supermarket at the back, shops both sides, toilets, a lift on the west side down to the car park underneath,
      which opens flush onto the Hastings Road side) and KINGS REEF VILLAGE on Pearl Street, one level
      Asked for: Small shopping centres for Cabarita and Kingscliff. Caba: the entry is flush with the main street, a lift on
      the west side of the mall goes down to the underground car park, which opens flush onto the road on the other
      side of the block (built into the hill)
- [x] 0046 Pearl Street, Kingscliff: five-storey block with garages across the ground floor, at the south-west end of
      Pearl Street (16531, -8512). USER: if No. 6 is at the other end (near the shops), F9 it and I'll move it
      Asked for: Pearl Street, Kingscliff (about No. 6): five-storey apartment block, two units long, garages on the ground
      floor

## Requested 2026-11-14
### Bugs
- [x] 0041 North strip seam: it was the ground texture and plants, not the height. The strip now has its own
      vegetation map (tools/bake_north_veg.py), ground textures mirrored from just south of the seam, beach sand only
      along the ocean, and its heights stitched to the live terrain at runtime
- [x] 0041 Zombies follow you into houses: track you inside, route round the house to the nearest door, through
      doors and up stairs, clamber onto raised doorsteps, shove past hall furniture (tools/_zhouse.gd: 12 of 12 houses
      in two test areas)
- [x] 0042 Hillside houses: high-set houses now sit low on the uphill side (floor = highest ground + 0.45 m, the full
      stump height only on the downhill side), flights can run to 70 steps, and 459 small buildings on cliff-steep
      lots (ground falling more than 7 m across the lot) are left out. tools/_zhouse.gd at x 11126, z -13366: 4 of 6
      (was 2 of 6)
- [ ] Still open there: 2 of 6 Queenslanders in the steepest streets, the zombie doesn't get from the street to the
      stair foot (stays ~10 m out front, 1.5 to 2 m below the floor). Lots 13725 and 10990
- [x] 0041 Houses off the roads: every lot checked against the painted road edges, 843 nudged clear, 1,025 small
      buildings that couldn't be cleared left out; malls, civic and big buildings never removed (baked into
      buildings.json, so cupboards start fresh once)
- [x] 0041 Twin City and Bay Mall entrances: the outside cladding was drawn solid over their doorways; now cut round
      every opening and window
- [x] 0043 Tweed City rebuilt from the user's 2026 directory screenshot (docs/ref/2026/tweed_city_directory_2026.png),
      checked against his satellite screenshot (docs/ref/2026/twin_city_trace_on_satellite.png). tools/trace_mall.py
      segments the picture by colour and writes assets/world/twin_city.json: 114 shops and anchors as polygons with
      their walls classed (outside / mall / next shop), the outline, 16 ways in, roof beams. scripts/world/polymall.gd
      builds the mall from that: angled and curved walls, the real diagonal mall, both west wings, Kmart / Coles /
      Woolworths / Big W / Best&Less / JB Hi-Fi / Hoyts where they really are (fictional names: HOLLIS & CRANE,
      FRESHWAY, GREENGATE, BIG VALUE, BETTER FOR LESS, VOLT ELECTRICAL, REGENT CINEMAS), glass roof on a frame over
      the malls, shop names over the fronts. Fit-out reuses BuildProps in the biggest square-on rectangle inside each
      shop. Test: tools/_polytest.gd; lab: tools/_polylab.tscn
- [x] 0044 Tweed City v2 from the user's annotated plan (docs/ref/2026/tweed_city_annotated.jpg, his colour key:
      red walls and shop fronts, green ways in, yellow toilet doors, purple covered walkways, orange travelators,
      pink cinema upstairs, grey stairs). tools/trace_mall2.py reads the colours: 113 units, 4 toilet blocks, 12
      ways in, covered walkways with posts round the outside shops, 3 travelators down to an underground car park at
      -4 m (lit, columns, bay lines), a car ramp down in the cinema building, stairs up to the REGENT CINEMAS lobby
      and three cinemas with raked seats at +5.2 m. Terrain holes cut over the travelators and ramp at load.
      Test: tools/_polytest2.gd (walks down a travelator and up to the cinema)
- [ ] Tweed City v2 questions for the user: where the real car park ramp comes in (placed in the cinema building
      opening south); Best&Less and Harris Scarfe came out as one store; is there anything on the cinema level
      besides Hoyts? The car park is one level under the whole centre
- [ ] Twin City follow-ups: zombies have no route graph inside it (they walk straight and slide on walls); shops
      are fitted out only in their inner rectangle (angled corners empty); no props on the mall floor itself
      (benches, planters, kiosks); the cinema is one hall; anchors have one way in each; no car parks, loading docks
      or roof plant; the three pad-site buildings west of Kmart aren't built; shop fronts have no shutters or glass;
      the same trace-and-build could redo Bay Mall (Tweed Mall) and Sunnyvale from their plans
- [x] 0041 Clouds about 6x slower (a layer crosses the sky in about 90 s)
### Features
- [x] 0041 Forge palette opens on a "Time & Weather" tab: time slider, stop the clock, weather slider (clear to
      storm), fog slider, back to natural weather
- [x] 0041 Map tab in the palette: the whole valley (tools/make_map.gd bakes assets/world/map.png); click anywhere to
      teleport, red dot shows where you are
- [ ] 2020 setting: add guns from that period. USER (2026-11-14): Claude hunts for free/licensed models, and good
      sounds too. Candidates for Australia 2020: Glock 17/19, S&W M&P (police), EF88 Austeyr (army), AR-15 / M4,
      Remington 700, Ruger 10/22, Lithgow LA101, Beretta 92, Mossberg 500
- [ ] Bridges: no addon exists for Godot 4. USER (2026-11-14): build our own modular bridge kit (spans, piers,
      railings, abutments placed on the real bridge lines) and replace every code-built bridge with it
- [ ] Classic cars vs 2020 setting: USER (2026-11-14): leave the cars for the moment
- [x] 0042 Kick toned down: a standing kick is a shove (3 m/s, 1 in 4 go down), the flying kick floors them
- [x] 0042 Mixamo melee animations (downloaded through the user's Chrome 2026-11-14, baked into
      assets/characters/mx_clips.res by tools/bake_mixamo.gd): thrust kick and flying kick (the boot lands 0.2 s
      after the key), punches (cross, hook), one-handed swings (side, down, backhand), two-handed swings (bat, axe,
      sledge), knife (stab, downward); the weapon sits in the right hand (BoneAttachment, Melee.grip_xf) in shoulder
      view and during a swing in first person; zombies flinch when hit, stumble when booted, and get up off the
      ground with a clip (from the back or the front, turned to match how they lay). Hit moments tuned by eye in
      tools/_mxlab.gd; end-to-end test tools/_mxtest.gd
- [ ] Melee animation follow-ups: the user to check the grip and swing in first person; feet slide if you swing
      while running (the clip is full-body); scavs don't use the clips yet; LAN clients see the clip from its start;
      mx_stab and mx_swing_back spare. The FBX sources are NOT in git: Drive WASTELAND/mixamo (to rebake: copy to
      assets/characters/mx_src with the retarget import settings, import, run tools/bake_mixamo.gd, remove the folder)

## Older, still open
### World and buildings
- [x] 0044 Underground car park for Twin City, travelators and a car ramp down (Bay Mall has a multi-level one since 0040)
- [ ] Sexton Hill cutting
- [ ] New downloaded plant models and ground textures (user approved downloading)
- [ ] Sliding shed doors (only roller doors exist)
- [ ] Kingscliff, Banora, Cabarita shopping centres as small single-level centres
- [ ] Sunnyvale ramp room: brown band on side walls, black ceiling
- [ ] ~10% of real buildings left out where OSM roads and outlines disagree
- [ ] Verandah deck renders too dark in one shot
### Cars
- [ ] Project-car chassis not appearing (user report, parked by user)
- [ ] Simulation-spec suspension with visible shocks, springs, arms, sway bars
- [ ] Waiting on user: car files Bare_Bones_Muscle and Rustbound_Chevy_Relic
### Survival, base, enemies (half 2 of the 0.3 design, docs/DESIGN_0.3.md)
- [ ] Work stations (bench, forge/welder, kitchen, garage, ammo press) (0112: carpenter, mechanic, gunsmith and farmer benches; still to come: a kitchen, the garage as a station)
- [ ] Harvesting: trees, rocks, wrecks/junk, animals, plants/cane
- [ ] Doors and gates for base doorways; spikes, barbed wire, traps, turrets, lights, alarms
- [ ] Cooking, boiling water, farming
- [ ] Bite infection + antibiotics
- [ ] Traders (2-3 outposts, bottle caps) and trader jobs
- [x] 0093 Airdrops, about once a game day (crashed convoys still to do)
- [ ] Bed respawn
- [ ] Scav tactical AI (cover, flank, call help, retreat) and armed scav vehicles on roads
- [ ] Animals: roos/wallabies, feral cattle and boar, ducks, chooks, rabbits
- [ ] Zombie hordes roaming and attacking bases
### Multiplayer
- [ ] LAN sync: doors, windows, boards, containers, mall shutters, base pieces
- [ ] Netcode interpolation and prediction for accurate two-client play
### Bugs and tech
- [ ] HARD CRASH: pressing I near a car cab/shell (0.2.23); need the crash log
- [ ] On start, zip the previous crashed session's log next to the F9 reports and tell the player
- [ ] Frame rate on the GTX 1650 Ti with dense plants and ~36k buildings: unmeasured
- [ ] Never confirmed in game: Sunnyvale ceilings/floors, zombies following up the ramp, T/G/K key fix
### Later
- [ ] Guns modelled by the user
- [ ] Clothing pieces modelled by the user, Mixamo animations
- [ ] Generated house pipeline polish; Queenslander variety

## Done (newest first)
- [x] 0040 North strip uses LiDAR where it has data; Bay Mall multi-level car park
- [x] 0039 Civic buildings (schools, churches, hospitals, police, fire, post, motels, halls, pubs)
- [x] 0038 Map 3 km north past the border, beachfront towers with lifts
- [x] 0037 Twin City diagonal mall, Bay Mall from the Tweed Mall plan
- [x] 0036 Towns re-laid, houses squared to streets
- [x] 0035 Green ground, sugar cane
- [x] 0034 Knockdown ragdolls, kicks, new sky
- [x] 0033 Mall levelling, Forge World tab
- [x] 0031 Cars as you find them (keys, hotwire, under the bonnet)
- [x] 0030 Melee, hunger/thirst, zombie breeds
- [x] 0029 Crafting and base building, first cut
