# Prototype 1 notes

What the first playable build does, the design calls made for it, and what is left out. Steve asked for open questions to be settled by reasoning from the games that inspired Diggem (Space Engineers, Stationeers, modded Minecraft), with Satisfactory as the thing not to copy. Each call below says which way it leans and why. Any of them can be overturned.

## How a session plays

You land on a flat pad of ground next to your lander and a launch pad with a rocket on it. The hand drill carves rock; coloured bands in the rock are ore, and what you carve out is exactly what was in the ground. You hand-carry ore to a smelter, take out plates and coil, and load them onto the launch pad. When a delivery is full the rocket launches, the containment tier goes up, the black hole shrinks a little and gains another containment station, and new kit unlocks. Tier 1 unlocks the drill rig, which bores into a face by itself, sends ore down a conveyor and throws waste rock onto a spoil heap beside it. Every few minutes an ion storm rolls in and drains suit power in the open; rock overhead or the lander keeps you safe.

Controls: WASD, Shift, Space (hold in the air to jetpack), 1 drill, 2 grader, 3 build (wheel to choose, R rotate, LMB place, RMB take down), E use a machine, G dump rock, F1 help. Debug: F9 builds a demo factory, F10 skips to the next storm phase, F11 gives free ore.

## Design calls

| Question | Call | Reasoning |
|---|---|---|
| What does ore look like in the ground? | Tilted, warped bands broken into lenses, different dip and spacing per ore. Lumenite only below 12 m deep. | Real geology reads as stripes on cliffs and floors, so you can prospect by eye, the way Minecraft players read cave walls. Tilting the bands stops flat ground from becoming one big sheet of ore. |
| How does the game know what you dug? | Geology is a pure function of position. The shader draws it, the game counts it voxel by voxel when rock is removed. | Nothing is stored per voxel, so it costs no memory, and what you see is what you get. |
| Does a machine need flat ground? | Yes. Machines sit on a 2 m grid and refuse ground that varies by more than 0.75 m. The Grader cuts a cell flat at a height you pick and fills holes with rock from your pack. | This is the pitch's "shape the ground" step made into a mechanic. Space Engineers gives you no levelling; Satisfactory floats foundations over the land. Both lose the terrain puzzle. |
| Where does dug rock go? | Hand-dug rock goes in your pack (used for building and grading, or dumped with G). Drill rigs pile theirs into a spoil heap that grows next to them. | Prototypes the pitch's spoil proposal cheaply, so we can judge it before promising it. |
| What does a drill rig do? | Bores forward and slightly down into the face in front of it, ore out the back, and stops when its boom has reached 18 m. | "Machines need the player": moving the rig to a new face, or opening one for it, is the player's job. |
| Is there machine power? | Not yet. Only the suit has power. | Stationeers and Space Engineers make power central, but it is a big system. The suit is enough to test survival pressure first. |
| What is the survival pressure? | Suit power, used by the jetpack and the drill, recharged at the lander or any launch pad. Ion storms drain it in the open. Empty power means no jetpack and a slow drill, never death. | Matches "environmental hostility only, no fail state". Storms make digging in the natural shelter, which ties hazard back to mining. |
| How do tiers grow? | Three authored tiers, then the last one repeats at 1.5x each time. | Deliveries always grow because the black hole always grows. |
| How do you see progress? | One containment station per tier joins the ring around the black hole, and the hole shrinks on each launch while slowly regrowing. | The sky is the score, as the pitch asks. |
| Pack size | 400 items. | Big enough not to nag, small enough that hoppers and conveyors start to matter. |
| Starting kit | The landing comes with one free launch pad. | Gives the player a goal they can see from the first second. |

## Built with

- Terrain: Voxel Tools `VoxelTerrain` with the Transvoxel mesher and a generator graph built in code (`scripts/world/terrain_builder.gd`). Flat landing site, terraced hills and mesas beyond.
- Look: flat normals from screen derivatives, wrapped lighting, per-facet tint (`shaders/terrain.gdshader`). Teal sky, warm sun from behind the start view.
- Props: eight low-poly models made by a Blender script (`tools/blender/make_props.py`): hand drill, drill rig, conveyor, hopper, smelter, launch pad, rocket, lander.
- Data: items, ores, recipes, machines, tiers and hand-drill upgrades are .tres files in `data/`.

## Not in yet

- Saving and loading.
- Sound.
- Machine power and generators.
- Conveyor splitters, ramps drawn as slopes (belts can step up or down one level, but are drawn flat), and machines bigger than one cell besides the launch pad.
- Tidal quakes, and any consequence for falling behind the black hole beyond its size.
- A proper first-person hand animation; the drill only shakes and spins.
- Co-op. The simulation is kept in plain classes apart from the visuals so it can be added later.
