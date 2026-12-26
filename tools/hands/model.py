"""The hands before the player's own eyes, as mathematics: skeleton, skin and how they move. The game does the same sums (game/figure/gestures.gd).
Everything is worked out from the hand of the figure itself: where its joints lie, which way they bend, which bone carries which point.
The seals were found and approved when it still wore a glove, 1 mm thicker: the axis of the thumb and the finger tips stay those of that time (hand_rig.json).
Frame of a hand: metres, wrist at 0, -z along the middle finger, y out of the back of the hand, x to the little finger (right hand; the left is its mirror)."""

import json
import struct
from pathlib import Path

import numpy as np

GAME = Path(__file__).resolve().parents[2] / "game"
FINGERS = ["thumb", "index", "middle", "ring", "pinky"]
NAMES = ["fore", "hand", "thumb1", "thumb2", "thumb3", "index1", "index2", "index3", "middle1", "middle2", "middle3"]
NAMES += ["ring0", "ring1", "ring2", "ring3", "pinky0", "pinky1", "pinky2", "pinky3"]
PARENT = [-1, 0, 1, 2, 3, 1, 5, 6, 1, 8, 9, 1, 11, 12, 13, 1, 15, 16, 17]
FIRST = [2, 5, 8, 12, 16]
# A skin that follows two bones loses its volume in a sharp bend. So every joint has one bone more, turned half as far: the bend is shared by two gentle ones.
HALF = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 12, 13, 14, 16, 17, 18]
COUNT = 19 + len(HALF)
# Curled fingers do not stay parallel: their tips draw together toward the ball of the thumb. Degrees by which the bend leans to the thumb
LEANS = {"index": -3.0, "middle": 2.0, "ring": 7.0, "pinky": 12.0}
THEIRS = {"thumb": ["ThumbMetacarpal", "ThumbProximal", "ThumbDistal"]}
for _f, _n in (("index", "Index"), ("middle", "Middle"), ("ring", "Ring"), ("pinky", "Little")):
    THEIRS[_f] = [_n + p for p in ("Proximal", "Intermediate", "Distal")]


def unit(v):
    return v / np.linalg.norm(v, axis=-1, keepdims=True)


def turn(axis, deg):  # the turn about an axis
    x, y, z = unit(np.asarray(axis, float))
    a = np.radians(deg)
    k = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]])
    return np.eye(3) + np.sin(a) * k + (1 - np.cos(a)) * k @ k


def swing(a, b):  # the smallest turn that brings a to b
    a, b = unit(a), unit(b)
    c, d = np.cross(a, b), a @ b
    k = np.array([[0, -c[2], c[1]], [c[2], 0, -c[0]], [-c[1], c[0], 0]])
    return np.eye(3) + k + k @ k / (1 + d)


def half(r):  # half of a turn
    a = np.arccos(np.clip((np.trace(r) - 1) / 2, -1, 1))
    if a < 1e-6:
        return np.eye(3)
    ax = np.array([r[2, 1] - r[1, 2], r[0, 2] - r[2, 0], r[1, 0] - r[0, 1]])
    return turn(ax, np.degrees(a) / 2)


def frame(wrist, middle, little, index):
    z = -unit(middle - wrist)
    x = little - index
    x = unit(x - z * float(x @ z))
    return np.stack([x, np.cross(z, x), z], 1)


