"""Texture for the Bad Penny, and the shapes struck into it (bad_penny_model.py raises the same ones).

usage: python assets/src/bad_penny_textures.py <out-dir>
Writes bad_penny.png: both faces, the edge, and the face and edge of an ordinary coin. Deterministic
(fixed seed). The two sides have to be told apart from across a table, in a picture with hardly any
colour and eight levels of brightness: heads is a pale mass with black holes in it, tails is black with a
row of bones.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
try:
    from PIL import Image, ImageChops, ImageDraw, ImageFilter
    from texkit import font, speckle, stain
except ImportError:
    pass  # Blender has no Pillow, and only wants the shapes

ATLAS = 512
FACE = 256            # one side of the coin
BOXES = {             # where each part is in the atlas: x, y, w, h
    "heads": (0, 0, FACE, FACE),
    "tails": (FACE, 0, FACE, FACE),
    "edge": (0, 256, 512, 32),
    "small_edge": (0, 288, 512, 16),
    "small": (0, 320, 128, 128),
}
FIT = 0.985           # the coin's radius in its box, so its edge doesn't pick up the background


# --- The shapes, on a coin of radius 1, up is up -------------------------------------------------------------

RIM = 0.86            # inside this is the field

SKULL = [(0.0, 0.74), (0.22, 0.72), (0.42, 0.61), (0.55, 0.43), (0.61, 0.2), (0.57, 0.0), (0.61, -0.13), (0.5, -0.29), (0.35, -0.36),
    (0.34, -0.54), (0.28, -0.7), (0.12, -0.76), (-0.12, -0.75), (-0.29, -0.68), (-0.33, -0.52), (-0.35, -0.36), (-0.49, -0.3), (-0.6, -0.15),
    (-0.57, 0.0), (-0.6, 0.2), (-0.56, 0.41), (-0.43, 0.6), (-0.23, 0.71)]
EYES = [
    [(0.11, 0.04), (0.18, 0.17), (0.38, 0.25), (0.48, 0.12), (0.45, -0.08), (0.29, -0.15), (0.14, -0.09)],
    [(-0.11, 0.04), (-0.14, -0.09), (-0.29, -0.15), (-0.45, -0.07), (-0.47, 0.13), (-0.37, 0.26), (-0.18, 0.17)],
]
NOSE = [(0.0, -0.1), (0.1, -0.28), (0.0, -0.31), (-0.1, -0.28)]
MOUTH = [(0.27, -0.49), (0.26, -0.55), (0.0, -0.58), (-0.26, -0.55), (-0.27, -0.49), (0.0, -0.52)]
TEETH = (-0.2, -0.07, 0.07, 0.2)      # the gaps between them
HOLLOWS = [[(0.3, -0.2), (0.5, -0.16), (0.36, -0.34)], [(-0.3, -0.2), (-0.5, -0.16), (-0.36, -0.34)], [(-0.5, 0.3), (-0.5, 0.45), (-0.3, 0.62), (-0.42, 0.3)]]
CRACK = [(-0.2, 0.71), (-0.13, 0.55), (-0.22, 0.44), (-0.12, 0.33)]

# The tail, from the rump to the point, and how many bones there are before the point.
TAIL = [(0.53, -0.26), (0.4, -0.48), (0.04, -0.58), (-0.34, -0.48), (-0.44, -0.2), (-0.16, -0.02), (0.18, 0.08), (0.4, 0.28), (0.26, 0.54), (-0.06, 0.54), (-0.44, 0.32)]
BONES = 9


def _along(points, t):
    """A smooth curve through `points`, 0 to 1."""
    f = min(t, 0.9999) * (len(points) - 1)
    i, u = int(f), f - int(f)
    p = [points[max(0, min(len(points) - 1, i + k))] for k in (-1, 0, 1, 2)]
    return tuple(0.5 * (2 * p[1][k] + (p[2][k] - p[0][k]) * u + (2 * p[0][k] - 5 * p[1][k] + 4 * p[2][k] - p[3][k]) * u * u
        + (3 * p[1][k] - p[0][k] - 3 * p[2][k] + p[3][k]) * u ** 3) for k in (0, 1))


def _beside(t, out):
    """A place on the tail and `out` half widths to its left."""
    (ax, ay), (bx, by), (x, y) = _along(TAIL, max(0.0, t - 0.02)), _along(TAIL, min(1.0, t + 0.02)), _along(TAIL, t)
    long = math.dist((ax, ay), (bx, by))
    wide = (0.185 - 0.1 * t) * out / long
    return x - (by - ay) * wide, y + (bx - ax) * wide


def spine():
    """The tail, a devil's: the middle of each bone, from the rump to the point."""
    return [_along(TAIL, (i + 0.5) / (BONES + 1)) for i in range(BONES + 1)]


