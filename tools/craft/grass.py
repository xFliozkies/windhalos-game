"""A handful of long grass, the thing `long_grass` (game/assets/goods, packed by tools/goods/pack.py): pulled out of a clump of the meadow (game/craft/pick.gd), twisted into cord (game/craft/twist.gd).
Frame: metres, y along the stalks, 0 where the fist holds them. In the picture each kind of blade has a strip; the whole part of u says which blade it is, so that they can go one after the other."""

import numpy as np

SKIN = "long-grass"
LOW, HIGH = -0.20, 0.74
FIST = 0.0135  # half as thick as the handful where it is held
STRIPS = 8  # 0 to 4 stalks, 5 and 6 leaves, 7 the ear
STRAW = {
    "foot": (0x9A, 0x90, 0x58),
    "straw": (0xA3, 0x8C, 0x55),
    "tip": (0xC3, 0xA9, 0x74),
    "pale": (0xD8, 0xC6, 0x96),
    "leaf": (0x88, 0x86, 0x4C),
    "leaf_tip": (0xAB, 0xA4, 0x68),
}  # look.json, grass, a little paler: no light shines through them here


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


def skin(size):
    """Strips side by side, each from the foot (v 0) to the tip (v 1). -> color, relief, both 0 to 255"""
    r = np.random.default_rng(41)
    v = (np.arange(size) + 0.5)[:, None] / size
    u = (np.arange(size) + 0.5)[None] / size * STRIPS
    k, w = np.floor(u).astype(int), u - np.floor(u)
    c = {n: np.array(q, float) for n, q in STRAW.items()}
    step = lambda a, b, x: np.clip((x - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((x - a) / (b - a), 0, 1))  # noqa: E731
    out = np.zeros((size, size, 3))
    for i in range(STRIPS):
        leaf = i in (5, 6)
        mid, tip = (c["leaf"], c["leaf_tip"]) if leaf else (c["straw"], c["pale"] if i % 2 else c["tip"])
        mid = mid * (1 + 0.07 * np.sin(i * 2.4))
        a = c["foot"] * [1.10, 1.12, 1.05] * (1 - step(0.02, 0.32, v))[..., None] + mid * step(0.02, 0.32, v)[..., None]
        a = a * (1 - step(0.45, 1.0, v))[..., None] + tip * step(0.45, 1.0, v)[..., None]
        out = np.where((k == i)[..., None], np.broadcast_to(a, out.shape), out)
    long = np.array(
        [np.interp(np.arange(size), np.linspace(0, size, 24), r.normal(size=24)) for _ in range(size)]
    ).T  # slow changes along each fibre
    fine = r.normal(size=(1, size)) * 0.7 + long * 0.6
    fine = (fine + np.roll(fine, 1, 1) + np.roll(fine, -1, 1)) / 1.9
    grain = np.where(k == 7, np.abs(((v * 26 - np.abs(w - 0.5) * 1.6) % 1) * 2 - 1), 0.5)  # the grains stand like a braid
    knot = np.exp(-(((v - 0.30 - 0.05 * (k % 3)) / 0.006) ** 2)) + np.exp(
        -(((v - 0.58 - 0.04 * (k % 2)) / 0.006) ** 2)
    )  # the knots of a stalk
    knot = np.where(k < 5, knot, 0)
    out *= (1 + 0.075 * fine + 0.45 * (grain - 0.5) - 0.30 * knot)[..., None]
    high = 0.00004 * fine + 0.00035 * (grain - 0.5) + 0.0002 * knot
    gx = (np.roll(high, -1, 1) - np.roll(high, 1, 1)) / (2 * 0.008 * STRIPS / size)
    gy = (np.roll(high, -1, 0) - np.roll(high, 1, 0)) / (2 * 0.94 / size)
    n = unit(np.stack([-gx.clip(-1, 1), gy.clip(-1, 1), np.ones_like(gx)], -1))
    relief = np.stack([n[..., 0] * 0.5 + 0.5, n[..., 1] * 0.5 + 0.5, np.full_like(gx, 0.80)], -1) * 255
    return out.clip(0, 255).astype(np.uint8), relief.clip(0, 255).astype(np.uint8)


def bunch(many, joints, broad=1.0, seed=7):
    """-> {surface: points, normals, uv, color, triangles as the engine turns them}"""
    r = np.random.default_rng(seed)
    V, N, U, C, F = [], [], [], [], []
    first = 0
    order = r.permutation(many)
    for i in range(many):
        a, d = r.uniform(0, 2 * np.pi), np.sqrt(r.uniform(0.02, 1))  # its place in the fist
        side = np.array([np.cos(a), 0, np.sin(a)])
        leaf, ear = r.random() < 0.36, r.random() < 0.38
        top = r.uniform(0.40, 0.62) if leaf else r.uniform(0.54, HIGH)
        low = LOW + r.uniform(0, 0.055)
        t = np.linspace(0, 1, joints + 1)
        y = low + (top - low) * t
        up, down = np.clip(y / HIGH, 0, 1), np.clip(y / LOW, 0, 1)
        fan = FIST * d + (0.030 + 0.060 * d) * up**1.5 * (1.5 if leaf else 1.0) + 0.014 * d * down**1.3
        drift = np.cross([0, 1.0, 0], side) * r.normal(0, 0.030)
        hang = np.array([0.045, 0, 0.02]) * up[:, None] ** 2.4 * (1.7 if leaf else 1.0)  # all of it leans one way
        line = side * fan[:, None] + drift * up[:, None] ** 1.4 + hang + [0, 1, 0] * y[:, None]
        wild = r.normal(0, 0.004, (joints + 1, 3)) * [1, 0, 1] * np.clip(np.abs(y) / 0.12, 0, 1)[:, None]
        line += wild
        wide = (0.0046 if leaf else 0.0020) * broad * r.uniform(0.85, 1.2)
        shape = np.where(leaf, (0.55 + 1.3 * t) * (1 - t**2.2), 1.0 - 0.62 * t)
        thick = 0.24 if leaf else 0.9
        strip = r.choice([5, 6]) if leaf else r.integers(0, 5)

        def tube(line, half, flat, turn, strip, v0, v1, k0):  # three-sided, soft normals: a stalk never shows a flat strip
            nonlocal first
            way = unit(np.gradient(line, axis=0))
            x = unit(np.cross(way, np.array([np.cos(turn), 0.13, np.sin(turn)])))
            z = np.cross(way, x)
            b = np.arange(4) * 2 * np.pi / 3  # the last one stands on the first: the picture has a seam there
            p = line[:, None] + (np.cos(b)[None, :, None] * x[:, None] + np.sin(b)[None, :, None] * z[:, None] * flat) * half[:, None, None]
            n = unit(np.cos(b)[None, :, None] * x[:, None] * flat + np.sin(b)[None, :, None] * z[:, None])
            uv = np.stack(
                [
                    np.broadcast_to((strip + 0.06 + 0.88 * np.arange(4) / 3) / STRIPS, p.shape[:2]) + k0,
                    np.broadcast_to(np.linspace(v0, v1, len(line))[:, None], p.shape[:2]),
                ],
                -1,
            )
            at = p.reshape(-1, 3)
            inner = 1 - np.clip(np.hypot(at[:, 0], at[:, 2]) / (FIST * 1.3 + 0.07 * np.clip(at[:, 1] / HIGH, 0, 1)), 0, 1)
            open_ = 1 - 0.55 * inner  # between the others it is dark
            V.append(at)
            N.append(n.reshape(-1, 3))
            U.append(uv.reshape(-1, 2))
            C.append(np.stack([0.72 + 0.28 * open_] * 3 + [open_], 1))
            f = []
            for j in range(len(line) - 1):
                for q in range(3):
                    g = [first + j * 4 + q, first + j * 4 + q + 1, first + (j + 1) * 4 + q + 1, first + (j + 1) * 4 + q]
                    f += [[g[0], g[1], g[2]], [g[0], g[2], g[3]]]
            F.append(np.array(f))
            first += len(line) * 4

        turn = r.uniform(0, 2 * np.pi)
        tube(line, wide * np.maximum(shape, 0.06), thick, turn, strip, 0.0, 1.0, int(order[i]))
        if ear and not leaf:
            e = np.linspace(line[-1] - (line[-1] - line[-2]) * 0.55, line[-1] + unit(line[-1] - line[-2]) * 0.020, max(joints - 2, 3))
            tube(e, 0.0044 * np.sin(np.linspace(0.45, np.pi - 0.12, len(e))) ** 0.8, 0.7, turn, 7, 0.1, 0.9, int(order[i]))
    v, n, uv, c, f = (np.concatenate(q) for q in (V, N, U, C, F))
    w = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    if (w * n[f[:, 0]]).sum() > 0:  # the engine turns the other way
        f = f[:, [0, 2, 1]]
    return {SKIN: (v, n, uv, c, f)}


MANY = 96  # blades of the near one; pick.gd and twist.gd count in shares of it


def levels():
    return [bunch(MANY, 7), bunch(46, 4, 1.7)]
