"""Everything of sandstone: the two arches, boulders, tilted slabs, small stones. Writes rocks.bin (the shapes) and rocks.json (what lies where)."""

import json
from concurrent.futures import ProcessPoolExecutor

import numpy as np

import dune_plan as P
from dune_mesh import Land, beds, color, join, n3, skin, without, write_pieces, write_places
from noise import grad, ridged, smooth
from where import OUT


def looks(
    p, sky, thick, seed
):  # what the shader wants to know of a point: tone of its layer, how worn, tone of the block, how open it lies
    back, seam = beds(p[:, 1] + 0.25 * thick * n3(*p.T, 3 * thick, seed + 7), thick, seed)
    block = 0.5 + 0.5 * n3(*p.T, thick * 2.2, seed + 9)
    return color(back, 1 - 0.8 * seam, block, sky)


def boulder(seed, half, planes=17, thick=0.16, bite=0.05, flat=0.0):
    """A block with broken faces. half: its half size; bite: how far the layers stand out, as a share of its size"""
    r = np.random.default_rng(seed)
    half = np.array(half)
    n = r.normal(size=(planes, 3))
    n[:, 1] *= 0.55 + flat
    n /= np.linalg.norm(n, axis=1)[:, None]
    n = np.concatenate([n, [[0, 1, 0], [0.1, 0.97, 0.2]]])
    d = np.linalg.norm(n * half, axis=1) * r.uniform(0.74, 0.98, len(n))
    # chance alone leaves some sides without a face: these five close every block, a little askew, as stone breaks
    ends = np.array([[1, 0.12, 0.05], [-1, 0.10, 0.04], [0.04, 0.12, 1], [-0.03, 0.09, -1], [0, -1, 0]])
    ends /= np.linalg.norm(ends, axis=1)[:, None]
    n, d = np.concatenate([n, ends]), np.concatenate([d, np.linalg.norm(ends * half, axis=1)])
    size = float(np.cbrt(np.prod(half)))

    def f(x, y, z):
        w = 0.05 * size
        x, z = x + w * n3(x, y, z, size * 0.9, seed), z + w * n3(z, y, x, size * 0.9, seed + 2)
        a = np.full(np.shape(x), -9e9, np.float32)
        for (nx, ny, nz), e in zip(n, d):
            a = -join(-a, -(x * nx + y * ny + z * nz - e), 0.07 * size)
        back, seam = beds(y + 0.05 * size * n3(x, y, z, 1.5 * size, seed + 3), thick, seed)
        under = np.min([e - (x * nx + y * ny + z * nz) for (nx, ny, nz), e in zip(n, d) if abs(ny) > 0.75], 0) / size
        a = a + bite * size * (back - 0.4 + 0.9 * seam) * smooth(0.03, 0.20, under)  # layers show on the sides; a flat top is one of them
        crack = ridged(x / size + 0.4 * y / size, z / size, 0.9, seed + 4, 2)
        a = a + 0.07 * size * smooth(0.80, 0.97, crack)
        return a + 0.018 * size * n3(x, y, z, 0.22 * size, seed + 5) + 0.008 * size * n3(x, y, z, 0.08 * size, seed + 6)

    step = max(size / 17, 0.012)
    s = half + 0.3 * size + 2 * step  # room for the layers and the noise: the net must never touch its box, or it stays open there
    p, nn, sky, t = skin(f, -s, s, step, floor=False, wide=size, closed=True)
    return p, nn, looks(p, sky, thick, seed), np.full((len(p), 2), size), t


def arch_shape(top, open_, deep, thick, seed, rough):
    """A wall of rock with an opening. top: its outline (x, y). open_: middle x, half width, height. deep: half depth at the foot"""
    tx, ty = np.array(top, float).T

    def f(x, y, z):
        x = x + rough * 1.2 * n3(x, y, z, 9 * rough, seed)
        z = z + rough * 1.2 * n3(z, y, x, 8 * rough, seed + 1)
        high = np.interp(x, tx, ty)
        k = np.clip(y / np.maximum(high, 1), 0, 1)
        a = (y - high) * 0.75
        side = np.abs(z) - deep * (1.0 - 0.42 * k**1.5) * smooth(0.0, 0.35 * ty.max(), high + 0.05)
        a = -join(-a, -side * 0.93, 1.6 * rough)
        u, v = (x - open_[0]) / open_[1], np.maximum(y, 0) / open_[2]
        hole = ((np.abs(u) ** 2.6 + v**2.6) ** (1 / 2.6) - 1) * min(open_[1], open_[2])
        a = without(a, hole + 0.25 * rough * n3(x, y, z, 3 * rough, seed + 2), 0.7 * rough)
        back, seam = beds(y + 0.35 * rough * n3(x, y, z, 14 * rough, seed + 3), thick, seed)
        a = a + rough * (0.62 * (back - 0.45) + 0.42 * seam) * smooth(0.05, 1.2, (high - y) / rough)
        crack = ridged(x + 0.15 * y, z * 1.4, 5.5 * rough, seed + 4, 2)
        a = a + 0.55 * rough * smooth(0.80, 0.98, crack)
        blocks = np.floor(back * 97)
        a = (
            a
            + 0.42 * rough * grad(x / (2.6 * rough) + blocks * 3.7, z / (2.6 * rough) + blocks * 1.9, seed + 5)
            + 0.7 * rough * n3(x, y, z, 5.5 * rough, seed + 8)
        )
        return a + 0.10 * rough * n3(x, y, z, 1.1 * rough, seed + 6)

    return f


