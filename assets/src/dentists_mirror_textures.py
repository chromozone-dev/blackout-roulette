"""Textures for the Dentist's Mirror: its grip, bare steel, the glass, and the enamel cup it stands in.

usage: python assets/src/dentists_mirror_textures.py <out-dir>
Writes dentists_mirror_{grip,steel,glass,cup,tooth,smears}.png. Deterministic (fixed seeds). The game keeps a third of
the colour and 8 levels per channel, so it's all in what's dark and what's pale. What the glass shows when it's
used is rendered from the revolver itself (dentists_mirror_model.py); smears is the dirt that goes over it, black
and mostly see-through.
"""
import math
import os
import random
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from texkit import speckle, stain  # noqa: E402

DRY_BLOOD = (62, 14, 10)
GROOVES = [0.16 + 0.125 * i for i in range(6)] # in the grip, down from the top; dentists_mirror_model.py has the same


def scratches(img, rng, count, color, long=20, across=True):
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    w, h = img.size
    for _ in range(count):
        x, y = rng.uniform(0, w), rng.uniform(0, h)
        dx, dy = rng.uniform(-long, long), rng.uniform(-long, long) * (0.3 if across else 1.0)
        d.line((x, y, x + dx, y + dy), fill=(*color, rng.randint(60, 190)), width=1)
    img.alpha_composite(layer)


def grip(path, rng):
    """Around it from left to right, from its end (bottom) to the neck (top). Black rubber gone grey where it's held, with
    what's collected in the grooves: the model has ridges in the same places."""
    w, h = 128, 256
    img = Image.new("RGBA", (w, h), (84, 77, 67, 255))
    speckle(img, rng, 900, [(98, 90, 78, 255), (68, 62, 54, 255), (112, 102, 86, 255)], (0, 2))
    d = ImageDraw.Draw(img)
    for down in GROOVES:  # dirt in every groove, a worn edge above it
        y = down * h
        d.rectangle((0, y - 5, w, y + 5), fill=(20, 16, 12, 255))
        for x in range(0, w, 2):
            up = rng.randint(1, 4)
            d.line((x, y - 5 - up, x, y - 5), fill=(20, 16, 12, 255))
            if rng.random() < 0.8:
                d.line((x, y + 5, x, y + 5 + rng.randint(1, 3)), fill=(156, 145, 124, 255))
    stain(img, rng, (104, 92, 70, 110), 5)
    worn = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    e = ImageDraw.Draw(worn)
    for _ in range(26):  # rubbed down to the steel
        x, y = rng.uniform(0, w), rng.gauss(0.55, 0.2) * h
        r = rng.uniform(1, 5)
        e.polygon([(x + rng.uniform(-r, r) * 2, y + rng.uniform(-r, r)) for _ in range(6)], fill=(146, 138, 124, 230))
    img.alpha_composite(worn)
    old = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    b = ImageDraw.Draw(old)
    for x, y, r in ((40, 60, 15), (52, 74, 10), (34, 44, 7), (90, 22, 8), (60, 96, 6)):  # a thumb that wasn't clean
        b.ellipse((x - r, y - r * 1.3, x + r, y + r * 1.3), fill=(*DRY_BLOOD, 215))
    img.alpha_composite(old.filter(ImageFilter.GaussianBlur(1.5)))
    scratches(img, rng, 60, (150, 140, 122))
    img.convert("RGB").save(path)


def steel(path, rng):
    img = Image.new("RGBA", (128, 128), (122, 118, 110, 255))
    d = ImageDraw.Draw(img)
    for x in range(128):  # bands of light, as on anything round and polished
        k = 0.5 + 0.5 * math.sin(x / 128 * math.tau * 2 + 0.6)
        d.line((x, 0, x, 128), fill=(int(70 + 92 * k), int(67 + 88 * k), int(62 + 80 * k), 255))
    speckle(img, rng, 420, [(58, 48, 38, 255), (92, 86, 78, 255), (78, 56, 38, 255)], (0, 2))
    stain(img, rng, (46, 34, 24, 150), 6)
    scratches(img, rng, 70, (196, 190, 176), 14)
    img.convert("RGB").save(path)


def smears(rng):
    """Dirt on the glass, as how much light comes through: a greasy thumb, a wipe with a dirty cloth, dried drops."""
    n = 256
    img = Image.new("L", (n, n), 255)
    layer = Image.new("L", (n, n), 0)
    d = ImageDraw.Draw(layer)
    for i in range(9):  # wiped, in an arc
        r = 150 + i * 7
        d.arc((20 - r, 330 - r, 20 + r, 330 + r), 270, 350, fill=rng.randint(26, 60), width=rng.randint(1, 4))
    for i in range(7):  # the print
        d.ellipse((44 - i * 4 + 20, 60 - i * 5 + 24, 44 + i * 4 + 20, 60 + i * 5 + 24), outline=70 - i * 4, width=2)
    img = ImageChops.subtract(img, layer.filter(ImageFilter.GaussianBlur(1.6)))
    spots = Image.new("L", (n, n), 0)
    d = ImageDraw.Draw(spots)
    for _ in range(26):
        a, far = rng.uniform(0, math.tau), n / 2 * math.sqrt(rng.uniform(0.35, 1.0)) # the middle's what you look at
        x, y, r = n / 2 + far * math.cos(a), n / 2 + far * math.sin(a), rng.choice((1, 1, 2, 2, 3, 5))
        d.ellipse((x - r, y - r, x + r, y + r), fill=rng.randint(90, 200))
    img = ImageChops.subtract(img, spots.filter(ImageFilter.GaussianBlur(0.7)))
    edge = Image.new("L", (n, n), 150)
    ImageDraw.Draw(edge).ellipse((14, 14, n - 14, n - 14), fill=0)
    return ImageChops.subtract(img, edge.filter(ImageFilter.GaussianBlur(9)))


