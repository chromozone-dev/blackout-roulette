"""Shared helpers for the item texture scripts (Pillow). Deterministic: pass a seeded rng."""
import os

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
