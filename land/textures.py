"""Painted textures, all of them computed: noise, cliff rock, feather clouds. ./make/run.sh textures [name ...]"""

import numpy as np, sys
from pathlib import Path
from PIL import Image
from scipy import ndimage, spatial, interpolate
from concurrent.futures import ThreadPoolExecutor

sys.path.insert(0, str(Path(__file__).parent))
from noise import *
from noise import _h, _GX, _GZ

from where import SHARED as OUT


def tg(x, z, px, pz, s):  # gradient noise that repeats after px, pz bumps
    i = np.floor(x)
    j = np.floor(z)
    fx = x - i
    fz = z - j
    i = i.astype(np.int64)
    j = j.astype(np.int64)
    u = fx**3 * (fx * (fx * 6 - 15) + 10)
    v = fz**3 * (fz * (fz * 6 - 15) + 10)

    def c(a, b):
        k = _h(((i + a) % px).astype(np.int32), ((j + b) % pz).astype(np.int32), s) & np.uint32(255)
        return _GX[k] * (fx - a) + _GZ[k] * (fz - b)

    a = c(0, 0)
    b = c(1, 0)
    d = c(0, 1)
    e = c(1, 1)
    return 1.5 * ((a + (b - a) * u) * (1 - v) + (d + (e - d) * u) * v)


def tf(x, z, px, pz, s, n=4, g=0.5):
    o = 0
    a = 1
    t = 0
    for k in range(n):
        o = o + a * tg(x * 2**k, z * 2**k, px * 2**k, pz * 2**k, s + k)
        t += a
        a *= g
    return o / t


def u8(a):
    return np.clip(a * 255 + 0.5, 0, 255).astype(np.uint8)


def even(a):
    r = a.ravel().argsort().argsort().reshape(a.shape)
    return r / r.max()  # every value equally often


def noise(n=512):
    v, u = np.mgrid[0:n, 0:n] / n
    a = even(tf(u * 5, v * 5, 5, 5, 1, 4))
    b = even(tf(u * 17, v * 17, 17, 17, 9, 3))
    c = even(tf(u * 60, v * 60, 60, 60, 17, 3))
    w = u + 0.012 * tf(u * 7, v * 7, 7, 7, 40, 2)
    d = even(tf(w * 96, v * 9, 96, 9, 23, 3))
    Image.fromarray(u8(np.stack([a, b, c, d], -1)), "RGBA").save(OUT / "noise.png")


def cells(u, v, nu, nv, seed, jit=0.85):  # stretched Voronoi, repeating: distance to the edge, number of the cell, place inside it
    r = np.random.default_rng(seed)
    p = np.stack(np.meshgrid((np.arange(nu) + 0.5) / nu, (np.arange(nv) + 0.5) / nv), -1).reshape(-1, 2)
    p = p + (r.random(p.shape) - 0.5) * jit / [nu, nv]
    m = len(p)
    q = np.concatenate([p + [a, b] for a in (-1, 0, 1) for b in (-1, 0, 1)])
    k = np.array([nu, nv])
    t = spatial.cKDTree(q * k)
    d, i = t.query(np.stack([u, v], -1).reshape(-1, 2) * k, k=2, workers=6)
    a = q[i[:, 0]] * k
    b = q[i[:, 1]] * k
    x = np.stack([u, v], -1).reshape(-1, 2) * k
    e = np.sum((x - (a + b) / 2) * (a - b), 1) / np.linalg.norm(a - b, axis=1)
    return e.reshape(u.shape), (i[:, 0] % m).reshape(u.shape), (x - a).reshape(u.shape + (2,)), m, r


def save(H, dx, tone, open_, file, strong=1.0):  # height in metres -> normal x y, tone, how open it lies
    gx = (np.roll(H, -1, 1) - np.roll(H, 1, 1)) / (2 * dx) * strong
    gy = (np.roll(H, 1, 0) - np.roll(H, -1, 0)) / (2 * dx) * strong
    k = np.sqrt(1 + gx * gx + gy * gy)
    Image.fromarray(u8(np.stack([0.5 - 0.5 * gx / k, 0.5 - 0.5 * gy / k, tone, open_], -1)), "RGBA").save(OUT / file)


