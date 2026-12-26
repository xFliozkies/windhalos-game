"""Makes the sounds of two of the gravest words of Wrath, "rag mulu" (game/words/ward.gd) and "tak mor" (game/words/rift.gd), and of the light words "take" (many.gd), "taki" (later.gd), "taku" (guard.gd), "gar" (fire.gd) and "ren", in game/sound/words/.
Everything is worked out here, nothing downloaded: fire, stone, earth, a throat, a heart, a little glass. About a minute, the same result every time.
uv run --with numpy --with scipy tools/word_sounds.py [FOLDER [oil]]      oil: the second, heavier fire for "gar" that is not in the game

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
    "e": ((480, 110, 1.0), (1750, 220, 0.50), (2450, 320, 0.28), (3400, 450, 0.10)),
    "ae": ((600, 140, 1.0), (1600, 220, 0.75), (2450, 320, 0.36), (3400, 450, 0.12)),
    "r": ((400, 100, 1.0), (1150, 170, 0.42), (1650, 230, 0.26), (2700, 400, 0.05)),
    "n": ((260, 90, 1.0), (560, 150, 0.20), (1250, 260, 0.11), (2300, 350, 0.05)),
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
def flames(sec, lo, hi, wild=1.0):  # a large fire without wood: it beats and tears like cloth in a storm, nothing in it crackles. Circular
    n = int(round(sec * R))
    deep = shape(r.standard_normal(n), band(lo, (lo * hi) ** 0.5, 1))
    high = shape(r.standard_normal(n), band((lo * hi) ** 0.5, hi, 1))
    beats = np.clip(0.75 + wild * (0.32 * drift(n, 8) + 0.20 * drift(n, 17)), 0.08, 2.4)
    tears = np.clip(0.55 + wild * (0.40 * drift(n, 13) + 0.28 * drift(n, 34)), 0.02, 2.6)
    return deep / deep.std() * 0.30 * beats + high / high.std() * 0.20 * tears


def catches_fire(sec, top=700):  # a word goes up in flames: the air is swallowed, then it stands
    n = int(sec * R)
    x = moving(n, bend((0, 160), (0.10, top), (0.4, top * 0.55), (1, 190)), 0.8) * hill(sec, 0.07, 1.3, 2.2)
    x = x * np.clip(1 + 0.35 * drift(n, 14), 0.1, 2)
    add(x, sub(0.5, 95, 50, 0.04, 0.09), 0.03, 0.55)
    return x


def heart(sec=0.6):  # one beat
    return sub(sec, 92, 50, 0.04, 0.095) + 0.6 * air(sec, 80, 330, 1) * fall(sec, 0.045, 0.004)


def ward_sinks():  # 0 to 0.24 s: the word goes into their own chest. Its mouth is closed by the body, and the heart is struck, once. Then all air is drawn away from the land
    seed(1101)
    x = blank(1.75)
    sec = 0.27
    t = clock(sec)
    v = voice(
        [(note(0, 2), 1.0), (note(7, 2), 0.5), (note(0, 3), 0.7)],
        sec,
        [(0, "a"), (0.13, "a"), (0.25, "m")],
        6,
        0.9,
        0.10,
        1 - 0.22 * t / sec,
    )
    add(x, v * np.clip(t / 0.012, 0, 1) * np.clip((sec - t) / 0.04, 0, 1), 0, 0.95)
    n = int(sec * R)
    add(x, moving(n, bend((0, 1700), (1, 200)), 0.6) * (np.arange(n) / n) ** 1.2 * np.clip((sec - t) / 0.02, 0, 1), 0, 0.55)
    add(x, sub(0.9, 110, 48, 0.05, 0.17), 0.24, 1.05)
    add(x, air(0.22, 110, 620, 1) * fall(0.22, 0.045, 0.002), 0.24, 1.7)
    add(x, rock(note(0, 2), 0.7, 0.6, 0.5, 700), 0.242, 0.65)
    n = int(1.35 * R)
    add(x, moving(n, bend((0, 520), (1, 170)), 0.7) * hill(1.35, 0.30, 1.5, 1.6), 0.32, 0.16)
    save("ward_sinks", warm(unit(near(x, 0.12)), 1.7), -13.5, less=5)


PRESSES = 1.55  # the same in ward.gd


def ward_crushed():
    """It begins PRESSES seconds before the shard gives way. The land is dark and still: only their heart, hands that tremble under a force, embers drawn in. Everything climbs, and stops for a blink.
    Then the glass breaks, the only glass in this word, and nine fires rage between the hands, held down, until they too are shut off: 0.6 s later the arms open, out of silence."""
    seed(1102)
    x = blank(PRESSES + 0.75)
    n = int(PRESSES * R)
    t = np.arange(n) / R
    u = t / PRESSES
    stops = np.clip((PRESSES - 0.055 - t) / 0.012, 0, 1)
    for at, much in ((0.10, 0.60), (0.36, 0.38), (0.72, 0.80), (0.95, 0.55), (1.22, 1.0), (1.39, 0.8)):  # faster and faster
        add(x, heart(0.32) * np.clip((0.32 - clock(0.32)) / 0.05, 0, 1), at, much * 0.85)
    tremble = 0.55 + 0.45 * np.sin(2 * np.pi * np.cumsum(9 + 9 * u) / R)
    strain = grinds(PRESSES, lambda v: 0.10 + 0.90 * v**1.7, 40, 0.75)
    x[:n] += strain * tremble * stops * 0.55
    climb = 1 + 0.50 * u**2
    throat = voice(
        [(note(0, 2), 1.0), (note(1, 2), 0.45), (note(0, 3), 0.55), (note(7, 3), 0.30)],
        PRESSES,
        [(0, "m"), (0.9, "m"), (PRESSES, "u")],
        6,
        0.6,
        0.08,
        climb,
    )
    x[:n] += throat * tremble * u**2.0 * stops * 0.70
    x[:n] += moving(n, bend((0, 260), (0.6, 700), (1, 2600)), 0.6) * u**2.4 * stops * 0.75  # embers and air are drawn into the hands
    ticks = presses(0.80, 6, 46, 800, 2600)
    add(x, ticks[: int(0.74 * R)], PRESSES - 0.80, 0.24)
    # it gives way
    add(x, air(0.10, 800, 6500) * fall(0.10, 0.011), PRESSES, 1.4)
    for f in (698, 1046, 1480):
        add(x, glass(f, 0.35, 0.14, 0.8, 0.9), PRESSES + r.uniform(0, 0.010), 0.42)
    add(x, rock(note(5, 2), 0.45, 0.40, 0.8, 1800), PRESSES, 0.9)
    add(x, sub(0.4, 120, 55, 0.03, 0.09), PRESSES, 0.8)
    add(x, shards(0.26, 26, 1200, 4600, 2.6, 0.30)[: int(0.5 * R)], PRESSES + 0.005, 0.32)
    sec = 0.56
    v = clock(sec) / sec
    rage = flames(sec, 170, 2200, 1.3) * (0.35 + 0.65 * v) * np.clip(v / 0.12, 0, 1) * np.clip((1 - v) / 0.04, 0, 1)
    add(x, rage, PRESSES + 0.03, 1.25)
    save("ward_crushed", warm(unit(near(x, 0.12)), 1.5), -13.5, less=5)


def ward_opens():
    """The largest moment. A shout that has been held back: "mulu", from a throat as wide as the land. The blow, a wave of heat that runs away over the ground at 17 m/s, and one after the other nine words go up in flames."""
    seed(1103)
    x = blank(3.4)
    add(x, air(0.16, 300, 5000, 1) * fall(0.16, 0.022, 0.0006), LEAD, 1.7)
    add(x, sub(1.6, 115, note(0, 1) * 1.1, 0.07, 0.42), LEAD, 1.15)
    add(x, rock(note(0, 1), 1.6, 1.1, 1.0, 1300), LEAD, 0.85)
    sec = 1.55
    t = clock(sec)
    say = np.interp(t, [0, 0.03, 0.12, 0.42, 0.54, 0.64, 0.95, sec], [0, 0.7, 1, 0.95, 0.50, 1, 0.75, 0])
    v = voice(
        [(note(0, 1), 0.7), (note(0, 2), 1.0), (note(7, 2), 0.8), (note(0, 3), 0.9), (note(1, 3), 0.35), (note(7, 3), 0.4)],
        sec,
        [(0, "m"), (0.035, "m"), (0.12, "a"), (0.26, "u"), (0.48, "u"), (0.54, "m"), (0.63, "a"), (0.85, "u"), (sec, "u")],
        9,
        1.0,
        0.16,
        1.06 - 0.12 * t / sec,
    )
    add(x, v * say, LEAD - 0.01, 1.55)
    n = int(2.9 * R)
    u = np.arange(n) / n
    wave_ = (
        moving(n, bend((0, 500), (0.05, 1900), (0.25, 900), (1, 210)), 0.85)
        * np.clip(u / 0.02, 0, 1)
        * (0.10 + 0.90 * np.exp(-u * 4.2))
        * np.clip((1 - u) / 0.3, 0, 1)
    )
    add(x, wave_ * np.clip(1 + 0.35 * drift(n, 11), 0.1, 2), LEAD - 0.02, 1.5)
    at = 0.10
    for i in range(9):
        add(x, catches_fire(0.62, r.uniform(520, 1050)), LEAD + at, 0.62 * (1 - 0.05 * i))
        at += r.uniform(0.045, 0.105)
    fire = flames(2.6, 130, 1700, 1.1) * hill(2.6, 0.35, 1.2, 2.2)
    add(x, fire, LEAD, 1.1)
    save("ward_opens", warm(unit(valley(x, 1.8, 0.32)), 2.0), -10.5, less=5, keep_to=-46)


def ward_hums():
    """A loop of nine heartbeats, 21.7 s. The heart beats where burns() in ward.gd is brightest, if the loop runs with main.time.
    Round it burn nine words, and each murmurs itself, over and over, half breath and half voice. One never understands them. Nothing in it rings."""
    seed(1104)
    n = int(round(9 * BEAT * R))
    t = np.arange(n) / R
    sec = n / R
    x = np.zeros(n)
    for k, (f, much, whisper) in enumerate(
        ((note(0, 2), 1.0, 0.35), (note(7, 2), 0.8, 0.5), (note(0, 3), 0.75, 0.8), (note(3, 3), 0.35, 1.0), (note(-2, 2), 0.7, 0.6))
    ):
        turns = np.round(f * sec) * t / sec + 0.10 * drift(n, 0.8)  # whole turns: the end meets the beginning
        p = 2 * np.pi * (turns + r.uniform())
        top = int(3200 / f)
        tone = sum(np.sin(h * p + 0.7 * h * h / top) / h**1.15 for h in range(1, top + 1)) * (
            1 + 0.5 * np.sin(2 * np.pi * np.round(f * sec / 2) * t / sec)
        )
        tone = tone / tone.std() + whisper * r.standard_normal(n)
        # syllables: uneven, in short sentences, with a breath between them
        opens = {m: np.zeros(n) for m in MOUTH}
        at = r.uniform(0, 1)
        end = at + sec - 0.5
        left = r.integers(3, 8)
        while at < end:
            long = r.uniform(0.16, 0.42)
            hump = np.sin(np.pi * np.arange(int(long * R)) / int(long * R)) ** 1.3 * r.uniform(0.55, 1.0)
            opens[r.choice(["m", "u", "a"], p=[0.25, 0.45, 0.30])][(int(at * R) + np.arange(len(hump))) % n] += hump
            at += long * r.uniform(0.75, 1.05)
            left -= 1
            if left == 0:
                left = r.integers(3, 8)
                at += r.uniform(0.35, 1.3)
        said = sum(shape(tone, peaks(*MOUTH[m])) / shape(tone, peaks(*MOUTH[m])).std() * o for m, o in opens.items())
        x += said * much * 0.5
    x /= x.std()
    burn = flames(sec, 140, 1500, 0.8)[:n]
    x += 0.95 * burn / burn.std() * np.clip(1 + 0.22 * drift(n, 0.3), 0.4, 1.6)
    x /= x.std()
    flare = np.maximum(np.sin(2 * np.pi * t / sec * 9), 0) ** 6  # all of them burn up with the heart, as in the picture
    x *= 0.85 + 0.35 * flare
    for i in range(9):
        for late, much in ((0.0, 1.0), (0.27, 0.5)):
            at = int(((i + 0.25) * BEAT + late - 0.02) * R)
            b = heart()
            np.add.at(x, (at + np.arange(len(b))) % n, b * much * 1.9)
    save("ward_hums", shape(x, band(45, 3800, 1)), -24.0, loop=True)


def ward_passes(k):  # a burning word goes past the ear, nearest at 0.45 s: air, flames, and one syllable of it, which sinks as it goes away
    seed(1105 + k)
    sec = 1.0
    n = int(sec * R)
    t = clock(sec)
    near_ = 1 / (1 + ((t - 0.45) / 0.13) ** 2) * np.clip(t / 0.10, 0, 1) * np.clip((sec - t) / 0.25, 0, 1)
    pitch = 1 - 0.10 * np.tanh((t - 0.45) / 0.10)
    x = moving(n, bend((0, 330), (0.40, (900, 700, 1150)[k - 1]), (0.55, 620), (1, 240)), 0.7) * 1.0
    x += flames(sec, 200, 2400, 1.4)[:n] * 0.9
    way = [[(0, "m"), (0.45, "a"), (sec, "u")], [(0, "u"), (0.45, "u"), (sec, "m")], [(0, "a"), (0.45, "a"), (sec, "m")]][k - 1]
    x += voice([(note((0, 7, -2)[k - 1], 2), 1.0), (note((0, 7, -2)[k - 1], 3), 0.8)], sec, way, 3, 0.7, 0.35, pitch) * 0.75
    save(f"ward_passes_{k}", unit(x * near_), -18.0, less=5, keep_to=-44)


def ward_catches(k):
    """The word throws itself between, 0.10 s, and stands as high as a door: the blow lands on it as on a slab of dark stone, and it shouts. The shout is held, trembling, 0.2 s, until it lets go. Nothing else in the game shouts like this."""
    seed(1110 + k)
    x = blank(1.4)
    n = int(0.10 * R)
    add(x, moving(n, bend((0, 300), (1, 2600)), 0.5) * (np.arange(n) / n) ** 2, 0, 0.9)
    add(x, air(0.07, 1400, 9000) * fall(0.07, 0.006, 0.0002), LEAD, 1.9)
    add(x, rock(note((0, -2, 3)[k - 1], 3), 0.5, 0.42, 1.1, 2600), LEAD, 1.0)
    add(x, rock(note((7, 5, 8)[k - 1], 4), 0.25, 0.14, 0.6, 5000), LEAD, 0.55)  # its hard edge
    add(x, sub(0.5, 135, 56, 0.035, 0.11), LEAD, 0.9)
    sec = 0.34
    t = clock(sec)
    low = (0, -2, 3)[k - 1]
    v = voice(
        [(note(low, 2), 0.7), (note(low, 3), 1.0), (note(low + 7, 3), 0.6), (note(low, 4), 0.45)],
        sec,
        [(0, "a"), (0.20, "a"), (sec, ("u", "m", "u")[k - 1])],
        6,
        1.0,
        0.22,
        1 + 0.14 * t / sec,
    )
    shiver = 1 - 0.62 * (0.5 + 0.5 * np.sin(2 * np.pi * np.cumsum(27 + 50 * t) / R)) * np.clip((t - 0.04) / 0.03, 0, 1)
    add(x, v * shiver * np.clip(t / 0.006, 0, 1) * np.where(t < 0.20, 1, np.clip((sec - t) / 0.14, 0, 1) ** 1.5), LEAD, 1.65)
    add(x, catches_fire(0.75, (900, 760, 1080)[k - 1]), LEAD + 0.005, 0.95)
    add(x, flames(0.8, 200, 2600, 1.4) * hill(0.8, 0.06, 1, 2.5), LEAD, 0.8)
    save(f"ward_catch_{k}", warm(unit(near(x, 0.12)), 1.7), -12.0, less=7, keep_to=-44)


FLIES = 1.60  # the longest way (Shell.catch)


def ward_flies():  # at FLIES seconds it strikes: a shorter way begins later in the file. A roar that flutters, faster and faster; for the last 0.30 s it is one even scream that climbs: now jump
    seed(1120)
    t = clock(FLIES)
    n = len(t)
    left = FLIES - t
    lift = np.where(left < 0.30, 2 ** (0.45 + 0.85 * (1 - np.minimum(left, 0.30) / 0.30)), 2 ** (0.45 * t / (FLIES - 0.3)))
    flutter = 0.5 + 0.5 * np.sin(2 * np.pi * np.cumsum(7 + 9 * t / FLIES) / R)
    even = np.clip((0.32 - left) / 0.04, 0, 1)
    open_ = np.maximum(flutter, even)
    u = t / FLIES
    v = voice(
        [(note(0, 3), 1.0), (note(7, 3), 0.55), (note(0, 4), 0.55)],
        FLIES,
        [(0, "u"), (FLIES - 0.36, "u"), (FLIES - 0.24, "a"), (FLIES, "a")],
        6,
        0.9,
        0.20,
        lift,
    )
    hot = moving(n, lambda w: float(np.interp(w, [0, 1 - 0.3 / FLIES, 1], [480, 950, 2700])), 0.75)
    x = v * (0.20 + 0.80 * open_) * 0.85 + hot * (0.40 + 0.60 * open_) * 0.95 + flames(FLIES, 150, 1800, 1.3)[:n] * 0.8
    x *= (0.30 + 0.70 * u**1.3) * (1 + 0.35 * even) * np.clip(left / 0.012, 0, 1) * np.clip(t / 0.02, 0, 1)
    save("ward_flies", warm(unit(x), 1.5), -14.5, less=6, keep_to=-80)


def ward_strikes(
    k,
):  # it stands on the ground like a slab let fall, breaks in two from 0.10 to 0.40 s, and what is left of it burns itself into the earth: a long, low hiss that sinks
    seed(1130 + k)
    x = blank(2.0)
    add(x, air(0.09, 700, 7000) * fall(0.09, 0.010), LEAD, 1.4)
    add(x, rock(note((0, 3, -2)[k - 1], 2), 0.9, 0.7, 1.0, 1700), LEAD, 1.0)
    add(x, sub(0.6, 125, 50, 0.04, 0.13), LEAD, 0.85)
    sec = 0.30
    t = clock(sec)
    v = voice([(note(0, 2), 0.8), (note(0, 3), 1.0)], sec, [(0, "a"), (0.12, "a"), (sec, "m")], 5, 1.0, 0.2, 1 - 0.30 * t / sec)
    add(x, v * np.clip(t / 0.008, 0, 1) * np.clip((sec - t) / 0.12, 0, 1), LEAD, 0.8)
    at = LEAD + r.uniform(0.16, 0.22)
    add(x, rock(note((7, 5, 8)[k - 1], 2), 0.6, 0.45, 1.0, 2400), at, 0.70)
    add(x, air(0.06, 1200, 8000) * fall(0.06, 0.007), at, 0.9)
    add(x, crumbs(0.55, lambda u: 75 * (1 - u) ** 2, 300, 1900), at + 0.01, 0.22)
    n = int(1.55 * R)
    burn = moving(n, bend((0, 1500), (0.3, 800), (1, 260)), 0.8) * hill(1.55, 0.10, 1.2, 2.0) * np.clip(0.9 + 0.35 * drift(n, 12), 0.1, 2)
    add(x, burn, LEAD + 0.10, 0.75)
    save(f"ward_strikes_{k}", warm(unit(valley(x, 1.0, 0.18)), 1.6), -14.5, less=6, keep_to=-44)


JOINS = 1.35


def ward_joins():
    """They first draw back, then they are torn home, one every 0.05 s from 0.93 s on, each with the end of a shout that is swallowed. At JOINS a stone shuts: they are one, and it is still.
    0.45 s later it is in the chest, the heart is struck once more, and skin turns to stone."""
    seed(1140)
    x = blank(3.1)
    n = int(JOINS * R)
    u = np.arange(n) / n
    t = u * JOINS
    shut = np.clip((JOINS - 0.02 - t) / 0.015, 0, 1)
    x[:n] += (
        moving(n, bend((0, 420), (0.25, 260), (0.7, 700), (1, 2300)), 0.7) * (0.12 + 0.88 * u**1.8) * np.clip(t / 0.08, 0, 1) * shut * 1.0
    )
    x[:n] += flames(JOINS, 160, 1900, 1.3)[:n] * (0.35 + 0.65 * u) * np.clip(t / 0.05, 0, 1) * shut * 0.75
    all_ = voice(
        [(note(0, 2), 1.0), (note(7, 2), 0.7), (note(0, 3), 0.8), (note(1, 3), 0.4)],
        JOINS,
        [(0, "u"), (0.8, "u"), (JOINS, "a")],
        9,
        0.8,
        0.15,
        0.92 + 0.55 * u**2.2,
    )
    x[:n] += all_ * u**1.6 * shut * 0.95
    for i in range(9):
        gulp = moving(int(0.13 * R), bend((0, 500 + 90 * i), (1, 1500 + 200 * i)), 0.5) * np.linspace(0, 1, int(0.13 * R)) ** 2
        gulp[-200:] *= np.linspace(1, 0, 200)
        add(x, gulp, 0.80 + 0.05 * i, 0.55)
        add(x, rock(note(i, 3), 0.16, 0.10, 0.7, 2600), 0.93 + 0.05 * i, 0.16 + 0.02 * i)
    add(x, air(0.07, 1000, 7000) * fall(0.07, 0.007), JOINS, 1.5)
    add(x, rock(note(0, 3), 0.6, 0.40, 1.0, 2200), JOINS, 1.0)
    add(x, rock(note(7, 3), 0.4, 0.22, 0.5, 2600), JOINS + 0.004, 0.5)
    add(x, sub(0.35, 110, 55, 0.03, 0.08), JOINS, 0.9)
    add(x, heart(0.9), JOINS + 0.45, 1.3)
    add(x, rock(note(0, 2), 0.7, 0.6, 0.4, 600), JOINS + 0.45, 0.45)
    add(x, grinds(0.95, lambda v: np.sin(np.pi * v) ** 0.8 * (1 - v), 60, 0.55), JOINS + 0.55, 0.40)
    add(x, crumbs(0.8, lambda v: 26 * (1 - v), 350, 1500), JOINS + 0.6, 0.07)
    save("ward_joins", warm(unit(near(x, 0.12)), 1.5), -13.5, less=5)


# ---- "take"
def tap(f, hard=1.0):  # a fingertip, or a knuckle: skin and bone on something firm
    x = air(0.06, 500, 3800, 1) * fall(0.06, 0.0045, 0.0003) * 1.5 * hard
    t = clock(0.06)
    return x + np.sin(2 * np.pi * np.cumsum(f * (1 + 0.5 * np.exp(-t / 0.006))) / R) * fall(0.06, 0.013, 0.0006) * 0.8


def small_fire(sec, top):  # it lights up on a fingertip
    n = int(sec * R)
    return moving(n, bend((0, 380), (0.15, top), (1, 420)), 0.6) * hill(sec, 0.022, 1.0, 2.2) * np.clip(1 + 0.4 * drift(n, 24), 0.1, 2)


def take_seal():  # five fingertips stand on the palm, almost at once, and the light is in them
    seed(1201)
    x = blank(0.55)
    add(x, moving(int(0.13 * R), bend((0, 400), (1, 1200)), 0.7) * hill(0.13, 0.09, 1.5, 1.2), 0.0, 0.30)  # the hand comes
    for late, f, much in ((0.0, 190, 0.8), (0.009, 235, 0.7), (0.017, 210, 0.9), (0.026, 260, 0.65), (0.038, 170, 1.0)):
        add(x, tap(f), LEAD - 0.012 + late, much)
    add(x, small_fire(0.38, 950), LEAD + 0.03, 0.55)
    save("take_seal", warm(unit(near(x, 0.12)), 1.3), -23.5, less=4)


def take_splits():  # at LEAD the written word breaks into five, dry as a clay tablet. Then five small fires, quickly one after the other, each a little higher
    seed(1202)
    x = blank(0.85)
    add(x, air(0.06, 1200, 7500) * fall(0.06, 0.005, 0.0003), LEAD, 1.1)
    add(x, rock(290, 0.25, 0.20, 0.9, 3200), LEAD, 0.8)
    for i in range(4):
        add(x, rock(r.uniform(420, 760), 0.12, 0.09, 0.9, 4200), LEAD + 0.016 * (i + 1) * r.uniform(0.7, 1.3), 0.32)
    for i in range(5):
        at = LEAD + (0.08, 0.125, 0.168, 0.21, 0.25)[i]
        add(x, small_fire(0.26, 800 * 1.16**i), at, 0.62)
        add(x, sub(0.12, 210 + 22 * i, 120 + 14 * i, 0.02, 0.022), at + 0.008, 0.22)
    save("take_splits", warm(unit(near(x, 0.12)), 1.3), -19.0, less=4)


def take_holds():  # a loop of 4 s, five small fires on five fingers: each flutters by itself, and a closed throat hums under them, thinner than that of "tak". The game makes it louder and higher
    seed(1203)
    sec = 4.0
    n = int(sec * R)
    t = np.arange(n) / R
    x = np.zeros(n)
    for i in range(5):
        fire_ = shape(r.standard_normal(n), band(330 * 1.22**i, 900 * 1.22**i, 2))
        x += fire_ / fire_.std() * np.clip(0.62 + 0.30 * drift(n, 9 + 1.5 * i) + 0.22 * drift(n, 23), 0.06, 2.2) * 0.9**i
    x /= x.std()
    for f, much in ((note(0, 3), 1.0), (note(7, 3), 0.7), (note(0, 4), 0.4)):
        p = 2 * np.pi * (np.round(f * sec) * t / sec + 0.03 * drift(n, 1.5))  # whole turns: the end meets the beginning
        hum = shape(sum(np.sin(h * p + 0.6 * h * h) / h**1.1 for h in range(1, 16)), peaks(*MOUTH["m"]))
        x += hum / hum.std() * 0.55 * much
    save("take_holds", x, -20.5, loop=True)


def take_spoken():  # "take!", short, the tongue twice, and round it the arm that sweeps: the air is cut for 0.35 s, and is brightest in the middle. many.gd moves it from the left to the right
    seed(1204)
    x = blank(0.85)
    n = int(0.46 * R)
    add(x, moving(n, bend((0, 420), (0.45, 2100), (1, 520)), 0.65) * hill(0.46, 0.20, 1.6, 1.7), LEAD - 0.05, 0.95)
    add(x, flames(0.46, 260, 2400, 1.2)[:n] * hill(0.46, 0.18, 1.4, 1.8), LEAD - 0.04, 0.55)
    add(x, air(0.05, 2200, 7500) * fall(0.05, 0.008), LEAD - 0.02, 1.2)  # t
    for at, sec, mouth, much, lift in ((0.0, 0.135, "a", 1.0, 1.0), (0.185, 0.15, "e", 0.80, 1.10)):
        t = clock(sec)
        v = voice(
            [(note(0, 2), 0.6), (note(0, 3), 1.0), (note(7, 3), 0.45)],
            sec,
            [(0, mouth), (sec, mouth)],
            4,
            0.8,
            0.14,
            lift * (1 + 0.10 * np.exp(-t / 0.04) - 0.10 * t / sec),
        )
        add(x, v * np.clip(t / 0.007, 0, 1) * np.clip((sec - t) / 0.03, 0, 1), LEAD + at, 1.05 * much)
    add(x, air(0.05, 1100, 3800) * fall(0.05, 0.009), LEAD + 0.170, 1.1)  # k
    add(x, sub(0.25, 140, 80, 0.03, 0.05), LEAD, 0.35)
    save("take_spoken", warm(unit(near(x, 0.15)), 1.5), -17.5, less=5)


def take_breaks(k):
    """Five knuckles on five stones: dry, short, each with a tone of its own (D, F, C, G, and a low D), so that five in 0.4 s are a figure and not a rattle.
    Nothing rings longer than the gap to the next one, and little is deep: only the last has weight. The tips are low, so that several players at once do not clip."""
    seed(1210 + k)
    last = k == 5
    f = note((0, 3, -2, 5, 0)[k - 1], 4 if not last else 3)
    x = blank(0.8)
    add(x, air(0.05, 900, 7000) * fall(0.05, 0.0050, 0.0008), LEAD, 1.0)
    add(x, tap(f * 0.9), LEAD, 0.8)
    add(x, rock(f, 0.30, 0.13 if not last else 0.26, 0.9, 2600), LEAD, 1.0)
    add(x, rock(f * 2.4, 0.12, 0.05, 0.6, 5000), LEAD + 0.003, 0.35)
    add(x, small_fire(0.20, 1100), LEAD + 0.004, 0.32)
    add(x, crumbs(0.22 if not last else 0.45, lambda u: 60 * (1 - u) ** 2, 900, 3600), LEAD + 0.02, 0.10)
    if last:
        add(x, sub(0.4, 125, 62, 0.03, 0.075), LEAD, 0.75)
        x = valley(x, 0.7, 0.14)
    save(f"take_breaks_{k}", warm(unit(x), 1.9), -21.5 if not last else -19.5, less=5, keep_to=-42)


# ---- "taki"
BREATH = 2 * np.pi / 1.7  # seconds from one breath in the ground to the next: kind 4 in scar.gdshader


def muffled(x, top):  # something lies on it
    return shape(np.r_[x, np.zeros(R // 10)], lambda f: 1 / np.sqrt(1 + (f / top) ** 4))[: len(x)]


def taki_seal():  # a palm is laid on a hand, soft and wide, and the small fire between them is shut in: it has no height any more
    seed(1301)
    x = blank(0.60)
    add(x, moving(int(0.12 * R), bend((0, 300), (1, 800)), 0.7) * hill(0.12, 0.09, 1.5, 1.2), 0.0, 0.25)  # the hand comes
    add(x, air(0.16, 160, 1300, 1) * fall(0.16, 0.022, 0.005), LEAD - 0.006, 1.5)
    add(x, sub(0.2, 170, 105, 0.02, 0.035), LEAD - 0.004, 0.65)
    open_ = small_fire(0.42, 1300)
    shut = np.clip((clock(0.42) - 0.0) / 0.07, 0, 1)
    add(x, open_ * (1 - shut) + 1.6 * muffled(open_, 330) * shut, LEAD - 0.045, 0.8)
    save("taki_seal", warm(unit(near(x, 0.10)), 1.3), -23.5, less=4)


def taki_holds():  # a loop of 4 s: a fire under a palm. All of it is dark, and at uneven moments it pushes against the hand. The game makes it louder and higher
    seed(1302)
    sec = 4.0
    n = int(sec * R)
    t = np.arange(n) / R
    x = flames(sec, 90, 620, 1.1)
    x = shape(x, lambda f: 1 / np.sqrt(1 + (f / 520) ** 6))
    x /= x.std()
    push = np.zeros(n)
    for at in (0.12, 0.71, 1.08, 1.93, 2.36, 2.58, 3.41):
        push += np.exp(-0.5 * ((((t - at + sec / 2) % sec) - sec / 2) / 0.055) ** 2) * r.uniform(0.7, 1.2)
    x *= 0.62 + 0.85 * push
    for f, much in ((note(0, 2), 0.8), (note(0, 3), 1.0), (note(7, 3), 0.55)):
        p = 2 * np.pi * (np.round(f * sec) * t / sec + 0.03 * drift(n, 1.5))  # whole turns: the end meets the beginning
        hum = shape(sum(np.sin(h * p + 0.6 * h * h) / h**1.1 for h in range(1, 12)), peaks((250, 90, 1.0), (560, 140, 0.20)))
        x += hum / hum.std() * 0.55 * much * (0.75 + 0.6 * push)
    save("taki_holds", x, -20.5, loop=True)


GROUND = 0.30  # FALLS in later.gd


def taki_planted():
    """It begins when the palm lets go. The word is spoken on the way down, "ta-", and is in the ground at GROUND: a hand's weight on earth, a few crumbs.
    The rest of it, "-ki", is heard through the earth only, sinks, and is gone before the breathing begins."""
    seed(1303)
    x = blank(1.05)
    n = int(0.30 * R)
    add(x, moving(n, bend((0, 500), (0.7, 1300), (1, 700)), 0.7) * hill(0.30, 0.25, 1.6, 1.0), 0.0, 0.55)
    sec = 0.27
    t = clock(sec)
    v = voice(
        [(note(0, 2), 0.7), (note(0, 3), 1.0), (note(7, 3), 0.4)],
        sec,
        [(0, "a"), (0.15, "a"), (0.27, "u")],
        5,
        0.8,
        0.14,
        1 - 0.12 * t / sec,
    )
    add(x, v * np.clip(t / 0.010, 0, 1) * np.clip((sec - t) / 0.05, 0, 1), 0.035, 0.55)
    add(x, air(0.05, 2000, 6000) * fall(0.05, 0.007), 0.020, 0.6)  # t
    add(x, sub(0.4, 130, 62, 0.03, 0.07), GROUND, 0.95)
    add(x, air(0.25, 130, 900, 1) * fall(0.25, 0.035, 0.003), GROUND, 1.7)
    add(x, crumbs(0.40, lambda u: 90 * (1 - u) ** 2, 350, 1900, 0.8), GROUND + 0.015, 0.22)
    sec = 0.62
    t = clock(sec)
    v = voice(
        [(note(0, 2), 1.0), (note(0, 3), 0.9), (note(7, 2), 0.5)], sec, [(0, "e"), (0.2, "u"), (0.6, "m")], 5, 0.7, 0.05, 1 - 0.30 * t / sec
    )
    add(x, muffled(v, 300) * hill(sec, 0.05, 1, 1.8), GROUND + 0.05, 1.0)
    save("taki_planted", warm(unit(near(x, 0.08)), 1.4), -18.5, less=4)


def taki_waits():
    """A loop of two breaths. The light in the ground is brightest in the middle of a breath and dark at its ends, and so is this: air drawn in through earth until the light is full, then let go, lower.
    The game begins it at the age of the light, so that eye and ear are told the same."""
    seed(1304)
    x = np.zeros(int(round(2 * BREATH * R)))
    for i in range(2):
        n = int(BREATH * R)
        u = np.arange(n) / n
        full = 0.5 - 0.5 * np.cos(2 * np.pi * u)
        one = moving(n, bend((0, 210), (0.48, 520), (0.56, 400), (1, 170)), 0.55) * full**1.7 * np.clip(1 + 0.16 * drift(n, 9), 0.3, 1.7)
        throat = voice(
            [(note(0, 2), 1.0), (note(0, 3), 0.8), (note(7, 2), 0.4)],
            n / R,
            [(0, "m"), (BREATH / 2, "u"), (BREATH, "m")],
            5,
            0.8,
            0.12,
            0.94 + 0.08 * full,
        )
        one += 0.55 * throat[:n] * full**2.4
        add(one, crumbs(1.3, lambda v: 9, 500, 2300, 0.8), 0.45 + 0.1 * i, 0.055)  # the earth over it lifts a little
        add(x, one, i * BREATH)
    save("taki_waits", x, -25.0, loop=True)


def taki_hush():  # 0.45 s, HUSH in later.gd. The breath is caught: a hair of stone cracks, all air is sucked in, faster and higher, and it stops a blink before the shout
    seed(1305)
    x = blank(0.45)
    add(x, rock(620, 0.10, 0.07, 0.9, 4200), 0.004, 0.55)
    add(x, air(0.04, 1500, 7000) * fall(0.04, 0.004, 0.0004), 0.004, 0.7)
    sec = 0.43
    n = int(sec * R)
    u = np.arange(n) / n
    add(x, moving(n, bend((0, 330), (0.6, 1100), (1, 3000)), 0.55) * (0.10 + 0.90 * u**1.3), 0.0, 1.0)
    v = voice([(note(0, 3), 1.0), (note(7, 3), 0.6)], sec, [(0, "m"), (0.2, "u"), (0.42, "e")], 5, 0.5, 0.25, 0.80 + 0.55 * u**1.6)
    add(x, v[:n] * u**1.2, 0.0, 0.34)
    save("taki_hush", warm(unit(x), 1.4), -18.0, less=3)


def taki_breaks(k):
    """The ending breaks off, and what is left is "tak!", shouted up out of the ground at LEAD. RISE (0.24 s) later six slabs stand, one after the other, and what lay on them comes down."""
    seed(1310 + k)
    f = note((0, 3, -2, 1)[k - 1], 1) * 1.2
    x = blank(2.3)
    add(x, rock(f * 13, 0.12, 0.08, 0.9, 5000), LEAD - 0.035, 0.50)  # -i
    sec = 0.20
    t = clock(sec)
    v = voice(
        [(note(0, 2), 0.9), (note(0, 3), 1.0), (note(7, 3), 0.5)],
        sec,
        [(0, "a"), (sec, "a")],
        6,
        1.0,
        0.16,
        (1 + 0.16 * np.exp(-t / 0.03) - 0.12 * t / sec) * r.uniform(0.96, 1.04),
    )
    add(x, v * np.clip(t / 0.005, 0, 1) * np.clip((sec - t) / 0.03, 0, 1), LEAD, 0.95)
    add(x, air(0.06, 1000, 4200) * fall(0.06, 0.010), LEAD + sec, 1.0)  # k
    add(x, sub(1.0, 135, 42, 0.05, 0.19), LEAD, 1.15)
    add(x, rock(f * 2, 0.8, 0.7, 0.9, 1500), LEAD, 0.90)
    add(x, air(0.3, 200, 2600, 1) * fall(0.3, 0.050, 0.002), LEAD, 1.6)  # earth is thrown up
    add(x, moving(int(0.7 * R), bend((0, 420), (0.2, 1500), (1, 260)), 0.8) * hill(0.7, 0.11, 1.0, 2.4), LEAD, 0.75)  # and fire
    add(x, grinds(0.30, lambda u: np.clip(u / 0.1, 0, 1) * (1 - 0.5 * u), 70, r.uniform(0.75, 0.95)), LEAD + 0.01, 0.8)
    for i in range(6):
        add(x, rock(f * r.uniform(1.6, 3.4), 0.5, 0.45, 0.9, 1300), LEAD + 0.24 + 0.024 * i + r.uniform(0, 0.014), r.uniform(0.28, 0.45))
    add(x, crumbs(1.5, lambda u: 85 * (1 - u) ** 1.6, 320, 2600), LEAD + 0.30, 0.20)
    for _ in range(4):  # and single clods
        add(x, rock(r.uniform(120, 240), 0.3, 0.22, 0.9, 1000), LEAD + r.uniform(0.55, 1.25), r.uniform(0.12, 0.28))
    save(f"taki_breaks_{k}", warm(unit(valley(x, 1.4, 0.20, 1500)), 1.8), -14.0, less=6, keep_to=-44)


def taki_sinks():  # from STANDS on, 2.2 s for each slab and 0.13 s from one to the next: they rub down into the earth and one by one it closes over them
    seed(1306)
    sec = 2.85
    n = int(sec * R)
    u = np.arange(n) / n
    force = np.interp(u, [0, 0.12, 0.40, 0.70, 1], [0, 0.45, 1, 0.75, 0]) * np.clip(0.75 + 0.25 * drift(n, 1.6), 0.2, 1.4)
    x = grinds(sec, lambda v: np.interp(v, u, force), 24, 0.85)
    x += moving(n, bend((0, 260), (0.4, 420), (1, 190)), 0.8) * force * 0.5
    add(x, crumbs(sec - 0.3, lambda v: 30 * np.sin(np.pi * np.clip(v, 0, 1)) + 2, 350, 2000), 0.1, 0.13)
    x = np.r_[x, blank(0.25)]
    for i in range(6):
        add(x, rock(r.uniform(75, 130), 0.3, 0.3, 0.8, 700), 1.95 + 0.13 * i + r.uniform(0, 0.04), r.uniform(0.16, 0.30))
    save("taki_sinks", warm(unit(near(x, 0.10)), 4.0), -20.0, less=5, keep_to=-46)


# ---- "taku"
def said(freqs, sec, way, singers, growl, breath, glide):
    """voice() for something short. Its slow drift needs a second to be one: in less than about 0.3 s it is no drift but a wrong tone. So it is made longer, and cut."""
    n = int(sec * R)
    long = max(sec, 1.5)
    line = np.r_[glide, np.full(int(long * R) - n, glide[-1])]
    return unit(voice(freqs, long, way, singers, growl, breath, line)[:n])


def creaks(sec, slow, tones, wild=0.35):  # something bends and does not give way: it sticks and slips. Circular
    n = int(round(sec * R))
    jerks = np.zeros(n)
    at = 0.0
    while at < sec - 0.5 / slow:
        jerks[int(at * R)] += r.lognormal(0, 0.5) * r.choice([-1, 1])
        at += r.lognormal(0, wild) / slow
    x = shape(jerks, peaks(*tones))
    return x / x.std()


def taku_seal():  # two sleeves rush, and the forearms are crossed, hard: bone on bone through cloth, the second a blink after the first
    seed(1401)
    x = blank(0.50)
    n = int(0.12 * R)
    add(x, moving(n, bend((0, 700), (0.8, 2600), (1, 1500)), 0.7) * hill(0.12, 0.095, 1.8, 1.0), 0.0, 0.60)
    for late, f, much in ((-0.004, 150, 1.0), (0.017, 118, 0.85)):
        add(x, sub(0.16, f * 1.6, f, 0.012, 0.028), LEAD + late, 0.75 * much)
        add(x, tap(f * 2.1, 1.2), LEAD + late, 0.75 * much)
        add(x, air(0.07, 300, 2600, 1) * fall(0.07, 0.012, 0.001), LEAD + late, 1.1 * much)
    add(x, small_fire(0.28, 850), LEAD + 0.02, 0.45)
    save("taku_seal", warm(unit(near(x, 0.10)), 1.5), -22.5, less=4)


def taku_rises():  # RISES in guard.gd: a door of fire is swung round for 0.16 s and falls shut. Behind it the word, "tak-", and "-u" as the bolt
    seed(1402)
    x = blank(0.95)
    shut = 0.16
    n = int(0.17 * R)
    add(x, moving(n, bend((0, 300), (0.8, 1500), (1, 900)), 0.75) * hill(0.17, 0.145, 1.4, 0.8), 0.0, 0.85)
    for at, sec, mouth, much, lift in ((0.012, 0.115, "a", 0.75, 1.12), (shut + 0.012, 0.22, "u", 1.0, 0.94)):
        t = clock(sec)
        v = said(
            [(note(0, 2), 0.8), (note(0, 3), 1.0), (note(7, 2), 0.5)],
            sec,
            [(0, mouth), (sec, mouth)],
            5,
            0.8,
            0.10,
            lift * (1 - 0.08 * t / sec),
        )
        add(x, v * np.clip(t / 0.007, 0, 1) * np.clip((sec - t) / 0.05, 0, 1), at, 0.80 * much)
    add(x, sub(0.5, 120, 58, 0.03, 0.085), shut, 1.0)
    add(x, rock(98, 0.4, 0.35, 0.9, 1700), shut, 0.75)
    add(x, air(0.12, 250, 2600, 1) * fall(0.12, 0.018, 0.001), shut, 1.5)
    add(x, flames(0.60, 160, 1500, 1.2) * hill(0.60, 0.03, 1.0, 2.6), shut, 0.55)
    save("taku_rises", warm(unit(near(x, 0.12)), 1.6), -16.5, less=5)


def taku_holds():  # a loop of 4 s: fire that leans against something, a throat on two tones too close to each other (they grind, five times a second), and a beam that bends. Its loudness and height follow the load
    seed(1403)
    sec = 4.0
    n = int(sec * R)
    t = np.arange(n) / R
    x = flames(sec, 140, 1300, 0.9)
    x = x / x.std() * (0.80 + 0.12 * np.clip(drift(n, 6), -2, 2))
    for f, much in ((note(0, 3), 1.0), (note(0, 3) + 5.0, 0.8), (note(7, 3), 0.55), (note(0, 2), 0.6)):
        p = 2 * np.pi * (np.round(f * sec) * t / sec + 0.02 * drift(n, 1.5))  # whole turns: the end meets the beginning
        hum = shape(sum(np.sin(h * p + 0.6 * h * h) / h**1.1 for h in range(1, 16)), peaks(*MOUTH["u"]))
        x += hum / hum.std() * 0.50 * much
    bends = creaks(sec, 19, ((210, 40, 1.0), (430, 80, 0.8), (870, 160, 0.5), (1650, 400, 0.22)))
    x += 0.62 * np.tanh(bends) * np.clip(0.45 + 0.55 * drift(n, 1.8), 0, 1.6)
    save("taku_holds", x, -19.5, loop=True)


def taku_warns():
    """The last WARNS (1.1 s) before it breaks by itself: let go! Cracks run through it, 7 a second and then 24, a thin tone climbs and trembles with them, the fire gutters.
    It is longer than that by 0.2 s, for friends whose word ends a little later; guard.gd stops it."""
    seed(1404)
    sec = 1.32
    n = int(sec * R)
    t = clock(sec)
    u = np.clip(t / 1.1, 0, 1)
    x = np.zeros(n)
    beat = np.zeros(n)
    at = 0.0
    while at < sec - 0.05:
        k = min(at / 1.1, 1)
        add(x, rock(480 * (1 + 0.5 * k) * r.uniform(0.9, 1.1), 0.10, 0.07, 0.9, 4200), at, 0.55 + 0.35 * k)
        add(beat, fall(0.12, 0.030, 0.004), at, 1.0)
        at += 1 / (7 * (24 / 7) ** k)
    v = said(
        [(note(0, 4), 1.0), (note(1, 4), 0.7), (note(0, 3), 0.6)],
        sec,
        [(0, "u"), (0.6, "a"), (sec, "e")],
        5,
        0.5,
        0.10,
        0.94 + 0.34 * u**1.4,
    )
    add(x, v * (0.30 + 0.70 * np.clip(beat, 0, 1)) * (0.65 + 0.35 * u) * np.clip(t / 0.03, 0, 1), 0, 0.60)
    add(x, flames(sec, 260, 1700, 1.4)[:n] * (0.25 + np.clip(beat, 0, 1)) * (0.5 + 0.5 * u), 0, 0.45)
    x *= np.clip((sec - t) / 0.15, 0, 1)
    save("taku_warns", warm(unit(x), 2.2), -15.5, less=3)


def taku_catches(k):
    """A blow runs into it and stops dead, at LEAD. No tone, nothing rings: all of it is over after 0.1 s but for the fire that flares. guard.gd takes the first while the word is empty and the third when it is full,
    each heavier than the one before, and with more cracks."""
    seed(1405 + k)
    heavy = (k - 1) / 2
    f = 165 * 0.76 ** (k - 1)
    x = blank(0.70)
    hit = air(0.10, 260, 4200 - 1000 * heavy, 1) * fall(0.10, 0.011 + 0.006 * heavy, 0.0005) * 2.2
    add(hit, rock(f * 1.7, 0.09, 0.13, 1.0, 2400), 0, 0.9)
    add(hit, tap(f * 3.1, 1.3), 0, 0.8)
    add(x, hit * np.clip((0.10 - clock(0.10)) / 0.02, 0, 1), LEAD, 1.0)
    add(x, sub(0.22, f * 1.5, f * 0.52, 0.018, 0.030 + 0.022 * heavy), LEAD, 0.75 + 0.45 * heavy)
    for _ in range(2 * k):
        add(x, rock(r.uniform(500, 900), 0.08, 0.05, 0.9, 4200), LEAD + r.uniform(0.03, 0.10 + 0.08 * heavy), r.uniform(0.12, 0.30))
    n = int(0.42 * R)
    add(x, moving(n, bend((0, 1500), (0.3, 800), (1, 300)), 0.8) * hill(0.42, 0.045, 1.2, 2.6), LEAD + 0.02, 0.24 + 0.16 * heavy)
    save(f"taku_catches_{k}", warm(unit(x), 4.0), -18.5 + 1.25 * (k - 1), less=5, keep_to=-42)


def taku_opens():  # "not" falls off: the bolt springs at once, all that was held presses out, and at LEAVES (0.13 s) it is free. The word that is left is shouted into it: "tak!"
    seed(1410)
    x = blank(1.0)
    add(x, rock(520, 0.12, 0.08, 0.9, 4600), 0.006, 0.8)
    add(x, air(0.05, 1200, 7000) * fall(0.05, 0.005, 0.0004), 0.006, 0.9)
    free = 0.13
    n = int(free * R)
    add(x, moving(n, bend((0, 260), (1, 1700)), 0.7) * (np.arange(n) / n) ** 1.3, 0.0, 0.7)
    sec = 0.19
    t = clock(sec)
    v = said(
        [(note(0, 2), 0.7), (note(0, 3), 1.0), (note(7, 3), 0.6)],
        sec,
        [(0, "a"), (sec, "a")],
        5,
        0.9,
        0.14,
        1.06 + 0.10 * np.exp(-t / 0.03) - 0.10 * t / sec,
    )
    add(x, v * np.clip(t / 0.006, 0, 1) * np.clip((sec - t) / 0.03, 0, 1), free - 0.02, 0.95)
    add(x, air(0.05, 1100, 3800) * fall(0.05, 0.009), free + sec - 0.02, 0.9)  # k
    add(x, sub(0.5, 125, 55, 0.04, 0.09), free, 0.85)
    add(x, moving(int(0.55 * R), bend((0, 1700), (0.3, 900), (1, 300)), 0.8) * hill(0.55, 0.03, 1.0, 2.2), free, 0.75)
    save("taku_opens", warm(unit(valley(x, 0.7, 0.12)), 1.6), -16.0, less=5, keep_to=-44)


def taku_leaves():  # one of the caught blows flies off: a short, burning tear, up to four in 0.21 s
    seed(1411)
    x = blank(0.30)
    n = int(0.24 * R)
    add(x, moving(n, bend((0, 700), (0.15, 2300), (1, 600)), 0.55) * hill(0.24, 0.022, 1.0, 2.0), 0.0, 1.0)
    add(x, tap(300, 1.0), 0.004, 0.55)
    save("taku_leaves", warm(unit(x), 1.4), -22.0, less=4)


def taku_fails():
    """It breaks before them, at LEAD: one blow, the clay splits, and then what makes it a loss: the throat gives way and sinks a fifth, the breath goes out of it, the last fire with it, and pieces fall.
    guard.gd has 1.4 s for it."""
    seed(1412)
    x = blank(1.46)
    add(x, sub(0.8, 130, 44, 0.05, 0.14), LEAD, 1.0)
    add(x, rock(82, 0.5, 0.45, 0.9, 1800), LEAD, 0.85)
    add(x, air(0.2, 300, 4000, 1) * fall(0.2, 0.024, 0.0008), LEAD, 1.8)
    for i in range(5):
        add(x, rock(r.uniform(300, 700), 0.14, 0.11, 0.9, 4000), LEAD + 0.018 * (i + 1) * r.uniform(0.7, 1.4), 0.38)
    sec = 1.05
    t = clock(sec)
    v = said(
        [(note(0, 3), 1.0), (note(3, 3), 0.6), (note(0, 2), 0.7)],
        sec,
        [(0, "a"), (0.25, "u"), (sec, "m")],
        5,
        0.9,
        0.16,
        2 ** (-7 / 12 * (t / sec) ** 0.7) * 1.04,
    )
    add(x, v * np.clip(t / 0.02, 0, 1) * (1 - t / sec) ** 1.4, LEAD + 0.05, 0.75)
    add(x, moving(int(1.2 * R), bend((0, 1300), (0.4, 520), (1, 180)), 0.7) * hill(1.2, 0.06, 1.0, 2.0), LEAD + 0.03, 0.50)
    add(x, crumbs(0.75, lambda u: 50 * (1 - u) ** 1.3, 420, 2800), LEAD + 0.22, 0.24)
    for at in (0.42, 0.50):  # the two halves
        add(x, rock(r.uniform(170, 250), 0.25, 0.2, 0.9, 1400), LEAD + at, 0.30)
    save("taku_fails", warm(unit(near(x, 0.10)), 1.6), -15.5, less=5, keep_to=-46)


# ---- "gar"
# Fire is not wind with a tone in it. Measured on recordings of real fires (artifacts, not in the game), and from the literature:
# - The body is noise below 250 Hz that falls steeply (energy ~ f^-2.5, Clavin and Siggia). From 1 to 8 kHz follows an even, quiet hiss 19 dB lower. There is a valley between them, and no hump where a throat or the wind has one.
# - It puffs 1.5 / sqrt(width in metres) times a second, never evenly, and laps faster and faster on top of that. When it flares, all of it gets louder, and the upper tones most.
# - 12 to 20 crackles a second, in clusters. Each is a click of all tones that is over after 0.3 to 1.5 ms. A few are a hundred times stronger than most: their heights follow a power law of 1.1 to 1.4.
FIRES = {  # two fires. crackle: a second; body, laps, sizzle, hiss: how much; steep: how fast the body falls towards the upper tones; big: how large the largest crackles are against the usual ones
    "grass": {
        "crackle": 2.0,
        "pops": 9.5,
        "body": 0.50,
        "laps": 0.50,
        "sizzle": 1.5,
        "hiss": 1.0,
        "steep": 1.35,
        "big": 30,
        "low": 120,
        "slow": 1.0,
        "tone": 1.0,
        "wild": 1.0,
    },
    "oil": {
        "crackle": 1.5,
        "pops": 11.0,
        "body": 0.80,
        "laps": 0.42,
        "sizzle": 0.5,
        "hiss": 1.0,
        "steep": 1.20,
        "big": 40,
        "low": 80,
        "slow": 0.62,
        "tone": 0.6,
        "wild": 1.25,
    },
}
FIRE = FIRES[sys.argv[2] if len(sys.argv) > 2 else "grass"]  # the other one: uv run ... tools/word_sounds.py FOLDER oil


def flares(
    n, puffs, wild=1.0
):  # how strongly it burns, around 1. puffs: how many a second. Quick to rise, slower to fall; a product of slow and fast swings, so that it is calm for a while and then not at all. Circular
    sec = n / R
    x = np.zeros(n)
    t = np.arange(n) / R
    at = r.uniform(0, 1 / puffs)
    while at < sec - 0.45 / puffs:
        long = r.lognormal(0, 0.35) / puffs
        since = (t - at) % sec
        x += r.lognormal(0, 0.45) * (1 - np.exp(-since / (0.13 * long))) * np.exp(-since / (0.42 * long))
        at += long
    x = np.log(x / x.mean() + 0.25)
    for speed, much in ((0.6, 0.18), (5.5, 0.20), (12, 0.24), (24, 0.26)):
        line = drift(n, speed)
        x += much * np.clip(line - line.mean(), -2.5, 2.5)
    x = np.exp(wild * FIRE["wild"] * (x - x.mean()))
    return x / x.mean()


def roars(heat, low, steep, reach=1.0):
    """The body. Its spectrum is drawn anew every 5 ms: where it flares, the upper tones come up more than the lower ones. Circular. steep: exponent of the amplitude"""
    n, size, hop = len(heat), 1024, 256
    parts = -(-n // hop)
    noise = r.standard_normal(parts * hop)
    f = np.maximum(np.fft.rfftfreq(size, 1 / R), 20)
    base = (f / low) ** 1.2 / (1 + (f / low) ** (1.2 + steep))
    more = np.clip(0.75 + 0.45 * np.log10(f / 100), 0.5, 1.35) * reach
    window = np.sin(np.pi * (np.arange(size) + 0.5) / size)
    out = np.zeros(parts * hop + size)
    noise = np.r_[noise, noise[:size]]
    for i in range(parts):
        h = heat[(i * hop + size // 2) % n]
        out[i * hop : i * hop + size] += window * np.fft.irfft(
            np.fft.rfft(noise[i * hop : i * hop + size] * window) * base * max(h, 1e-4) ** more, size
        )
    out[:size] += out[parts * hop :]
    return out[:n] * 0.5


def laps(
    heat, speed=20, low=80, high=420
):  # the flame beats like cloth: pressure that is driven against its limit and turns over, at no steady pace, and a puff of air with each. Circular
    n = len(heat)
    x = shape(r.standard_normal(n), lambda f: np.exp(-0.5 * (np.log2(np.maximum(f, 0.1) / speed) / 0.55) ** 2))
    x = np.tanh(2.2 * x / x.std())
    flap = shape(x, band(35, 260, 1))
    puff = shape(r.standard_normal(n), band(low, high, 1.5)) * np.clip(x + 0.15 * drift(n, 7), 0, 1) ** 1.5
    return (0.55 * flap / flap.std() + puff / puff.std()) * heat


def crackles(heat, rate, big=60, tone=3600, power=1.35, body=0.3):
    """Clicks of all tones, over in a blink. heat: where there is more of it, more of them. They come in clusters: one bursts open, and others follow within 20 ms.
    big: the largest against the smallest. Large ones have a body below 700 Hz, as wood and stalks have. Circular"""
    n = len(heat)
    x = np.zeros(n)
    much = np.clip(heat, 0, 4)
    sure = np.cumsum(much) / much.sum()
    first = r.poisson(rate * 0.62 * much.mean() * n / R)
    at = list(np.interp(r.uniform(0, 1, first), sure, np.arange(n)))
    i = 0
    while i < len(at):  # each has 0.38 followers
        at += [(at[i] + r.exponential(0.013) * R) % n for _ in range(r.poisson(0.38))]
        i += 1
    for place in at:
        high = min(r.pareto(power) + 1, big)
        k = int(0.022 * R)
        t = clock(0.022)
        ring = np.exp(r.uniform(np.log(0.00010), np.log(0.00060))) * (1 + 0.25 * np.log(high))
        f = tone * FIRE["tone"] * r.lognormal(0, 0.62)
        c = r.standard_normal(k) * np.exp(-t / ring) + 1.1 * np.sin(2 * np.pi * min(f, 15000) * t + r.uniform(0, 6)) * np.exp(
            -t / (ring * 0.9)
        )
        c += 0.05 * r.standard_normal(k) * np.exp(-t / 0.0045)  # what the place around answers
        if high > 5:
            q = r.uniform(230, 620)
            c += body * 0.9 * np.sin(2 * np.pi * q * t * (1 - 6 * t)) * np.exp(-t / 0.0028) * np.minimum(t / 0.0002, 1)
        j = int(place)
        c = c * high / 12
        m = min(k, n - j)
        x[j : j + m] += c[:m]
        x[: k - m] += c[m:]
    return x


def sizzles(
    heat, rate=700, lo=2600, hi=13000
):  # fat in a pan, sap in a stalk: so many small clicks that they are nearly a hiss, but only nearly. Circular
    n = len(heat)
    x = np.zeros(n)
    much = np.clip(heat, 0, 5)
    many = r.poisson(rate * much.mean() * n / R)
    at = np.interp(r.uniform(0, 1, many), np.cumsum(much) / much.sum(), np.arange(n)).astype(int)
    np.add.at(x, np.minimum(at, n - 1), r.lognormal(0, 0.95, many) * r.choice([-1, 1], many))
    grain = r.standard_normal(96) * np.exp(-np.arange(96) / 9)
    x = np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(grain, n), n)
    x = shape(x, band(lo, hi, 1))
    return x / (x.std() + 1e-9) * np.clip(heat, 0, 5) ** 0.35


def hisses(heat, lo=1400, hi=9000, even=1.2):  # gas that streams out: even for a moment, then it swells. Circular
    n = len(heat)
    x = shape(r.standard_normal(n), band(lo, hi, 1))
    return x / x.std() * np.clip(heat, 0, 5) ** even


def burning(heat, body=1.0, lap=1.0, crackle=20.0, sizzle=1.0, hiss=1.0, low=None, speed=20, tone=3600, reach=1.0, pops=1.0):
    """All of it together, of the kind FIRE says. The parts share one heat: what flares, flares in all of them."""
    k = FIRE
    x = body * k["body"] * unit_power(roars(heat, low or k["low"], k["steep"], reach))
    x += 0.55 * lap * k["laps"] * unit_power(laps(heat, speed * k["slow"]))
    x += 0.058 * hiss * k["hiss"] * hisses(heat, even=0.45)  # it hardly follows the flames: it comes from what lies below them
    x += 0.080 * sizzle * k["sizzle"] * sizzles(heat, 700)
    return x + pops * k["pops"] * crackles(heat, crackle * k["crackle"], k["big"], tone)


def strongest(x, sec=0.05):  # its loudest moment becomes 1
    p = np.cumsum(np.r_[0, x**2])
    k = int(sec * R)
    return x / np.sqrt((p[k:] - p[:-k]).max() / k)


def unit_power(x):
    return x / (x.std() + 1e-9)


def eases(sec, *points):  # a line through (seconds, height), rounded a little
    n = int(round(sec * R))
    p = np.array(points)
    x = np.interp(np.arange(n) / R, p[:, 0], p[:, 1])
    w = np.hanning(int(0.012 * R))
    return np.convolve(np.pad(x, len(w), "edge"), w / w.sum(), "same")[len(w) : -len(w)]


def catches(sec, rise, stay, strong=1.0, low=60, sharp=1.0):
    """Fire takes hold at the beginning of this piece: for `rise` seconds it spreads through the air and gets louder and brighter, then the air is used up and it falls together, uneven, within `stay` seconds."""
    n = int(round(sec * R))
    t = np.arange(n) / R
    line = (
        np.clip(t / rise, 0, 1) ** 1.6
        * np.where(t > rise, 0.08 + 0.92 * np.exp(-((np.maximum(t - rise, 0) / stay) ** 0.85)), 1)
        * np.clip((sec - t) / (0.35 * sec), 0, 1)
    )
    rough = flares(n, 5.0, 0.75) ** np.clip((t - rise * 0.5) / 0.10, 0.25, 1)
    heat = 3.2 * line * rough
    x = roars(heat, FIRE["low"], FIRE["steep"] * 0.95, 0.80 * sharp)
    x = x / np.abs(x).max() + 0.40 * laps(line * rough, 26 * FIRE["slow"], 80, 480)
    push = (
        np.sin(2 * np.pi * np.cumsum(low * (0.75 + 0.75 * np.exp(-(((t - rise) / (1.5 * rise)) ** 2)))) / R)
        * np.clip(t / rise, 0, 1) ** 1.5
        * np.exp(-np.maximum(t - rise, 0) / 0.10)
    )
    x += 1.25 * strong * push * (1 + 0.35 * np.clip(drift(n, 30), -2, 2))  # the air is pushed away. Uneven, or it is a drum
    front = np.clip(t / rise, 0, 1) ** 2.2 * np.exp(-np.maximum(t - rise, 0) / 0.085)
    return x + 0.15 * sharp * hisses(front, 900, 8000)


def struggles(sec, push, lean=0.0, wide=0.25):
    """The throat of "tak_holds", built after it: D, its fifth and its octaves behind closed lips, and every second beat of the vocal cords a little weaker, which makes the growl (37 a second under a tone of 73).
    push: how it swells, 0..; lean: how far its tone climbs with that. wide: how much the lips let through. Circular"""
    n = len(push)
    t = np.arange(n) / R
    lift = np.cumsum(push - push.mean()) / R  # comes back to nothing: the end meets the beginning
    x = np.zeros(n)
    for f, much in ((note(0, 2), 1.0), (note(0, 3), 0.85), (note(7, 3), 0.60), (note(0, 4), 0.35)):
        line = drift(n, 1.5)
        p = 2 * np.pi * (2 * np.round(f * sec / 2) * t / sec + lean * f * lift + 0.03 * line)  # an even number of turns, for the half ones
        hum = sum(np.sin(h * p + 0.6 * h * h) / h**1.1 for h in range(1, 20)) * (1 + 0.45 * np.sin(p / 2))
        mouth = shape(hum, peaks((210, 200, 1.0), (620, 200, wide), (1150, 300, 0.3 * wide)))
        x += mouth / mouth.std() * much
    return x / x.std()


def gar_seal():  # one hand is struck over the back of the other: skin drags for a blink, at LEAD it is through, and the small fire of the family stands in the hands
    seed(1701)
    x = blank(0.60)
    n = int(0.085 * R)
    add(x, moving(n, bend((0, 420), (1, 1250)), 0.7) * (np.arange(n) / n) ** 1.2, LEAD - 0.085, 0.42)
    for late, f, much in ((-0.003, 165, 1.0), (0.012, 215, 0.6)):
        add(x, tap(f, 0.8), LEAD + late, 0.85 * much)
    add(x, sub(0.20, 165, 98, 0.02, 0.036), LEAD - 0.002, 0.62)
    add(x, air(0.10, 220, 1700, 1) * fall(0.10, 0.016, 0.002), LEAD - 0.002, 1.0)
    add(x, small_fire(0.42, 980), LEAD + 0.02, 0.62)
    add(x, flames(0.40, 130, 900, 1.0) * hill(0.40, 0.06, 1.2, 1.8), LEAD + 0.03, 0.32)
    save("gar_seal", warm(unit(near(x, 0.11)), 1.5), -22.5, less=4)


def gar_holds():  # a loop of 5 s: the throat of "tak", closed, dark, and a little more fire round it. It pulls forward like a dog on a leash, seven uneven times: that is all it has of its own
    seed(1702)
    sec = 5.0
    n = int(sec * R)
    push = np.zeros(n)
    t = np.arange(n) / R
    for at in (0.42, 1.05, 1.90, 2.38, 3.02, 3.95, 4.55):
        off = (t - at + sec / 2) % sec - sec / 2
        push = np.maximum(push, r.uniform(0.65, 1.0) * np.where(off < 0, np.exp(-((off / 0.24) ** 2)), np.exp(-((off / 0.09) ** 2))))
    fire_ = flames(sec, 80, 820, 0.8)
    x = struggles(sec, push, 0.05, 0.30) * (0.80 + 0.40 * push) + 0.62 * fire_ / fire_.std() * (0.62 + 0.60 * push)
    save("gar_holds", x, -20.0, loop=True)


CATCHES = 0.32  # in "gar_lashed" the fire takes hold


def gar_lashed():
    """The arm swings a burning thing at LEAD: the flame is dragged through the air and tears. Just before CATCHES the air is drawn in, then everything in front of them stands in fire. No voice: it made a growl of the fire."""
    seed(1603)
    sec = 2.30
    n = int(round(sec * R))
    t = np.arange(n) / R
    x = np.zeros(n)
    swing = np.where((t > LEAD - 0.02) & (t < CATCHES + 0.05), np.sin(np.pi * np.clip((t - LEAD + 0.02) / 0.29, 0, 1)) ** 2, 0)
    torn = swing * np.clip(1 + 0.45 * np.clip(drift(n, 28), -2, 2), 0.05, 3)
    x += 0.27 * strongest(unit_power(roars(2 * torn, 260, 0.9)) + laps(torn, 38, 200, 1300) + 0.25 * hisses(torn))
    big = catches(sec - CATCHES + 0.02, 0.050 / FIRE["slow"] ** 1.6, 0.34 / FIRE["slow"], 1.0, 72 * FIRE["slow"] ** 0.7)
    add(x, strongest(big), CATCHES - 0.02, 1.0)
    after = np.interp(t, [0, CATCHES, CATCHES + 0.10, CATCHES + 0.5, sec], [0, 0, 1.0, 0.45, 0])
    x += 0.85 * crackles(after, 120, FIRE["big"], 3300) * FIRE["pops"] / 10 + 0.05 * FIRE["sizzle"] * sizzles(after, 1100)
    save("gar_lashed", valley(x, 1.0, 0.10, 2600), -14.0, less=4, keep_to=-46)


def gar_runs():
    """0 to 1.5 s the front of the fire races over dry grass: one tuft after the other goes up, unevenly, 9 to 20 a second and running into each other, and behind it the land burns on. Then the front is through."""
    seed(1604)
    sec = 2.05
    n = int(round(sec * R))
    t = np.arange(n) / R
    line = eases(sec, (0, 0.35), (0.10, 1), (1.5, 1), (1.75, 0.35), (sec, 0))
    front = np.zeros(n)
    at = 0.0
    while at < 1.55:
        long = r.uniform(0.06, 0.16) / FIRE["slow"]
        k = int(long * 2.2 * R)
        u = np.arange(k) / R
        add(
            front,
            np.clip(u / (0.22 * long), 0, 1) ** 1.4 * np.exp(-np.maximum(u - 0.22 * long, 0) / (0.40 * long)),
            at,
            r.lognormal(0, 0.45),
        )
        at += r.lognormal(0, 0.45) * 0.072 / FIRE["slow"]
    heat = line * (0.65 + 0.45 * front / front.mean()) * flares(n, 4.0, 0.30)
    x = burning(heat, 0.75, 0.9, 38, 1.4, 1.5, speed=27, tone=3400, reach=1.15, pops=0.85)
    tear = shape(r.standard_normal(n), band(380, 3200, 1)) * heat**1.3
    x += 0.24 * tear / tear.std()
    save("gar_runs", x * np.clip(t / 0.01, 0, 1), -16.5, less=4, keep_to=-44)


def gar_burns():  # a loop of 10 s: the wall, 3 m high. It puffs about twice a second, all along it, so that never everything is calm. Quiet between 500 Hz and 3 kHz: there people speak
    seed(1605)
    n = 10 * R
    here = flares(n, 2.1 * FIRE["slow"], 0.65)
    there = flares(n, 2.9 * FIRE["slow"], 0.65)
    x = burning(here, 1.0, 1.0, 19, 1.0, 1.0, speed=17)
    x += 0.60 * burning(there, 1.0, 0.9, 8, 0.6, 0.6, speed=24, tone=2700, low=FIRE["low"] * 1.5)
    x = shape(x, lambda f: 1 - 0.30 * np.exp(-0.5 * (np.log2(np.maximum(f, 1) / 1300) / 0.8) ** 2))
    save("gar_burns", shape(x, band(38, 16000, 1)), -23.0, loop=True)


def gar_touches(k):  # at LEAD a body catches fire: cloth goes up in a hot, short "fwoomp", and at once it sizzles and spits
    seed(1610 + k)
    sec = 1.15
    n = int(round(sec * R))
    t = np.arange(n) / R
    x = np.zeros(n)
    late = LEAD - 0.012
    add(x, strongest(catches(sec - late, r.uniform(0.024, 0.034) / FIRE["slow"], 0.15, 0.55, 95 * r.uniform(0.9, 1.1), 1.6)), late, 1.0)
    after = np.where(t > LEAD, np.clip((t - LEAD) / 0.03, 0, 1) * np.exp(-np.maximum(t - LEAD - 0.12, 0) / 0.26), 0) * np.clip(
        (sec - t) / 0.3, 0, 1
    )
    spits = after * np.clip(1 + 0.5 * np.clip(drift(n, 22), -1.8, 2), 0, 3)
    x += (0.10 + 0.05 * FIRE["sizzle"]) * sizzles(spits, 1500, 2200, 7500) + 0.10 * hisses(spits, 1700, 7000)
    x += 0.75 * crackles(spits, 110 * FIRE["crackle"] / 3, 30, 3900)
    x += 0.24 * laps(after, 24, 120, 800)
    save(f"gar_touches_{k}", near(x, 0.05), -16.5, less=4, keep_to=-46)


def gar_burning():  # a loop of 4 s: the player burns. Flames lick round the ears, quick and fluttering, and cloth sizzles
    seed(1620)
    heat = flares(4 * R, 3.6 * FIRE["slow"], 1.0)
    x = burning(heat, 0.70, 0.9, 24, 1.6, 1.2, low=95, speed=23, tone=4300, pops=0.8)
    save("gar_burning", shape(x, band(50, 16000, 1)), -20.0, loop=True)


def gar_dies():
    """0 to 0.8 s: it goes out, the flames fall together and lose their upper tones, beating slower and slower, and the last one closes with a soft puff. Then hot ground hisses and smokes, and a few stalks still crack."""
    seed(1606)
    sec = 2.9
    n = int(round(sec * R))
    t = np.arange(n) / R
    line = eases(sec, (0, 1), (0.25, 0.72), (0.60, 0.28), (0.80, 0), (sec, 0))
    heat = line * flares(n, 5.0, 0.8)
    x = burning(heat, 1.0, 1.2, 24, 0.9, 0.8, speed=16, reach=1.25)
    puff = int(0.30 * R)
    add(x, unit(roars(3 * hill(0.30, 0.035, 1.3, 2.6), 90, 1.1))[:puff], 0.74, 1.5 * FIRE["body"])
    smoke = np.where(t > 0.45, np.clip((t - 0.45) / 0.30, 0, 1) * np.exp(-np.maximum(t - 0.80, 0) / 0.55), 0) * np.clip(
        (sec - t) / 0.6, 0, 1
    )
    spits = smoke * np.clip(1 + 0.45 * np.clip(drift(n, 9), -2, 2), 0.05, 3)
    x += 0.20 * hisses(spits, 1900, 8000) + 0.16 * sizzles(spits, 420)
    last = np.where(t > 0.8, np.exp(-(t - 0.8) / 0.75), 0) * (t < sec - 0.25)
    x += 1.1 * crackles(last, 26 * FIRE["pops"] / 10, 18, 3000)
    save("gar_dies", x, -20.0, less=4, keep_to=-50)


# ---- "ren"
def ren_seal():  # two cupped hands meet, the fingertips a blink after the balls of the thumbs, and the air between them gives a hollow, soft sound, like a mouth that opens. The small fire of the family, seen through fingers
    seed(1801)
    x = blank(0.60)
    add(x, moving(int(0.12 * R), bend((0, 320), (1, 850)), 0.7) * hill(0.12, 0.095, 1.6, 1.0), 0.0, 0.28)
    for late, f, much in ((-0.004, 150, 1.0), (0.011, 240, 0.40), (0.018, 205, 0.45), (0.026, 262, 0.35)):
        add(x, tap(f, 0.7), LEAD + late, 0.80 * much)
    t = clock(0.22)
    hollow = np.sin(2 * np.pi * np.cumsum(250 + 95 * np.clip(t / 0.05, 0, 1)) / R) * fall(
        0.22, 0.034, 0.006
    )  # its tone climbs: the space opens
    add(x, hollow, LEAD, 0.55)
    add(x, sub(0.18, 150, 100, 0.02, 0.035), LEAD - 0.002, 0.50)
    add(x, air(0.14, 190, 1300, 1) * fall(0.14, 0.020, 0.004), LEAD - 0.002, 1.0)
    add(x, small_fire(0.40, 820), LEAD + 0.03, 0.52)
    save("ren_seal", warm(unit(near(x, 0.12)), 1.4), -22.5, less=4)


def ren_holds():
    """A loop of 6 s: the throat of "tak", closed, and under it air is drawn in, two long breaths, each deeper than the lips let through. The throat tightens with them and lets go a little at their end.
    The breath stays behind the throat: one feels it more than one hears it."""
    seed(1802)
    sec = 6.0
    n = int(sec * R)
    push = np.zeros(n)
    breath = np.zeros(n)
    for at, long in ((0.35, 2.75), (3.30, 2.60)):
        k = int(long * R)
        rises = hill(long, 0.80 * long, 1.3, 1.5)
        one = np.zeros(n)
        one[:k] = moving(k, bend((0, 260), (0.8, 640), (1, 420)), 0.55) * rises
        full = np.zeros(n)
        full[:k] = rises
        breath += np.roll(one, int(at * R))
        push += np.roll(full, int(at * R))
    fire_ = flames(sec, 75, 700, 0.7)
    x = struggles(sec, push, 0.035, 0.24) * (0.86 + 0.26 * push) + 0.42 * fire_ / fire_.std() + 0.50 * breath / breath.std()
    save("ren_holds", x, -20.0, loop=True)


SHOUTS = 0.22  # in "ren_shout": so long the world is silent


def ren_shout():
    """The last gasp is torn in and stops dead at 0.175 s. At SHOUTS: "ren!". The r rolls three times, the e is wide open, the n closes and hums away. The same throat as in "tak!" and "take!", on D and its fifth, only longer.
    With it goes a wall of air, deep and soft: it takes 0.05 s to stand, so that it pushes and does not strike, and then rolls out over the land."""
    seed(1803)
    x = blank(1.75)
    sec = 0.18
    n = int(sec * R)
    t = clock(sec)
    gasp = moving(n, bend((0, 330), (0.7, 980), (1, 1500)), 0.6) * (t / sec) ** 1.1 * np.clip((sec - t) / 0.008, 0, 1)
    add(x, gasp, 0.0, 0.26)
    inner = said([(note(0, 3), 1.0), (note(7, 3), 0.5)], sec, [(0, "u"), (sec, "e")], 4, 0.4, 0.5, 0.86 + 0.18 * t / sec)
    add(x, inner * (t / sec) ** 1.5 * np.clip((sec - t) / 0.008, 0, 1), 0.0, 0.13)
    sec = 1.25
    t = clock(sec)
    way = [(0, "r"), (0.085, "r"), (0.135, "ae"), (0.44, "ae"), (0.56, "n"), (sec, "n")]
    tone = np.interp(t, [0, 0.10, 0.20, 0.50, sec], [0.90, 1.00, 1.09, 1.0, 0.90])
    v = said([(note(0, 2), 0.9), (note(0, 3), 1.0), (note(7, 3), 0.55), (note(0, 1), 0.25)], sec, way, 4, 0.75, 0.035, tone)
    level = np.interp(t, [0, 0.012, 0.09, 0.15, 0.42, 0.56, 0.80, sec], [0, 0.50, 0.55, 1.0, 0.88, 0.50, 0.24, 0]) ** 1.15
    v = unit(shape(v, lambda f: (np.maximum(f, 60) / 500) ** 0.45))  # the mouth is wide open
    rolls = np.where(t < 0.105, 0.62 + 0.38 * np.cos(2 * np.pi * 28 * (t - 0.018)), 1.0)
    add(x, v * level * rolls, SHOUTS, 1.35)
    sec = 1.45
    n = int(sec * R)
    t = clock(sec)
    wall = np.clip(t / 0.05, 0, 1) ** 1.4 * np.exp(-np.maximum(t - 0.05, 0) / 0.30)
    deep = np.sin(2 * np.pi * np.cumsum(44 + 30 * np.exp(-t / 0.10)) / R)
    add(x, warm(deep, 1.6) * wall, SHOUTS, 0.62)
    add(x, air(sec, 55, 330, 1) * wall, SHOUTS, 0.80)
    add(
        x,
        moving(n, bend((0, 260), (0.08, 620), (0.45, 330), (1, 150)), 0.85)
        * hill(sec, 0.12, 1.3, 2.0)
        * np.clip(1 + 0.22 * drift(n, 9), 0.3, 2),
        SHOUTS,
        0.38,
    )
    x = valley(x, 1.6, 0.17, 1500)
    x[int(0.185 * R) : int(SHOUTS * R)] *= 0.05  # nothing at all, for a blink
    save("ren_shout", warm(unit(x), 1.6)[: int(2.2 * R)], -14.0, less=5, keep_to=-46)


def ren_passes(k):
    """The front goes over the listener. For 0.10 s it comes, then the ears are pressed shut: deep, and all else muffled for a moment. Cloth beats, grass is combed flat, sand runs after it, and it is gone at 0.7 s."""
    seed(1810 + k)
    sec = 0.80
    n = int(sec * R)
    t = clock(sec)
    x = np.zeros(n)
    comes = np.where(t < LEAD, (t / LEAD) ** 2.2, np.exp(-np.maximum(t - LEAD, 0) / 0.16)) * np.clip((0.74 - t) / 0.25, 0, 1)
    low = (1.0, 0.90, 1.10)[k - 1]
    push = np.clip((t - LEAD + 0.02) / 0.035, 0, 1) ** 1.3 * np.exp(-np.maximum(t - LEAD - 0.015, 0) / 0.13)
    x += 0.95 * warm(np.sin(2 * np.pi * np.cumsum(low * (46 + 26 * np.exp(-np.maximum(t - LEAD, 0) / 0.06))) / R), 1.8) * push
    x += 0.85 * air(sec, 60, 420, 1) * push * 1.6
    x += 0.62 * moving(n, bend((0, 300), (0.13, 1000 * low), (0.22, 520), (1, 260)), 0.75) * comes
    beats = np.where(t > LEAD, np.exp(-(t - LEAD) / 0.20), 0) * np.clip((0.74 - t) / 0.3, 0, 1) * np.clip((t - LEAD) / 0.02, 0, 1)
    x += 0.15 * laps(beats, r.uniform(17, 24), 140, 700)
    combs = np.exp(-(((t - LEAD - 0.09) / 0.11) ** 2)) * np.clip(1 + 0.4 * drift(n, 24), 0.1, 2.2)
    x += 0.075 * sizzles(combs, 900, 1100, 4800)
    sand = np.where(t > LEAD + 0.06, np.exp(-(t - LEAD - 0.06) / 0.17), 0) * np.clip((0.76 - t) / 0.25, 0, 1)
    x += 0.050 * sizzles(sand, 650, 2300, 7000)
    save(f"ren_passes_{k}", warm(unit(x), 1.5), -17.0, less=4, keep_to=-44)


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
        ward_passes(i)
    for i in range(1, 5):
        rift_slab(i)
    take_seal()
    take_splits()
    take_holds()
    # take_spoken is made by skill_sounds.py now
    for i in range(1, 6):
        take_breaks(i)
    taki_seal()
    taki_holds()
    taki_planted()
    taki_waits()
    taki_hush()
    for i in range(1, 5):
        taki_breaks(i)
    taki_sinks()
    taku_seal()
    taku_rises()
    taku_holds()
    taku_warns()
    for i in range(1, 4):
        taku_catches(i)
    taku_opens()
    taku_leaves()
    taku_fails()
    gar_seal()
    gar_holds()
    gar_lashed()
    gar_runs()
    gar_burns()
    for i in range(1, 4):
        gar_touches(i)
    gar_burning()
    gar_dies()
    ren_seal()
    ren_holds()
    ren_shout()
    for i in range(1, 4):
        ren_passes(i)
    for i in range(1, 3):
        rift_sinks(i)
    for path in sorted(OUT.glob("*.wav")):
        if path.name.startswith(("ward_", "rift_", "tak", "gar_", "ren_", "rag_breaks", "rag_spoken")):
            with wave.open(str(path)) as f:
                y = np.frombuffer(f.readframes(f.getnframes()), "<i2") / 32768
            p = np.abs(np.fft.rfft(y)) ** 2
            q = np.fft.rfftfreq(len(y), 1 / R)
            parts = [100 * p[(q >= a) & (q < b)].sum() / p.sum() for a, b in ((0, 150), (150, 600), (600, 2500), (2500, 24000))]
            print(
                "%-15s %5.2f s  %6.1f LUFS  peak %5.1f dB  ends %.4f %.4f  below 150, 600, 2500 Hz, above: %s %%"
                % (path.stem, len(y) / R, loudest(y), 20 * np.log10(np.abs(y).max()), y[0], y[-1], " ".join("%2.0f" % v for v in parts))
            )
