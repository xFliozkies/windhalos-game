"""What stands, hangs and lies in the rooms: beds, tables, crockery, tools of a trade. Same grid and the same levels as pieces.py, but no picture for far away: nobody sees a stool from 44 m.
THINGS: name -> (function, bodies one bumps into, what it is good for). A thing against a wall has its back at z = 0 and looks to +z; a free one has its middle at 0."""

import numpy as np
from geo import *

OAK, OAK_OLD, OAK_DARK, OAK_PALE = (rgb(c) for c in ("#776353", "#857463", "#5b4a3d", "#978269"))
ASH, LINEN, STRAW, WILLOW = (rgb(c) for c in ("#a08e72", "#c9bea6", "#a8905c", "#8c7350"))
CLAYPOT, CREAM, IRONC, COPPER = (rgb(c) for c in ("#8a5a40", "#bfae8c", "#4a4644", "#9a6244"))
WAX, FLEECE, CRUST, LEATHER = (rgb(c) for c in ("#d8c79a", "#c4b89c", "#9a6c3a", "#5c4231"))
SLATEC, HERB, HERB2 = (rgb(c) for c in ("#7e7c78", "#66704a", "#7d6f58"))
UNDYED = np.ones(3) * 0.80  # with DYE: the color comes from the list of the house


def wood(rng, c=OAK):
    return np.clip(c * rng.uniform(0.88, 1.12) * (1 + rng.normal(0, 0.02, 3)), 0, 1)


# ---------- shapes ----------
def lathe(m, prof, rng, tint, mat="glaze", lod=0, n=None, at=(0, 0, 0), wob=0.012, kind=PLAIN, tall=None):
    """turned on the wheel: prof is a row of (radius, height) from the foot up, over the lip and down inside. A number twice makes a sharp edge"""
    prof = np.asarray(prof, float)
    n = n or (18 if lod == 0 else 9)
    if lod and len(prof) > 6:
        prof = prof[sorted({*range(0, len(prof), 2), len(prof) - 1, int(prof[:, 0].argmax()), int(prof[:, 1].argmax())})]
    t = np.arange(n + 1) / n * 2 * np.pi
    s0 = rng.uniform(0, 50)
    off = rng.uniform(0, 3)
    k = len(prof)
    w = 1 + wob * noise3(np.stack([np.cos(t) * 1.2 + s0, np.sin(t) * 1.2, 0 * t], 1), 31)
    d = np.gradient(prof, axis=0)
    for i in range(1, k):  # a doubled point ends one face and begins the next
        if np.allclose(prof[i], prof[i - 1]):
            d[i - 1] = prof[i - 1] - prof[i - 2]
            d[i] = prof[i + 1] - prof[i]
    nr, ny = d[:, 1], -d[:, 0]
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(prof, axis=0), axis=1))])
    P = np.stack([prof[:, :1] * w * np.cos(t), np.repeat(prof[:, 1:], n + 1, 1), prof[:, :1] * w * np.sin(t)], -1)
    N = np.stack([nr[:, None] * np.cos(t), np.repeat(ny[:, None], n + 1, 1), nr[:, None] * np.sin(t)], -1)
    r = max(prof[:, 0].max(), 1e-3)
    if mat in SIZE:
        uv = np.stack([np.repeat(L[:, None], n + 1, 1), np.repeat((t * r)[None], k, 0)], -1) + off
    elif mat in WARES:
        round_ = max(1, round(6.28 * r / 0.8)) * 0.8 if mat == "wicker" else 6.28 * r
        uv = np.stack(
            [
                np.repeat((t / 6.2832 * round_ + off)[None], k, 0),
                np.repeat(((L % 0.2) / 0.2 if tall is None else L / tall)[:, None], n + 1, 1),
            ],
            -1,
        )
        if tall is None:
            uv[..., 1] = np.repeat(np.linspace(0, min(L[-1] / 0.2, 1), k)[:, None], n + 1, 1)
    else:
        uv = np.stack([np.repeat((t / 6.2832)[None], k, 0), np.repeat((L / L[-1])[:, None], n + 1, 1)], -1)
    tint = np.asarray(tint, float)
    c = tint if tint.ndim == 1 else np.repeat(tint[:, None], n + 1, 1).reshape(-1, 3)
    i, j = [x.ravel() for x in np.meshgrid(np.arange(k - 1), np.arange(n), indexing="ij")]
    a = i * (n + 1) + j
    f = np.concatenate([np.stack([a, a + 1, a + n + 2], 1), np.stack([a, a + n + 2, a + n + 1], 1)])
    m.add(P.reshape(-1, 3) + at, N.reshape(-1, 3), uv.reshape(-1, 2), c, f, mat, kind)


def pot(r, h, neck=0.7, foot=0.6, lip=1.06, wall=0.012):  # the outline of a jug or a jar
    y = np.array([0, 0, 0.10, 0.28, 0.48, 0.68, 0.82, 0.92, 1.0, 1.0])
    x = np.array([foot * 0.96, foot, foot * 1.18, 0.96, 1.0, 0.92, neck, neck * 0.98, neck * lip, neck * lip - wall / r])
    out = np.stack([x * r, y * h], 1)
    inside = np.array([[(neck * 0.98) * r - wall, 0.90 * h], [0.86 * r - wall, 0.62 * h], [0.0, 0.55 * h]])
    return np.concatenate([[[0.0, 0.002]], out, inside])


def bowl(r, h, wall=0.008):
    x = np.array([0.0, 0.42, 0.42, 0.72, 0.92, 1.0, 1.0 - wall / r, 0.86, 0.60, 0.0])
    y = np.array([0.02, 0.0, 0.08, 0.30, 0.66, 1.0, 1.0, 0.62, 0.26, 0.16])
    return np.stack([x * r, y * h], 1)


