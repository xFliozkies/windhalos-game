"""What stands before the house: a terrace and outside stairs for a door that looks downhill, and a shed that leans on a wall. Same grid as pieces.py."""

from geo import *
from pieces import DARK, GRAY, LEAN, OAK, OAK_DARK, OAK_OLD, PALE, cube, oak, on_roof, slate_c, slate_tile, tint, under
from things import lump, use

LOW = MEASURE["shed"]  # the wall of a shed


DEEP = 0.22 + MEASURE["terrace"]  # how far a terrace reaches from the line of the wall
OPEN = 0.012


def dry(m, lod, rng, x0, x1, y0, y1, z0, z1, skip=(), grow=0.0):
    """a solid block of dry stone: every row of whole stones round a dark core"""
    if lod == 2:
        return box(m, x0 - grow, x1 + grow, y0, y1, z0, z1 + grow, GRAY, skip=((1, 0), *skip))
    box(m, x0 + 0.06, x1 - 0.06, y0, y1 - 0.03, z0 + 0.0, z1 - 0.06, DARK * 0.5, skip=((1, 0),))
    y, k = y1, 0
    while y > y0 + 0.01:
        h = min(rng.uniform(0.13, 0.27), y - y0)
        h = y - y0 if y - y0 - h < 0.09 else h
        g = grow * (y1 - y + h / 2) / max(y1 - y0, 0.1)
        for side in range(3):  # front, then the two short sides
            if side == 0:
                a, b = x0 - g, x1 + g
            else:
                a, b = z0, z1 + g
            if side and ((0, side - 1) in skip):
                continue
            x = a
            while x < b - 0.02:
                w = rng.uniform(0.24, 0.62)
                w = b - x if b - x - w < 0.18 else w
                d = rng.uniform(0.18, 0.26)
                j = rng.uniform(-0.010, 0.014)
                if side == 0:
                    C = box8(x + 0.004, x + w - 0.004, y - h + 0.004, y - 0.004, z1 + g - d, z1 + g + j)
                elif side == 1:
                    C = box8(x0 - g - j, x0 - g + d, y - h + 0.004, y - 0.004, x + 0.004, x + w - 0.004)
                else:
                    C = box8(x1 + g - d, x1 + g + j, y - h + 0.004, y - 0.004, x + 0.004, x + w - 0.004)
                block(m, C, rng, tint(rng), lod, bevel=0.026, rough=0.015, div=0.34)
                x += w
        y -= h
        k += 1


def stoop(
    m, lod, rng
):  # a small terrace before the door, one cell wide; y = 0 the floor. A step of 0.01 so that no two planes lie in each other
    e = HALF
    dry(m, lod, rng, -e, e, -FOOT, -0.10, 0.22, DEEP - 0.02, grow=0.05)
    if lod == 2:
        return box(m, -e - 0.03, e + 0.03, -0.10, -OPEN, 0.22, DEEP + 0.02, PALE, skip=((1, 0),))
    for row, z0, z1 in (([0.74, 0.92, 0.80], 0.22, 0.92), ([0.98, 0.70, 0.78], 0.93, DEEP + 0.04)):
        x = -e - 0.04
        for w in fit(row, 2 * e + 0.08):
            block(
                m,
                box8(
                    x + 0.004, x + w - 0.004, -0.105, -OPEN + rng.uniform(-0.006, 0.002), z0 + 0.004, z1 - 0.004 + rng.uniform(-0.01, 0.02)
                ),
                rng,
                tint(rng),
                lod,
                bevel=0.02,
                rough=0.009,
                div=0.2,
            )
            x += w


def stoop_foot(m, lod, rng):  # below it, as often as the ground asks for it
    dry(m, lod, rng, -HALF - 0.05, HALF + 0.05, -FOOT, 0, 0.22, DEEP + 0.03, grow=0.05)


STEP = FOOT / 6  # 0.217 high, 0.31 deep: 35 degrees


TREAD = MEASURE["flight"] / 6


