"""The throw of "tak" and "take", and the tearing, swallowing and shutting of the void (hom), 2026-12-27. Uses the materials of word_sounds.py, nothing downloaded.
uv run --with numpy --with scipy tools/skill_sounds.py [FOLDER]   without FOLDER: the chosen ones into game/sound; with it: all three kinds of the throw
The times inside the files are those of the old ones."""

import sys
from pathlib import Path

import numpy as np

import word_sounds as w
from word_sounds import (
    LEAD,
    R,
    add,
    air,
    bend,
    blank,
    clock,
    drift,
    fall,
    hill,
    moving,
    near,
    note,
    rock,
    shape,
    sub,
    unit,
    valley,
    warm,
)

ROOT = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parent.parent / "game/sound"


CHOSEN = "breath"  # the kind of throw in the game


def edge(hard=1.0):  # the first milliseconds of a blow: a whip of air, then splinters
    x = blank(0.09)
    add(x, air(0.09, 2200, 11000) * fall(0.09, 0.0035, 0.0002), 0, 1.6 * hard)
    add(x, air(0.09, 900, 4200) * fall(0.09, 0.012, 0.0004), 0, 1.1)
    return x


def drop(sec, high, low, slide, ring, much=3.0):  # the body: a tone that falls fast and is driven until it growls
    t = clock(sec)
    x = np.sin(2 * np.pi * np.cumsum(low + (high - low) * np.exp(-t / slide)) / R)
    return np.tanh(much * x * np.exp(-t / ring)) * np.minimum(t / 0.0012, 1)


def rips(sec, first, last, lo, hi):  # something is torn: ticks that run together until they are a tone
    x = blank(sec + 0.05)
    at = 0.0
    while at < sec:
        u = at / sec
        t = clock(0.025)
        f = lo * (hi / lo) ** u * w.r.uniform(0.75, 1.3)
        tick = np.sin(2 * np.pi * f * t) * np.exp(-t / 0.004) + w.r.standard_normal(len(t)) * np.exp(-t / 0.0012) * 0.7
        add(x, tick, at, w.r.uniform(0.4, 1.0) * (0.3 + 0.7 * u))
        at += w.r.lognormal(0, 0.25) / (first * (last / first) ** u)
    return x


def sucked(sec, lo, hi, steep=2.4):  # the air is drawn in, louder and higher, and stops dead
    n = int(sec * R)
    t = clock(sec)
    return moving(n, bend((0, lo), (0.7, (lo * hi) ** 0.5), (1, hi)), 0.55) * (t / sec) ** steep * np.clip((sec - t) / 0.004, 0, 1)


# ---- the throw of "tak" and "take"
# The director, 2026-12-27: the old one feels "like a game sound for 2D arts". It was a voice of pure tones that slid downward.
# So here nothing has a pitch that slides: only air, cloth, fire, stone and breath, uneven as they are.
def swung(sec, top, heavy=1.0):  # a sleeve and an arm: the air is pushed away, broad and dull, and cloth beats in it
    n = int(sec * R)
    line = hill(sec, top, 1.8, 2.0)
    x = air(sec, 70, 420, 1) * line * np.clip(1 + 0.4 * drift(n, 22), 0.1, 2.2) * 1.5 * heavy
    x += 0.8 * air(sec, 300, 1900, 1) * hill(sec, top * 0.9, 1.6, 2.6) * np.clip(1 + 0.6 * drift(n, 48), 0, 2.6)
    return x + 0.10 * w.laps(line, 30, 120, 900)


def torn(sec, top):  # a burning thing is dragged through the air: the flame tears, and gets darker as it goes away
    n = int(sec * R)
    heat = hill(sec, top, 1.2, 2.2) * np.clip(1 + 0.5 * np.clip(drift(n, 26), -1.8, 2), 0.05, 2.5)
    close = w.unit_power(w.roars(2.2 * heat, 230, 0.8)) + 0.9 * w.laps(heat, 34, 200, 1500) + 0.35 * w.hisses(heat)
    far = shape(close, lambda f: 1 / np.sqrt(1 + (f / 700) ** 4))
    u = np.clip((clock(sec) - top) / (sec - top), 0, 1)
    return w.strongest(close * (1 - u) + 1.3 * far * u)


