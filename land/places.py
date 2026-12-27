"""Where things stand: game/data/things.json (stones, tree, by hand and scattered) and heather_places.bin (all heather bushes, sorted into squares of 32 m)."""

import numpy as np, json, sys
from pathlib import Path
from PIL import Image

sys.path.insert(0, str(Path(__file__).parent))
from noise import *
from scipy import ndimage, spatial
import plain
from ground import ARCHWAY, ASIDE, FINE, FAR, OUT, START, POND, TABLES, rim_dist
from stones import between, foot, one, sink

# First everything is strewn as if there were only the highland: the maps from before the red land and the way to it. So the place where one begins stays what it was, whatever is built elsewhere.
# At the end of this file (settle) whatever stands on the way or in the red land is taken out, the rest gets its real height, and the red land gets its own stones and bushes
N = START
BEFORE = np.load(OUT / "before.npz")
H = BEFORE["height"]
G = np.clip(BEFORE["grows"] * 255 + 0.5, 0, 255).astype(np.uint8).astype(np.float32) / 255
M = np.clip(BEFORE["more"] * 255 + 0.5, 0, 255).astype(np.uint8).astype(np.float32) / 255
REAL = np.fromfile(OUT / "fine_height.f32", np.float32).reshape(FINE["nz"], FINE["nx"])
REALFAR = np.fromfile(OUT / "far_height.f32", np.float32).reshape(FAR["nz"], FAR["nx"])
GROWS = np.asarray(Image.open(OUT / "fine_grows.png")).astype(np.float32) / 255
way = spatial.cKDTree(np.concatenate([plain.WAY, ASIDE]))


def at(a, x, z):
    return between(a, FINE, x, z)


def stays(x, z, wide):  # of the highland: neither on the new way nor in the red land
    arch = np.hypot(np.asarray(x) - ARCHWAY["x"], np.asarray(z) - ARCHWAY["z"]) < 12.0 + wide  # there stands the way into the desert
    return (plain.weight(x, z)[0] < 0.35) & (way.query(np.stack([x, z], -1))[0] > 1.0 + 1.2 * wide) & ~arch


def real(x, z):  # height of the land as it is now, near and far
    near = (x > FINE["x"] + 4) & (x < FINE["x"] + FINE["nx"] - 6) & (z > FINE["z"] + 4) & (z < FINE["z"] + FINE["nz"] - 6)
    return np.where(near, at(REAL, x, z), between(REALFAR, FAR, x, z))


def even(x, z):
    i = np.clip((np.asarray(x) - FINE["x"]).astype(int), 0, N - 2)
    j = np.clip((np.asarray(z) - FINE["z"]).astype(int), 0, N - 2)
    c = np.stack([H[j, i], H[j, i + 1], H[j + 1, i], H[j + 1, i + 1]])
    return np.ptp(c, axis=0) < 1.6  # no step under it


def walls(h, s, most):
    step = (
        np.maximum.reduce([h[:-1, :-1], h[1:, :-1], h[:-1, 1:], h[1:, 1:]])
        - np.minimum.reduce([h[:-1, :-1], h[1:, :-1], h[:-1, 1:], h[1:, 1:]])
        > most
    )
    return ndimage.distance_transform_edt(~step).astype(np.float32) * s


CLIFF = walls(H, 1.0, 1.6)  # metres to the nearest step of a rock wall


def free(x, z, wide, room=1.9):
    i = np.clip((np.asarray(x) - FINE["x"]).astype(int), 0, N - 2)
    j = np.clip((np.asarray(z) - FINE["z"]).astype(int), 0, N - 2)
    return CLIFF[j, i] > wide + room  # the rock stands up to 1.4 m in front of that step: whatever is "wide" has room before it


