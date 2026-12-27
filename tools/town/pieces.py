"""Every piece of the kit, laid out by hand as numbers. See README.md for the grid. Level 0: seen from 1 m, 1: from 14 m, 2: from 40 m (its picture is baked from level 0).
A piece is a function (mesh, level, random numbers). PIECES holds them with the bodies one bumps into."""

import numpy as np
from geo import *
from shapely.geometry import Polygon, box as rect
from shapely.ops import unary_union

OUT, FRAME = MEASURE["stone"][1], MEASURE["timber"][1]  # outside of stone and of timber, from the line


BACK, THIN = MEASURE["stone"][0], MEASURE["timber"][0]  # their inner sides
DOOR, WINDOW = MEASURE["door"], MEASURE["window"]


LEAF, HIGH_LEAF = MEASURE["leaf"]
GRAY, WARM, PALE, DARK, RUST = (rgb(c) for c in ("#8b8780", "#938879", "#a49c8f", "#6e6c69", "#897a6c"))
MORTAR = rgb("#6a5f50")
OAK, OAK_OLD, OAK_DARK, OAK_PALE = (rgb(c) for c in ("#776353", "#857463", "#5b4a3d", "#978269"))
LIMED = rgb("#cfc4ae")  # boards below a roof, washed with lime once in a while
CLAY, LIME = rgb("#c4aa80"), rgb("#c8bda6")
SODC = rgb("#8f8a5c")  # the shader takes the color of the meadow instead
IRONC = rgb("#4a4644")
WHITE = np.ones(3)


def tint(rng, dark=0.0):
    c = [GRAY, WARM, PALE, DARK, RUST][rng.choice(5, p=[0.40, 0.26, 0.17, 0.12, 0.05])]
    return np.clip(c * rng.uniform(0.86, 1.12) * (1 - dark), 0, 1)


def oak(rng, c=OAK):
    return np.clip(c * rng.uniform(0.86, 1.12) * (1 + rng.normal(0, 0.02, 3)), 0, 1)


# ---------- walls of slate ----------
COURSES = fit([0.21, 0.11, 0.20, 0.08, 0.14, 0.10, 0.19, 0.12, 0.08, 0.21, 0.10, 0.15, 0.09, 0.17, 0.11, 0.07, 0.16, 0.12, 0.19], H)
TEETH = [0.10, -0.12, 0.05, -0.06, 0.14, -0.10, 0.02, 0.12, -0.14, 0.07, -0.05, 0.11, -0.13, 0.04, -0.09, 0.08, -0.11, 0.13, -0.04, 0.09]
COURSES_FOOT = fit([0.31, 0.24, 0.29, 0.20, 0.26], FOOT)


def masonry(m, lod, rng, courses, teeth, hole=None, y0=0.0, to=None, jumpers=6, length=(0.26, 0.86), out=OUT, x=(-HALF, HALF)):
    Y = y0 + np.concatenate([[0], np.cumsum(courses)])
    seed = int(rng.integers(1 << 20))
    K = len(courses)

    def line(k, x):  # courses are not quite level, except at the joints
        if k == 0 or k == K:
            return Y[k]
        w = np.clip((HALF - 0.14 - abs(x)) / 0.35, 0, 1)
        return Y[k] + 0.030 * w * float(noise3([[x * 1.7, k * 5.3, 0]], seed)[0])

    blocked = [rect(hole[0], hole[2], hole[1], hole[3])] if hole else []
    todo = []
    for _ in range(jumpers * 6):  # large stones that reach over two courses
        if len(todo) >= jumpers:
            break
        k = int(rng.integers(0, K - 1))
        w = rng.uniform(0.30, 0.62)
        a = rng.uniform(x[0] + 0.20, x[1] - 0.20 - w)
        r = rect(a, Y[k], a + w, Y[k + 2])
        if any(r.buffer(0.06).intersects(b) for b in blocked):
            continue
        blocked.append(r)
        todo.append(
            [
                (a, line(k, a)),
                (a + w, line(k, a + w)),
                (a + w - rng.uniform(-0.03, 0.03), line(k + 2, a + w)),
                (a + rng.uniform(-0.03, 0.03), line(k + 2, a)),
            ]
        )
    for k in range(K):
        mid = (Y[k] + Y[k + 1]) / 2
        free = [(x[0] + teeth[k % len(teeth)], x[1] + teeth[k % len(teeth)])]
        for b in blocked:
            bx0, by0, bx1, by1 = b.bounds
            if by0 < mid < by1:
                free = [p for a, c in free for p in ((a, min(c, bx0)), (max(a, bx1), c)) if p[1] - p[0] > 0.02]
        for a, c in free:
            cuts = [a]
            while c - cuts[-1] > length[1] * (0.62 + courses[k]):
                cuts.append(cuts[-1] + rng.uniform(*length) * (0.70 + 1.6 * courses[k]))
            if len(cuts) > 1 and c - cuts[-1] < 0.13:
                cuts.pop()
            cuts.append(c)
            sl = [0.0] + list(rng.uniform(-0.03, 0.03, len(cuts) - 2)) + [0.0]
            for i in range(len(cuts) - 1):
                p, q, s, t = cuts[i], cuts[i + 1], sl[i], sl[i + 1]
                lo, hi = (
                    [(p - s, line(k, p)), ((p + q) / 2, line(k, (p + q) / 2)), (q - t, line(k, q))],
                    [(q + t, line(k + 1, q)), ((p + q) / 2, line(k + 1, (p + q) / 2)), (p + s, line(k + 1, p))],
                )
                if courses[k] > 0.15 and q - p > 0.22 and rng.random() < 0.34:  # two thin ones instead
                    f = rng.uniform(0.38, 0.62)
                    ml = (p, lo[0][1] * (1 - f) + hi[2][1] * f)
                    mr = (q, lo[2][1] * (1 - f) + hi[0][1] * f)
                    todo += [lo + [mr, ml], [ml, mr] + hi]
                else:
                    todo.append(lo + hi)
    cut = rect(hole[0], hole[2], hole[1], hole[3]) if hole else None
    for q in todo:
        P = Polygon(q).buffer(0)
        if cut is not None and P.intersects(cut):
            P = P.difference(cut)
        if P.is_empty:
            continue
        for g in getattr(P, "geoms", [P]):
            if g.area < 0.003 or min(g.bounds[2] - g.bounds[0], g.bounds[3] - g.bounds[1]) < 0.035:
                continue
            stone(
                m, np.array(g.simplify(0.004).exterior.coords)[:-1], rng, tint(rng), lod, to=to, out=out + rng.normal(0, 0.010), deep=0.08
            )


def mortar(m, lod, poly, to=None, out=OUT, y=0.0):
    p, f = fill(poly, 0.5 if to else 0)
    d = np.full(len(p), out - 0.048)
    P = to(p, d) if to else np.stack([p[:, 0], p[:, 1], d], 1)
    m.add(P, np.tile([0, 0, 1.0], (len(p), 1)), p, MORTAR, f, "plaster")


def with_hole(outline, hole):
    P = Polygon(outline)
    if hole and isinstance(hole[0], tuple):
        for h in hole:
            P = P.difference(rect(h[0], h[2], h[1], h[3]))
        return P
    return P.difference(rect(hole[0], hole[2], hole[1], hole[3])) if hole else P


def reveal(m, hole, z0, z1, c, mat="plaster", floor=False, lip=(True, False)):  # the four sides of an opening
    """lip: at z0, at z1. There it goes on a little behind the skin of the wall: seams that only touch let points of sky through"""
    a, b, y0, y1 = hole
    w = 0.09
    for z, s, on in ((z0 + 0.004, -1, lip[0]), (z1 - 0.004, 1, lip[1])):
        if not on:
            continue
        low = y0 - w if floor else y0
        strips = [(a - w, a, low, y1 + w), (b, b + w, low, y1 + w), (a, b, y1, y1 + w)] + ([(a, b, low, y0)] if floor else [])
        for x0, x1, v0, v1 in strips:
            quad(m, [(x0, v0, z), (x1, v0, z), (x1, v1, z), (x0, v1, z)][::s], c * 0.92, mat)
    quad(m, [(a, y0, z1), (a, y0, z0), (a, y1, z0), (a, y1, z1)], c * 0.92, mat)
    quad(m, [(b, y0, z0), (b, y0, z1), (b, y1, z1), (b, y1, z0)], c * 0.92, mat)
    quad(m, [(a, y1, z1), (a, y1, z0), (b, y1, z0), (b, y1, z1)], c * 0.80, mat)
    if floor:
        quad(m, [(a, y0, z0), (a, y0, z1), (b, y0, z1), (b, y0, z0)], c, mat)


def inside(m, lod, poly, z, rng, c=LIME, hole=None):
    if lod < 2:
        sheet(m, poly, rng, c, z, 0.25 if lod == 0 else 0, 0, flip=True, seed=5, vary=0)
        if lod == 0:  # nobody ever got a wall quite even. At the edges it is, or the joints would show
            p, n, *rest = m.parts[-1]
            x0, y0, x1, y1 = poly.bounds
            edge = lambda q: (
                np.full(len(q), 1.0)
                if hole is None
                else np.hypot(
                    np.maximum(np.maximum(hole[0] - q[:, 0], q[:, 0] - hole[1]), 0),
                    np.maximum(np.maximum(hole[2] - q[:, 1], q[:, 1] - hole[3]), 0),
                )
            )
            f = lambda q: (
                0.020
                * np.clip(np.minimum(q[:, 0] - x0, x1 - q[:, 0]) / 0.3, 0, 1)
                * np.clip(np.minimum(q[:, 1] - y0, y1 - q[:, 1]) / 0.3, 0, 1)
                * noise3(np.c_[q * 1.9, np.full(len(q), z * 7)], 21)
                * np.clip(edge(q) / 0.3, 0, 1)
            )
            e = 0.05
            q = p[:, :2]
            g = np.stack([(f(q + d) - f(q - d)) / (2 * e) for d in ([e, 0], [0, e])], 1)
            m.parts[-1] = (np.c_[q, z + f(q)], unit(np.c_[g, np.full(len(q), -1.0)]), *rest)


def wall_stone(hole=None):
    def make(m, lod, rng):
        q = [(-HALF, 0), (HALF, 0), (HALF, H), (-HALF, H)]
        if lod == 2:
            p, f = fill(with_hole(q, hole), 0)
            m.add(np.stack([p[:, 0], p[:, 1], np.full(len(p), OUT - 0.008)], 1), np.tile([0, 0, 1.0], (len(p), 1)), p, GRAY, f)
        else:
            masonry(m, lod, rng, COURSES, TEETH, hole)
            w = HALF + 0.16
            mortar(m, lod, with_hole([(-w, 0), (w, 0), (w, H), (-w, H)], hole))
            inside(m, lod, with_hole(q, hole), BACK, rng, hole=hole)
        if hole and hole[2] == 0 and lod < 2:  # two flags in the doorway: no floor of the room reaches there
            for x0, x1 in ((hole[0] - 0.05, 0.13), (0.14, hole[1] + 0.05)):
                block(m, box8(x0, x1, -0.12, -0.002, -0.02, OUT + 0.02), rng, WARM * 0.95, lod, bevel=0.014, rough=0.006, div=0.25)
        if hole:
            reveal(m, hole, BACK, 0.10, LIME * 0.85, floor=hole[2] > 0, lip=(True, True))
            reveal(
                m,
                (hole[0] - 0.012, hole[1] + 0.012, hole[2] - 0.012, hole[3] + 0.012),
                0.10,
                OUT - 0.03,
                MORTAR,
                floor=hole[2] > 0,
                lip=(False, False),
            )

    return make


def batter(q, d):  # the foot of the house widens downward
    y = np.asarray(q)[:, 1]
    return np.stack([q[:, 0], y, np.asarray(d) + 0.18 * (np.clip(-y / FOOT, 0, 1.2)) ** 1.3], 1)


def foot(m, lod, rng):
    if lod == 2:
        ys = [0, -FOOT / 2, -FOOT]
        for a, b in zip(ys, ys[1:]):
            z = batter(np.array([[0, a], [0, b]]), np.full(2, OUT - 0.008))[:, 2]
            quad(m, [(-HALF, b, z[1]), (HALF, b, z[1]), (HALF, a, z[0]), (-HALF, a, z[0])], GRAY)
        return
    masonry(m, lod, rng, COURSES_FOOT, TEETH, y0=-FOOT, to=batter, jumpers=2, length=(0.34, 0.74))
    mortar(m, lod, rect(-HALF - 0.16, -FOOT, HALF + 0.16, 0), to=batter)


