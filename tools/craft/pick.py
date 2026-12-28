"""Pulling a handful of long grass out of the meadow, the same movement at every clump (game/craft/pick.gd): bend down, close the fist round it, turn, tear it out, let it drop.
P="uv run --no-project --with numpy,libigl,scipy,pillow python tools/craft/pick.py"
$P grips           how the fist holds it (pick_grips.json), after a change of grass.py
$P move [all]      works the movement out, writes it, and tests it
$P look FILE.jpg [from to step]   quick pictures of it, without the game
Space of the eyes: metres, x right, y up, -z ahead, level; which way they look is a column of its own."""

import json
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent / "hands"), str(HERE.parent / "goods")]
import grass  # noqa: E402
from model import unit  # noqa: E402
import rhythm  # noqa: E402
from pull import sleeve_end  # noqa: E402

GAME = HERE.parents[1] / "game"
RATE = 120
EYE = 0.78  # metres the eyes are above the foot of the clump: one crouches
FAR = 0.42  # metres before them
AT = 0.30  # metres over the ground the fist closes
PLACE = np.array([0.05, AT - EYE, -FAR])
HOLDS, SNAP, LETS, END = 0.62, 1.42, 2.40, 2.95


def stalks():  # what the fist feels: a round handful, thin and long. The single blades give way
    a = np.linspace(0, 2 * np.pi, 20, endpoint=False)
    ys = np.linspace(-0.12, 0.16, 15)
    wide = grass.FIST * (1 + 0.5 * np.clip((np.abs(ys) - 0.045) / 0.1, 0, 1))
    v = np.concatenate(
        [np.stack([np.cos(a) * w, np.full(20, y), np.sin(a) * w], 1) for y, w in zip(ys, wide, strict=True)]
        + [[[0, ys[0], 0], [0, ys[-1], 0]]]
    )
    f = []
    for i in range(len(ys) - 1):
        for k in range(20):
            q = [i * 20 + k, i * 20 + (k + 1) % 20, (i + 1) * 20 + (k + 1) % 20, (i + 1) * 20 + k]
            f += [[q[0], q[2], q[1]], [q[0], q[3], q[2]]]
    n = len(v) - 2
    for k in range(20):
        f += [[n, k, (k + 1) % 20], [n + 1, n - 20 + (k + 1) % 20, n - 20 + k]]
    return v, np.array(f)


def grips():
    import stone_axe as sa

    net = stalks()
    r = sa.fr([-1, 0.0, 0.42], [0, -0.35, -1])  # the forearm comes from above, the stalks stand upright
    q = sa.close(net, r, [0, -0.05, -0.092], sa.OPEN, sa.SHUT, cup=6, palm=[0, -1, 0], skip=(0,))
    q = sa.thumb(net, q, q["p"] + q["r"] @ np.array([0, 0.045, 0]) + [0, -0.022, -0.010])
    sa.tell("grass", q)
    out = {"r": q["r"].round(5).tolist(), "p": q["p"].round(5).tolist(), "at": q["at"].round(2).tolist(), "cup": q["cup"]}
    (HERE / "pick_grips.json").write_text(json.dumps(out) + "\n", newline="\n")


FIRST = 0.98  # the first tug: it holds
GIVES = SNAP - 0.16  # the roots begin to give


def bump(x, wide):
    return np.exp(-((x / wide) ** 2))


def tugs(s):  # how hard the arm pulls, 0 to 1: once, not enough; grips again; and with the whole body until it tears
    from stone_axe import ease

    first = ease((s - HOLDS - 0.12) / 0.20) * (1 - 0.65 * ease((s - FIRST - 0.03) / 0.16))
    second = 0.80 * ease((s - FIRST - 0.17) / (SNAP - FIRST - 0.17))
    return min(first * 0.75 + second, 1.0) if s < SNAP else 0.0


def look_(s):  # radians the eyes look up; below 0 down
    from stone_axe import ease

    x = s - SNAP
    recoil = 17 * ease(x / 0.17) - 5 * ease((x - 0.17) / 0.38)  # it lets go, and one is thrown back a little
    return np.radians(-34 - 1.2 * tugs(s) + recoil - 14 * ease((s - LETS - 0.22) / 0.33))


def throws(t):  # degrees: how the back of the figure pulls, and is thrown back when it tears
    from stone_axe import ease

    tug = np.array([tugs(s) for s in t])
    x = t - SNAP
    back = np.where(x > 0, ease(x / 0.12) * np.exp(-np.maximum(x - 0.12, 0) / 0.28), 0)
    return np.stack([9 * tug + 13 * back, -5 * tug - 17 * back, 3 * tug + 4 * back], 1)


