"""Makes the sounds of two of the gravest words of Wrath, "rag mulu" (game/words/ward.gd) and "tak mor" (game/words/rift.gd), in game/sound/words/.
Everything is worked out here, nothing downloaded: glass, stone, earth, a throat, a heart. About half a minute, the same result every time.
uv run --with numpy --with scipy tools/word_sounds.py [FOLDER]

Blows come LEAD seconds after the beginning of a file, as in all sounds of the words (cast.gd). The last number of save() is the loudness of the loudest 0.4 s, LUFS;
for comparison: tak_breaks -14.8, rag_breaks -16.2, rag_spoken -11.7 (all are measured and printed at the end)."""

import sys
import wave
from pathlib import Path
import numpy as np
from scipy import signal

R = 48000
LEAD = 0.10
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parent.parent / "game/sound/words"
BEAT = 2 * np.pi / 2.6  # seconds from one heartbeat to the next: burns() in ward.gd
r = np.random.default_rng(1)  # each sound gets a seed of its own


# ---- tools
def note(steps, octave=1):  # half-steps over D of an octave: D1 = 36.7 Hz
    return 36.708 * 2 ** (octave - 1 + steps / 12)


def clock(sec):
    return np.arange(int(sec * R)) / R


def blank(sec):
    return np.zeros(int(sec * R))


def add(into, x, at, gain=1.0):
    i = int(at * R)
    n = min(len(x), len(into) - i)
    if n > 0:
        into[i : i + n] += x[:n] * gain


def unit(x):
    return x / np.abs(x).max()


def shape(x, curve):  # any filter, given as a function of the tone in Hz; circular, so loops stay loops
    return np.fft.irfft(np.fft.rfft(x) * curve(np.fft.rfftfreq(len(x), 1 / R)), len(x))


def band(lo, hi, steep=2):
    return lambda f: 1 / np.sqrt(1 + (lo / np.maximum(f, 1)) ** (2 * steep)) / np.sqrt(1 + (f / hi) ** (2 * steep))


def peaks(*of):  # (Hz, width in Hz, height)
    return lambda f: sum(h / np.sqrt(1 + ((f - c) / (w / 2)) ** 2) for c, w, h in of)


def air(sec, lo, hi, steep=2):
    x = shape(r.standard_normal(int(sec * R)), band(lo, hi, steep))
    return x / x.std() * 0.3


def drift(n, speed):  # a slow random line round 0, spread 1, circular
    x = shape(r.standard_normal(n), lambda f: np.exp(-((f / speed) ** 2)))
    return x / x.std()


def bend(*points):  # a line through (place 0..1, Hz)
    p = np.array(points)
    return lambda u: np.exp(np.interp(u, p[:, 0], np.log(p[:, 1])))


