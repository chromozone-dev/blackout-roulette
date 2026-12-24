"""Builds the Rabbit's Foot in Blender and exports it for the mod.

usage (tools/build-assets.ps1 runs this):
  blender -b --factory-startup --python assets/src/rabbits_foot_model.py -- <textures-dir> <out.glb> [<preview.png> <out.blend>]

It lies on its sole, its toes away from whoever holds it (+Y, Godot's -Z), around the middle of the foot:

  foot   the foot with its cap, and the ring the chain hangs from (at RING)
  chain  the ball chain as it lies on the table with it, from the ring down
  bead   one ball of it, for when it hangs and swings

items/rabbits_foot.gd has the same places.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blender_kit as kit  # noqa: E402
import bmesh  # noqa: E402
import rabbits_foot_textures as art  # noqa: E402
from mathutils import Vector  # noqa: E402

SOLE = -0.2                    # the table, when it lies there
RING = (0.0, -0.93, 0.27)
# From the cap to the toes: (y, middle's z, half as wide, half as high). Long and thin, and it bends up at the ankle.
FOOT = [(-0.66, 0.175, 0.15, 0.145), (-0.5, 0.12, 0.165, 0.155), (-0.33, 0.05, 0.19, 0.175), (-0.14, 0.01, 0.225, 0.185), (0.08, -0.01, 0.265, 0.18), (0.3, -0.03, 0.31, 0.165), (0.46, -0.05, 0.325, 0.145),
        (0.58, -0.075, 0.29, 0.115), (0.66, -0.1, 0.2, 0.06)]
SIDES = 14
# x, how long, how big, and its claw: whole, snapped or gone.
TOES = [(-0.255, 0.75, 0.1, 1.0), (-0.09, 0.87, 0.108, 0.45), (0.085, 0.88, 0.108, 1.0), (0.25, 0.76, 0.098, 0.0)]
BEAD = 0.036


def uv_of(area, u, v):
    x, y, w, h = art.AREAS[area]
    return ((x + min(max(u, 0.01), 0.99) * w) / art.ATLAS, 1.0 - (y + (1.0 - min(max(v, 0.01), 0.99)) * h) / art.ATLAS)


def face(bm, uv, corners, smooth=False):
    f = bm.faces.new([v for v, _ in corners])
    f.smooth = smooth
    for loop, (_, c) in zip(f.loops, corners):
        loop[uv].uv = c


def on_foot(s, a, off=0.0):
    """A point `s` (0 to 1) of the way to the toes and `a` radians around (0 its right, a quarter turn its back)."""
    y = FOOT[0][0] + (FOOT[-1][0] - FOOT[0][0]) * s
    i = next(k for k in range(len(FOOT) - 1) if y <= FOOT[k + 1][0] + 1e-6)
    p, q = FOOT[i], FOOT[i + 1]
    k = (y - p[0]) / (q[0] - p[0])
    z, w, h = [a0 + (b0 - a0) * k for a0, b0 in zip(p[1:], q[1:])]
    return Vector((math.cos(a) * (w + off), y, max(SOLE + 0.004, z + math.sin(a) * (h + off))))


def body(bm, uv):
    rows = []
    for y, z, w, h in FOOT:
        s = (y - FOOT[0][0]) / (FOOT[-1][0] - FOOT[0][0])
        rows.append((s, [bm.verts.new(on_foot(s, math.tau * k / SIDES)) for k in range(SIDES)]))
    for (s0, a), (s1, b) in zip(rows, rows[1:]):
        for k in range(SIDES):
            j = (k + 1) % SIDES
            u0, u1 = k / SIDES, (k + 1) / SIDES
            face(bm, uv, [(a[k], uv_of("hide", u0, s0)), (a[j], uv_of("hide", u1, s0)), (b[j], uv_of("hide", u1, s1)), (b[k], uv_of("hide", u0, s1))], True)
    face(bm, uv, [(v, uv_of("hide", k / SIDES, 1.0)) for k, v in enumerate(rows[-1][1])])


def is_bald(s, a):
    u = (a / math.tau) % 1.0
    return any(((u - u0) / wide) ** 2 + ((s - v0) / long) ** 2 < 0.85 for u0, v0, wide, long in art.BALD)


def tuft(bm, uv, root, way, out, long, wide, kind):
    """Three thin sides and a tip, like hair that has stuck together."""
    side = way.cross(out).normalized() * wide / 2
    tip = root + way * long + out * long * 0.17
    base = [root - side - out * 0.02, root + side - out * 0.02, root + out * wide * 0.32 - way * 0.02]
    for v in base + [tip]:
        v.z = max(v.z, SOLE)
    a, b, c, t = [bm.verts.new(v) for v in base + [tip]]
    u0, u1 = (kind + 0.12) / art.TUFTS, (kind + 0.88) / art.TUFTS
    um = (u0 + u1) / 2
    for p, q, up, uq in ((a, c, u0, um), (c, b, um, u1), (b, a, u1, u0)):
        face(bm, uv, [(p, uv_of("fur", up, 0.12)), (q, uv_of("fur", uq, 0.12)), (t, uv_of("fur", um, 1.0))])


def coat(bm, uv, rng):
    """Row after row over the last one, all towards the toes, the ones underneath flat."""
    rows = 15
    for r in range(rows):
        s = 0.02 + 0.84 * r / (rows - 1)
        around = 21
        for k in range(around):
            a = math.tau * (k + 0.5 * (r % 2) + rng.uniform(-0.3, 0.3)) / around
            t = min(0.95, max(0.0, s + rng.uniform(-0.025, 0.025)))
            if is_bald(t, a) or rng.random() < 0.05:
                continue
            here, on = on_foot(t, a), on_foot(min(1.0, t + 0.05), a)
            out = (on_foot(t, a, 0.1) - here).normalized()
            way = ((on - here).normalized() + Vector((rng.uniform(-0.25, 0.25), 0, rng.uniform(-0.2, 0.2)))).normalized()
            under = math.sin(a) < -0.5
            dried = s < 0.16 and rng.random() < 0.55
            kind = 6 if dried else rng.choice((0, 1, 2, 3, 4, 5, 7))
            tuft(bm, uv, here, way, out * (0.3 if under else rng.uniform(0.7, 1.5)), rng.uniform(0.13, 0.23) * (1.0 - 0.45 * t), rng.uniform(0.07, 0.12), kind)


def toe(bm, uv, x, y, r, claw, rng):
    rows = []
    n = 7
    back, z = 0.42, SOLE + r * 1.02
    for k, (t, size) in enumerate(((0.0, 0.6), (0.35, 1.0), (0.75, 0.95), (0.95, 0.6))):
        yy = back + (y - back) * t
        rows.append([bm.verts.new((x + r * size * math.cos(math.tau * i / n), yy, max(SOLE + 0.003, z + r * size * 1.05 * math.sin(math.tau * i / n)))) for i in range(n)])
    for i, (a, b) in enumerate(zip(rows, rows[1:])):
        for k in range(n):
            j = (k + 1) % n
            face(bm, uv, [(a[k], uv_of("hide", k / n, 0.6 + 0.1 * i)), (a[j], uv_of("hide", (k + 1) / n, 0.6 + 0.1 * i)), (b[j], uv_of("hide", (k + 1) / n, 0.7 + 0.1 * i)), (b[k], uv_of("hide", k / n, 0.7 + 0.1 * i))], True)
    face(bm, uv, [(v, uv_of("hide", 0.6 + 0.1 * math.cos(k), 0.05 + 0.05 * math.sin(k))) for k, v in enumerate(rows[-1])])
    for k in range(5):  # hair over the root of the claw
        a = math.radians(20 + 35 * k)
        root = Vector((x + math.cos(a) * r * 0.88, y - 0.13, z + math.sin(a) * r * 0.9))
        tuft(bm, uv, root, Vector((rng.uniform(-0.2, 0.2), 1, -0.15)).normalized(), Vector((math.cos(a), 0, math.sin(a))), rng.uniform(0.07, 0.12), 0.07, rng.choice((0, 1, 3, 5)))
    if not claw:
        return
    # A claw bends down to the ground.
    pts = [(y - 0.06, 0.03, 0.05), (y + 0.05, 0.035, 0.045), (y + 0.15, 0.0, 0.032), (y + 0.24, -0.07, 0.005)]
    if claw < 1.0:
        pts = pts[:2] + [(y + 0.085, 0.022, 0.036)]
    rings = [[bm.verts.new((x + w * math.cos(math.tau * i / 5), yy, max(SOLE + 0.002, z + dz + w * 1.3 * math.sin(math.tau * i / 5)))) for i in range(5)] for yy, dz, w in pts]
    for i, (a, b) in enumerate(zip(rings, rings[1:])):
        for k in range(5):
            j = (k + 1) % 5
            v0, v1 = 0.15 + 0.28 * i, 0.15 + 0.28 * (i + 1)
            face(bm, uv, [(a[k], uv_of("claw", k / 5, v0)), (a[j], uv_of("claw", (k + 1) / 5, v0)), (b[j], uv_of("claw", (k + 1) / 5, v1)), (b[k], uv_of("claw", k / 5, v1))], True)
    face(bm, uv, [(v, uv_of("claw", 0.5, 0.3)) for v in rings[-1]])


def cap(bm, uv, rng):
    """Pressed tin, crimped around the stump and knocked about."""
    end = Vector((0, FOOT[0][0], FOOT[0][1]))
    way = (end - Vector((0, FOOT[2][0], FOOT[2][1]))).normalized()
    across, up = Vector((1, 0, 0)), Vector((1, 0, 0)).cross(way)
    profile = [(-0.08, 0.175), (-0.065, 0.195), (-0.03, 0.195), (-0.015, 0.172), (0.03, 0.175), (0.12, 0.165), (0.17, 0.135), (0.19, 0.08), (0.195, 0.0)]
    n = 14
    rows, run = [], 0.0
    for i, (d, r) in enumerate(profile):
        if i:
            run += math.dist(profile[i], profile[i - 1])
        if r == 0.0:
            rows.append((run, [bm.verts.new(end + way * d)]))
            continue
        ring = []
        for k in range(n):
            a = math.tau * k / n
            rr = r * (1 + (0.05 if i in (1, 2) and k % 2 else 0.0) - 0.12 * max(0.0, math.cos(a - 1.0)) ** 6 * (1 if 3 < i < 7 else 0) + rng.uniform(-0.012, 0.012))
            ring.append(bm.verts.new(end + way * d + across * rr * math.cos(a) + up * rr * math.sin(a)))
        rows.append((run, ring))
    for (r0, a), (r1, b) in zip(rows, rows[1:]):
        for k in range(n):
            j = (k + 1) % n
            corners = [(a[k], uv_of("tin", k / n, r0 / run)), (a[j], uv_of("tin", (k + 1) / n, r0 / run))]
            corners += [(b[j], uv_of("tin", (k + 1) / n, r1 / run)), (b[k], uv_of("tin", k / n, r1 / run))] if len(b) > 1 else [(b[0], uv_of("tin", (k + 0.5) / n, 1.0))]
            face(bm, uv, corners, True)
    # The ring, standing on it.
    middle = end + way * 0.24
    print("the ring is at", tuple(round(c, 3) for c in middle + way * 0.05))
    torus(bm, uv, middle, way, up, 0.055, 0.016)


def torus(bm, uv, middle, a, b, r, thick):
    n, m, c = 9, 5, a.cross(b)
    rows = []
    for i in range(n):
        t = math.tau * i / n
        out = a * math.cos(t) + b * math.sin(t)
        rows.append([bm.verts.new(middle + out * (r + thick * math.cos(math.tau * k / m)) + c * thick * math.sin(math.tau * k / m)) for k in range(m)])
    for i in range(n):
        for k in range(m):
            q = [rows[i][k], rows[(i + 1) % n][k], rows[(i + 1) % n][(k + 1) % m], rows[i][(k + 1) % m]]
            face(bm, uv, [(v, uv_of("tin", 0.3 + 0.1 * (n0 % 2), 0.6 + 0.1 * (n0 // 2))) for n0, v in enumerate(q)], True)


def ball(bm, uv, at, r=BEAD):
    rows = []
    for t in (-90, -35, 35, 90):
        w, z = r * math.cos(math.radians(t)), r * math.sin(math.radians(t))
        rows.append([bm.verts.new((at[0] + w * math.cos(math.tau * k / 7), at[1] + w * math.sin(math.tau * k / 7), at[2] + z)) for k in range(7 if abs(t) < 90 else 1)])
    for i, (a, b) in enumerate(zip(rows, rows[1:])):
        for k in range(7):
            j = (k + 1) % 7
            pts = [a[k % len(a)], a[j % len(a)], b[j % len(b)], b[k % len(b)]]
            pts = [p for n, p in enumerate(pts) if p not in pts[:n]]
            face(bm, uv, [(p, uv_of("bead", k / 7, 0.5 + (p.co.z - at[2]) / r / 2)) for p in pts], True)


def lying():
    """Where the balls are when it lies there: over the edge of the cap, down, and around beside the foot."""
    x, y, z = RING
    path = [Vector((x + 0.01, y - 0.05, z)), Vector((x + 0.02, y - 0.115, z - 0.05)), Vector((x + 0.035, y - 0.15, z - 0.125)), Vector((x + 0.05, y - 0.165, z - 0.21)), Vector((x + 0.075, y - 0.175, z - 0.295))]
    at, way = Vector((x + 0.12, y - 0.185, SOLE + BEAD)), 0.05
    for k in range(17):
        path.append(at.copy())
        at += Vector((math.cos(way), math.sin(way), 0)) * 0.084
        way += 0.33 if k < 6 else (0.05 if k < 11 else -0.42)
    return path


def crisp(bm, degrees=42):
    bm.normal_update()
    for e in bm.edges:
        e.smooth = len(e.link_faces) == 2 and e.calc_face_angle(math.pi) < math.radians(degrees)


def main():
    tex_dir, out_glb, out_png, out_blend = kit.args()
    kit.reset()
    rng = random.Random(11)
    image = os.path.join(tex_dir, "rabbits_foot.png")
    hair, metal = kit.material("fur", (1, 1, 1), roughness=0.95, image=image), kit.material("tin", (1, 1, 1), roughness=0.45, image=image)
    foot, bm, uv = kit.new_object("foot", [hair, metal])
    body(bm, uv)
    coat(bm, uv, rng)
    for x, y, r, claw in TOES:
        toe(bm, uv, x, y, r, claw, rng)
    soft = len(bm.faces)
    cap(bm, uv, rng)
    for f in list(bm.faces)[soft:]:
        f.material_index = 1
    crisp(bm)
    kit.finish(foot, bm)
    chain, bm, uv = kit.new_object("chain", [metal])
    for at in lying():
        ball(bm, uv, at)
    kit.finish(chain, bm)
    bead, bm, uv = kit.new_object("bead", [metal])
    ball(bm, uv, (0, 0, 0))
    kit.finish(bead, bm)
    objects = [foot, chain, bead]
    print("triangles", {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in objects})
    print("from", [round(min(v.co[i] for v in foot.data.vertices), 3) for i in range(3)], "to", [round(max(v.co[i] for v in foot.data.vertices), 3) for i in range(3)])
    kit.export(out_glb, objects)
    if out_png:
        bead.hide_render = True
        kit.preview(out_png, 0.0, 0.72)
    if out_blend:
        kit.save_blend(out_blend)


main()
