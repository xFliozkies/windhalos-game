"""Plays the music of the loading picture and the main menu into game/sound/menu.ogg.

uv run --with numpy --with scipy --with soundfile tools/menu_music.py

The piece was written for this game: the notes stand below. The instruments are recordings from VSCO 2 Community Edition (CC0), about 180 MB,
downloaded once into .local/samples. Form: A B C A. The game plays from the start and then goes round from the end of the first A
(LOOP, printed at the end, stands also in game/music.gd): both A are the same notes, so nobody hears where it goes round.
"""

import urllib.parse, urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import numpy as np
import soundfile as sf
from scipy import signal

ROOT = Path(__file__).resolve().parent.parent
HOME = ROOT.parent.parent if ROOT.parent.name == "worlds" else ROOT
STORE = HOME / ".local" / "samples"
OUT = ROOT / "game/sound/menu.ogg"
SOURCE = "https://raw.githubusercontent.com/sgossner/VSCO-2-CE/440300901dfe9275fd84e0b7763af1f8443ae62e/"
R = 44100
BEAT = 60 / 63
BAR = 4 * BEAT
LOUD = -24.0  # dB, middle loudness of the whole piece. The land is quiet (-27 to -42 dB): louder music would startle whoever set the volume for the wind
STEPS = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}
# file, notes as the files call them, what to add to their octave (measured), correction of the tuning in semitones,
# seconds to rise, seconds to fade, place from left (-1) to right (1), how much goes into the hall
KINDS = {
    "piano": ("Keys/Upright Nr1/UR1_{}_pp_RR1", "C1 C2 G2 C3 G3 C4 G4 C5 G5 C6", 0, 0.0, 0.004, 0.9, -0.12, 0.50),
    "harp": (
        "Strings/Harp/KSHarp_{}_mf",
        "D2 F2 A2 C3 E3 G3 B3 D4 F4 A4 C5 E5 G5 B5 D6 F6",
        0,
        0.1,
        0.004,
        1.4,
        0.38,
        0.60,
    ),
    "bass": ("Strings/Solo Contrabass/SusVib/BKCtbss_SusVib_{}_v1_rr1", "G0 A#0 C1 D1 E1 F#1 G#1 A1", 1, 0.0, 0.35, 0.9, 0.30, 0.35),
    "cello": ("Strings/Cello Section/susvib/susvib_{}_v1_1", "C1 E1 G1 B1 D2 F2 A2 C3 E3 G3", 1, 0.0, 0.30, 0.9, 0.42, 0.55),
    "viola": ("Strings/Viola Section/susvib/ViolaEns_susvib_{}_v1_1", "C2 E2 G2 B2 D3 F3 A3 C4 E4", 1, 0.0, 0.35, 0.9, 0.12, 0.60),
    "violin": ("Strings/Violin Section/susVib/VlnEns_susVib_{}_v1", "G2 B2 D3 F#3 A3 C4 E4 G4 B4", 1, 0.0, 0.30, 0.9, -0.42, 0.65),
    "flute": ("Woodwinds/Flute/susvib/LDFlute_susvib_{}_v1_1", "C3 E3 A3 C4 E4 A4 C5", 1, 0.0, 0.05, 0.35, -0.20, 0.75),
    "horn": ("Brass/F Horn/sus/MOHorn_sus_{}_v2_1", "D2 F2 A2 C3", 1, 0.0, 0.09, 0.5, -0.30, 0.90),
    "bell": ("Percussion/Glock/glock_medium_{}", "G4 C5 G5 C6", 1, 0.0, 0.002, 1.0, 0.25, 1.00),
}

# ---- the notes. One word a bar: its harmony, and what bass, cello, viola and violins hold in it
CHORDS = {
    "D": ("D2", "D3 A3", "F#4", "A4", "D3 A3 D4 E4 F#4 A4"),
    "D/F#": ("F#2", "F#3 A3", "D4", "A4", "F#3 A3 D4 E4 F#4 A4"),
    "E/D": ("D2", "D3 B3", "E4", "G#4", "D3 B3 E4 G#4 B4 E5"),  # the G sharp is the light in this piece
    "E/G#": ("G#1", "G#2 E3", "B3", "E4", "G#3 B3 E4 F#4 B4 E5"),
    "Bm": ("B1", "B2 F#3", "D4", "F#4", "B2 F#3 B3 D4 F#4 A4"),
    "G": ("G1", "G2 D3", "B3", "F#4", "G2 D3 B3 D4 F#4 A4"),
    "Em": ("E2", "E3 B3", "D4", "G4", "E3 B3 D4 F#4 G4 B4"),
    "Asus": ("A1", "A2 E3", "D4", "E4", "A2 E3 A3 D4 E4 A4"),
    "A": ("A1", "A2 E3", "C#4", "E4", "A2 E3 A3 C#4 E4 A4"),
}
A = "D E/D Bm G D E/D G Asus".split()
B = "D E/D Bm G D/F# Em E/G# Asus Bm G D/F# A".split()
C = "Bm G D/F# E/G# G D/F# Em Asus G D/F# Em Asus".split()
# melodies: note and how many beats, "-" is silence
CALL = "D4 1 A4 2 B4 1  G#4 3 - 1  - 4  - 4  D4 1 A4 2 E5 1  B4 3 - 1  - 1 D5 1 B4 1 A4 1  E4 3 - 1"
SONG = "D5 1 A5 2 B5 1  G#5 3 E5 1  F#5 1 D6 2 C#6 1  B5 3 A5 1  A5 1 F#5 2 D5 1  E5 1 G5 2 B5 1  G#5 1 B5 1 E5 2  E5 3 - 1"
BRIDGE = "D4 2 F#4 2  B3 3 A3 1  A3 1 D4 2 E4 1  C#4 3 - 1"
HIGH = (
    "F#5 2 E5 1 D5 1  D5 3 B4 1  A4 1 D5 1 F#5 2  E5 3 B4 1  G5 2 F#5 1 D5 1  F#5 1 E5 1 A4 2  B4 1 D5 1 G5 2  E5 4"
    "  D5 3 B4 1  A4 4  B4 2 G4 2  E4 4"
)
HORN = "- 16  B3 2 D4 2  D4 1 A3 3  G3 2 B3 2  A3 4"