r = np.random.default_rng(9)
#         kind  x      z     turn  size  sink  lean x, z
STONES = [
    ("05", 2.5, -4.9, 0.35, 1.32, 0.26, 0.03, 0.02),
    ("03", 1.05, -5.35, 2.5, 1.05, 0.20, 0, 0),
    ("03", 4.15, -4.75, 0.5, 1.25, 0.36, 0, 0.05),
    ("04", 1.45, -3.55, 1.1, 0.20, 0.05, 0, 0),
    ("03", 1.95, -3.05, 4.0, 0.24, 0.04, 0, 0),
    ("03", 3.25, -2.75, 0.7, 0.34, 0.05, 0, 0),
    ("03", -0.2, -6.0, 1.2, 0.36, 0.05, 0, 0),
    ("03", -0.75, -6.6, 0.2, 0.20, 0.03, 0, 0),
    ("03", 3.7, -11.2, 0.25, 1.05, 0.24, 0, 0.04),
    ("05", 5.6, -11.5, 0.1, 0.82, 0.24, 0, 0.02),
    ("03", 7.4, -11.0, 2.2, 0.42, 0.08, 0, 0),
    ("05", -8.6, -8.4, 0.45, 1.15, 0.22, 0.06, 0.02),
    ("03", -7.35, -7.7, 0.4, 0.62, 0.10, 0, 0),
    ("03", -9.9, -9.0, 1.4, 0.5, 0.08, 0, 0),
    ("big", -17.5, -21.5, 1.9, 1.25, 0.30, 0, 0.05),
    ("05", -14.9, -20.6, 0.5, 0.95, 0.20, 0, 0.10),
    ("03", -13.2, -19.2, 2.4, 0.55, 0.1, 0, 0),
    ("03", -20.6, -20.4, 0.9, 0.7, 0.12, 0, 0),
    ("03", -23.2, -23.4, 3.9, 0.8, 0.14, 0, 0),
    ("05", -21.5, -27.5, 2.1, 0.8, 0.2, 0, 0),
    ("03", 14.6, -22.5, 2.0, 0.5, 0.1, 0, 0),
    ("03", 22.4, -21.4, 0.3, 0.4, 0.08, 0, 0),
    ("05", -10.5, -33.0, 0.7, 0.9, 0.22, 0, 0),
    ("03", -8.7, -31.6, 2.9, 0.5, 0.1, 0, 0),
    ("05", 9.6, -39.0, 1.0, 0.9, 0.25, 0, 0),
    ("03", 7.9, -38.0, 0.3, 0.5, 0.1, 0, 0),
    ("big", 88, -118, 0.6, 1.5, 0.4, 0, 0),
    ("05", 81, -116.5, 2.0, 1.5, 0.4, 0, 0),
    ("05", 93.5, -119.5, 0.2, 1.7, 0.4, 0, 0),
    ("03", 77.5, -117.8, 0.9, 1.2, 0.2, 0, 0),
    ("04", 99, -122, 0.4, 1.1, 0.2, 0, 0),
    ("05", 11, -122, 1.1, 1.2, 0.3, 0, 0),
    ("03", 8.6, -123.4, 2.4, 0.9, 0.2, 0, 0),
]
TREE = dict(x=20.2, z=-24.0, turn=1.0, size=0.53, tall=1.5)
stones = [dict(kind=k, x=x, z=z, y=float(at(H, x, z)), turn=t, size=s, sink=d, lean=[a, b]) for k, x, z, t, s, d, a, b in STONES]
pd = np.array([[p["x"], p["z"]] for p in stones])
for c in range(420):  # little groups of stones all over the land, more on bare and steep ground
    x, z = r.uniform(-700, 1200), r.uniform(-1500, 240)
    g = at(G, x, z)
    y = at(H, x, z)
    if np.hypot(x, z) < 45 or y < 0.6 or r.random() > 0.30 + 0.7 * g[3] or (abs(x - POND["x"]) < 68 and abs(z - POND["z"]) < 40):
        continue
    big = r.random() < 0.30
    for k in range(r.integers(1, 6)):
        q = np.array([x, z]) + r.normal(0, 2.6 if k else 0, 2)
        s = (r.uniform(1.1, 1.9) if big else r.uniform(0.6, 1.1)) if k == 0 else r.uniform(0.25, 0.7)
        if at(M, *q)[0] > 0.55 or not even(*q):
            continue
        stones.append(
            dict(
                kind=("big" if big and r.random() < 0.5 else "05") if k == 0 else "03",
                x=round(float(q[0]), 2),
                z=round(float(q[1]), 2),
                y=float(at(H, *q)),
                turn=round(r.uniform(0, 6.28), 2),
                size=round(float(s), 2),
                sink=round(0.2 * s, 2),
                lean=[0, 0],
            )
        )
