"""A branch of the lone tree that can be broken off with bare hands: game/assets/tree/shoot.bin and shoot.json. Only some trees have one (director, 2026-12-27), and it is always one of their own: this takes the place of a side shoot that was there before.
uv run --no-project --with numpy,libigl,scipy,pillow python tools/craft/shoot.py   (after land/places.py: it needs the built land, the tree and game/assets/goods)
Four parts that sit in each other: the stump, which stays on the limb; the branch itself, which is the thing `branch` of the goods, so nothing is ever exchanged; thin twigs beyond its end, and their leaves, which break off and fall.
Frame of a branch: that of the thing, metres, y away from the tree. How one stands before it is always the same (pull.py)."""

import json
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.append(str(HERE))
from things import BARK, lumps, normals, unit  # noqa: E402

GAME = HERE.parents[1] / "game"
LAND = GAME / "data" / "highland"
FRESH = "ash-planed"  # the wood inside, where it broke
LOW, END = -0.1132, 0.6626  # the two ends of the thing, along y
BASE, TIP = np.array([-0.003, 0, -0.0086]), np.array([0.0, 0, 0.0])  # the middle of its two ends
# which piece of the tree it is: number in back0.json, number in there; degrees it points to on the map (0 is east, 90 south). It hangs by pull.UP, as its neighbours do
SHOOTS = [(60, 0, 10.0)]


def turn_y(a):
    c, s = np.cos(a), np.sin(a)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])


class Tree:
    def __init__(self):
        t = json.loads((LAND / "things.json").read_text())["tree"]
        raw = (GAME / "assets/tree/bg0.bin").read_bytes()
        n, m = np.frombuffer(raw, "<u4", 2).astype(int)
        v = np.frombuffer(raw, "<f4", n * 21, 8).reshape(n, 21)[:, :3].astype(float)
        self.f = np.frombuffer(raw, "<i4", m, 8 + n * 84).reshape(-1, 3)
        self.turn = turn_y(t["turn"])
        self.at = np.array([t["x"], t["y"], t["z"]])
        self.v = v * [1, t["tall"], 1] * t["size"] @ self.turn.T  # metres, seen from its foot
        fine = json.loads((LAND / "place.json").read_text())["fine"]
        self.fine = fine
        self.high = np.fromfile(LAND / "fine_height.f32", "<f4").reshape(fine["nz"], fine["nx"])

    def ground(self, p):
        x, z = p[0] + self.at[0] - self.fine["x"], p[2] + self.at[2] - self.fine["z"]
        i, j = int(z), int(x)
        u, v = x - j, z - i
        h = self.high[i : i + 2, j : j + 2]
        return float((h[0, 0] * (1 - u) + h[0, 1] * u) * (1 - v) + (h[1, 0] * (1 - u) + h[1, 1] * u) * v) - self.at[1]

    def hit(self, p, way):  # metres to the bark, for each ray
        a, e1, e2 = self.v[self.f[:, 0]], self.v[self.f[:, 1]] - self.v[self.f[:, 0]], self.v[self.f[:, 2]] - self.v[self.f[:, 0]]
        out = np.full(len(p), np.inf)
        for i, (o, d) in enumerate(zip(p, np.broadcast_to(way, p.shape), strict=True)):
            h = np.cross(d, e2)
            det = (e1 * h).sum(1)
            det = np.where(np.abs(det) < 1e-12, 1e-12, det)
            s = o - a
            u = (s * h).sum(1) / det
            q = np.cross(s, e1)
            v = (q @ d) / det
            t = (e2 * q).sum(1) / det
            t = t[(u >= 0) & (v >= 0) & (u + v <= 1) & (t > 0)]
            out[i] = t.min(initial=np.inf)
        return out


