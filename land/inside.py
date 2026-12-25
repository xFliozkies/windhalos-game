"""The hollow mountain: a ring of rock with one crack in it, and in its wide inside the hill with the shard. Everything about their shape and place stands here.
ground.py takes the heights from here, cliffs.py the outline of the walls, slabs.py the great slabs of the hill."""

import numpy as np
from scipy import spatial
from noise import spline, smooth, ridged, grad

# ---- the mountain
MIDDLE = (60.0, -1060.0)
OUTER = (765.0, 650.0)  # half its size: across the view, along the view
INNER = (600.0, 500.0)
FLOOR = 6.0  # height of the ground in the crack
CRACK = [(8, -372), (12, -408), (-7, -446), (17, -486), (-3, -526), (10, -566), (12, -600)]  # it bends, so that nobody sees through
HALF = 12.5  # half the width of the crack at the top of its walls
FOG = (4.0, -492.0)  # here one sees nothing
WAY_IN = spline(CRACK, 1.0)
_way_in = spatial.cKDTree(WAY_IN)


def rim():  # once round the outside, in through the crack, once round the inside the other way, out through the crack
    def arc(size, k, a0, a1, n):
        a = np.radians(np.linspace(a0, a1, n))
        w = 1 + 0.030 * np.sin(3 * a + k) + 0.022 * np.sin(7 * a + 2.1 * k) + 0.012 * np.sin(13 * a + k)
        w = 1 + (w - 1) * smooth(4, 22, np.abs(np.degrees(np.angle(np.exp(1j * (a - np.radians(94)))))))
        return [(MIDDLE[0] + size[0] * w[i] * np.cos(a[i]), MIDDLE[1] + size[1] * w[i] * np.sin(a[i])) for i in range(n)]

    c = spline(CRACK, 1.0)
    c = c[(c[:, 1] < -422) & (c[:, 1] > -546)][::14]
    out = arc(OUTER, 1.0, 92.9, 94.9 - 360, 74)  # from the right lip of the crack over east and north to the left lip
    left = [(x - HALF, z) for x, z in c]
    inn = arc(INNER, 4.0, 96.0, 93.6 + 360, 60)
    right = [(x + HALF, z) for x, z in c[::-1]]
    return [(float(x), float(z)) for x, z in out + left + inn + right]


def tight(x, z):  # inside the crack the rock may stand out only a little, or it would close it
    return 0.16 + 0.84 * smooth(15, 75, _way_in.query(np.stack([x, z], 1))[0])


RING = dict(
    rim=rim(),
    top=[(-720, 118), (-420, 142), (-160, 158), (-12, 184), (4, 186), (22, 158), (160, 150), (420, 134), (840, 112)],
    foot=[(-720, 13), (0, 12), (840, 14)],
    reach=130.0,
    rag=3.0,
    rise=14.0,
    soft=50.0,
    tight=tight,
)

# ---- the hill
HILL = (40.0, -1170.0)
WIDE = 240.0
HIGH = 215.0
FLAT = 27.0  # the round place at the top
GRADE = 0.21  # how steep the way is on the whole; it winds closer the steeper the hill is
GROUNDS = (
    (0.15, 21.0),
    (0.40, 20.0),
    (0.63, 17.0),
    (0.85, 13.0),
)  # where on the way up a wide, level place lies, and its radius: here something will wait


def profile(r):  # a hill without anything on it
    return FLOOR + HIGH * np.clip(1 - np.maximum(r - FLAT, 0) / (WIDE - FLAT), 0, 1) ** 1.3


def way_up():  # x, z, height, metre by metre; level where the grounds lie
    t = np.linspace(0, 1, 6000)
    r = WIDE + 4 - (WIDE + 4 - FLAT * 0.7) * t
    steep = -np.gradient(profile(r), r)
    a = np.pi / 2 + np.cumsum(np.sqrt(np.maximum((steep / GRADE) ** 2 - 1, 2.0)) / r * np.gradient(r))
    p = np.stack([HILL[0] + r * np.cos(a), HILL[1] + r * np.sin(a)], 1)
    s = np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]
    n = int(s[-1])
    p = np.stack([np.interp(np.arange(n), s, p[:, k]) for k in (0, 1)], 1)
    t = np.interp(np.arange(n), s, t)
    rise = np.gradient(profile(np.hypot(p[:, 0] - HILL[0], p[:, 1] - HILL[1])))
    for at, wide in GROUNDS:
        rise = rise * smooth(wide * 0.8, wide * 1.3, np.abs(np.arange(n) - at_metre(t, at)))
    y = np.cumsum(rise)
    return np.c_[p, FLOOR + y * HIGH / y[-1]], t


