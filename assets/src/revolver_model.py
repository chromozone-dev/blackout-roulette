"""Builds the revolver in Blender, bakes its one texture and exports it for the mod.

usage (tools/build-assets.ps1 runs this):
  blender -b --factory-startup --python assets/src/revolver_model.py -- <textures-dir> <out.glb> [<preview.png> <out.blend>]

An old six-shot service revolver. Y runs to the muzzle, Z is up, X is right, and the cylinder turns
around the Y axis. Each moving part is an object whose origin is the point it turns around:

  frame     frame, barrel, sights, guard and grips
  crane     the arm the cylinder hangs on: swings out to the left (-X) around Y
  cylinder  chamber 0 is on top, in line with the barrel; the rest follow clockwise seen from behind
  hammer    down; cocked it leans back around X
  trigger   forward; pulled it moves back around X
  star      the ejector and its rod: slides back along the cylinder's axis
  round     a cartridge, its base at the origin
  spent     the same, fired

The wear is baked: edges rub bright, corners hold dirt, and the texture knows where those are.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blender_kit as kit  # noqa: E402
import bmesh  # noqa: E402
import bpy  # noqa: E402
import mathutils  # noqa: E402

ATLAS = 1024

CYL_R, CYL_Y = 0.37, 0.36     # the cylinder: radius, half length
CHAMBER_R, CHAMBER = 0.235, 0.088  # from its axis to a chamber's, and a chamber's radius
BORE_Z = CHAMBER_R            # the top chamber lines up with the barrel
MUZZLE = 2.5
CRANE = (-0.085, 0.0, -0.42)
HAMMER = (0.0, -0.8, -0.06)
TRIGGER = (0.0, -0.36, -0.46)

MATS = {}


# --- Building solids ------------------------------------------------------------------------------

def solid(name, mat, bm):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(MATS[mat])
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def slab(mat, outline, x0, x1, axis="x", bevel=0.0, segments=2):
    """A closed outline pushed through from x0 to x1. axis x: outline is (y, z); y: it's (x, z)."""
    bm = bmesh.new()
    place = (lambda a, b, t: (t, a, b)) if axis == "x" else (lambda a, b, t: (a, t, b))
    ends = [[bm.verts.new(place(a, b, t)) for a, b in outline] for t in (x0, x1)]
    for end in ends:
        bm.faces.new(end)
    n = len(outline)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((ends[0][i], ends[0][j], ends[1][j], ends[1][i]))
    obj = solid("slab", mat, bm)
    return rounded(obj, bevel, segments) if bevel else obj


def turned(mat, profile, sides=24, x=0.0, z=0.0, bevel=0.0, squash=1.0):
    """[(y, radius)] turned around an axis along Y. Closed at both ends."""
    bm = bmesh.new()
    rows = []
    for y, r in profile:
        if r == 0:
            rows.append([bm.verts.new((x, y, z))])
        else:
            rows.append([bm.verts.new((x + r * squash * math.sin(2 * math.pi * k / sides), y, z + r * math.cos(2 * math.pi * k / sides))) for k in range(sides)])
    for a, b in zip(rows, rows[1:]):
        for k in range(sides):
            k2 = (k + 1) % sides
            quad = [a[k % len(a)], a[k2 % len(a)], b[k2 % len(b)], b[k % len(b)]]
            quad = [v for i, v in enumerate(quad) if v not in quad[:i]]
            bm.faces.new(quad)
    for row in (rows[0], rows[-1]):
        if len(row) > 2:
            bm.faces.new(row)
    obj = solid("turned", mat, bm)
    return rounded(obj, bevel, 2) if bevel else obj


def apply(obj, modifier):
    with bpy.context.temp_override(object=obj, active_object=obj, selected_objects=[obj]):
        bpy.ops.object.modifier_apply(modifier=modifier.name)


def rounded(obj, width, segments=2, angle=35):
    m = obj.modifiers.new("bevel", "BEVEL")
    m.width, m.segments, m.limit_method, m.angle_limit = width, segments, "ANGLE", math.radians(angle)
    m.use_clamp_overlap = True
    apply(obj, m)
    return obj


def minus(obj, *tools):
    for t in tools:
        m = obj.modifiers.new("cut", "BOOLEAN")
        m.operation, m.object, m.solver = "DIFFERENCE", t, "EXACT"
        apply(obj, m)
        bpy.data.objects.remove(t)
    return obj


def block(lo, hi, mat="steel", bevel=0.0):
    return slab(mat, [(lo[1], lo[2]), (hi[1], lo[2]), (hi[1], hi[2]), (lo[1], hi[2])], lo[0], hi[0], bevel=bevel)


