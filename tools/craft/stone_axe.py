"""Making the stone axe with two hands, as one movement worked out beforehand: game/craft/stone_axe.bin. The game only plays it, as far as the button has been held.
uv run --with numpy,libigl,scipy,pillow python tools/craft/stone_axe.py grips MODELS [NAME ...]   how the hands hold the things (grips.json), after a change of a model
... stone_axe.py move            works the movement out, writes it, and tests it: does a hand go through the other, or through a thing?
... stone_axe.py props MODELS    the things as they change under the hands (stone_axe_props.bin)
... stone_axe.py look FILE.jpg [from to step]   quick pictures of it, without the game
MODELS: artifacts/asset-lab/building-town/models of the workshop, where the finished axe is. Space of the eyes: metres, x right, y up, -z ahead; one kneels and looks down by TILT."""

import json
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.spatial.transform import Rotation, Slerp

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent / "hands"), str(HERE.parent / "goods")]
import borrow  # noqa: E402
import rhythm  # noqa: E402
import things  # noqa: E402
from collide import between, inside  # noqa: E402
from grips import close, solid, tell, thumb  # noqa: E402
from model import unit  # noqa: E402
from signs import PINCH, basis, bodies  # noqa: E402
from things import MID, PEBBLE, S  # noqa: E402

RATE = 120
LEFT = ("stone", "head", "poll")  # what only the left hand holds
OUT = HERE.parents[1] / "game" / "craft"
EYE, TILT = 0.82, 38.0  # metres of the eyes above the ground while one kneels; degrees one looks down
LOW = -0.13  # the lower end of the handle; set by Grips
LEANS = 0.17  # metres one bends forward to reach the ground
HAMMER = things.HAMMER
UP = 0.13  # metres above the lower end of the grip: there the right hand holds the handle, or its far end would lie outside the picture
M = np.diag([-1.0, 1, 1])
OPEN = [[-6, 0, 0, 0], [4, -5, 10, 5], [4, 0, 10, 5], [4, 4, 10, 5], [4, 9, 10, 5]]
SHUT = [[0, 0, 0, 0], [88, -5, 100, 60], [88, 0, 100, 60], [88, 4, 100, 60], [88, 9, 100, 60]]
FLAT = [[-6, 0, 0, 0], [4, -3, 10, 5], [4, 1, 10, 5], [4, 5, 10, 5], [6, 9, 10, 6]]
BENT = [[0, 0, 0, 0], [80, -3, 60, 35], [80, 1, 60, 35], [80, 5, 60, 35], [80, 9, 60, 35]]
LOOSE = np.array([[0, 5, 8, 12], [16, -5, 24, 14], [18, 0, 26, 15], [20, 4, 28, 16], [22, 9, 30, 17]], float)

STRUCK = [
    [0, 0.006, 0.079],
    [0, 0.026, 0.066],
    [0, -0.024, 0.066],
    [0.006, 0.036, 0.050],
    [-0.006, -0.030, 0.058],
    [0, 0.008, 0.076],
]  # where on the edge of the head each blow falls, on the model of the workshop
STRUCK = (np.array(STRUCK) * S).tolist()

# ---- seconds
TAKES = 0.70  # both hands close on their stones
KNAP = 1.40
BLOW = 0.60
GAPS = (
    0.55,
    0.45,
    0.50,
    1.10,
    0.42,
    0.58,
)  # but no two blows are alike: before the fourth he turns the stone to his eyes, looks, and strikes hardest
FORCE = 1.0, 0.72, 0.88, 1.30, 0.70, 1.05
LIFT = 0.100, 0.150, 0.075  # metres the hammer stone comes up and back for a blow: from the elbow, not from the wrist
GIVES = 0.026  # metres the hand with the stone gives way under a blow
GRIND = KNAP + 6 * BLOW + 0.25
STROKES, STROKE = 6, 0.26  # short and hard, to and fro
DROPS = GRIND + STROKES * STROKE + 0.55  # the hammer stone goes back to the ground
PUFF = DROPS + 0.62  # meanwhile the edge comes before the mouth, and the dust is blown off
WOOD = DROPS + 1.45  # and the branch is taken
SCRAPE = WOOD + 0.75
PEELS, PEEL = 4, 0.56  # two on each side: first the end of the wood, then the rest
PUSH = SCRAPE + PEELS * PEEL + 0.80
SHIFT = PUSH - 0.70  # the stone slides out from the flat fingers to their tips
IN = PUSH + 1.0  # the stone sits
HIGH = 0.030 * S  # so much too high it still sits: the last bit goes with the handle struck on the ground
THUMPS, THUMP = 3, 0.50
DOWN = IN + 0.95  # the first of them begins
CORD = DOWN + THUMPS * THUMP + 0.85
WIND = CORD + 0.70


TOPS = (0.455, 0.290), (0.350, 0.170)  # metres on the handle: from, to


def fr(y, z):  # columns: where x, y, z of a thing point, seen from the hand
    y = unit(np.array(y, float))
    z = np.array(z, float)
    z = unit(z - y * (z @ y))
    return np.stack([np.cross(y, z), y, z], 1)


# ---------------------------------------------------------------- the things and how they are held
def bring(models):
    import pack

    return things.load(pack.Glb(Path(models) / "trades-and-tools/final/trades-and-tools_tools.glb"))


def nets(parts):
    h = things.head(parts)
    v, _, _, _, f = parts[things.WOOD]
    raw = solid(h["raw"] - MID, h["f"])
    return {
        "haft": solid(v * S, f.reshape(-1, 3)),
        "stone": raw,
        "head": solid(h["p"] - MID, h["f"]),
        "poll": solid(h["p"] - MID, h["f"]),
        "ham": (raw[0] / PEBBLE * HAMMER, raw[1]),
    }


