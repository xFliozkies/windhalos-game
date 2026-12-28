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
    "both hands up, how far they are on the ground 2",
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
    "ren": dict(  # both palms strike the word into the ground, 0.22 s after it was let go (GASP in words/voice.gd)
        take="cast_slam",
        winds=[(0, 6), (1, 44)],
        goes=[
            (0, 44),
            (0.07, 47),
            (0.12, 60),
            (0.17, 72),
            (0.22, 82),
            (0.40, 85),
            (0.70, 84),
            (0.95, 74),
            (1.25, 62),
            (1.6, 50),
            (1.9, 44),
        ],
        ends=2.2,
        back=0.5,
        fore=0.5,
        lean=1.0,
        wide=1.0,
        ahead=[(0, 0), (0.22, 0.04), (0.66, 0.04), (1.2, 0.0)],
        sinks=[(0, 0), (0.08, 0.02), (0.22, -0.14), (0.68, -0.14), (1.2, 0.0)],  # metres the hips are higher besides
        steps=[
            (0, 0),
            (0.07, 0),
            (0.20, -0.03),
            (0.80, -0.03),
            (1.25, -0.02),
            (1.6, 0),
        ],  # and the right foot goes ahead: the knee comes to the ground
        leans=[
            (0, -12),
            (0.07, -16),
            (0.14, 14),
            (0.22, 68),
            (0.30, 63),
            (0.66, 61),
            (1.0, 40),
            (1.4, 14),
            (1.8, 2),
        ],  # the back, by itself: so far over its turns cannot be read from the take
        toes=[(0, 0), (0.12, 0), (0.21, -0.065), (0.85, -0.065), (1.1, 0)],  # metres it is higher: its toes are on the ground
        arches=[(0, 2), (1, -12)],  # with leans: degrees the chest leans back while it charges
        nods=0.0,
        still=[12],
        hands=[(0, 0, 0), (1, 0, 0)],
        lifts=[(0, 0.0), (1, 0.10)],  # metres both hands go up, by charge
        grounds=[(0, 0), (0.08, 0), (0.15, 0.55), (0.21, 1), (0.66, 1), (0.95, 0)],
        turns=0.30,
    ),
    "take": dict(  # drawn across to the left, then the arm sweeps out to the right: 0.36 s (_many() in figure/gestures.gd)
        take="cast_take",
        winds=[(0, 6), (0.5, 26), (1, 41)],
        goes=[(0, 41), (0.05, 48), (0.12, 60), (0.20, 71), (0.32, 80), (0.60, 83), (0.95, 89), (1.35, 95)],
        ends=1.6,
        back=0.62,
        fore=1.15,
        lean=1.0,
        wide=0.85,
        ahead=[(0, 0), (0.06, -0.02), (0.20, 0.08), (0.40, 0.08), (0.9, 0)],
        bends=[(0, 0), (0.12, 5), (0.30, 7), (0.9, 0)],
        sinks=[(0, 0), (0.14, -0.05), (0.40, -0.04), (1.0, 0)],
        nods=0.0,
        still=[12, 17],
        hands=[(0, 0, 0), (1, 0, 0)],
        turns=0.18,
    ),
    "taki": dict(  # the palm holds the land down, sinks with the whole body, and presses the word in at 0.16 s (_later())
        take="cast_taki",
        winds=[(0, 0), (0.4, 40), (1, 60)],
        goes=[(0, 60), (0.08, 64), (0.18, 80), (0.46, 82), (0.75, 66), (1.05, 48), (1.4, 24), (1.7, 4)],
        ends=1.9,
        back=0.4,
        fore=0.4,
        lean=0.8,
        wide=1.0,
        ahead=[(0, 0), (0.18, 0.03), (0.46, 0.03), (1.0, 0)],
        leans=[(0, 26), (0.08, 28), (0.18, 48), (0.46, 46), (0.8, 32), (1.2, 14), (1.7, 2)],
        arches=[(0, 2), (0.4, 14), (1, 26)],
        nods=0.0,
        still=[12, 17],
        hands=[(0, 0, 0), (1, 0, 0)],
        turns=0.35,
    ),
    "gar": dict(  # wound up to the right, then a step into the lash; there they stay while they lead the fire (GUIDES in figure/gestures.gd)
        take="cast_gar",
        winds=[(0, 8), (1, 24)],
        goes=[(0, 24), (0.06, 32), (0.13, 43), (0.22, 54), (0.34, 64), (0.42, 66), (0.60, 222), (0.80, 234), (1.05, 248), (1.4, 270)],
        ends=1.7,
        back=0.8,
        fore=0.8,
        lean=1.0,
        wide=0.8,
        ahead=[(0, 0), (0.05, -0.04), (0.22, 0.03), (0.42, 0.03), (0.8, 0)],
        bends=[(0, 0), (0.06, -3), (0.22, 6), (0.42, 5), (0.8, 0)],
        sinks=[(0, 0), (0.22, -0.05), (0.42, -0.05), (0.9, 0)],
        coils=[(0, 0), (1, -24)],  # degrees the chest is turned to the right besides, by charge: the take has no swing of its own
        uncoils=[(0, 1), (0.05, 1.1), (0.20, 0)],  # and how much of that is left after letting go
        nods=0.0,
        still=[12],
        hands=[(0, 0, 0), (1, 0, 0)],
        turns=0.18,
    ),
    "taku": dict(  # braced and low behind crossed forearms; let go, the chest opens with the arms, 0.09 to 0.40 s (_keeps())
        take="cast_taku",
        winds=[(0, 288), (1, 260)],
        goes=[(0, 260), (1.2, 288)],
        ends=1.4,
        back=0.6,
        fore=0.6,
        lean=1.0,
        wide=0.72,
        downs=[(0, 0.05), (0.4, 0.0), (1, -0.05)],  # metres the hips are higher, by charge
        ahead=[(0, 0), (0.07, -0.03), (0.17, 0.09), (0.40, 0.07), (1.0, 0)],
        bends=[(0, 0), (0.07, 7), (0.18, -27), (0.40, -23), (1.0, 0)],
        sinks=[(0, -0.05), (0.07, -0.08), (0.18, 0.02), (0.40, 0.02), (1.0, 0.04)],
        nods=0.0,
        still=[12, 17],
        hands=[(0, 0, 0), (1, 0, 0)],
        turns=0.18,
    ),
    "mul": dict(  # the ritual, by its own clock: the seconds are those of figure/gestures.gd (SERIES, PUSHES, STRIKES, LIGHT + SURGES, PRESSES, RESISTS, ONE)
        take="cast_mul",  # how one pulls something heavy: stance, and how far hips and back lean
        winds=[(0, 8), (1, 8)],
        goes=[(0, 8), (19, 8)],
        ends=19.0,
        back=0.6,
        fore=0.6,
        lean=1.0,
        wide=1.15,
        ahead=[(0, 0), (1, 0)],
        leans=[
            *[(0, 3), (0.45, 7), (0.8, 4), (1.1, 8), (1.45, 4), (1.7, 8), (2.0, 4), (2.25, 9), (2.5, 5), (2.75, 10)],  # five seals
            *[
                (3.05, 2),
                (3.3, 5),
                (3.6, 6),
                (4.2, 0),
                (4.6, -9),
                (4.78, -12),
                (5.0, 10),
                (5.17, 26),
                (5.45, 22),
                (5.7, 12),
            ],  # torn apart, held, thrown
            *[
                (5.95, 14),
                (6.6, 22),
                (7.1, 30),
                (7.25, 18),
                (8.2, -4),
                (9.4, -12),
                (10.03, -9),
                (10.2, 14),
            ],  # the light comes, they pull, it drags them back
            *[(10.9, -6), (11.5, -14), (11.83, -12), (12.0, 16), (12.6, -4), (13.1, -15), (13.33, -12), (13.5, 17)],
            *[
                (14.05, 12),
                (14.6, 24),
                (14.78, 14),
                (15.2, 25),
                (15.38, 27),
                (15.55, 15),
                (15.9, 28),
                (16.03, 30),
                (16.2, 17),
            ],  # pressed together, and pushed apart
            *[(16.58, 31), (17.0, 36), (17.47, 34), (17.62, -18), (18.1, -12), (18.6, 0), (19, 3)],  # it is one: a blow
        ],
        follows=0.5,  # so much of it is in the hips
        drags=0.0038,  # metres the weight goes ahead for each degree
        sinks=[
            (0, 0),
            (3.6, 0),
            (4.6, -0.05),
            (5.17, -0.07),
            (5.7, -0.02),
            (7.1, -0.05),
            (9.4, -0.10),
            (13.1, -0.11),
            (14.05, -0.09),
            (17.0, -0.17),
            (17.47, -0.17),
            (17.65, 0.0),
            (19, 0),
        ],
        nods=0.0,
        still=[12, 17],
        hands=[(0, 0, 0), (1, 0, 0)],
        turns=0.25,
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
        goes[:, 1] += curve(w.get("sinks", [(0, 0), (1, 0)]))(s)
        goes[:, 19] += curve(w.get("steps", [(0, 0), (1, 0)]))(s)
        goes[:, 18] += curve(w.get("toes", [(0, 0), (1, 0)]))(s)
        if "leans" in w:
            goes[:, [6, 8]] = goes[:, [3, 5]] * 0.5
            winds[:, [6, 8]] = winds[:, [3, 5]] * 0.5
            goes[:, 7], winds[:, 7] = curve(w["leans"])(s), 0
            goes[:, 4] += goes[:, 7] * w.get("follows", 0)
            goes[:, 2] += goes[:, 7] * w.get("drags", 0)
        else:
            goes[:, 7] += curve(w["bends"])(s)
        u = np.clip((s - s[-1] + 0.6) / 0.6, 0, 1)
        u = (u * u * (3 - 2 * u))[:, None]
        hands = np.array(w["hands"], float)
        charge = np.linspace(0, 1, WINDS)
        up = curve(w.get("lifts", [(0, 0), (1, 0)]))
        winds[:, 1] += curve(w.get("downs", [(0, 0), (1, 0)]))(charge)
        coil = curve(w.get("coils", [(0, 0), (1, 0)]))
        left = curve(w.get("uncoils", [(0, 1), (0.2, 0)]))(s)
        for c, part in ((3, 0.4), (6, 1.0)):
            winds[:, c] += coil(charge) * part
            goes[:, c] += coil(1.0) * left * part
        winds[:, 7] += curve(w.get("arches", [(0, 0), (1, 0)]))(charge)
        winds = np.concatenate([winds, winds[:, :2] * 0, up(charge)[:, None], winds[:, :1] * 0], 1)
        grounds = curve(w.get("grounds", [(0, 0), (1, 0)]))(s)
        lifted = up(1.0) * np.clip(1 - s / 0.15, 0, 1)
        goes = np.concatenate([goes, np.stack([curve(hands[:, [0, k]])(s) for k in (1, 2)] + [lifted, grounds], 1)], 1)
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
