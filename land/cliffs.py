"""The faces of the table mountains: broad leaning blocks, ledges that come and go, a foot that goes down into the land, turf rolling over the rim.
Class Wall works out the rock from the tables in ground.py alone. ground.py asks it where the edge lies, so that the meadow reaches the edge and the step of the height grid hides behind the rock.
Run as a program, after ground.py: writes scene/data/cliffs.bin, the rock (material cliff) and the turf on its rim (names begin with turf, material ground)."""

import numpy as np, sys
from pathlib import Path
from PIL import Image, ImageDraw
from scipy import ndimage, spatial

sys.path.insert(0, str(Path(__file__).parent))
from noise import *
from ground import TABLES, STEP, top_at, foot_at, OUT
from plain import RANGE

#            seed  wide sides  short sides  stands out  step  ledges  grain
KINDS = dict(
    mesa=(7, (48, 105), (14, 38), 17.0, 6.0, 4, 1.7),
    band=(12, (30, 70), (10, 24), 10.0, 5.0, 3, 1.4),
    left=(5, (90, 190), (28, 70), 26.0, 14.0, 3, 3.0),
    west=(7, (34, 88), (12, 34), 17.0, 5.0, 4, 1.7),  # the range of the red land: only its edge comes from here, red/range.py cuts the rock
    east=(11, (34, 88), (12, 34), 17.0, 5.0, 4, 1.7),
    knob=(4, (8.0, 17.0), (2.4, 6.0), 2.2, 0.9, 2, 0.22),
)


