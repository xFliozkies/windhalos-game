"""The whole body of whoever throws a word, as friends see it: takes of the workshop (artifacts/asset-lab/motion, Kimodo), timed to the numbers of our words.
P=artifacts/asset-lab/motion/work/venv/bin/python       from the main folder of the workshop's computer
$P worlds/NAME/tools/casts/bodies.py      reads motion/work/body/cast_*.npz (src/body.py there) and writes game/figure/casts.json. Only needed to change a movement
For each word: "winds", by how far it is charged (0 to 1), and "goes", by seconds since it was let go. One row is what figure/casts.gd reads (COLUMNS).
Places in metres, turns in degrees, all against how one stands at rest, in the space of the figure: +x its left, +y up, +z ahead."""

import json
import os
import sys
from pathlib import Path

import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import gaussian_filter1d
from scipy.spatial.transform import Rotation

ROOT = Path(__file__).resolve().parents[2]
HOME = ROOT.parents[1] if ROOT.parent.name == "worlds" else ROOT
LAB = HOME / "artifacts/asset-lab/motion"
RATE = 60
WINDS = 24  # rows from empty to full
COLUMNS = [
    "hips place 3",
    "hips turn, lean, tilt 3",
    "chest 3",
    "head 3",
    "left foot place 3, turn, heel 2",
    "right foot 5",
    "left and right hand ahead 2",
]
# name: take, times of the charge [(charged, picture)], times after letting go [(second, picture)], and how much of the take is used
WORDS = {
    "tak": dict(
        take="cast_tak2",
        winds=[(0, 8), (0.35, 34), (1, 47)],
        goes=[(0, 47), (0.05, 86), (0.10, 97), (0.17, 108), (0.32, 114), (0.62, 134), (0.95, 150), (1.35, 190)],
        ends=1.5,
        back=0.62,  # of the turn to the right, and to the left
        fore=0.46,
        lean=0.75,
        wide=0.70,  # how far the feet stand apart
        ahead=[(0, 0), (0.05, 0.05), (0.15, 0.17), (0.32, 0.16), (0.7, 0.05), (1.1, 0)],  # metres the weight goes forward besides
        bends=[(0, 0), (0.06, -2), (0.16, 7), (0.35, 5), (0.8, 0)],  # degrees the chest leans forward besides
        nods=0.0,
        still=[12],  # the feet that never leave their place, by their first column: the other one turns on its ball
        hands=[(0, 0, 0), (0.05, -0.04, 0.07), (0.12, -0.09, 0.19), (0.30, -0.08, 0.17), (0.6, 0, 0.03), (0.9, 0, 0)],
        turns=0.18,  # so much of its turn and its lean the head takes along: the eyes stay on the goal
    ),
    "ren": dict(
        take="cast_ren",
        winds=[(0, 66), (0.45, 92), (1, 110)],
        goes=[(0, 112), (0.15, 124), (0.21, 170), (0.27, 192), (0.35, 212), (0.62, 222), (0.95, 244), (1.25, 253), (1.75, 304), (2.1, 330)],
        ends=2.3,
        back=1.0,
        fore=1.0,
        lean=0.95,
        wide=0.86,
        ahead=[(0, 0), (0.14, -0.03), (0.28, 0.13), (0.6, 0.10), (1.0, 0.0)],
        bends=[(0, 0), (0.14, 6), (0.27, -15), (0.6, -13), (1.0, 0)],
        nods=-6.0,
        still=[12, 17],
        hands=[(0, 0, 0), (0.16, -0.02, -0.02), (0.27, 0.10, 0.10), (0.55, 0.08, 0.08), (0.9, 0, 0)],
        turns=0.42,
    ),
}


def curve(points):
    x, y = np.array(points, float).T
    f = PchipInterpolator(x, y)
    return lambda s: f(np.clip(s, x[0], x[-1]))


def main():
    os.chdir(LAB)
    sys.path.insert(0, str(LAB / "src"))
    import body as B

    f = B.f
    _, (A, a) = f.clip("Idle-loop")
    still, place = A[0] @ B.bind, np.einsum("nij,nj->ni", A[0], B.at) + a[0]
    out = {"columns": COLUMNS, "rate": RATE, "words": {}}
    for name, w in WORDS.items():
        d = np.load(f"work/body/{w['take']}.npz")
        G, P = B.world(d["R"], d["t"])

        def turn(b):
            i = f.at[b]
            return np.unwrap(Rotation.from_matrix(G[:, i] @ still[i].T).as_euler("YXZ", degrees=True), period=360, axis=0)

        def at(b):
            i = f.at[b]
            return P[:, i] - place[i]

        hips, chest = turn("Hips"), turn("UpperChest")
        first = w["winds"][0][1]
        rows = np.concatenate(
            [at("Hips"), hips, chest, chest * 0] + [c for s in ("Left", "Right") for c in (at(s + "Foot"), turn(s + "Foot")[:, :2])], 1
        )
        for c in (3, 6):
            rows[:, c] = np.where(rows[:, c] < 0, rows[:, c] * w["back"], rows[:, c] * w["fore"])
        rows[:, [4, 7]] *= w["lean"]
        rows[:, 0] -= (at("LeftFoot")[first, 0] + at("RightFoot")[first, 0]) / 2  # the middle of the feet is where one stands
        rows[:, 2] -= (at("LeftFoot")[first, 2] + at("RightFoot")[first, 2]) / 2
        mid = (at("LeftFoot")[first] + at("RightFoot")[first]) / 2
        for k in (12, 17):
            rows[:, [k, k + 2]] = (rows[:, [k, k + 2]] - mid[[0, 2]]) * w["wide"]
        rows = gaussian_filter1d(rows, 1.0, axis=0, mode="nearest")
        read = lambda k: np.stack([np.interp(k, np.arange(len(rows)), rows[:, c]) for c in range(rows.shape[1])], 1)
        for k in w["still"]:
            rows[:, k : k + 5] = rows[first, k : k + 5]
        s = np.arange(int(w["ends"] * RATE) + 1) / RATE
        winds, goes = read(curve(w["winds"])(np.linspace(0, 1, WINDS))), read(curve(w["goes"])(s))
        goes[:, 2] += curve(w["ahead"])(s)
        goes[:, 7] += curve(w["bends"])(s)
        u = np.clip((s - s[-1] + 0.6) / 0.6, 0, 1)
        u = (u * u * (3 - 2 * u))[:, None]
        hands = np.array(w["hands"], float)
        winds = np.concatenate([winds, winds[:, :2] * 0], 1)
        goes = np.concatenate([goes, np.stack([curve(hands[:, [0, k]])(s) for k in (1, 2)], 1)], 1)
        goes = goes * (1 - u) + winds[:1] * u  # and so one stands ready again
        for q in (winds, goes):
            q[:, 9:12] = q[:, 6:9] * w["turns"]
            q[:, 10] += w["nods"] * np.clip(-q[:, 7] / 10, 0, 1)
            for k in (12, 17):  # nothing sinks into the ground
                q[:, k + 1] = np.where(np.abs(q[:, k + 1]) < 0.012, 0, q[:, k + 1])
        out["words"][name] = {"winds": winds.round(4).tolist(), "goes": goes.round(4).tolist()}
        print(
            name,
            "hips",
            np.ptp(goes[:, :3], axis=0).round(2),
            "chest",
            goes[:, 6:9].min(0).round(),
            goes[:, 6:9].max(0).round(),
            "feet",
            winds[0, 12:22].round(2),
        )
    (ROOT / "game/figure/casts.json").write_text(json.dumps(out, separators=(",", ":")) + "\n")


main()
