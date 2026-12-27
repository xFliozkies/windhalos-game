"""Makes the sounds of the player's life, the God Shard in the chest, in game/sound/life/: it beats, cracks, mends, shatters, and one wakes again.
Everything is worked out here with the tools of word_sounds.py, nothing downloaded. A few seconds, the same result every time.
uv run --with numpy --with scipy tools/life_sounds.py [FOLDER]

Where the moment lies in each file, in seconds: BEATS, CRACKS, BURSTS, WHOLE and WOKEN below. They are short, because a wound cannot be known beforehand.
All tones are those of the God Shard in the ritual: D, and the A over it. The last number of save() is the loudness of the loudest 0.4 s, LUFS; tak_spoken has -13.6, ward_crushed -13.5."""

import sys
import wave
from pathlib import Path
import numpy as np

sys.dont_write_bytecode = True
import word_sounds as w
from word_sounds import R, add, air, bend, blank, clock, fall, glass, hill, moving, near, note, rock, sub, unit, voice, warm

w.OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parent.parent / "game/sound/life"
BEATS = 0.03  # the first thump is at its height
CRACKS = 0.01
BURSTS = 0.40  # in "shatters": before it a beat that stops half way, and SILENCE
SILENCE = 0.12
WHOLE = 1.00  # in "wakes": the splinters are one shard again
WOKEN = 1.90  # in "wakes": the first beat


def rings(f, sec, stay, rise=0.012):  # crystal that is not struck but moved: no blow, only a dark tone with a little of its second one
    t = clock(sec)
    x = np.zeros(len(t))
    for ratio, much, short in ((1, 1.0, 1.0), (1.004, 0.6, 0.9), (2.756, 0.16, 0.4)):
        x += much * np.sin(2 * np.pi * f * ratio * t + w.r.uniform(0, 6)) * np.exp(-t / (stay * short))
    return x * np.sin(np.minimum(t / rise, 1) * np.pi / 2) ** 2


def thump(
    f, sec, stay, body, rise=0.022
):  # one half of a beat: a low push with a soft beginning. body: how much of 150 to 300 Hz, for small loudspeakers
    t = clock(sec)
    p = 2 * np.pi * np.cumsum(f * (1 + 0.32 * np.exp(-t / 0.035))) / R
    x = np.sin(p) * np.exp(-t / stay)
    x += body * (0.50 * np.sin(2 * p + 0.6) + 0.55 * np.sin(3 * p + 1.1) + 0.16 * np.sin(4 * p)) * np.exp(-t / (stay * 0.62))
    x += body * 0.35 * air(sec, 130, 330, 2) * np.exp(-t / 0.035)
    return x * np.sin(np.minimum(t / rise, 1) * np.pi / 2) ** 2


def lub_dub(f=62.0, gap=0.175, second=0.62, crystal=0.055, tone=0):
    x = blank(0.56)
    add(x, thump(f, 0.40, 0.056, 0.85), BEATS - 0.022)
    add(x, thump(f * 1.22, 0.30, 0.044, 0.90, 0.020), BEATS - 0.020 + gap, second)
    add(x, rings(note(tone, 4), 0.45, 0.085), BEATS, crystal)
    add(x, rings(note(tone + 7, 4), 0.30, 0.060), BEATS + gap, crystal * 0.8)
    return x


def beat(k):
    w.seed(2000 + k)
    f, gap, second, crystal, tone = ((62, 0.175, 0.62, 0.060, 0), (60, 0.182, 0.55, 0.045, 7), (64, 0.170, 0.68, 0.052, 0))[k - 1]
    w.save(f"beat_{k}", unit(lub_dub(f, gap, second, crystal, tone)), -21.0, less=2, keep_to=-46)


def splits(
    f, sec, big=1.0
):  # a thick piece of dark glass gives way: a dry tear of a few milliseconds in two or three steps, and the piece answers low and short
    x = blank(sec)
    at = 0.0
    for i in range(3):
        add(x, air(0.06, 500, 3400, 2) * fall(0.06, 0.0045, 0.0010), at, (1.5, 1.1, 0.8)[i])
        add(x, glass(f * (1, 1.32, 1.71)[i], 0.30, 0.13 * big, 0.45, 0.9), at, (0.85, 0.60, 0.45)[i])
        at += w.r.uniform(0.010, 0.026)
    add(x, rock(f / 3, 0.30, 0.22 * big, 0.5, 900), 0, 0.36)
    return x


