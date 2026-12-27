"""Stone, timber, plaster and slabs as clean meshes with worn edges. Metres, y up, +z outside.
Grown out of the tools for the villages of the red land; here the surfaces tile, so a place in the picture is metres divided by the size of the tile."""

import json
from functools import wraps
from pathlib import Path

import numpy as np
from scipy.spatial import Delaunay
from shapely import constrained_delaunay_triangles, contains_xy
from shapely.geometry import Polygon

MEASURE = json.loads((Path(__file__).resolve().parents[2] / "game" / "town" / "measure.json").read_text())  # the one place for all sizes
HALF = MEASURE["cell"] / 2
H = MEASURE["storey"]
FOOT = MEASURE["foot"]
STRONG = MEASURE["beams"]


def fit(pattern, total):  # as many of these as it takes, and together exactly this much
    r = []
    while sum(r) + pattern[len(r) % len(pattern)] / 2 < total:
        r.append(pattern[len(r) % len(pattern)])
    return [v * total / sum(r) for v in r]


LAYER = dict(slate=0, oak=1, plaster=2, sod=3, odds=4, far=5, cloth=6, wares=7, slab=8)  # layers of the shared picture
SIZE = dict(slate=1.6, slab=1.0, oak=1.0, plaster=2.0, sod=1.5, cloth=0.5)  # metres one tile shows
ODDS = dict(glass=(0, 0, 512, 512), lattice=(512, 0, 512, 512), end=(0, 512, 256, 256), iron=(256, 512, 256, 256))  # pixels of 1024
WARES = dict(wicker=0, straw=1, wool=2, glaze=3)  # four bands, one over the other. They repeat along, once in 0.8 m; up they go from 0 to 1
# what the shader has to know. WASH: plaster, every house has its own color. DYE: cloth and clay, every single thing has its own (kit.gd). SHUT: as PLAIN, but the sun comes there only while the door stands open.
# CUT: a picture with holes, alpha says where something is. HORN: a cloudy pane before a candle. WAX: the end of a candle; how much its flame shines through it stands behind the point
# LOOSE: tipped out lately, no moss on it
PLAIN, GLASS, SOD, WASH, DYE, EMBER, SHUT, CUT, HORN, WAX, LOOSE = range(11)
INDOORS = 16  # is added to that for whatever lies in the rooms (pack.py)


def swap(folder, new):
    """somebody may start the game at any moment: everything is written beside the old files first, then all of it takes their place at once. new: name -> a function that writes to a path"""
    for n, write in new.items():
        write(folder / f"new_{n}")
    for n in new:
        (folder / f"new_{n}").replace(folder / n)


def rgb(h):
    c = np.array([int(h[i : i + 2], 16) for i in (1, 3, 5)]) / 255
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def own_luck(fn):
    """a part draws one number from the piece and its own luck from that: so every level gets the same stones with the same colors"""
    names = fn.__code__.co_varnames[: fn.__code__.co_argcount]
    at = names.index("rng")

    @wraps(fn)
    def run(*a, **k):
        a = list(a)
        if "rng" in k:
            k["rng"] = np.random.default_rng(k["rng"].integers(1 << 31))
        else:
            a[at] = np.random.default_rng(a[at].integers(1 << 31))
        return fn(*a, **k)

    return run


def unit(a):
    a = np.asarray(a, float)
    return a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-9)


def hashf(i, j, k, s):
    a = [np.asarray(v).astype(np.int64) for v in (i, j, k)]
    n = (a[0] * 374761393 + a[1] * 668265263 + a[2] * 2147483647 + s * 1274126177) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((n ^ (n >> 16)) & 0xFFFFFF) / 0xFFFFFF


def noise3(p, s=0):
    """soft noise, -1 to 1"""
    p = np.atleast_2d(np.asarray(p, float))
    i = np.floor(p).astype(np.int64)
    f = p - i
    f = f * f * (3 - 2 * f)
    r = 0
    for a in (0, 1):
        for b in (0, 1):
            for c in (0, 1):
                w = np.where(a, f[:, 0], 1 - f[:, 0]) * np.where(b, f[:, 1], 1 - f[:, 1]) * np.where(c, f[:, 2], 1 - f[:, 2])
                r = r + w * hashf(i[:, 0] + a, i[:, 1] + b, i[:, 2] + c, s)
    return r * 2 - 1


