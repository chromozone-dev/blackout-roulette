"""The receipt's paper: grimy thermal paper with creases, dithered to a few levels like the game's own picture.

usage: python assets/src/paper_texture.py <mod/assets>
Writes paper.png. Deterministic (fixed seed). It repeats downwards.
"""
import os
import random
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter

W, H = 232, 512
LEVELS = 11
BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]


def cloud(rng, scale, depth):
    """Blotches about `scale` big, `depth` levels of grey up and down."""
    w, h = W // scale + 2, H // scale + 1
    small = Image.new("L", (w, h))
    small.putdata([128 + rng.randint(-depth, depth) for _ in range(w * h)])
    small.paste(small.crop((0, 0, w, 1)), (0, h - 1))  # so that it repeats
    return small.resize((W, H), Image.BICUBIC)


def paper(rng):
    grey = Image.new("L", (W, H), 190)
    for scale, depth in ((58, 26), (19, 20), (4, 20), (1, 14)):
        grey = ImageChops.add(grey, cloud(rng, scale, depth), offset=-128)
    folds = Image.new("L", (W, H), 128)
    d = ImageDraw.Draw(folds)
    for _ in range(13):
        x, y, long, down = rng.randint(-20, W), rng.randint(12, H - 40), rng.randint(40, 210), rng.randint(-34, 34)
        d.line((x, y, x + long, y + down), fill=88, width=1)
        d.line((x, y + 2, x + long, y + down + 2), fill=152, width=1)
    grey = ImageChops.add(grey, folds.filter(ImageFilter.GaussianBlur(0.5)), offset=-128)
    wear = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(wear)
    d.ellipse((118, 268, 214, 364), outline=60, width=5)  # somebody put their glass on it
    for x in range(14):
        d.line((x, 0, x, H), fill=44 - 3 * x)
        d.line((W - 1 - x, 0, W - 1 - x, H), fill=44 - 3 * x)
    grey = ImageChops.subtract(grey, wear.filter(ImageFilter.GaussianBlur(1.6)))
    out = Image.new("RGB", (W, H))
    src, dst = grey.load(), out.load()
    for y in range(H):
        for x in range(W):
            v = int(src[x, y] / 255 * LEVELS + (BAYER[y % 4][x % 4] + 0.5) / 16) / LEVELS
            dst[x, y] = (int(v * 232), int(v * 205), int(v * 170))
    return out


def main(out):
    paper(random.Random(9)).save(os.path.join(out, "paper.png"))


if __name__ == "__main__":
    main(sys.argv[1])