def breath(sec, mouth, hard=1.0):  # "ta!", without vocal cords: only breath, driven through an open mouth, and the chest behind it
    n = int(sec * R)
    line = np.clip(clock(sec) / 0.006, 0, 1) * np.clip((sec - clock(sec)) / 0.05, 0, 1) * np.exp(-clock(sec) / (0.7 * sec))
    x = shape(w.r.standard_normal(n), w.peaks(*[(f, 1.5 * wide, much) for f, wide, much in w.MOUTH[mouth]]))
    chest = shape(w.r.standard_normal(n), w.peaks((165, 90, 1.0), (240, 120, 0.6)))
    return (x / x.std() + 0.55 * chest / chest.std()) * line * np.clip(1 + 0.45 * drift(n, 70), 0.1, 2.4) * 0.3 * hard


def tongue(sec, lo, hi, ring):  # t and k
    return air(sec, lo, hi, 1) * fall(sec, ring, 0.0004)


def throws(
    kind, many
):  # kind: "air" (nobody speaks), "breath" (a hard breath with it), "spark" (struck like flint, it catches fire). many: one word, or five from five fingers
    w.seed(2500 + 10 * ("air", "breath", "spark").index(kind) + many)
    x = blank(1.0)
    long, top = (0.42, 0.055) if many == 1 else (0.52, 0.16)
    add(x, swung(long, top, 1.0 if many == 1 else 0.7), LEAD - 0.03, 1.0)
    for i in range(many):
        at = LEAD + 0.045 * i
        add(x, torn(0.50 * w.r.uniform(0.85, 1.15), 0.035), at, 0.27 if many == 1 else 0.15 * w.r.uniform(0.8, 1.2))
        if many > 1:
            add(x, tongue(0.05, 500 * 1.1**i, 5000, 0.007 * w.r.uniform(0.7, 1.4)), at, 0.55 * w.r.uniform(0.7, 1.2))
    if kind == "air":
        add(x, tongue(0.08, 260, 4200, 0.012), LEAD - 0.004, 1.5)  # the sleeve cracks at the end of the arm
    if kind == "breath":
        add(x, tongue(0.05, 1500, 7000, 0.007), LEAD - 0.022, 0.9)
        add(x, breath(0.20, "a", 1.0), LEAD - 0.012, 1.7)
        if many > 1:
            add(x, tongue(0.05, 900, 3800, 0.009), LEAD + 0.165, 0.7)
            add(x, breath(0.20, "e", 0.8), LEAD + 0.180, 1.5)
        else:
            add(x, tongue(0.06, 800, 3200, 0.012), LEAD + 0.185, 0.8)
    if kind == "spark":
        for late, much in ((0.0, 1.0), (0.011, 0.55), (0.019, 0.7)):
            add(x, rock(w.r.uniform(700, 1100), 0.10, 0.03, 1.3, 6000), LEAD - 0.012 + late, 0.55 * much)
            add(x, tongue(0.04, 1800, 9000, 0.0035), LEAD - 0.012 + late, 1.1 * much)
        add(x, w.strongest(w.catches(0.55, 0.030, 0.13, 0.35, 78, 1.3)), LEAD + 0.015, 0.40)
        after = np.exp(-clock(0.5) / 0.13)
        add(x, w.crackles(after, 90, 25, 3900), LEAD + 0.03, 0.8)
    x = near(x, 0.22)
    x = valley(x, 0.9, 0.07, 2600)  # it happens outside, in open land
    return x


def spoken(kind, name=""):
    w.save("tak_spoken" + name, warm(unit(throws(kind, 1)), 1.2), -14.0, less=3, keep_to=-46)
    w.save("take_spoken" + name, warm(unit(throws(kind, 5)), 1.2), -16.5, less=3, keep_to=-46)


# ---- the void
VOID = 0.05  # LEAD of tools/void_sounds.py


