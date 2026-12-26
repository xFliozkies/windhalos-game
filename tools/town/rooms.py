"""What makes rooms out of a house: inner walls and their doors, stairs, floors with an opening, rails, what carries the ceiling. Same grid as pieces.py."""

from geo import *
from pieces import (
    BIG,
    DOOR,
    FLUE_X,
    FLUE_Z,
    FRAME,
    GRAY,
    JOIST,
    LIFT,
    LIME,
    OAK,
    OAK_DARK,
    OAK_OLD,
    OAK_PALE,
    cube,
    holes,
    iron,
    joint,
    oak,
    roofs,
    slab,
    tint,
    with_hole,
)
from things import use

INNER = (
    MEASURE["inner_door"][0] - 0.01,
    MEASURE["inner_door"][1] + 0.01,
    0.0,
    MEASURE["inner_door"][3] + 0.01,
)  # the opening for an inner door


INNER_LEAF = (2 * MEASURE["inner_door"][1] - 0.04, MEASURE["inner_door"][3] - 0.02)  # its leaf: wide, high
UP = H - 0.045  # an inner wall ends at the boards above it


STAIRS = MEASURE["stairs"]
RISE, RUN = H, STAIRS["run"]  # 50 degrees is the steepest a walker climbs


WIDE = STAIRS["wide"]


GAP_X, GAP_Z = (v / 2 for v in STAIRS["opening"])  # half the opening in the floor above. The stairs end at its edge at -x


LANDING = HALF - GAP_Z  # the boards on each side of the opening


def inner(kind):  # wattle and daub between thin posts, the same from both sides
    def make(m, lod, rng):
        if lod == 2:
            return
        hole = INNER if kind == "door" else None
        q = with_hole([(-HALF, 0), (HALF, 0), (HALF, UP), (-HALF, UP)], hole)
        for flip in (False, True):
            sheet(m, q, rng, LIME, -0.05 if flip else 0.05, 0.3 if lod == 0 else 0, 0.006 if lod == 0 else 0, flip=flip, seed=9, vary=0.02)
        e, o = HALF - 0.07, INNER[1] + 0.075
        c = lambda: oak(rng, OAK_DARK)
        for x in {"a": (-e, -0.02, e), "b": (-e, -0.45, 0.47, e), "door": (-e, -o - 0.02, o + 0.02, e)}[kind]:
            beam(m, [(x, 0, 0), (x + rng.uniform(-0.012, 0.012), UP / 2, 0), (x, UP, 0)], 0.13, 0.128, rng, c(), lod, ends=False)
        for y in (0.065, UP - 0.07):
            for a, b in [(-HALF, -o), (o, HALF)] if kind == "door" and y < 1 else [(-HALF, HALF)]:
                beam(m, [(a, y, 0), (b, y, 0)], 0.13, 0.132, rng, c(), lod, ends=False)
        t = lambda pts: [(x * HALF, y * H / 2.6, 0) for x, y in pts]
        if kind == "a":
            beam(m, t([(-0.90, 0.95), (-0.45, 1.50), (-0.05, 1.86)]), 0.11, 0.122, rng, c(), lod, ends=False)
            beam(m, t([(0.02, 1.24), (0.92, 1.25)]), 0.10, 0.120, rng, c(), lod, ends=False)
            beam(m, t([(0.92, 1.72), (0.50, 2.05), (0.04, 2.24)]), 0.10, 0.118, rng, c(), lod, ends=False)
        elif kind == "b":
            beam(m, t([(-0.90, 0.92), (0.92, 0.94)]), 0.11, 0.124, rng, c(), lod, ends=False)
            beam(m, t([(-0.33, 1.72), (0.36, 1.74)]), 0.10, 0.122, rng, c(), lod, ends=False)
        else:
            y = INNER[3] + 0.075
            beam(m, [(-o - 0.09, y, 0), (0, y + 0.025, 0), (o + 0.09, y, 0)], 0.15, 0.15, rng, oak(rng, OAK_OLD), lod)
            for s in (-1, 1):
                x = s * (INNER[1] + 0.035)
                beam(m, [(x, 0, 0), (x, INNER[3] + 0.01, 0)], 0.09, 0.15, rng, oak(rng, OAK_OLD), lod, ends=False)
            beam(m, [(0.02, y + 0.09, 0), (0.0, UP - 0.12, 0)], 0.11, 0.122, rng, c(), lod, ends=False)
            for x in (
                INNER[0],
                INNER[1],
            ):  # what the shut leaf lies against: no light between leaf and post. The leaf opens to the other side, -z
                beam(
                    m,
                    [(x - np.sign(x) * 0.022, 0.02, 0.060), (x - np.sign(x) * 0.022, INNER[3], 0.060)],
                    0.062,
                    0.026,
                    rng,
                    oak(rng, OAK_OLD),
                    lod,
                    ends=False,
                )
            beam(
                m,
                [(INNER[0], INNER[3] - 0.022, 0.060), (INNER[1], INNER[3] - 0.022, 0.060)],
                0.062,
                0.026,
                rng,
                oak(rng, OAK_OLD),
                lod,
                up=(0, 1, 0),
                ends=False,
            )
            beam(m, [(INNER[0], 0.008, 0), (INNER[1], 0.008, 0)], 0.13, 0.03, rng, oak(rng, OAK_OLD), lod, up=(0, 1, 0))

    return make