rx, rz = TABLES["mesa"], TABLES["band"]
for t, n, s0, s1 in (
    (TABLES["mesa"], 90, 1.6, 4.2),
    (TABLES["band"], 60, 1.2, 3.0),
    (TABLES["knob"], 26, 0.7, 1.9),
):  # blocks that fell from the cliffs
    rim = spline(t["rim"], 1.0, True)
    for k in range(n):
        i = r.integers(len(rim))
        a = rim[i]
        b = rim[(i + 3) % len(rim)] - rim[i - 3]
        o = np.array([b[1], -b[0]]) / np.hypot(*b)
        o = o if rim_dist(t, np.array([[a[0] + o[0] * 4]], np.float32), np.array([[a[1] + o[1] * 4]], np.float32))[0][0, 0] < 0 else -o
        big = t["reach"] > 100
        q = a + o * r.exponential(22 if big else 4) + o * (16 if big else 2.5)
        if at(H, *q) > 0.6 and even(*q):
            stones.append(
                dict(
                    kind=r.choice(["05", "big", "03", "04"]),
                    x=round(float(q[0]), 2),
                    z=round(float(q[1]), 2),
                    y=float(at(H, *q)),
                    turn=round(r.uniform(0, 6.28), 2),
                    size=round(float(r.uniform(s0, s1)), 2),
                    sink=0.5,
                    lean=[0, 0],
                )
            )
# heather: by hand near the start, then wherever the plant map has it
near = [
    (3.35, -3.45, 0.62, 0.60),
    (4.75, -5.0, 0.70, 0.62),
    (5.5, -5.9, 0.78, 0.66),
    (6.4, -5.2, 0.72, 0.60),
    (6.0, -7.1, 0.80, 0.68),
    (7.2, -6.5, 0.78, 0.64),
    (5.1, -7.0, 0.66, 0.55),
    (8.2, -5.7, 0.75, 0.60),
    (8.4, -7.4, 0.82, 0.68),
    (7.3, -8.3, 0.74, 0.60),
    (9.6, -6.6, 0.80, 0.62),
    (9.4, -8.4, 0.72, 0.56),
    (10.9, -7.6, 0.84, 0.64),
    (6.6, -4.1, 0.6, 0.5),
    (8.0, -4.4, 0.66, 0.52),
    (-7.0, -6.6, 0.66, 0.56),
    (-6.1, -7.4, 0.70, 0.60),
    (-8.1, -6.7, 0.72, 0.58),
    (-9.4, -7.0, 0.70, 0.54),
    (-5.6, -8.5, 0.60, 0.50),
    (-10.4, -7.9, 0.74, 0.56),
    (-6.9, -9.2, 0.62, 0.5),
    (-11.8, -8.6, 0.7, 0.54),
    (-12.0, -14.6, 0.7, 0.5),
    (-13.1, -15.4, 0.76, 0.55),
    (-11.1, -15.6, 0.66, 0.5),
    (-14.3, -14.6, 0.7, 0.5),
    (-12.6, -16.6, 0.7, 0.5),
    (4.7, -13.6, 0.6, 0.46),
    (5.7, -14.3, 0.7, 0.5),
    (6.9, -13.9, 0.64, 0.46),
]
h = [np.array(near)]
c = 1.12
nx = int(2040 / c)
jx, jz = np.meshgrid(np.arange(nx), np.arange(nx))
x = (FINE["x"] + 4 + (jx + r.uniform(0.12, 0.88, jx.shape)) * c).ravel()
z = (FINE["z"] + 4 + (jz + r.uniform(0.12, 0.88, jz.shape)) * c).ravel()
g = at(G, x, z)
m = at(M, x, z)
keep = (
    (g[:, 2] * (1 + 0.9 * grad(x / 3.4, z / 3.4, 55)) > 0.40)
    & (g[:, 1] < 0.1)
    & (m[:, 0] < 0.35)
    & (g[:, 3] < 0.3)
    & (at(H, x, z) > 0.7)
    & even(x, z)
    & (np.hypot(x, z) > 13)
)
x, z = x[keep], z[keep]
s = r.uniform(0.56, 0.86, len(x)) * (0.72 + 0.4 * g[keep, 2])
h.append(np.stack([x, z, s, s * r.uniform(0.66, 0.84, len(x))], 1))
h = np.concatenate(h)
f = (
    np.min(
        np.hypot(h[:, None, 0] - np.array([p["x"] for p in stones[:33]]), h[:, None, 1] - np.array([p["z"] for p in stones[:33]]))
        / np.array([p["size"] for p in stones[:33]]),
        1,
    )
    if len(h) < 4e5
    else 9
)
h = h[(f > 0.55) & (np.hypot(h[:, 0] - TREE["x"], h[:, 1] - TREE["z"]) > 3.2)]
# juniper: groups on the slopes and in the hollows, single ones between them
FH = np.fromfile(OUT / "far_before.f32", np.float32).reshape(FAR["nz"], FAR["nx"])


