"""What grows on the island of Wrath and nowhere else: two trees and five plants, two of them magical. Writes game/data/flora.json (trees) and flora.bin (plants) for game/flora.gd.
Everything that grows here has been bent by the shout: it leans away from the shard (local +x)."""

import json, struct, sys
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage, spatial

sys.path.insert(0, str(Path(__file__).parent))
from noise import fbm, smooth
from ground import FINE, N, OUT
import inside as I
import village

FILES = [
    "cushion_a",
    "cushion_b",
    "cushion_c",
    "sword_a",
    "sword_b",
    "sword_c",
    "stonebearer_a",
    "stonebearer_b",
    "stonebearer_c",
    "heartcup_a",
    "heartcup_b",
    "heartcup_c",
    "creeper_hang_a",
    "creeper_hang_b",
]
STONE = ["stonebearer_a", "stonebearer_b", "stonebearer_c"]
CUP = ["heartcup_a", "heartcup_b", "heartcup_c"]
WIDE = dict(cushion=0.34, sword=0.45, stonebearer=0.55, heartcup=0.66)  # how far a plant of size 1 reaches near the ground
I_FLORA = Path(__file__).resolve().parent.parent / "game/assets/flora"
H = np.fromfile(OUT / "fine_height.f32", np.float32).reshape(N, N)
SOFT = ndimage.gaussian_filter(np.maximum(H, -40), 1.2)
GZ, GX = np.gradient(SOFT)
M = dict(np.load(OUT / "isle.npz"))
X, Z = np.meshgrid(I.X0 + np.arange(I.NX, dtype=np.float32), I.Z0 + np.arange(I.NZ, dtype=np.float32))
BARE = np.maximum((M["rocky"] > 0.4) & (M["way"] > 1.5), M["full"])
CLEAR = ndimage.distance_transform_edt(~BARE & (M["rim"] > 5)).astype(np.float32)  # metres to rock or to the edge
HIDDEN = M["full"]  # rock just under the earth: there the light of a plant would lie crooked on the ground
BURIED = ndimage.distance_transform_edt(~HIDDEN).astype(np.float32)
WALKED = village.trodden(X, Z)
YARD = I.yard(X, Z)[0]
HEART = np.hypot(X - I.MOUNT[0], Z - I.MOUNT[1])
WET = fbm(X, Z, 95, 921, 3)  # where more grows, and where less
r = np.random.default_rng(77)


def look(a, x, z):  # a map of the island
    return a[np.clip(np.round(z - I.Z0).astype(int), 0, I.NZ - 1), np.clip(np.round(x - I.X0).astype(int), 0, I.NX - 1)]


def high(a, x, z):  # a map of the whole land, between its points
    return ndimage.map_coordinates(a, [z - FINE["z"], x - FINE["x"]], order=1)


