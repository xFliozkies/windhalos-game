"""Twisting long grass into cord, kneeling, with nothing but the fingers (game/craft/twist.gd). The right hand rolls two strands away from the body and lays them over each other, the left one holds what is done and draws it on; it falls into a coil.
P="uv run --no-project --with numpy,libigl,scipy,pillow python tools/craft/twist.py"
$P move [all]      works the movement out, writes it (game/craft/cord_coil.*), and tests it
$P look FILE.jpg [from to step]   quick pictures of it, without the game
Space of the eyes, places on the ground and the way one kneels are those of stone_axe.py. The same movement is for whatever is twisted: cord, rope."""

import json
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.spatial.transform import Rotation

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent / "hands"), str(HERE.parent / "goods")]
import borrow  # noqa: E402
import grass  # noqa: E402
import rhythm  # noqa: E402
import stone_axe as sa  # noqa: E402
from model import unit  # noqa: E402
from pull import rim  # noqa: E402
from signs import PINCH, basis  # noqa: E402
from stone_axe import EYE, LEANS, RATE, TILT, M, ease, ground, level  # noqa: E402

OUT = HERE.parents[1] / "game" / "craft"
MANY = 3  # handfuls
TAKES = 0.75  # both hands have the ends of the grass
WORK = 1.75
TURN = 0.52  # seconds for each turn of the fingers
TURNS = 13
GAPS = 1.15, 0.88, 0.84, 1.22, 0.95, 0.80, 0.90, 1.28, 0.92, 0.82, 1.20, 0.90, 1.14  # so long is each of them against the others
FEEDS = 3, 7, 10  # after these the fingers take hold farther along the grass, and the left hand draws the cord tight
DONE = WORK + TURNS * TURN
TIGHT = DONE + 0.10  # drawn tight once more
DOWN = TIGHT + 1.05  # the end is laid to the coil
END = DOWN + 0.75
COIL = (-0.27, 0.60)  # where the cord gathers: to the right, ahead
LEFT = np.array([-0.050, -0.134, -0.420])  # what the fingers of each hand hold, while they work
RIGHT = np.array([0.050, -0.127, -0.415])


def lies(j):  # a handful on the ground: its lower end toward the middle, the stalks to the right
    y = np.array([0.95, 0, -0.26 - 0.10 * (j - 1)])
    r = np.stack([np.cross(unit(y), [0, 1.0, 0]) * -1, unit(y), [0, 1.0, 0]], 1)
    r = r if np.linalg.det(r) > 0 else r * [-1, 1, 1]
    return level(r), ground(0.20 + 0.015 * j, 0.52 + 0.085 * j, 0.022, LEANS)


def away(side):
    return sa.hand([side * 0.26, -0.44, -0.36], [-side * 0.25, 0.10, -0.96], [side * 0.2, 0.95, 0.1])