DEEP = FRAME + 0.055  # so far before the line of an outer wall lies its lining


def lining(
    kind,
):  # what an outer wall wears where a later part of the house was built against it: there its outside is the wall of a room. It looks to +z
    def make(m, lod, rng):
        if lod == 2:
            return
        c = lambda: oak(rng, OAK_DARK)
        post = lambda pts, w, z=DEEP - 0.045, **k: beam(m, [(x, y, z) for x, y in pts], w, 0.13, rng, c(), lod, ends=False, **k)
        a = 2 * HALF + FRAME
        w, h, o = DOOR[1] + 0.02, DOOR[3] + 0.01, DOOR[1] + 0.10
        q = [(-a, 0), (a, 0), (0, a)] if kind == "gable" else [(-HALF, 0), (HALF, 0), (HALF, H), (-HALF, H)]
        q = with_hole(q, (-w, w, 0.0, h) if kind == "door" else None)
        sheet(m, q, rng, LIME, DEEP, 0.3 if lod == 0 else 0, 0.008 if lod == 0 else 0, seed=9, vary=0.02)
        if kind == "gable":
            post([(-a + 0.1, 0.02), (a - 0.1, 0.02)], 0.20)
            post([(-1.35, 0.80), (0, 0.84), (1.35, 0.80)], 0.14, DEEP - 0.05)
            for x, y0, y1 in ((0.02, 0.90, a - 0.1), (-0.95, 0.10, 0.76), (0.97, 0.10, 0.76)):
                post([(x, y0), (x, y1)], 0.13)
            return
        post([(-HALF, 0.065), (-w, 0.065)] if kind == "door" else [(-HALF, 0.065), (HALF, 0.065)], 0.13, DEEP - 0.047)
        if kind == "door":
            post([(w, 0.065), (HALF, 0.065)], 0.13, DEEP - 0.047)
            for s in (-1, 1):  # they stand against the stones and frame the way through
                x = s * (o - 0.005)
                beam(
                    m,
                    [(x, 0, 0.32), (x + s * 0.008, h / 2, 0.32), (x, h + 0.02, 0.32)],
                    0.19,
                    0.24,
                    rng,
                    oak(rng, OAK_OLD),
                    lod,
                    ends=False,
                )
            beam(m, [(-o - 0.14, h + 0.10, 0.32), (0, h + 0.13, 0.32), (o + 0.14, h + 0.10, 0.32)], 0.21, 0.26, rng, oak(rng, OAK_OLD), lod)
            return
        for x, y in ((-HALF + 0.07, 0.0), (0.05, 0.98), (HALF - 0.07, 0.0)):
            post([(x, y), (x + 0.01, H / 2), (x, H - 0.08)], 0.13)
        post([(-HALF + 0.12, 0.92), (HALF - 0.12, 0.94)], 0.11, DEEP - 0.05)
        post([(0.10, 2.20), (0.62, 2.85), (HALF - 0.13, H - 0.25)], 0.11, DEEP - 0.052)

    return make


