"""Textures for Liar's Deck: seven pictures of a card (the six faces and the back) and a blank one. What a card
measures is here too, so what's painted lands on what's modelled (cards_model.py reads it; it has no Pillow).

usage: python assets/src/cards_textures.py <out-dir>
Writes cards.png. Deterministic (fixed seeds).

Everyone at the table has to tell an ace from a king across it, and the game leaves 8 levels per channel and hardly
any colour: big letters, solid shapes, no fine print. There's only one back, with all its wear painted in: if two
cards looked different from behind, someone would learn to read them.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
try:
    from PIL import Image, ImageChops, ImageDraw, ImageFilter
    from dice_textures import clouds, over, scaled, tint
    from texkit import font, speckle
except ImportError:
    pass  # inside Blender

# --- The card, in units of the game (a beer can is 1.2 wide). A little big for a card, to be read from a seat.
WIDTH, HEIGHT = 1.15, 1.61
CORNER = 0.09

# --- Where things are in cards.png: eight cards, four across. New ones go at the end: a card's place in the list is
# --- its seed.
SHEET = (1024, 512)
TILE = (160, 224)
GAP = 2
TILES = {"ace": (0, 0), "king": (1, 0), "queen": (2, 0), "joker": (0, 1), "back": (1, 1), "blank": (2, 1),
         "chaos": (3, 0), "master": (3, 1)}
EDGE = (0, 456, 512, 512)  # the paper seen from the side


def box(name):
    col, row = TILES[name]
    x, y = col * (TILE[0] + GAP), row * (TILE[1] + GAP)
    return (x, y, x + TILE[0], y + TILE[1])


# --- Painting, four times as big --------------------------------------------------------------------------------

K = 4
W, H = TILE[0] * K, TILE[1] * K
PAPER, STAIN, SHINE = (176, 154, 110), (112, 86, 54), (198, 178, 134)
INK, RED, PALE = (22, 14, 11), (122, 22, 16), (192, 172, 128)


def paper(rng, size=(W, H)):
    img = Image.new("RGB", size, PAPER)
    tint(img, STAIN, scaled(over(clouds(size, rng, (4, 5)), 95, 1.5), 0.75))
    tint(img, SHINE, scaled(over(clouds(size, rng, (6, 8)), 150, 2.2), 0.6))
    tint(img, (142, 118, 80), scaled(over(clouds(size, rng, (70, 98)), 140, 1.8), 0.4))
    return img


def grime(img, rng, strong=1.0):
    """Dark around the edges, where years of thumbs have been, and worst at the corners."""
    mask = Image.new("L", (W, H), 255)
    ImageDraw.Draw(mask).rounded_rectangle((34, 34, W - 34, H - 34), 90, fill=0)
    mask = mask.filter(ImageFilter.GaussianBlur(22))
    mask = ImageChops.multiply(mask, over(clouds((W, H), rng, (9, 12)), -40, 1.1))
    mask = ImageChops.multiply(mask, over(clouds((W, H), rng, (110, 154)), 20, 1.6))
    tint(img, (58, 40, 26), scaled(mask, 0.85 * strong))


def worn(ink, rng, holes=0.85):
    """The ink's mask, with what's been rubbed off taken out of it."""
    gone = over(clouds(ink.size, rng, (64, 90)), 178, 5.0)
    patches = over(clouds(ink.size, rng, (5, 7)), 110, 1.6)
    return ImageChops.subtract(ink, scaled(ImageChops.multiply(gone, patches), holes))


def crease(img, points, rng):
    """Folded there once: the ink has broken off along it."""
    d = ImageDraw.Draw(img)
    x, y = points[0]
    for nx, ny in points[1:]:
        steps = max(2, int(math.hypot(nx - x, ny - y) / 18))
        last = (x, y)
        for i in range(1, steps + 1):
            p = (x + (nx - x) * i / steps + rng.uniform(-3, 3), y + (ny - y) * i / steps + rng.uniform(-3, 3))
            d.line((*last, *p), fill=(208, 190, 148), width=rng.choice((4, 5, 7)))
            d.line((last[0] + 5, last[1] + 5, p[0] + 5, p[1] + 5), fill=(84, 60, 38), width=3)
            last = p
        x, y = nx, ny


class Print:
    """Black and red ink on paper. Shapes go onto one of two plates; the paper shows wherever a shape is PALE."""

    def __init__(self):
        self.black = Image.new("L", (W, H), 0)
        self.red = Image.new("L", (W, H), 0)
        self.b = ImageDraw.Draw(self.black)
        self.r = ImageDraw.Draw(self.red)

    def poly(self, points, ink="black"):
        self._each(ink, lambda d, v: d.polygon(points, fill=v))

    def oval(self, x, y, rx, ry, ink="black"):
        self._each(ink, lambda d, v: d.ellipse((x - rx, y - ry, x + rx, y + ry), fill=v))

    def line(self, points, width, ink="black"):
        def draw(d, v):
            d.line(points, fill=v, width=width, joint="curve")
            for x, y in points:
                d.ellipse((x - width / 2, y - width / 2, x + width / 2, y + width / 2), fill=v)
        self._each(ink, draw)

    def text(self, xy, words, fnt, ink="black"):
        self._each(ink, lambda d, v: d.text(xy, words, font=fnt, fill=v, anchor="mm"))

    def _each(self, ink, draw):
        draw(self.b, 255 if ink == "black" else 0)
        draw(self.r, 255 if ink == "red" else 0)

    def figure(self, draw, size, x, y):
        """The picture in the middle: drawn as if it had the card to itself, then made `size` as big, around x, y."""
        alone = Print()
        draw(alone)
        for mine, theirs in ((self.black, alone.black), (self.red, alone.red)):
            small = theirs.resize((round(W * size), round(H * size)), Image.BICUBIC)
            mine.paste(small, (round(x - W * size / 2), round(y - H * size / 2)))

    def twice(self):
        """What's in the top left corner also stands on its head in the bottom right one."""
        for plate in (self.black, self.red):
            corner = Image.new("L", (W, H), 0)
            corner.paste(plate.crop((0, 0, CORNER_W, CORNER_H)).rotate(180), (W - CORNER_W, H - CORNER_H))
            plate.paste(ImageChops.lighter(plate, corner))

    def onto(self, img, rng):
        tint(img, RED, worn(self.red, rng))
        tint(img, INK, worn(self.black, rng))


