"""The great slabs of red stone: they lean away from the shard, as if a shout had pushed them over. Where they stand is written in ground.py, SLABS."""

import numpy as np
from noise import grad
from cliffs import skin, pick


def slab(k, s, a):
    """s: x, z, width, thickness, height, turn, lean. Layers of stone, each a little farther out or in than the one below"""
    x, z, wide, thick, high, turn, lean = s
    r = np.random.default_rng(900 + k)
    n = 44
    t = np.arange(n) / n * 2 * np.pi
    p = 0.34  # a box with broken corners
    c = np.stack([np.sign(np.cos(t)) * np.abs(np.cos(t)) ** p * wide / 2, np.sign(np.sin(t)) * np.abs(np.sin(t)) ** p * thick / 2], 1)
    chip = 0.10 * wide * grad(np.cos(t) * 1.7 + k * 3.1, np.sin(t) * 1.7, 201 + k)
    out = c / np.linalg.norm(c, axis=1)[:, None]
    rows, y = [], -3.0
    slope = r.uniform(-0.10, 0.10, 2)  # the top is broken off slantwise
    while y < high:
        d = min(r.uniform(0.7, 2.6), high - y)
        off = r.uniform(-0.28, 0.22) * min(thick / 4, 1.2)
        for h in (0.04, 0.5, 0.96):
            v = y + d * h
            f = max(v, 0) / high
            wear = 0.35 * grad(t * 2.2 + v, t * 0 + k + v * 0.7, 230) + chip * (0.5 + f)
            taper = 1 - 0.16 * f**2 + 0.10 * (1 - f) ** 4
            q = c * taper + out * (off + wear)[:, None]
            rows.append(np.stack([q[:, 0], v + f * (q @ slope), q[:, 1]], 1))
        y += d
    top = rows[-1]
    m = top.mean(0)
    for f, up in ((0.90, 0.10), (0.55, 0.22), (0.2, 0.28), (0.01, 0.28)):
        rows.append(m + (top - m) * [f, 1, f] + [0, up, 0])
    P = np.stack(rows)
    along = np.r_[0, np.cumsum(np.linalg.norm(np.diff(c, axis=0), axis=1))]
    L = along[-1] + np.linalg.norm(c[0] - c[-1])
    U = np.stack([np.broadcast_to(along + 37.0 * k, P.shape[:2]), P[..., 1] + 11.0 * k], -1)
    # lean: the thickness points away from the shard, the slab tips over in this direction
    cl, sl = np.cos(lean), np.sin(lean)
    P = np.stack([P[..., 0], P[..., 1] * cl - P[..., 2] * sl, P[..., 1] * sl + P[..., 2] * cl], -1)
    cs, sn = np.cos(turn), np.sin(turn)
    P = np.stack([P[..., 0] * cs + P[..., 2] * sn, P[..., 1], -P[..., 0] * sn + P[..., 2] * cs], -1)
    foot = min(float(pick(a["h"], a, np.array([x + dx]), np.array([z + dz]))[0]) for dx in (-2, 0, 2) for dz in (-2, 0, 2))
    P = P + [x, foot, z]
    return skin(P.astype(np.float32), U.astype(np.float32), L * 3, P.mean((0, 1)), crease=28)