def rod(m, pts, r, tint, rng, lod=0, mat="oak", n=None, taper=None, ends=True, kind=PLAIN):
    """round and thin along a line: a stick, a rope, a handle"""
    pts = np.asarray(pts, float)
    n = n or (7 if lod == 0 else 4)
    k = len(pts)
    d = unit(np.gradient(pts, axis=0))
    up = np.array([0.0, 1, 0]) if abs(d[:, 1]).mean() < 0.8 else np.array([1.0, 0, 0])
    S = unit(np.cross(d, up))
    U = np.cross(S, d)
    t = np.arange(n + 1) / n * 2 * np.pi
    R = r * (np.ones(k) if taper is None else np.interp(np.linspace(0, 1, k), np.linspace(0, 1, len(taper)), taper))
    N = S[:, None] * np.cos(t)[None, :, None] + U[:, None] * np.sin(t)[None, :, None]
    P = pts[:, None] + N * R[:, None, None]
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))])
    off = rng.uniform(0, 9, 2)
    uv = np.stack([np.repeat(L[:, None], n + 1, 1) + off[0], np.repeat((t * r)[None], k, 0) + (off[1] if mat in SIZE else 0)], -1)
    if mat in ODDS:
        uv = np.stack([np.repeat((t / 6.2832)[None], k, 0), np.repeat((L / max(L[-1], 1e-6))[:, None], n + 1, 1)], -1)
    elif mat in WARES:
        uv[..., 1] = t / 6.2832
    i, j = [x.ravel() for x in np.meshgrid(np.arange(k - 1), np.arange(n), indexing="ij")]
    a = i * (n + 1) + j
    f = np.concatenate([np.stack([a, a + 1, a + n + 2], 1), np.stack([a, a + n + 2, a + n + 1], 1)])
    m.add(P.reshape(-1, 3), N.reshape(-1, 3), uv.reshape(-1, 2), tint, f, mat, kind)
    if ends and lod == 0:
        for q, s in ((0, -1), (-1, 1)):
            m.add(
                np.concatenate([[pts[q] + d[q] * s * r * 0.25], P[q, :n]]),
                np.concatenate([[d[q] * s], unit(d[q] * s + N[q, :n] * 0.5)]),
                np.zeros((n + 1, 2)) + 0.5
                if mat not in SIZE
                else np.concatenate([[[0, 0]], np.stack([np.cos(t[:n]), np.sin(t[:n])], 1) * r]) + off,
                np.clip(np.asarray(tint) * 1.1, 0, 1),
                np.stack([np.zeros(n, int), 1 + np.arange(n), 1 + (np.arange(n) + 1) % n], 1),
                mat,
                kind,
            )


def skin(m, P, rng, tint, mat="cloth", kind=PLAIN, both=False, scale=1.0, smooth=True):
    """a grid of points [i][j][xyz] as one soft skin: cloth, a sack, a loaf. tint: one color, or one for each point"""
    P = np.asarray(P, float)
    A, B = P.shape[:2]
    gu, gv = np.gradient(P, axis=0), np.gradient(P, axis=1)
    N = unit(np.cross(gv, gu))
    u = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=2).mean(1))])
    v = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=1), axis=2).mean(0))])
    off = rng.uniform(0, 9, 2)
    if mat in WARES:
        uv = np.stack([np.repeat((v * scale + off[1])[None], A, 0), np.repeat(np.linspace(0, 1, A)[:, None], B, 1)], -1)
    else:
        uv = np.stack([np.repeat((u * scale + off[0])[:, None], B, 1), np.repeat((v * scale + off[1])[None], A, 0)], -1)
    i, j = [x.ravel() for x in np.meshgrid(np.arange(A - 1), np.arange(B - 1), indexing="ij")]
    a = i * B + j
    f = np.concatenate([np.stack([a, a + 1, a + B + 1], 1), np.stack([a, a + B + 1, a + B], 1)])
    c = np.broadcast_to(np.asarray(tint, float), P.shape).reshape(-1, 3)
    c = np.clip(c * (1 + 0.10 * noise3(P.reshape(-1, 3) * 3.0, 23))[:, None], 0, 1)
    for s in (1, -1) if both else (1,):
        m.add(P.reshape(-1, 3) + (N.reshape(-1, 3) * (0.003 * s) if both else 0), N.reshape(-1, 3) * s, uv.reshape(-1, 2), c, f, mat, kind)


def lump(m, rng, at, size, tint, lod=0, mat="cloth", kind=PLAIN, square=0.55, rough=0.06, turn=0.0, flat=0.25, n=None):
    """a soft body: pillow, sack, loaf, fleece. square: 1 round, small: nearly a box. flat: how much of its height is cut away below"""
    A, B = n or ((11, 20) if lod == 0 else (6, 10))
    a = np.linspace(0, np.pi, A)[:, None]
    b = np.linspace(0, 2 * np.pi, B + 1)[None]
    p = lambda x: np.sign(x) * np.abs(x) ** square
    P = np.stack([p(np.sin(a)) * p(np.cos(b)), p(np.cos(a)) * np.ones_like(b), p(np.sin(a)) * p(np.sin(b))], -1)
    s = rng.uniform(0, 90)
    q = np.concatenate([P.reshape(-1, 3)[:, :2] * 1.7 + s, P.reshape(-1, 3)[:, 2:] * 1.7], 1)
    P = P * (1 + rough * (noise3(q, 5) + 0.5 * noise3(q * 2.3, 6))).reshape(A, B + 1, 1)
    P[:, -1] = P[:, 0]
    P[..., 1] = np.maximum(P[..., 1], -1 + 2 * flat)
    P = P * np.asarray(size) / 2
    P[..., 1] += size[1] * (0.5 - flat)
    since = len(m.parts)
    skin(m, P, rng, tint, mat, kind)
    m.turn(about("y", turn), at, since)


def plank(m, pts, w, t, rng, c, lod, up=(0, 1, 0), **k):
    beam(m, pts, w, t, rng, c, lod, up=up, edge=k.pop("edge", 0.007), wave=k.pop("wave", 0.003), step=k.pop("step", 0.5), **k)


def leg(m, a, b, w, rng, c, lod, **k):
    beam(m, [a, b], w, w, rng, c, lod, edge=k.pop("edge", 0.008), wave=0.002, step=0.4, **k)


def stripes(u, rng, base, others, wide=0.05):  # woven bands over the length u, metres
    c = np.repeat(np.asarray(base, float)[None], len(u), 0)
    x = u.min() + 0.06
    while x < u.max() - 0.06:
        w = wide * rng.uniform(0.4, 1.5)
        k = np.asarray(others[rng.integers(len(others))], float)
        c[(u > x) & (u < x + w)] = k
        x += w + wide * rng.uniform(0.8, 4.0)
    return c


