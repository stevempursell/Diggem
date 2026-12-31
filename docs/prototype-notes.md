# Alpha notes

What the alpha build does, the design calls made for it, and what is left out. Steve asked for open questions to be settled by reasoning from the games that inspired Diggem (Space Engineers, Stationeers, modded Minecraft), with Satisfactory as the thing not to copy. Each call below says which way it leans and why. Any of them can be overturned.

## How a session plays

The game opens on a title screen (Continue, New game, Settings, Controls, Quit). You land on a flat pad of ground next to your lander and a launch pad with a rocket on it. A "Next" card in the top left walks you through the first hour one step at a time, and quietly skips steps you have already done.

The hand drill grinds into rock; coloured bands in the rock are ore, and what you carve out is exactly what was in the ground: 10 units of ore per cubic metre of ore rock, and 1 rubble per cubic metre of plain rock, which goes into the drill's canister (not the pack) and is lost when the canister is full. You carry ore to a smelter and get ingots, then a fabricator presses iron ingots into plate or rod (R on it switches) and draws copper ingots into wire. Parts go onto the launch pad. A rocket flies when it holds 250 items or its load finishes the contract. Every launch lowers Strain; the launch that completes the contract raises the containment tier, the black hole gains another containment station, and new work orders open.

**Work orders** unlock machines, as in the design doc. Pick a machine in the build menu, stand by the lander and press U to pay its order in parts; after that it costs only its build price. The smelter, fabricator, conveyors, hopper, splitter and launch pad need no order.

Machines share one site power grid. The lander gives 2 kW, which runs a fabricator at a crawl. Smelters burn cinderite, a yellow-green fuel ore, instead of grid power (one piece smelts four). A burner generator, built from raw ore, burns cinderite for 10 kW and is the first real power. Solar arrays add power by day, batteries carry the site through the night, and from tier 2 lumen generators burn lumen cells for steady power. Drill rigs, smelters and assemblers slow down in proportion when the grid is short.

A day lasts 15 minutes. Nights are dark and lit violet by the black hole; your headlamp comes on by itself and F toggles it. Lattice Control, the only voice in the game, talks to you over the radio when you land, after each launch and when things get bad.

Hazards arrive one per tier, as the design doc asks. After the first launch, ion storms roll in and drain suit power in the open; rock overhead or the lander keeps you safe. From tier 2, tidal quakes shake the ground and split open a fissure 30 to 60 m away, never on your base, which exposes deep ore without digging down. A dust plume marks it for two minutes.

**Strain** (0 to 100, shown under the delivery) is how hard the Hollow is pulling. It rises a point every three minutes and drops 10 with every launch. It sets the size of the black hole in the sky and how long the calm lasts between storms and quakes. Falling behind never ends the game; it only makes the planet rougher.

**Ejecta.** From the first launch, every 20 to 40 minutes (sooner at high Strain) something falls out of the Hollow. A streak crosses the sky, Lattice Control calls it in, and the compass marks it. It lands 200 to 600 m out, never within 100 m of the base. An ore fall is a boulder with glowing veins to dig out by hand. A supply pod holds 5% of the current contract, sometimes extra pack space, and always a log from an earlier Breaker. At most three wait at once. A new game also starts with one wrecked cargo pod from the last crew lying about 75 m north-west of the lander, under a smoke column and on the compass. It holds 30 cinderite, the usual 5% of the first delivery, a pack expansion and a log, so there is a reason to walk out in the first ten minutes. Control mentions it 40 seconds in.

**Survey scanner.** Q sends a ping that shows the ore hidden in the rock around you as points seen through the ground. It reaches 25 m, 50 m from tier 2 and 100 m from tier 4. It shows where ore is, not how the vein runs.

The assembler's work order opens at tier 1. It builds whatever it has the parts for, or R pins it to one part: field braces (2 plate + 2 rod), circuits (1 quartz glass, 2 wire, 1 plate), relay units (a brace, 4 wire, a lumen cell), alloy struts (2 titanium plate, a brace) and field emitters (a Shearite crystal, 2 struts, a circuit).