def flight(
    m, lod, rng
):  # from the side of the terrace down along the house to +x: six steps, FOOT high. The next one stands at the end of it
    for i in range(6):
        x0, x1 = TREAD * i, TREAD * (i + 1)
        y = -STEP * (i + 1) - OPEN
        if lod == 2:
            box(m, x0, x1, y - FOOT, y, 0.30, 1.58, GRAY, skip=((1, 0), (0, 0)))
            continue
        cut = [(0.27, 1.61)] if i % 2 else [(0.27, 0.27 + rng.uniform(0.5, 0.85)), (0, 1.61)]
        if len(cut) == 2:
            cut[1] = (cut[0][1] + 0.008, 1.61)
        for a, b in cut:
            block(
                m,
                box8(x0 - 0.05, x1 + 0.03, y - STEP * 0.9, y + rng.uniform(-0.006, 0.004), a, b),
                rng,
                tint(rng),
                lod,
                bevel=0.024,
                rough=0.013,
                div=0.17,
            )
        dry(m, lod, rng, x0 - 0.02, x1 + 0.02, y - FOOT * 0.96, y - STEP * 0.88, 0.34, 1.56, skip=((0, 0),) if i == 5 else ((0, 0), (0, 1)))


def parapet(L):  # a low wall at the edge of the terrace; along x, its middle at z = 0
    def make(m, lod, rng):
        X = L / 2
        if lod == 2:
            box(m, -X, X, -0.05, 0.44, -0.14, 0.14, GRAY, skip=((1, 0),))
            return box(m, -X - 0.04, X + 0.04, 0.44, 0.52, -0.18, 0.18, PALE)
        y = -0.04
        for h in (0.19, 0.13, 0.16):
            x = -X
            while x < X - 0.02:
                w = rng.uniform(0.26, 0.55)
                w = X - x if X - x - w < 0.18 else w
                block(
                    m,
                    box8(
                        x + 0.003,
                        x + w - 0.003,
                        y + 0.003,
                        y + h - 0.003,
                        -0.14 + rng.uniform(-0.01, 0.01),
                        0.14 + rng.uniform(-0.01, 0.01),
                    ),
                    rng,
                    tint(rng),
                    lod,
                    bevel=0.024,
                    rough=0.013,
                    div=0.18,
                )
                x += w
            y += h
        x = -X - 0.04
        while x < X:
            w = rng.uniform(0.42, 0.75)
            w = X + 0.04 - x if X - x - w < 0.3 else w
            block(
                m,
                box8(x + 0.004, x + w - 0.004, y, y + 0.075, -0.18, 0.18 + rng.uniform(-0.01, 0.015)),
                rng,
                tint(rng),
                lod,
                bevel=0.022,
                rough=0.010,
                div=0.18,
            )
            x += w

    return make


# ---------- a shed ----------
def planks(m, lod, rng, top0, top1):
    """upright boards, rough, gaps between some of them; top0, top1: how high at both ends"""
    e = HALF
    if lod == 2:
        for s in (1, -1):
            q = [(-e, 0.02, 0.05 * s), (e, 0.02, 0.05 * s), (e, top1, 0.05 * s), (-e, top0, 0.05 * s)]
            quad(m, q if s == 1 else q[::-1], OAK, "oak")
        return
    x = -e
    for w in fit(list(rng.uniform(0.20, 0.34, 9)), 2 * e):
        c = x + w / 2
        y1 = top0 + (top1 - top0) * (c + e) / (2 * e) - 0.03
        board(
            m,
            x + 0.003,
            x + w - rng.choice([0.003, 0.010]),
            0.02 + rng.uniform(-0.03, 0.03),
            y1,
            0.055 + rng.uniform(-0.004, 0.006),
            0.036,
            rng,
            oak(rng, OAK_OLD),
            lod,
            wob=0.004,
        )
        x += w
    for y in (0.38, LOW * 0.55, min(top0, top1) - 0.10):
        beam(m, [(-e, y, -0.01), (e, y, -0.01)], 0.12, 0.07, rng, oak(rng, OAK_DARK), lod, ends=False)
    if abs(top1 - top0) > 0.1:
        beam(m, [(-e, top0 - 0.10, -0.01), (e, top1 - 0.10, -0.01)], 0.15, 0.12, rng, oak(rng, OAK_DARK), lod, up=(0, 0, 1), ends=False)


