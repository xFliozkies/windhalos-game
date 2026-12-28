"""The stone axe in the hands (game/craft/held.gd): it comes up in the right one, rests, the left one joins at its end, both swing, and it either cuts the air or bites. One movement for every tool of this shape.
Lifting it the right hand slides toward the head, striking it slides down to the left one: so one chops with a long handle.
P="uv run --no-project --with numpy,libigl,scipy,pillow python tools/craft/swing.py"
$P grips           how the fist holds the handle (swing_grips.json), after a change of the model
$P move [all]      works the movement out, writes it, and tests it
$P look FILE.jpg [from to step]   quick pictures of it, without the game
Space of the eyes: metres, x right, y up, -z ahead. The axe: y along the handle to the head, z to its edge."""

import json
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.optimize import least_squares
from scipy.spatial.transform import Rotation

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent / "hands"), str(HERE.parent / "goods")]
from model import swing, unit  # noqa: E402
from pull import sleeve_end  # noqa: E402

GAME = HERE.parents[1] / "game"
RATE = 120
HIPS = np.array([0, 1.062, -0.012])  # their joint on the figure
UP = 0.02  # metres over the origin of the axe: there the right fist sits at rest
LOW = -0.062  # and there the left one, at the end of the handle
HEIGHTS = (0.02, 0.05, 0.10, 0.15, 0.20, 0.25)  # where the grip of the right hand is worked out; between them it slides
RESTS = 0.42  # until then it comes up. Backwards it is put away
READY = RESTS + 0.26  # the left hand has joined. Stroke after stroke goes round from here; backwards the left hand lets go again
BACK = READY + 0.36  # the farthest point behind the shoulder
HITS = BACK + 0.15  # the edge is where one looks
CALM = HITS + 0.60  # it met nothing, and is as at READY
BITES = CALM + 0.10  # from here on the same again from the moment HITS, but it sticks
FREE = BITES + 0.20  # it is wrenched loose
END = BITES + 0.68  # as at READY


def lies(way, edge):  # columns: where x, y, z of the axe point
    y = unit(np.array(way, float))
    z = np.array(edge, float)
    z = unit(z - y * (z @ y))
    return np.stack([np.cross(y, z), y, z], 1)


# An arm is worked out from the chest outwards, as it is moved: chest, shoulder, elbow, forearm, wrist, and only then the axe. What is wanted of a moment is where the fist is, where the handle points and
# where the edge looks; solve() finds the arm that comes nearest to it without breaking a joint. Between the moments the joints move, not the axe.
# Of the wrist in degrees: bent (- back, + to the palm), and to the side (- to the little finger, + to the thumb). A real one can do a little more.
BENT, ASIDE = (-38.0, 38.0), (-31.0, 16.0)