def worn(c, k=1.0):
    """an edge: rubbed, dry and paler"""
    c = np.asarray(c, float)
    return np.clip(c * (1 + 0.20 * k) + 0.022 * k * np.array([1.0, 0.95, 0.86]), 0, 1)


class Mesh:
    def __init__(self):
        self.parts = []
        self.k = 0

    def add(self, p, n, uv, c, f, mat="slate", kind=PLAIN):
        """uv in metres for tiling pictures, in 0..1 of the part for odds, along in metres and up in 0..1 for wares"""
        p = np.asarray(p, float).reshape(-1, 3)
        uv = np.asarray(uv, float).reshape(-1, 2)
        if mat == "slate":  # it lies flat: from above and below one sees the split face, from the side the broken leaves
            f = np.asarray(f, int).reshape(-1, 3)
            n = np.asarray(n, float).reshape(-1, 3)
            flat = np.abs(unit(unit(n)[f].sum(1))[:, 1]) > 0.55
            if flat.any():
                c = np.broadcast_to(np.asarray(c, float), (len(p), 3))
                for g, name in ((f[flat], "slab"), (f[~flat], "slate_")):
                    if len(g):
                        used, i = np.unique(g, return_inverse=True)
                        self.add(p[used], n[used], uv[used], c[used], i.reshape(-1, 3), name, kind)
                return
        mat = mat.rstrip("_")
        if mat in SIZE:
            uv = uv / SIZE[mat]
            layer = LAYER[mat]
        elif mat in WARES:
            uv = np.stack([uv[:, 0] / 0.8, (WARES[mat] * 256 + 3 + (1 - np.clip(uv[:, 1], 0, 1)) * 250) / 1024], 1)
            layer = LAYER["wares"]
        else:
            x, y, w, h = ODDS[mat]
            uv = np.stack([x + 2 + np.clip(uv[:, 0], 0, 1) * (w - 4), y + 2 + (1 - np.clip(uv[:, 1], 0, 1)) * (h - 4)], 1) / 1024
            layer = LAYER["odds"]
        c = np.broadcast_to(np.asarray(c, float), (len(p), 3))
        n = unit(np.asarray(n, float).reshape(-1, 3))
        self.parts.append((p, n, uv, np.tile([layer, kind], (len(p), 1)).astype(float), c, np.asarray(f, int).reshape(-1, 3) + self.k))
        self.k += len(p)

    def turn(self, M, o=(0, 0, 0), since=0):
        M = np.asarray(M, float)
        for i in range(since, len(self.parts)):
            p, n, *rest = self.parts[i]
            self.parts[i] = (p @ M.T + o, unit(n @ np.linalg.inv(M)), *rest)

    def join(self, other):
        for p, n, t, l, c, f in other.parts:
            self.parts.append((p, n, t, l, c, f + self.k))
        self.k += other.k

    @property
    def tris(self):
        return sum(len(x[5]) for x in self.parts)

    def arrays(self):
        p, n, t, l, c, f = (np.concatenate([x[i] for x in self.parts]) for i in range(6))
        g = np.cross(p[f[:, 1]] - p[f[:, 0]], p[f[:, 2]] - p[f[:, 0]])
        ok = np.linalg.norm(g, axis=1) > 1e-7
        f, g = f[ok], g[ok]
        bad = (g * n[f].mean(1)).sum(1) < 0
        f[bad] = f[bad][:, ::-1]
        return p, n, t, l, c, f


def cut(a, h):
    """arrays of a mesh, cut along the line where h (one number for each point) is 0: no triangle lies on both sides. The new points stand twice, once for each side"""
    *at, f = a
    s = h > 0
    over = s[f].sum(1)
    f0, g = f[over % 3 == 0], f[over % 3 > 0]
    if not len(g):
        return a, s
    lone = s[g] == (s[g].sum(1) == 1)[:, None]  # the corner that is alone on its side
    g = np.take_along_axis(g, (lone.argmax(1)[:, None] + [0, 1, 2]) % 3, 1)
    more = []
    for b in (1, 2):
        t = (h[g[:, 0]] / (h[g[:, 0]] - h[g[:, b]]))[:, None]
        more.append([v[g[:, 0]] + (v[g[:, b]] - v[g[:, 0]]) * t for v in at])
    n, k = len(at[0]), len(g)
    u, v = n + np.arange(k), n + k + np.arange(k)
    out = [np.concatenate([x, p, q, p, q]) for x, p, q in zip(at, *more)]
    f = np.concatenate([f0, np.c_[g[:, 0], u, v], np.c_[u + 2 * k, g[:, 1], g[:, 2]], np.c_[u + 2 * k, g[:, 2], v + 2 * k]])
    side = np.concatenate([s, s[g[:, 0]], s[g[:, 0]], ~s[g[:, 0]], ~s[g[:, 0]]])
    return (*out, f), side


