"""Small helpers for everything that is computed for the starting place."""

import numpy as np, ctypes
from compiled import compiled


def _fast():
    f = compiled("noise").grad
    P = ctypes.POINTER(ctypes.c_float)
    f.argtypes = [P, P, ctypes.c_long, ctypes.c_uint32, P, P, P]
    f.restype = None
    return f


_C = _fast()


def _h(i, j, s):
    n = (
        (i.astype(np.uint32) * np.uint32(374761393))
        ^ (j.astype(np.uint32) * np.uint32(668265263))
        ^ np.uint32((s * 2246822519 + 3266489917) & 0xFFFFFFFF)
    )
    n = (n ^ (n >> np.uint32(13))) * np.uint32(1274126177)
    n = (n ^ (n >> np.uint32(16))) * np.uint32(2654435769)
    return n ^ (n >> np.uint32(15))


_A = np.linspace(0, 2 * np.pi, 256, endpoint=False)
_GX = np.cos(_A).astype(np.float32)
_GZ = np.sin(_A).astype(np.float32)


def grad(x, z, s):
    """gradient noise, about -1..1, one bump per unit"""
    if _C is not None:
        x, z = np.broadcast_arrays(np.asarray(x, np.float32), np.asarray(z, np.float32))
        x = np.ascontiguousarray(x)
        z = np.ascontiguousarray(z)
        o = np.empty(x.shape, np.float32)
        p = lambda a: a.ctypes.data_as(ctypes.POINTER(ctypes.c_float))
        _C(p(x), p(z), x.size, (s * 2246822519 + 3266489917) & 0xFFFFFFFF, p(_GX), p(_GZ), p(o))
        return o
    x = np.asarray(x, np.float32)
    z = np.asarray(z, np.float32)
    i = np.floor(x)
    j = np.floor(z)
    fx = x - i
    fz = z - j
    i = i.astype(np.int32)
    j = j.astype(np.int32)
    u = fx * fx * fx * (fx * (fx * 6 - 15) + 10)
    v = fz * fz * fz * (fz * (fz * 6 - 15) + 10)

    def c(a, b):
        k = _h(i + a, j + b, s) & np.uint32(255)
        return _GX[k] * (fx - a) + _GZ[k] * (fz - b)

    a = c(0, 0)
    b = c(1, 0)
    d = c(0, 1)
    e = c(1, 1)
    return 1.5 * ((a + (b - a) * u) * (1 - v) + (d + (e - d) * u) * v)


def fbm(x, z, size, s, octaves=4, gain=0.5):
    o = 0
    a = 1
    t = 0
    for k in range(octaves):
        o = o + a * grad(x / size * 2**k + 17.3 * k, z / size * 2**k - 9.1 * k, s + k)
        t += a
        a *= gain
    return o / t


def ridged(x, z, size, s, octaves=3):
    o = 0
    a = 1
    t = 0
    for k in range(octaves):
        o = o + a * (1 - 2 * np.abs(grad(x / size * 2**k + 5.7 * k, z / size * 2**k + 3.3 * k, s + k)))
        t += a
        a *= 0.5
    return o / t


def smooth(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def bump(x, z, cx, cz, rx, rz, turn=0.0):
    c, s = np.cos(turn), np.sin(turn)
    u = (x - cx) * c + (z - cz) * s
    v = -(x - cx) * s + (z - cz) * c
    return np.exp(-((u / rx) ** 2) - (v / rz) ** 2)


def smax(a, b, k):
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.maximum(a, b) + h * h * k * 0.25


def spline(p, step, closed=False):
    """Catmull-Rom through the points, resampled evenly"""
    p = np.asarray(p, float)
    n = len(p)
    out = []
    for i in range(n if closed else n - 1):
        g = (lambda k: p[k % n]) if closed else (lambda k: p[min(max(k, 0), n - 1)])
        a, b, c, d = g(i - 1), g(i), g(i + 1), g(i + 2)
        t = np.linspace(0, 1, 60, endpoint=False)[:, None]
        out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t**2 + (3 * b - a - 3 * c + d) * t**3))
    if not closed:
        out.append(p[-1:])
    q = np.concatenate(out)
    q = np.concatenate([q, q[:1]]) if closed else q
    l = np.r_[0, np.cumsum(np.hypot(*np.diff(q[:, :2], axis=0).T))]
    m = max(4, int(round(l[-1] / step)))
    s = np.linspace(0, l[-1], m + 1)
    r = np.stack([np.interp(s, l, q[:, k]) for k in range(q.shape[1])], 1)
    return r[:-1] if closed else r
