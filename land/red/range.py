"""Cuts the mountain range outside, the one with the crack, with the same chisel as the island: game/data/range.bin.
Where its walls run is drawn in inside.py (WEST_ROCK, EAST_ROCK); cliffs.py works out their edge, and the land steps up behind it. The stone here covers that step and is free to stand out farther:
pillars, great slabs that lean against each other, a crest with teeth. Nobody can climb it."""

import sys, time
import numpy as np
from pathlib import Path
from scipy import ndimage, spatial, sparse
from scipy.sparse import csgraph

sys.path.insert(0, str(Path(__file__).parent))
import inside as I
from noise import smooth, ridged, grad
from where import OUT
from sculpt import C, D, F, Light, beam, cut, f32, ptr, split, write

STEP = 2.0
UNDER = 5.0  # metres: so deep under the land lies the stone where no rock comes out
X0, Z0, NX, NZ = -1010, -700, 2540, 440
# great slabs. x, z of the root, direction (0: north, away from us, 90: east), steepness, length, half width, half thickness, curl
SLABS = [
    # the gate: two pairs that lean away from the crack
    (-52, -418, -72, 58, 168, 34, 19, 8),
    (74, -424, 66, 60, 176, 36, 20, 6),
    (-34, -452, -30, 74, 196, 30, 20, 0),
    (56, -460, 34, 72, 188, 30, 19, 0),
    (150, -410, 58, 44, 132, 32, 19, 6),
    # along the range, farther and farther from each other
    (-205, -408, -60, 52, 150, 38, 21, 4),
    (232, -412, 74, 48, 158, 38, 22, 6),
    (-128, -412, -56, 46, 128, 32, 19, 4),
    (-300, -396, -74, 40, 136, 34, 20, 4),
    (318, -400, 28, 63, 164, 36, 21, 0),
    (-392, -392, -38, 57, 158, 40, 22, 4),
    (418, -388, 72, 44, 140, 36, 19, 6),
    (-505, -372, -96, 44, 138, 38, 20, 6),
    (545, -392, 52, 50, 162, 42, 23, 4),
    (-640, -350, -58, 52, 142, 40, 21, 0),
    (690, -374, 82, 42, 150, 40, 21, 6),
    (-790, -352, -66, 46, 130, 40, 20, 4),
    (850, -366, 36, 55, 140, 40, 21, 0),
    (1030, -352, 98, 40, 142, 42, 22, 6),
    (1230, -346, 60, 48, 130, 42, 21, 0),
]


def ground_under(x, z):
    """The land outside as ground.py makes it, at places counted from the middle of the red land."""
    import ground
    from cliffs import Wall
    from plain import AT

    ground.WALLS.update({k: Wall(k) for k in ground.TABLES})
    return ground.bands(lambda x, z: ground.ground(x, z, True), x + AT[0], z + AT[1])[1]


def plan():
    from cliffs import Wall
    from ground import foot_at
    from plain import RANGE

    x, z = np.meshgrid(X0 + np.arange(NX, dtype=np.float64), Z0 + np.arange(NZ, dtype=np.float64))
    way = spatial.cKDTree(I.WAY_IN).query(np.stack([x, z], -1), workers=-1)[0]
    earth = ground_under(x, z)
    # where there is no rock the stone stays under the land, also in its hollows: else it lies over the meadow as a flat sheet
    tall = np.minimum(4.0, earth - UNDER)
    wall = np.zeros(x.shape)
    for name in ("west", "east"):
        w = Wall(name)
        e, _, top = (q.reshape(x.shape) for q in w.ask(x.ravel(), z.ravel()))
        ragged = 26 * grad(x / 70, z / 70, 711) + 9 * grad(
            x / 23, z / 23, 713
        )  # the back is drawn as a straight line: here it gets its bays
        far = -spatial.cKDTree(w.line[:, [0, 2]]).query(np.stack([x, z], -1), workers=-1)[0]
        near = w.line[spatial.cKDTree(w.line[:, [0, 2]]).query(np.stack([x, z], -1), workers=-1)[1], 1]
        e = np.where(e > 0, e, far)  # metres behind the edge, less than 0: in front of it
        e = e + ragged * smooth(-530, -580, z)
        top = np.where(e > -29, top, near)
        foot = foot_at(RANGE[name], x, z)
        H = top - foot
        # pillars and gullies: here the foot comes far out, there it stands steep. In the crack it stays as it is
        free = smooth(16, 70, way)
        out = 0.17 * H + 5 + free * (34 * smooth(0.35, 0.9, ridged(x, z * 0.35, 78, 701, 2)) + 9 * grad(x / 31, z / 31, 703))
        out = np.maximum(out, 9)
        t = np.clip(1 + (e - 3.0 - 4.0 * free) / out, 0, 1)
        # the crest: teeth and saddles, never lower than the land behind
        teeth = (
            free
            * (52 * smooth(0.30, 0.95, ridged(x, z, 118, 705, 3)) ** 1.5 + 15 * smooth(0.4, 0.9, ridged(x, z, 41, 707, 2)))
            * smooth(-4, 26, e)
        )
        base = np.minimum(foot, earth) - UNDER  # the wall rises out of the land, wherever that lies
        s = base + (top - base) * t ** (1.75 + 0.5 * free * grad(x / 90, z / 90, 709)) + teeth + 1.5 * (e > 0)
        up = s > tall
        tall = np.where(up & (e > -out - 4), s, tall)
        wall = np.where(up, smooth(-out - 2, -out + 8, e), wall)
    return x, z, tall.astype(f32), wall.astype(f32), way.astype(f32), earth.astype(f32)


