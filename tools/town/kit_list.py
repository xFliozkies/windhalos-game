"""All pieces in one list, and what the game has to know of them besides their shape: what they are good for, where one walks, what lets light in, what stops it."""

import made
import numpy as np
import rooms
import things
import yard
from geo import FOOT, HALF, H, INDOORS, LAYER, MEASURE, Mesh, cut
from pieces import DOOR, DORMER, DORMER_A, FLAME, FRAME, LEAN, LOW_DORMER, PAIR, PIECES, TURF, WINDOW, roofs, under
from rooms import GAP_X, GAP_Z, INNER, INNER_LEAF, RUN
from things import use

ALL = {**{n: (*t, []) for n, t in PIECES.items()}, **rooms.ROOMS, **yard.YARD, **things.THINGS}
SHADE = things.SHADE
ROOM = {n for n in [*rooms.ROOMS, *things.THINGS, "hearth", "flue", "floor_stone", "floor_wood"]}  # lies in the rooms with all it has
YARD = {
    "lantern",
    "bench",
    "wood_pile",
    "stoop",
    "stoop_foot",
    "flight",
    "parapet",
    "parapet_2",
    "foot_a",
    "foot_b",
    "corner_foot",
    "shed_post",
    "shed_open",
    "shed_open_front",
    "charcoal_heap",
    "clay_heap",
    "ridge_a",
    "ridge_b",
    "ridge_end",
}
USE = {
    "bench": [use("sit", (-0.4, 0.5, 0.2), 0, (-0.4, 0, 0.7)), use("sit", (0.4, 0.5, 0.2), 0, (0.4, 0, 0.7))],
    "wood_pile": [use("store", (0, 0.6, 0.3), 180, (0, 0, 0.9))],
}
FULL = [[-HALF, HALF, -HALF, HALF]]
DEEP = 0.22 + MEASURE["terrace"]
WALK = {  # floors: x0, x1, z0, z1 at the height of the piece. ways: from here to there, over a stair or through a door
    **{n: {"floor": FULL} for n in ("floor_stone", "floor_wood")},
    "floor_half": {"floor": [[-HALF, HALF, -HALF / 2, HALF / 2]]},
    "floor_slim": {"floor": [[-HALF / 2, HALF / 2, -HALF, HALF]]},
    "floor_stair": {
        "floor": [[-GAP_X, GAP_X, -HALF, -GAP_Z], [-GAP_X, GAP_X, GAP_Z, HALF]],
        "gap": [[-GAP_X, GAP_X, -GAP_Z, GAP_Z]],
    },
    "stair": {"ways": [[[RUN - GAP_X + 0.32, 0, 0], [-GAP_X - 0.32, H, 0]]]},
    "door_in": {"ways": [[[INNER_LEAF[0] / 2, 0, -0.55], [INNER_LEAF[0] / 2, 0, 0.55]]]},
    "stoop": {"floor": [[-HALF, HALF, 0.0, DEEP]]},
    "flight": {"ways": [[[-0.12, 0, 0.95], [MEASURE["flight"] + 0.24, -FOOT, 0.95]]]},
}
wide, high = 2 * WINDOW[1], WINDOW[3] - WINDOW[2]
middle = (WINDOW[2] + WINDOW[3]) / 2
LIGHT = {  # what the sky looks in through: middle, area in square metres, the way it looks. door: only while it stands open
    "shed_open": {"at": [0, 1.5, 0.0], "area": round(2 * HALF * 2.7, 1), "to": [0, 0, -1]},
    "shed_open_front": {"at": [0, 1.7, 0.0], "area": round(2 * HALF * 3.2, 1), "to": [0, 0, -1]},
}
FIRE = [
    [0.0, 0.36, 0.02, 1.35, 1.25],
    [-0.21, 0.34, -0.06, 0.0, 0.85],
    [0.20, 0.35, -0.12, 0.0, 0.95],
    [-0.10, 0.32, 0.13, 0.0, 0.62],
    [0.13, 0.32, 0.11, 0.0, 0.70],
    [0.02, 0.40, -0.22, 0.0, 1.05],
]
FLAMES = {
    **{n: [[*f, 0.16]] for n, f in things.FLAMES.items()},
}  # place, strength; of a hearth also how large: one of its flames gives the light of all
LAMP = FLAME  # burns outside at night
SHEDS = LEAN[1] + MEASURE["shed"]
WALL = {  # what stops light on the line z = 0: height, and its opening
    **{n: {"high": H} for n in ALL if n.startswith(("stone_", "frame_")) or n in ("inner_a", "inner_b", "inner_boards")},
    "inner_half": {"high": H, "half": HALF / 2},
    "inner_door": {"high": H, "gap": list(INNER)},
    "shed_wall": {"high": H},
    "shed_side": {"high": round(SHEDS, 2)},
    "shed_open": {"high": round(SHEDS, 2)},
    "shed_open_front": {"high": H},
    **{n: {"high": round(int(n.split("_")[1]) * HALF + FRAME, 2), "gable": 1} for n in ALL if n.startswith("gable_")},
}
ROOF = {  # the underside at a distance d from its line: high - fall * d
    **{f"{r}_{c}_{p}": {"high": c * HALF + FRAME, "fall": 1.0, "deep": c * HALF} for r, c in roofs() for p in "ab"},
    "slate_open": {"high": DORMER_A, "fall": 1.0, "deep": DORMER_A - FRAME, "gap": list(DORMER)},  # the dormer stands in it
    "turf_open": {"high": TURF * HALF + FRAME, "fall": 1.0, "deep": TURF * HALF, "gap": list(LOW_DORMER)},
    "lean_a": {"high": LEAN[1], "fall": LEAN[2], "deep": 2 * HALF},
    "lean_b": {"high": LEAN[1], "fall": LEAN[2], "deep": 2 * HALF},
}
for w_ in ("stone_", "frame_"):  # not for the light in the rooms, that comes from the window itself: for the shadow
    WALL[w_ + "window"]["hole"] = list(WINDOW)
    WALL[w_ + "door"]["hole"] = list(DOOR)
