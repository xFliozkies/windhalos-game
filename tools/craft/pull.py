"""Pulling a branch down off a tree and breaking it with both hands, as one movement worked out beforehand: game/craft/pull.bin and pull.json. The game plays it forward as long as the button is held, and backward when it is let go before the wood breaks.
P="uv run --no-project --with numpy,libigl,scipy,pillow python tools/craft/pull.py"
$P grips          how the hands hold the branch (pull_grips.json), after a change of the branch
$P move           works the movement out, writes it, and tests it: does a hand go through the other, or through the wood?
$P look FILE.jpg [from to step]   quick pictures of it, without the game
After `move` always tools/craft/shoot.py: where one stands belongs to where the branch grows. Space of the eyes: metres, x right, y up, -z ahead, level; which way they look is a column of its own. The tree is on the left."""

import json
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parent / "hands"), str(HERE.parent / "goods")]
import rhythm  # noqa: E402
from things import unit  # noqa: E402

GAME = HERE.parents[1] / "game"
RATE = 120
UP = np.radians(-24.0)  # the branch rises so much; it hangs a little (shoot.py)
NEARER = np.radians(8.0)  # and comes so much nearer toward its thin end
MIDDLE = np.array([0.05, 0.20, -0.49])  # where its middle is, seen from the eyes, on level ground
LEFT, RIGHT, HALF = 0.215, 0.475, 0.345  # along the branch: the left hand, the right hand, between them
BENDS = 0.36  # metres from its foot in which it bends
MOST = 0.240  # how far, radians, before it breaks
HOLDS, SNAP, LETS, END = 0.80, 2.25, 3.35, 4.00  # seconds
LOW = -0.1132  # the end of the branch at the trunk


def frame(y, z):  # columns: where x, y, z point
    y = unit(np.array(y, float))
    z = np.array(z, float)
    z = unit(z - y * (z @ y))
    return np.stack([np.cross(y, z), y, z], 1)


ALONG = np.array([np.cos(UP) * np.cos(NEARER), np.sin(UP), np.cos(UP) * np.sin(NEARER)])
TURN = frame(ALONG, [0, 0.12, -1])  # of the branch. The fingers go over it, a little upward
PLACE = MIDDLE - TURN @ [0, HALF, 0]
DOWN = TURN.T @ np.array([0, -0.94, 0.34])
DOWN = unit(DOWN * [1, 0, 1])  # that way it is bent, in its own frame


def stance(
    out,
):  # out: where the branch points on the map, away from the trunk. -> its turn in the world, and where the eyes are, seen from it
    a = NEARER + np.arctan2(-out[2], out[0])
    c, s = np.cos(a), np.sin(a)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]]) @ TURN, -TURN.T @ PLACE


def bent(y, much):  # how far a place of the branch goes aside, and how much it turns. The same in game/craft/limb.gdshader
    u = np.clip((y - LOW) / BENDS, 0, 1)
    return much * BENDS * (u * u - u**3 / 3) + much * np.maximum(y - LOW - BENDS, 0), much * (2 * u - u * u)


def section(y, much):  # the frame of the branch there
    off, turn = bent(y, much)
    r = Rotation.from_rotvec(np.cross([0, 1, 0], DOWN) * turn).as_matrix()
    return r, np.array([0, y, 0]) + DOWN * off - r @ [0, y, 0]


def wood():
    d = json.loads((GAME / "assets/goods/goods.json").read_text())["branch"]["levels"][0][0]
    raw = (GAME / "assets/goods/goods.bin").read_bytes()
    at, n, m = d["at"], d["points"], d["corners"]
    v = np.frombuffer(raw, "<f4", n * 3, at).reshape(-1, 3).astype(float)
    f = np.frombuffer(raw, "<i4", m, at + n * 36).reshape(-1, 3)[:, [0, 2, 1]]
    return v, f