class Body:  # one that has the arm: where its shoulder is, how long the bones are, about what the chest turns
    def __init__(self, shoulder, upper, lower, spine):
        self.shoulder, self.upper, self.lower, self.spine = np.array(shoulder), upper, lower, [np.array(p) for p in spine]

    def chest(
        self, turn, lean, side, high=0, *hips
    ):  # degrees: the right shoulder goes back, the chest forward, to the right. Shared by three bones, as in figure/arms.gd
        # high has nothing to do with it. hips: where they went, how they turned (bodies.py)
        r, p = np.eye(3), np.zeros(3)
        one = Rotation.from_euler("YXZ", [-turn / 3, -lean / 3, -side / 3], degrees=True).as_matrix()
        for q in self.spine:
            p, r = p + r @ (q - one @ q), r @ one
        if hips:
            h = Rotation.from_euler("YXZ", [-hips[3], -hips[4], -hips[5]], degrees=True).as_matrix()
            p, r = h @ (p - HIPS) + HIPS + hips[:3], h @ r
        return r, r @ self.shoulder + p

    def arm(
        self, x
    ):  # x: fist's wrist 3, elbow, roll, bent, aside, chest 3 -> hand (r, p), elbow, shoulder. elbow: degrees it is lifted outwards from hanging straight down
        r, s = self.chest(*x[7:])
        way = x[:3] - s
        far = np.clip(np.linalg.norm(way), 0.12, self.upper + self.lower - 0.004)
        way = unit(way)
        down = unit(np.array([0, -1.0, 0.25]) - way * (np.array([0, -1.0, 0.25]) @ way))
        out = np.cross(down, way) * (1 if np.cross(down, way) @ r[:, 0] > 0 else -1)
        a = np.radians(x[3])
        pole = down * np.cos(a) + out * np.sin(a)
        along = (self.upper**2 + far**2 - self.lower**2) / (2 * far)
        elbow = s + way * along + pole * np.sqrt(max(self.upper**2 - along**2, 0))
        wrist = s + way * far
        z = -unit(wrist - elbow)
        hinge = unit(np.cross(unit(elbow - s), -z))  # the axis of the elbow
        hinge = hinge if hinge @ out > 0 or a > 1.2 else -hinge
        y = unit(hinge - z * (hinge @ z))
        fore = np.stack([np.cross(y, z), y, z], 1) @ Rotation.from_euler("z", x[4], degrees=True).as_matrix()
        return fore @ self.wrist(x[5], x[6]).T, wrist, elbow, s

    @staticmethod
    def wrist(bent, aside):  # the forearm in the frame of the hand
        b, s = np.radians([bent, aside])
        return swing(np.array([0, 0, -1.0]), np.array([np.sin(s), np.cos(s) * np.sin(b), -np.cos(s) * np.cos(b)]))


def solve(body, grip, key, start, hips=()):  # one moment -> the joints
    fist, way, edge, lifted, chest = key[1:6]
    want = lies(way, edge)

    def off(x):
        r, p, _, s = body.arm(np.r_[x, chest, 0, hips])
        a = r @ grip[0]
        return np.r_[
            (p + r @ grip[1] - fist) / 0.05,
            (a[:, 1] - want[:, 1]) / 0.12,
            (a[:, 2] - want[:, 2]) / 0.35,
            (x[3] - lifted) / 30,
            x[4] / 70,
            x[5] / 30,
            (x[6] + 8) / 25,
        ]

    lo = [-1, -1, -1, -10, -85, BENT[0], ASIDE[0]]
    hi = [1, 2, 1, 110, 85, BENT[1], ASIDE[1]]
    best = None
    for roll in (start[4], -50, 0, 50):
        x0 = np.clip(np.r_[np.array(fist) - [0, 0.02, -0.06], lifted, roll, 0, -8], np.array(lo) + 1e-3, np.array(hi) - 1e-3)
        q = least_squares(off, x0, bounds=(lo, hi))
        if best is None or q.cost < best.cost:
            best = q
    return best


