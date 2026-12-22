"""Builds the Liquid Courage hip flask in Blender and exports it for the mod.

usage (tools/build-assets.ps1 runs this):
  blender -b --factory-startup --python assets/src/courage_model.py -- <textures-dir> <out.glb> [<preview.png> <out.blend>]

One object: a flat steel flask with a few knocks in it, a peeling corner on its sticker (the rest
of the sticker is in the body's texture, so it follows the dents), and a screw cap (material
"lid", which the mod twists off in first person). No liquid: you can't see into a flask. About
the beer can's height so it can reuse its poses. The shape itself is in courage_shape.py.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blender_kit as kit  # noqa: E402
import courage_shape as shape  # noqa: E402

CAP = [(0.0, 0.58), (0.165, 0.58), (0.165, 0.76), (0.15, 0.79), (0.0, 0.8)]
SIDES = 40
RING_GAP = 0.09  # the straight part needs rings of its own, or there's nothing to dent


def rings():
    out = [shape.BODY[0]]
    for a, b in zip(shape.BODY, shape.BODY[1:]):
        steps = max(1, round((b[2] - a[2]) / RING_GAP))
        for k in range(1, steps + 1):
            out.append(tuple(p + (q - p) * k / steps for p, q in zip(a, b)))
    return out


def body(bm, uv, mat_index):
    rows = []
    for a, b, z in rings():
        rows.append([bm.verts.new(shape.dented((x, y, z))) for x, y in shape.outline(a, b, SIDES)])
    vs = [(z - shape.Z0) / (shape.Z1 - shape.Z0) for _, _, z in rings()]
    for i in range(len(rows) - 1):
        for k in range(SIDES):
            quad = [(rows[i][k], k, i), (rows[i][k + 1], k + 1, i), (rows[i + 1][k + 1], k + 1, i + 1), (rows[i + 1][k], k, i + 1)]
            _face(bm, uv, [(v, (col / SIDES, vs[row])) for v, col, row in quad], mat_index)
    # The base, with its own copy of the ring so its edge stays sharp.
    a, b, z = shape.BODY[0]
    base = [bm.verts.new(shape.dented((x, y, z))) for x, y in shape.outline(a, b, SIDES)]
    middle = bm.verts.new((0, 0, z))
    for k in range(SIDES):
        _face(bm, uv, [(middle, (k / SIDES, 0.05)), (base[k + 1], (k / SIDES, 0.0)), (base[k], ((k + 1) / SIDES, 0.0))], mat_index)


def flap(bm, uv, mat_index):
    """The sticker's top right corner, curling off the steel."""
    w, h, peel = shape.STICKER["w"] / 2, shape.STICKER["h"] / 2, shape.PEEL
    left, right = shape.on_sticker(w - peel, h), shape.on_sticker(w, h - peel)
    tip = shape.on_sticker(w, h)
    mid = ((left[0] + right[0]) / 2, (left[1] + right[1]) / 2)
    length = math.dist(mid, tip)
    out = ((tip[0] - mid[0]) / length, (tip[1] - mid[1]) / length)
    curl, steps = math.radians(125), 5
    radius = length / curl
    rows = []
    for i in range(steps + 1):
        s = i / steps
        along, lift = radius * math.sin(curl * s), radius * (1 - math.cos(curl * s))
        row = []
        for end in (left, right):
            x = mid[0] + (end[0] - mid[0]) * (1 - s * 0.94) + out[0] * along
            z = mid[1] + (end[1] - mid[1]) * (1 - s * 0.94) + out[1] * along
            base = shape.dented((end[0], shape.front_y(end[0]), end[1]))
            row.append(bm.verts.new((x, base[1] - 0.006 - lift, z)))
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        _face(bm, uv, [(a[0], (0, 0)), (a[1], (1, 0)), (b[1], (1, 1)), (b[0], (0, 1))], mat_index)


def _face(bm, uv, corners, mat_index):
    f = bm.faces.new([v for v, _ in corners])
    f.material_index = mat_index
    f.smooth = True
    for loop, (_, c) in zip(f.loops, corners):
        loop[uv].uv = c


def build(tex_dir):
    kit.reset()
    obj, bm, uv = kit.new_object("courage", [
        kit.material("steel", (1, 1, 1), roughness=0.45, metallic=0.35, image=os.path.join(tex_dir, "courage_body.png")),
        kit.material("sticker", (0.6, 0.52, 0.34), roughness=0.9),
        kit.material("lid", (0.62, 0.62, 0.6), roughness=0.45, metallic=0.4, image=os.path.join(tex_dir, "courage_cap.png")),
    ])
    body(bm, uv, 0)
    flap(bm, uv, 1)
    kit.lathe(bm, uv, CAP, 2, sides=12)
    kit.finish(obj, bm)
    return obj


def main():
    tex_dir, out_glb, out_png, out_blend = kit.args()
    obj = build(tex_dir)
    kit.export(out_glb, [obj])
    if out_png:
        kit.preview(out_png)
    if out_blend:
        kit.save_blend(out_blend)


main()
