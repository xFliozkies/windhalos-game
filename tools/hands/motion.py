"""The series of signs of each word as one movement: game/figure/seals.bin ("mul", the ritual), seals_tak.bin, seals_rin_rag.bin and so on. Every moment of it is asked: does any skin go through another? Where it would, the hands go round.
motion.py WORD     (one of WORDS) works it out, tests it and writes the file
motion.py check    only tests the files the game plays, stored moments and those halfway between
motion.py moves FILE   tests what the game itself did (game/figure/test/hands_moves.gd): springs, letting go, beginning again
motion.py figure FILE  tests the hands on the figure that friends see (game/figure/test/figure_hands.gd)"""

import json
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from collide import between, closed, crossings, inside, own, through
from model import GAME, unit
from scipy.spatial.transform import Rotation, Slerp
from signs import HERE, bodies, unpack

RATE = 120
# second at which a sign closes, second at which the hands leave it. While they are on the way they keep a distance; the last piece is straight toward each other
# Every word has at least one sign that no other word has: one must see in the hands what is coming
# The last second is SEALS in game/figure/gestures.gd (for "tak" the moment its sign closes; from there it runs back)
WORDS = {
    "mul": [
        ("away", 0.0, 0.0),
        ("palms", 0.45, 0.84),
        ("shard", 1.10, 1.44),
        ("blades", 1.70, 1.98),
        ("window", 2.25, 2.49),
        ("hook", 2.75, 3.06),
        ("grasp", 3.44, 3.6),
    ],
    "tak": [("away", 0.0, 0.0), ("chop", 0.45, 0.45)],
    "take": [("away", 0.0, 0.0), ("five", 0.45, 0.45)],
    "taki": [("away", 0.0, 0.0), ("cover", 0.45, 0.45)],
    "taku": [("away", 0.0, 0.0), ("cross", 0.45, 0.45)],
    "gar": [
        ("away", 0.0, 0.0),
        ("match", 0.36, 0.36),
        ("struck", 0.45, 0.46),
        ("grasp", 0.74, 0.76),
    ],  # it does not run back: one stroke, and through
    "ren": [("away", 0.0, 0.0), ("mouth", 0.45, 0.45)],
    "rin_rag": [
        ("away", 0.0, 0.0),
        ("sky", 0.50, 0.70),
        ("window", 1.05, 1.24),
        ("drum", 1.60, 1.78),
        ("shard", 2.15, 2.34),
        ("horns", 2.80, 3.14),
        ("grasp", 3.50, 3.6),
    ],
    "tak_mor": [
        ("away", 0.0, 0.0),
        ("chop", 0.50, 0.68),
        ("palms", 1.05, 1.24),
        ("shard", 1.60, 1.78),
        ("blades", 2.15, 2.34),
        ("land", 2.80, 3.14),
        ("grasp", 3.50, 3.6),
    ],
    "rag_mulu": [
        ("away", 0.0, 0.0),
        ("shard", 0.50, 0.68),
        ("sky", 1.05, 1.24),
        ("palms", 1.60, 1.78),
        ("hook", 2.15, 2.34),
        ("eye", 2.80, 3.14),
        ("grasp", 3.50, 3.6),
    ],
}


def path(word):
    return GAME / "figure" / ("seals.bin" if word == "mul" else f"seals_{word}.bin")


def ease(u):  # from rest to rest without a jolt
    u = np.clip(u, 0, 1)
    return u * u * u * (10 - 15 * u + 6 * u * u)


def as_row(q):  # place 3, turn 4, elbow 3, angles 20, cup
    return np.concatenate([q[0], Rotation.from_matrix(q[1]).as_quat(), q[2], np.ravel(q[3]), [q[4]]])


def as_pose(r):
    return r[:3], Rotation.from_quat(r[3:7]).as_matrix(), r[7:10], r[10:30].reshape(5, 4), r[30]


