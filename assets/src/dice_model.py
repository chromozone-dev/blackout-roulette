"""Builds the dice cup and the die for Liar's Dice in Blender and exports them for the mod.

usage (tools/build-assets.ps1 runs this):
  blender -b --factory-startup --python assets/src/dice_model.py -- <textures-dir> <out.glb> [<preview.png> <out.blend>]

Two objects, both at the origin:

  cup   upside down, as it stands on the table: its mouth at z = 0, around the Z axis. Its owner is at -Y
        (Godot's +Z).
  die   around its middle, the one on top (+Z), the two towards -Y and the three to +X.
        mod/modes/liars_dice/table/die.gd has the same.

What's painted where, and the cup's measurements, are in dice_textures.py.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blender_kit as kit  # noqa: E402
import bmesh  # noqa: E402
import dice_textures as art  # noqa: E402
from mathutils import Vector  # noqa: E402

EDGE = 0.48      # die.gd's EDGE
ROOM = 0.92      # cup.gd's ROOM: how far from the middle the dice may lie
DICE_HIGH = 0.52 # up to here

COLUMNS = 24
WALL = 0.055


# --- The cup ----------------------------------------------------------------------------------------------------

def bump(x, middle, width):
    """1 at the middle, 0 from `width` away."""
    return 0.5 + 0.5 * math.cos(math.pi * min(1.0, abs(x - middle) / width))


def apart(a, b):
    """Degrees from b to a, -180 to 180."""
    return (a - b + 180.0) % 360.0 - 180.0


def knocks(angle, z):
    """How far out of round the leather is. It's thick and stiff: years of slamming have barely moved it."""
    a = math.radians(angle)
    out = 0.01 * math.cos(2 * a + 0.7) + 0.005 * math.cos(3 * a - 0.4)
    out -= 0.022 * bump(apart(angle, -120), 0, 50) * bump(z, 1.5, 0.6)
    out -= 0.018 * bump(apart(angle, 70), 0, 45) * bump(z, 1.1, 0.6)
    return out


def lap(angle, z):
    """The top layer ends at the seam and lies over the other one. The bands go around over both."""
    d = apart(art.SEAM, angle)
    return 0.024 * (1.0 - d / 45.0) if 0.0 <= d < 45.0 and art.BANDS[0][1] <= z <= art.BANDS[1][0] else 0.0


def point(r, angle, z):
    a = math.radians(angle)
    return (r * math.cos(a), r * math.sin(a), z)


def columns():
    """Angles around the outside: evenly, and one on either side of the seam's edge."""
    step = 360.0 / COLUMNS
    even = [-180.0 + step * k for k in range(COLUMNS)]
    return sorted([a for a in even if abs(a - art.SEAM) > 4] + [art.SEAM - 0.7, art.SEAM + 0.7])


def outside_uv(angle, z, back):
    u = (angle if back else angle + 180.0) / 180.0
    top = art.HALF_H if back else 0
    row = top + 1.5 + (1.0 - z / art.HEIGHT) * (art.HALF_H - 3)
    return (u, 1.0 - row / art.CUP)


def boxed(box, u, v):
    """u, v from 0 to 1 (v up) in a box of the picture."""
    x0, y0, x1, y1 = box
    return ((x0 + 1 + u * (x1 - x0 - 2)) / art.CUP, 1.0 - (y1 - 1 - v * (y1 - y0 - 2)) / art.CUP)


def face(bm, uv, corners, mat, smooth=True):
    """corners: [(vertex, (u, v))]."""
    f = bm.faces.new([v for v, _ in corners])
    f.material_index = mat
    f.smooth = smooth
    for loop, (_, c) in zip(f.loops, corners):
        loop[uv].uv = c
    return f


def wall_r(z):
    return art.MOUTH_R + (art.END_R - art.MOUTH_R) * z / art.HEIGHT


# The outside from the mouth up: (z, how far beyond the wall). The bands stand out, with worn edges.
OUTSIDE = [(0.0, 0.03), (0.035, 0.055), (0.315, 0.05), (art.BANDS[0][1], 0.0), (0.8, 0.0), (1.25, 0.0), (1.7, 0.0), (art.BANDS[1][0], 0.0),
           (art.BANDS[1][0] + 0.025, 0.035), (2.355, 0.035), (art.HEIGHT, 0.0)]


