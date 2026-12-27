"""The stone axe in its parts, each as it is found and as it is in the end: pebble -> axe head, branch with bark -> split handle, cord turn by turn. Out of the finished model of the workshop
(trades-and-tools: stone_axe), so that what the hands make is exactly the thing that lies there afterwards. Frame of the axe: metres, y up along the handle, 0 where the hand holds it, the edge looks to +z."""

import numpy as np

HEAD, WOOD, CORD = "trades-and-tools2", "ash-planed", "cord"
STONE, BARK = "fieldstone", "young-bark"  # what they are before
S = 1.3  # so much larger than the model of the workshop: 77 cm long (director, 2026-12-27: it looked too small). What is worked out here is worked out on the model and made larger at the end
MID_ = np.array([0.0, 0.432, 0.0125])  # the middle of the head on the handle
PEBBLE_ = np.array([0.0275, 0.047, 0.079])  # half as thick, high and long as the pebble it comes from
SPLIT_ = 0.372  # the branch is split from its end down to here
MID, PEBBLE, SPLIT = MID_ * S, PEBBLE_ * S, SPLIT_ * S
BLOWS = [
    (0.15, 1),
    (0.95, -1),
    (-0.75, 1),
    (2.3, -1),
    (-2.2, 1),
    (3.1, -1),
]  # where each blow falls: angle round the head (0: the edge), cheek


def young_bark(size):
    """The skin of a thin dry branch: gray-brown, fibres and short cracks along it, a few small pale warts. A tile is 9 cm round and 30 cm long. -> color, relief, both 0 to 255"""
    r = np.random.default_rng(12)
    fy, fx = np.meshgrid(np.fft.fftfreq(size, 0.30 / size), np.fft.fftfreq(size, 0.09 / size), indexing="ij")  # waves for each metre

    def cloud(across, along, seed):  # even noise, its spots so many metres wide and long; it closes at the edges
        n = np.random.default_rng(seed).normal(size=(size, size))
        x = np.fft.ifft2(np.fft.fft2(n) * np.exp(-((fx * across) ** 2 + (fy * along) ** 2) * 4)).real
        return x / x.std()

    side = np.arange(size)
    sway = cloud(0.020, 0.030, 5) * 0.0016 / 0.09 * size  # the fibres run in soft waves

    def swayed(a):  # each row moved aside, point by point
        at = side[None] + sway
        k = np.floor(at).astype(int)
        u = at - k
        rows = side[:, None]
        return a[rows, k % size] * (1 - u) + a[rows, (k + 1) % size] * u

    x, y = np.meshgrid(side / size * 0.09, side / size * 0.30)
    warts = np.zeros((size, size))
    for _ in range(46):
        at, long, high = r.uniform(0, [0.09, 0.30]), r.uniform(0.0008, 0.0020), r.uniform(0.0006, 0.0011)
        dx, dy = (x - at[0] + 0.045) % 0.09 - 0.045, (y - at[1] + 0.15) % 0.30 - 0.15
        warts = np.maximum(warts, np.exp(-((dx / long) ** 2) - (dy / high) ** 2) * r.uniform(0.5, 1.0))
    soft, fine, folds = cloud(0.016, 0.05, 1), swayed(cloud(0.0007, 0.022, 2)), swayed(cloud(0.0022, 0.045, 3))
    where = np.clip(cloud(0.006, 0.03, 6) + 0.4, 0, 1.5)
    crack = np.exp(-((swayed(cloud(0.0030, 0.030, 4)) / 0.10) ** 2)) * where  # thin lines where the noise goes through nothing
    crack = np.clip(crack, 0, 1)
    tone = 1 + 0.09 * soft + 0.055 * fine + 0.06 * folds - 0.42 * crack
    color = (
        np.array([156, 126, 95])[None, None] * tone[..., None]
        + warts[..., None] * np.array([26, 23, 18])
        + np.maximum(soft - 0.9, 0)[..., None] * [0, 7, 2]
    )
    high = 0.00007 * fine + 0.00020 * folds + 0.00030 * warts + 0.00015 * soft - 0.00040 * crack  # metres
    gx = (np.roll(high, -1, 1) - np.roll(high, 1, 1)) / (2 * 0.09 / size)
    gy = (np.roll(high, -1, 0) - np.roll(high, 1, 0)) / (2 * 0.30 / size)
    n = unit(np.stack([-gx, gy, np.ones_like(gx)], -1))
    relief = np.stack([n[..., 0] * 0.5 + 0.5, n[..., 1] * 0.5 + 0.5, 0.84 - 0.05 * fine.clip(-1, 1)], -1) * 255
    return color.clip(0, 255).astype(np.uint8), relief.clip(0, 255).astype(np.uint8)


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


