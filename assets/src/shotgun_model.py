"""Builds the Double Barrel shotgun in Blender and exports it for the mod.

usage (tools/build-assets.ps1 runs this):
  blender -b --factory-startup --python assets/src/shotgun_model.py -- <textures-dir> <out.glb> [<preview.png> <out.blend>]

A side-by-side coach gun with exposed hammers. It's modelled in the space of the game's own
shotgun, so everything that touches that one fits this one: Y runs to the muzzle, Z is up, X is
right, the gun's middle is X 0.055, the saw cuts at Y 3.94 and the muzzle is at Y 6.86. The mod
(mod/mutations/double_barrel/gun/double_barrel_gun.gd) reads these objects by name:

  stock    stock, receiver, hammers, triggers: stays put
  barrels  both barrels up to the saw line, with the fore-end: hinges open at HINGE
  tips     the rest of the barrels: what the hand saw takes off
  rim      the brass end of one shell, centred on its own barrel: one in each loaded barrel
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blender_kit as kit  # noqa: E402
import bpy  # noqa: E402

CX = 0.055          # the middle of the gun
AXIS_X = 0.215      # each barrel's distance from the middle
AXIS_Z = 0.24       # the barrels' height: the game's muzzle flash is there
BREECH = 0.42       # where the barrels meet the receiver
SAW = 3.94
MUZZLE = 6.86
HINGE = (CX, 0.7, -0.2)  # double_barrel_gun.gd has the same
BORE = 0.15
SIDES = 14

STEEL, WOOD, RECEIVER, BRASS, DARK = range(5)


def quad(bm, uv, verts, uvs, mat, smooth=True):
    f = bm.faces.new(verts)
    f.material_index = mat
    f.smooth = smooth
    for loop, c in zip(f.loops, uvs):
        loop[uv].uv = c


def along_y(bm, uv, rings, mat, sides=20, smooth=True, caps=(None, None), v_scale=0.25, v0=0.0):
    """Skins rings [(y, half width, z middle, half height, squareness)] around CX. Squareness 2 is
    an ellipse, higher is boxier. caps: material for the back and front ends (None: open)."""
    made = []
    for y, a, zc, b, n in rings:
        row = []
        for k in range(sides):
            x, z = kit._superellipse(a, b, 2 * math.pi * k / sides, n)
            row.append(bm.verts.new((CX + x, y, zc + z)))
        made.append((y, row))
    for (y0, r0), (y1, r1) in zip(made, made[1:]):
        for k in range(sides):
            k2 = (k + 1) % sides
            u0, u1 = k / sides, (k + 1) / sides
            va, vb = v0 + y0 * v_scale, v0 + y1 * v_scale
            quad(bm, uv, [r0[k], r0[k2], r1[k2], r1[k]], [(u0, va), (u1, va), (u1, vb), (u0, vb)], mat, smooth)
    for (y, row), cap, spec in ((made[0], caps[0], rings[0]), (made[-1], caps[1], rings[-1])):
        if cap is None:
            continue
        copy = [bm.verts.new(v.co) for v in row]  # its own ring, so the edge stays sharp
        quad(bm, uv, copy, [(0.5 + (v.co.x - CX) * 0.5, 0.5 + (v.co.z - spec[2]) * 0.5) for v in copy], cap, False)


def tube(bm, uv, x, profile, mat, sides=SIDES, z=AXIS_Z, v=(0.0, 1.0), smooth=True):
    """Revolves [(y, radius)] around a barrel's axis."""
    rows = []
    y0, y1 = profile[0][0], profile[-1][0]
    for y, r in profile:
        rows.append([bm.verts.new((x + r * math.cos(2 * math.pi * k / sides), y, z + r * math.sin(2 * math.pi * k / sides))) for k in range(sides)])
    for i in range(len(rows) - 1):
        vs = [v[0] + (v[1] - v[0]) * ((profile[j][0] - y0) / (y1 - y0) if y1 != y0 else j - i) for j in (i, i + 1)]
        for k in range(sides):
            k2 = (k + 1) % sides
            quad(bm, uv, [rows[i][k], rows[i][k2], rows[i + 1][k2], rows[i + 1][k]],
                 [(k / sides, vs[0]), ((k + 1) / sides, vs[0]), ((k + 1) / sides, vs[1]), (k / sides, vs[1])], mat, smooth)


