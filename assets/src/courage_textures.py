"""Textures for the Liquid Courage hip flask: dented, scratched steel with a worn bar sticker on
each side, and a knurled steel cap.

usage: python assets/src/courage_textures.py <out-dir>
Writes courage_body.png and courage_cap.png. Deterministic (fixed seed).
The game drops most of the colour and leaves 8 levels per channel, so everything here has to read
on brightness alone: mid-grey steel, pale sticker, near-black letters with no wear on them.
"""
import math
import os
import random
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import courage_shape as shape  # noqa: E402
from texkit import font, speckle, stain  # noqa: E402

W, H = 1024, 512
PX = W / shape.perimeter()            # pixels per model unit, around
PZ = H / (shape.Z1 - shape.Z0)        # and up


def body(path, rng):
    img = Image.new("RGBA", (W, H), (146, 144, 138, 255))
    d = ImageDraw.Draw(img)
    for _ in range(5200):  # brushed grain, around the flask
        x, y, g = rng.randrange(W), rng.randrange(H), rng.randint(128, 162)
        d.line((x, y, x + rng.randint(10, 70), y), fill=(g, g - 2, g - 8, 255), width=1)
    speckle(img, rng, 260, [(96, 84, 70, 255), (112, 104, 94, 255)], (0, 1))  # pitting
    stain(img, rng, (58, 48, 38, 80), 16)  # grime
    _scratches(img, rng, 260, (10, 60), 1, 120)
    front = _sticker(rng, peeled=True)
    back = _sticker(rng, peeled=False)
    cx, cz = W / 2 + shape.STICKER["x"] * PX, (shape.Z1 - shape.STICKER["z"]) * PZ
    for art, offset in ((front, 0), (back, W // 2)):
        layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        layer.alpha_composite(art, (round(cx - art.width / 2), round(cz - art.height / 2)))
        shadow = Image.new("RGBA", (W, H), (20, 16, 12, 255))  # grubby glue around the edge
        shadow.putalpha(layer.getchannel("A").filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(2)).point(lambda a: a * 3 // 4))
        for part in (shadow, layer):
            img.alpha_composite(ImageChops.offset(part, offset, 0))
    _scratches(img, rng, 48, (40, 170), 3, 235)  # the deep ones cut the sticker as well
    img = _dent_shading(img)
    img = img.filter(ImageFilter.GaussianBlur(0.5))
    img.convert("RGB").save(path)


def _scratches(img, rng, count, length, width, alpha):
    """Bright cuts with a dark lip. They stay off the lettering: see _letters."""
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for _ in range(count):
        x, y = rng.uniform(0, W), rng.uniform(0, H)
        angle = rng.choice((rng.gauss(1.2, 0.35), rng.gauss(2.6, 0.5)))
        run = rng.uniform(*length)
        ex, ey = x + math.cos(angle) * run, y + math.sin(angle) * run
        d.line((x + width, y + width, ex + width, ey + width), fill=(30, 25, 22, alpha), width=width)
        d.line((x, y, ex, ey), fill=(232, 230, 222, alpha), width=width)
    if width > 1:
        clear = ImageDraw.Draw(layer)
        for middle in (0, W // 2, W):
            box = _letters(middle)
            clear.rectangle(box, fill=(0, 0, 0, 0))
    img.alpha_composite(layer)


def _letters(middle):
    cx, cz = middle + shape.STICKER["x"] * PX, (shape.Z1 - shape.STICKER["z"]) * PZ
    return (cx - 142, cz - 74, cx + 142, cz + 48)


def _sticker(rng, peeled):
    """A cheap paper bar sticker: chipped along its edges, tilted, one corner missing if peeled."""
    w, h = round(shape.STICKER["w"] * PX), round(shape.STICKER["h"] * PZ)
    art = Image.new("RGBA", (w, h), (226, 208, 164, 255))
    speckle(art, rng, 500, [(214, 194, 148, 255), (234, 218, 178, 255)], (1, 2))
    stain(art, rng, (120, 84, 44, 60), 4)
    d = ImageDraw.Draw(art)
    d.rectangle((9, 9, w - 10, h - 10), outline=(40, 24, 16, 255), width=4)
    ink = (24, 13, 8, 255)
    for text, y in (("LIQUID", 0.27), ("COURAGE", 0.55)):
        d.text((w / 2, h * y), text, font=_fitted(text, w - 44, 66), fill=ink, anchor="mm")
    d.rectangle((9, h * 0.75, w - 10, h - 10), fill=(112, 22, 16, 255))
    d.text((w / 2, h * 0.75 + (h * 0.25 - 10) / 2), "100 PROOF", font=font("arialbd.ttf", 30), fill=(236, 220, 184, 255), anchor="mm")

    mask = Image.new("L", (w, h), 0)
    m = ImageDraw.Draw(mask)
    m.rounded_rectangle((1, 1, w - 2, h - 2), 14, fill=255)
    for _ in range(46):  # chips and tears along the edges
        x, y = rng.choice(((rng.uniform(0, w), rng.choice((0, h))), (rng.choice((0, w)), rng.uniform(0, h))))
        r = rng.choice((3, 4, 5, 6, 9))
        m.polygon([(x + rng.uniform(0.5, 1.2) * r * math.cos(a), y + rng.uniform(0.5, 1.2) * r * math.sin(a)) for a in (0, 1, 2, 3, 4, 5)], fill=0)
    for _ in range(26):  # rubbed through in small spots, off the letters
        x, y = rng.uniform(0, w), rng.choice((rng.uniform(0, h * 0.1), rng.uniform(h * 0.9, h)))
        m.line((x, y, x + rng.uniform(-14, 14), y + rng.uniform(-4, 4)), fill=0, width=2)
    if peeled:
        cut_x, cut_y = shape.PEEL * PX, shape.PEEL * PZ
        m.polygon([(w - cut_x, -1), (w + 1, -1), (w + 1, cut_y)], fill=0)
    else:
        m.polygon([(-1, h * 0.8), (w * 0.07, h * 0.9), (w * 0.12, h + 1), (-1, h + 1)], fill=0)
    art.putalpha(mask)
    return art.rotate(shape.STICKER["tilt"], resample=Image.BICUBIC, expand=True)


def _fitted(text, width, size):
    """Arial Bold (open letters: Impact's fill in at the game's resolution), at most `width` wide."""
    while font("arialbd.ttf", size).getlength(text) > width:
        size -= 1
    return font("arialbd.ttf", size)


def _dent_shading(img):
    """Dirt in the dents and light on their lower lip, where the mesh is knocked in."""
    around = shape.outline(shape.HALF_W, shape.HALF_D, W)
    dirt, crease = Image.new("L", (W, H), 0), Image.new("L", (W, H), 0)
    dirt_px, crease_px = dirt.load(), crease.load()
    for y in range(H):
        z = shape.Z1 - (y + 0.5) / PZ
        near = [d for d in shape.DENTS if abs(d[0][2] - z) < d[1] * 1.3]
        if not near:
            continue
        for x in range(W):
            for dent in near:
                r = shape.dent_radius((*around[x], z), dent)
                below = (dent[0][2] - z) / dent[1]  # 1 at the bottom of the dent, -1 at the top
                if r < 1.0:
                    dirt_px[x, y] = max(dirt_px[x, y], int((95 - 45 * below) * (1 - r) ** 0.6))
                if 0.9 < r < 1.0 and below > 0.2:
                    crease_px[x, y] = int(150 * min(1.0, below))
    img.paste((44, 36, 30, 255), (0, 0), dirt)
    img.paste((206, 203, 194, 255), (0, 0), crease.filter(ImageFilter.GaussianBlur(1.5)))
    return img


def cap(path, rng):
    w = h = 128
    img = Image.new("RGBA", (w, h), (150, 148, 140, 255))
    speckle(img, rng, 700, [(134, 132, 124, 255), (168, 166, 158, 255)], (1, 2))
    stain(img, rng, (70, 42, 22, 110), 3)  # a little rust
    d = ImageDraw.Draw(img)
    for x in range(0, w, 8):  # knurling, read as ridges around the cap
        d.line((x, 0, x, h), fill=(104, 102, 94, 255), width=3)
    for _ in range(14):
        x, y = rng.randrange(w), rng.randrange(h)
        d.line((x, y, x + rng.randint(-16, 16), y + rng.randint(-10, 10)), fill=(190, 188, 180, 255), width=1)
    img = img.filter(ImageFilter.GaussianBlur(0.6))
    img.convert("RGB").save(path)


def main(out):
    os.makedirs(out, exist_ok=True)
    rng = random.Random(11)
    body(os.path.join(out, "courage_body.png"), rng)
    cap(os.path.join(out, "courage_cap.png"), rng)
    print("textures written to", out)


if __name__ == "__main__":
    main(sys.argv[1])
