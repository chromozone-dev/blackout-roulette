"""Textures for Liar's Dice: a worn leather cup and bone dice. The cup's measurements are here too, so
what's painted lands on what's modelled (dice_model.py reads them; it has no Pillow, and needs none).

usage: python assets/src/dice_textures.py <out-dir>
Writes dice_cup.png and dice_bone.png. Deterministic (fixed seeds).
The game drops most of the colour and leaves 8 levels per channel, so everything has to read on
brightness alone.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
try:
    from PIL import Image, ImageChops, ImageDraw, ImageFilter
    from texkit import speckle, stain
except ImportError:
    pass  # inside Blender

# --- The cup, upside down as it stands on the table: z is up from its mouth. Angles are degrees around it,
# --- -90 is the front (towards its owner), 0 the right.
HEIGHT = 2.4
MOUTH_R, END_R = 1.06, 0.9       # the outside of the wall at the mouth and at the closed end, without the bands
BANDS = ((0.0, 0.34), (2.12, HEIGHT))  # a second layer sewn around the mouth and the closed end
SEAM = -28.0                     # where the leather overlaps

# --- Where things are in dice_cup.png (512 square). The outside is cut in two halves, one above the other.
CUP = 512
HALF_H = 208
INSIDE = (0, 420, 256, 512)
END = (262, 420, 354, 512)       # the closed end from outside
FLOOR = (360, 420, 452, 512)     # and from inside


# --- The dice. dice_bone.png: three faces across, two down, and a strip of bare bone for the chips.
BONE = 256
TILE = 84
TILES = {1: (0, 0), 2: (1, 0), 3: (2, 0), 4: (0, 1), 5: (1, 1), 6: (2, 1)}
CHIPS = (0, 172, 256, 256)


# --- Painting ---------------------------------------------------------------------------------------------------

PX = 163  # per unit, while the outside is painted
ART_W, ART_H = 1024, round(HEIGHT * PX)


def clouds(size, rng, cells, blur=0):
    """Smooth noise, 0 to 255."""
    small = Image.new("L", cells)
    small.putdata([rng.randrange(256) for _ in range(cells[0] * cells[1])])
    big = small.resize(size, Image.BICUBIC)
    return big.filter(ImageFilter.GaussianBlur(blur)) if blur else big


def tint(img, color, mask):
    img.paste(Image.new("RGB", img.size, color), (0, 0), mask)


def scaled(mask, k):
    return mask.point(lambda v: max(0, min(255, int(v * k))))


def over(mask, start, gain):
    """Only what's above `start`, steeper."""
    return mask.point(lambda v: max(0, min(255, int((v - start) * gain))))


def at(angle, z):
    return ((angle + 180.0) / 360.0 * ART_W, ART_H - z * PX)


def skull(d, x, y, w, ink, bone, teeth=3):
    """A skull `w` wide with its middle at x, y: a solid shape, then its holes."""
    r = w / 2
    d.ellipse((x - r, y - r * 1.12, x + r, y + r * 0.62), fill=bone)
    d.polygon([(x - r * 0.62, y + r * 0.2), (x + r * 0.62, y + r * 0.2), (x + r * 0.54, y + r * 1.12), (x - r * 0.54, y + r * 1.12)], fill=bone)
    for side in (-1, 1):
        ex = x + side * r * 0.42
        d.ellipse((ex - r * 0.29, y - r * 0.33, ex + r * 0.29, y + r * 0.27), fill=ink)
    d.polygon([(x, y + r * 0.2), (x - r * 0.15, y + r * 0.52), (x + r * 0.15, y + r * 0.52)], fill=ink)
    for i in range(teeth):
        tx = x + (i - (teeth - 1) / 2) * r * 0.36
        d.line((tx, y + r * 0.72, tx, y + r * 1.12), fill=ink, width=max(1, round(r * 0.11)))