def movement():
    m = object.__new__(sa.Movement)
    m.END = END
    n = int(round(END * RATE)) + 1
    t = m.t = np.arange(n) / RATE
    lean = LEANS * np.max([ease((t - 0.10) / 0.5) * (1 - ease((t - TAKES) / 0.6)), ease((t - TIGHT - 0.35) / 0.5)], 0)
    m.lean = gaussian_filter1d(lean, 6, mode="nearest")
    m.elbow = lambda i, side, p: p + unit(np.array([side * 0.34, -0.60, -0.05]) - p) * 0.27
    tip = {-1: m.pinch_at()}
    tip[1] = M @ tip[-1]
    hold = lambda side, r, p: (r, np.array(p) - r @ tip[side])  # noqa: E731   the hand whose fingertips are there
    k = lambda x: np.clip(x / TURN, 0, TURNS)  # noqa: E731

    def feeds(x):  # 0, and 1 when the right hand is farthest out
        return sum(np.exp(-(((x / TURN - j - 0.82) / 0.24) ** 2)) for j in FEEDS)

    def right(x):  # rolls away from the body, lets go a little, comes back
        q = k(x)
        u = q - np.floor(q) if q < TURNS else 0.0
        go, back = ease(u / 0.58), ease((u - 0.62) / 0.38)
        a = go - back
        f = unit(np.array([-0.78, 0.30, -0.55]))
        r = Rotation.from_rotvec(np.radians(-30 + 58 * a) * np.array([-1.0, 0.1, 0])).as_matrix() @ basis(f, [0.45, 0.82, -0.35])
        orbit = np.array([0.008 * np.sin(np.pi * u), 0.016 * np.sin(2 * np.pi * u), -0.020 * a])
        orbit = orbit + np.array([0.050, -0.010, 0.012]) * feeds(x)
        return hold(1, r, RIGHT + orbit + [0.004 * np.sin(x * 1.3), 0, 0])

    def left(x):  # draws the cord on, a finger's width with each turn
        q = k(x)
        u = q - np.floor(q) if q < TURNS else 0.0
        draw = ease((u - 0.60) / 0.30) - ease(u / 0.55) if q >= 1 else -ease(u / 0.55) + ease((u - 0.60) / 0.30)
        f = unit(np.array([0.80, 0.24, -0.50]))
        r = Rotation.from_rotvec(np.radians(9 * np.sin(2 * np.pi * u)) * np.array([1.0, 0, 0])).as_matrix() @ basis(f, [-0.42, 0.84, -0.33])
        return hold(
            -1,
            r,
            LEFT + [-0.012 * draw - 0.026 * feeds(x - 0.05), 0.006 * np.sin(2 * np.pi * u) + 0.006 * feeds(x), 0.004 * np.sin(x * 1.1)],
        )

    end = TURNS * TURN
    pull = lambda x: ease(x / 0.16) * (1 - ease((x - 0.24) / 0.22))  # noqa: E731
    grab = level(basis([-0.25, -0.75, -0.62], [0.10, 0.60, -0.78]))
    grab_l = level(basis([0.45, -0.70, -0.55], [-0.10, 0.62, -0.78]))
    pile = ground(0.045, 0.62, 0.030, LEANS)
    put = ground(COIL[0] + 0.09, COIL[1] - 0.03, 0.030, LEANS)
    const = lambda a: lambda x: a  # noqa: E731
    m.R = m.sample(
        [
            (0.0, 0.0, const(away(1)), None),
            (TAKES - 0.10, TAKES + 0.05, const(hold(1, grab, pile + [0.045, 0, 0])), (0.03, 0.05, 0)),
            (WORK, DONE, right, (0, 0.02, 0)),
            (TIGHT, TIGHT + 0.46, lambda x: (right(end)[0], right(end)[1] + np.array([0.055, 0.008, 0.01]) * pull(x)), None),
            (END - 0.35, END, const(away(1)), None),
        ],
        3,
    )
    m.L = m.sample(
        [
            (0.0, 0.0, const(away(-1)), None),
            (TAKES - 0.05, TAKES + 0.10, const(hold(-1, grab_l, pile + [-0.045, 0, 0.0])), (-0.03, 0.05, 0)),
            (WORK, DONE, left, (0, 0.02, 0)),
            (TIGHT, TIGHT + 0.46, lambda x: (left(end)[0], left(end)[1] + np.array([-0.055, 0.008, 0.01]) * pull(x)), None),
            (DOWN - 0.05, DOWN + 0.05, const(hold(-1, level(basis([0.25, -0.75, -0.62], [-0.10, 0.60, -0.78])), put)), (-0.02, 0.03, 0)),
            (END, END, const(away(-1)), None),
        ],
        3,
    )
    row = np.r_[np.array(PINCH, float).ravel(), 4.0]
    loose = np.r_[sa.LOOSE.ravel(), 4.0]
    keys = [(0, loose), (TAKES - 0.18, 0.4 * row + 0.6 * loose), (TAKES + 0.03, row, "pinch")]
    m.FL = m.fingers([*keys, (DOWN + 0.02, row), (DOWN + 0.27, loose, "drop"), (END, loose)])
    m.FR = m.fingers([*keys, (TIGHT + 0.46, row), (TIGHT + 0.72, loose, "drop"), (END, loose)])
    for i, s in enumerate(t):  # the thumb and the first finger rub against each other
        if WORK < s < DONE:
            u = (s - WORK) / TURN % 1
            a = ease(u / 0.58) - ease((u - 0.62) / 0.38)
            m.FR[i, 4] += 11 * (a - 0.5) * min((s - WORK) / 0.2, 1) * min((DONE - s) / 0.2, 1)  # the first finger bends and stretches
            m.FR[i, 6] -= 14 * (a - 0.5) * min((s - WORK) / 0.2, 1) * min((DONE - s) / 0.2, 1)

        k = ease((s - TAKES - 0.2) / 0.3) * (1 - ease((s - TIGHT) / 0.3))  # and the others are never quite still
        m.FR[i, 8:20] += k * 0.9 * borrow.life("rub", s)[8:20]
        m.FL[i, 8:20] += k * 0.8 * borrow.life("rub", s * 0.85 + 1.3)[8:20]

    def rests(a, i):  # what lies on the ground stays there while the eyes come nearer
        d = m.lean[i] - LEANS
        return a[0], a[1] + level(np.array([0, 0.75 * d, d]))

    m.lies = [[rests(lies(j), i) for i in range(n)] for j in range(MANY)]
    m.coil = np.array([rests((np.eye(3), ground(*COIL, 0.004, LEANS)), i)[1] for i in range(n)])
    m.tips = {side: np.array([a[0] @ tip[side] + a[1] for a in (m.L if side < 0 else m.R)]) for side in (-1, 1)}
    m.much = np.clip((t - WORK - 0.25) / (DONE - WORK - 0.25), 0, 1)  # of the cord
    m.inhand = ((t > TAKES + 0.02) & (t < TIGHT + 0.46)).astype(float)
    m.turned = np.cumsum(np.r_[0, np.diff(np.array([ease(((s - WORK) / TURN % 1) / 0.58) if WORK < s < DONE else 0 for s in t])).clip(0)])
    return m


