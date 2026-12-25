"""Makes the three thunders in game/sound/ out of nothing but noise. uv run --with numpy --with scipy tools/thunder.py"""

import wave
from pathlib import Path
import numpy as np
from scipy import signal

R = 44100
OUT = Path(__file__).resolve().parent.parent / "game/sound"
for k in range(3):
    r = np.random.default_rng(400 + k)
    n = int(R * (7.5 + k))
    t = np.arange(n) / R
    low = lambda f, o=2: signal.sosfilt(signal.butter(o, f, fs=R, output="sos"), r.normal(size=n))
    out = np.zeros(n)
    # the crack: many short blows close together, each a little duller than the one before
    for i in range(16 + 5 * k):
        at = abs(r.normal(0, 0.10)) if i < 9 else r.uniform(0.15, 0.9)
        e = np.where(t > at, np.exp(-(t - at) * r.uniform(16, 45)), 0) * np.clip((t - at) * 700, 0, 1)
        out += e * low(r.uniform(1400, 5200) * (0.55 if at > 0.2 else 1)) * r.uniform(0.25, 0.9) * (0.45 if at > 0.2 else 1)
    # the rolling: deep noise that swells and falls as the sound comes back from far cloud
    roll = np.zeros(n)
    for i in range(13):
        at = r.uniform(0.1, 5.2)
        wide = r.uniform(0.25, 0.9)
        roll += np.exp(-(((t - at) / wide) ** 2)) * np.exp(-at * 0.42) * r.uniform(0.5, 1.0)
    out += roll * low(170, 2) * 9.0 + roll * low(480, 2) * 1.9
    out += np.clip(t * 9, 0, 1) * np.exp(-t * 0.75) * low(70, 2) * 8.0
    out = signal.sosfilt(signal.butter(2, 28, "highpass", fs=R, output="sos"), out)
    out = np.tanh(out / np.percentile(np.abs(out), 99.6) * 1.3) * np.clip((t[-1] - t) / 1.4, 0, 1)
    with wave.open(str(OUT / f"thunder_{k + 1}.wav"), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(R)
        f.writeframes((out / np.abs(out).max() * 0.86 * 32767).astype("<i2").tobytes())