def inner_half(m, lod, rng):  # half a cell wide: where a wall ends at another one between the lines
    if lod == 2:
        return
    e = HALF / 2
    for flip in (False, True):
        q = with_hole([(-e, 0), (e, 0), (e, UP), (-e, UP)], None)
        sheet(m, q, rng, LIME, -0.05 if flip else 0.05, 0.3 if lod == 0 else 0, 0.006 if lod == 0 else 0, flip=flip, seed=9, vary=0.02)
    c = lambda: oak(rng, OAK_DARK)
    for x in (-e + 0.07, e - 0.07):
        beam(m, [(x, 0, 0), (x + rng.uniform(-0.012, 0.012), UP / 2, 0), (x, UP, 0)], 0.13, 0.128, rng, c(), lod, ends=False)
    for y in (0.065, 1.42, UP - 0.07):
        beam(m, [(-e, y, 0), (e, y, 0)], 0.13, 0.132 if y != 1.42 else 0.122, rng, c(), lod, ends=False)
    beam(m, [(-e + 0.12, 1.55, 0), (0.0, 2.3, 0), (e - 0.12, UP - 0.16, 0)], 0.10, 0.118, rng, c(), lod, ends=False)


def inner_boards(m, lod, rng):  # upright boards on two rails, outside is the smoother side
    if lod == 2:
        return
    x = -HALF
    for w in fit([0.24, 0.31, 0.22, 0.28, 0.33, 0.26, 0.36], 2 * HALF):
        board(
            m,
            x + 0.002,
            x + w - 0.002,
            0.0,
            UP - rng.uniform(0, 0.02),
            0.022 + rng.uniform(-0.003, 0.003),
            0.036,
            rng,
            oak(rng, OAK_OLD),
            lod,
        )
        x += w
    for y in (0.42, UP / 2, UP - 0.55):
        beam(m, [(-HALF, y, -0.035), (HALF, y, -0.035)], 0.12, 0.05, rng, oak(rng, OAK_DARK), lod, ends=False)


def door_in(m, lod, rng):  # a leaf for the inner door. Origin: the hinge
    L, y1 = INNER_LEAF
    if lod == 2:
        return box(m, 0, L, 0.03, y1, -0.025, 0.025, OAK, "oak")
    x = 0.0
    for w in fit([0.235, 0.20, 0.265, 0.22, 0.25], L):
        board(
            m,
            x + 0.001,
            x + w - 0.001,
            0.03 + rng.uniform(0, 0.008),
            y1,
            0.020 + rng.uniform(-0.002, 0.003),
            0.030,
            rng,
            oak(rng, OAK),
            lod,
        )
        x += w
    box(m, 0.01, L - 0.01, 0.05, y1 - 0.02, 0.0, 0.007, OAK_DARK * 0.6, "oak")
    low, high = 0.36, y1 - 0.38
    for y in (low, 1.36, high):
        beam(m, [(0.05, y, -0.026), (L - 0.05, y, -0.026)], 0.12, 0.032, rng, oak(rng, OAK_DARK), lod)
    for a, b in ((low + 0.08, 1.28), (1.44, high - 0.08)):
        beam(m, [(0.10, a, -0.026), (L - 0.10, b, -0.026)], 0.11, 0.030, rng, oak(rng, OAK_DARK), lod)
    for y in (low, high):
        iron(m, [(0.0, y, 0.026), (L * 0.32, y, 0.026), (L * 0.6, y, 0.026)], 0.040, 0.008, lod, rng)
    for z in (0.045, -0.055):  # a wooden latch on both sides
        beam(m, [(L - 0.18, 1.06, z), (L - 0.02, 1.06, z)], 0.035, 0.02, rng, oak(rng, OAK_PALE), 1, up=(0, 0, 1))
        block(
            m,
            box8(L - 0.13, L - 0.10, 1.03, 1.09, min(z, z * 0.4), max(z, z * 0.4) + 0.012),
            rng,
            OAK_DARK,
            1,
            bevel=0.004,
            rough=0,
            mat="oak",
        )