def about(axis, deg):
    a = np.radians(deg)
    c, s = np.cos(a), np.sin(a)
    return np.array(
        {"x": [[1, 0, 0], [0, c, -s], [0, s, c]], "y": [[c, 0, s], [0, 1, 0], [-s, 0, c]], "z": [[c, -s, 0], [s, c, 0], [0, 0, 1]]}[axis]
    )


# ---------- outlines ----------
def ccw(q):
    q = np.asarray(q, float)
    a = 0.5 * np.sum(q[:, 0] * np.roll(q[:, 1], -1) - np.roll(q[:, 0], -1) * q[:, 1])
    return q if a > 0 else q[::-1]


def ring_normals(q):
    a, b = np.roll(q, 1, 0), np.roll(q, -1, 0)
    e1, e2 = unit(q - a), unit(b - q)
    n = unit(np.stack([e1[:, 1] + e2[:, 1], -e1[:, 0] - e2[:, 0]], 1))
    cos = np.clip((n * np.stack([e1[:, 1], -e1[:, 0]], 1)).sum(1), 0.55, 1)
    return n / cos[:, None]


def chip(q, rng, cut=0.03, long=0.26, wob=0.010):
    """corners knocked off, long edges broken: the outline of a stone somebody split and set"""
    q = ccw(q)
    out = []
    n = len(q)
    for i in range(n):
        a, b, c = q[i - 1], q[i], q[(i + 1) % n]
        la, lc = np.linalg.norm(a - b), np.linalg.norm(c - b)
        r = cut * rng.uniform(0.4, 1.5)
        if rng.random() < 0.14:
            r = cut * rng.uniform(1.8, 3.0)
        out += [b + (a - b) / la * min(r * rng.uniform(0.6, 1.5), la * 0.32), b + (c - b) / lc * min(r * rng.uniform(0.6, 1.5), lc * 0.32)]
        if lc > long:
            k = min(int(lc / long), 3)
            m = unit(np.array([c[1] - b[1], b[0] - c[0]]))
            for j in range(k):
                out.append(b + (c - b) * ((j + 1) / (k + 1) + rng.uniform(-0.1, 0.1)) + m * rng.uniform(-1.5, 0.35) * wob)
    return np.array(out)


def fill(poly, step, rng=None):
    """a flat outline, holes too -> points and triangles"""
    if poly.geom_type != "Polygon":
        poly = max(poly.geoms, key=lambda g: g.area)
    if not step:
        t = np.array([np.array(g.exterior.coords)[:3] for g in constrained_delaunay_triangles(poly).geoms])
        left = (t[:, 1, 0] - t[:, 0, 0]) * (t[:, 2, 1] - t[:, 0, 1]) < (t[:, 1, 1] - t[:, 0, 1]) * (t[:, 2, 0] - t[:, 0, 0])
        t[left] = t[left][:, ::-1]
        pts, f = np.unique(t.reshape(-1, 2), axis=0, return_inverse=True)
        return pts, f.reshape(-1, 3)
    x0, y0, x1, y1 = poly.bounds
    q = np.stack(np.meshgrid(np.arange(x0 + step / 2, x1, step), np.arange(y0 + step / 2, y1, step)), -1).reshape(-1, 2)
    if rng is not None and len(q):
        q = q + rng.uniform(-0.2, 0.2, q.shape) * step
    for part in (1, 1.5, 2.2, 3.3, 5, 8):  # so many points on the outline that no triangle jumps over it
        fine = poly.segmentize(step / part)
        pts = np.concatenate([np.array(r.coords)[:-1] for r in [fine.exterior, *fine.interiors]])
        inner = poly.buffer(-step * 0.4)
        if len(q) and not inner.is_empty:
            pts = np.concatenate([pts, q[contains_xy(inner, q[:, 0], q[:, 1])]])
        f = Delaunay(pts).simplices
        m = pts[f].mean(1)
        f = f[contains_xy(poly.buffer(1e-6), m[:, 0], m[:, 1])]
        a, b = pts[f[:, 1]] - pts[f[:, 0]], pts[f[:, 2]] - pts[f[:, 0]]
        if abs(np.abs(a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0]).sum() / 2 - poly.area) < 1e-4 * poly.area and all(
            poly.buffer(1e-6).covers(Polygon(pts[k])) for k in f
        ):
            break
    return pts, f