class Wall:
    def __init__(self, name):
        seed, wide, short, amp, step, shelves, grain = KINDS[name]
        t = self.t = {**TABLES, **RANGE}[name]
        self.name = name
        self.grain = grain
        big = self.big = t["reach"] > 100
        rng = np.random.default_rng(seed)
        rim = spline(t["rim"], 1.0 if big else 0.25, True)
        d = np.linalg.norm(np.roll(rim, -1, 0) - rim, axis=1)
        at = np.r_[0, np.cumsum(d)]
        L = self.L = at[-1]
        tan = np.roll(rim, -3, 0) - np.roll(rim, 3, 0)
        tan /= np.linalg.norm(tan, axis=1)[:, None]
        area = np.sum(rim[:, 0] * np.roll(rim[:, 1], -1) - np.roll(rim[:, 0], -1) * rim[:, 1])
        out = np.stack([tan[:, 1], -tan[:, 0]], 1) * (1 if area > 0 else -1)
        on = lambda k, s: np.interp(s % L, at, np.r_[k, k[:1]])
        # blocks: a wide side, a sharp edge, a short side back into a corner. Edges lean, because foot, middle and top get their own places
        s = [0.0]
        o = [0.0]
        while s[-1] < L - wide[0] * 0.6:
            a = rng.uniform(*wide)
            b = rng.uniform(*short)
            e = rng.uniform(0.35, 1.0) * amp
            low = -rng.uniform(0.2, 0.8) * amp
            mid = rng.uniform(0.3, 0.65)
            side = [(a * mid, low + (e - low) * (mid + rng.uniform(-0.2, 0.25))), (a, e), (a + b, low)]
            if rng.random() < 0.3:
                side = [(b, e), (b + a * mid, e - (e - low) * rng.uniform(0.1, 0.45)), (a + b, low)]
            s0 = s[-1]
            s += [s0 + q[0] for q in side]
            o += [q[1] for q in side]
        s = np.array(s) * L / s[-1]
        o = np.array(o)
        o[-1] = o[0]
        n = len(s)
        w = np.minimum(np.diff(s, append=s[-1] + 9), np.diff(s, prepend=-9))
        S = []
        O = []
        T = rng.uniform(-0.13, 0.02, n) * 0.7
        T[-1] = T[0]
        self.blocks = n // 3
        for l in range(3):
            js = rng.uniform(-0.30, 0.30, n) * w
            jo = rng.uniform(-0.28, 0.28, n) * amp
            js[-1] = js[0]
            jo[-1] = jo[0]
            S.append(s + js)
            O.append(o + jo)
        cut = [np.linspace(0, 1, max(1, int(round(k / step))), endpoint=False) for k in np.diff(s)]
        seg = np.concatenate([np.full(len(c), i) for i, c in enumerate(cut)])
        f = np.concatenate(cut)
        mix = lambda k: k[seg] * (1 - f) + k[seg + 1] * f
        S = [mix(k) for k in S]
        O = [mix(k) for k in O]
        T = mix(T)
        lev = lambda K, v: K[0] + (K[1] - K[0]) * v * 2 if v < 0.5 else K[1] + (K[2] - K[1]) * (v * 2 - 1)
        base = mix(s)
        zone = lambda k, size: grad(np.cos(base / L * 2 * np.pi) * L / size / 6.28, np.sin(base / L * 2 * np.pi) * L / size / 6.28, k)
        shelf = np.sort(rng.uniform(0.2, 0.93, shelves))
        depth = rng.uniform(0.10, 0.30, shelves) * amp
        vs = [(0.0, 0)]
        for i, b in enumerate(shelf):
            vs += [(b - 0.006, i), (b + 0.006, i + 1)]
        vs += [(1.0, shelves)]
        full = []
        for (a, i), (b, j) in zip(vs, vs[1:]):
            k = max(1, int(np.ceil((b - a) / 0.085)))
            full += [(a + (b - a) * q / k, i) for q in range(k)]
        P = []
        U = []
        N_ = []
        was = None
        under = 0
        inner = 10.0 if big else 1.9
        for v, passed in full + [vs[-1]]:
            vv = v + sum((0.05 * zone(60 + i, 160 if big else 14) if passed == i or passed == i + 1 else 0) for i in range(shelves)) * (
                0 < v < 1
            )
            at_s = lev(S, v)
            x0, z0, nx, nz = on(rim[:, 0], at_s), on(rim[:, 1], at_s), on(out[:, 0], at_s), on(out[:, 1], at_s)
            foot = foot_at(t, x0, z0)
            H = top_at(t, x0, z0) - foot
            small = np.clip(H / (45 if big else 5), 0.08, 1)
            y = foot + H * vv * (1 + T * v**3)
            back = sum(depth[i] * smooth(-0.25, 0.3, zone(80 + i, 110 if big else 10)) for i in range(passed))
            off = (lev(O, v) - back) * small + 0.17 * H * (1 - v) ** 2.1 * (1 + 0.6 * zone(91, 70 if big else 7))
            off = off + small * grain * (
                grad(at_s / (grain * 9), y / (grain * 7), 95) + 0.5 * grad(at_s / (grain * 3.7), y / (grain * 3.1), 96)
            ) * (v < 1)
            off = np.where(off < 0, -inner * np.tanh(-off / inner), off)
            off = np.minimum(off, was - 0.02) if passed > under else off
            was = off
            under = passed
            off = off * t["tight"](x0, z0) if "tight" in t else off
            P.append(np.stack([x0 + nx * off, y, z0 + nz * off], -1))
            U.append(at_s)
            N_.append(np.stack([nx, nz], -1))
        self.v = np.array([q[0] for q in full] + [1.0])
        self.P = np.stack(P)
        self.U = np.stack(U)
        self.N = np.stack(N_)
        self.small = small
        self.outline()

    def outline(self):  # the edge as a dense line, and how deep a point lies behind every part of the rock
        e = self.P[-1]
        q = 2
        lo = np.floor(self.P[:, :, [0, 2]].min((0, 1))) - 4
        hi = np.ceil(self.P[:, :, [0, 2]].max((0, 1))) + 4
        self.lo = lo
        self.hi = hi
        size = tuple(int(k) for k in (hi - lo) * q + 1)
        mask = np.ones(size[::-1], bool)
        for row in self.P:
            im = Image.new("1", size)
            ImageDraw.Draw(im).polygon([tuple(k) for k in (row[:, [0, 2]] - lo) * q], fill=1)
            mask &= np.asarray(im)
        self.behind = ndimage.distance_transform_edt(mask) / q
        step = 0.25 if self.big else 0.1
        seg = [
            a + (b - a) * np.linspace(0, 1, max(1, int(np.linalg.norm((b - a)[[0, 2]]) / step)), endpoint=False)[:, None]
            for a, b in zip(e, np.roll(e, -1, 0))
        ]
        self.line = np.concatenate(seg)
        self.tree = spatial.cKDTree(self.line[:, [0, 2]])
        self.few = self.line[:: int((2.5 if self.big else 0.8) / step)]
        self.soft = spatial.cKDTree(self.few[:, [0, 2]])

    def deep(self, x, z):
        i = np.round((np.asarray(x) - self.lo[0]) * 2).astype(int)
        j = np.round((np.asarray(z) - self.lo[1]) * 2).astype(int)
        ok = (i >= 0) & (j >= 0) & (i < self.behind.shape[1]) & (j < self.behind.shape[0])
        return np.where(ok, self.behind[np.clip(j, 0, self.behind.shape[0] - 1), np.clip(i, 0, self.behind.shape[1] - 1)], 0.0)

    def inside(self, x, z):
        r = np.zeros(x.shape, bool)
        a = self.P[-1][:, [0, 2]]
        for p, q in zip(a, np.roll(a, -1, 0)):
            if p[1] != q[1]:
                r ^= ((p[1] > z) != (q[1] > z)) & (x < (q[0] - p[0]) * (z - p[1]) / (q[1] - p[1]) + p[0])
        return r

    def ask(self, x, z):  # metres inside the edge (negative: outside), metres behind all of the rock, height of the edge near by
        sd = np.full(x.shape, -1e3, np.float32)
        deep = np.zeros(x.shape, np.float32)
        y = np.zeros(x.shape, np.float32)
        g = 30.0
        m = (x > self.lo[0] - g) & (x < self.hi[0] + g) & (z > self.lo[1] - g) & (z < self.hi[1] + g)
        if not m.any():
            return sd, deep, y
        p, q = x[m], z[m]
        k = np.stack([p, q], 1)
        e, i = self.tree.query(k)
        sd[m] = np.where(self.inside(p, q), e, -e)
        deep[m] = self.deep(p, q)
        es, js = self.soft.query(k, k=12)
        w = np.exp(-(es - es[:, :1]) / ((1.0 if self.big else 0.3) + 0.25 * es[:, :1]))
        w /= w.sum(1)[:, None]
        c = smooth(2.0 if self.big else 0.5, 7.0 if self.big else 2.0, e)
        y[m] = self.line[i, 1] * (1 - c) + (w * self.few[js, 1]).sum(1) * c
        return sd, deep, y


