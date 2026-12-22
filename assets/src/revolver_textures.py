"""Marks for the revolver, projected onto the model as its texture is baked (revolver_model.py).

usage: python assets/src/revolver_textures.py <out-dir>
Writes revolver_tally.png (one scratch in the grip per game somebody lost) and revolver_stamp.png
(what's struck into the barrel). White is cut away. Deterministic (fixed seed).
"""
import math
import os
import random
import sys

from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from texkit import font  # noqa: E402


def cut(d, rng, a, b, width):
    """A knife line: it wanders, and thins out at the end."""
    steps = 14
    bend = rng.uniform(-5, 5)
    for i in range(steps):
        t0, t1 = i / steps, (i + 1.3) / steps
        p = [(a[k] + (b[k] - a[k]) * t + (bend * math.sin(math.pi * t) if k == 0 else 0)) for t in (t0, t1) for k in (0, 1)]
        d.line(p, fill=int(rng.uniform(190, 255)), width=max(2, round(width * (1.15 - 0.6 * t0))))


def tally(path, rng):
    img = Image.new("L", (256, 512), 0)
    d = ImageDraw.Draw(img)
    for row, n in enumerate((5, 5, 5, 3)):
        y = 36 + row * 118
        x0 = 44 + rng.uniform(-6, 6)
        for i in range(min(n, 4)):
            x = x0 + i * 40 + rng.uniform(-5, 5)
            cut(d, rng, (x + rng.uniform(-4, 4), y + rng.uniform(-8, 6)), (x + rng.uniform(-7, 7), y + 84 + rng.uniform(-8, 10)), 9)
        if n == 5:
            cut(d, rng, (x0 - 22, y + 70 + rng.uniform(-8, 8)), (x0 + 146, y + 16 + rng.uniform(-8, 8)), 9)
    img.filter(ImageFilter.GaussianBlur(0.8)).save(path)


def stamp(path, rng):
    img = Image.new("L", (1024, 96), 0)
    d = ImageDraw.Draw(img)
    x = 20
    f = font("courbd.ttf", 78)
    for c in "BLACKOUT .38 SPL":  # struck by hand, a letter at a time
        d.text((x, 48 + rng.uniform(-3, 3)), c, font=f, fill=int(rng.uniform(150, 255)), anchor="lm")
        x += 60
    img.save(path)


def main():
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    tally(os.path.join(out, "revolver_tally.png"), random.Random(6))
    stamp(os.path.join(out, "revolver_stamp.png"), random.Random(38))


main()
