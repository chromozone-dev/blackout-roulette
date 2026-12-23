"""Builds the Dentist's Mirror in Blender and exports it for the mod.

usage (tools/build-assets.ps1 runs this):
  blender -b --factory-startup --python assets/src/dentists_mirror_model.py -- <textures-dir> <out.glb> [<preview.png> <out.blend>]

Five objects:
  mirror  around the middle of its grip, upright, the glass to the front and tipped up a little. The grip is as thick as the
          game's magnifying glass's: other players hold it with the same hand (GRIP_R)
  live    what's in the glass when there's a round in the chamber: a disc just over it
  empty   and when there isn't
  smears  the dirt on it, over those
  cup     the enamel cup it stands in, and what the dentist left

What's in the glass is a picture of the mod's own revolver (mod/assets/revolver.glb, so build that first), looking into one chamber
from the front. The others are dark in both, and out of the glass once it holds still: dentists_mirror.gd moves the
picture, whose middle half is what fits in the glass.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blender_kit as kit  # noqa: E402
import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

GRIP_R = 0.118
BOTTOM, TOP = -0.5, 0.42   # the grip, from its middle
GROOVES = [0.16 + 0.125 * i for i in range(6)] # down from the top; dentists_mirror_textures.py has the same
NECK_R = 0.042
HEAD = (0.0, -0.075, 0.96) # the middle of the glass
HEAD_R, GLASS_R = 0.33, 0.29
TILT = math.radians(18)    # how far the glass is tipped up

CUP_R, CUP_FOOT, CUP_H = 0.3, 0.25, 0.6

CHAMBER_R = 0.235          # from the cylinder's middle to a chamber's (revolver.gd)
FRONT = 0.36               # the cylinder's front
SEAT = 0.378               # where a round's base sits, behind the middle
PICTURE = 0.6              # how much of the cylinder the picture is across
PIXELS = 192


def since(bm, first, change):
    """Moves every vert made after the first `first`."""
    for v in list(bm.verts)[first:]:
        v.co = change(v.co)


def in_head(co):
    """Lying flat, facing up, to where the glass is."""
    s, c = math.sin(TILT), math.cos(TILT)
    return Matrix(((1, 0, 0), (0, s, -c), (0, c, s))) @ co + Vector(HEAD)


# --- What's in the glass -----------------------------------------------------------------------------------

def look_in(tex_dir, loaded):
    """Renders the chamber on top, from the front, with a round in it or without. Returns the picture's path."""
    kit.reset()
    bpy.ops.import_scene.gltf(filepath=os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../mod/assets/revolver.glb"))
    scene = bpy.context.scene
    for o in bpy.data.objects:
        o.hide_render = o.name != "cylinder"
    for m in bpy.data.materials: # it has to show in a picture this small
        bsdf = m.node_tree.nodes.get("Principled BSDF") if m.use_nodes else None
        if bsdf:
            bsdf.inputs["Roughness"].default_value = 0.42
    if loaded:
        lead = kit.material("lead", (0.55, 0.36, 0.22), roughness=0.55, metallic=0.4)
        nose = bpy.data.objects["round"].copy()
        nose.data = nose.data.copy()
        nose.data.materials.clear()
        nose.data.materials.append(lead)
        scene.collection.objects.link(nose)
        nose.hide_render = False
        nose.location = (0.0, -SEAT, CHAMBER_R)
    dark = kit.material("dark", (0.003, 0.003, 0.003), roughness=1.0)
    for i in range(6): # nothing to be seen through any of them
        a = math.tau * i / 6
        back = bpy.data.objects.new("back%d" % i, bpy.data.meshes.new("back%d" % i))
        r, y = 0.125, -0.34 if i == 0 else 0.1
        ring = [(CHAMBER_R * math.sin(a) + r * math.cos(k * math.tau / 16), y, CHAMBER_R * math.cos(a) + r * math.sin(k * math.tau / 16)) for k in range(16)]
        back.data.from_pydata(ring, [], [tuple(range(16))])
        back.data.materials.append(dark)
        scene.collection.objects.link(back)
    world = bpy.data.worlds.new("room")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.035, 0.03, 0.026, 1)
    scene.world = world
    for where, power, size in (((-0.75, 1.5, 1.35), 30, 0.7), ((0.9, 1.3, 0.1), 9, 0.3)):
        lamp = bpy.data.objects.new("lamp", bpy.data.lights.new("lamp", "AREA"))
        lamp.data.energy, lamp.data.size, lamp.location = power, size, where
        lamp.rotation_euler = (Vector((0, FRONT, CHAMBER_R)) - lamp.location).to_track_quat("-Z", "Y").to_euler()
        scene.collection.objects.link(lamp)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    away = 1.7
    cam.data.angle = 2 * math.atan(PICTURE / 2 / away)
    cam.location = (0.0, FRONT + away, CHAMBER_R)
    cam.rotation_euler = (math.pi / 2, 0, math.pi)
    scene.collection.objects.link(cam)
    scene.camera = cam
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 96
    scene.cycles.seed = 1
    scene.render.resolution_x = scene.render.resolution_y = PIXELS
    scene.render.film_transparent = False
    scene.view_settings.view_transform = "Standard"
    path = os.path.join(tex_dir, "dentists_mirror_%s.png" % ("live" if loaded else "empty"))
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    return path


