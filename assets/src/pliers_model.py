"""Builds the Pliers in Blender, and the die they crush, and exports them for the mod.

usage (tools/build-assets.ps1 runs this):
  blender -b --factory-startup --python assets/src/pliers_model.py -- <textures-dir> <out.glb> [<preview.png> <out.blend>]

They lie flat, around the bolt, shut, their jaws away from whoever holds them (+Y, Godot's -Z):

  left, right        the two halves, named after their handles. They cross at the bolt, so left's jaw is on the right.
  bolt               what they turn around (Z, Godot's Y)
  shard1 .. shard3   the die in three pieces, each around its own middle and standing where it is in the die
  crumb              a splinter of it

items/pliers.gd has the same places.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blender_kit as kit  # noqa: E402
import bmesh  # noqa: E402
import bpy  # noqa: E402
import dice_model  # noqa: E402
import dice_textures  # noqa: E402
import pliers_textures as art  # noqa: E402
from mathutils import Vector  # noqa: E402

FLAT = 0.115     # half as thick as they are

# (y, inside, outside) of the jaw on the right: a hollow for pipes, then the teeth.
JAW = [(0.14, 0.0, 0.26), (0.27, 0.1, 0.3), (0.37, 0.145, 0.315), (0.48, 0.12, 0.3), (0.55, 0.012, 0.285)]
TOOTH = 0.047
# (x, y, half as wide) along the handle on the left.
HANDLE = [(-0.03, -0.08, 0.15), (-0.17, -0.27, 0.11), (-0.265, -0.5, 0.088), (-0.31, -0.78, 0.08), (-0.315, -1.05, 0.078), (-0.285, -1.33, 0.078), (-0.25, -1.55, 0.078), (-0.262, -1.66, 0.074)]


def uv_of(area, u, v):
    x, y, w, h = art.AREAS[area]
    return ((x + min(max(u, 0.01), 0.99) * w) / art.ATLAS, 1.0 - (y + (1.0 - min(max(v, 0.01), 0.99)) * h) / art.ATLAS)


def on_steel(co):
    return uv_of("steel", 0.5 + (co.x + co.z * 0.25) / art.ACROSS, (co.y - art.LOW) / (art.HIGH - art.LOW))


def face(bm, uv, verts, paint, smooth=False):
    f = bm.faces.new(verts)
    f.smooth = smooth
    for loop in f.loops:
        loop[uv].uv = paint(loop.vert.co)
    return f


def loft(bm, uv, rings, paint, smooth=False, ends=True):
    """Rings of as many points each, and what closes the first and the last."""
    rows = [[bm.verts.new(p) for p in r] for r in rings]
    n = len(rows[0])
    for i, (a, b) in enumerate(zip(rows, rows[1:])):
        for k in range(n):
            j = (k + 1) % n
            face(bm, uv, [a[k], a[j], b[j], b[k]], lambda co, i=i, k=k: paint(co, i, k), smooth)
    if ends:
        face(bm, uv, rows[0], lambda co: paint(co, 0, 0))
        face(bm, uv, rows[-1], lambda co: paint(co, len(rows) - 2, 0))


def slab(a, b, t, cut):
    """The outline of a flat bar cut across from a to b (x, y), t thick to either side, its corners off."""
    a, b = Vector((*a, 0)), Vector((*b, 0))
    d = (b - a).normalized() * cut
    up = Vector((0, 0, 1))
    return [a + up * -(t - cut), a + d - up * t, b - d - up * t, b - up * (t - cut), b + up * (t - cut), b - d + up * t, a + d + up * t, a + up * (t - cut)]


def along(path, i):
    """The way a path runs at one of its points."""
    p, q = path[max(0, i - 1)], path[min(len(path) - 1, i + 1)]
    return Vector((q[0] - p[0], q[1] - p[1], 0)).normalized()


def at(t):
    """A point `t` (0 to 1) down the handle: x, y, half as wide, and the way it runs."""
    s = t * (len(HANDLE) - 1)
    i = min(int(s), len(HANDLE) - 2)
    p, q, k = HANDLE[i], HANDLE[i + 1], s - i
    way = along(HANDLE, i).lerp(along(HANDLE, i + 1), k).normalized()
    return [a + (b - a) * k for a, b in zip(p, q)] + [way]


def sleeve(bm, uv, area, rings, rng, ragged):
    """Something around the handle: rings of (t, how far it stands off), the ones in `ragged` torn."""
    out = []
    for n, (t, off) in enumerate(rings):
        row = []
        for k in range(10):
            a = math.tau * k / 10
            x, y, w, way = at(min(1.0, max(0.0, t + (rng.uniform(-0.035, 0.035) if n in ragged else 0.0))))
            side = Vector((way.y, -way.x, 0))
            r = Vector((math.copysign(abs(math.cos(a)) ** 0.75, math.cos(a)) * (w + off), math.copysign(abs(math.sin(a)) ** 0.75, math.sin(a)) * (0.075 + off), 0))
            row.append(Vector((x, y, 0)) + side * r.x + Vector((0, 0, r.y)))
        out.append(row)

    def paint(co, i, k):
        return uv_of(area, 0.5 + co.z * 2.6 + (co.x + 0.28) * 0.9, 1.0 + (co.y + 0.45) / 1.3)
    loft(bm, uv, out, paint, True)


def half(name, mat, mirrored, rng):
    """One lever: the jaw on the right, its half of the joint, the handle on the left. The other one is its mirror image."""
    obj, bm, uv = kit.new_object(name, [mat])
    rows, tip = [], art.TEETH[1]
    jaw = list(JAW)
    y, n = JAW[-1][0], 0
    while y + TOOTH <= tip:
        y, n = y + TOOTH, n + 1
        k = (y - JAW[-1][0]) / (tip - JAW[-1][0])
        jaw.append((y, 0.04 if n % 2 else 0.01, 0.285 - 0.15 * k ** 1.5))
    for y, x0, x1 in jaw:
        k = max(0.0, (y - 0.3) / (tip - 0.3))
        rows.append(slab((x0, y), (x1, y), FLAT * (1.0 - 0.25 * k), 0.022))
    # The side that bites is the last one of every ring.
    loft(bm, uv, rows, lambda co, i, k: uv_of("bright", 0.5 + co.z * 3, co.y * 2.2 % 1.0) if k == 7 and i >= len(JAW) - 1 else on_steel(co))
    bars = []
    for i, (x, y, w) in enumerate(HANDLE):
        way = along(HANDLE, i)
        side = Vector((way.y, -way.x, 0)) * w
        bars.append(slab((x - side.x, y - side.y), (x + side.x, y + side.y), 0.1 if i == 0 else 0.078, 0.02))
    loft(bm, uv, bars, lambda co, i, k: on_steel(co))
    lapped(bm, uv, 0.0, 0.142)
    if mirrored:
        # Red rubber, torn right around: only what's below the tear still holds.
        sleeve(bm, uv, "rubber", [(0.42, 0.028), (0.45, 0.048), (0.52, 0.05), (0.57, 0.046), (0.6, 0.03)], rng, (3, 4))
        sleeve(bm, uv, "rubber", [(0.655, 0.03), (0.68, 0.05), (0.76, 0.05), (0.9, 0.05), (0.985, 0.052), (1.0, 0.03)], rng, (0, 1))
    else:
        rings, t = [(0.4, 0.012)], 0.4
        while t < 0.95:  # every turn lies half over the last one
            rings += [(t + 0.01, 0.046 + rng.uniform(-0.008, 0.012)), (t + 0.075, 0.026)]
            t += 0.08
        sleeve(bm, uv, "tape", rings + [(0.99, 0.045), (1.0, 0.02)], rng, ())
    if mirrored:
        for v in bm.verts:  # and turned over: its half of the joint is the lower one
            v.co.x, v.co.z = -v.co.x, -v.co.z
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()
    for e in bm.edges:
        e.smooth = len(e.link_faces) == 2 and e.calc_face_angle(math.pi) < math.radians(38)
    kit.finish(obj, bm)
    return obj


def lapped(bm, uv, z0, z1, r=0.275, sides=14):
    rings = []
    for size, z in ((r, z0), (r, z1 - 0.025), (r - 0.03, z1)):
        rings.append([(size * math.cos(math.tau * k / sides), size * math.sin(math.tau * k / sides), z) for k in range(sides)])
    loft(bm, uv, rings, lambda co, i, k: on_steel(co))


def bolt(mat):
    obj, bm, uv = kit.new_object("bolt", [mat])
    for way, sides, r, high in ((1, 10, 0.135, 0.05), (-1, 6, 0.13, 0.07)):
        rings = []
        for size, z in ((r, 0.13), (r, 0.142 + high - 0.02), (r - 0.025, 0.142 + high)):
            rings.append([(size * math.cos(math.tau * k / sides), size * math.sin(math.tau * k / sides), way * z) for k in range(sides)])
        loft(bm, uv, rings, lambda co, i, k: uv_of("bolt", 0.5 + co.x / 0.3, 0.5 + co.y / 0.3))
    kit.finish(obj, bm)
    return obj


# --- The die ------------------------------------------------------------------------------------------------------

# Where it breaks: (through this point, across this way, how far its middle bulges out of that plane).
BREAKS = [((0.02, 0.0, 0.0), (1.0, 0.22, 0.35), 0.05), ((0.0, 0.03, 0.02), (-0.3, 1.0, -0.4), -0.045)]
# Each piece: which side of which break it's on.
SHARDS = [[(0, -1)], [(0, 1), (1, -1)], [(0, 1), (1, 1)]]


def raw(co, n):
    """Inside it's plain bone: dice_model.py's own place for what's been knocked off."""
    a = n.cross(Vector((0.3, 0.2, 1.0))).normalized()
    b = n.cross(a)
    return ((60 + 100 * (co.dot(a) / dice_model.EDGE + 0.5)) / dice_textures.BONE, 1.0 - (214 - 60 * co.dot(b) / dice_model.EDGE) / dice_textures.BONE)


