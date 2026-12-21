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

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blender_kit as kit  # noqa: E402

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


def build(tex_dir):
    kit.reset()
    obj, bm, uv = kit.new_object("moonshine", [
        kit.material("glass", (0.78, 0.84, 0.8), alpha=0.2, roughness=0.08),
        kit.material("liquid", (0.93, 0.86, 0.62), alpha=0.6, roughness=0.15),
        kit.material("lid", (0.6, 0.6, 0.56), roughness=0.65, metallic=0.15, image=os.path.join(tex_dir, "moonshine_lid.png")),
        kit.material("label", (1, 1, 1), roughness=0.9, image=os.path.join(tex_dir, "moonshine_label.png")),
    ])
    kit.lathe(bm, uv, LIQUID, 1, SIDES)
    kit.lathe(bm, uv, GLASS, 0, SIDES)
    kit.lathe(bm, uv, LID, 2, SIDES)
    kit.band(bm, uv, LABEL_R, LABEL_R, LABEL_Z[0], LABEL_Z[1], 3, sides=24, n=2.0, arc=LABEL_ARC)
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
