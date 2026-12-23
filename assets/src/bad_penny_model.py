"""Builds the Bad Penny in Blender and exports it for the mod.

usage (tools/build-assets.ps1 runs this):
  blender -b --factory-startup --python assets/src/bad_penny_model.py -- <textures-dir> <out.glb> [<preview.png> <out.blend>]

Two objects:
  coin   the penny, around its own middle, lying flat with heads up and the skull's chin to the front. Turned
         over forwards (around X) the tail is the right way up as well, as on real coins.
  stack  the ordinary coins it leans on, standing on the table

Nothing on a face stands higher than the rim, so the coin lies flat. What's struck into it comes from
bad_penny_textures.py, which paints the same shapes. The game's sizes are in items/bad_penny.gd.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bad_penny_textures as art  # noqa: E402
import blender_kit as kit  # noqa: E402
from mathutils import Vector  # noqa: E402
from mathutils.geometry import delaunay_2d_cdt  # noqa: E402

R, HALF = 0.55, 0.075   # the coin: radius, half its thickness (R and HALF in bad_penny.gd)
FIELD = 0.024           # half its thickness inside the rim
SIDES = 40
SMALL_R, SMALL_H = 0.3, 0.085
STACK = [(0.0, 0.0), (0.035, -0.02), (-0.03, 0.015), (0.015, 0.03), (-0.02, -0.025), (0.0, 0.0)]


def uv_in(box, u, v):
    """0 to 1 in a box of the atlas, v up, to the whole atlas."""
    x, y, w, h = art.BOXES[box]
    return ((x + u * w) / art.ATLAS, 1 - (y + (1 - v) * h) / art.ATLAS)


def face(bm, uv, corners, smooth=False):
    """corners: [(vert, (u, v))]. Flat ones are skipped."""
    if len({v for v, _ in corners}) < len(corners):
        return
    f = bm.faces.new([v for v, _ in corners])
    f.smooth = smooth
    for loop, (_, c) in zip(f.loops, corners):
        loop[uv].uv = c


def inset(points, by):
    """A closed outline moved inwards."""
    area = sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(points, points[1:] + points[:1]))
    turn = 1 if area > 0 else -1
    out = []
    for i, p in enumerate(points):
        a, b = Vector(points[i - 1]), Vector(points[(i + 1) % len(points)])
        p = Vector(p)
        n = ((p - a).normalized() + (b - p).normalized()).normalized()
        out.append(tuple(p + Vector((-n.y, n.x)) * by * turn))
    return out


# --- The relief: outlines and points with a height, 0 the field and 1 the rim -------------------------------

def dome(x, y):
    """The skull's surface: round at the forehead, flatter down to the jaw."""
    if y < -0.32:
        return 0.72 - 0.25 * abs(x)
    return max(0.55, 1.0 - 0.75 * (x * x + (y - 0.2) ** 2))


def skull():
    rings = [(art.SKULL, lambda x, y: 0.0), (inset(art.SKULL, 0.045), lambda x, y: dome(x, y) * 0.85)]
    for hole, deep in ((art.EYES[0], -0.5), (art.EYES[1], -0.5), (art.NOSE, 0.0)):
        rings += [(hole, dome), (inset(hole, 0.045 if hole is not art.NOSE else 0.02), lambda x, y, d=deep: d)]
    spots = [(0.0, 0.5), (0.0, 0.3), (0.0, 0.08), (0.3, 0.45), (-0.3, 0.44), (0.28, 0.32), (-0.27, 0.33), (0.3, -0.24), (-0.3, -0.24),
        (0.0, -0.4), (0.18, -0.42), (-0.18, -0.42), (0.16, -0.62), (-0.16, -0.62), (0.0, -0.65)]
    return rings, [(x, y, dome(x, y) + (0.06 if y == 0.08 else 0.0)) for x, y in spots]


def tail():
    """Each bone has a ridge along its back."""
    rings, spots = [], []
    for shape in art.bones():
        rings.append((shape, lambda x, y: 0.0))
        rings.append((inset(shape, 0.02), lambda x, y: 0.6))
    for x, y in art.spine():
        spots.append((x, y, 0.95))
    return rings, spots


def struck(bm, uv, rim, relief, box, up):
    """One face inside the rim. `rim`: the verts around it, by angle, at (their coin x, y)."""
    rings, spots = relief
    points, heights, edges = [], [], []
    for _, (x, y) in rim:
        points.append((x, y)), heights.append(None)
    edges += [(i, (i + 1) % len(rim)) for i in range(len(rim))]
    for outline, height in rings:
        first = len(points)
        for x, y in outline:
            points.append((x, y)), heights.append(height(x, y))
        edges += [(first + i, first + (i + 1) % len(outline)) for i in range(len(outline))]
    for x, y, h in spots:
        points.append((x, y)), heights.append(h)
    out_points, _, triangles, origin, _, _ = delaunay_2d_cdt([Vector(p) for p in points], edges, [], 0, 1e-5)
    verts = []
    for p, src in zip(out_points, origin):
        if src and src[0] < len(rim):
            verts.append(rim[src[0]][0])
            continue
        h = heights[src[0]] if src else 0.5
        verts.append(bm.verts.new(at(p.x, p.y, FIELD + h * (HALF - FIELD) * 0.92, up)))
    if any(not s for s in origin):
        print("warning:", box, "has outlines that cross")
    for t in triangles:
        face(bm, uv, [(verts[i], on_face(box, *out_points[i])) for i in t])


