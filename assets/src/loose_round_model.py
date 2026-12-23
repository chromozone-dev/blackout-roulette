"""Builds the Loose Round's box in Blender and exports it for the mod.

usage (tools/build-assets.ps1 runs this):
  blender -b --factory-startup --python assets/src/loose_round_model.py -- <textures-dir> <out.glb> [<preview.png> <out.blend>]

One object, "box", its bottom at the origin: a cardboard box for six cartridges, its lid ripped off and one
corner stamped flat, with the tray that held them. All six holes are empty: the round that's left is the
revolver's own, and the mod stands it in the middle one in front (loose_round.gd: STANDS).
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blender_kit as kit  # noqa: E402

# The sizes the textures were drawn for: loose_round_textures.py has the same.
W, D, H = 1.06, 0.8, 0.84
SIZE, ROW = 512, 256
PX = SIZE / (W + D)

THICK = 0.028
PRINT, CARD = 0, 1
TORN = 0.25              # the part of the card texture, from the bottom, that's torn edge

TRAY = 0.36              # how high the tray's top is
PITCH = 0.335            # from hole to hole
HOLE = 0.158             # a hole's radius
DEPTH = 0.26
SIDES = 12

# Each side as it's read from outside, left to right: how high the edge is left, evenly spaced.
FRONT = [0.80, 0.84, 0.78, 0.80, 0.70, 0.73, 0.66, 0.69, 0.60, 0.58, 0.44]
RIGHT = [0.44, 0.40, 0.52, 0.49, 0.61, 0.66, 0.79, 0.84]
BACK = [0.84, 0.80, 0.74, 0.77, 0.71, 0.84, 0.84, 0.84, 0.84, 0.84, 0.84]
LEFT = [0.84, 0.82, 0.84, 0.76, 0.79, 0.74, 0.77, 0.80]
ROWS = 4

# What's happened to it: (where, how far around, how deep, which way).
KNOCKS = [
    ((0.56, -0.37, 0.50), 0.40, 0.25, (-0.75, 0.6, -0.55)),   # the corner somebody leant on
    ((-0.53, 0.05, 0.50), 0.36, 0.07, (1, 0, 0)),             # squeezed on the left
    ((-0.25, -0.40, 0.88), 0.34, 0.05, (0, -1, 0)),           # the front bellies out
    ((-0.53, 0.40, 0.02), 0.26, 0.09, (0.8, -0.8, 0.7)),      # landed on this one
    ((0.30, 0.40, 0.45), 0.36, 0.06, (0, -1, 0)),
]


def bent(p):
    x, y, z = p
    for where, reach, deep, way in KNOCKS:
        r = math.dist(p, where) / reach
        if r < 1.0:
            size = math.sqrt(sum(c * c for c in way))
            x, y, z = (a + c / size * deep * (1.0 - r * r) for a, c in zip((x, y, z), way))
    return (x + 0.035 * z, y + 0.02 * z * math.sin(3 * x), max(z, 0.0)) # and it leans a little


class Box:
    def __init__(self, tex_dir):
        self.obj, self.bm, self.uv = kit.new_object("box", [
            kit.material("print", (1, 1, 1), roughness=0.95, image=os.path.join(tex_dir, "loose_round_box.png")),
            kit.material("card", (1, 1, 1), roughness=1.0, image=os.path.join(tex_dir, "loose_round_card.png")),
        ])

    def face(self, corners, mat):
        """[(where, uv)], anticlockwise from the side that shows. Every face has points of its own: flat, like the game's."""
        f = self.bm.faces.new([self.bm.verts.new(p) for p, _ in corners])
        f.material_index = mat
        f.smooth = False
        for loop, (_, c) in zip(f.loops, corners):
            loop[self.uv].uv = c

    def quad(self, a, b, c, d, mat):
        self.face([a, b, c], mat)
        self.face([a, c, d], mat)


def sides():
    """Every side: (its left corner, its direction, its length, the way it faces, edge, where it is in the texture)."""
    return [
        ((-W / 2, -D / 2), (1, 0), W, (0, -1), FRONT, (0, 0)),
        ((W / 2, -D / 2), (0, 1), D, (1, 0), RIGHT, (W * PX, 0)),
        ((W / 2, D / 2), (-1, 0), W, (0, 1), BACK, (0, ROW)),
        ((-W / 2, D / 2), (0, -1), D, (-1, 0), LEFT, (W * PX, ROW)),
    ]


def on_label(along):
    return along < W * 0.8


def printed_uv(corner, along, z):
    return ((corner[0] + along * PX) / SIZE, 1.0 - (corner[1] + (H - z) * PX) / SIZE)