def join(name, parts, origin=(0, 0, 0)):
    """One object from several, its origin where it turns, shaded smooth except over real edges."""
    with bpy.context.temp_override(active_object=parts[0], object=parts[0], selected_editable_objects=parts, selected_objects=parts):
        bpy.ops.object.join()
    obj = parts[0]
    obj.name = obj.data.name = name
    obj.data.transform(mathutils.Matrix.Translation([-c for c in origin]))
    obj.location = origin
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0004)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=0.0004)
    for f in bm.faces:
        f.smooth = True
    for e in bm.edges:
        e.smooth = len(e.link_faces) == 2 and e.calc_face_angle(math.pi) < math.radians(38)
    bm.to_mesh(obj.data)
    bm.free()
    m = obj.modifiers.new("normals", "WEIGHTED_NORMAL")
    m.keep_sharp = True
    apply(obj, m)
    return obj


def curve(points, steps=5):
    """Through these points, smoothly (Catmull-Rom)."""
    out = []
    n = len(points)
    for i in range(n - 1):
        p = [points[max(i - 1, 0)], points[i], points[i + 1], points[min(i + 2, n - 1)]]
        for s in range(steps):
            t = s / steps
            out.append(tuple(0.5 * (2 * p[1][k] + (p[2][k] - p[0][k]) * t + (2 * p[0][k] - 5 * p[1][k] + 4 * p[2][k] - p[3][k]) * t * t
                                    + (3 * p[1][k] - p[0][k] - 3 * p[2][k] + p[3][k]) * t ** 3) for k in (0, 1)))
    return out + [points[-1]]


def ribbon(path, widths):
    """A closed outline around a path, `widths` thick along it."""
    left, right = [], []
    for i, (a, b) in enumerate(path):
        a0, b0 = path[max(0, i - 1)]
        a1, b1 = path[min(len(path) - 1, i + 1)]
        d = math.hypot(a1 - a0, b1 - b0) or 1.0
        t = i / (len(path) - 1) * (len(widths) - 1)
        w = widths[int(t)] + (widths[min(int(t) + 1, len(widths) - 1)] - widths[int(t)]) * (t % 1)
        na, nb = -(b1 - b0) / d * w / 2, (a1 - a0) / d * w / 2
        left.append((a + na, b + nb))
        right.append((a - na, b - nb))
    return left + right[::-1]


def arc(cx, cz, r, a0, a1, n):
    return [(cx + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)), cz + r * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]


# --- The parts ----------------------------------------------------------------------------------------

BACKSTRAP = [(-0.99, 0.0), (-1.13, -0.06), (-1.21, -0.2), (-1.22, -0.42), (-1.29, -0.78), (-1.45, -1.12), (-1.63, -1.36), (-1.68, -1.47)]
FRONTSTRAP = [(-1.6, -1.55), (-1.15, -1.67), (-1.04, -1.64), (-0.97, -1.42), (-0.9, -1.08), (-0.82, -0.8), (-0.82, -0.56)]