# second, where the right fist is, where the handle points, where the edge looks, how far the elbow is lifted, the chest: right shoulder back, forward, to the side; how high on the handle the right hand is
# Before the own eyes: metres from the eyes. The shoulder lies farther ahead than a real one, or the hand would stay below the picture
EYES = Body((0.20, -0.31, -0.07), 0.30, 0.28, [(0, -0.60, 0.05), (0, -0.48, 0.05), (0, -0.36, 0.05)])
CARRY = (0.275, -0.255, -0.515), (-0.12, 0.86, -0.50), (-0.35, -0.40, -0.85), 25, (0, 0, 0), UP
HOLD = (0.200, -0.150, -0.495), (-0.06, 0.90, -0.42), (-0.35, -0.30, -0.88), 32, (2, 0, 0), 0.10
CHOP = (0.095, -0.200, -0.560), (-0.16, 0.36, -0.92), (-0.62, -0.72, -0.30), 14, (-12, 4, 0), 0.068
LIFTS = [
    (0, 0),
    (BACK, 0),
    (HITS, 0.062),
    (HITS + 0.20, 0.085),
    (CALM, 0),
    (BITES - 0.001, 0),
    (BITES, 0.062),
    (FREE + 0.05, 0.062),
    (END, 0),
]  # before the own eyes the whole of it lies so much higher while it strikes, or the hands would be below the picture
AIR = [
    (0.00, (0.33, -0.66, -0.34), (-0.10, 0.70, -0.70), (-0.2, -0.65, -0.73), 25, (0, 0, 0), UP),
    (RESTS, *CARRY),
    (RESTS + 0.13, (0.235, -0.195, -0.502), (-0.09, 0.88, -0.46), (-0.35, -0.35, -0.87), 28, (1, 0, 0), 0.105),
    (READY, *HOLD),
    (READY + 0.17, (0.225, -0.120, -0.450), (0.10, 0.98, 0.02), (-0.30, 0.00, -0.95), 52, (12, -2, 0), 0.15),
    (BACK, (0.225, -0.035, -0.400), (0.30, 0.80, 0.52), (-0.25, 0.60, -0.76), 72, (24, -4, 0), 0.20),
    (BACK + 0.07, (0.190, -0.050, -0.470), (0.08, 0.98, -0.12), (-0.35, -0.12, -0.93), 60, (8, 0, 0), 0.13),
    (HITS, *CHOP),
    (HITS + 0.08, (0.030, -0.265, -0.550), (-0.30, 0.20, -0.93), (-0.62, -0.78, 0.0), 16, (-20, 7, 0), 0.068),
    (HITS + 0.20, (0.000, -0.290, -0.530), (-0.36, 0.12, -0.92), (-0.62, -0.78, 0.05), 18, (-22, 8, 0), 0.068),
    (HITS + 0.40, (0.105, -0.250, -0.510), (-0.22, 0.60, -0.77), (-0.48, -0.60, -0.62), 24, (-8, 3, 0), 0.075),
    (CALM, *HOLD),
    (CALM + 0.05, *HOLD),
]
# On the figure that others see: metres from the middle of its feet
FIGURE = Body((0.192, 1.524, 0.004), 0.281, 0.277, [(0, 1.144, 0.024), (0, 1.265, 0.043), (0, 1.388, 0.043)])
CARRY_BODY = (0.250, 1.250, -0.330), (-0.14, 0.86, -0.50), (-0.35, -0.40, -0.85), 12, (0, 2, 0), UP
HOLD_BODY = (0.130, 1.270, -0.335), (0.10, 0.90, -0.42), (-0.35, -0.30, -0.88), 18, (4, 2, 0), 0.10
CHOP_BODY = (0.050, 1.230, -0.470), (-0.22, 0.25, -0.94), (-0.50, -0.84, -0.12), 30, (-20, 14, -2), 0.068
AIR_BODY = [
    (0.00, (0.300, 0.900, -0.120), (-0.05, 0.10, -0.99), (0.0, -0.99, -0.10), 5, (0, 0, 0), UP),
    (RESTS, *CARRY_BODY),
    (RESTS + 0.13, (0.195, 1.255, -0.335), (-0.02, 0.88, -0.46), (-0.35, -0.35, -0.87), 15, (2, 2, 0), 0.105),
    (READY, *HOLD_BODY),
    (READY + 0.17, (0.230, 1.420, -0.300), (0.25, 0.95, 0.10), (-0.30, 0.10, -0.95), 40, (22, -2, 2), 0.15),
    (BACK, (0.220, 1.640, -0.180), (0.35, 0.50, 0.79), (-0.20, 0.83, -0.50), 72, (38, -7, 4), 0.20),
    (BACK + 0.07, (0.180, 1.600, -0.310), (0.10, 0.98, 0.10), (-0.30, 0.10, -0.95), 60, (12, 2, 1), 0.13),
    (HITS, *CHOP_BODY),
    (HITS + 0.08, (-0.045, 1.075, -0.440), (-0.42, -0.30, -0.85), (-0.45, -0.80, 0.50), 32, (-30, 20, -3), 0.068),
    (HITS + 0.20, (-0.090, 1.020, -0.400), (-0.52, -0.42, -0.74), (-0.40, -0.70, 0.60), 32, (-33, 23, -3), 0.068),
    (HITS + 0.40, (0.045, 1.165, -0.385), (-0.20, 0.50, -0.84), (-0.35, -0.70, -0.62), 24, (-12, 10, -1), 0.075),
    (CALM, *HOLD_BODY),
    (CALM + 0.05, *HOLD_BODY),
]


