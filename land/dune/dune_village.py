"""The villages of the desert: houses of sun-dried brick with flat roofs one can walk into, stairs, a round tower, walls, wells, jars, awnings.
Writes houses.bin (the shapes) and village.json (what stands where, the cloths, the small lamps).
A house has its middle at 0, its front looks to +z. Color of a point: what it is made of (MADE), its tone, how far inside, how open it lies."""

import json
from concurrent.futures import ProcessPoolExecutor

import numpy as np

import dune_plan as P
from dune_flora import Plant
from dune_mesh import Land, box, color, join, n3, skin, without, write_pieces
from noise import smooth
from where import OUT

MADE = dict(mud=0.0, wood=0.25, stone=0.5, clay=0.75, cloth=1.0)
WALL = 0.36
DOOR = 0.66  # half its width; 2.25 m high

# rooms: x0, x1, z0, z1, height of the roof. doors and windows: room side (n s w e), place along it, height of the sill
STEPS = 17  # of a stair, each 0.33 m deep
HOUSES = {
    "house_a": dict(rooms=[(-3.7, 3.7, -2.9, 2.9, 3.35)], doors=[("s", 0.9, 2.9)], windows=[("s", -1.7, 2.9, 1.25), ("w", 0.0, -3.7, 1.45), ("e", -0.6, 3.7, 1.45)]),
    "house_b": dict(
        rooms=[(-4.6, 4.6, -3.2, 3.2, 3.45), (-4.6, 0.2, -3.2, 3.2, 6.2)],
        doors=[("s", -1.2, 3.2), ("e", 0.8, 0.2, 3.45)],
        windows=[("s", 2.5, 3.2, 1.3), ("s", -3.2, 3.2, 4.5), ("s", -1.3, 3.2, 4.5), ("w", -1.0, -4.6, 1.4), ("n", 2.2, -3.2, 1.5), ("w", 1.1, -4.6, 4.5)],
        stair=(4.6, -3.0, 3.45),
    ),
    "house_c": dict(
        rooms=[(-5.0, 0.4, -4.4, -0.6, 3.25), (0.0, 4.8, -4.4, 3.4, 3.75)],
        doors=[("s", -1.6, -0.6), ("w", 1.6, 0.0)],
        windows=[("s", -3.8, -0.6, 1.3), ("s", 2.5, 3.4, 1.35), ("e", -2.0, 4.8, 1.45), ("n", -2.6, -4.4, 1.5)],
        yard=(-5.0, 0.2, -0.6, 4.6, 1.75, -2.6),
    ),
    "house_d": dict(rooms=[(-2.6, 2.6, -2.4, 2.4, 2.95)], doors=[("s", -0.5, 2.4)], windows=[("e", 0.2, 2.6, 1.35), ("s", 1.4, 2.4, 1.4)]),
}  # fmt: skip
SIZE = {
    k: (
        min(r[0] for r in h["rooms"]),
        max(r[1] for r in h["rooms"]),
        min(r[2] for r in h["rooms"]),
        max(r[3] for r in [*h["rooms"], h.get("yard", h["rooms"][0])]),
    )
    for k, h in HOUSES.items()
}
SIZE |= dict(tower=(-2.3, 2.3, -2.3, 2.3))

# What stands where: kind, angle round the middle of the village (degrees, 0 = +x, 90 = +z), distance, turn away from "front to the middle"
SITES = dict(
    oasis=[
        ("house_b", -112, 17.5, 4), ("house_a", -66, 16.5, -8), ("house_c", -24, 23.5, 10), ("house_a", 34, 20.0, 6), ("house_c", 82, 18.0, -6),
        ("house_d", 128, 17.0, 12), ("house_b", 171, 19.5, -5), ("house_d", -150, 18.5, 14), ("tower", -88, 29.5, 0), ("house_d", -44, 30.0, 16),
        ("house_a", 107, 32.5, -14), ("house_d", 58, 33.0, 25), ("house_a", -134, 32.0, 9), ("house_c", 150, 33.5, 8),
        ("wall", -45, 21.5, 80), ("wall", 58, 22.0, 78), ("wall", -178, 29.0, 8), ("well", 20, 2.6, 0),
    ],
    well=[
        ("house_a", -70, 13.5, 6), ("house_d", -8, 14.5, -10), ("house_c", 60, 16.0, 5), ("house_d", 122, 13.5, 14), ("house_a", -128, 15.0, -12), ("wall", 28, 14.5, 84), ("well", 200, 2.0, 0),
    ],
)  # fmt: skip