def high(x, z):
    i = np.clip((np.asarray(x) - FAR["x"]) / 8, 0, N - 2)
    j = np.clip((np.asarray(z) - FAR["z"]) / 8, 0, N - 2)
    p = i.astype(int)
    q = j.astype(int)
    u = i - p
    v = j - q
    f = (FH[q, p] * (1 - u) + FH[q, p + 1] * u) * (1 - v) + (FH[q + 1, p] * (1 - u) + FH[q + 1, p + 1] * u) * v
    inside = (
        (np.asarray(x) > FINE["x"] + 4)
        & (np.asarray(x) < FINE["x"] + N - 6)
        & (np.asarray(z) > FINE["z"] + 4)
        & (np.asarray(z) < FINE["z"] + N - 6)
    )
    return np.where(inside, at(H, x, z), f)


FARCLIFF = walls(FH, 8.0, 7.0)
path = spatial.cKDTree(np.array(json.load(open(OUT / "place.json"))["path"]))
#          x     z   count along across turn  size      groups that belong to the picture from the start, then the endless rest
GROUPS = [
    (-18, -500, 16, 34, 7, 0.05, 1.9),
    (62, -452, 20, 30, 8, 0.1, 2.3),
    (120, -505, 12, 24, 8, 0.3, 1.9),
    (128, -792, 16, 30, 12, -0.5, 2.6),
    (176, -842, 12, 26, 10, -0.4, 2.4),
    (206, -770, 14, 26, 9, -0.3, 2.3),
    (252, -700, 18, 30, 12, -0.1, 2.3),
    (330, -660, 14, 34, 9, 0.1, 2.2),
    (415, -620, 18, 40, 10, 0.1, 2.2),
    (-560, -640, 34, 80, 14, 0.1, 2.8),
    (-420, -540, 22, 50, 12, 0.3, 2.3),
    (-240, -355, 14, 26, 9, 0.2, 1.9),
    (-150, -300, 9, 18, 7, -0.2, 1.7),
    (95, -222, 8, 14, 5, 0.2, 1.6),
    (112, -196, 5, 8, 4, 0.5, 1.4),
    (-58, -214, 7, 12, 5, -0.3, 1.6),
    (540, -480, 26, 60, 12, 0.3, 2.5),
    (-70, -118, 5, 9, 5, 0.2, 1.4),
]
for c in range(300):
    GROUPS.append(
        (
            r.uniform(-1700, 2100),
            r.uniform(-2300, 900),
            int(r.integers(3, 22)),
            r.uniform(8, 42),
            r.uniform(5, 13),
            r.uniform(-0.6, 0.6),
            r.uniform(1.4, 2.6),
        )
    )