# ---------- beds ----------
def bed(L, W, high=0.42, head=0.98, foot=0.66, rich=True):
    """long side to the wall, head at -x"""

    def make(m, lod, rng):
        X, z0, z1 = L / 2, 0.05, 0.05 + W
        c = wood(rng)
        for x, top in ((-X, head), (X, foot)):
            for z in (z0, z1):
                leg(m, (x, 0, z), (x + rng.uniform(-0.01, 0.01), top, z), 0.085, rng, wood(rng, OAK_DARK), lod, edge=0.014)
                if rich and lod == 0:
                    lathe(
                        m,
                        [(0.030, top), (0.040, top + 0.025), (0.028, top + 0.055), (0.0, top + 0.065)],
                        rng,
                        wood(rng, OAK_DARK),
                        "oak",
                        lod,
                        10,
                        (x, 0, z),
                    )
            n = 3 if top > 0.8 else 2
            y0 = 0.30
            h = (top - 0.05 - y0) / n
            for k in range(n):
                plank(
                    m,
                    [(x, y0 + h * (k + 0.5), z0), (x, y0 + h * (k + 0.5) + rng.uniform(-0.006, 0.006), z1)],
                    0.026,
                    h - 0.006,
                    rng,
                    wood(rng),
                    lod,
                    ends=False,
                )
            if rich:
                plank(
                    m,
                    [(x, top + 0.005, z0 - 0.05), (x, top + 0.022, (z0 + z1) / 2), (x, top + 0.005, z1 + 0.05)],
                    0.07,
                    0.055,
                    rng,
                    wood(rng, OAK_OLD),
                    lod,
                )
        for z in (z0, z1):
            plank(m, [(-X, high - 0.12, z), (X, high - 0.125, z)], 0.03, 0.20, rng, c, lod, ends=False)
        # a sack of straw, a sheet, a pillow
        nu, nv = (22, 14) if lod == 0 else (9, 7)
        u = np.linspace(-X + 0.04, X - 0.04, nu)
        v = np.linspace(0, 1, nv)
        seed = rng.uniform(0, 90)
        top_ = lambda x, z: (
            high
            + 0.075
            + 0.025 * noise3(np.stack([x * 2.1 + seed, z * 2.6, 0 * x], 1), 7)
            - 0.05 * np.exp(-(((z - (z0 + z1) / 2) / (W * 0.24)) ** 2)) * np.exp(-((x / (L * 0.36)) ** 2))
        )
        zz = z0 + 0.025 + v * (W - 0.05)
        G = np.stack(np.meshgrid(u, zz, indexing="ij"), -1)
        y = top_(G[..., 0].ravel(), G[..., 1].ravel()).reshape(nu, nv)
        edge = np.minimum(np.minimum(G[..., 0] - u[0], u[-1] - G[..., 0]) / 0.07, np.minimum(G[..., 1] - zz[0], zz[-1] - G[..., 1]) / 0.07)
        y = y - 0.13 * (1 - np.clip(edge, 0, 1)) ** 2
        skin(m, np.stack([G[..., 0], y, G[..., 1]], -1), rng, LINEN * 0.95)
        lump(
            m,
            rng,
            (-X + 0.27, high + 0.045, (z0 + z1) / 2 + rng.uniform(-0.04, 0.04)),
            (0.36, 0.17, W * 0.72),
            LINEN * 1.06,
            lod,
            square=0.62,
            rough=0.09,
            turn=rng.uniform(-7, 7),
        )
        # the blanket: over both sides, thrown back a little at the head
        x0, drop = -X + 0.50 + rng.uniform(0, 0.10), 0.20
        nu, nv = (44, 30) if lod == 0 else (12, 12)
        u = np.linspace(x0, X - 0.055, nu)
        s = np.linspace(-drop, W + drop - 0.05, nv)
        U, S = np.meshgrid(u, s, indexing="ij")
        inside_ = np.clip(S, 0, W - 0.05)
        over = np.abs(S - inside_)
        Z = z0 + 0.02 + inside_ + np.sign(S - inside_) * np.minimum(over, 0.045) * 1.0
        base = top_(U.ravel(), np.clip(Z, z0, z1).ravel()).reshape(U.shape) + 0.022
        fold = noise3(np.stack([U.ravel() * 5 + S.ravel() * 2.4 + seed, S.ravel() * 3.3 - U.ravel() * 1.3, 0 * U.ravel()], 1), 8).reshape(
            U.shape
        )
        fold += 0.5 * noise3(np.stack([U.ravel() * 11 + seed, S.ravel() * 8, 0 * U.ravel()], 1), 9).reshape(U.shape)
        slack = 1 + 0.30 * noise3(np.stack([U.ravel() * 3.1, np.sign(S - inside_).ravel(), 0 * U.ravel() + seed], 1), 10).reshape(U.shape)
        Y = base - np.maximum(over - 0.03, 0) * slack + 0.016 * fold * (over < 0.02)
        Z = Z + 0.012 * fold * (over > 0.02) * np.sign(S - inside_)
        Y += 0.03 * np.exp(-(((U - x0 - 0.05) / 0.06) ** 2)) * (over < 0.05)  # where it is folded back it lies double
        col = stripes(u, rng, UNDYED, [UNDYED * 0.45, UNDYED * 1.22, UNDYED * 0.62], 0.045)
        col = np.repeat(col[:, None], nv, 1)
        band = (U < x0 + 0.13)[..., None]
        skin(m, np.stack([U, Y, Z], -1), rng, np.where(band, UNDYED * 1.15, col), kind=DYE, both=False)

    return make


# ---------- to sit, to eat ----------
def table(L, W, H=0.76):
    def make(m, lod, rng):
        n = 3 if W > 0.6 else 2
        e = np.linspace(-W / 2, W / 2, n + 1) + np.concatenate([[0], rng.uniform(-0.03, 0.03, n - 1), [0]])
        for a, b in zip(e, e[1:]):
            d = rng.uniform(-0.03, 0.03, 2)
            z = (a + b) / 2
            plank(
                m,
                [(-L / 2 + d[0], H - 0.025, z), (0, H - 0.027, z), (L / 2 + d[1], H - 0.025, z)],
                b - a - 0.005,
                0.05,
                rng,
                wood(rng, OAK_OLD),
                lod,
                edge=0.012,
                step=0.3,
                wave=0.004,
            )
        for x in (-L / 2 + 0.26, L / 2 - 0.26):  # two trestles
            plank(m, [(x, H - 0.085, -W / 2 + 0.06), (x, H - 0.085, W / 2 - 0.06)], 0.09, 0.07, rng, wood(rng, OAK_DARK), lod)
            for s in (-1, 1):
                leg(m, (x, 0, s * (W / 2 - 0.04)), (x, H - 0.09, s * 0.13), 0.07, rng, wood(rng, OAK_DARK), lod, edge=0.012)
            plank(m, [(x, 0.26, -W / 2 + 0.12), (x, 0.26, W / 2 - 0.12)], 0.045, 0.07, rng, wood(rng, OAK_DARK), lod)
        plank(m, [(-L / 2 + 0.16, 0.36, 0), (L / 2 - 0.16, 0.36, 0)], 0.04, 0.10, rng, wood(rng), lod)

    return make