def tube(line, thick, seed, round_=14, rough=0.10, cap=True):  # -> points, uv, triangles
    line, thick = np.array(line, float), np.array(thick, float)
    way = unit(np.gradient(line, axis=0))
    x = unit(np.cross(way, [0.13, 0.2, 0.97]))
    y = np.cross(way, x)
    a = np.linspace(0, 2 * np.pi, round_, endpoint=False)
    ring = np.cos(a)[None, :, None] * x[:, None] + np.sin(a)[None, :, None] * y[:, None]
    p = (line[:, None] + ring * thick[:, None, None]).reshape(-1, 3)
    out = np.repeat(ring.reshape(-1, 3), 1, 0)
    p += out * (np.repeat(thick, round_) * lumps(p, seed, 0.05, rough) * 1.6)[:, None]
    long = np.r_[0, np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))]
    across = np.abs(np.angle(np.exp(1j * a))) / np.pi * 0.5
    uv = np.stack([np.tile(across, len(line)), np.repeat(long / 0.30, round_)], 1)
    f = []
    for i in range(len(line) - 1):
        for k in range(round_):
            q = [i * round_ + k, i * round_ + (k + 1) % round_, (i + 1) * round_ + (k + 1) % round_, (i + 1) * round_ + k]
            f += [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]
    if cap:
        k = len(p)
        p = np.concatenate([p, line[-1:] + way[-1:] * thick[-1] * 0.7])
        uv = np.concatenate([uv, [[0.2, long[-1] / 0.30 + 0.02]]])
        o = (len(line) - 1) * round_
        f += [[o + i, o + (i + 1) % round_, k] for i in range(round_)]
    return p, uv, np.array(f)


def twigs(seed):  # beyond the end of the branch: it goes on, thinner, and forks
    r = np.random.default_rng(seed)
    parts, ends = [], []  # ends: where leaves grow, and which way

    def grow(p, way, thick, long, deep):
        n = max(int(long / 0.022), 6)
        line, step = [p], long / n
        side = unit(np.cross(way, r.normal(size=3)))
        for i in range(n):  # it runs in slight angles, as wood does that grew toward light and was turned back
            if i and i % r.integers(4, 7) == 0:
                side = unit(np.cross(way, r.normal(size=3)))
            way = unit(way + side * r.uniform(0.01, 0.10) + np.array([0, 0.012, 0]))
            line.append(line[-1] + way * step)
        u = np.linspace(0, 1, n + 1)
        thin = thick * (1 - 0.72 * u**0.8)
        if deep == 0:  # it sits over the end of the branch like a sleeve of the same thickness
            thin[0] = thick * 0.93
        for at in (0.55, 1.0) if deep else (0.35, 0.7, 1.0):
            i = int(at * n)
            ends.append((line[i], unit(line[i] - line[max(i - 3, 0)]), deep))
        parts.append(tube(line, np.maximum(thin, 0.0011), seed + len(parts), 14 if deep == 0 else 9 if deep == 1 else 6))
        if deep < 2:
            for k in range([3, 2][deep]):
                at = [0.30, 0.52, 0.76][k] + r.uniform(-0.05, 0.05) if deep == 0 else [0.38, 0.7][k]
                i = int(at * n)
                out = unit(np.cross(way, r.normal(size=3)))
                grow(line[i] - way * 0.002, unit(way + out * r.uniform(0.55, 0.95)), thin[i] * 0.72, long * r.uniform(0.34, 0.60), deep + 1)

    grow(TIP + [0, END - 0.012, 0], np.array([0.0, 1, 0]), 0.0215, 0.42, 0)
    first = np.cumsum([0] + [len(p[0]) for p in parts])
    net = (
        np.concatenate([p[0] for p in parts]),
        np.concatenate([p[1] for p in parts]),
        np.concatenate([p[2] + first[i] for i, p in enumerate(parts)]),
    )
    return net, ends