def stands():  # every piece: kind, village, and x, z, turn (degrees)
    out = []
    for name, v in P.VILLAGES.items():
        if "layout" in v:
            layout = v["layout"]
            sites = SITES["oasis" if layout == "large" else "well"]
            if layout == "small":
                sites = sites[:3] + sites[-1:]
        else:
            sites = SITES[name]
        if name == "well":
            # Leave the southwest road and both approaches to the church open.
            outer = ("house_a", "house_d", "house_b", "house_d", "house_a", "house_b", "house_d", "house_d", "house_a", "house_d", "house_b")
            angles = (-52, -27, -3, 20, 45, 70, 95, 153, 177, 201, 226)
            sites = sites + [(kind, angle, 32 + i % 3, (i % 5 - 2) * 4) for i, (kind, angle) in enumerate(zip(outer, angles, strict=True))]
        for kind, a, far, turn in sites:
            a += v.get("angle", 0)
            a = np.radians(a)
            x, z = v["x"] + np.cos(a) * far, v["z"] + np.sin(a) * far
            out.append((kind, name, dict(x=float(x), z=float(z), turn=float(np.degrees(np.arctan2(v["x"] - x, v["z"] - z)) + turn))))
    # Azhara alone climbs to the bell tower. Leave a seven metre lane between the houses.
    for row, z in enumerate((-92, -105, -118, -132, -144)):
        for side in (-1, 1):
            for col, setback in enumerate((10, 21, 32, 43)):
                if (row >= 3 and col == 0) or (row, side, col) in [(0, -1, 1), (0, 1, 1), (3, 1, 3), (4, -1, 3)]:
                    continue
                x = P.CHURCH[0] + side * (setback + (row + col) % 2)
                kind = ("house_d", "house_b", "house_a", "house_d")[(row + col + side) % 4]
                turn = -90 * side if not col else (row * 7 + col * 5) % 17 - 8
                out.append((kind, "well", dict(x=x, z=z + (col % 2), turn=turn)))
    for x, z in [(283, -82), (362, -83), (306, -138), (334, -138)]:
        out.append(("tower", "well", dict(x=x, z=z, turn=0)))
    return out


def footprints():  # for the ground: there it lies level, and sand heaps against the walls
    return [(*SIZE[kind], at) for kind, _, at in stands() if kind in SIZE]


def door_side(u, v, z1, at):  # 0 before the front, where people go in and out
    return smooth(1.0, 2.6, np.hypot(np.maximum(np.abs(u) - 2.2, 0), np.minimum(v - z1, 0) + np.maximum(v - z1 - 1.4, 0)))


def side(q, x, y, z, sill, half, top, deep=0.55):  # an opening in a wall
    where, along, at = q[:3]
    a, b = (x, z) if where in "ns" else (z, x)
    hole = box(a - along, y - (sill + top) / 2, b - at, (0, 0, 0), (half, (top - sill) / 2, deep), 0.05)
    if half > 0.5:  # a door has a round head
        arch = np.maximum(
            np.maximum(np.hypot(a - along, (y - top + half * 0.55) * 1.25) - half, np.abs(b - at) - deep), top - half * 0.6 - y
        )
        hole = np.minimum(np.maximum(hole, y - top + half * 0.5), arch)
    return hole