def movement():
    import borrow
    import stone_axe as sa

    g = json.loads((HERE / "pick_grips.json").read_text())
    grip = np.array(g["r"]), np.array(g["p"])
    ease = sa.ease
    m = object.__new__(sa.Movement)
    m.t = np.arange(int(round(END * RATE)) + 1) / RATE
    m.look = np.array([look_(s) for s in m.t])

    def elbow(
        i, side, p
    ):  # the arm comes from the shoulder, but the wrist stays nearly straight: where the hand comes from, there the forearm is
        way = np.array([side * 0.55, -0.56, 0.12]) - p
        if side > 0:
            on = ease((m.t[i] - HOLDS + 0.35) / 0.3) * (1 - ease((m.t[i] - LETS + 0.32) / 0.4))
            way = unit(way) * (1 - 0.62 * on) + m.R[i][0][:, 2] * 0.62 * on
        return p + unit(way) * 0.27

    m.elbow = elbow
    arm = grip[0].T @ [0, 0, 1.0]  # where the forearm goes, seen from the stalks
    face = Rotation.from_euler("y", np.arctan2(0.52, 0.85) - np.arctan2(arm[0], arm[2])).as_matrix()  # to the right and back

    def pose(s):  # of the handful
        tug = tugs(s)
        turn = 9 * ease((s - HOLDS - 0.05) / 0.25) + 11 * ease(
            (s - FIRST - 0.05) / 0.22
        )  # it winds round the fist, before each tug a little more
        give = 0.016 * ease((s - GIVES) / (SNAP - GIVES)) if s < SNAP else 0.016
        pull = 0.014 * tug + give + 0.0016 * np.sin(s * 75) * max(tug - 0.6, 0) / 0.4  # the arm trembles
        x = s - SNAP
        jerk = ease(x / 0.15)
        calm = ease((x - 0.13) / 0.60)
        down = ease((s - LETS + 0.35) / 0.40)
        swing = 4.5 * np.exp(-max(x, 0) / 0.22) * np.sin(max(x, 0) * 21)  # the long stalks swing after it
        back = Rotation.from_euler("x", (-8 * tug if x < 0 else -8 * (1 - jerk)) + 9 * jerk - 7 * calm + swing, degrees=True)
        lay = Rotation.from_euler("z", 22 * calm + 14 * down - 0.6 * swing, degrees=True)
        r = lay.as_matrix() @ back.as_matrix() @ Rotation.from_euler("y", turn * (1 - calm), degrees=True).as_matrix() @ face
        shake = 0.010 * bump(x - 0.62, 0.05) - 0.012 * bump(x - 0.72, 0.05)  # once shaken: the earth falls off
        p = (
            PLACE
            + [0.004 * tug, pull, 0.014 * tug]
            + np.array([0.02, 0.19, 0.035]) * jerk
            + np.array([0.02, -0.035, -0.065]) * calm
            + np.array([0, shake, 0])
            + np.array([0, -0.07, -0.03]) * down
        )
        return r, p

    m.grass = [pose(s) for s in m.t]
    hold = [sa.mul(a, sa.inv(grip)) for a in m.grass]
    at = lambda s: hold[int(np.clip(round(s * RATE), 0, len(m.t) - 1))]  # noqa: E731

    def away(side):
        def f(x):
            th = look_(x)
            r = Rotation.from_rotvec([th, 0, 0]).as_matrix()
            h = sa.hand([side * 0.30, -0.50, -0.20], [-side * 0.25, 0.10, -0.96], [side * 0.2, 0.95, 0.1])
            return r @ h[0], r @ h[1]

        return f

    first, last = away(1), away(1)
    a = m.sample(
        [
            (0.0, 0.0, lambda x: first(0.0), None),
            (HOLDS - 0.32, HOLDS + 0.03, sa.comes(at(0.0), 0.055), (0.05, 0.04, 0.05)),
            (HOLDS + 0.031, LETS, lambda x: at(x + HOLDS + 0.031), None),
            (LETS + 0.001, LETS + 0.28, sa.goes(at(LETS), 0.06), None),
            (END, END, lambda x: last(END), (0.02, 0.02, 0)),
        ],
        2,
    )
    for i, s in enumerate(m.t):
        if HOLDS + 0.06 < s < LETS - 0.03:
            a[i] = at(s)
    m.R = a
    m.L = [away(-1)(s) for s in m.t]
    q = np.r_[np.array(g["at"]).ravel(), g["cup"]]
    loose = np.r_[sa.LOOSE.ravel(), 4.0]
    around = np.r_[np.vstack([[30, -40, 0, 4], sa.LOOSE[1:] * 0.6]).ravel(), 4.0]
    m.FR = m.fingers(
        [(0, loose), (HOLDS - 0.16, around), (HOLDS + 0.10, q, "close"), (LETS, q), (LETS + 0.20, around, "leave"), (END, loose)]
    )
    for i, s in enumerate(m.t):  # they grip anew between the tugs, and loosen when nothing pulls any more
        much = 0.9 * bump(s - FIRST - 0.12, 0.06) + 0.55 * ease((s - SNAP - 0.25) / 0.3) * (1 - ease((s - LETS + 0.2) / 0.2))
        much *= HOLDS + 0.12 < s < LETS
        each = np.minimum(borrow.life("rolls", s * 0.8), 0)
        opens = np.repeat([0.0, 0.9, 0.5, 0.35, 0.7], 4) * np.tile([-3.0, 0, -6, -3], 5)
        m.FR[i, :20] += much * (opens + 0.4 * each[:20] * np.r_[np.zeros(4), np.tile([1, 0, 1, 1], 4)])
    m.FL = m.fingers([(0, loose), (END, loose)])
    m.FL[:, :20] += np.array([borrow.life("rest", s) for s in m.t])[:, :20] * 0.5
    return sa, m


