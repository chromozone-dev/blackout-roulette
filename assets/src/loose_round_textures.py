"""Textures for the Loose Round's box: faded, greasy printed cardboard and what's under the print.

usage: python assets/src/loose_round_textures.py <out-dir>
Writes loose_round_box.png (the printed outside) and loose_round_card.png (bare card, and torn edges).
Deterministic (fixed seed). The game drops most of the colour and leaves 8 levels per channel, so it has
to read on brightness alone: dark print, a pale label, black letters with no wear on them.
"""
import os
import random
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from texkit import font, speckle, stain  # noqa: E402

# The box, in the model's units: loose_round_model.py has the same numbers. Two rows of two sides,
# each as it's read from outside: front and right on top, back and left below.
W, D, H = 1.06, 0.8, 0.84
SIZE = 512
PX = SIZE / (W + D)      # pixels per unit
ROW = 256                # where the second row starts

PRINT = (112, 40, 30)
PAPER = (206, 186, 142)
INK = (20, 12, 9)
CARD = (134, 110, 80)


def cap_font(height, name="ariblk.ttf"):
    """The size at which capitals are `height` pixels tall."""
    size = 8
    while font(name, size + 1).getbbox("E", anchor="ls")[1] > -height:
        size += 1
    return font(name, size)


def text(d, box, words, fill, spread=0.0):
    """`words` filling the height of box (x0, y0, x1, y1), centred; `spread` pixels between letters."""
    x0, y0, x1, y1 = box
    f = cap_font(y1 - y0)
    widths = [f.getlength(c) for c in words]
    x = (x0 + x1) / 2 - (sum(widths) + spread * (len(words) - 1)) / 2
    for c, w in zip(words, widths):
        d.text((x, y1), c, font=f, fill=fill, anchor="ls")
        x += w + spread


def printed(path, rng):
    img = Image.new("RGBA", (SIZE, SIZE), (*PRINT, 255))
    speckle(img, rng, 1500, [(122, 48, 36, 255), (102, 34, 26, 255), (116, 50, 40, 255)], (1, 3))
    fade(img, rng)
    keep = Image.new("L", (SIZE, SIZE), 0) # the letters: no wear here
    for x, y, w in ((0, 0, W), (0, ROW, W)):
        label(img, keep, rng, x, y, w * PX)
    for y in (0, ROW):
        side(img, keep, W * PX, y, D * PX)
    wear = scuffs(rng)
    wear.paste(0, (0, 0), keep.filter(ImageFilter.MaxFilter(5)).point(lambda v: min(255, v * 2) if v > 60 else 0))
    card = Image.new("RGBA", (SIZE, SIZE), (*CARD, 255))
    speckle(card, rng, 2200, [(150, 126, 94, 255), (118, 94, 66, 255)], (0, 2))
    img.paste(card, (0, 0), wear)
    img.alpha_composite(grease(rng))
    img.alpha_composite(creases(rng))
    img = img.filter(ImageFilter.GaussianBlur(0.4))
    img.convert("RGB").save(path)


def fade(img, rng):
    """Years on a shelf: the top's paler than the bottom, and unevenly."""
    pale = Image.new("RGBA", img.size, (0, 0, 0, 0))
    stain(pale, rng, (176, 120, 96, 70), 16)
    img.alpha_composite(pale)
    for y in (0, ROW):
        for i in range(60):
            a = int(70 * (1 - i / 60) ** 1.5)
            img.alpha_composite(Image.new("RGBA", (SIZE, 1), (30, 18, 12, a)), (0, y + round(H * PX) - 1 - i))


def label(img, keep, rng, x, y, w):
    """The pale label with the two words that matter."""
    bottom = y + H * PX
    up = lambda z: bottom - z * PX  # noqa: E731
    paper = Image.new("RGBA", img.size, (*PAPER, 255))
    speckle(paper, rng, 900, [(192, 170, 126, 255), (216, 198, 156, 255)], (1, 3))
    stain(paper, rng, (120, 84, 44, 70), 10)
    shape = Image.new("L", img.size, 0)
    m = ImageDraw.Draw(shape)
    m.rectangle((x + 16, up(0.76), x + w - 16, up(0.07)), fill=255)
    for _ in range(40):  # chewed edges
        cx, cy = rng.choice(((rng.uniform(x + 16, x + w - 16), rng.choice((up(0.76), up(0.07)))), (rng.choice((x + 16, x + w - 16)), rng.uniform(up(0.76), up(0.07)))))
        r = rng.choice((2, 3, 3, 4, 7))
        m.polygon([(cx + rng.uniform(-r, r), cy + rng.uniform(-r, r)) for _ in range(5)], fill=0)
    img.paste(paper, (0, 0), shape)
    d = ImageDraw.Draw(img)
    k = ImageDraw.Draw(keep)
    band = (x + 16, up(0.27), x + w - 16, up(0.07))
    d.rectangle(band, fill=(*INK, 255))
    middle = x + w / 2
    number = (x + 20, up(0.60), x + w * 0.68, up(0.31)) # off the crushed corner
    text(d, number, ".38", (*INK, 255))
    text(k, number, ".38", 255)
    word = (middle - 34, up(0.24), middle, up(0.10))
    text(d, word, "LIVE", (*PAPER, 255), 14)
    text(k, word, "LIVE", 255, 14)


def side(img, keep, x, y, w):
    """The ends: a warning stripe and how many there were."""
    bottom = y + H * PX
    up = lambda z: bottom - z * PX  # noqa: E731
    d = ImageDraw.Draw(img)
    d.rectangle((x, up(0.60), x + w, up(0.16)), fill=(*PAPER, 255))
    d.rectangle((x, up(0.565), x + w, up(0.545)), fill=(*INK, 255))
    d.rectangle((x, up(0.215), x + w, up(0.195)), fill=(*INK, 255))
    box = (x, up(0.49), x + w, up(0.27))
    text(d, box, "x6", (*INK, 255), 4)
    text(ImageDraw.Draw(keep), box, "x6", 255, 4)