ARCH_TOP = [
    (-50, -1),
    (-44, 2.2),
    (-37, 4.5),
    (-31, 8),
    (-26, 12),
    (-21, 16.5),
    (-15, 20.5),
    (-9, 20),
    (-4, 18.6),
    (4, 17),
    (12, 15),
    (19, 13),
    (24, 13.2),
    (28, 12.6),
    (32, 9),
    (36, 4.5),
    (41, 2),
    (47, -1),
]
GATE_TOP = [(-12, -1), (-10.5, 2.4), (-8.6, 4.4), (-7.3, 7.6), (-5.2, 9.4), (-2, 10.7), (1.5, 10.4), (4.6, 9.2), (6.8, 8.2), (8.2, 4.8), (9.8, 2.2), (11.5, -1)]  # fmt: skip


# The canyon: two shoulders of rock, and between them a rock that has split from top to bottom
SHOULDER_TOP = [
    (-11, -1),
    (-9, 1.6),
    (-7.2, 4.2),
    (-5.4, 5.0),
    (-3, 7.4),
    (-0.5, 8.3),
    (1.8, 7.7),
    (3.6, 5.6),
    (5.6, 5.0),
    (7.4, 2.6),
    (9.4, 1.0),
    (11, -1),
]
SPLIT_TOP = [(-3.6, -1), (-3.1, 1.8), (-2.3, 3.9), (-1.2, 5.2), (-0.2, 5.6), (0.9, 5.0), (1.8, 4.4), (2.7, 2.7), (3.3, 1.0), (3.8, -1)]


def shape(
    job,
):  # the two large numbers of each point: how big the whole stone is, metres. The shader treats a pebble otherwise than a cliff
    kind, name, *a = job
    if kind == "rock":
        return (name, *boulder(*a))
    if kind == "arch":
        f, lo, hi, step, thick = arch_shape(ARCH_TOP, (10.0, 12.5, 9.0), 6.8, 1.15, 301, 0.95), (-51, -2.4, -13), (48, 22.5, 13), 0.36, 1.5
    elif kind == "wall":  # without an opening: that lies far beside it
        f, lo, hi, step, thick = (
            arch_shape(SHOULDER_TOP, (60.0, 1.0, 1.0), 4.4, 0.95, 501, 0.6),
            (-12, -2.2, -6.5),
            (12, 9.6, 6.5),
            0.24,
            0.95,
        )
    elif kind == "split":  # the opening is a cleft, narrower than a person and higher than the rock
        f, lo, hi, step, thick = (
            arch_shape(SPLIT_TOP, (0.15, 0.36, 14.0), 1.9, 0.7, 601, 0.34),
            (-4.6, -1.8, -3.0),
            (4.8, 6.6, 3.0),
            0.12,
            0.7,
        )
    else:  # its opening stays free for a player: 3.4 m to each side
        f, lo, hi, step, thick = (
            arch_shape(GATE_TOP, (0.0, 4.1, 6.9), 3.1, 0.75, 401, 0.42),
            (-12.6, -2.0, -4.6),
            (12.2, 11.8, 4.6),
            0.145,
            0.75,
        )
    p, n, sky, t = skin(f, lo, hi, step, wide=2.2 if kind == "arch" else 1.0)
    seed = dict(arch=301, wall=501, split=601).get(kind, 401)
    return name, p, n, looks(p, sky, thick, seed), np.full((len(p), 2), 9.0), t


