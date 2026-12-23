"""Texture for the Gun Oil can: chipped red paint over rusty steel, and a paper label front and back
that oil has run down.

usage: python assets/src/gun_oil_textures.py <out-dir>
Writes gun_oil.png, and gun_oil.json: the tin's outline, its dents and what's where on the sheet, for
gun_oil_model.py, so the painted wear lands on the modelled knocks. Deterministic (fixed seed).
"""
import json
import math
import os
import random
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from texkit import font, speckle, stain  # noqa: E402

SHEET = 512
# Name -> (x, y, width, height) on the sheet, in pixels.
AREAS = {
    "tin": (0, 0, 512, 256),       # once around (the middle is the front), and from its foot up to its neck
    "spout": (0, 256, 96, 256),    # around, and from its root (bottom) to its tip
    "steel": (96, 256, 160, 256),  # the nut, the plunger and the underside
    "plate": (256, 256, 256, 128), # the thumb plate, from its hinge (left) to its end
}
# (radius, height) up the tin's side: a rolled foot, the wall, a rolled seam, the shoulder.
# The wall leans in, or the seam would keep the light off the label.
TIN = [(0.505, 0.0), (0.535, 0.02), (0.535, 0.07), (0.512, 0.085), (0.502, 0.185), (0.49, 0.29), (0.478, 0.395), (0.466, 0.5), (0.456, 0.585),
       (0.476, 0.602), (0.476, 0.648), (0.446, 0.665), (0.37, 0.735), (0.27, 0.815), (0.18, 0.88), (0.15, 0.92)]
# [degrees around from the front (+ is towards the plate), height, how wide, how deep]
DENTS = [
    [66, 0.24, 0.27, 0.10],
    [-52, 0.63, 0.24, 0.10],   # on the seam: a bite out of the outline
    [-84, 0.10, 0.22, 0.09],   # dropped on its foot
    [38, 0.72, 0.17, 0.05],
    [150, 0.34, 0.26, 0.09],
    [-140, 0.60, 0.24, 0.10],
    [100, 0.62, 0.2, 0.08],
]
LABEL = {"w": 0.262, "low": 0.112, "high": 0.566, "tilt": -2.5}  # w: how much of the way around

INK = (17, 11, 9, 255)
RED = (128, 24, 17, 255)


def _runs():
    """How far up the tin's side each point of TIN is, 0 to 1."""
    run = [0.0]
    for a, b in zip(TIN, TIN[1:]):
        run.append(run[-1] + math.dist(a, b))
    return [r / run[-1] for r in run]


RUNS = _runs()
W, H = AREAS["tin"][2:]


def row(height):
    """The row of the tin's picture at a height on its wall."""
    for i in range(1, len(TIN)):
        if height <= TIN[i][1]:
            t = (height - TIN[i - 1][1]) / (TIN[i][1] - TIN[i - 1][1])
            return H * (1.0 - RUNS[i - 1] - t * (RUNS[i] - RUNS[i - 1]))
    return 0.0


def blotch(d, rng, x, y, r, fill):
    """An angular chip."""
    n = rng.randint(5, 8)
    turn = rng.uniform(0, 6)
    d.polygon([(x + r * rng.uniform(0.45, 1.25) * math.cos(turn + 2 * math.pi * i / n), y + r * rng.uniform(0.45, 1.1) * math.sin(turn + 2 * math.pi * i / n)) for i in range(n)], fill=fill)


# --- The tin -------------------------------------------------------------------------------------------