def cup(tex):
    obj, bm, uv = kit.new_object("cup", [kit.material("leather", (1, 1, 1), roughness=0.8, image=os.path.join(tex, "dice_cup.png"))])
    cols = columns() + [180.0]
    rows = []
    for z, out in OUTSIDE:
        row = [(bm.verts.new(point(wall_r(z) + knocks(a, z) + lap(a, z) + out, a, z)), a) for a in cols[:-1]]
        rows.append(row + [(row[0][0], 180.0)])
    for i in range(len(rows) - 1):
        z0, z1 = OUTSIDE[i][0], OUTSIDE[i + 1][0]
        for k in range(len(cols) - 1):
            back = cols[k] >= -0.01
            ring = [(rows[i][k], z0), (rows[i][k + 1], z0), (rows[i + 1][k + 1], z1), (rows[i + 1][k], z1)]
            face(bm, uv, [(v, outside_uv(a, z, back)) for (v, a), z in ring], 0)
    # The closed end: a step down inside its edge, then a disc that has sunk a little.
    end(bm, uv, [v for v, _ in rows[-1][:-1]], art.HEIGHT, [(0.93, -0.01), (0.9, -0.09)], -0.115, art.END)
    inside = lining(bm, uv, rows[0])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:  # sharp where the leather really has an edge
        for e in f.edges:
            if len(e.link_faces) == 2 and e.calc_face_angle(0) > math.radians(50):
                e.smooth = False
    kit.finish(obj, bm)
    check_room(inside)
    return obj


def end(bm, uv, ring, z, steps, middle, box):
    """Closes a ring with smaller rings [(size, z lower)] and a point, painted from `box`."""
    centre = sum((v.co for v in ring), Vector()) / len(ring)
    reach = max((v.co - centre).to_2d().length for v in ring)

    def flat(v):
        d = (v.co - centre) / reach / 2
        return boxed(box, 0.5 + d.x, 0.5 + d.y)

    last = ring
    for size, lower in steps:
        new = []
        for v in ring:
            p = centre + (v.co - centre) * size
            new.append(bm.verts.new((p.x, p.y, v.co.z + lower)))
        for k in range(len(ring)):
            j = (k + 1) % len(ring)
            face(bm, uv, [(v, flat(v)) for v in (last[k], last[j], new[j], new[k])], 0)
        last = new
    tip = bm.verts.new((centre.x, centre.y, z + middle))
    for k in range(len(ring)):
        j = (k + 1) % len(ring)
        face(bm, uv, [(v, flat(v)) for v in (last[k], last[j], tip)], 0)


def lining(bm, uv, mouth):
    """The wall inside, from the mouth's own edge up. Returns its points."""
    levels = [0.0, 0.05, 0.3, DICE_HIGH, 1.2, 1.8, 2.16]
    rows = [mouth]
    points = []
    for z in levels[1:]:
        row = []
        for _, a in mouth[:-1]:
            v = bm.verts.new(point(wall_r(z) - WALL + min(0.0, knocks(a, z)) + (0.0 if z > 0.1 else 0.012), a, z))
            row.append((v, a))
            points.append(v.co.copy())
        row.append((row[0][0], 180.0))
        rows.append(row)
    for i in range(len(rows) - 1):
        for k in range(len(mouth) - 1):
            ring = [(rows[i][k], levels[i]), (rows[i][k + 1], levels[i]), (rows[i + 1][k + 1], levels[i + 1]), (rows[i + 1][k], levels[i + 1])]
            face(bm, uv, [(v, boxed(art.INSIDE, (a + 180) / 360, z / levels[-1])) for (v, a), z in ring], 0)
    end(bm, uv, [v for v, _ in rows[-1][:-1]], levels[-1], [(0.5, 0.03)], 0.03, art.FLOOR)
    return points


def check_room(points):
    """What cup.gd believes: a flat side between two of these points is nearer the middle than they are."""
    low = [math.hypot(p.x, p.y) for p in points if p.z <= DICE_HIGH + 0.01]
    room = min(low) * math.cos(math.pi / COLUMNS)
    print("room for the dice: %.3f" % room)
    assert room >= ROOM, "the dice would stick through the leather"


# --- The die --------------------------------------------------------------------------------------------------------

