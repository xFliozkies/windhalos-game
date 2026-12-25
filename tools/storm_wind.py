"""Makes the wind of the turning storm in game/sound/ (storm_bed, storm_arm, storm_shaft) out of nothing but noise. uv run --with numpy --with scipy tools/storm_wind.py

Every loop is a circle: the noise repeats after exactly its length, and so does everything that moves in it. So there is no seam that would have to be hidden.
The noise is cut into narrow bands, and each band gets its own slow life: that is the difference between wind and a hiss."""

import wave
from pathlib import Path
import numpy as np
from scipy.ndimage import gaussian_filter1d

R = 32000  # there is nothing above 6 kHz in it
OUT = Path(__file__).resolve().parent.parent / "game/sound"
LOUD = -30.0  # LUFS, like all loops of the game: the mix is made in game/storm_wind.gd
STEP = 320  # samples between two values of a movement: 100 a second


def noise(r: np.random.Generator, n: int) -> np.ndarray:
    """The spectrum of white noise that repeats after n samples."""
    return np.fft.rfft(r.normal(size=n))


def life(r: np.random.Generator, bands: int, n: int, seconds: float, wide: float) -> np.ndarray:
    """A random movement for each band, about 1 strong; it changes within so many seconds, and neighbours within `wide` bands move together."""
    x = gaussian_filter1d(r.normal(size=(bands + 60, n // STEP)), seconds * R / STEP / 2.5, axis=1, mode="wrap")
    x = gaussian_filter1d(x, wide, axis=0)[30:-30]
    return x / x.std()


def sound(r: np.random.Generator, n: int, middles: np.ndarray, db: np.ndarray) -> np.ndarray:
    """Noise in narrow bands round these frequencies, each as loud as db says at each moment."""
    f = np.maximum(np.fft.rfftfreq(n, 1 / R), 1e-3)
    white, out = noise(r, n), np.zeros(n)
    wide = np.log2(middles[1] / middles[0])
    at = np.arange(n) / STEP
    for m, d in zip(middles, db):
        x = np.log2(f / m) / wide
        band = np.fft.irfft(white * np.where(np.abs(x) < 1, np.cos(np.clip(x, -1, 1) * np.pi / 2), 0) / np.sqrt(m), n)  # white to pink
        out += band * np.interp(at, np.arange(len(d) + 1), np.append(10 ** (d / 20), 10 ** (d[0] / 20)))
    return out


def loud(x: np.ndarray) -> float:
    """How loud it is for the ear, LUFS (ITU-R BS.1770 without its gate)."""
    f = np.fft.rfftfreq(x.shape[-1], 1 / R)
    high = f**2 / np.sqrt((38.1**2 - f**2) ** 2 + (2 * f * 38.1) ** 2 + 1e-9)
    shelf = np.sqrt((1 + (f / 1500) ** 4 * 10**0.4) / (1 + (f / 1500) ** 4))
    p = (np.abs(np.fft.rfft(x)) * high * shelf) ** 2
    return -0.691 + 10 * np.log10(p.sum() * 2 / x.shape[-1] ** 2)


def save(name: str, x: np.ndarray) -> None:
    x = np.atleast_2d(x)
    x = x * 10 ** ((LOUD - loud(x)) / 20)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as f:
        f.setnchannels(len(x))
        f.setsampwidth(2)
        f.setframerate(R)
        f.writeframes((np.clip(x, -1, 1) * 32767).round().astype("<i2").T.tobytes())


def slope(f: np.ndarray, points: list) -> np.ndarray:
    return np.interp(np.log2(f), np.log2([p[0] for p in points]), [p[1] for p in points])[:, None]


def bed() -> None:
    """The whole wheel from afar: wide deep air, both ears different, now one side ahead and now the other. Its great breath comes from the game, or it would return every 40 s."""
    n, r = R * 40, np.random.default_rng(710)
    f = 2 ** np.arange(np.log2(42), np.log2(3000), 1 / 3)
    basis = slope(f, [(42, -9), (60, -2), (110, 0), (220, -2), (420, -6), (800, -14), (1600, -29), (3000, -46)])
    breath, howl = life(r, 1, n, 7.0, 1), life(r, len(f), n, 4.5, 1.6)
    ears = []
    for _ in range(2):
        own = life(r, len(f), n, 3.0, 2.0)
        ears.append(sound(r, n, f, basis + 0.6 * breath + 2.2 * howl + 2.0 * own))
    save("storm_bed", np.array(ears))


def arm() -> None:
    """A thick arm overhead: a heavy body, and on it the tearing of the cloud, uneven, two or three times a second."""
    n, r = R * 36, np.random.default_rng(720)
    f = 2 ** np.arange(np.log2(45), np.log2(5000), 1 / 3)
    basis = slope(f, [(45, -8), (70, -2), (130, 0), (260, -2), (500, -5), (900, -11), (1800, -22), (5000, -44)])
    high = slope(f, [(45, 0), (150, 0.35), (500, 1), (5000, 1.3)])
    tear, roll = life(r, 1, n, 0.45, 1), life(r, len(f), n, 1.6, 1.8)
    save("storm_arm", sound(r, n, f, basis + (1.6 * tear + 1.8 * life(r, len(f), n, 0.25, 1.5)) * high + 2.6 * roll))


def shaft() -> None:
    """The red shaft: hollow like a huge pipe, its three hollows never quite still, and through it air is drawn in, upwards, again and again."""
    n, r = R * 34, np.random.default_rng(730)
    f = 2 ** np.arange(np.log2(45), np.log2(4000), 1 / 9)
    long = n // STEP
    t = np.arange(long) * STEP / R
    basis = slope(f, [(45, -12), (75, -4), (140, 0), (330, -3), (700, -11), (1500, -24), (4000, -46)])
    db = np.repeat(basis - 5, long, axis=1)
    lf = np.log2(f)[:, None]
    for m, strong, wide in [(98, 7, 0.20), (187, 9, 0.17), (331, 8, 0.15)]:  # no simple ratio, or it would be a tone of an organ
        at = np.log2(m) + 0.13 * life(r, 1, n, 3.5, 1)
        db += strong * np.exp(-(((lf - at) / wide) ** 2))
    pull = np.zeros_like(db)
    count = 13
    for i in range(count):
        end = (i + r.uniform(-0.38, 0.38)) * t[-1] / count
        takes = r.uniform(3.5, 6.5)
        since = (t - end + takes) % (n / R) / takes  # 0 it begins, 1 it is swallowed
        grows = np.where(since < 1, since**1.7, np.exp(-(since - 1) * takes / 0.35))
        way = np.log2(r.uniform(85, 130)) + r.uniform(1.7, 2.5) * np.minimum(since, 1) ** 1.6
        pull += r.uniform(0.6, 1.0) * grows * np.exp(-(((lf - way) / 0.42) ** 2))
    db += 9 * np.tanh(pull) + 1.6 * life(r, len(f), n, 0.8, 4) + 1.2 * life(r, 1, n, 5, 1)
    save("storm_shaft", sound(r, n, f, db))


if __name__ == "__main__":
    bed()
    arm()
    shaft()