def at(x, y, z, up):
    """A place on a face (coin of radius 1, seen from outside). Tails is turned over around X."""
    return (x * R, y * R, z) if up else (x * R, -y * R, -z)


def on_face(box, x, y):
    return uv_in(box, 0.5 + x / 2 * art.FIT, 0.5 + y / 2 * art.FIT)


# --- The coins ----------------------------------------------------------------------------------------------

def coin(bm, uv, rng):
    angles = [math.tau * k / SIDES for k in range(SIDES)]
    # Struck by hand and knocked about since: not quite round, and nicked.
    out, drop = [], []
    for a in angles:
        near = [(max(0.0, 1 - (abs((a - n + math.pi) % math.tau - math.pi) / wide) ** 2) * deep) for n, wide, deep in art.nicks()]
        out.append(1 - max(near) - rng.uniform(0.0, 0.016) - 0.012 * (1 + math.sin(2 * a + 1.0)))
        drop.append(max(near) * 0.2 + rng.uniform(0.0, 0.007))
    wall = {}
    for up in (True, False):
        box = "heads" if up else "tails"
        rows = []
        for r_of, z_of in ((lambda k: out[k], lambda k: HALF - 0.022 - drop[k]), (lambda k: out[k] - 0.035, lambda k: HALF - drop[k]),
                (lambda k: art.RIM + 0.02, lambda k: HALF - 0.004), (lambda k: art.RIM - 0.035, lambda k: FIELD)):
            row = []
            for k, a in enumerate(angles):
                # Angles go round the coin as seen from heads, so both sides share the edge.
                x, y = r_of(k) * math.cos(a), r_of(k) * math.sin(a)
                z = z_of(k)
                row.append((bm.verts.new((x * R, y * R, z if up else -z)), (x, y if up else -y)))
            rows.append(row)
        wall[up] = rows[0]
        for a, b in zip(rows, rows[1:]):
            for k in range(SIDES):
                q = (k + 1) % SIDES
                face(bm, uv, [(v, on_face(box, *p)) for v, p in (a[k], a[q], b[q], b[k])])
        struck(bm, uv, rows[-1], skull() if up else tail(), box, up)
    for k in range(SIDES):
        q = (k + 1) % SIDES
        u0, u1 = k / SIDES, (k + 1) / SIDES
        face(bm, uv, [(wall[False][k][0], uv_in("edge", u0, 0.02)), (wall[False][q][0], uv_in("edge", u1, 0.02)),
            (wall[True][q][0], uv_in("edge", u1, 0.98)), (wall[True][k][0], uv_in("edge", u0, 0.98))])


def small_coin(bm, uv, x, y, z, turned, tilt, sides=14):
    rows = []
    for h in (0.0, SMALL_H):
        rows.append([bm.verts.new((x + SMALL_R * math.cos(turned + math.tau * k / sides), y + SMALL_R * math.sin(turned + math.tau * k / sides),
            z + h + tilt * math.cos(math.tau * k / sides))) for k in range(sides)])
    for k in range(sides):
        q = (k + 1) % sides
        u0, u1 = k / sides, (k + 1) / sides
        face(bm, uv, [(rows[0][k], uv_in("small_edge", u0, 0.05)), (rows[0][q], uv_in("small_edge", u1, 0.05)),
            (rows[1][q], uv_in("small_edge", u1, 0.95)), (rows[1][k], uv_in("small_edge", u0, 0.95))])
    top = [(v, uv_in("small", 0.5 + 0.49 * math.cos(math.tau * k / sides), 0.5 + 0.49 * math.sin(math.tau * k / sides))) for k, v in enumerate(rows[1])]
    face(bm, uv, top)
    if tilt or z == 0.0:
        face(bm, uv, list(reversed([(v, uv_in("small", 0.5, 0.5)) for v in rows[0]])))


def main():
    tex_dir, out_glb, out_png, out_blend = kit.args()
    kit.reset()
    rng = random.Random(4)
    metal = kit.material("penny", (1, 1, 1), roughness=0.45, image=os.path.join(tex_dir, "bad_penny.png"))
    penny, bm, uv = kit.new_object("coin", [metal])
    coin(bm, uv, rng)
    kit.finish(penny, bm)
    stack, bm, uv = kit.new_object("stack", [metal])
    for i, (x, y) in enumerate(STACK):
        small_coin(bm, uv, x, y, i * SMALL_H, rng.uniform(0, math.tau), 0.0)
    kit.finish(stack, bm)
    for o in (penny, stack):
        o.data.calc_loop_triangles()
        print(o.name, len(o.data.loop_triangles), "triangles")
    kit.export(out_glb, [penny, stack])
    if out_png:
        kit.preview(out_png)
    if out_blend:
        kit.save_blend(out_blend)


main()