def stair(m, lod, rng):
    """as broad as one and a half people, 41 degrees. Its head at the edge of the opening at -x on the next floor, its foot RUN before that on this one; a rail on the side of +z"""
    if lod == 2:
        return
    n = STAIRS["steps"]
    head = -GAP_X
    foot = head + RUN
    at = lambda t: (foot - RUN * t, RISE * t)
    z = WIDE / 2 + 0.035
    run, rise = RUN / n, RISE / n
    for s in (-1, 1):  # the two cheeks, cut out of one tree
        a, b = at(0.006), at(0.968)
        beam(
            m,
            [(a[0], a[1] + 0.05, s * z), (at(0.5)[0], at(0.5)[1] + 0.05, s * z), (b[0], b[1] + 0.05, s * z)],
            0.070,
            0.34,
            rng,
            oak(rng, OAK_OLD),
            lod,
            up=(0, 1, 0),
            edge=0.012,
            wave=0.006,
            taper=[1.0, 0.96, 1.0],
        )
    c = oak(rng, OAK)
    for i in range(1, n):
        x = foot - run * (i - 0.5)
        y = rise * i
        hollow = 0.008 + 0.006 * hashf(i, 3, 1, 7)
        w = WIDE / 2
        pts = [(x, y - 0.024, -w), (x, y - 0.024 - hollow, 0.0), (x, y - 0.024, w)]  # hollow in the middle from many feet
        beam(m, pts, run + 0.045, 0.046, rng, c * rng.uniform(0.92, 1.08), lod, up=(0, 1, 0), edge=0.010, step=0.20, wave=0.002)
        x1 = foot - run * i + 0.018  # the board between this tread and the next one: nobody looks through or steps through
        quad(m, [(x1, y - 0.01, w), (x1, y - 0.01, -w), (x1, y + rise - 0.04, -w), (x1, y + rise - 0.04, w)], c * 0.72, "oak")
        quad(
            m,
            [(x1 - 0.02, y - 0.05, -w), (x1 - 0.02, y - 0.05, w), (x1 - 0.02, y + rise - 0.04, w), (x1 - 0.02, y + rise - 0.04, -w)],
            c * 0.6,
            "oak",
        )
    x1 = foot + 0.008
    quad(m, [(x1, 0.0, w), (x1, 0.0, -w), (x1, rise - 0.045, -w), (x1, rise - 0.045, w)], c * 0.72, "oak")
    up_ = lambda t, h: (at(t)[0], at(t)[1] + h, z)
    p = [up_(0.02, 0.98), up_(0.27, 0.955), up_(0.52, 0.97), up_(0.77, 0.955), up_(1.0, 0.98)]
    beam(m, p, 0.062, 0.065, rng, oak(rng, OAK_PALE), lod, up=(0, 1, 0), edge=0.018)
    beam(m, [up_(0.02, 0.50), up_(0.5, 0.515), up_(1.0, 0.50)], 0.045, 0.06, rng, oak(rng, OAK_DARK), lod, up=(0, 1, 0), edge=0.012)
    for t in (0.02, 0.265, 0.51, 0.755, 0.985):
        x, y = at(t)
        beam(
            m,
            [(x, y - 0.05, z), (x, y + (1.06 if t in (0.02, 0.985) else 0.95), z)],
            0.085 if t in (0.02, 0.985) else 0.06,
            0.07,
            rng,
            oak(rng, OAK_DARK),
            lod,
        )


def boards(m, lod, rng, x0, x1, z0, z1, joists):  # along x; seen from above and from below
    z = z0
    ws = []
    while z1 - z > 1e-6:
        w = rng.uniform(0.23, 0.33)
        w = z1 - z if z1 - z - w < 0.16 else w
        ws.append((z, z + w))
        z += w
    for a, b in ws:
        joint(m, x0, x1, a)
        c = oak(rng) * 0.9
        quad(m, [(x0, LIFT, b), (x1, LIFT, b), (x1, LIFT, a + 0.006), (x0, LIFT, a + 0.006)], c, "oak", at=rng.uniform(0, 9, 2))
        quad(m, [(x0, -0.04, a), (x1, -0.04, a), (x1, -0.04, b), (x0, -0.04, b)], c * 0.7, "oak", at=rng.uniform(0, 9, 2))
    y = -0.04 - JOIST[1] / 2
    for x in joists:
        beam(m, [(x, y, z0), (x, y, z1)], *JOIST, rng, oak(rng, OAK_DARK), lod, up=(0, 1, 0), ends=False, step=2)


def floor_half(m, lod, rng):  # as long as a cell, half as deep
    if lod < 2:
        boards(m, lod, rng, -HALF, HALF, -HALF / 2, HALF / 2, (-HALF / 2, HALF / 2))


def floor_slim(m, lod, rng):  # half as long, as deep as a cell
    if lod < 2:
        boards(m, lod, rng, -HALF / 2, HALF / 2, -HALF, HALF, (0,))