def main():
    t0 = time.time()
    x, z, tall, wall, way, earth = plan()
    tall = ndimage.gaussian_filter(tall, 1.0)
    gz, gx = np.gradient(tall)
    tall = np.where((way < 7.0) & (z > -523), I.FLOOR - 1.0, tall).astype(
        f32
    )  # the way: sculpt.c takes whole blocks for solid that lie deep under this height
    flat = 1 / np.sqrt(1 + gx * gx + gz * gz)
    clear = way - 9.5  # room for the way through the crack, open to the sky
    behind = z < -523  # nobody comes so far in this space: the crack ends in rock, or one would see the sky through it
    plug = 176 * smooth(-612, -585, z + 9 * grad(x / 26, z / 26, 715)) ** 0.6
    tall = np.where(behind & (np.abs(x - 5) < 70), np.maximum(tall, plug), tall).astype(f32)
    np.savez(
        OUT / "range.npz", x=X0, z=Z0, top=np.where(way < 9.0, np.where(behind, tall, 0), tall).astype(f32)
    )  # for the light on the land
    clear = np.where(behind, 60.0, clear)
    maps = [
        tall,
        wall * (0.30 + 0.70 * smooth(14, 50, way)),
        flat,
        clear,
        np.full(x.shape, I.FLOOR),
        np.full(x.shape, 600.0),
        np.full(x.shape, 500.0),
        np.full(x.shape, -500.0),
    ]
    maps = [np.ascontiguousarray(q, f32) for q in maps]
    C.setup(*[ptr(q) for q in maps], D(NX), D(NZ), F(X0), F(Z0), ptr(np.array([0, 9000, 9000, 1], f32)))
    at = lambda f, px, pz: float(f[int(pz) - Z0, int(px) - X0])
    S = [
        beam(px, max(2.0, at(tall, px, pz) - 14), pz, a, el, long, wide, thick, curl, 6 * (-1) ** k, 400 + k, 0.45)
        for k, (px, pz, a, el, long, wide, thick, curl) in enumerate(SLABS)
    ]
    S = np.array(S, f32)
    C.slabs(ptr(S), D(len(S)))
    g = np.random.default_rng(43)  # fallen blocks at the foot
    foot = ndimage.binary_dilation(wall > 0.05, iterations=16) & (wall < 0.01) & (way > 17) & (z > -420)
    B = []
    for k in g.choice(foot.size, 150, replace=False, p=(foot / foot.sum()).ravel()):
        j, i = divmod(int(k), NX)
        big = float(np.clip(g.lognormal(1.2, 0.55), 1.8, 11))
        if way[j, i] > big * 1.3 + 9:
            B.append((X0 + i, g.uniform(0.0, 0.3) * big, Z0 + j, big, g.integers(1, 1 << 20)))

    for n, b in enumerate(B):
        B[n] = (b[0], b[1] + max(at(tall, b[0], b[2]), at(earth, b[0], b[2])) - 0.2 * b[3], *b[2:])
    B = np.array(B, f32)
    C.blocks(ptr(B), D(len(B)))
    o, n, grid, P, T = cut(-6.0, 330.0, STEP, 0, X0, Z0, NX, NZ)
    light = Light(grid, o, n, STEP)
    deep = ndimage.map_coordinates(earth, [P[:, 2] - Z0, P[:, 0] - X0], order=1, mode="nearest") - P[:, 1]
    # away with what nobody sees: stone in the ground, and the bottom of the block
    T = T[(deep[T].min(1) < 3.0) & (P[T][:, :, 1].max(1) > -5.0)]
    e = np.concatenate([T[:, :2], T[:, 1:]])
    _, part = csgraph.connected_components(
        sparse.coo_matrix((np.ones(len(e), np.int8), (e[:, 0], e[:, 1])), shape=(len(P), len(P))), directed=False
    )
    low = np.full(part.max() + 1, 1e9)
    np.minimum.at(low, part, P[:, 1])
    T = T[~((low > 12) & (np.bincount(part) < 6000))[part[T[:, 0]]]]  # splinters that hang in the air
    pieces = split("rang", P, T, light, 0, 160, X0, Z0)
    write("range.bin", pieces)
    print("range: %d triangles in %d pieces, %.1f s" % (sum(len(q[4]) for q in pieces), len(pieces), time.time() - t0))


if __name__ == "__main__":
    main()
