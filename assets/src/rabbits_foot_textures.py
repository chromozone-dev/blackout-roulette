"""Texture for the Rabbit's Foot: matted fur, the skin where it's worn off, a cheap tin cap and its ball chain.

usage: python assets/src/rabbits_foot_textures.py <out-dir>
Writes rabbits_foot.png. Deterministic (fixed seed). The game drops most of the colour and leaves 8 levels per channel: the
fur only looks like fur if its roots are nearly black and its tips pale.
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
# Name -> (x, y, width, height) in the picture. "hide" goes around the foot (its right, top, left, sole) and from the cap (bottom)
# to the toes; "fur" is TUFTS kinds of tuft side by side, their tips at the top.
AREAS = {"hide": (0, 0, 160, 160), "fur": (0, 162, 160, 94), "tin": (162, 0, 94, 80), "claw": (162, 82, 40, 60), "bead": (204, 82, 52, 60)}
TUFTS = 8
# Where the fur is gone: (how far around, how far to the toes, how big around, and along).
BALD = [(0.2, 0.47, 0.085, 0.13), (0.45, 0.2, 0.05, 0.07)]


def mix(a, b, k):
    return tuple(round(x + (y - x) * k) for x, y in zip(a, b))


ROOT, COAT, PALE, DRIED = (52, 38, 28, 255), (106, 82, 59, 255), (158, 134, 104, 255), (58, 18, 12, 255)


def hide(size, rng):
    w, h = size
    img = Image.new("RGBA", size, (84, 64, 47, 255))
    d = ImageDraw.Draw(img)
    for _ in range(1500):
        x, y = rng.uniform(0, w), rng.uniform(0, h)
        d.line((x, y, x + rng.uniform(-2, 2), y - rng.uniform(4, 12)), fill=mix(ROOT, COAT, rng.random() ** 0.8))
    stain(img, rng, (34, 20, 14, 130), 3)
    dried = Image.new("L", size, 0)
    e = ImageDraw.Draw(dried)
    for _ in range(26):  # it never got quite clean, up by the cap
        x, y = rng.uniform(0, w), h - rng.expovariate(0.12)
        e.ellipse((x - 5, y - 6, x + 5, y + 6), fill=190)
    img.paste(DRIED, (0, 0), dried.filter(ImageFilter.GaussianBlur(2)))
    for u, v, wide, long in BALD:
        skin = Image.new("L", size, 0)
        e = ImageDraw.Draw(skin)
        e.polygon([((u + wide * rng.uniform(0.75, 1.15) * math.cos(a)) * w, (1 - v - long * rng.uniform(0.75, 1.15) * math.sin(a)) * h) for a in [math.tau * k / 14 for k in range(14)]], fill=255)
        img.paste((158, 124, 108, 255), (0, 0), skin)
        speckle_in(img, skin, rng)
    # Someone has sewn it up once.
    u, v, _, long = BALD[0]
    d = ImageDraw.Draw(img)
    y0, y1 = (1 - v - long * 0.8) * h, (1 - v + long * 0.8) * h
    d.line((u * w - 2, y0, u * w + 2, y1), fill=(40, 14, 11, 255), width=2)
    for k in range(5):
        y = y0 + (y1 - y0) * (k + 0.5) / 5
        d.line((u * w - 6, y - 1, u * w + 6, y + 1), fill=(18, 12, 10, 255), width=2)
    return img


def speckle_in(img, where, rng):
    marks = img.copy()
    speckle(marks, rng, 700, [(176, 142, 124, 255), (128, 94, 82, 255), (112, 74, 64, 255)], (0, 2))
    img.paste(marks, (0, 0), where)


def fur(size, rng):
    w, h = size
    img = Image.new("RGBA", size, COAT)
    each = w / TUFTS
    d = ImageDraw.Draw(img)
    for i in range(TUFTS):
        pale = [1.0, 0.75, 0.5, 0.85, 0.3, 0.65, 0.1, 0.45][i]  # some are matted together, and dark up to the tip
        for y in range(h):
            k = 1.0 - y / h
            c = mix(ROOT, mix(COAT, PALE, pale), min(1.0, k * 1.35) ** 1.2) if i != 6 else mix(ROOT, DRIED, k)
            d.line((i * each, y, (i + 1) * each, y), fill=c)
        for _ in range(26):
            x = i * each + rng.uniform(1, each - 1)
            y0 = rng.uniform(0, h * 0.8)
            c = img.getpixel((int(i * each + each / 2), int(y0)))
            d.line((x, y0, x + rng.uniform(-1, 1), y0 + rng.uniform(8, 30)), fill=mix(c, ROOT if rng.random() < 0.6 else PALE, 0.4))
    return img


def tin(size, rng):
    img = Image.new("RGBA", size, (172, 152, 116, 255))
    speckle(img, rng, 240, [(150, 128, 94, 255), (192, 174, 138, 255)], (1, 2))
    stain(img, rng, (60, 40, 24, 150), 2)
    speckle(img, rng, 30, [(82, 52, 32, 255), (104, 70, 44, 255)], (1, 3))  # the plating has come off
    d = ImageDraw.Draw(img)
    for _ in range(16):
        x, y = rng.uniform(0, size[0]), rng.uniform(0, size[1])
        d.line((x, y, x + rng.uniform(-16, 16), y + rng.uniform(-5, 5)), fill=(230, 216, 184, 255) if rng.random() < 0.6 else (66, 46, 32, 255))
    return img


def claw(size, rng):
    img = Image.new("RGBA", size, (92, 74, 58, 255))
    d = ImageDraw.Draw(img)
    for y in range(size[1]):  # dark at the root, worn pale at the tip
        d.line((0, y, size[0], y), fill=mix((236, 220, 188, 255), (84, 62, 46, 255), (y / size[1]) ** 1.6))
    for _ in range(9):
        x = rng.uniform(0, size[0])
        d.line((x, 0, x + rng.uniform(-3, 3), size[1]), fill=(60, 44, 34, 255))
    return img


def bead(size, rng):
    img = Image.new("RGBA", size, (186, 172, 146, 255))
    d = ImageDraw.Draw(img)
    d.rectangle((0, size[1] * 0.62, size[0], size[1]), fill=(96, 80, 62, 255))
    speckle(img, rng, 40, [(120, 100, 76, 255), (222, 210, 186, 255)], (1, 2))
    return img


def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    rng = random.Random(7)
    img = Image.new("RGBA", (ATLAS, ATLAS), (30, 22, 16, 255))
    for name, paint in (("hide", hide), ("fur", fur), ("tin", tin), ("claw", claw), ("bead", bead)):
        img.paste(paint(AREAS[name][2:], rng), AREAS[name][:2])
    img.convert("RGB").save(os.path.join(out, "rabbits_foot.png"))


if __name__ == "__main__":
    main()
