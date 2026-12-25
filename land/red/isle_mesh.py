"""Cuts the ground of the island into pieces for the engine, as ../mesh.py does with the land outside: game/data/red/ground.bin. There is no ground in the void."""

import numpy as np

from isle_ground import FINE, N, OUT, VOID
from mesh import piece, tris, write


def solid(t, P):  # only the triangles that have land at all three corners
    t = t.reshape(-1, 3)
    return t[(P[t][:, :, 1] > VOID / 2).all(1)].ravel()


if __name__ == "__main__":
    land = np.fromfile(OUT / "fine_solid.f32", np.float32).reshape(N, N)
    whole = tris(128)
    out = []
    for j in range(0, N - 1, 128):
        for i in range(0, N - 1, 128):
            P, Q, levels = piece(land, FINE, i, j, 128, 2.5)
            levels = [(most, solid(t, P)) for most, t in levels]
            full = solid(whole, P)
            if levels[0][1].size == 0:
                continue
            P[P[:, 1] < VOID / 2, 1] = 0.0
            out.append((P, Q, levels, full))
    write((128, out))
    print(len(out), "pieces")