# How the body of the figure works along: the moments of our strike, and those of the taken one (bodies.py). The hips begin, the hands come last. In between a share of it, so that stroke follows stroke
ALONG = [(RESTS, 1.05), (READY, 1.36), (BACK, 1.72), (HITS, 2.33), (HITS + 0.20, 2.52), (CALM, 2.80)]
SHARE = [(RESTS, 0), (READY, 0.45), (BACK, 0.95), (HITS + 0.20, 0.95), (CALM, 0.45)]
CARRIES = np.array([0, 0, 0, 0, 0, 0, 0, 2.0, 0])  # hips and back while it only rests in the hand


def along(s):  # second of our movement -> hips 6, back 3
    import bodies

    if s >= BITES:  # it sticks: the body stands in the blow, trembles, throws itself back
        x = s - BITES
        hit, hold = along(HITS + 0.05), along(READY)
        u = np.clip((s - FREE + 0.10) / (END - FREE + 0.05), 0, 1)
        u = u * u * (3 - 2 * u)
        jolt = 1.6 * np.exp(-x / 0.07) * np.sin(x * 60)
        q = along(HITS) + (hit - along(HITS)) * (1 - np.exp(-x / 0.04))
        q = q + (hold - hit) * u + np.array([0, 0, 0.045, 0, 0, 0, 0, -5, 0]) * np.exp(-(((s - FREE - 0.04) / 0.09) ** 2))
        return q + np.array([0, 0, 0, 0, 0.3, 0, 0, 1, 0.3]) * jolt
    a, b = np.array(ALONG).T
    q = bodies.at("chop", float(PchipInterpolator(a, b)(np.clip(s, a[0], a[-1]))))
    a, b = np.array(SHARE).T
    w = float(PchipInterpolator(a, b)(np.clip(s, a[0], a[-1])))
    first = bodies.at("chop", 1.36)
    back = np.clip((s - HITS - 0.20) / (CALM - HITS - 0.20), 0, 1)  # and as at READY it ends
    back = back * back * (3 - 2 * back)
    return CARRIES * min(s / RESTS, 1) + (q + (first - q) * back - CARRIES) * w


def _stuck(chop, hold):  # it bites: sinks in, trembles, is levered loose with the weight of the body and comes back
    fist, way, edge, lifted, chest, high = chop
    at = lambda *d: tuple(np.array(fist) + d)  # noqa: E731
    turned = lambda up, side=0.0: tuple(np.array(way) + [side, up, 0])  # noqa: E731
    much = lambda a: tuple(np.array(chest) * a)  # noqa: E731
    return [
        (BITES, fist, way, edge, lifted, chest, high),
        (BITES + 0.03, at(-0.005, -0.018, -0.006), turned(-0.020), edge, lifted, much(1.1), high),
        (BITES + 0.065, at(-0.002, -0.006, 0.0), turned(0.004), edge, lifted, much(1.05), high),
        (BITES + 0.10, at(-0.003, -0.011, -0.001), turned(-0.006), edge, lifted, much(1.05), high),
        (FREE - 0.03, at(0.000, 0.022, 0.004), turned(-0.060, 0.015), edge, lifted, chest, high),  # the end goes up: the edge lets go
        (FREE + 0.04, at(0.006, -0.020, 0.068), turned(0.10), edge, lifted, much(0.6), high),
        (FREE + 0.18, at(0.050, 0.000, 0.080), turned(0.36), edge, 32, much(0.2), 0.078),
        (END, *hold),
    ]


