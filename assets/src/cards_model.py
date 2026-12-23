"""Builds the playing cards for Liar's Deck in Blender and exports them for the mod.

usage (tools/build-assets.ps1 runs this):
  blender -b --factory-startup --python assets/src/cards_model.py -- <textures-dir> <out.glb> [<preview.png> <out.blend>]

Seven objects, all around the origin, the card's middle: `ace`, `king`, `queen`, `joker`, `chaos`, `master`, and
`blank` for a card nobody here knows. They stand upright: what's on them faces -Y (Godot's +Z), their top is +Z (Godot's +Y). They're a
little bent, all the same way, so they catch the light like something that's been held.

What's painted where, and what a card measures, is in cards_textures.py.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blender_kit as kit  # noqa: E402
import cards_textures as art  # noqa: E402

THICK = 0.012  # card.gd's THICK
BEND = 0.035   # card.gd's BEND: how far its middle stands out towards whoever holds it


def outline():
    """[(x, half as high as the card is there)], left to right: the corners are cut round."""
    w, h, c = art.WIDTH / 2, art.HEIGHT / 2, art.CORNER
    left = [(-w, h - c), (-w + c * 0.3, h - c * 0.3), (-w + c, h), (-w * 0.45, h), (0.0, h)]
    return left + [(-x, y) for x, y in reversed(left[:-1])]


def bent(x):
    return -BEND * (1.0 - (2.0 * x / art.WIDTH) ** 2)


def uv_of(name, x, z, mirrored):
    x0, y0, x1, y1 = art.box(name)
    u, v = x / art.WIDTH + 0.5, 0.5 - z / art.HEIGHT
    if mirrored:
        u = 1.0 - u
    return ((x0 + 0.5 + u * (x1 - x0 - 1)) / art.SHEET[0], 1.0 - (y0 + 0.5 + v * (y1 - y0 - 1)) / art.SHEET[1])


def card(name, material):
    obj, bm, uv = kit.new_object(name, [material])
    rows = {}
    for side, y in (("front", -THICK / 2), ("back", THICK / 2)):
        rows[side] = [[bm.verts.new((x, bent(x) + y, z * h)) for z in (-1, 1)] for x, h in outline()]

    def face(verts, coords, smooth):
        f = bm.faces.new(verts)
        f.smooth = smooth
        for loop, c in zip(f.loops, coords):
            loop[uv].uv = c

    n = len(rows["front"])
    for i in range(n - 1):
        for side, picture in (("front", name), ("back", "back")):
            a, b = rows[side][i], rows[side][i + 1]
            verts = [a[0], b[0], b[1], a[1]]
            face(verts, [uv_of(picture, v.co.x, v.co.z, side == "back") for v in verts], True)

    # Around it: the paper's edge, a strip of the picture's bottom.
    loop = [(s, i, k) for k, order in ((0, range(n)), (1, reversed(range(n)))) for i in order for s in ("front",)]
    x0, y0, x1, y1 = art.EDGE
    for j in range(len(loop)):
        (_, i, k), (_, i2, k2) = loop[j], loop[(j + 1) % len(loop)]
        u0, u1 = (x0 + 4 + j * 24) / art.SHEET[0], (x0 + 4 + (j + 1) * 24) / art.SHEET[0]
        low, high = 1.0 - (y1 - 6) / art.SHEET[1], 1.0 - (y0 + 6) / art.SHEET[1]
        face([rows["front"][i][k], rows["front"][i2][k2], rows["back"][i2][k2], rows["back"][i][k]], [(u0, low), (u1, low), (u1, high), (u0, high)], False)
    for e in bm.edges:  # sharp all around
        if len(e.link_faces) == 2 and e.link_faces[0].smooth != e.link_faces[1].smooth:
            e.smooth = False
    kit.finish(obj, bm)
    return obj


def main():
    tex_dir, out_glb, out_png, out_blend = kit.args()
    kit.reset()
    material = kit.material("card", (1, 1, 1), roughness=0.75, image=os.path.join(tex_dir, "cards.png"))
    parts = [card(name, material) for name in ("ace", "king", "queen", "joker", "chaos", "master", "blank")]
    parts[0].data.calc_loop_triangles()
    print("a card:", len(parts[0].data.loop_triangles), "triangles")
    kit.export(out_glb, parts)
    if out_png:
        for i, o in enumerate(parts):
            o.location = ((i - 3) * 0.62, i * 0.03, 0.8)
            o.rotation_euler = (0, (i - 3) * 0.16, 0 if o.name != "blank" else 3.14159)
        kit.preview(out_png, 0.8, 1.0)
    if out_blend:
        kit.save_blend(out_blend)


if __name__ == "__main__":
    main()
