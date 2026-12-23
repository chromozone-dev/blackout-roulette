"""Textures for the Toe Tag: both sides of the card, and the spool of twine it leans on.

usage: python assets/src/toe_tag_textures.py <out-dir>
Writes toe_tag_{front,back,twine,wood}.png. Deterministic (fixed seeds). NEXT has to be readable from the other side of
the table, so it's as wide as the card and nearly black. The paper is darker than paper is: the game turns
anything pale white.
"""
import math
import os
import random
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from texkit import font, speckle, stain  # noqa: E402

W, H = 356, 512           # as the card: 0.9 by 1.3 (toe_tag_model.py)
MANILA = (150, 116, 70)
PRINT = (58, 38, 26)
INK = (17, 13, 12)
DRY_BLOOD = (70, 16, 11)
HOLE = (W / 2, 47)        # its middle; the model's string goes in here

# Written in a hurry with a marker that's too thick, on a card that's too small. In a box 1 by 1, y down.
LETTERS = [
    [[(0.08, 0.98), (0.13, 0.03)], [(0.12, 0.04), (0.8, 0.99)], [(0.79, 1.0), (0.9, 0.0)]],
    [[(0.16, 0.0), (0.12, 0.99)], [(0.13, 0.05), (0.88, 0.0)], [(0.14, 0.5), (0.74, 0.44)], [(0.1, 0.97), (0.92, 0.9)]],
    [[(0.04, 0.02), (0.92, 1.0)], [(0.95, 0.0), (0.02, 0.96)]],
    [[(0.0, 0.1), (1.02, 0.0)], [(0.52, 0.05), (0.46, 1.04)]],
]


def paper(rng):
    img = Image.new("RGBA", (W, H), (*MANILA, 255))
    speckle(img, rng, 1500, [(158, 123, 76, 255), (141, 108, 64, 255), (132, 98, 56, 255), (166, 132, 86, 255)], (0, 2))
    stain(img, rng, (96, 66, 34, 90), 7)
    worn = Image.new("L", (W, H), 200) # filthy at the edges
    ImageDraw.Draw(worn).rounded_rectangle((16, 14, W - 16, H - 14), 34, fill=0)
    img.paste(Image.new("RGBA", (W, H), (62, 40, 22, 255)), (0, 0), worn.filter(ImageFilter.GaussianBlur(11)))
    d = ImageDraw.Draw(img)
    x, y = HOLE # a ring of thicker paper round the hole
    d.ellipse((x - 29, y - 29, x + 29, y + 29), fill=(104, 52, 34, 255), outline=(66, 32, 22, 255), width=3)
    d.ellipse((x - 12, y - 12, x + 12, y + 12), fill=(9, 7, 6, 255))
    return img


def ruled(img, rng):
    """What's printed on it: where the name goes, and more lines than anyone fills in."""
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.rectangle((26, 92, W - 26, 98), fill=(*PRINT, 235))
    d.text((28, 104), "NAME", font=font("arialbd.ttf", 38), fill=(*PRINT, 255))
    for y in (340, 392, 444):
        d.line((28, y, W - 28, y), fill=(*PRINT, 190), width=4)
    worn = Image.new("L", img.size, 0)
    speckle(worn, rng, 900, [130, 190], (0, 1))
    layer.putalpha(ImageChops.subtract(layer.getchannel("A"), worn))
    img.alpha_composite(layer)


def scrawl(img, rng):
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    wide, tall = 69, 150
    for i, strokes in enumerate(LETTERS):
        left, top = 25 + i * 80, 164 + (6, -4, 9, -6)[i]
        for line in strokes:
            (ax, ay), (bx, by) = line
            bend = rng.uniform(-0.03, 0.03)
            for k in range(70):
                t = k / 69
                x = left + (ax + (bx - ax) * t + bend * math.sin(t * math.pi)) * wide
                y = top + (ay + (by - ay) * t + bend * math.sin(t * math.pi)) * tall
                r = 10.5 * (1.0 - 0.22 * t) + rng.uniform(-0.7, 0.7)
                d.ellipse((x - r * 0.8, y - r, x + r * 0.8, y + r), fill=(*INK, 255))
    img.alpha_composite(layer.filter(ImageFilter.GaussianBlur(0.8)))


def blood(img, rng, spots):
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for x, y, r in spots:
        edge = [r * rng.uniform(0.78, 1.22) for _ in range(11)]
        d.polygon([(x + math.cos(k * math.tau / 11) * e, y + math.sin(k * math.tau / 11) * e * 1.2) for k, e in enumerate(edge)], fill=(*DRY_BLOOD, 220))
    x, y, r = spots[0] # and wiped, once
    d.polygon([(x - r * 0.7, y - r * 0.5), (x - r * 3.4, y + r * 0.4), (x - r * 3.0, y + r * 0.8), (x - r * 0.4, y + r * 0.8)], fill=(*DRY_BLOOD, 120))
    img.alpha_composite(layer.filter(ImageFilter.GaussianBlur(1.2)))


def fold(img, a, b):
    """Where it's been folded the paper's worn thin and dirty."""
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.line((*a, *b), fill=(70, 46, 26, 150), width=7)
    d.line((*a, *b), fill=(184, 152, 104, 230), width=2)
    img.alpha_composite(layer.filter(ImageFilter.GaussianBlur(0.8)))


def twine(path, rng):
    """Wound round and round: seen from the side."""
    img = Image.new("RGBA", (128, 128), (58, 42, 26, 255))
    d = ImageDraw.Draw(img)
    for i in range(-2, 20):
        for x in range(0, 128, 3):
            y = i * 7.2 + (3.2 if i % 2 else -3.2) * x / 128 + rng.uniform(-0.5, 0.5)
            c = rng.randint(-14, 14) + (20 if x % 6 else -12) # it's twisted
            d.line((x, y, x + 3, y - 3), fill=(138 + c, 108 + c, 70 + c, 255), width=4)
    stain(img, rng, (40, 26, 16, 120), 3)
    img.convert("RGB").save(path)


def wood(path, rng):
    img = Image.new("RGBA", (64, 64), (112, 84, 54, 255))
    d = ImageDraw.Draw(img)
    for _ in range(46):
        y = rng.uniform(0, 64)
        d.line((0, y, 64, y + rng.uniform(-4, 4)), fill=(rng.randint(70, 104), rng.randint(50, 74), 36, 160), width=1)
    stain(img, rng, (34, 22, 14, 130), 3)
    img.convert("RGB").save(path)


def main(out):
    os.makedirs(out, exist_ok=True)
    at = lambda name: os.path.join(out, "toe_tag_%s.png" % name)  # noqa: E731
    rng = random.Random(17)
    front = paper(rng)
    ruled(front, rng)
    fold(front, (0, 322), (W, 298)) # toe_tag_model.py folds it here
    blood(front, rng, [(300, 418, 25), (268, 462, 9), (322, 372, 7), (60, 470, 6), (284, 380, 4)])
    scrawl(front, rng)
    front.convert("RGB").resize((W * 3 // 4, H * 3 // 4), Image.LANCZOS).save(at("front"))
    back = paper(rng)
    fold(back, (W, 322), (0, 298))
    blood(back, rng, [(70, 400, 22), (96, 352, 7)])
    back.convert("RGB").resize((W // 2, H // 2), Image.LANCZOS).save(at("back"))
    twine(at("twine"), random.Random(4))
    wood(at("wood"), random.Random(5))
    print("textures written to", out)


if __name__ == "__main__":
    main(sys.argv[1])