def grip(a):
    import stone_axe as sa

    name, side, y = a
    v, f = wood()
    net = sa.solid(v - [0, y, 0], f)
    if side < 0:  # worked out as a right hand: so the branch is mirrored too
        net = net[0] * [-1, 1, 1], net[1][:, ::-1]
    r = sa.fr([-1 if side < 0 else 1, 0.0, 0.10], [0, -0.35, -1])
    q = sa.close(net, r, [0, -0.05, -0.092], sa.OPEN, sa.SHUT, cup=6, palm=[0, -1, 0], skip=(0,))
    q = sa.thumb(net, q, q["p"] + [-0.030, -0.024, -0.004])
    q["p"] = q["p"] - q["r"] @ [0, y, 0]
    sa.tell(name, q)
    return name, {"r": q["r"].round(5).tolist(), "p": q["p"].round(5).tolist(), "at": q["at"].round(2).tolist(), "cup": q["cup"]}


def grips():
    with ProcessPoolExecutor(2) as pool:
        out = dict(pool.map(grip, [("left", -1, LEFT), ("right", 1, RIGHT)]))
    out["left"]["at"][0] = out["right"]["at"][0]  # both thumbs lie along the wood: round it, one would go through it on its way
    text = "{\n" + ",\n".join(f"  {json.dumps(k)}: {json.dumps(v)}" for k, v in out.items()) + "\n}\n"
    (HERE / "pull_grips.json").write_text(text, newline="\n")


def throws(m):  # degrees: how the back of the figure bends the branch, and is thrown back when it breaks
    from stone_axe import ease

    x = m.t - SNAP
    bends = np.where(x < 0, np.clip(m.much / MOST, 0, 1), 0)
    back = np.where(x > 0, ease(x / 0.12) * np.exp(-np.maximum(x - 0.12, 0) / 0.30), 0)
    return np.stack([-3 * bends, 9 * bends - 15 * back, 2 * bends], 1)


def movement():
    import stone_axe as sa

    g = json.loads((HERE / "pull_grips.json").read_text())
    m = object.__new__(sa.Movement)
    m.t = np.arange(int(round(END * RATE)) + 1) / RATE
    m.elbow = lambda i, side, p: p + unit(np.array([side * 0.30, -0.62, -0.05]) - p) * 0.27  # it comes from below, out of the picture
    ease = sa.ease
    rest = TURN, PLACE

    def much(s):  # it gives way in three steps, and creaks at each
        a = 0.0
        for at, far in ((HOLDS + 0.10, 0.30), (HOLDS + 0.52, 0.27), (HOLDS + 0.94, 0.43)):
            a += far * float(ease((s - at) / 0.42))
        if s < SNAP:
            return MOST * a + 0.0016 * a * np.sin(s * 47)
        x = s - SNAP
        return MOST * np.exp(-x / 0.022) * np.cos(x * 90)

    top = section(HALF, MOST)
    middle = np.array([0, HALF, 0])

    def free(s):  # where the branch is once it is broken off, seen from where it grew: it jerks down, is caught, and is let down
        x = max(s - SNAP, 0.0)
        jerk = ease(x / 0.14)
        down = ease((x - 0.06) / 0.72)
        turn = Rotation.from_rotvec([np.radians(-30) * down, 0, 0]) * Rotation.from_rotvec(
            [0, 0, np.radians(-5) * jerk + np.radians(28) * down]
        )
        off = rest[0].T @ (np.array([0.02, -0.13, 0.0]) * jerk + np.array([-0.04, -0.33, 0.0]) * down)
        r = rest[0].T @ turn.as_matrix() @ rest[0] @ top[0]
        to = top[0] @ middle + top[1] + off
        return r, to - r @ middle

    m.much = np.array([much(s) for s in m.t])
    m.look = np.array([look_(s) for s in m.t])
    m.bough = []  # the pose of the thing itself, seen from the eyes
    for s, a in zip(m.t, m.much, strict=True):
        if s < SNAP:
            m.bough.append(rest)
        else:
            m.bough.append(sa.mul(rest, sa.mul(free(s), sa.inv(section(HALF, a)))))
    hold = {}
    for k, side, y in (("left", -1, LEFT), ("right", 1, RIGHT)):
        r, p = np.array(g[k]["r"]), np.array(g[k]["p"])
        grip = (r, p) if side > 0 else (sa.M @ r @ sa.M, sa.M @ p)
        hold[side] = [sa.mul(sa.mul(b, section(y, a)), sa.inv(grip)) for b, a in zip(m.bough, m.much, strict=True)]
    at = lambda side, s: hold[side][int(np.clip(round(s * RATE), 0, len(m.t) - 1))]  # noqa: E731
    away = {
        1: sa.hand([0.27, -0.47, -0.34], [-0.25, 0.10, -0.96], [0.2, 0.95, 0.1]),
        -1: sa.hand([-0.27, -0.47, -0.34], [0.25, 0.10, -0.96], [-0.2, 0.95, 0.1]),
    }
    over = lambda side: sa.off(at(side, 0.0), 0.058)  # noqa: E731   the hands come from above, or they would go through the wood
    for side in (-1, 1):
        late = 0.05 * (side < 0)
        way = [
            (0.0, 0.0, lambda x, side=side: away[side], None),
            (HOLDS - 0.38 + late, HOLDS - 0.38 + late, lambda x, side=side: over(side), (0.02 * side, 0.03, 0.25)),
            (HOLDS - 0.32 + late, HOLDS + 0.05, sa.comes(at(side, 0.0), 0.040), (0, 0.055, 0.03)),
            (HOLDS + 0.051, LETS, lambda x, side=side: at(side, x + HOLDS + 0.051), None),
            (LETS + 0.001, LETS + 0.30, sa.goes(at(side, LETS), 0.06), None),
            (END, END, lambda x, side=side: away[side], (0, 0.02, 0)),
        ]
        a = m.sample(way, 2)
        for i, s in enumerate(m.t):  # while it is held nothing is rounded: the hand sits on the wood
            if HOLDS + 0.08 < s < LETS - 0.03:
                a[i] = at(side, s)
        setattr(m, "L" if side < 0 else "R", a)
        q = np.r_[np.array(g["left" if side < 0 else "right"]["at"]).ravel(), g["left" if side < 0 else "right"]["cup"]]
        loose = np.r_[sa.LOOSE.ravel(), 4.0]
        around = np.r_[np.vstack([[30, -40, 0, 4], sa.LOOSE[1:]]).ravel(), 4.0]
        keys = [(0, loose), (HOLDS - 0.12, around), (HOLDS + 0.08, q, "wrap"), (LETS, q), (LETS + 0.19, around, "leave"), (END, loose)]
        setattr(m, "FL" if side < 0 else "FR", m.fingers(keys))
    return sa, m


