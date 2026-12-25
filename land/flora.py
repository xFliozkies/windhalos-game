"""What grows on the island of Wrath and nowhere else: two trees and five plants, two of them magical. Writes game/data/flora.json (trees) and flora.bin (plants) for game/flora.gd.
Everything that grows here has been bent by the shout: it leans away from the shard (local +x)."""

import json, sys
from pathlib import Path
import numpy as np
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
    trunk = spatial.cKDTree(np.array([(t["at"][0], t["at"][2]) for t in stand]))
    way = smooth(-1.5, 2.5, M["way"])

    def group(can, apart, many, wide, files, share, size, tilt, turned=None):
        c = spread(can, apart)
        k = r.integers(many[0], many[1] + 1, len(c))
        p = np.repeat(c, k, 0) + r.normal(0, wide, (k.sum(), 2))
        ok = look(deep if files[0] in STONE + CUP else free, p[:, 0], p[:, 1]) & (trunk.query(p)[0] > 1.6)
        p = p[ok]
        kind = r.choice(len(files), len(p), p=np.array(share) / sum(share))
        turn = r.uniform(0, 6.28, len(p)) if turned is None else lee(p[:, 0], p[:, 1]) + np.radians(r.uniform(-turned, turned, len(p)))
        t = put(p[:, 0], p[:, 1], turn, r.uniform(*size, len(p)), tilt)
        for i, f in enumerate(files):
            got[f].append(t[kind == i])

    def stand_(files, x, z, size, turned=None):  # one plant where it is meant to stand
        f = files[int(r.integers(len(files)))]
        turn = r.uniform(0, 6.28) if turned is None else float(lee(x, z)) + np.radians(r.uniform(-turned, turned))
        one = lambda v: np.array([v], float)
        got[f].append(put(one(x), one(z), one(turn), one(size), 0.3 if files is STONE else 0.6))

    # Nothing here is strewn at random. Every plant has its place, and whoever knows it can read the land by it:
    # STONEBEARERS are the lamps of the way. They stand at its open side, where one could fall, and in pairs where a place begins or ends. The nearer to
    # the heart, the closer together and the larger. All bow away from the heart: so they also say where it is.
    x, z, y, half = I.UP.T
    s = np.arange(len(x), dtype=float)
    to = np.stack([np.gradient(z), -np.gradient(x)], 1)
    to /= np.linalg.norm(to, axis=1)[:, None]
    out_ = np.sign((to * np.stack([x - I.MOUNT[0], z - I.MOUNT[1]], 1)).sum(1))[:, None]
    to = to * out_  # away from the mountain
    doors = [m + side * (I.GROUNDS[k][1] + 5) for k, m in enumerate(I._at) for side in (-1, 1)] + [int(np.argmax(y > 17))]
    stood = []

    def lamp(m, side, size):  # near metre m of the way, on this side of it
        for dm in (0, 2, -2, 4, -4, 7, -7):
            for off in (1.0, 1.7, 0.4, 2.6, 3.6):
                k = int(np.clip(m + dm, 0, len(x) - 1))
                px, pz = np.array([x[k], z[k]]) + to[k] * side * (half[k] + off)
                if look(deep, px, pz) and trunk.query((px, pz))[0] > 1.6 and all((px - a) ** 2 + (pz - b) ** 2 > 36 for a, b in stood):
                    stood.append((px, pz))
                    stand_(STONE, px, pz, size * r.uniform(0.95, 1.1), 30)
                    if r.random() < 0.45:  # a young one beside it
                        a = r.uniform(0, 6.28)
                        qx, qz = px + 0.9 * np.cos(a), pz + 0.9 * np.sin(a)
                        if look(deep, qx, qz):
                            stand_(STONE, qx, qz, size * 0.62, 30)
                    return True
        return False

    for m in doors:
        size = 0.95 + 0.3 * m / len(s)
        lamp(m, 1, size)
        lamp(m, -1, size)
    m, n = 20.0, 0
    while m < len(s) - 12:
        part = m / len(s)
        climbs = y[int(m)] > 17
        side = 1 if climbs else (1 if n % 2 else -1)  # on the plain on both sides in turn, on the mountain at the open side
        if not lamp(m, side, 0.85 + 0.4 * part):
            lamp(m, -side, 0.85 + 0.4 * part)
        m += (46 if not climbs else 25 - 13 * smooth(0.40, 1.0, part)) * r.uniform(0.85, 1.15)
        n += 1

    # HEARTCUPS drink the light that runs in the rock. They crowd at the foot of the walls: on the way up at its inner side, more and more of them towards
    # the heart; round every struck tree, where lightning has gone into the ground; and in the lee of the great rocks on the plain
    def ring(cx, cz, many, near_, far, size, can=deep):
        for _ in range(many):
            for _ in range(12):
                a, d = r.uniform(0, 6.28), r.uniform(near_, far)
                px, pz = cx + d * np.cos(a), cz + d * np.sin(a)
                if look(can, px, pz) and trunk.query((px, pz))[0] > 0.95:
                    stand_(CUP, px, pz, r.uniform(*size))
                    break

    m = 0.0
    climb = int(np.argmax(y > 17))
    foot = deep & (CLEAR > 0.9) & (CLEAR < 4.2)
    m = float(climb)
    while m < len(s) - 14:
        k, part = int(m), (m - climb) / (len(s) - climb)
        dark = look(M["roof"], x[k], z[k]) > y[k] + 3  # under a roof of rock they line both sides
        for side in (-1, 1) if dark else (-1,):
            for off in (-2.2, -1.2, -0.3, 0.6, 1.6, 2.8, 4.2, 6.0, 8.0):  # the first place at the foot of the wall
                px, pz = np.array([x[k], z[k]]) + side * to[k] * (half[k] + off)
                if look(foot, px, pz):
                    ring(px, pz, int(r.integers(3, 6 + int(4 * part))), 0.0, 1.8, (0.65, 1.15 + 0.2 * part), foot)
                    break
        m += (9 if dark else 16 - 7 * part) * r.uniform(0.75, 1.25)
    for t in stand:
        if t["piece"].startswith("tree_struck"):
            ring(t["at"][0], t["at"][2], int(r.integers(4, 9)), 1.0, 2.9, (0.55, 1.15))
    lee_ = deep & (CLEAR > 1.2) & (CLEAR < 3.4) & (M["way"] > 12) & (HEART > 200)
    for px, pz in spread(lee_ * 0.5, 46.0):
        ring(px, pz, int(r.integers(3, 8)), 0.0, 2.0, (0.6, 1.25))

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


def main():
    stand = trees()
    json.dump(dict(trees=stand), open(OUT / "flora.json", "w"))
    all_ = plants(stand)
    with open(OUT / "flora.bin", "wb") as f:
        f.write(np.int32(len(FILES)).tobytes())
        for name in FILES:
            f.write(name.encode().ljust(16, b"\0") + np.int32(len(all_[name])).tobytes() + all_[name].tobytes())
    print(len(stand), "trees,", {k: len(v) for k, v in all_.items()})


if __name__ == "__main__":
    main()
