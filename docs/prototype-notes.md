# Alpha notes

What the alpha build does, the design calls made for it, and what is left out. Steve asked for open questions to be settled by reasoning from the games that inspired Diggem (Space Engineers, Stationeers, modded Minecraft), with Satisfactory as the thing not to copy. Each call below says which way it leans and why. Any of them can be overturned.

## How a session plays

The game opens on a title screen (Continue, New game, Settings, Controls, Quit). You land on a flat pad of ground next to your lander and a launch pad with a rocket on it. A "Next" card in the top left walks you through the first hour one step at a time, and quietly skips steps you have already done.

The hand drill carves rock; coloured bands in the rock are ore, and what you carve out is exactly what was in the ground. You carry ore to a smelter, take out plates and coil, and load them onto the launch pad. When a delivery is full the rocket launches, the containment tier goes up, the black hole shrinks a little and gains another containment station, and new kit unlocks.

Machines share one site power grid. The lander gives 6 kW, enough to limp along. Solar arrays add power by day, batteries carry the site through the night, and from tier 2 lumen generators burn lumen cells for steady power. Drill rigs, smelters and assemblers slow down in proportion when the grid is short.

A day lasts 15 minutes. Nights are dark and lit violet by the black hole; your headlamp comes on by itself and F toggles it. Every few minutes an ion storm rolls in and drains suit power in the open; rock overhead or the lander keeps you safe. Every five to eight minutes a tidal quake shakes the ground and splits open a fissure 30 to 60 m away, never on your base, which exposes deep ore without digging down. A dust plume marks it for two minutes.

At tier 3 the assembler unlocks. It combines 2 plate, 2 coil and 1 lumen cell into a containment core, and from tier 4 on deliveries need cores.

The game saves every two minutes, on each launch, on F5, and when you quit.

Controls: WASD, Shift, Space (hold in the air to jetpack), 1 drill, 2 grader, 3 build (wheel to choose, R rotate, LMB place, RMB take down), E use a machine, G dump rock, F headlamp, F1 help, F5 save, Esc pause. Debug: F9 builds a demo factory, F10 skips to the next storm phase, F11 gives free ore, F12 sets off a tidal quake.

## Design calls

| Question | Call | Reasoning |
|---|---|---|
| What does ore look like in the ground? | Tilted, warped bands broken into lenses, different dip and spacing per ore. Lumenite only below 12 m deep. | Real geology reads as stripes on cliffs and floors, so you can prospect by eye, the way Minecraft players read cave walls. Tilting the bands stops flat ground from becoming one big sheet of ore. |
| How does the game know what you dug? | Geology is a pure function of position. The shader draws it, the game counts it voxel by voxel when rock is removed. | Nothing is stored per voxel, so it costs no memory, and what you see is what you get. |
| Does a machine need flat ground? | Yes. Machines sit on a 2 m grid and refuse ground that varies by more than 0.75 m. The Grader cuts a cell flat at a height you pick and fills holes with rock from your pack. | This is the pitch's "shape the ground" step made into a mechanic. Space Engineers gives you no levelling; Satisfactory floats foundations over the land. Both lose the terrain puzzle. |
| Where does dug rock go? | Hand-dug rock goes in your pack (used for building and grading, or dumped with G). Drill rigs pile theirs into a spoil heap that grows next to them. | Prototypes the pitch's spoil proposal cheaply, so we can judge it before promising it. |
| What does a drill rig do? | Bores forward and slightly down into the face in front of it, ore out the back, and stops when its boom has reached 18 m. | "Machines need the player": moving the rig to a new face, or opening one for it, is the player's job. |
| How does machine power work? | One grid for the whole site, no cables. Supply is lander + solar + generators; batteries charge from surplus and cover deficits; machines run at the share of power they get. | Space Engineers' conveyor-less power grid, without Stationeers' wiring. Wiring is a fine later upgrade, but the alpha needs power to matter before it needs to be routed. Day and night make solar plus batteries a real decision. |
| What is the survival pressure? | Suit power, used by the jetpack and the drill, recharged at the lander or any launch pad. Ion storms drain it in the open. Empty power means no jetpack and a slow drill, never death. Night is dark but harmless. | Matches "environmental hostility only, no fail state". Storms make digging in the natural shelter, which ties hazard back to mining. |
| What are tidal quakes? | A shake and a fissure in open ground near the player, never within 9 m of a machine or near the lander. | The pitch's "the black hole pulls on the planet" made concrete. It is a gift more than a threat: a free look at deep ore, which pulls the player away from home. |
| How do tiers grow? | Four authored tiers (plate; plate and coil; plus lumen cells; plus containment cores), then the last repeats at 1.5x each time. Each tier adds 100 pack space and 20 suit power. | Deliveries always grow because the black hole always grows. Each authored tier asks for one new production step, the way modded Minecraft tech trees do. |
| How do you see progress? | One containment station per tier joins the ring around the black hole, and the hole shrinks on each launch while slowly regrowing. | The sky is the score, as the pitch asks. |
| How does a new player learn? | A single "Next" card, twelve steps, each checked against the game state. | Minecraft's advancements, trimmed to one visible line so it guides without nagging. |
| How is it saved? | Terrain edits go into an SQLite file through Voxel Tools' own stream, so only changed blocks are stored. Everything else is one JSON file. One slot. | The planet regenerates from its seed, so a save stays small however far you roam. |
| Where does sound come from? | Every sound and the ambient music are synthesised in code at start-up (`scripts/audio/sfx.gd`). | No licensing or sourcing for the alpha. Each sound can be swapped for a recording by name later. |
| Pack size | 400 items at the start, +100 per tier. | Big enough not to nag, small enough that hoppers and conveyors start to matter. |
| Starting kit | The landing comes with one free launch pad. | Gives the player a goal they can see from the first second. |

## Built with

- Terrain: Voxel Tools `VoxelTerrain` with the Transvoxel mesher and a generator graph built in code (`scripts/world/terrain_builder.gd`). Flat landing site, terraced hills and mesas beyond.
- Look: flat normals from screen derivatives, wrapped lighting, per-facet tint (`shaders/terrain.gdshader`). Teal sky by day, warm dusk, violet night.
- Props: twelve low-poly models made by a Blender script (`tools/blender/make_props.py`): hand drill, drill rig, conveyor, hopper, smelter, launch pad, rocket, lander, solar array, battery, lumen generator, assembler.
- Data: items, ores, recipes, assembly recipes, machines, tiers and hand-drill upgrades are .tres files in `data/`.

## Checks

- `-- --autotest` (headless): digging, grading, placing, a launch, the demo factory with power, and the assembler.
- `-- --savetest=write` then `-- --savetest=check` (headless): a save round trip in its own slot (`user://savetest`), so a real save is never touched.
- `-- --fps=40 --demo`: logs the frame rate. On the GTX 1060 it holds the 100 Hz refresh, and runs about 250 fps uncapped in a night storm.
- `-- --title`, `--showcase`, `--quake`, `--time=T`, `--nohud`: options for screenshots. All options are listed at the top of `scripts/main.gd`.

## Not in yet

- Conveyor splitters and sorters, ramps drawn as slopes (belts can step up or down one level, but are drawn flat), and machines bigger than one cell besides the launch pad.
- Power cables and per-machine switches; the grid is site-wide.
- Any consequence for falling behind the black hole beyond its size.
- A proper first-person hand animation; the drill only shakes and spins.
- Recorded sound and composed music.
- A map or compass; quake fissures are found by the message and the dust plume.
- Co-op. The simulation is kept in plain classes apart from the visuals so it can be added later.