def settle(m, lod, rng):  # a long seat with a high back, its box holds blankets
    for x in (-0.68, 0.68):
        plank(m, [(x, 0, 0.24), (x, 0.60, 0.24)], 0.05, 0.44, rng, wood(rng, OAK_DARK), lod, up=(0, 0, 1))
        plank(m, [(x, 0.55, 0.05), (x, 1.18, 0.03)], 0.05, 0.10, rng, wood(rng, OAK_DARK), lod, up=(0, 0, 1))
        plank(m, [(x, 0.62, 0.47), (x, 0.635, 0.05)], 0.07, 0.04, rng, wood(rng, OAK_OLD), lod)
    for k in range(5):
        x0 = -0.655 + k * 0.262
        board(m, x0 + 0.002, x0 + 0.260, 0.44, 1.12 + rng.uniform(-0.004, 0.004), 0.055, 0.024, rng, wood(rng), lod)
    plank(m, [(-0.71, 1.13, 0.05), (0, 1.145, 0.05), (0.71, 1.13, 0.05)], 0.06, 0.05, rng, wood(rng, OAK_OLD), lod)
    for z, w in ((0.15, 0.20), (0.36, 0.215)):
        plank(m, [(-0.66, 0.43, z), (0.66, 0.43, z)], w, 0.03, rng, wood(rng, OAK_OLD), lod, ends=False)
    for y in (0.14, 0.325):
        plank(m, [(-0.66, y, 0.42), (0.66, y, 0.42)], 0.022, 0.18, rng, wood(rng), lod, ends=False)
    lump(m, rng, (-0.36, 0.44, 0.24), (0.42, 0.10, 0.36), UNDYED, lod, square=0.5, rough=0.07, turn=-6, kind=DYE)


# ---------- to keep things ----------


def crock(m, rng, lod, x, y, z, what, c=None, kind=PLAIN):
    """one piece of crockery, by its name"""
    c = np.asarray(c if c is not None else [CLAYPOT, CREAM, CLAYPOT * 0.7, rgb("#6d7466")][rng.integers(4)]) * rng.uniform(0.88, 1.1)
    if what == "bowl":
        lathe(m, bowl(0.078 * rng.uniform(0.9, 1.15), 0.062), rng, c, lod=lod, at=(x, y, z), kind=kind)
    elif what == "bowls":
        r = 0.085
        for k in range(3):
            lathe(
                m,
                bowl(r * (1 - 0.05 * k), 0.06),
                rng,
                c * rng.uniform(0.9, 1.1),
                lod=lod,
                at=(x + rng.uniform(-0.004, 0.004), y + 0.024 * k, z),
                kind=kind,
            )
    elif what == "jug":
        r, h = 0.066 * rng.uniform(0.92, 1.1), 0.20 * rng.uniform(0.9, 1.12)
        lathe(m, pot(r, h, 0.66), rng, c, lod=lod, at=(x, y, z), kind=kind)
        a = rng.uniform(-0.6, 0.6)
        t = np.linspace(0, 1, 7 if lod == 0 else 4)
        out = np.array([np.cos(a), 0, np.sin(a)])
        p = [np.array([x, y + h * (0.90 - 0.52 * b), z]) + out * (r * (0.70 + 0.25 * b) + 0.045 * np.sin(np.pi * b)) for b in t]
        rod(m, p, 0.009, c, rng, lod, "glaze", kind=kind)
    elif what == "jar":
        r, h = 0.062 * rng.uniform(0.85, 1.2), 0.16 * rng.uniform(0.85, 1.25)
        lathe(m, pot(r, h, 0.80, 0.72, 1.05), rng, c, lod=lod, at=(x, y, z), kind=kind)
        lump(m, rng, (x, y + h - 0.004, z), (r * 1.9, 0.028, r * 1.9), LINEN * 0.9, 1, square=1.0, rough=0.03, flat=0.3)
        if lod == 0:
            rod(
                m,
                [(x + np.cos(a) * r * 0.83, y + h - 0.012, z + np.sin(a) * r * 0.83) for a in np.linspace(0, 6.283, 13)],
                0.003,
                OAK_DARK,
                rng,
                1,
                "straw",
                ends=False,
            )
    elif what == "mug":
        r, h = 0.040, 0.092
        lathe(
            m,
            [(0, 0.004), (r, 0.0), (r, 0.0), (r * 1.02, h * 0.5), (r, h), (r - 0.006, h), (r - 0.006, h * 0.6), (0, h * 0.55)],
            rng,
            wood(rng),
            "oak",
            lod,
            12 if lod == 0 else 7,
            at=(x, y, z),
        )
        if lod == 0:
            rod(
                m,
                [(x + 0.038, y + 0.075, z), (x + 0.068, y + 0.068, z), (x + 0.066, y + 0.03, z), (x + 0.038, y + 0.022, z)],
                0.006,
                wood(rng),
                rng,
                lod,
            )
    elif what == "plate":  # leans against the wall
        since = len(m.parts)
        r = 0.115 * rng.uniform(0.9, 1.08)
        lathe(
            m,
            [(0, 0.0), (r * 0.6, 0.0), (r, 0.016), (r - 0.004, 0.021), (r * 0.62, 0.008), (0, 0.007)],
            rng,
            c,
            lod=lod,
            wob=0.006,
            kind=kind,
        )
        m.turn(about("x", 76), (x, y + r * 0.985, z - 0.045), since)
    elif what == "loaf":
        lump(m, rng, (x, y, z), (0.25, 0.105, 0.17), CRUST, lod, "glaze", square=0.85, rough=0.05, turn=rng.uniform(-40, 40), flat=0.22)
        for k in (-1, 0, 1) if lod == 0 else ():
            lump(m, rng, (x + k * 0.055, y + 0.075, z), (0.014, 0.024, 0.10), CRUST * 1.6, 1, "glaze", square=1, rough=0.02, turn=20)
    elif what == "candle":
        lathe(
            m,
            [(0, 0.004), (0.052, 0.0), (0.056, 0.012), (0.046, 0.008), (0.018, 0.010), (0.018, 0.03), (0.012, 0.032), (0.0, 0.032)],
            rng,
            IRONC * 1.2,
            "iron",
            lod,
            12 if lod == 0 else 7,
            at=(x, y, z),
        )
        lathe(
            m,
            [(0.0115, 0.02), (0.0115, 0.11), (0.0105, 0.118), (0.004, 0.113), (0, 0.112)],
            rng,
            WAX,
            "glaze",
            lod,
            9 if lod == 0 else 5,
            at=(x, y, z),
            wob=0.05,
        )
        rod(m, [(x, y + 0.11, z), (x + 0.002, y + 0.128, z)], 0.0014, OAK_DARK * 0.3, rng, 1, n=3)