def house(kind):
    q = HOUSES[kind]
    seed = 500 + ord(kind[-1])

    def f(x, y, z):
        w = 0.055
        x, z = x + w * n3(x, y, z, 1.9, seed), z + w * n3(z, y, x, 1.9, seed + 1)
        y_ = y + 0.045 * n3(x, y, z, 2.6, seed + 2)
        lean = 0.035 * np.maximum(3.0 - y, 0)  # thicker at the foot
        a = None
        for x0, x1, z0, z1, top in q["rooms"]:
            low = -0.9
            b = box(
                x,
                y_,
                z,
                ((x0 + x1) / 2, (top + 0.42 + low) / 2, (z0 + z1) / 2),
                ((x1 - x0) / 2 + 0 * x + lean, (top + 0.42 - low) / 2, (z1 - z0) / 2 + 0 * x + lean),
                0.13,
            )
            a = b if a is None else join(a, b, 0.12)
        for x0, x1, z0, z1, top in q["rooms"]:  # the roof lies behind a low wall
            a = without(
                a, box(x, y_, z, ((x0 + x1) / 2, top + 2.0, (z0 + z1) / 2), ((x1 - x0) / 2 - 0.27, 2.0, (z1 - z0) / 2 - 0.27), 0.05), 0.08
            )
        if "stair" in q:
            sx, sz, top = q["stair"]
            n = STEPS
            t = np.clip(np.floor((z - sz) / 0.33), 0, n - 1)
            high = top - 0.02 - (t + 0.0) * top / n
            s = np.maximum(np.maximum(np.maximum(sx - 0.3 - x, x - sx - 1.05), np.maximum(sz - z, z - sz - n * 0.33)), (y - high) * 0.7)
            a = np.minimum(a, np.maximum(s, -0.9 - y))
            a = without(
                a, box(x, y, z, (sx - 0.1, top + 1.02, sz + 0.80), (0.6, 1.0, 0.80), 0.04), 0.04
            )  # through the low wall onto the roof
        if "yard" in q:
            x0, x1, z0, z1, top, gate = q["yard"]
            worn = top + 0.16 * n3(x, 0 * y, z, 1.7, seed + 5)
            ring = (
                np.abs(box(x, 0 * y, z, ((x0 + x1) / 2, 0, (z0 + z1) / 2 - 0.4), ((x1 - x0) / 2, 9, (z1 - z0) / 2 + 0.4), 0.2) + 0.17)
                - 0.17
                - 0.4 * lean
            )
            wall = np.maximum(np.maximum(ring, y - worn), np.maximum(-0.9 - y, z0 - 0.2 - z))
            wall = -join(-wall, (box(x, y, z, (gate, 1.2, z1), (0.80, 1.9, 0.9), 0.05)), 0.1)
            a = join(a, wall, 0.1)
        rooms = None
        for i, (x0, x1, z0, z1, top) in enumerate(q["rooms"]):
            low = 0.05 if top < 4.5 else 3.45
            r = box(
                x,
                y_,
                z,
                ((x0 + x1) / 2, (top - 0.24 + low) / 2, (z0 + z1) / 2),
                ((x1 - x0) / 2 - WALL, (top - 0.24 - low) / 2, (z1 - z0) / 2 - WALL),
                0.10,
            )
            rooms = r if rooms is None else np.minimum(rooms, r)
        a = without(a, rooms, 0.05)
        for d in q["doors"]:
            low = d[3] if len(d) > 3 else 0.05
            a = without(a, side(d, x, y, z, low, DOOR, low + 2.25), 0.06)
        for d in q["windows"]:
            a = without(a, side(d, x, y, z, d[3], 0.27, d[3] + 0.72), 0.05)
        return a + 0.012 * n3(x, y, z, 0.45, seed + 3) + 0.006 * n3(x, y, z, 0.16, seed + 4)

    x0, x1, z0, z1 = SIZE[kind]
    top = max(r[4] for r in q["rooms"]) + 0.8
    p, n, sky, t = skin(f, (x0 - 0.6, -0.5, z0 - 0.6), (x1 + (1.4 if "stair" in q else 0.6), top, z1 + 0.6), 0.092)
    inside = np.zeros(len(p))
    for x_0, x_1, z_0, z_1, r in q["rooms"]:
        low = 0 if r < 4.5 else 3.3
        d = np.min([p[:, 0] - x_0, x_1 - p[:, 0], p[:, 2] - z_0, z_1 - p[:, 2], p[:, 1] - low + 0.2, r - 0.12 - p[:, 1]], 0)
        inside = np.maximum(inside, smooth(0.12, 0.34, d))
    from_door = np.full(len(p), 99.0)
    for d in [*q["doors"], *q["windows"]]:
        c = [d[1], 1.2 if len(d) < 4 else d[3] + 0.6, d[2]] if d[0] in "ns" else [d[2], 1.2 if len(d) < 4 else d[3] + 0.6, d[1]]
        from_door = np.minimum(from_door, np.linalg.norm(p - c, axis=1) * (1.0 if d in q["doors"] else 1.5))
    open_ = sky * (1 - inside * (1 - 0.16 - 0.52 * np.exp(-from_door / 1.7)))
    parts = [(p, n, color(MADE["mud"], 0.5 + 0.5 * n3(*p.T, 2.2, seed + 8), inside, open_), t)]
    parts += wood(q, seed)
    return bundle(kind, parts)