SHAPES = [
    ("arch", "arch"),
    ("gate", "gate"),
    ("wall", "shoulder"),
    ("split", "split"),
    ("rock", "slab_a", 1, (1.75, 0.42, 0.95), 15, 0.15, 0.09, 0.8),
    ("rock", "slab_b", 2, (1.35, 0.36, 0.85), 14, 0.12, 0.09, 0.8),
    ("rock", "slab_c", 3, (2.10, 0.50, 0.80), 16, 0.17, 0.08, 0.8),
    ("rock", "bould_a", 14, (1.05, 0.90, 0.90), 18, 0.30, 0.045),
    ("rock", "bould_b", 15, (1.15, 0.72, 0.85), 17, 0.24, 0.055),
    ("rock", "bould_c", 16, (0.85, 0.80, 0.95), 16, 0.27, 0.05),
    ("rock", "stone_a", 21, (0.30, 0.13, 0.20), 13, 0.06, 0.07, 0.5),
    ("rock", "stone_b", 22, (0.24, 0.15, 0.19), 13, 0.08, 0.06),
    ("rock", "stone_c", 23, (0.36, 0.11, 0.17), 13, 0.05, 0.08, 0.6),
]
BIG = ["slab_a", "slab_b", "slab_c", "bould_a", "bould_b", "bould_c"]
FIRST = [  # those of the first view, by hand: kind, x and z from the stand, turn, lean (degrees, lifts its right side), size, how deep it sits (share of its half height)
    ("bould_a", -8.0, -8.6, 20, -8, 1.05, 0.32), ("bould_b", -6.0, -6.7, 65, 6, 0.50, 0.30), ("bould_c", -9.6, -9.4, 130, 4, 0.70, 0.3),
    ("slab_a", 2.5, -4.9, 38, 30, 0.42, 0.10), ("slab_c", 3.6, -5.8, 42, 34, 0.46, 0.05), ("slab_a", 4.6, -6.6, 30, 28, 0.50, 0.10),
    ("slab_c", 5.3, -4.7, 26, 20, 0.62, 0.15), ("slab_a", 6.9, -5.4, 18, 16, 0.64, 0.25), ("slab_b", 6.4, -3.9, 20, 12, 0.56, 0.25),
    ("slab_b", 3.7, -3.2, 24, 10, 0.42, 0.25), ("slab_c", 4.9, -3.2, 8, 8, 0.28, 0.3), ("slab_a", -1.0, -4.9, 12, 6, 0.24, 0.3), ("slab_b", 0.3, -5.7, 40, 5, 0.22, 0.3),
    ("stone_a", -0.3, -3.4, 20, 4, 0.42, 0.3), ("stone_b", 0.9, -3.0, 70, 0, 0.30, 0.3), ("stone_c", -1.9, -3.7, 120, 3, 0.50, 0.3), ("stone_a", 1.9, -3.3, 200, 0, 0.55, 0.3),
    ("stone_b", 3.1, -2.5, 30, 0, 0.45, 0.3), ("stone_c", 1.4, -2.3, 80, 0, 0.26, 0.3), ("stone_b", -0.9, -2.7, 10, 0, 0.24, 0.3), ("stone_a", 2.5, -2.0, 300, 0, 0.32, 0.3),
    ("slab_b", 1.7, -4.4, -10, 8, 0.26, 0.3), ("slab_c", -4.0, -7.6, 5, 8, 0.32, 0.25), ("slab_b", -5.2, -5.6, 30, 6, 0.30, 0.3),
]  # fmt: skip
# The rocks of the west: kind, x, z, turn, size. In the canyon, and where one goes round the end of a crest
WEST = [
    ("shoulder", -704, 654.5, 7, 1.35), ("shoulder", -690, 681.5, -8, 1.3), ("split", -711, 677.5, 8, 1.1),
    ("bould_a", -720, 657, 40, 2.1), ("bould_c", -673, 675, 100, 1.7), ("slab_c", -718, 681, 15, 1.5), ("bould_b", -688, 651, 70, 1.6),
    ("shoulder", -567, 566, 38, 0.72), ("bould_a", -556, 571, 10, 1.9), ("slab_a", -559, 565, 60, 1.6),
    ("shoulder", -604, 655, 16, 0.62), ("bould_b", -616, 660, 80, 1.7),
    ("shoulder", -872, 661, -14, 0.70), ("bould_a", -883, 658, 130, 1.8), ("bould_c", -861, 667, 20, 1.3),
    ("shoulder", -896, 800, 12, 0.66), ("bould_c", -906, 800, 50, 1.8), ("slab_c", -888, 806, 100, 1.7),
]  # fmt: skip
FOOT = dict(shoulder=(9.0, 3.6), split=(2.8, 1.5))  # half of what stands on the ground
LANE = 2.0  # so far from the middle of a way nothing is strewn, metres
SOLID = 0.42  # from this size on (half height over the ground, metres) a stone stops whoever walks