J = []
for i, (cx, cz, n, a, b, t, s0) in enumerate(GROUPS):
    u = r.normal(0, a * 0.55, n)
    v = r.normal(0, b * 0.55, n)
    x = cx + u * np.cos(t) - v * np.sin(t)
    z = cz + u * np.sin(t) + v * np.cos(t)
    s = s0 * r.lognormal(0, 0.30, n).clip(0.45, 1.7)
    J.append(np.stack([x, z, s, s * r.uniform(0.85, 1.35, n)], 1))
x = r.uniform(-1700, 2100, 700)
z = r.uniform(-2300, 900, 700)
s = r.uniform(0.7, 2.0, 700)
J.append(np.stack([x, z, s, s * r.uniform(0.8, 1.2, 700)], 1))
J = np.concatenate(J)
e = 3.0
slope = np.hypot(high(J[:, 0] + e, J[:, 1]) - high(J[:, 0] - e, J[:, 1]), high(J[:, 0], J[:, 1] + e) - high(J[:, 0], J[:, 1] - e)) / (2 * e)
J = J[(high(J[:, 0], J[:, 1]) > 1.2) & (slope < 0.75) & (path.query(J[:, :2])[0] > J[:, 2] * 1.1 + 2.0) & (np.hypot(J[:, 0], J[:, 1]) > 95)]
d = np.array([[p["x"], p["z"]] for p in stones])
J = J[spatial.cKDTree(d).query(J[:, :2])[0] > 1.5]


def far_free(x, z, wide):
    i = np.clip(((x - FAR["x"]) / 8).astype(int), 0, N - 2)
    j = np.clip(((z - FAR["z"]) / 8).astype(int), 0, N - 2)
    inside = (x > FINE["x"] + 4) & (x < FINE["x"] + N - 6) & (z > FINE["z"] + 4) & (z < FINE["z"] + N - 6)
    return np.where(inside, free(x, z, wide), FARCLIFF[j, i] > wide + 12)


def squares(h, sq, file):
    turn, luck = r.uniform(0, 6.283, len(h)), r.random(len(h))
    stay = stays(h[:, 0], h[:, 1], 0.0)
    k = (np.floor(h[:, 1] / sq) * 10000 + np.floor(h[:, 0] / sq)).astype(int)
    o = np.argsort(k, kind="stable")
    turn[o], luck[o] = turn.copy(), luck.copy()
    o = o[stay[o]]
    h, y, k = h[o], real(h[o, 0], h[o, 1]), k[o]
    _, first, n = np.unique(k, return_index=True, return_counts=True)
    np.stack([h[:, 0], y, h[:, 1], turn[o], h[:, 2], h[:, 3], luck[o]], 1).astype(np.float32).tofile(OUT / file)
    return [[int(np.floor(h[a, 0] / sq)), int(np.floor(h[a, 1] / sq)), int(a), int(b)] for a, b in zip(first, n)]


def pack(
    name, h, sizes, kinds, keep, others, deep=0.0
):  # h: x z width height, others: the same for the rest of the world. Ready matrices, twice: sorted into large squares (for the distance) and into small ones (what stands beside the player); in each square one kind after the other
    a = r.uniform(0, 6.283, len(h))
    kind = r.integers(0, kinds, len(h))
    print(int((~keep).sum()), name, "taken away from rock walls")
    keep &= stays(h[:, 0], h[:, 1], h[:, 2])
    h = np.concatenate([h[keep], others])
    a = np.r_[a[keep], new.uniform(0, 6.283, len(others))]
    kind = np.r_[kind[keep], new.integers(0, kinds, len(others))]
    y = real(h[:, 0], h[:, 1]) - deep * h[:, 3]
    c, s = np.cos(a) * h[:, 2], np.sin(a) * h[:, 2]
    o = 0 * c
    m = np.stack([c, o, s, h[:, 0], o, h[:, 3], o, y, -s, o, c, h[:, 1]], 1).astype(np.float32)
    out = []
    lists = []
    for size in sizes:
        k = np.floor(h[:, :2] / size).astype(int)
        order = np.lexsort((kind, k[:, 0], k[:, 1]))
        k = k[order]
        first = np.r_[0, np.flatnonzero(np.any(np.diff(k, axis=0) != 0, 1)) + 1, len(h)]
        rows = []
        for i, j in zip(first, first[1:]):
            e = order[i:j]
            rows.append(
                [
                    *k[i].tolist(),
                    int(i + len(out) * len(h)),
                    round(float(y[e].min()), 2),
                    round(float((y[e] + h[e, 3] * 1.3).max()), 2),
                    round(float(h[e, 2].max() * 1.2), 2),
                    *np.bincount(kind[e], minlength=kinds).tolist(),
                ]
            )
        out.append(m[order])
        lists.append(rows)
    np.concatenate(out).tofile(OUT / f"{name}_places.bin")
    print(len(h), name, "in", len(lists[0]), "large and", len(lists[1]), "small squares")
    return dict(sizes=sizes, kinds=kinds, large=lists[0], small=lists[1])


