"""Second round of the sounds of "tak", "take", "ren" and the void (hom), 2026-12-27. Uses the materials of word_sounds.py, nothing downloaded.
uv run --with numpy --with scipy tools/skill_sounds.py [FOLDER]   writes FOLDER/words/*.wav and FOLDER/hom/*.wav (without FOLDER: game/sound)

What makes them stronger, not only louder:
- every blow is built from four parts: an edge (some ms, above 2 kHz), a body whose tone falls (100 to 900 Hz), a weight (below 90 Hz), and a tail that is over soon
- before a great blow the air is sucked in, then nothing at all for a moment
- a row of blows climbs: "take" is a run upward and ends on the lowest and heaviest
- what is heard most has several takes ("tak": four)
Seals and the struggle in the hands stay as they are: they must be alike for all words. The times inside the files are those of the old ones."""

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
    crumbs,
    drift,
    fall,
    glass,
    hill,
    moving,
    near,
    note,
    rock,
    shape,
    sub,
    unit,
    valley,
    voice,
    warm,
)

ROOT = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parent.parent / "game/sound"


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


# ---- "tak"
def tak_spoken():  # the same hard throat, but now it is flung: a whip at the release, an octave below it, and the burning word tears away through the air
    w.seed(2101)
    x = blank(0.95)
    add(x, air(0.05, 2200, 8500) * fall(0.05, 0.007, 0.0003), LEAD - 0.030, 1.6)  # t
    sec = 0.24
    t = clock(sec)
    glide = 1.0 + 0.24 * np.exp(-t / 0.035) - 0.14 * t / sec
    v = voice(
        [(note(0, 2), 1.0), (note(0, 3), 1.0), (note(7, 3), 0.45), (note(0, 1), 0.35)], sec, [(0, "a"), (sec, "a")], 5, 0.95, 0.12, glide
    )
    v = np.tanh(1.8 * v) * np.clip(t / 0.005, 0, 1) * np.clip((sec - t) / 0.016, 0, 1)
    add(x, v, LEAD - 0.015, 1.15)
    add(x, air(0.07, 1000, 3600) * fall(0.07, 0.013), LEAD + 0.250, 1.5)  # k
    add(x, drop(0.30, 230, 62, 0.030, 0.075, 2.0), LEAD - 0.005, 0.55)
    n = int(0.52 * R)
    flies = moving(n, bend((0, 900), (0.12, 3600), (0.45, 1900), (1, 520)), 0.40) * hill(0.52, 0.045, 1.2, 2.4)
    add(x, flies * np.clip(1 + 0.55 * drift(n, 42), 0.05, 2.4), LEAD, 0.85)
    w.save("tak_spoken", warm(unit(near(x, 0.16)), 1.7), -12.6, less=4)


def tak_breaks(k):  # edge, falling body, weight; 0.10 s later the word itself snaps in two; its glow rings out as a wrong, hot chord
    w.seed(2110 + k)
    luck = (1.0, 0.94, 1.06, 0.98)[k - 1]
    x = blank(1.5)
    add(x, edge(1.15), LEAD, 2.9)
    add(x, drop(0.40, 760 * luck, 104 * luck, 0.017, 0.070, 3.2), LEAD, 0.62)
    add(x, rock(note(3, 2) * luck, 0.8, 0.45, 0.8, 2400), LEAD, 0.55)
    add(x, sub(0.7, 165, 43, 0.045, 0.16), LEAD, 0.85)
    snap = LEAD + (0.100, 0.108, 0.094, 0.104)[k - 1]
    add(x, edge(0.9), snap, 1.9)
    add(x, drop(0.16, 1500 * luck, 330 * luck, 0.010, 0.030, 2.4), snap, 0.42)
    for step, much in ((0, 1.0), (6, 0.7), (13, 0.5)):  # D, G sharp, E flat: Wrath's half-step that hurts
        add(x, glass(note(step, 5) * luck, 0.7, 0.55, 0.5, 0.5), LEAD + 0.012, 0.13 * much)
    add(x, crumbs(0.65, lambda u: 110 * (1 - u) ** 2, 1100, 6000), LEAD + 0.05, 0.26)
    n = int(0.5 * R)
    add(x, moving(n, bend((0, 5200), (0.3, 2600), (1, 1000)), 0.8) * fall(0.5, 0.11, 0.004), LEAD + 0.01, 0.60)  # it hisses
    w.save(f"tak_breaks_{k}", warm(unit(valley(x, 1.3, 0.17)), 1.8), -13.4, less=5, keep_to=-44)


# ---- "take"
def take_spoken():  # the shout, and under it five flicks, one for each finger, every one higher (many.gd: LEAVES 0.06, APART 0.045)
    w.seed(2201)
    x = blank(0.85)
    add(x, air(0.05, 2200, 8500) * fall(0.05, 0.008, 0.0003), LEAD - 0.02, 1.4)  # t
    for at, sec, mouth, much, lift in ((0.0, 0.135, "a", 1.0, 1.0), (0.185, 0.17, "e", 1.0, 1.12)):
        t = clock(sec)
        glide = lift * (1 + 0.16 * np.exp(-t / 0.03) - 0.10 * t / sec)
        v = voice([(note(0, 2), 0.8), (note(0, 3), 1.0), (note(7, 3), 0.5)], sec, [(0, mouth), (sec, mouth)], 4, 0.9, 0.13, glide)
        add(x, np.tanh(1.6 * v) * np.clip(t / 0.005, 0, 1) * np.clip((sec - t) / 0.03, 0, 1), LEAD + at, 0.95 * much)
    add(x, air(0.05, 1100, 4200) * fall(0.05, 0.009), LEAD + 0.170, 1.2)  # k
    for i in range(5):
        at = LEAD + 0.045 * i
        sec = 0.16
        up = 1.22**i
        add(x, moving(int(sec * R), bend((0, 700 * up), (0.25, 2300 * up), (1, 900 * up)), 0.38) * hill(sec, 0.028, 1.2, 2.0), at, 0.62)
        add(x, air(0.03, 2500, 9000) * fall(0.03, 0.0025, 0.0002), at + 0.004, 0.40)
    add(x, drop(0.25, 200, 84, 0.03, 0.06, 1.8), LEAD, 0.35)
    w.save("take_spoken", warm(unit(near(x, 0.15)), 1.6), -16.0, less=5)


