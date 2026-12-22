"""The items' sounds, synthesised (soundkit.py): nothing recorded, nothing from the game.

usage: python assets/src/item_sounds.py <out-dir> [moonshine courage house]
Writes <model>_{pick_up,place_down,use_fp,use_tp}.wav. Deterministic (fixed seeds).

The use sounds start with the use animation. The times match the animation keys in
mod/game/items/drink_item.gd: first person drinks later than third person, and in both the empty
is thrown to the floor at the end. Loudness follows the beer's sounds: quiet on the table, louder
in use.
"""
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from soundkit import Track, breath, glug, hiss, jitter, ring, rustle, slosh, swallow, threads, tick  # noqa: E402

# open: the lid starts to turn; off: it's loose; drink: at the lips; floor: the empty lands.
FP = {"open": 0.1, "off": 0.4, "drink": 0.92, "gap": 0.23, "floor": 2.02}
TP = {"open": 0.03, "off": 0.3, "drink": 0.62, "gap": 0.2, "floor": 2.05}

JAR = [(610, 0.5, 0.09), (1480, 1.0, 0.16), (2350, 0.6, 0.13), (3720, 0.4, 0.09), (5200, 0.2, 0.06)]
ZINC = [(1150, 0.5, 0.07), (2680, 1.0, 0.11), (4150, 0.7, 0.09), (6100, 0.4, 0.06)]
FLASK = [(430, 0.9, 0.16), (985, 1.0, 0.24), (1730, 0.6, 0.2), (2890, 0.45, 0.16), (4480, 0.25, 0.1)]
CAP = [(2150, 0.6, 0.08), (3900, 1.0, 0.13), (6350, 0.6, 0.09)]
GLASS = [(2480, 1.0, 0.28), (4390, 0.55, 0.2), (6820, 0.35, 0.13), (9100, 0.15, 0.08)]
TRAY = [(290, 0.8, 0.18), (720, 1.0, 0.26), (1340, 0.6, 0.24), (2210, 0.4, 0.18), (3300, 0.25, 0.12)]
TABLE = [(105, 1.0, 0.07), (190, 0.7, 0.06), (340, 0.3, 0.04)]


def knock(track, at, modes, rng, gain, hard=0.4):
    track.add(at, ring(jitter(modes, rng), 0.4), gain)
    track.add(at, tick(rng), gain * hard)


def bounce(track, at, modes, rng, gain):
    """Thrown away: hits the floor, bounces, settles."""
    track.add(at, ring(TABLE, 0.2), gain * 0.9)
    for dt, g in ((0.0, 1.0), (0.13, 0.5), (0.21, 0.3), (0.26, 0.18), (0.295, 0.1)):
        knock(track, at + dt, modes, rng, gain * g)


def gulps(track, when, rng, pitches, depth, gain):
    """One bottle glug and one swallow per pitch."""
    for i, f in enumerate(pitches):
        at = when["drink"] + i * when["gap"]
        track.add(at, glug(rng, f, f * 1.6), gain * 0.55)
        track.add(at + 0.05, swallow(rng, depth), gain)
    return when["drink"] + len(pitches) * when["gap"]


# --- Moonshine: a mason jar with a rusty zinc lid ----------------------------------------------

def moonshine_pick_up(rng):
    t = Track(0.6)
    knock(t, 0.03, JAR, rng, 0.35, 0.3)
    t.add(0.08, slosh(rng, 0.3, 520), 0.5)
    return t


def moonshine_place_down(rng):
    t = Track(0.6)
    t.add(0.0, ring(TABLE, 0.3), 1.0)
    knock(t, 0.0, JAR, rng, 0.5)
    knock(t, 0.05, JAR, rng, 0.18)
    t.add(0.05, slosh(rng, 0.3, 480), 0.35)
    return t


def moonshine_use(rng, when):
    t = Track(2.6)
    turn = (when["off"] - when["open"]) / 2
    for i in range(2):  # two rusty half turns
        t.add(when["open"] + i * turn, threads(rng, turn * 0.9, 2600, 120), 0.9)
    knock(t, when["off"], ZINC, rng, 0.45)
    knock(t, when["off"] + 0.02, JAR, rng, 0.2)
    end = gulps(t, when, rng, (210, 235, 270), 1.1, 0.75)
    t.add(end + 0.03, breath(rng, 0.36), 0.32)
    bounce(t, when["floor"], JAR, rng, 0.42)
    return t