def bundle(name, parts):
    n, k = 0, []
    for p, nn, c, t in parts:
        k.append(np.asarray(t) + n)
        n += len(p)
    p = np.concatenate([q[0] for q in parts])
    return name, p, np.concatenate([q[1] for q in parts]), np.concatenate([q[2] for q in parts]), np.zeros((len(p), 2)), np.concatenate(k)


def plank(at, half, made="wood", tone=0.5, open_=0.9, turn=0.0, inside=0.0):  # a plain block; turn round y
    c = np.array([[x, y, z] for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)], float)
    p, n, t = [], [], []
    for axis in range(3):
        for s in (-1, 1):
            q = c[c[:, axis] == s]
            q = q[[0, 1, 3, 2]]
            m = np.eye(3)[axis] * s
            k = len(p) * 4
            order = [0, 1, 2, 0, 2, 3]
            if np.dot(np.cross(q[1] - q[0], q[2] - q[0]), m) > 0:
                order = [0, 2, 1, 0, 3, 2]
            p.append(q * half)
            n.append(np.repeat(m[None], 4, 0))
            t.append(np.array(order).reshape(-1, 3) + k)
    a, b = np.cos(turn), np.sin(turn)
    r = np.array([[a, 0, b], [0, 1, 0], [-b, 0, a]])
    p, n = np.concatenate(p) @ r.T + at, np.concatenate(n) @ r.T
    return p, n, color(np.full(len(p), MADE[made]), tone, inside, open_), np.concatenate(t)


def stick(a, b, wide, made="wood", tone=0.5, open_=0.9, sides=8):  # a round beam from a to b
    g = Plant()
    a, b = np.array(a, float), np.array(b, float)
    k = (b - a) / np.linalg.norm(b - a) * wide * 0.12
    path = np.array([a - k * 0.5, a, a + k, b - k, b, b + k * 0.5])
    g.tube(path, np.array([0.02, 0.85, 1, 1, 0.85, 0.02]) * wide, sides, [0.5, 0.5, 0.5], open_, 0.0)
    _, p, n, _, _, t = g.done("")
    return p, n, color(np.full(len(p), MADE[made]), tone, 0, open_), t


def wood(q, seed):
    r = np.random.default_rng(seed)
    out = []
    for x0, x1, z0, z1, top in q["rooms"]:  # the ends of the roof beams stand out of the front
        for x in np.arange(x0 + 0.55, x1 - 0.4, 0.82):
            x = x + r.normal(0, 0.05)
            if x0 < -4 and top < 4 and len(q["rooms"]) > 1 and "stair" in q and x < 0.2:
                continue  # there the upper room stands on it
            out.append(
                stick(
                    [x, top - 0.33, z0 + 0.1],
                    [x, top - 0.33 + r.normal(0, 0.02), z1 + r.uniform(0.32, 0.55)],
                    0.075,
                    tone=r.uniform(0.2, 0.8),
                    open_=0.62,
                )
            )
    for d in [*q["doors"], *q["windows"]]:
        door = d in q["doors"]
        low = (d[3] if len(d) > 3 else 0.05) if door else d[3]
        high, half = (2.25, DOOR) if door else (0.72, 0.27)
        flat = d[0] in "ns"
        s = 1 if d[0] in "se" else -1
        put = lambda a, y, b: [a, y, b] if flat else [b, y, a]  # noqa: E731
        size = lambda a, y, b: np.array([a, y, b] if flat else [b, y, a])  # noqa: E731
        out.append(
            plank(put(d[1], low + high + 0.07, d[2] - s * 0.10), size(half + 0.26, 0.075, 0.20), tone=r.uniform(0.2, 0.7), open_=0.7)
        )
        if door:  # its leaf stands open, inside along the wall
            hinge = put(d[1] - half + 0.05, low + high / 2 - 0.12, d[2] - s * (WALL + half - 0.05))
            for i in range(5):
                k = put(0, 0, s * ((i - 2) * 0.235))
                out.append(
                    plank(np.add(hinge, k), size(0.028, high / 2 - 0.16, 0.112), tone=0.35 + 0.35 * r.random(), open_=0.30, inside=0.6)
                )
        else:  # a lattice
            for i in (-1, 0, 1):
                out.append(plank(put(d[1] + i * 0.15, low + high / 2, d[2] - s * 0.17), size(0.018, high / 2, 0.018), tone=0.4, open_=0.6))
            for i in (-1, 0, 1):
                out.append(plank(put(d[1], low + high / 2 + i * 0.2, d[2] - s * 0.17), size(half, 0.018, 0.014), tone=0.5, open_=0.6))
    return out


