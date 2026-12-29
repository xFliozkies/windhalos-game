"""What grows in the desert: date palms, umbrella acacias, scrub, dry grass, barrel cacti, prickly pears, reeds. Writes plants.bin (every plant in three levels: name_0 near, _1, _2 far), grown.bin (where each one stands),
and what the water of the oasis mirrors: oasis.png (its trees, side by side) and oasis.json (where they stand, and the ridge round it).
Colors stand in the points themselves. The two large numbers of a point: how far the wind bends it (0 at the ground), and how much it flutters."""

from concurrent.futures import ProcessPoolExecutor

import numpy as np

import dune_plan as P
from dune_mesh import Land, write_pieces, write_places
from noise import grad

UP = np.array([0.0, 1.0, 0.0])


def rgb(h):
    return np.array([int(h[i : i + 2], 16) for i in (1, 3, 5)], float) / 255


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


class Plant:
    def __init__(self):
        self.q, self.n = [], 0

    def add(self, p, n, c, open_, bend, flutter, t):
        p, k = np.asarray(p, float), len(p)
        c = np.broadcast_to(c, (k, 3))
        a = np.broadcast_to(np.asarray(open_, float), (k,))
        uv = np.stack([np.broadcast_to(bend, (k,)), np.broadcast_to(flutter, (k,))], 1)
        self.q.append(
            (p, unit(np.broadcast_to(n, (k, 3)).astype(float)), np.concatenate([c, a[:, None]], 1), uv, np.asarray(t, int) + self.n)
        )
        self.n += k

    def done(self, name):
        p, n, c, uv, t = [np.concatenate(k) for k in zip(*self.q)]
        out = np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]])
        wrong = (out * n[t].mean(1)).sum(1) > 0  # clockwise is the front
        t[wrong] = t[wrong][:, ::-1]
        return name, p, n, (np.clip(c, 0, 1) * 255 + 0.5).astype(np.uint8), uv, t

    def tube(
        self, path, wide, sides, c, open_, bend, flutter=0.0, bump=None
    ):  # a stem along points; wide, c, bend: one value for each point
        path = np.asarray(path, float)
        k = len(path)
        along = unit(np.gradient(path, axis=0))
        side = unit(np.cross(along, np.where(np.abs(along[:, 1:2]) > 0.9, [[1.0, 0, 0]], [[0, 1.0, 0]])))
        other = np.cross(along, side)
        a = np.arange(sides) * 2 * np.pi / sides
        o = side[:, None] * np.cos(a)[None, :, None] + other[:, None] * np.sin(a)[None, :, None]
        w = np.broadcast_to(np.asarray(wide, float), (k,))[:, None, None]
        if bump is not None:
            w = w * bump(np.arange(k)[:, None], a[None])[..., None]
        p = (path[:, None] + o * w).reshape(-1, 3)
        i, j = np.meshgrid(np.arange(k - 1), np.arange(sides), indexing="ij")
        q = [(i + a_) * sides + (j + b_) % sides for a_, b_ in ((0, 0), (0, 1), (1, 1), (1, 0))]
        t = np.concatenate([np.stack([q[0], q[1], q[2]], -1).reshape(-1, 3), np.stack([q[0], q[2], q[3]], -1).reshape(-1, 3)])
        full = lambda v: np.repeat(np.broadcast_to(np.asarray(v, float), (k,)), sides)  # noqa: E731
        c = np.repeat(np.broadcast_to(c, (k, 3)), sides, 0)
        self.add(p, o.reshape(-1, 3), c, full(open_), full(bend), full(flutter), t)

    def kites(self, root, tip, side, c, open_, bend, flutter, n, mid=0.42):  # many small leaves: root, tip and half width across
        k = len(root)
        m = root + (tip - root) * mid
        p = np.stack([root, m + side, tip, m - side], 1).reshape(-1, 3)
        four = lambda v: np.repeat(np.broadcast_to(np.asarray(v, float), (k,)), 4)  # noqa: E731
        i = np.arange(k)[:, None] * 4
        self.add(
            p,
            np.repeat(np.broadcast_to(n, (k, 3)), 4, 0),
            np.repeat(np.broadcast_to(c, (k, 3)), 4, 0),
            four(open_),
            four(bend),
            four(flutter),
            np.concatenate([i + [0, 1, 2], i + [0, 2, 3]]),
        )


