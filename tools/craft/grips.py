"""How a hand holds a thing: laid against the palm or between thumb and fingers, then every finger closes joint by joint until its real skin touches the real surface."""

import numpy as np
from collide import inside, own
from model import FIRST, unit
from signs import bodies

HERE = np.zeros(3), np.eye(3), np.array([0.0, 0, 0.25])


def solid(p, f):  # one closed net out of points that stand double at the seams of a picture
    key, back = np.unique(np.round(p, 5), axis=0, return_inverse=True)
    t = back.ravel()[f]
    return key, t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]


def close(thing, r, at, begin, end, cup=4.0, press=0.0006, palm=None, order=None, skip=()):
    """thing: (points, triangles) in its own frame; r, at: how it lies in the frame of the right hand. begin, end: angles of the open and of the fully closed hand.
    palm: a direction in which the thing is first pushed until it lies on the skin. -> dict with the angles and where the thing lies"""
    b = bodies()[1]
    v, f = thing
    at = np.array(at, float)
    now = np.array(begin, float)
    end = np.array(end, float)

    def deep(points, where):
        return inside((points - where) @ r, v, f)

    if palm is not None:
        p = b.pose(*HERE, now, cup)
        mine = p.v[b.of < 0]
        lo, hi = 0.0, 0.06
        for _ in range(12):  # from far to near
            m = (lo + hi) / 2
            if deep(mine, at + unit(np.array(palm)) * m).max() > press:
                lo = m
            else:
                hi = m
        at = at + unit(np.array(palm)) * hi
    for i in order or (4, 3, 2, 1, 0):
        if i in skip:
            continue
        m = b.of == i
        for j in (0, 2, 3) if i else (1, 0, 2, 3):
            a, z = now[i, j], end[i, j]
            free = lambda x: _free(b, now, i, j, x, cup, m, deep, at, press)  # noqa: B023, E731
            if not free(a):
                continue
            best = a
            for x in np.linspace(a, z, 19)[1:]:
                if not free(x):
                    hi = x
                    for _ in range(5):
                        c = (best + hi) / 2
                        if free(c):
                            best = c
                        else:
                            hi = c
                    break
                best = x
            now[i, j] = best
    p = b.pose(*HERE, now, cup)
    gap = [-1e3 * deep(p.v[b.of == i], at).max() for i in range(5)]
    return dict(at=now, cup=cup, r=np.array(r), p=at, gap=gap, palm=-1e3 * deep(p.v[b.of < 0], at).max(), own=1e3 * own(p).max())


def thumb(thing, g, target, press=0.0006, least=-30, front=None, most=32):
    """The thumb comes from the other side. All its bends are tried; of those in which it goes neither into the thing nor into its own hand, the one whose pad lies nearest to target counts.
    front: metres the end of the thumb must at least lie out of the palm, beyond the middle of the thing: on the other side of it than the palm"""
    b = bodies()[1]
    v, f = thing
    m = b.of == 0
    k = FIRST[0] + 2
    best, out = 9.0, None
    grid = [(a, c, d, e) for a in range(least, most + 1, 7) for c in range(-45, 46, 9) for d in (0, 20, 42) for e in (0, 22, 48)]
    for step in (None, 4.0, 2.0):
        if step:
            grid = [tuple(np.array(out) + step * np.array(q)) for q in np.ndindex(3, 3, 3, 3) for q in [np.array(q) - 1]]
        first = []
        for q in grid:  # the nearest first: then the first that touches nothing is the one
            if not (least <= q[0] <= most and -45 <= q[1] <= 45 and -2 <= q[2] <= 55 and -5 <= q[3] <= 75):
                continue
            at = g["at"].copy()
            at[0] = q
            p = b.pose(*HERE, at, g["cup"])
            tip = p.p[k] + p.r[k] @ (b.hand.tips["thumb"] - b.hand.heads[k])
            pad = tip * 0.6 + p.p[k] * 0.4
            if front is not None and max(tip[1], pad[1]) > g["p"][1] - front:
                continue
            first.append((np.linalg.norm(pad - target) + 0.00004 * abs(q[2] - 15) + 0.00004 * abs(q[3] - 20), tuple(q), p))
        for off, q, p in sorted(first, key=lambda x: x[0]):
            if off >= best:
                break
            if inside((p.v[m] - g["p"]) @ g["r"], v, f).max() <= press and own(p)[m].max() < 0.0015:
                best, out = off, q
                break
    if out is None:
        raise ValueError("the thumb finds no place: it touches something everywhere")
    g["at"][0] = out
    p = b.pose(*HERE, g["at"], g["cup"])
    g["gap"][0] = -1e3 * inside((p.v[m] - g["p"]) @ g["r"], v, f).max()
    g["own"] = 1e3 * own(p).max()
    return g


def _free(b, now, i, j, x, cup, m, deep, at, press):
    q = now.copy()
    q[i, j] = x
    p = b.pose(*HERE, q, cup)
    return deep(p.v[m], at).max() <= press


def tell(name, g):
    print(
        f"{name}: millimetres from finger to thing {np.round(g['gap'], 1).tolist()}, palm {g['palm']:.1f}, own skin {g['own']:.1f}, angles {np.round(g['at']).astype(int).tolist()}"
    )