def shed_wall(m, lod, rng):
    planks(m, lod, rng, LOW, LOW)


HIGH = LOW + LEAN[1]  # where the roof meets the wall of the house


def shed_side(m, lod, rng):  # the house is at -x
    planks(m, lod, rng, HIGH - 0.15, LOW + 0.15)


def shed_open(m, lod, rng):  # an open side, the house is at -x: a beam that carries the roof, a brace
    y0, y1 = HIGH - 0.24, LOW + 0.05
    e = HALF
    if lod == 2:
        return quad(m, [(-e, y0 - 0.1, 0.05), (e, y1 - 0.1, 0.05), (e, y1 + 0.1, 0.05), (-e, y0 + 0.1, 0.05)], OAK, "oak", both=True)
    beam(
        m,
        [(-e, y0, 0), (0, (y0 + y1) / 2 + 0.03, 0), (e, y1, 0)],
        0.17 * STRONG,
        0.17,
        rng,
        oak(rng, OAK_OLD),
        lod,
        up=(0, 0, 1),
        ends=False,
        edge=0.03,
        wave=0.01,
    )
    beam(m, [(e - 0.07, LOW - 0.78, 0), (e - 0.24, LOW - 0.32, 0), (e - 0.68, LOW + 0.14, 0)], 0.12, 0.12, rng, oak(rng, OAK_DARK), lod)


def shed_post(m, lod, rng):  # at a crossing of the lines
    if lod == 2:
        return box(m, -0.10, 0.10, -0.05, LOW, -0.10, 0.10, OAK, "oak", skip=((1, 0), (1, 1)))
    beam(
        m,
        [(0, -0.05, 0), (0.02, LOW / 3, -0.01), (-0.015, LOW * 0.66, 0.01), (0, LOW + 0.06, 0)],
        0.21 * STRONG,
        0.21 * STRONG,
        rng,
        oak(rng, OAK_OLD),
        lod,
        wave=0.014,
        edge=0.048,
        taper=[1.15, 1.0, 0.92, 1.0],
    )