def pick(f, a, x, z):  # a value of a window of the height grid, between its points
    i = np.clip((x - a["x"]) / a["s"], 0, f.shape[1] - 1.001)
    j = np.clip((z - a["z"]) / a["s"], 0, f.shape[0] - 1.001)
    p = i.astype(int)
    q = j.astype(int)
    u = i - p
    v = j - q
    return (f[q, p] * (1 - u) + f[q, p + 1] * u) * (1 - v) + (f[q + 1, p] * (1 - u) + f[q + 1, p + 1] * u) * v


def skin(
    P, U, L, middle, crease=32, up=False
):  # rows of points round a mountain -> triangles, normals smooth inside a block and sharp where two blocks meet
    R, C = P.shape[:2]
    i = np.arange(R - 1)[:, None] * C + np.arange(C)
    j = np.arange(R - 1)[:, None] * C + (np.arange(C) + 1) % C
    a, b, c, e = i, j, i + C, j + C
    tri = np.concatenate([np.stack([a, c, b], -1).reshape(-1, 3), np.stack([b, c, e], -1).reshape(-1, 3)])
    flat = P.reshape(-1, 3)
    V = flat[tri]
    nrm = np.cross(V[:, 2] - V[:, 0], V[:, 1] - V[:, 0])
    m = V.mean(1) - middle
    if (np.sum(nrm[:, 1]) if up else np.sum((nrm * m)[:, [0, 2]])) < 0:
        tri = tri[:, [0, 2, 1]]  # clockwise is the front in the engine
    F = flat[tri]
    fn = np.cross(F[:, 2] - F[:, 0], F[:, 1] - F[:, 0]).astype(np.float64)
    area = np.linalg.norm(fn, axis=1) + 1e-9
    unit = fn / area[:, None]
    order = np.argsort(tri.ravel(), kind="stable")
    owner = order // 3
    vert = tri.ravel()[order]
    start = np.searchsorted(vert, np.arange(R * C + 1))
    Q = np.zeros((len(tri), 3, 3))
    for k in range(int(np.diff(start).max())):
        for c_ in range(3):
            v_ = tri[:, c_]
            i_ = start[v_] + k
            ok = i_ < start[v_ + 1]
            g = owner[np.minimum(i_, len(owner) - 1)]
            near = ok & (np.sum(unit[g] * unit, 1) > np.cos(np.radians(crease)))
            Q[near, c_] += fn[g[near]]
    Q /= np.linalg.norm(Q, axis=2)[..., None] + 1e-9
    u = U.reshape(-1, 2)[tri].copy()
    far = np.ptp(u[..., 0], axis=1) > L / 2
    u[far, :, 0] = np.where(u[far, :, 0] < L / 2, u[far, :, 0] + L, u[far, :, 0])
    return F.reshape(-1, 3), Q.reshape(-1, 3), u.reshape(-1, 2)