# --- Liquid Courage: a dented steel flask with a small screw cap --------------------------------

def courage_pick_up(rng):
    t = Track(0.6)
    knock(t, 0.03, FLASK, rng, 0.35, 0.3)
    t.add(0.09, slosh(rng, 0.26, 760), 0.35)
    return t


def courage_place_down(rng):
    t = Track(0.6)
    t.add(0.0, ring(TABLE, 0.3), 0.7)
    knock(t, 0.0, FLASK, rng, 0.6)
    knock(t, 0.06, FLASK, rng, 0.2)
    t.add(0.05, slosh(rng, 0.25, 700), 0.25)
    return t


def courage_use(rng, when):
    t = Track(2.6)
    turn = (when["off"] - when["open"]) / 3
    for i in range(3):  # three quick turns of a fine thread
        t.add(when["open"] + i * turn, threads(rng, turn * 0.8, 4300, 210), 0.6)
    knock(t, when["off"], CAP, rng, 0.4)
    t.add(when["off"] + 0.01, ring([(520, 1.0, 0.05), (980, 0.4, 0.04)], 0.1), 0.4)  # the neck pops
    end = gulps(t, when, rng, (330, 370, 420), 1.0, 0.7)
    t.add(end + 0.03, breath(rng, 0.3), 0.26)
    bounce(t, when["floor"], FLASK, rng, 0.42)
    return t


# --- Round on the House: shot glasses on a tin tray ----------------------------------------------

def house_pick_up(rng):
    t = Track(0.7)
    for at, g in ((0.02, 0.5), (0.07, 0.3), (0.13, 0.38), (0.2, 0.16)):
        knock(t, at, GLASS, rng, g, 0.2)
    knock(t, 0.03, TRAY, rng, 0.2, 0.1)
    return t


def house_place_down(rng):
    t = Track(0.7)
    t.add(0.0, ring(TABLE, 0.3), 0.6)
    knock(t, 0.0, TRAY, rng, 0.6)
    for at, g in ((0.015, 0.35), (0.04, 0.28), (0.085, 0.2), (0.14, 0.1)):
        knock(t, at, GLASS, rng, g, 0.2)
    return t


def house_use(rng, when):
    t = Track(2.6)
    knock(t, when["open"], GLASS, rng, 0.5, 0.2)  # cheers: against the glass next to it
    knock(t, when["open"] + 0.012, GLASS, rng, 0.35, 0.2)
    t.add(when["open"] + 0.08, slosh(rng, 0.22, 900), 0.25)
    at = when["drink"]
    t.add(at, hiss(rng, 0.16, 900, 2100, 2.0, lambda x: x * (1 - x) * 4), 0.25)  # knocked back in one
    t.add(at + 0.14, swallow(rng, 1.15), 0.9)
    t.add(at + 0.42, breath(rng, 0.42), 0.4)
    bounce(t, when["floor"], GLASS, rng, 0.35)
    return t


ITEMS = {
    "moonshine": (7, moonshine_pick_up, moonshine_place_down, moonshine_use),
    "courage": (11, courage_pick_up, courage_place_down, courage_use),
    "house": (12, house_pick_up, house_place_down, house_use),
}


def main(out, only):
    os.makedirs(out, exist_ok=True)
    for name in only or ITEMS:
        seed, pick_up, place_down, use = ITEMS[name]
        for suffix, track, peak in (
            ("pick_up", pick_up(random.Random(seed)), 0.2),
            ("place_down", place_down(random.Random(seed + 100)), 0.3),
            ("use_fp", use(random.Random(seed + 200), FP), 0.6),
            ("use_tp", use(random.Random(seed + 200), TP), 0.6),
        ):
            if suffix.startswith("use"):
                track.add(0.0, rustle(random.Random(seed), 2.3), 0.05)
            track.room()
            track.write(os.path.join(out, "%s_%s.wav" % (name, suffix)), peak)
    print("sounds written to", out)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2:])