def bones():
    """Its outlines, one a bone: each flares a little into the next. The last is the point."""
    side = [(0.03, 0.72), (0.5, 0.78), (0.83, 1.12), (0.95, 0.95)]
    out = []
    for i in range(BONES):
        ends = [((i + a) / (BONES + 1), b) for a, b in side]
        out.append([_beside(t, b) for t, b in ends] + [_beside(t, -b) for t, b in reversed(ends)])
    (x, y), (tip_x, tip_y) = _along(TAIL, BONES / (BONES + 1)), TAIL[-1]
    ahead, left = (tip_x - x, tip_y - y), (y - tip_y, tip_x - x)
    out.append([(x + ahead[0] * a + left[0] * b, y + ahead[1] * a + left[1] * b)
        for a, b in ((0.05, 0.18), (0.32, 0.22), (0.04, 0.68), (1.3, 0.0), (0.04, -0.68), (0.32, -0.22), (0.05, -0.18))])
    return out


def nicks():
    """The coin's edge: [(angle, half width, how deep)]."""
    return [(0.64, 0.12, 0.07), (1.9, 0.09, 0.04), (2.62, 0.1, 0.055), (3.82, 0.2, 0.075), (5.4, 0.1, 0.05)]


# --- Painting --------------------------------------------------------------------------------------------

PALE, WORN, COPPER, DARK, BLACK = (198, 162, 122), (134, 97, 68), (88, 59, 41), (44, 30, 23), (13, 9, 8)


def _on(points, size):
    """Coin to pixels."""
    k = size / 2 * FIT
    return [(size / 2 + x * k, size / 2 - y * k) for x, y in points]


def _mask(shapes, size, grow=0.0):
    m = Image.new("L", (size, size), 0)
    d = ImageDraw.Draw(m)
    for s in shapes:
        d.polygon(_on(s, size), fill=255)
    return m.filter(ImageFilter.GaussianBlur(grow)).point(lambda v: 255 if v > 40 else 0) if grow else m


def _soft(mask, blur, much):
    return mask.filter(ImageFilter.GaussianBlur(blur)).point(lambda v: min(255, int(v * much)))


def _ring(size, r0, r1):
    m = Image.new("L", (size, size), 0)
    d = ImageDraw.Draw(m)
    for r, v in ((r1, 255), (r0, 0)):
        k = size / 2 * FIT * r
        d.ellipse((size / 2 - k, size / 2 - k, size / 2 + k, size / 2 + k), fill=v)
    return m


def _scratches(img, rng, count, length, color, alpha, width=1):
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    w, h = img.size
    for _ in range(count):
        x, y, a, run = rng.uniform(0, w), rng.uniform(0, h), rng.uniform(0, math.pi), rng.uniform(*length)
        ex, ey = x + math.cos(a) * run, y + math.sin(a) * run
        d.line((x + 1, y + 1, ex + 1, ey + 1), fill=(*BLACK, alpha), width=width)
        d.line((x, y, ex, ey), fill=(*color, alpha), width=width)
    img.alpha_composite(layer)