def shelf(rows, wide=1.0, seed=0):  # boards on brackets; rows: what stands on each, from left to right
    def make(m, lod, rng):
        for k, row in enumerate(rows):
            y = 1.18 + 0.36 * k
            plank(
                m,
                [(-wide / 2, y - 0.014, 0.105), (0, y - 0.018, 0.105), (wide / 2, y - 0.014, 0.105)],
                0.20,
                0.028,
                rng,
                wood(rng, OAK_OLD),
                lod,
                step=0.3,
            )
            for x in (-wide * 0.36, wide * 0.36):
                plank(m, [(x, y - 0.03, 0.18), (x, y - 0.10, 0.09), (x, y - 0.19, 0.02)], 0.03, 0.035, rng, wood(rng, OAK_DARK), lod)
                plank(m, [(x, y - 0.03, 0.012), (x, y - 0.24, 0.012)], 0.04, 0.024, rng, wood(rng, OAK_DARK), lod, up=(0, 0, 1))
            n = len(row)
            for i, what in enumerate(row):
                if what:
                    x = (-0.5 + (i + 0.5) / n) * (wide - 0.10) + rng.uniform(-0.02, 0.02)
                    crock(m, rng, lod, x, y, 0.11 + rng.uniform(-0.015, 0.02), what)

    return make


def basket(r, h, full=None, handle=True):
    def make(m, lod, rng):
        w = 0.014
        prof = [
            (r * 0.72, 0.0),
            (r * 0.80, h * 0.25),
            (r * 0.92, h * 0.60),
            (r, h),
            (r, h),
            (r - w, h),
            (r - w, h),
            (r * 0.80 - w, h * 0.55),
            (0, h * 0.50),
        ]
        lathe(m, prof, rng, wood(rng, WILLOW), "wicker", lod, 20 if lod == 0 else 10, wob=0.05, tall=2.1 * h)
        n = 25 if lod == 0 else 11
        t = np.linspace(0, 2 * np.pi, n)
        rod(
            m,
            np.stack([np.cos(t) * r * 0.995, h + 0.004 * np.sin(t * 12), np.sin(t) * r * 0.995], 1),
            0.013,
            wood(rng, WILLOW) * 0.9,
            rng,
            lod,
            "straw",
            ends=False,
        )
        if handle:
            t = np.linspace(0, np.pi, 11 if lod == 0 else 6)
            rod(m, np.stack([np.cos(t) * r, h * 0.8 + np.sin(t) * r * 1.05, 0 * t], 1), 0.011, wood(rng, WILLOW) * 0.8, rng, lod, "straw")
        y = h * 0.80
        if full == "wool":
            for k in range(6 if lod == 0 else 3):
                a = k * 2.4
                lump(
                    m,
                    rng,
                    (np.cos(a) * r * 0.42, y - 0.05, np.sin(a) * r * 0.42),
                    (r * 0.95, r * 0.62, r * 0.9),
                    FLEECE * rng.uniform(0.9, 1.08),
                    1,
                    "wool",
                    square=1,
                    rough=0.12,
                    turn=k * 50,
                )
        elif full == "yarn":
            for k in range(7 if lod == 0 else 4):
                a = k * 2.4
                q = r * (0.5 if k else 0)
                lump(
                    m,
                    rng,
                    (np.cos(a) * q, y - 0.03 + 0.03 * (k == 0), np.sin(a) * q),
                    (0.13, 0.13, 0.13),
                    UNDYED * rng.uniform(0.5, 1.2),
                    1 if lod else 0,
                    "straw",
                    square=1,
                    rough=0.03,
                    turn=k * 71,
                    kind=DYE,
                    n=(7, 10),
                )
        elif full == "roots":
            for k in range(12 if lod == 0 else 6):
                a, q = k * 2.4, r * 0.75 * np.sqrt((k + 0.4) / 12)
                lump(
                    m,
                    rng,
                    (np.cos(a) * q, y - 0.05 + rng.uniform(0, 0.03), np.sin(a) * q),
                    (0.105, 0.09, 0.09),
                    [rgb("#8a6a48"), rgb("#a5743c"), rgb("#7a5538")][k % 3],
                    1,
                    "glaze",
                    square=0.9,
                    rough=0.10,
                    turn=k * 33,
                )

    return make


def tub(r=0.27, h=0.34, water=None):
    def make(m, lod, rng):
        lathe(
            m,
            [(r * 0.88, 0), (r, h), (r, h), (r - 0.022, h), (r - 0.022, h), (r * 0.88 - 0.02, h * 0.62), (0, h * 0.60)]
            if water is None
            else [(r * 0.88, 0), (r, h), (r, h), (r - 0.022, h), (r - 0.022, h), (r * 0.94 - 0.02, h * 0.74)],
            rng,
            wood(rng, OAK_PALE),
            "oak",
            lod,
            20 if lod == 0 else 10,
            wob=0.004,
        )
        if water is not None:
            lathe(m, [(r * 0.94 - 0.01, h * 0.75), (0, h * 0.75)], rng, water, "glaze", lod, 20 if lod == 0 else 10, wob=0, kind=DYE)
        for y in (0.22, 0.80):
            q = r * (0.88 + 0.12 * y) + 0.003
            lathe(
                m,
                [(q, h * y - 0.014), (q + 0.005, h * y - 0.012), (q + 0.006, h * y + 0.012), (q + 0.001, h * y + 0.014)],
                rng,
                WILLOW,
                "straw",
                lod,
                20 if lod == 0 else 10,
                wob=0,
            )

    return make


def bucket(m, lod, rng):
    tub(0.135, 0.26)(m, lod, rng)
    t = np.linspace(0, np.pi, 9 if lod == 0 else 5)
    rod(m, np.stack([np.cos(t) * 0.137, 0.25 + np.sin(t) * 0.15, 0.05 * np.sin(t)], 1), 0.006, IRONC, rng, lod, "iron")


# ---------- at the fire ----------
POT = 0.21  # radius of the large pot


def fire_irons(m, lod, rng):  # poker, shovel, tongs: they lean beside the hearth, back at z = 0
    for x, lean, what in ((-0.12, -0.03, "poker"), (0.0, 0.02, "shovel"), (0.13, 0.04, "tongs")):
        a, b = np.array([x, 0.02, 0.16]), np.array([x + lean, 0.80, 0.025])
        d = b - a
        for s in (-1, 1) if what == "tongs" else (0,):
            o = np.array([s * 0.016, 0, 0])
            rod(m, [a + o * 1.5, a + d * 0.5 + o, b + o * 0.2], 0.0065, IRONC, rng, lod, "iron")
        if what == "shovel":
            beam(m, [a, a + d * 0.22], 0.10, 0.008, rng, IRONC, lod, up=(0, 0, 1), edge=0.002, wave=0.001, mat="iron")
        t = np.linspace(0, 6.283, 8 if lod == 0 else 5)
        rod(
            m,
            np.stack([b[0] + np.cos(t) * 0.018, b[1] + 0.018 + np.sin(t) * 0.018, b[2] + 0 * t], 1),
            0.005,
            IRONC,
            rng,
            1,
            "iron",
            ends=False,
        )


