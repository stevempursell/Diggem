"""Shared building kit for Diggem's Blender models.

Everything is built from primitives in code so a model can be rebuilt and
re-exported in one command. The look follows the concept art: chunky shapes,
one flat chamfer on every edge so it catches the light, flat shading, a small
set of bold colours (suit green, safety orange, dark steel) and glowing parts.

Conventions:
  * Blender +Y is the front of a model (glTF turns it into Godot's -Z).
  * A child's location is relative to its parent.
  * An empty whose name starts with "Spin" is spun by the game around its
    local Y (Godot forward), or around Z (Godot up) for "SpinUp".
  * finish_model() bakes the bevels and joins everything that doesn't move
    into one mesh per moving part, so each machine costs a few draw calls.
"""

import math
import os

import bpy
import textures
from mathutils import Matrix, Vector

OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models"))

# name: (colour, roughness, metallic)
PALETTE = {
    "green": ((0.10, 0.23, 0.08), 0.82, 0.0),
    "green_dark": ((0.05, 0.11, 0.045), 0.82, 0.0),
    "orange": ((0.78, 0.18, 0.02), 0.8, 0.0),
    "orange_dark": ((0.40, 0.08, 0.012), 0.82, 0.0),
    "steel": ((0.20, 0.21, 0.22), 0.6, 0.35),
    "steel_light": ((0.46, 0.47, 0.48), 0.5, 0.5),
    "dark": ((0.055, 0.06, 0.07), 0.6, 0.2),
    "rubber": ((0.03, 0.03, 0.035), 0.9, 0.0),
    "yellow": ((0.88, 0.56, 0.03), 0.8, 0.0),
    "white": ((0.82, 0.82, 0.80), 0.6, 0.0),
    "glass": ((0.12, 0.42, 0.50), 0.1, 0.2),
    "panel": ((0.05, 0.10, 0.26), 0.25, 0.4),
    "dark_rock": ((0.15, 0.13, 0.15), 0.9, 0.0),
    "glove": ((0.2, 0.2, 0.21), 0.85, 0.0),
    "sleeve": ((0.07, 0.075, 0.08), 0.9, 0.0),
    "brick": ((0.22, 0.10, 0.07), 0.9, 0.0),
}
EMISSIVE = {
    "furnace": ((1.0, 0.42, 0.06), 6.0),
    "molten": ((1.0, 0.62, 0.18), 8.0),
    "lamp": ((0.35, 0.95, 1.0), 4.0),
    "lumen": ((0.7, 0.35, 1.0), 5.0),
    "charge": ((0.4, 1.0, 0.45), 3.0),
    "warn": ((1.0, 0.25, 0.1), 3.0),
    "screen": ((0.25, 0.85, 0.75), 1.6),
    "crystal": ((1.0, 1.0, 1.0), 2.0),
}
_materials = {}
WEATHER_LIFT = 1.1


TEXTURED = {
    "green": "paint", "green_dark": "paint", "orange": "paint", "orange_dark": "paint",
    "yellow": "paint", "white": "paint", "dark": "paint",
    "steel": "steel", "steel_light": "steel", "rubber": "rubber",
    "dark_rock": "rock", "brick": "rock", "glove": "rubber", "sleeve": "rubber",
}