def frame():
    parts = []
    body = [(0.68, 0.43), (0.62, 0.475), (-0.5, 0.475), (-0.6, 0.45), (-0.7, 0.33)] + curve([(-0.78, 0.2), (-0.88, 0.09), (-0.99, 0.0)], 3) \
        + [(-1.02, -0.3), (-0.88, -0.56), (-0.7, -0.6)] + curve([(0.24, -0.565), (0.45, -0.52), (0.59, -0.38), (0.655, -0.16), (0.68, 0.04)], 3)
    b = slab("steel", body, -0.17, 0.17, bevel=0.05, segments=3)
    minus(b,
          block((-1, -0.395, -0.398), (1, 0.39, 0.386)),            # the cylinder's window
          block((-1, 0.38, -0.12), (1, 0.565, 0.14)),              # and the crane's
          block((-1, 0.38, -0.515), (0.05, 0.565, -0.1)),
          block((-0.062, -1.2, -0.12), (0.062, -0.47, 0.6)),      # the hammer's slot
          block((-0.055, -0.62, -0.8), (0.055, -0.14, -0.46)))    # the trigger's
    parts.append(rounded(b, 0.012, 2))
    # The shield behind the cylinder, as round as the cylinder, tapering into the frame.
    shield = turned("steel", [(-0.392, 0.356), (-0.44, 0.356), (-0.5, 0.335), (-0.58, 0.285), (-0.68, 0.2), (-0.76, 0.12)], 28)
    minus(shield, block((-0.062, -1.2, -0.05), (0.062, -0.47, 0.6)), block((-0.45, -0.9, 0.33), (0.45, -0.3, 0.6)))
    parts.append(rounded(shield, 0.012, 2))
    parts.append(turned("dark", [(-0.41, 0.026), (-0.388, 0.026)], 10, z=BORE_Z))  # firing pin hole
    # Barrel: swollen where it screws into the frame, a crowned muzzle.
    profile = [(0.378, 0.1), (0.56, 0.1), (0.561, 0.205), (0.68, 0.205), (0.76, 0.19), (1.0, 0.172), (1.7, 0.155), (MUZZLE - 0.03, 0.146), (MUZZLE, 0.128)]
    barrel = turned("barrel", profile, 28, z=BORE_Z)
    minus(barrel, turned("dark", [(0.3, 0.075), (MUZZLE + 0.1, 0.075)], 16, z=BORE_Z), turned("dark", [(MUZZLE - 0.02, 0.075), (MUZZLE + 0.03, 0.118)], 16, z=BORE_Z))
    parts.append(barrel)
    parts.append(turned("dark", [(MUZZLE - 0.45, 0.08), (MUZZLE - 0.44, 0.08)], 12, z=BORE_Z))  # no seeing through it
    # The top strap carries on over the barrel's root.
    parts.append(slab("steel", [(0.66, 0.3), (0.66, 0.452), (0.72, 0.43), (0.8, 0.36), (0.8, 0.3)], -0.09, 0.09, bevel=0.018))
    # Sights: a half moon blade in front, a groove with ears behind.
    blade = [(2.12, 0.36), (2.17, 0.46), (2.24, 0.52), (2.32, 0.545), (2.4, 0.53), (2.43, 0.48), (2.43, 0.36)]
    parts.append(slab("steel", blade, -0.028, 0.028, bevel=0.008))
    for side in (-1, 1):
        parts.append(slab("steel", [(-0.52, 0.45), (-0.52, 0.51), (-0.48, 0.53), (-0.3, 0.485), (-0.3, 0.45)], side * 0.03, side * 0.1, bevel=0.01))
    # The lug that catches the end of the ejector rod.
    parts.append(slab("steel", [(1.56, 0.12), (1.6, -0.05), (1.66, -0.075), (1.78, -0.075), (1.86, -0.03), (1.96, 0.1)], -0.065, 0.065, bevel=0.022))
    # Trigger guard.
    guard = curve([(0.34, -0.53), (0.2, -0.62), (0.1, -0.82), (-0.06, -1.0), (-0.3, -1.07), (-0.55, -1.03), (-0.74, -0.9), (-0.84, -0.72)], 3)
    parts.append(slab("steel", ribbon(guard, [0.09, 0.055, 0.05, 0.055, 0.08]), -0.075, 0.075, bevel=0.016))
    # The grip frame, and a wooden panel either side of it.
    parts.append(slab("steel", curve(BACKSTRAP, 3) + curve(FRONTSTRAP, 3) + [(-0.84, -0.2)], -0.07, 0.07, bevel=0.02, segments=2))
    panel = curve([(-0.98, -0.14), (-1.1, -0.15), (-1.185, -0.25), (-1.205, -0.43), (-1.275, -0.785), (-1.435, -1.125), (-1.615, -1.365), (-1.655, -1.46)], 3) \
        + curve([(-1.59, -1.53), (-1.15, -1.65), (-1.055, -1.62), (-0.985, -1.42), (-0.915, -1.08), (-0.84, -0.8), (-0.84, -0.5), (-0.88, -0.24)], 3)
    for side in (-1, 1):
        g = slab("grip", panel, side * 0.055, side * 0.25)
        # Swells towards the butt, thins towards the top.
        for v in g.data.vertices:
            if abs(v.co.x) > 0.2:
                low = min(1.0, max(0.0, (-0.15 - v.co.z) / 0.9))
                v.co.x = side * (0.19 + 0.07 * low * low * (3 - 2 * low))
        parts.append(rounded(g, 0.095, 5, 60))
        parts.append(screw(side * 0.24, -1.14, -0.92, 0.05, side))
    # Lanyard ring under the butt.
    parts.append(turned("steel", [(-0.06, 0.05), (0.06, 0.05)], 12, bevel=0.01))
    tilt = mathutils.Matrix.Translation((0, -1.4, -1.6)) @ mathutils.Matrix.Rotation(math.radians(66), 4, "X")
    parts[-1].data.transform(tilt)
    parts.append(torus((0, -1.43, -1.725), 0.1, 0.02))
    # Side plate screws on the right; the latch that lets the cylinder out on the left.
    for y, z in ((-0.62, -0.42), (-0.86, -0.12), (0.26, -0.485)):
        parts.append(screw(0.163, y, z, 0.034, 1))
    latch = slab("steel", [(-0.78, 0.04), (-0.8, 0.13), (-0.76, 0.18), (-0.58, 0.16), (-0.5, 0.11), (-0.52, 0.05)], -0.27, -0.15)
    minus(latch, *[block((-0.4, -0.76 + i * 0.045, 0.0), (-0.252, -0.744 + i * 0.045, 0.3)) for i in range(4)])
    parts.append(rounded(latch, 0.006, 1))
    return join("frame", parts)