def palm(seed, tall, level):
    r, g = np.random.default_rng(seed), Plant()
    k = [30, 14, 6][level]
    t = np.linspace(0, 1, k)
    lean, a = r.uniform(0.06, 0.20) * tall, r.uniform(0, 6.28)
    trunk = np.stack([np.cos(a) * lean * t**1.8, t * tall, np.sin(a) * lean * t**1.8], 1)
    trunk[0, 1] = -0.5
    wide = 0.175 + 0.10 * np.exp(-t * tall / 0.45) + 0.05 * np.exp(-(1 - t) * tall / 0.5)
    wood = rgb("#8a6c4c") * (0.80 + 0.28 * (np.arange(k) % 2)[:, None])
    g.tube(
        trunk,
        wide * (1 + 0.10 * (np.arange(k) % 2)),
        [11, 8, 5][level],
        wood,
        0.55 + 0.4 * t,
        0.35 * t**2,
        bump=(lambda i, b: 1 + 0.07 * np.cos(b * 5 + i * 2.4)) if level == 0 else None,
    )
    top = trunk[-1]
    fronds = 38
    for f in range(fronds):
        q = f / fronds  # 0: the youngest, in the middle; 1: old ones that hang down
        az = f * 2.39996 + r.normal(0, 0.12)
        el = np.radians(80 - 98 * q + r.normal(0, 5))
        long = tall * 0.0 + r.uniform(3.0, 3.6) * (0.72 + 0.28 * min(q * 4, 1))
        dead = q > 0.90
        steps = [13, 9, 5][level]
        d = np.array([np.cos(az) * np.cos(el), np.sin(el), np.sin(az) * np.cos(el)])
        p, rib = top + d * 0.12 - [0, 0.25 * q, 0], []
        for i in range(steps):  # gravity bends it, the more the farther out
            rib.append(p)
            d = unit(d + np.array([0, -1.9 / steps * (0.35 + 0.9 * i / steps), 0]) * (1.25 if dead else 0.92))
            p = p + d * long / (steps - 1)
        rib = np.array(rib)
        s = np.linspace(0, 1, steps)
        bend = 0.35 + 0.75 * s**1.4
        green = rgb("#6f7c35") * (1 - 0.35 * q) + rgb("#4f6427") * 0.35 * q
        green = green * r.uniform(0.88, 1.12) if not dead else rgb("#a98a55") * r.uniform(0.8, 1.05)
        if level < 2:
            g.tube(rib, 0.028 * (1 - 0.8 * s), 3, rgb("#9a9450") if not dead else rgb("#8f7448"), 0.8, bend)
        many = [40, 17, 6][level]
        u = np.linspace(0.10, 0.99, many)
        at = np.stack([np.interp(u, s, rib[:, c]) for c in range(3)], 1)
        way = unit(np.stack([np.interp(u, s, np.gradient(rib[:, c])) for c in range(3)], 1))
        out = unit(np.cross(way, UP))
        up = np.cross(out, way)
        size = 0.62 * np.sin(np.pi * (0.10 + 0.86 * u)) ** 0.55
        for sign in (-1, 1):
            tilt = r.normal(0, 0.10, many)[:, None]
            to = unit(way * (0.75 + 0.6 * u[:, None]) + out * sign * (1.0 - 0.35 * u[:, None]) + up * (0.32 + tilt))
            tip = at + to * size[:, None] * r.uniform(0.9, 1.1, many)[:, None] - [0, 0.10 if not dead else 0.3, 0]
            across = unit(np.cross(to, up)) * ([0.021, 0.056, 0.21][level])
            n = unit(up + out * sign * -0.35 + UP * 0.5)
            shade = green * r.uniform(0.85, 1.15, many)[:, None]
            g.kites(at, tip, across, shade, 0.55 + 0.45 * u, np.interp(u, s, bend) + 0.12, 0.6, n, 0.35)
    if level < 2:  # dates
        for f in range(5):
            az = f * 1.257 + 0.4
            d = np.array([np.cos(az), 0, np.sin(az)])
            path = np.array(
                [top - [0, 0.1, 0], top + d * 0.38 + [0, 0.05, 0], top + d * 0.62 - [0, 0.35, 0], top + d * 0.66 - [0, 0.85, 0]]
            )
            g.tube(
                path, [0.02, 0.02, 0.10, 0.05], 5, np.array([rgb("#b98a3a"), rgb("#b98a3a"), rgb("#9a5426"), rgb("#7d3f1e")]), 0.55, 0.42
            )
    return g