# ---------- a stone in a wall ----------
@own_luck
def stone(m, q, rng, tint, lod=0, to=None, out=0.0, deep=0.10, bevel=0.015, gap=0.005, tilt=0.035, mat="slate", puff=0.004, bed=None):
    """q: outline in the wall (along, up). out: how far its face stands from the plane of the wall. to(q, d): the point in space"""
    P = Polygon(q)
    if not P.is_valid:
        P = P.buffer(0)
    P = P.buffer(-gap, join_style="mitre")
    if P.is_empty:
        return
    if P.geom_type != "Polygon":
        P = max(P.geoms, key=lambda g: g.area)
    if P.area < 0.0012:
        return
    if lod == 1:
        P = P.simplify(0.022)
    q = np.array(P.exterior.coords)[:-1]
    size = min(np.ptp(q[:, 0]), np.ptp(q[:, 1]))
    b0 = min(bevel, size * 0.20)
    q = chip(q, rng, b0 * 1.3) if lod == 0 else ccw(q)
    n = len(q)
    o = ring_normals(q)
    b = b0 * rng.uniform(0.55, 1.6, n)
    c = q.mean(0)
    tl = rng.normal(0, tilt, 2)
    d0 = out + rng.uniform(-0.012, 0.022)
    face = lambda x: d0 + np.clip((x - c) @ tl, -0.02, 0.02)
    to = to or (lambda x, d: np.stack([x[:, 0], x[:, 1], np.broadcast_to(d, len(x))], 1))
    e = 1e-3

    def frame(x, d):
        U = unit(to(x + [e, 0], d) - to(x - [e, 0], d))
        V = unit(to(x + [0, e], d) - to(x - [0, e], d))
        return to(x, d), U, V, unit(np.cross(U, V))

    off = rng.uniform(0, 9, 2)
    fl = np.where(rng.random(2) < 0.5, -1, 1)
    uv = lambda x: x * fl + off
    qi = q - o * b[:, None]
    Pi, U, V, W = frame(qi, face(qi))
    Ni = unit(W + (U * o[:, :1] + V * o[:, 1:]) * 0.16)
    Po, U2, V2, W2 = frame(q, face(q) - b * 0.95 if lod == 0 else np.full(n, out - 0.050))
    od = U2 * o[:, :1] + V2 * o[:, 1:]
    No = unit(od * 0.85 + W2 * 0.40)
    Pc, Uc, Vc, Wc = frame(c[None], face(c[None]) + puff)
    # every stone a little darker below, and with an inner life of its own
    v = 1 + 0.10 * noise3(np.concatenate([Pi * 3.1, Pc * 3.1]), 11)[:, None]
    cc = np.clip(np.asarray(tint) * v, 0, 1)
    m.add(
        np.concatenate([Pi, Pc]),
        np.concatenate([Ni, unit(Wc - Uc * tl[0] - Vc * tl[1])]),
        np.concatenate([uv(qi), uv(c[None])]),
        cc,
        np.stack([np.arange(n), (np.arange(n) + 1) % n, np.full(n, n)], 1),
        mat,
    )
    i = np.arange(n)
    j = (i + 1) % n
    Pb = to(q + o * 0.004, np.full(n, out - deep))
    quads = np.concatenate([np.stack([i, j, n + j], 1), np.stack([i, n + j, n + i], 1)])
    m.add(
        np.concatenate([Pi, Po]),
        np.concatenate([Ni, No]),
        np.concatenate([uv(qi), uv(q)]),
        np.repeat([worn(tint, 1.0), worn(tint, 0.35) if lod == 0 else np.asarray(tint) * 0.72], n, 0),
        quads,
        mat,
    )
    if lod:
        return
    m.add(
        np.concatenate([Po, Pb]),
        np.concatenate([unit(od + W2 * 0.12), unit(od)]),
        np.concatenate([uv(q), uv(q + o * deep)]),
        np.repeat([np.asarray(tint) * 0.85, np.asarray(tint) * 0.55], n, 0),
        quads,
        mat,
    )


