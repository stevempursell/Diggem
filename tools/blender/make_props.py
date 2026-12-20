"""Builds Diggem's low-poly props in Blender and exports each one as a .glb.

Run from the project root:
  "C:/Program Files/Blender Foundation/Blender 5.3/blender.exe" --background --factory-startup --python tools/blender/make_props.py

Everything is made from simple primitives with a one-segment bevel, flat shading
and flat colours, to match the chunky Risk of Rain direction. Blender's +Y is the
front of every model; the glTF exporter turns that into Godot's -Z (forward).
Objects whose names start with "Spin" are spun by the game.
"""

import math
import os
import bpy

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models")
OUT = os.path.normpath(OUT)

PALETTE = {
    "green": (0.20, 0.42, 0.20),
    "green_dark": (0.12, 0.26, 0.13),
    "orange": (0.85, 0.33, 0.07),
    "grey": (0.42, 0.44, 0.46),
    "grey_light": (0.66, 0.67, 0.68),
    "dark": (0.06, 0.065, 0.075),
    "glove": (0.30, 0.31, 0.33),
    "white": (0.80, 0.80, 0.78),
    "yellow": (0.95, 0.70, 0.12),
    "glass": (0.30, 0.75, 0.85),
    "panel": (0.06, 0.12, 0.30),
    "dark_rock": (0.16, 0.14, 0.16),
}
EMISSIVE = {
    "furnace": ((1.0, 0.45, 0.08), 6.0),
    "lamp": ((0.35, 0.95, 1.0), 4.0),
    "lumen": ((0.7, 0.35, 1.0), 5.0),
    "charge": ((0.4, 1.0, 0.45), 3.0),
    "crystal": ((1.0, 1.0, 1.0), 2.0),
}
_materials = {}


def mat(name):
    if name in _materials:
        return _materials[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    if name in EMISSIVE:
        color, strength = EMISSIVE[name]
        bsdf.inputs["Base Color"].default_value = (*color, 1.0)
        bsdf.inputs["Emission Color"].default_value = (*color, 1.0)
        bsdf.inputs["Emission Strength"].default_value = strength
    else:
        bsdf.inputs["Base Color"].default_value = (*PALETTE[name], 1.0)
    bsdf.inputs["Roughness"].default_value = 0.75
    bsdf.inputs["Metallic"].default_value = 0.0
    _materials[name] = m
    return m


def _finish(obj, material, bevel, parent):
    obj.data.materials.append(mat(material))
    if bevel > 0:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 1
        mod.limit_method = "ANGLE"
    if parent is not None:
        obj.parent = parent
    return obj


def box(name, size, loc, material, bevel=0.04, rot=(0, 0, 0), parent=None):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return _finish(obj, material, bevel, parent)


def cyl(name, radius, depth, loc, material, rot=(0, 0, 0), verts=8, bevel=0.03, parent=None, radius2=None):
    if radius2 is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth, location=loc, rotation=rot)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=radius, radius2=radius2, depth=depth, location=loc, rotation=rot)
    obj = bpy.context.active_object
    obj.name = name
    return _finish(obj, material, bevel, parent)


def empty(name, loc=(0, 0, 0)):
    bpy.ops.object.empty_add(type="PLAIN_AXES", location=loc)
    obj = bpy.context.active_object
    obj.name = name
    return obj


def gear(name, radius, depth, teeth, loc, material, rot=(math.pi / 2, 0, 0), parent=None):
    """A cutter head: a hub ring with chunky teeth, spinning around local Z."""
    root = cyl(name, radius * 0.78, depth, loc, material, rot=rot, verts=teeth, bevel=0.02, parent=parent)
    for i in range(teeth):
        a = (i / teeth) * math.tau
        tooth = box(
            f"{name}_tooth{i}",
            (radius * 0.32, radius * 0.24, depth * 1.05),
            (math.cos(a) * radius * 0.86, math.sin(a) * radius * 0.86, 0),
            material,
            bevel=0.01,
            rot=(0, 0, a),
        )
        tooth.parent = root
    return root


def reset_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete()


def export(name):
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name + ".glb")
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True)
    print("exported", path)


# ---------------------------------------------------------------------------
# Models