WOOD = _stuck(CHOP, HOLD)
WOOD_BODY = _stuck(CHOP_BODY, HOLD_BODY)


SLANT = (
    -0.42
)  # the handle lies aslant in the hand, from the ball of the little finger to the forefinger: so it points forward with a straight wrist
ROOT, DEEP = (
    45,
    -0.074,
)  # degrees the fingers bend at most at their roots, so that they close round the handle and do not only lean on it; how deep it lies in the hand


OVER = (0.035, -0.034, -0.016)  # where the thumb wants to lie: along the handle, out of the palm, to the fingertips


def _grip(a):  # one hand at one height. The left one is worked out as a right hand: so the axe is mirrored too
    import stone_axe as sa

    high, left, root, deep, over, front, cup = a
    v, f = sa.Grips().net["haft"]
    net = (v * [-1, 1, 1], f[:, ::-1]) if left else (v, f)
    net = net[0] - [0, high, 0], net[1]
    shut = [sa.SHUT[0]] + [[root + 3 * k, *q[1:]] for k, q in enumerate(sa.SHUT[1:])]
    q = sa.close(net, sa.fr([-1, 0.0, SLANT], [0, -0.35, -1]), [0, -0.05, deep], sa.OPEN, shut, cup=cup, palm=[0, -1, 0], skip=(0,))
    return sa.thumb(net, q, q["p"] + q["r"] @ np.array([0, over[0], 0]) + [0, *over[1:]], front=front, most=50)


def grips(
    root=ROOT, deep=DEEP, to=HERE / "swing_grips.json", over=OVER, front=0.018, cup=6
):  # p: where the middle of the handle at this height lies in the hand
    import stone_axe as sa

    out = []
    with ProcessPoolExecutor(4) as pool:
        orders = [(h, k, root, deep, over, front, cup) for h, k in [(LOW, True)] + [(h, False) for h in HEIGHTS]]
        for (h, k, *_), q in zip(orders, pool.map(_grip, orders), strict=True):
            sa.tell(f"{'left' if k else 'right'} at {h}", q)
            out.append(
                {"high": h, "r": q["r"].round(5).tolist(), "p": q["p"].round(5).tolist(), "at": q["at"].round(2).tolist(), "cup": q["cup"]}
            )
    Path(to).write_text("[\n" + ",\n".join(" " + json.dumps(q) for q in out) + "\n]\n", newline="\n")


class Holds:  # how the hands lie on the handle
    def __init__(self):
        self.left, *self.right = json.loads((HERE / "swing_grips.json").read_text())
        self.r = np.array(self.right[0]["r"])  # the same at every height
        self.high = [q["high"] for q in self.right]
        self.p = np.array([q["p"] for q in self.right])
        self.at = np.array([np.r_[np.ravel(q["at"]), q["cup"]] for q in self.right])

    def of(self, high):  # the right hand at this height -> where the handle lies in it, its fingers
        i = int(np.clip(np.searchsorted(self.high, high, "right") - 1, 0, len(self.high) - 2))
        u = np.clip((high - self.high[i]) / (self.high[i + 1] - self.high[i]), 0, 1)
        return self.p[i] + (self.p[i + 1] - self.p[i]) * u, self.at[i] + (self.at[i + 1] - self.at[i]) * u


JOINS = 0.17  # seconds after RESTS until the left hand is at the handle; then its fingers close
OPENS = np.r_[[0, -20, 0, -40], np.tile([-38, 0, -74, 0], 4), 0.0]  # degrees the left hand is wider open while it comes