def glass(path, dirt):
    """What it shows while nobody looks: the dark room, and a lamp somewhere."""
    n = 256
    img = Image.new("RGB", (n, n), (34, 33, 31))
    d = ImageDraw.Draw(img)
    d.polygon([(0, 150), (150, 0), (230, 0), (0, 230)], fill=(118, 114, 104))
    d.polygon([(40, 256), (256, 40), (256, 66), (66, 256)], fill=(78, 75, 69))
    img = img.filter(ImageFilter.GaussianBlur(7))
    ImageChops.multiply(img, Image.merge("RGB", (dirt,) * 3)).resize((128, 128), Image.LANCZOS).save(path)


def cup(path, rng):
    """Enamel, chipped down to the iron: around it from left to right. The front is at the middle."""
    w, h = 256, 128
    img = Image.new("RGBA", (w, h), (184, 178, 156, 255))
    speckle(img, rng, 700, [(172, 166, 144, 255), (196, 190, 168, 255)], (1, 3))
    stain(img, rng, (70, 54, 34, 120), 9)
    d = ImageDraw.Draw(img)
    for y in range(40):  # filthier towards the bottom
        img.alpha_composite(Image.new("RGBA", (w, 1), (34, 24, 15, int(150 * (1 - y / 40)))), (0, h - 1 - y))
    d.rectangle((0, 0, w, 13), fill=(26, 24, 23, 255))  # the dark rim
    runs = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    r = ImageDraw.Draw(runs)
    for x, long, wide in ((104, 62, 5), (113, 40, 4), (121, 78, 4), (134, 30, 3), (30, 44, 4), (205, 56, 4)):  # it ran down the outside
        for y in range(8, long):
            k = wide * (0.7 + 0.3 * math.sin(y * 0.3 + x)) * (0.75 if y < long - 6 else 1.15)
            r.line((x - k + math.sin(y * 0.09) * 2, y, x + k + math.sin(y * 0.09) * 2, y), fill=(*DRY_BLOOD, 235))
        r.ellipse((x - wide - 1, long - 7, x + wide + 1, long + 3), fill=(*DRY_BLOOD, 245))
    img.alpha_composite(runs.filter(ImageFilter.GaussianBlur(0.6)))
    for x, y, s in ((150, 30, 9), (164, 96, 13), (84, 100, 10), (20, 88, 12), (196, 24, 8), (238, 70, 11), (60, 26, 6), (140, 112, 9)):
        chip = [(x + math.cos(a) * s * rng.uniform(0.6, 1.2), y + math.sin(a) * s * rng.uniform(0.5, 1.0)) for a in (k * math.tau / 9 for k in range(9))]
        d.polygon([(px + (px - x) * 0.32, py + (py - y) * 0.32) for px, py in chip], fill=(92, 62, 38, 255)) # rust round it
        d.polygon(chip, fill=(24, 20, 18, 255))
    scratches(img, rng, 40, (60, 50, 40), 16)
    img.convert("RGB").save(path)


def tooth(path, rng):
    """Bottom: the roots, bloody. Top: the crown, brown in the middle."""
    img = Image.new("RGBA", (64, 64), (196, 180, 142, 255))
    speckle(img, rng, 160, [(176, 158, 118, 255), (208, 194, 160, 255)], (1, 2))
    d = ImageDraw.Draw(img)
    d.ellipse((22, 3, 40, 14), fill=(70, 46, 26, 255))
    for x in range(64):
        y = 34 + 4 * math.sin(x * 0.5) + rng.uniform(-3, 3)
        d.line((x, y, x, 64), fill=(84 + rng.randint(-8, 8), 26, 18, 255))
    img.convert("RGB").save(path)


def main(out):
    os.makedirs(out, exist_ok=True)
    at = lambda name: os.path.join(out, "dentists_mirror_%s.png" % name)  # noqa: E731
    grip(at("grip"), random.Random(16))
    steel(at("steel"), random.Random(2))
    dirt = smears(random.Random(9))
    over = Image.new("RGBA", dirt.size, (8, 6, 4, 0))
    over.putalpha(ImageChops.invert(dirt).point(lambda v: v * 6 // 10))
    over.resize((128, 128), Image.LANCZOS).save(at("smears"))
    glass(at("glass"), dirt)
    cup(at("cup"), random.Random(5))
    tooth(at("tooth"), random.Random(3))
    print("textures written to", out)


if __name__ == "__main__":
    main(sys.argv[1])