def mat(name):
    m = _materials.get(name)
    if m is not None and m.name in bpy.data.materials:
        return m
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    if name in EMISSIVE:
        color, strength = EMISSIVE[name]
        bsdf.inputs["Base Color"].default_value = (*color, 1.0)
        bsdf.inputs["Emission Color"].default_value = (*color, 1.0)
        bsdf.inputs["Emission Strength"].default_value = strength
        bsdf.inputs["Roughness"].default_value = 0.5
    else:
        color, rough, metal = PALETTE[name]
        # Weathering vertex colours multiply the base colour down by about
        # 0.85 on average, so paint goes on a little brighter to make up.
        color = tuple(min(c * WEATHER_LIFT, 1.0) for c in color)
        bsdf.inputs["Base Color"].default_value = (*color, 1.0)
        bsdf.inputs["Roughness"].default_value = rough
        bsdf.inputs["Metallic"].default_value = metal
        kind = TEXTURED.get(name)
        if kind:
            if kind == "paint":
                albedo, orm, normal = textures.paint_images(name, color)
                tint = None
            else:
                albedo, orm, normal = textures.neutral_images(kind)
                mean = textures.NEUTRAL_MEAN[kind]
                tint = tuple(min(c / mean, 1.0) for c in color)

            def tex(img, x, y):
                node = nt.nodes.new("ShaderNodeTexImage")
                node.image = img
                node.location = (x, y)
                return node

            ta = tex(albedo, -700, 300)
            if tint is None:
                nt.links.new(ta.outputs["Color"], bsdf.inputs["Base Color"])
            else:
                mix = nt.nodes.new("ShaderNodeMix")
                mix.data_type = "RGBA"
                mix.blend_type = "MULTIPLY"
                mix.inputs[0].default_value = 1.0
                nt.links.new(ta.outputs["Color"], mix.inputs[6])
                mix.inputs[7].default_value = (*tint, 1.0)
                nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
            to = tex(orm, -700, 0)
            sep = nt.nodes.new("ShaderNodeSeparateColor")
            nt.links.new(to.outputs["Color"], sep.inputs[0])
            nt.links.new(sep.outputs[1], bsdf.inputs["Roughness"])
            nt.links.new(sep.outputs[2], bsdf.inputs["Metallic"])
            tn = tex(normal, -700, -300)
            nm = nt.nodes.new("ShaderNodeNormalMap")
            nm.inputs["Strength"].default_value = 1.0
            nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
            nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    _materials[name] = m
    return m


def _finish(obj, material, bevel, parent):
    obj.data.materials.append(mat(material))
    if bevel > 0:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 1
        mod.limit_method = "ANGLE"
        mod.angle_limit = math.radians(35)
    if parent is not None:
        obj.parent = parent
    return obj


def empty(name, loc=(0, 0, 0), parent=None, rot=(0, 0, 0)):
    obj = bpy.data.objects.new(name, None)
    obj.empty_display_type = "PLAIN_AXES"
    obj.empty_display_size = 0.3
    obj.location = loc
    obj.rotation_euler = rot
    bpy.context.scene.collection.objects.link(obj)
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


def tube(name, radius, thickness, depth, loc, material, rot=(0, 0, 0), verts=12, bevel=0.0, parent=None):
    """A hollow ring around local Z (a flange, a wheel rim)."""
    ri = radius - thickness
    vs = []
    for z in (-depth / 2, depth / 2):
        for r in (radius, ri):
            for i in range(verts):
                a = i * math.tau / verts
                vs.append((math.cos(a) * r, math.sin(a) * r, z))
    def idx(zi, ri_, i):
        return zi * 2 * verts + ri_ * verts + (i % verts)
    faces = []
    for i in range(verts):
        faces.append([idx(0, 0, i), idx(0, 0, i + 1), idx(1, 0, i + 1), idx(1, 0, i)])  # outer
        faces.append([idx(0, 1, i + 1), idx(0, 1, i), idx(1, 1, i), idx(1, 1, i + 1)])  # inner
        faces.append([idx(1, 0, i), idx(1, 0, i + 1), idx(1, 1, i + 1), idx(1, 1, i)])  # top
        faces.append([idx(0, 0, i + 1), idx(0, 0, i), idx(0, 1, i), idx(0, 1, i + 1)])  # bottom
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vs, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = loc
    obj.rotation_euler = rot
    return _finish(obj, material, bevel, parent)