for n_ in ALL:
    if n_.startswith("gable_") and n_.endswith("window"):
        WALL[n_]["hole"] = list(WINDOW)
    if n_.endswith("_pair"):
        WALL[n_]["holes"] = [[s * PAIR + WINDOW[0], s * PAIR + WINDOW[1], *WINDOW[2:]] for s in (-1, 1)]
SPAN = {"slate_open": DORMER_A, "turf_open": TURF * HALF + FRAME}
LIKE = {
    "slate_open": f"slate_{max(MEASURE['roofs']['slate'])}_a",
    "turf_open": f"turf_{TURF}_a",
}  # far away the dormer hides the difference: the same picture
NO_PICTURE = [n for n in ALL if n in things.THINGS or n in rooms.ROOMS] + [
    "lantern",
    "hearth",
    "flue",
    "floor_stone",
    "floor_wood",
    "shed_open",
    "shed_open_front",
    "charcoal_heap",
    "clay_heap",
    "slate_open",
    "turf_open",
]


def indoors(
    name, p, n
):  # which points belong to the rooms: another light falls on them, and they are drawn only when somebody can see them
    if name in ROOM:
        return np.ones(len(p), bool)
    if name in YARD:
        return np.zeros(len(p), bool)
    if name.startswith(("turf_", "slate_", "lean_")):
        a = LEAN if name.startswith("lean") else SPAN.get(name) or int(name.split("_")[1]) * HALF + FRAME
        deep = 2 * HALF if name.startswith("lean") else a - FRAME
        trim = (
            (name == "slate_open") & (np.abs(p[:, 0]) < 0.66) & (p[:, 2] > 3.6) & (p[:, 2] < 3.72) & (p[:, 1] < 1.56)
        )  # the board below the dormer's sill
        return trim | (p[:, 2] < deep + 0.03) & (p[:, 1] < under(p[:, 2], a) + 0.012) & ((p[:, 0] < 0.03) | (not name.endswith("end")))
    if name.startswith(("corner", "post")):
        return (p[:, 2] < 0.03) & ((p[:, 0] < 0.03) | (name == "post"))
    return (p[:, 2] < 0.03) | (n[:, 2] < -0.5) & (p[:, 2] < 0.21)


def parted(name, a):
    """what goes on from the rooms to the outside is cut there: the rafters over the wall"""
    p = a[0]
    if name in SPAN or name.startswith(("turf_", "slate_")) and name[-1] in "ab":
        deep = (SPAN.get(name) or int(name.split("_")[1]) * HALF + FRAME) - FRAME
        a, over = cut(a, p[:, 2] - deep)
        u = under(a[0][:, 2], deep + FRAME) + 0.05
        a[3][~over & (a[3][:, 0] == LAYER["oak"]) & (a[0][:, 1] < u) & (a[3][:, 1] < INDOORS), 1] += INDOORS
    return a


def build(name):
    fn = ALL[name][0]
    out = []
    for lod in (0, 1, 2):
        m = Mesh()
        if lod < 2 or name not in things.THINGS:
            fn(m, lod, np.random.default_rng(sum(ord(c) * 31**i for i, c in enumerate(name)) % (1 << 31)))
        a = m.arrays() if m.parts else None
        if a and lod < 2:
            a = parted(name, a)
        if a and lod < 2 and not name.startswith("door_"):
            a[3][indoors(name, a[0], a[1]) & (a[3][:, 1] < INDOORS), 1] += INDOORS
        elif a and lod < 2 and name == "door_in":
            a[3][:, 1] += INDOORS
        out.append(a)
    return out


def facts(name):  # for kit.json
    e = {"made_of": made.MADE[name]}
    if name in things.THINGS:
        e["stand_in"] = 1  # simple furniture, until sculpted models come (bring.py)
    if name == "stoop":
        e["yard"] = 1  # its floor lies outside
    u = ALL[name][2] or USE.get(name)
    if u:
        e["use"] = u
    for key, table in (
        ("walk", WALK),
        ("light", LIGHT),
        ("wall", WALL),
        ("roof", ROOF),
        ("shade", SHADE),
        ("flames", FLAMES),
        ("lamp", LAMP),
    ):
        if name in table:
            e[key] = table[name]
    return e


if __name__ == "__main__":
    import sys

    for n in sys.argv[1:] or ALL:
        r = build(n)
        print(
            f"{n:18}",
            [len(x[5]) if x else 0 for x in r],
            [int((x[3][:, 1] >= INDOORS).sum() * 100 / len(x[3])) if x else 0 for x in r[:2]],
            "% indoors",
        )
