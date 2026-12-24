"""Builds the pot in Blender and exports it for the mod: a pint glass with a handle, on a beer mat.

usage (tools/build-assets.ps1 runs this):
  blender -b --factory-startup --python assets/src/pot_model.py -- <textures-dir> <out.glb> [<preview.png> <out.blend>]

Objects the mod reads by name:
  glass  with a "liquid" surface: one drink fills it. Its origin is the middle of its bottom
  mat    what it stands on, its top at 0
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blender_kit as kit  # noqa: E402

# (radius, z): a thick bottom, ten flat sides, and a rim that catches the light.
BOTTOM = [(0.0, 0.0), (0.6, 0.0), (0.66, 0.06), (0.61, 0.17), (0.0, 0.17)]
SIDES = [(0.61, 0.17), (0.66, 1.5)]
RIM = [(0.66, 1.5), (0.72, 1.57), (0.72, 1.7), (0.62, 1.7), (0.6, 1.5)]
LIQUID = [(0.0, 0.2), (0.55, 0.2), (0.6, 1.5), (0.0, 1.5)]  # clear of the bottom, which would show through it
# The handle, seen from the side: (out, z), thick and square.
HANDLE = [(0.6, 1.36), (0.92, 1.36), (1.08, 1.2), (1.08, 0.62), (0.92, 0.42), (0.58, 0.36)]
HANDLE_W, HANDLE_T = 0.12, 0.075


def handle(bm, uv, mat_index):
    rings = []
    for i, (x, z) in enumerate(HANDLE):
        a, b = HANDLE[max(i - 1, 0)], HANDLE[min(i + 1, len(HANDLE) - 1)]
        dx, dz = b[0] - a[0], b[1] - a[1]
        n = math.hypot(dx, dz)
        ox, oz = -dz / n * HANDLE_T, dx / n * HANDLE_T
        rings.append([bm.verts.new((x + ox * s, y * HANDLE_W, z + oz * s)) for s, y in ((1, 1), (1, -1), (-1, -1), (-1, 1))])
    for a, b in zip(rings, rings[1:]):
        for k in range(4):
            f = bm.faces.new([a[k], a[(k + 1) % 4], b[(k + 1) % 4], b[k]])
            f.material_index = mat_index
            for loop in f.loops:
                loop[uv].uv = (0.5, 0.5)


def build(tex_dir):
    kit.reset()
    pot, bm, uv = kit.new_object("glass", [
        kit.material("glass", (0.80, 0.86, 0.78), alpha=0.3, roughness=0.08),
        kit.material("liquid", (0.5, 0.2, 0.03), alpha=0.8, roughness=0.15),
        kit.material("thick", (0.80, 0.86, 0.78), alpha=0.8, roughness=0.1),
    ])
    kit.lathe(bm, uv, LIQUID, 1, sides=10)
    kit.lathe(bm, uv, SIDES, 0, sides=10, smooth=False)
    kit.lathe(bm, uv, BOTTOM, 2, sides=10, smooth=False)
    kit.lathe(bm, uv, RIM, 2, sides=10, smooth=False)
    handle(bm, uv, 2)
    kit.finish(pot, bm)

    mat, bm, uv = kit.new_object("mat", [
        kit.material("board", (0.36, 0.28, 0.19), roughness=0.95),
        kit.material("print", (1, 1, 1), roughness=0.95, image=os.path.join(tex_dir, "pot_mat.png")),
    ])
    kit.lathe(bm, uv, [(1.1, -0.05), (1.1, 0.0)], 0, sides=20, smooth=False)
    kit.disc(bm, uv, 1.1, 0.0, 1, sides=20)
    kit.finish(mat, bm)
    return [pot, mat]


def main():
    tex_dir, out_glb, out_png, out_blend = kit.args()
    objects = build(tex_dir)
    kit.export(out_glb, objects)
    if out_png:
        kit.preview(out_png, look_at_z=0.7, distance=1.3)
    if out_blend:
        kit.save_blend(out_blend)


main()
