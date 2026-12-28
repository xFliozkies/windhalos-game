"""Hips and back that move like a body: what our movements take from Kimodo (text to movement, NVIDIA, on the computer of the workshop; game/CREDITS.md). Only a few curves are taken: hands and feet stay where our things and the ground are.
P="uv run --no-project --with numpy,scipy python tools/craft/bodies.py"
$P make TAKES      reads the takes of the workshop (artifacts/asset-lab/motion/work/takes) and writes bodies.npz. Only needed for another movement
at(name, s)     second s of a take -> 9 numbers against how one stands at its beginning: the hips to the right, up, to the back (metres; as our movements count),
                how far the hips turn to the right, lean forward, lean to the right, and the same for the back above them (degrees)"""

import sys
from pathlib import Path

import numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.spatial.transform import Rotation

HERE = Path(__file__).resolve().parent
RATE = 30
# name: take, is it mirrored, from picture, to picture, the picture of rest
TAKES = {"chop": ("chop2-2", True, 0, 110, 0), "climb": ("climb-4", False, 30, 120, 0)}


def make(folder):
    out = {}
    for name, (take, mirrored, a, b, still) in TAKES.items():
        d = np.load(Path(folder) / f"{take}.npz")
        n = d["names"].tolist()
        hips, chest = d["turn"][:, n.index("Hips")], d["turn"][:, n.index("Chest")]
        e = Rotation.from_matrix(hips).as_euler("YXZ", degrees=True)
        c = Rotation.from_matrix(np.einsum("nji,njk->nik", hips, chest)).as_euler("YXZ", degrees=True)
        p = d["place"][:, n.index("Hips")]
        side = 1.0 if mirrored else -1.0  # they look to +z and have +x at their left
        q = np.stack(
            [side * p[:, 0], p[:, 1], -p[:, 2], side * e[:, 0], e[:, 1], -side * e[:, 2], side * c[:, 0], c[:, 1], -side * c[:, 2]], 1
        )
        out[name] = gaussian_filter1d(q - q[still], 1.0, axis=0, mode="nearest")[a:b].astype(np.float32)
        print(name, np.ptp(out[name], axis=0).round(2).tolist())
    np.savez_compressed(HERE / "bodies.npz", **out)


_all = None


def at(name, s):
    global _all
    if _all is None:
        _all = dict(np.load(HERE / "bodies.npz"))
    q = _all[name]
    x = np.clip(s * RATE, 0, len(q) - 1.001)
    i = int(x)
    return q[i] + (q[i + 1] - q[i]) * (x - i)


if __name__ == "__main__":
    make(sys.argv[2])