QUOINS = fit([0.44, 0.29, 0.40, 0.25, 0.43, 0.35, 0.44], H)


def corner(m, lod, rng, heights=QUOINS, y0=0.0, wide=0.0):
    """big corner stones, the long side by turns along each wall. Outside is +x and +z"""
    y = y0
    for k, h in enumerate(heights):
        p = 0.028 + rng.uniform(-0.008, 0.012)
        lx, lz = (0.46, 0.20) if k % 2 else (0.20, 0.46)
        lx, lz = (
            v + (rng.uniform(-0.05, 0.07) if v > 0.3 else rng.uniform(-0.05, 0.025)) for v in (lx, lz)
        )  # the short side stays inside the wall
        w0, w1 = (0.18 * np.clip(-v / FOOT, 0, 1.2) ** 1.3 * (1 if wide else 0) for v in (y, y + h))
        g = 0.006 if lod < 2 else 0
        C = np.zeros((2, 2, 2, 3))
        for j, w in ((0, w0), (1, w1)):
            yy = y + g if j == 0 else y + h - g
            for i in (0, 1):
                for l in (0, 1):
                    C[i, j, l] = [OUT + p + w if i else -lx, yy, OUT + p + w if l else -lz]
        if lod < 2:
            C += rng.uniform(-0.012, 0.012, C.shape) * [1, 0.6, 1]
        block(m, C, rng, tint(rng, 0.02), lod, bevel=0.034, rough=0.022, div=0.15, skip=((0, 0), (2, 0)) if lod == 2 else ())
        y += h


def corner_foot(m, lod, rng):
    corner(m, lod, rng, fit([0.40, 0.42, 0.48], FOOT), -FOOT, 1)


DRAWN = 2.6  # the lines of the timbers are drawn for a cell of 2 x 2.6 m and stretched to the real one; how thick they are does not follow from that


TOP = 0.20 * STRONG  # the beam that lies on a wall


def lines(pts, z=None):
    return [(x * HALF, y * H / DRAWN) if z is None else (x * HALF, y * H / DRAWN, z) for x, y in pts]


# ---------- walls of oak and plaster ----------
def timber_wall(kind, hole=None):
    def make(m, lod, rng):
        q = [(-HALF, 0), (HALF, 0), (HALF, H), (-HALF, H)]
        if lod == 2:
            p, f = fill(with_hole(q, hole), 0)
            m.add(np.stack([p[:, 0], p[:, 1], np.full(len(p), OUT + 0.03)], 1), np.tile([0, 0, 1.0], (len(p), 1)), p, CLAY, f, "plaster")
            quad(m, [(-HALF, 0, 0), (HALF, 0, 0), (HALF, 0, OUT + 0.03), (-HALF, 0, OUT + 0.03)][::-1], OAK_DARK, "oak")
            for x in (-HALF / 2, HALF / 2):  # the ends of the joists
                u0, u1, y0, z1 = x - 0.075 * STRONG, x + 0.075 * STRONG, -0.20 * STRONG, 0.39
                quad(m, [(u0, y0, z1), (u1, y0, z1), (u1, 0, z1), (u0, 0, z1)], OAK_DARK, "oak")
                quad(m, [(u1, y0, z1), (u1, y0, 0.2), (u1, 0, 0.2), (u1, 0, z1)], OAK_DARK, "oak")
                quad(m, [(u0, y0, 0.2), (u0, y0, z1), (u0, 0, z1), (u0, 0, 0.2)], OAK_DARK, "oak")
        else:
            sheet(
                m,
                with_hole([(-HALF, 0.1), (HALF, 0.1), (HALF, H - 0.1), (-HALF, H - 0.1)], hole),
                rng,
                CLAY,
                OUT - 0.005,
                0.2 if lod == 0 else 0.5,
                0.012,
                seed=int(rng.integers(90)),
                kind=WASH,
            )
            inside(m, lod, with_hole(q, hole), THIN, rng, hole=hole)
        if hole:
            reveal(m, hole, THIN, OUT, LIME * 0.85, floor=hole[2] > 0)
        if lod == 2:
            return
        top = H - TOP / 2  # its middle; the posts go up to its lower side
        up = H - TOP
        bare = np.random.default_rng(int(rng.integers(1 << 31)))
        i = lambda pts, w: beam(m, [(x, y, THIN + 0.005) for x, y in pts], w * STRONG, 0.05, bare, oak(bare, OAK_DARK), lod, ends=False)
        i([(-HALF, top), (HALF, top)], 0.19)  # what one sees of it from the room
        for a, c in [(-HALF, hole[0]), (hole[1], HALF)] if kind == "door" else [(-HALF, HALF)]:
            i([(a, 0.07), (c, 0.07)], 0.13)
        half = 0.09  # of a post on the line to the next cell: that one brings the other half
        for s in (-1, 1):
            i([(s * (HALF - half / 2), 0.0), (s * (HALF - half / 2), up)], half / STRONG)
        # every brace runs from a post or the sill to a post or the beam
        if kind == "a":
            i([(0.0, 0.0), (-0.01, H / 2), (0.01, up)], 0.15)
            i([(-HALF + half, 0.55), (-0.62, 1.02), (-0.08, 1.95)], 0.12)
            i([(0.08, 2.18), (HALF - half, 2.18)], 0.11)
        elif kind == "b":
            i([(-HALF + half, 0.30), (-0.30, 1.35), (0.45, 2.45), (0.78, up)], 0.14)
        else:
            w = hole[1] + 0.09
            for s in (-1, 1):
                i([(s * w, 0.0), (s * w * 1.005, up)], 0.12)
                i([(s * (w + 0.06), hole[3] + 0.07), (s * (HALF - half), hole[3] + 0.07)], 0.09)
            i([(-w, hole[3] + 0.07), (w, hole[3] + 0.07)], 0.10)
            if kind == "window":
                i([(-w, hole[2] - 0.06), (w, hole[2] - 0.06)], 0.09)
        z = FRAME - 0.09
        b = lambda pts, w, zz=z: beam(m, [(x, y, zz) for x, y in pts], w * STRONG, 0.18, rng, oak(rng), lod)
        xs = [(-HALF, hole[0]), (hole[1], HALF)] if kind == "door" else [(-HALF, HALF)]
        for a, c in xs:
            beam(
                m,
                [(a, 0.13, z + 0.012), ((a + c) / 2, 0.135, z + 0.016), (c, 0.13, z + 0.012)],
                0.22 * STRONG,
                0.20,
                rng,
                oak(rng),
                lod,
                ends=kind == "door",
            )
        beam(m, [(-HALF, top, z), (0, top + 0.005, z + 0.004), (HALF, top, z)], TOP, 0.19, rng, oak(rng), lod, ends=False)
        if kind == "a":  # a post in the middle, two bent braces that hold up the beam, a rail between
            b([(0.02, 0.24), (-0.015, H / 2), (0.01, up)], 0.17)
            b(lines([(-0.97, 1.30), (-0.80, 1.86), (-0.42, 2.28), (-0.30, 2.42)]), 0.13, z - 0.02)
            b(lines([(0.97, 1.42), (0.83, 1.90), (0.48, 2.27), (0.34, 2.42)]), 0.125, z - 0.02)
            b(lines([(-0.99, 0.80), (-0.50, 0.81), (-0.07, 0.80)]), 0.12, z - 0.02)
        elif kind == "b":  # one grown crook from foot to beam, a rail
            b(lines([(-0.94, 0.20), (-0.52, 0.78), (0.18, 1.42), (0.62, 1.98), (0.76, 2.44)]), 0.17)
            b(lines([(-0.98, 1.36), (-0.45, 1.38), (0.14, 1.375)]), 0.12, z - 0.02)
            b(lines([(0.20, 0.96), (0.62, 0.95), (0.98, 0.97)]), 0.12, z - 0.02)
            b(lines([(-0.40, 2.42), (-0.41, 1.90), (-0.40, 1.42)]), 0.11, z - 0.02)
        elif kind == "window":
            w = hole[1] + 0.115
            b([(-w, 0.24), (-w + 0.014, H / 2), (-w, up)], 0.15)
            b([(w, 0.24), (w - 0.018, H / 2), (w - 0.004, up)], 0.15)
            b([(-w + 0.07, hole[2] - 0.10), (w - 0.07, hole[2] - 0.10)], 0.13)
            b([(-w + 0.07, hole[3] + 0.09), (w - 0.07, hole[3] + 0.09)], 0.13)
            b([(0.02, hole[3] + 0.16), (-0.01, (hole[3] + up) / 2), (0.01, up)], 0.13, z - 0.02)
            for s, k in ((-1, 0.0), (1, 0.04)):
                b([(s * (w - 0.08), 0.26), (s * w * 0.55, 0.62 + k), (s * 0.10, hole[2] - 0.17)], 0.11, z - 0.02)
        elif kind == "door":
            w = hole[1] + 0.09
            b([(-w, 0.0), (-w + 0.01, H / 2), (-w, up)], 0.15)
            b([(w, 0.0), (w + 0.005, H / 2.2), (w, up)], 0.15)
            b([(-w + 0.06, hole[3] + 0.08), (w - 0.06, hole[3] + 0.08)], 0.14)
        for x in (-HALF / 2, HALF / 2):  # the joists of the floor look out below
            block(
                m,
                box8(x - 0.075 * STRONG, x + 0.075 * STRONG, -0.20 * STRONG, -0.02, 0.0, 0.375 + rng.uniform(0, 0.03)),
                rng,
                oak(rng, OAK_DARK),
                lod,
                bevel=0.018,
                rough=0.004,
                div=0.4,
                mat="oak",
            )

    return make


def post(m, lod, rng):
    if lod == 2:
        return box(m, -0.12, 0.12, 0, H, 0, FRAME + 0.025, OAK, "oak", skip=((2, 0), (1, 0), (1, 1)))
    beam(
        m,
        [(0.006, 0.0, 0.225), (-0.008, H * 0.46, 0.222), (0.004, H, 0.225)],
        0.235 * STRONG,
        0.20,
        rng,
        oak(rng),
        lod,
        wave=0.009,
        taper=[1.04, 0.98, 0.97, 1.0, 1.10],
    )


def post_corner(m, lod, rng):
    e = FRAME + 0.035
    if lod == 2:
        box(
            m, -0.02, e, 0, H, -0.02, e, OAK, "oak", skip=((1, 1),)
        )  # with its inner sides: it stands before the wall, one looks past its edge
        return
    c = e - 0.16
    beam(
        m,
        [(c, 0.0, c), (c - 0.004, H / 2, c + 0.004), (c, H, c)],
        0.32,
        0.32,
        rng,
        oak(rng),
        lod,
        wave=0.010,
        edge=0.024,
        taper=[1.02, 0.97, 0.97, 1.0, 1.05],
    )
    for q in (box8(c - 0.11, c + 0.11, -0.24, -0.01, 0.0, e + 0.085), box8(0.0, e + 0.085, -0.24, -0.012, c - 0.11, c + 0.11)):
        block(m, q, rng, oak(rng, OAK_DARK), lod, bevel=0.02, rough=0.004, div=0.4, mat="oak")


PAIR = MEASURE["pair"]  # so far from the middle stand the two windows beside a chimney


