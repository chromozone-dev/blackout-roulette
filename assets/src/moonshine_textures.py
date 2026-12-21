"""Textures for the Moonshine jar: a hand-stamped paper label and a rusty zinc lid.

usage: python -I assets/src/moonshine_textures.py <out-dir>
Writes moonshine_label.png and moonshine_lid.png. Deterministic (fixed seed).
The game renders at 960x540 and adds its own grime, so these stay simple and fairly bold.
"""
import os
import random
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

FONTS = "C:/Windows/Fonts"


def font(name, size, fallback="courbd.ttf"):
    for n in (name, fallback):
        try:
            return ImageFont.truetype(os.path.join(FONTS, n), size)
        except OSError:
            pass
    return ImageFont.load_default()


def speckle(img, rng, count, colors, radius=(1, 3)):
    d = ImageDraw.Draw(img)
    w, h = img.size
    for _ in range(count):
        x, y = rng.randrange(w), rng.randrange(h)
        r = rng.randint(*radius)
        d.ellipse((x - r, y - r, x + r, y + r), fill=rng.choice(colors))


def stain(img, rng, color, count):
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    w, h = img.size
    for _ in range(count):
        x, y = rng.randrange(w), rng.randrange(h)
        rx, ry = rng.randint(20, 90), rng.randint(15, 60)
        d.ellipse((x - rx, y - ry, x + rx, y + ry), fill=color)
    layer = layer.filter(ImageFilter.GaussianBlur(14))
    img.alpha_composite(layer)


def stamp(img, rng, xy, text, fnt, color, angle):
    """Text that looks stamped: rotated, slightly broken up."""
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(layer).text(xy, text, font=fnt, fill=color, anchor="mm")
    px = layer.load()
    w, h = layer.size
    for _ in range(w * h // 9):  # ink dropouts
        x, y = rng.randrange(w), rng.randrange(h)
        r, g, b, a = px[x, y]
        if a:
            px[x, y] = (r, g, b, int(a * rng.uniform(0.0, 0.6)))
    layer = layer.rotate(angle, resample=Image.BICUBIC, center=xy)
    img.alpha_composite(layer)


def label(path, rng):
    w, h = 512, 256
    img = Image.new("RGBA", (w, h), (214, 196, 150, 255))
    speckle(img, rng, 900, [(200, 180, 132, 255), (226, 210, 168, 255), (190, 168, 120, 255)], (1, 2))
    stain(img, rng, (120, 86, 40, 70), 7)
    d = ImageDraw.Draw(img)
    # Torn-looking dark borders top and bottom.
    for y0, y1 in ((0, 14), (h - 14, h)):
        d.rectangle((0, y0, w, y1), fill=(92, 62, 34, 255))
    for x in range(0, w, 4):
        d.line((x, 14, x, 14 + rng.randint(0, 5)), fill=(92, 62, 34, 255))
        d.line((x, h - 14, x, h - 14 - rng.randint(0, 5)), fill=(92, 62, 34, 255))
    # The front of the jar is the middle of the label (u = 0.5).
    stamp(img, rng, (w // 2, 112), "XXX", font("impact.ttf", 118), (110, 18, 14, 255), rng.uniform(-4, 4))
    stamp(img, rng, (w // 2, 194), "CORN LIQUOR", font("courbd.ttf", 34), (40, 28, 20, 255), rng.uniform(-2, 2))
    stamp(img, rng, (w // 2, 226), "190 PROOF", font("courbd.ttf", 22), (40, 28, 20, 230), rng.uniform(-3, 3))
    stamp(img, rng, (78, 60), "No.7", font("Inkfree.ttf", 34, "courbd.ttf"), (30, 30, 60, 220), -8)
    img = img.filter(ImageFilter.GaussianBlur(0.6))
    img.convert("RGB").save(path)


def lid(path, rng):
    w = h = 256
    img = Image.new("RGBA", (w, h), (150, 150, 140, 255))
    speckle(img, rng, 1400, [(135, 135, 126, 255), (168, 166, 156, 255), (120, 120, 112, 255)], (1, 3))
    stain(img, rng, (120, 62, 24, 150), 10)  # rust
    stain(img, rng, (80, 40, 16, 120), 5)
    d = ImageDraw.Draw(img)
    for y in range(0, h, 16):  # thread ridges, read as bands on the lid's side
        d.line((0, y, w, y), fill=(105, 104, 96, 255), width=3)
    img = img.filter(ImageFilter.GaussianBlur(0.8))
    img.convert("RGB").save(path)


def main(out):
    os.makedirs(out, exist_ok=True)
    rng = random.Random(7)
    label(os.path.join(out, "moonshine_label.png"), rng)
    lid(os.path.join(out, "moonshine_lid.png"), rng)
    print("textures written to", out)


if __name__ == "__main__":
    main(sys.argv[1])