def shards(tex):
    die = dice_model.die(tex)
    out = []
    for i, sides in enumerate(SHARDS):
        bm = bmesh.new()
        bm.from_mesh(die.data)
        uv = bm.loops.layers.uv.active
        for which, side in sides:
            through, across, bulge = BREAKS[which]
            n = Vector(across).normalized()
            cut = bmesh.ops.bisect_plane(bm, geom=list(bm.verts) + list(bm.edges) + list(bm.faces), plane_co=through, plane_no=n * side, clear_inner=True)
            edges = [e for e in cut["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
            fill = bmesh.ops.holes_fill(bm, edges=edges, sides=0)["faces"]
            poked = bmesh.ops.poke(bm, faces=fill)
            for v in poked["verts"]:
                v.co += n * bulge  # the same on both sides, so they still fit together
            for f in poked["faces"]:
                f.smooth = False
                for loop in f.loops:
                    loop[uv].uv = raw(loop.vert.co, n)
        middle = sum((v.co for v in bm.verts), Vector()) / len(bm.verts)
        for v in bm.verts:
            v.co -= middle
        mesh = bpy.data.meshes.new("shard%d" % (i + 1))
        obj = bpy.data.objects.new(mesh.name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        mesh.materials.append(die.data.materials[0])
        kit.finish(obj, bm)
        obj.location = middle
        out.append(obj)
    crumb, bm, uv = kit.new_object("crumb", [die.data.materials[0]])
    a, b, c, d = [bm.verts.new(p) for p in ((-0.06, -0.035, -0.02), (0.055, -0.03, -0.024), (0.01, 0.05, -0.02), (0.005, 0.0, 0.045))]
    for tri in ((a, c, b), (a, b, d), (b, c, d), (c, a, d)):
        face(bm, uv, tri, lambda co: raw(co * 3, Vector((0.2, 0.3, 1.0))))
    kit.finish(crumb, bm)
    bpy.data.objects.remove(die)
    return out + [crumb]


def main():
    tex_dir, out_glb, out_png, out_blend = kit.args()
    kit.reset()
    rng = random.Random(6)
    mat = kit.material("steel", (1, 1, 1), roughness=0.5, image=os.path.join(tex_dir, "pliers.png"))
    objects = [half("left", mat, False, rng), half("right", mat, True, rng), bolt(mat)] + shards(tex_dir)
    print("triangles", {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in objects})
    kit.export(out_glb, objects)
    if out_png:
        kit.preview(out_png, 0.0, 0.8)
    if out_blend:
        kit.save_blend(out_blend)


main()