CORNER_W, CORNER_H = 172, 330


def index(p, letter, ink):
    """Big enough to read in a fan, where the corner is all you see."""
    p.text((88, 104), letter, font("georgiab.ttf", 178), ink)


def spade(p, x, y, r, ink="black"):
    """r: half its width."""
    p.oval(x - r * 0.5, y + r * 0.28, r * 0.52, r * 0.5, ink)
    p.oval(x + r * 0.5, y + r * 0.28, r * 0.52, r * 0.5, ink)
    p.poly([(x, y - r * 1.12), (x - r * 0.99, y + r * 0.13), (x - r * 0.5, y + r * 0.5), (x + r * 0.5, y + r * 0.5), (x + r * 0.99, y + r * 0.13)], ink)
    p.poly([(x - r * 0.1, y + r * 0.3), (x + r * 0.1, y + r * 0.3), (x + r * 0.4, y + r * 1.12), (x - r * 0.4, y + r * 1.12)], ink)


def crown(p, x, y, r, ink="black"):
    p.poly([(x - r, y + r * 0.6), (x - r * 1.1, y - r * 0.55), (x - r * 0.5, y + r * 0.02), (x, y - r * 0.85), (x + r * 0.5, y + r * 0.02),
            (x + r * 1.1, y - r * 0.55), (x + r, y + r * 0.6)], ink)