def grip(a):
    k, net = a
    if k in LEFT:  # worked out as a right hand: so the thing is mirrored too
        net = net[0] * [-1, 1, 1], net[1][:, ::-1]
    if k == "haft":
        net = net[0] - [0, UP, 0], net[1]
        q = close(net, fr([-1, 0.0, -0.20], [0, -0.35, -1]), [0, -0.05, -0.092], OPEN, SHUT, cup=6, palm=[0, -1, 0], skip=(0,))
        q = thumb(net, q, q["p"] + q["r"] @ np.array([0, 0.055, 0]) + [0, -0.024, -0.012])
        q["p"] = q["p"] - q["r"] @ [0, UP, 0]
        return k, q
    if k == "ham":  # like a pestle: it stands out below the fingers
        q = close(net, fr([0, 0, 1], [0.05, -1, 0]), [-0.002, -0.095, -0.098], OPEN, SHUT, cup=10, palm=[0, -1, 0], skip=(0,))
        return k, thumb(net, q, q["p"] + [-0.033, 0.018, 0.006])
    if k == "poll":  # between the tips of the fingers and the thumb, by its blunt end: the middle stays free for the wood
        e = np.array([0, -np.sin(np.radians(75)), -np.cos(np.radians(75))])
        begin = [[-6, 0, 0, 0], [15, -3, 34, 12], [15, 1, 36, 12], [30, 5, 40, 16], [40, 9, 44, 20]]
        end = [[0, 0, 0, 0], [85, -3, 49, 30], [85, 1, 51, 30], [62, 5, 54, 30], [70, 9, 59, 35]]
        q = close(net, fr([1, 0, 0], e), np.array([-0.006, -0.082, -0.125]) + e * 0.062, begin, end, cup=8, skip=(0,))
        back = [q["p"] + q["r"] @ np.array([x, 0, -0.045 * S]) for x in (-0.014, 0.014)]
        return k, thumb(net, q, max(back, key=lambda v: v[2]))
    # the pebble, and the head it becomes: flat along the fingers, the thumb below, the edge ahead and to the side of the thumb
    q = close(net, fr([1, 0, -0.35], [-0.35, -0.15, -1]), [0, -0.045, -0.165], FLAT, BENT, cup=8, palm=[0, -1, 0], skip=(0,))
    low = [q["p"] + q["r"] @ np.array([x, 0, -0.040]) for x in ((-0.03, 0.03) if k == "stone" else (-0.016, 0.016))]
    return k, thumb(net, q, min(low, key=lambda v: v[1]), least=0)  # the same way round for both: one becomes the other


def solve(models, only):  # only: these grips, the others stay as they are
    n = nets(bring(models))
    with ProcessPoolExecutor(5) as pool:
        done = dict(pool.map(grip, [x for x in n.items() if not only or x[0] in only]))
    for k, g in done.items():
        tell(k, g)
    out = {
        k: {"r": g["r"].round(5).tolist(), "p": g["p"].round(5).tolist(), "at": g["at"].round(2).tolist(), "cup": g["cup"]}
        for k, g in done.items()
    }
    if only:
        out = {**json.loads((HERE / "grips.json").read_text()), **out}
    (HERE / "grips.json").write_text(
        "{\n" + ",\n".join(f"  {json.dumps(k)}: {json.dumps(v)}" for k, v in out.items()) + "\n}\n", newline="\n"
    )
    parts = bring(models)
    np.savez_compressed(
        HERE / "nets.npz",
        **{f"{k}_{i}": a.astype(np.float32 if i == 0 else np.int32) for k, net in n.items() for i, a in enumerate(net)},
        line=things.cord(parts)[1],
    )


# ---------------------------------------------------------------- places: (turn 3x3, place)
def mul(a, b):
    return a[0] @ b[0], a[0] @ b[1] + a[1]


def inv(a):
    return a[0].T, -a[0].T @ a[1]


def ease(u):
    u = np.clip(u, 0, 1)
    return u * u * u * (10 - 15 * u + 6 * u * u)


def mix(a, b, u, rise=(0, 0, 0)):
    r = Slerp([0, 1], Rotation.from_matrix([a[0], b[0]]))(np.clip(u, 0, 1)).as_matrix()
    return r, a[1] + (b[1] - a[1]) * u + np.array(rise) * 4 * u * (1 - u)


def bump(x, wide):
    return np.exp(-((x / wide) ** 2))


class Grips:
    def __init__(self):
        g = json.loads((HERE / "grips.json").read_text())
        self.g = {k: ((np.array(v["r"]), np.array(v["p"])), np.array(v["at"]), v["cup"]) for k, v in g.items()}
        z = np.load(HERE / "nets.npz")
        self.net = {k: (z[k + "_0"].astype(float), z[k + "_1"]) for k in g}
        self.line = z["line"]
        global LOW
        LOW = float(self.net["haft"][0][:, 1].min())

    def thing(self, k, side):  # the thing in the frame of the real hand; the left hand is a mirror, and the head is alike on both cheeks
        r, p = self.g[k][0]
        return (r, p) if side > 0 else (M @ r @ M, M @ p)


G = None


def hand_for(k, side, thing):  # where the hand must be to hold the thing there
    return mul(thing, inv(G.thing(k, side)))


def hand(
    wrist, fing, back
):  # a real hand, right or left: where its fingers point and the back of it looks. For the left one the frame is that of the mirror: x to the thumb
    return basis(fing, back), np.array(wrist, float)


def off(a, much):  # the same hand, but drawn back from what it holds
    return a[0], a[1] + a[0][:, 1] * much


def comes(a, far=0.07):  # over 0.35 s: first off, then on it
    return lambda x: off(a, far * (1 - ease(x / 0.24)))


def goes(a, far=0.07):  # over 0.45 s: the fingers open, then it draws back
    return lambda x: off(a, far * ease((x - 0.13) / 0.32))


def ground(x, ahead, up, lean):  # a place on the ground -> space of the eyes, while one bends down
    return level(np.array([x, up - EYE + lean * 0.75, -ahead + lean]))


def level(r):  # a turn or a place given on flat ground (x right, y up, -z ahead) -> space of the eyes
    t = np.radians(TILT)
    return np.array([[1, 0, 0], [0, np.cos(t), -np.sin(t)], [0, np.sin(t), np.cos(t)]]) @ r


def fist(way, fing):  # the right hand round the handle, whose end points to way
    f = unit(np.array(fing, float))
    x = 0.2 * f - unit(np.array(way, float))
    x = unit(x - f * (x @ f))
    return np.stack([x, np.cross(-f, x), -f], 1)


# ---------------------------------------------------------------- the movement


