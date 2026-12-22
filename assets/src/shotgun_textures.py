"""Textures for the Double Barrel shotgun: worn blued steel, oiled walnut and an engraved receiver.

usage: python assets/src/shotgun_textures.py <out-dir>
Writes shotgun_steel.png, shotgun_wood.png and shotgun_receiver.png. Deterministic (fixed seed).
The game desaturates and brightens (CLAUDE.md), so the steel is dark and the wood strongly red.
"""
import math
import os
import random
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))


def noise(size, rng, cell, blur=0.0):
    """Smooth grey noise with features about `cell` pixels wide (cell may be (x, y))."""
    cx, cy = cell if isinstance(cell, tuple) else (cell, cell)
    w, h = size
    small = Image.new("L", (max(2, w // cx), max(2, h // cy)))
    small.putdata([rng.randrange(256) for _ in range(small.width * small.height)])
    out = small.resize(size, Image.BICUBIC)
    return out.filter(ImageFilter.GaussianBlur(blur)) if blur else out


def tint(grey, dark, light):
    lut = []
    for c in range(3):
        lut += [round(dark[c] + (light[c] - dark[c]) * i / 255) for i in range(256)]
    return Image.merge("RGB", (grey, grey, grey)).point(lut)


def scratches(img, rng, count, color, length, along_y=True):
    d = ImageDraw.Draw(img)
    w, h = img.size
    for _ in range(count):
        x, y = rng.randrange(w), rng.randrange(h)
        n = rng.randint(*length)
        a = rng.gauss(math.pi / 2 if along_y else 0.0, 0.35)
        shade = tuple(min(255, int(c * rng.uniform(0.7, 1.15))) for c in color)
        d.line((x, y, x + n * math.cos(a), y + n * math.sin(a)), fill=shade, width=1)


def steel_base(size, rng):
    base = ImageChops.blend(noise(size, rng, 48), noise(size, rng, 6), 0.35)
    img = tint(base, (44, 49, 58), (98, 106, 118))
    # Browned patches where the bluing has gone.
    rust = noise(size, rng, 40, 6).point(lambda v: 0 if v < 180 else min(110, (v - 180) * 3))
    img.paste(Image.new("RGB", size, (84, 66, 52)), (0, 0), rust)
    return img


def steel(path, rng):
    img = steel_base((512, 512), rng)
    scratches(img, rng, 110, (140, 146, 152), (6, 50))
    # The edges of the image are the muzzle and breech ends: worn bright.
    d = ImageDraw.Draw(img)
    for i in range(9):
        c = 150 - i * 7
        d.line((0, i, 512, i), fill=(c, c, c - 4))
        d.line((0, 511 - i, 512, 511 - i), fill=(c, c, c - 4))
    img.filter(ImageFilter.GaussianBlur(0.5)).save(path)


def wood(path, rng):
    size = (512, 512)
    grain = ImageChops.blend(noise(size, rng, (5, 170)), noise(size, rng, (16, 256)), 0.5)
    figure = noise(size, rng, (90, 60), 6)
    img = tint(ImageChops.blend(grain, figure, 0.3), (38, 15, 7), (134, 66, 30))
    d = ImageDraw.Draw(img)
    for _ in range(520):  # pores
        x, y = rng.randrange(512), rng.randrange(512)
        d.line((x, y, x + rng.randint(-1, 1), y + rng.randint(6, 26)), fill=(26, 10, 5))
    scratches(img, rng, 70, (168, 112, 70), (5, 40))
    dents = noise(size, rng, (26, 60), 9).point(lambda v: 0 if v < 150 else min(90, (v - 150) * 2))
    img.paste(Image.new("RGB", size, (30, 13, 7)), (0, 0), dents)
    img.filter(ImageFilter.GaussianBlur(0.6)).save(path)


def scroll(d, x, y, r, turn, color, width):
    """One curl of engraving: a spiral of about one and a half turns."""
    pts = []
    for i in range(40):
        t = i / 39
        a = turn + t * 3 * math.pi
        k = r * (1 - 0.82 * t)
        pts.append((x + k * math.cos(a), y + k * math.sin(a)))
    d.line(pts, fill=color, width=width, joint="curve")


def receiver(path, rng):
    """u runs breech to tang along the side plate, v from its belly to its top edge."""
    size = (512, 256)
    img = steel_base(size, rng).point(lambda v: min(255, int(v * 1.3 + 16)))
    cut = Image.new("L", size, 0)
    d = ImageDraw.Draw(cut)
    d.rounded_rectangle((18, 20, 494, 236), 26, outline=230, width=4)
    d.rounded_rectangle((28, 30, 484, 226), 20, outline=130, width=2)
    for i in range(9):
        x = 70 + i * 47
        y = 128 + (46 if i % 2 else -46)
        scroll(d, x, y, 40, rng.uniform(0, 6.28), 215, 4)
        scroll(d, x + 18, y + (-34 if i % 2 else 34), 22, rng.uniform(0, 6.28), 170, 3)
    for x, y in ((52, 54), (460, 54), (52, 202), (460, 202)):  # screws
        d.ellipse((x - 11, y - 11, x + 11, y + 11), fill=0, outline=255, width=3)
        a = rng.uniform(0, math.pi)
        d.line((x - 8 * math.cos(a), y - 8 * math.sin(a), x + 8 * math.cos(a), y + 8 * math.sin(a)), fill=255, width=3)
    img.paste(Image.new("RGB", size, (16, 14, 13)), (0, 0), cut)
    lit = ImageChops.offset(cut, 1, 2)  # the far lip of each cut catches the light
    img.paste(Image.new("RGB", size, (170, 164, 150)), (0, 0), ImageChops.subtract(lit, cut).point(lambda v: v // 2))
    scratches(img, rng, 60, (150, 146, 138), (5, 40), along_y=False)
    img.filter(ImageFilter.GaussianBlur(0.5)).save(path)


def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    steel(os.path.join(out, "shotgun_steel.png"), random.Random(12))
    wood(os.path.join(out, "shotgun_wood.png"), random.Random(34))
    receiver(os.path.join(out, "shotgun_receiver.png"), random.Random(56))


main()