def splinters(sec, many, lo, hi, early=2.4):  # like shards() of the words, but without its hard blow: they only touch each other
    x = blank(sec + 0.3)
    for at in np.sort(w.r.beta(1.0, early, many)) * sec:
        f = np.exp(w.r.uniform(np.log(lo), np.log(hi)))
        add(x, rings(f, 0.28, w.r.uniform(0.014, 0.050), 0.0016), at, min(w.r.lognormal(-1.1, 0.5), 0.6) * (1 - 0.6 * at / sec))
    return x


def crack(k):
    w.seed(2010 + k)
    x = blank(0.75)
    f = note((0, 3, -2, 5)[k - 1], 4)
    add(x, splits(f, 0.45), CRACKS)
    add(x, sub(0.25, 105, 66, 0.03, 0.045), CRACKS, 0.40)  # the chest around it
    add(x, splinters(0.36, (6, 8, 6, 7)[k - 1], 750, 2300, 1.3), CRACKS + 0.06, 0.42)
    add(x, rings(note((12, 19, 12, 7)[k - 1], 4), 0.28, 0.045, 0.0016), CRACKS + (0.33, 0.38, 0.34, 0.36)[k - 1], 0.06)  # the last one
    x = w.shape(x, lambda q: 1 / np.sqrt(1 + (q / 3000) ** 4))  # it is heard through the body
    w.save(f"crack_{k}", warm(unit(near(x, 0.07)), 1.4), -20.0, less=4, keep_to=-46)


def mends():
    w.seed(2020)
    sec = 1.4
    n = int(sec * R)
    u = np.arange(n) / n
    x = blank(sec)
    back = splinters(0.75, 11, 600, 1900, 2.0)[::-1]  # small cracks run backward and close
    add(x, back, 0.0, 0.22)
    come = np.clip(u / 0.62, 0, 1)
    swell = np.sin(np.pi * np.clip(u / 0.98, 0, 1) ** 1.3) ** 1.6
    for f, much in ((note(0, 4), 1.0), (note(7, 4), 0.50), (note(0, 5), 0.20)):
        for side in (-1, 1):  # two halves that are out of tune come together and are one
            q = f * (1 + side * 0.016 * (1 - come) ** 1.5)
            x += 0.16 * much * np.sin(2 * np.pi * np.cumsum(q) / R) * swell
    x += voice([(note(0, 3), 1.0), (note(7, 3), 0.4)], sec, [(0, "m"), (0.7, "u"), (sec, "u")], 5, 0.0, 0.05) * swell * 0.20
    x += moving(n, bend((0, 260), (0.75, 900), (1, 800)), 0.6) * swell * 0.30
    w.save("mends", unit(near(x, 0.10)), -26.0, less=3, keep_to=-52)


def flies_past(sec, near_at, f):  # one splinter: it turns and sings, goes by, and its tone falls
    t = clock(sec)
    way = (t - near_at) / 0.09
    much = 1 / (1 + way**2)
    q = f * (1 - 0.10 * np.tanh(way))
    x = np.sin(2 * np.pi * np.cumsum(q) / R) * (0.6 + 0.4 * np.sin(2 * np.pi * w.r.uniform(17, 29) * t))
    x = 0.35 * x + 0.8 * moving(len(t), lambda u: f * 1.1 * (1 - 0.25 * np.tanh((u * sec - near_at) / 0.09)), 0.35)
    return x * much * np.clip(t / 0.03, 0, 1) * np.clip((sec - t) / 0.06, 0, 1)