# ---------- on the wall, from the ceiling ----------


BEAMS = H - 0.25  # what hangs from the joists hangs from this height
HUNG = 2.36  # and this low: a hand reaches it, a head does not


def laid(who=2):  # what stands on the table: y = 0 is its top
    def make(m, lod, rng):
        crock(m, rng, lod, 0.05, 0, -0.05, "loaf")
        crock(m, rng, lod, -0.26, 0, -0.10, "jug", CREAM)
        for k in range(who):
            x, z = (-0.48 + 0.5 * k, 0.20) if k < 3 else (0.55, -0.05)
            crock(m, rng, lod, x, 0, z, "bowl", CLAYPOT)
            rod(
                m,
                [(x + 0.12, 0.012, z - 0.05), (x + 0.125, 0.010, z + 0.03), (x + 0.12, 0.012, z + 0.07)],
                0.007,
                wood(rng, ASH),
                rng,
                lod,
                taper=[2.2, 0.8, 0.7],
            )
        crock(m, rng, lod, -0.12, 0, 0.13, "mug")
        crock(m, rng, lod, 0.36, 0, 0.16, "mug")
        # a board with a knife
        plank(m, [(0.24, 0.010, -0.12), (0.50, 0.010, -0.16)], 0.15, 0.018, rng, wood(rng, ASH), lod)
        beam(m, [(0.30, 0.023, -0.12), (0.42, 0.023, -0.15)], 0.018, 0.003, rng, IRONC * 1.8, 1, up=(0, 1, 0), edge=0.001, mat="iron")
        plank(m, [(0.42, 0.026, -0.15), (0.50, 0.026, -0.17)], 0.017, 0.014, rng, OAK_DARK, 1)

    return make


def broom(m, lod, rng):  # leans in a corner
    a, b = np.array([0.0, 0.30, 0.16]), np.array([0.05, 1.50, 0.02])
    rod(m, [a - (b - a) * 0.02, (a + b) / 2, b], 0.013, wood(rng, ASH), rng, lod)
    n = 26 if lod == 0 else 10
    for k in range(n):
        t, r = k * 2.4, 0.085 * np.sqrt((k + 0.5) / n)
        rod(
            m,
            [a + [0, 0.06, 0], a + [np.cos(t) * r * 0.4, -0.08, np.sin(t) * r * 0.4], [np.cos(t) * r, 0.005, 0.175 + np.sin(t) * r]],
            0.0045,
            WILLOW * rng.uniform(0.6, 1.0),
            rng,
            1,
            "straw",
            n=3,
            ends=False,
        )
    lump(m, rng, a + [0, 0.0, 0], (0.052, 0.045, 0.052), STRAW, 1, "straw", square=1, rough=0)


# ---------- the shepherd ----------
def crook(m, lod, rng):  # two staffs and a pair of shears on the wall
    for x, h, lean in ((-0.14, 1.62, 0.02), (-0.02, 1.36, -0.03)):
        t = np.linspace(0, np.pi * 1.25, 8 if lod == 0 else 5)
        p = [(x, 0.0, 0.20), (x + lean * 0.5, h * 0.5, 0.115), (x + lean, h - 0.12, 0.045)]
        top = np.array(p[-1])
        p += [tuple(top + [0.065 - 0.065 * np.cos(a), 0.10 + 0.072 * np.sin(a), -0.004]) for a in t]
        rod(m, p, 0.013, wood(rng, ASH), rng, lod, taper=[0.9, 1.1, 1.0, 0.75])
    x, y = 0.24, 1.42
    rod(m, [(x, y + 0.10, 0), (x, y + 0.10, 0.06)], 0.006, IRONC, rng, 1, "iron")
    t = np.linspace(0, 1, 6 if lod == 0 else 4)
    for s in (-1, 1):
        beam(
            m,
            [(x + s * 0.045 * np.sin(np.pi * a) ** 0.8, y + 0.10 - 0.18 * a, 0.03) for a in t],
            0.006,
            0.014,
            rng,
            IRONC,
            lod,
            up=(0, 0, 1),
            edge=0.002,
            wave=0,
            mat="iron",
        )
        beam(
            m,
            [(x + s * 0.010, y - 0.07, 0.03), (x - s * 0.004, y - 0.23, 0.03)],
            0.026,
            0.004,
            rng,
            IRONC * 1.6,
            lod,
            up=(0, 0, 1),
            edge=0.001,
            wave=0,
            mat="iron",
            taper=[1.1, 0.2],
        )


def cheeses(m, lod, rng):  # a rack where they ripen, a cloth over one
    for x in (-0.46, 0.46):
        for z in (0.03, 0.33):
            leg(m, (x, 0, z), (x, 1.42, z), 0.045, rng, wood(rng, OAK_DARK), lod)
    for k, y in enumerate((0.32, 0.72, 1.12)):
        for j in range(4):
            plank(m, [(-0.50, y, 0.035 + 0.098 * j), (0.50, y, 0.035 + 0.098 * j)], 0.075, 0.022, rng, wood(rng, ASH), lod)
        for i in range(3 if k != 2 else 2):
            x = -0.31 + 0.31 * i + rng.uniform(-0.02, 0.02)
            r, h = rng.uniform(0.105, 0.128), rng.uniform(0.07, 0.10)
            c = [rgb("#c2a565"), rgb("#ad8a4c"), rgb("#cbb887")][(i + k) % 3]
            lathe(
                m,
                [(0, 0), (r * 0.95, 0), (r, 0.012), (r * 1.02, h * 0.5), (r, h - 0.012), (r * 0.94, h), (0, h * 1.02)],
                rng,
                c,
                "glaze",
                lod,
                20 if lod == 0 else 10,
                at=(x, y + 0.012, 0.18),
                wob=0.02,
            )
    crock(m, rng, lod, 0.31, 1.132, 0.18, "jar", CREAM)