**The loop to Tier 4** (Steve's, 2026-12-31; the design doc's "The loop to Tier 4" has the tables). Each rocket order adds a kind of ore and needs more ore per item: 150 iron plate; 80 braces and 160 wire; 80 circuits and 80 braces; 60 alloy struts and 60 relay units; then, worked at tier 4, 30 field emitters and 60 circuits. Raw ore per item goes 1.5, 2, 5, 11.5, 14.5. Surface iron and copper are thin scattered patches that run dry; the same bands thicken with depth (`deep_thickness`, `deep_patch_threshold` and `rich_y` in each ore's .tres). Quartz lies below 18 m and titanite below 42 m. Rock hardens at 16, 40 and 70 m (`Geology.HARD_Y`). Drills Mk2 to Mk4 are work orders paid at the lander with U (outside build mode), opening at tiers 1, 2 and 3; drill rigs cut with the best drill paid for. Ion storms ground loaded rockets until the sky clears (their warning too) and starve solar. From tier 4 half the ore falls are Shearite, 160 to 320 units, and falls come 40% more often; Shearite is never in the rock.

**Frames** (last in the build menu, 2 rod and 1 plate) bolt onto any rock face, may clip into it, and stay put when the rock is dug away. Machines mount in a frame on its floor; a belt in a frame turned with R carries straight up or down, so a line climbs a quarry wall. A frame with a machine in it can't be taken down. Machines now live in a 3D slot map (x, 2 m layer, z); ground machines keep one layer of slack between neighbours so graded cells that straddle a layer line still join.

The game saves every two minutes, on each launch, on F5, and when you quit.

Controls: WASD, Shift, Space (hold in the air to jetpack), 1 drill, 2 grader, 3 build (wheel to choose, R rotate, LMB place, RMB take down), E use a machine or open a supply pod, Q scan, G dump rock, F headlamp, F1 help, F5 save, Esc pause. Debug: F8 drops ejecta, F9 builds a demo factory, F10 skips to the next storm phase, F11 gives free ore, F12 sets off a tidal quake.

## Design calls

| Question | Call | Reasoning |
|---|---|---|
| What does ore look like in the ground? | Tilted, warped bands broken into lenses, different dip and spacing per ore, thin near the surface and thicker deep. Shown by crystals, not painted on the rock. Lumenite below 12 m, quartz below 18 m, titanite below 42 m. | Real geology reads as stripes on cliffs and floors, so you can prospect by eye, the way Minecraft players read cave walls. Tilting the bands stops flat ground from becoming one big sheet of ore. |
| How does the game know what you dug? | Geology is a pure function of position. The shader draws it, the game counts it voxel by voxel when rock is removed. | Nothing is stored per voxel, so it costs no memory, and what you see is what you get. |
| Does a machine need flat ground? | On open ground, yes; on a rock face, put it in a frame. Machines sit on a 2 m grid and refuse ground that varies by more than 0.75 m. The Grader cuts a cell flat at a height you pick and fills holes with rock from your pack. | This is the pitch's "shape the ground" step made into a mechanic. Space Engineers gives you no levelling; Satisfactory floats foundations over the land. Both lose the terrain puzzle. |
| Where does dug rock go? | Hand-dug rock goes in your pack (used for building and grading, or dumped with G). Drill rigs pile theirs into a spoil heap that grows next to them. | Prototypes the pitch's spoil proposal cheaply, so we can judge it before promising it. |
| What does a drill rig do? | Bores forward and slightly down into the face in front of it, ore out the back, and stops when its boom has reached 18 m. | "Machines need the player": moving the rig to a new face, or opening one for it, is the player's job. |
| How does machine power work? | One grid for the whole site, no cables. Supply is lander + solar + generators; batteries charge from surplus and cover deficits; machines run at the share of power they get. | Space Engineers' conveyor-less power grid, without Stationeers' wiring. Wiring is a fine later upgrade, but the alpha needs power to matter before it needs to be routed. Day and night make solar plus batteries a real decision. |
| What is the survival pressure? | Suit power, used by the jetpack and the drill, recharged at the lander, or near a charged battery, which pays for it from its store. Ion storms drain it in the open. Empty power means no jetpack and a slow drill, never death. Night is dark but harmless. | Matches "environmental hostility only, no fail state". Storms make digging in the natural shelter, which ties hazard back to mining. |
| What are tidal quakes? | A shake and a fissure in open ground near the player, never within 9 m of a machine or near the lander. | The pitch's "the black hole pulls on the planet" made concrete. It is a gift more than a threat: a free look at deep ore, which pulls the player away from home. |
| How fast does the hand drill dig? | Mk1 grinds 10 m³ a minute, doubling per mark; a drill rig cuts 5 m³ a minute and works one face for about 20 minutes; smelters and fabricators take 30 items a minute, assemblers make 10. | The design doc's rates, except the hand drill, which the doc puts at 2 m³ a minute. The balance check suggested 10 so hand mining stays useful while rigs carry the bulk. It is `rate_m3_per_min` in `data/tools/*.tres`, the first number to tune after playing. |
| How do tiers grow? | Five authored contracts (see The loop to Tier 4 above), then the last repeats at 1.5x each time. Rockets carry 250 items, so later contracts take several launches. Each tier adds 100 pack space and 20 suit power. | The design doc's chain and rates, scaled to an alpha session by the balance check. Contracts sized so drill rigs and belts are needed, not optional. |
| How are machines unlocked? | Work orders paid in parts at the lander, opening by tier. | From the design doc (Satisfactory's milestones paid at the hub, without its separate research). Paying at the lander gives the landing site a reason to stay home base. |
| Ore names and ratios | Ferrite (iron) and cuprite (copper) smelt 1 to 1 into ingots; plate is 3 ingots to 2, wire 1 ingot to 2. Lumenite stands in for the doc's coal as the fuel ore. | Clean whole ratios, per the doc's cost rules. The save keeps cuprite's old internal id. |
| How do you see progress? | One containment station per tier joins the ring around the black hole, and the hole's size follows Strain. | The sky is the score, as the pitch asks. |
| What happens if you fall behind? | Strain rises, storms and quakes come more often and ejecta land more often. No fail screen. | From the design doc: a rougher planet, never a lost game, and more to recover with. |
| What comes out of the Hollow? | Ore falls (62%) and supply pods (38%). The doc's third type, the timed Shearite anomaly, waits until Shearite is in the game. Sizes are scaled to the alpha's smaller deliveries. | Steve's idea, worked out in the design doc. A reason to leave the base, never a supply line. |
| How does a new player learn? | A single "Next" card, about twenty steps, each checked against the game state. | Minecraft's advancements, trimmed to one visible line so it guides without nagging. |
| How is it saved? | Terrain edits go into an SQLite file through Voxel Tools' own stream, so only changed blocks are stored. Everything else is one JSON file. One slot. | The planet regenerates from its seed, so a save stays small however far you roam. |
| Where does sound come from? | Every sound and the ambient music are synthesised in code at start-up (`scripts/audio/sfx.gd`). | No licensing or sourcing for the alpha. Each sound can be swapped for a recording by name later. |
| Pack size | 400 items at the start, +100 per tier. | Big enough not to nag, small enough that hoppers and conveyors start to matter. |
| Starting kit | The landing comes with one free launch pad. | Gives the player a goal they can see from the first second. |

## Built with

- Terrain: Voxel Tools `VoxelTerrain` with the Transvoxel mesher and a generator graph built in code (`scripts/world/terrain_builder.gd`). Flat landing site, terraced hills and mesas beyond.
- Look: flat normals from screen derivatives, wrapped lighting, per-facet tint (`shaders/terrain.gdshader`). Teal sky by day, warm dusk, violet night.
- Models: low-poly models made by a Blender script (`tools/blender/make_models.py`): hand drill, drill rig, conveyor, hopper, smelter, launch pad, rocket, lander, solar array, battery, lumen generator, burner generator, assembler, splitter, sorter, ejecta boulder and supply pod.
- Data: items, ores, recipes, assembly recipes, machines, tiers and hand-drill upgrades are .tres files in `data/`.

## Checks

- `-- --autotest` (headless): digging, grading, placing, a launch, the demo factory with power, the assembler, the splitter and sorter, and ejecta.
- `-- --savetest=write` then `-- --savetest=check` (headless): a save round trip in its own slot (`user://savetest`), so a real save is never touched. Covers terrain, machines, inventory, clock, Strain and ejecta.
- `-- --uitest`: title screen, new game, pause, quit to title and continue.
- `-- --looptest` (headless): ore by depth, rock hardness, drill orders, that every contract can be made with the drill the factory could have by then, all five contracts launched (one held through a storm), Shearite falls and the new assembler parts. Prints raw ore per order.
- `-- --frametest` (headless): frames on a pit wall, a belt carrying ore up into a smelter and ingots up to a hopper, the build tool placing a frame and an upward belt, and digging out the rock behind. Add `--shot=path` for a picture.
- `-- --shot=path --pit=48`: digs a wide pit to that depth and looks into it.
- `-- --fps=40 --demo`: logs the frame rate. On the GTX 1060 it holds the 100 Hz refresh, and runs about 250 fps uncapped in a night storm.
- `-- --title`, `--showcase`, `--quake`, `--scan`, `--eject=ore|pod`, `--time=T`, `--nohud`: options for screenshots. All options are listed at the top of `scripts/main.gd`.

## Not in yet

- Ramps drawn as slopes (belts can step up or down one level, but are drawn flat), and machines bigger than one cell besides the launch pad.
- Power cables and per-machine switches; the grid is site-wide.
- A proper first-person hand animation; the drill only shakes and spins.
- Recorded sound and composed music.
- A map. The compass marks the lander, pads, the latest fissure and ejecta.
- The rest of the design doc: osmite, Shearite anomalies, the foundry and steel, the crusher and aggregate, Shearite anomalies, heat below 60 m, grounding masts and bracing piles, and the Keystone.
- Co-op. The simulation is kept in plain classes apart from the visuals so it can be added later.

## Ore look

Steve, 2026-12-20: no banded or painted ore colours on the rock, and no carved relief pattern on it either. Ore shows only as crystal clusters (`scripts/world/ore_crystals.gd`). Ferrite is orange, cuprite teal, cinderite yellow-green, lumenite violet. Changing the terrain generator or an ore's numbers moves ore and ground in existing saves.

## Names in dialogue

Steve, 2026-12-21: people rarely use the given names. In radio lines, logs, prompts and objectives, say "the planet", "planetside", "the hole", "the black hole" or just "it". Brink and the Hollow appear only now and then, mostly in formal text such as manifests, or when a character is being pointed about it. Two uses are left in the ejecta logs on purpose.

## Field requests (added 2026-12-21)

From tier 1, Lattice Control opens one field request at a time (`data/requests/*.tres`): hand a small batch of items in at the lander (aim at it, press E) for an upgrade. The six in the alpha are 60 cinderite for +100 pack space, 40 copper wire for +40 suit power, 40 iron rod for a 25% faster drill, then at tier 2 20 lumenite ore for +150 pack and 10 field braces for another 25% on the drill, and at tier 3 6 lumen cells for +60 suit power. They give the player hand work with a payoff while the belts fill the tier 2 delivery, which otherwise is a long wait. The pattern is the side contract from Space Engineers and the shop requests in Hydroneer. Control announces each one 25 seconds after the last closes, so it doesn't talk over a launch.

## Sound (pass of 2026-12-21)

Everything is still synthesised in `scripts/audio/sfx.gd`, but in layers rather than single tones. The hand drill is two sounds: an electric motor whose pitch and level follow the bit's spin, so it winds up when you pull the trigger and whines down after you let go, and a two-second grind with grit and irregular grabs where the teeth catch. Rock bites, footsteps and the like have three takes each, picked at random (`bite`, `bite1`, `bite2`). Smelters that burn fuel and the burner generator crackle like a firebox, other machines hum with a gear clatter, and the drill rig has a heavy motor and the knock of its feed. The SFX bus has a light reverb for the canyon. Loops are crossfaded over a whole number of cycles of their tones, so they join without a click or a beat. The next step for sound would be recorded foley, which the synth can't match for rock.

Recorded sounds (2026-12-22): `tools/audio/import_sfx.py` cuts short clips from the Sonniss #GameAudioGDC bundle in `F:/Dev/shared-assets/audio/sfx` (royalty-free, commercial use without attribution) into `assets/audio/*.ogg`, and `Sfx` loads them over the synthesised sound of the same name. These are recorded now: fire, machine hum, drill rig, a light breeze in calm weather, the storm roar, thunder with a lightning crack, quakes, ejecta landing, launches, placing, printing and landing a machine, and the deny buzz. The hand drill, rock bites and footsteps stay synthesised, because the bundle has nothing close to a drill in rock.

Terrain visuals pass (2026-12-29): the terrain shader no longer tints facets on a 1 m world grid (which read as repeating squares). Instead it drifts tone and warmth over hundreds of metres (rotated-octave fbm), warps strata and joints, and adds grit and stains within about 30 m, faded by distance so they don't shimmer. `macro_strength` and `grit_strength` tune it. Volumetric fog (thin, sunlit, thicker in storms) and a soft far-only depth of field are Settings toggles. Both default off on a Steam Deck. GTX 1060 uncapped: 151 fps with both off, 128 with both on. The new shader costs about 7%.
