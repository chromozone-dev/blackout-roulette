"""Builds the Toe Tag in Blender and exports it for the mod.

usage (tools/build-assets.ps1 runs this):
  blender -b --factory-startup --python assets/src/toe_tag_model.py -- <textures-dir> <out.glb> [<preview.png> <out.blend>]

Three objects:
  tag    the card, upright around its own middle, written on in front. It's been folded, and it lies flat on its back: every
         bump is towards the front
  loop   its string, up from the hole in the card (the object's origin): moves with the card, or flops over
  spool  what it leans on until it's used: the rest of the string
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blender_kit as kit  # noqa: E402
import bpy  # noqa: E402
from mathutils import Vector  # noqa: E402

WIDE, TALL = 0.9, 1.3
CLIP = 0.2                              # the corners at the top
THICK = 0.014
HOLE = (0.0, TALL * (0.5 - 47 / 512))   # toe_tag_textures.py paints it there
FOLD = [(-WIDE / 2, TALL * (0.5 - 322 / 512)), (WIDE / 2, TALL * (0.5 - 298 / 512))]
LOOP = 0.46                             # how far the string goes up
SPOOL_R, SPOOL_H = 0.27, 0.84


def out(x, z):
    """How far the card comes to the front there: a fold across, one corner turned up, and a buckle."""
    line = FOLD[0][1] + (FOLD[1][1] - FOLD[0][1]) * (x / WIDE + 0.5)
    bump = 0.085 * max(0.0, 1.0 - abs(z - line) / 0.6)
    corner = (x - 0.24) + (-0.42 - z)   # past this it's folded over
    ear = 0.5 * max(0.0, corner)
    return bump + ear + 0.012 * (1 + math.sin(x * 9 + z * 4)) * (1 - abs(2 * x / WIDE))


def tag(picture):
    front = kit.material("front", (1, 1, 1), roughness=0.95, image=picture("front"))
    back = kit.material("back", (1, 1, 1), roughness=0.95, image=picture("back"))
    obj, bm, uv = kit.new_object("tag", [front, back])
    rows = [-TALL / 2, -0.54, -0.42, -0.3, -0.18, None, 0.04, 0.2, 0.34, TALL / 2 - CLIP, TALL / 2 - CLIP / 2, TALL / 2]
    cols = [-1.0, -0.72, -0.36, 0.0, 0.36, 0.6, 0.8, 1.0]
    sides = []
    for side in (0, 1): # the front, the back
        grid = []
        for z in rows:
            half = WIDE / 2 - max(0.0, (z if z is not None else 0) - (TALL / 2 - CLIP))
            row = []
            for u in cols:
                x = u * half
                at = z if z is not None else FOLD[0][1] + (FOLD[1][1] - FOLD[0][1]) * (x / WIDE + 0.5)
                row.append((bm.verts.new((x, -out(x, at) - (THICK if side == 0 else 0.0), at)), x, at))
            grid.append(row)
        for i in range(len(rows) - 1):
            for k in range(len(cols) - 1):
                quad = [grid[i][k], grid[i][k + 1], grid[i + 1][k + 1], grid[i + 1][k]]
                f = bm.faces.new([v[0] for v in (quad if side == 0 else reversed(quad))])
                f.material_index = side
                for loop in f.loops:
                    x, z = next((v[1], v[2]) for v in quad if v[0] == loop.vert)
                    loop[uv].uv = (0.5 + (x if side == 0 else -x) / WIDE, 0.5 + z / TALL)
        sides.append(grid)
    rim = lambda g: [g[0][k][0] for k in range(len(cols))] + [row[-1][0] for row in g[1:]] + [g[-1][k][0] for k in range(len(cols) - 2, -1, -1)] + [row[0][0] for row in g[-2:0:-1]]  # noqa: E731
    a, b = rim(sides[0]), rim(sides[1])
    for i in range(len(a)): # its edge, as grubby as the corner of the back
        j = (i + 1) % len(a)
        f = bm.faces.new([a[i], b[i], b[j], a[j]])
        f.material_index = 1
        for loop in f.loops:
            loop[uv].uv = (0.03, 0.03)
    bm.normal_update()
    bm.to_mesh(obj.data)
    bm.free()
    return obj


def tube(bm, uv, path, radius, mat, sides=5):
    """Along `path`. Rings are never twisted much: a string doesn't show it."""
    rings = []
    for i, p in enumerate(path):
        along = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
        side = along.cross(Vector((0, 1, 0))).normalized()
        up = side.cross(along)
        rings.append([bm.verts.new(p + (side * math.cos(k * math.tau / sides) + up * math.sin(k * math.tau / sides)) * radius) for k in range(sides)])
    for i in range(len(rings) - 1):
        for k in range(sides):
            f = bm.faces.new([rings[i][k], rings[i][(k + 1) % sides], rings[i + 1][(k + 1) % sides], rings[i + 1][k]])
            f.material_index = mat
            for loop in f.loops:
                ring = rings[i] if loop.vert in rings[i] else rings[i + 1]
                loop[uv].uv = (ring.index(loop.vert) / sides, (i if ring is rings[i] else i + 1) * 0.3)
    for ring in (rings[0], rings[-1]):
        f = bm.faces.new(ring)
        f.material_index = mat