def hand_drill():
    """First-person tool: chunky green body, orange caps, grey cutter, gloved hands."""
    root = empty("HandDrill")
    box("Body", (0.16, 0.34, 0.17), (0, 0, 0), "green", 0.025, parent=root)
    box("BodyTop", (0.12, 0.22, 0.06), (0, -0.03, 0.11), "green_dark", 0.015, parent=root)
    box("CapRear", (0.18, 0.08, 0.19), (0, -0.19, 0), "orange", 0.02, parent=root)
    box("SideBlockL", (0.04, 0.12, 0.1), (-0.1, 0.02, 0.0), "orange", 0.012, parent=root)
    box("SideBlockR", (0.04, 0.12, 0.1), (0.1, 0.02, 0.0), "orange", 0.012, parent=root)
    cyl("Neck", 0.07, 0.12, (0, 0.21, 0), "grey", rot=(math.pi / 2, 0, 0), verts=8, parent=root)
    cyl("Collar", 0.095, 0.05, (0, 0.27, 0), "orange", rot=(math.pi / 2, 0, 0), verts=10, parent=root)
    spin = empty("SpinCutter", (0, 0.31, 0))
    spin.parent = root
    gear("CutterA", 0.12, 0.06, 10, (0, 0.0, 0), "grey_light", parent=spin)
    gear("CutterB", 0.1, 0.06, 9, (0, 0.06, 0), "grey", parent=spin)
    cyl("Tip", 0.05, 0.08, (0, 0.12, 0), "grey_light", rot=(-math.pi / 2, 0, 0), verts=6, radius2=0.0, parent=spin)
    # Grip and hands
    box("Grip", (0.07, 0.08, 0.18), (0, -0.06, -0.15), "dark", 0.015, rot=(0.25, 0, 0), parent=root)
    box("HandR", (0.12, 0.13, 0.11), (0.0, -0.07, -0.2), "glove", 0.03, parent=root)
    box("ThumbR", (0.04, 0.08, 0.04), (-0.06, -0.03, -0.14), "glove", 0.012, parent=root)
    box("CuffR", (0.13, 0.08, 0.12), (0.0, -0.15, -0.25), "orange", 0.02, parent=root)
    box("HandL", (0.12, 0.14, 0.1), (-0.13, 0.12, -0.02), "glove", 0.03, rot=(0, 0.3, 0), parent=root)
    box("CuffL", (0.1, 0.1, 0.12), (-0.2, 0.06, -0.08), "orange", 0.02, rot=(0, 0.3, 0.2), parent=root)
    # Suit sleeves running back toward the camera, so the tool reads as held,
    # as in the concept art: grey fabric with an orange band and a dark elbow pad.
    box("SleeveR", (0.15, 0.42, 0.15), (0.05, -0.38, -0.36), "grey", 0.04, rot=(0.45, 0, -0.12), parent=root)
    box("BandR", (0.16, 0.05, 0.16), (0.04, -0.22, -0.28), "orange", 0.015, rot=(0.45, 0, -0.12), parent=root)
    box("PadR", (0.12, 0.12, 0.08), (0.08, -0.52, -0.47), "dark", 0.02, rot=(0.45, 0, -0.12), parent=root)
    box("SleeveL", (0.14, 0.4, 0.14), (-0.33, -0.12, -0.2), "grey", 0.04, rot=(0.25, 0.2, 0.75), parent=root)
    box("BandL", (0.15, 0.05, 0.15), (-0.25, -0.0, -0.13), "orange", 0.015, rot=(0.25, 0.2, 0.75), parent=root)
    export("hand_drill")