def number(n: str) -> int:
    return 12 * (int(n[-1]) + 1) + STEPS[n[:-1]]


def fetch() -> None:
    names = [k[0].format(n) + ".wav" for k in KINDS.values() for n in k[1].split()]

    def one(name: str) -> None:
        f = STORE / name
        if not f.exists():
            f.parent.mkdir(parents=True, exist_ok=True)
            part = f.with_suffix(".part")
            part.write_bytes(urllib.request.urlopen(SOURCE + urllib.parse.quote(name)).read())
            part.replace(f)

    with ThreadPoolExecutor(8) as pool:
        list(pool.map(one, names))


class Player:
    """One instrument: takes the recording nearest to the note and shifts it by at most three semitones."""

    def __init__(self, kind: str) -> None:
        self.file, names, octave, self.tune, self.rise, self.fall, self.pan, self.hall = KINDS[kind]
        self.held = self.rise > 0.03
        self.takes = {}
        for n in names.split():
            x, r = sf.read(STORE / (self.file.format(n) + ".wav"), always_2d=True)
            assert r == R
            e = signal.fftconvolve((x**2).sum(1), np.ones(1024) / 1024, "same")
            x = x[max(int(np.argmax(e > e.max() * 0.02)) - 300, 0) :]
            part = x[int(0.6 * R) : int(3.0 * R)] if self.held else x[: int(0.5 * R)]
            self.takes[number(n) + 12 * octave] = x / np.sqrt((part**2).mean())
        self.made = {}

    def note(self, m: int, seconds: float) -> np.ndarray:
        if m not in self.made:
            near = min(self.takes, key=lambda k: abs(k - m))
            assert abs(near - m) <= 3, (self.file, m)
            x = self.takes[near]
            speed = 2 ** ((m - near + self.tune) / 12)
            at = np.arange(int((len(x) - 1) / speed)) * speed
            self.made[m] = np.stack([np.interp(at, np.arange(len(x)), x[:, c]) for c in range(2)], 1)
        x = self.made[m]
        n = min(int((seconds + self.fall) * R), len(x))
        t = np.arange(n) / R
        shape = np.clip(t / self.rise, 0, 1) * np.clip((n / R - t) / self.fall, 0, 1)
        return x[:n] * np.sin(shape * np.pi / 2)[:, None]


def hall() -> np.ndarray:
    """A large quiet room: noise that dies away, the high tones sooner."""
    r = np.random.default_rng(7)
    n = int(4.5 * R)
    t = np.arange(n) / R
    out = np.zeros((n, 2))
    for low, high, dies in [(120, 500, 3.4), (500, 2000, 2.9), (2000, 5000, 1.9), (5000, 10000, 1.0)]:
        band = signal.butter(2, [low, high], "bandpass", fs=R, output="sos")
        out += signal.sosfilt(band, r.normal(size=(n, 2)), axis=0) * np.exp(-6.9 * t / dies)[:, None]
    out *= np.clip((t - 0.022) / 0.05, 0, 1)[:, None]
    return out / np.sqrt((out**2).sum() / 2)