def stump(tree, place, seed):  # from under the bark to the break. place: turn, place of the branch as seen from the foot of the tree
    r, at = place
    round_, rings = 40, 26
    a = np.linspace(0, 2 * np.pi, round_, endpoint=False)
    ring = np.stack([np.cos(a), np.zeros(round_), np.sin(a)], 1)
    from_ = BASE + [0, LOW, 0]
    away = tree.hit((from_ + ring * 0.055) @ r.T + at, -r[:, 1])  # so far the bark is, on each side
    away = np.where(np.isfinite(away) & (away < 0.4), away, np.nan)
    away = np.where(np.isnan(away), np.nanmedian(away), away)
    waves = np.stack([np.ones(round_), np.cos(a), np.sin(a), np.cos(2 * a), np.sin(2 * a)], 1)  # an even rim, whatever folds the bark has
    away = np.maximum(waves @ np.linalg.lstsq(waves, away, rcond=None)[0], 0.02)
    s = np.r_[-0.05, np.linspace(0, 1, rings - 1)]  # 0 at the bark, 1 at the break
    p = []
    noise = np.random.default_rng(seed)
    jag = np.convolve(np.tile(noise.uniform(0, 1, round_), 3), [0.25, 0.5, 0.25], "same")[round_ : 2 * round_]
    for q in s:
        over = np.maximum(q, 0) * away  # metres over the bark
        wide = 0.0255 + 0.022 * np.exp(-over / 0.022) + 0.008 * np.exp(-over / 0.05) + 0.03 * max(-q, 0) / 0.05
        y = -away * (1 - max(q, 0)) - 0.05 * max(-q, 0) / 0.05 + (0.004 + 0.010 * jag) * (q == 1)
        folds = 1 + 0.10 * np.exp(-over / 0.03) * np.sin(a * 5 + seed)
        p.append(from_ + ring * (wide * folds)[:, None] + np.stack([0 * a, y, 0 * a], 1))
    p = np.array(p).reshape(-1, 3)
    p += np.repeat(ring[None], rings, 0).reshape(-1, 3) * (0.0016 * lumps(p, seed, 0.03, 1.0))[:, None]
    across = np.abs(np.angle(np.exp(1j * a))) / np.pi * 0.5
    uv = np.stack([np.tile(across, rings), p[:, 1] / 0.30], 1)
    f = []
    for i in range(rings - 1):
        for k in range(round_):
            q = [i * round_ + k, i * round_ + (k + 1) % round_, (i + 1) * round_ + (k + 1) % round_, (i + 1) * round_ + k]
            f += [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]
    # the break: splinters, one longer than the other, hidden inside the branch as long as it is there
    fresh, many = [p[-round_:]], 7
    for i in range(1, many):
        w = 1 - i / many
        q = from_ + ring * 0.0235 * w + np.stack([0 * a, 0.004 + noise.uniform(0, 0.017, round_) * (0.4 + w), 0 * a], 1)
        fresh.append(q)
    top = np.concatenate(fresh + [from_[None] + [0, 0.006, 0]])
    g = []
    for i in range(many - 1):
        for k in range(round_):
            q = [i * round_ + k, i * round_ + (k + 1) % round_, (i + 1) * round_ + (k + 1) % round_, (i + 1) * round_ + k]
            g += [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]
    g += [[(many - 1) * round_ + k, (many - 1) * round_ + (k + 1) % round_, len(top) - 1] for k in range(round_)]
    g = np.array(g)
    top = top[g].reshape(-1, 3)  # every splinter with hard edges
    g = np.arange(len(top)).reshape(-1, 3)
    own = np.repeat(np.clip(np.maximum(s, 0) * 1.5 - 0.25, 0, 1), round_)  # 0: the bark of the trunk, 1: that of the branch (limb.gdshader)
    return (p, uv, np.array(f), own), (top, np.stack([0.80 + top[:, 0] * 0.9, top[:, 2] * 2.1 + top[:, 1]], 1), g)


def whole(p, uv, f, own=None, flat=False):  # with normals that point outward, colors, and triangles as the engine turns them
    key = np.arange(len(p)) if flat else None
    n = normals(p, f, key)
    c = np.ones((len(p), 4))
    if own is not None:
        c[:, 0] = own
    return p, n, uv, c, f[:, [0, 2, 1]]


def outward(p, f, middle):  # the triangles turned so that they look away from the line of the middle
    c = np.cross(p[f[:, 1]] - p[f[:, 0]], p[f[:, 2]] - p[f[:, 0]])
    return f if ((p[f].mean(1) - middle(p[f].mean(1))) * c).sum() > 0 else f[:, ::-1]


def place(tree, cell, which, degrees):  # -> turn and place of the branch, the eyes before it; all as seen from the foot of the tree
    import igl
    import pull

    q = json.loads((GAME / "assets/tree/back0.json").read_text())["cells"][cell]
    raw = np.frombuffer((GAME / "assets/tree/back0.bin").read_bytes(), "<f4", 16, q["at"] + which * 64)
    t = json.loads((LAND / "things.json").read_text())["tree"]
    grows = tree.turn @ ((raw[[3, 7, 11]] + q["mid"]) * [1, t["tall"], 1] * t["size"])
    a = np.radians(degrees)
    r, e = pull.stance(np.array([np.cos(a), 0, np.sin(a)]))
    s = np.arange(0, 0.6, 0.005)
    in_ = np.abs(igl.fast_winding_number(tree.v, tree.f, grows + r[:, 1] * s[:, None])) > 0.5
    bark = grows + r[:, 1] * s[in_].max(initial=0.0)
    at = bark + r[:, 1] * 0.035 - r @ (BASE + [0, LOW, 0])
    return (r, at), at + r @ e, bark