def screw(x, y, z, r, side):
    s = turned("steel", [(0.0, r), (0.018, r), (0.026, r * 0.8)], 14)
    minus(s, block((-0.007, 0.012, -0.2), (0.007, 0.1, 0.2)))
    s.data.transform(mathutils.Matrix.Translation((x, y, z)) @ mathutils.Matrix.Rotation(math.radians(-90 * side), 4, "Z") @ mathutils.Matrix.Rotation(0.6 + y * 3, 4, "Y"))
    return s


def torus(at, major, minor, n=20, m=8):
    bm = bmesh.new()
    rows = [[bm.verts.new((at[0] + (major + minor * math.cos(2 * math.pi * j / m)) * math.cos(2 * math.pi * i / n), at[1] + minor * math.sin(2 * math.pi * j / m),
                           at[2] + (major + minor * math.cos(2 * math.pi * j / m)) * math.sin(2 * math.pi * i / n))) for j in range(m)] for i in range(n)]
    for i in range(n):
        for j in range(m):
            bm.faces.new((rows[i][j], rows[(i + 1) % n][j], rows[(i + 1) % n][(j + 1) % m], rows[i][(j + 1) % m]))
    return solid("torus", "steel", bm)


def crane():
    outline = arc(0, 0, 0.125, 0, 180, 10) + [(-0.165, -0.08), (-0.165, -0.38)] + arc(CRANE[0], CRANE[2], 0.08, 180, 360, 8) + [(0.0, -0.14), (0.1, -0.1)]
    arm = slab("steel", outline, 0.395, 0.56, axis="y", bevel=0.016)
    return join("crane", [arm, turned("steel", [(0.34, 0.09), (0.41, 0.09)], 16)], CRANE)


def around(angle, r):
    return r * math.sin(angle), r * math.cos(angle)


def cylinder():
    c = turned("cylinder", [(-CYL_Y, CYL_R - 0.012), (-CYL_Y + 0.012, CYL_R), (CYL_Y - 0.05, CYL_R), (CYL_Y, CYL_R - 0.035)], 48)
    cuts = []
    for i in range(6):
        a = math.pi / 3 * i
        x, z = around(a, CHAMBER_R)
        cuts.append(turned("bore", [(-1, CHAMBER), (1, CHAMBER)], 16, x, z))
        cuts.append(turned("cylinder", [(-CYL_Y - 0.1, 0.1), (-CYL_Y + 0.018, 0.1)], 16, x, z))  # room for the rim
        fx, fz = around(a + math.pi / 6, CYL_R + 0.045)
        cuts.append(turned("cylinder", [(-0.1, 0.0), (-0.085, 0.05), (-0.04, 0.09), (0.03, 0.112), (1, 0.112)], 14, fx, fz))  # flute
        notch = block((-0.03, -0.27, CYL_R - 0.022), (0.03, -0.19, CYL_R + 0.1))
        notch.data.transform(mathutils.Matrix.Rotation(a + 0.12, 4, "Y"))
        cuts.append(notch)
    cuts.append(turned("cylinder", [(-1, 0.13), (-CYL_Y + 0.03, 0.13)], 18))  # where the star sits
    minus(c, *cuts)
    rounded(c, 0.007, 1, 40)
    return join("cylinder", [c])