def acacia(seed, level):
    r, g = np.random.default_rng(seed), Plant()
    bark, roof = rgb("#6b5340"), 4.5
    first = np.array([[0, -0.4, 0], [0.05, 0.6, 0.02], [0.22, 1.3, -0.05], [0.18, 1.9, 0.08]])
    g.tube(first, [0.36, 0.23, 0.19, 0.19], [9, 7, 5][level], bark, 0.6, [0, 0.01, 0.03, 0.05])
    pads = []
    for b in range(6):
        az = b * 1.047 + r.normal(0, 0.18)
        far = r.uniform(1.6, 2.9)
        end = np.array([np.cos(az) * far, roof - r.uniform(0.2, 0.7), np.sin(az) * far])
        a = first[-1] - [0, 0.1, 0]
        path = np.array([a + (end - a) * [t, t**0.72, t] for t in np.linspace(0, 1, [7, 5, 3][level])])
        g.tube(path, np.linspace(0.125, 0.045, len(path)), [6, 5, 3][level], bark, 0.55, np.linspace(0.05, 0.22, len(path)))
        for c in range(4):
            a2, f2 = az + r.normal(0, 0.75), r.uniform(0.5, 1.7)
            e = end + [np.cos(a2) * f2, r.uniform(0.15, 0.55), np.sin(a2) * f2]
            m = path[-2] * 0.4 + path[-1] * 0.6
            if level < 2:
                g.tube(np.array([m, (m + e) / 2 + [0, 0.12, 0], e]), [0.045, 0.03, 0.014], 4 - level, bark, 0.5, [0.18, 0.24, 0.32])
            pads.append((e, r.uniform(0.75, 1.25)))
    pads.append((np.array([0, roof + 0.25, 0]), 1.3))
    for e, wide in pads:
        n = int([260, 84, 26][level] * wide**2)
        size = [0.075, 0.135, 0.27][level]
        d = unit(r.normal(size=(n, 3)) * [1, 0.55, 1]) * r.random(n)[:, None] ** 0.42 * [wide, 0.27, wide]
        root = e + d
        to = unit(r.normal(size=(n, 3)) * [1, 0.45, 1] + d)
        across = unit(np.cross(to, unit(r.normal(size=(n, 3)) + UP * 1.5))) * size * 0.45
        high = d[:, 1] / 0.27
        c = rgb("#5f6b2f") * (0.80 + 0.22 * high[:, None]) * r.uniform(0.82, 1.2, n)[:, None]
        g.kites(
            root, root + to * size * 1.7, across, c, np.clip(0.62 + 0.38 * high, 0.2, 1), 0.34, 0.9, unit(d / [wide, 0.27, wide] + UP * 0.9)
        )
    return g


def scrub(seed, level, green="#7f8455", wide=0.75, tall=0.8, leafy=1.0):  # gray-green twigs from one root
    r, g = np.random.default_rng(seed), Plant()
    many = [34, 20, 9][level]
    tips, ways = [], []
    for i in range(many):
        az, far = i * 2.39996 + r.normal(0, 0.3), np.sqrt((i + 0.5) / many) * wide * r.uniform(0.8, 1.15)
        end = np.array([np.cos(az) * far, tall * r.uniform(0.65, 1.05) * (1 - 0.45 * (far / wide) ** 2), np.sin(az) * far])
        t = np.linspace(0, 1, [6, 4, 3][level])[:, None]
        path = end * np.concatenate([t, t**0.75, t], 1) + (r.normal(0, 0.018, (len(t), 3)) if level == 0 else 0)
        path[0] = [0, -0.06, 0]
        g.tube(
            path, np.linspace(0.013, 0.004, len(t)) * [1, 1.5, 2.4][level], 3, rgb("#8d7758"), 0.35 + 0.5 * t[:, 0], 0.30 * t[:, 0] ** 1.5
        )
        n = int([26, 13, 9][level] * leafy)
        u = r.uniform(0.28, 1.0, n)
        tips.append(np.stack([np.interp(u, t[:, 0], path[:, c]) for c in range(3)], 1))
        ways.append(np.repeat(unit(end)[None], n, 0))
    root, way = np.concatenate(tips), np.concatenate(ways)
    n = len(root)
    size = [0.055, 0.095, 0.17][level] * r.uniform(0.7, 1.25, n)[:, None]
    to = unit(way * 0.9 + r.normal(0, 0.75, (n, 3)) + UP * 0.25)
    across = unit(np.cross(to, r.normal(size=(n, 3)))) * size * 0.30
    high = np.clip(root[:, 1] / tall, 0, 1)
    c = rgb(green) * (0.70 + 0.42 * high[:, None]) * r.uniform(0.82, 1.18, n)[:, None]
    g.kites(root, root + to * size * 1.5, across, c, 0.40 + 0.6 * high, 0.30 * high**1.5, 0.35, unit(root * [1, 0.6, 1] + UP * 0.55))
    return g


def tuft(seed, level, tall=0.55, wide=0.30, low="#a07c46", tip="#e2c384", many=150):  # dry grass: thin stalks that hang over
    r, g = np.random.default_rng(seed), Plant()
    n = int(many * [1, 0.45, 0.17][level])
    fat = [1, 1.9, 3.9][level] * 0.0028 * (tall / 0.55) ** 0.4
    k = [5, 4, 3][level]
    az, out = r.uniform(0, 6.28, n), r.random(n) ** 0.7
    d = np.stack([np.cos(az), 0 * az, np.sin(az)], 1)
    foot = d * (r.random(n) * wide * 0.33)[:, None]
    long = tall * r.uniform(0.6, 1.12, n) * (1 - 0.25 * out)
    s = np.linspace(0, 1, k)
    p = (
        foot[:, None]
        + d[:, None] * (wide * 1.25 * out)[:, None, None] * (s**1.7)[None, :, None]
        + UP * (long[:, None] * (s - 0.22 * out[:, None] * s**3))[..., None]
    )
    p[:, 0, 1] = -0.03
    face = np.stack([-np.sin(az + r.normal(0, 0.9, n)), 0 * az, np.cos(az)], 1)
    w = fat * (1 - 0.85 * s)[None, :, None] * r.uniform(0.7, 1.3, n)[:, None, None]
    v = np.stack([p - face[:, None] * w, p + face[:, None] * w], 2).reshape(-1, 3)
    a = np.arange(n)[:, None, None] * 2 * k + np.arange(k - 1)[None, :, None] * 2
    t = np.concatenate([a + [0, 1, 3], a + [0, 3, 2]], 1).reshape(-1, 3)
    c = rgb(low) * (1 - s)[None, :, None] + rgb(tip) * s[None, :, None]
    c = np.repeat((c * r.uniform(0.82, 1.15, n)[:, None, None]), 2, 1)
    f = np.repeat(np.broadcast_to(s, (n, k)), 2, 1).ravel()
    normal = np.repeat(np.repeat(unit(d * 0.6 * out[:, None] + UP), k, 0), 2, 0)
    g.add(v, normal, c.reshape(-1, 3), 0.35 + 0.65 * f, 0.34 * f**1.6 * tall / 0.55, 0.25 * f, t)
    return g