def tower():
    seed = 560

    def f(x, y, z):
        x, z = x + 0.06 * n3(x, y, z, 2.0, seed), z + 0.06 * n3(z, y, x, 2.0, seed + 1)
        r = np.hypot(x, z)
        out = 2.15 - 0.085 * y
        top = 8.3 + 0.34 * np.sign(np.sin(np.arctan2(z, x) * 5)) * np.minimum(np.abs(np.sin(np.arctan2(z, x) * 5)) * 4, 1)
        a = -join(-(r - out) * 0.99, -(y - top), 0.16)
        a = without(a, np.maximum(r - (out - 0.32), 7.4 - y), 0.08)
        a = without(a, np.maximum(np.maximum(r - (out - 0.46), 0.05 - y), y - 3.4), 0.1)
        a = without(a, side(("s", 0.0, 2.0), x, y, z, 0.05, DOOR, 2.3, 0.9), 0.06)
        for k in range(4):
            b = k * 1.571 + 0.785
            u, v = x * np.cos(b) + z * np.sin(b), -x * np.sin(b) + z * np.cos(b)
            a = without(a, box(u, y, v, (1.5, 5.0 + 0.5 * (k % 2), 0), (0.42, 0.40, 0.17), 0.04), 0.05)
        return a + 0.014 * n3(x, y, z, 0.5, seed + 3)

    p, n, sky, t = skin(f, (-2.6, -0.5, -2.6), (2.6, 9.0, 2.6), 0.092)
    r = np.hypot(p[:, 0], p[:, 2])
    inside = smooth(1.75, 1.60, r) * (p[:, 1] < 3.6)
    parts = [(p, n, color(MADE["mud"], 0.5 + 0.5 * n3(*p.T, 2.2, seed + 8), inside, sky * (1 - 0.72 * inside)), t)]
    for k in range(14):
        a = k * 0.4488
        d = np.array([np.cos(a), 0, np.sin(a)])
        parts.append(stick(d * 1.2 + [0, 6.75, 0], d * 1.98 + [0, 6.75, 0], 0.06, tone=0.4, open_=0.75, sides=6))
    parts.append(plank([0, 2.36, 1.85], [0.92, 0.08, 0.24], tone=0.4, open_=0.7))
    return bundle("tower", parts)


def wall():
    seed = 570

    def f(x, y, z):
        z = z + 0.10 * n3(x, y, 0 * z, 3.0, seed)
        top = 1.65 + 0.30 * n3(x, 0 * y, 0 * z + 2, 1.5, seed + 1) - 1.0 * smooth(1.6, 3.4, np.abs(x + 0.3))
        a = -join(-(np.abs(z) - 0.21 - 0.05 * np.maximum(1.8 - y, 0)), -(y - top) * 0.8, 0.14)
        return -join(-a, -(np.abs(x) - 3.4), 0.1) + 0.012 * n3(x, y, z, 0.4, seed + 3)

    p, n, sky, t = skin(f, (-3.7, -0.5, -0.8), (3.7, 2.4, 0.8), 0.08)
    return bundle("wall", [(p, n, color(MADE["mud"], 0.5 + 0.5 * n3(*p.T, 2.2, seed + 8), 0, sky), t)])