def skull(p, x, y, r, jaw=1.0, grin=False, ink="black", bone="pale"):
    """r: half its width. A solid shape outlined in ink, then its holes."""
    for grow, color in ((r * 0.09 + 3, ink), (0, bone)):
        p.oval(x, y - r * 0.2, r + grow, r * 0.98 + grow, color)
        p.poly([(x - r * 0.72 - grow, y + r * 0.3), (x + r * 0.72 + grow, y + r * 0.3), (x + r * 0.55 + grow, y + r * (0.72 + 0.55 * jaw) + grow),
                (x - r * 0.55 - grow, y + r * (0.72 + 0.55 * jaw) + grow)], color)
    for side in (-1, 1):
        ex = x + side * r * 0.42
        p.poly([(ex - r * 0.3, y - r * 0.3 + side * r * 0.04), (ex + r * 0.3, y - r * 0.3 - side * r * 0.04), (ex + r * 0.27, y + r * 0.12), (ex, y + r * 0.27), (ex - r * 0.27, y + r * 0.12)], ink)
        p.poly([(x + side * r * 0.98, y + r * 0.1), (x + side * r * 0.66, y + r * 0.42), (x + side * r * 0.72, y + r * 0.62), (x + side * r * 1.02, y + r * 0.36)], ink)  # under the cheekbone
    p.poly([(x, y + r * 0.2), (x - r * 0.16, y + r * 0.52), (x + r * 0.16, y + r * 0.52)], ink)
    low, high = y + r * (0.72 + 0.42 * jaw), y + r * 0.7
    if grin:  # up to its cheeks
        p.poly([(x - r * 0.68, y + r * 0.5), (x - r * 0.3, y + r * 0.68), (x + r * 0.3, y + r * 0.68), (x + r * 0.68, y + r * 0.5), (x + r * 0.42, low), (x - r * 0.42, low)], ink)
        for i in range(6):
            t = (i - 2.5) / 2.5
            tx = x + t * r * 0.5
            p.poly([(tx - r * 0.07, high + r * 0.06 - abs(t) * r * 0.08), (tx + r * 0.07, high + r * 0.06 - abs(t) * r * 0.08), (tx + r * 0.06, low - r * 0.07 - abs(t) * r * 0.1), (tx - r * 0.06, low - r * 0.07 - abs(t) * r * 0.1)], bone)
        return
    for i in range(4):
        tx = x + (i - 1.5) * r * 0.25
        p.line([(tx, high), (tx, low)], max(5, round(r * 0.07)), ink)


def frame(p):
    """A line around the picture, broken by the corners."""
    left, top, right, bottom = 34, 34, W - 34, H - 34
    for a, b in (((172, top), (right - 24, top)), ((right, top + 24), (right, bottom - 210)), ((left + 24, bottom), (right - 138, bottom)), ((left, 210), (left, bottom - 24))):
        p.line([a, b], 7)
    p.line([(right - 24, top), (right, top + 24)], 7)
    p.line([(left, bottom - 24), (left + 24, bottom)], 7)


# --- The faces. x and y of the middle: MX, MY ------------------------------------------------------------

MX, MY = W / 2, H / 2


def ace(p):
    index(p, "A", "black")
    spade(p, 88, 246, 46)
    p.twice()
    spade(p, MX, MY - 10, 236)
    skull(p, MX, MY + 32, 104)


def king(p):
    p.figure(king_himself, 0.76, MX + 4, MY + 2)
    index(p, "K", "red")
    crown(p, 88, 246, 46, "red")
    p.twice()


def king_himself(p):
    # His cloak, up to a high collar, with the fur's black tails on it.
    p.poly([(MX - 238, 846), (MX - 214, 640), (MX - 120, 566), (MX, 610), (MX + 120, 566), (MX + 214, 640), (MX + 238, 846)])
    p.poly([(MX - 206, 846), (MX - 186, 662), (MX - 116, 604), (MX, 660), (MX + 116, 604), (MX + 186, 662), (MX + 206, 846)], "red")
    p.poly([(MX - 66, 846), (MX - 92, 640), (MX, 690), (MX + 92, 640), (MX + 66, 846)], "pale")
    for dx, dy in ((-44, 712), (34, 732), (-22, 776), (30, 812)):
        p.poly([(MX + dx, dy - 22), (MX + dx - 9, dy + 12), (MX + dx + 9, dy + 12)])
    skull(p, MX, 470, 126)
    # A beard, in three locks, and a crown that's too big for him.
    for dx, drop in ((-62, 60), (0, 104), (62, 60)):
        p.poly([(MX + dx - 40, 596), (MX + dx + 40, 596), (MX + dx, 640 + drop)])
    p.poly([(MX - 168, 392), (MX - 186, 176), (MX - 92, 280), (MX, 130), (MX + 92, 280), (MX + 186, 176), (MX + 168, 392)])
    p.poly([(MX - 144, 344), (MX - 156, 236), (MX - 88, 314), (MX, 184), (MX + 88, 314), (MX + 156, 236), (MX + 144, 344)], "red")
    p.poly([(MX - 150, 378), (MX - 146, 352), (MX + 146, 352), (MX + 150, 378)], "pale")
    for x, y in ((MX - 186, 166), (MX, 118), (MX + 186, 166)):
        p.oval(x, y, 24, 24)
    for dx in (-96, 0, 96):
        p.oval(MX + dx, 365, 11, 9)