def barrel(seed, level, ribs=21, size=0.42):  # a round cactus: deep ribs, and a comb of spines on each
    r, g = np.random.default_rng(seed), Plant()
    rows, each = [(17, 4), (9, 2), (6, 1)][level]
    ribs = ribs if level < 2 else 12
    cols = ribs * each
    lat = np.linspace(-0.62, np.pi / 2 - 0.03, rows)
    a = np.arange(cols) * 2 * np.pi / cols
    wave = np.array([1.0, 0.90, 0.80, 0.90] if each == 4 else [1.0, 0.82] if each == 2 else [0.93])[np.arange(cols) % each]
    x = np.cos(lat)[:, None] * (1 + (wave - 1) * np.cos(lat * 0.85)[:, None]) * size
    p = np.stack([x * np.cos(a), np.repeat((np.sin(lat) * size * 1.02 + size * 0.50)[:, None], cols, 1), x * np.sin(a)], -1)
    p[-1, :, 1] -= size * 0.05
    slope = (np.roll(wave, -1) - np.roll(wave, 1)) * each * 0.85 if each > 1 else 0 * wave
    side = np.stack([-np.sin(a), 0 * a, np.cos(a)], 1)
    n = (
        np.stack([np.cos(lat)[:, None] * np.cos(a), np.repeat(np.sin(lat)[:, None], cols, 1), np.cos(lat)[:, None] * np.sin(a)], -1)
        - side[None] * slope[None, :, None] * 1.3
    )
    ridge = (wave - 0.8) / 0.2
    c = rgb("#37481f") * (1 - ridge)[:, None] + rgb("#6b7a38" if level == 0 else "#85873f") * ridge[:, None]
    c = np.repeat(c[None], rows, 0) * (0.86 + 0.20 * np.sin(np.clip(lat, 0, 2)))[:, None, None]
    c[-1] = rgb("#a89a58")
    i, j = np.meshgrid(np.arange(rows - 1), np.arange(cols), indexing="ij")
    q = [(i + u) * cols + (j + v) % cols for u, v in ((0, 0), (0, 1), (1, 1), (1, 0))]
    t = np.concatenate([np.stack([q[0], q[1], q[2]], -1).reshape(-1, 3), np.stack([q[0], q[2], q[3]], -1).reshape(-1, 3)])
    open_ = np.repeat((0.55 + 0.45 * ridge)[None], rows, 0) * np.clip(0.55 + 0.5 * (np.sin(lat) + 0.5), 0.3, 1)[:, None]
    g.add(p.reshape(-1, 3), n.reshape(-1, 3), c.reshape(-1, 3), open_.ravel(), 0.0, 0.0, t)
    if level < 2:
        per, needles = [(15, 6), (8, 3)][level]
        la, aa = np.meshgrid(np.linspace(-0.30, 1.42, per), np.arange(ribs) * 2 * np.pi / ribs, indexing="ij")
        la, aa = np.repeat(la.ravel(), needles), np.repeat(aa.ravel(), needles)
        m = len(la)
        o = np.stack([np.cos(la) * np.cos(aa), np.sin(la), np.cos(la) * np.sin(aa)], 1)
        root = o * size * [1, 1.02, 1] + [0, size * 0.50, 0]
        to = unit(o * 0.7 + r.normal(0, 0.62, (m, 3)))
        long = size * r.uniform(0.13, 0.24, m)[:, None]
        g.kites(
            root - o * 0.005,
            root + to * long,
            unit(np.cross(to, o + 0.01)) * [0.0017, 0.0045][level],
            rgb("#ecd592") * r.uniform(0.8, 1.05, m)[:, None],
            0.95,
            0.0,
            0.0,
            unit(o + UP * 0.4),
            0.15,
        )
    return g


