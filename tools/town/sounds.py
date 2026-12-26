"""Makes the sounds of doors, cupboards, lids, shutters and curtains in game/town/sound/ out of nothing but numbers. uv run --with numpy --with scipy tools/town/sounds.py

A creak is wood that sticks and slips: many small knocks one after the other, faster when the leaf turns faster, and every knock makes the boards ring.
A latch is iron on iron: a few high tones that are no chord, gone after some hundredths of a second. A shut is a dull blow: the leaf and the frame, a little air, and the latch that falls.
The mix is made in game/town/knocks.gd."""

import wave
from pathlib import Path

import numpy as np
from scipy.signal import butter, sosfilt

R = 44100
OUT = Path(__file__).resolve().parents[2] / "game/town/sound"


def silence(seconds: float) -> np.ndarray:
    return np.zeros(int(R * seconds))


def band(x: np.ndarray, low: float, high: float, order: int = 2) -> np.ndarray:
    return sosfilt(butter(order, [low, high], "bandpass", fs=R, output="sos"), x)


def add(into: np.ndarray, x: np.ndarray, at: float) -> None:
    i = int(at * R)
    n = min(len(x), len(into) - i)
    if n > 0:
        into[i : i + n] += x[:n]


def ring(modes: list, seconds: float) -> np.ndarray:
    """What a body answers to one knock. modes: [frequency, strength, seconds until it is 60 dB weaker]"""
    t = np.arange(int(R * seconds)) / R
    x = sum(a * np.sin(2 * np.pi * f * t) * 10 ** (-3 * t / d) for f, a, d in modes)
    x[:22] *= np.linspace(0, 1, 22)
    return x


def boards(r: np.random.Generator, size: float) -> list:
    """The tones of a leaf of oak: size 1 a front door, smaller leaves sound higher. Wood swallows high tones sooner."""
    out = []
    for f, a in [(165, 0.7), (290, 1.0), (430, 0.9), (640, 0.8), (905, 0.55), (1290, 0.42), (1840, 0.25), (2600, 0.12), (3600, 0.06)]:
        f *= r.uniform(0.92, 1.08) / size**0.6
        out.append([f, a * r.uniform(0.7, 1.3), 0.075 * (300 / f) ** 0.45])
    return out


def iron(r: np.random.Generator, size: float) -> list:
    out = []
    for f, a in [(1130, 0.8), (1870, 1.0), (2710, 0.8), (3980, 0.55), (5350, 0.30), (7200, 0.14)]:
        f *= r.uniform(0.93, 1.07) / size
        out.append([f, a * r.uniform(0.6, 1.3), 0.085 * (1800 / f) ** 0.5])
    return out


def creak(r: np.random.Generator, size: float, seconds: float, slow: float, fast: float) -> np.ndarray:
    """slow, fast: knocks a second at the ends and in the middle of the turn"""
    x = silence(seconds + 0.15)
    body = boards(r, size)
    t = 0.02
    groan = r.uniform(0.35, 0.6)  # where it is loudest
    wander = 0.0
    while t < seconds:
        s = t / seconds
        speed = np.sin(np.pi * min(max(s, 0.0), 1.0)) ** 0.7
        wander = 0.93 * wander + r.normal() * 0.05
        rate = (slow + (fast - slow) * speed) * np.exp(wander)
        strong = (0.25 + 0.75 * np.exp(-(((s - groan) / 0.30) ** 2))) * r.uniform(0.75, 1.15)
        if r.random() < 0.06:  # it skips
            strong *= 0.25
        lean = 1.0 + 0.5 * speed  # the faster, the brighter
        hit = ring([[f * (1 + 0.004 * r.normal()), a * (f / 600) ** (0.25 * (lean - 1)), d] for f, a, d in body], 0.10)
        add(x, hit * strong, t)
        t += r.normal(1.0, 0.055) / rate
    rub = band(r.normal(size=len(x)), 500 / size, 2600 / size, 1)
    s = np.clip(np.arange(len(x)) / R / seconds, 0, 1)
    x = x / np.abs(x).max() + 0.020 * rub / rub.std() * np.sin(np.pi * s) ** 0.8
    ends = np.minimum(np.arange(len(x)) / (0.03 * R), 1) * np.clip((len(x) / R - np.arange(len(x)) / R) / 0.12, 0, 1)
    return band(x * ends, 110, 6000, 1)


