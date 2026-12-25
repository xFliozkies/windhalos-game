"""Looks whether the rock of the red range fits the land: nowhere may a flat sheet of stone lie over the meadow (that happened on 2026-12-26: one walked on it, with the grass underneath).
Runs with every build of the land and stops it if something is wrong. It changes nothing."""

import sys

import numpy as np
from scipy import ndimage

from ground import FINE, OUT
from plain import AT

MOST = 400  # square metres of one sheet. The flat top of a fallen block has less
CELL = 4.0


def triangles():
    with open(OUT / "range.bin", "rb") as f:
        out = []
        for _ in range(np.fromfile(f, np.int32, 1)[0]):
            f.read(8)
            n, m = np.fromfile(f, np.int32, 2)
            p = np.fromfile(f, np.float32, n * 3).reshape(-1, 3)
            f.seek(n * (12 + 4 + 8), 1)
            out.append(p[np.fromfile(f, np.int32, m * 3).reshape(-1, 3)])
    return np.concatenate(out) + np.array([AT[0], 0, AT[1]], np.float32)


def sheets():
    """Area, x, z and height over the land of each flat piece of stone that lies up to 8 m above it."""
    land = np.fromfile(OUT / "fine_solid.f32", np.float32).reshape(FINE["nz"], FINE["nx"])
    t = triangles()
    n = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
    size = np.linalg.norm(n, axis=1)
    c = t.mean(1)
    k = (np.abs(n[:, 1]) > 0.98 * size) & (c[:, 0] < FINE["x"] + FINE["nx"] - 2)
    c, size = c[k], size[k] / 2
    over = c[:, 1] - ndimage.map_coordinates(land, [c[:, 2] - FINE["z"], c[:, 0] - FINE["x"]], order=1, mode="nearest")
    k = (over > 0.3) & (over < 8.0)
    c, size, over = c[k], size[k], over[k]
    low = np.array([FINE["x"], FINE["z"]])
    i, j = ((c[:, [0, 2]] - low) / CELL).astype(int).T
    area = np.zeros((int(FINE["nz"] / CELL) + 1, int(FINE["nx"] / CELL) + 1))
    np.add.at(area, (j, i), size)
    name, many = ndimage.label(area > 0.5 * CELL * CELL)
    of = name[j, i]
    out = []
    for a in range(1, many + 1):
        k = of == a
        out.append((float(size[k].sum()), *np.average(c[k][:, [0, 2]], axis=0, weights=size[k]), float(over[k].max())))
    return sorted(out, reverse=True)


if __name__ == "__main__":
    found = sheets()
    bad = [q for q in found if q[0] > MOST]
    print("rock: the largest flat piece over the land has %d square metres" % (found[0][0] if found else 0))
    if bad:
        for area, x, z, over in bad[:8]:
            print("  %d square metres of flat rock at x %d, z %d, up to %.1f m over the land" % (area, x, z, over))
        sys.exit("Flat rock lies over the land, one would walk on it with the meadow underneath. See land/red/range.py")
