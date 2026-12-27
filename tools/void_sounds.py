"""The sounds of the void (game/hom/): space tears open, swallows, shuts, and hums while one looks into it. Nothing but noise and tones. uv run --with numpy --with scipy tools/void_sounds.py
Each blow comes LEAD seconds after the beginning."""

import wave
from pathlib import Path

import numpy as np
from scipy import signal

R = 44100
LEAD = 0.05
OUT = Path(__file__).resolve().parent.parent / "game/sound/hom"


def clock(sec):
    return np.arange(int(sec * R)) / R


def band(x, lo, hi, order=2):
    return signal.sosfilt(signal.butter(order, [lo, hi], "bandpass", fs=R, output="sos"), x)


def sweep(noise, cuts, width=0.6):  # noise through a mouth that moves: cuts = [(second, Hz) ...]
    t = np.arange(len(noise)) / R
    f = np.exp(np.interp(t, [c[0] for c in cuts], np.log([c[1] for c in cuts])))
    out, low, mid = np.zeros(len(noise)), 0.0, 0.0
    k = 2 * np.sin(np.pi * np.minimum(f, 7000) / R)
    for i in range(len(noise)):
        low += k[i] * mid
        mid += k[i] * (noise[i] - low - width * mid)
        out[i] = mid
    return out


def add(x, y, at, much):
    i = int(at * R)
    n = min(len(y), len(x) - i)
    x[i : i + n] += y[:n] * much


def hill(t, rise, fall):
    return np.clip(t / rise, 0, 1) * np.exp(-np.maximum(t - rise, 0) / fall)


def room(x, sec=1.6, much=0.25, seed=9):  # a large empty space behind it
    r = np.random.default_rng(seed)
    t = clock(sec)
    far = signal.fftconvolve(x, band(r.normal(size=len(t)), 180, 3200) * np.exp(-t * 4.2))[: len(x)]
    return x + much * far / max(np.abs(far).max(), 1e-9) * np.abs(x).max()


def save(name, x, peak, loop=False):
    x = signal.sosfiltfilt(signal.butter(2, 26, "highpass", fs=R, output="sos"), x)
    x = x / np.abs(x).max() * 10 ** (peak / 20)
    if not loop:
        x *= np.clip((len(x) - np.arange(len(x))) / (0.06 * R), 0, 1)
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(R)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
    print(f"{name}: {len(x) / R:.2f} s, peak {peak} dB, loudness {20 * np.log10(np.sqrt((x**2).mean())):.1f} dB")


def tears(r, sec, high):  # cloth and ice at once: a dense row of tiny cracks that runs quicker and quicker
    x = np.zeros(int((sec + 0.3) * R))
    at = 0.0
    while at < sec:
        u = at / sec
        t = clock(0.03)
        f = r.uniform(0.5, 1.0) * high * (0.6 + 0.9 * u)
        add(
            x,
            np.sin(2 * np.pi * f * t) * np.exp(-t * r.uniform(180, 500)) + r.normal(size=len(t)) * np.exp(-t * 420) * 0.8,
            at,
            r.uniform(0.2, 1.0) * (0.35 + 0.65 * u),
        )
        at += r.exponential(0.0055) * (1.7 - 1.2 * u)
    return x


def opens():
    r = np.random.default_rng(71)
    x = np.zeros(int(1.5 * R))
    add(x, tears(r, 0.24, 5200), LEAD, 0.55)
    t = clock(1.2)
    add(x, sweep(r.normal(size=len(t)), [(0, 5200), (0.16, 1500), (1.2, 260)], 0.5) * hill(t, 0.05, 0.22), LEAD, 1.0)
    add(x, np.sin(2 * np.pi * np.cumsum(38 + 60 * np.exp(-t * 9)) / R) * hill(t, 0.03, 0.35), LEAD + 0.10, 1.5)  # the air falls in
    return room(x, much=0.3)


def swallows():  # the thing is drawn in: a breath backwards that ends at LEAD + 0.62
    r = np.random.default_rng(72)
    x = np.zeros(int(1.0 * R))
    t = clock(0.62)
    grow = (t / 0.62) ** 2.6
    add(x, sweep(r.normal(size=len(t)), [(0, 260), (0.45, 900), (0.62, 3400)], 0.35) * grow, LEAD, 1.0)
    tone = sum(np.sin(2 * np.pi * np.cumsum(f * (1 + 0.9 * grow)) / R + p) * a for f, a, p in ((73, 1.0, 0), (110, 0.5, 1), (147, 0.35, 2)))
    add(x, tone * grow, LEAD, 0.35)
    return x


def shuts():  # and space claps together: one dry blow, deep below it, and glass that rings away far off
    r = np.random.default_rng(73)
    x = np.zeros(int(1.7 * R))
    t = clock(1.5)
    add(x, r.normal(size=len(t)) * np.exp(-t * 130), LEAD, 0.7)
    add(x, np.sin(2 * np.pi * np.cumsum(44 + 95 * np.exp(-t * 26)) / R) * hill(t, 0.004, 0.17), LEAD, 1.6)
    for f, a, d in ((1174.7, 0.10, 5.0), (1760.0, 0.07, 6.5), (2637.0, 0.05, 8.0), (3951.0, 0.025, 11.0)):
        add(
            x, np.sin(2 * np.pi * f * (1 + 0.0006 * np.sin(2 * np.pi * 5 * t)) * t) * np.exp(-t * d) * np.clip(t * 90, 0, 1), LEAD + 0.02, a
        )
    return room(x, much=0.35)


def hums():  # four seconds that go round: whoever holds the void open hears how large it is
    n = 4 * R
    r = np.random.default_rng(74)
    t = np.arange(n) / R
    x = sum(
        a * np.sin(2 * np.pi * f * t + p) * (0.75 + 0.25 * np.sin(2 * np.pi * k / 4 * t + p))
        for f, a, p, k in ((55, 1.0, 0, 1), (82.5, 0.55, 1, 2), (110.25, 0.32, 2, 1), (165, 0.16, 4, 3))
    )
    f = np.fft.rfft(r.normal(size=n))
    hz = np.fft.rfftfreq(n, 1 / R)
    wind = np.fft.irfft(f * np.exp(-((np.log(np.maximum(hz, 1) / 420) / 0.55) ** 2)), n)
    return x + 0.5 * wind / np.abs(wind).max() * (0.7 + 0.3 * np.sin(2 * np.pi * t / 4))


def refuses():  # full: it opens a hand wide, groans and throws the thing back
    r = np.random.default_rng(75)
    x = np.zeros(int(0.9 * R))
    add(x, tears(r, 0.12, 3600), LEAD, 0.4)
    t = clock(0.7)
    add(
        x,
        np.sin(2 * np.pi * np.cumsum(92 - 34 * np.clip(t / 0.4, 0, 1)) / R) * hill(t, 0.04, 0.16) * (1 + 0.6 * np.sin(2 * np.pi * 31 * t)),
        LEAD + 0.08,
        1.2,
    )
    return room(x, much=0.2)


# opens, swallows and shuts are made by skill_sounds.py now
if __name__ == "__main__":  # tools/craft/sounds.py takes its tools from here
    save("hums", hums(), -14, loop=True)
    save("refuses", refuses(), -7)