def gable(cells, hole=None, pair=False):
    a = cells * HALF + FRAME  # half its width at the bottom, and its height

    def make(m, lod, rng):
        q = [(-a, 0), (a, 0), (0, a)]
        cuts = tuple((hole[0] + s * PAIR, hole[1] + s * PAIR, *hole[2:]) for s in (-1, 1)) if pair else hole
        if lod == 2:
            q = [(-a, -0.12), (a, -0.12), *q[1:], q[0]]  # over the edge of the wall below: a house bends, and the sky would shine through
            p, f = fill(with_hole(q, cuts), 0)
            m.add(np.stack([p[:, 0], p[:, 1], np.full(len(p), OUT + 0.03)], 1), np.tile([0, 0, 1.0], (len(p), 1)), p, CLAY, f, "plaster")
        else:
            sheet(m, with_hole(q, cuts), rng, CLAY, OUT - 0.005, 0.22 if lod == 0 else 0.55, 0.012, seed=int(rng.integers(90)), kind=WASH)
            inside(m, lod, with_hole(q, cuts), THIN, rng, hole=(cuts[0][0], cuts[1][1], *hole[2:]) if pair else hole)
        for o in cuts if pair else [hole] if hole else []:
            reveal(m, o, THIN, OUT, LIME * 0.85, floor=True)
        if lod == 2:
            return
        z = FRAME - 0.09
        b = lambda pts, w, h=0.18, c=OAK, zz=z, **k: beam(m, [(x, y, zz) for x, y in pts], w * STRONG, h, rng, oak(rng, c), lod, **k)
        b([(-a + 0.25, 0.14), (0, 0.16), (a - 0.25, 0.14)], 0.24, 0.22, zz=z + 0.012)
        for s in (-1, 1):  # the blades: grown crooked, they carry the roof
            b([(s * (a - 0.18), 0.02), (s * a * 0.54, a * 0.385), (s * 0.02, a - 0.22)], 0.23, 0.20, zz=z + 0.004)
        if a < 3.5:  # a small one has room for a post and four braces
            b([(0.0, 0.28), (0.02, a * 0.45), (0.0, a - 0.26)], 0.17)
            for s, k in ((-1, 0.0), (1, 0.10)):
                b([(s * 0.10, a * 0.62 + k), (s * a * 0.24, a * 0.52 + k), (s * a * 0.40, a * 0.44)], 0.13, zz=z - 0.012)
                b([(s * 0.10, a * 0.42), (s * a * 0.30, a * 0.27 + k), (s * a * 0.50, 0.28)], 0.13, zz=z - 0.012)
            return
        edge = lambda x: a - abs(x) - 0.26  # how high a post at x can go
        tie_ = WINDOW[3] + 0.11  # the collar: just over the window, at the same height without one
        long = a - tie_ - 0.14
        b([(-long, tie_), (0, tie_ + 0.03), (long, tie_)], 0.18, zz=z + 0.004)
        b([(0.0, tie_ + 0.10), (0.015, (tie_ + a) / 2), (0.0, a - 0.26)], 0.17)
        if a - tie_ > 1.9:  # room for braces above it
            for s, k in ((-1, 0.0), (1, 0.05)):
                b([(s * 0.10, a - 1.25 - k), (s * 0.42, tie_ + 0.62), (s * 0.95, tie_ + 0.10)], 0.13, zz=z - 0.012)
        w = WINDOW[1] + 0.115
        if pair:
            for s in (-1, 1):
                for u in (-w, w):
                    b([(s * PAIR + u, 0.28), (s * PAIR + u * 0.98, 1.4), (s * PAIR + u, tie_ - 0.08)], 0.15)
                b([(s * PAIR - w + 0.07, hole[2] - 0.10), (s * PAIR + w - 0.07, hole[2] - 0.10)], 0.13)
                b([(s * (PAIR + w - 0.10), 0.30), (s * PAIR, 0.55), (s * (PAIR - w + 0.12), hole[2] - 0.17)], 0.11, zz=z - 0.012)
        elif hole:
            for s in (-1, 1):
                b([(s * w, 0.28), (s * (w - 0.015), 1.4), (s * w, tie_ - 0.08)], 0.15)
            b([(-w + 0.07, hole[2] - 0.10), (w - 0.07, hole[2] - 0.10)], 0.13)
            b([(-w + 0.10, 0.30), (-0.32, 0.58), (-0.05, hole[2] - 0.17)], 0.11, zz=z - 0.012)
            b([(w - 0.10, 0.30), (0.30, 0.62), (0.08, hole[2] - 0.17)], 0.11, zz=z - 0.012)
        else:
            b([(0.0, 0.28), (0.02, 1.4), (0.0, tie_ - 0.08)], 0.17)
            for s, k in ((-1, 0.0), (1, 0.12)):
                b([(s * 0.10, 1.25 + k), (s * 0.72, 1.62 + k), (s * 1.12, tie_ - 0.09)], 0.13, zz=z - 0.012)
                b([(s * 0.10, 0.95), (s * 0.70, 0.93), (s * (a * 0.49), 0.95)], 0.12, zz=z - 0.016)
        x, x0 = (a * 0.62, PAIR + w + 0.08) if pair else (a * 0.51, w + 0.08 if hole else 0.10)
        while edge(x) > 0.75:  # posts out to the eaves, and between them what stands aslant
            t = min(edge(x), tie_ - 0.08)
            for s in (-1, 1):
                b([(s * x, 0.28), (s * (x + 0.02), t * 0.5), (s * (x - 0.01), t)], 0.16)
                if x - x0 > 0.75 and hole:
                    b([(s * (x0 + 0.02), 0.32), (s * (x0 + 0.42 * (x - x0)), 1.05), (s * (x - 0.09), 1.42)], 0.12, zz=z - 0.012)
            x0, x = x + 0.08, x + 1.30
        for s in (-1, 1):  # the last strut under the eaves
            e = min(x0 + 0.95, a - 0.62)
            if e - x0 > 0.3:
                b([(s * x0, min(edge(x0), 1.25)), (s * (x0 + 0.55 * (e - x0)), 0.72), (s * e, 0.30)], 0.13, zz=z - 0.012)

    return make


# ---------- doors, windows ----------
def iron(m, pts, w, t, lod, rng):
    beam(m, pts, w, t, rng, IRONC, lod, edge=0.004, wave=0.002, step=0.3, mat="iron")


def panes(m, z, mat, x0, x1, y0, y1, uv=(0.0, 1.0, 0.0, 1.0)):
    a, b, c, d = uv
    quad(m, [(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)], WHITE, mat, GLASS, uv=[(a, c), (b, c), (b, d), (a, d)])
    z -= 0.012
    quad(m, [(x1, y0, z), (x0, y0, z), (x0, y1, z), (x1, y1, z)], WHITE, mat, GLASS, uv=[(a, c), (b, c), (b, d), (a, d)])


# ---------- roofs ----------
LEAN = (
    "lean",
    HALF + 0.15,
    0.5,
)  # instead of a: the roof of a shed, one cell deep. Its height at the wall of the house, and how much it falls in a metre


def under(d, a):  # height of the underside, d from the ridge line; it swings out a little at the eaves
    if isinstance(a, tuple):
        return a[1] - a[2] * np.asarray(d)
    u = np.maximum(d - (a - 0.6), 0)
    return a - d + 0.16 * u * u


def slope_at(d, a):
    if isinstance(a, tuple):
        return np.full(np.shape(d), -a[2])
    return -1 + 0.32 * np.maximum(d - (a - 0.6), 0)


def on_roof(x, d, h, a):  # a place h over the underside
    k = slope_at(d, a)
    n = np.stack([np.zeros_like(k), 1 / np.sqrt(1 + k * k), -k / np.sqrt(1 + k * k)], -1)
    return np.stack([x, under(d, a), d], -1) + n * np.reshape(h, (-1, 1)), n


def ceiling(m, rng, a, u0, u1, q0, q1, cols):  # the boards between the rafters, limewashed: they give back the light of the few windows
    at = np.concatenate([[q0], q0 + np.cumsum(fit([0.21, 0.17, 0.24, 0.19, 0.22], q1 - q0))])
    x = np.linspace(u0, u1, cols + 1)
    i = np.arange(cols)
    f = np.concatenate([np.stack([i, i + 1, i + cols + 2], 1), np.stack([i, i + cols + 2, i + cols + 1], 1)])

    def strip(d0, d1, h, c, off):
        U, D = np.tile(x, 2), np.repeat([d0, d1], cols + 1)
        P, n = on_roof(U, D, np.full(len(U), h), a)
        m.add(P, -n, np.stack([U + off, D * 1.41 + off * 0.37], 1), c, f, "oak")

    for d0, d1 in zip(at, at[1:]):
        c = (
            LIMED
            * rng.uniform(0.86, 1.06)
            * (
                1
                + 0.09
                * noise3(
                    np.stack([np.tile(x, 2) * 1.7, np.repeat([d0, d1], cols + 1) * 2.3, np.full(2 * cols + 2, rng.uniform(0, 9))], 1), 31
                )[:, None]
            )
        )
        strip(d0, d1, -0.018, c, rng.uniform(0, 9))
        if d1 < q1 - 0.01:
            strip(d1 - 0.004, d1 + 0.004, -0.0225, OAK_DARK * 0.45, 0.0)  # the crack


def carcass(m, lod, rng, a, x0, x1, rafters, eave, gap=None):  # boards and rafters from below
    if (
        lod < 2 and not isinstance(a, tuple) and rafters
    ):  # a board on the wall between the rafters: no wind and no sky comes in under the eaves
        z, top = a - FRAME - 0.035, FRAME + 0.05
        c = oak(rng, OAK_DARK) * 0.85
        quad(m, [(x1, -0.03, z), (x0, -0.03, z), (x0, top, z), (x1, top, z)], c, "oak")
        quad(m, [(x0, -0.03, z + 0.03), (x1, -0.03, z + 0.03), (x1, top, z + 0.03), (x0, top, z + 0.03)], c * 0.8, "oak")
    if lod == 2:  # from afar one sees the boards only at the eaves and the gables
        fields = [(x0, x1, 0.0 if x1 - x0 < 1 else a - 0.6, a - 0.3), (x0, x1, a - 0.3, eave)]
    elif gap:  # round the opening for a dormer
        g0, g1, g2, g3 = gap
        fields = [(x0, x1, 0.0, g2), (x0, g0, g2, g3), (g1, x1, g2, g3), (x0, x1, g3, a - 0.6)]
        o, i = 0.10, 0.08  # dark oak strips reach from behind the frame of the dormer to under the rafters: no sky, no pale line
        for u0, u1, d0, d1 in (
            (g0 - o, g1 + o, g2 - o, g2 + i),
            (g0 - o, g1 + o, g3 - i, g3 + o),
            (g0 - o, g0 + i, g2 - o, g3 + o),
            (g1 - i, g1 + o, g2 - o, g3 + o),
        ):
            P, n = on_roof(np.array([u0, u1, u1, u0]), np.array([d0, d0, d1, d1]), np.full(4, -0.026), a)
            m.add(P, -n, np.array([[u0, d0], [u1, d0], [u1, d1], [u0, d1]]), OAK_DARK * 0.8, np.array([[0, 1, 2], [0, 2, 3]]), "oak")
        for u, d in ((g1 + 0.02, (g2 - o, g3 + o)), (g0 - 0.02, (g3 + o, g2 - o))):  # and stand up at the cut edge of the slates
            P, _ = on_roof(np.full(4, u), np.array([d[0], d[1], d[1], d[0]]), np.array([-0.028, -0.028, 0.030, 0.030]), a)
            quad(m, P, OAK_DARK * 0.8, "oak")
        if g3 < 3:  # and a dark board behind the sill of the low dormer: its casement leaves a crack, as wide as a finger in one place
            z = g3 + 0.041
            quad(m, [(0.38, 1.30, z), (-0.38, 1.30, z), (-0.38, 1.69, z), (0.38, 1.69, z)], OAK_DARK * 0.8, "oak")
        else:  # a trim board below the sill of the tall one: its frame has three holes there
            block(m, box8(-0.64, 0.64, 1.325, 1.515, g3 - 0.100, g3 - 0.070), rng, oak(rng, OAK_DARK), lod, mat="oak")
    else:
        fields = [(x0, x1, 0.0, a - 0.6)]
    fields += [(x0, x1, a - 0.6, a - 0.1), (x0, x1, a - 0.1, eave)] if lod < 2 else []
    for u0, u1, q0, q1 in fields:  # in small fields: a house sags (kit.gd, Bend), and the slates would come through large ones
        if q1 <= q0:
            continue
        rows, cols = (max(1, round((q1 - q0) / 0.62)), max(1, round((u1 - u0) / 0.8))) if lod < 2 else (1, 1)
        U, D = [v.ravel() for v in np.meshgrid(np.linspace(u0, u1, cols + 1), np.linspace(q0, q1, rows + 1))]
        P, n = on_roof(U, D, np.full(len(U), -0.018 if lod < 2 else 0.0), a)  # or a corner of a slate would show between the boards
        if lod < 2 and q1 < a - 0.05:
            ceiling(m, rng, a, u0, u1, q0, q1, cols)
            continue
        i = (np.arange(rows)[:, None] * (cols + 1) + np.arange(cols)).ravel()
        f = np.concatenate([np.stack([i, i + 1, i + cols + 2], 1), np.stack([i, i + cols + 2, i + cols + 1], 1)])
        m.add(P, -n, np.stack([U, D * 1.41], 1), OAK_PALE * 0.98, f, "oak")
    if lod < 2:
        for x in rafters:
            q = np.array([0.0, a * 0.55, a - 0.5, a, eave - 0.10])
            P, _ = on_roof(np.full(5, x), q, np.full(5, -0.018 - 0.075 * STRONG), a)
            beam(
                m,
                P + np.stack([rng.uniform(-0.012, 0.012, 5), np.zeros(5), np.zeros(5)], 1),
                0.13 * STRONG,
                0.15 * STRONG,
                rng,
                oak(rng, OAK_OLD),
                lod,
                up=(0, 1, 0),
                step=0.6,
            )