def well():
    seed = 580

    def f(x, y, z):
        r, a = np.hypot(x, z), np.arctan2(z, x)
        row = np.floor((y + 0.02) / 0.22)
        u = np.abs(((a / 6.2832 * 13 + 0.5 * (row % 2)) % 1) - 0.5)
        ring = np.maximum(np.abs(r - 1.0) - 0.20, y - 0.86)
        seam = np.maximum(
            np.exp(-(((0.5 - u) * 0.48 / 0.028) ** 2)), np.exp(-(((np.abs((y + 0.02) / 0.22 - row - 0.5) - 0.5) * 0.22 / 0.02) ** 2))
        )
        rim = np.maximum(np.abs(r - 1.0) - 0.27, np.abs(y - 0.90) - 0.075)
        return np.minimum(-join(-ring, 0 * x + 9, 0.05) + 0.030 * seam, -join(-rim, 0 * x + 9, 0.05)) + 0.014 * n3(x, y, z, 0.3, seed)

    p, n, sky, t = skin(f, (-1.5, -0.4, -1.5), (1.5, 1.2, 1.5), 0.05)
    r = np.hypot(p[:, 0], p[:, 2])
    deep = smooth(0.85, 0.80, r) * smooth(0.95, 0.2, p[:, 1])
    parts = [(p, n, color(MADE["stone"], 0.5 + 0.5 * n3(*p.T, 0.7, seed + 8), 0, sky * (1 - 0.7 * deep)), t)]
    a = np.arange(16) * np.pi / 8  # the dark water far down
    q = np.concatenate([[[0, 0.12, 0]], np.stack([np.cos(a) * 0.86, 0 * a + 0.12, np.sin(a) * 0.86], 1)])
    parts.append(
        (
            q,
            np.repeat([[0, 1.0, 0]], 17, 0),
            color(np.full(17, MADE["clay"]), 0, 1, 0.02),
            np.array([[0, i + 1, (i + 1) % 16 + 1] for i in range(16)]),
        )
    )
    for s in (-1, 1):
        parts.append(stick([s * 1.12, -0.3, 0], [s * 1.02, 2.35, 0], 0.075, tone=0.4))
    parts.append(stick([-1.3, 2.28, 0], [1.3, 2.28, 0], 0.07, tone=0.6))
    parts.append(stick([-0.32, 2.28, 0], [0.32, 2.28, 0], 0.15, tone=0.3))
    parts.append(stick([0.1, 2.2, 0.12], [0.1, 1.12, 0.12], 0.014, tone=0.9, sides=5))
    parts.append(
        turned_on_wheel(
            [(0.0, 0.10), (0.02, 0.15), (0.16, 0.17), (0.28, 0.18), (0.28, 0.16), (0.10, 0.13)], 14, (0.1, 0.84, 0.12), "wood", 0.35
        )
    )
    return bundle("well", parts)


def turned_on_wheel(line, sides, at=(0, 0, 0), made="clay", tone=0.5):  # height and radius from the foot up, over the rim and down inside
    g = Plant()
    y, r = np.array(line, float).T
    path = np.stack([0 * y, y, 0 * y], 1)
    a = np.arange(sides + 1) * 2 * np.pi / sides
    p = np.stack([r[:, None] * np.cos(a), np.repeat(path[:, 1:2], sides + 1, 1), r[:, None] * np.sin(a)], -1)
    dy, dr = np.gradient(y), np.gradient(r)
    n = np.stack([dy[:, None] * np.cos(a), np.repeat(-dr[:, None], sides + 1, 1), dy[:, None] * np.sin(a)], -1)
    i, j = np.meshgrid(np.arange(len(y) - 1), np.arange(sides), indexing="ij")
    k = lambda u, v: (i + u) * (sides + 1) + j + v  # noqa: E731
    t = np.concatenate([np.stack([k(0, 0), k(0, 1), k(1, 1)], -1).reshape(-1, 3), np.stack([k(0, 0), k(1, 1), k(1, 0)], -1).reshape(-1, 3)])
    top = int(np.argmax(y))
    open_ = np.where(np.arange(len(y)) > top, 0.25, 0.55 + 0.45 * np.clip(y / max(y.max(), 0.01) * 2, 0, 1))
    g.add(p.reshape(-1, 3), n.reshape(-1, 3), [0.5, 0.5, 0.5], np.repeat(open_, sides + 1), 0, 0, t)
    _, p, n, _, _, t = g.done("")
    return p + np.array(at), n, color(np.full(len(p), MADE[made]), tone, 0, np.repeat(open_, sides + 1)), t