def floor_stair(m, lod, rng):  # as long as the opening for the stairs, a cell deep: the opening lies in the middle, all along x
    if lod == 2:
        return
    many = round(GAP_X * 2 / HALF)
    for a, b in ((-HALF, -GAP_Z), (GAP_Z, HALF)):
        boards(m, lod, rng, -GAP_X, GAP_X, a, b, [-GAP_X + HALF * (k + 0.5) for k in range(many)])
    y, h = -0.05 - JOIST[1] / 2 + 0.03, JOIST[1] + 0.05
    for s in (-1, 1):  # beams round the opening
        c = oak(rng, OAK_OLD)
        beam(m, [(-GAP_X, y, s * (GAP_Z + 0.02)), (GAP_X, y, s * (GAP_Z + 0.02))], 0.07, h, rng, c, lod, up=(0, 1, 0), ends=False)
        beam(
            m,
            [(s * (GAP_X + 0.02), y, -GAP_Z - 0.05), (s * (GAP_X + 0.02), y, GAP_Z + 0.05)],
            0.07,
            h - 0.003,
            rng,
            c,
            lod,
            up=(0, 1, 0),
            ends=False,
        )


def rail(L):  # along x
    def make(m, lod, rng):
        if lod == 2:
            return
        X = L / 2 - 0.05
        beam(
            m,
            [(-X - 0.03, 0.98, 0), (0, 0.995, 0.006), (X + 0.03, 0.98, 0)],
            0.075,
            0.060,
            rng,
            oak(rng, OAK_PALE),
            lod,
            up=(0, 1, 0),
            edge=0.018,
        )
        beam(m, [(-X, 0.13, 0), (X, 0.13, 0)], 0.045, 0.06, rng, oak(rng, OAK_DARK), lod, up=(0, 1, 0))
        n = max(2, int(L / 1.1) + 1)
        for x in np.linspace(-X, X, n):
            beam(m, [(x, -0.20, 0), (x, 0.97, 0)], 0.085, 0.085, rng, oak(rng, OAK_DARK), lod, edge=0.014)
        k = int(L / 0.155)
        for i in range(k):  # sticks as they grew
            x = -X + 2 * X * (i + 1) / (k + 1)
            beam(
                m,
                [(x, 0.13, 0), (x + rng.uniform(-0.018, 0.018), 0.55, rng.uniform(-0.01, 0.01)), (x, 0.97, 0)],
                0.028,
                0.028,
                rng,
                oak(rng, OAK_OLD),
                1,
                edge=0.008,
                ends=False,
            )

    return make


GIRDER = (-0.04 - JOIST[1] - 0.23 * STRONG / 2 + 0.01, 0.24 * STRONG, 0.23 * STRONG)  # its middle below the floor above, wide, high


def girder(m, lod, rng):  # along x below the joists; y = 0 is the floor above
    if lod < 2:
        y, w, h = GIRDER
        beam(
            m,
            [(-HALF, y, 0), (0, y - 0.005, 0.004), (HALF, y, 0)],
            w,
            h,
            rng,
            oak(rng, OAK_OLD),
            lod,
            up=(0, 1, 0),
            ends=False,
            edge=0.030,
            wave=0.009,
        )