def queen(p):
    p.figure(queen_herself, 0.84, MX, MY - 6)
    index(p, "Q", "red")
    rose(p, 88, 246, 42)
    p.twice()


def queen_herself(p):
    # Hair down to her shoulders, and a dark dress with bare collarbones over it.
    p.poly([(MX - 60, 262), (MX + 60, 262), (MX + 156, 336), (MX + 186, 470), (MX + 176, 640), (MX + 206, 730), (MX + 118, 786), (MX - 118, 786), (MX - 206, 730), (MX - 176, 640), (MX - 186, 470), (MX - 156, 336)])
    p.poly([(MX - 34, 600), (MX + 34, 600), (MX + 40, 676), (MX + 150, 716), (MX + 120, 770), (MX, 800), (MX - 120, 770), (MX - 150, 716), (MX - 40, 676)], "pale")
    for side in (-1, 1):
        p.line([(MX + side * 14, 712), (MX + side * 74, 716), (MX + side * 128, 734)], 9)
    p.poly([(MX - 176, 846), (MX - 150, 742), (MX - 62, 792), (MX, 768), (MX + 62, 792), (MX + 118, 760), (MX + 112, 846)], "red")
    skull(p, MX, 474, 102, 0.8)
    for side in (-1, 1):  # locks over her temples, and long ones down the sides
        p.poly([(MX, 344), (MX + side * 60, 350), (MX + side * 116, 420), (MX + side * 124, 560), (MX + side * 92, 470), (MX + side * 62, 404)])
        p.line([(MX + side * 146, 420), (MX + side * 158, 520), (MX + side * 142, 610), (MX + side * 164, 700)], 7, "pale")
    # Pearls on a thin band, the biggest one in the middle.
    p.line([(MX - 132, 330), (MX - 70, 292), (MX, 280), (MX + 70, 292), (MX + 132, 330)], 16, "red")
    for dx, y, r in ((-140, 306, 20), (-78, 252, 24), (0, 226, 33), (78, 252, 24), (140, 306, 20)):
        p.oval(MX + dx, y, r + 8, r + 8)
        p.oval(MX + dx, y, r - 1, r - 1, "pale")
    rose(p, MX + 136, 404, 56)


def rose(p, x, y, r):
    for i in range(6):
        a = i * math.tau / 6 + 0.3
        p.oval(x + math.cos(a) * r * 0.52, y + math.sin(a) * r * 0.52, r * 0.56, r * 0.56)
    for i in range(6):
        a = i * math.tau / 6 + 0.3
        p.oval(x + math.cos(a) * r * 0.5, y + math.sin(a) * r * 0.5, r * 0.42, r * 0.42, "red")
    p.oval(x, y, r * 0.42, r * 0.42)
    p.oval(x, y, r * 0.26, r * 0.26, "red")


def joker(p):
    p.figure(joker_himself, 0.82, MX + 6, MY + 34)
    letters = font("georgiab.ttf", 74)
    for i, c in enumerate("JOKER"):
        p.text((76, 78 + i * 62), c, letters)
    for plate in (p.black, p.red):
        plate.paste(plate.crop((0, 0, 118, 372)).rotate(180), (W - 118, H - 372))


