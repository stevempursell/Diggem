"""Builds Diggem's machines, the lander and props: the second art pass.

  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --factory-startup --python tools/blender/make_models.py [-- name ...]

tools/blender/preview.sh PREFIX name ... rebuilds the named models and renders
a preview of each into timelapse/assets.

Writes assets/models/<name>.glb, replacing the first-pass blockouts from
make_props.py with the same file names, root names, sizes, fronts and Spin
nodes, so the game picks them up unchanged. Shapes follow the concept art in
concept-art/: tracked green and orange plant, dark steel, hazard bands, glow.
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import kit  # noqa: E402
from kit import bolts, box, cyl, empty, fan, gauge, gear_y, hazard, ladder, pipe, prism, radial, slats, tube, turner  # noqa: E402

PI = math.pi


def _beacon(name, loc, parent, size=0.08):
    """A warning beacon that sweeps round: a lamp, a reflector and a cage."""
    t = turner(name, loc, "Z", parent)
    box(f"{name}Lamp", (size, size * 1.2, size), (0, 0, 0), "warn", size * 0.15, parent=t)
    box(f"{name}Mirror", (size * 1.5, size * 1.3, size * 0.2), (0, 0, size * 0.7), "steel_light", 0.0, parent=t)
    box(f"{name}Cap", (size * 1.5, size * 0.25, size * 1.6), (0, size * 0.7, size * 0.1), "dark", 0.0, parent=t)
    return t


def _dish(name, loc, parent, radius=0.4):
    """A dish on a yoke that drifts round, scanning the sky."""
    t = turner(name, loc, "Z", parent)
    cyl(f"{name}Yoke", radius * 0.18, radius * 0.5, (0, radius * 0.25, 0), "steel", rot=(PI / 2, 0, 0), verts=8, bevel=0.0, parent=t)
    cyl(f"{name}Bowl", radius, radius * 0.4, (0, radius * 0.62, -radius * 0.1), "white", rot=(PI / 2 - 0.6, 0, 0), verts=10, radius2=radius * 0.25, bevel=0.0, parent=t)
    cyl(f"{name}Feed", radius * 0.06, radius * 0.7, (0, radius * 0.9, -radius * 0.3), "dark", rot=(PI / 2 - 0.6, 0, 0), verts=6, bevel=0.0, parent=t)
    box(f"{name}Horn", (radius * 0.2, radius * 0.2, radius * 0.2), (0, radius * 1.17, -radius * 0.5), "orange", 0.01, parent=t)
    return t


# ---------------------------------------------------------------------------
# Drill rig: a tracked crawler with a boom that bores into the face ahead.


def _track(root, side):
    x = side * 0.66
    # Belt: a long rounded loop, grousers along the top and the outside.
    box(f"Belt{side}", (0.36, 1.46, 0.30), (x, 0, 0.22), "rubber", 0.06, parent=root)
    for y in (-0.73, 0.73):
        cyl(f"BeltEnd{side}{y}", 0.17, 0.36, (x, y, 0.22), "rubber", rot=(0, PI / 2, 0), verts=10, bevel=0.02, parent=root)
    for i in range(9):
        y = -0.72 + i * 0.18
        box(f"Grouser{side}{i}", (0.40, 0.06, 0.04), (x, y, 0.39), "dark", 0.008, parent=root)
    # Side frame with road wheels showing through.
    box(f"Frame{side}", (0.06, 1.3, 0.16), (x + side * 0.2, 0, 0.24), "green_dark", 0.02, parent=root)
    for i in range(4):
        y = -0.48 + i * 0.32
        cyl(f"Road{side}{i}", 0.09, 0.05, (x + side * 0.235, y, 0.16), "steel", rot=(0, PI / 2, 0), verts=8, bevel=0.01, parent=root)
        cyl(f"Hub{side}{i}", 0.035, 0.07, (x + side * 0.245, y, 0.16), "steel_light", rot=(0, PI / 2, 0), verts=6, bevel=0.0, parent=root)
    # Drive sprocket at the back, idler at the front.
    cyl(f"Sprocket{side}", 0.15, 0.08, (x + side * 0.21, -0.73, 0.22), "orange", rot=(0, PI / 2, 0), verts=8, bevel=0.015, parent=root)
    cyl(f"SprocketHub{side}", 0.06, 0.1, (x + side * 0.23, -0.73, 0.22), "steel_light", rot=(0, PI / 2, 0), verts=6, bevel=0.0, parent=root)
    cyl(f"Idler{side}", 0.12, 0.08, (x + side * 0.21, 0.73, 0.22), "steel", rot=(0, PI / 2, 0), verts=8, bevel=0.015, parent=root)
    # Mudguard over the track.
    box(f"Guard{side}", (0.42, 1.5, 0.05), (x, 0, 0.47), "orange_dark", 0.015, parent=root)


def drill_rig():
    root = empty("DrillRig")
    for side in (-1, 1):
        _track(root, side)

    # Turntable deck.
    box("Chassis", (1.0, 1.42, 0.28), (0, 0, 0.6), "green", 0.05, parent=root)
    box("ChassisSkirt", (0.92, 1.3, 0.1), (0, 0, 0.44), "dark", 0.02, parent=root)
    hazard("FrontHazard", 0.9, 0.12, (0, 0.711, 0.6), (1, 0, 0), (0, 0, 1), parent=root)
    hazard("RearHazard", 0.9, 0.12, (0, -0.711, 0.6), (-1, 0, 0), (0, 0, 1), parent=root)
    bolts("DeckBolt", [(x, y, 0.75) for x in (-0.44, 0.44) for y in (-0.62, 0.62)], 0.025, 0.03, axis="Z", parent=root)

    # Cab, set to the right, with wraparound glass and a lamp bar.
    cx, cy = 0.2, -0.22
    box("Cab", (0.56, 0.62, 0.58), (cx, cy, 1.03), "orange", 0.05, parent=root)
    box("CabRoof", (0.64, 0.7, 0.08), (cx, cy, 1.36), "green_dark", 0.025, parent=root)
    box("GlassFront", (0.46, 0.04, 0.3), (cx, cy + 0.31, 1.1), "glass", 0.01, parent=root)
    box("GlassSide", (0.04, 0.44, 0.3), (cx + 0.28, cy + 0.02, 1.1), "glass", 0.01, parent=root)
    box("Door", (0.04, 0.3, 0.42), (cx - 0.28, cy + 0.05, 1.0), "green_dark", 0.01, parent=root)
    box("LampBar", (0.5, 0.1, 0.07), (cx, cy + 0.22, 1.43), "dark", 0.015, parent=root)
    for i, lx in enumerate((-0.15, 0.0, 0.15)):
        box(f"Lamp{i}", (0.09, 0.03, 0.045), (cx + lx, cy + 0.27, 1.43), "lamp", 0.0, parent=root)
    _beacon("TurnSlowBeacon", (cx + 0.22, cy - 0.25, 1.45), root, 0.07)
    pipe("Handrail", [(cx + 0.33, cy - 0.3, 0.76), (cx + 0.33, cy - 0.3, 1.25), (cx + 0.33, cy + 0.25, 1.25), (cx + 0.33, cy + 0.25, 0.76)], 0.018, "yellow", parent=root)

    # Engine house at the back left: vents, radiator and an exhaust stack.
    ex, ey = -0.24, -0.42
    box("Engine", (0.46, 0.52, 0.46), (ex, ey, 0.97), "green_dark", 0.04, parent=root)
    box("EngineLid", (0.5, 0.56, 0.06), (ex, ey, 1.22), "green", 0.02, parent=root)
    slats("Radiator", (0.36, 0.05, 0.3), (ex, ey - 0.27, 0.95), 5, rot=(0, 0, PI), parent=root)
    slats("SideVent", (0.3, 0.05, 0.18), (ex - 0.235, ey, 1.0), 4, axis="X", rot=(0, 0, PI / 2), parent=root)
    cyl("Exhaust", 0.045, 0.5, (ex - 0.12, ey - 0.12, 1.45), "steel", verts=8, bevel=0.0, parent=root)
    cyl("ExhaustCap", 0.065, 0.06, (ex - 0.12, ey - 0.12, 1.71), "dark", verts=8, bevel=0.0, parent=root)
    cyl("Filter", 0.08, 0.22, (ex + 0.12, ey - 0.12, 1.36), "orange", verts=8, bevel=0.015, parent=root)

    # Mast: two rails with yellow bracing, a sheave on top.
    mx, my = -0.26, 0.28
    for s in (-1, 1):
        box(f"MastRail{s}", (0.07, 0.07, 1.75), (mx + s * 0.1, my, 1.6), "green", 0.015, parent=root)
    for i in range(6):
        z = 0.85 + i * 0.27
        box(f"Brace{i}", (0.22, 0.04, 0.04), (mx, my, z), "yellow", 0.0, rot=(0, 0.6 if i % 2 else -0.6, 0), parent=root)
    box("MastFoot", (0.34, 0.3, 0.2), (mx, my, 0.83), "orange", 0.03, parent=root)
    cyl("Sheave", 0.11, 0.06, (mx, my, 2.5), "steel_light", rot=(0, PI / 2, 0), verts=10, bevel=0.01, parent=root)
    box("MastCap", (0.26, 0.16, 0.08), (mx, my, 2.5), "orange", 0.02, parent=root)
    box("MastLamp", (0.06, 0.06, 0.06), (mx, my, 2.58), "warn", 0.0, parent=root)

    # Boom down to the bore head, lifted by a hydraulic ram from the mast.
    by = 0.85
    tilt = -0.36
    box("Boom", (0.24, 1.12, 0.24), (mx, by, 0.9), "orange", 0.04, rot=(tilt, 0, 0), parent=root)
    along = (0, math.cos(tilt), math.sin(tilt))
    up = (0, -math.sin(tilt), math.cos(tilt))
    hazard("BoomHazardR", 0.7, 0.1, (mx + 0.121, by, 0.9), along, up, parent=root)
    hazard("BoomHazardL", 0.7, 0.1, (mx - 0.121, by, 0.9), (0, -along[1], -along[2]), up, parent=root)
    pipe("RamBarrel", [(mx, my + 0.08, 1.55), (mx, by + 0.15, 1.05)], 0.05, "green_dark", parent=root)
    pipe("RamRod", [(mx, by + 0.12, 1.07), (mx, by + 0.38, 0.92)], 0.025, "steel_light", parent=root)
    pipe("Hose", [(ex + 0.2, ey + 0.2, 1.12), (mx + 0.14, my, 1.1), (mx + 0.14, by + 0.3, 0.95), (mx + 0.12, 1.32, 0.78)], 0.025, "rubber", parent=root)
    cyl("Motor", 0.19, 0.34, (mx, 1.38, 0.72), "steel", rot=(PI / 2, 0, 0), verts=10, bevel=0.02, parent=root)
    tube("MotorBand", 0.205, 0.04, 0.06, (mx, 1.30, 0.72), "orange", rot=(PI / 2, 0, 0), verts=10, parent=root)
    for i in range(6):
        a = i * PI / 3
        box(f"MotorFin{i}", (0.03, 0.22, 0.05), (mx + math.cos(a) * 0.2, 1.4, 0.72 + math.sin(a) * 0.2), "dark", 0.0, rot=(0, -a, 0), parent=root)

    # The bit: a cutter wheel with orange carbide teeth and a tapered auger.
    spin = empty("SpinBit", (mx, 1.57, 0.72), parent=root)
    gear_y("Head", 0.27, 0.12, 10, (0, 0.0, 0), "steel_light", tooth_mat="orange", parent=spin)
    gear_y("Head2", 0.21, 0.1, 8, (0, 0.1, 0), "steel", tooth_mat="steel_light", parent=spin)
    cyl("Shaft", 0.06, 0.6, (0, 0.38, 0), "steel", rot=(PI / 2, 0, 0), verts=6, bevel=0.0, parent=spin)
    for i in range(24):
        t = i / 23
        a = i * 0.7
        r = 0.17 * (1 - t) + 0.06
        box(f"Flight{i}", (r, 0.035, 0.06), (math.cos(a) * r * 0.5, 0.16 + t * 0.5, math.sin(a) * r * 0.5), "steel_light", 0.0, rot=(0, -a, 0), parent=spin)
    cyl("Tip", 0.07, 0.16, (0, 0.74, 0), "orange", rot=(-PI / 2, 0, 0), verts=6, bevel=0.0, radius2=0.0, parent=spin)


    # Radiator fan behind a guard ring, turning while the rig works.
    tube("FanGuard", 0.17, 0.03, 0.06, (ex, ey - 0.3, 0.95), "dark", rot=(PI / 2, 0, 0), verts=12, parent=root)
    fan("Rad", 0.14, 5, turner("SpinFan", (ex, ey - 0.31, 0.95), "Y", root))
    kit.finish_model(root)
    kit.export("drill_rig")


# ---------------------------------------------------------------------------
# Shared machine plinth: a steel base plate with hazard corners and feet.


def _plinth(root, size=1.86, h=0.22):
    box("Plinth", (size, size, h), (0, 0, h / 2), "steel", 0.04, parent=root)
    box("PlinthTop", (size - 0.12, size - 0.12, 0.04), (0, 0, h + 0.01), "dark", 0.01, parent=root)
    for x in (-1, 1):
        for y in (-1, 1):
            box(f"Foot{x}{y}", (0.26, 0.26, h + 0.04), (x * (size / 2 - 0.1), y * (size / 2 - 0.1), (h + 0.04) / 2), "orange", 0.03, parent=root)
            bolts(f"FootBolt{x}{y}", [(x * (size / 2 - 0.1), y * (size / 2 - 0.1), h + 0.05)], 0.035, 0.03, axis="Z", parent=root)
    hazard("PlinthHazF", size - 0.6, 0.1, (0, size / 2 + 0.001, h / 2), (1, 0, 0), (0, 0, 1), parent=root)


# ---------------------------------------------------------------------------
# Smelter: a squat furnace with a glowing mouth, a pour spout and a stack.


def smelter():
    root = empty("Smelter")
    _plinth(root)
    # Firebox body in orange plate over a brick-lined lower half.
    box("Body", (1.5, 1.3, 1.1), (0, -0.08, 0.8), "green", 0.07, parent=root)
    box("Brick", (1.54, 1.34, 0.36), (0, -0.08, 0.44), "brick", 0.04, parent=root)
    for i in range(5):
        box(f"BrickLine{i}", (1.56, 1.36, 0.015), (0, -0.08, 0.3 + i * 0.07), "dark", 0.0, parent=root)
    for x in (-0.76, 0.76):
        for z in (0.55, 1.05):
            box(f"Strap{x}{z}", (0.03, 1.36, 0.08), (x, -0.08, z), "dark", 0.01, parent=root)
    box("Shoulder", (1.6, 1.4, 0.14), (0, -0.08, 1.4), "orange", 0.04, parent=root)
    box("Crown", (1.2, 1.0, 0.3), (0, -0.15, 1.6), "green_dark", 0.06, parent=root)
    bolts("CrownBolt", [(x, -0.66, 1.4) for x in (-0.6, -0.3, 0.0, 0.3, 0.6)], 0.03, 0.04, parent=root)

    # Furnace mouth on the front: glowing slot behind grate bars, under a hood.
    box("MouthFrame", (1.0, 0.1, 0.62), (0, 0.58, 0.82), "dark", 0.03, parent=root)
    box("Mouth", (0.82, 0.06, 0.44), (0, 0.62, 0.82), "furnace", 0.0, parent=root)
    for i in range(6):
        box(f"Grate{i}", (0.05, 0.06, 0.48), (-0.32 + i * 0.128, 0.66, 0.82), "dark", 0.0, parent=root)
    box("Hood", (1.12, 0.36, 0.12), (0, 0.7, 1.2), "green_dark", 0.03, rot=(-0.25, 0, 0), parent=root)
    # Pour spout and a crucible lip dripping molten metal below the mouth.
    box("Spout", (0.3, 0.36, 0.1), (0, 0.78, 0.48), "steel", 0.02, rot=(0.2, 0, 0), parent=root)
    box("SpoutGlow", (0.18, 0.3, 0.02), (0, 0.8, 0.53), "molten", 0.0, rot=(0.2, 0, 0), parent=root)
    for s in (-1, 1):
        box(f"SpoutCheek{s}", (0.04, 0.36, 0.1), (s * 0.13, 0.78, 0.55), "steel", 0.0, rot=(0.2, 0, 0), parent=root)

    # Stack on the back right, with a heat band and a spark arrester cap.
    cx, cy = 0.42, -0.42
    cyl("Stack", 0.2, 1.3, (cx, cy, 2.2), "steel", verts=10, bevel=0.0, parent=root)
    tube("StackBand", 0.22, 0.05, 0.12, (cx, cy, 2.0), "orange", verts=10, parent=root)
    tube("StackBand2", 0.22, 0.05, 0.08, (cx, cy, 2.6), "dark", verts=10, parent=root)
    cyl("StackGlow", 0.16, 0.05, (cx, cy, 2.86), "furnace", verts=10, bevel=0.0, parent=root)
    for i in range(4):
        a = i * PI / 2 + PI / 4
        box(f"CapLeg{i}", (0.03, 0.03, 0.2), (cx + math.cos(a) * 0.17, cy + math.sin(a) * 0.17, 2.94), "dark", 0.0, parent=root)
    cyl("Cap", 0.3, 0.12, (cx, cy, 3.08), "dark", verts=10, bevel=0.0, radius2=0.12, parent=root)

    # Ore intake chute at the back, side gauges, a pipe and a ladder.
    box("Intake", (0.66, 0.42, 0.42), (0, -0.92, 0.62), "green", 0.04, rot=(0.35, 0, 0), parent=root)
    box("IntakeMouth", (0.5, 0.1, 0.26), (0, -1.08, 0.72), "rubber", 0.0, rot=(0.35, 0, 0), parent=root)
    gauge("TempGauge", (0.77, 0.2, 1.1), parent=root, axis="X", radius=0.09)
    gauge("PressGauge", (0.77, -0.15, 1.1), parent=root, axis="X", radius=0.07)
    box("GaugePanel", (0.06, 0.66, 0.36), (0.75, 0.03, 1.1), "green_dark", 0.02, parent=root)
    slats("BlowerVent", (0.5, 0.06, 0.3), (-0.77, -0.08, 0.95), 4, rot=(0, 0, PI / 2), parent=root)
    pipe("AirPipe", [(-0.8, -0.5, 0.95), (-0.95, -0.5, 0.95), (-0.95, -0.5, 1.55), (-0.3, -0.5, 1.75)], 0.06, "steel", parent=root)
    ladder("Ladder", 1.4, (0.79, -0.55, 0.22), parent=root, width=0.3, rot=(0, 0, PI / 2))

    # Forced-air blower on the left, and a cowl turbine turning in the stack's draught.
    tube("BlowerCase", 0.26, 0.04, 0.12, (-0.84, -0.08, 0.95), "orange", rot=(0, PI / 2, 0), verts=12, parent=root)
    fan("Blower", 0.21, 6, turner("SpinBlower", (-0.86, -0.08, 0.95), "X", root))
    cowl = turner("TurnSlowCowl", (cx, cy, 2.95), "Z", root)
    for i in range(6):
        a = i * math.tau / 6
        box(f"Vane{i}", (0.05, 0.16, 0.18), (math.cos(a) * 0.22, 0, math.sin(a) * 0.22), "steel_light", 0.0, rot=(0, -a + 0.6, 0), parent=cowl)
    kit.finish_model(root)
    kit.export("smelter")


# ---------------------------------------------------------------------------
# Fabricator: a hydraulic press over a die, a flywheel behind, a console.


def fabricator():
    root = empty("Fabricator")
    _plinth(root)
    box("Bed", (1.4, 1.2, 0.5), (0, 0, 0.47), "green", 0.06, parent=root)
    hazard("BedHazard", 1.2, 0.12, (0, 0.601, 0.6), (1, 0, 0), (0, 0, 1), parent=root)
    box("Bolster", (1.0, 0.8, 0.1), (0, 0.05, 0.77), "steel", 0.02, parent=root)
    box("Die", (0.6, 0.5, 0.1), (0, 0.05, 0.87), "dark", 0.02, parent=root)
    box("DieSlot", (0.4, 0.3, 0.02), (0, 0.05, 0.93), "charge", 0.0, parent=root)

    # Frame: two heavy uprights and a crown beam, guide rods for the ram.
    for x in (-0.6, 0.6):
        box(f"Upright{x}", (0.22, 0.4, 1.35), (x, 0.0, 1.35), "orange", 0.04, parent=root)
        box(f"UprightInset{x}", (0.23, 0.2, 1.0), (x, 0.0, 1.3), "orange_dark", 0.01, parent=root)
        cyl(f"Guide{x}", 0.03, 1.0, (x * 0.62, 0.05, 1.4), "steel_light", verts=8, bevel=0.0, parent=root)
    box("Crown", (1.56, 0.52, 0.34), (0, 0.0, 2.08), "orange", 0.05, parent=root)
    hazard("CrownHazard", 1.2, 0.12, (0, 0.261, 2.08), (1, 0, 0), (0, 0, 1), parent=root)
    cyl("Cylinder", 0.17, 0.4, (0, 0.05, 2.38), "green_dark", verts=10, bevel=0.02, parent=root)
    cyl("CylinderCap", 0.2, 0.06, (0, 0.05, 2.6), "steel", verts=10, bevel=0.01, parent=root)
    cyl("RamRod", 0.07, 0.4, (0, 0.05, 1.75), "steel_light", verts=8, bevel=0.0, parent=root)
    box("Ram", (0.66, 0.5, 0.3), (0, 0.05, 1.45), "steel", 0.03, parent=root)
    box("RamGlow", (0.5, 0.04, 0.06), (0, 0.31, 1.38), "charge", 0.0, parent=root)
    box("Punch", (0.4, 0.3, 0.12), (0, 0.05, 1.25), "dark", 0.02, parent=root)

    # Output chute at the front.
    box("Chute", (0.6, 0.45, 0.06), (0, 0.85, 0.62), "steel", 0.02, rot=(-0.35, 0, 0), parent=root)
    for s in (-1, 1):
        box(f"ChuteSide{s}", (0.04, 0.45, 0.12), (s * 0.3, 0.85, 0.66), "green_dark", 0.0, rot=(-0.35, 0, 0), parent=root)

    # Flywheel at the back right with a belt down to a motor.
    fx, fy, fz = 0.5, -0.8, 1.2
    spin = empty("SpinFlywheel", (fx, fy, fz), parent=root)
    tube("Rim", 0.4, 0.08, 0.12, (0, 0, 0), "dark", rot=(PI / 2, 0, 0), verts=14, parent=spin)
    for i in range(4):
        box(f"Spoke{i}", (0.7, 0.06, 0.05), (0, 0, 0), "orange", 0.0, rot=(0, i * PI / 4, 0), parent=spin)
    cyl("FlyHub", 0.08, 0.16, (0, 0, 0), "steel_light", rot=(PI / 2, 0, 0), verts=8, bevel=0.0, parent=spin)
    box("Bearing", (0.18, 0.2, 0.5), (fx, fy + 0.06, fz - 0.33), "steel", 0.02, parent=root)
    box("Motor", (0.44, 0.4, 0.36), (-0.4, -0.72, 0.5), "green_dark", 0.04, parent=root)
    slats("MotorVent", (0.3, 0.04, 0.2), (-0.4, -0.93, 0.5), 3, rot=(0, 0, PI), parent=root)
    pipe("DriveBelt", [(-0.2, -0.85, 0.6), (fx - 0.1, -0.85, fz - 0.3), (fx + 0.05, -0.85, fz - 0.05)], 0.025, "rubber", parent=root)
    pipe("Hydraulic", [(-0.6, 0.2, 2.25), (-0.85, 0.2, 2.1), (-0.85, 0.2, 0.75), (-0.7, 0.3, 0.6)], 0.03, "rubber", parent=root)

    # Console on the left with a screen and buttons.
    box("ConsolePost", (0.1, 0.1, 0.6), (-0.82, 0.55, 0.55), "steel", 0.0, parent=root)
    box("Console", (0.12, 0.42, 0.3), (-0.84, 0.55, 0.95), "green_dark", 0.03, rot=(0, -0.35, 0), parent=root)
    box("Screen", (0.02, 0.3, 0.18), (-0.91, 0.55, 0.97), "screen", 0.0, rot=(0, -0.35, 0), parent=root)

    tube("MotorFanGuard", 0.13, 0.025, 0.05, (-0.4, -0.95, 0.5), "dark", rot=(PI / 2, 0, 0), verts=10, parent=root)
    fan("Motor", 0.1, 4, turner("SpinMotorFan", (-0.4, -0.96, 0.5), "Y", root))
    kit.finish_model(root)
    kit.export("fabricator")


# ---------------------------------------------------------------------------
# Assembler: a bench under a gantry, a robot arm turning over a glowing core.


def assembler():
    root = empty("Assembler")
    _plinth(root)
    box("Bench", (1.4, 1.2, 0.62), (0, -0.05, 0.53), "green", 0.06, parent=root)
    hazard("BenchHazard", 1.2, 0.1, (0, 0.551, 0.72), (1, 0, 0), (0, 0, 1), parent=root)
    slats("BenchVent", (0.6, 0.04, 0.22), (0, 0.56, 0.45), 4, axis="X", parent=root)
    box("Top", (1.5, 1.3, 0.08), (0, -0.05, 0.88), "steel", 0.02, parent=root)
    # Cradle holding the core being built, with a glowing ring.
    cyl("Cradle", 0.3, 0.12, (0, 0.05, 0.98), "dark", verts=10, bevel=0.02, parent=root)
    for i in range(3):
        a = i * math.tau / 3
        box(f"Clamp{i}", (0.06, 0.12, 0.22), (math.cos(a) * 0.27, 0.05 + math.sin(a) * 0.27, 1.12), "orange", 0.01, rot=(0, 0, a), parent=root)
    cyl("CoreTop", 0.16, 0.26, (0, 0.05, 1.37), "lamp", verts=6, radius2=0.0, bevel=0.0, parent=root)
    cyl("CoreBottom", 0.16, 0.2, (0, 0.05, 1.14), "lamp", verts=6, radius2=0.0, bevel=0.0, rot=(PI, 0, 0), parent=root)
    ring = turner("TurnSlowRing", (0, 0.05, 1.26), "Z", root)
    tube("CoreRing", 0.26, 0.03, 0.04, (0, 0, 0), "lamp", rot=(PI / 2, 0, 0), verts=12, parent=ring)
    for sx in (-1, 1):
        box(f"RingNode{sx}", (0.07, 0.07, 0.07), (sx * 0.26, 0, 0), "orange", 0.01, parent=ring)

    # Gantry straddling the bench, a trolley over the core.
    gy = 0.05
    for x in (-0.84, 0.84):
        box(f"Leg{x}", (0.14, 0.18, 2.0), (x, gy, 1.12), "orange", 0.02, parent=root)
        box(f"LegFoot{x}", (0.22, 0.5, 0.1), (x, gy, 0.3), "orange_dark", 0.02, parent=root)
        pipe(f"LegBrace{x}", [(x, gy - 0.22, 0.32), (x, gy, 0.9), (x, gy + 0.22, 0.32)], 0.025, "orange_dark", parent=root)
    box("Beam", (1.84, 0.26, 0.24), (0, gy, 2.2), "orange", 0.03, parent=root)
    hazard("BeamHazard", 1.4, 0.1, (0, gy + 0.131, 2.2), (1, 0, 0), (0, 0, 1), parent=root)
    hazard("BeamHazardB", 1.4, 0.1, (0, gy - 0.131, 2.2), (-1, 0, 0), (0, 0, 1), parent=root)
    box("Trolley", (0.4, 0.4, 0.2), (0, gy, 1.98), "green_dark", 0.03, parent=root)
    box("TrolleyLamp", (0.22, 0.03, 0.05), (0, gy + 0.21, 1.98), "lamp", 0.0, parent=root)
    pipe("Cable", [(0.84, gy - 0.12, 2.1), (0.95, gy - 0.12, 1.8), (0.95, gy - 0.12, 0.7), (0.7, gy - 0.3, 0.6)], 0.03, "rubber", parent=root)
    box("PowerBox", (0.3, 0.2, 0.36), (-0.55, -0.62, 1.1), "green_dark", 0.03, parent=root)
    box("PowerLamp", (0.06, 0.03, 0.06), (-0.55, -0.51, 1.2), "charge", 0.0, parent=root)

    # The arm hangs from the trolley and turns about the vertical, its tool
    # orbiting the core.
    spin = empty("SpinUpArm", (0, gy, 1.86), parent=root)
    cyl("Turret", 0.14, 0.12, (0, 0, 0), "steel", verts=8, bevel=0.02, parent=spin)
    cyl("Shoulder", 0.09, 0.2, (0, 0, -0.12), "orange", rot=(PI / 2, 0, 0), verts=8, bevel=0.01, parent=spin)
    pipe("UpperArm", [(0, 0, -0.12), (0.34, 0, -0.26)], 0.06, "green", parent=spin)
    cyl("Elbow", 0.08, 0.16, (0.34, 0, -0.26), "orange", rot=(PI / 2, 0, 0), verts=8, bevel=0.01, parent=spin)
    pipe("Forearm", [(0.34, 0, -0.26), (0.26, 0, -0.5)], 0.045, "green", parent=spin)
    cyl("Wrist", 0.05, 0.08, (0.26, 0, -0.52), "steel_light", verts=6, bevel=0.0, parent=spin)
    for s in (-1, 1):
        box(f"Finger{s}", (0.025, 0.03, 0.1), (0.26 + s * 0.04, 0, -0.6), "dark", 0.0, rot=(0, -s * 0.3, 0), parent=spin)
    box("Torch", (0.02, 0.02, 0.04), (0.26, 0, -0.66), "charge", 0.0, parent=spin)

    # Output chute at the front with a ready light.
    box("Chute", (0.6, 0.35, 0.25), (0, 0.78, 0.42), "green_dark", 0.03, parent=root)
    box("ChuteMouth", (0.44, 0.05, 0.14), (0, 0.96, 0.42), "rubber", 0.0, parent=root)
    box("Light", (0.26, 0.05, 0.08), (0, 0.96, 0.6), "charge", 0.0, parent=root)
    kit.finish_model(root)
    kit.export("assembler")


# ---------------------------------------------------------------------------
# Conveyor: one 2 m belt section along +Y. Ends meet the next section exactly.


def conveyor():
    root = empty("Conveyor")
    top = 0.40
    box("Belt", (0.74, 2.0, 0.06), (0, 0, top - 0.03), "rubber", 0.0, parent=root)
    for i in range(10):
        box(f"Cleat{i}", (0.7, 0.03, 0.02), (0, -0.9 + i * 0.2, top + 0.005), "dark", 0.0, parent=root)
    box("BeltUnder", (0.7, 2.0, 0.05), (0, 0, top - 0.2), "rubber", 0.0, parent=root)
    for side in (-1, 1):
        x = side * 0.42
        box(f"Rail{side}", (0.08, 2.0, 0.2), (x, 0, top - 0.05), "steel", 0.015, parent=root)
        box(f"RailLip{side}", (0.12, 2.0, 0.03), (x + side * 0.01, 0, top + 0.06), "orange", 0.008, parent=root)
        for i in range(5):
            y = -0.8 + i * 0.4
            cyl(f"RollerEnd{side}{i}", 0.045, 0.03, (x + side * 0.045, y, top - 0.07), "steel_light", rot=(0, PI / 2, 0), verts=6, bevel=0.0, parent=root)
        hazard(f"RailHazard{side}", 0.5, 0.08, (x + side * 0.041, 0.0, top - 0.06), (0, side, 0) if side > 0 else (0, -1, 0), (0, 0, 1), parent=root, stripe=0.12)
    for i in range(5):
        cyl(f"Roller{i}", 0.05, 0.8, (0, -0.8 + i * 0.4, top - 0.1), "steel", rot=(0, PI / 2, 0), verts=8, bevel=0.0, parent=root)
    # Stands: an A-frame under each end so a run of sections looks continuous.
    for y in (-0.6, 0.6):
        for side in (-1, 1):
            box(f"Leg{y}{side}", (0.07, 0.07, top - 0.16), (side * 0.38, y, (top - 0.16) / 2), "green", 0.01, parent=root)
            box(f"Foot{y}{side}", (0.16, 0.2, 0.04), (side * 0.38, y, 0.02), "green_dark", 0.01, parent=root)
        box(f"Cross{y}", (0.76, 0.05, 0.05), (0, y, 0.14), "green_dark", 0.0, parent=root)
    # Direction chevrons on the lip.
    for side in (-1, 1):
        prism(f"Arrow{side}", [(-0.06, -0.08), (0.06, -0.08), (0.0, 0.08)], 0.01, (side * 0.43, 0.55, top + 0.076), (1, 0, 0), (0, 1, 0), "yellow", parent=root)

    # The end rollers turn while the belt carries something: marked hub caps
    # outside the rails make it readable.
    for tag, y in (("A", -0.8), ("B", 0.8)):
        r = turner(f"SpinRoller{tag}", (0, y, top - 0.07), "X", root)
        for s in (-1, 1):
            cyl(f"Cap{tag}{s}", 0.065, 0.03, (0, s * 0.495, 0), "steel_light", rot=(PI / 2, 0, 0), verts=8, bevel=0.0, parent=r)
            box(f"CapMark{tag}{s}", (0.11, 0.012, 0.03), (0, s * 0.512, 0), "yellow", 0.0, parent=r)
    kit.finish_model(root)
    kit.export("conveyor")


# ---------------------------------------------------------------------------
# Lander: the craft the player arrived in, now the first base. Door at +Y.


def lander():
    root = empty("Lander")
    # Hull: an eight-sided capsule, white with a green crown and orange skirt.
    cyl("Skirt", 1.62, 0.45, (0, 0, 1.2), "orange", verts=8, bevel=0.05, rot=(0, 0, PI / 8), parent=root)
    cyl("SkirtLip", 1.7, 0.1, (0, 0, 0.98), "dark", verts=8, bevel=0.02, rot=(0, 0, PI / 8), parent=root)
    cyl("Hull", 1.55, 1.7, (0, 0, 2.27), "white", verts=8, radius2=1.15, bevel=0.06, rot=(0, 0, PI / 8), parent=root)
    cyl("Band", 1.43, 0.14, (0, 0, 2.6), "dark", verts=8, radius2=1.38, bevel=0.0, rot=(0, 0, PI / 8), parent=root)
    cyl("Crown", 1.15, 0.42, (0, 0, 3.33), "green", verts=8, radius2=0.78, bevel=0.05, rot=(0, 0, PI / 8), parent=root)
    cyl("Hatch", 0.6, 0.12, (0, 0, 3.6), "green_dark", verts=8, bevel=0.02, rot=(0, 0, PI / 8), parent=root)
    # Big painted number panel and hull seams.
    for i in range(8):
        a = i * PI / 4
        box(f"Seam{i}", (0.03, 0.02, 1.4), (math.cos(a) * 1.33, math.sin(a) * 1.33, 2.2), "steel", 0.0, rot=(0, -0.22, a), parent=root)
    # Windows round the upper hull, glowing.
    for i in range(5):
        a = PI / 2 + (i - 2) * PI / 4 + PI / 8
        if i == 2:
            continue
        box(f"Window{i}", (0.42, 0.06, 0.2), (math.cos(a) * 1.25, math.sin(a) * 1.25, 2.95), "lamp", 0.02, rot=(0.24, 0, a - PI / 2), parent=root)

    # Door and ramp at the front.
    box("DoorFrame", (1.0, 0.16, 1.25), (0, 1.38, 1.95), "dark", 0.04, rot=(-0.12, 0, 0), parent=root)
    box("Door", (0.8, 0.1, 1.05), (0, 1.44, 1.95), "green_dark", 0.03, rot=(-0.12, 0, 0), parent=root)
    box("DoorLight", (0.6, 0.05, 0.06), (0, 1.51, 2.6), "charge", 0.0, rot=(-0.12, 0, 0), parent=root)
    ramp_tilt = -0.6
    box("Ramp", (0.9, 1.5, 0.08), (0, 2.05, 0.66), "steel", 0.02, rot=(ramp_tilt, 0, 0), parent=root)
    hazard("RampHazardL", 1.3, 0.1, (-0.4, 2.05, 0.705), (0, math.cos(ramp_tilt), math.sin(ramp_tilt)), (1, 0, 0), parent=root)
    hazard("RampHazardR", 1.3, 0.1, (0.4, 2.05, 0.705), (0, math.cos(ramp_tilt), math.sin(ramp_tilt)), (1, 0, 0), parent=root)
    for i in range(6):
        t = -0.6 + i * 0.24
        box(f"RampRib{i}", (0.7, 0.04, 0.03), (0, 2.05 + t * math.cos(ramp_tilt), 0.66 + t * math.sin(ramp_tilt) + 0.05), "dark", 0.0, rot=(ramp_tilt, 0, 0), parent=root)

    # Landing legs: a strut, a knee ram and a broad foot, on the diagonals.
    for i in range(4):
        a = i * PI / 2 + PI / 4
        ca, sa = math.cos(a), math.sin(a)
        pipe(f"Strut{i}", [(ca * 1.3, sa * 1.3, 1.45), (ca * 2.0, sa * 2.0, 0.25)], 0.09, "steel", parent=root)
        pipe(f"Knee{i}", [(ca * 1.45, sa * 1.45, 0.95), (ca * 1.85, sa * 1.85, 0.55)], 0.05, "orange", parent=root)
        cyl(f"Foot{i}", 0.38, 0.12, (ca * 2.05, sa * 2.05, 0.06), "dark", verts=8, bevel=0.03, parent=root)
        cyl(f"FootCap{i}", 0.16, 0.12, (ca * 2.03, sa * 2.03, 0.2), "steel_light", verts=8, bevel=0.01, parent=root)
        # Engine bells under the skirt between the legs.
        b = a + PI / 4
        cyl(f"Bell{i}", 0.2, 0.32, (math.cos(b) * 0.9, math.sin(b) * 0.9, 0.82), "dark", verts=8, radius2=0.12, bevel=0.0, rot=(PI, 0, 0), parent=root)
        # RCS quads on the crown.
        box(f"Rcs{i}", (0.18, 0.18, 0.14), (ca * 1.12, sa * 1.12, 3.1), "steel", 0.02, rot=(0, 0, a), parent=root)

    # Mast with a dish and a beacon, a cargo pod on the side.
    cyl("Mast", 0.05, 1.3, (0.45, -0.25, 4.1), "steel", verts=6, bevel=0.0, parent=root)
    _dish("TurnSlowDish", (0.45, -0.25, 4.75), root, 0.45)
    cyl("BeaconPost", 0.04, 0.2, (-0.35, 0.2, 3.76), "steel", verts=6, bevel=0.0, parent=root)
    _beacon("TurnSlowBeacon", (-0.35, 0.2, 3.9), root, 0.11)
    box("Pod", (0.6, 0.8, 0.9), (-1.42, -0.4, 1.95), "orange", 0.06, rot=(0, 0, -0.35), parent=root)
    hazard("PodHazard", 0.6, 0.1, (-1.62, -0.33, 2.2), (math.cos(-0.35 + PI / 2), math.sin(-0.35 + PI / 2), 0), (0, 0, 1), parent=root)

    # Suit charger beside the door: a glowing socket on a dark plate.
    box("ChargerPlate", (0.4, 0.08, 0.5), (-0.85, 1.12, 1.9), "dark", 0.02, rot=(0, 0, -0.6), parent=root)
    cyl("Charger", 0.14, 0.1, (-0.88, 1.17, 1.95), "lamp", rot=(PI / 2, 0, -0.6), verts=8, bevel=0.0, parent=root)
    pipe("ChargerCable", [(-0.9, 1.14, 1.65), (-1.0, 1.25, 1.3), (-0.9, 1.6, 0.05)], 0.03, "rubber", parent=root)
    kit.finish_model(root)
    kit.export("lander")


# ---------------------------------------------------------------------------
# Hopper: an open ore bin on legs, like the one in the concept art.


def hopper():
    root = empty("Hopper")
    # Tapered bin, green, with an orange rim and ribbed sides.
    cyl("Bin", 1.28, 0.95, (0, 0, 1.0), "green", verts=4, radius2=0.92, rot=(0, 0, PI / 4), bevel=0.05, parent=root)
    box("Fill", (1.6, 1.6, 0.03), (0, 0, 1.485), "rubber", 0.0, parent=root)
    for side in (-1, 1):
        box(f"RimX{side}", (1.92, 0.18, 0.16), (0, side * 0.87, 1.5), "orange", 0.04, parent=root)
        box(f"RimY{side}", (0.18, 1.92, 0.16), (side * 0.87, 0, 1.5), "orange", 0.04, parent=root)
        for i in range(3):
            t = -0.5 + i * 0.5
            box(f"RibX{side}{i}", (0.06, 0.08, 0.9), (t, side * 0.8, 1.0), "green_dark", 0.01, rot=(side * 0.2, 0, 0), parent=root)
            box(f"RibY{side}{i}", (0.08, 0.06, 0.9), (side * 0.8, t, 1.0), "green_dark", 0.01, rot=(0, -side * 0.2, 0), parent=root)
    hazard("RimHazard", 1.3, 0.1, (0, 0.961, 1.5), (1, 0, 0), (0, 0, 1), parent=root)
    bolts("RimBolt", [(x, y, 1.59) for x in (-0.87, 0.87) for y in (-0.87, 0.87)], 0.04, 0.03, axis="Z", parent=root)
    for x in (-1, 1):
        for y in (-1, 1):
            box(f"Leg{x}{y}", (0.16, 0.16, 0.6), (x * 0.62, y * 0.62, 0.3), "steel", 0.02, parent=root)
            box(f"Pad{x}{y}", (0.28, 0.28, 0.05), (x * 0.62, y * 0.62, 0.025), "dark", 0.01, parent=root)
        pipe(f"LegBrace{x}", [(x * 0.62, -0.62, 0.1), (x * 0.62, 0, 0.45), (x * 0.62, 0.62, 0.1)], 0.03, "steel", parent=root)
    # Discharge chute at the front.
    box("Chute", (0.5, 0.42, 0.32), (0, 0.78, 0.42), "orange", 0.03, rot=(-0.2, 0, 0), parent=root)
    box("ChuteMouth", (0.38, 0.06, 0.2), (0, 0.99, 0.38), "rubber", 0.0, rot=(-0.2, 0, 0), parent=root)
    box("Gate", (0.06, 0.12, 0.3), (0.29, 0.8, 0.5), "dark", 0.01, parent=root)

    # A paddle shaft across the bin keeps the ore from bridging.
    for s in (-1, 1):
        box(f"Bearing{s}", (0.14, 0.2, 0.2), (s * 0.9, 0, 1.52), "steel", 0.02, parent=root)
    box("AgitatorMotor", (0.26, 0.3, 0.28), (1.08, 0, 1.52), "orange", 0.03, parent=root)
    ag = turner("TurnSlowAgitator", (0, 0, 1.5), "X", root)
    cyl("Shaft", 0.04, 1.7, (0, 0, 0), "steel_light", rot=(PI / 2, 0, 0), verts=8, bevel=0.0, parent=ag)
    for i in range(5):
        a = i * 1.3
        box(f"Paddle{i}", (0.06, 0.2, 0.34), (0, -0.56 + i * 0.28, 0), "steel", 0.01, rot=(0, a, 0), parent=ag)
    kit.finish_model(root)
    kit.export("hopper")


# ---------------------------------------------------------------------------
# Splitter and sorter share a belt cross on a plinth.


def _belt_hub(name):
    root = empty(name)
    box("Base", (1.7, 1.7, 0.26), (0, 0, 0.13), "steel", 0.03, parent=root)
    for x in (-1, 1):
        for y in (-1, 1):
            box(f"Corner{x}{y}", (0.36, 0.36, 0.32), (x * 0.67, y * 0.67, 0.16), "orange", 0.04, parent=root)
    box("Belt", (0.74, 2.0, 0.06), (0, 0, 0.39), "rubber", 0.0, parent=root)
    box("BeltX", (2.0, 0.74, 0.06), (0, 0, 0.39), "rubber", 0.0, parent=root)
    for s in (-1, 1):
        for i in range(2):
            d = 0.6 + i * 0.25
            box(f"CleatY{s}{i}", (0.7, 0.03, 0.02), (0, s * d, 0.425), "dark", 0.0, parent=root)
            box(f"CleatX{s}{i}", (0.03, 0.7, 0.02), (s * d, 0, 0.425), "dark", 0.0, parent=root)
    for x in (-1, 1):
        for y in (-1, 1):
            box(f"Guide{x}{y}", (0.6, 0.06, 0.1), (x * 0.69, y * 0.4, 0.45), "steel", 0.01, parent=root)
            box(f"GuideB{x}{y}", (0.06, 0.6, 0.1), (x * 0.4, y * 0.69, 0.45), "steel", 0.01, parent=root)
    return root


def splitter():
    """Takes items in at the back (-Y) and deals them out front, left and right."""
    root = _belt_hub("Splitter")
    cyl("Hub", 0.36, 0.18, (0, 0, 0.5), "orange", verts=8, bevel=0.03, parent=root)
    cyl("HubRing", 0.4, 0.06, (0, 0, 0.42), "dark", verts=8, bevel=0.0, parent=root)
    spin = empty("SpinUpRotor", (0, 0, 0.66), parent=root)
    cyl("RotorHub", 0.12, 0.12, (0, 0, 0.0), "steel_light", verts=6, bevel=0.01, parent=spin)
    for i in range(3):
        a = i * math.tau / 3
        box(f"Paddle{i}", (0.46, 0.06, 0.16), (math.cos(a) * 0.25, math.sin(a) * 0.25, 0), "yellow", 0.01, rot=(0, 0, a), parent=spin)
    for name, loc, rot in (("ArrowF", (0, 0.78, 0.43), 0), ("ArrowL", (-0.78, 0, 0.43), PI / 2), ("ArrowR", (0.78, 0, 0.43), -PI / 2)):
        prism(name, [(-0.09, -0.09), (0.09, -0.09), (0.0, 0.1)], 0.012, loc, (math.cos(rot), math.sin(rot), 0), (-math.sin(rot), math.cos(rot), 0), "yellow", parent=root)

    # A drive motor on one corner with a belt guard to the rotor hub.
    box("Drive", (0.3, 0.3, 0.3), (0.67, -0.67, 0.44), "green", 0.03, parent=root)
    slats("DriveVent", (0.2, 0.03, 0.16), (0.67, -0.83, 0.44), 3, rot=(0, 0, PI), parent=root)
    box("BeltGuard", (0.14, 0.7, 0.06), (0.36, -0.36, 0.5), "orange_dark", 0.02, rot=(0, 0, PI / 4), parent=root)
    box("DriveLamp", (0.06, 0.06, 0.04), (0.67, -0.67, 0.61), "charge", 0.0, parent=root)
    kit.finish_model(root)
    kit.export("splitter")


def sorter():
    """A scanner arch: the filtered item goes out the front, the rest out the sides."""
    root = _belt_hub("Sorter")
    ay = -0.3
    for x in (-0.6, 0.6):
        box(f"Post{x}", (0.16, 0.2, 1.2), (x, ay, 0.9), "green", 0.025, parent=root)
        box(f"PostCap{x}", (0.22, 0.26, 0.08), (x, ay, 0.34), "orange", 0.02, parent=root)
    box("Arch", (1.38, 0.26, 0.24), (0, ay, 1.54), "green", 0.04, parent=root)
    hazard("ArchHazard", 1.0, 0.1, (0, ay + 0.131, 1.54), (1, 0, 0), (0, 0, 1), parent=root)
    box("Scanner", (0.56, 0.34, 0.16), (0, ay, 1.36), "dark", 0.03, parent=root)
    box("Lens", (0.4, 0.04, 0.06), (0, ay + 0.17, 1.34), "lamp", 0.0, parent=root)
    for x in (-0.51, 0.51):
        box(f"ScanStrip{x}", (0.03, 0.03, 0.8), (x, ay + 0.1, 0.9), "lamp", 0.0, parent=root)
    cyl("LampSocket", 0.12, 0.08, (0, ay, 1.69), "dark", verts=8, bevel=0.01, parent=root)
    prism("ArrowF", [(-0.09, -0.09), (0.09, -0.09), (0.0, 0.1)], 0.012, (0, 0.78, 0.43), (1, 0, 0), (0, 1, 0), "charge", parent=root)
    for name, loc, rot in (("ArrowL", (-0.78, 0, 0.43), PI / 2), ("ArrowR", (0.78, 0, 0.43), -PI / 2)):
        prism(name, [(-0.09, -0.09), (0.09, -0.09), (0.0, 0.1)], 0.012, loc, (math.cos(rot), math.sin(rot), 0), (-math.sin(rot), math.cos(rot), 0), "orange", parent=root)

    # A scanner head under the arch spins while it reads an item.
    scan = turner("SpinScanner", (0, ay, 1.24), "Z", root)
    cyl("ScanDisc", 0.2, 0.06, (0, 0, 0), "steel", rot=(PI / 2, 0, 0), verts=10, bevel=0.01, parent=scan)
    for sx in (-1, 1):
        box(f"ScanEye{sx}", (0.08, 0.05, 0.08), (sx * 0.13, -0.04, 0), "lamp", 0.0, parent=scan)
    box("ScanBar", (0.36, 0.03, 0.05), (0, -0.03, 0), "orange", 0.0, parent=scan)
    kit.finish_model(root)
    kit.export("sorter")


# ---------------------------------------------------------------------------
# Launch pad (2 x 2 cells) and its cargo rocket.


def launch_pad():
    root = empty("LaunchPad")
    box("Pad", (3.86, 3.86, 0.3), (0, 0, 0.15), "steel", 0.06, parent=root)
    box("Deck", (3.5, 3.5, 0.06), (0, 0, 0.32), "dark", 0.02, parent=root)
    tube("Ring", 1.3, 0.12, 0.03, (0, 0, 0.36), "yellow", verts=16, parent=root)
    cyl("Flame", 0.9, 0.02, (0, 0, 0.355), "rubber", verts=16, bevel=0.0, parent=root)
    for i in range(16):
        a = i * math.tau / 16
        box(f"Grate{i}", (0.05, 0.8, 0.02), (math.cos(a) * 0.45, math.sin(a) * 0.45, 0.37), "steel", 0.0, rot=(0, 0, a + PI / 2), parent=root)
    for x in (-1, 1):
        for y in (-1, 1):
            hazard(f"Corner{x}{y}", 0.9, 0.16, (x * 1.5, y * 1.5, 0.355), (1, 0, 0), (0, 1, 0), parent=root)
            box(f"Light{x}{y}", (0.12, 0.12, 0.06), (x * 1.82, y * 1.82, 0.36), "warn", 0.01, parent=root)
    # Service tower with arms and a beacon, cables to the pad.
    tx, ty = 1.55, -1.55
    for dx in (-0.16, 0.16):
        for dy in (-0.16, 0.16):
            box(f"TowerRail{dx}{dy}", (0.08, 0.08, 5.0), (tx + dx, ty + dy, 2.8), "green", 0.015, parent=root)
    for i in range(10):
        z = 0.6 + i * 0.48
        box(f"TowerBrace{i}a", (0.32, 0.04, 0.04), (tx, ty - 0.16, z), "yellow", 0.0, rot=(0, 0.7 if i % 2 else -0.7, 0), parent=root)
        box(f"TowerBrace{i}b", (0.04, 0.32, 0.04), (tx + 0.16, ty, z), "yellow", 0.0, rot=(0.7 if i % 2 else -0.7, 0, 0), parent=root)
    for z in (1.6, 3.2, 4.6):
        box(f"Arm{z}", (1.0, 0.16, 0.16), (tx - 0.5, ty + 0.5, z), "orange", 0.03, rot=(0, 0, -PI / 4), parent=root)
        box(f"Clamp{z}", (0.12, 0.22, 0.26), (tx - 0.86, ty + 0.86, z), "dark", 0.02, rot=(0, 0, -PI / 4), parent=root)
    box("TowerTop", (0.5, 0.5, 0.12), (tx, ty, 5.32), "orange", 0.02, parent=root)
    _beacon("TurnSlowBeacon", (tx, ty, 5.46), root, 0.12)
    # Fuel and charge port on the opposite corner.
    box("Port", (0.7, 0.5, 0.6), (-1.5, 1.55, 0.62), "orange", 0.05, parent=root)
    box("PortLamp", (0.3, 0.04, 0.08), (-1.5, 1.81, 0.75), "lamp", 0.0, parent=root)
    cyl("Tank", 0.24, 0.7, (-1.5, 1.2, 0.62), "white", rot=(0, PI / 2, 0), verts=10, bevel=0.03, parent=root)
    pipe("FuelLine", [(-1.15, 1.2, 0.62), (-0.9, 0.9, 0.4), (-0.6, 0.6, 0.4)], 0.04, "rubber", parent=root)

    cyl("DishPost", 0.05, 0.4, (-1.5, 1.55, 1.1), "steel", verts=8, bevel=0.0, parent=root)
    _dish("TurnSlowDish", (-1.5, 1.55, 1.3), root, 0.34)
    kit.finish_model(root)
    kit.export("launch_pad")


def rocket():
    """Cargo rocket, about 5 m tall, nose up."""
    root = empty("Rocket")
    cyl("Body", 0.55, 3.1, (0, 0, 2.05), "white", verts=12, bevel=0.03, parent=root)
    tube("BandLow", 0.57, 0.04, 0.22, (0, 0, 1.0), "orange", verts=12, parent=root)
    tube("BandMid", 0.57, 0.04, 0.3, (0, 0, 2.9), "dark", verts=12, parent=root)
    cyl("Nose", 0.55, 1.4, (0, 0, 4.3), "orange", verts=12, radius2=0.06, bevel=0.02, parent=root)
    cyl("NoseTip", 0.08, 0.2, (0, 0, 5.05), "dark", verts=8, radius2=0.0, bevel=0.0, parent=root)
    for i in range(12):
        a = i * math.tau / 12
        box(f"Panel{i}", (0.02, 0.02, 1.6), (math.cos(a) * 0.55, math.sin(a) * 0.55, 1.9), "steel", 0.0, rot=(0, 0, a), parent=root)
    box("Hatch", (0.36, 0.06, 0.5), (0, 0.55, 2.2), "steel", 0.02, parent=root)
    cyl("Window", 0.13, 0.06, (0, 0.55, 3.35), "lamp", rot=(PI / 2, 0, 0), verts=8, bevel=0.0, parent=root)
    hazard("Hazard", 0.6, 0.12, (0, 0.552, 1.4), (1, 0, 0), (0, 0, 1), parent=root)
    cyl("Engine", 0.32, 0.5, (0, 0, 0.3), "dark", verts=10, radius2=0.46, bevel=0.0, rot=(0, 0, 0), parent=root)
    cyl("EngineGlow", 0.28, 0.02, (0, 0, 0.06), "furnace", verts=10, bevel=0.0, parent=root)
    for i in range(4):
        a = i * PI / 2 + PI / 4
        prism(f"Fin{i}", [(0.0, 0.0), (0.55, -0.1), (0.55, 0.5), (0.0, 1.3)], 0.08, (math.cos(a) * 0.5, math.sin(a) * 0.5, 0.25), (math.cos(a), math.sin(a), 0), (0, 0, 1), "green", bevel=0.02, parent=root)

    # Rivet rings, RCS pods, an umbilical socket, a raceway and engine plumbing.
    for z in (0.75, 1.7, 2.65, 3.4):
        def rivet(i, a, z=z):
            cyl(f"Rivet{z}{i}", 0.018, 0.02, (math.cos(a) * 0.555, math.sin(a) * 0.555, z), "steel_light", rot=(0, PI / 2, a), verts=6, bevel=0.0, parent=root)
        radial(16, rivet)
    for i in range(4):
        a = i * PI / 2
        box(f"Rcs{i}", (0.14, 0.2, 0.16), (math.cos(a) * 0.6, math.sin(a) * 0.6, 3.2), "dark", 0.02, rot=(0, 0, a + PI / 2), parent=root)
        cyl(f"RcsJet{i}", 0.03, 0.06, (math.cos(a) * 0.69, math.sin(a) * 0.69, 3.2), "steel_light", rot=(0, PI / 2, a), verts=6, bevel=0.0, parent=root)
        b = a + PI / 4
        pipe(f"FeedLine{i}", [(math.cos(b) * 0.5, math.sin(b) * 0.5, 0.75), (math.cos(b) * 0.44, math.sin(b) * 0.44, 0.5), (math.cos(b) * 0.3, math.sin(b) * 0.3, 0.42)], 0.025, "steel", parent=root)
    box("Raceway", (0.1, 0.06, 2.2), (-0.4, -0.4, 2.0), "steel", 0.015, rot=(0, 0, PI / 4), parent=root)
    box("Umbilical", (0.2, 0.08, 0.26), (0.4, -0.4, 1.3), "dark", 0.02, rot=(0, 0, -PI / 4), parent=root)
    box("UmbilicalLamp", (0.08, 0.03, 0.06), (0.44, -0.44, 1.36), "charge", 0.0, rot=(0, 0, -PI / 4), parent=root)
    tube("EngineRing", 0.47, 0.04, 0.06, (0, 0, 0.1), "steel", verts=10, parent=root)
    kit.finish_model(root)
    kit.export("rocket")


# ---------------------------------------------------------------------------
# Power: solar array, lumen generator, battery.


def solar_array():
    """A tilted panel on a post, facing +Y."""
    root = empty("SolarArray")
    box("Base", (0.9, 0.9, 0.22), (0, 0, 0.11), "steel", 0.04, parent=root)
    for x in (-1, 1):
        for y in (-1, 1):
            box(f"Foot{x}{y}", (0.2, 0.2, 0.26), (x * 0.38, y * 0.38, 0.13), "orange", 0.02, parent=root)
    cyl("Post", 0.1, 1.2, (0, 0, 0.8), "green", verts=8, bevel=0.01, parent=root)
    box("Slew", (0.34, 0.34, 0.16), (0, 0, 1.44), "green_dark", 0.03, parent=root)
    box("Hinge", (0.6, 0.18, 0.16), (0, 0, 1.56), "orange", 0.03, parent=root)
    pipe("Actuator", [(0, -0.08, 1.0), (0, -0.25, 1.74)], 0.03, "steel_light", parent=root)
    tilt = -0.55
    ct, st = math.cos(tilt), math.sin(tilt)
    u, v = (1, 0, 0), (0, ct, st)

    def at(a, b, h=0.0):
        return (a, b * ct - h * st, 1.66 + b * st + h * ct)

    box("Frame", (1.96, 1.36, 0.08), at(0, 0), "steel_light", 0.02, rot=(tilt, 0, 0), parent=root)
    box("Back", (1.7, 1.1, 0.06), at(0, 0, -0.07), "dark", 0.01, rot=(tilt, 0, 0), parent=root)
    for i in range(4):
        for j in range(3):
            box(f"Cell{i}{j}", (0.43, 0.38, 0.03), at(-0.69 + i * 0.46, -0.42 + j * 0.42, 0.045), "panel", 0.0, rot=(tilt, 0, 0), parent=root)
    box("Junction", (0.24, 0.1, 0.14), at(0.75, -0.62, 0.06), "orange", 0.01, rot=(tilt, 0, 0), parent=root)
    pipe("Cable", [(0.1, 0, 1.5), (0.12, 0.05, 0.4), (0.3, 0.3, 0.22)], 0.025, "rubber", parent=root)

    # Weather mast with a spinning anemometer: the array stows in storms.
    cyl("WindPost", 0.025, 0.7, (0.34, -0.34, 0.55), "steel", verts=6, bevel=0.0, parent=root)
    wind = turner("TurnWind", (0.34, -0.34, 0.92), "Z", root)
    cyl("WindHub", 0.04, 0.05, (0, 0, 0), "dark", rot=(PI / 2, 0, 0), verts=6, bevel=0.0, parent=wind)
    for i in range(3):
        a = i * math.tau / 3
        box(f"WindArm{i}", (0.2, 0.015, 0.015), (math.cos(a) * 0.1, 0, math.sin(a) * 0.1), "steel_light", 0.0, rot=(0, -a, 0), parent=wind)
        box(f"WindCup{i}", (0.07, 0.07, 0.07), (math.cos(a) * 0.21, 0, math.sin(a) * 0.21), "orange", 0.015, rot=(0, -a, 0), parent=wind)
    kit.finish_model(root)
    kit.export("solar_array")


def lumen_generator():
    """A squat reactor with a glowing violet core and a fan on top."""
    root = empty("LumenGenerator")
    _plinth(root)
    cyl("Body", 0.78, 1.3, (0, 0, 0.93), "green", verts=10, bevel=0.04, parent=root)
    tube("BodyBand", 0.8, 0.06, 0.12, (0, 0, 0.5), "dark", verts=10, parent=root)
    # The core: a tall violet window in a frame, open toward the front.
    box("CoreFrame", (0.7, 0.3, 1.0), (0, 0.66, 0.95), "dark", 0.04, parent=root)
    box("Core", (0.5, 0.2, 0.82), (0, 0.74, 0.95), "lumen", 0.0, parent=root)
    for i in range(4):
        box(f"CoreBar{i}", (0.04, 0.06, 0.86), (-0.18 + i * 0.12, 0.82, 0.95), "steel", 0.0, parent=root)
    cyl("Cap", 0.92, 0.2, (0, 0, 1.68), "orange", verts=10, bevel=0.04, parent=root)
    tube("FanShroud", 0.62, 0.06, 0.22, (0, 0, 1.88), "dark", verts=12, parent=root)
    # Cooling fins round the body.
    for i in range(6):
        a = i * math.tau / 6 + PI / 6
        if abs(math.sin(a) - 1) < 0.2:
            continue
        box(f"Fin{i}", (0.1, 0.32, 1.1), (math.cos(a) * 0.86, math.sin(a) * 0.86, 0.95), "steel_light", 0.02, rot=(0, 0, a + PI / 2), parent=root)
    spin = empty("SpinUpFan", (0, 0, 1.88), parent=root)
    cyl("FanHub", 0.12, 0.14, (0, 0, 0), "steel_light", verts=6, bevel=0.01, parent=spin)
    for i in range(5):
        a = i * math.tau / 5
        box(f"Blade{i}", (0.42, 0.14, 0.03), (math.cos(a) * 0.3, math.sin(a) * 0.3, 0.0), "dark", 0.008, rot=(0.35, 0, a), parent=spin)
    # Fuel hopper at the back.
    box("Feed", (0.6, 0.5, 0.4), (0, -0.88, 0.62), "orange", 0.03, rot=(0.2, 0, 0), parent=root)
    box("FeedMouth", (0.46, 0.08, 0.26), (0, -1.08, 0.68), "rubber", 0.0, rot=(0.2, 0, 0), parent=root)
    gauge("Gauge", (0.62, 0.48, 1.2), parent=root, axis="Y", radius=0.08)
    kit.finish_model(root)
    kit.export("lumen_generator")


def burner_generator():
    """A little steam set: a brick firebox under a boiler drum, a tall stack,
    and a flywheel driving a dynamo. Burns cinderite; the mouth glows when lit."""
    root = empty("BurnerGenerator")
    _plinth(root)
    # Brick firebox on the front half, with a glowing mouth behind a grate.
    box("Firebox", (1.24, 0.8, 0.78), (0, 0.32, 0.61), "brick", 0.04, parent=root)
    for i in range(4):
        box(f"FireboxLine{i}", (1.26, 0.82, 0.015), (0, 0.32, 0.36 + i * 0.17), "dark", 0.0, parent=root)
    box("FireboxTop", (1.32, 0.88, 0.08), (0, 0.32, 1.02), "steel", 0.02, parent=root)
    box("MouthFrame", (0.78, 0.08, 0.5), (0, 0.74, 0.6), "dark", 0.03, parent=root)
    box("Mouth", (0.6, 0.05, 0.34), (0, 0.77, 0.6), "furnace", 0.0, parent=root)
    for i in range(5):
        box(f"Grate{i}", (0.045, 0.05, 0.38), (-0.24 + i * 0.12, 0.8, 0.6), "dark", 0.0, parent=root)
    box("Ashpan", (0.7, 0.18, 0.1), (0, 0.8, 0.3), "steel", 0.02, parent=root)
    box("DoorHinge", (0.06, 0.06, 0.46), (0.42, 0.8, 0.6), "steel_light", 0.0, parent=root)

    # Boiler drum lying front to back, with banded seams, a steam dome and a valve.
    cyl("Drum", 0.46, 1.5, (0, -0.12, 1.5), "green", rot=(PI / 2, 0, 0), verts=12, bevel=0.03, parent=root)
    for y in (-0.72, -0.12, 0.48):
        tube(f"DrumBand{y}", 0.48, 0.05, 0.1, (0, y, 1.5), "orange", rot=(PI / 2, 0, 0), verts=12, parent=root)
    cyl("DrumEndF", 0.38, 0.06, (0, 0.64, 1.5), "dark", rot=(PI / 2, 0, 0), verts=12, bevel=0.0, parent=root)
    bolts("DrumEndBolts", [(math.cos(a) * 0.3, 0.68, 1.5 + math.sin(a) * 0.3) for a in [i * math.tau / 8 for i in range(8)]], 0.03, 0.03, parent=root)
    for x in (-0.4, 0.4):
        box(f"Saddle{x}", (0.16, 1.2, 0.36), (x, -0.12, 1.12), "steel", 0.02, parent=root)
    cyl("Dome", 0.17, 0.26, (0, 0.3, 2.02), "orange", verts=10, bevel=0.03, parent=root)
    cyl("DomeCap", 0.2, 0.06, (0, 0.3, 2.17), "dark", verts=10, bevel=0.0, parent=root)
    cyl("Valve", 0.05, 0.2, (0.24, -0.5, 2.0), "steel_light", verts=6, bevel=0.0, parent=root)
    box("ValveLever", (0.32, 0.03, 0.03), (0.32, -0.5, 2.1), "warn", 0.0, parent=root)
    gauge("SteamGauge", (-0.3, 0.6, 1.86), parent=root, axis="Y", radius=0.09)
    pipe("GaugePipe", [(-0.3, 0.52, 1.78), (-0.3, 0.42, 1.9)], 0.02, "steel_light", parent=root)

    # Tall stack off the back of the drum, banded, with a spark cap.
    sx, sy = 0.0, -0.62
    cyl("Stack", 0.17, 1.2, (sx, sy, 2.4), "steel", verts=10, bevel=0.0, parent=root)
    tube("StackBand", 0.19, 0.05, 0.12, (sx, sy, 2.1), "orange", verts=10, parent=root)
    tube("StackBand2", 0.19, 0.05, 0.08, (sx, sy, 2.75), "dark", verts=10, parent=root)
    cyl("StackLip", 0.21, 0.06, (sx, sy, 3.0), "dark", verts=10, bevel=0.0, parent=root)
    cyl("StackGlow", 0.13, 0.04, (sx, sy, 3.02), "furnace", verts=10, bevel=0.0, parent=root)

    # Drive: a flywheel on the left and a dynamo on the right, on one shaft
    # under the drum, with a steam cylinder pushing a crank.
    cyl("Shaft", 0.06, 1.7, (0, -0.55, 0.62), "steel_light", rot=(0, PI / 2, 0), verts=8, bevel=0.0, parent=root)
    for x in (-0.62, 0.55):
        box(f"Bearing{x}", (0.14, 0.24, 0.5), (x, -0.55, 0.45), "steel", 0.02, parent=root)
    fly = turner("SpinFlywheel", (-0.82, -0.55, 0.66), "X", root)
    tube("FlyRim", 0.42, 0.08, 0.12, (0, 0, 0), "dark", rot=(PI / 2, 0, 0), verts=16, parent=fly)
    cyl("FlyHub", 0.1, 0.16, (0, 0, 0), "steel_light", rot=(PI / 2, 0, 0), verts=8, bevel=0.0, parent=fly)
    for i in range(6):
        a = i * math.tau / 6
        box(f"Spoke{i}", (0.05, 0.05, 0.36), (math.cos(a) * 0.18, 0, math.sin(a) * 0.18), "steel", 0.0, rot=(0, -a + PI / 2, 0), parent=fly)
    box("FlyMark", (0.08, 0.13, 0.06), (0.36, 0, 0), "orange", 0.0, parent=fly)
    cyl("Dynamo", 0.3, 0.5, (0.72, -0.4, 0.7), "steel", rot=(0, PI / 2, 0), verts=12, bevel=0.03, parent=root)
    for x in (0.56, 0.88):
        tube(f"DynamoBand{x}", 0.31, 0.04, 0.06, (x, -0.4, 0.7), "orange_dark", rot=(0, PI / 2, 0), verts=12, parent=root)
    slats("DynamoVent", (0.3, 0.05, 0.22), (0.72, -0.08, 0.72), 4, parent=root)
    box("TermBox", (0.22, 0.18, 0.16), (0.72, -0.4, 1.06), "dark", 0.02, parent=root)
    pipe("Cable", [(0.72, -0.32, 1.12), (0.72, -0.1, 1.24), (0.86, 0.3, 1.24), (0.86, 0.7, 0.3)], 0.035, "rubber", parent=root)
    cyl("SteamCyl", 0.12, 0.5, (-0.6, -0.12, 0.96), "orange", rot=(PI / 2, 0, 0), verts=10, bevel=0.02, parent=root)
    pipe("SteamFeed", [(-0.42, -0.12, 1.3), (-0.6, -0.12, 1.3), (-0.6, -0.12, 1.1)], 0.04, "steel", parent=root)

    # Fuel hopper on the back, tipped toward the firebox.
    box("Feed", (0.56, 0.44, 0.36), (0, -0.92, 0.6), "orange", 0.03, rot=(0.25, 0, 0), parent=root)
    box("FeedMouth", (0.44, 0.08, 0.22), (0, -1.1, 0.66), "rubber", 0.0, rot=(0.25, 0, 0), parent=root)
    hazard("FeedHaz", 0.4, 0.08, (0, -1.135, 0.48), (1, 0, 0), (0, 0, 1), parent=root, stripe=0.08)
    kit.finish_model(root)
    kit.export("burner_generator")


def battery():
    """A rack of three cells with charge lamps and bus bars."""
    root = empty("Battery")
    box("Base", (1.8, 1.4, 0.2), (0, 0, 0.1), "steel", 0.03, parent=root)
    hazard("BaseHazard", 1.4, 0.1, (0, 0.701, 0.1), (1, 0, 0), (0, 0, 1), parent=root)
    for i in range(3):
        x = -0.56 + i * 0.56
        box(f"Cell{i}", (0.46, 1.1, 1.1), (x, 0, 0.77), "green", 0.05, parent=root)
        box(f"CellCap{i}", (0.5, 1.14, 0.1), (x, 0, 1.36), "dark", 0.02, parent=root)
        for z in (0.45, 1.05):
            box(f"CellRib{i}{z}", (0.48, 1.12, 0.04), (x, 0, z), "orange", 0.0, parent=root)
        box(f"Gauge{i}", (0.2, 0.04, 0.5), (x, 0.56, 0.8), "dark", 0.01, parent=root)
        box(f"Lamp{i}", (0.12, 0.05, 0.3), (x, 0.57, 0.75), "charge", 0.0, parent=root)
        cyl(f"Pos{i}", 0.06, 0.14, (x - 0.1, 0.3, 1.46), "warn", verts=6, bevel=0.0, parent=root)
        cyl(f"Neg{i}", 0.06, 0.14, (x + 0.1, 0.3, 1.46), "steel_light", verts=6, bevel=0.0, parent=root)
    box("BusBar", (1.5, 0.08, 0.04), (0, 0.3, 1.54), "steel_light", 0.0, parent=root)
    pipe("Lead", [(0.75, 0.3, 1.52), (0.88, 0.3, 1.3), (0.88, 0.3, 0.3), (0.7, 0.4, 0.22)], 0.03, "rubber", parent=root)

    # Cooling fans on both ends of the rack, on one shaft line.
    fans = turner("TurnFans", (0, 0, 0.8), "X", root)
    for s in (-1, 1):
        tube(f"FanCase{s}", 0.3, 0.04, 0.08, (s * 0.83, 0, 0.8), "dark", rot=(0, PI / 2, 0), verts=12, parent=root)
        fan(f"Cool{s}", 0.25, 5, empty(f"FanMount{s}", (0, s * 0.84, 0), fans))
    kit.finish_model(root)
    kit.export("battery")



# ---------------------------------------------------------------------------
# Props


def hand_drill():
    """First-person rotary rock breaker, as in the concept art: a chunky green
    housing with a vented top cover, an orange D-handle and pistol grip at the
    back, a side handle at the front, a stacked toothed drum bit, hoses
    trailing down, hazard decals, and gloved hands with orange cuffs."""
    top = empty("HandDrill")
    # Everything hangs off a pose that pushes the tool forward and turns the
    # bit in toward the middle of the screen, so it sits in frame like the
    # concept art without changing the viewmodel placement in player.gd.
    root = empty("Pose", (0.03, 0.2, -0.03), parent=top, rot=(0.05, 0.0, 0.22))
    # Housing.
    box("Housing", (0.19, 0.40, 0.19), (0, -0.02, 0), "green", 0.035, parent=root)
    box("Belly", (0.15, 0.30, 0.07), (0, 0.0, -0.12), "green_dark", 0.025, parent=root)
    box("SeamR", (0.005, 0.36, 0.012), (0.096, -0.02, -0.03), "dark", 0.0, parent=root)
    box("SeamL", (0.005, 0.36, 0.012), (-0.096, -0.02, -0.03), "dark", 0.0, parent=root)
    # Top battery cover with a ribbed grill.
    box("Cover", (0.15, 0.24, 0.05), (0, -0.05, 0.115), "green", 0.02, parent=root)
    box("GrillWell", (0.12, 0.19, 0.012), (0, -0.05, 0.141), "rubber", 0.0, parent=root)
    for i in range(6):
        box(f"Grill{i}", (0.11, 0.014, 0.02), (0, -0.13 + i * 0.032, 0.145), "dark", 0.0, parent=root)
    bolts("CoverBolt", [(x, y, 0.142) for x in (-0.065, 0.065) for y in (-0.16, 0.06)], 0.008, 0.01, axis="Z", parent=root)
    # Hazard band and a warning triangle on each side.
    for side in (-1, 1):
        u = (0, side, 0)
        hazard(f"Haz{side}", 0.13, 0.035, (side * 0.0951, 0.1, 0.06), u, (0, 0, 1), parent=root, stripe=0.04, thickness=0.004)
        prism(f"Warn{side}", [(-0.035, -0.03), (0.035, -0.03), (0.0, 0.032)], 0.004, (side * 0.0951, -0.1, -0.02), u, (0, 0, 1), "yellow", parent=root)
        box(f"WarnMark{side}", (0.006, 0.006, 0.026), (side * 0.0995, -0.1, -0.02), "dark", 0.0, parent=root)
    box("ChargeStrip", (0.006, 0.12, 0.012), (0.096, -0.02, 0.03), "charge", 0.0, parent=root)

    # Rear cap, D-handle over the back and a pistol grip under it.
    box("RearCap", (0.2, 0.07, 0.2), (0, -0.245, 0.0), "orange", 0.025, parent=root)
    box("RearPlate", (0.13, 0.012, 0.12), (0, -0.282, 0.0), "dark", 0.006, parent=root)
    bolts("RearBolt", [(x, -0.288, z) for x in (-0.05, 0.05) for z in (-0.045, 0.045)], 0.009, 0.01, parent=root)
    pipe("DHandle", [(0.0, -0.22, 0.1), (0.0, -0.3, 0.17), (0.0, -0.4, 0.13), (0.0, -0.42, 0.0)], 0.026, "orange", parent=root)
    box("Grip", (0.065, 0.085, 0.2), (0, -0.33, -0.12), "dark", 0.02, rot=(0.3, 0, 0), parent=root)
    box("GripMould", (0.07, 0.03, 0.16), (0, -0.295, -0.11), "orange", 0.01, rot=(0.3, 0, 0), parent=root)
    box("Trigger", (0.025, 0.035, 0.05), (0, -0.25, -0.1), "orange", 0.006, parent=root)
    box("TriggerGuard", (0.03, 0.1, 0.015), (0, -0.27, -0.165), "dark", 0.004, parent=root)

    # Front: motor neck with banded rings, orange side knobs, a collar.
    cyl("Neck", 0.08, 0.14, (0, 0.25, 0), "steel", rot=(PI / 2, 0, 0), verts=10, bevel=0.01, parent=root)
    for y in (0.21, 0.27):
        tube(f"NeckRing{y}", 0.088, 0.02, 0.018, (0, y, 0), "dark", rot=(PI / 2, 0, 0), verts=10, parent=root)
    # A side knob on the right only; the left hand holds the housing there.
    cyl("Knob", 0.05, 0.04, (0.115, 0.13, 0.02), "orange", rot=(0, PI / 2, 0), verts=10, bevel=0.008, parent=root)
    cyl("KnobCap", 0.022, 0.05, (0.12, 0.13, 0.02), "dark", rot=(0, PI / 2, 0), verts=8, bevel=0.0, parent=root)
    tube("Collar", 0.11, 0.035, 0.05, (0, 0.33, 0), "orange", rot=(PI / 2, 0, 0), verts=12, parent=root)

    # The bit: three staggered rows of picks on a drum, and a studded nose.
    spin = empty("SpinCutter", (0, 0.37, 0), parent=root)
    cyl("Drum", 0.095, 0.16, (0, 0.07, 0), "dark", rot=(PI / 2, 0, 0), verts=12, bevel=0.01, parent=spin)
    for row, (y, n, r) in enumerate(((0.01, 12, 0.135), (0.065, 13, 0.14), (0.12, 12, 0.13))):
        gear_y(f"Row{row}", r, 0.045, n, (0, y, 0), "steel", tooth_mat="steel_light", parent=spin)
    cyl("Nose", 0.1, 0.08, (0, 0.18, 0), "steel", rot=(-PI / 2, 0, 0), verts=12, radius2=0.05, bevel=0.0, parent=spin)

    def stud(i, a):
        cyl(f"Stud{i}", 0.014, 0.03, (math.cos(a) * 0.07, 0.205, math.sin(a) * 0.07), "steel_light", rot=(-PI / 2, 0, 0), verts=6, radius2=0.0, bevel=0.0, parent=spin)

    radial(8, stud)
    cyl("Tip", 0.04, 0.07, (0, 0.24, 0), "steel_light", rot=(-PI / 2, 0, 0), verts=6, radius2=0.0, bevel=0.0, parent=spin)

    # Hoses trailing down and back out of view, with steel fittings.
    cyl("FittingA", 0.024, 0.04, (0.04, 0.08, -0.16), "steel_light", verts=8, bevel=0.0, parent=root)
    cyl("FittingB", 0.022, 0.04, (-0.03, 0.03, -0.16), "steel_light", verts=8, bevel=0.0, parent=root)
    pipe("HoseA", [(0.04, 0.08, -0.17), (0.05, 0.06, -0.26), (0.1, -0.08, -0.36), (0.16, -0.3, -0.5)], 0.02, "rubber", parent=root)
    pipe("HoseB", [(-0.03, 0.03, -0.17), (-0.03, 0.0, -0.27), (0.02, -0.14, -0.38), (0.06, -0.36, -0.52)], 0.017, "yellow", parent=root)

    # Gloved hands, built round so they read as hands at a glance: a padded
    # palm, separate curled fingers, an orange knuckle guard, a gauntlet cuff
    # and a soft sleeve running back out of frame.
    from mathutils import Vector as V

    def arm(side, wrist, away, cuff_r, sleeve_r):
        """Cuff, strap and sleeve along a line from the wrist out of frame."""
        d = V(away).normalized()
        rot = d.to_track_quat("Z", "Y").to_euler()
        w = V(wrist)
        cyl(f"Cuff{side}", cuff_r, 0.12, tuple(w + d * 0.06), "orange", rot=rot, verts=10, bevel=0.015, parent=root)
        tube(f"CuffRim{side}", cuff_r + 0.003, 0.012, 0.02, tuple(w + d * 0.005), "dark", rot=rot, verts=10, parent=root)
        tube(f"Strap{side}", sleeve_r + 0.003, 0.02, 0.04, tuple(w + d * 0.2), "rubber", rot=rot, verts=10, parent=root)
        cyl(f"Sleeve{side}", sleeve_r, 0.55, tuple(w + d * 0.39), "sleeve", rot=rot, verts=10, bevel=0.03, parent=root)

    def finger(name, base, length, radius, rot, parent):
        cyl(name, radius, length, base, "glove", rot=rot, verts=8, bevel=0.006, parent=parent)

    # Left hand clamped over the front of the housing, fingers curled over the top.
    lh = empty("HandL", (-0.118, 0.13, 0.03), parent=root, rot=(0, 0.12, 0))
    box("PalmL", (0.06, 0.13, 0.13), (0, 0, 0), "glove", 0.03, parent=lh)
    box("GuardL", (0.028, 0.11, 0.07), (-0.032, 0, 0.02), "orange", 0.012, parent=lh)
    for i in range(4):
        y = -0.045 + i * 0.031
        finger(f"FingerL{i}a", (0.01, y, 0.085), 0.05, 0.016, (0, 0.5, 0), lh)
        finger(f"FingerL{i}b", (0.045, y, 0.1), 0.045, 0.015, (0, 1.45, 0), lh)
    finger("ThumbL", (0.01, 0.06, -0.06), 0.08, 0.019, (0.5, 0.3, 0), lh)
    # The forearm drops away below the housing, so the glove sits clear above it.
    arm("L", (-0.14, 0.11, -0.05), (-0.3, -0.35, -0.89), 0.07, 0.085)

    # Right hand round the back bar of the D-handle, thumb over the top.
    rh = empty("HandR", (0.0, -0.42, 0.05), parent=root)
    box("PalmR", (0.11, 0.07, 0.12), (0, -0.01, 0), "glove", 0.03, parent=rh)
    box("GuardR", (0.1, 0.03, 0.06), (0, -0.045, 0.025), "orange", 0.012, parent=rh)
    for i in range(4):
        x = -0.042 + i * 0.028
        finger(f"FingerR{i}", (x, 0.03, 0.02), 0.08, 0.015, (0.2, 0, 0), rh)
    finger("ThumbR", (-0.065, 0.02, 0.05), 0.07, 0.018, (1.2, 0, 0.3), rh)
    arm("R", (0.01, -0.47, 0.0), (0.12, -0.8, -0.58), 0.075, 0.09)
    kit.finish_model(top, tile=0.35)
    kit.export("hand_drill")


def rock(name, radius, loc, material, seed, rough=0.28, squash=0.8, subdiv=1, parent=None):
    """A low-poly lump: an icosphere with its vertices pushed in and out."""
    import random
    rnd = random.Random(seed)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=subdiv, radius=radius, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    for v in obj.data.vertices:
        v.co *= 1.0 + rnd.uniform(-rough, rough)
    obj.scale = (1.0, 1.0, squash)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return kit._finish(obj, material, 0.0, parent)


def boulder():
    """Ejecta ore fall: a charred lump split by crystal veins. Crystals are tinted per ore in game."""
    import random
    root = empty("Boulder")
    rock("Body", 2.4, (0, 0, 0), "dark_rock", 7, parent=root)
    rock("Lobe", 1.5, (1.7, 0.6, 0.6), "dark_rock", 11, parent=root)
    rock("Lobe2", 1.1, (-1.5, -0.9, -0.3), "dark_rock", 19, parent=root)
    rnd = random.Random(3)
    for i in range(12):
        a = rnd.uniform(0, math.tau)
        e = rnd.uniform(-0.15, 1.1)
        d = 2.15
        loc = (math.cos(a) * math.cos(e) * d, math.sin(a) * math.cos(e) * d, math.sin(e) * d * 0.8)
        rot = (rnd.uniform(-0.6, 0.6) + (PI / 2 - e) * 0.0, rnd.uniform(-0.6, 0.6), a)
        h = rnd.uniform(0.9, 1.9)
        cyl(f"Crystal{i}", rnd.uniform(0.22, 0.36), h, loc, "crystal", rot=rot, verts=5, bevel=0.0, radius2=0.05, parent=root)
        cyl(f"CrystalB{i}", 0.14, h * 0.55, (loc[0] * 1.03 + 0.2, loc[1] * 1.03, loc[2] + 0.15), "crystal", rot=(rot[0] + 0.4, rot[1], rot[2]), verts=5, bevel=0.0, radius2=0.03, parent=root)
    kit.finish_model(root)
    kit.export("boulder")


def supply_pod():
    """Ejecta supply pod: a scorched cargo capsule with fins and a beacon. Hatch faces +Y."""
    root = empty("SupplyPod")
    cyl("Shell", 0.9, 2.3, (0, 0, 1.25), "white", verts=10, bevel=0.03, parent=root)
    cyl("Nose", 0.9, 0.7, (0, 0, 2.75), "orange", verts=10, radius2=0.35, bevel=0.03, parent=root)
    cyl("NoseCap", 0.35, 0.12, (0, 0, 3.15), "dark", verts=10, bevel=0.02, parent=root)
    cyl("Scorch", 0.95, 0.7, (0, 0, 0.35), "dark", verts=10, radius2=0.92, bevel=0.02, parent=root)
    cyl("HeatShield", 0.8, 0.12, (0, 0, 0.0), "brick", verts=10, bevel=0.02, parent=root)
    for i in range(4):
        a = i * PI / 2 + PI / 4
        prism(f"Fin{i}", [(0.0, 0.0), (0.5, -0.15), (0.5, 0.45), (0.0, 1.1)], 0.1, (math.cos(a) * 0.85, math.sin(a) * 0.85, 0.2), (math.cos(a), math.sin(a), 0), (0, 0, 1), "orange", bevel=0.02, parent=root)
    box("HatchFrame", (1.0, 0.12, 1.2), (0, 0.86, 1.35), "dark", 0.03, parent=root)
    box("Hatch", (0.84, 0.1, 1.04), (0, 0.9, 1.35), "steel", 0.03, parent=root)
    hazard("HatchHazard", 0.7, 0.1, (0, 0.951, 0.95), (1, 0, 0), (0, 0, 1), parent=root)
    box("HatchLight", (0.5, 0.06, 0.08), (0, 0.95, 1.95), "charge", 0.0, parent=root)
    box("Handle", (0.06, 0.06, 0.3), (0.3, 0.97, 1.4), "yellow", 0.01, parent=root)
    for z in (0.95, 1.8):
        tube(f"Band{z}", 0.93, 0.06, 0.12, (0, 0, z), "orange", verts=10, parent=root)
    cyl("BeaconPost", 0.06, 0.1, (0, 0, 3.24), "steel", verts=6, bevel=0.0, parent=root)
    _beacon("TurnSlowBeacon", (0, 0, 3.36), root, 0.11)
    kit.finish_model(root)
    kit.export("supply_pod")


def cargo_crate():
    """A 1 m supply crate to dress the lander site and supply drops."""
    root = empty("CargoCrate")
    box("Shell", (1.0, 1.0, 0.9), (0, 0, 0.45), "green", 0.05, parent=root)
    for z in (0.08, 0.82):
        box(f"Rim{z}", (1.04, 1.04, 0.12), (0, 0, z), "orange", 0.03, parent=root)
    for x in (-1, 1):
        for y in (-1, 1):
            box(f"Corner{x}{y}", (0.12, 0.12, 0.92), (x * 0.47, y * 0.47, 0.45), "dark", 0.02, parent=root)
    hazard("Label", 0.6, 0.14, (0, 0.501, 0.5), (1, 0, 0), (0, 0, 1), parent=root)
    box("Tag", (0.3, 0.02, 0.12), (0, -0.505, 0.5), "white", 0.0, parent=root)
    box("Lamp", (0.08, 0.08, 0.04), (0.3, 0.3, 0.9), "charge", 0.0, parent=root)

    for s in (-1, 1):
        pipe(f"Handle{s}", [(s * 0.505, -0.18, 0.55), (s * 0.57, -0.18, 0.55), (s * 0.57, 0.18, 0.55), (s * 0.505, 0.18, 0.55)], 0.018, "steel_light", parent=root)
        box(f"Latch{s}", (0.1, 0.03, 0.16), (s * 0.25, 0.515, 0.8), "steel", 0.01, parent=root)
        box(f"Skid{s}", (0.14, 1.0, 0.06), (s * 0.34, 0, -0.0), "dark", 0.01, parent=root)
        for z in (0.3, 0.6):
            box(f"Rib{s}{z}", (0.02, 0.9, 0.05), (s * 0.505, 0, z), "green_dark", 0.0, parent=root)
    box("LidSeam", (1.02, 1.02, 0.015), (0, 0, 0.74), "dark", 0.0, parent=root)
    bolts("LidBolt", [(x, y, 0.905) for x in (-0.4, 0.4) for y in (-0.4, 0.4)], 0.03, 0.02, axis="Z", parent=root)
    kit.finish_model(root)
    kit.export("cargo_crate")


def fuel_barrel():
    root = empty("FuelBarrel")
    cyl("Drum", 0.32, 0.92, (0, 0, 0.46), "orange", verts=10, bevel=0.02, parent=root)
    for z in (0.2, 0.72):
        tube(f"Hoop{z}", 0.335, 0.03, 0.05, (0, 0, z), "dark", verts=10, parent=root)
    cyl("Lid", 0.3, 0.02, (0, 0, 0.93), "steel", verts=10, bevel=0.0, parent=root)
    cyl("Bung", 0.05, 0.04, (0.15, 0.0, 0.95), "dark", verts=6, bevel=0.0, parent=root)
    hazard("Band", 0.22, 0.12, (0, 0.31, 0.46), (1, 0, 0), (0, 0, 1), parent=root, stripe=0.1)

    for z in (0.34, 0.58):
        tube(f"Rib{z}", 0.328, 0.012, 0.03, (0, 0, z), "orange_dark", verts=10, parent=root)
    cyl("Vent", 0.025, 0.05, (-0.14, 0.08, 0.955), "steel_light", verts=6, bevel=0.0, parent=root)
    pipe("Spigot", [(0.0, -0.3, 0.14), (0.0, -0.4, 0.14), (0.0, -0.4, 0.06)], 0.025, "steel", parent=root)
    box("Tap", (0.1, 0.02, 0.03), (0.0, -0.4, 0.17), "warn", 0.0, parent=root)
    box("Label", (0.2, 0.012, 0.14), (0.0, -0.316, 0.62), "white", 0.0, parent=root)
    kit.finish_model(root)
    kit.export("fuel_barrel")


def light_mast():
    """A work light on a tripod, about 3 m tall, lamps facing +Y."""
    root = empty("LightMast")
    for i in range(3):
        a = i * math.tau / 3 + PI / 2
        pipe(f"Leg{i}", [(0, 0, 1.0), (math.cos(a) * 0.7, math.sin(a) * 0.7, 0.02)], 0.04, "steel", parent=root)
        box(f"Shoe{i}", (0.14, 0.14, 0.04), (math.cos(a) * 0.7, math.sin(a) * 0.7, 0.02), "dark", 0.01, parent=root)
    box("Generator", (0.4, 0.3, 0.3), (0, 0, 0.8), "orange", 0.03, parent=root)
    cyl("Pole", 0.05, 2.2, (0, 0, 2.0), "green", verts=8, bevel=0.0, parent=root)
    box("Bar", (0.9, 0.1, 0.1), (0, 0, 3.05), "dark", 0.02, parent=root)
    for x in (-0.3, 0.3):
        box(f"Head{x}", (0.26, 0.16, 0.2), (x, 0.06, 3.05), "dark", 0.02, rot=(-0.3, 0, 0), parent=root)
        box(f"Lens{x}", (0.2, 0.02, 0.14), (x, 0.15, 3.03), "lamp", 0.0, rot=(-0.3, 0, 0), parent=root)

    slats("GenVent", (0.26, 0.03, 0.16), (0, 0.155, 0.8), 4, parent=root)
    box("GenLamp", (0.05, 0.02, 0.04), (0.14, -0.155, 0.86), "charge", 0.0, parent=root)
    cyl("Reel", 0.1, 0.08, (-0.25, 0, 0.8), "dark", rot=(0, PI / 2, 0), verts=10, bevel=0.01, parent=root)
    pipe("Flex", [(0.0, -0.06, 0.95), (0.06, -0.08, 1.6), (0.0, -0.06, 2.4), (0.05, -0.04, 3.0)], 0.014, "rubber", parent=root)
    for z in (1.5, 2.4):
        tube(f"Clamp{z}", 0.065, 0.02, 0.05, (0, 0, z), "orange", verts=8, parent=root)
    for x in (-0.3, 0.3):
        for i in range(3):
            box(f"Fin{x}{i}", (0.24, 0.1, 0.012), (x, -0.03, 2.98 + i * 0.05), "steel", 0.0, rot=(-0.3, 0, 0), parent=root)
    kit.finish_model(root)
    kit.export("light_mast")


ALL = [drill_rig, smelter, fabricator, assembler, conveyor, lander, hopper, splitter, sorter, launch_pad, rocket, solar_array, lumen_generator, burner_generator, battery, hand_drill, boulder, supply_pod, cargo_crate, fuel_barrel, light_mast]

if __name__ == "__main__":
    wanted = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for build in ALL:
        if wanted and build.__name__ not in wanted:
            continue
        kit.reset_scene()
        build()