def leather(size, rng, light, dark):
    img = Image.new("RGB", size, light)
    tint(img, dark, scaled(clouds(size, rng, (max(3, size[0] // 120), max(3, size[1] // 120))), 0.8))
    tint(img, dark, scaled(over(clouds(size, rng, (size[0] // 9, size[1] // 9)), 120, 1.4), 0.35))
    rgba = img.convert("RGBA")
    grain = Image.new("RGBA", size, (0, 0, 0, 0))
    speckle(grain, rng, size[0] * size[1] // 70, [(20, 12, 8, 80), (150, 112, 76, 45), (14, 8, 5, 60)], (0, 1))
    rgba.alpha_composite(grain)
    return rgba.convert("RGB")


def rows(size, value):
    """A mask that's the same all the way around: value(z), 0 to 1."""
    mask = Image.new("L", size, 0)
    d = ImageDraw.Draw(mask)
    for y in range(size[1]):
        d.line((0, y, size[0], y), fill=max(0, min(255, int(255 * value((size[1] - y) / PX)))))
    return mask


def outside(rng):
    """The wall unrolled, z = 0 (the mouth) at the bottom."""
    size = (ART_W, ART_H)
    img = leather(size, rng, (172, 116, 76), (122, 80, 52))
    # Years of hands: darker and smoother where the fingers go around it.
    held = ImageChops.multiply(rows(size, lambda z: 1 - abs(z - 1.35) / 0.85), over(clouds(size, rng, (7, 4)), 40, 1.3))
    tint(img, (92, 59, 39), scaled(held, 0.7))
    rgba = img.convert("RGBA")
    stain(rgba, rng, (52, 32, 21, 60), 5)
    _creases(rgba, rng, 46)
    _seam(rgba, rng)
    for low, high in BANDS:
        _band(rgba, rng, low, high)
    _wear(rgba, rng)
    return rgba.convert("RGB")


def _creases(img, rng, count):
    """Dry leather: hairlines, most of them across."""
    d = ImageDraw.Draw(img)
    for _ in range(count):
        x, y = rng.uniform(0, ART_W), rng.uniform(0, ART_H)
        for _ in range(rng.randint(2, 6)):
            nx, ny = x + rng.uniform(6, 16), y + rng.gauss(0, 3)
            d.line((x, y, nx, ny), fill=(34, 21, 14, 255), width=2)
            x, y = nx, ny


def _stitches(img, points):
    """A row of small, even stitches in waxed thread, sunk into the leather."""
    d = ImageDraw.Draw(img)
    d.line(points, fill=(30, 18, 12, 255), width=9)
    along, left, on = 0.0, 0.0, True
    for (x0, y0), (x1, y1) in zip(points, points[1:]):
        length = math.hypot(x1 - x0, y1 - y0)
        along = 0.0
        while along < length:
            step = min(length - along, (STITCH if on else STITCH * 0.55) - left)
            if on:
                a, b = along / length, (along + step) / length
                d.line((x0 + (x1 - x0) * a, y0 + (y1 - y0) * a, x0 + (x1 - x0) * b, y0 + (y1 - y0) * b), fill=(196, 164, 120, 255), width=5)
            along += step
            left += step
            if left >= (STITCH if on else STITCH * 0.55) - 1e-6:
                on, left = not on, 0.0


STITCH = 15.0 # pixels


def _seam(img, rng):
    """The top layer's edge, cut straight, and two rows of stitches behind it."""
    d = ImageDraw.Draw(img)
    x, _ = at(SEAM, 0)
    d.line((x + 4, 0, x + 4, ART_H), fill=(16, 10, 7, 255), width=8)
    d.line((x - 2, 0, x - 2, ART_H), fill=(140, 102, 70, 255), width=3)
    for back in (16, 40):
        _stitches(img, [(x - back, 0), (x - back, ART_H)])


def _band(img, rng, low, high):
    """Another strip of leather: a little darker, black under its edge, sewn on along it."""
    top, bottom = ART_H - high * PX, ART_H - low * PX
    strip = leather((ART_W, round(bottom - top)), rng, (138, 92, 61), (94, 61, 41))
    img.paste(strip, (0, round(top)))
    d = ImageDraw.Draw(img)
    edge, inwards = (top, 1) if low == 0.0 else (bottom, -1)
    d.line((0, edge - inwards * 5, ART_W, edge - inwards * 5), fill=(18, 11, 8, 255), width=9)
    d.line((0, edge + inwards * 2, ART_W, edge + inwards * 2), fill=(142, 104, 72, 255), width=3)
    _stitches(img, [(0, edge + inwards * 14), (ART_W, edge + inwards * 14)])
    x, _ = at(SEAM + 118, 0) # where its ends meet
    d.line((x, top, x, bottom), fill=(18, 11, 8, 255), width=5)


def _wear(img, rng):
    """Rubbed pale and thin along the mouth and the edge of the closed end, and scratched all over."""
    size = img.size
    edge = rows(size, lambda z: max(1 - z / 0.06, 1 - (HEIGHT - z) / 0.09))
    img.paste((196, 148, 102, 255), (0, 0), ImageChops.multiply(edge, over(clouds(size, rng, (90, 24)), 60, 2.0)))
    d = ImageDraw.Draw(img)
    for _ in range(60):
        x, y = rng.uniform(0, ART_W), rng.uniform(0, ART_H)
        a, run = rng.gauss(0.3, 0.6), rng.uniform(8, 60)
        d.line((x, y, x + math.cos(a) * run, y - math.sin(a) * run), fill=rng.choice(((138, 100, 68, 255), (34, 21, 14, 255), (34, 21, 14, 255))), width=rng.choice((1, 1, 2)))


def round_end(rng, inside):
    """A disc of leather seen flat: the closed end. Someone has put a cigarette out on it."""
    n = 368
    img = leather((n, n), rng, *(((82, 56, 39), (46, 30, 21)) if inside else ((150, 101, 67), (100, 66, 44)))).convert("RGBA")
    c = n / 2
    if not inside:
        d = ImageDraw.Draw(img)
        for r, color in ((15, (34, 21, 14, 255)), (9, (10, 6, 5, 255))):
            d.ellipse((c + 62 - r, c - 48 - r, c + 62 + r, c - 48 + r), fill=color)
        for _ in range(22):
            x, y, a = rng.uniform(50, n - 50), rng.uniform(50, n - 50), rng.uniform(0, 3)
            d.line((x, y, x + 55 * math.cos(a), y + 55 * math.sin(a)), fill=rng.choice(((140, 102, 70, 255), (32, 20, 13, 255))), width=2)
    ring = Image.new("L", (n, n), 255)
    ImageDraw.Draw(ring).ellipse((22, 22, n - 22, n - 22), fill=0)
    img.paste((14, 9, 6, 255), (0, 0), ring.filter(ImageFilter.GaussianBlur(10)))
    return img.convert("RGB")


def lining(rng):
    """The wall inside: rough side out, scratched by dice, black towards the bottom."""
    w, h = 512, 368
    img = leather((w, h), rng, (116, 82, 57), (68, 46, 32)).convert("RGBA")
    d = ImageDraw.Draw(img)
    for _ in range(120):
        x, y = rng.uniform(0, w), rng.uniform(0, h)
        d.line((x, y, x + rng.uniform(-26, 26), y + rng.uniform(-30, 30)), fill=rng.choice(((146, 108, 76, 255), (32, 21, 14, 255))), width=2)
    x = (SEAM + 180) / 360 * w
    d.line((x, 0, x + 9, h), fill=(12, 8, 6, 255), width=9)
    deep = Image.new("L", (w, h), 0)
    dd = ImageDraw.Draw(deep)
    for y in range(h):  # the mouth is at the bottom
        dd.line((0, y, w, y), fill=int(200 * min(1.0, max(0.0, 1.0 - y / h * 1.35))))
    img.paste((10, 6, 5, 255), (0, 0), deep)
    return img.convert("RGB")


def cup(path):
    rng = random.Random(41)
    img = Image.new("RGB", (CUP, CUP), (60, 40, 28))
    wall = outside(rng)
    for i in range(2):
        half = wall.crop((i * ART_W // 2, 0, (i + 1) * ART_W // 2, ART_H))
        img.paste(half.resize((CUP, HALF_H), Image.BOX), (0, i * HALF_H))
    for box, art in ((INSIDE, lining(rng)), (END, round_end(rng, False)), (FLOOR, round_end(rng, True))):
        img.paste(art.resize((box[2] - box[0], box[3] - box[1]), Image.BOX), box[:2])
    img.save(path)


# --- Bone -----------------------------------------------------------------------------------------------------------

FACE = 336  # four times a tile
INK = (20, 11, 8, 255)
SPOTS = {2: [(-1, -1), (1, 1)], 3: [(-1, -1), (0, 0), (1, 1)], 4: [(-1, -1), (1, -1), (-1, 1), (1, 1)],
         5: [(-1, -1), (1, -1), (0, 0), (-1, 1), (1, 1)], 6: [(-1, -1), (1, -1), (-1, 0), (1, 0), (-1, 1), (1, 1)]}


def bone(size, rng):
    img = Image.new("RGB", size, (164, 138, 92))
    tint(img, (116, 88, 52), over(clouds(size, rng, (4, 4)), 105, 1.5))
    tint(img, (190, 168, 122), scaled(over(clouds(size, rng, (7, 7)), 150, 2.4), 0.7))
    return img.convert("RGBA")


def face(value, rng):
    img = bone((FACE, FACE), rng)
    d = ImageDraw.Draw(img)
    c = FACE / 2
    for _ in range(9):  # the grain of the bone
        x, y = rng.uniform(0, FACE), rng.uniform(0, FACE)
        d.line((x, y, x + rng.uniform(-16, 16), y + rng.uniform(20, 70)), fill=(112, 84, 52, 255), width=4)
    # Black where fingers don't rub it: along the edges.
    edge = Image.new("L", (FACE, FACE), 255)
    ImageDraw.Draw(edge).rounded_rectangle((20, 20, FACE - 20, FACE - 20), 46, fill=0)
    edge = ImageChops.multiply(edge.filter(ImageFilter.GaussianBlur(11)), over(clouds((FACE, FACE), rng, (9, 9)), -60, 1.1))
    img.paste((62, 42, 25, 255), (0, 0), edge)
    d = ImageDraw.Draw(img)
    if value == 1:
        skull(d, c + 3, c - 12, 196, (206, 186, 144, 255), INK, 2)
    for sx, sy in SPOTS.get(value, []):
        x, y = c + sx * 82 + rng.uniform(-9, 9), c + sy * 86 + rng.uniform(-7, 7)
        r = rng.uniform(27, 31) if value == 6 else rng.uniform(31, 37)
        d.ellipse((x - r - 5, y - r - 3, x + r + 7, y + r + 9), fill=(214, 196, 156, 255))  # the lip catches the light
        blob = [(x + (r + rng.uniform(-4, 4)) * math.cos(k * math.tau / 9), y + (r + rng.uniform(-4, 4)) * math.sin(k * math.tau / 9)) for k in range(9)]
        d.polygon(blob, fill=INK)
    if value in (2, 4, 6):  # hairline cracks
        x, y = rng.choice(((8, rng.uniform(60, 270)), (rng.uniform(60, 270), 8)))
        for _ in range(6):
            nx, ny = x + rng.uniform(6, 26), y + rng.uniform(0, 26)
            d.line((x, y, nx, ny), fill=(70, 46, 28, 255), width=5)
            x, y = nx, ny
    return img.convert("RGB")


def dice(path):
    rng = random.Random(13)
    img = Image.new("RGB", (BONE, BONE), (150, 122, 80))
    chips = bone((CHIPS[2], CHIPS[3] - CHIPS[1]), rng)
    speckle(chips, rng, 900, [(92, 66, 40, 255), (214, 198, 160, 255), (120, 92, 58, 255)], (0, 1))
    img.paste(chips.convert("RGB"), CHIPS[:2])
    for value, (col, row) in TILES.items():
        img.paste(face(value, rng).resize((TILE, TILE), Image.BOX), (col * (TILE + 2), row * (TILE + 2)))
    img.save(path)


if __name__ == "__main__":
    os.makedirs(sys.argv[1], exist_ok=True)
    cup(os.path.join(sys.argv[1], "dice_cup.png"))
    dice(os.path.join(sys.argv[1], "dice_bone.png"))