def star():
    outline = []
    for i in range(6):
        a = math.pi / 3 * i
        for da, r in ((-0.36, 0.118), (0.0, 0.15), (0.36, 0.118)):
            outline.append(around(a + math.pi / 6 + da, r))
    body = slab("steel", outline, -CYL_Y - 0.012, -CYL_Y + 0.03, axis="y", bevel=0.004, segments=1)
    teeth = []
    for i in range(6):
        t = slab("steel", [around(0.1, 0.03), around(0.0, 0.085), around(0.6, 0.075)], -CYL_Y - 0.032, -CYL_Y, axis="y")
        t.data.transform(mathutils.Matrix.Rotation(math.pi / 3 * i, 4, "Y"))
        teeth.append(t)
    rod = turned("steel", [(-0.3, 0.042), (1.34, 0.042)], 12)
    tip = turned("steel", [(1.34, 0.055), (1.35, 0.066), (1.52, 0.066), (1.55, 0.045)], 16)
    return join("star", [body, rod, tip] + teeth)


def hammer():
    outline = [(-0.7, -0.14), (-0.62, 0.0), (-0.555, 0.12), (-0.545, 0.2), (-0.49, 0.215), (-0.49, 0.26), (-0.545, 0.28), (-0.56, 0.36), (-0.64, 0.39)] \
        + curve([(-0.72, 0.38), (-0.86, 0.42), (-1.0, 0.5), (-1.1, 0.53)], 3) + [(-1.13, 0.49)] \
        + curve([(-1.08, 0.44), (-0.98, 0.34), (-0.93, 0.2), (-0.93, 0.05), (-0.96, -0.08)], 3) + [(-0.88, -0.16)]
    h = slab("steel", outline, -0.05, 0.05, bevel=0.012)
    spur = slab("steel", [(-0.93, 0.44), (-1.0, 0.485), (-1.11, 0.52), (-1.135, 0.49), (-1.06, 0.42)], -0.085, 0.085)
    minus(spur, *[block((-1, -1.115 + i * 0.03, 0.47 - i * 0.003), (1, -1.105 + i * 0.03, 0.7)) for i in range(5)])
    return join("hammer", [h, rounded(spur, 0.012, 1)], HAMMER)


def trigger():
    path = curve([(-0.36, -0.44), (-0.355, -0.6), (-0.31, -0.73), (-0.215, -0.83), (-0.17, -0.85)], 4)
    return join("trigger", [slab("steel", ribbon(path, [0.13, 0.09, 0.06, 0.04]), -0.048, 0.048, bevel=0.014)], TRIGGER)


def cartridge(name, fired):
    case = [(0.0, 0.096), (0.018, 0.096), (0.019, 0.082), (0.03, 0.082), (0.034, 0.085), (0.5, 0.083)]
    parts = [turned("brass", case + ([(0.5, 0.074), (0.2, 0.074)] if fired else []), 16)]
    if fired:
        parts.append(turned("soot", [(0.03, 0.073), (0.22, 0.073)], 12))
        parts.append(turned("soot", [(-0.002, 0.012), (0.004, 0.02)], 8))  # where the pin struck
    else:
        parts.append(turned("lead", [(0.45, 0.08), (0.56, 0.08), (0.62, 0.066), (0.66, 0.042), (0.675, 0.0)], 16))
    parts.append(turned("primer", [(-0.0015, 0.036), (0.002, 0.036)], 12))
    return join(name, parts)


# --- What it looks like -------------------------------------------------------------------------------------

