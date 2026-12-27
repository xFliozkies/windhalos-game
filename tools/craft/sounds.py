"""The sounds of hands at work (game/craft/): stone on stone, an edge on wood, cord drawn tight. Nothing but noise and tones. uv run --with numpy --with scipy tools/craft/sounds.py"""

import sys
from pathlib import Path

import numpy as np

sys.path.append(str(Path(__file__).resolve().parents[1]))
import void_sounds as v  # noqa: E402
from void_sounds import R, add, band, clock, hill  # noqa: E402

v.OUT = Path(__file__).resolve().parents[2] / "game/sound/craft"


def rings(r, tones, sec):  # a hard body that was struck: (Hz, loudness, seconds until it is still)
    t = clock(sec)
    return sum(a * np.sin(2 * np.pi * f * r.uniform(0.985, 1.015) * t + r.uniform(0, 6)) * np.exp(-t / d) for f, a, d in tones)


def grains(r, sec, many, lo, hi, form):  # many tiny cracks one after the other: something rough runs over something
    x = np.zeros(int((sec + 0.1) * R))
    t = clock(0.012)
    for at in np.sort(r.uniform(0, sec, many)):
        f = np.exp(r.uniform(np.log(lo), np.log(hi)))
        add(
            x,
            np.sin(2 * np.pi * f * t + r.uniform(0, 6)) * np.exp(-t * r.uniform(350, 1100)),
            at,
            form(at / sec) * r.uniform(0.15, 1.0) ** 2,
        )
    return x


def knock(r):  # two stones in two fists: short and dry, then the flake that falls into the grass
    x = np.zeros(int(0.42 * R))
    t = clock(0.05)
    add(x, band(r.normal(size=len(t)), 900, 9000) * np.exp(-t * 330), 0.0, 1.0)
    add(x, rings(r, [(2150, 1.0, 0.012), (3480, 0.8, 0.009), (5230, 0.55, 0.006), (7600, 0.3, 0.004)], 0.10), 0.0, 1.1)
    add(x, rings(r, [(410, 1.0, 0.016), (690, 0.6, 0.012)], 0.12), 0.0, 0.75)
    for k in range(r.integers(2, 5)):
        add(
            x,
            rings(r, [(r.uniform(3800, 6800), 1.0, 0.007), (r.uniform(7000, 9800), 0.5, 0.004)], 0.04),
            r.uniform(0.05, 0.24),
            0.10 * 0.8**k,
        )
    return x


def grind(r):  # stone on stone, to and fro
    form = lambda u: np.sin(np.pi * np.clip(u, 0, 1)) ** 0.7  # noqa: E731
    x = grains(r, 0.30, 520, 1500, 8000, form)
    n = band(r.normal(size=len(x)), 1100, 5200) * form(np.arange(len(x)) / R / 0.30)
    return x + n * 0.35 * np.abs(x).max()


def scrape(r):  # an edge along the wood: the bark tears, the wood sings a little
    sec = 0.42
    form = lambda u: np.clip(u / 0.12, 0, 1) * (1 - np.clip((u - 0.75) / 0.25, 0, 1) ** 2)  # noqa: E731
    x = grains(r, sec, 380, 500, 4200, form)
    t = np.arange(len(x)) / R
    f = np.interp(t, [0, sec], [620, 860])
    wood = band(r.normal(size=len(x)), 380, 1500) * (0.65 + 0.35 * np.sin(2 * np.pi * np.cumsum(f / 9) / R)) * form(t / sec)
    return x + wood / np.abs(wood).max() * 0.55 * np.abs(x).max()


def push(r):  # a stone goes into split wood: it creaks in small jerks, then sits
    x = np.zeros(int(0.48 * R))
    at, step = 0.0, 0.030
    while at < 0.26:
        add(x, rings(r, [(330 + 500 * at, 1.0, 0.010), (880 + 900 * at, 0.7, 0.007), (1900, 0.3, 0.004)], 0.06), at, 0.35 + 1.4 * at)
        at += step * r.uniform(0.6, 1.2)
        step *= 0.96
    add(x, rings(r, [(190, 1.0, 0.030), (430, 0.8, 0.018), (1200, 0.3, 0.008)], 0.16), 0.29, 1.1)
    return x


def wind(r):  # cord runs through fingers and round wood
    sec = 0.40
    form = lambda u: np.sin(np.pi * np.clip(u, 0, 1)) ** 1.5  # noqa: E731
    x = grains(r, sec, 260, 900, 5000, form)
    n = band(r.normal(size=len(x)), 700, 3600) * form(np.arange(len(x)) / R / sec)
    return x * 0.5 + n / np.abs(n).max() * 0.6 * np.abs(x).max()


def tight(r):  # drawn tight: the fibers give a last creak
    x = grains(r, 0.22, 90, 420, 1700, lambda u: 0.3 + 0.7 * u)
    y = np.zeros(int(0.45 * R))
    add(y, x, 0.0, 0.7)
    add(y, rings(r, [(240, 1.0, 0.020), (610, 0.6, 0.012)], 0.12), 0.22, 0.9)
    return y


def grip(r, low, soft):  # fingers close on a thing that lies in the grass, or let go of it
    x = np.zeros(int(0.34 * R))
    t = clock(0.30)
    add(x, band(r.normal(size=len(t)), 500, 3800) * hill(t, 0.05, 0.05), 0.0, 0.25 * soft)
    add(x, rings(r, [(low, 1.0, 0.018), (low * 2.3, 0.4, 0.010)], 0.12), 0.05, 1.0 / soft)
    return x


def main():
    for i in range(3):
        v.save(f"knock_{i + 1}", knock(np.random.default_rng(50 + i)), -4.0)
        v.save(f"wind_{i + 1}", wind(np.random.default_rng(70 + i)), -15.0)
    for name, x, peak in [
        ("grind", grind, -11.0),
        ("scrape", scrape, -10.0),
        ("push", push, -9.0),
        ("tight", tight, -11.0),
        ("take", lambda r: grip(r, 160, 1.5), -15.0),
        ("lay", lambda r: grip(r, 120, 1.0), -12.0),
    ]:
        v.save(name, x(np.random.default_rng(90)), peak)


main()