def smoke_hood(
    m, lod, rng
):  # over a forge: rods and clay on a frame of oak, limewashed, black inside. z = 0 the middle of the flue it carries, + z the room
    if lod == 2:
        return
    back, low = -0.66 * BIG, 2.15
    oak_ = lambda c: oak(rng, c)
    A, B = (13, 29) if lod == 0 else (6, 15)
    t = np.linspace(0, 1, A)[:, None]
    wide, front = 0.93 + (FLUE_X + 0.03 - 0.93) * t**0.8, 0.62 + (FLUE_Z + 0.02 - 0.62) * t
    y = low + (H - low) * t
    u = np.linspace(0, 1, B)[None]
    long = 2 * (front - back) + 2 * wide  # along its three sides, the corners round
    way = u * long
    r = 0.13
    x = np.where(way < front - back, -wide, np.where(way > long - (front - back), wide, way - (front - back) - wide))
    z = np.where(way < front - back, back + way, np.where(way > long - (front - back), back + long - way, front))
    k = np.hypot(np.maximum(np.abs(x) - (wide - r), 0), np.maximum(z - (front - r), 0))
    f = np.where((np.abs(x) > wide - r) & (z > front - r), r / np.maximum(k, 1e-6), 1.0)
    x = np.sign(x) * np.where(np.abs(x) > wide - r, wide - r + (np.abs(x) - wide + r) * np.minimum(f, 1), np.abs(x))
    z = np.where(z > front - r, front - r + (z - front + r) * np.minimum(f, 1), z)
    P = np.stack([x, np.broadcast_to(y, x.shape), z], -1)
    dent = noise3(P.reshape(-1, 3) * 2.1, 77).reshape(x.shape) + 0.5 * noise3(P.reshape(-1, 3) * 5.3, 78).reshape(x.shape)
    N = unit(np.stack([x / np.maximum(wide, 0.1) ** 2 * 0.5, 0.25 * np.ones_like(x), np.maximum(z, 0) * 1.2], -1).reshape(-1, 3)).reshape(
        P.shape
    )
    P = P + N * (0.022 * dent * np.clip((1 - np.abs(2 * t - 1)) * 4, 0, 1))[..., None]
    dx, dy = np.gradient(P, axis=1), np.gradient(P, axis=0)
    n = unit(np.cross(dx, dy).reshape(-1, 3))
    i = (np.arange(A - 1)[:, None] * B + np.arange(B - 1)).ravel()
    g = np.concatenate([np.stack([i, i + 1, i + B + 1], 1), np.stack([i, i + B + 1, i + B], 1)])
    soot = 1 - 0.55 * np.exp(-(y - low) / 0.22) * np.ones_like(x) - 0.10 * np.clip(dent, -1, 1)
    c = rgb("#c4aa80")[None] * soot.reshape(-1, 1)
    uv = np.stack([way.reshape(-1), np.broadcast_to(y, x.shape).reshape(-1)], 1)
    m.add(P.reshape(-1, 3), n, uv, c, g, "plaster", WASH)
    m.add(P.reshape(-1, 3) - n * 0.05, -n, uv, np.full_like(c, 0.035), g[:, ::-1], "plaster")
    e = 0.06  # the frame at its foot
    for a, b in (((-0.93, back), (-0.93, 0.64)), ((0.93, back), (0.93, 0.64)), ((-1.02, 0.62), (1.02, 0.62))):
        beam(m, [(a[0], low - e / 2, a[1]), (b[0], low - e / 2, b[1])], 0.13, 0.15, rng, oak_(OAK_OLD) * 0.8, lod, up=(0, 1, 0), edge=0.02)
    for s_ in (-1, 1):  # what carries hood and flue: two arms in the wall with a grown knee below each, two beams across them
        q = s_ * 1.02
        beam(m, [(q, H - 0.27, back - 0.02), (q, H - 0.265, 0.80)], 0.16, 0.18, rng, oak_(OAK_OLD), lod, up=(0, 1, 0), edge=0.026)
        beam(
            m,
            [(q, 2.42, back + 0.05), (q, 2.86, back + 0.24), (q, H - 0.36, 0.30)],
            0.13,
            0.15,
            rng,
            oak_(OAK_DARK),
            lod,
            up=(1, 0, 0),
            edge=0.03,
            wave=0.01,
        )
    for z_ in (FLUE_Z + 0.13, back + 0.14):
        beam(
            m,
            [(-1.16, H - 0.10, z_), (0, H - 0.095, z_), (1.16, H - 0.10, z_)],
            0.17,
            0.17,
            rng,
            oak_(OAK_OLD),
            lod,
            up=(0, 1, 0),
            edge=0.026,
        )


def prop(m, lod, rng):  # a post in the room that carries the girder
    if lod == 2:
        return
    top = H + GIRDER[0] - GIRDER[2] / 2 + 0.02
    block(m, box8(-0.20, 0.20, -0.02, 0.10, -0.20, 0.20), rng, tint(rng), lod, bevel=0.024, rough=0.012, div=0.15)
    beam(
        m,
        [(0, 0.09, 0), (0.012, top * 0.45, 0.006), (0, top, 0)],
        0.20 * STRONG,
        0.20 * STRONG,
        rng,
        oak(rng, OAK_OLD),
        lod,
        edge=0.038,
        wave=0.010,
        taper=[1.1, 0.95, 0.93, 1.05],
    )
    for s in (-1, 1):
        beam(m, [(s * 0.07, top - 0.72, 0), (s * 0.30, top - 0.32, 0), (s * 0.68, top + 0.02, 0)], 0.12, 0.13, rng, oak(rng, OAK_DARK), lod)