def scuffs(rng):
    """Where the print has gone: along every edge of the box, and in patches."""
    mask = Image.new("L", (SIZE, SIZE), 0)
    d = ImageDraw.Draw(mask)
    for y in (0, ROW):
        for x in (0, W * PX, SIZE):  # the corners
            for _ in range(70):
                cy, r = y + rng.uniform(0, H * PX), rng.choice((1, 2, 2, 3, 5))
                cx = x + rng.uniform(-2, 2)
                d.ellipse((cx - r, cy - r * 2, cx + r, cy + r * 2), fill=255)
        for _ in range(90):  # the bottom
            cx, r = rng.uniform(0, SIZE), rng.choice((1, 1, 2, 4))
            d.ellipse((cx - r * 3, y + H * PX - r, cx + r * 3, y + H * PX + r), fill=255)
        for _ in range(16):  # and the rest
            cx, cy = rng.uniform(0, SIZE), y + rng.uniform(0, H * PX)
            for _ in range(rng.randint(3, 9)):
                r = rng.uniform(1, 5)
                ox, oy = cx + rng.gauss(0, 7), cy + rng.gauss(0, 4)
                d.polygon([(ox + rng.uniform(-r, r) * 2, oy + rng.uniform(-r, r)) for _ in range(5)], fill=255)
        for _ in range(26):  # scratches
            x0, y0 = rng.uniform(0, SIZE), y + rng.uniform(0, H * PX)
            d.line((x0, y0, x0 + rng.uniform(-34, 34), y0 + rng.uniform(-14, 14)), fill=210, width=1)
    return mask


def grease(rng):
    """Thumbs with gun oil on them: dark, soaked in, with a harder edge than a stain."""
    layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    spots = [(0.93, 0.56, 0.13), (0.96, 0.34, 0.10), (0.12, 0.70, 0.12), (1.5, 0.3, 0.2), (1.25, 0.66, 0.1)]
    for row in (0, ROW):
        for u, z, r in spots:
            blot = Image.new("L", (SIZE, SIZE), 0)
            b = ImageDraw.Draw(blot)
            u += 0.0 if row == 0 else rng.uniform(-0.03, 0.02)
            for _ in range(7):
                a, c = u + rng.gauss(0, r * 0.4), z + rng.gauss(0, r * 0.35)
                s = r * rng.uniform(0.35, 0.7)
                b.ellipse(((a - s) * PX, row + (H - c - s) * PX, (a + s) * PX, row + (H - c + s) * PX), fill=255)
            blot = blot.filter(ImageFilter.GaussianBlur(5)).point(lambda v: max(0, min(255, (v - 90) * 5)))
            rim = ImageChops.subtract(blot, blot.filter(ImageFilter.GaussianBlur(4)))
            tone = Image.new("RGBA", (SIZE, SIZE), (44, 28, 14, 255))
            tone.putalpha(ImageChops.add(blot.point(lambda v: v * 100 // 255), rim.point(lambda v: v * 90 // 255)).filter(ImageFilter.GaussianBlur(1)))
            layer.alpha_composite(tone)
    return layer


def creases(rng):
    """Folded and straightened: a pale crack in the print with a shadow beside it."""
    layer = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    lines = [((0.84, 0.62), (1.06, 0.30)), ((0.88, 0.70), (0.96, 0.42)), ((1.06, 0.34), (1.36, 0.56)), ((0.02, 0.18), (0.14, 0.02)), ((1.62, 0.1), (1.86, 0.3))]
    for row in (0, ROW):
        for a, b in lines:
            pts = []
            for i in range(9):
                t = i / 8
                wander = 0.0 if i in (0, 8) else rng.uniform(-0.012, 0.012)
                pts.append(((a[0] + (b[0] - a[0]) * t + wander) * PX, row + (H - a[1] - (b[1] - a[1]) * t + wander) * PX))
            d.line([(x + 2, y + 2) for x, y in pts], fill=(24, 14, 10, 170), width=2)
            d.line(pts, fill=(196, 170, 130, 220), width=2)
    return layer


def card(path, rng):
    """Bare card: the top three quarters is the inside of the box, the bottom quarter a torn edge."""
    n = 256
    img = Image.new("RGBA", (n, n), (*CARD, 255))
    d = ImageDraw.Draw(img)
    for _ in range(2600):  # fibres
        x, y, g = rng.randrange(n), rng.randrange(n), rng.randint(-16, 14)
        d.line((x, y, x + rng.randint(-7, 7), y + rng.randint(-2, 2)), fill=(CARD[0] + g, CARD[1] + g, CARD[2] + g, 255), width=1)
    stain(img, rng, (40, 26, 14, 90), 14)
    d.rectangle((0, n * 3 // 4, n, n), fill=(148, 128, 98, 255)) # any paler and it's a white outline in the game
    for _ in range(1500):
        x, y, g = rng.randrange(n), rng.randrange(n * 3 // 4 + 1, n), rng.randint(-46, 26)
        d.line((x, y, x + rng.randint(-3, 3), y + rng.randint(2, 8)), fill=(146 + g, 126 + g, 96 + g, 255), width=1)
    img.convert("RGB").save(path)


def main(out):
    os.makedirs(out, exist_ok=True)
    printed(os.path.join(out, "loose_round_box.png"), random.Random(38))
    card(os.path.join(out, "loose_round_card.png"), random.Random(6))
    print("textures written to", out)


if __name__ == "__main__":
    main(sys.argv[1])