def pear(seed, level):  # prickly pear: flat pads, one on the edge of another, with pink buds
    r, g = np.random.default_rng(seed), Plant()
    pads = [(np.array([0, 0.13, 0.0]), np.radians(r.uniform(-12, 12)), r.uniform(-0.4, 0.4), 0.24)]
    pads += [(np.array([s * 0.24, 0.10, 0.05 * s]), np.radians(r.uniform(18, 34)) * -s, r.uniform(-0.8, 0.8), 0.22) for s in (-1, 1)]
    ends = []
    for i in range(3 + seed % 3 + 5):
        at, lean, turn, size = pads[min(i, len(pads) - 1)]
        for b in range(r.integers(1, 3)):
            e = r.uniform(-0.75, 0.75)
            u = np.array([np.sin(lean + e), np.cos(lean + e)]) * size * np.array([0.80, 1.06]) * 0.93
            top = at + [u[0] * np.cos(turn), u[1], u[0] * np.sin(turn)]
            z = size * r.uniform(0.70, 0.92)
            l2, t2 = lean + e * 0.75, turn + r.normal(0, 0.55)
            if len(pads) < 13:
                pads.append((top + np.array([np.sin(l2) * np.cos(t2), np.cos(l2), np.sin(l2) * np.sin(t2)]) * z * 0.86, l2, t2, z))
    rows, cols = [(9, 14), (6, 9), (4, 6)][level]
    lat, a = np.linspace(-np.pi / 2, np.pi / 2, rows), np.arange(cols) * 2 * np.pi / cols
    for k, (at, lean, turn, size) in enumerate(pads):
        ball = np.stack(
            [np.cos(lat)[:, None] * np.cos(a), np.repeat(np.sin(lat)[:, None], cols, 1), np.cos(lat)[:, None] * np.sin(a)], -1
        ).reshape(-1, 3)
        shape = np.array([0.78, 1.0, 0.17]) * size
        egg = 1 + 0.16 * ball[:, 1:2]
        c, s = np.cos(lean), np.sin(lean)
        ct, st = np.cos(turn), np.sin(turn)
        m = np.array([[c * ct, s * ct, -st], [-s, c, 0], [c * st, s * st, ct]])
        p = (ball * shape * [1, 1, 1] * np.concatenate([egg, 0 * egg + 1, 0 * egg + 1], 1)) @ m.T + at
        n = unit(ball / shape) @ m.T
        i, j = np.meshgrid(np.arange(rows - 1), np.arange(cols), indexing="ij")
        q = [(i + u) * cols + (j + v) % cols for u, v in ((0, 0), (0, 1), (1, 1), (1, 0))]
        t = np.concatenate([np.stack([q[0], q[1], q[2]], -1).reshape(-1, 3), np.stack([q[0], q[2], q[3]], -1).reshape(-1, 3)])
        green = (rgb("#566a33") * 0.6 + rgb("#6f7f40") * 0.4 * r.uniform(0.6, 1.5)) * r.uniform(0.9, 1.1)
        rim = np.abs(ball[:, 0:1]) ** 6 * 0.12
        g.add(p, n, green + rim, np.clip(0.55 + 0.5 * ball[:, 1] * 0.5 + at[1] * 0.5, 0.35, 1), 0.03 * np.clip(p[:, 1], 0, 1), 0.0, t)
        if level == 0:  # little tufts of needles on both faces, in a net
            u, v = np.meshgrid(np.linspace(-0.72, 0.72, 5), np.linspace(-0.78, 0.82, 6))
            u = u + 0.16 * (np.arange(6) % 2)[:, None]
            keep = (u**2 + v**2) < 0.72
            u, v = u[keep], v[keep]
            for f in (-1, 1):
                w = f * np.sqrt(np.maximum(1 - u * u - v * v, 0))
                b = np.stack([u, v, w], 1)
                b = np.repeat(b, 3, 0)
                o = unit(b / shape) @ m.T
                root = (b * shape * np.stack([1 + 0.16 * b[:, 1], 0 * b[:, 1] + 1, 0 * b[:, 1] + 1], 1)) @ m.T + at
                to = unit(o + r.normal(0, 0.55, o.shape))
                g.kites(
                    root, root + to * 0.030, unit(np.cross(to, o + 0.01)) * 0.0016, rgb("#efe0ae"), 0.95, 0.0, 0.0, unit(o + UP * 0.3), 0.2
                )
        ends.append((at + np.array([s * ct, c, s * st]) * size, size, np.array([s * ct, c, s * st]), m))
    for k, (top, size, way, m) in enumerate(ends[3:]):  # buds stand on the rims of the upper pads
        for b in range(r.integers(1, 4)):
            e = r.uniform(-0.6, 0.6)
            d = unit(m @ np.array([np.sin(e), np.cos(e), 0]))
            root = ends[3 + k][0] - way * size + m @ np.array([np.sin(e) * 0.78 * size * 1.1, np.cos(e) * size, 0]) * 0.97
            path = root + d * np.array([0, 0.022, 0.048, 0.066])[:, None]
            g.tube(
                path,
                np.array([0.011, 0.021, 0.019, 0.004]) * [1, 1.1, 1.3][level],
                [7, 5, 3][level],
                np.array([rgb("#8a9450"), rgb("#d2647a"), rgb("#ee8fa0"), rgb("#f6b7bd")]),
                0.95,
                0.03,
            )
    return g