class Nodes:
    """Just enough to write a shader as code. Everything's in the gun's own space (closed)."""

    def __init__(self, mat):
        mat.use_nodes = True
        self.t = mat.node_tree
        self.t.nodes.clear()

    def add(self, kind, settings=None, **inputs):
        n = self.t.nodes.new("ShaderNode" + kind)
        for k, v in (settings or {}).items():
            setattr(n, k, v)
        for k, v in inputs.items():
            key = {"i0": 0, "i1": 1, "i2": 2}.get(k, k.replace("_", " "))
            if isinstance(v, bpy.types.NodeSocket):
                self.t.links.new(v, n.inputs[key])
            else:
                n.inputs[key].default_value = v
        return n

    def math(self, op, a, b=0.0, c=0.0):
        n = self.add("Math", {"operation": op})
        for i, v in enumerate((a, b, c)):
            if isinstance(v, bpy.types.NodeSocket):
                self.t.links.new(v, n.inputs[i])
            else:
                n.inputs[i].default_value = v
        return n.outputs[0]

    def between(self, v, lo, hi):
        """0 at lo, 1 at hi (either way round)."""
        n = self.add("MapRange", {"interpolation_type": "SMOOTHSTEP"}, Value=v, From_Min=min(lo, hi), From_Max=max(lo, hi), To_Min=0.0 if lo < hi else 1.0, To_Max=1.0 if lo < hi else 0.0)
        return n.outputs[0]

    def noise(self, scale, detail=3.0, stretch=(1, 1, 1), seed=0.0):
        m = self.add("Mapping", Vector=self.pos, Scale=stretch, Location=(seed, seed * 1.7, seed * 0.3))
        return self.add("TexNoise", {"noise_dimensions": "3D"}, Vector=m.outputs[0], Scale=scale, Detail=detail).outputs[0]

    def mix(self, a, b, amount):
        n = self.add("Mix", {"data_type": "RGBA"})
        for sock, v in ((n.inputs[0], amount), (n.inputs[6], a), (n.inputs[7], b)):
            if isinstance(v, bpy.types.NodeSocket):
                self.t.links.new(v, sock)
            else:
                sock.default_value = (*v, 1.0) if isinstance(v, tuple) else v
        return n.outputs[2]

    @property
    def pos(self):
        if not hasattr(self, "_pos"):
            self._pos = self.add("NewGeometry").outputs["Position"]
        return self._pos

    def edges(self, radius):
        """1 on outside edges: where a rounded normal strays from the real one, and nothing's near."""
        bevel = self.add("Bevel", {"samples": 8}, Radius=radius).outputs[0]
        real = self.add("NewGeometry").outputs["Normal"]
        dot = self.add("VectorMath", {"operation": "DOT_PRODUCT"}, i0=bevel, i1=real).outputs["Value"]
        return self.math("MULTIPLY", self.between(dot, 0.985, 0.8), self.between(self.occlusion(0.12), 0.35, 0.7))

    def occlusion(self, distance):
        return self.add("AmbientOcclusion", {"only_local": True, "samples": 16}, Distance=distance).outputs["AO"]

    def decal(self, image, y, z, side):
        """How much of `image` is cut in here, laid flat over y and z ranges of one side (-1 left)."""
        p = self.add("SeparateXYZ", Vector=self.pos)
        u = self.math("DIVIDE", self.math("SUBTRACT", p.outputs[1], y[0]), y[1] - y[0])
        v = self.math("DIVIDE", self.math("SUBTRACT", p.outputs[2], z[0]), z[1] - z[0])
        uv = self.add("CombineXYZ", X=u, Y=v)
        tex = self.add("TexImage", {"image": bpy.data.images.load(image), "extension": "CLIP"}, Vector=uv.outputs[0])
        return self.math("MULTIPLY", tex.outputs[0], self.math("GREATER_THAN", self.math("MULTIPLY", p.outputs[0], float(side)), 0.03))

    def finish(self, color):
        e = self.add("Emission", Color=color)
        out = self.add("OutputMaterial")
        self.t.links.new(e.outputs[0], out.inputs[0])


def grey(v, warm=0.0):
    return (v * (1 + warm), v, v * (1 - warm))


def steel(name, tex_dir):
    """Blued once. The blue has gone brown in patches, white on the edges, and black in the corners."""
    n = Nodes(MATS[name])
    base = n.mix((0.05, 0.056, 0.068), (0.078, 0.085, 0.098), n.between(n.noise(7, 5), 0.3, 0.7))
    base = n.mix(base, (0.15, 0.155, 0.165), n.math("MULTIPLY", n.between(n.noise(2.2, 8, seed=9), 0.52, 0.68), 0.7))  # handled thin
    base = n.mix(base, (0.15, 0.066, 0.03), n.math("MULTIPLY", n.between(n.noise(3.6, 9, seed=4), 0.585, 0.66), 0.85))  # rust
    base = n.mix(base, (0.07, 0.03, 0.014), n.math("MULTIPLY", n.between(n.noise(34, 3, seed=2), 0.66, 0.74), 0.8))  # pits
    for seed, stretch in ((3, (30, 1.2, 9)), (7, (9, 2.0, 38)), (12, (24, 7, 2.0))):  # scratches
        s = n.math("MULTIPLY", n.between(n.noise(3.4, 1, stretch, seed), 0.69, 0.75), n.between(n.noise(2.4, 2, seed=seed + 1), 0.45, 0.6))
        base = n.mix(base, (0.34, 0.34, 0.33), n.math("MULTIPLY", s, 0.6))
    p = n.add("SeparateXYZ", Vector=n.pos)
    if name == "cylinder":
        # The line the stop drags around it, and the front burnt by the gap.
        y = p.outputs[1]
        line = n.math("MULTIPLY", n.between(n.math("ABSOLUTE", n.math("ADD", y, 0.228)), 0.026, 0.01), n.between(n.noise(7, 3, seed=5), 0.3, 0.5))
        base = n.mix(base, (0.38, 0.37, 0.36), line)
        base = n.mix(base, (0.035, 0.031, 0.028), n.math("MULTIPLY", n.between(y, 0.25, 0.37), n.between(n.noise(6, 4, seed=3), 0.25, 0.6)))
    if name == "barrel":
        y = p.outputs[1]
        base = n.mix(base, (0.24, 0.24, 0.24), n.math("MULTIPLY", n.between(y, 1.9, 2.5), n.between(n.noise(5, 8, seed=5), 0.38, 0.6)))  # holster wear
        for side, along in ((1, (0.84, 2.24)), (-1, (2.24, 0.84))):  # reads right from both sides
            cut = n.decal(os.path.join(tex_dir, "revolver_stamp.png"), along, (0.168, 0.302), side)
            base = n.mix(base, (0.42, 0.41, 0.38), n.math("MULTIPLY", cut, 0.85))
    worn = n.math("MULTIPLY", n.edges(0.03), n.between(n.noise(9, 4, seed=1), 0.28, 0.55))
    base = n.mix(base, (0.5, 0.49, 0.46), worn)
    base = n.mix((0.016, 0.013, 0.011), base, n.between(n.occlusion(0.08), 0.15, 0.7))
    n.finish(base)