# ---------- a block that stands free ----------
@own_luck
def block(m, corners, rng, tint, lod=0, bevel=0.03, rough=0.012, div=0.22, mat="slate", skip=()):
    """8 corners [x][y][z]. A body of uneven faces with round, worn, chipped edges: one smooth skin, folded at the edges"""
    C = np.asarray(corners, float).reshape(2, 2, 2, 3)
    L = [
        np.linalg.norm(C[1] - C[0], axis=-1).mean(),
        np.linalg.norm(C[:, 1] - C[:, 0], axis=-1).mean(),
        np.linalg.norm(C[:, :, 1] - C[:, :, 0], axis=-1).mean(),
    ]
    if lod >= 2:
        for a, s, F in faces(C):
            if (a, s) not in skip:
                quad(m, F, tint, mat)
        return
    if lod == 1 and max(L) < 0.70 and mat == "slate" or lod == 1 and mat != "slate" and max(L) < 0.5:
        for a, s, F in faces(C):
            if (a, s) not in skip:
                quad(m, F, worn(tint, 0.3), mat, at=rng.uniform(0, 9, 2))
        return
    bevel = min(bevel, min(L) * 0.24)
    seed = int(rng.integers(1 << 20))
    ticks = []
    for l in L:
        k = max(1, int(round(l / div))) if lod == 0 else 1
        t = np.linspace(bevel / l, 1 - bevel / l, k + 1)
        if k > 1:
            t[1:-1] += (hashf(np.arange(k - 1), int(l * 1000), 1, seed) - 0.5) * 0.35 / k
        ticks.append(np.concatenate([[0], t, [1]]))
    center = C.reshape(-1, 3).mean(0)

    def P(s):
        r = 0
        for i in (0, 1):
            for j in (0, 1):
                for k in (0, 1):
                    r = (
                        r
                        + (np.where(i, s[:, 0], 1 - s[:, 0]) * np.where(j, s[:, 1], 1 - s[:, 1]) * np.where(k, s[:, 2], 1 - s[:, 2]))[
                            :, None
                        ]
                        * C[i, j, k]
                    )
        return r

    def skin(s):
        """the corner of the box pulled in to a worn edge"""
        p = P(s)
        w = np.stack([np.minimum(s[:, a], 1 - s[:, a]) * L[a] for a in range(3)], 1)
        on = w < 1e-6
        ins = np.zeros_like(p)
        many = on.sum(1)
        ch = 0.55 + 0.9 * (noise3(p * 6.0, seed + 3) * 0.5 + 0.5)
        ch = np.where(noise3(p * 4.0, seed + 4) > 0.55, ch * 1.8, ch)
        D = [
            unit(C[1].reshape(-1, 3).mean(0) - C[0].reshape(-1, 3).mean(0)),
            unit(C[:, 1].reshape(-1, 3).mean(0) - C[:, 0].reshape(-1, 3).mean(0)),
            unit(C[:, :, 1].reshape(-1, 3).mean(0) - C[:, :, 0].reshape(-1, 3).mean(0)),
        ]
        for a in range(3):
            sg = np.where(s[:, a] < 0.5, 1, -1) * on[:, a]
            ins += D[a][None] * (sg * bevel * ch * np.where(many == 3, 0.55, np.where(many == 2, 0.36, 0)))[:, None]
        nz = np.stack([noise3(p * 2.4 + 7 * k, seed + k) * 0.7 + noise3(p * 6.5 + 7 * k, seed + 10 + k) * 0.3 for k in range(3)], 1)
        return p + ins + nz * rough

    tint = np.asarray(tint, float)
    off = rng.uniform(0, 9, 2)
    for a in range(3):
        b, c = [(2, 1), (0, 2), (0, 1)][a]
        for sd in (0, 1):
            if (a, sd) in skip:
                continue
            g = np.zeros((len(ticks[b]), len(ticks[c]), 3))
            g[..., a] = sd
            g[..., b] = ticks[b][:, None]
            g[..., c] = ticks[c][None]
            p = skin(g.reshape(-1, 3)).reshape(g.shape)
            gu, gv = np.gradient(p, axis=0), np.gradient(p, axis=1)
            nn = unit(np.cross(gu, gv))
            nn = nn * np.sign(((p.mean((0, 1)) - center) * nn.mean((0, 1))).sum())
            # both faces of an edge use the same slanting direction: it catches the light as one worn line
            rim = np.zeros(g.shape[:2] + (3,))
            for ax, tk, D in ((b, ticks[b], 0), (c, ticks[c], 1)):
                d = unit(np.take(C, 1, ax).reshape(-1, 3).mean(0) - np.take(C, 0, ax).reshape(-1, 3).mean(0))
                lo, hi = (np.s_[0, :], np.s_[-1, :]) if D == 0 else (np.s_[:, 0], np.s_[:, -1])
                rim[lo] -= d
                rim[hi] += d
            nn = unit(nn + rim * 0.95)
            loc = g[..., [b, c]] * [L[b], L[c]]
            if mat == "oak" and L[c] > L[b]:
                loc = loc[..., ::-1]
            edge = (np.abs(rim).sum(-1) > 0)[..., None]
            v = 1 + 0.10 * noise3(p.reshape(-1, 3) * 3.1, 11).reshape(g.shape[:2])[..., None]
            col = np.clip(np.where(edge, worn(tint, 0.9), tint * v), 0, 1)
            A, B = g.shape[:2]
            i, j = [x.ravel() for x in np.meshgrid(np.arange(A - 1), np.arange(B - 1), indexing="ij")]
            f = np.concatenate(
                [
                    np.stack([i * B + j, (i + 1) * B + j, (i + 1) * B + j + 1], 1),
                    np.stack([i * B + j, (i + 1) * B + j + 1, i * B + j + 1], 1),
                ]
            )
            m.add(p, nn, loc + off + [a * 0.37, sd * 0.61], col.reshape(-1, 3), f, mat)