def _side(rng, field, rim, raised, holes, metal, edge, cord=()):
    """A face: `raised` shapes in `metal`, rubbed to `edge` at their edges, with `holes` cut into them and a
    `cord` that joins them up."""
    n = FACE * 2  # drawn at twice the size
    img = Image.new("RGBA", (n, n), (*field, 255))
    speckle(img, rng, 900, [(*tuple(int(c * k) for c in field), 255) for k in (0.6, 0.8, 1.25)], (1, 4))
    img.paste((*rim, 255), (0, 0), _ring(n, RIM + 0.02, 1.2))
    img.paste((*BLACK, 255), (0, 0), _soft(_ring(n, RIM - 0.07, RIM + 0.01), 5, 1.2))  # filth in the corner under the rim
    shape = _mask(raised, n)
    img.paste((*BLACK, 255), (0, 0), _soft(shape, 7, 1.5))  # and around what's raised
    if cord:
        ImageDraw.Draw(img).line(_on(cord, n), fill=(*WORN, 255), width=n // 24, joint="curve")
    top = Image.new("RGBA", (n, n), (*metal, 255))
    speckle(top, rng, 700, [(*tuple(min(255, int(c * k)) for c in metal), 255) for k in (0.78, 0.9, 1.08)], (1, 4))
    inside = _soft(shape, 9, 1.0).point(lambda v: 0 if v > 215 else 255)  # near its edge
    top.paste((*edge, 255), (0, 0), ImageChops.multiply(inside, shape).filter(ImageFilter.GaussianBlur(2)))
    img.paste(top, (0, 0), shape)
    if holes:
        cut = _mask(holes, n)
        img.paste((*DARK, 255), (0, 0), _soft(cut, 6, 1.1))
        img.paste((*BLACK, 255), (0, 0), cut)
    return img


def heads(rng):
    img = _side(rng, COPPER, WORN, [SKULL], EYES + [NOSE, MOUTH], (188, 154, 116), (220, 186, 146))
    _rubbed(img, rng, 9)
    n = img.width
    d = ImageDraw.Draw(img)
    for x in TEETH:
        d.line(_on([(x, -0.41), (x * 0.95, -0.68)], n), fill=(*BLACK, 255), width=9)
    d.line(_on(CRACK, n), fill=(*BLACK, 255), width=8, joint="curve")
    for hollow in HOLLOWS:  # filth where the skull is sunken
        img.paste((*DARK, 255), (0, 0), _soft(_mask([hollow], n), 12, 0.75))
    return _worn(img, rng, PALE, 70, 110)


def tails(rng):
    img = _side(rng, (20, 14, 12), (30, 21, 17), bones(), [], (158, 127, 95), (206, 173, 136), spine())
    return _worn(img, rng, WORN, 26, 80)


def _rubbed(img, rng, count):
    """Stretches of the rim worn down to bright metal."""
    n = img.width
    m = Image.new("L", (n, n), 0)
    d = ImageDraw.Draw(m)
    for _ in range(count):
        a, k = rng.uniform(0, 360), n / 2 * FIT * rng.uniform(0.93, 0.98)
        d.arc((n / 2 - k, n / 2 - k, n / 2 + k, n / 2 + k), a, a + rng.uniform(8, 40), fill=rng.randint(130, 255), width=rng.randint(6, 16))
    img.paste((*PALE, 255), (0, 0), m.filter(ImageFilter.GaussianBlur(3)))


def _worn(img, rng, bright, count, filth):
    speckle(img, rng, 260, [(*DARK, 255), (*BLACK, 255)], (1, 3))  # pits
    stain(img, rng, (30, 22, 16, filth), 16)
    stain(img, rng, (40, 62, 50, 70), 4)  # verdigris
    _scratches(img, rng, count, (14, 70), bright, 110, 2)
    _scratches(img, rng, 7, (70, 190), bright, 200, 3)
    return img.resize((FACE, FACE), Image.LANCZOS)


def edge(rng, w, h):
    """The coin's side: dark in the middle, rubbed along both corners, bright where it's nicked."""
    img = Image.new("RGBA", (w, h), (*COPPER, 255))
    speckle(img, rng, w, [(*DARK, 255), (84, 56, 40, 255), (128, 90, 62, 255)], (0, 2))
    d = ImageDraw.Draw(img)
    for y in (0, h - 1):
        for x in range(0, w, 3):
            d.line((x, y, x + 3, y), fill=(*(PALE if rng.random() < 0.3 else WORN), 255), width=rng.choice((2, 4, 6)) * h // 32 + 1)
    if h > 20:
        for angle, wide, _deep in nicks():
            x, half = angle / math.tau * w, wide * 0.6 / math.tau * w
            d.polygon([(x - half, 0), (x + half, 0), (x + half * 0.3, h * 0.45), (x + half * 0.8, h), (x - half * 0.7, h), (x - half * 0.2, h * 0.5)], fill=(*WORN, 255))
    _scratches(img, rng, 30, (4, 22), PALE, 130)
    return img


def small(rng, n):
    """An ordinary coin off the floor of the bar."""
    img = Image.new("RGBA", (n * 2, n * 2), (*COPPER, 255))
    speckle(img, rng, 500, [(82, 54, 38, 255), (124, 86, 58, 255), (*DARK, 255)], (1, 4))
    img.paste((*WORN, 255), (0, 0), _ring(n * 2, 0.84, 1.3))
    img.paste((*DARK, 255), (0, 0), _soft(_ring(n * 2, 0.78, 0.84), 2, 1.3))
    ImageDraw.Draw(img).text((n, n), "1", font=font("arialbd.ttf", int(n * 1.2)), fill=(*WORN, 255), anchor="mm")
    stain(img, rng, (26, 18, 14, 120), 5)
    _scratches(img, rng, 24, (8, 50), PALE, 120, 2)
    return img.resize((n, n), Image.LANCZOS)


def main(out):
    os.makedirs(out, exist_ok=True)
    rng = random.Random(13)
    atlas = Image.new("RGBA", (ATLAS, ATLAS), (*COPPER, 255))
    for name, art in (("heads", heads(rng)), ("tails", tails(rng)), ("edge", edge(rng, 512, 32)), ("small_edge", edge(rng, 512, 16)), ("small", small(rng, 128))):
        atlas.paste(art, BOXES[name][:2])
    atlas.convert("RGB").save(os.path.join(out, "bad_penny.png"))
    print("textures written to", out)


if __name__ == "__main__":
    main(sys.argv[1])