def things_(m):
    out = np.array([np.r_[p, Rotation.from_matrix(r).as_quat(), a] for (r, p), a in zip(m.grass, m.look, strict=True)])
    for i in range(1, len(out)):
        if out[i, 3:7] @ out[i - 1, 3:7] < 0:
            out[i, 3:7] *= -1
    return out


def test(a):
    import stone_axe as sa

    row, th = a
    h = sa.placed(row)
    v, f = stalks()
    v, f = sa.solid(v @ Rotation.from_quat(th[3:7]).as_matrix().T + th[:3], f)
    return sa.inside(h[1].world, v, f).max() * 1e3


def shot(a):
    import stone_axe as sa
    from draw import look as draw
    from PIL import ImageDraw

    row, th, s = a
    v, _, _, _, f = grass.bunch(46, 4, 1.7)[grass.SKIN]
    parts = [(v @ Rotation.from_quat(th[3:7]).as_matrix().T + th[:3], f[:, [0, 2, 1]], (170, 150, 95))]
    y = -EYE
    parts.append((np.array([[-2, y, -3], [2, y, -3], [2, y, 0.4], [-2, y, 0.4]]), np.array([[0, 2, 1], [0, 3, 2]]), (120, 112, 70)))
    for q in sa.placed(row):
        parts.append((q.world, q.net[(q.net < len(q.world)).all(1)], (214, 170, 140)))
        parts.append(((q.b.sleeve.v @ q.r[0].T + q.p[1]) * q.m, q.b.sleeve.tris if q.b.s > 0 else q.b.sleeve.tris[:, ::-1], (60, 56, 62)))
    im = draw(parts, [0, 0, 0], [0, np.sin(th[7]), -np.cos(th[7])], fov=50.0, size=(480, 270))
    ImageDraw.Draw(im).text((6, 4), f"{s:.2f}", fill=(255, 255, 255))
    return im


def main():
    if sys.argv[1] == "grips":
        grips()
        return
    sa, m = movement()
    rows, th = m.rows(), things_(m)
    if sys.argv[1] == "look":
        from draw import sheet

        a = [float(x) for x in sys.argv[3:6]] or [0, END, END / 15.99]
        when = np.arange(a[0], a[1] + 1e-6, a[2])
        i = np.clip(np.round(when * RATE).astype(int), 0, len(rows) - 1)
        with ProcessPoolExecutor(6) as pool:
            shots = list(pool.map(shot, [(rows[j], th[j], s) for j, s in zip(i, when, strict=True)]))
        sheet([shots[i : i + 4] for i in range(0, len(shots), 4)], sys.argv[2])
        return
    with open(GAME / "craft/pick.bin", "wb") as f:
        f.write(rows.reshape(len(rows), -1).astype("<f4").tobytes())
        f.write(th.astype("<f4").tobytes())
        f.write(rhythm.back(rows.reshape(len(rows), -1), RATE, throws(m.t)).tobytes())
    about = {
        "moments": len(rows),
        "columns": th.shape[1],
        "rate": RATE,
        "eye": EYE,
        "far": FAR,
        "place": PLACE.round(4).tolist(),
        "holds": HOLDS,
        "snap": SNAP,
        "lets": LETS + 0.12,
        "sounds": [["rustle", HOLDS - 0.12], ["rip", SNAP - 0.30], ["crumbs", 2.04]],
    }
    text = "{\n" + ",\n".join(f" {json.dumps(k)}: {json.dumps(v)}" for k, v in about.items()) + "\n}\n"
    (GAME / "craft/pick.json").write_text(text, newline="\n")
    every = 4
    with ProcessPoolExecutor(6) as pool:
        res = np.array(list(pool.map(test, [(rows[i], th[i]) for i in range(0, int((LETS + 0.12) * RATE), every)], chunksize=6)))
    if "all" in sys.argv:
        print(np.c_[np.arange(len(res)) * every / RATE, res].round(2).tolist())
    bad = np.nonzero(res > 3.0)[0] * every / RATE
    print(f"{END:.2f} seconds; fist in the grass {res.max():.1f} mm, over 3 mm at {bad.round(2).tolist()}")
    ends = np.array([sleeve_end(sa, rows[i], th[i, 7]) for i in range(0, len(rows), every)])
    for h, n in enumerate(("left", "right")):
        bad = np.nonzero(ends[:, h] > 0.0)[0] * every / RATE
        print(
            f"  open end of the {n} sleeve in the picture: "
            + (f"at {np.round(bad, 2).tolist()}, {ends[:, h].max():.2f}" if len(bad) else "never")
        )


if __name__ == "__main__":
    main()