def box8(x0, x1, y0, y1, z0, z1):
    return np.array([[[[x, y, z] for z in (z0, z1)] for y in (y0, y1)] for x in (x0, x1)], float)


def faces(C):
    C = np.asarray(C, float).reshape(2, 2, 2, 3)
    for a in range(3):
        for s in (0, 1):
            F = np.take(C, s, a)  # [first other axis][second other axis]
            yield (
                a,
                s,
                np.array([F[0, 0], F[1, 0], F[1, 1], F[0, 1]]) if (s == 1) != (a == 1) else np.array([F[0, 0], F[0, 1], F[1, 1], F[1, 0]]),
            )


def quad(m, F, tint, mat="slate", kind=PLAIN, uv=None, both=False, at=(0, 0)):
    """four points, counterclockwise seen from outside"""
    F = np.asarray(F, float)
    n = unit(np.cross(F[1] - F[0], F[3] - F[0]) + np.cross(F[3] - F[2], F[1] - F[2]))
    if uv is None:
        u = unit(F[1] - F[0])
        uv = np.stack([(F - F[0]) @ u, (F - F[0]) @ unit(np.cross(n, u))], 1) + at
    for s in (1, -1) if both else (1,):
        m.add(F, np.tile(n * s, (4, 1)), uv, tint, [[0, 1, 2], [0, 2, 3]], mat, kind)


def box(m, x0, x1, y0, y1, z0, z1, tint, mat="slate", skip=()):
    for a, s, F in faces(box8(x0, x1, y0, y1, z0, z1)):
        if (a, s) not in skip:
            quad(m, F, tint, mat)