def movement(who):  # "eyes" or "body" -> every moment: both hands, the axe, the chest
    import borrow
    import stone_axe as sa

    sa.G = sa.Grips()
    h = Holds()
    body, air, wood, size = {"eyes": (EYES, AIR, WOOD, 1.0), "body": (FIGURE, AIR_BODY, WOOD_BODY, 0.88)}[who]
    m = object.__new__(sa.Movement)
    m.t = np.arange(int(round(END * RATE)) + 1) / RATE
    x = np.zeros((len(m.t), 17 if who == "body" else 11))
    m.told = []
    for keys in (air, wood):
        when, at, last = np.array([k[0] for k in keys]), [], np.zeros(7)
        for k in keys:
            grip = h.r, h.of(k[6])[0] * size
            hips = ()
            if who == "body":
                hips = along(k[0])
                k, hips = (*k[:5], hips[6:], k[6]), hips[:6]
            q = solve(body, grip, k, last, hips)
            last = q.x
            at.append(np.r_[q.x, k[5], k[6], hips])
            r, p, _, s = body.arm(at[-1])
            a, w = r @ grip[0], lies(k[2], k[3])
            m.told.append(
                (
                    k[0],
                    np.linalg.norm(p + r @ grip[1] - k[1]) * 100,
                    *np.degrees(np.arccos(np.clip((a * w).sum(0)[1:], -1, 1))),
                    *q.x[3:7],
                    np.linalg.norm(p - s) / (body.upper + body.lower),
                )
            )
        go = PchipInterpolator(when, np.array(at))
        for i, s in enumerate(m.t):
            if when[0] - 1e-9 <= s and (keys is wood or s < BITES):
                x[i] = go(float(np.clip(s, when[0], when[-1])))
    if who == "body":
        every = np.array([along(s) for s in m.t])
        x[:, 7:10], x[:, 11:] = every[:, 6:], every[:, :6]
        m.hips = every[:, :6] * [1, 1, 1, *np.radians([1, 1, 1])]
    all_ = [body.arm(q) for q in x]
    up = np.zeros((len(m.t), 3))
    if who == "eyes":
        a, b = np.array(LIFTS).T
        up[:, 1] = np.where(
            m.t < BITES - 1e-6,
            PchipInterpolator(a[:5], b[:5])(np.minimum(m.t, CALM)),
            PchipInterpolator(a[6:], b[6:])(np.maximum(m.t, BITES)),
        )
    m.R = [(r, p + y) for (r, p, _, _), y in zip(all_, up, strict=True)]
    m.elbows = np.array([e for _, _, e, _ in all_]) + up
    m.high = x[:, 10]
    held = [h.of(y) for y in m.high]
    m.hangs = np.array(
        [p - h.r[:, 1] * y for (p, _), y in zip(held, m.high, strict=True)]
    )  # where the axe has its origin, in the right hand
    m.axe = [sa.mul(a, (h.r, p * size)) for a, p in zip(m.R, m.hangs, strict=True)]
    m.chest = x[:, 7:10]
    m.joints = x
    slides = np.abs(np.gradient(m.high, 1 / RATE))
    loose = np.r_[[-1.5, 0, -2, -2], np.tile([-3.0, 0, -5, -3], 4), 0.0]
    m.FR = np.array([q for _, q in held]) + np.clip(slides / 0.5, 0, 1)[:, None] * loose  # it slides through a hand that opens a little
    # the left hand: out of the picture, then at the end of the handle, and from READY on it goes where the axe goes
    lr, lp = np.array(h.left["r"]), np.array(h.left["p"]) - np.array(h.left["r"])[:, 1] * h.left["high"]
    mine = sa.M @ lr @ sa.M, sa.M @ lp * size
    grips_ = np.r_[np.ravel(h.left["at"]), h.left["cup"]]
    far = sa.hand([-0.24, -0.52, -0.24], [0.45, 0.35, -0.80], [-0.7, 0.6, 0.1])
    if who == "body":
        far = sa.hand([-0.24, 1.02, -0.22], [0.35, 0.10, -0.93], [-0.9, 0.2, -0.2])
    m.L, m.FL, m.joins = [], [], np.zeros(len(m.t))
    rest = np.r_[sa.LOOSE.ravel(), 4.0]
    for i, s in enumerate(m.t):
        on = sa.mul(m.axe[i], sa.inv(mine))
        u = sa.ease((s - RESTS + 0.03) / (JOINS + 0.03))
        m.joins[i] = u
        near = on[0], on[1] + on[0][:, 1] * 0.055 * (1 - sa.ease((s - RESTS - JOINS * 0.35) / (JOINS * 0.6)))
        m.L.append(sa.mix(far, near, u, (-0.02, 0.03, 0.02)) if u < 1 else near)
        w = borrow.way("wrap", (s - RESTS - JOINS * 0.9) / (READY - RESTS - JOINS * 0.9))
        wide = grips_ + OPENS
        begin = rest + (wide - rest) * sa.ease((s - RESTS) / (JOINS * 0.7))
        m.FL.append(begin + (grips_ - begin) * w)
    m.FL = np.array(m.FL)

    def elbow(i, side, p):
        if side > 0:
            return m.elbows[i]
        if who == "eyes":
            return p + unit(np.array([-0.34, -0.66, 0.0]) - p) * 0.27
        r, sh = body.chest(*m.joints[i][7:])
        sh = sh + r @ np.array([-2 * body.shoulder[0], 0, 0])
        return (sh + p) / 2 + unit(np.array([-0.55, -0.80, 0.10])) * 0.2

    m.elbow = elbow
    return sa, m