def blade_board(m, lod, rng, a, x, eave):  # the grown timber along the gable
    d = np.array([0.02, a * 0.5, a - 0.35, eave - 0.04])
    P, _ = on_roof(np.full(4, x), d, np.full(4, -0.085), a)
    if lod == 2:
        d = np.array([0.0, a - 0.5, eave])
        A, _ = on_roof(np.full(3, x), d, np.full(3, -0.20), a)
        B, _ = on_roof(np.full(3, x), d, np.full(3, 0.06), a)
        for i in (0, 1):
            quad(m, [A[i + 1], A[i], B[i], B[i + 1]] if x > 0 else [A[i], A[i + 1], B[i + 1], B[i]], OAK, "oak")
        return
    beam(m, P, 0.10, 0.24 * STRONG, rng, oak(rng, OAK_OLD), lod, up=(0, 1, 0), wave=0.012, edge=0.018, taper=[0.9, 1.0, 1.05, 1.0, 1.1])
    for q in (0.0, a * 0.36, a * 0.70) if a > 4.5 else (0.0, a * 0.52):  # purlins look out below the roof
        p, _ = on_roof(np.zeros(1), np.array([q]), np.array([-0.22 if q else -0.26]), a)
        block(
            m,
            box8(0.0, x + 0.10, p[0, 1] - 0.115, p[0, 1] + 0.10, max(q - 0.11, 0) if q else 0.0, q + 0.11),
            rng,
            oak(rng, OAK_DARK),
            lod,
            bevel=0.02,
            rough=0.005,
            div=0.4,
            mat="oak",
            skip=((2, 0),) if not q else (),
        )


@own_luck
def slate_tile(m, lod, rng, a, x0, x1, d0, d1, h0, h1, thick, c, below=False):
    """one split slab. d1: its lower edge, that is the one seen; h: over the underside, at both ends"""
    if lod == 0:
        n = max(2, int(round((x1 - x0) / 0.13)))
        xs = np.linspace(x0, x1, n + 1)
        low = d1 + rng.uniform(-0.022, 0.012, n + 1)
        low[[0, -1]] -= rng.uniform(0.0, 0.05, 2) ** 1.0
        q = np.concatenate([np.stack([xs, low], 1), [[x1 - rng.uniform(0, 0.015), d0], [x0 + rng.uniform(0, 0.015), d0]]])
    else:
        q = np.array([[x0, d1], [x1, d1], [x1, d0], [x0, d0]])
    e = 0.011
    lo = len(q) - 2  # points of the lower edge
    lift = lambda d: h1 + (h0 - h1) * (d1 - d) / max(d1 - d0, 1e-6)
    tl = rng.uniform(-0.010, 0.010)
    mid = (x0 + x1) / 2
    hh = lift(q[:, 1]) + (q[:, 0] - mid) * tl * 2
    qi = q.copy()
    qi[:lo, 1] -= e
    qi[[0, -1], 0] += e
    qi[[lo - 1, lo], 0] -= e
    T, n0 = on_roof(qi[:, 0], qi[:, 1], hh + thick, a)
    E, _ = on_roof(q[:, 0], q[:, 1], hh + thick - e * 0.9, a)
    B, _ = on_roof(q[:, 0], q[:, 1], hh - 0.004, a)
    s = np.array([0, d1 - d0])
    N = unit(n0 + np.array([tl, 0, 0]))
    off, fl = rng.uniform(0, 9, 2), rng.choice([-1, 1])
    uv = lambda p: np.stack([p[:, 1] * fl, p[:, 0]], 1) + off
    k = len(q)
    if lod == 0:  # a hollow and a hump, as a split face has them
        cm = q.mean(0)
        C, nc = on_roof(cm[None, 0], cm[None, 1], np.array([lift(cm[1]) + thick + rng.uniform(-0.002, 0.007)]), a)
        i = np.arange(k)
        m.add(
            np.concatenate([T, C]),
            np.concatenate([unit(N + (T - C) * 0.25), nc]),
            np.concatenate([uv(qi), uv(cm[None])]),
            np.concatenate([np.clip(np.where((i < lo)[:, None], worn(c, 0.5), c * 0.86), 0, 1), c[None]]),
            np.stack([i, (i + 1) % k, np.full(k, k)], 1),
        )
    else:
        i = np.arange(1, k - 1)
        m.add(T, N, uv(qi), c, np.stack([0 * i, i, i + 1], 1))
    # the edge one sees: lower side and both ends
    i = np.arange(k)[np.arange(k) != lo]
    j = (i + 1) % k
    o = np.zeros((k, 3))
    o[:lo] += [0, -0.55, 0.83]
    o[[0, -1]] += [-1, 0, 0]
    o[[lo - 1, lo]] += [1, 0, 0]
    o = unit(o)
    if lod == 0:
        m.add(
            np.concatenate([T, E]),
            np.concatenate([unit(N + o * 0.6), unit(o + N * 0.5)]),
            np.concatenate([uv(qi), uv(q) + 0.02]),
            worn(c, 1.0),
            np.concatenate([np.stack([i, j, k + j], 1), np.stack([i, k + j, k + i], 1)]),
        )
    m.add(
        np.concatenate([E, B]),
        np.concatenate([o, o]),
        np.concatenate([uv(q), uv(q) + 0.05]),
        np.repeat([c * 0.95, c * 0.62], k, 0),
        np.concatenate([np.stack([i, j, k + j], 1), np.stack([i, k + j, k + i], 1)]),
    )

    if below:  # it stands out over the edge: from there one sees its underside
        i = np.arange(1, k - 1)
        m.add(B, -N, uv(q), c * 0.62, np.stack([0 * i, i + 1, i], 1))


def slate_courses(a, eave):  # lower edges of the courses, from eaves to ridge: large ones below
    d, k = [eave], 0
    while d[-1] > 0.24:
        d.append(d[-1] - max(0.40 - 0.16 * k / 12, 0.24))
        k += 1
    if d[-1] < 0.10:  # hardly there: the ridge covers it
        d.pop()
    return d


DORMER_A = max(MEASURE["roofs"]["slate"]) * HALF + FRAME  # it sits on the widest roof


DORMER_UP = (1.44, 2.46)  # its window: from, to, over the floor below the roof


TURF = max(MEASURE["roofs"]["turf"])
BACK_IN = DORMER_A - TURF * HALF - FRAME  # on the turf roof the same dormer stands so much nearer to the ridge line


def slate_c(rng):
    c = [GRAY, DARK, WARM, PALE][rng.choice(4, p=[0.46, 0.24, 0.20, 0.10])]
    return np.clip(c * rng.uniform(0.80, 1.06), 0, 1)


DORMER = (
    -0.72,
    0.72,
    DORMER_A - DORMER_UP[1] - 0.10,
    DORMER_A - DORMER_UP[0] + 0.10,
)  # the opening below a dormer: x, distance from the ridge line
LOW_DORMER = (*DORMER[:2], DORMER[2] - BACK_IN, DORMER[3] - BACK_IN)


def roof_slate(cells, part, gap=None):
    a = cells * HALF + FRAME
    eave = a + 0.50

    def make(m, lod, rng):
        x0, x1 = (-HALF, HALF) if part in "ab" else (0.0, 0.55)
        r = HALF / 2
        carcass(
            m,
            lod,
            rng,
            a,
            x0,
            x1 - (0.05 if part == "end" and lod < 2 else 0),
            ((gap[0] - 0.14, gap[1] + 0.14) if gap else (-r, r)) if part in "ab" else (),
            eave - 0.05,
            gap,
        )
        if part == "end":
            blade_board(m, lod, rng, a, 0.47, eave)
        if lod == 2:
            d = np.array([0.0, a - 0.6, a, eave])
            P0, n = on_roof(np.full(4, x0), d, np.full(4, 0.10), a)
            P1, _ = on_roof(np.full(4, x1), d, np.full(4, 0.10), a)
            for i in range(3):
                quad(m, [P0[i + 1], P1[i + 1], P1[i], P0[i]], GRAY)
            Q0, _ = on_roof(np.full(4, x0), d, np.full(4, 0.0), a)
            Q1, _ = on_roof(np.full(4, x1), d, np.full(4, 0.0), a)
            quad(m, [Q0[3], Q1[3], P1[3], P0[3]], GRAY)
            if part == "end":
                for i in range(3):
                    quad(m, [Q1[i + 1], Q1[i], P1[i], P1[i + 1]], GRAY)
            return
        # a dark sheet below the slates, seen only from above: when the rooms are not drawn, the sky would shine through the joints
        g = gap or (x1, x1, 0.6, 0.6)
        for u0, u1, d0, d1 in ((x0, x1, 0.0, g[2]), (x0, g[0], g[2], g[3]), (g[1], x1, g[2], g[3]), (x0, x1, g[3], eave - 0.06)):
            if u1 - u0 < 0.01:
                continue
            many = max(1, round((d1 - d0) / 0.62))  # in small fields, as the boards: the house sags
            D = np.repeat(np.linspace(d0, d1, many + 1), 2)
            P, n = on_roof(
                np.tile([u0, u1], many + 1), D, np.full(len(D), 0.016), a
            )  # higher, and not of oak: what lies lower belongs to the rooms (kit_list.py)
            i = np.arange(many) * 2
            f = np.concatenate([np.stack([i, i + 3, i + 1], 1), np.stack([i, i + 2, i + 3], 1)])
            m.add(P, n, np.stack([np.tile([u0, u1], many + 1), D * 1.41], 1), OAK_DARK * 0.5, f, "slate")
        ds = slate_courses(a, eave)
        tooth = lambda k: (
            0.17 * (hashf(k, 3, 1, 5) - 0.5) + (0.12 if k % 2 else -0.12)
        )  # as in the walls: every course ends at the same place on every piece
        for k, d in enumerate(ds):
            small = 0.016 * min(k, 12)
            up_ = max(d - (0.68 - small), 0.0)
            c0, c1 = x0 + tooth(k), x1 + (tooth(k) if part != "end" else 0)
            if part == "end" and c1 - c0 > 0.62:
                cuts = [c0, (c0 + c1) / 2 + rng.uniform(-0.06, 0.06), c1]
            elif part == "end":
                cuts = [c0, c1]
            else:
                cuts = [c0]
                w = 0.52 - small
                while c1 - cuts[-1] > w * 1.45:
                    cuts.append(cuts[-1] + w * rng.uniform(0.62, 1.35))
                cuts.append(c1)
            if gap and d > gap[2]:
                if d < gap[3] + 0.04:
                    cuts = sorted([c for c in cuts if not gap[0] - 0.12 < c < gap[1] + 0.12] + list(gap[:2]))
                else:
                    up_ = max(up_, gap[3])
            for p, q in zip(cuts, cuts[1:]):
                if gap and gap[2] < d < gap[3] + 0.04 and p >= gap[0] and q <= gap[1]:
                    continue
                th = rng.uniform(0.030, 0.052)
                e1 = q + (rng.uniform(-0.02, 0.02) if part == "end" and q == c1 else -0.003)
                slate_tile(
                    m,
                    lod,
                    rng,
                    a,
                    p + 0.003,
                    e1,
                    up_,
                    min(d + rng.uniform(-0.025, 0.025), gap[2] - 0.03 if gap and d <= gap[2] else d + 1),
                    0.012,
                    0.062 + rng.uniform(0, 0.016),
                    th,
                    slate_c(rng),
                    below=k == 0 or part == "end",
                )

    return make


