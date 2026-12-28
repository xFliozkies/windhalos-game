"""Climbing up to the seat on the dragon and down again (game/dragon/ride.gd), over the paw, the foreleg and the arm of the wing: behind that the skin of the wing closes the way.
P="uv run --no-project --with numpy,scipy,libigl,pillow python tools/dragon/climb.py"
$P settle          moves hips and holds of UP until everything reaches (20 s), writes climb_way.json; the others read it
$P move            works it out, writes game/dragon/climb.bin and climb.json, and tests: does everything reach, does the body go into the dragon?
$P look FILE.jpg   stick figures before the dragon, from the front and from the side
Space: the model of the dragon while it makes itself small (climb_pose.json, written by play.py --tour DIR --ride climb): it looks along -x, y is up, one climbs up at its left, so one looks to -z
and has +x at the right. Metres of the world. How the hips turn and the back works meanwhile comes from tools/craft/bodies.py, the fingers from tools/craft/borrow.py."""

import json
import os
import struct
import sys
import tempfile
import zlib
from pathlib import Path

os.environ.setdefault("OPENBLAS_NUM_THREADS", "4")
import numpy as np  # noqa: E402
from scipy.interpolate import PchipInterpolator
from scipy.spatial.transform import Rotation

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE.parent / "craft"), str(HERE.parent / "hands"), str(HERE.parent / "goods")]
import bodies  # noqa: E402
import borrow  # noqa: E402

GAME = HERE.parents[1] / "game"
RATE = 120  # as every stored movement of hands (figure/gestures.gd)
TALL = 0.93  # the figure is smaller than it was made (me.gd)
LEG = 0.44719 * TALL, 0.47117 * TALL
ARM = 0.281 * TALL, 0.277 * TALL
SEAT = np.array([-0.38, 3.18 + 0.13, 0.0])  # the hips of whoever sits
ANKLE = 0.105

# ---- up: second, where the hips are, how far they are turned to the left (90: ahead), leaning forward, to the right
# These are first thoughts; settled() moves them until every hold is in reach and nothing goes into the dragon
UP = [
    (0.00, (-1.55, 0.985, 1.50), 0, 2, 0),
    (0.22, (-1.55, 0.870, 1.45), 0, 16, 0),
    (0.62, (-1.45, 1.400, 1.24), -8, 12, 4),
    (1.02, (-1.30, 1.950, 1.24), -4, 10, 0),
    (1.42, (-1.20, 2.450, 1.24), 4, 8, -3),
    (1.80, (-1.15, 3.000, 1.24), 4, 10, 2),
    (2.16, (-1.12, 3.650, 1.10), 8, 34, 0),
    (2.46, (-1.05, 4.150, 0.65), 32, 34, 4),
    (2.78, (-0.85, 4.020, 0.18), 76, 18, 0),
    (3.06, (-0.52, 3.420, 0.00), 90, 10, 0),
    (3.24, (-0.40, 3.260, 0.00), 90, 12, 0),
    (3.45, tuple(SEAT), 90, 4, 0),
]
# what a hand or a foot holds: from this second to that, where, and what it is: "ground" stays as it is, "wall" lies on the flank (its z is found), "top" on the shoulder (its y is found), "air" is only passed.
# In between it goes there in an arc, away from the dragon
LEFT_FOOT = [
    (0.00, 0.12, (-1.65, 0, 1.50), "ground"),
    (0.34, 0.74, (-1.68, 0.34, 1.02), "top"),
    (1.02, 1.50, (-1.42, 1.50, 0), "wall"),
    (1.80, 2.04, (-1.28, 2.42, 0), "wall"),
    (2.36, 2.84, (-1.22, 3.74, 0.66), "top"),
    (3.05, 3.45, (-0.90, 3.60, 0.62), "air"),
]
RIGHT_FOOT = [
    (0.00, 0.40, (-1.45, 0, 1.50), "ground"),
    (0.66, 1.14, (-1.25, 1.18, 0), "wall"),
    (1.44, 1.76, (-1.02, 2.05, 0), "wall"),
    (1.98, 2.26, (-0.95, 2.85, 0), "wall"),
    (2.52, 2.53, (-0.62, 4.20, 0.80), "air"),
    (2.72, 2.73, (-0.55, 4.20, 0.10), "air"),
    (3.00, 3.45, (-0.90, 3.75, -0.62), "air"),
]
LEFT_HAND = [
    (0.40, 0.96, (-1.45, 1.65, 0), "wall"),
    (1.22, 1.70, (-1.40, 2.80, 0), "wall"),
    (1.86, 2.72, (-1.42, 3.74, 0.70), "top"),
]
RIGHT_HAND = [
    (0.26, 0.80, (-1.15, 1.70, 0), "wall"),
    (1.00, 1.46, (-0.98, 2.60, 0), "wall"),
    (1.74, 2.38, (-0.98, 3.78, 0.76), "top"),
    (2.62, 3.00, (-1.18, 3.72, -0.42), "top"),
]
SITS = 2.74, 3.14  # in between the sitting takes over legs and coat