def things_(m):
    out = np.array([np.r_[p, Rotation.from_matrix(r).as_quat()] for r, p in m.axe])
    for i in range(1, len(out)):
        if out[i, 3:7] @ out[i - 1, 3:7] < 0:
            out[i, 3:7] *= -1
    return out


def test(a):
    import stone_axe as sa

    row, th = a
    sa.G = sa.G or sa.Grips()
    r = Rotation.from_quat(th[3:7]).as_matrix()
    out = []
    for q in sa.placed(row):
        out.append(max(sa.inside((q.world - th[:3]) @ r, *sa.G.net[k]).max() for k in ("haft",)))
    d = sa.between(*sa.placed(row))
    return np.array([*out, max(d[0].max(), d[1].max())]) * 1e3


def shot(a):
    import stone_axe as sa
    from draw import look as draw
    from PIL import ImageDraw

    row, th, s = a
    sa.G = sa.G or sa.Grips()
    r = Rotation.from_quat(th[3:7]).as_matrix()
    parts = []
    v, f = sa.G.net["haft"]
    parts.append((v @ r.T + th[:3], f, (176, 140, 96)))
    v, f = sa.G.net["head"]
    top = json.loads((GAME / "assets/goods/goods.json").read_text())["stone_axe"]
    at = np.array([0, top["high"][1] - 0.115, 0.012])
    parts.append(((v + at) @ r.T + th[:3], f, (120, 124, 130)))
    for q in sa.placed(row):
        parts.append((q.world, q.net[(q.net < len(q.world)).all(1)], (214, 170, 140)))
        parts.append(((q.b.sleeve.v @ q.r[0].T + q.p[1]) * q.m, q.b.sleeve.tris if q.b.s > 0 else q.b.sleeve.tris[:, ::-1], (60, 56, 62)))
    im = draw(parts, [0, 0, 0], [0, 0, -1], fov=50.0, size=(480, 270))
    ImageDraw.Draw(im).text((6, 4), f"{s:.2f}", fill=(255, 255, 255))
    ImageDraw.Draw(im).ellipse((238, 133, 242, 137), fill=(255, 60, 60))
    return im


