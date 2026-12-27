"""Takes corners out of a shape that nobody can miss: less than half a pixel at the distance where its level is seen.
The corners that stay keep their place, light, picture and color. meshoptimizer (MIT) does the work."""

import ctypes

import numpy as np
from meshoptimizer._loader import lib

at, size, real = ctypes.c_void_p, ctypes.c_size_t, ctypes.c_float
lib.meshopt_simplifyWithAttributes.argtypes = [at, at, size, at, size, size, at, size, at, size, at, size, real, ctypes.c_uint, at]
lib.meshopt_simplifyWithAttributes.restype = size
ABSOLUTE = 4  # the error is given in metres
LOCKED = 1  # corners on an open edge stay
OUTSIDE = (0.0008, 0.010, 0.020)  # metres, for each level: walls, roofs, doors. The second begins 13 m away, the third 44 m
THINGS = (0.0006, 0.004, 0.010)  # the rooms and what stands in them: the second begins 6 to 14 m away
TURN = 0.012  # metres of error that a normal turned by 1 counts for
BEND = 0.02  # a house has settled (kit.gd, Bend): a straight line L metres long gets a bow of about this times L * L / 4. Flat boards have to keep the corners for that
SHADE = 0.010  # the same for the color and the baked darkness


def lighter(
    v, n, u, k, color, f, error, bends=True, edges=False
):  # color: 0 to 255. bends: a part of the house, no thing in it. edges: keep them, another piece goes on there. Returns fewer triangles of the same corners
    if len(f) < 24:
        return f
    key = np.concatenate([np.ascontiguousarray(a.astype("<f4")).view(np.uint8).reshape(len(v), -1) for a in (v, n, u, k, color)], 1)
    _, first, own = np.unique(key.view(f"V{key.shape[1]}").ravel(), return_index=True, return_inverse=True)
    ix = np.ascontiguousarray(own.ravel()[f].astype("<u4").ravel())
    p = np.ascontiguousarray(v[first].astype("<f4"))
    more = np.ascontiguousarray(
        np.concatenate([n[first], color[first] / 255.0, BEND * p[:, [0, 2]] ** 2, BEND * p[:, [1]] ** 2], 1).astype("<f4")
    )
    weights = np.array([TURN] * 3 + [SHADE * 0.6] * 3 + [SHADE] + [1.0 if bends else 0.0] * 3, "<f4")
    out, bad = np.zeros(len(ix), "<u4"), np.zeros(1, "<f4")
    many = lib.meshopt_simplifyWithAttributes(
        out.ctypes.data,
        ix.ctypes.data,
        len(ix),
        p.ctypes.data,
        len(p),
        12,
        more.ctypes.data,
        40,
        weights.ctypes.data,
        10,
        None,
        0,
        error,
        ABSOLUTE | (LOCKED if edges else 0),
        bad.ctypes.data,
    )
    return first[out[:many]].reshape(-1, 3)
