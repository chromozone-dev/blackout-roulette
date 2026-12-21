"""Builds the Moonshine jar in Blender and exports it for the mod.

usage (tools/build-assets.ps1 runs this):
  blender -b --factory-startup --python assets/src/moonshine_model.py -- <textures-dir> <out.glb> [<preview.png> <out.blend>]

One object, four materials (glass, liquid, lid, label), about the size of the game's beer can
(1.2 wide, 1.9 tall, origin at the centre) so it can reuse the beer's hand poses and table
offsets. Low poly (16 sides): the game renders at 960x540, so detail would be lost anyway.
"""
import math
import os
import sys

import bmesh
import bpy

SIDES = 16

# (radius, z) profiles, bottom to top.
GLASS = [(0.0, -0.95), (0.55, -0.95), (0.6, -0.89), (0.6, 0.36), (0.53, 0.53), (0.47, 0.6), (0.47, 0.68)]
# The liquid fills the whole inside: the mod's shader (mod/game/fx/liquid.gd) cuts it off at the
# surface and sloshes it. The material must be called "liquid" for the mod to find it.
LIQUID = [(0.0, -0.9), (0.555, -0.9), (0.555, 0.34), (0.49, 0.5), (0.43, 0.58), (0.43, 0.64), (0.0, 0.64)]
LID = [(0.49, 0.64), (0.505, 0.67), (0.505, 0.86), (0.48, 0.9), (0.3, 0.93), (0.0, 0.94)]
LABEL_Z = (-0.52, 0.24)
LABEL_ARC = math.radians(170)  # centred on the jar's front (-Y in Blender = +Z in Godot)
LABEL_R = 0.607


def args():
    a = sys.argv[sys.argv.index("--") + 1:]
    return a[0], a[1], (a[2] if len(a) > 2 else None), (a[3] if len(a) > 3 else None)


def material(name, color, alpha=1.0, roughness=0.6, metallic=0.0, image=None):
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


def lathe(bm, uv, profile, mat_index, sides=SIDES, smooth=True):
    """Revolve a (radius, z) profile around Z. Points with radius 0 become single poles."""
    rings = []
    total = sum(math.dist(profile[i], profile[i + 1]) for i in range(len(profile) - 1)) or 1.0
    run = 0.0
    vs = []
    for i, (r, z) in enumerate(profile):
        if i:
            run += math.dist(profile[i - 1], profile[i])
        vs.append(run / total)
        if r == 0.0:
            rings.append([bm.verts.new((0.0, 0.0, z))])
        else:
            rings.append([bm.verts.new((r * math.cos(2 * math.pi * k / sides), r * math.sin(2 * math.pi * k / sides), z)) for k in range(sides)])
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
                co = loop.vert.co
                u = (math.atan2(co.y, co.x) / (2 * math.pi)) % 1.0
                if k2 == 0 and u < 0.01:
                    u = 1.0  # close the seam
                v = vs[i] if loop.vert in a else vs[i + 1]
                loop[uv].uv = (u, v)


def label(bm, uv, mat_index, sides=24):
    z0, z1 = LABEL_Z
    start = -math.pi / 2 - LABEL_ARC / 2
    bottom, top = [], []
    for k in range(sides + 1):
        t = start + LABEL_ARC * k / sides
        bottom.append(bm.verts.new((LABEL_R * math.cos(t), LABEL_R * math.sin(t), z0)))
        top.append(bm.verts.new((LABEL_R * math.cos(t), LABEL_R * math.sin(t), z1)))
    for k in range(sides):
        f = bm.faces.new([bottom[k], bottom[k + 1], top[k + 1], top[k]])
        f.material_index = mat_index
        f.smooth = True
        uvs = [(k / sides, 0.0), ((k + 1) / sides, 0.0), ((k + 1) / sides, 1.0), (k / sides, 1.0)]
        for loop, c in zip(f.loops, uvs):
            loop[uv].uv = c


def build(tex_dir):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mesh = bpy.data.meshes.new("moonshine")
    obj = bpy.data.objects.new("moonshine", mesh)
    bpy.context.scene.collection.objects.link(obj)
    for m in (
        material("glass", (0.78, 0.84, 0.8), alpha=0.2, roughness=0.08),
        material("liquid", (0.93, 0.86, 0.62), alpha=0.6, roughness=0.15),
        material("lid", (0.6, 0.6, 0.56), roughness=0.65, metallic=0.15, image=os.path.join(tex_dir, "moonshine_lid.png")),
        material("label", (1, 1, 1), roughness=0.9, image=os.path.join(tex_dir, "moonshine_label.png")),
    ):
        mesh.materials.append(m)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    lathe(bm, uv, LIQUID, 1)
    lathe(bm, uv, GLASS, 0)
    lathe(bm, uv, LID, 2)
    label(bm, uv, 3)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    return obj


def preview(path, obj):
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
    cam.location = (2.2, -3.4, 1.1)
    cam.rotation_euler = (math.radians(77), 0, math.radians(33))
    scene.camera = cam
    for loc, energy in (((3, -2, 4), 900), ((-3, -1, 2), 250)):
        light = bpy.data.objects.new("light", bpy.data.lights.new("light", "POINT"))
        light.data.energy = energy
        light.location = loc
        scene.collection.objects.link(light)
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def main():
    tex_dir, out_glb, out_png, out_blend = args()
    obj = build(tex_dir)
    os.makedirs(os.path.dirname(os.path.abspath(out_glb)), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.ops.export_scene.gltf(filepath=out_glb, export_format="GLB", use_selection=True, export_apply=True)
    print("exported", out_glb)
    if out_png:
        preview(out_png, obj)
        print("preview", out_png)
    if out_blend:
        bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(out_blend))
        print("saved", out_blend)


main()