def moving(n, line, wide=0.5):  # air whose middle tone follows a line
    size, hop = 2048, 512
    x = r.standard_normal(n + size)
    out = np.zeros(n + size)
    w = np.hanning(size)
    f = np.fft.rfftfreq(size, 1 / R) + 1
    for i in range(0, n, hop):
        mid = line(i / n)
        out[i : i + size] += w * np.fft.irfft(
            np.fft.rfft(x[i : i + size] * w) * np.exp(-0.5 * (np.log2(f / mid) / wide) ** 2) * np.sqrt(900 / mid)
        )
    return unit(out[size // 2 : size // 2 + n])


def hill(sec, top, up=2.0, down=2.0):  # rises to 1 at `top` seconds and falls to 0
    t = clock(sec)
    return np.where(t < top, np.clip(t / top, 0, 1) ** up, np.clip((sec - t) / (sec - top), 0, 1) ** down)


def fall(sec, ring, rise=0.0008):
    t = clock(sec)
    return np.exp(-t / ring) * np.minimum(t / rise, 1)


def warm(x, much):  # overtones of a low tone, so that small loudspeakers show it too
    return np.tanh(x * much) / np.tanh(much)


# ---- materials
def sub(sec, f0, f1, slide, ring):  # what one feels: a low tone that falls to its place
    t = clock(sec)
    x = np.sin(2 * np.pi * np.cumsum(f1 + (f0 - f1) * np.exp(-t / slide)) / R) * np.exp(-t / ring) * np.minimum(t / 0.004, 1)
    return warm(x, 1.8)


def rock(f, sec, ring=1.0, rough=0.4, dark=1300):  # a mass of stone is struck: low, crowded tones and a dull blow
    x = blank(sec)
    t = clock(sec)
    for ratio, much, stay in ((1, 1, 1), (1.47, 0.55, 0.6), (2.09, 0.42, 0.5), (2.56, 0.30, 0.36), (3.39, 0.22, 0.27), (4.61, 0.15, 0.2)):
        q = f * ratio * r.uniform(0.96, 1.04) * (1 + 0.22 * np.exp(-t / 0.02))
        x += much * np.sin(2 * np.pi * np.cumsum(q) / R + r.uniform(0, 6)) * np.exp(-t / (0.30 * ring * stay))
    x += rough * air(sec, 90, dark, 1) * np.exp(-t / 0.045) * 3
    return warm(x * np.minimum(t / 0.002, 1), 1.3)


def crumbs(sec, many, lo, hi, dry=0.5):  # many small stones. many(u): how many a second at a place 0..1 of its length
    x = blank(sec + 0.12)
    at = 0.0
    while True:
        at += r.exponential(1 / max(many(at / sec), 0.5))
        if at >= sec:
            return x
        ring = r.uniform(0.003, 0.016)
        t = clock(0.09)
        f = np.exp(r.uniform(np.log(lo), np.log(hi)))
        c = (np.sin(2 * np.pi * f * t + r.uniform(0, 6)) + 0.5 * np.sin(2 * np.pi * f * 1.62 * t + r.uniform(0, 6))) * np.exp(-t / ring)
        c += dry * r.standard_normal(len(t)) * np.exp(-t / 0.0016)
        add(x, c * np.minimum(t / 0.0003, 1), at, r.lognormal(-1.0, 0.75))


def grinds(sec, force, slow=26.0, deep=1.0):
    """Rock moves on rock: it sticks and slips, a stumbling row of jerks in a large body, and between them it rubs. force(u): how hard, 0..1."""
    n = int(sec * R)
    u = np.arange(n) / n
    much = force(u)
    jerks = np.zeros(n)
    at = 0.01
    while at < sec - 0.02:
        jerks[int(at * R)] += r.lognormal(0, 0.7) * r.choice([-1, 1])
        at += r.lognormal(0, 0.45) / (slow * (0.6 + 1.0 * much[int(at * R)]))
    tones = [
        (r.uniform(0.9, 1.1) * f / deep, w, h)
        for f, w, h in ((62, 22, 1.0), (97, 30, 0.9), (158, 50, 0.8), (260, 90, 0.55), (430, 150, 0.4), (760, 300, 0.22))
    ]
    body = shape(np.r_[jerks, np.zeros(R // 4)], peaks(*tones))[:n]
    rub = shape(r.standard_normal(n), band(70 / deep, 900 / deep, 1)) * np.clip(0.6 + 0.6 * drift(n, 11) + 0.35 * drift(n, 47), 0, 3)
    return (body / body.std() + 0.55 * rub / rub.std()) * much * 0.3


def glass(f, sec, ring=1.0, hard=0.4, thick=0.0):  # thick: how much the lower, wrong tones of a heavy piece are heard
    t = clock(sec)
    x = np.zeros(len(t))
    for k, (ratio, much) in enumerate(((1, 1.0), (2.756, 0.42), (5.404, 0.20), (8.93, 0.09), (0.587, thick), (1.71, thick * 0.8))):
        q = f * ratio * (1 + r.normal(0, 0.002 * k))
        if q < 15000 and much > 0:
            for split in (-0.4, 0.4):
                tone = np.sin(2 * np.pi * (q + split * (1 + k)) * t + r.uniform(0, 6.28))
                x += 0.5 * much * hard ** min(k, 3) * tone * np.exp(-t * (2.2 + 2.6 * k) / ring)
    return (x + air(sec, 2200, 9000) * np.exp(-t / 0.003) * 0.35 * hard) * np.minimum(t / 0.0008, 1)


def shards(sec, many, lo, hi, early=2.4, ring=0.5):  # small pieces of crystal, most of them at the beginning
    x = blank(sec + 0.4)
    for at in np.sort(r.beta(1.0, early, many)) * sec:
        f = np.exp(r.uniform(np.log(lo), np.log(hi)))
        add(x, glass(f, 0.35, ring * r.uniform(0.10, 0.45), 0.7, 0.3), at, r.lognormal(-1.1, 0.7))
    return x


def presses(sec, first, last, lo, hi):  # crystal under force: it ticks, closer and closer
    x = blank(sec + 0.1)
    at = 0.0
    while at < sec - 0.01:
        u = at / sec
        f = np.exp(r.uniform(np.log(lo), np.log(hi)))
        add(
            x,
            glass(f, 0.08, 0.05, 0.9, 0.5) + 0.25 * air(0.08, 2500, 9000) * fall(0.08, 0.001),
            at,
            r.lognormal(-0.9, 0.5) * (0.25 + 0.75 * u),
        )
        at += r.uniform(0.4, 1.6) / (first * (last / first) ** u)
    return x


MOUTH = {  # how a throat colors a tone
    "m": ((250, 90, 1.0), (620, 160, 0.16), (1900, 300, 0.03)),
    "u": ((330, 90, 1.0), (720, 120, 0.42), (2250, 300, 0.07), (3000, 400, 0.04)),
    "a": ((680, 150, 1.0), (1120, 180, 0.75), (2500, 330, 0.24), (3300, 420, 0.14), (4300, 700, 0.06)),
}


def voice(freqs, sec, way, singers=6, growl=0.0, breath=0.05, glide=1.0):  # the throat of something large. way: [(seconds, mouth)]
    n = int(sec * R)
    t = clock(sec)
    x = np.zeros(n)
    for f, much in freqs:
        for _ in range(singers):
            q = f * glide * (1 + 0.0022 * drift(n, 1.3) + 0.0011 * drift(n, 5.0)) * 2 ** (r.normal(0, 0.05) / 12)
            p = 2 * np.pi * (np.cumsum(q) / R + r.uniform())
            top = int(min(5200 / f, 90))
            s = sum(np.sin(k * p + 0.7 * k * k / top) / k**1.12 for k in range(1, top + 1))
            x += much * s * (1 + growl * np.sin(p / 2) * (1 + 0.4 * drift(n, 7))) / singers
    x += breath * r.standard_normal(n) * 4
    out = np.zeros(n)
    at = [w[0] for w in way]
    for i, (_, m) in enumerate(way):
        part = shape(x, peaks(*MOUTH[m]))
        out += part / part.std() * np.interp(t, at, np.eye(len(way))[i])
    return unit(out)


def tail(x, sec, wet, much):
    n = int(sec * R)
    x = np.r_[x, np.zeros(n)]
    size = len(x) + n
    wet = wet / np.sqrt((wet**2).sum())
    return x + much * np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(wet, size), size)[: len(x)]


def near(x, much=0.10):  # the short, dry space between body and hands
    w = air(0.16, 300, 4200) * np.exp(-clock(0.16) / 0.030)
    w[: int(0.004 * R)] = 0
    return tail(x, 0.16, w, much)


def valley(x, sec=2.0, much=0.30, dark=2000):  # open land: single answers of far slopes in a dark, soft tail
    w = air(sec, 90, dark, 1) * np.exp(-clock(sec) * 6.0 / sec) * 0.6
    w[: int(0.045 * R)] = 0
    for at, loud_ in ((0.21, 1.0), (0.37, 0.75), (0.62, 0.8), (0.98, 0.5), (1.41, 0.35)):
        if at < sec - 0.2:
            add(w, air(0.12, 110, dark * (1 - at * 0.45), 1) * hill(0.12, 0.02, 1, 2), at, 9 * loud_ * np.exp(-at * 2.0 / sec))
    return tail(x, sec, w, much)


# ---- into the file
def ear(x):  # ITU-R BS.1770
    b = signal.lfilter([1.53512485958697, -2.69169618940638, 1.19839281085285], [1, -1.69065929318241, 0.73248077421585], x)
    return signal.lfilter([1, -2, 1], [1, -1.99004745483398, 0.99007225036621], b)


def loudest(x, sec=0.4):
    p = np.cumsum(np.r_[0, ear(x) ** 2])
    n = min(int(sec * R), len(x))
    return -0.691 + 10 * np.log10(((p[n:] - p[:-n]) / n).max())


def save(
    name, x, to, less=6.0, keep_to=-50, loop=False
):  # less: so many dB less below 130 Hz, or small loudspeakers show nothing of the blow
    if not loop:
        x = shape(np.r_[x, np.zeros(R // 5)], lambda f: 1 - (1 - 10 ** (-less / 20)) / (1 + (f / 130) ** 3))
        x = signal.sosfilt(signal.butter(2, 28, "high", fs=R, output="sos"), x)
        keep = np.nonzero(np.abs(x) > np.abs(x).max() * 10 ** (keep_to / 20))[0][-1] + 1
        x = x[:keep].copy()
        n = min(int(0.25 * R), len(x) // 4)
        x[-n:] *= 0.5 + 0.5 * np.cos(np.linspace(0, np.pi, n))
        x[:96] *= np.linspace(0, 1, 96)
        x[-1] = 0
    for _ in range(4):  # the tips are rounded off, never cut
        x = x * 10 ** ((to - loudest(x)) / 20)
        x = np.where(np.abs(x) > 0.5, np.sign(x) * (0.5 + 0.30 * np.tanh((np.abs(x) - 0.5) / 0.30)), x)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(R)
        f.writeframes((x * 32767).round().astype("<i2").tobytes())


def seed(n):
    global r
    r = np.random.default_rng(n)


# ---- "rag mulu"
def ward_sinks():  # 0 to 0.24 s: the word goes into their own chest. Its mouth is closed by the body, and the heart is struck, once
    seed(1001)
    x = blank(1.3)
    sec = 0.26
    t = clock(sec)
    v = voice(
        [(note(0, 2), 1.0), (note(7, 2), 0.5), (note(0, 3), 0.5)],
        sec,
        [(0, "a"), (0.10, "a"), (0.24, "m")],
        5,
        0.8,
        0.08,
        1 - 0.22 * t / sec,
    )
    add(x, v * np.clip(t / 0.015, 0, 1) * np.clip((sec - t) / 0.05, 0, 1), 0, 0.75)
    n = int(sec * R)
    add(x, moving(n, bend((0, 1500), (1, 190)), 0.6) * (np.arange(n) / n) ** 1.2 * np.clip((sec - t) / 0.02, 0, 1), 0, 0.6)
    add(x, sub(0.9, 105, 48, 0.05, 0.17), 0.24, 1.25)
    add(x, air(0.20, 90, 420, 1) * fall(0.20, 0.040, 0.003), 0.24, 1.6)
    add(x, rock(note(0, 2), 0.7, 0.6, 0.3, 500), 0.245, 0.5)
    save("ward_sinks", warm(unit(near(x, 0.12)), 1.8), -14.0, less=4)


def ward_crushed():  # it begins 0.90 s before the shard gives way: pressure, then a short, thick crack close to the face, and pieces between fingers
    seed(1002)
    x = blank(1.9)
    add(x, presses(0.88, 7, 60, 900, 3400), 0, 0.30)
    t = clock(0.9)
    strain = sum(np.sin(2 * np.pi * np.cumsum(f * (1 + 0.055 * (t / 0.9) ** 2)) / R + r.uniform(0, 6)) for f in (587, 622, 1245, 1870))
    add(
        x,
        strain * (t / 0.9) ** 2.2 * (1 + 0.5 * np.sin(2 * np.pi * np.cumsum(17 + 22 * t) / R)) * np.clip((0.9 - t) / 0.01, 0, 1),
        0,
        0.045,
    )
    add(x, grinds(0.9, lambda u: u**1.6, 55, 0.35), 0, 0.20)
    add(x, air(0.10, 900, 6500) * fall(0.10, 0.010), 0.9, 1.1)
    for f in (740, 1108, 1661):
        add(x, glass(f, 0.5, 0.20, 0.8, 0.9), 0.9 + r.uniform(0, 0.012), 0.42)
    add(x, rock(note(5, 3), 0.4, 0.35, 0.5), 0.9, 0.6)
    add(x, shards(0.55, 34, 1300, 5200, 3.0, 0.45), 0.905, 0.34)
    save("ward_crushed", warm(unit(near(x, 0.18)), 1.5), -14.0, less=5)


def ward_opens():  # the great moment. "mulu": two soft, wide syllables from below; heat goes out in all directions, and nine pieces begin to ring
    seed(1003)
    x = blank(3.0)
    add(x, sub(1.4, 100, note(0, 1) * 1.1, 0.07, 0.36), LEAD, 1.0)
    add(x, rock(note(0, 2), 1.2, 0.9, 0.5, 900), LEAD, 0.5)
    sec = 1.35
    t = clock(sec)
    say = np.interp(t, [0, 0.05, 0.40, 0.52, 0.64, 1.0, sec], [0, 0.55, 1, 0.45, 1, 0.75, 0])
    v = voice(
        [(note(0, 1), 0.9), (note(0, 2), 1.0), (note(7, 2), 0.8), (note(0, 3), 0.6), (note(3, 3), 0.35)],
        sec,
        [(0, "m"), (0.10, "m"), (0.24, "u"), (0.46, "u"), (0.52, "m"), (0.60, "u"), (sec, "u")],
        7,
        0.7,
        0.12,
        1.0 + 0.05 * np.sin(np.pi * t / sec),
    )
    add(x, v * say, LEAD - 0.02, 1.25)
    n = int(2.3 * R)
    heat = (
        moving(n, bend((0, 240), (0.16, 1500), (0.45, 900), (1, 300)), 0.85)
        * hill(2.3, 0.30, 1.2, 2.4)
        * np.clip(1 + 0.3 * drift(n, 13), 0, 2)
    )
    add(x, heat, LEAD - 0.03, 1.0)
    for i in range(9):  # one after the other finds its place in the round
        tone = note((0, 7, 12, 15, 19, 24, 27, 31, 36)[i], 4)
        g = glass(tone, 1.7, 1.1, 0.35, 0.25)
        add(x, g * np.minimum(clock(1.7) / 0.05, 1), LEAD + 0.05 + 0.062 * i * r.uniform(0.7, 1.3), 0.13 * (1 - 0.05 * i))
    save("ward_opens", warm(unit(valley(x, 1.8, 0.30)), 1.6), -11.5, less=5, keep_to=-46)


def ward_hums():
    """A loop of nine heartbeats, 21.7 s. The heart beats where burns() in ward.gd is brightest, if the loop runs with main.time. Over it the glass, each tone with a breath of its own."""
    seed(1004)
    n = int(round(9 * BEAT * R))
    t = np.arange(n) / R
    sec = n / R
    whole = lambda f: np.round(f * sec) / sec  # whole turns: the end meets the beginning
    x = np.zeros(n)
    for f, much in (
        (note(0, 3), 0.50),
        (note(7, 3), 0.55),
        (note(0, 4), 0.60),
        (note(3, 4), 0.20),
        (note(7, 4), 0.34),
        (note(0, 5), 0.20),
        (note(7, 5), 0.09),
    ):
        breath = np.clip(0.55 + 0.32 * drift(n, 0.16), 0.08, 1.5)
        rubs = 1 + 0.10 * drift(n, 9)  # like a wet finger on a glass
        for part, p_much in ((1, 1.0), (2.756, 0.10)):
            x += much * p_much * breath * rubs * np.sin(2 * np.pi * whole(f * part) * t + r.uniform(0, 6))
    hot = shape(r.standard_normal(n), band(350, 1400, 1))
    x += 0.10 * hot / hot.std() * np.clip(1 + 0.4 * drift(n, 0.5), 0.2, 2)
    x /= x.std()
    for i in range(9):
        for late, much in ((0.0, 1.0), (0.27, 0.55)):
            b = sub(0.6, 88, 52, 0.04, 0.085) + 0.5 * air(0.6, 80, 260, 1) * fall(0.6, 0.05, 0.004)
            at = int(((i + 0.25) * BEAT + late - 0.02) * R)
            np.add.at(x, (at + np.arange(len(b))) % n, b * much * 1.5)
    save("ward_hums", x, -24.0, loop=True)


def ward_catches(
    k,
):  # it whistles in for 0.10 s, stands with a clang like nothing else in the game, and trembles until it is let go, 0.19 s later
    seed(1010 + k)
    f = (1397, 1245, 1568)[k - 1]
    x = blank(1.3)
    n = int(0.10 * R)
    add(x, moving(n, bend((0, 1200), (1, 5200)), 0.35) * (np.arange(n) / n) ** 2, 0, 0.7)
    add(x, air(0.06, 2500, 12000) * fall(0.06, 0.0035, 0.0002), LEAD, 1.5)
    add(x, glass(f, 1.1, 0.55, 0.95, 0.75), LEAD, 1.0)
    add(x, glass(f * 1.335, 1.1, 0.40, 0.95, 0.4), LEAD + 0.004, 0.65)  # two hard things: the blow has a tone of its own
    add(x, rock(note(0, 3), 0.35, 0.30, 0.6, 1800), LEAD, 0.75)
    t = clock(0.24)
    hold = np.clip(t / 0.02, 0, 1) * np.clip((0.215 - t) / 0.02, 0, 1)
    shiver = 0.5 + 0.5 * np.sign(np.sin(2 * np.pi * np.cumsum(36 + 60 * t) / R)) * 0.9
    shiver = np.convolve(shiver, np.ones(60) / 60, "same")
    strain = sum(np.sin(2 * np.pi * np.cumsum(f * q * (1 + 0.10 * t / 0.2)) / R) / q for q in (1.0, 1.51, 2.27)) + 0.8 * air(
        0.24, 2000, 6500
    )
    add(x, strain * hold * shiver, LEAD + 0.015, 0.34)
    add(x, shards(0.25, 5, 2500, 6000, 1.5), LEAD + 0.20, 0.12)
    save(f"ward_catch_{k}", warm(unit(near(x, 0.15)), 1.3), -12.5, less=8, keep_to=-44)


FLIES = 1.60  # the longest way (Shell.catch)


def ward_flies():  # at FLIES seconds it strikes: a shorter way begins later in the file. It flutters, faster and faster; for the last 0.30 s it screams evenly and climbs: now jump
    seed(1020)
    t = clock(FLIES)
    n = len(t)
    left = FLIES - t
    f = 330 * 2 ** (0.75 * t / (FLIES - 0.3))
    f = np.where(left < 0.30, 330 * 2 ** (0.75 + 1.15 * (1 - left / 0.30)), f)
    p = 2 * np.pi * np.cumsum(f) / R
    tone = np.sin(p) + 0.6 * np.sin(1.5 * p + 1) + 0.45 * np.sin(2 * p) + 0.3 * np.sin(2.76 * p)
    flutter = 0.5 + 0.5 * np.sin(2 * np.pi * np.cumsum(8 + 9 * t / FLIES) / R)
    even = np.clip((0.32 - left) / 0.04, 0, 1)
    u = t / FLIES
    hot = moving(n, lambda v: float(np.interp(v, [0, 1 - 0.3 / FLIES, 1], [700, 1500, 3800])), 0.55)
    x = tone * 0.30 * (0.25 + 0.75 * np.maximum(flutter, even)) + hot * 1.0 * (0.45 + 0.55 * np.maximum(flutter, even))
    x *= (0.30 + 0.70 * u**1.3) * (1 + 0.35 * even) * np.clip(left / 0.012, 0, 1)
    save("ward_flies", warm(unit(x), 1.5), -15.0, less=6, keep_to=-80)


def ward_strikes(k):  # a piece as long as a forearm bursts on the ground: crystal first, a small dull blow, splinters that hop away
    seed(1030 + k)
    x = blank(1.2)
    add(x, air(0.08, 1500, 9500) * fall(0.08, 0.008), LEAD, 1.2)
    for f in np.array([830, 1180, 1990]) * (1.0, 0.89, 1.12)[k - 1]:
        add(x, glass(f, 0.5, 0.22, 0.85, 0.7), LEAD + r.uniform(0, 0.008), 0.42)
    add(x, rock(note((0, 3, 5)[k - 1], 3), 0.5, 0.45, 0.7), LEAD, 0.75)
    add(x, sub(0.35, 130, 62, 0.03, 0.08), LEAD, 0.55)
    add(x, shards(0.75, 26, 1600, 6200, 3.0, 0.5), LEAD + 0.012, 0.36)
    add(x, crumbs(0.7, lambda u: 38 * (1 - u) ** 2, 500, 2600), LEAD + 0.05, 0.13)
    save(f"ward_strikes_{k}", warm(unit(valley(x, 0.9, 0.20)), 1.4), -15.5, less=6, keep_to=-44)


JOINS = 1.35


def ward_joins():  # nine come home, one after the other, higher and closer; at 1.35 s they are one: a single clear tone, shut at once; at 1.70 s it is in the chest, and skin turns to stone
    seed(1040)
    x = blank(3.0)
    n = int(JOINS * R)
    u = np.arange(n) / n
    add(x, moving(n, bend((0, 380), (0.7, 1100), (1, 3000)), 0.6) * u**1.7 * np.clip((1 - u) / 0.01, 0, 1), 0, 0.75)
    for i in range(9):
        at = JOINS * (1 - (1 - (i + 0.6) / 9.6) ** 1.5) * 0.985
        add(x, glass(note((0, 3, 7, 12, 15, 19, 24, 27, 31)[i], 4), 0.45, 0.16, 0.6, 0.3), at, 0.10 + 0.018 * i)
    add(x, air(0.05, 1800, 8000) * fall(0.05, 0.004), JOINS, 0.9)
    for q, much in ((note(0, 5), 0.8), (note(0, 6), 0.45), (note(7, 5), 0.4)):
        t = clock(0.5)
        add(x, glass(q, 0.5, 0.50, 0.5, 0.2) * np.exp(-np.maximum(t - 0.22, 0) / 0.05), JOINS, much)
    add(x, rock(note(0, 3), 0.4, 0.4, 0.4), JOINS, 0.5)
    add(x, sub(0.9, 90, 44, 0.05, 0.17), JOINS + 0.36, 1.1)
    add(x, air(0.25, 90, 380, 1) * fall(0.25, 0.045, 0.004), JOINS + 0.36, 1.4)
    add(x, grinds(0.85, lambda v: np.sin(np.pi * v) ** 0.8 * (1 - v), 60, 0.45), JOINS + 0.45, 0.30)
    add(x, crumbs(0.8, lambda v: 30 * (1 - v), 500, 1900), JOINS + 0.5, 0.07)
    save("ward_joins", warm(unit(near(x, 0.15)), 1.4), -14.5, less=4)


# ---- "tak mor"
def rift_tak():  # the first word goes into the ground: earth takes it. Turf and soil, no crack of stone yet
    seed(1050)
    x = blank(1.5)
    add(x, sub(1.0, 115, 44, 0.05, 0.22), LEAD, 1.1)
    add(x, air(0.22, 110, 900, 1) * fall(0.22, 0.035, 0.002), LEAD, 1.8)
    add(x, rock(note(4, 1), 1.0, 0.7, 0.5, 700), LEAD, 0.8)
    sec = 0.20
    t = clock(sec)
    v = voice([(note(0, 2), 1.0), (note(0, 3), 0.7)], sec, [(0, "a"), (sec, "a")], 5, 0.9, 0.12, 1.0 - 0.12 * t / sec)
    add(x, v * np.clip(t / 0.008, 0, 1) * np.clip((sec - t) / 0.03, 0, 1), LEAD - 0.02, 0.8)
    add(x, crumbs(0.9, lambda u: 60 * (1 - u) ** 2, 350, 1700), LEAD + 0.06, 0.12)
    save("rift_tak", warm(unit(valley(x, 1.4, 0.25, 1300)), 1.6), -13.5, less=5, keep_to=-46)


def rift_strains():  # 0.95 to 2.0 s: ten fingers in gravel, and then it is not the hands one hears but the land: it groans, higher and higher, and something in it begins to give way
    seed(1051)
    sec = 1.08
    n = int(sec * R)
    t = clock(sec)
    u = t / sec
    x = blank(sec)
    add(x, crumbs(0.16, lambda v: 170, 500, 2400), 0.0, 0.22)
    add(x, air(0.20, 300, 2200, 1) * hill(0.20, 0.05, 1, 2), 0.0, 0.7)
    x += grinds(sec, lambda v: 0.15 + 0.85 * v**1.6, 30)[: len(x)] * 0.9
    f = 58 * 2 ** (0.95 * u**1.6) * (1 + 0.012 * drift(n, 9))
    groan = signal.sawtooth(2 * np.pi * np.cumsum(f) / R) * (1 + 0.6 * drift(n, 21) * u)
    groan = shape(np.r_[groan, np.zeros(2000)], peaks((130, 50, 1.0), (245, 80, 0.8), (520, 160, 0.4), (980, 300, 0.15)))[:n]
    x += groan / groan.std() * 0.24 * u**1.5
    add(x, crumbs(sec - 0.13, lambda v: 8 + 90 * v**2, 260, 1500, 0.8)[:n], 0.0, 0.30)
    x *= np.clip((sec - t) / 0.03, 0, 1)
    save("rift_strains", warm(unit(x), 1.7), -15.0, less=3)


def rift_runs():  # the second thrust, and then the tear runs away for 2.3 s: wet roots, soil and rock ripped apart, never even, and under it a rolling mass
    seed(1052)
    sec = 2.75
    n = int(sec * R)
    u = np.arange(n) / n
    x = blank(sec)
    add(x, sub(1.3, 95, 40, 0.07, 0.30), LEAD, 1.0)
    add(x, rock(note(0, 1), 1.5, 1.1, 0.8, 900), LEAD, 0.9)
    add(x, air(0.3, 150, 1500, 1) * fall(0.3, 0.05, 0.002), LEAD, 1.5)
    force = np.clip((u * sec - 0.10) / 0.12, 0, 1) * np.clip((1 - u) / 0.14, 0, 1)
    rips = np.clip(0.55 + 0.55 * drift(n, 7) + 0.35 * drift(n, 29), 0.05, 2.5)
    x += moving(n, bend((0, 420), (0.5, 330), (1, 250)), 0.9) * rips * force * 0.95
    x += grinds(sec, lambda v: np.interp(v, u, force), 48, 1.1) * 0.85
    add(x, crumbs(sec - 0.3, lambda v: 95 * (1 - 0.5 * v), 240, 1700, 0.8), LEAD, 0.26)
    roll = air(sec, 38, 120, 2) * np.clip(1 + 0.5 * drift(n, 5), 0, 2) * force
    x += roll * 1.6
    save("rift_runs", warm(unit(valley(x, 1.2, 0.22, 1100)), 1.8), -12.5, less=5, keep_to=-46)


def rift_slab(k):  # 0.42 s it pushes up, rubbing, then its weight sits down, and what lay on it falls back. At LEAD it begins to move
    seed(1060 + k)
    low = note((0, 3, -3, 5)[k - 1], 1) * 1.15
    x = blank(2.0)
    add(x, rock(low * 1.5, 0.8, 0.6, 0.9, 1100), LEAD, 0.75)  # it breaks loose
    add(x, crumbs(0.10, lambda u: 160, 300, 1500, 0.9), LEAD, 0.35)
    add(x, grinds(0.46, lambda u: np.clip(u / 0.1, 0, 1) * (1 - 0.6 * u), 62, r.uniform(0.85, 1.15)), LEAD, 1.0)
    at = LEAD + 0.42 + r.uniform(0.0, 0.05)
    add(x, rock(low, 1.2, 1.0, 0.7, 700), at, 1.0)
    add(x, sub(0.7, 80, 38, 0.05, 0.16), at, 0.8)
    add(x, crumbs(1.2, lambda u: 70 * (1 - u) ** 1.7, 320, 2100), at + 0.05, 0.20)
    for _ in range(3):  # and single clods
        add(x, rock(r.uniform(120, 210), 0.3, 0.25, 0.9, 900), at + r.uniform(0.12, 0.7), r.uniform(0.10, 0.28))
    save(f"rift_slab_{k}", warm(unit(valley(x, 1.0, 0.18, 1200)), 1.6), -14.5, less=6, keep_to=-44)


def rift_sinks(k):  # 5 s: they go home into the ground. Long grinding that begins hesitating, moves, and sits down
    seed(1070 + k)
    sec = 5.4
    n = int(sec * R)
    u = np.arange(n) / n
    waves = np.clip(0.62 + 0.34 * drift(n, 0.9), 0.12, 1.4)
    force = np.interp(u, [0, 0.06, 0.25, 0.75, 0.90, 1], [0, 0.45, 1, 0.9, 0.35, 0]) * waves
    x = grinds(sec, lambda v: np.interp(v, u, force), 17 + 4 * k, 1.15)
    rub = moving(n, bend((0, 190), (0.4, 330), (1, 150)), 0.8)
    x += rub * force * 0.55 * np.clip(1 + 0.4 * drift(n, 15), 0, 2)
    x += air(sec, 40, 110, 2) * force * 0.9
    add(x, crumbs(sec - 0.4, lambda v: 26 * np.sin(np.pi * np.clip(v, 0, 1)) + 2, 280, 1600), 0.1, 0.13)
    x = np.r_[x, blank(0.9)]
    for i in range(3):
        add(x, rock(r.uniform(42, 60), 1.0, 0.8, 0.5, 500), sec * (0.80 + 0.07 * i) + r.uniform(0, 0.1), 0.35 + 0.12 * i)
    save(f"rift_sinks_{k}", warm(unit(valley(x, 1.0, 0.20, 900)), 1.6), -18.0, less=5, keep_to=-46)


if __name__ == "__main__":
    ward_sinks()
    ward_crushed()
    ward_opens()
    ward_hums()
    ward_flies()
    ward_joins()
    rift_tak()
    rift_strains()
    rift_runs()
    for i in range(1, 4):
        ward_catches(i)
        ward_strikes(i)
    for i in range(1, 5):
        rift_slab(i)
    for i in range(1, 3):
        rift_sinks(i)
    for path in sorted(OUT.glob("*.wav")):
        if path.name.startswith(("ward_", "rift_", "tak_breaks", "tak_spoken", "rag_breaks", "rag_spoken")):
            with wave.open(str(path)) as f:
                y = np.frombuffer(f.readframes(f.getnframes()), "<i2") / 32768
            p = np.abs(np.fft.rfft(y)) ** 2
            q = np.fft.rfftfreq(len(y), 1 / R)
            parts = [100 * p[(q >= a) & (q < b)].sum() / p.sum() for a, b in ((0, 150), (150, 600), (600, 2500), (2500, 24000))]
            print(
                "%-15s %5.2f s  %6.1f LUFS  peak %5.1f dB  ends %.4f %.4f  below 150, 600, 2500 Hz, above: %s %%"
                % (path.stem, len(y) / R, loudest(y), 20 * np.log10(np.abs(y).max()), y[0], y[-1], " ".join("%2.0f" % v for v in parts))
            )