# value -> which way it looks, then its picture's right and up. Opposite sides add up to seven.
SIDES = {1: ((0, 0, 1), (1, 0, 0), (0, 1, 0)), 6: ((0, 0, -1), (1, 0, 0), (0, -1, 0)),
         2: ((0, -1, 0), (1, 0, 0), (0, 0, 1)), 5: ((0, 1, 0), (-1, 0, 0), (0, 0, 1)),
         3: ((1, 0, 0), (0, 1, 0), (0, 0, 1)), 4: ((-1, 0, 0), (0, -1, 0), (0, 0, 1))}

# Knocked off: (a corner or an edge, how much, tilted by)
CHIPPED = [((1, -1, 1), 0.1, (0.25, 0.1, -0.2)), ((-1, 1, -1), 0.115, (-0.1, 0.3, 0.2)), ((-1, -1, -1), 0.09, (0.3, -0.2, 0.0)),
           ((1, 1, -1), 0.08, (0.0, 0.2, 0.4)), ((-1, -1, 0), 0.045, (0.1, 0.0, 0.35)), ((0, 1, 1), 0.04, (0.3, 0.1, 0.0))]


def die(tex):
    rng = random.Random(8)
    obj, bm, uv = kit.new_object("die", [kit.material("bone", (1, 1, 1), roughness=0.7, image=os.path.join(tex, "dice_bone.png"))])
    bmesh.ops.create_cube(bm, size=EDGE)
    bmesh.ops.bevel(bm, geom=list(bm.edges) + list(bm.verts), offset=0.052, offset_type="OFFSET", segments=2, profile=0.6, affect="EDGES")
    for v in bm.verts:  # cut by hand
        flat = max(abs(c) for c in v.co) > EDGE / 2 - 0.001
        v.co += Vector([rng.uniform(-0.006, 0.006) for _ in range(3)]) * (0.4 if flat else 1.0)
    broken = bm.faces.layers.int.new("broken")
    for corner, deep, tilt in CHIPPED:
        n = (Vector(corner).normalized() + Vector(tilt) * 0.6).normalized()
        reach = max(v.co.dot(n) for v in bm.verts)
        cut = bmesh.ops.bisect_plane(bm, geom=list(bm.verts) + list(bm.edges) + list(bm.faces), plane_co=n * (reach - deep * 0.6), plane_no=n, clear_outer=True)
        edges = [e for e in cut["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
        for f in bmesh.ops.holes_fill(bm, edges=edges, sides=0)["faces"]:
            f[broken] = 1
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = False
        if f[broken]:
            _, across, up = max(SIDES.values(), key=lambda s: abs(f.normal.dot(Vector(s[0]))))
            for loop in f.loops:
                x, y = loop.vert.co.dot(Vector(across)), loop.vert.co.dot(Vector(up))
                loop[uv].uv = ((60 + 100 * (x / EDGE + 0.5)) / art.BONE, 1.0 - (214 - 60 * y / EDGE) / art.BONE)
            continue
        value = max(SIDES, key=lambda v: f.normal.dot(Vector(SIDES[v][0])))
        _, across, up = SIDES[value]
        col, row = art.TILES[value]
        for loop in f.loops:
            x, y = loop.vert.co.dot(Vector(across)) / EDGE + 0.5, loop.vert.co.dot(Vector(up)) / EDGE + 0.5
            u = col * (art.TILE + 2) + 0.5 + min(max(x, 0), 1) * (art.TILE - 1)
            v = row * (art.TILE + 2) + 0.5 + (1 - min(max(y, 0), 1)) * (art.TILE - 1)
            loop[uv].uv = (u / art.BONE, 1.0 - v / art.BONE)
    kit.finish(obj, bm)
    return obj


def main():
    tex_dir, out_glb, out_png, out_blend = kit.args()
    kit.reset()
    parts = [cup(tex_dir), die(tex_dir)]
    for o in parts:
        o.data.calc_loop_triangles()
        print(o.name, len(o.data.loop_triangles), "triangles")
    kit.export(out_glb, parts)
    if out_png:
        parts[1].location = (1.7, -0.9, EDGE / 2)
        kit.preview(out_png, 0.9, 1.6)
    if out_blend:
        kit.save_blend(out_blend)


if __name__ == "__main__":
    main()