def soft(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


class Glb:
    def __init__(self, path):
        b = Path(path).read_bytes()
        n = struct.unpack("<I", b[12:16])[0]
        self.j, self.b = json.loads(b[20 : 20 + n]), b[28 + n :]

    def read(self, i):
        a = self.j["accessors"][i]
        v = self.j["bufferViews"][a["bufferView"]]
        t = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}[a["componentType"]]
        c = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}[a["type"]]
        start, step = v.get("byteOffset", 0) + a.get("byteOffset", 0), v.get("byteStride", 0) or c * np.dtype(t).itemsize
        raw = np.lib.stride_tricks.as_strided(
            np.frombuffer(self.b, np.uint8, offset=start), (a["count"], c * np.dtype(t).itemsize), (step, 1)
        )
        r = np.frombuffer(raw.tobytes(), t).reshape(a["count"], c)
        return r / np.iinfo(t).max if a.get("normalized") else r

    def piece(self, name):
        n = next(x for x in self.j["nodes"] if x["name"] == name)
        s = self.j["skins"][n["skin"]]
        names = [self.j["nodes"][k]["name"] for k in s["joints"]]
        bind = np.linalg.inv(self.read(s["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1).astype(float))
        p = self.j["meshes"][n["mesh"]]["primitives"][0]
        a = {k: self.read(i) for k, i in p["attributes"].items()}
        w = np.zeros((len(a["POSITION"]), len(names)))
        for k in range(4):
            np.add.at(w, (np.arange(len(w)), a["JOINTS_0"][:, k]), a["WEIGHTS_0"][:, k])
        return a, self.read(p["indices"]).reshape(-1, 3).astype(int), names, w, dict(zip(names, bind))


# A wrist bends over two rows of small bones: metres before and behind the joint where the arc begins and ends. The same in game/figure/gestures.gd
ARC = 0.022


class Hand:
    """The right hand, made of the hand of one side (the left one is mirrored first)"""

    def __init__(self, glb: Glb, side: str):
        a, self.tris, names, w, bind = glb.piece("hand-" + side.lower())
        m = np.array([1.0, 1, 1]) if side == "Right" else np.array([-1.0, 1, 1])
        self.mirror = m
        if side == "Left":
            self.tris = self.tris[:, ::-1]
        at = {k[len(side) :]: b[:3, 3] * m for k, b in bind.items() if k.startswith(side)}
        way = {k[len(side) :]: b[:3, 1] * m for k, b in bind.items() if k.startswith(side)}
        self.old = {k[len(side) :]: w[:, i] for i, k in enumerate(names) if k.startswith(side)}
        g = frame(at["Hand"], at["MiddleProximal"], at["LittleProximal"], at["IndexProximal"])
        inside = lambda p: (p - at["Hand"]) @ g  # noqa: E731
        self.g, self.wrist = g, at["Hand"]
        self.uv, self.raw = a["TEXCOORD_0"], a
        self.v = inside(a["POSITION"] * m)
        j = {k: inside(p) for k, p in at.items()}
        d = {k: q @ g for k, q in way.items()}
        self.skeleton(j, d)
        self.carry()
        self.open()

    # ---- joints and axes, and the angles in which the hand was made
    def skeleton(self, j, d):
        self.heads = np.zeros((19, 3))
        self.bound = {i: np.eye(3) for i in range(19)}  # turn of each bone in the pose it was made in, against its parent
        self.axes, self.tips = {}, {}
        self.sewn = np.zeros((19, 3))  # places of the joints in the hand as it was made
        for f in FINGERS[1:]:
            k = FIRST[FINGERS.index(f)]
            p = [j[n] for n in THEIRS[f]]
            dirs = [unit(p[1] - p[0]), unit(p[2] - p[1]), unit(d[THEIRS[f][2]])]
            flex = np.array([-np.sin(np.radians(LEANS[f])), -np.cos(np.radians(LEANS[f])), 0])
            self.axes[f] = unit(np.cross([0, 0, -1.0], flex))
            l = [np.linalg.norm(p[1] - p[0]), np.linalg.norm(p[2] - p[1])]
            self.heads[k] = p[0]
            self.heads[k + 1] = p[0] + [0, 0, -l[0]]
            self.heads[k + 2] = self.heads[k + 1] + [0, 0, -l[1]]
            over = np.eye(3)
            for i in range(3):
                full = swing(np.array([0, 0, -1.0]), dirs[i])
                self.bound[k + i] = over.T @ full
                over = full
                self.sewn[k + i] = p[i]
        self.heads[11] = self.sewn[11] = np.array([0.010, -0.004, -0.030])
        self.heads[15] = self.sewn[15] = np.array([0.022, -0.006, -0.026])
        # The thumb. The first joint of the file lies half way up the bone; the real one is the saddle beside the wrist
        p = [j[n] for n in THEIRS["thumb"]]
        dirs = [unit(p[1] - p[0]), unit(p[2] - p[1]), unit(d["ThumbDistal"])]
        p[0] = p[1] - dirs[0] * 0.047
        self.sewn[2:5] = p
        self.heads[2] = p[0]
        self.thumb = dirs
        # at rest the thumb is straight along its own first bone
        self.heads[3] = p[0] + dirs[0] * 0.047
        self.heads[4] = self.heads[3] + dirs[0] * np.linalg.norm(p[2] - p[1])
        over = np.eye(3)
        for i, k in enumerate((2, 3, 4)):
            full = swing(dirs[0], dirs[i])
            self.bound[k] = over.T @ full
            over = full
        # a hinge lies across the thumb where it is widest: read from the skin round its last joint
        t = unit(p[2] - p[1])
        near = (self.old["ThumbDistal"] > 0.6) & (np.abs((self.v - p[2]) @ t - 0.012) < 0.008)
        q = self.v[near] - self.v[near].mean(0)
        q = q - np.outer(q @ t, t)
        wide = np.linalg.svd(q, full_matrices=False)[2][0]
        # bent, its tip goes across the palm
        if np.cross(wide, t) @ np.array([1.0, -0.3, 0]) < 0:
            wide = -wide
        wide = swing(t, dirs[0]) @ wide
        self.axes["thumb"] = unit(wide - dirs[0] * (wide @ dirs[0]))
        self.approved = json.loads((GAME / "figure/hand_rig.json").read_text())
        self.axes["thumb"] = np.array(self.approved["axes"]["thumb"])
        self.heads[0] = [0, 0, 0.25]
        self.fore = unit(j["Hand"] - j["LowerArm"])  # way of the forearm in the hand as it was made
        self.bound[1] = np.eye(3)

    # ---- which bone carries which point
    def carry(self):
        v, n = self.v, len(self.v)
        w = np.zeros((n, COUNT))
        own = {f: sum(self.old[k] for k in THEIRS[f]) for f in FINGERS}
        rays = np.stack([own[f] for f in FINGERS[1:]], 1)
        # points of the palm belong to the finger above them
        x = np.array([self.sewn[FIRST[i]][0] for i in range(1, 5)])
        i = np.clip(np.searchsorted(x, v[:, 0]) - 1, 0, 2)
        k = np.clip((v[:, 0] - x[i]) / (x[i + 1] - x[i]), 0, 1)
        palm = np.zeros((n, 4))
        palm[np.arange(n), i] = 1 - soft(0.2, 0.8, k)
        palm[np.arange(n), i + 1] += soft(0.2, 0.8, k)
        part = rays + palm * np.clip(1 - rays.sum(1), 0, 1)[:, None] ** 1.0
        part /= part.sum(1, keepdims=True)
        self.part = part

        def joint(out, u, parent, child):  # u from 0 to 1 over a joint: parent, half, child
            h = 19 + HALF.index(child)
            out[:, parent] += np.maximum(1 - 2 * u, 0)
            out[:, h] += 1 - np.abs(2 * u - 1)
            out[:, child] += np.maximum(2 * u - 1, 0)

        def chain(k, base, wide):  # shares of the bones of one finger, by how far along it a point lies
            left, out = np.ones(n), np.zeros((n, COUNT))
            before = base
            for q in range(3):
                p = self.sewn[k + q]
                a = unit(self.sewn[k + q] - (self.sewn[k + q - 1] if q else self.sewn[k] + unit(self.sewn[k] - self.sewn[k + 1]) * 0.03))
                b = unit((self.sewn[k + q + 1] - p) if q < 2 else self.last[k])
                u = np.clip(((v - p) @ unit(a + b) / wide[q] + 1) / 2, 0, 1)
                u = u * u * (3 - 2 * u)
                one = np.zeros((n, COUNT))
                joint(one, u, before, k + q)
                share = one.copy()
                share[:, k + q] = 0
                out += share * left[:, None]
                left = left * one[:, k + q]
                before = k + q
            out[:, before] += left
            return out

        self.last = {}
        for f in FINGERS[1:]:
            k = FIRST[FINGERS.index(f)]
            over = np.eye(3)
            for q in range(3):
                over = over @ self.bound[k + q]
            self.last[k] = over @ np.array([0, 0, -1.0])
        for c, f in enumerate(FINGERS[1:]):
            k = FIRST[c + 1]
            w += chain(k, PARENT[k], (0.015, 0.0095, 0.008)) * part[:, c : c + 1]
        # the bones inside the palm move only its outer part
        for b in (11, 15):
            s = soft(0.02, 0.075, -v[:, 2])
            w[:, 1] += w[:, b] * (1 - s)
            w[:, b] *= s
        # the thumb with its ball: near its first bone all, further in the palm less and less
        self.last[2] = self.thumb[2]
        a, b = self.sewn[2], self.sewn[3]
        t = np.clip((v - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1)
        far = np.linalg.norm(v - a - t[:, None] * (b - a), axis=1)
        ball = (1 - soft(0.014, 0.036, far)) * soft(-0.012, 0.022, (v - a) @ unit(b - a))
        ball = ball * (1 - soft(-0.022, 0.004, v[:, 0])) * (1 - rays.sum(1).clip(0, 1))
        mine = np.maximum(own["thumb"], ball)
        th = chain(2, 1, (0.020, 0.012, 0.0095))
        w = w * (1 - mine[:, None]) + th * mine[:, None]
        # the wrist
        u = np.clip((0.042 - v[:, 2]) / 0.072, 0, 1)
        u = u * u * (3 - 2 * u)
        one = np.zeros((n, COUNT))
        joint(one, u, 0, 1)
        part1 = one[:, 1:2].copy()
        one[:, 1] = 0
        w = w * part1 + one
        # even out over the net, so that no edge between two bones shows. Points at one place (seams of the picture) stay together
        key = np.unique(np.round(v * 2e4).astype(int), axis=0, return_inverse=True)[1].ravel()
        m = key.max() + 1
        e = np.concatenate([self.tris[:, [0, 1]], self.tris[:, [1, 2]], self.tris[:, [2, 0]]])
        e = key[np.concatenate([e, e[:, ::-1]])]
        e = np.unique(e[e[:, 0] != e[:, 1]], axis=0)
        many = np.bincount(e[:, 0], minlength=m)[:, None]
        one = np.zeros((m, COUNT))
        one[key] = w
        for _ in range(6):
            s = np.zeros_like(one)
            np.add.at(s, e[:, 0], one[e[:, 1]])
            one = 0.5 * one + 0.5 * s / np.maximum(many, 1)
        # the card takes eight bones for a point
        small = np.sort(one, axis=1)[:, -8][:, None]
        one = np.where((one >= small) & (one > 0.004), one, 0)
        self.w = (one / one.sum(1, keepdims=True))[key]
        self.key = key

    def place(
        self, turns, heads, wrist=None
    ):  # turns against the parent -> (turn, place) of every bone, helpers too. In the space of the hand
        r, p = np.zeros((COUNT, 3, 3)), np.zeros((COUNT, 3))
        r[1] = np.eye(3)
        r[0] = turns[0]
        p[0] = -r[0] @ (heads[1] - heads[0])
        for i in range(2, 19):
            q = PARENT[i]
            r[i] = r[q] @ turns[i]
            p[i] = p[q] + r[q] @ (heads[i] - heads[q])
        for n, i in enumerate(HALF):
            q = PARENT[i]
            r[19 + n] = r[q] @ half(r[q].T @ r[i])
            p[19 + n] = p[i]
        p[19] = p[1] + (r[1] @ [0, 0, -ARC] + r[0] @ [0, 0, ARC]) / 2  # the wrist bends in an arc, not at one point
        return r, p

    def open(self):  # back from the pose in which the hand was made to the straight hand
        turns = {i: self.bound[i] for i in range(19)}
        turns[0] = swing(np.array([0, 0, -1.0]), self.fore)
        r, p = self.place(turns, self.heads)
        rest = np.concatenate([self.heads, self.heads[HALF]])
        a = np.einsum("nb,bij->nij", self.w, r)
        b = self.w @ (p - np.einsum("bij,bj->bi", r, rest))
        self.sew = a
        self.v = np.linalg.solve(a, (self.v - b)[..., None])[..., 0]
        self.rest = rest
        for f in FINGERS:
            k = FIRST[FINGERS.index(f)] + 2
            d = unit(self.heads[k] - self.heads[k - 1])
            m = self.w[:, k] > 0.7
            self.tips[f] = self.heads[k] + d * ((self.v[m] - self.heads[k]) @ d).max()
            off = np.linalg.norm(self.tips[f] - self.approved["tips"][f])
            assert off < 0.004, f"{f}: {off * 1000:.1f} mm from the finger with which the seals were approved"
            self.tips[f] = np.array(self.approved["tips"][f])


def fingers(axes, thumb, at, cup):
    """angles -> turn of each bone against its parent. at: five times four degrees. Fingers: bend of the root, to the side (+ toward the little finger), middle joint, end joint.
    Thumb: away from the fingers in the plane of the palm, forward out of the palm, middle joint, end joint."""
    t = {11: turn([0, 0, 1], -cup * 0.45), 15: turn([0, 0, 1], -cup), 1: np.eye(3)}
    for n, f in enumerate(FINGERS):
        k, (a, b, c, d) = FIRST[n], at[n]
        ax = axes[f]
        if n:
            t[k] = turn([0, 1, 0], -b) @ turn(ax, a)
        else:  # whoever moves the thumb before the palm also rolls it, so that its pad looks at the fingers
            t[k] = turn([0, 1, 0], a) @ turn([0, 0, 1], b) @ turn(thumb, THUMB_ROLL * b)
        t[k + 1] = turn(ax, c)
        t[k + 2] = turn(ax, d)
    return t


THUMB_ROLL = 0.5


class Sleeve:
    """The end of the short sleeve and its cuff on the straight forearm, in the space of the hand. They move with the forearm only."""

    RING = 0.005  # metres from one ring of the solid rod to the next

    def __init__(self, glb: Glb, side: str, hand: Hand):
        self.shape(glb, side, hand)
        # for sums it is a solid rod: how far it reaches in each direction, ring by ring
        self.z0, self.dz, self.n = self.v[:, 2].min(), self.RING, 24
        k = int((self.v[:, 2].max() - self.z0) / self.dz) + 1
        self.reach = np.zeros((k, self.n))
        fine = np.concatenate([np.einsum("k,ikj->ij", b, self.v[self.tris]) for b in self.shares()])
        i, j = self.cell(fine)
        np.maximum.at(self.reach, (i.clip(0, k - 1), j), np.hypot(fine[:, 0], fine[:, 1]))

    def shape(self, glb, side, hand):
        self.fore = hand.g @ swing(np.array([0, 0, -1.0]), hand.fore)
        self.parts = []  # coat, cuff: places, triangles, which points of the figure's piece, that piece
        for name in ("coat", "cuff-" + side.lower()):
            a, t, names, w, _ = glb.piece(name)
            if name == "coat":
                on = w[:, [i for i, n in enumerate(names) if n in (side + "LowerArm", side + "LowerArmTwist", side + "Hand")]].sum(1)
                t = t[(on[t] >= 0.35).all(1)]
            ids, back = np.unique(t, return_inverse=True)
            t = back.reshape(-1, 3)
            if side == "Left":
                t = t[:, ::-1]
            self.parts.append(((a["POSITION"][ids] * hand.mirror - hand.wrist) @ self.fore, t, ids, a))
        self.v = np.concatenate([p[0] for p in self.parts])
        self.tris = np.concatenate([self.parts[0][1], self.parts[1][1] + len(self.parts[0][0])])

    @staticmethod
    def shares(n=6):  # points spread over a triangle
        return [np.array([i, j, n - i - j]) / n for i in range(n + 1) for j in range(n + 1 - i)]

    def cell(self, p):
        return ((p[:, 2] - self.z0) / self.dz).astype(int), ((np.arctan2(p[:, 1], p[:, 0]) / 2 / np.pi) % 1 * self.n).astype(int) % self.n

    def deep(self, p):  # metres by which points lie in the rod. In the space of the forearm at rest
        i, j = self.cell(p)
        ok = (p[:, 2] > self.z0) & (i < len(self.reach))
        d = np.full(len(p), -1.0)
        side = self.reach[i[ok], j[ok]] - np.hypot(p[ok, 0], p[ok, 1])
        d[ok] = np.minimum(side, p[ok, 2] - self.z0)
        return d