def lumps(p, seed, size, deep):  # a few soft lumps, always the same
    r = np.random.default_rng(seed)
    out = np.zeros(len(p))
    for _ in range(7):
        k = unit(r.normal(size=3)) / size * r.uniform(0.6, 1.4)
        out += np.sin(p @ k * 2 * np.pi + r.uniform(0, 6.3))
    return out / 7 * 1.6 * deep


def normals(p, f, key=None):
    if key is None:
        key = np.unique(np.round(p, 6), axis=0, return_inverse=True)[1].ravel()
    n = np.zeros((key.max() + 1, 3))
    c = np.cross(p[f[:, 1]] - p[f[:, 0]], p[f[:, 2]] - p[f[:, 0]])
    for k in range(3):
        np.add.at(n, key[f[:, k]], c)
    return unit(n)[key]


def head(parts):
    """Each point of the head: where it lay on the pebble, its place in the picture of the raw stone, and the blow that brings it into its form."""
    v, n, uv, c, f = parts[HEAD]
    f = f.reshape(-1, 3)
    q = v - MID_
    a = np.arctan2(q[:, 1], q[:, 2])  # round the head
    flat = np.hypot(q[:, 1], q[:, 2])
    way = np.linspace(-np.pi, np.pi, 181)
    rim = np.array([flat[np.abs(np.angle(np.exp(1j * (a - w)))) < 0.09].max(initial=0.02) for w in way])
    rim = np.convolve(np.pad(rim, 3, "wrap"), np.ones(7) / 7, "valid")
    zs = np.linspace(q[:, 2].min(), q[:, 2].max(), 60)
    thick = np.array([np.abs(q[np.abs(q[:, 2] - z) < 0.006, 0]).max(initial=0.002) for z in zs])
    side = np.sign(q[:, 0])
    up = np.arctan2(
        np.clip(np.abs(q[:, 0]) / np.interp(q[:, 2], zs, thick), 0, 1), np.clip(flat / np.interp(a, way, rim), 0, 1)
    )  # from the rim (0) over the wall to the cheek (90 degrees)
    r = np.cos(up)
    out = 1 / np.hypot(np.cos(a) / PEBBLE_[2], np.sin(a) / PEBBLE_[1])
    raw = np.stack([side * PEBBLE_[0] * np.sin(up), np.sin(a) * out * r, np.cos(a) * out * r], 1)
    raw = raw * (1 + lumps(raw, 3, 0.09, 0.07))[:, None] + MID_
    key = np.unique(np.round(v, 6), axis=0, return_inverse=True)[1].ravel()
    raw_n = normals(raw, f, key)
    if ((raw - MID_) * raw_n).sum() < 0:
        raw_n = -raw_n
    far = (
        out * (np.arcsin(np.clip(r, 0, 1)) / (np.pi / 2)) * 1.18
    )  # along the skin from the middle of the cheek, so that nothing is stretched at the rim
    raw_uv = np.stack([np.cos(a) * far, np.sin(a) * far], 1) / 0.34 + 0.5
    cost = np.stack([np.abs(np.angle(np.exp(1j * (a - b)))) + 0.75 * (side != s) * np.clip(1.15 - r, 0, 1) for b, s in BLOWS], 1)
    cost += 0.10 * np.stack([lumps(raw, 20 + i, 0.022, 1.0) for i in range(len(BLOWS))], 1)
    when = np.exp(-(cost - cost.min(1, keepdims=True)) / 0.16)  # how much of the way each blow brings it
    when /= when.sum(1, keepdims=True)
    ground = np.clip((q[:, 2] - 0.030) / 0.035, 0, 1)  # the edge, ground smooth in the end
    return dict(p=v * S, n=n, uv=uv, c=c, f=f, raw=raw * S, raw_n=raw_n, raw_uv=(raw_uv - 0.5) * S + 0.5, when=when, more=ground)