def wood(tex_dir):
    n = Nodes(MATS["grip"])
    grain = n.noise(3.0, 5, (16, 9, 1.5))
    base = n.mix((0.2, 0.052, 0.018), (0.4, 0.12, 0.04), n.between(grain, 0.32, 0.68))
    base = n.mix(base, (0.09, 0.024, 0.009), n.between(n.noise(6, 2, (22, 14, 1.2), 3), 0.64, 0.74))
    base = n.mix(base, (0.42, 0.16, 0.06), n.math("MULTIPLY", n.between(n.noise(2.3, 3, seed=6), 0.52, 0.7), 0.55))  # varnish gone
    s = n.math("MULTIPLY", n.between(n.noise(3.4, 1, (6, 24, 2.0), 8), 0.69, 0.75), n.between(n.noise(2.4, 2, seed=2), 0.45, 0.6))
    base = n.mix(base, (0.5, 0.26, 0.12), n.math("MULTIPLY", s, 0.8))
    base = n.mix(base, (0.55, 0.28, 0.13), n.math("MULTIPLY", n.edges(0.05), n.between(n.noise(8, 4, seed=1), 0.35, 0.6)))
    base = n.mix(base, (0.9, 0.68, 0.42), n.decal(os.path.join(tex_dir, "revolver_tally.png"), (-1.36, -0.92), (-1.3, -0.4), -1))
    base = n.mix((0.02, 0.009, 0.005), base, n.between(n.occlusion(0.08), 0.15, 0.65))
    n.finish(base)


def plain(name, dark, light, scale=8.0, wear=None):
    n = Nodes(MATS[name])
    base = n.mix(dark, light, n.between(n.noise(scale, 4), 0.3, 0.7))
    if wear:
        base = n.mix(base, wear, n.edges(0.012))
    n.finish(n.mix((0.004, 0.003, 0.003), base, n.between(n.occlusion(0.08), 0.2, 0.8)))


def looks(tex_dir):
    for name in ("steel", "barrel", "cylinder"):
        steel(name, tex_dir)
    wood(tex_dir)
    plain("dark", (0.003, 0.003, 0.003), (0.006, 0.005, 0.005))
    plain("bore", (0.012, 0.012, 0.012), (0.03, 0.028, 0.026))
    plain("brass", (0.34, 0.18, 0.04), (0.62, 0.38, 0.1), 6, (0.85, 0.62, 0.28))
    plain("primer", (0.36, 0.27, 0.18), (0.55, 0.44, 0.32))
    plain("lead", (0.13, 0.125, 0.12), (0.28, 0.27, 0.26), 9)
    plain("soot", (0.006, 0.005, 0.004), (0.02, 0.016, 0.012))


# --- Baking -------------------------------------------------------------------------------------------------

def select(objs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]