def ridge_slate(end=False):  # origin: ridge line at the top of the wall + a (house.gd adds that)
    def make(m, lod, rng):
        x0, x1 = (0.0, 0.58) if end else (-HALF, HALF)
        w = 0.36
        if lod == 2:
            for s in (-1, 1):
                q = [(x0, 0.165, 0), (x1, 0.165, 0), (x1, 0.165 - w * 0.68, s * w * 0.75), (x0, 0.165 - w * 0.68, s * w * 0.75)]
                quad(m, q if s == -1 else [q[3], q[2], q[1], q[0]], GRAY)
            return
        n = max(round((x1 - x0) / 0.62), 1)
        cuts = [x0 + (x1 - x0) * k / n + (rng.uniform(-0.07, 0.07) if 0 < k < n else 0) for k in range(n + 1)]
        for p, q in zip(cuts, cuts[1:]):
            for s in (-1, 1):
                t = 0.040 + rng.uniform(0, 0.012)
                C = box8(p - 0.03 if p > x0 else p, q, 0, t, 0 if s == 1 else -w, w if s == 1 else 0) + rng.uniform(
                    -0.008, 0.008, (2, 2, 2, 3)
                ) * [0, 0.6, 1]
                C[..., 1] += (C[..., 0] - p) * -0.02
                since = len(m.parts)
                block(m, C, rng, slate_c(rng), lod, bevel=0.014, rough=0.010, div=0.16)
                m.turn(about("x", 41 * s), (0, 0.155, -0.012 * s), since)

    return make


SODH = 0.20


def between(x, d, seed, k=1.0):
    """something of its own in the middle of a piece, nothing at its joints"""
    w = np.clip(HALF - np.abs(np.asarray(x)), 0, 0.5) * 2 if seed else 0 * np.asarray(x)
    return w * noise3(
        np.stack([np.asarray(x) * 1.6 * k + seed * 9.1, np.asarray(d) * 1.3 * k, 0 * np.asarray(d) + seed], -1).reshape(-1, 3), 61
    ).reshape(np.shape(d))


def sod_top(x, d, a, seed=0):
    """the skin of the turf: its humps repeat with every cell, so any piece meets any other"""
    u = np.pi * (np.asarray(x) / HALF + (0 if seed else 1))  # an end begins where its neighbour stops
    e = np.stack([np.cos(u) * 0.9 * HALF, d * 1.25, np.sin(u) * 0.9 * HALF], -1)
    f = np.stack([np.cos(u) * 1.9 * HALF + 7, d * 3.1, np.sin(u) * 1.9 * HALF], -1)
    hump = 0.026 * noise3(e.reshape(-1, 3), 41) + 0.016 * noise3(f.reshape(-1, 3), 42)
    soft = np.sqrt(d * d + 0.30**2) - 0.12 * np.exp(-((d / 0.5) ** 2))
    k = np.maximum(soft - (a - 0.6), 0)
    y = a - soft + 0.16 * k * k + (SODH + hump.reshape(np.shape(d)) + 0.055 * between(x, d, seed)) * 1.38
    return np.stack([x, y, d], -1)


def sod(m, lod, rng, a, x0, x1, eave, end=False, seed=0, gap=None):
    nx, nd = {0: (14, round(6 * a)), 1: (5, round(2.4 * a)), 2: (1, 4)}[lod]
    if end:
        nx = {0: 4, 1: 2, 2: 1}[lod]
    xs, ds = np.linspace(x0, x1, nx + 1), np.concatenate([[0], np.linspace(0.18, eave, nd)])
    if gap:  # lines of the net run along the opening for the dormer
        xs = np.unique(np.r_[xs[[0, -1]], xs[np.abs(xs[:, None] - gap[:2]).min(1) > 0.06], gap[:2]])
        plain, ds = ds, np.unique(np.r_[ds, gap[2:]])
        nx, nd = len(xs) - 1, len(ds) - 1
    X, D = np.meshgrid(xs, ds, indexing="ij")
    P = sod_top(X, D, a, seed)
    if gap:  # the piece beside it has no such lines: on the edge the new corners lie straight between the old ones, or a crack opens
        for i in (0, -1):
            P[i] = np.stack([np.interp(ds, plain, v) for v in sod_top(np.full(len(plain), xs[i]), plain, a, seed).T], 1)
    e = 0.03
    n = unit(np.cross(sod_top(X, D + e, a) - sod_top(X, np.maximum(D - e, -1), a), sod_top(X + e, D, a) - sod_top(X - e, D, a)))
    W = nd + 1
    # the edges are round: the turf hangs over
    if end:
        P[-1] -= np.array([0.02, 0.05, 0.0])
        n[-1] = unit(n[-1] + [0.9, 0, 0])
    P[:, -1, 1] -= 0.05
    turn = np.pi * (xs / HALF + (1 if end else 0))
    torn = noise3(np.stack([np.cos(turn) * 3.1, np.sin(turn) * 3.1, 0 * xs], 1), 91)
    P[:, -1] += np.stack([0 * torn, -0.02 * torn, 0.035 * torn], 1)
    n[:, -1] = unit(n[:, -1] + [0, 0, 0.9])
    i, j = [v.ravel() for v in np.meshgrid(np.arange(nx), np.arange(nd), indexing="ij")]
    if gap:
        on = ~((xs[i] >= gap[0] - 1e-6) & (xs[i + 1] <= gap[1] + 1e-6) & (ds[j] >= gap[2] - 1e-6) & (ds[j + 1] <= gap[3] + 1e-6))
        i, j = i[on], j[on]
    f = np.concatenate(
        [np.stack([i * W + j, i * W + j + 1, (i + 1) * W + j + 1], 1), np.stack([i * W + j, (i + 1) * W + j + 1, (i + 1) * W + j], 1)]
    )
    m.add(P, n, np.stack([X, D * 1.41], -1), WHITE, f, "sod", SOD)

    if gap:  # behind the upper edge of the opening, further in only at its corners, or the sky shines through beside the dormer. More would be seen from the loft (town --check 1)
        g0, g1, g2 = gap[:3]
        for u0, u1, d1 in ((g0 - 0.12, g1 + 0.12, g2), (g0 - 0.12, g0 + 0.20, g2 + 0.26), (g1 - 0.20, g1 + 0.12, g2 + 0.26)):
            d0 = g2 - 0.12
            B = sod_top(np.array([u0, u1, u1, u0]), np.array([d0, d0, d1, d1]), a) - [0, 0.07, 0]
            quad(m, B[::-1], WHITE * 0.75, "sod", SOD)

    def skirt(Q, o):  # the cut side: dark earth and roots
        k = len(Q)
        B, _ = on_roof(Q[:, 0], Q[:, 2], np.full(k, 0.03), a)
        B = B - o * 0.05
        i = np.arange(k - 1)
        L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(Q, axis=0), axis=1))])
        m.add(
            np.concatenate([Q, B]),
            np.concatenate([np.tile(unit(o + np.array([0, 0.4, 0])), (k, 1)), np.tile(o, (k, 1))]),
            np.concatenate([np.stack([L, 0 * L], 1), np.stack([L, 0 * L + 0.2], 1)]),
            np.repeat([WHITE * 0.75, WHITE * 0.38], k, 0),
            np.concatenate([np.stack([i, i + 1, k + i + 1], 1), np.stack([i, k + i + 1, k + i], 1)]),
            "sod",
            SOD,
        )

    skirt(P[:, -1], np.array([0, 0, 1.0]))
    if end:
        skirt(P[-1], np.array([1.0, 0, 0]))


BLADES = {}  # name of the piece -> the grass on it, per level


def blades(name, a, x0, x1, eave, end=False, seed=0, gap=None):
    for lod, many, wide in ((0, 210, 0.0125), (1, 62, 0.026), (2, 13, 0.075)):
        rng = np.random.default_rng(700 + lod)
        n = int(many * (x1 - x0) * (eave + 0.05) * 1.41)
        x, d = rng.uniform(x0 + 0.01, x1 - 0.01, n), rng.uniform(0.0, eave + 0.02, n)
        r0 = int(n * 0.10)  # some hang over the edge
        d[:r0] = eave - rng.uniform(0, 0.05, r0)
        if gap:  # none in the dormer and none before its window
            on = ~((x > gap[0] - 0.12) & (x < gap[1] + 0.12) & (d > gap[2] - 0.05) & (d < gap[3] + 0.42))
            x, d = x[on], d[on]
            n = len(x)
        t = 0.45 * noise3(np.stack([np.cos(np.pi * x / HALF) * 2.2, d * 2.4, np.sin(np.pi * x / HALF) * 2.2], 1), 51) + 1.1 * between(
            x, d, seed, 1.7
        )  # tufts, at the joints the same from piece to piece
        root = sod_top(x, np.minimum(d, eave), a, seed) - [0, 0.02, 0] - np.outer(np.clip((d - eave + 0.1) / 0.1, 0, 1), [0, 0.05, 0])
        nn = np.tile(unit(np.array([0, 1.0, 0.42])), (n, 1))
        rim = np.clip((d - eave + 0.16) / 0.12, 0, 1)
        ln = rng.uniform(0.20, 0.42, n) * (1 + 0.55 * t) * (1 - 0.10 * rim)
        an = rng.uniform(0, 2 * np.pi, n)
        lean = np.stack([np.cos(an) * 0.45 + 0.25, np.zeros(n), np.sin(an) * 0.35 + 0.35 + rim * 0.9], 1)
        if end:
            r2 = np.clip((x - x1 + 0.2) / 0.2, 0, 1)
            lean[:, 0] += r2 * 0.9
        g = unit(nn + lean * 0.55)
        droop = np.stack([lean[:, 0], -0.55 - rim * 1.1, lean[:, 2]], 1)
        side = unit(np.cross(g, unit(np.stack([np.cos(an * 3.7), 0 * an, np.sin(an * 3.7)], 1)) + 1e-3))
        w = wide * rng.uniform(0.7, 1.25, n)
        ts = {0: [0, 0.45, 0.8, 1], 1: [0, 0.55, 1], 2: [0, 1]}[lod]
        r = rng.random(n)
        V, N, U, F = [], [], [], []
        per = 2 * len(ts) - 1
        for i, u in enumerate(ts):
            c = root + g * (ln * u)[:, None] + droop * (ln * u * u * 0.42)[:, None]
            ww = w * (1 - u**2.2) * 0.5
            for s in (-1, 1) if u < 1 else (0,):
                V.append(c + side * (ww * s)[:, None])
                U.append(np.stack([np.full(n, u), r], 1))
                N.append(unit(nn + side * s * 0.35))
        V, N, U = np.stack(V, 1).reshape(-1, 3), np.stack(N, 1).reshape(-1, 3), np.stack(U, 1).reshape(-1, 2)
        b = (np.arange(n) * per)[:, None, None]
        k = len(ts) - 1
        tri = (
            [[2 * i, 2 * i + 1, 2 * i + 3] for i in range(k - 1)]
            + [[2 * i, 2 * i + 3, 2 * i + 2] for i in range(k - 1)]
            + [[2 * k - 2, 2 * k - 1, 2 * k]]
        )
        F = (b + np.array(tri)[None]).reshape(-1, 3)
        BLADES.setdefault(name, {})[lod] = (V, N, U, np.repeat(ln, per), F)