def lean(part):
    """the roof of the shed: z = 0 the line of the house, one cell deep. y = 0 is the top of the low wall. _end: over an open or closed side, at +x"""

    def make(m, lod, rng):
        x0, x1 = (-HALF, HALF) if part in "ab" else (0.0, 0.34)
        d0, d1 = 0.22, 2 * HALF + 0.72
        at = lambda x, d, h: on_roof(np.array([float(x)]), np.array([float(d)]), np.array([float(h)]), LEAN)[0][0]
        e = x1 - (0.03 if part == "end" else 0)
        quad(m, [at(x0, d0, 0), at(e, d0, 0), at(e, d1 - 0.05, 0), at(x0, d1 - 0.05, 0)], OAK_DARK * 0.9, "oak")
        if lod == 2:
            quad(m, [at(x0, d1, 0.10), at(x1, d1, 0.10), at(x1, d0, 0.10), at(x0, d0, 0.10)], GRAY)
            quad(m, [at(x0, d1, 0), at(x1, d1, 0), at(x1, d1, 0.10), at(x0, d1, 0.10)], GRAY)
            if part == "end":
                quad(m, [at(x1, d1, 0), at(x1, d0, 0), at(x1, d0, 0.10), at(x1, d1, 0.10)], GRAY)
            return
        for x in (-HALF / 2, HALF / 2) if part != "end" else (0.27,):
            beam(
                m, [at(x, d0, -0.075), at(x, 1.6, -0.08), at(x, d1 - 0.09, -0.075)], 0.12, 0.14, rng, oak(rng, OAK_DARK), lod, up=(0, 1, 0)
            )
        rows = np.linspace(0.72, d1, round((d1 - 0.72) / 0.40) + 1)
        for k, d in enumerate(rows):
            tooth = 0.15 * (hashf(k, 3, 1, 6) - 0.5) + (0.11 if k % 2 else -0.11)
            c0, c1 = x0 + tooth, x1 + (tooth if part != "end" else 0)
            cuts = [c0]
            while part != "end" and c1 - cuts[-1] > 0.62:
                cuts.append(cuts[-1] + 0.47 * rng.uniform(0.65, 1.3))
            if part == "end" and c1 - c0 < 0.05:
                continue
            cuts.append(c1)
            for p, q in zip(cuts, cuts[1:]):
                slate_tile(
                    m,
                    lod,
                    rng,
                    LEAN,
                    p + 0.003,
                    q - 0.003,
                    max(d - 0.60, d0),
                    d + rng.uniform(-0.025, 0.025),
                    0.012,
                    0.058 + rng.uniform(0, 0.014),
                    rng.uniform(0.030, 0.050),
                    slate_c(rng),
                    below=k == 0 or part == "end",
                )
        n = 4 if part != "end" else 1
        for a, b in zip(np.linspace(x0, x1, n + 1), np.linspace(x0, x1, n + 1)[1:]):  # flat stones where it meets the wall
            p = at(a, 0.30, 0.09)
            C = box8(a + 0.003, b - 0.003, p[1] - 0.03, p[1] + 0.05, 0.20, 0.44)
            C[:, :, 1, 1] -= 0.07
            block(m, C, rng, tint(rng), lod, bevel=0.016, rough=0.008, div=0.2)

    return make


slope = lambda x0, x1: [
    np.array([[x, float(under(np.array(z), LEAN)) + h, z] for x in (x0, x1) for z in (0.2, 2 * HALF + 0.72) for h in (0, 0.12)])
]


def shed_open_front(
    m, lod, rng
):  # an open side as high as a storey, below the eaves of a workshop: a strong beam, a brace grown crooked at each end
    e, y, z = HALF, H - 0.15, 0.125
    if lod == 2:
        for s in (-1, 1):
            quad(
                m,
                [
                    (s * (e - 0.05), H - 1.05, z),
                    (s * (e - 0.05), H - 0.80, z),
                    (s * (e - 0.75), H - 0.28, z),
                    (s * (e - 0.95), H - 0.28, z),
                ],
                OAK_DARK,
                "oak",
                both=True,
            )
        return box(m, -e, e, y - 0.15, H, z - 0.12, z + 0.12, OAK, "oak", skip=((0, 0), (0, 1)))
    beam(
        m,
        [(-e, y, z), (-0.3, y + 0.02, z + 0.006), (0.4, y + 0.012, z - 0.004), (e, y, z)],
        0.24,
        0.30,
        rng,
        oak(rng, OAK_OLD),
        lod,
        up=(0, 1, 0),
        ends=False,
        edge=0.035,
        wave=0.012,
    )
    for s, k in ((-1, 0.0), (1, 0.07)):
        beam(
            m,
            [(s * (e - 0.02), H - 1.12 - k, z), (s * (e - 0.26), H - 0.62 - k / 2, z), (s * (e - 0.86 - k), H - 0.24, z)],
            0.15,
            0.16,
            rng,
            oak(rng, OAK_DARK),
            lod,
            wave=0.012,
            edge=0.034,
            taper=[1.05, 1.15, 0.95],
        )


