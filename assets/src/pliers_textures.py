"""Textures for the Pliers: rusty steel that's bright where it bites, a red rubber grip that has torn, and one that has been
replaced with cloth tape. The die in their jaws has the dice's own bone (dice_textures.py).

usage: python assets/src/pliers_textures.py <out-dir>
Writes pliers.png and dice_bone.png. Deterministic (fixed seed). The game drops most of the colour and leaves 8 levels per
channel, so what's worn is far lighter than what isn't.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
try:
    from PIL import Image, ImageDraw, ImageFilter
    from texkit import speckle, stain
except ImportError:
    pass  # inside Blender, which only wants the measurements

ATLAS = 256
# Name -> (x, y, width, height) in the picture.
AREAS = {"steel": (0, 0, 120, 256), "rubber": (122, 0, 66, 160), "tape": (190, 0, 66, 160), "bolt": (122, 162, 60, 60), "bright": (184, 162, 72, 94)}

# What "steel" covers of the pliers, seen from above: from the ends of the handles to the tips, and as wide as they're flat.
LOW, HIGH, ACROSS = -1.72, 0.92, 1.24
TEETH = (0.55, 0.88)  # from here to there the jaws bite


def row(y):
    return AREAS["steel"][3] * (HIGH - y) / (HIGH - LOW)


def steel(size, rng):
    w, h = size
    img = Image.new("RGBA", size, (146, 126, 108, 255))
    speckle(img, rng, 520, [(132, 108, 88, 255), (156, 138, 120, 255), (124, 98, 76, 255)], (1, 3))
    stain(img, rng, (70, 36, 20, 150), 3)
    d = ImageDraw.Draw(img)
    for _ in range(30):  # rust in scabs, thickest around the joint
        x, y, r = rng.uniform(0, w), rng.gauss(row(0.0), 40), rng.choice((2, 2, 3, 4))
        n, a = rng.randint(5, 7), rng.uniform(0, 6)
        d.polygon([(x + r * rng.uniform(0.5, 1.3) * math.cos(a + math.tau * i / n), y + r * rng.uniform(0.5, 1.3) * math.sin(a + math.tau * i / n)) for i in range(n)], fill=rng.choice([(108, 74, 52, 255), (96, 62, 42, 255), (78, 50, 34, 255)]))
    worn = Image.new("L", size, 0)
    ImageDraw.Draw(worn).rectangle((0, 0, w, row(TEETH[0] - 0.08)), fill=205)
    img.paste((214, 204, 188, 255), (0, 0), worn.filter(ImageFilter.GaussianBlur(5)))
    d = ImageDraw.Draw(img)
    for _ in range(34):  # scratches, along and across
        x, y, a, run = rng.uniform(0, w), rng.uniform(0, h * 0.62), rng.gauss(math.pi / 2, 0.5), rng.uniform(5, 26)
        d.line((x, y, x + run * math.cos(a), y + run * math.sin(a)), fill=(232, 222, 204, 255) if rng.random() < 0.7 else (54, 38, 30, 255))
    # What they've been used for has dried in the corners.
    dried = Image.new("L", size, 0)
    d = ImageDraw.Draw(dried)
    for _ in range(9):
        x, y = w * 0.5 + rng.gauss(0, 15), row(0.5 + rng.uniform(-0.14, 0.2))
        d.ellipse((x - 7, y - 5, x + 7, y + 9), fill=210)
    img.paste((48, 12, 9, 255), (0, 0), dried.filter(ImageFilter.GaussianBlur(2)))
    return img


def rubber(size, rng):
    """Dipped grips: hard, dull, cracked across."""
    w, h = size
    img = Image.new("RGBA", size, (148, 34, 24, 255))
    speckle(img, rng, 200, [(128, 26, 18, 255), (168, 50, 36, 255)], (1, 3))
    stain(img, rng, (24, 12, 9, 130), 2)
    d = ImageDraw.Draw(img)
    for _ in range(15):
        x, y = rng.uniform(-8, w), rng.uniform(0, h)
        for _ in range(rng.randint(2, 5)):
            nx, ny = x + rng.uniform(4, 9), y + rng.uniform(-4, 4)
            d.line((x, y, nx, ny), fill=(38, 9, 7, 255), width=rng.choice((1, 2)))
            x, y = nx, ny
    speckle(img, rng, 26, [(206, 96, 76, 255)], (0, 1))
    return img


def tape(size, rng):
    """Cloth tape around and around, black where hands have been."""
    w, h = size
    img = Image.new("RGBA", size, (182, 166, 132, 255))
    speckle(img, rng, 260, [(164, 146, 112, 255), (200, 186, 152, 255)], (1, 2))
    d = ImageDraw.Draw(img)
    for x in range(0, w, 3):  # the weave
        d.line((x, 0, x, h), fill=(158, 140, 108, 255))
    y = 6.0
    while y < h:
        lean = rng.uniform(2, 5)
        d.line((0, y, w, y + lean), fill=(48, 36, 26, 255), width=2)
        d.line((0, y - 2, w, y + lean - 2), fill=(212, 198, 164, 255))
        y += rng.uniform(17, 22)
    stain(img, rng, (38, 26, 18, 120), 3)
    return img


def bolt(size, rng):
    img = Image.new("RGBA", size, (92, 66, 48, 255))
    speckle(img, rng, 90, [(72, 46, 30, 255), (118, 90, 66, 255)], (1, 3))
    d = ImageDraw.Draw(img)
    d.ellipse((9, 9, 51, 51), fill=(172, 154, 132, 255))
    speckle(img, rng, 14, [(110, 78, 54, 255)], (1, 2))
    d.line((13, 38, 47, 22), fill=(24, 15, 11, 255), width=7)
    return img


def bright(size, rng):
    """Where it's filed: the teeth."""
    img = Image.new("RGBA", size, (226, 216, 198, 255))
    d = ImageDraw.Draw(img)
    for y in range(0, size[1], 6):
        d.line((0, y, size[0], y), fill=(120, 96, 78, 255), width=2)
    speckle(img, rng, 14, [(70, 26, 18, 255), (150, 130, 110, 255)], (1, 2))
    return img


def main():
    import dice_textures
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    rng = random.Random(32)
    img = Image.new("RGBA", (ATLAS, ATLAS), (24, 16, 12, 255))
    for name, paint in (("steel", steel), ("rubber", rubber), ("tape", tape), ("bolt", bolt), ("bright", bright)):
        img.paste(paint(AREAS[name][2:], rng), AREAS[name][:2])
    img.convert("RGB").save(os.path.join(out, "pliers.png"))
    dice_textures.dice(os.path.join(out, "dice_bone.png"))


if __name__ == "__main__":
    main()