def things_(m):
    out = np.array(
        [
            np.r_[
                np.concatenate([np.r_[q[i][1], Rotation.from_matrix(q[i][0]).as_quat()] for q in m.lies]),
                m.tips[-1][i],
                m.tips[1][i],
                m.much[i],
                m.inhand[i],
                m.turned[i],
                m.lean[i],
                m.coil[i],
            ]
            for i in range(len(m.t))
        ]
    )
    return out


def sleeve_end(row):
    out = []
    for q in sa.placed(row):
        p = (q.b.sleeve.v[rim(q.b.sleeve)] @ q.r[0].T + q.p[1]) * q.m
        far = np.maximum(-p[:, 2], 0.05) * np.tan(np.radians(25))
        out.append(np.where(p[:, 2] < 0, np.minimum(1 - np.abs(p[:, 1]) / far, 16 / 9 - np.abs(p[:, 0]) / far), -1).max())
    return out


def test(row):
    from collide import between

    d = between(*sa.placed(row))
    return np.array([max(d[0].max(), d[1].max()), d[2].max()]) * 1e3


def shot(a):
    from draw import look as draw
    from PIL import ImageDraw

    row, th, s = a
    v, _, _, _, f = grass.bunch(46, 4, 1.7)[grass.SKIN]
    parts = []
    for j in range(MANY):
        if th[27] * MANY - j < 1:
            q = th[j * 7 : j * 7 + 7]
            parts.append((v @ Rotation.from_quat(q[3:]).as_matrix().T + q[:3], f[:, [0, 2, 1]], (170, 150, 95)))
    d = th[30] - LEANS
    y = np.array([ground(x, z, 0, LEANS) + level(np.array([0, 0.75 * d, d])) for x, z in ((-1, 0.1), (1, 0.1), (1, 2), (-1, 2))])
    parts.append((y, np.array([[0, 2, 1], [0, 3, 2]])[:, ::-1], (110, 104, 66)))

    def stick(a, b, c, w=0.004):
        n = unit(np.cross(b - a, [0, 0, 1.0])) * w
        parts.append((np.array([a - n, a + n, b + n, b - n]), np.array([[0, 1, 2], [0, 2, 3], [0, 2, 1], [0, 3, 2]]), c))

    if th[28] > 0.5:
        stick(th[21:24], th[24:27], (200, 180, 110))
        stick(th[24:27], th[0:3], (190, 170, 100))
    if th[27] > 0:
        stick(th[21:24], th[31:34], (205, 190, 140))
    for q in sa.placed(row):
        parts.append((q.world, q.net[(q.net < len(q.world)).all(1)], (214, 170, 140)))
        parts.append(((q.b.sleeve.v @ q.r[0].T + q.p[1]) * q.m, q.b.sleeve.tris if q.b.s > 0 else q.b.sleeve.tris[:, ::-1], (60, 56, 62)))
    im = draw(parts, [0, 0, 0], [0, 0, -1], fov=50.0, size=(480, 270))
    ImageDraw.Draw(im).text((6, 4), f"{s:.2f}", fill=(255, 255, 255))
    return im