def joker_himself(p):
    # A ruff, then the cap: three horns with a bell on each.
    for i in range(7):
        x = MX + (i - 3) * 62
        y = 694 + abs(i - 3) * -12
        p.poly([(MX + (i - 3) * 22, 590), (x - 40, y), (x, y + 62), (x + 40, y)])
        p.poly([(MX + (i - 3) * 22, 610), (x - 24, y - 2), (x, y + 34), (x + 24, y - 2)], "red" if i % 2 else "pale")
    horns = [([(MX - 118, 446), (MX - 150, 330), (MX - 196, 300), (MX - 216, 372), (MX - 206, 236), (MX - 120, 192), (MX - 20, 300), (MX, 446)], "black", (MX - 216, 396)),
             ([(MX + 118, 446), (MX + 150, 330), (MX + 196, 300), (MX + 216, 372), (MX + 206, 236), (MX + 120, 192), (MX + 20, 300), (MX, 446)], "red", (MX + 216, 396)),
             ([(MX - 84, 400), (MX - 74, 260), (MX - 20, 150), (MX + 78, 96), (MX + 40, 190), (MX + 80, 270), (MX + 84, 400)], "both", (MX + 92, 82))]
    for shape, ink, bell in horns:
        p.poly(shape)
        if ink != "black":
            cx, cy = sum(x for x, _ in shape) / len(shape), sum(y for _, y in shape) / len(shape)
            inner = [(cx + (x - cx) * 0.86, cy + (y - cy) * 0.86) for x, y in shape]
            p.poly(inner, "red" if ink == "red" else "pale")
            if ink == "both":
                p.poly([(x, y) for x, y in inner if x <= cx + 30] + [(cx + 6, cy)])
        p.oval(*bell, 31, 31)
        p.oval(*bell, 21, 21, "pale")
        p.line([(bell[0] - 12, bell[1] + 4), (bell[0] + 12, bell[1] + 4)], 7)
    skull(p, MX, 498, 122, 1.0, True)
    p.poly([(MX - 134, 436), (MX - 126, 384), (MX, 356), (MX + 126, 384), (MX + 134, 436), (MX, 404)])


def placed(x, y, size=1.0, angle=0.0, flip=False):
    """For a shape that's drawn around its own middle: puts its points at x, y, turned clockwise (degrees). `flip`:
    upside down first."""
    cos, sin = math.cos(math.radians(angle)) * size, math.sin(math.radians(angle)) * size
    return lambda points: [(x + a * cos - (-b if flip else b) * sin, y + a * sin + (-b if flip else b) * cos) for a, b in points]


def round_(x, y, rx, ry):
    return [(x + math.cos(i * math.tau / 32) * rx, y + math.sin(i * math.tau / 32) * ry) for i in range(32)]


def revolver(p, at, grip="red"):
    """From the side, pointing right, the middle of its muzzle at 0, 0: 410 long, 280 high."""
    p.poly(at(round_(-46, -24, 24, 19)))  # the front sight, half a coin
    p.poly(at([(0, -29), (0, 29), (-18, 29), (-18, 25), (-170, 29), (-170, -29), (-18, -25), (-18, -29)]))
    p.poly(at([(-40, 20), (-40, 42), (-54, 50), (-170, 50), (-170, 20)]))  # the rod under the barrel
    p.poly(at(round_(-268, 74, 48, 46)))  # the trigger guard
    p.poly(at(round_(-268, 74, 29, 27)), "pale")
    p.poly(at([(-262, 40), (-248, 40), (-262, 90), (-276, 86)]))
    p.poly(at([(-150, -44), (-318, -44), (-342, -8), (-330, 60), (-150, 60)]))
    p.poly(at([(-172, -34), (-184, -48), (-266, -48), (-278, -34), (-278, 56), (-266, 70), (-184, 70), (-172, 56)]))
    for y in (-14, 34):  # the cylinder's flutes
        p.poly(at([(-174, y - 8), (-238, y - 8), (-250, y), (-238, y + 8), (-174, y + 8)]), "pale")
    p.poly(at([(-292, -36), (-318, -84), (-352, -96), (-350, -78), (-336, -68), (-334, -16)]))  # the hammer
    p.poly(at([(-296, 20), (-338, -22), (-362, 6), (-372, 60), (-410, 160), (-394, 186), (-340, 188), (-326, 160), (-318, 96), (-296, 60)]))
    p.poly(at([(-322, 34), (-346, 18), (-358, 64), (-392, 156), (-386, 170), (-350, 172), (-342, 156), (-334, 92)]), grip)
    p.poly(at([(-26, -15), (-26, -6), (-146, -8), (-146, -17)]), "pale")


def bone(p, points, width):
    """A finger, or a piece of one."""
    p.line(points, width + 14)
    p.line(points, width, "pale")