def rust(size, rng):
    """Bare steel that has rusted: mostly brown, grey where it still gets rubbed."""
    img = Image.new("RGBA", size, (112, 78, 56, 255))
    speckle(img, rng, size[0] * size[1] // 50, [(84, 52, 34, 255), (132, 92, 62, 255), (146, 128, 110, 255), (98, 64, 42, 255)], (1, 3))
    speckle(img, rng, size[0] * size[1] // 220, [(166, 158, 146, 255), (56, 36, 26, 255)], (0, 2))
    return img


def tin(rng):
    img = Image.new("RGBA", (W, H), RED)
    speckle(img, rng, 1300, [(116, 20, 14, 255), (140, 30, 21, 255), (108, 22, 16, 255)], (1, 4))
    img = _chipped(img, rng)
    stain(img, rng, (26, 13, 9, 105), 13)
    d = ImageDraw.Draw(img)
    for height, dark in ((0.088, 170), (0.588, 120), (0.666, 130)):  # dirt under the rolled edges
        y = row(height)
        for x in range(0, W, 3):
            d.line((x, y + rng.uniform(-2, 1), x + 3, y + rng.uniform(-2, 1)), fill=(24, 15, 11, dark), width=rng.randint(2, 4))
    _scratches(img, rng, 60)
    for middle in (0.5, 0.0):
        _put(img, _label(rng, torn=middle == 0.0), middle)
    _oil(img, rng)
    _scratches(img, rng, 9)
    return _dent_dirt(img)


def _chipped(img, rng):
    """The paint is gone from every edge that gets knocked, and in spots elsewhere."""
    gone = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(gone)
    for low, high, often in ((0.0, 0.07, 1.0), (0.602, 0.648, 0.85)):
        top, bottom = row(high), row(low)
        for x in range(-6, W + 6, 5):
            if math.sin(x * 0.043 + low * 9) + math.sin(x * 0.11 + 2) * 0.7 + rng.uniform(-0.9, 0.9) < often * 1.6 - 1.0:
                blotch(d, rng, x, rng.uniform(top, bottom), rng.uniform(5, 11), 255)
    for _ in range(30):
        x, y = rng.uniform(0, W), rng.uniform(0, H)
        for _ in range(rng.randint(1, 5)):  # chips come in families
            blotch(d, rng, x + rng.gauss(0, 9), y + rng.gauss(0, 7), rng.choice((3, 4, 6, 9, 12)), 255)
    for _ in range(12):  # the shoulder gets it from above
        x, y = rng.uniform(0, W), rng.uniform(H * 0.08, row(0.66))
        for _ in range(rng.randint(2, 5)):
            blotch(d, rng, x + rng.gauss(0, 13), y + rng.gauss(0, 9), rng.choice((4, 6, 9, 13)), 255)
    for dent in DENTS:  # and where it was hit
        cx, cy = W * (0.5 + dent[0] / 360.0), row(dent[1])
        for _ in range(9):
            a, r = rng.uniform(0, 6.3), rng.uniform(0.2, 0.75) * dent[2]
            blotch(d, rng, cx + math.cos(a) * r * W / 3.2, cy + math.sin(a) * r * H / 1.2, rng.uniform(3, 8), 255)
    img = img.copy()
    lip = gone.filter(ImageFilter.MaxFilter(3))
    img.paste((62, 14, 10, 255), (0, 0), ImageChops.offset(lip, 0, 1))  # the thickness of the paint
    img.paste((176, 78, 60, 255), (0, 0), ImageChops.offset(lip, 0, -1))
    img.paste(rust((W, H), rng), (0, 0), gone)
    middle = gone.filter(ImageFilter.MinFilter(5))  # the big ones are still bright in the middle
    bright = Image.new("RGBA", (W, H), (184, 172, 152, 255))
    speckle(bright, rng, 1500, [(150, 128, 104, 255), (198, 190, 174, 255), (120, 86, 60, 255)], (0, 2))
    img.paste(bright, (0, 0), middle)
    return img


def _scratches(img, rng, count):
    d = ImageDraw.Draw(img)
    for _ in range(count):
        x, y, a = rng.uniform(0, W), rng.uniform(0, H), rng.uniform(-0.9, 0.9)
        run = rng.uniform(8, 38)
        ex, ey = x + math.cos(a) * run, y + math.sin(a) * run
        if any(abs((x + ex) / 2 - W * m) < 60 for m in (0, 0.5, 1)) and row(0.56) < (y + ey) / 2 < row(0.1):
            continue  # not through the words
        d.line((x, y + 1, ex, ey + 1), fill=(40, 16, 12, 255))
        d.line((x, y, ex, ey), fill=(178, 150, 132, 255))


def _label(rng, torn):
    """Two words, as big as they go."""
    w, h = round(LABEL["w"] * W), round(row(LABEL["low"]) - row(LABEL["high"]))
    art = Image.new("RGBA", (w, h), (236, 220, 178, 255))
    speckle(art, rng, 420, [(222, 202, 156, 255), (242, 228, 190, 255), (212, 190, 144, 255)], (1, 3))
    stain(art, rng, (120, 84, 44, 52), 4)
    _soaked(art, rng, torn)
    d = ImageDraw.Draw(art)
    d.rectangle((4, 4, w - 5, h - 5), outline=(88, 24, 16, 255), width=3)
    for text, middle in (("GUN", 0.29), ("OIL", 0.715)):
        _word(art, text, w * 0.5, h * middle, w - 28, h * 0.375)
    gone = Image.new("L", (w, h), 255)
    m = ImageDraw.Draw(gone)
    for _ in range(40):  # its edges are chewed
        x, y = rng.choice(((rng.uniform(0, w), rng.choice((0, h))), (rng.choice((0, w)), rng.uniform(0, h))))
        blotch(m, rng, x, y, rng.choice((2, 3, 3, 4, 6)), 0)
    corners = [(0, h, 26, 18), (w, 0, 17, 14)] if not torn else [(w, h, 34, 26), (0, 0, 20, 24), (w, 0, 12, 10)]
    for x, y, a, b in corners:  # and corners have come away
        blotch(m, rng, x, y, (a + b) * 0.42, 0)
        m.polygon([(x - a, y), (x, y - b), (x + a, y), (x, y + b)], fill=0)
    art.putalpha(gone)
    return art.rotate(LABEL["tilt"] * (-1 if torn else 1), resample=Image.BICUBIC, expand=True)


def _soaked(art, rng, torn):
    """Oil has got into the paper, from the bottom and down one side: a brown patch with a darker edge. The words go on
    top, so they stay readable."""
    w, h = art.size
    wet = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(wet)
    for x, y, r in ((0.92, 0.95, 30), (0.74, 1.05, 24), (0.98, 0.7, 17), (0.04, 0.02, 15), (0.05, 0.25, 9), (0.03, 0.45, 6), (0.45, 1.06, 13)):
        blotch(d, rng, w * (1 - x if torn else x), h * y, r, 255)
    wet = wet.filter(ImageFilter.GaussianBlur(3)).point(lambda a: 255 if a > 120 else 0)
    rim = ImageChops.subtract(wet, wet.filter(ImageFilter.MinFilter(5)))
    art.paste((158, 116, 66, 255), (0, 0), wet.point(lambda a: a * 215 // 255))
    art.paste((92, 58, 28, 255), (0, 0), rim.point(lambda a: a * 200 // 255))


def _word(art, text, x, y, width, height):
    """`text` stretched to fill a box: the letters' shapes matter, not the font's spacing."""
    f = font("ariblk.ttf", 90, "arialbd.ttf")
    box = f.getbbox(text)
    word = Image.new("L", (box[2] - box[0], box[3] - box[1]), 0)
    ImageDraw.Draw(word).text((-box[0], -box[1]), text, font=f, fill=255)
    word = word.resize((round(width), round(height)), Image.LANCZOS)
    art.paste(INK, (round(x - width / 2), round(y - height / 2)), word)


def _put(img, art, middle):
    x, y = W * middle - art.width / 2, (row(LABEL["low"]) + row(LABEL["high"])) / 2 - art.height / 2
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    layer.alpha_composite(art, (round(W / 2 - art.width / 2), round(y)))
    shadow = Image.new("RGBA", (W, H), (22, 12, 9, 255))
    shadow.putalpha(layer.getchannel("A").filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(1.2)).point(lambda a: a * 3 // 4))
    for part in (shadow, layer):
        img.alpha_composite(ImageChops.offset(part, round(x + art.width / 2 - W / 2), 0))


def _oil(img, rng):
    """It has run down from the spout, over the label: brown and see-through, darkest at its edges."""
    layer = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(layer)
    for at, end, wide in ((0.392, 0.15, 9), (0.375, 0.36, 5), (0.612, 0.3, 7), (0.892, 0.2, 8), (0.113, 0.42, 6), (0.70, 0.12, 6), (0.27, 0.08, 9)):
        x, bottom = at * W, row(end)
        points = [(x + 2.5 * math.sin(y * 0.05 + at * 30), y) for y in range(0, int(bottom), 4)]
        d.line(points, fill=255, width=wide)
        d.ellipse((points[-1][0] - wide * 0.8, bottom - wide * 1.5, points[-1][0] + wide * 0.8, bottom + wide * 0.8), fill=255)
    for middle in (0.52, 1.0):  # soaked into the paper from below
        for _ in range(5):
            x, y, r = W * middle + rng.uniform(30, 62), row(0.12) + rng.uniform(-4, 6), rng.uniform(8, 15)
            for shift in (0, -W):
                d.ellipse((x - r + shift, y - r * 0.7, x + r + shift, y + r * 0.7), fill=255)
    layer = layer.filter(ImageFilter.GaussianBlur(1.0))
    inner = layer.filter(ImageFilter.MinFilter(5))
    img.paste((44, 22, 10, 255), (0, 0), layer.point(lambda a: a * 150 // 255))
    img.paste((112, 72, 34, 255), (0, 0), inner.point(lambda a: a * 60 // 255))


def _dent_dirt(img):
    """Dirt low in the dents, and a rubbed edge under them."""
    dirt, edge = Image.new("L", (W, H), 0), Image.new("L", (W, H), 0)
    for angle, height, wide, _ in DENTS:
        cx, cy = W * (0.5 + angle / 360.0), row(height)
        rx, ry = wide * W / 3.2, wide * H / 1.2
        for y in range(max(0, int(cy - ry * 1.2)), min(H, int(cy + ry * 1.2))):
            for x in range(int(cx - rx * 1.2), int(cx + rx * 1.2)):
                r = math.hypot((x - cx) / rx, (y - cy) / ry)
                below = (y - cy) / ry
                at = (x % W, y)
                if r < 1.0:
                    dirt.putpixel(at, max(dirt.getpixel(at), int((95 - 50 * below) * (1 - r) ** 0.7)))
                if 0.84 < r < 1.0 and below > 0.35:
                    edge.putpixel(at, 60)
    img.paste((26, 14, 10, 255), (0, 0), dirt)
    img.paste((186, 150, 128, 255), (0, 0), edge.filter(ImageFilter.GaussianBlur(1.2)))
    return img


# --- The rest ----------------------------------------------------------------------------------------------

def spout(rng):
    """Bright from being wiped, black where oil has dried at the tip."""
    w, h = AREAS["spout"][2:]
    img = Image.new("RGBA", (w, h), (150, 143, 130, 255))
    d = ImageDraw.Draw(img)
    for _ in range(700):
        x, y, g = rng.randrange(w), rng.randrange(h), rng.randint(118, 178)
        d.line((x, y, x, y + rng.randint(6, 30)), fill=(g, g - 6, g - 16, 255))
    for _ in range(26):
        blotch(d, rng, rng.uniform(0, w), h * (1 - rng.random() ** 1.7), rng.uniform(3, 10), rng.choice(((112, 70, 44, 255), (92, 56, 36, 255), (74, 46, 32, 255))))
    for at in (0.24, 0.83):  # wraps of dirt
        y = at * h
        d.line((0, y, w, y + rng.uniform(-5, 5)), fill=(70, 54, 42, 255), width=2)
    dark = Image.new("L", (w, h), 0)
    p = ImageDraw.Draw(dark)
    p.rectangle((0, 0, w, 13), fill=215)
    p.rectangle((0, h - 20, w, h), fill=200)
    for x in (12, 40, 58, 80):
        p.line((x, 0, x + rng.uniform(-6, 6), rng.uniform(40, 110)), fill=190, width=7)
    img.paste((22, 14, 9, 255), (0, 0), dark.filter(ImageFilter.GaussianBlur(2.5)))
    return img


def steel(rng):
    size = AREAS["steel"][2:]
    img = rust(size, rng)
    stain(img, rng, (24, 15, 10, 120), 9)
    d = ImageDraw.Draw(img)
    for _ in range(50):
        x, y = rng.randrange(size[0]), rng.randrange(size[1])
        d.line((x, y, x + rng.randint(-14, 14), y + rng.randint(-14, 14)), fill=(182, 172, 158, 255))
    return img


def plate(rng):
    """Red once; the end is worn to bright steel by thumbs, with ribs to push on."""
    w, h = AREAS["plate"][2:]
    img = Image.new("RGBA", (w, h), RED)
    speckle(img, rng, 500, [(116, 20, 14, 255), (140, 30, 21, 255)], (1, 3))
    gone = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(gone)
    d.ellipse((w * 0.6, h * 0.04, w * 1.06, h * 0.96), fill=255)
    for _ in range(70):
        a = rng.uniform(0, 6.3)
        blotch(d, rng, w * 0.83 + math.cos(a) * w * 0.24, h * 0.5 + math.sin(a) * h * 0.46, rng.uniform(4, 12), 255)
    for x in range(0, w, 6):  # its long edges
        for y in (0, h):
            if rng.random() < 0.65:
                blotch(d, rng, x, y, rng.uniform(5, 15), 255)
    bare = Image.new("RGBA", (w, h), (158, 150, 138, 255))
    speckle(bare, rng, 700, [(136, 124, 110, 255), (172, 166, 154, 255), (122, 92, 68, 255)], (1, 3))
    img.paste((60, 14, 10, 255), (0, 0), gone.filter(ImageFilter.MaxFilter(5)))
    img.paste(bare, (0, 0), gone)
    d = ImageDraw.Draw(img)
    for i in range(5):
        x = w * (0.69 + i * 0.062)
        d.line((x, h * 0.16, x, h * 0.84), fill=(38, 28, 22, 255), width=6)
        d.line((x + 5, h * 0.16, x + 5, h * 0.84), fill=(202, 196, 184, 255), width=2)
    stain(img, rng, (24, 14, 10, 100), 6)
    return img


def main(out):
    os.makedirs(out, exist_ok=True)
    rng = random.Random(38)
    sheet = Image.new("RGBA", (SHEET, SHEET), (60, 44, 34, 255))
    for name, paint in (("tin", tin), ("spout", spout), ("steel", steel), ("plate", plate)):
        sheet.paste(paint(rng), AREAS[name][:2])
    sheet.convert("RGB").save(os.path.join(out, "gun_oil.png"))
    with open(os.path.join(out, "gun_oil.json"), "w") as f:
        json.dump({"sheet": SHEET, "areas": AREAS, "tin": TIN, "dents": DENTS}, f)
    print("textures written to", out)


if __name__ == "__main__":
    main(sys.argv[1])