# ---------- timber ----------
@own_luck
def beam(m, pts, w, h, rng, tint, lod=0, up=(0, 0, 1), edge=0.016, wave=0.006, ends=True, step=0.35, mat="oak", taper=None, chk=0.0):
    """a hewn beam along a bent line. w: across, h: along "up". The edges are worn, no face is quite even"""
    pts = np.asarray(pts, float)
    if lod == 0 or len(pts) > 2:  # a soft curve through the points
        l = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))])
        k = max(len(pts), int(np.ceil(l[-1] / (step if lod == 0 else step * 2.2))) + 1) if lod < 2 else len(pts)
        t = np.linspace(0, l[-1], k)
        if len(pts) > 2:
            from scipy.interpolate import CubicSpline

            pts = CubicSpline(l, pts)(t)
        else:
            pts = pts[0] + (pts[1] - pts[0]) * (t / l[-1])[:, None]
    k = len(pts)
    d = unit(np.gradient(pts, axis=0))
    U = unit(np.asarray(up, float) - d * (d @ np.asarray(up, float))[:, None])
    S = np.cross(d, U)
    seed = int(rng.integers(1 << 20))
    e = min(edge, w * 0.22, h * 0.22)
    if lod >= 2:
        prof = np.array([[1, -1], [1, 1], [-1, 1], [-1, -1]]) * [w / 2, h / 2]
    else:
        a, b = w / 2, h / 2
        prof = np.array([[a, -b + e], [a, b - e], [a - e, b], [-a + e, b], [-a, b - e], [-a, -b + e], [-a + e, -b], [a - e, -b]])
    n = len(prof)
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))])
    grow = np.ones(k) if taper is None else np.interp(np.linspace(0, 1, k), np.linspace(0, 1, len(taper)), taper)
    wob = (
        np.zeros((k, n))
        if lod >= 2
        else np.stack([noise3(np.stack([L * 1.9, np.full(k, j // 2 * 3.3), np.zeros(k)], 1), seed) for j in range(n)], 1)
    )
    Q = prof[None] * (grow[:, None] * (1 + wob * wave / (min(w, h) / 2)))[..., None]
    P = pts[:, None] + S[:, None] * Q[..., :1] + U[:, None] * Q[..., 1:]
    tint = np.asarray(tint, float)
    off = rng.uniform(0, 9, 2)
    around = np.concatenate([[0], np.cumsum(np.linalg.norm(np.roll(prof, -1, 0) - prof, axis=1))])
    v = 1 + 0.10 * noise3(np.stack([L * 0.8, 0 * L, 0 * L], 1), seed + 5)
    for j in range(n):  # each face has its own normals, the narrow ones are the worn edges
        i2 = (j + 1) % n
        fn = prof[i2] - prof[j]
        fn = unit(np.array([fn[1], -fn[0]]))
        N = S * fn[0] + U * fn[1]
        thin = lod < 2 and j % 2 == 1
        rim = worn(tint, 0.8) if thin else tint
        col = np.clip(np.repeat((rim[None] * v[:, None])[:, None], 2, 1), 0, 1)
        if lod < 2:
            pa, pb = unit(prof[j]), unit(prof[i2])
            Na, Nb = (N + (S * pa[0] + U * pa[1]) * 0.15, N + (S * pb[0] + U * pb[1]) * 0.15)
        else:
            Na = Nb = N
        uv = np.stack([np.stack([L, np.full(k, around[j])], 1), np.stack([L, np.full(k, around[j + 1])], 1)], 1) + off
        i = np.arange(k - 1) * 2
        m.add(
            np.stack([P[:, j], P[:, i2]], 1),
            np.stack([Na, Nb], 1),
            uv,
            col.reshape(-1, 3),
            np.concatenate([np.stack([i, i + 1, i + 3], 1), np.stack([i, i + 3, i + 2], 1)]),
            mat,
        )
    if ends:
        r = max(w, h) * 1.05
        for q, s in ((0, -1), (-1, 1)):
            c = pts[q] + d[q] * s * (0.006 if lod < 2 else 0)
            uv = np.concatenate([[[0.5, 0.5]], prof / r + 0.5])
            m.add(
                np.concatenate([[c], P[q]]),
                np.concatenate([[d[q] * s], unit(d[q] * s + 0.25 * unit(P[q] - pts[q]))]),
                uv,
                np.clip(tint * 1.12, 0, 1),
                np.stack([np.zeros(n, int), 1 + np.arange(n), 1 + (np.arange(n) + 1) % n], 1),
                "end",
            )


@own_luck
def log(m, x, y, r, z0, z1, rng, bark, wood, lod=0):
    """a piece of a branch along z, nearly round, its cut end to the front"""
    n = 11 if lod == 0 else 6
    t = np.arange(n) / n * 2 * np.pi + rng.uniform(0, 6)
    k = r * (1 + 0.07 * noise3(np.stack([np.cos(t) * 1.3 + rng.uniform(0, 50), np.sin(t) * 1.3, 0 * t], 1), 77))
    e = np.stack([np.cos(t), np.sin(t)], 1)
    ring = lambda s, z: np.concatenate([e * (k * s)[:, None] + [x, y], np.full((n, 1), z)], 1)
    i = np.arange(n + 1)
    P = np.concatenate([ring(1.0, z0)[i % n], ring(1.0, z1)[i % n]])
    N = np.concatenate([np.concatenate([e, np.zeros((n, 1))], 1)[i % n]] * 2)
    at = rng.uniform(0, 9)
    uv = np.concatenate([np.stack([np.full(n + 1, z + at), i / n * 6.28 * r + at], 1) for z in (z0, z1)])
    j = np.arange(n)
    m.add(P, N, uv, bark, np.concatenate([np.stack([j, j + 1, n + 2 + j], 1), np.stack([j, n + 2 + j, n + 1 + j], 1)]), "oak")
    lean = rng.uniform(-0.08, 0.08, 2)
    Q = ring(1.0, z1)
    m.add(
        np.concatenate([[[x, y, z1 + 0.003]], Q]),
        unit(np.concatenate([[[*lean, 1.0]], np.concatenate([e * 0.22 + lean, np.ones((n, 1))], 1)])),
        np.concatenate([[[0.5, 0.5]], e * 0.47 + 0.5]),
        np.concatenate([[wood], np.repeat([wood * 0.8], n, 0)]),
        np.stack([np.zeros(n, int), 1 + j, 1 + (j + 1) % n], 1),
        "end",
    )


@own_luck
def board(m, x0, x1, y0, y1, z, thick, rng, tint, lod=0, along="y", wob=0.006, back=True):
    """a split plank in the plane of a door: x, y; its face at z"""
    a = (y0, y1) if along == "y" else (x0, x1)
    mid = (x0 + x1) / 2 if along == "y" else (y0 + y1) / 2
    wide = (x1 - x0) if along == "y" else (y1 - y0)
    ln = np.array([a[0], a[0] * 0.6 + a[1] * 0.4, a[1]])
    mv = mid + np.array([0, rng.uniform(-1, 1) * wob * 0.6, 0])
    p = np.stack([mv, ln, np.full(3, z - thick / 2)], 1) if along == "y" else np.stack([ln, mv, np.full(3, z - thick / 2)], 1)
    beam(m, p if lod == 0 else p[[0, 2]], wide, thick, rng, tint, lod, edge=0.008, wave=0.003, step=0.7)


# ---------- plaster, sod ----------
@own_luck
def sheet(m, poly, rng, tint, z=0.0, step=0.25, bump=0.008, seed=3, mat="plaster", to=None, flip=False, vary=0.07, kind=PLAIN, soft=None):
    """a skin with holes. soft: outline of the timber round it, there it sinks in a little"""
    p, f = fill(poly, step, rng)
    h = lambda q: (
        bump
        * (
            noise3(np.concatenate([q * 1.3, np.full((len(q), 1), seed * 1.7)], 1), 21)
            + 0.4 * noise3(np.concatenate([q * 3.7, np.full((len(q), 1), seed * 1.7)], 1), 22)
        )
    )
    e = 0.02
    g = np.stack([(h(p + [e, 0]) - h(p - [e, 0])) / (2 * e), (h(p + [0, e]) - h(p - [0, e])) / (2 * e)], 1)
    n = np.stack([-g[:, 0], -g[:, 1], np.ones(len(p))], 1)
    P = np.stack([p[:, 0], p[:, 1], z + h(p)], 1)
    if flip:
        P[:, 2] = z - h(p)
        n[:, 2] *= -1
    if to is not None:
        P, n = to(P, n)
    c = np.clip(np.asarray(tint) * (1 + vary * noise3(np.concatenate([p * 0.9, np.full((len(p), 1), seed)], 1), 23))[:, None], 0, 1)
    m.add(P, n, p + seed * 0.71, c, f, mat, kind)