def planes(
    u, v, nu, nv, seed, jit=0.8
):  # chiselled rock: flat faces that meet in edges, without steps between them; repeating, about -1..1
    r = np.random.default_rng(seed)
    p = np.stack(np.meshgrid((np.arange(nu) + 0.5) / nu, (np.arange(nv) + 0.5) / nv), -1).reshape(-1, 2)
    p = p + (r.random(p.shape) - 0.5) * jit / [nu, nv]
    h = r.uniform(-1, 1, len(p))
    q = np.concatenate([p + [a, b] for a in (-1, 0, 1) for b in (-1, 0, 1)])
    k = np.all((q > -0.35) & (q < 1.35), 1)
    t = np.tile(h, 9)[k]
    f = interpolate.LinearNDInterpolator(q[k] * [nu, nv], t)
    n = u.shape[0]
    with ThreadPoolExecutor(4) as e:
        return np.concatenate(
            list(e.map(lambda i: f(np.stack([(u[i] % 1.0) * nu, (v[i] % 1.0) * nv], -1)), np.array_split(np.arange(n), 8)))
        ).astype(np.float32)


def cliff(
    n=2048, M=48.0
):  # 48 x 48 m of rock face, u along the wall, v up: tall blocks between clefts, beds across them; broad planes on the blocks
    v, u = np.mgrid[0:n, 0:n].astype(np.float32) / n
    v = 1 - v
    dx = M / n
    w = u + 0.010 * tf(u * 6, v * 4, 6, 4, 3, 3)
    y = v + 0.006 * tf(u * 5, v * 5, 5, 5, 8, 3)
    worn = 0.5 + 0.5 * tf(u * 24, v * 20, 24, 20, 31, 3)
    e, i, p, m, r = cells(w, y, 13, 3, 5, 0.75)
    big = r.normal(0, 1, m)[i] * 0.5 + (p * r.normal(0, 1.0, (m, 2))[i]).sum(-1) * 1.0
    crack = np.clip(e / (0.03 + 0.06 * worn), 0, 1)
    some = smooth(0.18, 0.42, 0.5 + 0.5 * tf(u * 9, v * 6, 9, 6, 77, 2))
    crack = 1 - (1 - crack) * some  # clefts begin and end
    edges = np.sort(np.random.default_rng(8).random(13))
    k = np.searchsorted(edges, y % 1.0)
    tone = np.random.default_rng(9).normal(0, 1, 15)[k % 13]
    dist = np.min(np.abs((y % 1.0)[..., None] - edges), -1)
    bed = np.clip(dist / 0.0035, 0, 1)
    keep = smooth(-0.25, 0.35, tg(u * 7, v * 5, 7, 5, 31))
    faces = planes(w, y, 21, 9, 6)
    H = 1.0 * big + 0.42 * faces + 0.35 * tone - 0.55 * (1 - crack) - 0.30 * (1 - bed) * keep + 0.10 * tf(u * 30, v * 24, 30, 24, 33, 4)
    H = ndimage.gaussian_filter(H, 2.0, mode="wrap")
    s = 3.2 * n / 1024 * dx * 2
    ao = (
        np.clip(1 + 0.55 * (H - ndimage.gaussian_filter(H, 14 * n / 1024, mode="wrap")), 0, 1)
        * (0.55 + 0.45 * crack)
        * (0.80 + 0.20 * (bed * keep + 1 - keep))
    )
    stain = smooth(0.0, 0.8, tf(w * 40, v * 3, 40, 3, 51, 3)) * smooth(-0.2, 0.5, tf(u * 4, v * 3, 4, 3, 55, 2))
    edge = np.clip(H - ndimage.gaussian_filter(H, 4.0, mode="wrap"), 0, 0.12) / 0.12
    t = (
        0.5
        + 0.10 * tone
        + 0.08 * r.normal(0, 1, m)[i]
        + 0.035 * faces
        - 0.16 * stain
        + 0.05 * tf(u * 12, v * 12, 12, 12, 61, 4)
        + 0.10 * edge
    )
    save(H, dx, t, ao, "cliff.png", s)


