"""Builds the Liquid Courage hip flask in Blender and exports it for the mod.

usage (tools/build-assets.ps1 runs this):
  blender -b --factory-startup --python assets/src/courage_model.py -- <textures-dir> <out.glb> [<preview.png> <out.blend>]

One object: a flat steel flask (rounded-rectangle body, short neck), a leather wrap with a
brass plate, and a screw cap (material "lid", which the mod twists off in first person). No
liquid: you can't see into a flask. About the beer can's height so it can reuse its poses.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blender_kit as kit  # noqa: E402

# (half width, half depth, z), bottom to top. Flat and boxy (superellipse n=4) like a real flask.
BODY = [
    (0.0, 0.0, -0.86),
    (0.5, 0.17, -0.86),
    (0.56, 0.21, -0.8),
    (0.58, 0.22, -0.7),
    (0.58, 0.22, 0.3),
    (0.55, 0.2, 0.4),
    (0.42, 0.16, 0.48),
    (0.22, 0.13, 0.54),
    (0.13, 0.13, 0.57),
    (0.13, 0.13, 0.64),  # the neck's rim: lines up with the beer can's in first person
]
WRAP = (0.595, 0.235, -0.58, 0.18)  # a, b, z0, z1: sits just proud of the body
CAP = [(0.0, 0.58), (0.165, 0.58), (0.165, 0.76), (0.15, 0.79), (0.0, 0.8)]


def build(tex_dir):
    kit.reset()
    obj, bm, uv = kit.new_object("courage", [
        kit.material("steel", (0.7, 0.7, 0.68), roughness=0.32, metallic=0.45),
        kit.material("wrap", (1, 1, 1), roughness=0.85, image=os.path.join(tex_dir, "courage_wrap.png")),
        kit.material("lid", (0.62, 0.62, 0.6), roughness=0.45, metallic=0.4, image=os.path.join(tex_dir, "courage_cap.png")),
    ])
    kit.loft(bm, uv, BODY, 0)
    a, b, z0, z1 = WRAP
    kit.band(bm, uv, a, b, z0, z1, 1, sides=32)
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