def main():
    m = movement()
    rows, th = m.rows(), things_(m)
    when = rhythm.Rhythm(END, rhythm.gaps(WORK, DONE, GAPS))
    rows = when.of(rows.reshape(len(rows), -1), RATE, rhythm.HANDS).reshape(rows.shape)
    th = when.of(th, RATE, [3 + 7 * j for j in range(MANY)])
    if sys.argv[1] == "look":
        from draw import sheet

        a = [float(x) for x in sys.argv[3:6]] or [0, END, END / 15.99]
        when = np.arange(a[0], a[1] + 1e-6, a[2])
        i = np.clip(np.round(when * RATE).astype(int), 0, len(rows) - 1)
        with ProcessPoolExecutor(4) as pool:
            shots = list(pool.map(shot, [(rows[j], th[j], s) for j, s in zip(i, when, strict=True)]))
        sheet([shots[i : i + 4] for i in range(0, len(shots), 4)], sys.argv[2])
        return
    with open(OUT / "cord_coil.bin", "wb") as f:
        f.write(rows.reshape(len(rows), -1).astype("<f4").tobytes())
        f.write(th.astype("<f4").tobytes())
        f.write(rhythm.back(rows.reshape(len(rows), -1), RATE).tobytes())
    says = [["take", TAKES], ["tight", TIGHT + 0.10], ["lay", DOWN]] + [["twist", when(WORK + i * TURN + 0.04)] for i in range(TURNS)]
    says += [["cord", when(WORK + i * TURN + 0.20)] for i in (3, 7, 10)]  # drawn tight
    about = {
        "makes": "cord_coil",
        "says": "cord",
        "needs": {"long_grass": MANY},
        "with": {},
        "parts": ["long_grass"] * MANY,
        "moments": len(rows),
        "columns": th.shape[1],
        "rate": RATE,
        "eye": EYE,
        "tilt": TILT,
        "sounds": sorted(([n, round(float(x), 3)] for n, x in says), key=lambda q: q[1]),
    }
    text = "{\n" + ",\n".join(f" {json.dumps(k)}: {json.dumps(v)}" for k, v in about.items()) + "\n}\n"
    (OUT / "cord_coil.json").write_text(text, newline="\n")
    every = 5
    with ProcessPoolExecutor(4) as pool:
        res = np.array(list(pool.map(test, rows[::every], chunksize=8)))
    print(f"{END:.2f} seconds, {th.shape[1]} columns")
    for q, name in enumerate(("hand in hand", "sleeves")):
        bad = np.nonzero(res[:, q] > 2.0)[0] * every / RATE
        print(f"  {name}: {res[:, q].max():.1f} mm, over 2 mm at {bad[:14].round(2).tolist()}")
    ends = np.array([sleeve_end(r) for r in rows[::every]])
    for h, name in enumerate(("left", "right")):
        bad = np.nonzero(ends[:, h] > 0)[0] * every / RATE
        print(
            f"  open end of the {name} sleeve in the picture: "
            + (f"at {bad[:14].round(2).tolist()}, {ends[:, h].max():.2f}" if len(bad) else "never")
        )


if __name__ == "__main__":
    main()