def latch(r: np.random.Generator, size: float) -> np.ndarray:
    """The thumb lifts the bar, it knocks against its keeper, and a softer one behind it."""
    x = silence(0.42)
    for at, strong in [(0.012, 0.45), (0.012 + r.uniform(0.050, 0.080), 1.0), (0.012 + r.uniform(0.115, 0.150), 0.30)]:
        add(x, ring(iron(r, size), 0.20) * strong * 0.32, at)
        add(x, ring(boards(r, 0.7 * size), 0.12) * strong * 0.24, at)  # it sits on wood
        tick = r.normal(size=int(0.004 * R)) * np.exp(-np.arange(int(0.004 * R)) / (0.0011 * R))
        add(x, band(tick, 1500, 7500, 1) * strong * 0.35, at)
    return band(x, 180, 9000, 1)


def shut(r: np.random.Generator, size: float, heavy: float, falls: bool) -> np.ndarray:
    x = silence(0.60)
    t = np.arange(int(0.35 * R)) / R
    low = 78 / size**0.7 * r.uniform(0.94, 1.06)
    thud = (
        np.sin(2 * np.pi * low * (t + 0.004 * (1 - np.exp(-t / 0.02))))
        * np.exp(-t / 0.050)
        * np.minimum(t / 0.003, 1)
        * np.minimum((0.35 - t) / 0.1, 1)
    )
    add(x, thud * heavy, 0.010)
    add(x, ring(boards(r, 1.15 * size), 0.16) * 0.27, 0.010)
    add(x, ring(boards(r, 1.0 * size), 0.16) * 0.13, 0.010 + r.uniform(0.016, 0.030))  # it does not meet the frame everywhere at once
    air = r.normal(size=int(0.12 * R)) * np.exp(-np.arange(int(0.12 * R)) / (0.022 * R))
    add(x, band(air, 120 / size, 900 / size, 1) * 0.30 * heavy, 0.006)
    if falls:
        add(x, latch(r, 1.0)[int(0.05 * R) :] * 0.42, 0.045 + r.uniform(0, 0.02))
    return band(x, 45, 7000, 1)


def rings(r: np.random.Generator) -> np.ndarray:
    """A curtain: iron rings that slide along a rod, one after the other, and wool that brushes over itself."""
    long = 0.95
    x = silence(long + 0.2)
    t = np.arange(len(x)) / R
    cloth = band(r.normal(size=len(x)), 350, 3800, 1)
    sway = np.interp(t, np.linspace(0, long, 14), r.uniform(0.45, 1.0, 14)) * np.sin(np.pi * np.clip(t / long, 0, 1)) ** 0.7
    x += cloth / cloth.std() * sway * 0.050
    slide_ = band(r.normal(size=len(x)), 2200, 7000, 1)
    x += slide_ / slide_.std() * sway**2 * 0.014
    at = 0.05
    while at < long * 0.9:
        add(x, ring([[f * 1.7, a, 0.035] for f, a, _ in iron(r, 1.0)[:4]], 0.06) * r.uniform(0.03, 0.09), at)
        at += r.uniform(0.045, 0.12)
    return band(x, 200, 8000, 1)


def room(x: np.ndarray, r: np.random.Generator) -> np.ndarray:
    """A few soft echoes from near walls, or it would sound like made in a box of wool."""
    out = np.concatenate([x, silence(0.12)])
    for _ in range(9):
        at = r.uniform(0.006, 0.075)
        add(out, band(x, 200, 3200, 1) * 0.16 * np.exp(-at / 0.035) * r.choice([-1, 1]), at)
    return out


def save(name: str, x: np.ndarray, peak: float) -> None:
    x = x / np.abs(x).max() * 10 ** (peak / 20)
    x[-400:] *= np.linspace(1, 0, 400)
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(R)
        f.writeframes((x * 32767).astype("<i2").tobytes())


if __name__ == "__main__":
    for i in range(3):
        rng = np.random.default_rng(4100 + i)
        slow = [15, 19, 12][i]
        fast = [62, 85, 48][i]
        save(f"latch_{i + 1}", room(latch(rng, 1.0), rng), -8)
        save(f"creak_{i + 1}", room(creak(rng, 1.0, 0.72, slow, fast), rng), -11)
        save(f"shut_{i + 1}", room(shut(rng, 1.0, 1.0, True), rng), -4)
        save(f"small_creak_{i + 1}", room(creak(rng, 0.50, 0.58, 1.5 * slow, 1.7 * fast), rng), -14)
        save(f"small_shut_{i + 1}", room(shut(rng, 0.42, 0.7, False), rng), -8)
        save(f"lid_creak_{i + 1}", room(creak(rng, 0.68, 0.80, 1.1 * slow, 1.2 * fast), rng), -13)
        save(f"lid_shut_{i + 1}", room(shut(rng, 0.62, 0.9, False), rng), -6)
        save(f"rings_{i + 1}", room(rings(rng), rng), -15)