def drill_rig():
    """Tracked machine with a boom and a cutter that bores into the face in front of it."""
    root = empty("DrillRig")
    for side in (-1, 1):
        box(f"Track{side}", (0.38, 1.7, 0.42), (side * 0.66, 0, 0.21), "dark", 0.08, parent=root)
        for i in range(4):
            cyl(f"Wheel{side}{i}", 0.13, 0.4, (side * 0.66, -0.6 + i * 0.4, 0.17), "grey", rot=(0, math.pi / 2, 0), verts=8, parent=root)
    box("Chassis", (1.1, 1.5, 0.35), (0, 0, 0.55), "orange", 0.05, parent=root)
    box("Cab", (0.7, 0.6, 0.6), (0.15, -0.35, 1.0), "green", 0.05, parent=root)
    box("CabGlass", (0.5, 0.05, 0.3), (0.15, -0.05, 1.08), "glass", 0.01, parent=root)
    box("Engine", (0.5, 0.45, 0.4), (-0.25, -0.45, 0.9), "green_dark", 0.04, parent=root)
    cyl("Exhaust", 0.05, 0.4, (-0.35, -0.6, 1.25), "grey", verts=6, parent=root)
    box("Mast", (0.22, 0.22, 1.9), (-0.25, 0.35, 1.5), "green", 0.03, parent=root)
    box("MastStripe", (0.24, 0.05, 1.7), (-0.25, 0.47, 1.5), "yellow", 0.01, parent=root)
    box("Boom", (0.26, 1.1, 0.26), (-0.25, 0.85, 0.95), "orange", 0.04, rot=(0.35, 0, 0), parent=root)
    cyl("Motor", 0.2, 0.35, (-0.25, 1.38, 0.72), "grey", rot=(math.pi / 2, 0, 0), verts=8, parent=root)
    spin = empty("SpinBit", (-0.25, 1.55, 0.72))
    spin.parent = root
    gear("Head", 0.28, 0.14, 10, (0, 0.05, 0), "grey_light", parent=spin)
    cyl("Auger", 0.14, 0.4, (0, 0.3, 0), "grey", rot=(-math.pi / 2, 0, 0), verts=6, radius2=0.02, parent=spin)
    cyl("Lamp", 0.07, 0.06, (0.15, -0.35, 1.33), "lamp", verts=8, parent=root)
    export("drill_rig")


def conveyor():
    """One 2 m belt section running along +Y."""
    root = empty("Conveyor")
    box("Belt", (0.8, 2.0, 0.08), (0, 0, 0.42), "dark", 0.01, parent=root)
    for side in (-1, 1):
        box(f"Rail{side}", (0.1, 2.0, 0.16), (side * 0.47, 0, 0.44), "grey", 0.02, parent=root)
    for i in range(5):
        cyl(f"Roller{i}", 0.06, 0.84, (0, -0.8 + i * 0.4, 0.34), "grey_light", rot=(0, math.pi / 2, 0), verts=6, bevel=0.0, parent=root)
    for y in (-0.7, 0.7):
        for side in (-1, 1):
            box(f"Leg{y}{side}", (0.08, 0.08, 0.34), (side * 0.42, y, 0.17), "green_dark", 0.01, parent=root)
    box("Arrow", (0.16, 0.3, 0.01), (0, 0.55, 0.465), "orange", 0.0, parent=root)
    export("conveyor")


def hopper():
    """Open bin on legs, like the one in the concept art."""
    root = empty("Hopper")
    cyl("Bin", 1.25, 1.0, (0, 0, 0.95), "green", verts=4, radius2=0.95, rot=(0, 0, math.pi / 4), bevel=0.05, parent=root)
    box("Fill", (1.5, 1.5, 0.1), (0, 0, 1.25), "dark", 0.0, parent=root)
    for side in (-1, 1):
        box(f"RimX{side}", (1.86, 0.16, 0.16), (0, side * 0.86, 1.47), "orange", 0.03, parent=root)
        box(f"RimY{side}", (0.16, 1.86, 0.16), (side * 0.86, 0, 1.47), "orange", 0.03, parent=root)
    for x in (-1, 1):
        for y in (-1, 1):
            box(f"Leg{x}{y}", (0.16, 0.16, 0.55), (x * 0.6, y * 0.6, 0.27), "grey", 0.02, parent=root)
    box("Chute", (0.5, 0.4, 0.3), (0, 0.85, 0.45), "orange", 0.03, parent=root)
    export("hopper")