def main():
    if sys.argv[1] == "grips":
        grips(*[float(x) for x in sys.argv[2:4]], *sys.argv[4:5], *[tuple(float(x) for x in q.split(",")) for q in sys.argv[5:6]])
        return
    sa, m = movement("eyes")
    if sys.argv[-1] == "told":
        for q in m.told + movement("body")[1].told:
            print("%.2f  off %.1f cm, %.0f and %.0f degrees; elbow %.0f roll %.0f bent %.0f aside %.0f, stretched %.2f" % q)
    rows, th = m.rows(), things_(m)
    if sys.argv[1] == "look":
        from draw import sheet

        a = [float(x) for x in sys.argv[3:6]] or [0, END, END / 23.99]
        when = np.arange(a[0], a[1] + 1e-6, a[2])
        i = np.clip(np.round(when * RATE).astype(int), 0, len(rows) - 1)
        with ProcessPoolExecutor(4) as pool:
            shots = list(pool.map(shot, [(rows[j], th[j], s) for j, s in zip(i, when, strict=True)]))
        sheet([shots[i : i + 4] for i in range(0, len(shots), 4)], sys.argv[2])
        return
    b = movement("body")[1]
    with open(GAME / "craft/swing.bin", "wb") as f:
        f.write(rows.reshape(len(rows), -1).astype("<f4").tobytes())
        f.write(th.astype("<f4").tobytes())
        f.write(b.rows().reshape(len(rows), -1).astype("<f4").tobytes())
        f.write(np.radians(b.chest).astype("<f4").tobytes())
        f.write(np.c_[b.hangs, b.joins].astype("<f4").tobytes())
        f.write(b.hips.astype("<f4").tobytes())
    about = {
        "moments": len(rows),
        "columns": th.shape[1],
        "rate": RATE,
        "rests": RESTS,
        "ready": READY,
        "back": BACK,
        "hits": HITS,
        "calm": CALM,
        "bites": BITES,
        "free": FREE,
        "ends": END,
        "sounds": [["grip", READY - 0.08], ["slide", READY + 0.01], ["free", BITES + 0.17]],
    }
    about = {k: round(v, 4) for k, v in about.items()}
    h = Holds()
    about["grip"] = np.r_[h.of(UP)[0] - h.r[:, 1] * UP, Rotation.from_matrix(h.r).as_quat()].round(5).tolist()
    text = "{\n" + ",\n".join(f" {json.dumps(k)}: {json.dumps(v)}" for k, v in about.items()) + "\n}\n"
    (GAME / "craft/swing.json").write_text(text, newline="\n")
    every = 3
    with ProcessPoolExecutor(4) as pool:
        res = np.array(list(pool.map(test, [(rows[i], th[i]) for i in range(0, len(rows), every)], chunksize=6)))
    if "all" in sys.argv:
        print(np.c_[np.arange(len(res)) * every / RATE, res].round(2).tolist())
    print(
        f"{END:.2f} seconds; left hand in the handle {res[:, 0].max():.1f} mm, right {res[:, 1].max():.1f} mm, one hand in the other {res[:, 2].max():.1f} mm"
    )
    far = []  # does the left arm of the figure reach the handle?
    for i in np.nonzero(b.joins > 0.99)[0][::every]:
        r, sh = FIGURE.chest(*b.joints[i][7:])
        far.append(np.linalg.norm(sh + r @ [-2 * FIGURE.shoulder[0], 0, 0] - b.L[i][1]) / (FIGURE.upper + FIGURE.lower))
    print(
        f"  the left arm of the figure is stretched {max(far):.2f} at most, over 1 it does not reach: {np.mean(np.array(far) > 1) * 100:.0f} % of the time"
    )
    ends = np.array([sleeve_end(sa, rows[i], 0.0) for i in range(0, len(rows), every)])
    for h, n in enumerate(("left", "right")):
        bad = np.nonzero(ends[:, h] > 0.0)[0] * every / RATE
        print(
            f"  open end of the {n} sleeve in the picture: "
            + (f"at {np.round(bad, 2).tolist()}, {ends[:, h].max():.2f}" if len(bad) else "never")
        )


if __name__ == "__main__":
    main()