# ---- down: the same way back, so much quicker, until this second of the way up; then one lets go and drops
QUICK = 0.66
UNTIL = 1.80
FALLS = 0.62  # seconds
LANDS = (-1.20, 0.985, 1.66)


def homeward(keys, lists):
    end = keys[-1][0]
    turn = lambda s: (end - s) * QUICK  # noqa: E731
    go = turn(UNTIL)
    ground = go + FALLS
    k = [[turn(q[0]), *q[1:]] for q in keys[::-1] if q[0] > UNTIL - 0.01]
    x, y, z = k[-1][1]
    for u, high, out, lean in ((0.5, 0.74, 0.5, 4), (0.8, 0.36, 0.85, 4)):
        k.append([go + FALLS * u, (x + (LANDS[0] - x) * out, LANDS[1] + (y - LANDS[1]) * high, z + (LANDS[2] - z) * out), 0, lean, 0, 0, 0])
    for after, high, lean in ((0.02, 0.93, 10), (0.15, 0.60, 32), (0.36, 0.76, 20), (0.66, LANDS[1], 2)):
        k.append([ground + after, (LANDS[0], high, LANDS[2]), 0, lean, 0, 0, 0])
    out = []
    for j, q in enumerate(lists):
        h = [(max(turn(b), 0), min(turn(a), go + 0.02), p, kind) for a, b, p, kind in q[::-1] if turn(b) < go - 0.05]
        if j < 2:
            side = (-0.12, 0.10)[j]
            h.append((ground - 0.16, ground - 0.15, (LANDS[0] + side, 0.36, LANDS[2] - 0.02), "air"))
            h.append((ground + 0.01 * j, k[-1][0], (LANDS[0] + side, 0, LANDS[2] + 0.02), "ground"))
        out.append(h)
    return k, out


def ease(u):
    u = np.clip(u, 0, 1)
    return u * u * (3 - 2 * u)


def bones(pose):  # where the chest of the dragon is
    p = np.array(json.loads(Path(pose).read_text()))[2]
    return Rotation.from_quat(p[3:]).as_matrix(), p[:3]