def prism(name, points2d, thickness, origin, u, v, material, bevel=0.0, parent=None):
    """Extrude a flat polygon (given in u, v coordinates) along u x v by thickness."""
    u = Vector(u).normalized()
    v = Vector(v).normalized()
    n = u.cross(v)
    o = Vector(origin)
    verts = []
    for s in (0.0, thickness):
        for (a, b) in points2d:
            verts.append(o + u * a + v * b + n * s)
    k = len(points2d)
    faces = [list(range(k))[::-1], list(range(k, 2 * k))]
    for i in range(k):
        j = (i + 1) % k
        faces.append([i, j, k + j, k + i])
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(p) for p in verts], [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return _finish(obj, material, bevel, parent)


def hazard(name, length, height, origin, u, v, parent=None, stripe=0.16, thickness=0.012, backing="dark"):
    """A black and yellow chevron band on a surface. origin is the band's centre on that surface."""
    u = Vector(u).normalized()
    v = Vector(v).normalized()
    n = u.cross(v)
    o = Vector(origin)
    root_pts = [(-length / 2, -height / 2), (length / 2, -height / 2), (length / 2, height / 2), (-length / 2, height / 2)]
    prism(name, root_pts, thickness, o, u, v, backing, parent=parent)
    lean = height * 0.8
    x = -length / 2 + stripe * 0.25
    i = 0
    while x + stripe * 0.5 + lean < length / 2 + 1e-4:
        pts = [(x, -height / 2 * 0.86), (x + stripe * 0.5, -height / 2 * 0.86), (x + stripe * 0.5 + lean * 0.86, height / 2 * 0.86), (x + lean * 0.86, height / 2 * 0.86)]
        prism(f"{name}_s{i}", pts, thickness * 1.6, o, u, v, "yellow", parent=parent)
        x += stripe
        i += 1


def bolts(name, points, radius, depth, material="steel_light", axis="Y", parent=None):
    rot = {"X": (0, math.pi / 2, 0), "Y": (math.pi / 2, 0, 0), "Z": (0, 0, 0)}[axis]
    for i, p in enumerate(points):
        cyl(f"{name}{i}", radius, depth, p, material, rot=rot, verts=6, bevel=0.0, parent=parent)


def slats(name, size, loc, count, material="dark", axis="Z", back="green_dark", parent=None, rot=(0, 0, 0)):
    """A vent: a dark recess crossed by slats. size is (w, depth, h) facing +Y."""
    root = empty(name, loc, parent, rot)
    w, d, h = size
    box(f"{name}_back", (w, d, h), (0, 0, 0), back, 0.01, parent=root)
    box(f"{name}_hole", (w * 0.86, d * 0.4, h * 0.82), (0, d * 0.35, 0), "rubber", 0.0, parent=root)
    if axis == "Z":
        for i in range(count):
            z = -h * 0.36 + i * (h * 0.72) / max(count - 1, 1)
            box(f"{name}_slat{i}", (w * 0.9, d * 0.3, h * 0.06), (0, d * 0.45, z), material, 0.0, rot=(0.5, 0, 0), parent=root)
    else:
        for i in range(count):
            x = -w * 0.38 + i * (w * 0.76) / max(count - 1, 1)
            box(f"{name}_slat{i}", (w * 0.06, d * 0.3, h * 0.88), (x, d * 0.45, 0), material, 0.0, parent=root)
    return root


def pipe(name, points, radius, material="steel", verts=8, parent=None):
    """A bent pipe through a list of points (rounded at the corners)."""
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = radius
    curve.bevel_resolution = max(verts // 4 - 1, 0)
    curve.use_fill_caps = True
    spline = curve.splines.new("POLY")
    spline.points.add(len(points) - 1)
    for p, c in zip(spline.points, points):
        p.co = (*c, 1.0)
    obj = bpy.data.objects.new(name, curve)
    bpy.context.scene.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    for o in bpy.context.selected_objects:
        o.select_set(False)
    obj.select_set(True)
    bpy.ops.object.convert(target="MESH")
    obj = bpy.context.active_object
    obj.name = name
    for poly in obj.data.polygons:
        poly.use_smooth = False
    return _finish(obj, material, 0.0, parent)


def turner(name, loc, axis="Y", parent=None):
    """An empty for a moving part whose local +Y lies along `axis`. Name it
    "Spin..." (turns while the machine works), "Turn..." (always whirrs) or
    "TurnSlow..." (always drifts round). Build its children around local Y."""
    rot = {"Y": (0, 0, 0), "X": (0, 0, -math.pi / 2), "Z": (math.pi / 2, 0, 0)}[axis]
    return empty(name, loc, parent, rot)


def fan(name, radius, blades, parent, blade_mat="steel_light", hub_mat="dark", depth=0.04):
    """Fan blades round local Y, for a turner()."""
    cyl(f"{name}Hub", radius * 0.25, depth * 1.6, (0, 0, 0), hub_mat, rot=(math.pi / 2, 0, 0), verts=8, bevel=0.0, parent=parent)
    for i in range(blades):
        a = i * math.tau / blades
        box(f"{name}Blade{i}", (radius * 0.75, depth * 0.35, radius * 0.34),
            (math.cos(a) * radius * 0.6, 0, math.sin(a) * radius * 0.6), blade_mat, 0.0, rot=(0, -a, 0), parent=parent).rotation_euler.rotate_axis("X", 0.5)


def radial(count, fn, phase=0.0):
    for i in range(count):
        fn(i, phase + i * math.tau / count)


def gear_y(name, radius, depth, teeth, loc, material, tooth_mat=None, parent=None):
    """A cutter wheel turning about Y: a hub with chunky square teeth around it."""
    root = cyl(name, radius * 0.78, depth, loc, material, rot=(math.pi / 2, 0, 0), verts=teeth, bevel=0.02, parent=parent)

    def tooth(i, a):
        off = Vector((math.cos(a) * radius * 0.86, 0, math.sin(a) * radius * 0.86))
        box(f"{name}_tooth{i}", (radius * 0.30, depth * 1.1, radius * 0.26), tuple(Vector(loc) + off),
            tooth_mat or material, bevel=0.012, rot=(0, -a, 0), parent=parent)

    radial(teeth, tooth)
    return root


def ladder(name, height, loc, parent=None, width=0.36, rot=(0, 0, 0)):
    root = empty(name, loc, parent, rot)
    for s in (-1, 1):
        box(f"{name}_rail{s}", (0.04, 0.04, height), (s * width / 2, 0, height / 2), "steel", 0.0, parent=root)
    n = int(height / 0.3)
    for i in range(n):
        box(f"{name}_rung{i}", (width, 0.03, 0.03), (0, 0, 0.2 + i * 0.3), "steel_light", 0.0, parent=root)
    return root


def gauge(name, loc, parent=None, axis="Y", radius=0.08):
    """A round dial with a white face and a red needle."""
    rot = {"X": (0, math.pi / 2, 0), "Y": (math.pi / 2, 0, 0), "-X": (0, -math.pi / 2, 0)}[axis]
    off = {"X": Vector((1, 0, 0)), "Y": Vector((0, 1, 0)), "-X": Vector((-1, 0, 0))}[axis]
    root = empty(name, loc, parent)
    cyl(f"{name}_rim", radius, 0.05, (0, 0, 0), "dark", rot=rot, verts=10, bevel=0.0, parent=root)
    cyl(f"{name}_face", radius * 0.8, 0.02, tuple(off * 0.02), "white", rot=rot, verts=10, bevel=0.0, parent=root)
    nd = box(f"{name}_needle", (0.012, 0.012, radius * 0.7), tuple(off * 0.035 + Vector((0, 0, radius * 0.2))), "warn", 0.0, parent=root)
    nd.rotation_euler = (0.0, 0.6, 0.0) if axis == "Y" else (0.6, 0.0, 0.0)
    return root


# ---------------------------------------------------------------------------
# Scene handling and export


def reset_scene():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for m in list(bpy.data.meshes):
        bpy.data.meshes.remove(m)
    for c in list(bpy.data.curves):
        bpy.data.curves.remove(c)
    _materials.clear()
    for m in list(bpy.data.materials):
        bpy.data.materials.remove(m)


def _owner(obj, root):
    """The node a mesh is merged into: the nearest Spin empty, or the root."""
    p = obj.parent
    while p is not None and p is not root:
        if p.type == "EMPTY" and p.name.startswith(("Spin", "Turn")):
            return p
        p = p.parent
    return root


def _select_only(objs, active):
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = active


def finish_model(root, keep_separate=("Crystal",), tile=1.0):
    """Bake modifiers, then join static parts into one mesh per owner."""
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    meshes = [o for o in bpy.data.objects if o.type == "MESH"]
    for o in meshes:
        me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
        o.modifiers.clear()
        o.data = me
    bpy.context.view_layer.update()

    groups = {}
    for o in meshes:
        owner = _owner(o, root)
        tag = next((k for k in keep_separate if o.name.startswith(k)), "")
        groups.setdefault((owner.name, tag), []).append(o)

    # Unparent every mesh (keeping where it is) so joining can't orphan anything.
    for o in meshes:
        mw = o.matrix_world.copy()
        o.parent = None
        o.matrix_world = mw
    bpy.context.view_layer.update()

    for (owner_name, tag), objs in groups.items():
        owner = bpy.data.objects[owner_name]
        active = objs[0]
        if len(objs) > 1:
            _select_only(objs, active)
            bpy.ops.object.join()
        joined = bpy.context.view_layer.objects.active if len(objs) > 1 else active
        base = owner.name.removeprefix("SpinUp").removeprefix("Spin").removeprefix("TurnSlow").removeprefix("Turn")
        joined.name = (tag + "s") if tag else (base + "Mesh" if owner is not root else "Hull")
        joined.data.name = joined.name
        mw = joined.matrix_world.copy()
        joined.parent = owner
        joined.matrix_parent_inverse = owner.matrix_world.inverted()
        joined.matrix_world = mw
        # Merge coincident vertices and flat shade: the chunky faceted look.
        _select_only([joined], joined)
        for poly in joined.data.polygons:
            poly.use_smooth = False
        box_uv(joined, tile)
        weather(joined)
    bpy.context.view_layer.update()


def box_uv(obj, tile):
    """Box-project UVs from world space: one texture tile covers `tile` metres.
    Each face is mapped along its dominant axis, so textures keep a constant
    scale over every part of a model."""
    me = obj.data
    mw = obj.matrix_world
    rot = mw.to_3x3()
    uv = me.uv_layers.active or me.uv_layers.new(name="UVMap")
    for extra in [l for l in me.uv_layers if l != uv]:
        me.uv_layers.remove(extra)
    uv = me.uv_layers[0]
    world = [mw @ v.co for v in me.vertices]
    for poly in me.polygons:
        n = rot @ poly.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for li in poly.loop_indices:
            p = world[me.loops[li].vertex_index]
            if az >= ax and az >= ay:
                c = (p.x, p.y)
            elif ax >= ay:
                c = (p.y, p.z)
            else:
                c = (p.x, p.z)
            uv.data[li].uv = (c[0] / tile + 0.37, c[1] / tile + 0.21)


def _hash01(x, y, z):
    h = math.sin(x * 127.1 + y * 311.7 + z * 74.7) * 43758.5453
    return h - math.floor(h)


def weather(obj, wear=1.0):
    """Paint a per-face colour attribute that the glTF export multiplies into the
    base colour: worn bright chamfers, grime low down and in shadowed undersides,
    and a little face-to-face mottling, for a hand-painted look on flat shading."""
    me = obj.data
    if not me.polygons:
        return
    mw = obj.matrix_world
    zs = [(mw @ v.co).z for v in me.vertices]
    z0, z1 = min(zs), max(zs)
    span = max(z1 - z0, 1e-4)
    attr = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
    emissive = {i for i, m in enumerate(me.materials) if m and m.name in EMISSIVE}
    for poly in me.polygons:
        if poly.material_index in emissive:
            c = (1.0, 1.0, 1.0)
        else:
            area = poly.area
            perim = sum((me.vertices[poly.vertices[i]].co - me.vertices[poly.vertices[i - 1]].co).length for i in range(len(poly.vertices)))
            thin = 4 * math.pi * area / max(perim * perim, 1e-9)
            centre = mw @ poly.center
            normal = (mw.to_3x3() @ poly.normal).normalized()
            t = (centre.z - z0) / span
            grime = 0.74 + 0.26 * min(1.0, t * 1.6)
            if normal.z < -0.3:
                grime *= 0.78
            elif normal.z > 0.6:
                grime = min(1.0, grime * 1.04)
            mottle = 0.93 + 0.1 * _hash01(round(centre.x, 2), round(centre.y, 2), round(centre.z, 2))
            k = grime * mottle * 0.9
            if thin < 0.3 and area < 0.02:
                k = 0.9 + 0.1 * wear
                c = (k, k * 0.98, k * 0.94)
            else:
                c = (k, k, k * 0.97)
        for li in poly.loop_indices:
            attr.data[li].color = (*[min(v, 1.0) for v in c], 1.0)
    me.color_attributes.active_color = attr


def export(name):
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name + ".glb")
    for o in bpy.context.view_layer.objects:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True, export_yup=True, export_vertex_color="ACTIVE", export_image_format="WEBP", export_image_quality=85)
    tris = sum(len(p.vertices) - 2 for o in bpy.data.objects if o.type == "MESH" for p in o.data.polygons)
    meshes = sum(1 for o in bpy.data.objects if o.type == "MESH")
    print(f"exported {path}  meshes={meshes} tris={tris}")