def scatter(land):
    r = np.random.default_rng(90)
    size = {s[1]: np.array(s[3]) for s in SHAPES if s[0] == "rock"}
    clear = [(*P.STAND, 14.0), (P.GATE["x"], P.GATE["z"], 15.0), (*P.FORMER, 20.0), (P.POND["x"], P.POND["z"], 26.0)]
    clear.append((*P.CHURCH, 55))
    clear.append((117.38, 145.35, 18))  # here seal and mirrors stood, see FORMER
    clear += [(P.COURT["x"], P.COURT["z"], 19), (P.DOOR["x"], P.DOOR["z"], 15), (P.CANYON["x"], P.CANYON["z"], 12)]
    clear += [(v["x"], v["z"], v["r"] + 6) for v in P.VILLAGES.values()]
    ways = np.concatenate(P.WAYS)
    big, small = [], []

    def put(kind, x, z, turn, lean, s, sink):
        half = size[kind] * s
        a, b = np.radians(turn), np.radians(lean)
        # its underside, as it lies turned and leaning, over the sand below it
        u, w = (q.ravel() * 0.75 for q in np.meshgrid(np.linspace(-1, 1, 5) * half[0], np.linspace(-1, 1, 5) * half[2]))
        v = -0.7 * half[1]
        out, up = u * np.cos(b) - v * np.sin(b), u * np.sin(b) + v * np.cos(b)
        rest = land.at(x + out * np.cos(a) + w * np.sin(a), z - out * np.sin(a) + w * np.cos(a)) - up
        # a level stone touches the sand everywhere, also on a slope; of a leaning slab the lower half is stuck in it
        y = np.quantile(rest, np.interp(abs(lean), [6, 30], [0.0, 0.45])) - 0.02 * s
        y = min(y, float(land.at(x, z)) + half[1] * (1 - 2 * sink))
        row = [
            kind,
            round(float(x), 2),
            round(float(y), 3),
            round(float(z), 2),
            round(float(turn), 1),
            round(float(lean), 1),
            round(float(s), 3),
        ]
        (big if kind in BIG else small).append(row)

    def lane(x, z):  # metres to the middle of the nearest way
        return np.hypot(ways[:, 0] - x, ways[:, 1] - z).min()

    def free(x, z, wide, beside=None):  # beside: how far from the ways, if that is not told by wide
        near = min(np.hypot(x - a, z - b) - c for a, b, c in clear)
        inside = max(abs(x), abs(z)) < 1000 and (x > -450 or z < 200 or P.off_routes(x, z) > 2.5 + max(wide, 0))
        return inside and near > wide and lane(x, z) > (1.6 + wide if beside is None else beside)

    def group(x, z, s, many):  # an outcrop: slabs that all lean the same way, boulders among them, small stones round about
        lean, turn = r.uniform(8, 34), r.uniform(-40, 40)
        for k in range(many):
            q = np.array([x, z]) + (r.normal(0, 1.7 * s, 2) if k else 0)
            z_ = s * r.uniform(0.8, 1.25) if k == 0 else s * r.uniform(0.3, 0.85)
            if free(*q, 1.4 * z_) and land.look(land.steep, *q) < 0.42:
                slab = r.random() < 0.62
                put(
                    BIG[r.integers(0, 3) + (0 if slab else 3)],
                    *q,
                    turn + r.normal(0, 14),
                    (lean + r.normal(0, 7)) if slab else r.normal(0, 3),
                    z_,
                    r.uniform(0.12, 0.38),
                )
        crumbs(x, z, 2.6 * s, int(9 * s * np.sqrt(many)))

    def crumbs(x, z, wide, many):
        for _ in range(many):
            q = np.array([x, z]) + r.normal(0, wide, 2)
            if free(*q, -8, LANE) and land.look(land.steep, *q) < 0.45:
                put(
                    ["stone_a", "stone_b", "stone_c"][r.integers(3)],
                    *q,
                    r.uniform(0, 360),
                    r.normal(0, 3),
                    float(np.clip(r.lognormal(-0.45, 0.55), 0.2, 2.2)),
                    r.uniform(0.15, 0.4),
                )

    for kind, x, z, turn, s in WEST:  # they stand on the lowest sand under them
        a = np.radians(turn)
        u, w = [q.ravel() for q in np.meshgrid(*[np.linspace(-1, 1, 7) * k * s for k in FOOT.get(kind, size.get(kind, (1, 1, 1))[::2])])]
        y = land.at(x + u * np.cos(a) + w * np.sin(a), z - u * np.sin(a) + w * np.cos(a)).min() + (0.35 * s if kind not in FOOT else 0.0)
        big.append([kind, x, round(float(y), 3), z, turn, 0, s])
    for kind, x, z, turn, lean, s, sink in FIRST:
        put(kind, x + P.STAND[0], z + P.STAND[1], turn, lean, s, sink)
    for x, z, w, n in ((-6.4, -7.4, 1.8, 22), (5.0, -4.4, 2.2, 40), (0.6, -4.6, 1.9, 16), (3.5, -2.6, 1.6, 14), (-3.4, -4.6, 1.8, 9)):
        crumbs(P.STAND[0] + x, P.STAND[1] + z, w, n)
    for x, z, s, n in (
        (-88, 176, 1.3, 7),
        (-20, 226, 0.8, 4),
        (12, 218, 0.9, 5),
        (38, 208, 1.0, 5),
        (52, 196, 1.8, 9),
        (118, 196, 1.3, 7),
        (-66, 190, 0.9, 5),
        (34, 160, 1.0, 5),
        (128, 172, 1.4, 6),
    ):
        group(x, z, s, n)  # those that belong into the first view
    for _ in range(26):  # fallen from the great arch
        a, b = r.uniform(-44, 42), r.normal(0, 1) * 9
        x, z = P.back(a, b + np.sign(b) * 7, P.ARCH)
        q = (BIG[r.integers(0, 6)], x, z, r.uniform(0, 360), r.normal(0, 3), r.uniform(0.5, 1.9), r.uniform(0.2, 0.4))
        if lane(x, z) > LANE + size[q[0]][0] * q[5]:
            if np.hypot(x - 117.38, z - 145.35) > 14 + max(size[q[0]]) * q[5]:
                put(*q)
    for _ in range(16):  # and from the gate
        a, b = r.choice([-1, 1]) * r.uniform(5.8, 11), r.normal(0, 3.2)
        x, z = P.back(a, b, P.GATE)
        q = (BIG[r.integers(0, 6)], x, z, r.uniform(0, 360), r.normal(0, 3), r.uniform(0.25, 0.8), r.uniform(0.2, 0.4))
        if lane(x, z) > LANE + size[q[0]][0] * q[5]:
            put(*q)
    crumbs(P.GATE["x"] - 6, P.GATE["z"], 3, 30)
    crumbs(P.GATE["x"] + 6, P.GATE["z"], 3, 30)
    for q in r.uniform(-44, 44, 40):
        crumbs(*P.back(q, r.choice([-1, 1]) * r.uniform(9, 15), P.ARCH), 3.0, 5)
    for _ in range(250):  # the rest of the desert
        x, z = r.uniform(-990, 990, 2)
        if land.look(land.wash, x, z) > 0.35:
            group(x, z, float(np.clip(r.lognormal(0.0, 0.45), 0.5, 2.6)), int(r.integers(2, 9)))
    for _ in range(5200):  # single small stones where the wind has laid the hard ground bare
        x, z = r.uniform(-1000, 1000, 2)
        if land.look(land.wash, x, z) > r.uniform(0.25, 1.0):
            crumbs(x, z, 1.5, int(r.integers(1, 5)))
    for _ in range(52):
        x, z = r.uniform(-940, 940, 2)
        if max(abs(x), abs(z)) > 430 and free(x, z, 12):
            group(x, z, r.uniform(0.75, 1.5), int(r.integers(3, 7)))
    return big, small


def main():
    from PIL import Image

    with ProcessPoolExecutor(4) as e:
        pieces = list(e.map(shape, SHAPES))
    write_pieces("rocks.bin", pieces)
    land = Land()
    land.wash = np.asarray(Image.open(OUT / "fine_grows.png"))[..., 2] / 255
    big, small = scatter(land)
    json.dump(dict(big=big), open(OUT / "rocks.json", "w"))
    kinds = {
        k: [(q[1], q[2], q[3], np.radians(q[4]), q[6], 0.0, np.radians(q[5])) for q in small if q[0] == k]
        for k in ("stone_a", "stone_b", "stone_c")
    }
    write_places("stones.bin", kinds)
    print(len(big), "rocks and", len(small), "small stones")


if __name__ == "__main__":
    main()