class Glb:  # the skin of the dragon in that pose
    def __init__(self):
        b = (GAME / "assets/dragon/dragon.glb").read_bytes()
        n = struct.unpack("<I", b[12:16])[0]
        self.j, self.b = json.loads(b[20 : 20 + n]), b[28 + n :]
        p = np.array(json.loads((HERE / "climb_pose.json").read_text()))
        ib = self.read(self.j["skins"][0]["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
        m = np.tile(np.eye(4), (len(p), 1, 1))
        m[:, :3, :3], m[:, :3, 3] = Rotation.from_quat(p[:, 3:]).as_matrix(), p[:, :3]
        self.m = m @ ib

    def read(self, i):
        a = self.j["accessors"][i]
        v = self.j["bufferViews"][a["bufferView"]]
        c = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}[a["type"]]
        t = {5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "u1"}[a["componentType"]]
        q = np.frombuffer(self.b, t, a["count"] * c, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, c)
        return q / {"u1": 255, "<u2": 65535}[t] if a.get("normalized") else q

    def parts(self, only):
        vs, fs, n = [], [], 0
        for q in self.j["nodes"]:
            if "mesh" not in q or not any(q["name"].startswith(k) for k in only):
                continue
            for p in self.j["meshes"][q["mesh"]]["primitives"]:
                a = p["attributes"]
                v = self.read(a["POSITION"])
                o = np.einsum(
                    "nk,nkij,nj->ni", self.read(a["WEIGHTS_0"]), self.m[self.read(a["JOINTS_0"]).astype(int)], np.c_[v, np.ones(len(v))]
                )
                vs.append(o[:, :3])
                fs.append(self.read(p["indices"]).reshape(-1, 3).astype(int) + n)
                n += len(v)
        return np.concatenate(vs), np.concatenate(fs)


def limb(holds, t, far):  # what holds and goes from hold to hold -> places, how firmly it holds
    p, firm = np.zeros((len(t), 3)), np.zeros(len(t))
    for i, s in enumerate(t):  # firm: 1 as long as it holds something
        k = max([j for j, h in enumerate(holds) if h[0] <= s + 1e-9], default=-1)
        if k < 0:
            p[i] = holds[0][2]
            continue
        a = holds[k]
        if s <= a[1] or k == len(holds) - 1:
            p[i], firm[i] = a[2], a[3] != "air"
            continue
        b = holds[k + 1]
        u = (s - a[1]) / (b[0] - a[1])
        out = np.array([0, 0.35, 1.0]) * far * np.sin(np.pi * u) * min(np.linalg.norm(np.subtract(b[2], a[2])), 0.8)
        p[i] = np.array(a[2]) + (np.array(b[2]) - a[2]) * ease(u) + out
    return p, firm


HOOK = np.array(
    [[24, -18, 14, 24], [38, -5, 52, 28], [40, 0, 54, 28], [42, 4, 54, 28], [44, 9, 52, 28]], float
)  # round the edge of a scale
WIDE = np.array([[-4, -12, 4, 6], [2, -8, 12, 6], [4, 0, 12, 6], [6, 7, 12, 6], [8, 14, 14, 8]], float)  # before it gets hold
CALMLY = np.array([[0, 5, 8, 12], [16, -5, 24, 14], [18, 0, 26, 15], [20, 4, 28, 16], [22, 9, 30, 17]], float)


class Room:  # how far every place is from the dragon, inside less than 0
    LOW, STEP = np.array([-2.6, -0.2, -1.4]), 0.05

    def __init__(self, dragon):
        import igl

        v, f = dragon
        n = (72, 104, 74)
        axes = [self.LOW[i] + np.arange(n[i]) * self.STEP for i in range(3)]
        p = np.stack(np.meshgrid(*axes, indexing="ij"), -1).reshape(-1, 3)
        kept = Path(tempfile.gettempdir()) / f"windhalos-climb-{zlib.crc32(v.tobytes())}.npy"
        self.top = np.array(n) - 1.001
        if kept.exists():
            self.d = np.load(kept)
            return
        d = np.sqrt(igl.point_mesh_squared_distance(p, v, f)[0])
        d[igl.fast_winding_number(v, f, p) > 0.5] *= -1
        self.d = d.reshape(n)
        np.save(kept, self.d)

    def far(self, p):
        from scipy.ndimage import map_coordinates

        q = np.clip((np.asarray(p).reshape(-1, 3) - self.LOW) / self.STEP, 0, self.top)
        return map_coordinates(self.d, q.T, order=1).reshape(np.shape(p)[:-1])

    def out(self, p, firm):  # what is on its way from hold to hold goes round the dragon
        by = np.zeros_like(p)
        for _ in range(12):
            q = p + by
            g = np.stack([self.far(q + e) - self.far(q - e) for e in np.eye(3) * 0.05], -1)
            g /= np.linalg.norm(g, axis=1)[:, None] + 1e-6
            by += g * (np.clip(0.07 - self.far(q), 0, 0.04) * (1 - firm))[:, None]
            by[1:-1] = (by[:-2] + 2 * by[1:-1] + by[2:]) / 4 * (1 - firm[1:-1])[:, None]
        return p + by

    def on(self, p, kind, off):  # the place on the skin, from outside or from above
        p = np.array(p, float)
        i, high = (2, 1.6) if kind == "wall" else (1, p[1] + 0.35)
        line = np.tile(p, (120, 1))
        line[:, i] = np.linspace(high, high - (1.6 if kind == "wall" else 0.9), 120)
        d = self.far(line)
        k = int(np.argmax(d < off)) if (d < off).any() else int(np.argmin(d))
        k = max(k, 1)
        u = np.clip((d[k - 1] - off) / max(d[k - 1] - d[k], 1e-6), 0, 1)
        return line[k - 1] + (line[k] - line[k - 1]) * u


FOOT_OFF, HAND_OFF = 0.07, 0.03  # so far from the skin are the ball of the foot and the root of the fingers


def settled(room):
    """Moves hips and holds as little as possible until arms and legs reach, and nothing goes into the dragon"""
    from scipy.optimize import least_squares

    keys, feet, hands = UP, (LEFT_FOOT, RIGHT_FOOT), (LEFT_HAND, RIGHT_HAND)
    loose = [i for i, k in enumerate(keys) if 0.1 < k[0] < SITS[1]]
    holds = [(j, i) for j, q in enumerate((*feet, *hands)) for i, h in enumerate(q) if h[3] != "ground"]
    t = np.arange(0, keys[-1][0], 0.05)
    free = t < SITS[0] + 0.12
    many = 8  # of each moment: hips 3, their turn 3, how far the knees go out 2
    x0 = np.zeros(many * len(loose) + 3 * len(holds))

    def put(x):
        k = [[*q, 0, 0] for q in keys]
        for n, i in enumerate(loose):
            q = x[many * n : many * n + many]
            k[i][1] = tuple(np.array(keys[i][1]) + q[:3])
            k[i][2:5] = np.array(keys[i][2:5]) + q[3:6] * 50
            k[i][5:] = q[6:] * 3
        lists = [list(q) for q in (*feet, *hands)]
        for n, (j, i) in enumerate(holds):
            a, b, p, kind = lists[j][i]
            p = np.array(p) + x[many * len(loose) + 3 * n :][:3]
            if kind != "air":
                p = room.on(p, kind, FOOT_OFF if j < 2 else HAND_OFF)
                if j < 2 and kind == "wall":
                    p = p + [0, 0, 0.09]  # the ankle is behind the ball of the foot
            lists[j][i] = (a, b, tuple(p), kind)
        return k, lists

    def wrong(x):
        k, lists = put(x)
        m = laid(k, lists[:2], lists[2:], t, True)
        out = [x * 0.10]
        for j in range(2):
            q = m.legs[j]
            f = m.feet[j][1] * free
            out.append(np.maximum(q[3] + 0.01, 0) * f * 12)
            out.append(np.maximum(0.33 - np.linalg.norm(q[2] - q[0], axis=1), 0) * free * 5)
            for p, wide in ((q[1], 0.07), ((q[1] + q[2]) / 2, 0.05), ((q[0] + q[1]) / 2, 0.08)):
                out.append(np.maximum(wide - room.far(p), 0) * free * 9)
        for j in range(2):
            p, f = m.grips[j]
            out.append(np.maximum(np.linalg.norm(p - m.shoulders[j], axis=1) - sum(ARM) + 0.02, 0) * f * 12)
        out.append(np.maximum(0.15 - room.far(m.hips), 0) * free * 9)
        out.append(np.maximum(0.17 - room.far(m.tops), 0) * free * 9)
        out.append(np.diff(m.hips, 2, axis=0).ravel() * 2.5)
        out.append(np.maximum(np.linalg.norm(np.diff(m.hips, axis=0), axis=1) / 0.05 - 2.6, 0) * 0.6)
        for j in range(2):  # no knee jumps from one side to the other
            out.append(np.maximum(np.linalg.norm(np.diff(m.legs[j][1] - m.legs[j][0], axis=0), axis=1) - 0.16, 0) * free[1:] * 6)
        return np.concatenate(out)

    r = least_squares(wrong, x0, bounds=(-0.5, 0.5), diff_step=1e-3, x_scale=0.1, max_nfev=45)
    return put(r.x)


class Climb:
    pass


def laid(keys, feet, hands, t, up):  # where hips, chest, feet, knees and shoulders are at every moment
    m = Climb()
    m.t = t
    when = np.array([k[0] for k in keys])
    m.hips = PchipInterpolator(when, np.array([k[1] for k in keys]))(t)
    angles = PchipInterpolator(when, np.array([k[2:5] for k in keys], float))(t)
    m.splay = PchipInterpolator(when, np.array([k[5:7] for k in keys], float))(t)
    works = ease((t - 0.15) / 0.3) * (1 - ease((t - 1.9) / 0.4)) if up else ease((t - 0.6) / 0.2) * (1 - ease((t - 1.0) / 0.2))
    taken = np.array([bodies.at("climb", s * 1.45 if up else (UP[-1][0] - s / QUICK) * 1.45) for s in t])
    m.back = np.zeros((len(t), 3))
    m.back += works[:, None] * np.clip(taken[:, 6:], -22, 22) * [0.9, 0.5, 0.9]
    angles[:, 0] -= works * np.clip(taken[:, 3], -20, 20) * 0.5
    angles[:, 2] += works * np.clip(taken[:, 5], -12, 12) * 0.6
    m.angles = angles
    m.r = [Rotation.from_euler("YXZ", [a, -b, -c], degrees=True).as_matrix() for a, b, c in angles]  # x right, y up, -z ahead
    m.feet = [limb(h, t, 0.16) for h in feet]
    for p, _ in m.feet:
        p[:, 1] += ANKLE
    m.toes = []
    for k, (p, firm) in enumerate(m.feet):  # where the toes point: ahead as the hips look, and down when it hangs
        d = np.array([r @ [(-0.25, 0.25)[k], -0.7 * (1 - f), -1] for r, f in zip(m.r, firm, strict=True)])
        m.toes.append(d / np.linalg.norm(d, axis=1)[:, None])
    m.shoulders = []
    for s in (-1, 1):
        q = []
        for r, h, b in zip(m.r, m.hips, m.back, strict=True):
            c = Rotation.from_euler("YXZ", [-b[0], -b[1], -b[2]], degrees=True).as_matrix()
            q.append(h + r @ (np.array([0, 0.10, 0.0]) + c @ np.array([s * 0.178, 0.33, 0.0])))
        m.shoulders.append(np.array(q))
    m.tops = m.hips + np.array([r @ [0, 0.43, 0] for r in m.r])
    m.grips = [limb(h, t, 0.12) for h in hands]
    m.legs = knees(m)
    return m


def movement(up, room, way):
    keys, lists = way if up else homeward(*way)
    hands = lists[2:]
    t = np.arange(int(round(keys[-1][0] * RATE)) + 1) / RATE
    m = laid(keys, lists[:2], hands, t, up)
    m.holds = lists
    rows = np.zeros((len(t), 2, 31))
    m.hands = []
    for k, s in enumerate((-1, 1)):
        p, firm = m.grips[k]
        p = room.out(p, firm)
        sh = m.shoulders[k]
        rest = np.array([a + r @ [s * 0.10, -0.40, -0.20] for a, r in zip(sh, m.r, strict=True)])  # it swings freely beside the body
        first, last = hands[k][0][0], hands[k][-1][1]
        w = ease((t - first + 0.24) / 0.24) * (1 - ease((t - last) / 0.26))
        p = rest + (p - rest) * w[:, None]
        p = room.out(p, firm * (w > 0.99))
        far = ARM[0] + ARM[1] - 0.01  # no arm is longer than it is: then the hand has let go a little earlier
        d = p - sh
        long = np.linalg.norm(d, axis=1)
        m.over = np.maximum(getattr(m, "over", 0), np.where(firm * w > 0.99, long - far, 0))
        p = sh + d * np.minimum(1, far / long)[:, None]
        m.hands.append(p)
        g = np.zeros(len(t))
        for a, b, *_ in hands[k]:  # the fingers get hold one after the other, and let go before the hand leaves
            g = np.maximum(g, np.clip((t - a + 0.03) / 0.16, 0, 1) * np.clip((b - t + 0.02) / 0.10, 0, 1))
        for i in range(len(t)):
            to = p[i] - sh[i]
            to = to / np.linalg.norm(to)
            f = m.r[i] @ np.array([-s * 0.15, 0.55, -0.75]) * w[i] + (to + m.r[i] @ np.array([0, -0.2, -0.4])) * (1 - w[i])
            back = m.r[i] @ np.array([0, 0.55, 0.80]) * w[i] + m.r[i] @ np.array([s, 0.1, 0.1]) * (1 - w[i])
            z = -f / np.linalg.norm(f)
            y = back - z * (back @ z)
            y /= np.linalg.norm(y)
            r = np.stack([np.cross(y, z), y, z], 1)
            e = (sh[i] + p[i]) / 2 + m.r[i] @ np.array([s * 0.22, -0.22, 0.10])
            q = np.array(p[i])
            open_ = CALMLY + (WIDE - CALMLY) * w[i]
            fingers = open_.ravel() + (HOOK - open_).ravel() * borrow.way("close", g[i])[:20]
            if s < 0:
                mm = np.diag([-1.0, 1, 1])
                r, q, e = mm @ r @ mm, mm @ q, mm @ e
            rows[i, k] = np.r_[q, Rotation.from_matrix(r).as_quat(), e, fingers, 5.0]
        for i in range(1, len(t)):
            if rows[i, k, 3:7] @ rows[i - 1, k, 3:7] < 0:
                rows[i, k, 3:7] *= -1
    m.rows = rows
    a, b = SITS if up else ((UP[-1][0] - SITS[1]) * QUICK, (UP[-1][0] - SITS[0]) * QUICK)
    m.sits = ease((t - a) / (b - a)) if up else 1 - ease((t - a) / (b - a))
    return m


def knees(m):  # for each leg: hip, knee, ankle, and by how much it is too short
    out = []
    for k, s in enumerate((-1, 1)):
        r = np.array(m.r)
        h = m.hips + r @ np.array([s * 0.089, -0.04, 0])
        d = m.feet[k][0] - h
        far = np.linalg.norm(d, axis=1)
        w = d / far[:, None]
        long = np.clip(far, 0.12, sum(LEG) - 0.004)
        o = np.einsum("nij,nj->ni", r, np.c_[s * (0.30 + m.splay[:, k]), np.full(len(r), 0.1), np.full(len(r), -1.0)])
        o = o - w * (o * w).sum(1)[:, None]
        o /= np.linalg.norm(o, axis=1)[:, None]
        x = (LEG[0] ** 2 + long**2 - LEG[1] ** 2) / (2 * long)
        knee = h + w * x[:, None] + o * np.sqrt(np.maximum(LEG[0] ** 2 - x * x, 0))[:, None]
        out.append((h, knee, h + w * long[:, None], far - sum(LEG)))
    return out


def tested(name, m, room):
    free = m.sits < 0.5
    for k, n in enumerate(("left", "right")):
        off = m.legs[k][3] * free * m.feet[k][1]
        print(f"  {name}: {n} foot that holds does not reach by {max(off.max(), 0) * 100:.0f} cm at most, at {m.t[off.argmax()]:.2f}")
    print(f"  {name}: a hand that holds does not reach by {np.max(m.over) * 100:.0f} cm at most, at {m.t[np.argmax(m.over)]:.2f}")
    a, b = m.legs
    for n, p, wide in (
        ("hips", m.hips, 0.11),
        ("chest", m.tops, 0.12),
        ("left knee", a[1], 0.05),
        ("right knee", b[1], 0.05),
        ("left shin", (a[1] + a[2]) / 2, 0.04),
        ("right shin", (b[1] + b[2]) / 2, 0.04),
        ("left hand", m.hands[0], 0),
        ("right hand", m.hands[1], 0),
    ):
        d = np.where(free, room.far(p) - wide, 9)
        bad = [f"{m.t[i]:.2f}: {-d[i] * 100:.0f}" for i in range(0, len(d), 6) if d[i] < -0.02]
        print(f"  {name}: {n} nearest {d.min() * 100:.0f} cm at {m.t[d.argmin()]:.2f}" + (f"; cm in the dragon at {bad}" if bad else ""))
    v = np.linalg.norm(np.diff(m.hips, axis=0), axis=1) * RATE
    print(f"  {name}: hips at most {v.max():.1f} m/s, at {m.t[v.argmax()]:.2f}")


def written(m):  # in the space of the model; the game hangs it on the chest of the dragon
    out = np.c_[m.hips, np.radians(m.angles), np.radians(m.back), m.feet[0][0], m.toes[0], m.feet[1][0], m.toes[1], m.sits, m.splay]
    return m.rows.reshape(len(m.t), -1).astype("<f4"), out.astype("<f4")


def main():
    dragon = Glb().parts(("Body", "Arm"))
    room = Room(dragon)
    if sys.argv[1] == "settle":
        (HERE / "climb_way.json").write_text(json.dumps(settled(room), default=float), newline="\n")
        return
    way = json.loads((HERE / "climb_way.json").read_text())
    ups, downs = movement(True, room, way), movement(False, room, way)
    if sys.argv[1] == "look":
        look(sys.argv[2], ups, downs)
    chest = bones(HERE / "climb_pose.json")
    blocks = []
    for n, m in (("up", ups), ("down", downs)):
        tested(n, m, room)
        blocks += [q.tobytes() for q in written(m)]
    (GAME / "dragon/climb.bin").write_bytes(b"".join(blocks))
    about = {
        "rate": RATE,
        "up": len(ups.t),
        "down": len(downs.t),
        "columns": 24,
        "begins": [UP[0][1][0], 0, UP[0][1][2]],
        "lands": [LANDS[0], 0, LANDS[2]],
        "touches": round(downs.holds[0][-1][0], 3),
        "seat": SEAT.tolist(),
        "chest": np.r_[chest[1], Rotation.from_matrix(chest[0]).as_quat()].round(5).tolist(),
        "sounds": says(way[1], True),
        "sounds_down": says(downs.holds, False),
    }
    (GAME / "dragon/climb.json").write_text(
        "{\n" + ",\n".join(f" {json.dumps(k)}: {json.dumps(v)}" for k, v in about.items()) + "\n}\n", newline="\n"
    )


def says(lists, up):  # what one hears: its name, the second, where in the space of the dragon
    out = []
    for j, q in enumerate(lists):
        for i, (a, _, p, kind) in enumerate(q):
            if a > 0.05 and kind != "air":
                n = "climb_grip" if j > 1 else "climb_land" if kind == "ground" else "climb_step"
                if n != "climb_land" or j == 0:
                    out.append([n, round(a, 3), [round(x, 2) for x in p]])
    end = UP[-1][0]
    if up:
        out += [["climb_over", 2.34, [-0.9, 3.9, 0.4]], ["climb_sit", 3.14, [-0.4, 3.2, 0]]]
    else:
        out += [
            ["climb_over", round((end - 2.90) * QUICK, 3), [-0.7, 3.9, 0.3]],
            ["climb_let_go", round((end - UNTIL) * QUICK + 0.03, 3), [-1.1, 3.0, 1.1]],
        ]
    return sorted(out, key=lambda q: q[1])


def look(path, *ms):
    from PIL import Image, ImageDraw

    v, f = Glb().parts(("Body", "Arm", "Spikes"))
    tri = v[f]
    size, scale = (300, 420), 85
    sheet = Image.new("RGB", (size[0] * 10, size[1] * 4), "white")
    row = 0
    for m in ms:
        legs = m.legs
        for view in (0, 1):  # from the side of the dragon; from before it
            back = Image.new("RGB", size, "white")
            g = ImageDraw.Draw(back)
            on = (
                (lambda p: (150 + (p[0] + 0.9) * scale, 405 - p[1] * scale))
                if view == 0
                else (lambda p: (60 + p[2] * scale, 405 - p[1] * scale))
            )
            order = np.argsort(tri[:, :, 2].mean(1)) if view == 0 else np.argsort(-tri[:, :, 0].mean(1))
            for t in tri[order]:
                if view == 1 and not -1.9 < t[:, 0].mean() < 0.2:
                    continue
                n = np.cross(t[1] - t[0], t[2] - t[0])
                n = abs((n / (np.linalg.norm(n) + 1e-9)) @ [0.3, 0.8, 0.5])
                c = int(150 + 80 * n)
                g.polygon([on(p) for p in t], fill=(c, c, c - 15))
            for j, i in enumerate(np.linspace(0, len(m.t) - 1, 10).astype(int)):
                im = back.copy()
                g = ImageDraw.Draw(im)
                top = m.hips[i] + m.r[i] @ np.array([0, 0.43, 0])
                g.line([on(m.hips[i]), on(top)], fill=(20, 20, 20), width=6)
                head = top + m.r[i] @ np.array([0, 0.22, -0.05])
                x, y = on(head)
                g.ellipse((x - 9, y - 9, x + 9, y + 9), fill=(20, 20, 20))
                for k, c in ((0, (210, 60, 40)), (1, (40, 80, 210))):
                    g.line([on(q) for q in (legs[k][0][i], legs[k][1][i], legs[k][2][i])], fill=c, width=5)
                    e = m.rows[i, k, 7:10] * [(-1, 1)[k], 1, 1]
                    g.line([on(m.shoulders[k][i]), on(e), on(m.hands[k][i])], fill=c, width=4)
                g.text((5, 5), f"{m.t[i]:.2f}", fill=(0, 0, 0))
                sheet.paste(im, (j * size[0], row * size[1]))
            row += 1
    sheet.save(path, quality=88)


if __name__ == "__main__":
    main()