def churn(m, lod, rng):
    lathe(
        m, [(0.155, 0), (0.115, 0.72), (0.115, 0.72), (0.0, 0.725)], rng, wood(rng, OAK_PALE), "oak", lod, 18 if lod == 0 else 9, wob=0.003
    )
    for y in (0.08, 0.36, 0.64):
        q = 0.155 - 0.040 * y / 0.72 + 0.002
        lathe(
            m,
            [(q, y - 0.014), (q + 0.005, y - 0.012), (q + 0.004, y + 0.012), (q, y + 0.014)],
            rng,
            WILLOW,
            "straw",
            lod,
            18 if lod == 0 else 9,
            wob=0,
        )
    rod(m, [(0, 0.70, 0), (0.01, 1.12, 0)], 0.012, wood(rng, ASH), rng, lod)


def hay(m, lod, rng):  # winter fodder under the roof
    for x, z, s in ((-0.45, 0.45, 1.0), (0.30, 0.42, 1.15), (0.0, 0.95, 0.75)):
        lump(
            m,
            rng,
            (x, 0, z),
            (0.95 * s, 0.62 * s, 0.85 * s),
            STRAW * rng.uniform(0.85, 1.05),
            lod,
            "straw",
            square=1,
            rough=0.20,
            flat=0.25,
            turn=rng.uniform(0, 90),
            n=(12, 24) if lod == 0 else (7, 12),
        )
    for k in range(60 if lod == 0 else 0):  # stalks that stick out
        a, q = rng.uniform(0, 6.28), rng.uniform(0.3, 0.75)
        p = np.array([np.cos(a) * q * 1.1, rng.uniform(0.02, 0.30), 0.55 + np.sin(a) * q * 0.8])
        d = np.array([np.cos(a), rng.uniform(-0.2, 0.7), np.sin(a)]) * rng.uniform(0.08, 0.2)
        rod(m, [p, p + d], 0.0028, STRAW * rng.uniform(0.8, 1.3), rng, 1, "straw", n=3, ends=False)


# ---------- the weaver ----------


def skeins(m, lod, rng):  # dyed yarn hangs on a pole to dry; y as herbs(). The colors: DYE, and two that go with it
    y = HUNG + 0.03
    rod(m, [(-0.72, y, 0), (0, y - 0.015, 0), (0.72, y, 0)], 0.016, wood(rng, OAK_DARK), rng, lod)
    for x in (-0.62, 0.62):
        rod(m, [(x, y, 0), (x, BEAMS, 0)], 0.005, STRAW * 0.6, rng, 1, "straw", n=3)
    n = 8
    for k in range(n):
        x = (-0.5 + (k + 0.5) / n) * 1.25 + rng.uniform(-0.015, 0.015)
        L, w = rng.uniform(0.36, 0.52), 0.048
        c = [UNDYED, UNDYED * 0.62, UNDYED * 1.2, rgb("#a8875a"), LINEN][k % 5]
        t = np.linspace(0, 1, 12 if lod == 0 else 6)
        for s in (-1, 1):
            r = 0.022 + 0.018 * np.sin(np.pi * t)
            P = np.stack([x + w * 0.0 * t, y + 0.005 - L * t**1.0, s * (0.012 + 0.026 * np.sin(np.pi * t**0.7))], 1)
            rod(
                m,
                P,
                0.026,
                c,
                rng,
                lod,
                "straw",
                n=8 if lod == 0 else 5,
                taper=[0.65, 0.9, 1.1, 1.1, 0.8],
                kind=DYE if k % 5 < 3 else PLAIN,
            )
        lump(
            m,
            rng,
            (x, y + 0.005 - L - 0.03, 0),
            (0.055, 0.06, 0.055),
            c,
            1,
            "straw",
            square=1,
            rough=0.05,
            kind=DYE if k % 5 < 3 else PLAIN,
        )


def bolts(m, lod, rng):  # rolls of finished cloth on a rack
    for x in (-0.50, 0.50):
        plank(m, [(x, 0, 0.18), (x, 1.24, 0.18)], 0.035, 0.34, rng, wood(rng, OAK_DARK), lod, up=(0, 0, 1))
    k = 0
    for y in (0.16, 0.56, 0.96):
        plank(m, [(-0.52, y - 0.02, 0.18), (0.52, y - 0.02, 0.18)], 0.33, 0.026, rng, wood(rng), lod)
        for z in (0.10, 0.25):
            r = rng.uniform(0.055, 0.075)
            c = [UNDYED, LINEN * 0.95, UNDYED * 0.55, UNDYED * 1.2, rgb("#8c7a5c"), UNDYED * 0.8][k]
            e = rng.uniform(0, 0.05)
            rod(
                m,
                [(-0.44 + e, y + r - 0.008, z), (0.0, y + r - 0.010, z), (0.44 - e, y + r - 0.008, z)],
                r,
                c,
                rng,
                lod,
                "cloth",
                n=14 if lod == 0 else 7,
                kind=PLAIN if k in (1, 4) else DYE,
            )
            k += 1


def vat(m, lod, rng):  # where the yarn is dyed: a kettle in a ring of stones
    from pieces import tint

    n = 9
    for row, (y, h, r) in enumerate(((0.0, 0.20, 0.42), (0.20, 0.17, 0.40))):
        for k in range(n):
            a = (k + 0.5 * row) / n * 6.283
            if row == 0 and k == 2:
                continue  # here the fire is fed
            since = len(m.parts)
            w = 6.283 * r / n * 0.49
            block(
                m,
                box8(-w, w, 0.003, h - 0.003, -0.10, 0.075),
                rng,
                tint(rng) * 0.85,
                1 if lod == 0 else 2,
                bevel=0.022,
                rough=0.012,
                div=0.2,
            )
            m.turn(about("y", 90 - np.degrees(a)), (np.cos(a) * r * 0.86, y, np.sin(a) * r * 0.86), since)
    r = 0.33
    lathe(
        m,
        [(r * 0.6, 0.22), (r * 0.96, 0.36), (r, 0.50), (r * 1.08, 0.535), (r * 1.02, 0.545), (r * 0.95, 0.50), (r * 0.945, 0.46)],
        rng,
        COPPER * 0.8,
        "iron",
        lod,
        24 if lod == 0 else 12,
        wob=0.004,
    )
    lathe(m, [(r * 0.95, 0.475), (0, 0.475)], rng, UNDYED * 0.45, "glaze", lod, 24 if lod == 0 else 12, wob=0, kind=DYE)
    rod(m, [(0.10, 0.30, 0.02), (-0.10, 0.72, -0.05), (-0.24, 1.02, -0.10)], 0.015, wood(rng, ASH), rng, lod)


