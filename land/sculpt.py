"""Cuts the island and its mountain out of stone: game/data/isle.bin, the rock in pieces of 128 m. Also isle.npz: where the earth lies on it, and how high the stone stands over it, for ground.py.
What stands where is decided here, by hand. How stone breaks is in sculpt.c."""

import ctypes, os, sys, time
import numpy as np
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from scipy import ndimage, spatial, sparse
from scipy.sparse import csgraph

sys.path.insert(0, str(Path(__file__).parent))
import inside as I
import village
from noise import smooth, ridged, grad, fbm
from compiled import compiled

OUT = Path(__file__).resolve().parent.parent / "game/data"
NEAR = (16.0, 5.0)  # within so many metres of a place where one can stand the stone is worked out finer
STEP = 1.5  # size of the smallest thing the chisel can cut, metres
C = compiled("sculpt")
f32, i8, i32, u8 = np.float32, np.int8, np.int32, np.uint8
ptr = lambda a: a.ctypes.data_as(ctypes.c_void_p)
F, L, D = ctypes.c_float, ctypes.c_long, ctypes.c_int
C.skin.restype = L

# The great slabs. direction (0: towards the crack, + right), distance of the root from the middle, how much its root lies above the slope, how steep it points up (degrees),
# length, half width, half thickness, how much its end curls up, roll
GREAT = [
    # the lowest: broad tongues that lie out over the plain
    (80, 288, 2, 13, 150, 36, 19, 6, 6),
    (-82, 290, 2, 12, 158, 34, 17, 8, -7),
    (-54, 304, 0, 22, 112, 30, 18, 0, 5),
    (52, 330, -2, 10, 96, 30, 17, 0, -8),
    (110, 296, 2, 20, 128, 30, 17, 0, 4),
    (143, 306, 0, 14, 150, 36, 19, 5, -5),
    (178, 296, 2, 19, 142, 33, 18, 0, 7),
    (-150, 306, 0, 15, 138, 34, 18, 6, -4),
    (-114, 298, 2, 24, 126, 30, 17, 0, 6),
    # two lie alone in front of the mountain, the way goes through between them
    (13, 384, -2, 14, 62, 23, 15, 3, -10),
    (-31, 372, -2, 16, 58, 21, 14, 4, 9),
    # the great ones, half way up: they give the mountain its outline
    (66, 196, 8, 27, 206, 42, 25, 4, -6),
    (-68, 248, -2, 30, 200, 44, 25, 8, 8),
    (-40, 262, -4, 22, 126, 36, 22, 4, 4),
    (34, 236, -2, 30, 122, 34, 20, 4, -8),
    (100, 200, 4, 36, 150, 33, 20, 0, 5),
    (-100, 236, 0, 25, 160, 37, 22, 6, -6),
    (130, 206, 2, 29, 162, 36, 21, 0, -4),
    (160, 212, 2, 25, 150, 37, 22, 4, 6),
    (-134, 208, 2, 31, 152, 35, 21, 0, 5),
    (-172, 132, 34, 20, 150, 42, 21, 0, 0),
    # the upper ring, steeper
    (46, 142, 0, 44, 104, 27, 17, 0, 4),
    (-58, 126, 2, 41, 112, 28, 17, 4, -5),
    (100, 120, 2, 46, 106, 26, 16, 0, 3),
    (150, 120, 2, 42, 108, 28, 17, 0, -4),
    (-150, 118, 2, 44, 104, 26, 16, 0, 5),
    (-104, 118, 2, 50, 100, 25, 16, 0, -3),
    (6, 130, -2, 54, 92, 27, 16, 0, 3),
    (-26, 120, 0, 52, 78, 24, 15, 0, -5),
    # the peak: tall columns side by side, the shard stands hidden between them
    (28, 60, -34, 81, 150, 21, 14, 0, 4),
    (58, 62, -34, 76, 118, 19, 13, 0, -6),
    (90, 58, -34, 83, 162, 22, 14, 0, 5),
    (122, 62, -34, 78, 126, 20, 13, 0, -4),
    (156, 58, -34, 82, 146, 21, 14, 0, 6),
    (-172, 62, -34, 77, 120, 20, 13, 0, -5),
    (-154, 68, -34, 82, 170, 20, 15, 0, 5),
    (-76, 58, -34, 82, 152, 21, 14, 0, -4),
    (-46, 62, -34, 77, 128, 19, 13, 0, 5),
    (-22, 66, -34, 74, 96, 17, 12, 0, -5),
]
# Waves of stone on the plain: x, z, where the crest looks to (degrees, 0: towards the crack, + right), length, half width, half thickness, how high it curls
WAVES = [
    (-150, -742, 62, 78, 44, 13, 40),
    (212, -722, -70, 74, 40, 12, 36),
    (-330, -905, 80, 92, 52, 15, 50),
    (392, -880, -96, 84, 46, 14, 44),
    (-392, -1240, 60, 96, 54, 16, 52),
    (468, -1270, -60, 88, 46, 14, 46),
]
# Two halves of a broken rock on the tongue of land: between them one arrives. x, z, direction, steep, length, half width, half thickness
GATE = [
    (-22, -512, -78, 66, 74, 21, 13),
    (-20, -490, -110, 58, 52, 17, 11),
    (-26, -532, -52, 48, 44, 13, 9),
    (34, -506, 84, 70, 62, 19, 12),
    (38, -486, 112, 60, 46, 15, 10),
    (36, -530, 52, 50, 40, 13, 9),
]