def branch(seed, level):  # of a tree that has long been dead, without a leaf
    r, g = np.random.default_rng(seed), Plant()
    bark = rgb("#8d7f70")

    def limb(at, way, long, wide, deep):
        k = [7, 5, 3][level]
        path = [np.array(at, float)]
        for _ in range(k - 1):
            way = unit(way + r.normal(0, 0.16, 3) + [0, 0.03, 0])
            path.append(path[-1] + way * long / (k - 1))
        path = np.array(path)
        t = np.linspace(0, 1, k)
        g.tube(path, wide * (1 - 0.72 * t), [8, 6, 4][level] if deep == 0 else [5, 4, 3][level], bark * r.uniform(0.85, 1.1), 0.75, 0.0)
        if deep < 2 + (level == 0):
            for i in range(3 if deep else 5):
                u = r.uniform(0.35, 0.98)
                root = np.array([np.interp(u, t, path[:, c]) for c in range(3)])
                limb(
                    root,
                    unit(way + r.normal(0, 0.62, 3) + [0, 0.12, 0]),
                    long * r.uniform(0.32, 0.55),
                    wide * (1 - 0.72 * u) * 0.75,
                    deep + 1,
                )

    limb([0, -0.5, 0], unit(np.array([0.30, 1.0, 0.12])), 3.6, 0.13, 0)
    return g


KINDS = {  # name (6 letters at most): what makes it
    "palm_a": (palm, 3, 8.6),
    "palm_b": (palm, 7, 6.4),
    "palm_c": (palm, 12, 10.2),
    "acacia": (acacia, 5),
    "scrub1": (scrub, 21),
    "scrub2": (scrub, 22, "#8b8a5c", 0.95, 0.62, 0.8),
    "herb": (scrub, 25, "#6c7a3c", 0.55, 0.50, 1.7),
    "grass1": (tuft, 31),
    "grass2": (tuft, 32, 0.40, 0.26, "#a88550", "#dcbd80", 110),
    "reed": (tuft, 33, 1.25, 0.42, "#59652c", "#a9a860", 130),
    "sedge": (tuft, 34, 0.42, 0.34, "#56662c", "#97a052", 170),
    "barrel": (barrel, 41),
    "pear1": (pear, 51),
    "pear2": (pear, 53),
    "branch": (branch, 61),
}


def grown(job):
    name, level = job
    make, seed, *more = KINDS[name]
    g = make(seed, *more, level) if make is palm else make(seed, level, *more)
    return g.done(f"{name}_{level}")


FIRST = [  # those of the first view: kind, x and z from the stand, size
    ("grass1", -9.2, -7.8, 1.30), ("grass1", -10.1, -8.9, 1.15), ("grass2", -6.9, -9.7, 1.2), ("scrub1", -5.7, -9.2, 1.35), ("barrel", -6.4, -8.0, 0.62), ("grass1", -7.2, -6.1, 0.7),
    ("barrel", 4.35, -5.05, 0.80), ("barrel", 3.45, -4.35, 0.50), ("pear1", 5.7, -6.3, 1.05), ("pear2", 6.4, -6.9, 0.8), ("scrub2", 1.5, -5.7, 0.80), ("scrub1", 2.1, -6.2, 0.62),
    ("grass1", 2.75, -3.8, 0.80), ("grass1", 7.9, -6.6, 0.95), ("grass2", 7.4, -7.4, 1.0), ("grass2", 6.0, -3.0, 0.6), ("scrub2", 8.6, -5.7, 0.5),
]  # fmt: skip