def roof_turf(cells, part, gap=None):
    a = cells * HALF + FRAME
    eave = a + 0.50

    def make(m, lod, rng):
        x0, x1 = (-HALF, HALF) if part in "ab" else (0.0, 0.55)
        end = part == "end"
        carcass(
            m,
            lod,
            rng,
            a,
            x0,
            x1 - (0.05 if end and lod < 2 else 0),
            ((gap[0] - 0.14, gap[1] + 0.14) if gap else (-HALF / 2, HALF / 2)) if not end else (),
            eave - 0.05,
            gap,
        )
        if end:
            blade_board(m, lod, rng, a, 0.47, eave)
        sod(m, lod, rng, a, x0, x1 - (0.10 if end else 0), eave - 0.17, end, {"a": 1, "b": 2, "end": 0}[part], gap)
        if lod == 2:
            P, _ = on_roof(
                np.array([x0, x1, x1, x0, x0, x1]),
                np.array([eave, eave, eave - 0.2, eave - 0.2, eave, eave]),
                np.array([0.075, 0.075, 0.075, 0.075, 0, 0]),
                a,
            )
            quad(m, P[:4], GRAY)
            quad(m, [P[4], P[5], P[1], P[0]], GRAY)
            if end:
                d = np.array([0.0, a - 0.5, eave])
                A, _ = on_roof(np.full(3, x1), d, np.zeros(3), a)
                B, _ = on_roof(np.full(3, x1), d, np.full(3, 0.07), a)
                C, _ = on_roof(np.full(3, x1 - 0.12), d, np.full(3, 0.07), a)
                for i in (0, 1):
                    quad(m, [A[i + 1], A[i], B[i], B[i + 1]], GRAY)
                    quad(m, [B[i + 1], B[i], C[i], C[i + 1]], GRAY)
            return
        # a row of slabs holds the turf at the eaves, along the gable as well
        wide = fit([0.38, 0.52, 0.41, 0.41, 0.28, 0.45] if part == "a" else [0.50, 0.38, 0.54, 0.58, 0.36], 2 * HALF)
        cuts = [0.0, 0.57] if end else [-HALF, *(np.cumsum(wide) - HALF)]
        for p, q in zip(cuts, cuts[1:]):
            slate_tile(
                m,
                lod,
                rng,
                a,
                p + 0.003,
                q - 0.003,
                eave - 0.46,
                eave + rng.uniform(-0.03, 0.035),
                0.004,
                0.008 + rng.uniform(0, 0.012),
                rng.uniform(0.050, 0.072),
                tint(rng),
                below=True,
            )
        if end:
            ds = [eave - 0.03]
            while ds[-1] > 0.3:
                ds.append(max(ds[-1] - rng.uniform(0.34, 0.52), 0.0))
            for p, q in zip(ds, ds[1:]):
                slate_tile(
                    m,
                    lod,
                    rng,
                    a,
                    0.30,
                    0.56 + rng.uniform(-0.02, 0.035),
                    max(q - 0.05, 0),
                    p,
                    0.004,
                    0.020,
                    rng.uniform(0.040, 0.060),
                    tint(rng),
                    below=True,
                )

    return make


def dormer(m, lod, rng, a=DORMER_A):
    """sits on a slope of the widest roof, at the same place as the roof piece under it (its opening: DORMER). A window that looks out of the slates, large enough to lean out"""
    half, y0, y1 = DORMER[1] + 0.02, *DORMER_UP  # half its width, foot of its window wall, where its own roof begins
    zf = DORMER[3]  # its front
    ridge = y1 + 0.62 * half  # of the boards inside: its ceiling is a little flatter than the slates
    W_ = (-0.44, 0.44, y0 + 0.14, y1 - 0.06)  # the opening of the window
    under_ = lambda y: a - y  # z at which the underside of the great roof has this height
    lap = 0.10  # everything of it goes on into the slates of the great roof, never through its boards
    for s in (-1, 1):  # cheeks of boards
        q = np.array(
            [
                (s * half, y0 - 0.10, zf),
                (s * half, y0 - 0.10, under_(y0 - 0.10) + lap * 0.3),
                (s * half, y1 + 0.10, under_(y1 + 0.10) + lap * 0.3),
                (s * half, y1 + 0.10, zf),
            ]
        )
        m.add(q, np.tile([s, 0, 0], (4, 1)), q[:, [2, 1]], OAK_DARK, [[0, 1, 2], [0, 2, 3]], "oak")
    if lod < 2:  # what one sees of it from the loft
        i, e = INDOORS, 0.05
        x = half - e
        back = lambda y: under_(y) - 0.08  # it begins a little below the boards of the great roof: no slit between the two
        for s in (-1, 1):
            q = [
                (s * x, y0 - 0.14, zf - 0.03),
                (s * x, y0 - 0.14, back(y0 - 0.14)),
                (s * x, y1 + 0.02, back(y1 + 0.02)),
                (s * x, y1 + 0.02, zf - 0.03),
            ]
            m.add(q, np.tile([-s, 0, 0], (4, 1)), np.array(q)[:, [2, 1]], LIME * 0.95, [[0, 1, 2], [0, 2, 3]], "plaster", i)
            q = [(s * x, y1 + 0.02, zf - 0.03), (s * x, y1 + 0.02, back(y1 + 0.02)), (0, ridge, back(ridge)), (0, ridge, zf - 0.03)]
            n = unit(np.array([-s * (ridge - y1 - 0.02), -x, 0]))
            m.add(q, np.tile(n, (4, 1)), np.array(q)[:, [2, 0]], OAK_DARK, [[0, 1, 2], [0, 2, 3]], "oak", i)
        wall = Polygon([(-x, y0 - 0.14), (x, y0 - 0.14), (x, y1 + 0.02), (0, ridge), (-x, y1 + 0.02)])
        p, f = fill(wall.difference(rect(W_[0], W_[2], W_[1], W_[3])), 0)
        m.add(np.c_[p, np.full(len(p), zf - 0.03)], np.tile([0, 0, -1.0], (len(p), 1)), p, LIME * 0.95, f, "plaster", i)
        reveal(m, W_, zf - 0.03, zf, LIME * 0.8, floor=True)
        # trimmers round the opening: they carry the cut boards and cover where cheek and boards meet
        since = len(m.parts)
        c = lambda: oak(rng, OAK_DARK)
        at = lambda x_, d, h=-0.060: on_roof(np.array([float(x_)]), np.array([float(d)]), np.array([h]), a)[0][0]
        for s in (-1, 1):
            beam(
                m,
                [at(s * (x + 0.045), DORMER[2] - 0.09), at(s * (x + 0.045), DORMER[3] + 0.09)],
                0.13,
                0.13,
                rng,
                c(),
                lod,
                up=(0, 1, 0),
                edge=0.012,
            )
            q = [(s * x, y1 + 0.03, zf - 0.08), (s * x, y1 + 0.03, back(y1 + 0.03) + 0.02)]
            beam(m, q, 0.09, 0.10, rng, c(), lod, up=(0, 1, 0), edge=0.010)
        for d in (DORMER[2] - 0.045, DORMER[3] + 0.045):
            beam(m, [at(-x - 0.10, d), at(x + 0.10, d)], 0.13, 0.13, rng, c(), lod, up=(0, 1, 1), edge=0.012)
        for x_ in (-x + 0.02, x - 0.02):
            beam(m, [(x_, y0 - 0.12, zf - 0.07), (x_, y1 + 0.02, zf - 0.07)], 0.08, 0.08, rng, c(), lod, edge=0.010)
        beam(m, [(W_[0] - 0.12, W_[2] - 0.02, zf - 0.07), (W_[1] + 0.12, W_[2] - 0.02, zf - 0.07)], 0.05, 0.16, rng, c(), lod, edge=0.010)
        for part in m.parts[since:]:
            part[3][:, 1] += i
    F = [(-half, y0 - 0.05), (half, y0 - 0.05), (half, y1 + 0.05), (0, y1 + half * 0.9), (-half, y1 + 0.05)]
    P = Polygon(F).difference(rect(W_[0], W_[2], W_[1], W_[3]))
    if lod < 2:
        sheet(m, P, rng, CLAY, zf, 0, 0.0, kind=WASH)
    else:
        sheet(m, P, rng, CLAY, zf + 0.03, 0, 0.0)
    for s in (-1, 1):
        x0, x1 = sorted((s * 0.02, s * W_[1]))
        panes(m, zf - 0.04, "lattice", x0, x1, W_[2], W_[3], (0.0, 0.62, 0.0, 1.0) if s < 0 else (0.38, 1.0, 0.0, 1.0))
    if lod < 2:
        z = zf + 0.065  # their backs stay in the wall
        for s in (-1, 1):
            beam(m, [(s * (half - 0.07), y0 - 0.10, z), (s * (half - 0.075), y1 + 0.1, z)], 0.20, 0.15, rng, oak(rng), lod)
            beam(
                m,
                [(s * (W_[1] + 0.02), W_[2] - 0.04, zf), (s * (W_[1] + 0.02), W_[3] + 0.04, zf)],
                0.06,
                0.10,
                rng,
                oak(rng, OAK_DARK),
                lod,
                edge=0.008,
            )
            beam(
                m,
                [(s * (half + 0.16), y1 - 0.04, z + 0.02), (s * 0.02, y1 + 0.88 * half + 0.14, z + 0.02)],
                0.16,
                0.17,
                rng,
                oak(rng, OAK_OLD),
                lod,
            )
        beam(m, [(-half, y1 + 0.05, z + 0.01), (half, y1 + 0.06, z + 0.01)], 0.17, 0.17, rng, oak(rng), lod)
        beam(m, [(-half + 0.05, W_[2] - 0.06, z + 0.03), (half - 0.05, W_[2] - 0.06, z + 0.03)], 0.11, 0.22, rng, oak(rng), lod)
        beam(m, [(0, W_[2], zf - 0.03), (0, W_[3], zf - 0.03)], 0.07, 0.08, rng, oak(rng, OAK_DARK), lod, edge=0.008)
        beam(
            m,
            [(W_[0], (W_[2] + W_[3]) / 2, zf - 0.03), (W_[1], (W_[2] + W_[3]) / 2, zf - 0.03)],
            0.04,
            0.05,
            rng,
            oak(rng, OAK_DARK),
            lod,
            edge=0.005,
        )
    # its roof: two slopes that run back into the great one. Every slate ends where the slates of the great roof begin (a cut valley)
    k, over, w = 0.88, 0.24, half + 0.28
    yr = y1 + k * half + 0.20  # its ridge
    stop = lambda y: under_(y) + 0.05
    for s in (-1, 1):
        if lod == 2:
            zz = zf + over
            q = [
                (0, yr + 0.06, zz),
                (0, yr + 0.06, stop(yr) + 0.05),
                (s * w, yr + 0.06 - w * k, stop(yr - w * k) + 0.05),
                (s * w, yr + 0.06 - w * k, zz),
            ]
            quad(m, q if s == -1 else q[::-1], GRAY)
            continue
        r = 0
        while w - r * 0.215 > 0.10:
            u1 = w - r * 0.215
            u0 = max(u1 - 0.36, 0.0)
            ya, yb = yr - u0 * k, yr - u1 * k + 0.028
            zz = zf + over
            while zz > stop(yb) + 0.03:
                ln = rng.uniform(0.26, 0.46)
                t = rng.uniform(0.028, 0.042)
                C = np.zeros((2, 2, 2, 3))
                out_ = u1 + rng.uniform(-0.012, 0.012)
                for i in (0, 1):
                    za = zz - 0.004 if i else max(zz - ln, stop(ya))
                    zb = zz - 0.004 if i else max(zz - ln, stop(yb))
                    for j, h in ((0, 0.0), (1, t)):
                        C[i, j, 0] = [s * u0, ya + h, min(za, zz - 0.004)]
                        C[i, j, 1] = [s * out_, yb + h, zb]
                if zz - 0.004 > stop(ya):  # or it would lie wholly in the great roof on its upper side
                    block(m, C, rng, slate_c(rng), lod, bevel=0.010, rough=0.006, div=0.3)
                else:  # the last one: a corner is all that is left of it
                    C[1, :, 0, 0] = s * (u0 + (out_ - u0) * (stop(ya) - zz + 0.004) / max(stop(ya) - stop(yb), 1e-3))
                    C[0, :, 0] = C[1, :, 0] - [0, 0, 0.012]
                    C[1, :, 0, 1] = C[0, :, 0, 1] = yr - abs(C[1, 0, 0, 0]) * k + 0.010 + np.array([0.0, t])
                    C[0, :, 0, 2] = C[1, 0, 0, 2] - 0.012
                    block(m, C, rng, slate_c(rng), lod, bevel=0.008, rough=0.004, div=0.4)
                zz -= ln
            r += 1
    if lod < 2:
        z = zf + over + 0.02
        end = stop(yr) + 0.04
        while z > end + 0.05:
            for s in (-1, 1):
                since = len(m.parts)
                block(m, box8(-0.0, 0.21, 0, 0.035, max(z - 0.42, end) - z, 0), rng, slate_c(rng), lod, bevel=0.012, rough=0.006, div=0.3)
                m.turn(np.diag([s, 1.0, 1]) @ about("z", -40), (0, yr + 0.055, z), since)
            z -= 0.41


