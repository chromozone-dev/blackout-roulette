"""Builds the Peephole in Blender and exports it for the mod.

usage (tools/build-assets.ps1 runs this):
  blender -b --factory-startup --python assets/src/peephole_model.py -- <textures-dir> <out.glb> [<preview.png> <out.blend>]

A piece of door standing on what it broke off from, its outside (the number) to the front. Three objects:

  door    three layers of wood, each broken off somewhere else, with the number and the ring outside
  barrel  the viewer itself, right through the door: around its own middle, so it can be turned
  cover   the flap over the end you look into, its origin the rivet it swings around

items/peephole.gd has the same places (EYE, THROUGH, HINGE). The shapes of the wood are in peephole_textures.py.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blender_kit as kit  # noqa: E402
import bmesh  # noqa: E402
import peephole_textures as art  # noqa: E402

FRONT, SKIN_IN, CORE_IN, INSIDE = -0.13, -0.085, 0.07, 0.115  # y of each layer's faces, from outside to inside
OUTER = -0.3    # where the lens ends outside: this is what's pressed against a cup
INNER = 0.24    # and the end you look into
SIDES = 18
HINGE = (0.0, INNER + 0.012, art.EYE[1] + 0.3)


def uv_of(area, u, v):
    x, y, w, h = art.AREAS[area]
    return ((x + min(max(u, 0.005), 0.995) * w) / art.ATLAS, 1.0 - (y + (1.0 - min(max(v, 0.005), 0.995)) * h) / art.ATLAS)


def face(bm, uv, corners, smooth=False):
    f = bm.faces.new([v for v, _ in corners])
    f.smooth = smooth
    for loop, (_, c) in zip(f.loops, corners):
        loop[uv].uv = c


def layer(bm, uv, shape, y0, y1, outside, inside, rng):
    """One layer of the door from y0 to y1, with its own ragged ends."""
    def flat(area, x, z):
        if area == "wood":
            return uv_of("wood", 0.5 + x * 0.7, z / art.H)
        return uv_of(area, 0.5 + (x if area == "out" else -x) / art.W, z / art.H)

    front, back = [], []
    for x, (low, high) in zip(art.COLUMNS, shape):
        lean = rng.uniform(-0.05, 0.05)  # splinters aren't cut square
        front.append([bm.verts.new((x, y0, low)), bm.verts.new((x, y0, high))])
        back.append([bm.verts.new((x, y1, max(0.0, low + rng.uniform(0, 0.05)) if low else 0.0)), bm.verts.new((x, y1, high + lean))])
    for i in range(len(front) - 1):
        a, b, c, d = front[i], front[i + 1], back[i], back[i + 1]
        face(bm, uv, [(v, flat(outside, v.co.x, v.co.z)) for v in (a[0], b[0], b[1], a[1])])
        face(bm, uv, [(v, flat(inside, v.co.x, v.co.z)) for v in (d[0], c[0], c[1], d[1])])
        for k, way in ((1, 1), (0, -1)):
            ring = [a[k], b[k], d[k], c[k]][::way]
            face(bm, uv, [(v, uv_of("wood", 0.5 + v.co.x * 0.7, 0.2 + (v.co.y - y0) * 1.2 + 0.4 * k)) for v in ring])
    for i, way in ((0, 1), (-1, -1)):
        a, c = front[i], back[i]
        face(bm, uv, [(v, uv_of("wood", 0.3 + (v.co.y - y0), v.co.z / art.H)) for v in [c[0], a[0], a[1], c[1]][::way]])


def ring(bm, uv, profile, area="brass", sides=SIDES, smooth=True):
    """(radius, y) turned around the line through the viewer; a radius of 0 closes it."""
    ex, ez = 0.0, 0.0
    rows, run = [], [0.0]
    for p, q in zip(profile, profile[1:]):
        run.append(run[-1] + math.dist(p, q))
    for r, y in profile:
        rows.append([bm.verts.new((ex + r * math.cos(2 * math.pi * k / sides), y, ez + r * math.sin(2 * math.pi * k / sides))) for k in range(sides)] if r else [bm.verts.new((ex, y, ez))])
    for i in range(len(rows) - 1):
        for k in range(sides):
            j = (k + 1) % sides
            a, b = rows[i], rows[i + 1]
            pts = [(a[k % len(a)], k, i), (a[j % len(a)], k + 1, i), (b[j % len(b)], k + 1, i + 1), (b[k % len(b)], k, i + 1)]
            seen, corners = set(), []
            for v, u, n in pts:
                if v not in seen:
                    seen.add(v)
                    corners.append((v, uv_of(area, u / sides, min(1.0, run[n] / max(run[-1], 0.6)))))
            face(bm, uv, corners, smooth)


ONE = [(-0.09, -0.5), (0.09, -0.5), (0.09, 0.5), (-0.03, 0.5), (-0.2, 0.33), (-0.2, 0.17), (-0.09, 0.24)]
# The 3 as a strip: [outside, inside] from its top left to its bottom left.
THREE = [((-0.3, 0.27), (-0.12, 0.24)), ((-0.24, 0.42), (-0.09, 0.32)), ((-0.08, 0.5), (-0.02, 0.35)), ((0.1, 0.5), (0.05, 0.35)), ((0.25, 0.42), (0.11, 0.3)),
         ((0.29, 0.26), (0.13, 0.22)), ((0.25, 0.1), (0.08, 0.11)), ((0.17, 0.02), (-0.04, 0.0)), ((0.27, -0.09), (0.08, -0.1)), ((0.32, -0.25), (0.15, -0.23)),
         ((0.27, -0.41), (0.11, -0.31)), ((0.1, -0.5), (0.04, -0.35)), ((-0.1, -0.5), (-0.04, -0.35)), ((-0.26, -0.42), (-0.1, -0.31)), ((-0.32, -0.25), (-0.14, -0.23))]


def digit(bm, uv, key):
    """Cast brass, standing off the paint."""
    x, z, turn = art.DIGITS[key]
    c, s = math.cos(math.radians(turn)), math.sin(math.radians(turn))
    polygons = [ONE] if key == "1" else [[THREE[i][0], THREE[i + 1][0], THREE[i + 1][1], THREE[i][1]] for i in range(len(THREE) - 1)]
    outline = ONE if key == "1" else [p[0] for p in THREE] + [p[1] for p in reversed(THREE)]
    top, low = FRONT - 0.055, FRONT + 0.005

    def at(p, y):
        px, pz = p[0] * art.DIGIT, p[1] * art.DIGIT
        return bm.verts.new((x + px * c - pz * s, y, z + px * s + pz * c))

    def paint(p, lift=0.0):
        return uv_of("brass", 0.1, 0.1) if lift else uv_of("digits", 0.5 + p[0] * 0.9, 0.5 + p[1] * 0.9)

    for poly in polygons:
        face(bm, uv, [(at(p, top), paint(p)) for p in poly])
    for p, q in zip(outline, outline[1:] + outline[:1]):
        face(bm, uv, [(at(p, top), paint(p, 1)), (at(q, top), paint(q, 1)), (at(q, low), paint(q, 1)), (at(p, low), paint(p, 1))])


def cover(bm, uv):
    """A flap like a drop of brass, hanging from its rivet, a little dished."""
    ez = art.EYE[1] - HINGE[2]
    r = 0.265
    outline = [(0.075, 0.03), (0.04, 0.075), (-0.04, 0.075), (-0.075, 0.03)]
    for k in range(13):
        a = math.radians(150 + 240 * k / 12)
        outline.append((r * math.cos(a), ez + r * math.sin(a)))
    middle = (0.0, ez)
    for y, way in ((0.03, -1), (0.004, 1)):
        hub = bm.verts.new((middle[0], y + 0.012 * (1 if way < 0 else 0), middle[1]))
        ringed = [bm.verts.new((x, y, z)) for x, z in outline]
        for k in range(len(ringed)):
            j = (k + 1) % len(ringed)
            tri = [hub, ringed[k], ringed[j]][::way]
            face(bm, uv, [(v, uv_of("brass", 0.5 + v.co.x * 1.5, 0.5 + (v.co.z - middle[1]) * 1.5)) for v in tri], True)
    for (x, z), (x1, z1) in zip(outline, outline[1:] + outline[:1]):
        face(bm, uv, [(bm.verts.new(p), uv_of("brass", 0.1, 0.1 + 0.02 * n)) for n, p in enumerate(((x, 0.004, z), (x1, 0.004, z1), (x1, 0.03, z1), (x, 0.03, z)))])


def crisp(bm, degrees=40):
    bm.normal_update()
    for e in bm.edges:
        e.smooth = len(e.link_faces) == 2 and e.calc_face_angle(math.pi) < math.radians(degrees)


def build(tex_dir):
    kit.reset()
    rng = random.Random(4)
    mat = kit.material("door", (1, 1, 1), roughness=0.75, image=os.path.join(tex_dir, "peephole.png"))
    metal = kit.material("brass", (1, 1, 1), roughness=0.42, image=os.path.join(tex_dir, "peephole.png"))
    glass = kit.material("glass", (1, 1, 1), roughness=0.12, image=os.path.join(tex_dir, "peephole.png"))

    door, bm, uv = kit.new_object("door", [mat, metal])
    layer(bm, uv, art.SKIN, FRONT, SKIN_IN, "out", "wood", rng)
    layer(bm, uv, art.CORE, SKIN_IN + 0.004, CORE_IN - 0.004, "wood", "wood", rng)
    layer(bm, uv, art.BACK, CORE_IN, INSIDE, "wood", "in", rng)
    wood = len(bm.faces)
    for key in art.DIGITS:
        digit(bm, uv, key)
    for f in list(bm.faces)[wood:]:
        f.material_index = 1
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    crisp(bm)
    kit.finish(door, bm)

    barrel, bm, uv = kit.new_object("barrel", [metal, glass])
    f0 = art.FLANGE
    # Outside: a ring against the paint, and a snout with a bulging lens in it.
    ring(bm, uv, [(f0, FRONT + 0.01), (f0, FRONT - 0.03), (f0 - 0.04, FRONT - 0.055), (0.205, FRONT - 0.06), (0.2, OUTER + 0.02), (0.18, OUTER), (0.15, OUTER), (0.145, OUTER + 0.05)])
    # Inside: a broader ring with a milled edge, and a deep dark cup you put your eye to.
    n0 = len(bm.faces)
    ring(bm, uv, [(0.33, INSIDE - 0.01), (0.33, INSIDE + 0.05), (0.31, INSIDE + 0.065), (0.285, INSIDE + 0.07), (0.28, INNER - 0.015), (0.262, INNER), (0.238, INNER), (0.225, INNER - 0.03)], sides=24)
    bm.faces.ensure_lookup_table()
    n1 = len(bm.faces)
    ring(bm, uv, [(0.145, OUTER + 0.05), (0.1, OUTER + 0.025), (0.0, OUTER + 0.012)], "dark")
    for f in list(bm.faces)[n1:]:
        for loop in f.loops:
            loop[uv].uv = uv_of("glass", 0.5 + loop.vert.co.x / 0.29, 0.5 + loop.vert.co.z / 0.29)
    ring(bm, uv, [(0.225, INNER - 0.03), (0.15, INNER - 0.05), (0.0, INNER - 0.055)], "dark", 24)
    for f in list(bm.faces)[n1:]:
        f.material_index = 1
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    crisp(bm, 35)
    kit.finish(barrel, bm)
    barrel.location = (art.EYE[0], 0.0, art.EYE[1])

    flap, bm, uv = kit.new_object("cover", [metal])
    cover(bm, uv)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
    # The rivet it hangs from
    for r0, y0, r1, y1 in ((0.04, 0.03, 0.04, 0.06), (0.04, 0.06, 0.0, 0.068)):
        ring_at(bm, uv, r0, y0, r1, y1)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    crisp(bm, 35)
    kit.finish(flap, bm)
    flap.location = HINGE
    out = [door, barrel, flap]
    print("triangles", sum(len(p.vertices) - 2 for o in out for p in o.data.polygons))
    return out


def ring_at(bm, uv, r0, y0, r1, y1, sides=8):
    a = [bm.verts.new((r0 * math.cos(2 * math.pi * k / sides), y0, r0 * math.sin(2 * math.pi * k / sides))) for k in range(sides)]
    b = [bm.verts.new((r1 * math.cos(2 * math.pi * k / sides), y1, r1 * math.sin(2 * math.pi * k / sides))) for k in range(sides)] if r1 else [bm.verts.new((0, y1, 0))]
    for k in range(sides):
        j = (k + 1) % sides
        pts = [a[k], a[j], b[j % len(b)]] + ([b[k]] if r1 else [])
        face(bm, uv, [(v, uv_of("brass", 0.8 + v.co.x, 0.8 + v.co.z)) for v in pts], True)


def main():
    tex_dir, out_glb, out_png, out_blend = kit.args()
    objects = build(tex_dir)
    kit.export(out_glb, objects)
    if out_png:
        kit.preview(out_png, 0.8, 1.15)
    if out_blend:
        kit.save_blend(out_blend)


main()
