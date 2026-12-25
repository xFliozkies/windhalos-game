"""What places.py and red/isle_places.py both need to set stones: where the surface of a stone meets the land, and how deep it sinks on a slope."""

import json
import struct

import numpy as np

from where import GAME

WIDE = {"03": 0.6, "04": 0.8, "05": 0.95, "big": 0.85}


def between(a, g, x, z):  # a map between its points
    i = np.clip((np.asarray(x) - g["x"]) / g["s"], 0, a.shape[1] - 2)
    j = np.clip((np.asarray(z) - g["z"]) / g["s"], 0, a.shape[0] - 2)
    p = i.astype(int)
    q = j.astype(int)
    u = i - p
    v = j - q
    u, v = (u[..., None], v[..., None]) if a.ndim == 3 else (u, v)
    return (a[q, p] * (1 - u) + a[q, p + 1] * u) * (1 - v) + (a[q + 1, p] * (1 - u) + a[q + 1, p + 1] * u) * v


def shape(kind):  # points and edges of a stone
    b = (GAME / f"assets/rocks/{kind}/low.glb").read_bytes()
    n = struct.unpack("<I", b[12:16])[0]
    j = json.loads(b[20 : 20 + n])
    d = b[28 + n :]
    q = j["meshes"][0]["primitives"][0]

    def get(i, t, w):
        a = j["accessors"][i]
        v = j["bufferViews"][a["bufferView"]]
        return np.frombuffer(
            d, t, a["count"] * (1 if a["type"] == "SCALAR" else w), v.get("byteOffset", 0) + a.get("byteOffset", 0)
        ).reshape(-1, w)

    f = get(q["indices"], np.uint16, 3)
    return get(q["attributes"]["POSITION"], np.float32, 3).astype(float), np.unique(
        np.sort(np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]).astype(int), 1), axis=0
    )


SHAPES = {k: shape(k) for k in WIDE}


def sink(p, at):  # on a slope it goes in deeper, so that no side of it hangs in the air
    r = WIDE[p["kind"]] * p["size"]
    e = np.array([float(at(p["x"] + r * np.cos(k), p["z"] + r * np.sin(k))) for k in np.arange(8) * np.pi / 4])
    p["sink"] = round(float(p["sink"] + 0.75 * max(p["y"] - e.min(), 0)), 3)


def foot(p, at):  # where its surface meets the land: an ellipse, so that the grass grows right up to it
    v, e = SHAPES[p["kind"]]
    c, s = np.cos(p["turn"]), np.sin(p["turn"])
    q = np.stack([v[:, 0] * c + v[:, 2] * s, v[:, 1], -v[:, 0] * s + v[:, 2] * c], 1)
    a, b = p["lean"]
    q = np.stack([q[:, 0] * np.cos(b) - q[:, 1] * np.sin(b), q[:, 0] * np.sin(b) + q[:, 1] * np.cos(b), q[:, 2]], 1)
    q = np.stack([q[:, 0], q[:, 1] * np.cos(a) - q[:, 2] * np.sin(a), q[:, 1] * np.sin(a) + q[:, 2] * np.cos(a)], 1) * p["size"] + [
        p["x"],
        p["y"] - p["sink"],
        p["z"],
    ]
    f = q[:, 1] - at(q[:, 0], q[:, 2])
    cut = f[e[:, 0]] * f[e[:, 1]] < 0
    i, j = e[cut].T
    if len(i) < 6:
        p["foot"] = [0, 0, 0, 0, 0]
        return
    t = (f[i] / (f[i] - f[j]))[:, None]
    o = (q[i] + (q[j] - q[i]) * t)[:, [0, 2]]
    best = None
    for k in np.linspace(0, np.pi / 2, 19)[:-1]:  # the tightest box
        u = o @ np.array([[np.cos(k), -np.sin(k)], [np.sin(k), np.cos(k)]])
        lo, hi = u.min(0), u.max(0)
        size = np.prod(hi - lo)
        if best is None or size < best[0]:
            m = (lo + hi) / 2
            best = (size, m[0] * np.cos(k) - m[1] * np.sin(k), m[0] * np.sin(k) + m[1] * np.cos(k), *(hi - lo) / 2, k)
    p["foot"] = [round(float(k), 3) for k in best[1:]]


def one(kind, x, z, y, turn, size, deep=None):
    size = round(float(size), 2)
    return dict(
        kind=str(kind),
        x=round(float(x), 2),
        z=round(float(z), 2),
        y=float(y),
        turn=round(float(turn), 2),
        size=size,
        sink=round(0.22 * size if deep is None else deep, 2),
        lean=[0, 0],
    )
