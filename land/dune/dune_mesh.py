"""Run: cuts the sand into pieces for the engine, as ../mesh.py does outside. Imported: the tools with which rocks, houses and plants of the desert are made.
A shape is a formula f(x, y, z): metres to its surface, less than 0 inside. skin() lays a net of triangles round it."""

import numpy as np

from noise import grad
from where import OUT


def n3(x, y, z, size, seed):  # soft noise in space, about -1..1
    return 0.7 * (grad(x / size + 0.31 * y / size, z / size - 0.27 * y / size, seed) + grad(y / size + 5.3, (x - 0.6 * z) / size, seed + 1))


def box(x, y, z, at, half, r=0.0):  # a box with round edges
    q = [np.abs(a - c) - (h - r) for a, c, h in zip((x, y, z), at, half)]
    out = np.sqrt(np.maximum(q[0], 0) ** 2 + np.maximum(q[1], 0) ** 2 + np.maximum(q[2], 0) ** 2)
    return out + np.minimum(np.maximum(np.maximum(q[0], q[1]), q[2]), 0) - r


def join(a, b, k):  # two bodies grown together over k metres
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * k * 0.25


def without(a, b, k):  # a, with b cut out of it
    return -join(-a, b, k)


def beds(y, thick, seed, soft=0.12):  # layers of stone: how far each one stands back, 0..1, and how deep the seam between two is, 0..1
    r = np.random.default_rng(seed)
    edges = np.cumsum(thick * r.uniform(0.45, 1.7, 80)) - thick * 20
    back = r.random(81)
    i = np.searchsorted(edges, y)
    near = np.minimum(np.abs(y - edges[np.clip(i - 1, 0, 79)]), np.abs(edges[np.clip(i, 0, 79)] - y)) / thick
    up = np.clip((y - edges[np.clip(i - 1, 0, 79)]) / (soft * thick), 0, 1)
    return back[np.clip(i - 1, 0, 80)] * (1 - up) + back[np.clip(i, 0, 80)] * up, np.exp(-((near / 0.09) ** 2))


def separate_edges(v, step):
    # Two opposite inside corners on a grid face would put four triangles on a single edge.
    # Shave the shallower corner. Each pass removes solid samples only, so this always ends.
    changed = True
    while changed:
        changed = False
        for axis in range(3):
            grid = np.moveaxis(v, axis, 0)
            a, b = grid[:, :-1, :-1], grid[:, 1:, :-1]
            c, d = grid[:, :-1, 1:], grid[:, 1:, 1:]
            cross = ((a < 0) == (d < 0)) & ((b < 0) == (c < 0)) & ((a < 0) != (b < 0))
            if not cross.any():
                continue
            changed = True
            for left, right in ((a, d), (b, c)):
                pair = cross & (left < 0)
                take_left = pair & (left >= right)
                left[take_left] = step * 0.1
                right[pair & ~take_left] = step * 0.1


def skin(f, lo, hi, step, floor=True, wide=1.0, closed=False):
    """The net round f in the box lo..hi. Returns points, normals, how open each point lies (0..1), triangles (clockwise in front, as the engine wants it). floor: the land at y = 0 takes light away"""
    lo, hi = np.asarray(lo, float), np.asarray(hi, float)
    n = np.ceil((hi - lo) / step).astype(int) + 1
    ax = [np.float32(lo[k] + np.arange(n[k]) * step) for k in range(3)]
    v = np.stack([f(*np.broadcast_arrays(x, ax[1][:, None], ax[2][None, :])) for x in ax[0]]).astype(np.float32)
    if closed:
        separate_edges(v, step)
    inside = v < 0
    c = [slice(None, -1), slice(1, None)]
    count = sum(inside[c[a], c[b], c[d]].astype(np.int8) for a in (0, 1) for b in (0, 1) for d in (0, 1))
    cell = np.argwhere((count > 0) & (count < 8))
    number = np.full(count.shape, -1, np.int32)
    number[tuple(cell.T)] = np.arange(len(cell))
    sum_, many = np.zeros((len(cell), 3)), np.zeros(len(cell))
    for axis in range(3):
        for a in (0, 1):
            for b in (0, 1):
                p = np.insert(np.array([a, b]), axis, 0)
                q = p.copy()
                q[axis] = 1
                v0, v1 = v[tuple((cell + p).T)], v[tuple((cell + q).T)]
                m = (v0 < 0) != (v1 < 0)
                t = v0[m] / (v0[m] - v1[m])
                e = (cell[m] + p).astype(float)
                e[:, axis] += t
                sum_[m] += e
                many[m] += 1
    pos = lo + sum_ / many[:, None] * step
    faces = []
    for axis in range(3):
        o = [k for k in range(3) if k != axis]
        s = [slice(1, -1)] * 3
        s[axis] = slice(None)
        w = inside[tuple(s)]
        up, down = [slice(None)] * 3, [slice(None)] * 3
        up[axis], down[axis] = slice(1, None), slice(None, -1)
        for flip in (False, True):
            a, b = w[tuple(down)], w[tuple(up)]
            e = np.argwhere((a & ~b) if not flip else (~a & b))
            e[:, o] += 1
            k = []
            for i, j in ((0, 0), (1, 0), (1, 1), (0, 1)):
                g = e.copy()
                g[:, o[0]] -= i
                g[:, o[1]] -= j
                k.append(number[tuple(g.T)])
            if flip != (axis == 1):
                k = k[::-1]
            faces += [np.stack([k[0], k[1], k[2]], 1), np.stack([k[0], k[2], k[3]], 1)]
    faces = np.concatenate(faces)[:, ::-1]

    def slope(p):
        e = step * 0.35
        g = np.stack([f(*(p + d).T) - f(*(p - d).T) for d in np.eye(3) * e], 1)
        return g / np.maximum(np.linalg.norm(g, axis=1), 1e-9)[:, None], np.linalg.norm(g, axis=1) / (2 * e)

    for _ in range(2):  # onto the surface itself
        g, k = slope(pos)
        pos = pos - g * np.clip(f(*pos.T) / np.maximum(k, 0.3), -0.5 * step, 0.5 * step)[:, None]
    g, _ = slope(pos)
    sky = np.zeros(len(pos))
    for d, w in ((0.12, 0.2), (0.35, 0.25), (0.9, 0.25), (2.2, 0.3)):
        d = d * wide
        q = pos + g * d + [0, 0.35 * d, 0]
        room = f(*q.T)
        room = np.minimum(room, np.maximum(q[:, 1], 0) + 0.25 * d) if floor else room
        sky += w * np.clip(room / d, 0, 1)
    return pos.astype(np.float32), g.astype(np.float32), sky.astype(np.float32), faces.astype(np.int32)