def tie(cells):  # a beam across a room that is open to the roof, with a short post on it; y = 0 is the top of the wall
    a = cells * HALF + FRAME

    def make(m, lod, rng):
        if lod == 2:
            return
        beam(
            m,
            [(0, 0.02, -a + 0.1), (0.01, 0.055, 0), (0, 0.02, a - 0.1)],
            0.19 * STRONG,
            0.20 * STRONG,
            rng,
            oak(rng, OAK_OLD),
            lod,
            up=(0, 1, 0),
            ends=False,
            edge=0.026,
            wave=0.010,
        )
        beam(m, [(0, 0.12, 0), (0, a - 0.14, 0)], 0.17, 0.17, rng, oak(rng, OAK_DARK), lod, edge=0.02)
        k = a / 2.3
        for s in (-1, 1):
            beam(
                m,
                [(0, a * 0.38, s * 0.05), (0, a * 0.38 + 0.48 * k, s * 0.34 * k), (0, a - 0.85 * k, s * 0.72 * k)],
                0.11,
                0.13,
                rng,
                oak(rng, OAK_DARK),
                lod,
                up=(1, 0, 0),
            )
            beam(
                m,
                [(0, -0.72, s * (a - 0.36)), (0, -0.24, s * (a - 0.58)), (0, -0.06, s * (a - 1.15))],
                0.12,
                0.13,
                rng,
                oak(rng, OAK_DARK),
                lod,
                up=(1, 0, 0),
            )

    return make


RAMP = [
    np.array(
        [
            [x, y - d, z]
            for z in (-WIDE / 2 - 0.05, WIDE / 2 + 0.05)
            for x, y in ((RUN - GAP_X + 0.05, 0.0), (-GAP_X, H))
            for d in (0.0, 0.16)
        ]
    )
]


L_, R_ = INNER_LEAF[0], GAP_X * 2
ROOMS = {
    "inner_a": (inner("a"), [cube(-HALF, HALF, 0, UP, -0.065, 0.065)], []),
    "inner_b": (inner("b"), [cube(-HALF, HALF, 0, UP, -0.065, 0.065)], []),
    "inner_half": (inner_half, [cube(-HALF / 2, HALF / 2, 0, UP, -0.065, 0.065)], []),
    "inner_door": (inner("door"), holes(INNER, UP, -0.075, 0.075), []),
    "lining": (lining("wall"), [cube(-HALF, HALF, 0, H, 0.2, DEEP + 0.01)], []),
    "lining_door": (lining("door"), holes((-DOOR[1], DOOR[1], 0.0, DOOR[3]), H, 0.2, DEEP + 0.02), []),
    "lining_gable": (lining("gable"), [], []),
    "inner_boards": (inner_boards, [cube(-HALF, HALF, 0, UP, -0.06, 0.03)], []),
    "door_in": (
        door_in,
        [cube(0, L_, 0.03, INNER_LEAF[1], -0.035, 0.035)],
        [use("open", (L_ - 0.09, 1.04, 0), 180, (L_ / 2, 0, 0.75)), use("open", (L_ - 0.09, 1.04, 0), 0, (L_ / 2, 0, -0.75))],
    ),
    "stair": (stair, RAMP, []),
    "floor_half": (floor_half, [slab(-HALF, HALF, -HALF / 2, HALF / 2)], []),
    "floor_slim": (floor_slim, [slab(-HALF / 2, HALF / 2, -HALF, HALF)], []),
    "floor_stair": (floor_stair, [slab(-GAP_X, GAP_X, -HALF, -GAP_Z), slab(-GAP_X, GAP_X, GAP_Z, HALF)], []),
    "rail_long": (
        rail(R_),
        [cube(-R_ / 2, R_ / 2, 0.35, 1.05, -0.035, 0.035)],
        [],
    ),  # the body begins higher: a head passes below its edge on the stairs
    "rail_short": (rail(2 * GAP_Z + 0.08), [cube(-GAP_Z, GAP_Z, 0.35, 1.05, -0.035, 0.035)], []),
    "smoke_hood": (smoke_hood, [cube(-0.95, 0.95, 2.1, H, -0.66 * BIG, 0.66)], []),
    "girder": (girder, [cube(-HALF, HALF, GIRDER[0] - GIRDER[2] / 2, -0.2, -GIRDER[1] / 2, GIRDER[1] / 2)], []),
    "prop": (prop, [cube(-0.15, 0.15, 0, H - 0.6, -0.15, 0.15)], []),
    **{f"tie_{c}": (tie(c), [], []) for c in sorted({c for _, c in roofs()})},
}