def at_metre(t, at):
    return int(np.argmin(np.abs(t - at)))


UP, _t = way_up()
_up = spatial.cKDTree(UP[:, :2])
PLACES = [(*UP[at_metre(_t, at)], wide) for at, wide in GROUNDS]  # x, z, height, radius


def hill(x, z, h):  # h: the plain without the hill
    m = (np.abs(x - HILL[0]) < WIDE + 40) & (np.abs(z - HILL[1]) < WIDE + 40)
    if not m.any():
        return h
    p, q, g = x[m], z[m], h[m]
    r = np.hypot(p - HILL[0], q - HILL[1])
    r = r * (1 + 0.07 * grad(p / 85, q / 85, 301) * smooth(30, 90, r))
    y = np.maximum(profile(r) + 5.5 * ridged(p, q, 60, 303, 3) * smooth(FLAT, 60, r) * (1 - smooth(WIDE * 0.8, WIDE, r)), g)
    d, i = _up.query(np.stack([p, q], 1))
    w = 1 - smooth(4.5, 15, d + 1.5 * grad(p / 11, q / 11, 305))
    y = y * (1 - w) + np.maximum(UP[i, 2], g * (i < 30)) * w
    for a, b, high, wide in PLACES:
        w = 1 - smooth(wide, wide + 11, np.hypot(p - a, q - b) + 2.5 * grad(p / 9, q / 9, 307))
        y = y * (1 - w) + (high + 0.15 * grad(p / 7, q / 7, 309)) * w
    w = 1 - smooth(FLAT - 3, FLAT + 2, r)
    y = y * (1 - w) + (FLOOR + HIGH) * w
    h = h.copy()
    h[m] = y
    return h


def great_slabs():  # x, z, width, thickness, length, turn, lean: they burst out of the hill; none stands on the way or hangs too low over it
    r = np.random.default_rng(77)
    out = []
    for n, dist, wide, thick, long, lean in (
        (12, 188, (42, 60), (20, 28), (80, 125), (1.02, 1.25)),
        (10, 128, (34, 48), (16, 23), (75, 105), (0.78, 1.02)),
        (9, 80, (22, 32), (12, 16), (58, 85), (0.42, 0.72)),
        (8, 40, (11, 16), (7, 9), (38, 62), (0.12, 0.30)),
        # and the body of the hill: blocks that hardly stand out of it
        (17, 212, (24, 38), (14, 20), (26, 40), (0.35, 0.75)),
        (17, 170, (24, 36), (14, 20), (34, 50), (0.30, 0.60)),
        (15, 130, (22, 32), (13, 18), (36, 52), (0.25, 0.50)),
        (13, 96, (18, 26), (11, 15), (34, 50), (0.20, 0.45)),
        (11, 62, (13, 19), (9, 12), (30, 44), (0.12, 0.35)),
    ):
        for k in range(n):
            for _ in range(60):
                a = 2 * np.pi * (k + r.uniform(-0.45, 0.45)) / n
                d = dist * r.uniform(0.88, 1.12)
                w, t, l, e = r.uniform(*wide), r.uniform(*thick), r.uniform(*long), r.uniform(*lean)
                x, z = HILL[0] + d * np.cos(a), HILL[1] + d * np.sin(a)
                u = np.linspace(-0.15, 1.05, 30) * l
                q = np.stack([x + np.cos(a) * np.sin(e) * u, z + np.sin(a) * np.sin(e) * u], 1)
                y = profile(np.array([d]))[0] + np.cos(e) * u
                far, i = _up.query(q)
                over = y - t * 0.62 - UP[i, 2]
                blocks = (far < w * 0.55 + 3.5) & (over < 5.0)
                ground_ = any(
                    np.hypot(q[:, 0] - p[0], q[:, 1] - p[1])[(y - t * 0.62 - p[2]) < 5.0].min(initial=99) < p[3] + w * 0.5 for p in PLACES
                )
                near = any(np.hypot(x - o[0], z - o[1]) < (w + o[2]) * (0.42 if long[1] > 55 else 0.30) for o in out)
                if not blocks.any() and not ground_ and not near:
                    out.append((x, z, w, t, l, float(np.arctan2(np.cos(a), np.sin(a))), e))
                    break
    return out


GREAT = great_slabs()