def take_breaks(k):  # 75 ms apart: D, F, A, D run upward, each harder; the fifth is the lowest D and lands with all its weight
    w.seed(2210 + k)
    last = k == 5
    f = note((0, 3, 7, 12, 0)[k - 1], 4 if not last else 3)
    grow = (k - 1) / 4
    x = blank(1.1)
    add(x, edge(0.8 + 0.4 * grow), LEAD, 1.9 + 0.7 * grow)
    add(x, drop(0.20 if not last else 0.40, f * 3.2, f, 0.008, 0.026 if not last else 0.085, 2.6), LEAD, 0.42 if not last else 0.60)
    add(x, rock(f, 0.30, 0.12 if not last else 0.30, 1.0, 3600), LEAD, 0.60)
    add(x, glass(f * 4, 0.35, 0.18 if not last else 0.40, 0.5, 0.3), LEAD + 0.002, 0.16)
    add(x, crumbs(0.20 if not last else 0.55, lambda u: 80 * (1 - u) ** 2, 1200, 5600), LEAD + 0.02, 0.24)
    if last:
        add(x, sub(0.6, 170, 46, 0.04, 0.14), LEAD, 1.0)
        add(x, edge(0.8), LEAD + 0.085, 1.3)
        x = valley(x, 1.0, 0.18)
    w.save(f"take_breaks_{k}", warm(unit(x), 2.0), (-21.5, -20.8, -20.1, -19.4, -16.0)[k - 1], less=4, keep_to=-42)


# ---- "ren"
SHOUTS = 0.22  # GASP in voice.gd


def ren_shout():  # a gasp, nothing, and then the voice is there at once: it bursts, it does not swell. An octave higher somebody screams in it, and the hills throw the word back twice
    w.seed(2301)
    x = blank(2.1)
    add(x, sucked(0.18, 380, 3600, 1.7), 0.0, 0.55)
    sec = 1.15
    t = clock(sec)
    way = [(0, "r"), (0.055, "r"), (0.090, "ae"), (0.46, "ae"), (0.58, "n"), (sec, "n")]
    glide = np.interp(t, [0, 0.05, 0.13, 0.50, sec], [0.84, 1.00, 1.14, 1.02, 0.86])
    v = voice([(note(0, 2), 1.0), (note(0, 3), 1.0), (note(7, 3), 0.6), (note(0, 1), 0.45)], sec, way, 5, 0.95, 0.05, glide)
    scream = voice([(note(0, 4), 1.0), (note(6, 4), 0.5)], sec, way, 4, 1.0, 0.16, glide * (1 + 0.05 * np.exp(-((t - 0.13) ** 2) / 0.004)))
    v = shape(v, lambda f: (np.maximum(f, 60) / 500) ** 0.5)
    level = np.interp(t, [0, 0.006, 0.05, 0.09, 0.42, 0.58, 0.80, sec], [0, 0.70, 0.70, 1.0, 0.92, 0.42, 0.18, 0])
    rolls = np.where(t < 0.075, 0.60 + 0.40 * np.cos(2 * np.pi * 30 * t), 1.0)
    word = np.tanh(2.0 * (unit(v) + 0.42 * scream * np.interp(t, [0, 0.07, 0.12, 0.40, 0.52], [0, 0, 1, 0.8, 0]))) * level * rolls
    add(x, word, SHOUTS, 1.0)
    add(x, edge(1.0), SHOUTS, 2.2)  # the air itself cracks
    add(x, drop(0.5, 300, 52, 0.045, 0.14, 2.2), SHOUTS, 0.65)
    add(x, sub(1.0, 105, 36, 0.09, 0.30), SHOUTS, 0.80)
    n = int(1.2 * R)
    rush = (
        moving(n, bend((0, 2600), (0.12, 1300), (0.5, 480), (1, 170)), 0.75)
        * hill(1.2, 0.05, 1.0, 2.2)
        * np.clip(1 + 0.35 * drift(n, 13), 0.2, 2)
    )
    add(x, rush, SHOUTS, 0.60)  # the ring runs out over the land
    far = shape(np.r_[word, np.zeros(R // 4)], w.band(180, 1300, 1))
    for at, much in ((0.47, 0.20), (0.86, 0.12)):  # the hills answer with the word
        add(x, far / np.abs(far).max(), SHOUTS + at, much)
    x = valley(x, 1.5, 0.14, 1700)
    x[int(0.183 * R) : int(SHOUTS * R)] = 0  # nothing at all
    w.save("ren_shout", warm(unit(x), 1.8)[: int(2.5 * R)], -11.8, less=5, keep_to=-46)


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
    n = int(sec * R)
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
    tak_spoken()
    take_spoken()
    ren_shout()
    for i in range(1, 5):
        tak_breaks(i)
    for i in range(1, 6):
        take_breaks(i)
    w.OUT = ROOT / "hom"
    opens()
    swallows()
    shuts()