def scatter(land, rocks):
    r = np.random.default_rng(92)
    out = {k: [] for k in KINDS}
    ways = np.concatenate(P.WAYS)
    import dune_village as V

    walls = V.footprints()

    def free(x, z, wide):
        if -150 < z < -76 and abs(x - P.CHURCH[0]) < 4 + wide:
            return False
        if np.hypot(x - P.COURT["x"], z - P.COURT["z"]) < 16 + wide or np.hypot(x - P.DOOR["x"], z - P.DOOR["z"]) < 13 + wide:
            return False
        if x < -450 and z > 200 and P.off_routes(x, z) < 2.0 + wide:
            return False
        if abs(x - P.CHURCH[0]) < 10 + wide and abs(z - P.CHURCH[1]) < 12 + wide:
            return False
        if max(abs(x), abs(z)) > 1000 or np.hypot(ways[:, 0] - x, ways[:, 1] - z).min() < 1.3 + wide:
            return False
        a, b = P.turned(x, z, P.GATE)
        if abs(a) < 11 and abs(b) < 7:
            return False
        for x0, x1, z0, z1, at in walls:
            u, v = P.turned(x, z, at)
            if x0 - wide < u < x1 + wide and z0 - wide < v < z1 + (wide + 1.6):
                return False
        return True

    def put(kind, x, z, s, tilt=0.06):
        out[kind].append(
            (
                x,
                float(land.at(x, z)) - 0.02 * s - 0.10 * s * float(land.look(land.steep, x, z)),
                z,
                r.uniform(0, 6.283),
                s * r.uniform(0.92, 1.12),
                r.normal(0, tilt),
                r.normal(0, tilt),
            )
        )

    for kind, x, z, s in FIRST:
        put(kind, P.STAND[0] + x, P.STAND[1] + z, s, 0.02)
    from dune_rocks import WEST

    for kind, x, z, _, s in WEST:  # out of the cleft of the split rock
        if kind == "split":
            put("branch", x, z, 1.75 * s, 0.0)
    e = P.POND
    ring = lambda a, k: (e["x"] + np.cos(a) * e["rx"] * k, e["z"] + np.sin(a) * e["rz"] * k)  # noqa: E731
    from dune_ground import shore

    for kind, a, k, s in (("palm_a", -0.55, 1.42, 1.0), ("palm_c", -0.95, 1.50, 1.0), ("palm_b", -0.25, 1.50, 1.0), ("palm_b", -1.45, 1.55, 0.9), ("palm_a", 0.35, 1.62, 0.9), ("palm_c", 2.65, 1.75, 0.92), ("palm_b", 2.35, 1.65, 0.85), ("palm_b", 3.5, 1.9, 1.05)):  # fmt: skip
        put(kind, *ring(a, k), s, 0.03)
    put("acacia", *ring(-2.5, 1.62), 1.15, 0.0)
    put("acacia", *ring(1.9, 2.2), 0.85, 0.0)
    for _ in range(4200):  # green round the water: reeds in it, sedge and herbs behind them
        x, z = e["x"] + r.normal(0, 1.15) * e["rx"], e["z"] + r.normal(0, 1.25) * e["rz"]
        q = float(shore(np.array([x]), np.array([z]))[0])
        thick = grad(np.array([x / 5]), np.array([z / 5]), 93)[0]
        if not free(x, z, 0.3) or thick < r.uniform(-0.55, 0.35):
            continue
        toward = np.cos(np.arctan2(z - e["z"], x - e["x"]) - np.arctan2(e["bank"][1] - e["z"], e["bank"][0] - e["x"]))
        if toward > 0.55 and q < 2.0:  # from the bank one sees the water
            if q > 1.0 and r.random() < 0.6:
                put("sedge", x, z, r.uniform(0.6, 1.0))
        elif 0.90 < q < 1.10:
            put("reed", x, z, r.uniform(0.65, 1.15))
        elif 1.02 < q < 1.75:
            put(r.choice(["sedge", "sedge", "herb", "herb", "scrub1"]), x, z, r.uniform(0.7, 1.35))
        elif 1.6 < q < 2.4 and r.random() < 0.5:
            put(r.choice(["scrub1", "scrub2", "grass1", "herb"]), x, z, r.uniform(0.7, 1.3))
    for q in rocks:  # beside rocks there is shade and a little water
        x, z, s = q[1], q[3], q[6]
        if np.hypot(x - P.STAND[0], z - P.STAND[1]) < 16:
            continue
        for _ in range(r.integers(0, 4)):
            a, k = r.uniform(0, 6.28), r.uniform(1.1, 2.3) * s
            px, pz = x + np.cos(a) * k, z + np.sin(a) * k
            if free(px, pz, 0.5) and land.look(land.steep, px, pz) < 0.42:
                put(
                    r.choice(
                        ["grass1", "grass2", "scrub1", "scrub2", "barrel", "pear1", "pear2"], p=[0.24, 0.17, 0.14, 0.13, 0.12, 0.12, 0.08]
                    ),
                    px,
                    pz,
                    r.uniform(0.65, 1.35),
                )
    for x, z in (
        (-46, 244),
        (-14, 238),
        (22, 236),
        (30, 200),
        (74, 214),
        (100, 206),
        (-60, 206),
        (8, 176),
        (-96, 200),
        (60, 236),
        (20, 150),
    ):  # and those that the first view needs
        for _ in range(3):
            px, pz = x + r.normal(0, 1.3), z + r.normal(0, 1.3)
            if free(px, pz, 0.5):
                put(r.choice(["pear1", "pear2", "scrub1", "grass1"]), px, pz, r.uniform(0.9, 1.5))
    for _ in range(700):  # lonely ones, in the low land between the dunes
        x, z = r.uniform(-990, 990, 2)
        if land.look(land.wash, x, z) > 0.15 and land.look(land.steep, x, z) < 0.25 and np.hypot(x, z - 300) > 16:
            for _ in range(r.integers(1, 5)):
                px, pz = x + r.normal(0, 3), z + r.normal(0, 3)
                if free(px, pz, 0.6):
                    put(
                        r.choice(["scrub1", "scrub2", "grass1", "grass2", "pear1", "barrel"], p=[0.22, 0.22, 0.24, 0.2, 0.07, 0.05]),
                        px,
                        pz,
                        r.uniform(0.7, 1.4),
                    )
    # Small islands of shade. Keep the sand between them bare.
    for _ in range(90):
        x, z = r.uniform(-950, 950, 2)
        if max(abs(x), abs(z)) < 410 or not free(x, z, 3.0) or land.look(land.steep, x, z) > 0.20:
            continue
        put("acacia", x, z, r.uniform(0.65, 1.1))
        for _ in range(5):
            px, pz = (x, z) + r.normal(0, 3, 2)
            if free(px, pz, 0.6):
                put(r.choice(["scrub1", "scrub2", "grass1"]), px, pz, r.uniform(0.65, 1.15))
    for v in P.VILLAGES.values():  # palms between the houses
        for a, k in ((0.4, 0.62), (2.2, 0.58), (3.9, 0.66), (5.2, 0.95), (1.35, 1.02), (3.1, 1.05)):
            x, z = v["x"] + np.cos(a) * k * v["r"], v["z"] + np.sin(a) * k * v["r"]
            for _ in range(12):
                if free(x, z, 0.7):
                    put(r.choice(["palm_a", "palm_b", "palm_b"]), x, z, r.uniform(0.8, 1.0), 0.03)
                    break
                x, z = x + r.normal(0, 1.5), z + r.normal(0, 1.5)
    return out