# ---- the rest of the world, with luck of its own
new = np.random.default_rng(91)
ROCK = np.zeros(REAL.shape, bool)  # the range of the red land
q = np.load(OUT / "range.npz")
j, i = int(q["z"] - FINE["z"]), int(q["x"] + plain.AT[0] - FINE["x"])
q = q["top"][:, : FINE["nx"] - i]
ROCK[j : j + q.shape[0], i : i + q.shape[1]] = q > REAL[j : j + q.shape[0], i : i + q.shape[1]] + 1.0
ROCK = ndimage.distance_transform_edt(~ROCK).astype(np.float32)  # metres to it
STEEP = np.hypot(*np.gradient(ndimage.gaussian_filter(REAL, 1.5)))


def look(a, x, z):
    i = np.clip((x - FINE["x"]).astype(int), 0, FINE["nx"] - 1)
    j = np.clip((z - FINE["z"]).astype(int), 0, FINE["nz"] - 1)
    return a[j, i]


east = FINE["x"] + START  # up to here goes the highland round the start
c = 1.12  # heather
jx, jz = np.meshgrid(np.arange(int(2040 / c)), np.arange(int(2040 / c)))
x = (east + 1 + (jx + new.uniform(0.12, 0.88, jx.shape)) * c).ravel()
z = (FINE["z"] + 4 + (jz + new.uniform(0.12, 0.88, jz.shape)) * c).ravel()
g = look(GROWS, x, z)
keep = (g[:, 2] * (1 + 0.9 * grad(x / 3.4, z / 3.4, 55)) > 0.40) & (g[:, 1] < 0.1) & (g[:, 3] < 0.3) & (look(ROCK, x, z) > 3)
keep[keep] = stays(x[keep], z[keep], 1.0)
s = new.uniform(0.56, 0.86, len(x)) * (0.72 + 0.4 * g[:, 2])
heather_ = np.stack([x, z, s, s * new.uniform(0.66, 0.84, len(x))], 1)[keep]
B = []  # juniper in the red land: few bushes, far apart
for c in range(70):
    n = new.integers(1, 6)
    x, z = new.uniform(850, 3300), new.uniform(-1100, 230)
    s = new.uniform(1.2, 2.2) * new.lognormal(0, 0.3, n).clip(0.45, 1.7)
    B.append(np.stack([x + new.normal(0, 9, n), z + new.normal(0, 6, n), s, s * new.uniform(0.85, 1.3, n)], 1))