def smelter():
    """Boxy furnace with a glowing mouth and a chimney."""
    root = empty("Smelter")
    box("Base", (1.85, 1.85, 0.3), (0, 0, 0.15), "grey", 0.04, parent=root)
    box("Body", (1.6, 1.5, 1.3), (0, -0.05, 0.95), "orange", 0.06, parent=root)
    box("Roof", (1.7, 1.6, 0.18), (0, -0.05, 1.68), "green", 0.04, parent=root)
    box("Mouth", (0.9, 0.08, 0.5), (0, 0.72, 0.75), "furnace", 0.02, parent=root)
    box("Hood", (1.1, 0.3, 0.14), (0, 0.78, 1.08), "green_dark", 0.02, parent=root)
    cyl("Chimney", 0.2, 1.0, (0.45, -0.4, 2.2), "grey", verts=8, parent=root)
    cyl("ChimneyCap", 0.27, 0.12, (0.45, -0.4, 2.75), "dark", verts=8, parent=root)
    box("Panel", (0.08, 0.6, 0.5), (0.82, 0.0, 1.0), "green", 0.02, parent=root)
    box("Intake", (0.6, 0.3, 0.35), (0, -0.85, 0.55), "green_dark", 0.03, parent=root)
    export("smelter")


def fabricator():
    """A press and draw bench: two posts and a ram over a die, a flywheel at the back. Front is +Y."""
    root = empty("Fabricator")
    box("Base", (1.85, 1.85, 0.3), (0, 0, 0.15), "grey", 0.04, parent=root)
    box("Bed", (1.5, 1.4, 0.55), (0, 0, 0.57), "green", 0.05, parent=root)
    box("Die", (0.8, 0.7, 0.12), (0, 0.1, 0.9), "dark", 0.02, parent=root)
    for x in (-0.6, 0.6):
        box(f"Post{x}", (0.22, 0.22, 1.2), (x, 0.1, 1.45), "orange", 0.03, parent=root)
    box("Beam", (1.5, 0.45, 0.3), (0, 0.1, 2.1), "orange", 0.04, parent=root)
    box("Ram", (0.6, 0.5, 0.45), (0, 0.1, 1.65), "grey", 0.03, parent=root)
    box("RamGlow", (0.5, 0.06, 0.08), (0, 0.37, 1.55), "charge", 0.0, parent=root)
    box("Chute", (0.7, 0.4, 0.2), (0, 0.85, 0.75), "green_dark", 0.02, rot=(-0.3, 0, 0), parent=root)
    cyl("SpinFlywheel", 0.42, 0.14, (0.35, -0.82, 1.15), "dark", rot=(math.pi / 2, 0, 0), verts=10, parent=root)
    box("FlySpoke", (0.7, 0.05, 0.1), (0.35, -0.9, 1.15), "orange", 0.0, parent=root)
    box("Motor", (0.5, 0.4, 0.4), (-0.45, -0.75, 0.95), "green_dark", 0.03, parent=root)
    export("fabricator")


def launch_pad():
    """Square pad two cells across, with a service tower."""
    root = empty("LaunchPad")
    box("Pad", (3.8, 3.8, 0.35), (0, 0, 0.17), "grey", 0.06, parent=root)
    box("Ring", (2.4, 2.4, 0.06), (0, 0, 0.37), "dark", 0.0, parent=root)
    for i in range(4):
        a = i * math.pi / 2
        box(f"Mark{i}", (0.25, 0.9, 0.02), (math.sin(a) * 1.45, math.cos(a) * 1.45, 0.36), "yellow", 0.0, rot=(0, 0, a), parent=root)
    box("Tower", (0.4, 0.4, 5.0), (1.55, -1.55, 2.6), "green", 0.04, parent=root)
    for z in (1.5, 3.0, 4.5):
        box(f"Arm{z}", (0.9, 0.15, 0.15), (1.15, -1.15, z), "orange", 0.02, rot=(0, 0, math.pi / 4), parent=root)
    box("Port", (0.7, 0.5, 0.6), (-1.5, 1.6, 0.6), "orange", 0.04, parent=root)
    cyl("Beacon", 0.1, 0.15, (1.55, -1.55, 5.2), "lamp", verts=6, parent=root)
    export("launch_pad")


def rocket():
    """Cargo rocket, about 5 m tall, nose up."""
    root = empty("Rocket")
    cyl("Body", 0.55, 3.2, (0, 0, 2.0), "white", verts=10, parent=root)
    cyl("Band", 0.57, 0.3, (0, 0, 2.9), "dark", verts=10, parent=root)
    cyl("Nose", 0.55, 1.4, (0, 0, 4.3), "dark", verts=10, radius2=0.05, parent=root)
    cyl("Window", 0.16, 0.08, (0, 0.53, 3.3), "lamp", rot=(math.pi / 2, 0, 0), verts=8, parent=root)
    cyl("Engine", 0.38, 0.5, (0, 0, 0.25), "grey", verts=8, radius2=0.5, parent=root)
    for i in range(4):
        a = i * math.pi / 2 + math.pi / 4
        box(f"Fin{i}", (0.08, 0.7, 1.0), (math.cos(a) * 0.65, math.sin(a) * 0.65, 0.9), "orange", 0.02, rot=(0, 0, a + math.pi / 2), parent=root)
    export("rocket")


