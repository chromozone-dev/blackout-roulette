"""Texture for the Round on the House tray: an old enamel bar tray with a printed ring.

usage: python assets/src/house_textures.py <out-dir>
Writes house_tray.png. Deterministic (fixed seed). Mapped straight down onto the tray, front
(towards the player) at the bottom of the image.
"""
import os
import random
import sys

from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from texkit import font, speckle, stain, stamp  # noqa: E402


def tray(path, rng):
    s = 256
    img = Image.new("RGBA", (s, s), (118, 22, 18, 255))
    speckle(img, rng, 1500, [(104, 18, 14, 255), (132, 30, 24, 255)], (1, 2))
    d = ImageDraw.Draw(img)
    c = s // 2
    for r, width in ((120, 7), (98, 3)):  # printed rings
        d.ellipse((c - r, c - r, c + r, c + r), outline=(222, 196, 140, 255), width=width)
    # The glasses stand on the four diagonals, so the words go through the middle.
    stamp(img, rng, (c, c - 12), "ON THE", font("impact.ttf", 26), (232, 206, 150, 255), 0)
    stamp(img, rng, (c, c + 16), "HOUSE", font("impact.ttf", 34), (232, 206, 150, 255), 0)
    stain(img, rng, (60, 12, 8, 110), 9)  # wet rings and wear
    for _ in range(5):
        x, y, r = rng.randrange(40, 216), rng.randrange(40, 216), rng.randrange(14, 24)
        d.ellipse((x - r, y - r, x + r, y + r), outline=(90, 16, 12, 140), width=2)
    img = img.filter(ImageFilter.GaussianBlur(0.6))
    img.convert("RGB").save(path)


def main(out):
    os.makedirs(out, exist_ok=True)
    tray(os.path.join(out, "house_tray.png"), random.Random(12))
    print("textures written to", out)


if __name__ == "__main__":
    main(sys.argv[1])