# Two hands meet and part like a key and a lock: only along one direction. Metres by which each hand [left, right] stands off on that line before it closes and after it leaves:
# to its own side, up, toward the eyes. Hooked fingers hold each other sideways, but come free in depth. Between the lines, where they are apart, the hands turn
DOCK = {
    "palms": [[0.060, 0, 0]] * 2,
    "shard": [[0.050, 0, 0.030], [0.050, 0, -0.030]],
    "blades": [[0.0, 0, 0.030], [0.0, 0, -0.030]],
    "window": [[0.050, 0, 0]] * 2,
    "hook": [[0.0, 0, 0.055], [0.0, 0, -0.055]],
    "chop": [[0, -0.012, -0.009], [0, 0.056, 0.042]],
    "five": [[0, -0.012, -0.009], [0, 0.066, 0.030]],
    "cover": [[0, -0.012, -0.009], [0, 0.056, 0.042]],
    "match": [[0, -0.010, 0], [0, 0.060, 0.030]],
    "struck": [[0, -0.010, 0], [0.030, 0.060, 0.020]],
    "match struck": [[0, 0, 0], [0, 0.0032, 0.0008]],  # the stroke itself: along the skin
    "cross": [[0.03, 0, 0.03], [0.03, 0, -0.03]],
    "drum": [[0, -0.012, -0.009], [0, 0.056, 0.042]],
    "sky": [[0.055, -0.025, 0], [0.055, 0.045, 0]],
    "horns": [[0.045, 0, 0]] * 2,
    "land": [[0.055, 0, 0]] * 2,
    "eye": [[0.050, 0, 0]] * 2,
    "mouth": [[0.050, 0, 0]] * 2,
}


# Fingers spread a little while they curl, as in life, or their roots rub: degrees to the side at the height of it, thumb to little finger
FAN = {
    "cover": [0, -4.0, -2.0, 3.0, 6.0],
    "cross": [0, -6.0, -1.5, 6.5, 14.0],
    "match": [0, -4.0, -1.0, 5.0, 10.0],
    "match struck": [0, 0, 0, 0, 0],
    "shard": [0, 0, 0, 4.0, 11.0],
    "horns": [0, -4.0, -3.0, 4.0, 4.0],
    "drum": [0, -4.0, 0, 4.0, 8.0],
    "drum shard": [0, 0, 0, 0, 0],
}


def wanted(poses, SERIES):
    n = int(round(SERIES[-1][2] * RATE)) + 1
    out = np.zeros((n, 2, 31))
    for k in range(n):
        x = k / RATE
        i = max(j for j in range(len(SERIES)) if j == 0 or x >= SERIES[j - 1][2])
        if i == 0:
            i = 1
        i = min(i, len(SERIES) - 1)
        (a, _, t0), (b, t1, _) = SERIES[i - 1], SERIES[i]
        for h in range(2):
            p, q = poses[a][h], poses[b][h]
            u = (x - t0) / (t1 - t0)
            e = ease((u - 0.06) / 0.80) if a in DOCK else ease(u / 0.86)
            f = ease((u - 0.10) / 0.68) if a in DOCK else ease(u / 0.80)
            r = np.zeros(31)
            r[:3] = p[:3] + (q[:3] - p[:3]) * e
            if a + " " + b in DOCK:
                r[:3] = p[:3] + (q[:3] - p[:3]) * ease(u) + np.array(DOCK[a + " " + b][h]) * 4 * u * (1 - u)
            elif a in DOCK:
                r[:3] += np.array(DOCK[a][h]) * ease(u / 0.34) * (1 - ease((u - 0.30) / 0.55))
            if b in DOCK and a + " " + b not in DOCK:
                r[:3] += np.array(DOCK[b][h]) * ease((u - 0.08) / 0.45) * (1 - ease((u - 0.58) / 0.42))
            r[3:7] = Slerp([0, 1], Rotation.from_quat([p[3:7], q[3:7]]))(f).as_quat()
            r[7:10] = p[7:10] + (q[7:10] - p[7:10]) * e
            for c in range(5):  # the little finger comes last
                g = ease((u - (0.10 if a in DOCK else 0.0) - 0.015 * c) / 0.62)
                r[10 + 4 * c : 14 + 4 * c] = p[10 + 4 * c : 14 + 4 * c] + (q[10 + 4 * c : 14 + 4 * c] - p[10 + 4 * c : 14 + 4 * c]) * g
                r[11 + 4 * c] += FAN.get(a + " " + b, FAN.get(b, [0] * 5))[c] * 4 * g * (1 - g)
            r[30] = p[30] + (q[30] - p[30]) * f
            out[k, h] = r
    return out


def test(rows):  # one moment -> millimetres (positive: inside each other), number of cuts
    h = [bodies()[i].pose(*as_pose(rows[i])) for i in (0, 1)]
    d = between(*h)
    return (
        max(d[0].max(), d[1].max()) * 1e3,
        d[2].max() * 1e3,
        max(own(a)[a.b.of == 0].max() for a in h) * 1e3,
        through(*h),
        max(own(a)[a.b.of != 0].max() for a in h) * 1e3,
    )


def middle(a, b, u):  # as the game reads between two stored moments
    r = a + (b - a) * u
    for h in range(2):
        q = b[h, 3:7] * np.sign(a[h, 3:7] @ b[h, 3:7])
        r[h, 3:7] = unit(a[h, 3:7] + (q - a[h, 3:7]) * u)
    return r