BIG = MEASURE["hearth"]  # hearth and chimney grow only this much: fire and pot are for humans


CHIMNEY = 2.18 * BIG  # how high its shaft is


def chimney(m, lod, rng):  # y = 0: where it may vanish in the roof
    wx, wz, top = 0.46 * BIG, 0.40 * BIG, CHIMNEY
    if lod == 2:
        box(m, -wx, wx, 0, top + 0.04, -wz, wz, GRAY, skip=((1, 0),))
        return box(m, -wx - 0.09, wx + 0.09, top + 0.02, top + 0.18, -wz - 0.09, wz + 0.09, GRAY)
    y, k = 0.0, 0
    box(m, -wx + 0.05, wx - 0.05, 0, top + 0.02, -wz + 0.05, wz - 0.05, MORTAR, "plaster", skip=((1, 0),))
    for h in fit([0.20, 0.13, 0.17, 0.11, 0.22, 0.14, 0.16, 0.12], top + 0.06):
        s = 1 - 0.05 * (y / top)
        X, Z = wx * s, wz * s
        c = rng.uniform(-0.12, 0.12)
        dz = 0.22
        rows = (
            [(-X, X * 0.35 + c, -Z, -Z + dz), (X * 0.35 + c, X, -Z, -Z + dz), (-X, -X * 0.3 + c, Z - dz, Z), (-X * 0.3 + c, X, Z - dz, Z)]
            if k % 2
            else [
                (-X, -X + 0.24, -Z, c),
                (-X, -X + 0.24, c, Z),
                (X - 0.24, X, -Z, -c),
                (X - 0.24, X, -c, Z),
                (-X + 0.24, X - 0.24, Z - 0.2, Z),
                (-X + 0.24, X - 0.24, -Z, -Z + 0.2),
            ]
        )
        if k % 2:
            rows += [(-X, -X + 0.2, -Z + dz, Z - dz), (X - 0.2, X, -Z + dz, Z - dz)]
        for a, b, p, q in rows:
            g = 0.005
            j = rng.uniform(-0.010, 0.012, 2)
            C = box8(a + g, b - g, y + g, y + h - g, p + g, q - g)
            C += np.sign(C - C.reshape(-1, 3).mean(0)) * [j[0] * 0.5, 0, j[1] * 0.5]
            block(m, C, rng, tint(rng), lod, bevel=0.020, rough=0.010, div=0.24)
        y += h
        k += 1
    t = top + 0.04
    block(m, box8(-wx - 0.10, 0.03, t, t + 0.11, -wz - 0.10, wz + 0.09), rng, GRAY, lod, bevel=0.024, rough=0.014, div=0.2)
    block(m, box8(0.035, wx + 0.11, t - 0.005, t + 0.10, -wz - 0.08, wz + 0.10), rng, WARM, lod, bevel=0.024, rough=0.014, div=0.2)
    for x in (-wx + 0.13, wx - 0.13):
        block(
            m, box8(x - 0.09, x + 0.09, t + 0.10, t + 0.26, -wz + 0.10, wz - 0.10), rng, tint(rng), lod, bevel=0.022, rough=0.012, div=0.2
        )
    block(m, box8(-wx - 0.04, wx + 0.02, t + 0.26, t + 0.33, -wz, wz - 0.01), rng, GRAY * 0.95, lod, bevel=0.022, rough=0.014, div=0.2)
    box(m, -0.26, 0.26, t + 0.105, t + 0.11, -0.28, 0.28, DARK * 0.1, "plaster")


FLUE_X, FLUE_Z = 0.385 * BIG, 0.445 * BIG


def stack(m, lod, rng, wx, wz, y0, y1, k=0):  # what stands of a chimney indoors
    box(m, -wx + 0.03, wx - 0.03, y0, y1, -wz + 0.03, wz - 0.03, MORTAR, "plaster")
    y = y0
    while y < y1 - 0.01:
        h = min([0.20, 0.13, 0.17, 0.15, 0.22, 0.14, 0.16, 0.13][k % 8], y1 - y)
        h = y1 - y if y1 - y - h < 0.07 else h
        c, d = rng.uniform(-0.15, 0.15, 2) * wx
        rows = [
            (-wx, c, wz - 0.12, wz),
            (c, wx, wz - 0.12, wz),
            (-wx, d, -wz, -wz + 0.12),
            (d, wx, -wz, -wz + 0.12),
            (-wx, -wx + 0.12, -wz + 0.12, wz - 0.12),
            (wx - 0.12, wx, -wz + 0.12, wz - 0.12),
        ]
        for a, b, p, q in rows:
            block(
                m,
                box8(a + 0.004, b - 0.004, y + 0.004, y + h - 0.004, p + 0.004, q - 0.004),
                rng,
                tint(rng),
                1,
                bevel=0.018,
                rough=0.008,
                div=0.3,
            )
        y += h
        k += 1


def flue(m, lod, rng):  # half a storey high, as wide as the chimney that stands on it (a quarter turn to it)
    if lod < 2:
        stack(m, lod, rng, FLUE_X, FLUE_Z, 0.0, H / 2)


def hearth(
    m, lod, rng
):  # one storey high, open in front, wide enough for a pot on a crane. z = 0 the middle of the chimney, behind it the wall, + z the room
    if lod == 2:
        return
    g = BIG
    back, front, inner_, outer = -0.66 * g, 0.47 * g, 0.55 * g, 0.84 * g
    lintel = 1.47 * g
    for s in (-1, 1):  # two cheeks, a great oak beam over them
        y = 0.0
        for k, h in enumerate(fit([0.26, 0.17, 0.24, 0.15, 0.22, 0.18, 0.25], lintel)):
            cut = 0.0 if k % 2 else rng.uniform(-0.10, 0.16)  # every other course is two stones deep
            rows = [(back, front)] if k % 2 else [(back, cut), (cut, front)]
            for a, b in rows:
                x0, x1 = sorted((s * (inner_ + rng.uniform(-0.008, 0.012)), s * (outer + rng.uniform(-0.012, 0.015))))
                z1 = b + (rng.uniform(-0.012, 0.018) if b > 0.4 else -0.004)
                block(m, box8(x0, x1, y + 0.003, y + h - 0.003, a + 0.004, z1), rng, tint(rng), 1, bevel=0.024, rough=0.013, div=0.22)
            y += h
    b = outer + 0.10
    beam(
        m,
        [(-b, lintel + 0.13, front - 0.11), (0.0, lintel + 0.145, front - 0.095), (b, lintel + 0.13, front - 0.11)],
        0.27,
        0.25,
        rng,
        oak(rng, OAK_OLD) * 0.8,
        lod,
        up=(0, 1, 0),
        edge=0.024,
        wave=0.008,
        step=0.2,
    )
    block(m, box8(-0.80 * g, 0.80 * g, lintel, lintel + 0.24, back, front - 0.24), rng, GRAY * 0.5, 1, bevel=0.01, rough=0.004, div=0.4)
    shelf = lintel + 0.285
    beam(
        m,
        [(-b - 0.03, shelf, front - 0.07), (b + 0.03, shelf, front - 0.07)],
        0.32,
        0.045,
        rng,
        oak(rng, OAK_PALE),
        lod,
        up=(0, 1, 0),
        edge=0.012,
        wave=0.004,
    )
    y0 = shelf - 0.025
    y = y0
    for h in fit([0.19, 0.14, 0.17, 0.13, 0.16, 0.15], H - y0):  # the hood grows narrower towards the chimney
        t = min((y - y0) / 0.95, 1.0)
        wx, wz = 0.76 * g + (FLUE_X - 0.76 * g) * t, 0.36 * g + (FLUE_Z - 0.36 * g) * t
        box(m, -wx + 0.04, wx - 0.04, y, y + h, back + 0.04, wz - 0.04, MORTAR * 0.8, "plaster")
        cuts = [-wx, *sorted(rng.uniform(-0.4, 0.4, 1 + (wx > 0.55)) * wx), wx]
        for a, b in zip(cuts, cuts[1:]):
            if b - a > 0.05:
                block(
                    m,
                    box8(a + 0.004, b - 0.004, y + 0.004, y + h - 0.004, wz - 0.15, wz + rng.uniform(-0.008, 0.010)),
                    rng,
                    tint(rng),
                    1,
                    bevel=0.018,
                    rough=0.010,
                    div=0.25,
                )
        for s in (-1, 1):
            x0, x1 = sorted((s * (wx - 0.13), s * (wx + rng.uniform(-0.008, 0.008))))
            block(m, box8(x0, x1, y + 0.004, y + h - 0.004, back, wz - 0.155), rng, tint(rng), 1, bevel=0.018, rough=0.010, div=0.3)
        y += h
    for a, b, z1 in ((-0.88 * g, -0.10, 0.80 * g), (-0.092, 0.88 * g, 0.77 * g)):  # two slabs before the fire
        block(m, box8(a, b, -0.05, 0.035, back + 0.04, z1), rng, tint(rng) * 0.85, 1, bevel=0.02, rough=0.01, div=0.25)
    x, z, y = 0.56 * g, back + 0.05, lintel + 0.03
    quad(m, [(-x, 0.0, z), (x, 0.0, z), (x, y, z), (-x, y, z)], DARK * 0.35)


# ---------- in front of the house ----------


def floor_stone(m, lod, rng):  # one cell, y = 0
    if lod == 2:
        return
    e = HALF
    quad(m, [(-e, -0.03, e), (e, -0.03, e), (e, -0.03, -e), (-e, -0.03, -e)], MORTAR * 0.8, "plaster")
    to = lambda q, d: np.stack([q[:, 0], np.broadcast_to(d, len(q)), -q[:, 1]], 1)
    z = -e
    for deep, row in zip(
        fit([0.60, 0.74, 0.50, 0.56], 2 * e), ([0.70, 0.62, 1.08], [0.52, 0.86, 0.50, 0.52], [0.96, 0.60, 0.84], [0.62, 0.54, 0.72, 0.52])
    ):
        x = -e
        for w in np.array(row) * 2 * e / sum(row):
            stone(
                m,
                [(x, z), (x + w, z), (x + w, z + deep), (x, z + deep)],
                rng,
                tint(rng) * 0.9,
                1,
                to=to,
                out=-0.012,
                deep=0.03,
                bevel=0.012,
                tilt=0.004,
                puff=0.003,
            )
            x += w
        z += deep


JOIST = (0.15 * STRONG, 0.17 * STRONG)  # wide, high; they lie below the boards
LIFT = 0.008  # so much the boards lie over the walls of the storey below, or the edge of their plaster shows as a pale line


def joint(
    m, x0, x1, z
):  # what closes the crack beside a board. One sheet below the whole floor would come up through the boards where the house has sunk
    c = OAK_DARK * 0.5
    quad(m, [(x0, -0.014, z + 0.03), (x1, -0.014, z + 0.03), (x1, -0.014, z - 0.02), (x0, -0.014, z - 0.02)], c, "oak")
    # and the edges of the boards on both sides: without them one sees from afar, flat over the floor, through the crack into the bright room below
    quad(m, [(x0, -0.015, z), (x1, -0.015, z), (x1, LIFT, z), (x0, LIFT, z)], c, "oak")
    quad(m, [(x1, -0.015, z + 0.006), (x0, -0.015, z + 0.006), (x0, LIFT, z + 0.006), (x1, LIFT, z + 0.006)], c, "oak")


def floor_wood(m, lod, rng):  # one cell, boards along x, joists along z
    if lod == 2:
        return
    e = HALF
    x = -e
    for w in fit([0.26, 0.31, 0.24, 0.33, 0.27, 0.30, 0.29], 2 * e):
        c = oak(rng) * 0.9
        quad(m, [(-e, LIFT, -x), (e, LIFT, -x), (e, LIFT, -x - w + 0.006), (-e, LIFT, -x - w + 0.006)], c, "oak")
        joint(m, -e, e, -x - w)
        quad(m, [(-e, -0.04, -x - w), (e, -0.04, -x - w), (e, -0.04, -x), (-e, -0.04, -x)], c * 0.7, "oak")
        x += w
    for x in (-e / 2, e / 2):
        y = -0.04 - JOIST[1] / 2
        beam(m, [(x, y, -e), (x, y, e)], *JOIST, rng, oak(rng, OAK_DARK), lod, up=(0, 1, 0), ends=False, step=2)


