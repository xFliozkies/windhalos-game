"""The way of the one who goes ahead over the dunes: from Veyrath past the six wind markers to the bank of the oasis. Writes game/data/dune/way.json, and only reads what is built already:
no height, no stone and no plant is changed for it. Beside the straight lines of ROUTES in dune_plan.py it seeks where one climbs least, between everything that stands there."""

import heapq
import json
import math

import numpy as np

import dune_plan as P
from dune_mesh import Land
from noise import grad
from where import OUT

CELL = 2.0  # metres
STEEP = math.tan(math.radians(22))  # no step along the way is steeper
WIDE = 1.2  # so far from rocks, trunks and houses
LOW = 0.6  # and from what reaches only to the knee
BESIDE = 25.0  # so far from the lines of the plan it may go
UP, ACROSS = 3.0, 0.6  # what a metre costs more: along the slope and across it, both squared
SOFT = 1.6  # and in sand as soft as it gets. Where the land is level nothing else bends the way, and it would run like a ruler
STANDS = 2.2  # metres beside a marker, on the right hand: on the left hang the chimes
FALSE = 9.0  # so far the false one goes from a marker
TRUNKS = dict(
    palm_a=0.4, palm_b=0.4, palm_c=0.4, acacia=0.5, barrel=0.45, pear1=0.6, pear2=0.6, branch=1.2
)  # half as wide as they stand, for size 1
ROCKS = dict(shoulder=(9.6, 4.6), split=(3.6, 2.1), slab_a=(2.0, 1.2), slab_b=(1.6, 1.1), slab_c=(2.3, 1.1))  # the others: 1.3


def places(file):  # kind, x, z, size of everything in grown.bin or stones.bin
    raw = (OUT / file).read_bytes()
    at, out = 4, []
    for _ in range(int.from_bytes(raw[:4], "little")):
        kind = raw[at : at + 8].rstrip(b"\0").decode()
        many = int.from_bytes(raw[at + 8 : at + 12], "little")
        rows = np.frombuffer(raw, np.float32, many * 12, at + 12).reshape(-1, 12)
        at += 12 + many * 48
        out += [(kind, float(q[3]), float(q[7]), float(q[11]), float(np.linalg.norm(q[[0, 4, 8]]))) for q in rows]
    return out


class Ground:
    """What one can walk on. room(): metres to the nearest thing that stands there, less what must stay free beside it."""

    def __init__(self):
        import dune_village as V

        self.land = Land()
        round_ = [(x, z, TRUNKS.get(k, 0.0) * s + (WIDE if k in TRUNKS else LOW)) for k, x, _, z, s in places("grown.bin")]
        round_ += [(x, z, 0.36 * s + LOW) for _, x, _, z, s in places("stones.bin")]
        square = [(x0, x1, z0, z1, at) for x0, x1, z0, z1, at in V.footprints()]
        for kind, x, _, z, turn, _, s in json.loads((OUT / "rocks.json").read_text())["big"]:
            a, b = ROCKS.get(kind, (1.3, 1.3))
            square.append((-a * s, a * s, -b * s, b * s, dict(x=x, z=z, turn=turn)))
        way = P.ROUTES["guide"]
        for i, (x, z) in enumerate(
            way[:-1]
        ):  # the markers, and the chimes beside every other one (dunes() in ../../game/remembrance/desert.gd)
            round_.append((x, z, 0.5 + WIDE))
            if i % 2 == 0:
                a, b = right(way[i], way[i + 1])
                round_.append((x - 2.0 * a, z - 2.0 * b, 1.2 + LOW))
        near = lambda x, z: min(distance(x, z, a, b) for a, b in zip(way, way[1:])) < BESIDE + 25  # noqa: E731
        self.round = np.array([q for q in round_ if near(q[0], q[1])])
        self.square = [q for q in square if near(q[4]["x"], q[4]["z"])]

    def high(self, x, z):
        return np.asarray(self.land.at(x, z), float)

    def room(self, x, z):
        x, z = np.asarray(x, float), np.asarray(z, float)
        out = np.full(x.shape, 1e9)
        for a, b, wide in self.round:
            out = np.minimum(out, np.hypot(x - a, z - b) - wide)
        for x0, x1, z0, z1, at in self.square:
            u, v = P.turned(x, z, at)
            out = np.minimum(out, np.hypot(np.maximum(np.maximum(x0 - u, u - x1), 0), np.maximum(np.maximum(z0 - v, v - z1), 0)) - WIDE)
        o = P.POND
        wet = (np.hypot((x - o["x"]) / o["rx"], (z - o["z"]) / o["rz"]) < 2) & (self.high(x, z) < o["level"] + 0.05)
        return np.where(wet, -1.0, out)

    def passes(self, a, b):  # from these points to those, none further away than a cell
        long = np.hypot(b[:, 0] - a[:, 0], b[:, 1] - a[:, 1])
        level = np.abs(self.high(b[:, 0], b[:, 1]) - self.high(a[:, 0], a[:, 1])) <= STEEP * long
        return level & (self.room(b[:, 0], b[:, 1]) >= 0) & (self.room((a[:, 0] + b[:, 0]) / 2, (a[:, 1] + b[:, 1]) / 2) >= 0)