def down_the_side(p, word, top, step, ink, tilt=None):
    """A name instead of an index, in the top left corner. `tilt`: how crooked each of its letters stands."""
    for i, c in enumerate(word):
        one = Image.new("L", (120, 120), 0)
        ImageDraw.Draw(one).text((60, 60), c, font=font("georgiab.ttf", 80), fill=255, anchor="mm", stroke_width=2 if ink == "red" else 0)
        if c == "M":  # no wider than the others
            one = one.resize((98, 120), Image.BICUBIC)
        if tilt:
            one = one.rotate(tilt[i], Image.BICUBIC)
        for plate, on in ((p.black, ink == "black"), (p.red, ink == "red")):
            plate.paste(255 if on else 0, (round(76 - one.width / 2), top + i * step - 60), one)


def turned(p, w, h):
    """What's in the top left corner, on its head in the bottom right one, in place of what's there."""
    for plate in (p.black, p.red):
        plate.paste(plate.crop((0, 0, w, h)).rotate(180), (W - w, H - h))


def chaos(p):
    x, y = MX, MY - 4
    # Everybody's shots at once, and everybody: from all sides but the two corners with its name.
    burst = []
    for i in range(32):
        a, r = math.radians(i * 11.25 + 4), (238, 150, 196, 142)[i % 4]
        burst.append((x + math.cos(a) * r, y + math.sin(a) * r * 1.1))
    p.poly(burst, "red")
    for a, far in ((-92, 196), (-46, 216), (-3, 174), (88, 196), (134, 196), (177, 174)):
        cos, sin = math.cos(math.radians(a)), math.sin(math.radians(a))
        revolver(p, placed(x + cos * far, y + sin * far, 0.94, a + 180, abs(a) < 90), "black")
    screaming(p, x, y - 20, 106)
    # Nothing of them outside the frame.
    p.poly([(0, 0), (W, 0), (W, 58), (W - 34, 58), (W - 58, 34), (34, 34), (34, H), (0, H)], "pale")
    p.poly([(W, H), (0, H), (0, H - 58), (34, H - 58), (58, H - 34), (W - 34, H - 34), (W - 34, 0), (W, 0)], "pale")
    frame(p)
    down_the_side(p, "CHAOS", 82, 66, "red", (9, -8, 12, -10, 9))
    turned(p, 122, 384)


def screaming(p, x, y, r):
    """A skull that's been shot through: in at the forehead, out at the back."""
    skull(p, x, y, r, 1.5)
    top, low = y + r * 0.62, y + r * 1.4
    p.poly([(x - r * 0.52, top), (x + r * 0.52, top), (x + r * 0.42, low), (x - r * 0.42, low)])
    for i in range(4):
        t = (i - 1.5) * r * 0.24
        p.poly([(x + t - r * 0.1, top), (x + t + r * 0.1, top), (x + t + r * 0.08, top + r * 0.2), (x + t - r * 0.08, top + r * 0.2)], "pale")
        t *= 0.86
        p.poly([(x + t - r * 0.08, low), (x + t + r * 0.08, low), (x + t + r * 0.07, low - r * 0.16), (x + t - r * 0.07, low - r * 0.16)], "pale")
    # A piece of it is gone, and on its way.
    gone = [(0.34, -1.24), (0.42, -0.96), (0.62, -0.92), (0.66, -0.68), (0.88, -0.6), (1.16, -0.62), (0.98, -1.1), (0.6, -1.3)]
    p.poly([(x + a * r, y + b * r) for a, b in gone], "red")
    p.line([(x + a * r, y + b * r) for a, b in gone[:5]], 13)
    for piece in ([(0.78, -1.16), (1.06, -1.22), (1.12, -0.92), (0.9, -0.86)], [(1.2, -0.76), (1.36, -0.84), (1.36, -0.64)]):
        points = [(x + a * r, y + b * r) for a, b in piece]
        p.line(points + points[:1], 16)
        p.poly(points, "pale")
    hx, hy = x - r * 0.3, y - r * 0.7
    for crack in ([(0, 0), (0.24, 0.1), (0.36, -0.06), (0.66, 0.06), (0.92, -0.04)], [(0, 0), (-0.2, -0.16), (-0.24, -0.34), (-0.4, -0.4)],
                  [(0, 0), (0.1, -0.24), (0.02, -0.36), (0.12, -0.5)], [(0, 0), (-0.26, 0.08), (-0.4, 0.02), (-0.62, 0.16)], [(0, 0), (0.12, 0.24), (0.24, 0.36), (0.24, 0.6)]):
        p.line([(hx + a * r, hy + b * r) for a, b in crack], 8)
    p.poly([(hx + math.cos(i * math.tau / 9) * r * (0.2, 0.16)[i % 2], hy + math.sin(i * math.tau / 9) * r * (0.2, 0.16)[i % 2]) for i in range(9)])