# The hand is bare: in the fold at the root of the thumb skin presses against skin, as on a real hand. The other fingers touch themselves only in the crease of a bent joint
FOLD, CREASE = 2.0, 0.25
SWING = 3.3  # the fold for a moment, when springs carry the thumb beyond its goal; looked at from all sides


def report(rows, pool, name, fold=FOLD):
    res = np.array(list(pool.map(test, rows, chunksize=6)))
    bad = (res[:, 0] > 0) | (res[:, 1] > 0) | (res[:, 2] > fold) | (res[:, 3] > 0) | (res[:, 4] > CREASE)
    print(
        f"{name}: {len(rows)} moments, hands {res[:, 0].max():.2f} mm, sleeves {res[:, 1].max():.2f}, fold of the thumb {res[:, 2].max():.2f}, fingers into their own hand {res[:, 4].max():.2f}, cuts {int(res[:, 3].max())}, bad {bad.sum()}",
        flush=True,
    )
    return res, bad


def figure(path):  # left and right hand, point by point as the game bent them
    d, o, nets = open(path, "rb").read(), 4, []
    for _ in range(2):
        v, i = np.frombuffer(d, np.int32, 2, o)
        nets.append((v, np.frombuffer(d, np.int32, i, o + 8).reshape(-1, 3)[:, ::-1]))  # the engine counts corners the other way round
        o += 8 + 4 * i
    first = nets[0][0]
    points = np.frombuffer(d, np.float32, -1, o).reshape(-1, first + nets[1][0], 3).astype(float)
    cuts, deep = 0, -1.0
    for p in points:
        a, b = p[:first], p[first:]
        cuts = max(cuts, crossings(a, nets[0][1], b, nets[1][1]) + crossings(b, nets[1][1], a, nets[0][1]))
        for x, y, t in ((a, b, nets[1][1]), (b, a, nets[0][1])):
            one, net, rim = closed(y, t)
            deep = max(deep, inside(x, np.concatenate([y[one], [y[one][rim].mean(0)]]), net).max())
    print(f"the figure: {len(points)} moments, hands {deep * 1e3:.2f} mm, cuts {cuts}")


if __name__ == "__main__":
    if sys.argv[1:2] == ["figure"]:
        sys.exit(figure(sys.argv[2]))
    with ProcessPoolExecutor(6) as pool:
        if sys.argv[1:] == ["check"]:
            for word in WORDS:
                rows = np.fromfile(path(word), np.float32).reshape(-1, 2, 31).astype(float)
                report(
                    [middle(rows[k], rows[k + 1], u) for k in range(len(rows) - 1) for u in (0.0, 0.5)],
                    pool,
                    f"the file of the game, {word}",
                )
        elif sys.argv[1:2] == ["moves"]:
            each = 2 * (31 + 35 * 12)
            data = np.fromfile(sys.argv[2], np.float32).reshape(-1, each).astype(float)
            rows = data[:, :62].reshape(-1, 2, 31)
            off = 0.0
            for r, b in zip(
                rows[::7], data[::7, 62:].reshape(-1, 2, 35, 4, 3), strict=True
            ):  # the game and these tools must bend the same hand
                for h in (0, 1):
                    a = bodies()[h].pose(*as_pose(r[h]))
                    off = max(
                        off,
                        np.abs(a.p * a.m - b[h, :, 3]).max(),
                        np.abs(a.m[:, None] * a.r * a.m - b[h, :, :3].transpose(0, 2, 1)).max() * 0.05,
                    )
            print(f"bones of the game against bones of the test: {off * 1e3:.4f} mm")
            res, bad = report(rows, pool, "what the game did", SWING)
            for k in np.nonzero(bad)[0][:30]:
                print(f"  picture {k}  hands {res[k, 0]:.1f}  sleeves {res[k, 1]:.1f}  own {res[k, 2]:.1f}  cuts {int(res[k, 3])}")
        else:
            poses = {k: [as_row(q) for q in unpack(v)] for k, v in json.loads((HERE / "solved.json").read_text()).items()}
            word = sys.argv[1]
            rows = wanted(poses, WORDS[word])
            res, bad = report(rows, pool, "first draft")
            for k in np.nonzero(bad)[0]:
                x = k / RATE
                print(f"  {x:.3f}  hands {res[k, 0]:.1f}  sleeves {res[k, 1]:.1f}  own {res[k, 2]:.1f}  cuts {int(res[k, 3])}")
            rows.astype(np.float32).tofile(path(word))
            print("fastest place %.1f m/s" % (np.linalg.norm(np.diff(rows[:, :, :3], axis=0), axis=2).max() * RATE))
