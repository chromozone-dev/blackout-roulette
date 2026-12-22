"""The Liquid Courage flask's shape: shared by its texture script (Pillow) and its model script
(Blender), so painted wear lands on the modelled dents. Plain maths, no imports from either.

Units are the model's: Z up, the front is -Y. The body's texture goes once around the flask
(u = 0.5 is the middle of the front, by distance) and once up it (v = height).
"""
import math

# (half width, half depth, z), bottom to top. Flat and boxy (superellipse n=4) like a real flask.
BODY = [
    (0.5, 0.17, -0.86),
    (0.56, 0.21, -0.8),
    (0.58, 0.22, -0.7),
    (0.58, 0.22, 0.3),
    (0.55, 0.2, 0.4),
    (0.42, 0.16, 0.48),
    (0.22, 0.13, 0.54),
    (0.13, 0.13, 0.57),
    (0.13, 0.13, 0.64),  # the neck's rim: lines up with the beer can's in first person
]
Z0, Z1 = BODY[0][2], BODY[-1][2]
HALF_W, HALF_D = 0.58, 0.22

# (centre, radius, depth, direction it was knocked in)
DENTS = [
    ((0.40, -0.22, -0.66), 0.27, 0.085, (-0.2, 1, 0.1)),    # front, low right
    ((-0.40, -0.21, 0.36), 0.25, 0.08, (0.3, 1, -0.4)),     # front, left shoulder
    ((0.58, 0.0, 0.10), 0.22, 0.075, (-1, 0, 0)),           # right edge: a bite in the outline
    ((-0.56, -0.05, -0.80), 0.24, 0.10, (0.8, 0.1, 0.7)),   # dropped on its bottom left corner
    ((-0.22, 0.22, 0.30), 0.28, 0.08, (0, -1, -0.1)),       # back, high
    ((0.34, 0.22, -0.64), 0.24, 0.07, (0, -1, 0.1)),        # back, low
]

# The sticker: centre and size on the flat front, tilted because somebody slapped it on.
STICKER = {"x": -0.01, "z": -0.17, "w": 0.98, "h": 0.68, "tilt": 3.5}
PEEL = 0.17  # how much of its top right corner has come away (the flap is modelled)


def outline(a, b, count, n=4.0):
    """`count` + 1 points around a rounded rectangle, evenly spaced, from the middle of the back
    round the front and back again."""
    fine = []
    steps = 720
    for k in range(steps + 1):
        t = -1.5 * math.pi + 2 * math.pi * k / steps
        c, s = math.cos(t), math.sin(t)
        fine.append((a * math.copysign(abs(c) ** (2 / n), c), b * math.copysign(abs(s) ** (2 / n), s)))
    run = [0.0]
    for p, q in zip(fine, fine[1:]):
        run.append(run[-1] + math.dist(p, q))
    points, i = [], 0
    for k in range(count + 1):
        want = run[-1] * k / count
        while i < steps - 1 and run[i + 1] < want:
            i += 1
        f = (want - run[i]) / ((run[i + 1] - run[i]) or 1.0)
        points.append(tuple(p + (q - p) * f for p, q in zip(fine[i], fine[i + 1])))
    return points


def perimeter():
    pts = outline(HALF_W, HALF_D, 360)
    return sum(math.dist(p, q) for p, q in zip(pts, pts[1:]))


def dent_radius(point, dent):
    """How far out from the dent's middle: 1 is its edge, which wanders so it isn't a circle."""
    x, _, z = point
    wander = 1.0 + 0.14 * math.sin(9 * x + 13 * z + 40 * dent[1]) + 0.08 * math.sin(23 * x - 17 * z)
    return math.dist(point, dent[0]) / dent[1] * wander


def dent_amount(point, dent):
    """0 outside the dent to 1 at its middle, with a crease where it starts."""
    r = dent_radius(point, dent)
    return (1.0 - r * r) ** 1.2 if r < 1.0 else 0.0


def dented(point):
    x, y, z = point
    for dent in DENTS:
        amount = dent_amount(point, dent) * dent[2]
        if amount:
            length = math.sqrt(sum(c * c for c in dent[3]))
            x, y, z = (p + c / length * amount for p, c in zip((x, y, z), dent[3]))
    return (x, y, z)


def on_sticker(dx, dz):
    """A point on the front from sticker coordinates (from its centre, before the tilt)."""
    t = math.radians(STICKER["tilt"])
    return (STICKER["x"] + dx * math.cos(t) - dz * math.sin(t), STICKER["z"] + dx * math.sin(t) + dz * math.cos(t))


def front_y(x):
    return -HALF_D * (1.0 - min(abs(x) / HALF_W, 1.0) ** 4) ** 0.25