# ---------- the slate cutter ----------
def slab(m, rng, lod, w, d, t, c=None):  # one split slate, lying
    c = SLATEC * rng.uniform(0.85, 1.12) if c is None else c
    C = box8(-w / 2, w / 2, 0, t, -d / 2, d / 2)
    C += rng.uniform(-0.05, 0.05, C.shape) * [w * 0.7, 0, d * 0.7]
    block(m, C, rng, c, lod if w > 0.12 else 2, bevel=min(0.010, t * 0.4), rough=0.003, div=0.12)


# ---------- the one who knows herbs ----------
def rack(m, lod, rng):  # frames with linen where flowers and leaves dry
    for x in (-0.44, 0.44):
        for z in (0.04, 0.42):
            leg(m, (x, 0, z), (x, 1.30, z), 0.04, rng, wood(rng, OAK_DARK), lod)
    for k, y in enumerate((0.34, 0.66, 0.98, 1.26)):
        for z in (0.04, 0.42):
            plank(m, [(-0.46, y, z), (0.46, y, z)], 0.022, 0.045, rng, wood(rng, ASH), lod, ends=False)
        g = np.linspace(-1, 1, 5 if lod == 0 else 3)
        X, Z = np.meshgrid(g * 0.43, 0.23 + g * 0.185, indexing="ij")
        skin(m, np.stack([X, y + 0.012 - 0.02 * (1 - g[:, None] ** 2) * (1 - g[None] ** 2), Z], -1)[::-1], rng, LINEN, both=True)
        c = [HERB, rgb("#9a8450"), rgb("#7a5a6c"), rgb("#74804e")][k]
        n = 46 if lod == 0 else 14
        for i in range(n):  # leaves and blossoms, spread thin
            x, z = rng.uniform(-0.38, 0.38), rng.uniform(0.08, 0.38)
            s, a = rng.uniform(0.018, 0.036) * (1 if lod == 0 else 1.8), rng.uniform(0, 6.28)
            d, e = np.array([np.cos(a), 0, np.sin(a)]) * s, np.array([-np.sin(a), 0, np.cos(a)]) * s * 0.5
            o = np.array([x, y + 0.018 + rng.uniform(0, 0.008), z])
            quad(m, [o - d, o + e + [0, 0.007, 0], o + d, o - e + [0, 0.004, 0]], c * rng.uniform(0.75, 1.25), "straw")


HERBS = [(HERB, None), (HERB2, rgb("#8d7a9a")), (rgb("#77804f"), rgb("#b59a55")), (HERB * 0.85, None), (rgb("#8a7a50"), rgb("#a65f4a"))]


# ---------- the list ----------
def cube(x0, x1, y0, y1, z0, z1):
    return box8(x0, x1, y0, y1, z0, z1).reshape(-1, 3)


def use(do, at, look, stand, turn=None):
    """do: what for. at: where the body is then (the seat, the middle of the bed). look: degrees, 0 is to +z, 90 to +x. stand: where one stands before and after, on the floor"""
    return {"do": do, "at": list(at), "look": look, "stand": list(stand)}


B = bed(1.98, 1.16)
THINGS = {
    "table_small": (table(0.95, 0.56, 0.74), [cube(-0.48, 0.48, 0, 0.74, -0.28, 0.28)], [use("eat", (0, 0.74, 0), 180, (0, 0, 0.66))]),
    "shelf_b": (
        shelf([["jar", "jar", "jug", "jar", "jar"], ["jar", "bowl", None, "jar", "jar"]], 1.15),
        [cube(-0.57, 0.57, 1.0, 1.75, 0, 0.21)],
        [use("store", (0, 1.2, 0.1), 180, (0, 0, 0.62))],
    ),
    "basket_wool": (basket(0.25, 0.30, "wool", False), [cube(-0.24, 0.24, 0, 0.45, -0.24, 0.24)], []),
    "basket_yarn": (basket(0.21, 0.20, "yarn"), [cube(-0.20, 0.20, 0, 0.44, -0.20, 0.20)], []),
    "tub_dye": (tub(0.30, 0.42, UNDYED * 0.4), [cube(-0.28, 0.28, 0, 0.45, -0.28, 0.28)], [use("work", (0, 0.4, 0), 180, (0, 0, 0.68))]),
    "bucket": (bucket, [cube(-0.13, 0.13, 0, 0.44, -0.13, 0.13)], []),
    "fire_irons": (fire_irons, [cube(-0.16, 0.18, 0, 0.80, 0, 0.17)], []),
    "broom": (broom, [cube(-0.08, 0.10, 0, 1.40, 0.02, 0.22)], []),
    "crook": (crook, [cube(-0.18, 0.12, 0, 1.50, 0, 0.20)], []),
    "cheeses": (cheeses, [cube(-0.50, 0.50, 0, 1.42, 0, 0.36)], [use("work", (0, 1.1, 0.2), 180, (0, 0, 0.74))]),
    "churn": (churn, [cube(-0.14, 0.14, 0, 0.90, -0.14, 0.14)], [use("work", (0, 1.0, 0), 180, (0, 0, 0.52))]),
    "hay": (hay, [cube(-0.80, 0.80, 0, 0.55, 0.08, 1.20)], []),
    "skeins": (skeins, [], []),
    "bolts": (bolts, [cube(-0.52, 0.52, 0, 1.22, 0, 0.36)], [use("store", (0, 0.9, 0.2), 180, (0, 0, 0.74))]),
    "vat": (vat, [cube(-0.42, 0.42, 0, 0.60, -0.42, 0.42)], [use("work", (0, 0.55, 0), 180, (0, 0, 0.82))]),
    "rack": (rack, [cube(-0.47, 0.47, 0, 1.30, 0, 0.46)], [use("work", (0, 1.0, 0.2), 180, (0, 0, 0.84))]),
}
FLAMES = {}
SHADE = {  # where a thing darkens the floor below it: x0, x1, z0, z1
    n: [
        float(np.concatenate(t[1])[:, 0].min()),
        float(np.concatenate(t[1])[:, 0].max()),
        float(np.concatenate(t[1])[:, 2].min()),
        float(np.concatenate(t[1])[:, 2].max()),
    ]
    for n, t in THINGS.items()
    if t[1] and np.concatenate(t[1])[:, 1].min() < 0.1 and n not in ("fire", "chest_lid", "cupboard_leaf")
}


def build(name):
    out = []
    for lod in (0, 1):
        m = Mesh()
        THINGS[name][0](m, lod, np.random.default_rng(sum(ord(c) * 31**i for i, c in enumerate(name)) % (1 << 31)))
        out.append(m.arrays())
    return out


if __name__ == "__main__":
    import sys

    for n in sys.argv[1:] or THINGS:
        r = build(n)
        p = r[0][0]
        print(f"{n:14}", [len(x[5]) for x in r], p.min(0).round(2), p.max(0).round(2))