def beam(x, y, z, a, el, long, wide, thick, curl, roll, seed, back=0.35):
    a, el, roll = np.radians([a, el, roll])
    u = np.array([np.sin(a) * np.cos(el), np.sin(el), np.cos(a) * np.cos(el)])
    v = np.array([np.cos(a), 0, -np.sin(a)])
    w = np.cross(u, v)
    w = w if w[1] > 0 else -w
    v, w = v * np.cos(roll) + w * np.sin(roll), w * np.cos(roll) - v * np.sin(roll)
    return [x, y, z, *u, *v, *w, long * back, long, wide, thick, curl, seed]


def parallel(job, n, parts=48):
    cut = np.linspace(0, n, parts + 1).astype(int)
    with ThreadPoolExecutor(os.cpu_count()) as e:
        list(e.map(lambda k: job(int(cut[k]), int(cut[k + 1])), range(parts)))


def cut(low, high, step, under, x0=I.X0, z0=I.Z0, nx=I.NX, nz=I.NZ):  # the rock as a skin of triangles
    o = np.array([x0, low, z0], f32)
    n = [int((nx - 1) / step), int((high - low) / step), int((nz - 1) / step)]
    n = [k // 12 * 12 for k in n]
    grid = np.empty((n[2], n[1], n[0]), i8)
    parallel(
        lambda a, b: C.fill(ptr(grid), ptr(o), F(step), D(n[0]), D(n[1]), D(n[2]), D(a * 12), D(b * 12), D(under)),
        n[2] // 12,
        n[2] // 12,
    )
    P, T, tris = np.empty((6000000, 3), f32), np.empty((12000000, 3), i32), L(0)
    np_ = C.skin(ptr(grid), ptr(o), F(step), D(n[0]), D(n[1]), D(n[2]), ptr(P), L(len(P)), ptr(T), L(len(T)), ctypes.byref(tris))
    P, T = P[:np_].copy(), np.ascontiguousarray(T[: tris.value][:, ::-1])  # clockwise is the front in the engine
    fine = np.zeros(np_, u8)
    for _ in range(2):  # the grid leaves teeth on the edges: even them out, then back onto the stone
        P = even(P, T, 0.6)
        settle(P, T, fine, under, step)
    settle(P, T, fine, under, step, True)
    P = unfold(P, T)
    return o, n, grid, P, T


def even(P, T, much):  # every point goes towards the middle of its neighbours; much: one share for all, or one for each
    e, to = T.ravel(), T[:, [1, 2, 0]].ravel()
    many = np.bincount(e, minlength=len(P)).astype(f32)
    mean = np.stack([np.bincount(e, P[to, k], len(P)) for k in range(3)], 1) / np.maximum(many, 1)[:, None]
    much = np.where(many > 0, much, 0)[:, None]
    return np.ascontiguousarray(P * (1 - much) + mean * much, f32)


def settle(P, T, fine, under, step, sharp=False):  # back onto the stone. sharp: points beside an edge go onto the edge
    on = np.zeros(len(P), u8)
    if sharp:
        n = faces(P, T)
        full = np.bincount(T.ravel(), minlength=len(P))
        mean = np.stack([np.bincount(T.ravel(), np.repeat(n[:, k], 3), len(P)) for k in range(3)], 1) / np.maximum(full, 1)[:, None]
        on = (np.linalg.norm(mean, axis=1) < 0.965).astype(u8)  # its triangles look in different directions
    was, before = P.copy(), faces(P, T)
    parallel(lambda a, b: C.settle(ptr(P), ptr(fine), ptr(on), L(a), L(b), D(under), F(step)), len(P), 200)
    for share in (0.5, 0.25, 0.0, 0.0, 0.0):  # a triangle that has turned over would be a hole: its points go back
        bad = (faces(P, T) * before).sum(1) < 0.25
        if not bad.any():
            break
        v = np.unique(T[bad])
        P[v] = was[v] + (P[v] - was[v]) * share


def unfold(P, T):  # where the skin lies double, like a crease in a cloth, its points are drawn even until it lies flat
    e = np.sort(np.stack([T, T[:, [1, 2, 0]]], -1).reshape(-1, 2), 1)
    key = e[:, 0].astype(np.int64) * len(P) + e[:, 1]
    order = np.argsort(key, kind="stable")
    key, tri = key[order], (order // 3).astype(i32)
    q = np.nonzero(key[1:] == key[:-1])[0]
    a, b = tri[q], tri[q + 1]  # the two triangles on every side
    part = np.arange(len(T))
    for turn in range(24):
        n = faces(P, T[part])
        full = np.zeros((len(T), 3), f32)
        full[part] = n
        bad = (full[a] * full[b]).sum(1) < -0.35
        if not bad.any():
            break
        soft = np.zeros(len(P), bool)
        soft[T[a[bad]]] = soft[T[b[bad]]] = True
        if turn % 4 == 3:  # it does not help: take in the neighbours as well
            soft[T[soft[T].any(1)]] = True
        hit = np.nonzero(soft[T].any(1))[0]
        near = T[hit]
        ids, small = np.unique(near, return_inverse=True)
        P[ids] = even(P[ids], small.reshape(-1, 3), np.where(soft[ids], 0.75, 0))
        if turn == 0:
            keep = np.zeros(len(P), bool)  # from now on only what lies round the creases
            keep[T[hit]] = True
            for _ in range(4):
                keep[T[keep[T].any(1)]] = True
            part = np.nonzero(keep[T].any(1))[0]
            inside = np.zeros(len(T), bool)
            inside[part] = True
            k = inside[a] & inside[b]
            a, b = a[k], b[k]
    return P


def faces(P, T):  # which way each triangle looks
    n = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
    return n / (np.linalg.norm(n, axis=1)[:, None] + 1e-9)


def finer(
    P, T, fine, near, step
):  # cuts every triangle with a point in "near" into four; the ones beside them into two or three, so that no gap opens
    n = len(P)
    cut_ = near[T].any(1)
    e = np.sort(np.stack([T, T[:, [1, 2, 0]]], -1).reshape(-1, 2), 1)
    key = e[:, 0].astype(np.int64) * n + e[:, 1]
    halves = np.unique(key[np.repeat(cut_, 3)])
    at = np.searchsorted(halves, key).clip(0, len(halves) - 1)
    m = np.where(halves[at] == key, n + at, -1).reshape(-1, 3)  # the new point on each side of a triangle, or none
    a, b = halves // n, halves % n
    level = int(fine.max()) + 1
    P = np.concatenate([P, (P[a] + P[b]) / 2]).astype(f32)
    fine = np.concatenate([fine, np.full(len(halves), level, u8)])
    fine[np.unique(T[cut_])] = level
    many = (m >= 0).sum(1)
    out = [T[many == 0]]
    t, h = T[many == 3], m[many == 3]
    out += [
        np.stack(q, 1)
        for q in ((t[:, 0], h[:, 0], h[:, 2]), (h[:, 0], t[:, 1], h[:, 1]), (h[:, 2], h[:, 1], t[:, 2]), (h[:, 0], h[:, 1], h[:, 2]))
    ]
    for k in range(3):  # turn each so that the side with the new point comes first
        r = [k, (k + 1) % 3, (k + 2) % 3]
        t, h = T[:, r], m[:, r]
        one = (many == 1) & (h[:, 0] >= 0)
        out += [np.stack([t[one, 0], h[one, 0], t[one, 2]], 1), np.stack([h[one, 0], t[one, 1], t[one, 2]], 1)]
        two = (many == 2) & (h[:, 2] < 0)
        t, h = t[two], h[two]
        out += [np.stack(q, 1) for q in ((h[:, 0], t[:, 1], h[:, 1]), (t[:, 0], h[:, 0], h[:, 1]), (t[:, 0], h[:, 1], t[:, 2]))]
    T = np.ascontiguousarray(np.concatenate(out), i32)
    for sharp in (False, False, True):
        if not sharp:
            P = even(P, T, np.where(fine == level, 0.35, 0))
        settle(P, T, fine, 0, step, sharp)
    P = unfold(P, T)
    return P, T, fine


class Light:  # what the sun and the sky do to a point, worked out on a coarse picture of all stone
    def __init__(self, grid, o, n, step):
        k = 4
        q = grid[: n[2] // k * k, : n[1] // k * k, : n[0] // k * k].reshape(n[2] // k, k, n[1] // k, k, n[0] // k, k)
        self.stone = (q < 0).mean((1, 3, 5), dtype=f32)
        self.o = o + step * (k - 1) / 2
        self.step = step * k
        self.angles = np.array([0, 2.5, 5, 8, 12, 17, 23, 30, 38, 48, 60, 90], f32)
        self.ways = np.array(
            [s * np.cos(np.radians(a)) * I.EAST + np.sin(np.radians(a)) * I.HIGH for s in (1, -1) for a in self.angles], f32
        )

    def on(self, p, under=0, fine=None):  # normals; open to the sky, edge or hollow, sun comes, sun goes, bed, kind
        N, A = np.empty((len(p), 3), f32), np.empty((len(p), 6), f32)
        fine = np.zeros(len(p), u8) if fine is None else fine
        z, y, x = self.stone.shape
        what = (ptr(N), ptr(A), ptr(self.stone), ptr(self.o), F(self.step), D(x), D(y), D(z), ptr(self.ways), ptr(self.angles))
        parallel(lambda a, b: C.shade(ptr(p), ptr(fine), L(a), L(b), *what, D(len(self.angles)), D(under)), len(p), 200)
        return N, A


def hours(
    p, N, A, cell=2.5
):  # when the sun comes and goes, spread softly over a few metres: from point to point it would tear the edge of the shade to pieces
    low = p.min(0) - 3 * cell
    at = ((p - low) / cell).T
    size = tuple((at.max(1) + 4).astype(int))
    k = np.ravel_multi_index(tuple(np.round(at).astype(int)), size)
    for c, side in ((2, 1.0), (3, -1.0)):
        share = np.clip(side * (N @ I.EAST) + 0.25, 0.02, 1)  # the back of a thin slab has other hours: it hardly counts
        many = ndimage.gaussian_filter(np.bincount(k, share, np.prod(size)).reshape(size).astype(f32), 1.1)
        sum_ = ndimage.gaussian_filter(np.bincount(k, share * A[:, c], np.prod(size)).reshape(size).astype(f32), 1.1)
        A[:, c] = ndimage.map_coordinates(sum_, at, order=1) / np.maximum(ndimage.map_coordinates(many, at, order=1), 1e-9)


def split(
    name, P, T, light, under=0, side=128, x0=I.X0, z0=I.Z0, fine=None
):  # in square pieces, so that the engine draws only what is in view
    used = np.unique(T)
    new = np.full(len(P), -1, i32)
    new[used] = np.arange(len(used))
    p, t = np.ascontiguousarray(P[used]), new[T]
    N, A = light.on(p, under, None if fine is None else fine[used])
    hours(p, N, A)
    wrong = (faces(p, t) * N[t].mean(1)).sum(1)
    print(
        "       ",
        name,
        "triangles that look the wrong way:",
        int((np.abs(wrong) > 0.2)[(wrong if np.median(wrong) > 0 else -wrong) < 0].sum()),
        "of",
        len(t),
    )
    tile = np.floor((p[t].mean(1)[:, [0, 2]] - [x0, z0]) / side).astype(int)
    key = tile[:, 1] * 1000 + tile[:, 0]
    pieces = []
    for u in np.unique(key):
        f = t[key == u]
        v = np.unique(f)
        new = np.full(len(p), -1, i32)
        new[v] = np.arange(len(v))
        pieces.append((f"{name}{u % 1000:02d}{u // 1000:02d}", p[v], N[v], A[v], new[f]))
    return pieces


def write(file, pieces):
    with open(OUT / file, "wb") as f:
        np.array([len(pieces)], i32).tofile(f)
        for name, p, N, A, t in pieces:
            f.write(name.ljust(8).encode())
            np.array([len(p), len(t)], i32).tofile(f)
            p.tofile(f)
            N.astype(f32).tofile(f)
            (np.clip(A[:, :4], 0, 1) * 255 + 0.5).astype(u8).tofile(f)
            A[:, 4:6].astype(f32).tofile(f)
            t.astype(i32).tofile(f)


def heap(
    G, P, rim, way, room
):  # earth washed and blown against the foot of every rock: metres to add. Without it a wall stands on the ground like a box on a table
    over = P[:, 1] - ndimage.map_coordinates(G, [P[:, 2] - I.Z0, P[:, 0] - I.X0], order=1, mode="nearest")
    j = np.clip(np.round(P[:, 2] - I.Z0).astype(int), 0, I.NZ - 1)
    i = np.clip(np.round(P[:, 0] - I.X0).astype(int), 0, I.NX - 1)
    line = np.zeros(G.shape, bool)
    line[j[np.abs(over) < 0.45], i[np.abs(over) < 0.45]] = True  # where the skin of the stone comes out of the earth
    tall = np.zeros(G.shape, f32)
    k = (over > 0) & (over < 3.6)
    np.maximum.at(tall, (j[k], i[k]), over[k])
    tall = ndimage.gaussian_filter(ndimage.maximum_filter(tall, 5), 1.5)
    x, z = np.meshgrid(I.X0 + np.arange(I.NX, dtype=f32), I.Z0 + np.arange(I.NZ, dtype=f32))
    luck = np.clip(0.75 + 0.9 * grad(x / 7, z / 7, 641) + 0.35 * grad(x / 2.7, z / 2.7, 642), 0.2, 1.4)  # high here, hardly any there
    far = ndimage.distance_transform_edt(~line)
    up = 0.36 * np.clip(tall - 0.5, 0, 2.8) * luck * np.exp(-((np.clip(far - 0.6, 0, None) / (1.1 + 0.9 * luck)) ** 1.5))
    up *= smooth(0.0, 2.4, way) * smooth(5.0, 9.0, rim) * smooth(1.0, 4.0, I.yard(x, z)[0])
    # and wide: where a high wall ends, what fell from it has made a slope of its own over the years. So a mountain does not stand on a table
    high = np.zeros((G.shape[0] // 4 + 1, G.shape[1] // 4 + 1), f32)
    k = (over > 0) & (over < 60)
    np.maximum.at(high, (j[k] // 4, i[k] // 4), over[k])
    high = ndimage.zoom(ndimage.gaussian_filter(ndimage.maximum_filter(high, 5), 2.0), 4, order=1)[: G.shape[0], : G.shape[1]]
    gz, gx = np.gradient(ndimage.gaussian_filter(G, 3.0))
    gentle = 1 - smooth(0.22, 0.5, np.hypot(gx, gz))  # on a slope there is one already
    reach = 9 + 5 * grad(x / 41, z / 41, 643)
    wide = np.clip(0.17 * (high - 3), 0, 5.0) * np.clip(0.8 + 0.8 * grad(x / 27, z / 27, 644), 0.25, 1.3) * np.exp(-((far / reach) ** 1.35))
    wide *= gentle * smooth(1.0, 14.0, way) * smooth(8.0, 24.0, rim) * smooth(2.0, 10.0, I.yard(x, z)[0]) * room
    return np.maximum(ndimage.gaussian_filter(up, 0.6), ndimage.gaussian_filter(wide, 1.5) + 0.6 * ndimage.gaussian_filter(up, 0.6))


def main():
    t0 = time.time()
    say = lambda *a: print("%5.1f s" % (time.time() - t0), *a, flush=True)
    m = I.maps()
    x, z, h, rim, way, way_y, rocky, plain = (m[k] for k in ("x", "z", "h", "rim", "way", "way_y", "rocky", "plain"))
    at = lambda f, px, pz: ndimage.map_coordinates(f, [np.atleast_1d(pz) - I.Z0, np.atleast_1d(px) - I.X0], order=1, mode="nearest")
    # above the way the earth begins as a soft bank, not as a step
    level = np.minimum(h, way_y + 0.30 * np.clip(way, 0, None))
    h = np.where(way > 0, level + (h - level) * smooth(1.0, 10.0, way + 2.0 * grad(x / 9, z / 9, 611)), h)
    # below the way it falls away over a shoulder, not like a cut
    out = np.clip(way, 0, None)
    h = np.where((way > 0) & (way < 8) & (rim > 6), np.maximum(h, way_y - 0.35 * out - 0.33 * out**2), h)
    sz, sx = np.gradient(ndimage.gaussian_filter(h, 1.0))
    slope = smooth(
        0.95, 1.45, np.hypot(sx, sz)
    )  # earth does not hold on such a slope: there the rock comes out, right up to the edge of the way
    rocky = np.maximum(rocky, slope).astype(f32)
    slope = ndimage.gaussian_filter(ndimage.maximum_filter(slope, 7), 1.0)
    # where stone comes to light, and a lip of stone a little beyond it; everywhere else it lies under the earth
    bare = np.maximum(rocky, 1 - smooth(2.0, 5.5, rim))
    lip = ndimage.gaussian_filter(ndimage.maximum_filter(bare, 11), 1.4)
    rock = h + (0.12 + 0.23 * smooth(-1.5, 1.5, way)) * lip - 2.2 * (1 - lip) - 1.5 * (1 - smooth(-2, 1.5, way)) * (1 - slope)
    steep = ndimage.gaussian_filter(ndimage.maximum_filter(rocky, 5), 1.5)
    outer = (h < way_y + 0.5) & (way < 9)
    steep = steep * np.where(outer, 0.08 + 0.92 * smooth(1.5, 11.0, way), 1)  # below the way the rock holds it: no deep steps there
    gz, gx = np.gradient(ndimage.gaussian_filter(rock, 1.0))
    flat = 1 / np.sqrt(1 + gx * gx + gz * gz)
    # the way through the crack belongs to it as well, open to the sky
    d = I._way_in.query(np.stack([x.ravel(), z.ravel()], 1), distance_upper_bound=40)[0].reshape(x.shape)
    # where the two spaces meet it is as wide as the crack outside (HALF), or one would come out inside the rock beside the way
    d = np.where(np.isfinite(d), d, 40) - 7.0 - 7.5 * smooth(-528.0, -506.0, z)
    open_ = np.where(d < way, 150.0, 10.5).astype(f32)
    way_y = np.where(d < way, h, way_y).astype(f32)
    way = np.minimum(way, d).astype(f32)
    # the underside: a root of stone that hangs into the clouds
    r = np.clip(rim, 0, None)
    deep = (
        16 * (1 - np.exp(-r / 7))
        + 205 * smooth(0, 1, r / 470) ** 0.85
        + 95 * np.clip(ridged(x, z, 170, 501, 3) - 0.25, 0, 1) ** 1.4 * smooth(8, 160, r)
        + 10 * grad(x / 40, z / 40, 503) * smooth(5, 40, r)
    )
    bot = plain - deep
    bot[rim < 0] = plain[rim < 0]
    maps = [np.ascontiguousarray(q, f32) for q in (rock, steep, flat, way, way_y, open_, rim, bot)]
    C.setup(*[ptr(q) for q in maps], D(I.NX), D(I.NZ), F(I.X0), F(I.Z0), ptr(np.array([I.MOUNT[0], I.TOP, I.MOUNT[1], I.R_TOP], f32)))
    S = []
    for k, (a, q, up, el, long, wide, thick, curl, roll) in enumerate(GREAT):
        px, pz = I.around(a, q)
        S.append(beam(px, at(h, px, pz)[0] + up, pz, a, el, long, wide, thick, curl, roll, 100 + k))
    for k, (px, pz, a, long, wide, thick, curl) in enumerate(WAVES):
        S.append(beam(px, at(h, px, pz)[0] + thick * 0.2, pz, a, 4, long, wide, thick, curl, 0, 200 + k, 0.25))
    for k, (px, pz, a, el, long, wide, thick) in enumerate(GATE):
        S.append(beam(px, at(h, px, pz)[0] + 2, pz, a, el, long, wide, thick, 0, 0, 300 + k, 0.3))
    S = np.array(S, f32)
    C.slabs(ptr(S), D(len(S)))
    # fallen blocks: they lie where the walls end, in heaps, large ones with small ones beside them
    g = np.random.default_rng(41)
    wall = ndimage.distance_transform_edt(rocky < 0.5)
    can = (wall > 3) & (wall < 34) & (rim > 25) & (rocky < 0.2)
    weight = np.where(can, np.exp(-wall / 11), 0) + np.where((rim > 25) & (wall >= 34), 0.0022, 0)
    pick = g.choice(weight.size, 260, replace=False, p=(weight / weight.sum()).ravel())
    B = []
    for k in pick:
        j, i = divmod(int(k), I.NX)
        big = float(np.clip(g.lognormal(0.95, 0.55), 1.5, 9.0))
        for q in range(1 + g.integers(0, 5)):
            s = big if q == 0 else big * g.uniform(0.25, 0.6)
            px, pz = I.X0 + i + (0 if q == 0 else g.normal(0, big * 1.5)), I.Z0 + j + (0 if q == 0 else g.normal(0, big * 1.5))
            if s < 1.3 or at(way, px, pz)[0] < s * 1.25 + 0.8 or at(rim, px, pz)[0] < 12:
                continue
            # it came to rest where the ground is gentle, and has sunk in: a third of it lies in the earth, on its lower side too
            lie = [at(h, px + s * 0.8 * np.cos(a), pz + s * 0.8 * np.sin(a))[0] for a in np.arange(6) * np.pi / 3]
            if max(lie) - min(lie) > s * 0.9:
                continue
            B.append((px, 0.5 * (min(lie) + np.mean(lie)) + s * g.uniform(0.0, 0.18), pz, s, g.integers(1, 1 << 20)))
    # In a few places the coast is crumbling away: a trail of pieces leads out and down from it, the largest close to the land. Nowhere does a stone hang alone in the sky
    drift = []
    for a in np.radians([200, 248, 305, 352, 38]) + g.uniform(-0.15, 0.15, 5):
        u = np.array([np.cos(a), np.sin(a)])
        t = np.arange(400.0, 760.0)
        px, pz = I.ISLE[0] + t * u[0], I.ISLE[1] + t * u[1]
        coast = t[np.nonzero(at(rim, px, pz) > 0)[0][-1]]
        out_ = 9.0
        for k in range(9):
            s = float((15.0 - 1.35 * k) * g.uniform(0.7, 1.15))
            q, side = coast + out_ + s * 0.7, g.normal(0, 5 + 1.6 * k)
            px, pz = I.ISLE[0] + q * u[0] - side * u[1], I.ISLE[1] + q * u[1] + side * u[0]
            if I.X0 + 30 < px < I.X0 + I.NX - 30 and I.Z0 + 30 < pz < -560:
                drift.append((px, -4.0 - 0.32 * out_ + g.uniform(-5, 5), pz, s, g.integers(1, 1 << 20)))
            out_ += s * g.uniform(1.0, 1.5)
    B += drift
    B = np.array(B, f32)
    C.blocks(ptr(B), D(len(B)))
    say(len(S), "slabs,", len(B), "blocks")

    # the earth: under the walls it steps up inside the stone, where nobody sees it
    G = h + (ndimage.gaussian_filter(ndimage.minimum_filter(h, 7), 0.8) - h) * smooth(
        0.2, 0.6, ndimage.gaussian_filter(ndimage.maximum_filter(rocky, 3), 0.8)
    )
    inner = ndimage.distance_transform_edt(rocky > 0.5)
    G = G - 7.0 * smooth(0.8, 5.0, inner) * smooth(4.0, 9.0, way)  # deep inside: the faces of the rock step back here and there
    beside = ndimage.gaussian_filter(smooth(0.2, 0.5, ndimage.maximum_filter(rocky, 17)), 2.5)
    level = np.minimum(h, way_y + 0.30 * np.clip(way, 0, None))  # beside the way the ground goes on level into the rock: no step to be seen
    G = G + (level - G) * beside * (1 - smooth(4.0, 7.0, way)) * smooth(-0.6, 0.0, h - way_y)
    G = (G + (h - G) * (1 - smooth(-1.0, 0.5, way))).astype(f32)
    # at the open side of the way it goes down over the shoulder and slips under the rock little by little: it must never end like the edge of a table
    w = np.clip(way, 0, None)
    G = np.where((way < 9) & (h < way_y + 0.5) & (rim > 3), np.maximum(G, h - 0.06 - 0.20 * w - 0.10 * w * w), G).astype(f32)
    # where a terrace of a village has no wall, a bank of earth leads up to it
    for px, pz, py in village.open_sides():
        j0, i0 = int(pz - I.Z0), int(px - I.X0)
        q = (slice(j0 - 9, j0 + 10), slice(i0 - 9, i0 + 10))
        G[q] = np.maximum(G[q], py - 0.10 - 0.52 * np.clip(np.hypot(x[q] - px, z[q] - pz) - 0.4, 0, None))

    o, n, grid, P, T = cut(-12.0, 432.0, STEP, 0)
    say("mountain:", len(T), "triangles")
    roof = np.empty((n[2], n[0]), f32)
    C.roofs(ptr(grid), ptr(o), F(STEP), D(n[0]), D(n[1]), D(n[2]), ptr(roof))
    j, i = np.mgrid[0 : I.NZ, 0 : I.NX] / STEP
    roof = ndimage.map_coordinates(roof, [j, i], order=1, mode="nearest").astype(f32)
    room = np.ones(G.shape, f32)  # the ruins stand on level ground
    for name, frame, p, px, pz, _ in village.placed():
        if frame[3] is None:
            room = np.minimum(room, smooth(4.0, 12.0, np.hypot(x - px, z - pz)))
    G = (G + heap(G, P, rim, way, room)).astype(f32)
    # where stone lies in the ground itself. A roof of rock high above does not count: under it plants can stand
    j, i = np.mgrid[0 : I.NZ, 0 : I.NX]
    j, i = ((v / STEP).round().astype(int).clip(0, m - 1) for v, m in ((j, n[2]), (i, n[0])))
    full = grid[j, ((G + 0.9 - o[1]) / STEP).round().astype(int).clip(0, n[1] - 1), i] < 0
    over = P[:, 1] - at(G, P[:, 0], P[:, 2])
    k = np.abs(over) < 0.4
    full[np.round(P[k, 2] - I.Z0).astype(int).clip(0, I.NZ - 1), np.round(P[k, 0] - I.X0).astype(int).clip(0, I.NX - 1)] = True
    o2, n2, grid2, P2, T2 = cut(-300.0, 24.0, 3.0, 1)
    say("underside:", len(T2), "triangles")
    # what nobody can see goes away: stone under the earth
    deepness = at(G, P[:, 0], P[:, 2]) - P[:, 1]
    hid = (deepness > 1.0) & (at(rim, P[:, 0], P[:, 2]) > 6)
    T = T[~hid[T].all(1) & (P[T][:, :, 1].max(1) > -10.5)]
    T2 = T2[P2[T2][:, :, 1].min(1) < -8.5]
    # splinters that hang in the air without belonging to anything
    e = np.concatenate([T[:, :2], T[:, 1:]])
    _, part = csgraph.connected_components(
        sparse.coo_matrix((np.ones(len(e), i8), (e[:, 0], e[:, 1])), shape=(len(P), len(P))), directed=False
    )
    low = np.full(part.max() + 1, 1e9)
    np.minimum.at(low, part, P[:, 1] - at(G, P[:, 0], P[:, 2]))
    size = np.bincount(part)
    drift = np.array(drift, f32)
    near = spatial.cKDTree(drift[:, :3]).query(P, distance_upper_bound=45)[0] < 45
    keeps = np.zeros(len(size), bool)
    np.logical_or.at(keeps, part, near)
    bad = (low > 0.2) & ~keeps & (size < 6000)
    T = T[~bad[part[T[:, 0]]]]
    say(int((bad & (size > 3)).sum()), "splinters taken away")
    # finer wherever somebody can come close, in two steps: 75 cm, and 37 cm for what is within reach
    sz, sx = np.gradient(ndimage.gaussian_filter(G, 1.0))
    stand = (rim > 1) & (np.hypot(sx, sz) < 1.1) & (roof < G + 0.3)
    stand[1::2] = stand[:, 1::2] = False
    j, i = np.nonzero(stand)
    feet = spatial.cKDTree(np.stack([i + I.X0, G[j, i] + 1.5, j + I.Z0], 1))
    fine = np.zeros(len(P), u8)
    for far in NEAR:
        used = np.unique(T)
        near = np.zeros(len(P), bool)
        near[used] = np.isfinite(feet.query(P[used], distance_upper_bound=far, workers=-1)[0])
        P, T, fine = finer(P, T, fine, near, STEP)
        say("finer:", len(T), "triangles")
    light = Light(grid, o, n, STEP)
    pieces = split("isle", P, T, light, fine=fine) + split("root", P2, T2, light, 1, 256)
    say(sum(len(q[4]) for q in pieces), "triangles in", len(pieces), "pieces,", sum(len(q[1]) for q in pieces), "points")
    write("isle.bin", pieces)
    # the same light for the earth, on every second metre: so that rock and earth are lit as one
    q = (slice(None, None, 2), slice(None, None, 2))
    _, A = light.on(np.ascontiguousarray(np.stack([x[q], G[q] + 0.25, z[q]], -1).reshape(-1, 3), f32))
    sky, rise, down = (ndimage.zoom(ndimage.gaussian_filter(A[:, c].reshape(x[q].shape), 0.6), 2, order=1).astype(f32) for c in (0, 2, 3))
    top = np.maximum(roof, G)
    top[rim < 0] = -400
    top[::4, ::4].astype(f32).tofile(OUT / "isle_top.f32")  # the highest thing over each place, stone or earth: where lightning strikes
    np.savez(OUT / "isle.npz", sky=sky, rise=rise, down=down, earth=G, high=h, roof=roof, rim=rim, way=way, rocky=rocky, full=full)
    say("done")


if __name__ == "__main__":
    main()