def oasis(land, kinds, pieces):
    """What stands round the water, for game/shaders/dune_water.gdshader: a picture of each tree as seen from its middle, and the line of the ridge."""
    import json

    from PIL import Image, ImageDraw

    from where import OUT

    WIDE, HIGH, FINER, EMPTY = 128, 192, 4, 4  # pixels of one picture, how much larger it is painted, and how many stay empty round it
    e, shapes, trees, sheets = P.POND, {q[0]: q[1:] for q in pieces}, [], []
    for name in ("palm_a", "palm_b", "palm_c", "acacia"):
        p, _, c, _, t = shapes[name + "_1"]
        for x, y, z, turn, size, _, _ in kinds[name]:
            if np.hypot(x - e["x"], z - e["z"]) > 45:
                continue
            out = unit(np.array([x - e["x"], z - e["z"]]))  # from the water to the tree
            q = (
                np.stack([p[:, 0] * np.cos(turn) + p[:, 2] * np.sin(turn), p[:, 1], -p[:, 0] * np.sin(turn) + p[:, 2] * np.cos(turn)], 1)
                * size
            )
            u, far = q[:, 2] * out[0] - q[:, 0] * out[1], q[:, 0] * out[0] + q[:, 2] * out[1]
            half, high = np.abs(u).max() * 1.08, (q[:, 1].max() + 0.5) * 1.05
            full = (WIDE * FINER, HIGH * FINER)
            at = np.stack([(u / half * 0.5 + 0.5) * full[0], (1 - (q[:, 1] + 0.5) / high) * full[1]], 1)
            color = (c[t].astype(float).mean(1)[:, :3] * (0.55 + 0.45 * c[t][..., 3:].mean(1) / 255) + 0.5).astype(int)
            sheet = Image.new(
                "RGBA", full, (*color.mean(0).astype(int).tolist(), 0)
            )  # the middle color where nothing is, or the edges would turn dark
            draw = ImageDraw.Draw(sheet)
            for k in np.argsort(-far[t].mean(1), kind="stable"):
                draw.polygon([tuple(v) for v in at[t[k]]], fill=(*color[k].tolist(), 255))
            a = np.asarray(sheet).astype(float).reshape(HIGH, FINER, WIDE, FINER, 4)
            alpha = a[..., 3:].mean((1, 3))
            tone = np.where(alpha > 0, (a[..., :3] * a[..., 3:]).mean((1, 3)) / np.maximum(alpha, 1e-6), a[0, 0, 0, 0, :3])
            alpha[:EMPTY] = 0
            alpha[:, :EMPTY] = 0
            alpha[:, -EMPTY:] = 0
            sheets.append(np.concatenate([tone, alpha], 2))
            trees.append([round(float(v), 3) for v in (x, y, z, half, high)])
    Image.fromarray((np.concatenate(sheets, 1) + 0.5).astype(np.uint8)).save(OUT / "oasis.png")
    away, ridge = np.arange(40.0, 420.0, 1.0), []
    for a in (np.arange(256) + 0.5) * 2 * np.pi / 256:  # from north by east
        up = land.at(e["x"] + np.sin(a) * away, e["z"] - np.cos(a) * away) - e["level"]
        k = int(np.argmax(up / away))
        ridge.append([round(float(up[k]), 2), float(away[k])])
    json.dump(dict(trees=trees, ridge=ridge), open(OUT / "oasis.json", "w"))
    print("round the water:", len(trees), "trees, the ridge %.0f to %.0f m away" % (min(r[1] for r in ridge), max(r[1] for r in ridge)))


def main():
    import json

    from PIL import Image

    from where import OUT

    with ProcessPoolExecutor(4) as e:
        pieces = list(e.map(grown, [(k, l) for k in KINDS for l in range(3)]))
    write_pieces("plants.bin", pieces)
    land = Land()
    land.wash = np.asarray(Image.open(OUT / "fine_grows.png"))[..., 2] / 255
    out = scatter(land, json.load(open(OUT / "rocks.json"))["big"])
    write_places("grown.bin", out)
    oasis(land, out, pieces)


if __name__ == "__main__":
    main()
