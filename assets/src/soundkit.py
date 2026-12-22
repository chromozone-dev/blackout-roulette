"""Shared helpers for the item sounds: small physical-ish synthesis, plain Python (no numpy).
Deterministic: pass a seeded rng. Everything returns a list of floats; mix them on a Track.
"""
import array
import math
import wave

RATE = 44100
TAU = 2 * math.pi


class Track:
    def __init__(self, seconds):
        self.buf = [0.0] * int(seconds * RATE)

    def add(self, at, samples, gain=1.0):
        start = int(at * RATE)
        for i in range(min(len(samples), len(self.buf) - start)):
            self.buf[start + i] += samples[i] * gain

    def room(self, amount=0.22):
        """A few dull early reflections: the game's room is small, hard and dirty."""
        low, wet = 0.0, []
        for x in self.buf:
            low += (x - low) * 0.22
            wet.append(low)
        for ms, gain in ((13, 0.8), (23, -0.6), (37, 0.5), (59, -0.35), (83, 0.25), (121, 0.15)):
            d = int(ms * RATE / 1000)
            for i in range(d, len(self.buf)):
                self.buf[i] += wet[i - d] * gain * amount

    def write(self, path, peak):
        top = max(1e-9, max(abs(x) for x in self.buf))
        fade = int(0.03 * RATE)
        n = len(self.buf)
        out = array.array("h", (int(x / top * peak * 32767 * min(1.0, (n - 1 - i) / fade)) for i, x in enumerate(self.buf)))
        with wave.open(path, "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(RATE)
            w.writeframes(out.tobytes())


def ring(modes, seconds):
    """Something struck: modes are (Hz, loudness, seconds to die away)."""
    n = int(seconds * RATE)
    out = [0.0] * n
    for f, amp, decay in modes:
        r = math.exp(-6.9 / (decay * RATE))
        c, r2 = 2 * r * math.cos(TAU * f / RATE), r * r
        y1, y2 = 0.0, -math.sin(TAU * f / RATE) * amp
        for i in range(n):
            y = c * y1 - r2 * y2
            out[i] += y
            y2, y1 = y1, y
    return out


def jitter(modes, rng, spread=0.03):
    """The same object struck somewhere else. Nothing real is perfectly round, so every mode is a
    beating pair, with a short dull overtone beside it."""
    k = 1 + rng.uniform(-spread, spread) * 0.4
    out = []
    for f, a, d in modes:
        f, a, d = f * k * (1 + rng.uniform(-spread, spread) * 0.2), a * rng.uniform(0.6, 1.3), d * rng.uniform(0.8, 1.1)
        out += [(f, a, d), (f * rng.uniform(1.006, 1.016), a * 0.55, d * 0.8), (f * rng.uniform(1.27, 1.44), a * 0.3, d * 0.35)]
    return out


def hiss(rng, seconds, f0, f1, q, env):
    """Noise through a band-pass that slides from f0 to f1. env(0..1) is its loudness."""
    n = int(seconds * RATE)
    out, low, band = [0.0] * n, 0.0, 0.0
    for i in range(n):
        t = i / n
        f = 2 * math.sin(math.pi * min(f0 + (f1 - f0) * t, RATE / 7) / RATE)
        high = rng.uniform(-1, 1) - low - band / q
        band += f * high
        low += f * band
        out[i] = band / math.sqrt(q) * env(t)
    return out


def bell(t):
    return math.sin(math.pi * t) ** 2


def tick(rng, f=3500, seconds=0.012):
    return hiss(rng, seconds, f, f * 0.6, 0.8, lambda t: (1 - t) ** 3)


def threads(rng, seconds, f, ridges):
    """A cap being unscrewed: grit dragged over a thread, faster in the middle of the twist."""
    n = int(seconds * RATE)
    grit = hiss(rng, seconds, f * 0.8, f * 1.15, 2.2, bell)
    phase, out = 0.0, []
    for i in range(n):
        phase += ridges * (0.4 + 1.2 * bell(i / n)) / RATE * rng.uniform(0.7, 1.3)
        out.append(grit[i] * (0.25 + 0.75 * (1 - phase % 1.0) ** 3))
    return out


def glug(rng, f0, f1, seconds=0.11):
    """Air pulled into a bottle: a bubble whose pitch climbs as it closes, plus wet noise."""
    n = int(seconds * RATE)
    phase, out = 0.0, []
    wet = hiss(rng, seconds, f0 * 2, f1 * 2.6, 1.6, lambda t: math.sin(math.pi * t ** 0.5) ** 2)
    for i in range(n):
        t = i / n
        phase += TAU * (f0 + (f1 - f0) * t * t) / RATE
        env = min(1.0, t / 0.08) * math.exp(-3.2 * t) * (1 - t) ** 0.5
        out.append((math.sin(phase) + 0.35 * math.sin(2 * phase + 0.6)) * env + wet[i] * 0.35)
    return out


def swallow(rng, depth=1.0):
    """A gulp: the throat's thump, then a small wet click as it opens again."""
    out = [0.0] * int(0.2 * RATE)
    for at, f0, f1, dur, g in ((0.0, 190 / depth, 95 / depth, 0.09, 1.0), (0.085, 150 / depth, 330 / depth, 0.07, 0.6)):
        part = glug(rng, f0, f1, dur)
        s = int(at * RATE)
        for i, x in enumerate(part):
            out[s + i] += x * g
    s = int(0.15 * RATE)
    for i, x in enumerate(tick(rng, 1800, 0.018)):
        out[s + i] += x * 0.35
    return out


def rustle(rng, seconds):
    """Sleeves and hands moving: barely there, but without it the gaps are dead silent."""
    steps = [rng.uniform(0.1, 1.0) ** 2 for _ in range(int(seconds * 9) + 3)]

    def env(t):
        x = t * (len(steps) - 2)
        i = int(x)
        return (steps[i] + (steps[i + 1] - steps[i]) * (x - i)) * min(1.0, t * 20, (1 - t) * 8)

    return hiss(rng, seconds, 900, 1500, 0.7, env)


def breath(rng, seconds=0.32):
    """The "haah" after a strong one."""
    a = hiss(rng, seconds, 950, 700, 2.5, lambda t: min(1.0, t / 0.12) * (1 - t) ** 1.3)
    b = hiss(rng, seconds, 2300, 1700, 2.0, lambda t: min(1.0, t / 0.08) * (1 - t) ** 1.8)
    return [x + 0.5 * y for x, y in zip(a, b)]


def slosh(rng, seconds=0.3, f=700):
    out = hiss(rng, seconds, f, f * 1.5, 1.5, bell)
    for _ in range(4):
        s = int(rng.uniform(0.1, 0.7) * seconds * RATE)
        hz = rng.uniform(1.0, 1.9) * f
        for i, x in enumerate(glug(rng, hz, hz * 1.5, 0.035)):
            if s + i < len(out):
                out[s + i] += x * 0.4
    return out