def torn_uv(along, t):
    """t: 0 at the print, 1 at the very edge."""
    return (along * 0.9, TORN * (0.1 + 0.8 * t))


def card_uv(x, y):
    return ((x * 0.55 + 0.5) % 1.0, TORN + 0.02 + (y * 0.4 + 0.3) % (0.96 - TORN))


def walls(box, rng):
    for (x, y), way, length, out, edge, corner in sides():
        n = len(edge) - 1
        outer, inner = [], []
        for i, top in enumerate(edge):
            along = length * i / n
            peel = rng.uniform(0.02, 0.085) if top < H else 0.012 # how far down the print has gone with it
            zs = [(top - peel) * k / ROWS for k in range(ROWS + 1)] + [top]
            px, py = x + way[0] * along, y + way[1] * along
            # Inside, the corners come in from both walls.
            into = min(max(along, THICK), length - THICK)
            qx, qy = x + way[0] * into - out[0] * THICK, y + way[1] * into - out[1] * THICK
            # Handled for years: no wall is flat any more. The corners are shared, so they stay put, and there's
            # less of it where the label is, or the folds break up its letters.
            give = 0.010 if edge in (FRONT, BACK) and on_label(along) else 0.024
            soft = [0.0 if i in (0, n) else rng.uniform(-give, give) * min(1.0, z / 0.3) for z in zs]
            outer.append([(bent((px + out[0] * s, py + out[1] * s, z)), z, along) for z, s in zip(zs, soft)])
            inner.append([(bent((qx + out[0] * s, qy + out[1] * s, z)), z, along) for z, s in zip(zs, soft)])
        for i in range(n):
            a, b, c, d = outer[i], outer[i + 1], inner[i], inner[i + 1]
            for k in range(ROWS + 1):
                if k < ROWS:
                    paint, mat = (lambda v: (v[0], printed_uv(corner, v[2], v[1]))), PRINT
                    box.quad(paint(a[k]), paint(b[k]), paint(b[k + 1]), paint(a[k + 1]), mat)
                else: # the print's gone here
                    box.quad(*((v[0], torn_uv(v[2], t)) for v, t in ((a[k], 0), (b[k], 0), (b[k + 1], 1), (a[k + 1], 1))), CARD)
                if c[k + 1][1] > TRAY - 0.12: # nobody sees the inside under the tray
                    box.quad(*((v[0], card_uv(v[2], v[1])) for v in (d[k], c[k], c[k + 1], d[k + 1])), CARD)
            under = [(bent(p), card_uv(p[0], p[1])) for p in ((0, 0, 0), (x + way[0] * b[0][2], y + way[1] * b[0][2], 0), (x + way[0] * a[0][2], y + way[1] * a[0][2], 0))]
            box.face(under, CARD) # everybody else sees it from below when it's tipped
            box.quad(*((v[0], torn_uv(v[2], t)) for v, t in ((a[-1], 0.6), (b[-1], 0.6), (d[-1], 1), (c[-1], 1))), CARD)


def tray(box):
    """The card the rounds stood in: six deep holes. Its edges follow the box's walls."""
    bottom = TRAY - DEPTH
    for col in (-1, 0, 1):
        for row in (-1, 1):
            cx, cy = col * PITCH, row * PITCH / 2
            x0 = -W / 2 + THICK / 2 if col < 0 else cx - PITCH / 2
            x1 = W / 2 - THICK / 2 if col > 0 else cx + PITCH / 2
            y0, y1 = (-D / 2 + THICK / 2, 0.0) if row < 0 else (0.0, D / 2 - THICK / 2)
            ring, square = [], []
            for k in range(SIDES):
                a = 2 * math.pi * (k + 0.5) / SIDES
                c, s = math.cos(a), math.sin(a)
                ring.append((cx + HOLE * c, cy + HOLE * s))
                r = min(((x1 if c > 0 else x0) - cx) / c, ((y1 if s > 0 else y0) - cy) / s)
                square.append((cx + r * c, cy + r * s))
            # The corners themselves, which no spoke hits.
            top = lambda p: (bent((p[0], p[1], TRAY + 0.012 * math.sin(7 * p[0] + 5 * p[1]))), card_uv(p[0] + 0.2, p[1] * 1.7 + 0.8))  # noqa: E731
            wall = lambda p, z, t: (bent((p[0], p[1], z)), (0.3 + p[0] * 0.2, TORN + 0.05 + 0.1 * t))  # noqa: E731
            for k in range(SIDES):
                j = (k + 1) % SIDES
                box.quad(top(ring[k]), top(square[k]), top(square[j]), top(ring[j]), CARD)
                on_x = lambda p: abs(p[0] - x0) < 1e-6 or abs(p[0] - x1) < 1e-6  # noqa: E731
                if on_x(square[k]) != on_x(square[j]):
                    side_, other = (square[k], square[j]) if on_x(square[k]) else (square[j], square[k])
                    corner = (side_[0], other[1])
                    box.face([top(square[k]), top(corner), top(square[j])], CARD)
                box.quad(wall(ring[j], TRAY, 1), wall(ring[k], TRAY, 1), wall(ring[k], bottom, 0), wall(ring[j], bottom, 0), CARD)
                box.face([wall((cx, cy), bottom, 0), wall(ring[k], bottom, 0), wall(ring[j], bottom, 0)], CARD)