class Movement:
    def __init__(self):
        self.winding()
        self.END = self.TIGHT + 3.2
        n = int(round(self.END * RATE)) + 1
        self.t = np.arange(n) / RATE
        self.make(n)

    # how fast the cord is wound: evenly round, slower where the way turns
    def winding(self):
        a = G.line
        ang = np.unwrap(np.arctan2(a[:, 2], a[:, 0]))
        cut = np.nonzero(np.linalg.norm(np.diff(a[:, :3], axis=0), axis=1) > 0.02)[0] + 1
        cut = np.nonzero(np.abs(np.diff(a[:, 3])) < 1e-9)[0] + 1
        parts = np.split(np.arange(len(a)), cut)
        self.keys = []  # second, metres of cord, angle, height
        t, last = 0.0, None
        for p in parts:
            x = ang[p]
            if last is not None:
                x = x + 2 * np.pi * np.round((last - x[0]) / 2 / np.pi)
                t += 0.16 + 0.05 * abs(x[0] - last)
            way = np.abs(np.diff(x, prepend=x[0]))
            s = np.cumsum(way) / (2 * np.pi) * 0.33
            for i in p[:: max(len(p) // 40, 1)]:
                j = i - p[0]
                self.keys.append((t + s[j], a[i, 3], x[j], a[i, 1]))
            self.keys.append((t + s[-1], a[p[-1], 3], x[-1], a[p[-1], 1]))
            t += s[-1]
            last = x[-1]
        self.keys = np.array(self.keys)
        keep = np.r_[True, np.diff(self.keys[:, 0]) > 1e-6]
        self.keys = self.keys[keep]
        self.TIGHT = WIND + self.keys[-1, 0] + 0.10

    def make(self, n):
        t = self.t
        lean = LEANS * np.max(
            [
                ease((t - 0.10) / 0.5) * (1 - ease((t - TAKES) / 0.5)),
                ease((t - DROPS + 0.5) / 0.45) * (1 - ease((t - WOOD) / 0.5)),
                0.6 * ease((t - DOWN + 0.5) / 0.45) * (1 - ease((t - CORD + 0.5) / 0.45)),
                0.8 * ease((t - CORD + 0.5) / 0.45) * (1 - ease((t - CORD) / 0.5)),
                ease((t - self.END + 1.3) / 0.6),
            ],
            0,
        )
        self.lean = gaussian_filter1d(lean, 6, mode="nearest")
        away = {
            1: hand([0.26, -0.44, -0.36], [-0.25, 0.10, -0.96], [0.2, 0.95, 0.1]),
            -1: hand([-0.26, -0.44, -0.36], [0.25, 0.10, -0.96], [-0.2, 0.95, 0.1]),
        }
        # ---- things as they lie on the ground, all of them flat
        self.lies = {
            "stone": (level(fr([-1, 0, -0.3], [0.3, 0, -1])), ground(-0.13, 0.62, 0.028 * S, LEANS)),
            "ham": (level(fr([0, 0.7, 0.7], [-1, 0, 0])), ground(0.17, 0.60, 0.035, LEANS)),
            "haft": (level(fr([-1, 0, -0.12], [0, 0, -1])), ground(0.21 + UP, 0.74, 0.022 * S, LEANS)),
        }
        drop = (self.lies["ham"][0], ground(0.34, 0.46, 0.035, LEANS))
        # ---- knapping: the left hand holds the stone, its edge up; the right one strikes from above
        hold = hand([-0.125, -0.195, -0.425], [0.34, 0.42, -0.84], [-0.86, 0.20, -0.30])
        stone0 = mul(hold, G.thing("stone", -1))
        strike = basis([-0.42, 0.34, -0.84], [0.10, 0.90, 0.42])

        def left_knap(x):
            k = x / BLOW
            i = np.floor(k)
            hit, look = 0.0, 0.0
            for j in range(1, 7):  # it gives way at once and comes back slowly
                d = x - j * BLOW
                if d > 0:
                    hit += FORCE[j - 1] * ease(d / 0.045) * (1 - ease((d - 0.045) / 0.20))
            look = ease((k - 3.12) / 0.26) * (1 - ease((k - 3.52) / 0.26))
            roll = lambda q: [0, 14, -10, 20, -16, 8, 4][int(np.clip(q, 0, 6))]  # noqa: E731
            a = roll(i) + (roll(i + 1) - roll(i)) * ease((k - i - 0.05) / 0.5)
            turn_ = (
                Rotation.from_rotvec(np.radians(a) * stone0[0][:, 1]).as_matrix()
                @ Rotation.from_rotvec(np.radians(a * 0.5) * stone0[0][:, 0]).as_matrix()
            )
            tip = Rotation.from_euler("xz", [-7 * hit + 30 * look, -24 * look], degrees=True).as_matrix()  # the wrist bends under it
            return tip @ turn_ @ hold[0], hold[1] + [0.010 * look, -GIVES * hit + 0.035 * look, 0.002 * a / 20 + 0.075 * look]

        def struck(x):  # where on the edge the blow falls
            k = int(np.clip(np.ceil(x / BLOW - 1e-6), 1, 6))
            return np.array(STRUCK[k - 1])

        def contact(x, spot, up):  # the hammer stone above a place of the edge
            s = mul(left_knap(x), G.thing("stone", -1))
            at = s[0] @ spot + s[1]
            ham_r = strike @ G.thing("ham", 1)[0]
            n = unit(s[0][:, 2] + np.array([0.25, 0.35, 0.25]))
            low = -(G.net["ham"][0] @ ham_r.T @ n).min()
            return ham_r, at + n * (low + 0.001) + up

        def right_knap(x):
            k = np.clip(x / BLOW, 0, 6)
            i = np.floor(k - 1e-9)
            u = k - i
            up = np.sin(np.pi * np.clip(u / 0.80, 0, 1) ** 0.8) if u < 0.80 else 0.0
            up = (1 - ((u - 0.42) / 0.42) ** 2) if u < 0.42 else (1 - ((u - 0.42) / 0.58) ** 2.6)
            if i < 1 and u < 0.42:
                up = 1.0 if i < 0 or x < 0.42 * BLOW else up
            a = contact(x, struck(x - 1e-4) if u > 0.25 or i < 1 else struck(x - BLOW * 0.5), 0)
            much = max(up, 0) * FORCE[int(np.clip(i, 0, 5))]
            lift = np.array(LIFT) * [much**1.4, much, much]  # it comes down in a bow, from the side
            tilt_ = Rotation.from_euler("xz", [30 * much, -14 * much], degrees=True).as_matrix()
            return hand_for("ham", 1, (tilt_ @ a[0], a[1] + lift))

        def left_both(x):  # it holds against the stone that grinds
            a = left_knap(min(max(x - 0.15, 0), 6 * BLOW + 0.25))
            g = KNAP - 0.15 + x - GRIND
            on = ease(g / 0.1) * (1 - ease((g - STROKES * STROKE + 0.1) / 0.1))
            return a[0], a[1] + np.array([0.0, 0.004, 0.009]) * np.cos(np.pi * g / STROKE) * on

        def blown(x):  # the edge before the mouth
            a = Rotation.from_euler("xyz", [34, 10 * np.sin(x * 5), -12], degrees=True).as_matrix()
            return a @ hold[0], hold[1] + [0.055, 0.045, 0.085 + 0.01 * np.sin(x * 5)]

        def right_grind(x):
            u = x / STROKE
            y = 0.036 * S * np.cos(np.pi * u)
            a = contact(6 * BLOW, np.array([0.0, y, 0.081 * S - 9.0 / S * y * y]), 0)
            return hand_for("ham", 1, a)

        # ---- the branch: the right fist holds it, it points to the left
        def right_hold(x):
            r = fist([-0.97, 0.16, -0.08], [-0.12, 0.45, -0.85])
            y = r @ np.array([-1, 0, -0.2])
            roll = 38 * (ease((x - 0.1 - PEEL * 1.66) / 0.3) - ease((x - 0.1 - PEELS * PEEL) / 0.5))  # then he turns it to its other side
            sway = np.array([0.004 * np.sin(x * 2.1), 0.003 * np.sin(x * 1.7 + 1), 0])
            k = (x - 0.1) / PEEL  # it pulls against the stone, and is carried along a little
            if 0 < k < PEELS:
                sway = sway + np.array([0.020, -0.006, 0.004]) * np.sin(np.pi * np.clip(k % 1 / 0.66, 0, 1)) ** 2
            a = Rotation.from_rotvec(np.radians(roll) * unit(y)).as_matrix()
            to = r @ (G.g["haft"][0][1] + G.g["haft"][0][0] @ [0, UP, 0])  # from the wrist to the wood: that stays where it is
            return a @ r, np.array([0.265, -0.150, -0.410]) + to - a @ to + sway

        def right_wind(x):
            q = np.interp(x, self.keys[:, 0], self.keys[:, 2])
            f = fist([-0.93, 0.25, -0.27], [-0.20, 0.40, -0.88])
            y = unit(f @ np.array([-1, 0, -0.2]))
            to = f @ (G.g["haft"][0][1] + G.g["haft"][0][0] @ [0, UP, 0])
            on = ease(x / 0.4) * (1 - ease((x - self.TIGHT + WIND) / 0.3))
            a = Rotation.from_rotvec(np.radians(-15 * np.sin(q) * on) * y).as_matrix()  # the wood is rolled against the cord
            return a @ f, np.array([0.275, -0.170, -0.385]) + to - a @ to + 0.007 * np.array([0, np.sin(q), np.cos(q)])

        def right_show(x):  # he turns it before his eyes, then feels its weight: two short swings
            a = Rotation.from_euler("y", 30 * np.sin(x * 3.6), degrees=True).as_matrix()
            w = sum(np.sin(np.pi * np.clip((x - b) / 0.30, 0, 1)) ** 2 for b in (0.80, 1.12))
            a = Rotation.from_euler("x", -20 * w, degrees=True).as_matrix() @ a
            return a @ fist([-0.35, 0.85, -0.20], [-0.72, -0.33, -0.60]), np.array([0.120, -0.225 - 0.035 * w, -0.540])

        # the handle upright, its lower end over the ground. low: metres of that end above it
        stands_ = level(fist([0.60, 0.77, -0.22], [-0.77, 0.22, -0.60]))
        foot = stands_ @ (G.g["haft"][0][0].T @ (np.array([0, LOW, 0]) - G.g["haft"][0][1]))

        def upright(low, lean):
            return stands_, ground(0.16, 0.54, low, lean) - foot

        def right_thump(x):
            k = np.clip(x / THUMP, 0, THUMPS - 1e-6)
            u = k % 1
            up = ease(u / 0.55) * (1 - np.clip((u - 0.55) / 0.27, 0, 1) ** 2) if u < 0.82 else 0.10 * np.sin(np.pi * (u - 0.82) / 0.18)
            return upright(0.004 + (0.085, 0.10, 0.13)[int(k)] * up, LEANS * 0.6)

        lay = (self.lies["haft"][0], ground(0.22 + UP, 0.60, 0.022 * S, LEANS))
        const = lambda a: lambda x: a  # noqa: E731
        end = self.END
        right = [
            (0.0, 0.0, const(away[1]), None),
            (TAKES - 0.30, TAKES + 0.05, comes(hand_for("ham", 1, self.lies["ham"])), (0, 0.05, 0)),
            (KNAP, KNAP + 6 * BLOW, right_knap, (0, 0.03, 0)),
            (GRIND, GRIND + STROKES * STROKE, right_grind, None),
            (DROPS - 0.05, DROPS + 0.40, goes(hand_for("ham", 1, drop)), (0.03, 0.03, 0)),
            (WOOD - 0.30, WOOD + 0.05, comes(hand_for("haft", 1, self.lies["haft"])), (0, 0.05, 0)),
            (SCRAPE - 0.1, IN + 0.5, right_hold, (0, 0.02, 0)),
            (DOWN, DOWN + THUMPS * THUMP, right_thump, None),
            (WIND - 0.1, self.TIGHT + 0.30, lambda x: right_wind(x - 0.1), (0.02, 0.0, -0.27)),
            (end - 2.45, end - 1.00, right_show, None),
            (end - 0.72, end - 0.27, goes(hand_for("haft", 1, lay)), None),
            (end, end, const(away[1]), None),
        ]
        self.R = self.sample(right, 5)
        haft = [mul(a, G.thing("haft", 1)) for a in self.R]
        at = lambda s: haft[int(np.clip(round(s * RATE), 0, n - 1))]  # noqa: E731

        # ---- the left hand works on what the right one holds
        def scrape(x):  # its edge runs along the wood, from the end toward the fist
            i = min(int(x / PEEL), PEELS - 1)
            u = np.clip((x - i * PEEL) / PEEL, 0, 1)
            back = ease((u - 0.62) / 0.38) if i < PEELS - 1 else 0.0
            a, b = TOPS[i % 2]
            then = TOPS[(i + 1) % 2][0]
            y = a + (b - a) * (np.clip(u / 0.62, 0, 1) ** 1.5 * 0.6 + 0.4 * ease(u / 0.62))  # it bites, then it runs
            y = (y + (then - y) * back) * S
            h = at(SCRAPE + x)
            up = h[0].T @ np.array([0.0, 0.80, 0.60])
            out = unit(up * [1, 0, 1])  # that side of the wood which one sees
            slope = np.radians(22)
            z = -np.array([0, 1, 0]) * np.cos(slope) - out * np.sin(slope)
            side = unit(np.cross(np.array([0, 1.0, 0]), out))
            side = side * -np.sign((h[0] @ side)[2])  # the back of the hand up
            tip = np.array([0, y, 0]) + out * (0.0170 * S + 0.050 * np.sin(np.pi * np.clip((u - 0.62) / 0.38, 0, 1)))
            r = fr(side, z)
            return hand_for("head", -1, mul(h, (r, tip - r @ np.array([0, 0, 0.0705 * S]))))

        def seat(x):  # from the end of the split wood down to its place, in two pushes
            u = np.clip(x / (IN - PUSH), 0, 1)
            y = HIGH + (0.128 * S - HIGH) * (1 - 0.55 * ease(u / 0.42) - 0.45 * ease((u - 0.5) / 0.42))
            return hand_for("poll", -1, mul(at(PUSH + x), (np.eye(3), MID + [0, y, 0])))

        pinch = self.pinch_at()

        def wind(x):
            k = self.keys
            q = np.interp(x, k[:, 0], k[:, 2])
            lead = np.sign(np.interp(x + 0.05, k[:, 0], k[:, 2]) - np.interp(x - 0.05, k[:, 0], k[:, 2]) + 1e-9)
            self.lead = getattr(self, "lead", lead) * 0.92 + lead * 0.08
            q = q + 0.75 * self.lead
            h = np.interp(x, k[:, 0], k[:, 3])
            wide = 0.098 * S - 0.012 + 0.026 * max(np.sin(q), 0) ** 2 + 0.014 * max(-np.sin(q), 0) ** 2
            pull = ease((x - (self.TIGHT - WIND)) / 0.16) * (1 - ease((x - (self.TIGHT - WIND) - 0.2) / 0.2))
            wide += 0.07 * pull + 0.022 * np.sin(np.pi * (x % 1.32) / 0.30) ** 2 * (x % 1.32 < 0.30) * (x > 0.6)  # now and then drawn tight
            p = np.array([np.cos(q) * wide, h + 0.035, np.sin(q) * wide])
            w = mul(at(WIND + x), (np.eye(3), p))[1]
            to = at(WIND + x)[1] + at(WIND + x)[0] @ np.array([0, h, 0]) - w
            f = unit(np.array([0.85, 0.25, -0.46]) + 0.45 * unit(to))
            r = basis(f, [-0.40, 0.85, -0.35])
            return r, w - r @ pinch

        wait = hand([-0.260, -0.240, -0.400], [0.70, 0.10, -0.70], [-0.30, 0.90, -0.20])
        aside = hand([-0.250, -0.270, -0.400], [0.50, -0.05, -0.86], [-0.55, 0.82, -0.15])
        down = level(basis([0.25, -0.75, -0.62], [-0.10, 0.60, -0.78]))
        spool = (down, ground(-0.37, 0.60, 0.02, LEANS * 0.8) - down @ pinch)
        left = [
            (0.0, 0.0, const(away[-1]), None),
            (TAKES - 0.30, TAKES + 0.05, comes(hand_for("stone", -1, self.lies["stone"])), (0, 0.05, 0)),
            (KNAP - 0.15, GRIND + STROKES * STROKE, left_both, None),
            (PUFF - 0.22, PUFF + 0.42, blown, None),
            (WOOD, WOOD, const(wait), None),
            (SCRAPE, SCRAPE + PEELS * PEEL, scrape, None),
            (PUSH, IN + 0.45, lambda x: off(seat(x), 0.09 * ease((x - 1.14) / 0.31)), (-0.05, 0.02, 0.05)),
            (DOWN - 0.10, CORD - 0.50, const(aside), (-0.05, 0, 0.05)),
            (CORD - 0.08, CORD + 0.08, const(spool), (-0.05, 0, 0.03)),
            (WIND, self.TIGHT + 0.40, wind, None),
            (end - 1.5, end, const(away[-1]), None),
        ]
        self.L = self.sample(left, 3)
        # ---- fingers: second, which hold, how far open
        row = lambda k, o=0.0: (
            np.r_[(G.g[k][1] * (1 - o) + LOOSE * o).ravel(), G.g[k][2]]
            if k in G.g
            else np.r_[(np.array(PINCH) if k == "pinch" else LOOSE).ravel(), 4.0]
        )  # noqa: E731
        around = np.r_[np.vstack([[30, -40, 0, 4], LOOSE[1:]]).ravel(), 4.0]  # the thumb swings aside, else it goes through the wood
        wide_ = lambda k: around if k == "haft" else row(k, 0.75)  # noqa: E731
        self.FR = self.fingers(
            [
                (0, row("")),
                (TAKES - 0.22, wide_("ham")),
                (TAKES - 0.01, row("ham"), "close"),
                (DROPS - 0.02, row("ham")),
                (DROPS + 0.16, wide_("ham"), "leave"),
                (WOOD - 0.10, wide_("haft")),
                (WOOD + 0.10, row("haft"), "wrap"),
                (end - 0.70, row("haft")),
                (end - 0.48, wide_("haft"), "leave"),
                (end, row("")),
            ]
        )
        knock = [(KNAP + k * BLOW, row("stone") * (1 - k / 6) + row("head") * (k / 6)) for k in range(7)]
        self.FL = self.fingers(
            [
                (0, row("")),
                (TAKES - 0.27, wide_("stone")),
                (TAKES - 0.06, row("stone"), "close"),
                *knock,
                (SHIFT, row("head")),
                (SHIFT + 0.30, 0.3 * (row("head") + row("poll")) / 2 + 0.7 * row("")),
                (PUSH - 0.1, row("poll")),
                (IN - 0.02, row("poll")),
                (IN + 0.16, wide_("poll"), "leave"),
                (CORD - 0.15, row("")),
                (CORD + 0.06, row("pinch"), "pinch"),
                (self.TIGHT + 0.40, row("pinch")),
                (self.TIGHT + 0.65, row(""), "drop"),
                (end, row("")),
            ]
        )

        # ---- and small things: fingers that hold nothing move a little, those round the wood grip anew when it is turned. They only open, never deeper into what they hold
        for i, s in enumerate(t):
            k = ease((s - CORD - 0.3) / 0.3) * (1 - ease((s - self.TIGHT - 0.1) / 0.3))
            self.FL[i, 8:20] += k * 0.7 * borrow.life("rub", s * 0.8)[8:20]
            k = ease((s - WOOD - 0.3) / 0.3) * (1 - ease((s - end + 1.2) / 0.3))
            self.FR[i, 4:20] += k * 0.45 * np.minimum(borrow.life("rolls", s * 0.7), 0)[4:20]

        # ---- where the things are. What lies on the ground stays there while the eyes come nearer
        def rests(a, i):
            d = self.lean[i] - LEANS
            return a[0], a[1] + level(np.array([0, 0.75 * d, d]))

        when = list(enumerate(t))
        laid = end - 0.68
        self.haft = [rests(self.lies["haft"], i) if s < WOOD else (haft[i] if s < laid else rests(lay, i)) for i, s in when]

        def held(s):  # how the stone lies in the left hand
            a = mix(G.thing("stone", -1), G.thing("head", -1), np.clip((s - KNAP) / 6 / BLOW, 0, 1))
            return mix(a, G.thing("poll", -1), ease((s - SHIFT) / (PUSH - 0.1 - SHIFT)))

        sits = np.full(n, HIGH)  # each blow of the handle on the ground drives it farther down
        for k, much in enumerate((0.40, 0.35, 0.25)):
            sits = sits - HIGH * much * ease((t - DOWN - (k + 0.82) * THUMP) / 0.04)
        self.head = [
            rests(self.lies["stone"], i)
            if s < TAKES
            else (mul(self.L[i], held(s)) if s < IN else mul(self.haft[i], (np.eye(3), MID + [0, sits[i], 0])))
            for i, s in when
        ]
        self.ham = [
            rests(self.lies["ham"], i) if s < TAKES else (rests(drop, i) if s > DROPS else mul(self.R[i], G.thing("ham", 1)))
            for i, s in when
        ]
        self.coil = [rests((np.eye(3), ground(-0.37, 0.60, 0.004, LEANS)), i)[1] for i, s in when]
        self.pinch = np.array([a[0] @ pinch + a[1] for a in self.L])
        blows = np.array([sum(np.clip((s - KNAP - (k + 1) * BLOW) / 0.035, 0, 1) for k in range(6)) for s in t])
        self.sides = []  # which side of the wood each stroke clears, in the frame of the axe
        bare = []  # down to which height the bark is off after each stroke
        for k in range(2):
            i = round((SCRAPE + (2 * k + 0.3) * PEEL) * RATE)
            out = self.haft[i][0].T @ np.array([0, 0.8, 0.6])
            self.sides.append(float(np.arctan2(out[2], out[0])))
            y = np.full(n, 0.470 * S)
            for j in (0, 1):
                u = np.clip((t - SCRAPE - (2 * k + j) * PEEL) / PEEL / 0.62, 0, 1)
                y = y + ((0.290, 0.170)[j] - (0.470, 0.290)[j]) * S * (u**1.5 * 0.6 + 0.4 * ease(u))
            bare.append(y - (0.42 * ease((t - SCRAPE - 3.62 * PEEL) / 0.35) if k else 0))
        gap = np.interp(t, [PUSH - 0.05, PUSH + 0.35, IN - 0.2, IN, WIND, WIND + 1.6], [0, 0.85, 1, 0.62, 0.55, 0])
        joined = np.interp(t, [IN - 0.1, IN, WIND, WIND + 1.6], [0, 0.4, 0.4, 1])
        cord = np.interp(t, np.r_[WIND, WIND + self.keys[1:, 0]], self.keys[:, 1])
        inhand = ((t > CORD) & (t < self.TIGHT + 0.42)).astype(float)
        self.work = np.stack([blows, np.clip((t - GRIND) / STROKES / STROKE, 0, 1), *bare, gap, joined, cord, inhand], 1)

    def pinch_at(self):  # between thumb and first finger, in the frame of the real left hand
        b = bodies()[1]
        p = b.pose(np.zeros(3), np.eye(3), np.array([0, 0, 0.25]), PINCH, 4.0)
        tip = [p.p[k] + p.r[k] @ (b.hand.tips[n] - b.hand.heads[k]) for k, n in ((4, "thumb"), (7, "index"))]
        return M @ (tip[0] * 0.5 + tip[1] * 0.5)

    def sample(self, segs, soft):  # pieces with free ways between them. soft: how many moments the corners are rounded over
        out = []
        for s in self.t:
            i = max(j for j, q in enumerate(segs) if q[0] <= s + 1e-9)
            a = segs[i]
            if s <= a[1] + 1e-9 or i == len(segs) - 1:
                out.append(a[2](min(s, a[1]) - a[0]))
                continue
            b = segs[i + 1]
            u = ease((s - a[1]) / (b[0] - a[1]))
            out.append(mix(a[2](a[1] - a[0]), b[2](0.0), u, b[3] or (0, 0, 0)))
        p = gaussian_filter1d(np.array([q[1] for q in out]), soft, axis=0, mode="nearest")
        q = Rotation.from_matrix([q[0] for q in out]).as_quat()
        for i in range(1, len(q)):
            if q[i] @ q[i - 1] < 0:
                q[i] = -q[i]
        r = Rotation.from_quat(unit(gaussian_filter1d(q, soft, axis=0, mode="nearest"))).as_matrix()
        return list(zip(r, p, strict=True))

    def fingers(self, keys):  # (second, the 21 numbers, how they get there: a name of borrow.way; else all fingers at once)
        keys = sorted(keys, key=lambda k: k[0])
        out = np.zeros((len(self.t), 21))
        for i, s in enumerate(self.t):
            j = int(np.clip(np.searchsorted([k[0] for k in keys], s, "right") - 1, 0, len(keys) - 2))
            u = (s - keys[j][0]) / max(keys[j + 1][0] - keys[j][0], 1e-6)
            u = borrow.way(keys[j + 1][2], u) if len(keys[j + 1]) > 2 else ease(u)
            out[i] = keys[j][1] + (keys[j + 1][1] - keys[j][1]) * u
        return out

    def elbow(self, i, side, p):  # it comes from below, out of the picture
        s = self.t[i]
        a = np.array([side * 0.30, -0.62, -0.05])
        if side < 0:  # while the hand works at the end of the wood it reaches round from the left
            a = a + (np.array([-0.55, -0.50, -0.20]) - a) * max(
                ease((s - WOOD) / 0.5) * (1 - ease((s - SHIFT) / 0.5)),
                ease((s - CORD - 0.1) / 0.5) * (1 - ease((s - self.TIGHT - 0.4) / 0.5)),
            )
        return p + unit(a - p) * 0.27

    def rows(self):  # as gestures.gd reads it: both as right hands, left first
        out = np.zeros((len(self.t), 2, 31))
        for i in range(len(self.t)):
            for h, (a, f, side) in enumerate(((self.L[i], self.FL[i], -1), (self.R[i], self.FR[i], 1))):
                r, p = a
                e = self.elbow(i, side, p)
                if side < 0:
                    r, p, e = M @ r @ M, M @ p, M @ e
                out[i, h] = np.concatenate([p, Rotation.from_matrix(r).as_quat(), e, f])
        for h in range(2):
            for i in range(1, len(out)):
                if out[i, h, 3:7] @ out[i - 1, h, 3:7] < 0:
                    out[i, h, 3:7] *= -1
        return out

    def things_(self):
        out = [
            np.concatenate(
                [np.concatenate([a[1], Rotation.from_matrix(a[0]).as_quat()]) for a in (self.head[i], self.haft[i], self.ham[i])]
                + [self.pinch[i], self.work[i], [self.lean[i]], self.coil[i]]
            )
            for i in range(len(self.t))
        ]
        out = np.array(out)
        for o in (3, 10, 17):
            for i in range(1, len(out)):
                if out[i, o : o + 4] @ out[i - 1, o : o + 4] < 0:
                    out[i, o : o + 4] *= -1
        return out


# ---------------------------------------------------------------- does anything go through anything?
def placed(row):
    return [
        bodies()[h].pose(row[h, :3], Rotation.from_quat(row[h, 3:7]).as_matrix(), row[h, 7:10], row[h, 10:30].reshape(5, 4), row[h, 30])
        for h in (0, 1)
    ]


def sleeve_end(row):  # how far the open end of each sleeve reaches into the picture, in half heights of it: 0 or less, one does not see it
    out = []
    for q in placed(row):
        v = q.b.sleeve.v
        end = v[v[:, 2] > v[:, 2].max() - 0.01]
        p = (end @ q.r[0].T + q.p[1]) * q.m
        far = np.maximum(-p[:, 2], 0.05) * np.tan(np.radians(25))
        out.append(np.minimum(1 - np.abs(p[:, 1]) / far, 16 / 9 - np.abs(p[:, 0]) / far).max())
    return out


def test(a):
    row, th, s = a
    global G
    G = G or Grips()
    h = placed(row)
    d = between(*h)
    out = [max(d[0].max(), d[1].max()), d[2].max()]
    lies = {"head": th[:7], "haft": th[7:14], "ham": th[14:21]}
    for k in ("head", "haft", "ham"):
        p, r = lies[k][:3], Rotation.from_quat(lies[k][3:7]).as_matrix()
        v, f = G.net["stone" if k == "head" and s < KNAP + 3 * BLOW else k]
        for q in h:
            out.append(inside((q.world - p) @ r, v, f).max())
    return np.array(out) * 1e3


def played(m):  # when everything happens in the end
    knots = []
    a = KNAP
    for k, gap in enumerate(GAPS):  # up slowly, down fast
        b = KNAP + k * BLOW
        knots += [(b + 0.42 * BLOW, a + 0.58 * gap), (b + BLOW, a + gap)]
        a += gap
    knots += rhythm.gaps(GRIND, GRIND + STROKES * STROKE, (1.25, 0.95, 0.85, 0.85, 0.95, 1.15))
    knots += rhythm.gaps(SCRAPE, SCRAPE + PEELS * PEEL, (1.10, 0.88, 1.12, 0.90))
    many = int((m.TIGHT - WIND - 0.1) / 0.56)
    knots += rhythm.gaps(WIND, m.TIGHT - 0.1, 1 + 0.17 * np.sin(np.arange(many) * 2.4 + 0.6) + 0.08 * np.sin(np.arange(many) * 5.1))
    return rhythm.Rhythm(m.END, knots)


def write(m):
    """The file for the game: first both hands for every moment, then the things; and what the game has to know about it, as a JSON file"""
    OUT.mkdir(exist_ok=True)
    when = played(m)
    rows, th = m.rows(), m.things_()
    flat, th = when.of(rows.reshape(len(rows), -1), RATE, rhythm.HANDS), when.of(th, RATE, (3, 10, 17))
    with open(OUT / "stone_axe.bin", "wb") as f:
        f.write(flat.astype("<f4").tobytes())
        f.write(th.astype("<f4").tobytes())
        f.write(rhythm.back(flat, RATE, gain=1.5, most=16).tobytes())
    spots = []
    for k in range(6):  # where a chip flies off: on the edge of the head, in its own frame
        spots.append([round(when(KNAP + (k + 1) * BLOW), 3), *[round(float(x), 4) for x in STRUCK[k]]])
    on = lambda x: when(float(x))  # noqa: E731
    says = [["knap", x[0] - 0.03] for x in spots] + [["flakes", x[0] + 0.16] for x in spots]
    says += [["rub", on(GRIND + k * STROKE) - 0.06] for k in range(STROKES)]
    says += [["peel", on(SCRAPE + k * PEEL) - 0.12] for k in range(PEELS)]
    says += [["thump", on(DOWN + (k + 0.82) * THUMP) - 0.02] for k in range(THUMPS)]
    says += [["wrap", on(x)] for x in np.arange(WIND + 0.1, m.TIGHT - 0.2, 0.50)]
    says += [
        ["wedge", on(PUSH + 0.15)],
        ["knot", on(m.TIGHT + 0.06)],
    ]  # the wood cracks 0.44 s after its creaking begins: at the second push
    says += [["pick_up", on(x)] for x in (TAKES - 0.05, WOOD, CORD)] + [["put_down", on(x)] for x in (DROPS, m.END - 0.68)]
    about = {
        "makes": "stone_axe",
        "says": "stone axe",
        "needs": {"cobble": 1, "branch": 1, "cord_coil": 1},
        "with": {"hammer_stone": 1},
        "or": {"hammer_stone": "cobble"},
        "parts": ["cobble", "branch", "cord_coil", "cord_coil", "hammer_stone"],
        "moments": len(rows),
        "columns": th.shape[1],
        "rate": RATE,
        "eye": EYE,
        "tilt": TILT,
        "sides": [round(x, 3) for x in m.sides],
        "split": things.SPLIT,
        "large": S,
        "edge": 0.0705 * S,
        "scrapes": [round(when(SCRAPE + k * PEEL), 3) for k in range(PEELS + 1)],
        "holds": {
            k: [round(when(x), 3) for x in v] for k, v in {"head": (TAKES, IN), "haft": (WOOD, m.END - 0.68), "ham": (TAKES, DROPS)}.items()
        },
        "puff": round(when(PUFF), 3),
        "chips": spots,
        "sounds": sorted(
            ([n, round(float(x), 3)] for n, x in says),
            key=lambda q: q[1],
        ),
    }
    (OUT / "stone_axe.json").write_text(
        "{\n" + ",\n".join(f" {json.dumps(k)}: {json.dumps(v)}" for k, v in about.items()) + "\n}\n", newline="\n"
    )
    return flat.reshape(rows.shape), th


def props(models):
    """The things while they are worked on: every point knows where it lay before and where it lies in the end (game/craft/work.gdshader)"""
    parts = bring(models)
    import pack

    coil = things.coil(pack.Glb(Path(models) / "trades-and-tools/final/trades-and-tools_materials.glb"))
    h, w, (c, line, _) = things.head(parts), things.handle(parts), things.cord(parts)
    for x in (h["p"], h["raw"]):
        x -= MID
    blob = bytearray()
    for q in (h, w, c, coil[0]):
        n = len(q["p"])
        by = q["when"] if q["when"].ndim == 2 else np.zeros((n, 6))
        one = q["when"] if q["when"].ndim == 1 else np.zeros(n)
        col = np.concatenate([q["c"], np.ones((n, 4 - q["c"].shape[1]))], 1)
        blob += np.array([n, q["f"].size], "<u4").tobytes()
        more = [np.c_[q["raw"], q["more"]], np.c_[q["raw_n"], one], np.c_[q["raw_uv"], by[:, :2]], by[:, 2:]]
        for a in [q["p"], q["n"], q["uv"], col, *more]:
            blob += np.ascontiguousarray(a).astype("<f4").tobytes()
        blob += np.ascontiguousarray(q["f"][:, [0, 2, 1]]).astype("<i4").tobytes()
    for a in (line, coil[1]):  # the middle of the cord: x y z, metres from its beginning
        blob += np.array([len(a)], "<u4").tobytes() + a.astype("<f4").tobytes()
    (OUT / "stone_axe_props.bin").write_bytes(blob)
    print(f"props: {len(blob) / 1e6:.1f} MB, cord {line[-1, 3]:.2f} m")


def main():
    global G
    if sys.argv[1] == "grips":
        solve(sys.argv[2], sys.argv[3:])
        return
    if sys.argv[1] == "props":
        props(sys.argv[2])
        return
    G = Grips()
    m = Movement()
    if sys.argv[1] == "move":
        rows, th = write(m)
        every = 6
        with ProcessPoolExecutor(6) as pool:
            res = np.array(list(pool.map(test, [(rows[i], th[i], m.t[i]) for i in range(0, len(rows), every)], chunksize=8)))
        names = ["hand in hand", "sleeves", "left in head", "right in head", "left in haft", "right in haft", "left in ham", "right in ham"]
        print(f"{m.END:.2f} seconds, {len(rows)} moments, every {every}th tested")
        for k, n in enumerate(names):
            bad = np.nonzero(res[:, k] > 2.0)[0] * every / RATE
            print(
                f"  {n}: {res[:, k].max():.1f} mm"
                + (
                    f", most at {res[:, k].argmax() * every / RATE:.2f}, over 2 mm at {np.round(bad[:: max(len(bad) // 12, 1)], 2).tolist()} ({len(bad)})"
                    if len(bad)
                    else ""
                )
            )
        ends = np.array([sleeve_end(rows[i]) for i in range(0, len(rows), every)])
        for h, n in enumerate(("left", "right")):
            bad = np.nonzero(ends[:, h] > 0.0)[0] * every / RATE
            print(
                f"  open end of the {n} sleeve in the picture: "
                + (
                    f"at {np.round(bad[:: max(len(bad) // 12, 1)], 2).tolist()} ({len(bad)}), {ends[:, h].max():.2f}"
                    if len(bad)
                    else "never"
                )
            )
        v = np.linalg.norm(np.diff(rows[:, :, :3], axis=0), axis=2) * RATE
        print("fastest", v.max(0).round(1), "m/s at", m.t[v.argmax(0)])
    else:
        rows, th = m.rows(), m.things_()
        look(m, rows, th, sys.argv[2], [float(x) for x in sys.argv[3:6]] or [0, m.END, m.END / 23.99])


def shot(a):
    row, th, s = a
    global G
    G = G or Grips()
    from draw import look as draw
    from PIL import ImageDraw

    skin, line = (214, 170, 140), G.line
    parts = []
    for q in placed(row):
        parts.append((q.world, q.net[(q.net < len(q.world)).all(1)], skin))
        parts.append(((q.b.sleeve.v @ q.r[0].T + q.p[1]) * q.m, q.b.sleeve.tris if q.b.s > 0 else q.b.sleeve.tris[:, ::-1], (60, 56, 62)))
    for k, o, c in (("head", 0, (140, 140, 135)), ("haft", 7, (170, 130, 80)), ("ham", 14, (120, 118, 112))):
        v, f = G.net["stone" if k == "head" and s < KNAP + 3 * BLOW else k]
        parts.append((v @ Rotation.from_quat(th[o + 3 : o + 7]).as_matrix().T + th[o : o + 3], f, c))
    if th[31]:
        j = np.searchsorted(line[:, 3], th[30]).clip(0, len(line) - 1)
        a = Rotation.from_quat(th[10:14]).as_matrix() @ line[j, :3] + th[7:10]
        b = th[21:24]
        parts.append(
            (np.array([a, b, b + [0, 0.004, 0], a + [0, 0.004, 0]]), np.array([[0, 1, 2], [0, 2, 3], [0, 2, 1], [0, 3, 2]]), (220, 180, 90))
        )
    im = draw(parts, [0, 0, 0], [0, 0, -1], fov=50.0, size=(480, 270))
    ImageDraw.Draw(im).text((6, 4), f"{s:.2f}", fill=(255, 255, 255))
    return im


def look(m, rows, th, path, span):
    from draw import sheet

    when = np.arange(span[0], span[1] + 1e-6, span[2])
    with ProcessPoolExecutor(6) as pool:
        i = np.clip(np.round(when * RATE).astype(int), 0, len(rows) - 1)
        shots = list(pool.map(shot, [(rows[j], th[j], s) for j, s in zip(i, when, strict=True)]))
    sheet([shots[i : i + 4] for i in range(0, len(shots), 4)], path)


if __name__ == "__main__":
    main()