def piece() -> tuple[np.ndarray, float]:
    bars = A + B + C + A
    total = int((len(bars) * BAR + 8) * R)
    dry, wet = np.zeros((total, 2)), np.zeros((total, 2))
    with ThreadPoolExecutor(6) as pool:
        players = dict(zip(KINDS, pool.map(Player, KINDS)))

    def play(kind: str, note: str, at: float, beats: float, db: float) -> None:
        p = players[kind]
        x = p.note(number(note), beats * BEAT + (0.25 if p.held else 1.2)) * 10 ** (db / 20)
        x = x * [np.cos((p.pan + 1) * np.pi / 4) * 1.41, np.sin((p.pan + 1) * np.pi / 4) * 1.41]
        i = max(int((at * BEAT + 0.15 - (0.12 if p.held else 0)) * R), 0)
        dry[i : i + len(x)] += x
        wet[i : i + len(x)] += x * p.hall

    def sing(kind: str, tune: str, bar: int, db: float, swell: float = 0.0, seed: int = 0) -> None:
        r = np.random.default_rng(seed)
        words = tune.split()
        at = bar * 4.0
        for note, beats in zip(words[::2], words[1::2]):
            if note != "-":
                long = min(float(beats) - 1, 2) * 0.8  # long notes carry the phrase
                play(kind, note, at + r.normal(0, 0.012), float(beats), db + long + swell * np.sin(np.pi * (at - bar * 4) / 32))
            at += float(beats)

    def section(names: list[str], first: int, harp: float, strings: float | None, seed: int, violins: bool = True) -> None:
        r = np.random.default_rng(seed)
        for k, name in enumerate(names):
            bass, cello, viola, violin, chord = CHORDS[name]
            at = (first + k) * 4.0
            notes = chord.split()
            way = [0, 1, 2, 3, 5, 4, 3, 2] if k % 2 else [0, 1, 2, 4, 3, 5, 4, 2]
            for j, w in enumerate(way):
                if strings is None and j in (3, 6, 7):  # A: open, with pauses
                    continue
                play(
                    "harp", notes[w], at + j * 0.5 + r.normal(0, 0.014), 2.0, harp + (1.5 if j == 0 else -1.2 * (j % 2)) + r.normal(0, 0.6)
                )
            if strings is not None:
                play("bass", bass, at, 4.0, strings - 1)
                for n in cello.split():
                    play("cello", n, at, 4.0, strings - 2)
                play("viola", viola, at, 4.0, strings - 3)
                if violins:
                    play("violin", violin, at, 4.0, strings - 4)

    def open_part(first: int) -> None:
        section(A, first, -24, None, 11)
        sing("piano", CALL, first, -17.5, 0, 12)
        for k, name in enumerate(A):  # a quiet ground: low strings alone
            play("cello", CHORDS[name][1].split()[0], (first + k) * 4.0, 4.0, -31)
            play("viola", CHORDS[name][2], (first + k) * 4.0, 4.0, -35)
            play("piano", CHORDS[name][1].split()[0], (first + k) * 4.0, 3.0, -25)
        for bar, note in [(2, "F#6"), (3, "D6"), (7, "A5")]:  # a splinter of light answers
            play("bell", note, (first + bar) * 4.0 + 2.0, 2.0, -37)

    b, c, end = len(A), len(A + B), len(A + B + C)
    open_part(0)
    section(B[:8], b, -25, -29, 21, violins=False)
    section(B[8:], b + 8, -25, -27.5, 22)
    sing("flute", SONG, b, -24, 1.5, 23)
    sing("cello", BRIDGE, b + 8, -22.5, 0, 24)
    section(C[:8], c, -24, -26, 31)
    section(C[8:], c + 8, -25, -28.5, 32)
    sing("violin", HIGH, c, -24, 2.0, 33)
    sing("horn", HORN, c, -23.5, 0, 34)
    sing("piano", "- 32  D5 3 B4 1  A4 4  B4 2 G4 2  E4 4", c, -22, 0, 35)
    open_part(end)
    out = dry * 0.8 + np.stack([signal.fftconvolve(wet[:, i], hall()[:, i])[:total] for i in range(2)], 1) * 0.55
    out = signal.sosfilt(signal.butter(2, 32, "highpass", fs=R, output="sos"), out, axis=0)
    return out[: int(len(bars) * BAR * R)], b * BAR


def loudness(x: np.ndarray) -> float:
    """As ITU BS.1770 measures it, without the gates."""
    b1, a1 = [1.53084, -2.65098, 1.16908], [1.0, -1.66365, 0.71260]
    b2, a2 = [1.0, -2.0, 1.0], [1.0, -1.98917, 0.98920]
    y = signal.lfilter(b2, a2, signal.lfilter(b1, a1, x, axis=0), axis=0)
    return -0.691 + 10 * np.log10((y**2).mean(0).sum() + 1e-12)


def main() -> None:
    fetch()
    x, loop = piece()
    x *= 10 ** ((LOUD - loudness(x)) / 20)
    top = np.abs(x).max()
    assert top < 0.95, f"too loud: {top}"
    with sf.SoundFile(OUT, "w", R, 2, format="OGG", subtype="VORBIS", compression_level=0.45) as f:
        for i in range(0, len(x), R):  # in small parts: the encoder cannot take all at once
            f.write(x[i : i + R])
    print(f"{OUT.name}: {len(x) / R:.2f} s, {OUT.stat().st_size / 1e6:.1f} MB, highest {20 * np.log10(top):.1f} dB, LOOP {loop:.6f}")
    for i, name in enumerate(["A", "B", "C", "A"]):
        a = [0, len(A), len(A + B), len(A + B + C), len(A + B + C + A)]
        print(name, f"{loudness(x[int(a[i] * BAR * R) : int(a[i + 1] * BAR * R)]):.1f} dB")


if __name__ == "__main__":
    main()