def look_(s):  # radians the eyes look up: they follow the hands
    from stone_axe import ease

    return np.radians(
        50 - 13 * ease((s - HOLDS + 0.3) / 0.4) - 8 * ease((s - HOLDS) / (SNAP - HOLDS)) - 58 * ease((s - SNAP - 0.03) / 0.75)
    )


def things_(m):
    out = np.array([np.r_[p, Rotation.from_matrix(r).as_quat(), a, k] for (r, p), a, k in zip(m.bough, m.much, m.look, strict=True)])
    for i in range(1, len(out)):
        if out[i, 3:7] @ out[i - 1, 3:7] < 0:
            out[i, 3:7] *= -1
    return out


def shape(v, much):  # every point of the wood as it is bent
    off, turn = bent(v[:, 1], much)
    side = v @ DOWN
    flat = v - side[:, None] * DOWN - v[:, 1:2] * [0, 1, 0]
    return flat + np.outer(v[:, 1] - side * np.sin(turn), [0, 1, 0]) + (off + side * np.cos(turn))[:, None] * DOWN


def seen(row, th):
    import stone_axe as sa

    v, f = wood()
    return sa.placed(row), shape(v, th[7]) @ Rotation.from_quat(th[3:7]).as_matrix().T + th[:3], f


def test(a):
    import stone_axe as sa

    h, v, f = seen(*a)
    d = sa.between(*h)
    v, f = sa.solid(v, f)
    return np.r_[max(d[0].max(), d[1].max()), d[2].max(), [sa.inside(q.world, v, f).max() for q in h]] * 1e3


