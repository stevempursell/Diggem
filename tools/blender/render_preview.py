"""Renders a three-quarter preview of each model .glb, for checking and for the timelapse.

  blender --background --factory-startup --python tools/blender/render_preview.py -- OUT_DIR PREFIX model.glb [model.glb ...]

Writes OUT_DIR/PREFIX_<model>.png at 960x720 with Eevee, lit like the concept art:
a warm low sun, a teal sky fill and a grey-violet ground.
"""

import math
import os
import sys

import bpy
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
out_dir, prefix, models = args[0], args[1], args[2:]
os.makedirs(out_dir, exist_ok=True)

scene = bpy.context.scene
for engine in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
    try:
        scene.render.engine = engine
        break
    except TypeError:
        pass
scene.render.resolution_x = 960
scene.render.resolution_y = 720
scene.render.film_transparent = False
scene.view_settings.view_transform = "AgX"
scene.view_settings.look = "AgX - Medium High Contrast"
try:
    scene.eevee.taa_render_samples = 16
    scene.eevee.use_shadows = True
except AttributeError:
    pass


def clear():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)


def setup_stage():
    world = bpy.data.worlds.new("Sky")
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.09, 0.22, 0.24, 1)
    bg.inputs["Strength"].default_value = 0.6
    scene.world = world

    bpy.ops.mesh.primitive_plane_add(size=80, location=(0, 0, 0))
    ground = bpy.context.active_object
    gm = bpy.data.materials.new("Ground")
    gm.use_nodes = True
    b = gm.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (0.30, 0.28, 0.30, 1)
    b.inputs["Roughness"].default_value = 0.95
    ground.data.materials.append(gm)

    sun_data = bpy.data.lights.new("Sun", "SUN")
    sun_data.energy = 4.0
    sun_data.color = (1.0, 0.9, 0.78)
    sun_data.angle = math.radians(3)
    sun = bpy.data.objects.new("Sun", sun_data)
    sun.rotation_euler = (math.radians(50), 0, math.radians(-35))
    scene.collection.objects.link(sun)

    rim_data = bpy.data.lights.new("Rim", "SUN")
    rim_data.energy = 1.2
    rim_data.color = (0.55, 0.45, 1.0)
    rim = bpy.data.objects.new("Rim", rim_data)
    rim.rotation_euler = (math.radians(60), 0, math.radians(160))
    scene.collection.objects.link(rim)


def frame(objs):
    lo = Vector((1e9, 1e9, 1e9))
    hi = Vector((-1e9, -1e9, -1e9))
    for o in objs:
        if o.type != "MESH":
            continue
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c)
            lo = Vector(map(min, lo, w))
            hi = Vector(map(max, hi, w))
    centre = (lo + hi) / 2
    radius = max((hi - lo).length / 2, 0.5)
    cam_data = bpy.data.cameras.new("Cam")
    cam_data.lens = 50
    cam = bpy.data.objects.new("Cam", cam_data)
    scene.collection.objects.link(cam)
    # glTF imports +Y forward as -Y... the model's front faces the camera at
    # three-quarters: look from front-right and a little above.
    d = Vector((0.75, -1.0, 0.55)).normalized()
    # Godot -Z forward becomes Blender +Y again on import, so the front is +Y.
    d = Vector((0.8, 1.0, 0.6)).normalized()
    cam.location = centre + d * radius * 3.1
    cam.rotation_euler = (centre - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam


for path in models:
    clear()
    setup_stage()
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    frame(new)
    name = os.path.splitext(os.path.basename(path))[0]
    scene.render.filepath = os.path.join(out_dir, f"{prefix}_{name}.png")
    bpy.ops.render.render(write_still=True)
    print("rendered", scene.render.filepath)