def distance(x, z, a, b):  # to a straight piece
    d = (b[0] - a[0], b[1] - a[1])
    t = np.clip(((x - a[0]) * d[0] + (z - a[1]) * d[1]) / (d[0] ** 2 + d[1] ** 2), 0, 1)
    return np.hypot(x - a[0] - t * d[0], z - a[1] - t * d[1])


def right(a, b):  # of whoever walks from a to b
    d = math.dist(a, b)
    return -(b[1] - a[1]) / d, (b[0] - a[0]) / d


def soft_at(x, z):  # 0 firm, 1 soft: patches some fourteen metres wide, always the same
    return np.clip(0.5 + 1.5 * grad(x / 14.0, z / 14.0, 97), 0, 1)


class Cells:
    """The land in cells of two metres: which are free, and what each of the eight steps from them costs. Infinite: nobody can take it."""

    STEPS = ((-1, -1), (-1, 0), (-1, 1), (0, -1), (0, 1), (1, -1), (1, 0), (1, 1))

    def __init__(self, g):
        q = np.array(P.ROUTES["guide"], float)
        self.lo = q.min(0) - BESIDE - 5
        self.n = np.ceil((q.max(0) + BESIDE + 5 - self.lo) / CELL).astype(int) + 1
        x, z = np.meshgrid(*[self.lo[k] + np.arange(self.n[k]) * CELL for k in (0, 1)], indexing="ij")
        near = np.min([distance(x, z, a, b) for a, b in zip(q, q[1:])], 0) < BESIDE
        self.free = near & (g.room(x, z) >= 0)
        self.free[[0, -1]] = self.free[:, [0, -1]] = False
        y = g.high(x, z)
        self.cost = np.full((8, *x.shape), np.inf)
        for k, (i, j) in enumerate(self.STEPS):
            to = lambda a: np.roll(a, (-i, -j), (0, 1))  # noqa: B023, E731
            long = CELL * math.hypot(i, j)
            mx, mz, sx, sz = x + i * CELL / 2, z + j * CELL / 2, -j * CELL / long, i * CELL / long
            up = (to(y) - y) / long
            across = (g.high(mx + sx, mz + sz) - g.high(mx - sx, mz - sz)) / 2
            good = self.free & to(self.free) & (np.abs(up) <= STEEP) & (g.room(mx, mz) >= 0)
            good &= np.roll(self.free, -i, 0) & np.roll(self.free, -j, 1)  # no corner is cut
            self.cost[k] = np.where(good, long * (1 + UP * up**2 + ACROSS * across**2 + SOFT * soft_at(mx, mz)), np.inf)

    def point(self, c):
        return self.lo[0] + c[0] * CELL, self.lo[1] + c[1] * CELL

    def nearest(self, p):
        i, j = np.nonzero(self.free)
        far = np.hypot(self.lo[0] + i * CELL - p[0], self.lo[1] + j * CELL - p[1])
        k = int(far.argmin())
        return int(i[k]), int(j[k])

    def search(self, a, b):
        """A*. Which of two equal ways it takes is fixed: the cell with the smaller number."""
        start, end = self.nearest(a), self.nearest(b)
        best, came, open_, done = {start: 0.0}, {}, [(0.0, start)], set()
        while open_:
            _, c = heapq.heappop(open_)
            if c == end:
                out = [c]
                while out[-1] in came:
                    out.append(came[out[-1]])
                return [self.point(q) for q in out[::-1]]
            if c in done:
                continue
            done.add(c)
            for k, (i, j) in enumerate(self.STEPS):
                cost = best[c] + float(self.cost[k, c[0], c[1]])
                n = (c[0] + i, c[1] + j)
                if cost < best.get(n, 1e9) - 1e-9:
                    best[n], came[n] = cost, c
                    heapq.heappush(open_, (cost + CELL * math.dist(n, end), n))
        raise SystemExit(f"There is no way for the guide from {a} to {b}: move a marker in dune_plan.py")