def ring(bm, uv, x, y, r0, r1, mat, sides=SIDES, z=AXIS_Z):
    """A flat ring facing along Y (r0 0: a disc)."""
    outer = [bm.verts.new((x + r1 * math.cos(2 * math.pi * k / sides), y, z + r1 * math.sin(2 * math.pi * k / sides))) for k in range(sides)]
    if r0 == 0:
        quad(bm, uv, outer, [(0.5 + 0.5 * math.cos(2 * math.pi * k / sides), 0.5 + 0.5 * math.sin(2 * math.pi * k / sides)) for k in range(sides)], mat, False)
        return
    inner = [bm.verts.new((x + r0 * math.cos(2 * math.pi * k / sides), y, z + r0 * math.sin(2 * math.pi * k / sides))) for k in range(sides)]
    for k in range(sides):
        k2 = (k + 1) % sides
        quad(bm, uv, [inner[k], inner[k2], outer[k2], outer[k]], [(k / sides, 0.0), ((k + 1) / sides, 0.0), ((k + 1) / sides, 0.02), (k / sides, 0.02)], mat, False)


def box(bm, uv, lo, hi, mat, taper=1.0, scale=0.5, ends=None):
    """A box; `taper` narrows its top (X and Y), `ends` is another material for its two Y faces."""
    mid = [(a + b) / 2 for a, b in zip(lo, hi)]
    v = []
    for z in (lo[2], hi[2]):
        k = taper if z == hi[2] else 1.0
        for x, y in ((lo[0], lo[1]), (hi[0], lo[1]), (hi[0], hi[1]), (lo[0], hi[1])):
            v.append((mid[0] + (x - mid[0]) * k, mid[1] + (y - mid[1]) * k, z))
    for face in ((0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
        verts = [bm.verts.new(v[i]) for i in face]
        axis = 2 if face in ((0, 1, 2, 3), (4, 5, 6, 7)) else 0
        quad(bm, uv, verts, [((c.co.x + c.co.y) * scale, (c.co.y if axis == 2 else c.co.z) * scale) for c in verts],
             ends if ends is not None and face in ((0, 1, 5, 4), (2, 3, 7, 6)) else mat, False)


def strip(bm, uv, x0, x1, outline, mat):
    """An outline [(y, z)] (closed) extruded from x0 to x1: hammers, triggers, the guard."""
    a = [bm.verts.new((x0, y, z)) for y, z in outline]
    b = [bm.verts.new((x1, y, z)) for y, z in outline]
    tex = [(y * 0.4, z * 0.4) for y, z in outline]
    quad(bm, uv, a, tex, mat, False)
    quad(bm, uv, b, tex, mat, False)
    n = len(outline)
    for i in range(n):
        j = (i + 1) % n
        quad(bm, uv, [bm.verts.new(v.co) for v in (a[i], a[j], b[j], b[i])], [(0, 0), (0.1, 0), (0.1, 0.1), (0, 0.1)], mat, False)


def ribbon(path, thickness):
    """A closed outline around a (y, z) path: a bent strip of metal seen from the side."""
    left, right = [], []
    for i, (y, z) in enumerate(path):
        y0, z0 = path[max(0, i - 1)]
        y1, z1 = path[min(len(path) - 1, i + 1)]
        d = math.hypot(y1 - y0, z1 - z0) or 1.0
        ny, nz = -(z1 - z0) / d * thickness / 2, (y1 - y0) / d * thickness / 2
        left.append((y + ny, z + nz))
        right.append((y - ny, z - nz))
    return left + right[::-1]


def stock(mats):
    obj, bm, uv = kit.new_object("stock", mats)
    # Butt to wrist: top and bottom edges follow the game's stock, so the right hand sits on it.
    edges = [(-6.74, -1.92, -0.10), (-6.0, -1.62, -0.05), (-5.1, -1.2, 0.0), (-4.5, -0.94, 0.05), (-4.1, -1.02, 0.1),
             (-3.8, -1.12, 0.14), (-3.5, -1.02, 0.2), (-3.2, -0.66, 0.27), (-2.95, -0.42, 0.33), (-2.6, -0.36, 0.42)]
    along_y(bm, uv, [(y, 0.215, (lo + hi) / 2, (hi - lo) / 2, 2.6) for y, lo, hi in edges], WOOD)
    along_y(bm, uv, [(-6.86, 0.2, -1.01, 0.89, 2.8), (-6.74, 0.217, -1.01, 0.915, 2.8)], DARK, caps=(DARK, None))  # butt plate
    # The receiver: from the wrist's width to both barrels'.
    along_y(bm, uv, [(-2.62, 0.225, 0.03, 0.4, 3.0), (-2.2, 0.3, 0.04, 0.4, 3.5), (-1.7, 0.39, 0.05, 0.4, 5.0), (BREECH, 0.42, 0.06, 0.42, 6.0)],
            STEEL, sides=24, caps=(None, STEEL), v_scale=0.25, v0=0.8)  # keeps clear of the texture's worn ends
    # Side plates.
    for side in (-1, 1):
        x = CX + side * 0.427
        pts = [(BREECH - 0.06, -0.3), (-1.62, -0.27), (-1.62, 0.36), (BREECH - 0.06, 0.4)]
        order = pts if side > 0 else pts[::-1]
        uvs = [((BREECH - 0.06 - y) / 1.98, (z + 0.3) / 0.7) for y, z in order]
        quad(bm, uv, [bm.verts.new((x - side * (0.03 if y < -1 else 0.0), y, z)) for y, z in order], uvs, RECEIVER, False)
    # The standing breech the barrels close against, with a firing pin for each.
    for side in (-1, 1):
        ring(bm, uv, CX + side * AXIS_X, BREECH + 0.004, 0, 0.17, DARK)
        ring(bm, uv, CX + side * AXIS_X, BREECH + 0.008, 0, 0.03, BRASS, sides=8)
        fence = [(BREECH - 0.42, 0.13), (BREECH - 0.2, 0.225), (BREECH, 0.235)]
        tube(bm, uv, CX + side * AXIS_X, fence, STEEL, v=(0.2, 0.4))
        # Exposed hammers: a curved spur each, cocked back.
        hammer = [(-0.95, 0.3), (-0.6, 0.34), (-0.52, 0.46), (-0.58, 0.59), (-0.7, 0.7), (-0.91, 0.79), (-1.02, 0.76), (-0.85, 0.66), (-0.78, 0.57), (-0.85, 0.48), (-0.98, 0.42)]
        strip(bm, uv, CX + side * 0.3 - 0.055, CX + side * 0.3 + 0.055, hammer, STEEL)
        # A trigger each, one behind the other.
        y = -1.45 - (0.28 if side > 0 else 0.0)
        strip(bm, uv, CX + side * 0.05 - 0.035, CX + side * 0.05 + 0.035, ribbon([(y, -0.3), (y + 0.05, -0.42), (y + 0.02, -0.54), (y - 0.06, -0.62)], 0.055), BRASS)
    strip(bm, uv, CX - 0.07, CX + 0.07, ribbon([(-1.05, -0.33), (-1.08, -0.6), (-1.25, -0.74), (-1.6, -0.78), (-1.95, -0.74), (-2.15, -0.58), (-2.3, -0.36)], 0.05), STEEL)
    # Top lever and its pivot, and the tang screw.
    box(bm, uv, (CX - 0.075, -2.35, 0.42), (CX + 0.075, -1.2, 0.51), STEEL, taper=0.85)
    box(bm, uv, (CX - 0.11, -2.5, 0.42), (CX + 0.11, -2.28, 0.55), STEEL, taper=0.7)
    kit.finish(obj, bm)
    return obj


RADIUS = [(BREECH, 0.222), (1.0, 0.218), (1.6, 0.207), (SAW, 0.193), (MUZZLE - 0.12, 0.183), (MUZZLE, 0.19)]


def radius_at(y):
    for (y0, r0), (y1, r1) in zip(RADIUS, RADIUS[1:]):
        if y <= y1:
            return r0 + (r1 - r0) * (y - y0) / (y1 - y0)
    return RADIUS[-1][1]


def barrel_pair(bm, uv, y0, y1, v):
    ys = [y0] + [y for y, _ in RADIUS if y0 < y < y1] + [y1]
    for side in (-1, 1):
        x = CX + side * AXIS_X
        tube(bm, uv, x, [(y, radius_at(y)) for y in ys], STEEL, v=v)
        for y, inward in ((y0, 1), (y1, -1)):
            ring(bm, uv, x, y, BORE, radius_at(y), STEEL)
            tube(bm, uv, x, [(y, BORE), (y + inward * 0.5, BORE * 0.96)], DARK, v=(0.4, 0.5))
            ring(bm, uv, x, y + inward * 0.5, 0, BORE * 0.96, DARK)
    # The ribs that join them, above and below.
    # They stop short of the muzzle, dark at the end, so from the front they read as the gap.
    end = y1 - 0.05 if y1 == MUZZLE else y1
    box(bm, uv, (CX - 0.07, y0, AXIS_Z + 0.08), (CX + 0.07, end, AXIS_Z + 0.185), STEEL, scale=0.3, ends=DARK)
    box(bm, uv, (CX - 0.08, y0, AXIS_Z - 0.16), (CX + 0.08, end, AXIS_Z - 0.08), STEEL, scale=0.3, ends=DARK)


def barrels(mats):
    obj, bm, uv = kit.new_object("barrels", mats)
    barrel_pair(bm, uv, BREECH + 0.012, SAW, (0.0, 0.55))
    # Fore-end: hangs under the barrels where the left hand holds the game's pump.
    along_y(bm, uv, [(0.62, 0.34, -0.12, 0.2, 3.0), (0.9, 0.39, -0.13, 0.27, 3.0), (2.2, 0.4, -0.13, 0.29, 2.8), (3.2, 0.37, -0.1, 0.27, 2.8), (3.55, 0.27, -0.02, 0.18, 2.6)],
            WOOD, sides=20, caps=(STEEL, WOOD))
    box(bm, uv, (CX - 0.2, BREECH + 0.05, -0.3), (CX + 0.2, 0.7, 0.1), STEEL)  # the lump the hinge goes through
    kit.finish(obj, bm)
    return obj


def tips(mats):
    obj, bm, uv = kit.new_object("tips", mats)
    barrel_pair(bm, uv, SAW, MUZZLE, (0.55, 1.0))
    bead = [(MUZZLE - 0.2, 0.012), (MUZZLE - 0.16, 0.04), (MUZZLE - 0.1, 0.04), (MUZZLE - 0.06, 0.012)]
    tube(bm, uv, CX, bead, BRASS, sides=8, z=AXIS_Z + 0.215)
    kit.finish(obj, bm)
    return obj


def rim(mats):
    """Centred on X and Z, its back face at Y 0."""
    obj, bm, uv = kit.new_object("rim", mats)
    tube(bm, uv, 0, [(0.0, 0.19), (0.05, 0.19), (0.05, 0.15), (0.3, 0.15)], BRASS, sides=12, z=0)
    ring(bm, uv, 0, 0.0, 0.05, 0.19, BRASS, sides=12, z=0)
    ring(bm, uv, 0, 0.004, 0, 0.052, STEEL, sides=12, z=0)
    kit.finish(obj, bm)
    return obj


def render(path, objs):
    """Three looks at once are more use than one: closed from the side, over the shoulder, open."""
    import mathutils
    scene = bpy.context.scene
    engines = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
    scene.render.engine = next((e for e in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT") if e in engines), engines[0])
    scene.render.resolution_x, scene.render.resolution_y = 960, 420
    world = bpy.data.worlds.new("world")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.09, 0.085, 0.08, 1)
    scene.world = world
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    for loc, energy in (((5, -3, 7), 1500), ((-6, 2, 5), 900), ((3, 8, 4), 700)):
        light = bpy.data.objects.new("light", bpy.data.lights.new("light", "POINT"))
        light.data.energy = energy
        light.location = loc
        scene.collection.objects.link(light)
    views = {"side": ((13, -1, 3), (0, 0, -0.4), 0), "over": ((2.2, -7.5, 3.6), (0, 1.5, -0.2), 0), "open": ((4.0, -4.2, 3.2), (0, 0.6, 0.1), 34)}
    base, ext = os.path.splitext(path)
    for name, (eye, at, angle) in views.items():
        cam.location = eye
        cam.rotation_euler = (mathutils.Vector(at) - mathutils.Vector(eye)).to_track_quat("-Z", "Y").to_euler()
        turn = mathutils.Matrix.Translation(HINGE) @ mathutils.Matrix.Rotation(math.radians(-angle), 4, "X") @ mathutils.Matrix.Translation([-c for c in HINGE])
        for o in objs:
            if o.name.startswith(("barrels", "tips")):
                o.matrix_world = turn
        scene.render.filepath = f"{base}_{name}{ext}"
        bpy.ops.render.render(write_still=True)
    for o in objs:
        if o.name.startswith(("barrels", "tips")):
            o.matrix_world = mathutils.Matrix.Identity(4)


def main():
    tex_dir, out_glb, out_png, out_blend = kit.args()
    kit.reset()
    image = lambda n: os.path.join(tex_dir, f"shotgun_{n}.png")  # noqa: E731
    mats = [
        kit.material("steel", (1, 1, 1), roughness=0.5, metallic=0.3, image=image("steel")),
        kit.material("wood", (1, 1, 1), roughness=0.7, image=image("wood")),
        kit.material("receiver", (1, 1, 1), roughness=0.5, metallic=0.3, image=image("receiver")),
        kit.material("brass", (0.45, 0.28, 0.09), roughness=0.45, metallic=0.4),
        kit.material("dark", (0.012, 0.011, 0.01), roughness=0.95),
    ]
    objs = [stock(mats), barrels(mats), tips(mats), rim(mats)]
    kit.export(out_glb, objs)
    objs[3].hide_render = True
    if out_png:
        render(out_png, objs)
    if out_blend:
        kit.save_blend(out_blend)
    print("triangles", sum(len(p.vertices) - 2 for o in objs for p in o.data.polygons))


main()