def lander():
    """The landing craft the player arrives in: suit charger and first base."""
    root = empty("Lander")
    cyl("Hull", 1.6, 1.8, (0, 0, 2.2), "white", verts=8, radius2=1.2, parent=root)
    cyl("Top", 1.2, 0.5, (0, 0, 3.35), "green", verts=8, radius2=0.8, parent=root)
    cyl("Skirt", 1.7, 0.4, (0, 0, 1.15), "orange", verts=8, parent=root)
    for i in range(4):
        a = i * math.pi / 2 + math.pi / 4
        box(f"Leg{i}", (0.16, 0.16, 1.6), (math.cos(a) * 1.7, math.sin(a) * 1.7, 0.7), "grey", 0.02, rot=(math.sin(a) * 0.45, -math.cos(a) * 0.45, 0), parent=root)
        cyl(f"Foot{i}", 0.35, 0.12, (math.cos(a) * 2.05, math.sin(a) * 2.05, 0.06), "dark", verts=6, parent=root)
    box("Door", (0.9, 0.1, 1.1), (0, 1.48, 2.0), "dark", 0.03, parent=root)
    box("Ramp", (0.9, 1.4, 0.1), (0, 2.1, 0.75), "grey", 0.02, rot=(-0.62, 0, 0), parent=root)
    cyl("Antenna", 0.04, 1.4, (0.5, 0.3, 4.2), "grey", verts=6, parent=root)
    cyl("Dish", 0.4, 0.15, (0.5, 0.3, 4.9), "grey_light", verts=8, radius2=0.1, parent=root)
    cyl("Charger", 0.18, 0.2, (-0.9, 1.0, 2.6), "lamp", rot=(math.pi / 2, 0, -0.6), verts=8, parent=root)
    export("lander")



def solar_array():
    """Tilted panel on a post, facing +Y (the machine's front)."""
    root = empty("SolarArray")
    box("Base", (0.9, 0.9, 0.25), (0, 0, 0.12), "grey", 0.04, parent=root)
    cyl("Post", 0.1, 1.3, (0, 0, 0.85), "green", verts=8, parent=root)
    box("Hinge", (0.5, 0.2, 0.2), (0, 0, 1.5), "orange", 0.03, parent=root)
    tilt = (0.55, 0, 0)
    box("Frame", (1.9, 1.3, 0.08), (0, 0.05, 1.62), "grey_light", 0.02, rot=tilt, parent=root)
    for i in range(3):
        for j in range(2):
            box(f"Cell{i}{j}", (0.56, 0.56, 0.04), (-0.6 + i * 0.6, -0.2 + j * 0.55, 1.68 + j * 0.3 - 0.15), "panel", 0.0, rot=tilt, parent=root)
    export("solar_array")


def lumen_generator():
    """Squat reactor with a glowing violet core window."""
    root = empty("LumenGenerator")
    box("Base", (1.85, 1.85, 0.3), (0, 0, 0.15), "grey", 0.04, parent=root)
    cyl("Body", 0.8, 1.4, (0, 0, 1.0), "green", verts=8, parent=root)
    cyl("Core", 0.5, 1.0, (0, 0.38, 1.0), "lumen", verts=8, parent=root)
    cyl("Cap", 0.9, 0.2, (0, 0, 1.8), "orange", verts=8, parent=root)
    for i in range(4):
        a = i * math.pi / 2 + math.pi / 4
        cyl(f"Fin{i}", 0.12, 1.2, (math.cos(a) * 0.82, math.sin(a) * 0.82, 0.95), "grey_light", verts=6, parent=root)
    spin = empty("SpinUpFan", (0, 0, 2.0))
    spin.parent = root
    for i in range(3):
        a = i * math.tau / 3
        box(f"Blade{i}", (0.7, 0.14, 0.04), (math.cos(a) * 0.35, math.sin(a) * 0.35, 0.0), "dark", 0.01, rot=(0, 0, a), parent=spin)
    box("Hopper", (0.6, 0.5, 0.4), (0, -0.85, 0.6), "orange", 0.03, parent=root)
    export("lumen_generator")


