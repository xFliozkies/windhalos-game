"""The slabs that "tak mor" tears out of the land (game/words/rift.gd): six broken pieces, sculpted once here and not in the game.
uv run --with numpy,scikit-image,fast-simplification,scipy python tools/rift/slabs.py   writes game/assets/wrath/slabs.bin
A slab stands on the ground at 0, its foot below. x along the crack, y up, +z toward the crack. Its back and top were the surface of the land, its front is fresh broken stone.
Each point: place, normal, place on the stone in metres (for the material), and how much turf lies there."""

from pathlib import Path

import fast_simplification
import numpy as np
from scipy.ndimage import gaussian_filter
from skimage.measure import marching_cubes

OUT = Path(__file__).resolve().parents[2] / "game/assets/wrath/slabs.bin"
STEP = 0.035
# width, height over the ground, thickness
SIZES = [(3.0, 2.9, 0.85), (2.5, 2.2, 0.75), (3.4, 3.3, 1.0), (2.2, 1.5, 0.7), (2.8, 2.5, 0.8), (1.9, 1.1, 0.65)]
FOOT = 1.3


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def field(rng, shape, s):  # soft noise, about -1 to 1
    f = gaussian_filter(rng.standard_normal(shape), s, mode="wrap")
    return f / (f.std() * 2.2)


def facets(rng, p, size, deep, way):  # broken faces: the stone jumps from plane to plane along one direction
    cells = rng.uniform(-3.5, 3.5, (int(90 / size), 3))
    lean = unit(rng.standard_normal((len(cells), 3))) * 0.30
    best = np.full(p.shape[:-1], 1e9)
    out = np.zeros(p.shape[:-1])
    for c, n in zip(cells, lean, strict=True):
        d = ((p - c) ** 2 * [1.0, 1.0, 1.0]).sum(-1)
        near = d < best
        best = np.where(near, d, best)
        out = np.where(near, ((p - c) @ n), out)
    return np.clip(out, -1.2, 1.2) * deep


def slab(seed, size):
    rng = np.random.default_rng(seed)
    w, h, t = size
    lo = np.array([-w / 2 - 0.35, -FOOT - 0.2, -t / 2 - 0.45])
    hi = np.array([w / 2 + 0.35, h + 0.35, t / 2 + 0.45])
    n = np.ceil((hi - lo) / STEP).astype(int)
    p = np.stack(np.meshgrid(*[lo[i] + STEP * np.arange(n[i]) for i in range(3)], indexing="ij"), -1)
    q = p + np.stack([field(rng, n, 14) * 0.10 for _ in range(3)], -1)
    d = np.full(n, -9.0)
    planes = [([0, 0, 1], t / 2), ([0, 0, -1], t / 2), ([0, -1, 0], FOOT)]
    for s in (-1, 1):  # the sides lean, each in two breaks
        planes += [([s, rng.uniform(0.02, 0.22), rng.uniform(-0.2, 0.2)], w / 2 * rng.uniform(0.86, 1.0))]
        planes += [([s, rng.uniform(0.5, 0.9), rng.uniform(-0.3, 0.3)], w / 2 + h * rng.uniform(0.38, 0.5))]
    for _ in range(3):  # the broken top edge
        planes += [([rng.uniform(-0.45, 0.45), 1, rng.uniform(-0.55, 0.2)], h * rng.uniform(0.80, 1.0))]
    planes += [([rng.uniform(-0.2, 0.2), 0.45, 1], t / 2 + h * rng.uniform(0.20, 0.30))]
    for a, b in planes:
        a = np.array(a, float)
        b = b / np.linalg.norm(a)
        e = q @ (a / np.linalg.norm(a)) - b
        k = 0.05  # edges are worn by a hand's breadth, not cut
        m = np.clip(0.5 + 0.5 * (e - d) / k, 0, 1)
        d = d * (1 - m) + e * m + k * m * (1 - m)
    fresh = np.clip(q[..., 2] / t * 2 + 0.6, 0, 1)  # its front and sides are broken, the back is the old surface
    d += facets(rng, p, 1.0, 0.22, 2) * (0.35 + 0.65 * fresh)
    d += facets(rng, p + 7, 0.45, 0.13, 2) * (0.2 + 0.8 * fresh)
    beds = p[..., 1] * 0.25 + p[..., 2] + 0.10 * field(rng, n, 9)  # layers, seen on the sides
    d += 0.022 * np.clip(np.abs((beds / 0.21) % 1 - 0.5) * 6 - 2.3, -1, 0.4) * -1 * (0.4 + 0.6 * fresh)
    d += 0.012 * field(rng, n, 2.2)
    v, f, _, _ = marching_cubes(-d, 0.0, spacing=(STEP,) * 3)
    v, f = fast_simplification.simplify(v.astype(np.float32), f.astype(np.int32), target_count=7000)
    # only the largest piece
    parent = np.arange(len(v))
    for _ in range(200):
        m = parent[f].min(1)
        new = parent.copy()
        np.minimum.at(new, f.ravel(), np.repeat(m, 3))
        if (new == parent).all():
            break
        parent = new
    keep = np.bincount(parent[f[:, 0]]).argmax()
    f = f[parent[f[:, 0]] == keep]
    used, f = np.unique(f, return_inverse=True)
    v, f = v[used], f.reshape(-1, 3)
    # normals out of the shape itself: finer than the net
    grad = np.stack(np.gradient(gaussian_filter(d, 1.0), STEP), -1)
    i = np.clip(np.round(v / STEP).astype(int), 0, n - 1)
    nor = unit(grad[i[:, 0], i[:, 1], i[:, 2]])
    v = v + lo
    c = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    if (c * nor[f].mean(1)).sum() < 0:
        f = f[:, ::-1]
    # the side it is seen from says which two directions run over the stone; points at a corner are doubled
    face = np.abs(np.stack([nor[f][:, k] for k in range(3)], 1).mean(1)).argmax(1)
    key = f.ravel() * 3 + np.repeat(face, 3)
    one, g = np.unique(key, return_inverse=True)
    p3, side = v[one // 3], one % 3
    uv = np.where((side == 0)[:, None], p3[:, [2, 1]], np.where((side == 1)[:, None], p3[:, [0, 2]], p3[:, [0, 1]])) + seed * 5.0
    turf = np.clip(-nor[one // 3][:, 2] * 1.6 - 0.5, 0, 1) * np.clip(p3[:, 1] + 0.4, 0, 1)  # the back was the meadow
    return p3, nor[one // 3], uv, turf, g.reshape(-1, 3)


if __name__ == "__main__":
    data = np.int32(len(SIZES)).tobytes()
    for k, size in enumerate(SIZES):
        v, n, uv, turf, f = slab(k + 3, size)
        hull = v[np.unique(np.argmax(v @ unit(np.random.default_rng(1).standard_normal((60, 3))).T, 0))]  # what one bumps into
        data += np.array([len(v), len(f), len(hull)], np.int32).tobytes()
        for a in (v, n, uv, turf, hull):
            data += a.astype(np.float32).tobytes()
        data += f[:, ::-1].astype(np.int32).tobytes()  # the engine counts corners the other way round
        print(k, size, len(v), "points", len(f), "triangles", "from", v.min(0).round(2), "to", v.max(0).round(2))
    OUT.write_bytes(data)
    print(OUT.name, len(data) // 1024, "KB")
