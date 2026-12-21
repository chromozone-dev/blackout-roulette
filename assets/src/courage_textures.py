"""Textures for the Liquid Courage hip flask: a stitched leather wrap with a brass plate, and a
knurled steel cap.

usage: python assets/src/courage_textures.py <out-dir>
Writes courage_wrap.png and courage_cap.png. Deterministic (fixed seed).
"""
import os
import random
import sys

from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from texkit import font, speckle, stain, stamp  # noqa: E402


def wrap(path, rng):
    """Goes all the way around the flask: u = 0.5 is the front."""
    w, h = 512, 192
    img = Image.new("RGBA", (w, h), (74, 40, 22, 255))
    speckle(img, rng, 2600, [(62, 33, 18, 255), (86, 48, 27, 255), (56, 30, 16, 255)], (1, 2))
    stain(img, rng, (30, 16, 8, 90), 8)  # hand-worn patches
    d = ImageDraw.Draw(img)
    for y in (12, h - 13):  # stitching along both edges
        for x in range(4, w, 14):
            d.line((x, y, x + 7, y), fill=(196, 170, 120, 255), width=3)
    # The brass plate on the front.
    cx, cy, pw, ph = w // 2, h // 2, 150, 104
    d.rounded_rectangle((cx - pw // 2, cy - ph // 2, cx + pw // 2, cy + ph // 2), 10, fill=(150, 112, 44, 255), outline=(92, 64, 22, 255), width=4)
    for sx in (-1, 1):  # rivets
        for sy in (-1, 1):
            x, y = cx + sx * (pw // 2 - 11), cy + sy * (ph // 2 - 11)
            d.ellipse((x - 4, y - 4, x + 4, y + 4), fill=(96, 70, 30, 255))
    stamp(img, rng, (cx, cy - 18), "LIQUID", font("impact.ttf", 34), (52, 30, 10, 255), 0)
    stamp(img, rng, (cx, cy + 18), "COURAGE", font("impact.ttf", 34), (52, 30, 10, 255), 0)
    img = img.filter(ImageFilter.GaussianBlur(0.5))
    img.convert("RGB").save(path)


def cap(path, rng):
    w = h = 128
    img = Image.new("RGBA", (w, h), (120, 120, 116, 255))
    speckle(img, rng, 700, [(104, 104, 100, 255), (140, 140, 134, 255)], (1, 2))
    d = ImageDraw.Draw(img)
    for x in range(0, w, 8):  # knurling, read as ridges around the cap
        d.line((x, 0, x, h), fill=(88, 88, 84, 255), width=3)
    img = img.filter(ImageFilter.GaussianBlur(0.6))
    img.convert("RGB").save(path)


def main(out):
    os.makedirs(out, exist_ok=True)
    rng = random.Random(11)
    wrap(os.path.join(out, "courage_wrap.png"), rng)
    cap(os.path.join(out, "courage_cap.png"), rng)
    print("textures written to", out)


if __name__ == "__main__":
    main(sys.argv[1])