def bake(objs, path):
    """All of it on one sheet, then two plain materials that use the sheet: metal and grip."""
    select(objs)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.003, scale_to_bounds=False)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(margin=0.003, rotate=True)
    bpy.ops.object.mode_set(mode="OBJECT")
    sheet = bpy.data.images.new("revolver", ATLAS, ATLAS)
    for m in MATS.values():
        node = m.node_tree.nodes.new("ShaderNodeTexImage")
        node.image = sheet
        m.node_tree.nodes.active = node
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 24
    scene.cycles.use_denoising = False
    scene.cycles.seed = 6
    scene.render.bake.margin = 6
    bpy.ops.object.bake(type="EMIT", use_clear=True)
    sheet.filepath_raw, sheet.file_format = path, "PNG"
    sheet.save()
    metal = kit.material("metal", (1, 1, 1), roughness=0.42, metallic=0.35, image=path)
    grip = kit.material("grip_wood", (1, 1, 1), roughness=0.6, image=path)
    for o in objs:
        was = [m.name for m in o.data.materials]
        index = [1 if was[p.material_index] == "grip" else 0 for p in o.data.polygons]
        o.data.materials.clear()
        for m in (metal, grip) if 1 in index else (metal,):
            o.data.materials.append(m)
        o.data.polygons.foreach_set("material_index", index)


# --- Looking at it ----------------------------------------------------------------------------------------------

def render(path, parts):
    scene = bpy.context.scene
    engines = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
    scene.render.engine = next((e for e in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT") if e in engines), engines[0])
    scene.render.resolution_x, scene.render.resolution_y = 960, 640
    world = bpy.data.worlds.new("world")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.09, 0.085, 0.08, 1)
    scene.world = world
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.lens = 60
    scene.collection.objects.link(cam)
    scene.camera = cam
    for loc, energy in (((4, -2, 5), 700), ((-5, 1, 4), 600), ((-2, 6, 3), 300), ((-1, -6, 1), 250)):
        light = bpy.data.objects.new("light", bpy.data.lights.new("light", "POINT"))
        light.data.energy = energy
        light.location = loc
        scene.collection.objects.link(light)
    base, ext = os.path.splitext(path)
    swing = mathutils.Matrix.Translation(CRANE) @ mathutils.Matrix.Rotation(math.radians(-95), 4, "Y") @ mathutils.Matrix.Translation([-c for c in CRANE])
    rest = {n: o.matrix_world.copy() for n, o in parts.items()}
    chambers = []
    for i in range(6):
        c = parts["round" if i % 2 == 0 else "spent"].copy()
        scene.collection.objects.link(c)
        x, z = around(math.pi / 3 * i, CHAMBER_R)
        chambers.append((c, mathutils.Matrix.Translation((x, -CYL_Y - 0.018, z))))
    views = {
        "left": ((-9, 0.4, 0.8), (0, 0.45, -0.45), False), "right": ((9, 0.4, 0.8), (0, 0.45, -0.45), False),
        "over": ((-3.6, -5.4, 3.2), (0, 0.1, -0.35), False), "front": ((-3.2, 6.4, 1.8), (0, 0.5, -0.4), False),
        "open": ((-3.8, -4.4, 2.8), (-0.2, 0.1, -0.35), True),
    }
    for name, (eye, at, is_open) in views.items():
        cam.location = eye
        cam.rotation_euler = (mathutils.Vector(at) - mathutils.Vector(eye)).to_track_quat("-Z", "Y").to_euler()
        for n, o in parts.items():
            o.hide_render = n in ("round", "spent")
            o.matrix_world = swing @ rest[n] if is_open and n in ("crane", "cylinder", "star") else rest[n]
        for c, at_ in chambers:
            c.matrix_world = swing @ at_ if is_open else at_
        scene.render.filepath = f"{base}_{name}{ext}"
        bpy.ops.render.render(write_still=True)
    for n, o in parts.items():
        o.matrix_world = rest[n]
    for c, _ in chambers:
        bpy.data.objects.remove(c)


def main():
    tex_dir, out_glb, out_png, out_blend = kit.args()
    kit.reset()
    tex_dir = os.path.abspath(tex_dir)
    for name in ("steel", "barrel", "cylinder", "grip", "dark", "bore", "brass", "primer", "lead", "soot"):
        MATS[name] = bpy.data.materials.new(name)
    looks(tex_dir)
    parts = {"frame": frame(), "crane": crane(), "cylinder": cylinder(), "star": star(), "hammer": hammer(), "trigger": trigger(),
             "round": cartridge("round", False), "spent": cartridge("spent", True)}
    bpy.context.view_layer.update()
    objs = list(parts.values())
    bake(objs, os.path.join(tex_dir, "revolver.png"))
    kit.export(out_glb, objs)
    print("triangles", {n: sum(len(p.vertices) - 2 for p in o.data.polygons) for n, o in parts.items()})
    if out_png:
        render(out_png, parts)
    if out_blend:
        kit.save_blend(out_blend)


main()
