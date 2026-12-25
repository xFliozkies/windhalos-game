"""Cuts the two height grids into pieces for the engine: game/data/ground.bin. Each piece: points, normals, and coarser levels, each with the number of metres it may be off, so that the engine can choose without anyone seeing it.
A level has triangles only where the land bends (mesh.c)."""

import numpy as np, sys, ctypes
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from ground import FINE, FAR, OUT, N, VOID
from inside import BACK
from compiled import compiled

OFF = {1.0: (0.03, 0.08, 0.2, 0.5, 1.2, 3.0), 8.0: (0.3, 0.8, 2.0, 5.0, 12.0, 30.0)}  # metres, by the size of the grid
C = compiled("mesh")
F = ctypes.POINTER(ctypes.c_float)
I = ctypes.POINTER(ctypes.c_int)
C.errors.argtypes = [F, ctypes.c_int, F]
C.errors.restype = None
C.list.argtypes = [F, ctypes.c_int, ctypes.c_float, I]


def grid(name):
    return np.fromfile(OUT / f"{name}_solid.f32", np.float32).reshape(N, N)


def piece(h, g, i0, j0, n, skirt):  # n quads along one side; a curtain round the edge hides hair cracks between levels
    i = np.clip(i0 + np.arange(n + 1), 0, N - 1)
    j = np.clip(j0 + np.arange(n + 1), 0, N - 1)
    y = h[np.ix_(j, i)]
    e = np.pad(y, 1, mode="reflect", reflect_type="odd")
    s = g["s"]
    nx = -(e[1:-1, 2:] - e[1:-1, :-2]) / (2 * s)
    nz = -(e[2:, 1:-1] - e[:-2, 1:-1]) / (2 * s)
    x, z = np.meshgrid(g["x"] + i0 * s + np.arange(n + 1) * s, g["z"] + j0 * s + np.arange(n + 1) * s)
    P = np.stack([x, y, z], -1).reshape(-1, 3)
    Q = np.stack([nx, np.ones_like(nx), nz], -1).reshape(-1, 3)
    Q /= np.linalg.norm(Q, axis=1)[:, None]
    y = np.ascontiguousarray(y, np.float32)
    err = np.empty_like(y)
    C.errors(y.ctypes.data_as(F), n, err.ctypes.data_as(F))
    room = np.empty(n * n * 6 + 24 * n, np.int32)
    levels = []
    for most in OFF[s]:
        k = C.list(err.ctypes.data_as(F), n, most, room.ctypes.data_as(I))
        levels.append((most, room[:k].copy()))
    r = ring(n)
    return np.concatenate([P, P[r] - [0, skirt, 0]]).astype(np.float32), np.concatenate([Q, Q[r]]).astype(np.float32), levels


def solid(t, P):  # only the triangles that have land at all three corners
    t = t.reshape(-1, 3)
    return t[(P[t][:, :, 1] > VOID / 2).all(1)].ravel()


def ring(n):
    w = n + 1
    return np.r_[np.arange(n), np.arange(n) * w + n, n * w + n - np.arange(n), (n - np.arange(n)) * w]


def tris(n):
    w = n + 1
    a = (np.arange(n)[:, None] * w + np.arange(n)).ravel()
    t = np.stack([a, a + 1, a + w, a + 1, a + w + 1, a + w], 1).reshape(-1, 3)
    r = ring(n)
    s = w * w + np.arange(4 * n)
    r2 = np.roll(r, -1)
    s2 = np.roll(s, -1)
    return np.concatenate([t, np.stack([r, s, r2, r2, s, s2], 1).reshape(-1, 3)]).astype(np.int32)


if __name__ == "__main__":
    far = grid("far")
    out, space = [], []  # space: 0 the land outside, 1 the island
    q = 128
    both = {k: np.fromfile(OUT / f"fine_{k}.f32", np.float32).reshape(N, N) for k in ("outside", "inside")}
    for j in range(0, N - 1, q):
        for i in range(0, N - 1, q):
            for which, name in enumerate(("outside", "inside")):
                if which == 0 and FINE["z"] + j + q <= BACK - 20 and FINE["x"] + i < 1400:
                    continue  # behind the range nobody sees it
                p = piece(both[name], FINE, i, j, q, 2.5)
                if which:  # there is no land in the void: cut it away
                    p = (*p[:2], [(most, solid(t, p[0])) for most, t in p[2]])
                    if p[2][0][1].size == 0:
                        continue
                    p[0][p[0][:, 1] < VOID / 2, 1] = 0.0
                out.append(p)
                space.append(which)
    f = lambda c: (c - np.array([FAR["x"], FAR["z"]])) / FAR["s"]
    lo = f(np.array([FINE["x"], FINE["z"]]))
    hi = lo + 256
    k = len(out)
    small = []
    for j in range(0, N, 128):
        for i in range(0, N, 128):
            if i + 128 <= lo[0] or i >= hi[0] or j + 128 <= lo[1] or j >= hi[1]:
                out.append(piece(far, FAR, i, j, 128, 14.0))
            else:
                for b in range(j, j + 128, 32):
                    for a in range(i, i + 128, 32):
                        if not (a >= lo[0] and a + 32 <= hi[0] and b >= lo[1] and b + 32 <= hi[1]):
                            small.append(piece(far, FAR, a, b, 32, 8.0))
    with open(OUT / "ground.bin", "wb") as o:
        for n, pieces in ((128, out), (32, small)):
            t = tris(n)
            np.array([n, len(pieces)], np.int32).tofile(o)
            for number, (P, Q, levels) in enumerate(pieces):
                np.array([space[number] if n == 128 and number < len(space) else 0], np.int32).tofile(o)
                full = solid(t, P) if n == 128 and number < len(space) and space[number] else t
                np.array([full.size], np.int32).tofile(o)
                full.tofile(o)
                P.tofile(o)
                Q.tofile(o)
                np.array([len(levels)], np.int32).tofile(o)
                for most, few in levels:
                    np.array([most], np.float32).tofile(o)
                    np.array([few.size], np.int32).tofile(o)
                    few.tofile(o)
    m = lambda p: [int(np.mean([q[2][i][1].size / 3 for q in p])) for i in range(len(OFF[1.0]))]
    print(k, "fine pieces, triangles by level 33280", m(out[:k]), "-", len(out) - k, "far", m(out[k:]), "-", len(small), "between")