JARS = dict(
    jar_a=[(-0.04, 0.13), (0.0, 0.16), (0.12, 0.25), (0.28, 0.315), (0.42, 0.32), (0.55, 0.27), (0.64, 0.18), (0.69, 0.135), (0.74, 0.14), (0.78, 0.17), (0.775, 0.145), (0.70, 0.11), (0.60, 0.15), (0.4, 0.2)],
    jar_b=[(-0.04, 0.10), (0.0, 0.12), (0.10, 0.20), (0.22, 0.235), (0.33, 0.22), (0.41, 0.15), (0.45, 0.12), (0.50, 0.145), (0.495, 0.12), (0.42, 0.10), (0.3, 0.15)],
    bowl=[(-0.02, 0.10), (0.0, 0.12), (0.06, 0.20), (0.13, 0.27), (0.18, 0.30), (0.18, 0.275), (0.11, 0.23), (0.05, 0.14), (0.04, 0.0)],
)  # fmt: skip


def shape(name):
    if name in HOUSES:
        return house(name)
    if name in JARS:
        return bundle(name, [turned_on_wheel(JARS[name], 28)])
    if name == "bench":
        legs = [plank([s * 0.62, 0.17, 0], [0.05, 0.22, 0.15], tone=0.4, open_=0.5) for s in (-1, 1)]
        return bundle(name, [plank([0, 0.42, 0], [0.85, 0.035, 0.20], tone=0.6), *legs])
    if name == "lamp":  # hangs from a small beam beside a door: a cage of clay with a flame in it
        parts = [
            stick([0, 0.42, -0.35], [0, 0.42, 0.16], 0.03, tone=0.3),
            stick([0, 0.42, 0.10], [0, 0.22, 0.10], 0.008, tone=0.1, sides=4),
        ]
        parts.append(
            turned_on_wheel([(0.0, 0.03), (0.0, 0.075), (0.02, 0.085), (0.035, 0.075), (0.03, 0.0)], 12, (0, -0.06, 0.10), "clay", 0.3)
        )
        parts.append(turned_on_wheel([(0.17, 0.09), (0.19, 0.085), (0.235, 0.02), (0.24, 0.0)], 12, (0, -0.02, 0.10), "clay", 0.3))
        for k in range(4):
            a = k * 1.571 + 0.785
            c, s = np.cos(a) * 0.075, np.sin(a) * 0.075 + 0.10
            parts.append(stick([c, -0.04, s], [c, 0.17, s], 0.007, tone=0.2, sides=4))
        return bundle(name, parts)
    return dict(tower=tower, wall=wall, well=well)[name]()


SHAPES = [*HOUSES, "tower", "wall", "well", *JARS, "bench", "lamp"]
COLORS = ["#b5543a", "#d9c7a0", "#4f7480", "#c98a3c", "#8c3b46"]  # dyed cloth: madder, plain, indigo, ochre, dark red