def opens():  # space is a skin under tension: it rips open faster and faster, gives way with a deep breath, and something huge hums behind it
    w.seed(2401)
    x = blank(1.6)
    add(x, rips(0.17, 60, 900, 700, 5200), VOID, 1.0)
    t = clock(0.17)
    add(x, np.sin(2 * np.pi * np.cumsum(190 * 4.2 ** (t / 0.17)) / R) * (t / 0.17) ** 1.5 * np.clip((0.17 - t) / 0.003, 0, 1), VOID, 0.35)
    at = VOID + 0.17
    add(x, edge(0.8), at, 1.9)
    add(x, drop(0.5, 420, 70, 0.035, 0.12, 2.2), at, 0.80)
    add(x, sub(1.0, 98, 37, 0.07, 0.24), at, 0.80)
    n = int(1.2 * R)
    add(x, moving(n, bend((0, 3800), (0.10, 1300), (1, 230)), 0.6) * hill(1.2, 0.03, 1, 2.6), at, 0.70)
    t = clock(1.2)
    for f, much, sway in ((note(0, 3), 1.0, 3.1), (note(1, 4), 0.55, 4.3), (note(6, 4), 0.45, 5.2)):  # not of this world: it bends downward
        add(
            x,
            np.sin(2 * np.pi * np.cumsum(f * (1 - 0.06 * t + 0.006 * np.sin(2 * np.pi * sway * t))) / R) * hill(1.2, 0.09, 1.5, 2.2),
            at,
            0.17 * much,
        )
    w.save("opens", warm(unit(valley(x, 1.2, 0.22, 3000)), 1.6), -15.0, less=7, keep_to=-48)


def swallows():  # it is pulled in: a flutter that races upward, and at 0.67 s it is cut off: gone. Then a small, wet, deep gulp
    w.seed(2402)
    x = blank(1.0)
    sec = 0.62
    t = clock(sec)
    u = t / sec
    beat = 0.5 + 0.5 * np.sin(2 * np.pi * np.cumsum(9 * 6.0**u) / R)  # 9 to 54 a second
    add(x, sucked(sec, 240, 4600, 2.0) * (0.35 + 0.65 * beat), VOID, 1.9)
    tone = sum(
        np.sin(2 * np.pi * np.cumsum(f * 3.4 ** (u**2.2)) / R) * a for f, a in ((note(0, 3), 1.0), (note(7, 3), 0.6), (note(1, 4), 0.4))
    )
    add(x, tone * u**2.2 * (0.5 + 0.5 * beat) * np.clip((sec - t) / 0.004, 0, 1), VOID, 0.30)
    add(x, drop(0.22, 90, 210, 0.05, 0.045, 1.6), VOID + sec + 0.018, 0.55)
    add(x, sub(0.3, 120, 50, 0.03, 0.07), VOID + sec + 0.018, 0.6)
    w.save("swallows", warm(unit(near(x, 0.10)), 1.5), -18.5, less=4, keep_to=-46)


def shuts():  # the seam snaps together like a jaw: one hard, dry clap, its weight, and a thread of glass that rises and is gone
    w.seed(2403)
    x = blank(1.5)
    add(x, edge(1.2), VOID, 3.0)
    add(x, drop(0.35, 900, 120, 0.012, 0.055, 3.0), VOID, 0.60)
    add(x, sub(0.7, 150, 41, 0.035, 0.15), VOID, 1.0)
    add(x, edge(0.6), VOID + 0.028, 1.4)
    t = clock(1.1)
    for step, much in ((0, 1.0), (7, 0.7), (13, 0.5), (24, 0.3)):
        q = note(step, 6) * (1 + 0.035 * t)
        add(x, np.sin(2 * np.pi * np.cumsum(q) / R) * np.exp(-t / 0.20) * np.clip(t / 0.012, 0, 1), VOID + 0.015, 0.11 * much)
    w.save("shuts", warm(unit(valley(x, 1.2, 0.16, 3000)), 1.7), -15.5, less=6, keep_to=-46)


if __name__ == "__main__":
    for part in ("words", "hom"):
        (ROOT / part).mkdir(parents=True, exist_ok=True)
    w.OUT = ROOT / "words"
    if len(sys.argv) > 1:  # to compare
        for one in ("air", "breath", "spark"):
            spoken(one, "_" + one)
    else:
        spoken(CHOSEN)
    w.OUT = ROOT / "hom"
    opens()
    swallows()
    shuts()