# --- The mirror ---------------------------------------------------------------------------------------------

def mirror(picture):
    grip = kit.material("grip", (1, 1, 1), roughness=0.9, image=picture("grip"))
    steel = kit.material("steel", (1, 1, 1), roughness=0.35, metallic=0.3, image=picture("steel"))
    glass = kit.material("glass", (1, 1, 1), roughness=0.15, image=picture("glass"))
    obj, bm, uv = kit.new_object("mirror", [grip, steel, glass])
    rng = random.Random(8)
    long = TOP - BOTTOM
    profile = [(0.0, BOTTOM), (GRIP_R * 0.72, BOTTOM + 0.004), (GRIP_R * 1.02, BOTTOM + 0.05)]
    for down in reversed(GROOVES):
        z = TOP - long * down
        profile += [(GRIP_R * rng.uniform(1.0, 1.07), z - 0.034), (GRIP_R * 0.86, z - 0.012), (GRIP_R * 0.86, z + 0.012), (GRIP_R * rng.uniform(1.0, 1.07), z + 0.034)]
    profile += [(GRIP_R * 1.0, TOP - 0.05), (GRIP_R * 0.8, TOP)]
    kit.lathe(bm, uv, profile, 0, sides=12, smooth=False)
    first = len(bm.verts)
    kit.lathe(bm, uv, [(GRIP_R * 0.8, TOP), (GRIP_R * 0.62, TOP + 0.03), (NECK_R * 1.1, TOP + 0.11), (NECK_R, TOP + 0.2), (NECK_R * 0.92, 0.72)], 1, sides=10)
    since(bm, first, lambda co: Vector((co.x, co.y - max(0.0, co.z - 0.5) ** 2 * 0.55, co.z))) # bent once too often
    first = len(bm.verts)
    back = 0.075
    kit.lathe(bm, uv, [(0.0, -back), (HEAD_R * 0.55, -back), (HEAD_R * 0.95, -back * 0.45), (HEAD_R, 0.0), (HEAD_R * 0.985, 0.028), (GLASS_R, 0.03), (GLASS_R, 0.0)], 1, sides=22)
    kit.disc(bm, uv, GLASS_R, 0.002, 2, sides=22)
    since(bm, first, in_head)
    # A knock on the rim.
    for v in bm.verts:
        near = (v.co - Vector((0.27, -0.16, 1.17))).length
        if near < 0.13:
            v.co += Vector((-0.03, 0.012, -0.03)) * (1 - near / 0.13)
    kit.finish(obj, bm)
    return obj


def over_glass(name, material, height, part):
    """A disc over the glass with the middle `part` of a picture."""
    obj, bm, uv = kit.new_object(name, [material])
    kit.disc(bm, uv, GLASS_R * 0.985, height, 0, sides=22)
    for f in bm.faces:
        for loop in f.loops:
            loop[uv].uv = [0.5 + (c - 0.5) * part for c in loop[uv].uv]
    since(bm, 0, in_head)
    # Not kit.finish: a flat disc has no outside, and this one faces up.
    bm.normal_update()
    bm.to_mesh(obj.data)
    bm.free()
    return obj