def even(line, step=1.0):  # the same line in equal pieces of about a metre
    q = np.array(line)
    s = np.r_[0, np.cumsum(np.hypot(*np.diff(q, axis=0).T))]
    n = max(1, round(s[-1] / step))
    t = np.linspace(0, s[-1], n + 1)
    return np.stack([np.interp(t, s, q[:, 0]), np.interp(t, s, q[:, 1])], 1)


def rounded(g, line, rounds=25):
    """Rounds the corners: every point but the ends moves towards the middle of its neighbours, and stays where it was if one could not walk there."""
    q = even(line)
    for r in range(rounds * 2):  # every other point, then those between them
        i = np.arange(1 + r % 2, len(q) - 1, 2)
        to = q[i] * 0.4 + (q[i - 1] + q[i + 1]) * 0.3
        good = g.passes(q[i - 1], to) & g.passes(to, q[i + 1])
        q[i[good]] = to[good]
    return q


def straight(q, off=0.5):
    """The longest piece of a way, in metres, that lies within half a metre of one straight line."""
    best = 0.0
    j = 1
    for i in range(len(q)):
        while j < len(q) - 1:
            a, b = q[i], q[j + 1]
            d = b - a
            if np.abs((q[i : j + 2, 0] - a[0]) * d[1] - (q[i : j + 2, 1] - a[1]) * d[0]).max() > off * np.hypot(*d):
                break
            j += 1
        best = max(best, float(np.hypot(*(q[j] - q[i]))))
        j = max(j, i + 2) if i + 2 < len(q) else j
    return best


def main():
    g = Ground()
    cells = Cells(g)
    plan = P.ROUTES["guide"]
    stops = []
    for i, p in enumerate(plan[:-1]):  # where it stands beside each marker, and at last on the bank
        a, b = right(p, plan[i + 1])
        stops.append((p[0] + STANDS * a, p[1] + STANDS * b))
    stops.append(plan[-1])
    line = []
    for a, b in zip(stops, stops[1:]):
        line += cells.search(a, b)[1 if line else 0 :]
    whole = rounded(g, line)
    cut = [int(np.hypot(*(whole - s).T).argmin()) for s in stops]
    legs = []
    for a, b in zip(cut, cut[1:]):
        q = even(whole[a : b + 1])
        legs.append([[round(float(x), 2), round(float(g.high(x, z)), 3), round(float(z), 2)] for x, z in q])
    turns = []
    for i, p in enumerate(plan[:-1]):  # the false one goes another way: as far from the true one as it can, and through nothing
        true = math.atan2(legs[i][12][2] - p[1], legs[i][12][0] - p[0])
        free = []
        for k in range(24):
            a = true + math.radians(60 + 10 * k)
            d = np.arange(1.9, FALSE + 0.6, 0.5)
            to = np.stack([p[0] + math.cos(a) * d, p[1] + math.sin(a) * d], 1)
            if g.passes(to[:-1], to[1:]).all():
                free.append((abs(k - 0.5), k, a))
        turns.append(round(min(free)[2] % (2 * math.pi), 3) if free else None)
    json.dump(dict(legs=legs, false=turns), open(OUT / "way.json", "w"), separators=(",", ":"))
    q = np.array([p for leg in legs for p in leg[:-1]] + [legs[-1][-1]])
    up = np.abs(np.diff(q[:, 1])) / np.hypot(np.diff(q[:, 0]), np.diff(q[:, 2]))
    long = [len(leg) - 1 for leg in legs]
    print(
        "the way of the guide: %s m, %.1f degrees at most, straight for %.0f m at most"
        % (long, math.degrees(math.atan(up.max())), straight(q[:, ::2]))
    )


if __name__ == "__main__":
    main()