def handle(parts):
    """The handle, cut open from its end down to SPLIT_: two halves that can bend apart, each with an inner side of fresh wood."""
    v, n, uv, c, f = parts[WOOD]
    f = f.reshape(-1, 3)
    axis = np.polyfit(v[:, 1], v[:, 0], 5)
    off = v[:, 0] - np.polyval(axis, v[:, 1])
    data = np.concatenate([v, n, uv, c], 1)
    out, tris, half = [], [], []

    def put(rows, s):
        k = len(out)
        out.extend(rows)
        half.extend([s] * len(rows))
        for i in range(1, len(rows) - 1):
            tris.append([k, k + i, k + i + 1])

    for t in f:
        top = v[t, 1].min() > SPLIT_ - 0.004
        d = off[t]
        if not top or (d >= 0).all() or (d <= 0).all():
            put([data[i] for i in t], np.sign(d.sum()) if v[t, 1].max() > SPLIT_ - 0.004 else 0.0)
            continue
        for s in (1.0, -1.0):  # cut along the middle
            poly = []
            for i in range(3):
                a, b = t[i], t[(i + 1) % 3]
                if off[a] * s >= 0:
                    poly.append(data[a])
                if off[a] * off[b] < 0:
                    u = off[a] / (off[a] - off[b])
                    poly.append(data[a] + (data[b] - data[a]) * u)
            put(poly, s)
    # the inner sides
    ys = np.linspace(SPLIT_, v[:, 1].max() - 0.002, 14)
    for s in (1.0, -1.0):
        rows = []
        for y in ys:
            m = (np.abs(v[:, 1] - y) < 0.012) & (np.abs(off) < 0.010)
            m = m if m.sum() > 1 else np.abs(v[:, 1] - y) < 0.02
            lo, hi = v[m, 2].min(), v[m, 2].max()
            for z in (lo + 0.0012, hi - 0.0012):
                rows.append(np.r_[np.polyval(axis, y), y, z, -s, 0, 0, 0.80 + (z - lo) * 0.9, y * 2.1, 1.04, 0.98, 0.86, 1.0])
        k = len(out)
        out.extend(rows)
        half.extend([s] * len(rows))
        for i in range(len(ys) - 1):
            a, b, c_, d = (k + 2 * i + j for j in (0, 1, 3, 2))
            tris.extend([[a, b, c_], [a, c_, d]] if s > 0 else [[a, c_, b], [a, d, c_]])
    o = np.array(out)
    p, n, uv, c = o[:, :3], unit(o[:, 3:6]), o[:, 6:8], o[:, 8:12]
    half = np.array(half)
    f = np.array(tris)
    ang = np.arctan2(p[:, 2], p[:, 0] - np.polyval(axis, p[:, 1]))
    raw = p + n * (0.0016 + 0.0009 * np.sin(ang * 3 + p[:, 1] * 31) + 0.0008 * np.sin(ang * 5 - p[:, 1] * 57))[:, None]
    inner = np.zeros(len(p), bool)
    inner[-2 * 2 * len(ys) :] = True
    raw[inner] = p[inner]
    raw_uv = np.stack([np.abs(ang) / np.pi * 0.5, p[:, 1] * S / 0.30], 1)  # to and fro round the branch: so no seam shows
    # both ends are broken, not cut: fresh wood in short splinters
    ends = (np.minimum(p[:, 1] - p[:, 1].min(), p[:, 1].max() - p[:, 1]) < 0.006) & (np.abs(n[:, 1]) > 0.55) & ~inner
    broken = np.zeros(len(p), bool)
    broken[f[ends[f].all(1)]] = True
    low = p[:, 1] < 0
    for m in (broken & low, broken & ~low):
        mid = p[m][:, [0, 2]].mean(0)
        far = np.hypot(*(p[m][:, [0, 2]] - mid).T)
        deep = np.clip((far.max() - far) / 0.004, 0, 1) * (
            0.5 + 0.9 * lumps(raw[m] * [1, 0, 1], 8, 0.0055, 1.0) + 0.6 * lumps(raw[m] * [1, 0, 1], 9, 0.013, 1.0)
        )
        raw[m, 1] -= np.sign(n[m, 1]) * 0.009 * deep.clip(-0.4, 1.6)
    raw_n = n.copy()
    g = f[broken[f].all(1)]
    face = unit(np.cross(raw[g[:, 1]] - raw[g[:, 0]], raw[g[:, 2]] - raw[g[:, 0]]))
    face *= np.sign((face * n[g[:, 0]]).sum(1, keepdims=True))
    for k in range(3):  # no two triangles share a point here
        raw_n[g[:, k]] = face
    return dict(
        p=p * S,
        n=n,
        uv=uv,
        c=c,
        f=f,
        raw=raw * S,
        raw_n=raw_n,
        raw_uv=raw_uv,
        when=half,
        more=(inner | broken).astype(float),
        inner=inner,
        broken=broken,
    )