def heap(tint, size, mat, bits, small, big, square=0.95):
    """what was tipped out beside a fire: a low mound, and pieces of it that one can tell apart"""

    def make(m, lod, rng):
        w, h, d = size
        lump(
            m, rng, (0, 0, 0), size, tint * 0.7, min(lod, 1), mat, LOOSE, square=1, rough=0.16, flat=0.5, n=[(12, 24), (8, 14), (5, 9)][lod]
        )
        for k in range([bits, bits // 3, 0][lod]):  # the first third is the same on both levels: the largest
            own = np.random.default_rng(k * 7 + bits)
            a, r = own.uniform(0, 2 * np.pi), np.sqrt(own.uniform(0.0, 1.35))
            top = 0.5 * h * np.sqrt(max(1 - min(r, 1) ** 2, 0.0))
            s = own.uniform(small, big) * (1.25 if k < bits // 3 else 0.8)
            x, z = np.cos(a) * r * w / 2, np.sin(a) * r * d / 2
            lump(
                m,
                own,
                (x, max(top - 0.25 * s, 0.0), z),
                (s * own.uniform(0.9, 1.5), s, s * own.uniform(0.7, 1.1)),
                tint * own.uniform(0.75, 1.5),
                1,
                mat,
                LOOSE,
                square=own.uniform(0.35, square),
                rough=0.16,
                flat=0.1,
                turn=own.uniform(0, 180),
                n=(6, 9) if lod == 0 else (5, 7),
            )

    return make


CHARCOAL, CLAY = rgb("#57514c"), rgb("#8d7459")
box_ = lambda y0: [cube(-HALF, HALF, y0, -OPEN, 0.2, DEEP)]


LONG = MEASURE["flight"]
YARD = {
    "stoop": (stoop, box_(-FOOT), []),
    "stoop_foot": (stoop_foot, [cube(-HALF - 0.05, HALF + 0.05, -FOOT, 0, 0.2, DEEP + 0.04)], []),
    "flight": (
        flight,
        [
            np.array(
                [[x, y, z] for z in (0.29, 1.60) for x, y in ((0, 0.0), (0, -FOOT - 0.9), (LONG + 0.10, -FOOT - 0.9), (LONG + 0.10, -FOOT))]
            )
        ],
        [],
    ),
    "parapet": (parapet(1.4), [cube(-0.72, 0.72, -0.05, 0.62, -0.16, 0.16)], [use("sit", (0, 0.52, 0), 0, (0, 0, 0.5))]),
    "parapet_2": (
        parapet(2 * HALF + 0.1),
        [cube(-HALF - 0.06, HALF + 0.06, -0.05, 0.62, -0.16, 0.16)],
        [use("sit", (0, 0.52, 0), 0, (0, 0, 0.5))],
    ),
    "shed_wall": (shed_wall, [cube(-HALF, HALF, 0, LOW, -0.05, 0.07)], []),
    "shed_side": (
        shed_side,
        [np.array([[x, y, z] for z in (-0.05, 0.07) for x, y in ((-HALF, 0), (HALF, 0), (HALF, LOW + 0.1), (-HALF, HIGH - 0.2))])],
        [],
    ),
    "shed_open": (shed_open, [], []),
    "shed_open_front": (shed_open_front, [], []),
    "charcoal_heap": (
        heap(CHARCOAL, (1.25, 0.80, 0.95), "slate", 150, 0.06, 0.13, 0.6),
        [cube(-0.48, 0.48, -0.1, 0.45, -0.36, 0.36)],
        [use("store", (0, 0.35, 0), 180, (0, 0, 0.95))],
    ),
    "clay_heap": (
        heap(CLAY, (1.05, 0.62, 0.85), "plaster", 39, 0.13, 0.24),
        [cube(-0.40, 0.40, -0.1, 0.45, -0.32, 0.32)],
        [use("store", (0, 0.3, 0), 180, (0, 0, 0.9))],
    ),
    "shed_post": (shed_post, [cube(-0.12, 0.12, 0, LOW, -0.12, 0.12)], []),
    "lean_a": (lean("a"), slope(-HALF, HALF), []),
    "lean_b": (lean("b"), slope(-HALF, HALF), []),
    "lean_end": (lean("end"), slope(0, 0.34), []),
}