def flap(box, start, way, out, widths, length, curl, rng, corner):
    """What's left of the lid, folded back over the outside. `widths`: how much of its width is left at
    each step, from the fold: (from, to). `curl`: the angle it starts at, up from straight out, and ends at."""
    rows = []
    steps = len(widths) - 1
    r, z = 0.0, H
    across = 5
    for i, (lo, hi) in enumerate(widths):
        t = i / steps
        a = curl[0] + (curl[1] - curl[0]) * t
        if i:
            r += math.cos(a) * length / steps
            z += math.sin(a) * length / steps
        row = []
        for k in range(across + 1):
            s = lo + (hi - lo) * k / across
            rough = rng.uniform(-0.035, 0.035) if i == steps else 0.0
            sag = 0.03 * math.sin(5 * s + 3 * t) * t
            base = (start[0] + way[0] * s + out[0] * (r + rough), start[1] + way[1] * s + out[1] * (r + rough), z + sag)
            under = (base[0] + out[0] * math.sin(a) * 0.022, base[1] + out[1] * math.sin(a) * 0.022, base[2] - math.cos(a) * 0.022)
            row.append((bent_from_fold(base, r), bent_from_fold(under, r), s, i * length / steps))
        rows.append(row)
    for i in range(steps):
        for k in range(across):
            a, b, c, d = rows[i][k], rows[i][k + 1], rows[i + 1][k + 1], rows[i + 1][k]
            box.quad(*((v[0], card_uv(v[2] + 0.35, v[3] + 0.5)) for v in (b, a, d, c)), CARD)
            box.quad(*((v[1], printed_uv(corner, v[2], 0.80 - v[3] * 0.15)) for v in (a, b, c, d)), PRINT)
        for k, flip in ((0, False), (across, True)): # its two sides
            a, b = rows[i][k], rows[i + 1][k]
            q = [(a[0], torn_uv(a[3], 1)), (a[1], torn_uv(a[3], 0)), (b[1], torn_uv(b[3], 0)), (b[0], torn_uv(b[3], 1))]
            box.quad(*(reversed(q) if flip else q), CARD)
    for k in range(across): # and where it ripped
        a, b = rows[-1][k], rows[-1][k + 1]
        box.quad((a[1], torn_uv(a[2], 0)), (b[1], torn_uv(b[2], 0)), (b[0], torn_uv(b[2], 1)), (a[0], torn_uv(a[2], 1)), CARD)


def bent_from_fold(p, r):
    """Like the wall at the fold, less so further out."""
    q = bent((p[0], p[1], min(p[2], H)))
    k = max(0.0, 1.0 - r * 2.0)
    lean = 0.035 * p[2]
    return tuple(a + (b - a) * k for a, b in zip((p[0] + lean, p[1], p[2]), (q[0], q[1], q[2] + p[2] - min(p[2], H))))


def build(tex_dir):
    kit.reset()
    rng = random.Random(4)
    box = Box(tex_dir)
    walls(box, rng)
    tray(box)
    (x, y), way, _, out, _, _ = sides()[2]
    flap(box, (x, y), way, out, [(0.53, 1.06), (0.52, 1.05), (0.60, 1.05), (0.71, 1.0)], 0.33, (math.radians(66), math.radians(4)), rng, (0, ROW))
    (x, y), way, _, out, _, _ = sides()[3]
    flap(box, (x, y), way, out, [(0.02, 0.22), (0.04, 0.24), (0.08, 0.20)], 0.19, (math.radians(86), math.radians(56)), rng, (W * PX, ROW))
    # Not kit.finish: the faces are wound by hand, as they aren't joined up.
    box.bm.normal_update()
    box.bm.to_mesh(box.obj.data)
    box.bm.free()
    print("triangles:", len(box.obj.data.polygons))
    return box.obj


def main():
    tex_dir, out_glb, out_png, out_blend = kit.args()
    obj = build(tex_dir)
    kit.export(out_glb, [obj])
    if out_png:
        kit.preview(out_png, 0.3, 0.8)
    if out_blend:
        kit.save_blend(out_blend)


main()
