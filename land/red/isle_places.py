"""The stones on the island: game/data/red/things.json. Its plants: flora.py."""

import json

import numpy as np
from scipy import ndimage, spatial

import inside as I
import village
from isle_ground import FINE, N, OUT, PATH
from stones import between, foot, one, sink

H = np.fromfile(OUT / "fine_height.f32", np.float32).reshape(N, N)
at = lambda x, z: between(H, FINE, x, z)  # noqa: E731
M = dict(np.load(OUT / "isle.npz"))
BARE = np.maximum(M["rocky"], M["roof"] > M["earth"] + 0.15)
BARE = np.maximum(BARE, village.trodden(*np.meshgrid(I.X0 + np.arange(I.NX), I.Z0 + np.arange(I.NZ))) > 0.35)
CLEAR = ndimage.distance_transform_edt((BARE < 0.5) & (M["rim"] > 7))  # metres to the nearest rock or to the edge
path = spatial.cKDTree(PATH)


def level(x, z):  # no step under it
    i, j = int(x - FINE["x"]), int(z - FINE["z"])
    return np.ptp(H[j : j + 2, i : i + 2]) < 1.6


def good(x, z, size):
    i, j = int(x - I.X0), int(z - I.Z0)
    return (
        0 <= i < I.NX - 1
        and 0 <= j < I.NZ - 1
        and z < -515
        and level(x, z)
        and np.hypot(x - I.MOUNT[0], z - I.MOUNT[1]) > 30  # the bowl is empty
        and path.query([x, z])[0] > 1.0 + 1.3 * size
    )


r = np.random.default_rng(9)
stones = []
for c in range(260):  # little groups on the plain
    x, z = r.uniform(I.X0, I.X0 + I.NX), r.uniform(I.Z0, -515)
    big = r.random() < 0.30
    for k in range(r.integers(1, 6)):
        q = np.array([x, z]) + r.normal(0, 2.6 if k else 0, 2)
        s = (r.uniform(1.1, 1.9) if big else r.uniform(0.6, 1.1)) if k == 0 else r.uniform(0.25, 0.7)
        kind = ("big" if big and r.random() < 0.5 else "05") if k == 0 else "03"
        turn = r.uniform(0, 6.28)
        if good(*q, s) and CLEAR[int(q[1] - I.Z0), int(q[0] - I.X0)] > 0.5:
            stones.append(one(kind, *q, at(*q), turn, s, 0.2 * s))
# what has crumbled from the mountain: small stones lie where the rock comes out of the earth, more of them the nearer to it
wall = ndimage.distance_transform_edt(BARE < 0.5)
calm = (M["rim"] > 9) & (wall > 0.6) & (wall < 9) & (M["way"] > -1.0) & (M["roof"] < M["earth"] + 0.1)
often = calm * (np.exp(-wall / 2.2) + 1.6 * np.exp(-wall / 0.9))
for k in r.choice(calm.size, 1500, replace=False, p=often.ravel() / often.sum()):
    j, i = divmod(int(k), I.NX)
    s = float(np.clip(r.lognormal(-0.95, 0.6), 0.2, 2.0))
    x, z = I.X0 + i + r.uniform(-0.5, 0.5), I.Z0 + j + r.uniform(-0.5, 0.5)
    kind, turn = r.choice(["05", "03", "03", "04", "big"] if s > 0.6 else ["03", "04"]), r.uniform(0, 6.28)
    if good(x, z, s):
        stones.append(one(kind, x, z, at(x, z), turn, s))
for p in stones:
    sink(p, at)
    foot(p, at)
json.dump(dict(stones=stones), open(OUT / "things.json", "w"))
print(len(stones), "stones on the island")