ORDER = [0, 1, 2, 3]  # rings below, rings above, then crosswise over both


def cord(parts):
    """The cord on the axe. when: metres of cord from its beginning, in the order in which it is wound. Also the line of its middle."""
    v, n, uv, c, f = parts[CORD]
    f = f.reshape(-1, 3)
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components

    k = np.unique(np.round(v, 6), axis=0, return_inverse=True)[1].ravel()
    e = np.concatenate([k[f[:, [0, 1]]], k[f[:, [1, 2]]]])
    many, l = connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (k.max() + 1,) * 2), False)
    l = l[k]
    when, line, at = np.zeros(len(v)), [], 0.0
    ropes = sorted(range(many), key=lambda i: np.nonzero(l == i)[0][0])  # as they were made
    for i in ropes:
        m = l == i
        steps = np.unique(np.round(uv[m, 1], 3))
        mid = np.array([v[m][np.abs(uv[m, 1] - s) < 0.002].mean(0) for s in steps])
        long = np.r_[0, np.cumsum(np.linalg.norm(np.diff(mid, axis=0), axis=1))]
        when[m] = at + np.interp(uv[m, 1], steps, long)
        line.append(np.c_[mid, at + long])
        at += long[-1]
    return (
        dict(p=v * S, n=n, uv=uv, c=c, f=f, raw=v * S, raw_n=n, raw_uv=uv, when=when * S, more=np.zeros(len(v))),
        np.concatenate(line) * S,
        [x[-1, 3] * S for x in line],
    )


def load(glb, node="stone_axe_0"):
    parts = {}
    for s, *rest in glb.parts(node):
        parts[s] = rest
    return parts


HAMMER = np.array([0.033, 0.037, 0.066])  # half the size of the stone one strikes with


def only(p, n, uv, c, f):  # without the points no triangle needs
    k, f = np.unique(f, return_inverse=True)
    return p[k], n[k], uv[k], c[k], f.reshape(-1, 3)


def raw(parts):
    """Pebble, branch and the stone to strike with, as they are found. {name: {surface: points, normals, uv, color, triangles as the engine turns them}}"""
    h, w = head(parts), handle(parts)
    white = np.ones((len(h["p"]), 4))
    stone = (h["raw"] - MID) / PEBBLE * HAMMER
    key = np.unique(np.round(h["p"], 6), axis=0, return_inverse=True)[1].ravel()
    n = normals(stone, h["f"], key)
    n = n if (stone * n).sum() > 0 else -n
    turn = lambda f: f[:, [0, 2, 1]]  # noqa: E731
    outside = w["f"][~w["inner"][w["f"]].any(1)]  # the inner sides of the split do not show yet
    ends = w["broken"][outside].all(1)
    bark = np.ones((len(w["p"]), 4))
    return {
        "cobble": {STONE: (h["raw"] - MID, h["raw_n"], h["raw_uv"], white, turn(h["f"]))},
        "hammer_stone": {STONE: (stone, n, h["raw_uv"] * 0.72, white, turn(h["f"]))},
        "branch": {
            BARK: only(w["raw"], w["raw_n"], w["raw_uv"], bark, turn(outside[~ends])),
            WOOD: only(w["raw"], w["raw_n"], w["uv"], w["c"], turn(outside[ends])),
        },
    }


def coil(glb, node="cord_coil_0"):
    """The coil the cord comes from. when: 0 to 1 along it, its loose end is 1; the bit that ties it together goes first. Also the line of its middle"""
    _, v, n, uv, c, f = next(iter(glb.parts(node)))
    f = f.reshape(-1, 3)
    k = np.unique(np.round(v, 6), axis=0, return_inverse=True)[1].ravel()
    near = np.arange(k.max() + 1)
    while True:  # which points hang together
        low = near[k[f]].min(1)
        new = near.copy()
        for i in range(3):
            np.minimum.at(new, k[f[:, i]], low)
        if (new == near).all():
            break
        near = new
    tie = near[k] != near[k][np.argmax(uv[:, 1])]
    when = np.where(tie, 0.999, uv[:, 1] / uv[:, 1].max())
    steps = np.unique(np.round(uv[~tie, 1], 3))
    line = np.array([[*v[~tie][np.abs(uv[~tie, 1] - s) < 0.002].mean(0), s / steps[-1]] for s in steps])
    return dict(p=v * S, n=n, uv=uv, c=c, f=f, raw=v * S, raw_n=n, raw_uv=uv, when=when, more=np.zeros(len(v))), line * [S, S, S, 1]