def loop(picture):
    """Out of the hole in front, up round nothing, and back into it from behind; tied where it comes together."""
    string = kit.material("twine", (1, 1, 1), roughness=1.0, image=picture("twine"))
    obj, bm, uv = kit.new_object("loop", [string])
    rng = random.Random(3)
    y = -out(*HOLE) - THICK
    path = [Vector((-0.012, y + 0.006, -0.02)), Vector((-0.02, y - 0.03, 0.03)), Vector((-0.012, y - 0.02, 0.1))]
    for k in range(1, 14): # a drop hanging from its point
        t = k / 14 * math.tau
        path.append(Vector((-0.125 * math.sin(t) * math.sin(t / 2) + rng.uniform(-0.004, 0.004), y - 0.014, 0.1 + (LOOP - 0.1) * math.sin(t / 2) ** 0.8)))
    path += [Vector((0.014, y - 0.01, 0.1)), Vector((0.01, y + 0.004, 0.11 - 0.05))]
    tube(bm, uv, path, 0.0165, 0)
    knot = [Vector((-0.035, y - 0.012, 0.1)), Vector((0.0, y - 0.034, 0.112)), Vector((0.035, y - 0.012, 0.104)), Vector((0.06, y - 0.02, 0.15))]
    tube(bm, uv, knot, 0.02, 0)
    kit.finish(obj, bm)
    obj.location = (HOLE[0], 0, HOLE[1])
    return obj


def spool(picture):
    wood = kit.material("wood", (1, 1, 1), roughness=0.9, image=picture("wood"))
    string = kit.material("twine", (1, 1, 1), roughness=1.0, image=picture("twine"))
    obj, bm, uv = kit.new_object("spool", [wood, string])
    r, h, rim = SPOOL_R, SPOOL_H, 0.07
    kit.lathe(bm, uv, [(0.0, 0.0), (r, 0.0), (r + 0.015, rim * 0.5), (r, rim), (r * 0.6, rim)], 0, sides=14, smooth=False)
    wound = [(r * 0.6, rim), (r * 0.86, rim + 0.01), (r * 0.94, h * 0.35), (r * 0.9, h * 0.62), (r * 0.8, h - rim - 0.02), (r * 0.5, h - rim)]
    kit.lathe(bm, uv, wound, 1, sides=14)
    kit.lathe(bm, uv, [(r * 0.5, h - rim), (r, h - rim), (r + 0.015, h - rim * 0.5), (r, h), (0.07, h), (0.065, h - 0.05), (0.0, h - 0.05)], 0, sides=14, smooth=False)
    end = [Vector((0.2, -0.13, 0.2)), Vector((0.29, -0.1, 0.07)), Vector((0.36, -0.12, 0.018)), Vector((0.43, -0.2, 0.018)), Vector((0.42, -0.31, 0.018)), Vector((0.5, -0.36, 0.018))]
    tube(bm, uv, end, 0.018, 1)
    kit.finish(obj, bm)
    return obj


def main():
    tex_dir, out_glb, out_png, out_blend = kit.args()
    kit.reset()
    picture = lambda name: os.path.join(tex_dir, "toe_tag_%s.png" % name)  # noqa: E731
    all_of_it = [tag(picture), loop(picture), spool(picture)]
    for o in all_of_it:
        o.data.calc_loop_triangles()
        print(o.name, len(o.data.loop_triangles), "triangles")
    kit.export(out_glb, all_of_it)
    if out_png:
        kit.preview(out_png, 0.0, 0.9)
    if out_blend:
        kit.save_blend(out_blend)


main()
