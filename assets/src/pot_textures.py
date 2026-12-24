"""Texture for the pot's beer mat: worn pulp board with a printed ring, and where glasses have stood.

usage: python assets/src/pot_textures.py <out-dir>
Writes pot_mat.png. Deterministic (fixed seed). Mapped straight down onto the mat, front (towards the player) at the
bottom of the image.
"""
import os
import random
import sys

from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from texkit import font, speckle, stain, stamp  # noqa: E402

INK = (92, 20, 16, 255)


def mat(path, rng):
    s = 128
    img = Image.new("RGBA", (s, s), (150, 124, 88, 255))
    speckle(img, rng, 900, [(138, 112, 78, 255), (162, 136, 98, 255), (124, 98, 66, 255)], (0, 1))
    d = ImageDraw.Draw(img)
    c = s // 2
    d.ellipse((4, 4, s - 5, s - 5), outline=INK, width=3)
    d.ellipse((10, 10, s - 11, s - 11), outline=INK, width=1)
    stamp(img, rng, (c, s - 25), "POT", font("impact.ttf", 27), INK, 0)
    stain(img, rng, (60, 34, 18, 120), 5)
    d.ellipse((30, 22, 104, 96), outline=(84, 52, 28, 200), width=2)
    d.ellipse((18, 34, 92, 108), outline=(96, 62, 34, 140), width=2)
    img.filter(ImageFilter.GaussianBlur(0.4)).convert("RGB").save(path)


def main(out):
    os.makedirs(out, exist_ok=True)
    mat(os.path.join(out, "pot_mat.png"), random.Random(21))
    print("textures written to", out)


if __name__ == "__main__":
    main(sys.argv[1])