def rock(w, a):  # a: the window of the land round this mountain
    P = w.P.copy()
    x, z = P[0, :, 0], P[0, :, 2]
    land = pick(a["low"], a, x, z)
    drop = np.minimum(land - P[0, :, 1], 0)
    k = np.clip(1 - w.v / 0.45, 0, 1)[:, None] ** 1.5
    P[:, :, 1] += drop * k  # the lower part reaches down to the real land
    n = w.N[0]
    g = w.grain * w.small
    fx, fz = x + n[:, 0] * 0.4 * g, z + n[:, 1] * 0.4 * g
    between = np.min(
        [pick(a["low"], a, fx + (np.roll(fx, -1) - fx) * f, fz + (np.roll(fz, -1) - fz) * f) for f in (-0.5, -0.25, 0, 0.25, 0.5, 0.75)], 0
    )
    foot = np.stack([fx, np.minimum(between, P[0, :, 1]) - (1.6 if w.big else 0.7), fz], -1)
    P = np.concatenate([foot[None], P])
    U = np.concatenate([w.U[:1], w.U])
    return P, np.stack([U, P[:, :, 1]], -1)


def turf(w, a):  # from the edge inward until the land itself takes over; a thick lip of grass hangs over the edge
    e = w.P[-1]
    n = w.N[-1]
    s = STEP[int(a["s"] > 2)]
    gap = 6.0 if a["s"] > 2 else 1.4 if w.big else 0.6
    cut = [
        np.linspace(0, 1, max(1, int(round(np.linalg.norm((q - p)[[0, 2]]) / gap))), endpoint=False) for p, q in zip(e, np.roll(e, -1, 0))
    ]
    seg = np.concatenate([np.full(len(c), i) for i, c in enumerate(cut)])
    f = np.concatenate(cut)[:, None]
    nx = (seg + 1) % len(e)
    E = e[seg] * (1 - f) + e[nx] * f
    n = n[seg] * (1 - f) + n[nx] * f
    n /= np.linalg.norm(n, axis=1)[:, None]
    x, z = E[:, 0], E[:, 2]
    go = np.arange(0, 60 if a["s"] > 2 else 26, 0.5)
    d = np.stack([w.deep(x - n[:, 0] * k, z - n[:, 1] * k) for k in go])
    ok = d >= s + a["s"] * 1.5 + 0.6
    reach = np.where(ok.any(0), go[np.argmax(ok, 0)], go[-1] * 0.6)
    reach = ndimage.gaussian_filter1d(ndimage.maximum_filter1d(reach, 9, mode="wrap"), 2, mode="wrap") + 0.3
    r = np.random.default_rng(77)
    lip = (
        (0.34 if w.big else 0.20)
        * (1 + 0.7 * grad(np.arange(len(x)) / 2.3, np.zeros(len(x)), 71) + 0.5 * grad(np.arange(len(x)) / 6.1, np.zeros(len(x)), 72))
        * np.clip(w.small[seg] * 2, 0.3, 1)
    )
    rows = []
    for o, y in ((0.35, -1.35), (0.95, -0.75), (1.0, -0.1), (0.55, 0.22)):
        rows.append(np.stack([x + n[:, 0] * lip * o, E[:, 1] + lip * y, z + n[:, 1] * lip * o], -1))
    for k in (0.0, 0.12, 0.3, 0.55, 0.8, 1.0):
        px, pz = x - n[:, 0] * (0.35 + reach * k), z - n[:, 1] * (0.35 + reach * k)
        top = pick(a["roof"], a, px, pz)
        low = pick(a["low"], a, px, pz)
        y = np.where(low > top - 0.05, low - 0.5, top + 0.03 * (1 - k))
        rows.append(np.stack([px, y - (0.5 if k == 1.0 else 0.0), pz], -1))
    P = np.stack(rows)
    low = pick(a["low"], a, x, z)
    buried = np.clip((low - E[:, 1] + 0.1) / 0.3, 0, 1)
    P[:4, :, 1] -= buried * 1.0
    return P, np.zeros(P.shape[:2] + (2,)), reach