def cliff_near(
    n=1024, M=9.0
):  # 9 x 9 m for the last steps: planes that catch the light one by one, thin beds in places, a few cracks that begin and end
    v, u = np.mgrid[0:n, 0:n].astype(np.float32) / n
    v = 1 - v
    dx = M / n
    w = u + 0.008 * tf(u * 7, v * 7, 7, 7, 3, 3)
    y = v + 0.008 * tf(u * 6, v * 6, 6, 6, 8, 3)
    soft = smooth(-0.25, 0.35, tf(u * 3, v * 4, 3, 4, 49, 2))
    r = np.random.default_rng(4)
    line = np.full_like(u, 9.0)
    for k in range(7):  # cracks: mostly upright, wavering, far from each other
        c = (k * 4) % 9
        x0, z0, half, le = (c % 3 + r.uniform(0.2, 0.8)) / 3, (c // 3 + r.uniform(0.2, 0.8)) / 3, r.uniform(0.05, 0.17), r.normal(0, 0.30)
        dv = (v - z0 + 0.5) % 1.0 - 0.5
        du = (
            u
            - x0
            - le * dv
            - 0.040 * tg(v * 5, np.zeros_like(v) + k, 5, 16, 90)
            - 0.006 * tg(v * 41, np.zeros_like(v) + k, 41, 16, 91)
            + 0.5
        ) % 1.0 - 0.5
        line = np.minimum(line, np.abs(du) * M + 0.35 * smooth(0.25, 1.0, np.abs(dv) / half))
    f1 = planes(w, y, 6, 5, 5)
    f2 = planes(w, y, 17, 13, 6)
    H = 0.22 * f1 + 0.055 * f2 * (0.35 + 0.65 * soft)
    H = ndimage.gaussian_filter(H, 1.6, mode="wrap")
    thin = tf(u * 5, v * 56, 5, 56, 47, 3) * smooth(-0.1, 0.5, tf(u * 4, v * 3, 4, 3, 50, 2))
    H = (
        H
        + 0.020 * thin
        + 0.020 * tf(u * 22, v * 26, 22, 26, 44, 4, 0.55)
        - 0.060 * np.exp(-((line / 0.030) ** 1.5))
        - 0.03 * np.exp(-((line / 0.16) ** 2))
    )
    H = ndimage.gaussian_filter(H, 0.8, mode="wrap")
    small = ndimage.gaussian_filter(H, 0.05 / dx, mode="wrap")
    large = ndimage.gaussian_filter(H, 0.30 / dx, mode="wrap")
    tone = 0.5 + 0.16 * np.clip(H - small, -0.03, 0.05) / 0.05 + 0.06 * tf(u * 14, v * 14, 14, 14, 61, 4) + 0.05 * f2
    ao = np.clip(1 - 2.4 * np.clip(large - H, 0, 0.2), 0, 1)
    save(H, dx, tone, ao, "cliff_near.png")


def cirrus(n=2048):  # feather clouds seen from below, 1 = 1 km or so; combed along one direction, frayed to one side
    v, u = np.mgrid[0:n, 0:n] / n
    a = 0.42
    c, s = np.cos(a), np.sin(a)
    x = (u - 0.5) * c + (v - 0.5) * s
    y = -(u - 0.5) * s + (v - 0.5) * c
    wx = x + 0.035 * fbm(x, y, 0.33, 3, 3)
    wy = y + 0.05 * fbm(x, y, 0.40, 7, 3) + 0.012 * fbm(x, y, 0.11, 12, 3)
    where = smooth(0.05, 0.62, fbm(wx * 0.55, wy * 1.5, 0.21, 21, 3) + 0.12)
    hair = 0.5 + 0.5 * fbm(wx * 0.10, wy * 1.0, 0.020, 31, 4, 0.6)
    hair2 = 0.5 + 0.5 * fbm(wx * 0.16 + wy * 0.35, wy, 0.045, 41, 3)
    soft = smooth(0.1, 0.8, 0.5 + 0.5 * fbm(wx * 0.4, wy, 0.09, 51, 3))
    d = where * (0.30 * soft + 0.95 * smooth(0.30, 0.85, hair) * smooth(0.25, 0.75, hair2))
    d = ndimage.gaussian_filter(d, 1.2)
    edge = 1 - smooth(0.36, 0.5, np.hypot(u - 0.5, v - 0.5))
    Image.fromarray(u8(np.clip(d * 1.15, 0, 1) * edge), "L").save(OUT / "cirrus.png")


def straw(
    n=1024, S=2
):  # what lies under the living grass: a thatch of old stalks, 1.6 x 1.6 m. r = brightness, g = how high it lies, b = green shoots
    from PIL import ImageDraw

    r = np.random.default_rng(12)
    N = n * S
    im = Image.new("RGB", (N, N), (52, 30, 0))
    d = ImageDraw.Draw(im)
    px = N / 1.6
    count = 15000
    for k in range(count):
        q = k / count
        x, y = r.uniform(0, N, 2)
        a = r.normal(-0.35, 0.75) + (np.pi if r.random() < 0.5 else 0)
        L = r.uniform(0.05, 0.22) * px
        w = max(1, int(r.uniform(0.0016, 0.0040) * px))
        bend = r.normal(0, 0.5)
        v = int(np.clip((0.22 + 0.62 * q) * r.uniform(0.7, 1.25), 0, 1) * 255)
        green = int(255 * (r.random() < 0.22) * r.uniform(0.5, 1))
        p = [(x, y)]
        for i in range(6):
            a += bend / 6
            p.append((p[-1][0] + np.cos(a) * L / 6, p[-1][1] + np.sin(a) * L / 6))
        xs = [c[0] for c in p]
        ys = [c[1] for c in p]
        for ox in (-N, 0, N):
            for oy in (-N, 0, N):
                if max(xs) + ox > 0 and min(xs) + ox < N and max(ys) + oy > 0 and min(ys) + oy < N:
                    d.line([(c[0] + ox, c[1] + oy) for c in p], fill=(v, int(255 * (0.15 + 0.85 * q)), green), width=w, joint="curve")
    im.resize((n, n), Image.LANCZOS).save(OUT / "straw.png")


def hewn(n=1024, seed=77):
    """stone as if cut with a few large strokes: flat facets that lean a little, soft edges between them. red green: normal, blue: tone of the facet, alpha: 1 on a facet, less in the seam. Tiles"""
    r = np.random.default_rng(seed)
    y, x = np.mgrid[0:n, 0:n] / n
    height = np.zeros((n, n))
    tone = np.zeros((n, n))
    seam = np.ones((n, n))
    for many, high, share in ((38, 1.0, 1.0), (120, 0.30, 0.4)):
        p = r.random((many, 2))
        q = (p[:, None] + np.stack(np.meshgrid((-1, 0, 1), (-1, 0, 1)), -1).reshape(-1, 2)[None]).reshape(-1, 2)
        who = np.repeat(np.arange(many), 9)
        wx = x + 0.012 * np.sin(2 * np.pi * (3 * y + 2 * x)) + 0.006 * np.sin(2 * np.pi * (7 * x - 5 * y))
        wy = y + 0.012 * np.sin(2 * np.pi * (2 * x - 3 * y))
        tree = spatial.cKDTree(q * [1, 0.62])
        lean = np.clip(r.normal(0, 0.30, (many, 2)), -0.42, 0.42)
        deep = r.normal(0, 0.03 / np.sqrt(many), many)
        shade = r.normal(0, 1, many)
        for rows in np.array_split(np.arange(n), 16):  # in strips: all at once would take 8 GB of memory
            o = np.stack([wx[rows].ravel(), wy[rows].ravel()], 1)
            d, i = tree.query(o * [1, 0.62], k=min(many * 9, 90), workers=-1)
            a = who[i]
            o = o[:, None] - q[i]
            # every stroke leaves a shallow bowl; the deepest one counts. So the faces meet in an edge and never in a step
            bowl = (lean[a] * o).sum(-1) + 0.32 * np.sqrt(many) * d**2 + deep[a]
            first = bowl.argmin(1)
            two = np.partition(bowl, 1, axis=1)
            height[rows] += high * two[:, 0].reshape(-1, n)
            tone[rows] += share * shade[a[np.arange(len(a)), first]].reshape(-1, n)
            seam[rows] = np.minimum(seam[rows], 1 - share * (1 - np.clip((two[:, 1] - two[:, 0]) / 0.010, 0, 1)).reshape(-1, n))
    height = ndimage.gaussian_filter(height, 3.4, mode="wrap")
    gx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * n / 2
    gy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * n / 2
    g = np.clip(np.stack([gx, gy], -1) * 0.55, -1, 1)
    a = np.stack(
        [
            0.5 - 0.5 * g[..., 0],
            0.5 - 0.5 * g[..., 1],
            np.clip(0.5 + 0.16 * ndimage.gaussian_filter(tone, 1.5, mode="wrap"), 0, 1),
            ndimage.gaussian_filter(seam, 1.5, mode="wrap"),
        ],
        -1,
    )
    Image.fromarray((a * 255 + 0.5).astype(np.uint8), "RGBA").save(OUT / "hewn.png")


ALL = dict(noise=noise, cliff=cliff, cliff_near=cliff_near, cirrus=cirrus, straw=straw, hewn=hewn)
if __name__ == "__main__":
    for k in sys.argv[1:] or ALL:
        ALL[k]()