def furnish(land):
    """What the people have put round their houses. Everything from one fixed number, so it lies the same on every computer"""
    r = np.random.default_rng(97)
    pieces, cloths, lamps = [], [], {n: [] for n in P.VILLAGES}
    ways = np.concatenate(P.WAYS)

    def put(kind, x, z, turn, y=None, size=1.0):
        high = float(land.at(x, z)) if y is None else y
        pieces.append(
            dict(
                piece=kind,
                at=[round(float(x), 3), round(high, 3), round(float(z), 3)],
                turn=round(float(np.radians(turn)), 4),
                size=round(float(size), 3),
                village=village,
            )
        )

    def cloth(corners, color_, stripes):  # four corners, the first two along the wall
        cloths.append(dict(corners=[[round(float(c), 3) for c in q] for q in corners], color=color_, stripes=stripes))

    for kind, village, at in stands():
        y = float(land.at(at["x"], at["z"]))
        put(kind, at["x"], at["z"], at["turn"], y)
        if kind not in HOUSES and kind != "tower":
            continue
        q = HOUSES.get(kind, dict(doors=[("s", 0.0, 2.05)], rooms=[(0, 0, 0, 2.0, 3.4)]))
        d = q["doors"][0]
        front = d[2]
        lx, lz = P.back(d[1] + 1.05, front + 0.10, at)
        put("lamp", lx, lz, at["turn"], y + 2.02)
        fx, fz = P.back(d[1] + 1.05, front + 0.20, at)
        lamps[village].append([round(float(fx), 3), round(y + 1.99, 3), round(float(fz), 3)])
        for _ in range(r.integers(2, 6)):  # jars along the front
            u = r.uniform(SIZE[kind][0] + 0.5, SIZE[kind][1] - 0.4)
            if abs(u - d[1]) > 1.15:
                x, z = P.back(u, front + r.uniform(0.45, 0.85), at)
                put(r.choice(["jar_a", "jar_b", "jar_b", "bowl"]), x, z, r.uniform(0, 360), size=r.uniform(0.8, 1.25))
        if kind == "house_a" or kind == "house_b" and r.random() < 0.9:  # an awning before the door
            u0, u1 = (-0.9, 2.9) if kind == "house_a" else (-3.2, 0.9)
            out, high = r.uniform(2.3, 2.9), 2.75
            c = [P.back(u, v, at) for u, v in ((u0, front + 0.04), (u1, front + 0.04), (u1 + 0.1, front + out), (u0 - 0.1, front + out))]
            tops = [y + high, y + high, y + 2.22, y + 2.28]
            cloth([[a, t, b] for (a, b), t in zip(c, tops)], COLORS[r.integers(5)], int(r.integers(0, 3)))
            for a, b in c[2:]:
                put("pole", a, b, r.uniform(0, 360), float(land.at(a, b)))
            # Leave the full doorway clear of the seat, even with a shoulder against the jamb.
            x, z = P.back(d[1] - DOOR - 1.05, front + 0.75, at)
            put("bench", x, z, at["turn"])
        elif kind == "house_c":  # over a corner of the yard
            c = [P.back(u, v, at) for u, v in ((-4.8, -0.5), (-2.4, -0.5), (-2.3, 2.4), (-4.8, 2.4))]
            cloth([[a, y + t, b] for (a, b), t in zip(c, (2.7, 2.7, 2.35, 2.25))], COLORS[r.integers(5)], int(r.integers(0, 3)))
            for a, b in c[2:]:
                put("pole", a, b, 0, float(land.at(a, b)))
    for village, v in P.VILLAGES.items():  # stalls on the open place, and a line with washing
        for k, a in enumerate((205, 262, 318) if village == "oasis" else (330,)):
            a = np.radians(a)
            x, z = v["x"] + np.cos(a) * 7.6, v["z"] + np.sin(a) * 7.6
            if np.hypot(ways[:, 0] - x, ways[:, 1] - z).min() < 3.0:
                continue
            at = dict(x=x, z=z, turn=np.degrees(np.arctan2(v["x"] - x, v["z"] - z)))
            c = [P.back(u, w, at) for u, w in ((-1.7, -1.3), (1.7, -1.3), (1.7, 1.3), (-1.7, 1.3))]
            cloth([[p, float(land.at(p, q)) + t, q] for (p, q), t in zip(c, (2.75, 2.7, 2.2, 2.25))], COLORS[(k * 2 + 1) % 5], k % 3)
            for p, q in c:
                put("pole", p, q, 0, float(land.at(p, q)))
            bx, bz = P.back(0, -0.4, at)
            put("bench", bx, bz, at["turn"], size=1.25)
            for _ in range(7):
                p, q = P.back(r.uniform(-1.3, 1.3), r.uniform(0.0, 0.8), at)
                put(r.choice(["jar_a", "jar_b", "bowl", "bowl"]), p, q, r.uniform(0, 360), size=r.uniform(0.7, 1.05))
        lamps[village] = lamps[village][:12]
    return pieces, cloths, lamps


def main():
    with ProcessPoolExecutor(4) as e:
        made = list(e.map(shape, SHAPES))
    made.append(bundle("pole", [stick([0, -0.5, 0], [0, 2.75, 0], 0.045, tone=0.6)]))
    write_pieces("houses.bin", made)
    land = Land()
    pieces, cloths, lamps = furnish(land)
    lamps = [dict(middle=[P.VILLAGES[n]["x"], P.VILLAGES[n]["level"], P.VILLAGES[n]["z"]], at=v) for n, v in lamps.items()]
    stairs = {k: [*q["stair"], STEPS * 0.33] for k, q in HOUSES.items() if "stair" in q}  # x and z of the upper end, height, length
    json.dump(dict(pieces=pieces, cloths=cloths, lamps=lamps, stairs=stairs), open(OUT / "village.json", "w"))
    print(len(pieces), "pieces,", len(cloths), "cloths")


if __name__ == "__main__":
    main()
