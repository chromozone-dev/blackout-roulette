"""Builds Round on the House in Blender and exports it for the mod: a round bar tray and a shot
glass, as separate objects.

usage (tools/build-assets.ps1 runs this):
  blender -b --factory-startup --python assets/src/house_model.py -- <textures-dir> <out.glb> [<preview.png> <out.blend>]

Objects the mod reads by name:
  tray     what stands on the table (no glasses; the mod adds them)
  glass    one shot glass with a "liquid" surface: the mod stands one on each spot on the tray
           (each sloshes on its own) and puts one in the drinker's hand
  spot.*   empties where the glasses stand: on the tray's floor, glass bottom centre
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blender_kit as kit  # noqa: E402

TRAY_R = 0.8
FLOOR = 0.05
# (radius, z) profile of the tray's underside and rim, from the centre of the bottom out and up
# and back in to the floor; the floor itself is a printed disc.
TRAY = [(0.0, 0.0), (TRAY_R - 0.05, 0.0), (TRAY_R, 0.02), (TRAY_R + 0.05, 0.15), (TRAY_R + 0.01, 0.16), (TRAY_R - 0.04, FLOOR)]
# A thick-bottomed shot glass, about a third of the beer can's height. Its origin is its centre.
GLASS = [(0.0, -0.31), (0.2, -0.31), (0.215, -0.27), (0.26, 0.31)]
LIQUID = [(0.0, -0.19), (0.208, -0.19), (0.247, 0.29), (0.0, 0.29)]
SPOTS = [(-0.3, -0.3), (0.3, -0.3), (-0.3, 0.3), (0.3, 0.3)]


def build(tex_dir):
    kit.reset()
    tray, bm, uv = kit.new_object("tray", [
        kit.material("enamel", (0.45, 0.08, 0.06), roughness=0.4),
        kit.material("print", (1, 1, 1), roughness=0.4, image=os.path.join(tex_dir, "house_tray.png")),
    ])
    kit.lathe(bm, uv, TRAY, 0, sides=24, smooth=False)
    kit.disc(bm, uv, TRAY_R - 0.04, FLOOR, 1, sides=24)
    kit.finish(tray, bm)

    glass, bm, uv = kit.new_object("glass", [
        kit.material("glass", (0.8, 0.86, 0.84), alpha=0.25, roughness=0.06),
        kit.material("liquid", (0.6, 0.08, 0.05), alpha=0.7, roughness=0.15),
    ])
    kit.lathe(bm, uv, LIQUID, 1, sides=12)
    kit.lathe(bm, uv, GLASS, 0, sides=12)
    kit.finish(glass, bm)

    spots = [kit.empty("spot.%d" % i, (x, y, FLOOR)) for i, (x, y) in enumerate(SPOTS)]
    return tray, glass, spots


def preview_scene(glass):
    """For the preview only: glasses on the tray, as the mod stands them."""
    import bpy
    for i, (x, y) in enumerate(SPOTS):
        g = glass.copy()
        g.location = (x, y, FLOOR - GLASS[0][1])
        bpy.context.scene.collection.objects.link(g)


def main():
    tex_dir, out_glb, out_png, out_blend = kit.args()
    tray, glass, spots = build(tex_dir)
    glass.location = (0.0, 0.0, 0.0)
    kit.export(out_glb, [tray, glass] + spots)
    if out_png:
        preview_scene(glass)
        glass.hide_render = True
        kit.preview(out_png)
    if out_blend:
        kit.save_blend(out_blend)


main()
