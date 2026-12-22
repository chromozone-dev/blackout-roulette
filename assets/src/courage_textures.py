"""Textures for the Liquid Courage hip flask: a stitched leather wrap with brass plates, and a
knurled steel cap.

usage: python assets/src/courage_textures.py <out-dir>
Writes courage_wrap.png and courage_cap.png. Deterministic (fixed seed).
"""
import os
import random
import sys

from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from texkit import font, speckle, stain  # noqa: E402


def wrap(path, rng):
    """Goes all the way around the flask: u = 0.5 is the front. The wrap is about 3.2 around and
    0.76 tall, so 1024x256 keeps texels square; the flat front is the middle 340 px or so.
    The game drops most of the colour and leaves 8 levels per channel, so the plate has to read
    on brightness alone: pale brass, near-black letters, no wear on the text."""
    w, h = 1024, 256
    img = Image.new("RGBA", (w, h), (74, 40, 22, 255))
    speckle(img, rng, 5200, [(62, 33, 18, 255), (86, 48, 27, 255), (56, 30, 16, 255)], (1, 3))
    stain(img, rng, (30, 16, 8, 90), 14)  # hand-worn patches
    d = ImageDraw.Draw(img)
    for y in (13, h - 14):  # stitching along both edges
        for x in range(4, w, 20):
            d.line((x, y, x + 11, y), fill=(196, 170, 120, 255), width=4)
    # A brass plate on the front and one on the back (the texture's seam, so half at each end):
    # the game turns some items around on the table.
    for cx in (w // 2, 0, w):
        _plate(d, cx, h // 2)
    img = img.filter(ImageFilter.GaussianBlur(0.5))
    img.convert("RGB").save(path)


def _plate(d, cx, cy):
    pw, ph = 336, 184
    d.rounded_rectangle((cx - pw // 2, cy - ph // 2, cx + pw // 2, cy + ph // 2), 14, fill=(222, 190, 118, 255), outline=(92, 64, 22, 255), width=6)
    for sx in (-1, 1):  # rivets
        for sy in (-1, 1):
            x, y = cx + sx * (pw // 2 - 18), cy + sy * (ph // 2 - 18)
            d.ellipse((x - 6, y - 6, x + 6, y + 6), fill=(110, 80, 34, 255))
    for text, dy in (("LIQUID", -36), ("COURAGE", 36)):
        d.text((cx, cy + dy), text, font=_fitted(text, 286, 66), fill=(26, 14, 6, 255), anchor="mm")


def _fitted(text, width, size):
    """Arial Bold (open letters: Impact's fill in at the game's resolution), at most `width` wide."""
    while font("arialbd.ttf", size).getlength(text) > width:
        size -= 1
    return font("arialbd.ttf", size)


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