def master(p):
    skull(p, 342, 434, 104)
    top_hat(p, placed(338, 360, 1.0, 11))
    # The hand comes in from the left, out of a black sleeve with a red cuff.
    gun = placed(502, 650, 0.92)
    p.poly([(34, 672), (120, 668), (140, 814), (34, 836)])
    p.poly([(88, 684), (108, 683), (124, 802), (100, 807)], "red")
    revolver(p, gun)
    bone(p, gun([(-312, 28), (-262, 62)]), 17)
    for y in (66, 100, 134):
        bone(p, gun([(-390 - (y - 66) * 0.3, y), (-326 - (y - 66) * 0.3, y + 4)]), 19)
    p.poly([(34, 34), (118, 34), (118, 430), (34, 430)])
    down_the_side(p, "MASTER", 78, 62, "pale")
    turned(p, 118, 430)


def top_hat(p, at):
    """Its brim's middle at 0, 0, and lower at one side than the other."""
    p.poly(at([(-108, 0), (-126, -232), (-60, -246), (60, -246), (126, -232), (108, 0)]))
    p.poly(at([(-111, -28), (-115, -78), (115, -78), (111, -28)]), "red")
    p.poly(at([(-186, -26), (-150, -10), (150, -10), (186, -26), (176, 10), (110, 28), (-110, 28), (-176, 10)]))


def back(rng):
    """Dark, a lattice, and a cylinder in the middle: six chambers, one of them loaded."""
    img = paper(rng)
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((40, 40, W - 40, H - 40), 30, fill=(74, 24, 18))
    field = Image.new("RGB", (W, H), (74, 24, 18))
    f = ImageDraw.Draw(field)
    step = 74
    for i in range(-20, 40):
        for sign in (1, -1):
            x = i * step + (MX % step)
            f.line((x, 0, x + sign * H * 0.714, H), fill=(158, 128, 88), width=9)
    for row in range(-1, 26):
        for col in range(-1, 12):
            x, y = MX + (col - 5 + (row % 2) * 0.5) * step, MY + (row - 12) * step * 0.7
            f.ellipse((x - 9, y - 9, x + 9, y + 9), fill=(30, 12, 10))
    mask = Image.new("L", (W, H), 0)
    ImageDraw.Draw(mask).rounded_rectangle((66, 66, W - 66, H - 66), 16, fill=255)
    img.paste(field, (0, 0), mask)
    d.rounded_rectangle((62, 62, W - 62, H - 62), 18, outline=(172, 144, 100), width=9)
    r = 176
    d.ellipse((MX - r - 26, MY - r - 26, MX + r + 26, MY + r + 26), fill=(30, 12, 10))
    d.ellipse((MX - r - 8, MY - r - 8, MX + r + 8, MY + r + 8), fill=(172, 144, 100))
    d.ellipse((MX - r + 10, MY - r + 10, MX + r - 10, MY + r - 10), fill=(92, 34, 25))
    for i in range(6):
        a = i * math.tau / 6 - math.pi / 2
        x, y = MX + math.cos(a) * 104, MY + math.sin(a) * 104
        d.ellipse((x - 44, y - 44, x + 44, y + 44), fill=(22, 10, 8))
        if i == 0:
            d.ellipse((x - 34, y - 34, x + 34, y + 34), fill=(190, 162, 110))
            d.ellipse((x - 14, y - 14, x + 14, y + 14), fill=(60, 36, 22))
        a += math.tau / 12
        x, y = MX + math.cos(a) * 172, MY + math.sin(a) * 172
        d.ellipse((x - 24, y - 24, x + 24, y + 24), fill=(30, 12, 10))
    d.ellipse((MX - 25, MY - 25, MX + 25, MY + 25), fill=(172, 144, 100))
    d.ellipse((MX - 11, MY - 11, MX + 11, MY + 11), fill=(22, 10, 8))
    # Rubbed down to the paper, most of all where it's held.
    rub = ImageChops.multiply(over(clouds((W, H), rng, (80, 112)), 165, 4.5), over(clouds((W, H), rng, (4, 5)), 90, 1.8))
    tint(img, (150, 122, 84), scaled(rub, 0.8))
    crease(img, [(W - 6, 250), (W - 150, 6)], rng)
    crease(img, [(0, H - 160), (118, H)], rng)
    grime(img, rng, 1.1)
    return img