def battery():
    """Bank of cells with charge lamps."""
    root = empty("Battery")
    box("Base", (1.8, 1.4, 0.2), (0, 0, 0.1), "grey", 0.03, parent=root)
    for i in range(3):
        x = -0.55 + i * 0.55
        box(f"Cell{i}", (0.45, 1.1, 1.2), (x, 0, 0.8), "orange", 0.05, parent=root)
        box(f"Stripe{i}", (0.47, 0.2, 1.0), (x, 0, 0.8), "dark", 0.01, parent=root)
        box(f"Lamp{i}", (0.2, 0.05, 0.12), (x, 0.56, 1.2), "charge", 0.0, parent=root)
        cyl(f"Terminal{i}", 0.07, 0.15, (x, 0.3, 1.47), "grey_light", verts=6, parent=root)
    export("battery")


def assembler():
    """Workbench under a gantry: a spinning arm builds containment cores. Output at +Y."""
    root = empty("Assembler")
    box("Base", (1.9, 1.9, 0.3), (0, 0, 0.15), "grey", 0.04, parent=root)
    box("Bench", (1.5, 1.3, 0.7), (0, -0.1, 0.65), "green", 0.05, parent=root)
    box("Top", (1.6, 1.4, 0.1), (0, -0.1, 1.05), "grey_light", 0.02, parent=root)
    for x in (-0.8, 0.8):
        box(f"Leg{x}", (0.16, 0.16, 1.7), (x, -0.75, 1.15), "orange", 0.02, parent=root)
    box("Beam", (1.8, 0.2, 0.2), (0, -0.75, 2.0), "orange", 0.02, parent=root)
    spin = empty("SpinUpArm", (0, -0.1, 1.75))
    spin.parent = root
    box("Arm", (0.9, 0.14, 0.14), (0.3, 0, 0), "grey", 0.02, parent=spin)
    cyl("Tool", 0.07, 0.5, (0.7, 0, -0.25), "dark", verts=6, parent=spin)
    cyl("Core", 0.22, 0.32, (0, -0.1, 1.27), "lamp", verts=8, parent=root)
    box("Chute", (0.7, 0.35, 0.3), (0, 0.8, 0.6), "green_dark", 0.03, parent=root)
    box("Light", (0.3, 0.06, 0.12), (0, 0.98, 0.85), "charge", 0.0, parent=root)
    export("assembler")


def _belt_hub(name):
    root = empty(name)
    box("Base", (1.6, 1.6, 0.3), (0, 0, 0.15), "grey", 0.03, parent=root)
    box("Belt", (0.8, 1.9, 0.08), (0, 0, 0.42), "dark", 0.01, parent=root)
    box("BeltX", (1.9, 0.8, 0.08), (0, 0, 0.42), "dark", 0.01, parent=root)
    return root


def splitter():
    """Belt cross that takes items in at the back (-Y) and deals them out front, left and right."""
    root = _belt_hub("Splitter")
    box("Hub", (0.7, 0.7, 0.5), (0, 0, 0.7), "orange", 0.05, parent=root)
    spin = empty("SpinUpRotor", (0, 0, 1.0))
    spin.parent = root
    for i in range(3):
        a = i * math.tau / 3
        box(f"Paddle{i}", (0.5, 0.1, 0.18), (math.cos(a) * 0.25, math.sin(a) * 0.25, 0), "grey_light", 0.01, rot=(0, 0, a), parent=spin)
    for name, loc, rot in (("ArrowF", (0, 0.75, 0.47), 0), ("ArrowL", (-0.75, 0, 0.47), math.pi / 2), ("ArrowR", (0.75, 0, 0.47), -math.pi / 2)):
        box(name, (0.16, 0.3, 0.01), loc, "yellow", 0.0, rot=(0, 0, rot), parent=root)
    export("splitter")