if __name__ == "__main__":
    parts = []
    for name in TABLES:
        w = Wall(name)
        a = dict(np.load(OUT / f"table_{name}.npz"))
        m = np.r_[w.P[-1].mean(0)]
        m[1] = 0
        P, U = rock(w, a)
        k = skin(P.astype(np.float32), U.astype(np.float32), w.L, m)
        parts.append((name, *k, np.zeros(len(k[0]))))
        g, _, reach = turf(w, a)
        h = skin(g.astype(np.float32), np.zeros(g.shape[:2] + (2,), np.float32), 1e9, m, up=True)
        V = h[0].reshape(-1, 3, 3)
        up = np.cross(V[:, 2] - V[:, 0], V[:, 1] - V[:, 0])[:, 1]
        parts.append(("turf" + name, *h, np.ones(len(h[0]))))
        print(
            name,
            len(k[0]) // 3,
            "+",
            len(h[0]) // 3,
            "triangles,",
            P.shape[1],
            "columns,",
            w.blocks,
            "blocks, turf %.1f to %.1f m wide, %d %% of it faces up" % (reach.min(), reach.max(), 100 * np.mean(up > 0)),
        )
        # proof: the lowest row lies in the land everywhere, also between the columns
        f = P[0]
        q = np.concatenate([f + (np.roll(f, -1, 0) - f) * k for k in np.linspace(0, 1, 9)])
        over = q[:, 1] - pick(a["low"], a, q[:, 0], q[:, 2])
        print("   foot under the land by %.2f m or more%s" % (-over.max(), "" if over.max() < -0.2 else "   <-- GAP"))
    from plain import AT, SLABS
    from slabs import slab
    from ground import FINE

    a = dict(h=np.fromfile(OUT / "fine_height.f32", np.float32).reshape(FINE["nz"], FINE["nx"]), **FINE)
    for k, (x, z, *q) in enumerate(SLABS):
        m = slab(k, (x + AT[0], z + AT[1], *q), a)
        parts.append(("slab%02d" % k, *m, np.zeros(len(m[0]))))
    with open(OUT / "cliffs.bin", "wb") as f:
        np.array([len(parts)], np.int32).tofile(f)
        for n, *q in parts:
            f.write(n.ljust(8).encode())
            np.array([len(q[0])], np.int32).tofile(f)
            [k.astype(np.float32).tofile(f) for k in q]
