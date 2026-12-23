"""Builds the Gun Oil can in Blender and exports it for the mod.

usage (tools/build-assets.ps1 runs this):
  blender -b --factory-startup --python assets/src/gun_oil_model.py -- <textures-dir> <out.glb> [<preview.png> <out.blend>]

A squat round tin with a long thin spout leaning one way (-X) and the thumb plate that pumps it leaning
the other. Two objects:

  can    the tin, the nut on top and the spout
  plate  the thumb plate and its plunger, its origin the hinge: turned around the front-back axis it goes in

The tin's outline and its dents come from gun_oil_textures.py (gun_oil.json), which painted them.
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blender_kit as kit  # noqa: E402

AXIS = 0.05   # the tin stands a little to the right, so spout and all it's centred
SIDES = 28
HINGE = (AXIS + 0.13, 0.0, 1.05)
# Up the middle of the spout: (x, z, radius). The end bends over. TIP in items/gun_oil.gd is the last one.
SPOUT = [(AXIS, 1.03, 0.078), (AXIS, 1.1, 0.07), (0.0, 1.21, 0.062), (-0.1, 1.345, 0.056), (-0.2, 1.48, 0.05), (-0.3, 1.615, 0.045),
         (-0.37, 1.7, 0.041), (-0.45, 1.765, 0.038), (-0.54, 1.81, 0.036), (-0.6, 1.827, 0.035)]
SPOUT_SIDES = 8
# Along the thumb plate, from the hinge: (x, z, half its width).
PLATE = [(-0.03, 0.03, 0.075), (0.05, 0.055, 0.075), (0.16, 0.115, 0.075), (0.25, 0.17, 0.095), (0.3, 0.2, 0.135), (0.35, 0.222, 0.15), (0.387, 0.24, 0.125), (0.405, 0.255, 0.075)]
THICK = 0.036
PLUNGER = 0.19  # how far from the hinge


class Sheet:
    """Where things are painted."""

    def __init__(self, spec):
        self.size, self.areas = spec["sheet"], spec["areas"]

    def uv(self, area, u, v):
        x, y, w, h = self.areas[area]
        return ((x + u * w) / self.size, 1.0 - (y + (1.0 - v) * h) / self.size)


def face(bm, uv, corners):
    """[(vert, (u, v))], u and v already on the sheet."""
    f = bm.faces.new([v for v, _ in corners])
    f.smooth = True
    for loop, (_, c) in zip(f.loops, corners):
        loop[uv].uv = c


def dented(angle, r, z, dents):
    """A point on the tin, knocked in. `angle` in degrees, 0 the front."""
    r *= 1.0 + 0.008 * math.sin(math.radians(3 * angle + 40)) + 0.006 * math.sin(math.radians(5 * angle) + 9 * z)
    for at, height, wide, deep in dents:
        around = math.radians((angle - at + 180) % 360 - 180) * 0.5
        d = math.hypot(around, z - height) / wide
        if d < 1.0:
            r -= deep * (1.0 - d * d) ** 1.3 * min(1.0, r / 0.45)
            z -= 0.25 * deep * (1.0 - d * d) * (1 if z > height else -1)
    a = math.radians(angle)
    return (AXIS + r * math.sin(a), -r * math.cos(a), max(z, 0.0))


def tin(bm, uv, sheet, spec):
    profile = spec["tin"]
    run = [0.0]
    for a, b in zip(profile, profile[1:]):
        run.append(run[-1] + math.dist(a, b))
    rows = [[bm.verts.new(dented(360.0 * k / SIDES - 180, r, z, spec["dents"])) for k in range(SIDES)] for r, z in profile]
    for i in range(len(rows) - 1):
        for k in range(SIDES):
            face(bm, uv, [(rows[j][m % SIDES], sheet.uv("tin", m / SIDES, run[j] / run[-1])) for j, m in ((i, k), (i, k + 1), (i + 1, k + 1), (i + 1, k))])
    foot = bm.verts.new((AXIS, 0.0, 0.03))
    for k in range(SIDES):
        a, b = 2 * math.pi * k / SIDES, 2 * math.pi * (k + 1) / SIDES
        face(bm, uv, [(foot, sheet.uv("steel", 0.5, 0.5)), (rows[0][(k + 1) % SIDES], sheet.uv("steel", 0.5 + 0.5 * math.cos(b), 0.5 + 0.5 * math.sin(b))),
                      (rows[0][k], sheet.uv("steel", 0.5 + 0.5 * math.cos(a), 0.5 + 0.5 * math.sin(a)))])


def turned(bm, uv, sheet, profile, sides, at=(0.0, 0.0), corner=(0.0, 0.0), scale=0.5, turn=0.0):
    """(radius, z) turned around a post standing at `at`: a nut (6 sides), a gland, a plunger. Steel, from `corner` of
    its picture."""
    rows = [[bm.verts.new((at[0] + r * math.cos(turn + 2 * math.pi * k / sides), at[1] + r * math.sin(turn + 2 * math.pi * k / sides), z)) for k in range(sides)] for r, z in profile]
    run = 0.0
    for i in range(len(rows) - 1):
        step = math.dist(profile[i], profile[i + 1])
        for k in range(sides):
            face(bm, uv, [(rows[j][m % sides], sheet.uv("steel", corner[0] + scale * m / sides, corner[1] + min(1.0, v))) for j, m, v in ((i, k, run), (i, k + 1, run), (i + 1, k + 1, run + step), (i + 1, k, run + step))])
        run += step
    top = bm.faces.new(rows[-1])
    for loop in top.loops:
        loop[uv].uv = sheet.uv("steel", corner[0] + 0.1, corner[1] + 0.1)


def spout(bm, uv, sheet):
    rows = []
    for i, (x, z, r) in enumerate(SPOUT):
        ax, az = SPOUT[max(i - 1, 0)][:2]
        bx, bz = SPOUT[min(i + 1, len(SPOUT) - 1)][:2]
        d = math.hypot(bx - ax, bz - az)
        out = ((bz - az) / d, -(bx - ax) / d)  # across the spout, in its own plane
        ring = []
        for k in range(SPOUT_SIDES):
            a = 2 * math.pi * k / SPOUT_SIDES
            ring.append(bm.verts.new((x + out[0] * r * math.cos(a), r * math.sin(a), z + out[1] * r * math.cos(a))))
        rows.append(ring)
    run = [0.0]
    for a, b in zip(SPOUT, SPOUT[1:]):
        run.append(run[-1] + math.dist(a[:2], b[:2]))
    for i in range(len(rows) - 1):
        for k in range(SPOUT_SIDES):
            face(bm, uv, [(rows[j][m % SPOUT_SIDES], sheet.uv("spout", m / SPOUT_SIDES, run[j] / run[-1])) for j, m in ((i, k), (i, k + 1), (i + 1, k + 1), (i + 1, k))])
    hole = bm.faces.new(rows[-1])
    for loop in hole.loops:
        loop[uv].uv = sheet.uv("spout", 0.5, 0.99)


def plate(bm, uv, sheet):
    """A strip bent along its length, dished at the end, and the plunger under it."""
    run = [0.0]
    for a, b in zip(PLATE, PLATE[1:]):
        run.append(run[-1] + math.dist(a[:2], b[:2]))
    layers = []
    for drop in (0.0, THICK):
        rows = []
        for x, z, half in PLATE:
            dish = 0.022 if half > 0.1 else 0.0
            rows.append([bm.verts.new((x, y * half, z - drop + dish * (abs(y) - 0.5))) for y in (-1.0, 0.0, 1.0)])
        layers.append(rows)
    top, under = layers
    n = len(PLATE)
    half_most = max(p[2] for p in PLATE)

    def spot(i, k):
        return sheet.uv("plate", run[i] / run[-1], 0.5 + (k - 1) * PLATE[i][2] / half_most * 0.5)

    for i in range(n - 1):
        for k in range(2):
            quad = ((i, k), (i + 1, k), (i + 1, k + 1), (i, k + 1))
            face(bm, uv, [(top[j][m], spot(j, m)) for j, m in quad])
            face(bm, uv, [(under[j][m], sheet.uv("steel", run[j] / run[-1], 0.3 * m)) for j, m in reversed(quad)])
        for k in (0, 2):
            face(bm, uv, [(top[i][k], spot(i, k)), (top[i + 1][k], spot(i + 1, k)), (under[i + 1][k], spot(i + 1, k)), (under[i][k], spot(i, k))])
    for i in (0, n - 1):
        for k in range(2):
            face(bm, uv, [(top[i][k], spot(i, k)), (top[i][k + 1], spot(i, k + 1)), (under[i][k + 1], spot(i, k + 1)), (under[i][k], spot(i, k))])
    turned(bm, uv, sheet, [(0.03, -0.42), (0.03, 0.12)], 6, (PLUNGER, 0.0), (0.5, 0.3), 0.3)


def crisp(bm):
    """Smooth, except over real edges."""
    bm.normal_update()
    for e in bm.edges:
        e.smooth = len(e.link_faces) == 2 and e.calc_face_angle(math.pi) < math.radians(42)


def build(tex_dir):
    kit.reset()
    with open(os.path.join(tex_dir, "gun_oil.json")) as f:
        spec = json.load(f)
    sheet = Sheet(spec)
    paint = kit.material("paint", (1, 1, 1), roughness=0.55, metallic=0.2, image=os.path.join(tex_dir, "gun_oil.png"))

    can, bm, uv = kit.new_object("can", [paint])
    tin(bm, uv, sheet, spec)
    turned(bm, uv, sheet, [(0.17, 0.9), (0.17, 1.0), (0.14, 1.02)], 6, (AXIS, 0.0), (0.0, 0.0), 0.5, 0.3)  # the nut
    turned(bm, uv, sheet, [(0.1, 1.0), (0.1, 1.06), (0.085, 1.075)], 10, (AXIS, 0.0), (0.5, 0.0), 0.5)     # what the spout is soldered into
    turned(bm, uv, sheet, [(0.07, 0.72), (0.07, 0.86), (0.055, 0.875)], 8, (HINGE[0] + PLUNGER, 0.0), (0.0, 0.5), 0.4)  # where the plunger goes in
    turned(bm, uv, sheet, [(0.05, 0.98), (0.05, 1.05)], 6, (HINGE[0], 0.0), (0.3, 0.5), 0.3)              # what the plate hangs on
    spout(bm, uv, sheet)
    crisp(bm)
    kit.finish(can, bm)

    thumb, bm, uv = kit.new_object("plate", [paint])
    plate(bm, uv, sheet)
    crisp(bm)
    kit.finish(thumb, bm)
    thumb.location = HINGE
    print("triangles", sum(len(p.vertices) - 2 for o in (can, thumb) for p in o.data.polygons))
    return [can, thumb]


def main():
    tex_dir, out_glb, out_png, out_blend = kit.args()
    objects = build(tex_dir)
    kit.export(out_glb, objects)
    if out_png:
        kit.preview(out_png, 0.7, 1.0)
    if out_blend:
        kit.save_blend(out_blend)


main()