def rim(sleeve):  # the points of its open end by the elbow: it is cut at a slant
    v = sleeve.v
    _, w = np.unique(v.round(5), axis=0, return_inverse=True)
    t = w.ravel()[sleeve.tris]
    e, n = np.unique(np.sort(np.vstack([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), 1), axis=0, return_counts=True)
    return np.isin(w.ravel(), e[n == 1]) & (v[:, 2] > v[:, 2].max() - 0.06)


def sleeve_end(
    sa, row, up
):  # how far that end reaches into the picture, in half heights of it, for eyes that look up or down: 0 or less, one does not see it
    out = []
    c, s = np.cos(up), np.sin(up)
    for q in sa.placed(row):
        v = q.b.sleeve.v
        p = (v[rim(q.b.sleeve)] @ q.r[0].T + q.p[1]) * q.m
        ahead, high = -p[:, 2] * c + p[:, 1] * s, p[:, 1] * c + p[:, 2] * s
        far = np.maximum(ahead, 0.05) * np.tan(np.radians(25))
        out.append(np.where(ahead > 0, np.minimum(1 - np.abs(high) / far, 16 / 9 - np.abs(p[:, 0]) / far), -1).max())
    return out


def shot(a):
    row, th, s = a
    from draw import look as draw
    from PIL import ImageDraw

    h, v, f = seen(row, th)
    parts = [(v, f, (120, 104, 84))]
    for q in h:
        parts.append((q.world, q.net[(q.net < len(q.world)).all(1)], (214, 170, 140)))
        parts.append(((q.b.sleeve.v @ q.r[0].T + q.p[1]) * q.m, q.b.sleeve.tris if q.b.s > 0 else q.b.sleeve.tris[:, ::-1], (60, 56, 62)))
    im = draw(parts, [0, 0, 0], [0, np.sin(th[8]), -np.cos(th[8])], fov=50.0, size=(480, 270))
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
    with open(GAME / "craft/pull.bin", "wb") as f:
        f.write(rows.reshape(len(rows), -1).astype("<f4").tobytes())
        f.write(th.astype("<f4").tobytes())
        f.write(rhythm.back(rows.reshape(len(rows), -1), RATE, throws(m)).tobytes())
    about = {
        "moments": len(rows),
        "columns": th.shape[1],
        "rate": RATE,
        "rest": np.r_[PLACE, Rotation.from_matrix(TURN).as_quat()].round(5).tolist(),
        "down": DOWN.round(5).tolist(),
        "bends": [LOW, BENDS],
        "snap": SNAP,
        "lets": LETS + 0.17,
        "sounds": [
            ["take", HOLDS - 0.04],
            ["creak", HOLDS + 0.12],
            ["creak", HOLDS + 0.60],
            ["creak", HOLDS + 1.05],
            ["snap", SNAP - 0.01],
        ],
    }
    text = "{\n" + ",\n".join(f" {json.dumps(k)}: {json.dumps(v)}" for k, v in about.items()) + "\n}\n"
    (GAME / "craft/pull.json").write_text(text, newline="\n")
    every = 4
    with ProcessPoolExecutor(6) as pool:
        res = np.array(list(pool.map(test, [(rows[i], th[i]) for i in range(0, int((LETS + 0.17) * RATE), every)], chunksize=6)))
    if "all" in sys.argv:
        for i, r in enumerate(res):
            print(f"{i * every / RATE:.2f} {r.round(1)}")
    print(f"{END:.2f} seconds, {len(rows)} moments, every {every}th tested")
    for k, n in enumerate(["hand in hand", "sleeves", "left in the wood", "right in the wood"]):
        bad = np.nonzero(res[:, k] > 2.0)[0] * every / RATE
        print(
            f"  {n}: {res[:, k].max():.1f} mm"
            + (f", over 2 mm at {np.round(bad[:: max(len(bad) // 12, 1)], 2).tolist()}" if len(bad) else "")
        )
    ends = np.array([sleeve_end(sa, rows[i], th[i, 8]) for i in range(0, len(rows), every)])
    for h, n in enumerate(("left", "right")):
        bad = np.nonzero(ends[:, h] > 0.0)[0] * every / RATE
        print(
            f"  open end of the {n} sleeve in the picture: "
            + (f"at {np.round(bad, 2).tolist()}, {ends[:, h].max():.2f}" if len(bad) else "never")
        )
    v = np.linalg.norm(np.diff(rows[:, :, :3], axis=0), axis=2) * RATE
    print("fastest", v.max(0).round(1), "m/s at", m.t[v.argmax(0)])


if __name__ == "__main__":
    main()