def sorter():
    """Belt cross with a scanner arch: the filtered item goes out the front, the rest out the sides."""
    root = _belt_hub("Sorter")
    for x in (-0.55, 0.55):
        box(f"Post{x}", (0.14, 0.14, 1.1), (x, -0.3, 0.95), "green", 0.02, parent=root)
    box("Arch", (1.3, 0.22, 0.22), (0, -0.3, 1.5), "green", 0.03, parent=root)
    box("Scanner", (0.5, 0.3, 0.18), (0, -0.3, 1.32), "dark", 0.02, parent=root)
    box("Lens", (0.3, 0.05, 0.08), (0, -0.14, 1.3), "lamp", 0.0, parent=root)
    box("ArrowF", (0.16, 0.3, 0.01), (0, 0.75, 0.47), "charge", 0.0, parent=root)
    for name, loc, rot in (("ArrowL", (-0.75, 0, 0.47), math.pi / 2), ("ArrowR", (0.75, 0, 0.47), -math.pi / 2)):
        box(name, (0.16, 0.3, 0.01), loc, "orange", 0.0, rot=(0, 0, rot), parent=root)
    export("sorter")


def rock(name, radius, loc, material, seed, rough=0.28, parent=None):
    """A low-poly lump: an icosphere with its vertices pushed in and out."""
    import random
    rnd = random.Random(seed)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=radius, location=loc)
    obj = bpy.context.active_object
    obj.name = name
    for v in obj.data.vertices:
        v.co *= 1.0 + rnd.uniform(-rough, rough)
    obj.scale = (1.0, 1.0, 0.8)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return _finish(obj, material, 0.0, parent)


def boulder():
    """Ejecta ore fall: a charred lump with crystal veins. Crystals are tinted per ore in game."""
    root = empty("Boulder")
    rock("Body", 2.4, (0, 0, 0), "dark_rock", 7, parent=root)
    rock("Lobe", 1.5, (1.7, 0.6, 0.6), "dark_rock", 11, parent=root)
    import random
    rnd = random.Random(3)
    for i in range(9):
        a = rnd.uniform(0, math.tau)
        e = rnd.uniform(-0.2, 1.1)
        d = 2.2
        loc = (math.cos(a) * math.cos(e) * d, math.sin(a) * math.cos(e) * d, math.sin(e) * d * 0.8)
        rot = (rnd.uniform(-0.6, 0.6), rnd.uniform(-0.6, 0.6), a)
        cyl(f"Crystal{i}", 0.32, rnd.uniform(1.0, 1.8), loc, "crystal", rot=rot, verts=5, bevel=0.0, radius2=0.05, parent=root)
    export("boulder")


def supply_pod():
    """Ejecta supply pod: a scorched cargo capsule with fins and a beacon. Hatch faces +Y."""
    root = empty("SupplyPod")
    cyl("Shell", 0.9, 2.4, (0, 0, 1.2), "white", verts=8, parent=root)
    cyl("Nose", 0.9, 0.7, (0, 0, 2.75), "orange", verts=8, radius2=0.35, parent=root)
    cyl("Scorch", 0.95, 0.6, (0, 0, 0.3), "dark", verts=8, parent=root)
    for i in range(4):
        a = i * math.pi / 2 + math.pi / 4
        box(f"Fin{i}", (0.12, 0.7, 0.9), (math.cos(a) * 0.95, math.sin(a) * 0.95, 0.6), "orange", 0.02, rot=(0, 0, a + math.pi / 2), parent=root)
    box("Hatch", (0.9, 0.1, 1.1), (0, 0.86, 1.3), "grey", 0.03, parent=root)
    box("HatchLight", (0.5, 0.06, 0.08), (0, 0.92, 1.9), "charge", 0.0, parent=root)
    for z in (0.95, 1.75):
        box(f"Band{z}", (1.86, 1.86, 0.1), (0, 0, z), "orange", 0.0, rot=(0, 0, math.pi / 8), parent=root)
    cyl("Beacon", 0.12, 0.3, (0, 0, 3.2), "lamp", verts=6, parent=root)
    export("supply_pod")


ALL = (hand_drill, drill_rig, conveyor, hopper, smelter, fabricator, launch_pad, rocket, lander, solar_array, lumen_generator, battery, assembler, splitter, sorter, boulder, supply_pod)

if __name__ == "__main__":
    import sys
    wanted = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for build in ALL:
        if wanted and build.__name__ not in wanted:
            continue
        reset_scene()
        build()