def color(*c):  # four numbers 0..1 for each point
    return (np.clip(np.stack(np.broadcast_arrays(*c), -1), 0, 1) * 255 + 0.5).astype(np.uint8)


def write_pieces(
    file, pieces
):  # name (8 letters), points, normals, four small numbers, two large ones, triangles: as stone() in ../../game/build.gd reads it
    with open(OUT / file, "wb") as o:
        np.array([len(pieces)], np.int32).tofile(o)
        for name, p, n, c, uv, t in pieces:
            assert len(name) <= 8, name
            o.write(name.encode().ljust(8, b"\0"))
            np.array([len(p), len(t)], np.int32).tofile(o)
            np.asarray(p, np.float32).tofile(o)
            np.asarray(n, np.float32).tofile(o)
            np.asarray(c, np.uint8).tofile(o)
            np.asarray(uv, np.float32).tofile(o)
            np.asarray(t, np.int32).tofile(o)
    print(file, len(pieces), "pieces,", sum(len(q[5]) for q in pieces), "triangles")


def write_places(file, kinds):  # kind: rows of x, y, z, turn, size, lean, lean -> ready matrices, as the engine takes them
    with open(OUT / file, "wb") as o:
        np.array([len(kinds)], np.int32).tofile(o)
        for name, rows in kinds.items():
            q = np.array(rows, float).reshape(-1, 7)
            t, s = q[:, 3], q[:, 4]
            c, k, z = np.cos(t), np.sin(t), 0 * t
            turn = np.stack([np.stack([c, z, k], 1), np.stack([z, z + 1, z], 1), np.stack([-k, z, c], 1)], 1)
            a, b = q[:, 5], q[:, 6]
            lean = np.stack(
                [np.stack([np.cos(b), -np.sin(b), z], 1), np.stack([np.sin(b), np.cos(b), z], 1), np.stack([z, z, z + 1], 1)], 1
            )
            tip = np.stack([np.stack([z + 1, z, z], 1), np.stack([z, np.cos(a), -np.sin(a)], 1), np.stack([z, np.sin(a), np.cos(a)], 1)], 1)
            m = turn @ lean @ tip * s[:, None, None]
            o.write(name.encode().ljust(8, b"\0"))
            np.array([len(q)], np.int32).tofile(o)
            np.concatenate([m, q[:, :3, None]], 2).astype(np.float32).tofile(o)
    print(file, {k: len(v) for k, v in kinds.items()})


class Land:  # the finished heights, for whatever stands on them
    def __init__(self):
        from dune_plan import FAR, FINE

        self.fine = FINE
        self.h = np.fromfile(OUT / "fine_height.f32", np.float32).reshape(FINE["nz"], FINE["nx"])
        self.far = np.fromfile(OUT / "far_height.f32", np.float32).reshape(FAR["nz"], FAR["nx"])
        gz, gx = np.gradient(self.h)
        self.steep = np.hypot(gx, gz)

    def at(self, x, z):
        from stones import between

        return between(self.h, self.fine, x, z)

    def look(self, a, x, z):
        return a[np.clip(np.asarray(z) + 1024, 0, 2047).astype(int), np.clip(np.asarray(x) + 1024, 0, 2047).astype(int)]


def main():
    from dune_plan import FAR, FINE
    from mesh import piece, write

    land = Land()
    out = []
    for j in range(0, FINE["nz"], 128):
        for i in range(0, FINE["nx"], 128):
            out.append(piece(land.h, FINE, i, j, 128, 1.5))
    lo = int((FINE["x"] - FAR["x"]) / FAR["s"])
    for j in range(0, FAR["nz"], 128):
        for i in range(0, FAR["nx"], 128):
            if not (lo <= i < lo + 256 and lo <= j < lo + 256):
                out.append(piece(land.far, FAR, i, j, 128, 12.0))
    write((128, out))
    print(len(out), "pieces of sand")


if __name__ == "__main__":
    main()