def leaves(
    ends, turn, seed
):  # sprays of the tree itself (spray0.bin, spray1.bin: they lie along x, y is up), at the ends of the twigs. Rows as the engine wants them, and which spray
    r = np.random.default_rng(seed)
    out = []
    for p, way, deep in ends:
        way = turn @ way + np.array([0, -0.10, 0]) + r.normal(size=3) * 0.28
        x = unit(way * [1, 0.7, 1])
        z = unit(np.cross(x, [0, 1, 0]) + r.normal(size=3) * 0.18)
        y = unit(np.cross(z, x))
        z = np.cross(x, y)
        b = turn.T @ np.stack([x, y, z], 1) * r.uniform(0.50, 0.66)
        out.append(
            [
                int(r.random() < 0.3),
                *np.c_[b, p].ravel().round(4).tolist(),
                0.0,
                0.75,
                0.0,
                round(2 * int(r.integers(1, 7)) + r.uniform(0.9, 1.5), 2),
            ]
        )
    return out


def main():
    tree = Tree()
    blob, about = bytearray(), []

    def put(name, by):
        out = []
        for surface, (v, n, uv, c, f) in by.items():
            out.append({"surface": surface, "at": len(blob), "points": len(v), "corners": int(f.size)})
            c8 = np.clip(c * 255 + 0.5, 0, 255).astype("u1")
            for x, kind in ((v, "<f4"), (n, "<f4"), (uv, "<f4"), (c8, "u1"), (f, "<i4")):
                blob.extend(np.ascontiguousarray(x).astype(kind).tobytes())
        return out

    for i, (cell, which, degrees) in enumerate(SHOOTS):
        at, eyes, bark = place(tree, cell, which, degrees)
        skin, top = stump(tree, at, 31 + i)
        skin = skin[0], skin[1], outward(skin[0], skin[2], lambda q: q * [0, 1, 0] + BASE), skin[3]
        top = top[0], top[1], top[2] if normals(top[0], top[2], np.arange(len(top[0])))[:, 1].sum() > 0 else top[2][:, ::-1]
        tw, ends = twigs(50 + i)
        tw = tw[0], tw[1], tw[2] if inside_out(tw) > 0 else tw[2][:, ::-1]
        back = tree.turn.T  # as the tree stands in its own frame, in metres
        about.append(
            {
                "instead": [cell, which],
                "at": (back @ at[1]).round(4).tolist(),
                "turn": np.round(back @ at[0], 5).T.tolist(),
                "stump": put("stump", {BARK: whole(*skin), FRESH: whole(*top[:3], flat=True)}),
                "twigs": put("twigs", {BARK: whole(*tw)}),
                "leaves": leaves(ends, at[0], 70 + i),
            }
        )
        low = at[0] @ [0, END, 0] + at[1]
        print(
            f"shoot {cell}.{which}: grows {bark[1] - tree.ground(bark):.2f} m over the ground, its end {low[1] - tree.ground(low):.2f} m, eyes {eyes[1] - tree.ground(eyes):.2f} m at {(eyes + tree.at).round(2).tolist()}, {len(ends)} sprays, triangles {len(skin[2])} + {len(top[2])} + {len(tw[2])}"
        )
    (GAME / "assets/tree/shoot.bin").write_bytes(blob)
    (GAME / "assets/tree/shoot.json").write_text(json.dumps(about, indent=1) + "\n", newline="\n")
    print(f"{len(blob) / 1e6:.2f} MB")


def inside_out(m):  # more than 0: the triangles look outward (six times the volume)
    p, _, f = m
    c = p.mean(0)
    return (np.cross(p[f[:, 0]] - c, p[f[:, 1]] - c) * (p[f[:, 2]] - c)).sum()


if __name__ == "__main__":
    main()
