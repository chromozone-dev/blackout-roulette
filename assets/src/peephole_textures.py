"""Texture for the Peephole: a piece broken out of an apartment door, with the brass viewer still in it and the
flat's number over it. The shapes the paint has to land on are here too (peephole_model.py reads them; Blender has
no Pillow, and needs none).

usage: python assets/src/peephole_textures.py <out-dir>
Writes peephole.png. Deterministic (fixed seed). The game drops most of the colour and leaves 8 levels per channel, so
it's dark paint, pale broken wood and bright brass.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
try:
    from PIL import Image, ImageChops, ImageDraw, ImageFilter
    from texkit import speckle, stain
except ImportError:
    pass  # inside Blender

ATLAS = 512
# Name -> (x, y, width, height) in the picture.
AREAS = {"out": (0, 0, 236, 400), "in": (238, 0, 236, 400), "wood": (0, 404, 300, 108), "brass": (304, 404, 170, 108), "digits": (478, 0, 34, 200), "glass": (478, 202, 34, 34),
         "dark": (478, 240, 34, 272)}

# The door, seen from outside: x to the right, z up. Its fibres run up, so it broke along them: ragged at the top and the
# bottom, nearly straight at the sides. (x, bottom, top) of the painted skin, the core and the skin on the inside.
W, H = 1.18, 1.92
COLUMNS = [-0.56, -0.47, -0.4, -0.31, -0.2, -0.12, 0.0, 0.09, 0.2, 0.29, 0.4, 0.47, 0.57]
SKIN = [(0.13, 1.42), (0.0, 1.6), (0.05, 1.47), (0.0, 1.72), (0.1, 1.56), (0.03, 1.64), (0.09, 1.45), (0.0, 1.49), (0.06, 1.42), (0.0, 1.47), (0.11, 1.12), (0.02, 1.21), (0.2, 0.86)]
CORE = [(0.05, 1.55), (0.0, 1.77), (0.0, 1.62), (0.02, 1.92), (0.0, 1.69), (0.0, 1.72), (0.03, 1.53), (0.0, 1.64), (0.0, 1.49), (0.03, 1.71), (0.0, 1.24), (0.0, 1.36), (0.1, 1.02)]
BACK = [(0.16, 1.27), (0.06, 1.5), (0.12, 1.36), (0.0, 1.61), (0.05, 1.46), (0.0, 1.5), (0.14, 1.37), (0.05, 1.42), (0.0, 1.28), (0.1, 1.4), (0.02, 1.02), (0.13, 1.14), (0.24, 0.8)]

EYE = (0.0, 0.62)     # the viewer's middle
FLANGE = 0.29         # its ring outside; the one inside is bigger
DIGITS = {"1": (-0.22, 1.19, 0.0), "3": (0.16, 1.15, -12.0)}  # middle and turn: the 3 has lost its top screw
DIGIT = 0.5           # how high


def row(z):
    return AREAS["out"][3] * (1.0 - z / H)


def column(x, inside=False):
    return AREAS["out"][2] * (0.5 + (-x if inside else x) / W)


# --- Painting ------------------------------------------------------------------------------------------------

def chip(d, rng, x, y, r, fill):
    n, turn = rng.randint(5, 8), rng.uniform(0, 6)
    d.polygon([(x + r * rng.uniform(0.35, 1.0) * math.cos(turn + 2 * math.pi * i / n), y + r * rng.uniform(0.6, 1.7) * math.sin(turn + 2 * math.pi * i / n)) for i in range(n)], fill=fill)


def grain(size, rng, light, dark, lines):
    """Wood, its fibres running up."""
    img = Image.new("RGBA", size, light)
    d = ImageDraw.Draw(img)
    for _ in range(lines):
        x, y, run = rng.uniform(0, size[0]), rng.uniform(-40, size[1]), rng.uniform(20, 160)
        t = rng.random()
        c = tuple(round(a + (b - a) * t) for a, b in zip(light, dark))
        d.line((x, y, x + rng.uniform(-2, 2), y + run), fill=c, width=rng.choice((1, 1, 2)))
    return img


def painted(rng, inside):
    """One side of it: years of paint, gone wherever it broke and where it gets knocked."""
    size = AREAS["out"][2:]
    base = (104, 96, 78, 255) if inside else (60, 66, 52, 255)
    img = Image.new("RGBA", size, base)
    speckle(img, rng, 900, [tuple(max(0, c - 9) for c in base[:3]) + (255,), tuple(c + 9 for c in base[:3]) + (255,)], (1, 4))
    stain(img, rng, (20, 15, 11, 120), 9)
    d = ImageDraw.Draw(img)
    for _ in range(24):  # brush strokes, and what has run down
        x, y = rng.uniform(0, size[0]), rng.uniform(0, size[1])
        d.line((x, y, x + rng.uniform(-1, 1), y + rng.uniform(20, 90)), fill=(28, 24, 18, 90) if rng.random() < 0.6 else tuple(c + 20 for c in base[:3]) + (255,))
    gone = Image.new("L", size, 0)
    g = ImageDraw.Draw(gone)
    skin = BACK if inside else SKIN
    for x0, x1, (b0, t0), (b1, t1) in zip(COLUMNS, COLUMNS[1:], skin, skin[1:]):
        for _ in range(7):  # along the break
            t = rng.random()
            x = column(x0 + (x1 - x0) * t, inside)
            for z, way in ((t0 + (t1 - t0) * t, 1), (b0 + (b1 - b0) * t, -1)):
                chip(g, rng, x, row(z) + way * rng.uniform(0, 9), rng.choice((3, 4, 6, 9)), 255)
    for side in (COLUMNS[0], COLUMNS[-1]):
        for _ in range(26):
            chip(g, rng, column(side, inside) + rng.uniform(-3, 3), rng.uniform(row(1.3), row(0.1)), rng.choice((2, 3, 5, 7)), 255)
    for _ in range(9 if inside else 13):  # and in families
        x, y = rng.uniform(0, size[0]), rng.uniform(row(1.6), size[1])
        if not inside and row(1.5) < y < row(0.3) and abs(x - size[0] / 2) < size[0] * 0.36:
            continue  # not between the number and whoever reads it
        for _ in range(rng.randint(2, 5)):
            chip(g, rng, x + rng.gauss(0, 7), y + rng.gauss(0, 13), rng.choice((2, 3, 5, 7)), 255)
    bare = grain(size, rng, (168, 134, 94, 255), (104, 74, 48, 255), 700)
    lip = gone.filter(ImageFilter.MaxFilter(3))
    img.paste((26, 24, 18, 255), (0, 0), ImageChops.offset(lip, 1, 1))
    img.paste((150, 146, 126, 255), (0, 0), ImageChops.offset(lip, -1, -1))  # the thickness of the paint
    img.paste(bare, (0, 0), gone)
    if inside:
        _kicked(img, rng)
    _around_the_eye(img, rng, inside)
    if not inside:
        _where_the_digits_were(img, rng)
    return img


def _around_the_eye(img, rng, inside):
    """Dirt from faces and fingers, all around it."""
    x, y = column(EYE[0], inside), row(EYE[1])
    k = AREAS["out"][2] / W
    dirt = Image.new("L", img.size, 0)
    d = ImageDraw.Draw(dirt)
    r = (FLANGE + (0.15 if inside else 0.1)) * k
    d.ellipse((x - r, y - r, x + r, y + r), fill=220)
    for _ in range(9):
        a, far = rng.uniform(0, 6.3), rng.uniform(0.9, 1.35) * r
        d.ellipse((x + math.cos(a) * far - 8, y + math.sin(a) * far - 11, x + math.cos(a) * far + 8, y + math.sin(a) * far + 11), fill=150)
    img.paste((18, 13, 10, 255), (0, 0), dirt.filter(ImageFilter.GaussianBlur(6)))
    d = ImageDraw.Draw(img)
    for _ in range(12):  # and scratches from whoever tried to get it out
        a = rng.uniform(0, 6.3)
        r0, r1 = FLANGE * k * 1.05, FLANGE * k * rng.uniform(1.2, 1.7)
        d.line((x + math.cos(a) * r0, y + math.sin(a) * r0, x + math.cos(a + 0.12) * r1, y + math.sin(a + 0.12) * r1), fill=(160, 140, 108, 255))


def _where_the_digits_were(img, rng):
    """A darker, cleaner patch where the 3 used to sit straight, and the screw hole it has let go of."""
    d = ImageDraw.Draw(img)
    x, y, _ = DIGITS["3"]
    d.ellipse((column(x) - 3, row(y + DIGIT * 0.4) - 3, column(x) + 3, row(y + DIGIT * 0.4) + 3), fill=(8, 6, 5, 255))
    for key in DIGITS:  # dirt collects under them
        x, y, _ = DIGITS[key]
        for _ in range(9):
            px = column(x + rng.uniform(-0.12, 0.12))
            d.line((px, row(y - DIGIT * 0.5) - 3, px, row(y - DIGIT * 0.5) + rng.uniform(4, 22)), fill=(26, 20, 14, 255))


def _kicked(img, rng):
    """Four cuts and one across, from someone who spent time behind it."""
    d = ImageDraw.Draw(img)
    x, y = column(-0.36, True), row(1.12)
    for i in range(4):
        px = x + i * 9
        d.line((px + 1, y - 17, px + rng.uniform(-3, 3), y + 17), fill=(22, 17, 12, 255), width=3)
        d.line((px - 1, y - 16, px - 2 + rng.uniform(-2, 2), y + 15), fill=(186, 158, 116, 255))
    d.line((x - 8, y + 11, x + 36, y - 12), fill=(22, 17, 12, 255), width=3)


def brass(size, rng):
    img = Image.new("RGBA", size, (168, 134, 70, 255))
    speckle(img, rng, size[0] * size[1] // 60, [(156, 122, 62, 255), (178, 146, 80, 255), (148, 114, 58, 255)], (1, 3))
    stain(img, rng, (46, 34, 20, 90), 2)
    speckle(img, rng, size[0] * size[1] // 700, [(64, 60, 36, 255), (52, 38, 22, 255)], (0, 2))
    d = ImageDraw.Draw(img)
    for _ in range(26):
        x, y, a = rng.uniform(0, size[0]), rng.uniform(0, size[1]), rng.uniform(0, 3.1)
        d.line((x, y, x + 22 * math.cos(a), y + 22 * math.sin(a)), fill=(216, 192, 130, 255) if rng.random() < 0.6 else (78, 56, 30, 255))
    return img


def enamel(size, rng):
    """The number: it was white once."""
    img = Image.new("RGBA", size, (242, 232, 200, 255))
    speckle(img, rng, 90, [(228, 214, 176, 255), (250, 244, 220, 255)], (1, 3))
    speckle(img, rng, 16, [(120, 88, 56, 255), (70, 46, 30, 255)], (0, 1))
    return img


def glass(size, rng):
    """A lens looked at from outside: black, with a window in it."""
    n = 136
    img = Image.new("RGBA", (n, n), (5, 6, 7, 255))
    d = ImageDraw.Draw(img)
    d.ellipse((10, 10, n - 10, n - 10), outline=(52, 56, 58, 255), width=7)
    d.pieslice((24, 20, n - 24, n - 28), 200, 275, fill=(212, 216, 208, 255))
    d.ellipse((44, 42, n - 36, n - 34), fill=(5, 6, 7, 255))
    d.ellipse((84, 86, 98, 98), fill=(140, 146, 142, 255))
    return img.resize(size, Image.BOX)


def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    rng = random.Random(13)
    img = Image.new("RGBA", (ATLAS, ATLAS), (14, 10, 8, 255))
    parts = {"out": painted(rng, False), "in": painted(rng, True), "wood": grain(AREAS["wood"][2:], rng, (196, 162, 116, 255), (118, 84, 56, 255), 620),
             "brass": brass(AREAS["brass"][2:], rng), "digits": enamel(AREAS["digits"][2:], rng), "glass": glass(AREAS["glass"][2:], rng)}
    for name, art in parts.items():
        img.paste(art, AREAS[name][:2])
    img.convert("RGB").save(os.path.join(out, "peephole.png"))


if __name__ == "__main__":
    main()