# ---------- small things ----------
def lantern(m, lod, rng):  # hangs on the wall: origin on the line of the wall, 0 high. Its flame: FLAME
    z = 0.60
    whole = len(m.parts)
    if lod == 2:
        for a in range(4):
            since = len(m.parts)
            quad(
                m,
                [(-0.07, 1.65, 0.075), (0.07, 1.65, 0.075), (0.07, 1.88, 0.075), (-0.07, 1.88, 0.075)],
                WHITE,
                "glass",
                GLASS,
                uv=[(0.1, 0.1), (0.4, 0.1), (0.4, 0.4), (0.1, 0.4)],
            )
            quad(m, [(-0.11, 1.88, 0.11), (0.11, 1.88, 0.11), (0.0, 1.99, 0.0), (0.0, 1.99, 0.0)], IRONC, "iron")
            m.turn(about("y", 90 * a), (0, 0, z), since)
        box(m, -0.012, 0.012, 2.10, 2.14, 0.25, z, IRONC, "iron", skip=((2, 0), (2, 1)))
        return m.turn(np.eye(3), (0, LANTERN, 0), whole)
    iron(m, [(0, 1.78, 0.27), (0, 2.22, 0.27)], 0.045, 0.016, lod, rng)
    iron(m, [(0, 2.14, 0.27), (0, 2.17, 0.45), (0, 2.12, 0.63)], 0.020, 0.020, lod, rng)
    iron(m, [(0, 1.84, 0.27), (0, 1.90, 0.42), (0, 2.12, 0.50)], 0.016, 0.014, lod, rng)
    iron(m, [(0, 2.12, z), (0, 1.99, z)], 0.010, 0.010, 1, rng)
    for x in (-1, 1):
        for y in (-1, 1):
            iron(m, [(x * 0.070, 1.64, z + y * 0.070), (x * 0.082, 1.88, z + y * 0.082)], 0.014, 0.014, 1, rng)
    for a in range(4):
        since = len(m.parts)
        quad(
            m,
            [(-0.07, 1.65, 0.068), (0.07, 1.65, 0.068), (0.08, 1.87, 0.080), (-0.08, 1.87, 0.080)],
            WHITE,
            "glass",
            GLASS,
            uv=[(0.1, 0.1), (0.4, 0.1), (0.4, 0.4), (0.1, 0.4)],
        )
        quad(m, [(-0.115, 1.88, 0.115), (0.115, 1.88, 0.115), (0.02, 1.99, 0.02), (-0.02, 1.99, 0.02)], IRONC, "iron")
        m.turn(about("y", 90 * a), (0, 0, z), since)
    box(m, -0.095, 0.095, 1.62, 1.645, z - 0.095, z + 0.095, IRONC, "iron")
    box(m, -0.112, 0.112, 1.872, 1.884, z - 0.112, z + 0.112, IRONC, "iron")
    m.turn(np.eye(3), (0, LANTERN, 0), whole)


def bench(m, lod, rng):  # half a trunk on two blocks; against a wall: z = 0 is its back
    if lod == 2:
        box(m, -0.85, 0.85, 0.40, 0.50, 0.02, 0.38, OAK, "oak")
        return [box(m, x - 0.1, x + 0.1, -0.3, 0.4, 0.06, 0.34, OAK_DARK, "oak", skip=((1, 0), (1, 1))) for x in (-0.6, 0.6)]
    beam(
        m,
        [(-0.88, 0.455, 0.20), (0.0, 0.438, 0.215), (0.86, 0.460, 0.20)],
        0.36,
        0.105,
        rng,
        oak(rng, OAK_PALE),
        lod,
        up=(0, 1, 0),
        wave=0.012,
        edge=0.022,
        taper=[0.93, 1, 1.02, 0.97],
    )
    for x in (-0.60, 0.58):
        beam(
            m,
            [(x, -0.35, 0.20), (x + rng.uniform(-0.02, 0.02), 0.41, 0.20)],
            0.21,
            0.27,
            rng,
            oak(rng, OAK_DARK),
            lod,
            wave=0.016,
            edge=0.045,
            taper=[1.08, 1.0, 0.94],
        )


def wood_pile(m, lod, rng):  # z = 0 is its back
    if lod == 2:
        return box(m, -0.72, 0.72, -0.3, 0.72, 0.03, 0.50, OAK, "oak", skip=((1, 0),))
    for x, t in ((-0.80, -4), (0.80, 5)):
        since = len(m.parts)
        block(m, box8(-0.075, 0.075, -0.40, 0.80, 0.0, 0.50), rng, tint(rng), lod, bevel=0.03, rough=0.02, div=0.18)
        m.turn(about("z", t), (x, 0, 0), since)
    box(m, -0.72, 0.72, -0.35, 0.60, 0.05, 0.36, DARK * 0.6, skip=((1, 0),))  # no light shines through between them
    r0, y, row = 0.068, -0.25, 0
    while y < 0.70:
        n = 10 - row % 2
        for i in range(n):  # thick and thin, but each touches the next
            x = (i - (n - 1) / 2) * r0 * 2.02 + rng.uniform(-0.007, 0.007)
            c = oak(rng, OAK_DARK)
            log(
                m,
                x,
                y + rng.uniform(-0.007, 0.007),
                r0 * rng.uniform(0.95, 1.16),
                0.04,
                0.47 + rng.uniform(-0.035, 0.035),
                rng,
                c * 0.8,
                oak(rng, OAK_PALE) * rng.uniform(0.75, 1.05),
                lod,
            )
        y += r0 * 1.76
        row += 1


# ---------- the list ----------
def cube(x0, x1, y0, y1, z0, z1):
    return box8(x0, x1, y0, y1, z0, z1).reshape(-1, 3)


def slab(x0, x1, z0, z1):  # the body of a floor. Its lower edges are slanted: who comes up a stair needs that room for the head
    i, e = 0.06, min(0.28, (z1 - z0) / 2 - 0.05)
    low = -0.04 - JOIST[1]
    return np.concatenate([cube(x0 + i, x1 - i, -0.02, 0, z0 + i, z1 - i), cube(x0 + e, x1 - e, low, low + 0.01, z0 + e, z1 - e)])


def holes(hole, h, z0, z1):
    a, b, y0, y1 = hole
    s = [cube(-HALF, a, 0, h, z0, z1), cube(b, HALF, 0, h, z0, z1), cube(a, b, y1, h, z0, z1)]
    return s + ([cube(a, b, 0, y0, z0, z1), cube(a, b, y0, y1, 0.05, 0.14)] if y0 > 0 else [])


def slab_roof(cells, x0, x1, t=0.12):
    a = cells * HALF + FRAME
    d = a + 0.5
    n = np.array([0, 0.707, 0.707]) * t
    return [np.array([p + q for x in (x0, x1) for p in ([x, a, 0.0], [x, under(np.array(d), a), d]) for q in (n * 0, n)])]


def tri_body(cells):
    a = cells * HALF + FRAME
    return [np.array([[x, y, z] for x, y in ((-a, 0), (a, 0), (0, a)) for z in (THIN, FRAME)])]


W1, W2 = [cube(-HALF, HALF, 0, H, BACK, OUT)], [cube(-HALF, HALF, 0, H, THIN, FRAME)]


def windowed():  # gables wide enough for a window
    return [c for c in sorted({c for _, c in roofs()}) if c * HALF + FRAME > 3.5]


def roofs():  # the kinds of roof and how many cells wide: MEASURE
    return [(r, c) for r, cs in MEASURE["roofs"].items() for c in cs]


PIECES = {
    "stone_a": (wall_stone(), W1),
    "stone_b": (wall_stone(), W1),
    "stone_c": (wall_stone(), W1),
    "stone_door": (wall_stone(DOOR), holes(DOOR, H, BACK, OUT)),
    "stone_window": (wall_stone(WINDOW), holes(WINDOW, H, BACK, OUT)),
    "foot_a": (foot, [cube(-HALF, HALF, -FOOT, 0, -OUT, OUT + 0.08)]),
    "foot_b": (foot, [cube(-HALF, HALF, -FOOT, 0, -OUT, OUT + 0.08)]),
    "corner": (corner, [cube(-0.25, 0.28, 0, H, -0.25, 0.28)]),
    "corner_b": (corner, [cube(-0.25, 0.28, 0, H, -0.25, 0.28)]),
    "corner_foot": (corner_foot, [cube(-0.25, 0.36, -FOOT, 0, -0.25, 0.36)]),
    "frame_a": (timber_wall("a"), W2),
    "frame_b": (timber_wall("b"), W2),
    "frame_window": (timber_wall("window", WINDOW), holes(WINDOW, H, THIN, FRAME)),
    "frame_door": (timber_wall("door", DOOR), holes(DOOR, H, THIN, FRAME)),
    "post": (post, []),
    "post_corner": (post_corner, [cube(0, 0.33, 0, H, 0, 0.33)]),
    **{f"gable_{c}": (gable(c), tri_body(c)) for c in sorted({c for _, c in roofs()})},
    **{f"gable_{c}_window": (gable(c, WINDOW), tri_body(c)) for c in windowed()},
    **{f"gable_{c}_pair": (gable(c, WINDOW, True), tri_body(c)) for c in windowed() if c > 3},
    **{
        f"{r}_{c}_{p}": (
            (roof_turf if r == "turf" else roof_slate)(c, p),
            slab_roof(c, *((-HALF, HALF) if p in "ab" else (0, 0.55)), 0.26 if r == "turf" else 0.12),
        )
        for r, c in roofs()
        for p in ("a", "b", "end")
    },
    "ridge_a": (ridge_slate(), []),
    "ridge_b": (ridge_slate(), []),
    "ridge_end": (ridge_slate(True), []),
    "slate_open": (roof_slate(max(MEASURE["roofs"]["slate"]), "a", DORMER), slab_roof(max(MEASURE["roofs"]["slate"]), -HALF, HALF)),
    "turf_open": (roof_turf(TURF, "a", LOW_DORMER), slab_roof(TURF, -HALF, HALF, 0.26)),
    "hearth": (
        hearth,
        [
            *(cube(*sorted((s * 0.54 * BIG, s * 0.86 * BIG)), 0, H, -0.66 * BIG, 0.49 * BIG) for s in (-1, 1)),
            cube(-0.93 * BIG, 0.93 * BIG, 1.47 * BIG, H, -0.66 * BIG, 0.50 * BIG),
        ],
    ),
    "flue": (flue, [cube(-FLUE_X, FLUE_X, 0, H / 2, -FLUE_Z, FLUE_Z)]),
    "floor_stone": (floor_stone, [cube(-HALF, HALF, -0.3, 0, -HALF, HALF)]),
    "floor_wood": (floor_wood, [slab(-HALF, HALF, -HALF, HALF)]),
    "lantern": (lantern, []),
    "bench": (bench, [cube(-0.86, 0.86, -0.3, 0.5, 0.02, 0.38)]),
    "wood_pile": (wood_pile, [cube(-0.88, 0.88, -0.3, 0.75, 0.0, 0.50)]),
}


LANTERN = 0.40  # how much higher than drawn it hangs: over the heads
FLAME = {"lantern": [0, 1.69 + LANTERN, 0.60]}
MIRROR = [
    *(f"{r}_{c}_end" for r, c in roofs()),
    "lean_end",
    "shed_side",
    "shed_open",
    "flight",
    "stair",
]
for r_, c_ in roofs():
    if r_ == "turf":
        a = c_ * HALF + FRAME
        for p in ("a", "b"):
            blades(f"turf_{c_}_{p}", a, -HALF, HALF, a + 0.33, seed="_ab".index(p))
        if c_ == TURF:
            blades("turf_open", a, -HALF, HALF, a + 0.33, seed=1, gap=LOW_DORMER)
        blades(f"turf_{c_}_end", a, 0.0, 0.45, a + 0.33, True)