B = np.concatenate(B)
B = B[(plain.weight(B[:, 0], B[:, 1])[0] > 0.35) & (B[:, 0] < 3320) & (B[:, 1] < 245)]
near_slab = np.min([np.hypot(B[:, 0] - q[0] - plain.AT[0], B[:, 1] - q[1] - plain.AT[1]) - q[2] for q in plain.SLABS], 0)
B = B[(look(ROCK, B[:, 0], B[:, 1]) > B[:, 2] * 1.2 + 2) & (look(STEEP, B[:, 0], B[:, 1]) < 0.7) & (near_slab > 1)]
B = B[way.query(B[:, :2])[0] > B[:, 2] * 1.1 + 2.0]
juniper = pack("juniper", J, (256, 16), 2, far_free(J[:, 0], J[:, 1], J[:, 2] * 1.2), B, 0.12)
# small white flowers in groups, where the grass is short: beside the path and in low places
c = 0.34
nx = int(520 / c)
jx, jz = np.meshgrid(np.arange(nx), np.arange(int(620 / c)))
x = (-260 + (jx + r.random(jx.shape)) * c).ravel()
z = (-520 + (jz + r.random(jz.shape)) * c).ravel()
g = at(G, x, z)
m = at(M, x, z)
keep = (
    (r.random(len(x)) < m[:, 2] ** 1.5 * (0.012 + 0.62 * np.clip(m[:, 0] * 1.6, 0, 1) * (1 - g[:, 1])) * (1 - g[:, 2]))
    & (g[:, 1] < 0.28)
    & (at(H, x, z) > 0.3)
    & even(x, z)
    & (g[:, 3] < 0.2)
)
x, z, m = x[keep], z[keep], m[keep]
F = np.stack([x, z, r.uniform(0.8, 1.25, len(x)), (0.15 + 0.20 * (1 - m[:, 0]) * (0.5 + m[:, 1])) * r.uniform(0.8, 1.3, len(x))], 1)
F = F[free(F[:, 0], F[:, 1], 0.1)]
flowers = squares(F, 32, "flower_places.bin")
print(len(F), "flowers in", len(flowers), "squares")
heather = pack("heather", h, (64, 8), 3, free(h[:, 0], h[:, 1], h[:, 2] * 0.6), heather_)
stones = [p for p in stones if stays(np.array(p["x"]), np.array(p["z"]), p["size"])]
for c in range(330):  # little groups of stones in the rest of the world
    x, z = new.uniform(east, 3300), new.uniform(-1720, 230)
    big = new.random() < 0.30
    for k in range(new.integers(1, 6)):
        q = np.array([x, z]) + new.normal(0, 2.6 if k else 0, 2)
        s = (new.uniform(1.1, 1.9) if big else new.uniform(0.6, 1.1)) if k == 0 else new.uniform(0.25, 0.7)
        stones.append(one(("big" if big and new.random() < 0.5 else "05") if k == 0 else "03", *q, 0, new.uniform(0, 6.28), s, 0.2 * s))
for t in plain.RANGE.values():  # blocks that fell from the range, on both sides
    rim = spline(t["rim"], 1.0, True)
    for k in new.integers(0, len(rim), 200):
        b = rim[(k + 3) % len(rim)] - rim[k - 3]
        o = np.array([b[1], -b[0]]) / np.hypot(*b) * new.choice([-1, 1])
        q = rim[k] + plain.AT + o * (16 + new.exponential(22))
        stones.append(one(new.choice(["05", "big", "03", "04"]), *q, 0, new.uniform(0, 6.28), new.uniform(1.4, 4.2), 0.5))


def stands(p):
    x, z = np.array(p["x"]), np.array(p["z"])
    return (
        x < 3320
        and look(ROCK, x, z) > 0.9 * p["size"] + 1.5
        and look(STEEP, x, z) < 0.8
        and way.query([p["x"], p["z"]])[0] > 1.5 + 1.3 * p["size"]
        and (p["z"] < -560 or p["z"] > -400 or abs(p["x"] - 2056) > 40)  # the crack stays free
        and all(np.hypot(p["x"] - q[0] - plain.AT[0], p["z"] - q[1] - plain.AT[1]) > q[2] * 0.7 for q in plain.SLABS)
    )


stones = [p for p in stones if p["x"] < east and plain.weight(np.array(p["x"]), np.array(p["z"]))[0] == 0 or stands(p)]
for p in stones:
    p["y"] = float(at(REAL, p["x"], p["z"]))
    sink(p, lambda x, z: at(REAL, x, z))
    foot(p, lambda x, z: at(REAL, x, z))
TREE["y"] = float(at(H, TREE["x"], TREE["z"]))
json.dump(dict(stones=stones, tree=TREE, juniper=juniper, flower=flowers, heather=heather), open(OUT / "things.json", "w"))
print(len(stones), "stones")
