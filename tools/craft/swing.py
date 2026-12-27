"""The stone axe in the right hand (game/craft/held.gd): it comes up, rests, swings, and either cuts the air or bites. One movement for every tool of this shape.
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
UP = 0.02  # metres over the origin of the axe: there the fist sits, a hand's width from the lower end
RESTS = 0.42  # until then it comes up. Backwards it is put away
BACK = RESTS + 0.34  # the farthest point behind the shoulder
HITS = BACK + 0.15  # the edge is where one looks
CALM = HITS + 0.62  # and it is back at rest, when it met nothing
BITES = CALM + 0.10  # from here on the same again from the moment HITS, but it sticks
FREE = BITES + 0.16  # it is wrenched loose
END = BITES + 0.70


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
        self, turn, lean, side
    ):  # degrees: the right shoulder goes back, the chest forward, to the right. Shared by three bones, as in figure/arms.gd
        r, p = np.eye(3), np.zeros(3)
        one = Rotation.from_euler("YXZ", [-turn / 3, -lean / 3, -side / 3], degrees=True).as_matrix()
        for q in self.spine:
            p, r = p + r @ (q - one @ q), r @ one
        return r, r @ self.shoulder + p

    def arm(
        self, x
    ):  # x: fist's wrist 3, elbow, roll, bent, aside, chest 3 -> hand (r, p), elbow, shoulder. elbow: degrees it is lifted outwards from hanging straight down
        r, s = self.chest(*x[7:10])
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


def solve(body, grip, key, start):  # one moment -> the joints
    _, fist, way, edge, lifted, chest = key
    want = lies(way, edge)

    def off(x):
        r, p, _, s = body.arm(np.r_[x, chest])
        a = r @ grip[0]
        return np.r_[
            (p + r @ grip[1] + a @ [0, UP, 0] - fist) / 0.05,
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


# second, where the fist is, where the handle points, where the edge looks, how far the elbow is lifted, the chest: right shoulder back, forward, to the side
# Before the own eyes: metres from the eyes. The shoulder lies farther ahead than a real one, or the hand would stay below the picture
EYES = Body((0.20, -0.20, -0.09), 0.30, 0.28, [(0, -0.60, 0.05), (0, -0.48, 0.05), (0, -0.36, 0.05)])
CARRY = (0.275, -0.255, -0.515), (-0.12, 0.86, -0.50), (-0.35, -0.40, -0.85), 25, (0, 0, 0)
CHOP = (0.150, -0.235, -0.590), (-0.20, 0.50, -0.84), (-0.50, -0.78, -0.36), 35, (-14, 4, 0)
AIR = [
    (0.00, (0.33, -0.66, -0.34), (-0.10, 0.70, -0.70), (-0.2, -0.65, -0.73), 25, (0, 0, 0)),
    (RESTS, *CARRY),
    (RESTS + 0.16, (0.310, -0.150, -0.420), (0.00, 0.99, 0.10), (-0.30, 0.05, -0.95), 50, (14, -2, 0)),
    (BACK, (0.330, -0.020, -0.300), (0.12, 0.62, 0.78), (-0.25, 0.75, -0.60), 72, (28, -4, 0)),
    (BACK + 0.07, (0.270, -0.055, -0.430), (0.05, 0.99, 0.05), (-0.35, 0.05, -0.93), 62, (8, 0, 0)),
    (HITS, *CHOP),
    (HITS + 0.07, (0.040, -0.500, -0.500), (-0.40, -0.35, -0.85), (-0.45, -0.75, 0.50), 40, (-26, 8, 0)),
    (HITS + 0.18, (0.000, -0.690, -0.360), (-0.55, -0.70, -0.45), (-0.35, -0.40, 0.85), 40, (-28, 9, 0)),
    (HITS + 0.40, (0.190, -0.490, -0.440), (-0.30, 0.55, -0.78), (-0.35, -0.70, -0.62), 30, (-8, 3, 0)),
    (CALM, *CARRY),
    (CALM + 0.05, *CARRY),
]
# On the figure that others see: metres from the middle of its feet
FIGURE = Body((0.192, 1.524, 0.004), 0.281, 0.277, [(0, 1.144, 0.024), (0, 1.265, 0.043), (0, 1.388, 0.043)])
CARRY_BODY = (0.250, 1.250, -0.330), (-0.14, 0.86, -0.50), (-0.35, -0.40, -0.85), 12, (0, 2, 0)
CHOP_BODY = (0.080, 1.330, -0.560), (-0.30, 0.30, -0.90), (-0.50, -0.84, -0.12), 30, (-20, 12, -2)
AIR_BODY = [
    (0.00, (0.300, 0.900, -0.120), (-0.05, 0.10, -0.99), (0.0, -0.99, -0.10), 5, (0, 0, 0)),
    (RESTS, *CARRY_BODY),
    (RESTS + 0.16, (0.340, 1.480, -0.270), (0.00, 0.98, 0.15), (-0.30, 0.10, -0.95), 40, (18, -2, 1)),
    (BACK, (0.350, 1.720, -0.030), (0.05, 0.50, 0.86), (-0.20, 0.83, -0.50), 75, (34, -6, 3)),
    (BACK + 0.07, (0.310, 1.680, -0.270), (0.05, 0.98, 0.15), (-0.30, 0.15, -0.93), 62, (10, 2, 0)),
    (HITS, *CHOP_BODY),
    (HITS + 0.07, (-0.070, 1.060, -0.470), (-0.50, -0.45, -0.74), (-0.40, -0.65, 0.64), 35, (-32, 18, -3)),
    (HITS + 0.18, (-0.130, 0.930, -0.300), (-0.70, -0.66, -0.25), (-0.30, -0.05, 0.95), 35, (-36, 20, -3)),
    (HITS + 0.40, (0.130, 1.130, -0.380), (-0.35, 0.50, -0.79), (-0.35, -0.70, -0.62), 22, (-12, 8, -1)),
    (CALM, *CARRY_BODY),
    (CALM + 0.05, *CARRY_BODY),
]


def _stuck(chop, carry):  # it bites: sinks in, trembles, is wrenched loose and comes back
    fist, way, edge, lifted, chest = chop
    at = lambda *d: tuple(np.array(fist) + d)  # noqa: E731
    turned = lambda up: tuple(np.array(way) + [0, up, 0])  # noqa: E731
    return [
        (BITES, fist, way, edge, lifted, chest),
        (BITES + 0.035, at(-0.006, -0.016, -0.006), turned(-0.015), edge, lifted, chest),
        (BITES + 0.09, at(-0.002, -0.008, 0.0), turned(-0.005), edge, lifted, chest),
        (FREE, at(0.012, -0.010, 0.030), turned(0.10), edge, lifted, tuple(np.array(chest) * 0.6)),
        (FREE + 0.14, at(0.075, 0.015, 0.090), turned(0.35), edge, 28, tuple(np.array(chest) * 0.2)),
        (END, *carry),
    ]


WOOD = _stuck(CHOP, CARRY)
WOOD_BODY = _stuck(CHOP_BODY, CARRY_BODY)


SLANT = (
    -0.42
)  # the handle lies aslant in the hand, from the ball of the little finger to the forefinger: so it points forward with a straight wrist
ROOT, DEEP = (
    45,
    -0.074,
)  # degrees the fingers bend at most at their roots, so that they close round the handle and do not only lean on it; how deep it lies in the hand


OVER = (0.035, -0.034, -0.016)  # where the thumb wants to lie: along the handle, out of the palm, to the fingertips


def grips(root=ROOT, deep=DEEP, to=HERE / "swing_grips.json", over=OVER, front=0.018, cup=6):
    import stone_axe as sa

    g = sa.Grips()
    v, f = g.net["haft"]
    net = v - [0, UP, 0], f
    shut = [sa.SHUT[0]] + [[root + 3 * k, *q[1:]] for k, q in enumerate(sa.SHUT[1:])]
    q = sa.close(net, sa.fr([-1, 0.0, SLANT], [0, -0.35, -1]), [0, -0.05, deep], sa.OPEN, shut, cup=cup, palm=[0, -1, 0], skip=(0,))
    q = sa.thumb(net, q, q["p"] + q["r"] @ np.array([0, over[0], 0]) + [0, *over[1:]], front=front, most=50)
    q["p"] = q["p"] - q["r"] @ [0, UP, 0]
    sa.tell("axe", q)
    out = {"r": q["r"].round(5).tolist(), "p": q["p"].round(5).tolist(), "at": q["at"].round(2).tolist(), "cup": q["cup"]}
    Path(to).write_text(json.dumps(out) + "\n", newline="\n")


def movement(who):  # "eyes" or "body" -> every moment: both hands, the axe, the chest
    import stone_axe as sa

    sa.G = sa.Grips()
    g = json.loads((HERE / "swing_grips.json").read_text())
    grip = np.array(g["r"]), np.array(g["p"])
    body, air, wood = {"eyes": (EYES, AIR, WOOD), "body": (FIGURE, AIR_BODY, WOOD_BODY)}[who]
    m = object.__new__(sa.Movement)
    m.t = np.arange(int(round(END * RATE)) + 1) / RATE
    x = np.zeros((len(m.t), 10))
    m.told = []
    for keys in (air, wood):
        when, at, last = np.array([k[0] for k in keys]), [], np.zeros(7)
        for k in keys:
            q = solve(body, grip, k, last)
            last = q.x
            at.append(np.r_[q.x, k[5]])
            r, p, _, s = body.arm(at[-1])
            a, w = r @ grip[0], lies(k[2], k[3])
            m.told.append(
                (
                    k[0],
                    np.linalg.norm(p + r @ grip[1] + a @ [0, UP, 0] - k[1]) * 100,
                    *np.degrees(np.arccos(np.clip((a * w).sum(0)[1:], -1, 1))),
                    *q.x[3:7],
                    np.linalg.norm(p - s) / (body.upper + body.lower),
                )
            )
        go = PchipInterpolator(when, np.array(at))
        for i, s in enumerate(m.t):
            if when[0] - 1e-9 <= s and (keys is wood or s < BITES):
                x[i] = go(float(np.clip(s, when[0], when[-1])))
    all_ = [body.arm(q) for q in x]
    m.R = [(r, p) for r, p, _, _ in all_]
    m.elbows = np.array([e for _, _, e, _ in all_])
    m.axe = [sa.mul(a, grip) for a in m.R]
    m.chest = x[:, 7:10]
    m.joints = x
    far = sa.hand([-0.30, -0.55, -0.20], [0.25, 0.10, -0.96], [-0.2, 0.95, 0.1])
    m.L = [far] * len(m.t)
    m.elbow = lambda i, side, p: m.elbows[i] if side > 0 else p + unit(np.array([-0.36, -0.70, 0.02]) - p) * 0.27
    q = np.r_[np.array(g["at"]).ravel(), g["cup"]]
    loose = np.r_[sa.LOOSE.ravel(), 4.0]
    m.FR = m.fingers([(0, q), (END, q)])
    m.FL = m.fingers([(0, loose), (END, loose)])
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
    return np.array(out) * 1e3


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
    about = {
        "moments": len(rows),
        "columns": th.shape[1],
        "rate": RATE,
        "rests": RESTS,
        "back": BACK,
        "hits": HITS,
        "calm": CALM,
        "bites": BITES,
        "free": FREE,
        "ends": END,
    }
    about = {k: round(v, 4) for k, v in about.items()}
    g = json.loads((HERE / "swing_grips.json").read_text())
    about["grip"] = np.r_[g["p"], Rotation.from_matrix(g["r"]).as_quat()].round(5).tolist()
    text = "{\n" + ",\n".join(f" {json.dumps(k)}: {json.dumps(v)}" for k, v in about.items()) + "\n}\n"
    (GAME / "craft/swing.json").write_text(text, newline="\n")
    every = 3
    with ProcessPoolExecutor(4) as pool:
        res = np.array(list(pool.map(test, [(rows[i], th[i]) for i in range(0, len(rows), every)], chunksize=6)))
    if "all" in sys.argv:
        print(np.c_[np.arange(len(res)) * every / RATE, res].round(2).tolist())
    print(f"{END:.2f} seconds; left hand in the handle {res[:, 0].max():.1f} mm, right {res[:, 1].max():.1f} mm")
    ends = np.array([sleeve_end(sa, rows[i], 0.0) for i in range(0, len(rows), every)])
    for h, n in enumerate(("left", "right")):
        bad = np.nonzero(ends[:, h] > 0.0)[0] * every / RATE
        print(
            f"  open end of the {n} sleeve in the picture: "
            + (f"at {np.round(bad, 2).tolist()}, {ends[:, h].max():.2f}" if len(bad) else "never")
        )


if __name__ == "__main__":
    main()