# --- The cup ------------------------------------------------------------------------------------------------

def tooth(bm, uv, where, turned, size, mat):
    """A back tooth on its side: a crown, and two roots going apart."""
    first = len(bm.verts)
    kit.loft(bm, uv, [(0.0, 0.0, 0.52), (0.30, 0.26, 0.55), (0.44, 0.40, 0.44), (0.42, 0.38, 0.2), (0.32, 0.30, 0.0)], mat, sides=8, n=3.0, smooth=False)
    for side in (-1, 1):
        root = len(bm.verts)
        kit.loft(bm, uv, [(0.17, 0.26, 0.04), (0.13, 0.18, -0.3), (0.05, 0.07, -0.62), (0.0, 0.0, -0.7)], mat, sides=6, n=2.0, smooth=False)
        since(bm, root, lambda co, s=side: Vector((co.x + s * (0.15 + 0.12 * max(0.0, -co.z)), co.y, co.z)))
    lying = Matrix.Rotation(turned, 3, "Z") @ Matrix.Rotation(math.radians(84), 3, "X")
    since(bm, first, lambda co: lying @ (co * size))
    low = min(v.co.z for v in list(bm.verts)[first:])
    since(bm, first, lambda co: co + Vector((*where, -low)))


def cup(picture):
    enamel = kit.material("enamel", (1, 1, 1), roughness=0.5, image=picture("cup"))
    inside = kit.material("inside", (0.03, 0.025, 0.02), roughness=1.0)
    bone = kit.material("tooth", (1, 1, 1), roughness=0.6, image=picture("tooth"))
    obj, bm, uv = kit.new_object("cup", [enamel, inside, bone])
    sides = 18
    kit.lathe(bm, uv, [(CUP_FOOT * 0.9, 0.0), (CUP_FOOT, 0.02), (CUP_FOOT + 0.02, 0.2), (CUP_R - 0.012, 0.52), (CUP_R + 0.012, CUP_H - 0.02), (CUP_R + 0.006, CUP_H)], 0, sides=sides, smooth=False)
    kit.lathe(bm, uv, [(CUP_R + 0.006, CUP_H), (CUP_R - 0.028, CUP_H - 0.012), (CUP_FOOT - 0.02, 0.06), (0.0, 0.06)], 1, sides=sides)
    for v in bm.verts: # the front of the picture is its middle; and it's been dropped
        v.co = Matrix.Rotation(math.radians(90), 3, "Z") @ v.co
        near = (v.co - Vector((0.27, -0.12, 0.5))).length
        if near < 0.24:
            v.co += Vector((-0.05, 0.022, -0.012)) * (1 - near / 0.24)
    tooth(bm, uv, (0.33, -0.34), math.radians(200), 0.2, 2)
    tooth(bm, uv, (0.06, -0.45), math.radians(95), 0.17, 2)
    kit.finish(obj, bm)
    return obj


def main():
    tex_dir, out_glb, out_png, out_blend = kit.args()
    for loaded in (True, False):
        look_in(tex_dir, loaded)
    kit.reset()
    picture = lambda name: os.path.join(tex_dir, "dentists_mirror_%s.png" % name)  # noqa: E731
    dirt = kit.material("smears", (0, 0, 0), alpha=0.99, image=picture("smears"))
    bsdf = dirt.node_tree.nodes["Principled BSDF"]
    dirt.node_tree.links.new(next(n for n in dirt.node_tree.nodes if n.type == "TEX_IMAGE").outputs["Alpha"], bsdf.inputs["Alpha"])
    all_of_it = [mirror(picture), cup(picture), over_glass("smears", dirt, 0.016, 1.0)]
    all_of_it += [over_glass(n, kit.material(n, (1, 1, 1), image=picture(n)), 0.009, 0.5) for n in ("live", "empty")]
    for o in all_of_it:
        o.data.calc_loop_triangles()
        print(o.name, len(o.data.loop_triangles), "triangles")
    kit.export(out_glb, all_of_it)
    if out_png:
        kit.preview(out_png, 0.4, 0.9)
    if out_blend:
        kit.save_blend(out_blend)


main()