def ring(img, rng, x, y, r):
    """Someone's glass stood on it."""
    layer = Image.new("L", (W, H), 0)
    ImageDraw.Draw(layer).ellipse((x - r, y - r, x + r, y + r), outline=255, width=17)
    layer = ImageChops.multiply(layer.filter(ImageFilter.GaussianBlur(4)), over(clouds((W, H), rng, (8, 11)), 30, 1.2))
    tint(img, (84, 54, 32), scaled(layer, 0.8))


def burn(img, rng, x, y, r):
    """And someone's cigarette."""
    d = ImageDraw.Draw(img)
    for size, color in ((1.7, (120, 88, 54)), (1.35, (62, 40, 24)), (1.0, (18, 11, 9))):
        blob = [(x + math.cos(k * math.tau / 11) * r * size * rng.uniform(0.86, 1.12), y + math.sin(k * math.tau / 11) * r * size * rng.uniform(0.86, 1.12)) for k in range(11)]
        d.polygon(blob, fill=color)


def blood(img, rng, x, y, count, spread):
    d = ImageDraw.Draw(img)
    for _ in range(count):
        a, far = rng.uniform(0, math.tau), abs(rng.gauss(0, spread))
        r = max(3.0, rng.uniform(7, 19) * (1 - far / spread / 4))
        px, py = x + math.cos(a) * far, y + math.sin(a) * far
        d.ellipse((px - r, py - r, px + r, py + r * rng.uniform(1.0, 1.5)), fill=rng.choice(((74, 14, 10), (92, 18, 12))))


def front(name, rng):
    img = paper(rng)
    if name == "king":
        ring(img, rng, 452, 640, 150)
    if name == "master":
        ring(img, rng, 318, 850, 128)
    if name != "blank":
        p = Print()
        frame(p)
        {"ace": ace, "king": king, "queen": queen, "joker": joker, "chaos": chaos, "master": master}[name](p)
        p.onto(img, rng)
    marks = {
        "ace": lambda: (crease(img, [(W, 208), (W - 176, 0)], rng), blood(img, rng, 150, 720, 9, 60)),
        "king": lambda: crease(img, [(0, 566), (210, 590), (W, 548)], rng),
        "queen": lambda: (crease(img, [(0, H - 210), (150, H)], rng), blood(img, rng, 140, 520, 6, 46)),
        "joker": lambda: (burn(img, rng, 500, 168, 25), crease(img, [(0, H - 150), (136, H)], rng)),
        "blank": lambda: None,
        "chaos": lambda: crease(img, [(506, 0), (494, 420), (508, H)], rng),
        "master": lambda: crease(img, [(W, 176), (W - 150, 0)], rng),
    }
    marks[name]()
    grime(img, rng)
    dots = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    speckle(dots, rng, 260, [(66, 44, 28, 150), (92, 66, 42, 120), (206, 188, 146, 120)], (1, 4))
    img.paste(dots, (0, 0), dots)
    return img


def cards(path):
    sheet = Image.new("RGB", SHEET, STAIN)
    for i, name in enumerate(TILES):
        rng = random.Random(100 + i)
        art = back(rng) if name == "back" else front(name, rng)
        sheet.paste(art.resize(TILE, Image.BOX), box(name)[:2])
    rng = random.Random(7)
    side = Image.new("RGB", (EDGE[2] - EDGE[0], EDGE[3] - EDGE[1]), (128, 104, 70))
    tint(side, (74, 54, 34), clouds(side.size, rng, (90, 10)))
    sheet.paste(side, EDGE[:2])
    sheet.save(path)


if __name__ == "__main__":
    os.makedirs(sys.argv[1], exist_ok=True)
    cards(os.path.join(sys.argv[1], "cards.png"))