def spread(can, apart, n=60000):  # places at least so far apart; can: how readily something grows, 0 to 1
    p = np.stack([I.X0 + r.uniform(5, I.NX - 6, n), I.Z0 + r.uniform(5, I.NZ - 6, n)], 1)
    p = p[r.random(n) < look(can, p[:, 0], p[:, 1])]
    out, near = [], {}
    for x, z in p:
        a, b = int(x // apart), int(z // apart)
        if all((x - u) ** 2 + (z - v) ** 2 > apart**2 for i in (-1, 0, 1) for j in (-1, 0, 1) for u, v in near.get((a + i, b + j), ())):
            near.setdefault((a, b), []).append((x, z))
            out.append((x, z))
    return np.array(out)


def lee(x, z):  # the turn that points local +x away from the heart
    return np.arctan2(-(z - I.MOUNT[1]), x - I.MOUNT[0])


def roots(piece):  # x, z of everything of a tree that lies on the ground or close over it
    b = open(I_FLORA / f"wrath_{piece}.glb", "rb").read()
    n = struct.unpack("<I", b[12:16])[0]
    g = json.loads(b[20 : 20 + n])
    mesh = g["meshes"][next(q["mesh"] for q in g["nodes"] if q.get("name") == "lod1")]
    out = []
    for q in mesh["primitives"]:
        a = g["accessors"][q["attributes"]["POSITION"]]
        v = g["bufferViews"][a["bufferView"]]
        at = 28 + n + v.get("byteOffset", 0) + a.get("byteOffset", 0)
        step = v.get("byteStride", 12)
        raw = np.frombuffer(b, np.uint8, (a["count"] - 1) * step + 12, at)
        out.append(np.lib.stride_tricks.as_strided(raw, (a["count"], 12), (step, 1)).copy().view("<f4"))
    p = np.concatenate(out)
    return p[(p[:, 1] > -0.3) & (p[:, 1] < 0.9)][:, [0, 2]]


def rooted(stand):  # the same for all trees that stand: no plant may grow through a root
    all_ = {}
    out = []
    for t in stand:
        if t["piece"] not in all_:
            all_[t["piece"]] = roots(t["piece"])
        p = all_[t["piece"]] * t["size"]
        c, s = np.cos(t["turn"]), np.sin(t["turn"])
        out.append(np.stack([t["at"][0] + p[:, 0] * c + p[:, 1] * s, t["at"][2] - p[:, 0] * s + p[:, 1] * c], 1))
    return spatial.cKDTree(np.concatenate(out))


STEEP = np.hypot(GX, GZ)[int(I.Z0 - FINE["z"]) :, int(I.X0 - FINE["x"]) :][: I.NZ, : I.NX]


def trees():
    open_ = (CLEAR > 4.5) & (M["way"] > 4.0) & (WALKED < 0.05) & (STEEP < 0.42) & (YARD > 5)
    plain = open_ & (HEART > 330) & (M["rim"] > 9)
    slope = open_ & (HEART <= 330) & (HEART > 45)
    out = []
    for can, apart, struck in ((plain * smooth(-0.35, 0.25, WET), 74.0, 0.22), (slope * 0.6, 48.0, 0.30)):
        for x, z in spread(can, apart, 24000):
            alone = r.random() < struck
            for k in range(1 if alone else int(r.integers(1, 4))):
                a, far = r.uniform(0, 6.28), r.uniform(9.5, 15) if k else 0
                px, pz = x + far * np.cos(a), z + far * np.sin(a)
                if not look(open_, px, pz) or any((px - t["at"][0]) ** 2 + (pz - t["at"][2]) ** 2 < 81 for t in out):
                    continue
                dead = alone or (k == 2 and r.random() < 0.4)
                kind = ("tree_struck_" if dead else "tree_flag_") + "abc"[int(r.integers(3))]
                turn = r.uniform(0, 6.28) if dead else lee(px, pz) + np.radians(r.uniform(-20, 20))
                size = r.uniform(0.88, 1.08) if dead else r.uniform(0.85, 1.12)
                y = min(high(H, np.array([px + u]), np.array([pz + v]))[0] for u, v in ((0, 0), (0.7, 0), (-0.7, 0), (0, 0.7), (0, -0.7)))
                out.append(
                    dict(
                        piece=kind,
                        at=[round(float(v), 2) for v in (px, y - 0.05, pz)],
                        turn=round(float(turn), 3),
                        size=round(float(size), 3),
                    )
                )
    return out


def put(x, z, turn, size, tilt):  # rows of numbers as the engine wants them for many of the same
    n = np.stack([-high(GX, x, z) * tilt, np.ones(len(x)), -high(GZ, x, z) * tilt], 1)
    n /= np.linalg.norm(n, axis=1)[:, None]
    a = np.stack([np.cos(turn), np.zeros(len(x)), -np.sin(turn)], 1)
    a -= n * (a * n).sum(1)[:, None]
    a /= np.linalg.norm(a, axis=1)[:, None]
    b = np.cross(a, n)
    s = size[:, None]
    p = np.stack([x, high(H, x, z) - 0.01, z], 1)
    return np.stack([a * s, n * s, b * s, p], 2).reshape(-1, 12).astype(np.float32)


def plants(stand):
    got = {f: [] for f in FILES}
    free = (CLEAR > 0.9) & (WALKED < 0.12) & (M["way"] > -1.5) & (HEART > I.R_TOP + 1)
    deep = free & (BURIED > 1.8)
    root = rooted(stand)
    way = smooth(-1.5, 2.5, M["way"])

    def group(can, apart, many, wide, files, share, size, tilt, turned=None):
        c = spread(can, apart)
        k = r.integers(many[0], many[1] + 1, len(c))
        p = np.repeat(c, k, 0) + r.normal(0, wide, (k.sum(), 2))
        ok = look(deep if files[0] in STONE + CUP else free, p[:, 0], p[:, 1])
        p = p[ok]
        kind = r.choice(len(files), len(p), p=np.array(share) / sum(share))
        turn = r.uniform(0, 6.28, len(p)) if turned is None else lee(p[:, 0], p[:, 1]) + np.radians(r.uniform(-turned, turned, len(p)))
        big = r.uniform(*size, len(p))
        free_ = root.query(p)[0] > WIDE[files[0].split("_")[0]] * big + 0.08
        t = put(p[:, 0], p[:, 1], turn, big, tilt)
        for i, f in enumerate(files):
            got[f].append(t[(kind == i) & free_])

    def stand_(files, x, z, size, turned=None):  # one plant where it is meant to stand
        f = files[int(r.integers(len(files)))]
        turn = r.uniform(0, 6.28) if turned is None else float(lee(x, z)) + np.radians(r.uniform(-turned, turned))
        one = lambda v: np.array([v], float)
        got[f].append(put(one(x), one(z), one(turn), one(size), 0.3 if files is STONE else 0.6))

    # The two that carry light lead up the mountain, but nobody may notice that somebody has put them there. So there are no rows, no pairs and no equal steps:
    # they grow in loose groups of unequal size, with gaps, on both sides and at any distance. Only on the whole there are more of them near the way than in the
    # wild, and more towards the heart. From one light one can nearly always see the next.
    x, z, y, half = I.UP.T
    to = np.stack([np.gradient(z), -np.gradient(x)], 1)
    to /= np.linalg.norm(to, axis=1)[:, None]
    out_ = np.sign((to * np.stack([x - I.MOUNT[0], z - I.MOUNT[1]], 1)).sum(1))[:, None]
    to = to * out_  # away from the mountain
    climb = int(np.argmax(y > 17))
    ahead = np.stack([np.gradient(x), np.gradient(z)], 1)
    ahead = ndimage.gaussian_filter1d(ahead / np.linalg.norm(ahead, axis=1)[:, None], 6, axis=0)
    bend = np.linalg.norm(np.gradient(ahead, axis=0), axis=1)
    lights = {}  # square of 2 m -> x, z, reach of every plant that carries light

    def grow(files, px, pz, size, turned=None, apart=0.72):  # one plant, if there is room for it
        wide = WIDE[files[0].split("_")[0]] * size
        if not look(deep, px, pz) or root.query((px, pz))[0] < wide + 0.12:
            return False
        i, j = int(px // 2), int(pz // 2)
        beside = [q for a in (-1, 0, 1) for b in (-1, 0, 1) for q in lights.get((i + a, j + b), ())]
        if any((px - a) ** 2 + (pz - b) ** 2 < (apart * (wide + w)) ** 2 for a, b, w in beside):
            return False
        lights.setdefault((i, j), []).append((px, pz, wide))
        stand_(files, px, pz, size, turned)
        return True

    # STONEBEARERS bow away from the heart, all of them. One sees them from afar, best where the way bends: there one looks straight at them
    def few(px, pz, size):
        done = grow(STONE, px, pz, size, 38)
        for _ in range(int(r.choice([0, 1, 2], p=[0.55, 0.30, 0.15])) if done else 0):
            a, d = r.uniform(0, 6.28), r.uniform(0.9, 3.2)
            grow(STONE, px + d * np.cos(a), pz + d * np.sin(a), size * r.uniform(0.5, 0.85), 38)
        return done

    m = r.uniform(18, 40)
    while m < len(x) - 14:
        part = m / len(x)
        lo, hi = int(max(m - 9, 0)), int(min(m + 9, len(x)))
        k = lo + int(np.argmax(bend[lo:hi] * r.uniform(0.5, 1.0, hi - lo)))
        for _ in range(10):
            side = 1 if r.random() < (0.70 if m > climb else 0.5) else -1
            off = min(0.8 + r.gamma(1.7, 1.7), 9.0)
            if few(*(np.array([x[k], z[k]]) + side * to[k] * (half[k] + off)), r.uniform(0.70, 1.10) + 0.25 * part):
                break
            k = int(np.clip(k + r.integers(-6, 7), 0, len(x) - 1))
        m += (52 if m < climb else 36 - 16 * smooth(0.40, 1.0, part)) * r.uniform(0.45, 1.6)
    wild = deep & (M["way"] > 10) & (M["way"] < 90) & (CLEAR > 1.5) & (STEEP < 0.6)
    for px, pz in spread(wild * np.exp(-M["way"] / 30) * 0.012, 46.0):
        few(px, pz, r.uniform(0.6, 1.0))

    # HEARTCUPS drink the light that runs in the rock: they grow where rock and earth meet, in patches with bare stretches between them. In the dark under
    # the rock they have it for themselves: there are more of them, they shine more strongly (magic.gdshaderinc), and one finds the way through by them
    up_ = I._up.query(np.stack([X.ravel(), Z.ravel()], 1), workers=-1)[1].reshape(X.shape)
    part = np.clip((up_ - climb) / (len(x) - climb), 0, 1)
    dark = ndimage.gaussian_filter(((M["roof"] > M["earth"] + 3) & (M["way"] < 6)).astype(np.float32), 1.5)
    patch = smooth(-0.05, 0.40, fbm(X, Z, 23, 931, 2))
    foot = deep * (CLEAR > 0.9) * np.exp(-np.clip(CLEAR - 0.9, 0, None) / 1.5)
    near_ = np.exp(-np.clip(M["way"], 0, None) / 14.0) * (up_ > climb) * (0.35 + 0.65 * part)
    can = foot * np.clip(patch * (0.10 + 0.90 * near_) + dark * (0.35 + 0.65 * patch), 0, 1)
    for px, pz in spread(can, 7.5, 1600000):
        if r.random() < 0.22:  # a stretch without any
            continue
        dim = look(dark, px, pz)
        many = int(np.clip(r.lognormal(1.05 + 0.45 * dim, 0.75), 1, 13))
        big = r.uniform(0.80, 1.15) + 0.15 * look(part, px, pz)
        there = 0
        for _ in range(many * 7):  # the oldest first, the young ones round it, smaller and smaller outwards
            a, d = r.uniform(0, 6.28), abs(r.normal(0, 0.45 + 0.24 * many)) if there else 0.0
            size = big * (1 if there == 0 else np.clip(0.95 - 0.16 * d, 0.38, 1) * r.uniform(0.55, 1.0))
            there += grow(CUP, px + d * np.cos(a), pz + d * np.sin(a), size, None, 0.5)
            if there == many:
                break
    for t in stand:  # and where lightning has gone into the ground: between the roots of some struck trees, on one side
        if t["piece"].startswith("tree_struck") and r.random() < 0.55:
            a0 = r.uniform(0, 6.28)
            for _ in range(int(r.integers(2, 6))):
                a, d = a0 + r.normal(0, 0.7), r.uniform(1.4, 4.4)
                grow(CUP, t["at"][0] + d * np.cos(a), t["at"][2] + d * np.sin(a), r.uniform(0.5, 1.05))

    # SWORDS hold the edges: a belt along the rim of the island and on the shoulders over the drop, single groups beside the ruins of the plain
    edge = free * smooth(46.0, 16.0, M["rim"]) * smooth(5.0, 9.0, M["rim"])
    shoulder = free * (HEART < 330) * smooth(2.0, 4.0, M["way"]) * smooth(16.0, 6.0, M["way"]) * (CLEAR > 2.0) * 0.5
    group(np.clip(edge + shoulder, 0, 1) * (STEEP < 0.6), 19.0, (3, 6), 1.5, ["sword_a", "sword_b", "sword_c"], [1, 2, 1], (0.7, 1.2), 0.4)
    dry = free * smooth(0.15, 0.55, WET) * (STEEP < 0.4) * (HEART > 330)
    group(dry * way, 58.0, (4, 8), 2.4, ["sword_a", "sword_b", "sword_c"], [1, 2, 1], (0.7, 1.2), 0.4)
    # CUSHIONS fill the joints: only against rock, close together, where the wind does not reach
    snug = free * (CLEAR < 2.6) * (STEEP < 0.9)
    group(snug * 0.8 * (STEEP < 0.6), 14.0, (4, 9), 0.6, ["cushion_a", "cushion_b", "cushion_c"], [1, 1, 1], (0.6, 1.35), 0.0)
    # over the walls of the terraces: the edge there is known to a hand's breadth
    for name, frame, p, x, z, turn in village.placed():
        if not p["piece"].startswith("terrace_wall") or frame[3] is None:
            continue
        for u in np.arange(-2.2, 2.3, 1.1):
            if r.random() > 0.24:
                continue
            c, s = np.cos(turn), np.sin(turn)
            v = 0.36 if p["piece"].endswith("wall") else 0.40
            px, pz = x + u * c + v * s, z - u * s + v * c
            a, k = turn - np.pi / 2 + r.uniform(-0.15, 0.15), r.uniform(0.8, 1.25)
            m = np.array(
                [[np.cos(a) * k, 0, np.sin(a) * k, px], [0, k, 0, frame[3] + p["at"][1] + 2.21], [-np.sin(a) * k, 0, np.cos(a) * k, pz]],
                np.float32,
            )
            got["creeper_hang_a" if r.random() < 0.5 else "creeper_hang_b"].append(m.reshape(1, 12))
    return {f: np.concatenate(v) if v else np.zeros((0, 12), np.float32) for f, v in got.items()}


def glow(
    all_,
):  # the light of the plants on the rock round them (crag.gdshaderinc): how much of it there is over every second metre of the land
    n = N // 2
    g = np.zeros((n, n), np.float32)
    for name, much in [(f, 1.0) for f in CUP] + [(f, 0.8) for f in STONE]:
        t = all_[name]
        size = np.linalg.norm(t[:, [1, 5, 9]], axis=1)
        i, j = ((t[:, 3] - FINE["x"]) / 2).astype(int), ((t[:, 11] - FINE["z"]) / 2).astype(int)
        np.add.at(g, (j, i), much * size**2)
    g = 9.0 * ndimage.gaussian_filter(g, 0.9) + 14.0 * ndimage.gaussian_filter(g, 1.9)
    g = 1 - np.exp(-0.30 * g)  # many together do not get brighter without end
    Image.fromarray((np.clip(g, 0, 1) * 255 + 0.5).astype(np.uint8)).save(OUT / "plant_glow.png")


def main():
    stand = trees()
    json.dump(dict(trees=stand), open(OUT / "flora.json", "w"))
    all_ = plants(stand)
    with open(OUT / "flora.bin", "wb") as f:
        f.write(np.int32(len(FILES)).tobytes())
        for name in FILES:
            f.write(name.encode().ljust(16, b"\0") + np.int32(len(all_[name])).tobytes() + all_[name].tobytes())
    glow(all_)
    print(len(stand), "trees,", {k: len(v) for k, v in all_.items()})


if __name__ == "__main__":
    main()