def shatters():
    """The last beat stops in the middle of its second half. SILENCE. At BURSTS the shard breaks: one deep blow, thick glass that goes in three waves outward, splinters that fly past and fall, and the breath goes out."""
    w.seed(2030)
    stop = BURSTS - SILENCE
    x = blank(3.45)
    last = near(unit(lub_dub(59, 0.205, 0.85, 0.06)), 0.05)[: int(stop * R)]
    last *= np.clip((stop - np.arange(len(last)) / R) / 0.012, 0, 1)
    b = blank(3.45 - BURSTS)
    add(b, sub(1.5, 105, note(0, 1) * 1.12, 0.07, 0.36), 0, 1.15)
    add(b, rock(note(0, 2), 1.3, 0.9, 0.9, 1100), 0, 0.85)
    add(b, air(0.16, 350, 4200, 1) * fall(0.16, 0.020, 0.0010), 0, 1.3)
    for at, much, tones in (
        (0.0, 1.0, (0, 6, 13)),
        (0.075, 0.70, (3, 10, 17)),
        (0.19, 0.48, (7, 15, 20)),
    ):  # it breaks, and the pieces break
        for s in tones:
            add(b, glass(note(s, 4), 0.9, 0.42, 0.6, 0.9), at + w.r.uniform(0, 0.014), 0.40 * much)
        add(b, air(0.10, 600, 4600) * fall(0.10, 0.012, 0.0010), at, 0.9 * much)
    add(b, w.shards(1.25, 46, 700, 3000, 2.6, 0.5), 0.02, 0.24)
    for at, f, much in ((0.10, 900, 0.8), (0.24, 1350, 0.6), (0.41, 700, 0.55), (0.66, 1050, 0.35)):
        add(b, flies_past(0.55, 0.16, f), at, much * 0.60)
    add(b, splinters(1.0, 13, 600, 2000, 1.3), 0.85, 0.15)  # far away the last ones come down
    sec = 2.75
    n = int(sec * R)
    u = np.arange(n) / n
    out = np.clip(u / 0.14, 0, 1) ** 1.5 * (1 - u) ** 1.7
    throat = voice(
        [(note(0, 2), 1.0), (note(7, 2), 0.4), (note(0, 3), 0.6)], sec, [(0, "a"), (0.6, "u"), (sec, "m")], 7, 0.25, 0.22, 1.05 - 0.22 * u
    )
    add(b, throat * out, 0.22, 0.62)
    add(b, moving(n, bend((0, 850), (0.3, 420), (1, 130)), 0.8) * out, 0.22, 0.85)
    b = warm(unit(w.tail(near(b, 0.10), 0.01, air(0.01, 200, 900), 0.0)[: len(b)]), 1.8)
    add(x, last, 0, 0.50)
    add(x, b, BURSTS)
    w.save("shatters", x, -14.0, less=4, keep_to=-56)


def wakes():
    w.seed(2040)
    x = blank(2.5)
    back = splinters(0.95, 30, 600, 2300, 2.2)
    back = back[: int(1.0 * R)][::-1] * np.linspace(0.15, 1, int(1.0 * R)) ** 1.4  # the end of "shatters", backward and soft
    back *= np.clip((1.0 - clock(1.0)) / 0.03, 0, 1)
    add(x, back, WHOLE - 1.0, 0.20)
    n = int(1.08 * R)
    pull = hill(1.08, 0.93, 2.0, 1.2)
    add(x, moving(n, bend((0, 240), (0.9, 850), (1, 700)), 0.6) * pull, 0, 0.26)
    for f, much, stay in (
        (note(0, 4), 1.0, 0.55),
        (note(7, 4), 0.36, 0.42),
        (note(0, 5), 0.22, 0.32),
        (note(0, 3), 0.40, 0.6),
    ):  # one tone: it is whole
        add(x, rings(f, 1.5, stay, 0.060), WHOLE - 0.06, 0.34 * much)
    air_ = voice([(note(0, 3), 1.0), (note(7, 3), 0.5)], 1.5, [(0, "m"), (0.5, "u"), (1.5, "m")], 5, 0.0, 0.05)
    add(x, air_ * hill(1.5, 0.45, 1.5, 1.8), 0.65, 0.13)
    x = near(x, 0.12)
    add(x, unit(lub_dub(60, 0.185, 0.55, 0.05)), WOKEN - BEATS, 0.62)
    w.save("wakes", unit(x), -21.0, less=2, keep_to=-48)


def read(path):
    with wave.open(str(path)) as f:
        return np.frombuffer(f.readframes(f.getnframes()), "<i2") / 32768


if __name__ == "__main__":
    w.OUT.mkdir(parents=True, exist_ok=True)
    for i in range(1, 4):
        beat(i)
    for i in range(1, 5):
        crack(i)
    mends()
    shatters()
    wakes()
    for path in sorted(w.OUT.glob("*.wav")):
        y = read(path)
        print("%-12s %5.2f s  %6.1f LUFS  peak %5.1f dB" % (path.stem, len(y) / R, w.loudest(y), 20 * np.log10(np.abs(y).max())))
