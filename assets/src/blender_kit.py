"""Shared helpers for the item model scripts (run inside headless Blender).

Every model is built from code: profiles revolved around Z (`lathe`), stacked rounded-rectangle
rings (`loft`), bands for labels (`band`) and flat discs (`disc`). Blender is Z up and the
front is -Y; Godot reads that as Y up and +Z front.
"""
import math
import os
import sys

import bmesh
import bpy


def args():
    """<textures-dir> <out.glb> [<preview.png> <out.blend>] after the `--`."""
    a = sys.argv[sys.argv.index("--") + 1:]
    return a[0], a[1], (a[2] if len(a) > 2 else None), (a[3] if len(a) > 3 else None)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name, color, alpha=1.0, roughness=0.6, metallic=0.0, image=None):
    """`name` matters to the mod: "liquid" is filled by its shader, "lid" comes off in first
    person."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if alpha < 1.0:
        bsdf.inputs["Alpha"].default_value = alpha
        for attr, value in (("surface_render_method", "BLENDED"), ("blend_method", "BLEND")):
            if hasattr(m, attr):
                try:
                    setattr(m, attr, value)
                except (TypeError, AttributeError):
                    pass
    if image:
        tex = m.node_tree.nodes.new("ShaderNodeTexImage")
        tex.image = bpy.data.images.load(image)
        m.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    return m


def new_object(name, materials):
    """An empty mesh object in the scene with `materials`, and a bmesh + UV layer to fill."""
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    for m in materials:
        mesh.materials.append(m)
    bm = bmesh.new()
    return obj, bm, bm.loops.layers.uv.new("UVMap")


def finish(obj, bm):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()


def _rings_to_faces(bm, uv, rings, vs, mat_index, smooth, u_of):
    sides = max(len(r) for r in rings)
    for i in range(len(rings) - 1):
        a, b = rings[i], rings[i + 1]
        for k in range(sides):
            k2 = (k + 1) % sides
            if len(a) == 1:
                quad = [a[0], b[k], b[k2]]
            elif len(b) == 1:
                quad = [a[k], a[k2], b[0]]
            else:
                quad = [a[k], a[k2], b[k2], b[k]]
            f = bm.faces.new(quad)
            f.material_index = mat_index
            f.smooth = smooth
            for loop in f.loops:
                u = u_of(loop.vert.co)
                if k2 == 0 and u < 0.01:
                    u = 1.0  # close the seam
                v = vs[i] if loop.vert in a else vs[i + 1]
                loop[uv].uv = (u, v)


def _arc_v(points):
    total = sum(math.dist(points[i], points[i + 1]) for i in range(len(points) - 1)) or 1.0
    run, vs = 0.0, []
    for i, p in enumerate(points):
        if i:
            run += math.dist(points[i - 1], p)
        vs.append(run / total)
    return vs


def _u_around(co):
    return (math.atan2(co.y, co.x) / (2 * math.pi)) % 1.0


def lathe(bm, uv, profile, mat_index, sides=16, smooth=True):
    """Revolve a (radius, z) profile around Z. Points with radius 0 become single poles."""
    rings = []
    for r, z in profile:
        if r == 0.0:
            rings.append([bm.verts.new((0.0, 0.0, z))])
        else:
            rings.append([bm.verts.new((r * math.cos(2 * math.pi * k / sides), r * math.sin(2 * math.pi * k / sides), z)) for k in range(sides)])
    _rings_to_faces(bm, uv, rings, _arc_v(profile), mat_index, smooth, _u_around)


def _superellipse(a, b, t, n=4.0):
    c, s = math.cos(t), math.sin(t)
    return (a * math.copysign(abs(c) ** (2 / n), c), b * math.copysign(abs(s) ** (2 / n), s))


def loft(bm, uv, rings_spec, mat_index, sides=24, n=4.0, smooth=True):
    """Stack rounded rectangles: rings_spec is [(half_width_x, half_depth_y, z)], bottom to top.
    A ring with half width 0 is a pole. n: 2 is an ellipse, higher is boxier."""
    rings = []
    for a, b, z in rings_spec:
        if a == 0.0:
            rings.append([bm.verts.new((0.0, 0.0, z))])
        else:
            rings.append([bm.verts.new((*_superellipse(a, b, 2 * math.pi * k / sides, n), z)) for k in range(sides)])
    _rings_to_faces(bm, uv, rings, _arc_v([(max(a, b), z) for a, b, z in rings_spec]), mat_index, smooth, _u_around)


def band(bm, uv, a, b, z0, z1, mat_index, sides=32, n=4.0, arc=2 * math.pi):
    """A label wrapped around a rounded rectangle (half sizes a, b), `arc` wide and centred on
    the front (-Y): u = 0.5 is the middle of the front, v runs bottom to top. u follows the
    distance around the outline, so artwork keeps its proportions on the flat sides."""
    start = -math.pi / 2 - arc / 2
    outline = [_superellipse(a, b, start + arc * k / sides, n) for k in range(sides + 1)]
    us = [0.0]
    for p, q in zip(outline, outline[1:]):
        us.append(us[-1] + math.dist(p, q))
    us = [u / us[-1] for u in us]
    bottom, top = [], []
    for x, y in outline:
        bottom.append(bm.verts.new((x, y, z0)))
        top.append(bm.verts.new((x, y, z1)))
    for k in range(sides):
        f = bm.faces.new([bottom[k], bottom[k + 1], top[k + 1], top[k]])
        f.material_index = mat_index
        f.smooth = True
        uvs = [(us[k], 0.0), (us[k + 1], 0.0), (us[k + 1], 1.0), (us[k], 1.0)]
        for loop, c in zip(f.loops, uvs):
            loop[uv].uv = c


def disc(bm, uv, radius, z, mat_index, sides=24, up=True):
    """A flat disc facing up (or down), UV mapped straight down onto the image (front = the
    bottom edge of the image)."""
    centre = bm.verts.new((0.0, 0.0, z))
    ring = [bm.verts.new((radius * math.cos(2 * math.pi * k / sides), radius * math.sin(2 * math.pi * k / sides), z)) for k in range(sides)]
    for k in range(sides):
        tri = [centre, ring[k], ring[(k + 1) % sides]]
        f = bm.faces.new(tri if up else list(reversed(tri)))
        f.material_index = mat_index
        for loop in f.loops:
            co = loop.vert.co
            loop[uv].uv = (0.5 + co.x / (2 * radius), 0.5 + co.y / (2 * radius))


def empty(name, location):
    """A marker the mod reads by name (e.g. where the glasses stand on the tray)."""
    e = bpy.data.objects.new(name, None)
    e.location = location
    bpy.context.scene.collection.objects.link(e)
    return e


def export(path, objects):
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True)
    print("exported", path)


def preview(path, look_at_z=0.0, distance=1.0):
    """A quick render to eyeball the model (assets/build/*_preview.png)."""
    scene = bpy.context.scene
    engines = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
    scene.render.engine = next((e for e in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT") if e in engines), engines[0])
    scene.render.resolution_x = scene.render.resolution_y = 420
    world = bpy.data.worlds.new("world")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.05, 0.045, 0.04, 1)
    scene.world = world
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    scene.collection.objects.link(cam)
    cam.location = (2.2 * distance, -3.4 * distance, 1.1 * distance + look_at_z)
    cam.rotation_euler = (math.radians(77), 0, math.radians(33))
    scene.camera = cam
    for loc, energy in (((3, -2, 4), 900), ((-3, -1, 2), 250)):
        light = bpy.data.objects.new("light", bpy.data.lights.new("light", "POINT"))
        light.data.energy = energy
        light.location = loc
        scene.collection.objects.link(light)
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("preview", path)


def save_blend(path):
    bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(path))
    print("saved", path)
