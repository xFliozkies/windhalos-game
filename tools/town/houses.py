"""houses.py   writes the houses as plain lists of pieces: game/town/houses/NAME.json. A plan names what stands in each cell of a wall, seen from outside, from left to right.
In a file: pieces, doors, things, yard = [name, x, y, z, quarter turns to the left, color]. +z is the front, y = 0 the floor; the color only where cloth or clay takes one.
A house is put together from parts: a part is one box with a roof. They share walls, lean on each other, stand at right angles. Later a seed can write such lists as well."""

import json
from math import cos, sin
from pathlib import Path

OUT = Path(__file__).resolve().parents[2] / "game" / "town" / "houses"
MEASURE = json.loads(
    (OUT.parent / "measure.json").read_text()
)  # the sizes of everything; a plan counts in cells and adds metres only where furniture stands
CELL, H, FOOT = MEASURE["cell"], MEASURE["storey"], MEASURE["foot"]
HALF = CELL / 2
FRAME = MEASURE["timber"][1]
JOIST = H - 0.30  # the underside of the joists
FACE = -MEASURE["stone"][0] + 0.02  # from the line of a stone wall to what stands against it
SIDE = 0.08  # the same for an inner wall
SIN = [0, 1, 0, -1]
COS = [1, 0, -1, 0]
# what a word in a plan stands for: the wall and everything in its opening. _l: its hinge is on the right. None: no wall, another part stands there
WORDS = {
    "a": ["stone_a"], "b": ["stone_b"], "c": ["stone_c"],
    "win": ["stone_window", "window_lead", "inner_sill", "shutter_band"], "win2": ["stone_window", "window_lead", "inner_sill"], "win3": ["stone_window", "window_lead", "inner_sill", "shutter_wave"],
    "eye": ["stone_window", "window_round", "inner_sill"], "bars": ["stone_window", "window_hole", "inner_sill", "shutter_wave"], "bay": ["stone_window", "window_bay", "inner_sill"],
    "grown": ["stone_door", "door_grown", "hood_low"], "half": ["stone_door", "door_half", "hood_grown"], "glazed": ["stone_door", "door_window"], "grown_porch": ["stone_door", "door_grown", "porch_turf"], "half_porch": ["stone_door", "door_half", "porch_cruck"], "round": ["stone_door", "door_round"], "round_r": ["stone_door", "door_round_l"], "slope": ["stone_door", "door_slope"],
    "pass": ["stone_door"],
    "fa": ["frame_a"], "fb": ["frame_b"],
    "fwin": ["frame_window", "window_lead", "inner_sill_timber", "shutter_band"], "fwin2": ["frame_window", "window_lead", "inner_sill_timber"], "fwin3": ["frame_window", "window_lead", "inner_sill_timber", "shutter_wave"], "fbay": ["frame_window", "window_bay", "inner_sill_timber"],
    "sw": ["shed_wall"], "open": ["shed_open_front"],
}  # fmt: skip


class House:
    def __init__(self, name, wash, settle=0.05, luck=0.0):
        self.name, self.wash, self.settle, self.luck = name, wash, settle, luck
        self.pieces, self.doors, self.things, self.yard, self.home = [], [], [], [], {}

    def add(self, *rows, to="pieces", y=0.0):
        for r in rows:
            n, x, h, z, *rest = r
            getattr(self, to).append([n, round(x, 3), round(h + y, 3), round(z, 3), *(rest or [0])])

    def part(self, x, z, turn, cells, wide, storeys, roof, gables, ends=("left", "right"), feet=2, floors=True):
        """one box: its middle, how it is turned, how many cells it has along its ridge and across. ends: where its roof ends over a gable, and not at another part"""

        def put(n, dx, y, dz, t=0, to=self.pieces):
            u = turn % 4
            to.append([n, round(x + dx * COS[u] + dz * SIN[u], 3), round(y, 3), round(z - dx * SIN[u] + dz * COS[u], 3), (t + turn) % 4])

        def side(n, t, dx, y, dz, to=self.pieces):  # seen from the wall with this turn
            put(n, dx * COS[t] + dz * SIN[t], y, -dx * SIN[t] + dz * COS[t], t, to)

        X, Z = cells * HALF, wide * HALF
        sides = {"front": (0, cells, Z), "right": (1, wide, X), "back": (2, cells, Z), "left": (3, wide, X)}
        round_ = {s: storeys[0].get(s) is not None for s in sides}
        corners = [("front", "right", X, Z), ("right", "back", X, -Z), ("back", "left", -X, -Z), ("left", "front", -X, Z)]
        for f in range(feet):
            for s, (t, n, off) in sides.items():
                for i in range(n) if round_[s] else ():
                    side("foot_a" if (i + f + t) % 2 else "foot_b", t, (2 * i + 1 - n) * HALF, -FOOT * f, off + 0.18 * f)
            for t, (a, b, cx, cz) in enumerate(corners):
                if round_[a] and round_[b]:
                    k = 0.18 * f
                    put("corner_foot", cx + k * (1 if cx > 0 else -1), -FOOT * f, cz + k * (1 if cz > 0 else -1), t)
        for k, plan in enumerate(storeys):
            y = H * k
            for s, (t, n, off) in sides.items():
                row = plan.get(s) or ()
                assert not row or len(row) == n, f"{self.name}, {s}, floor {k}: {len(row)} words for {n} cells"
                for a, b in zip(row, row[1:]):
                    both = [any("shutter" in p for p in WORDS[w]) if w else False for w in (a, b)]
                    assert not all(both), f"{self.name}, {s}, floor {k}: the open shutters of two windows meet"
                for i, word in enumerate(row):
                    dx = (2 * i + 1 - n) * HALF
                    for p in WORDS[word] if word else ():
                        side(p, t, dx, y, off)
                    if i and word and word[0] == "f":
                        side("post", t, dx - HALF, y, off)
            for t, (a, b, cx, cz) in enumerate(corners):
                w = [q for q in ((plan.get(a) or [None])[-1], (plan.get(b) or [None])[0]) if q]
                if len(w) == 2 and w[0] != "sw":
                    put("post_corner" if w[0][0] == "f" else ("corner_b" if (t + k) % 2 else "corner"), cx, y, cz, t)
            for i in range(cells) if floors and k == 0 else ():
                for j in range(wide):
                    put("floor_stone", -X + HALF + CELL * i, y, -Z + HALF + CELL * j, (i + 2 * j) % 4)
        top = H * len(storeys)
        if not roof:
            return
        for i in range(cells):
            dx = -X + HALF + CELL * i
            put(f"{roof}_{wide}_{'ab'[i % 2]}", dx, top, 0, 0)
            put(f"{roof}_{wide}_{'ba'[i % 2]}", dx, top, 0, 2)
            if roof == "slate":
                put("ridge_" + "ab"[i % 2], dx, top + Z + FRAME, 0, 0)
        for e, s in (("right", 1), ("left", -1)):
            if e not in ends:
                continue
            put(f"{roof}_{wide}_end" + ("" if s > 0 else "_l"), s * X, top, 0, 0)
            put(f"{roof}_{wide}_end" + ("_l" if s > 0 else ""), s * X, top, 0, 2)
            if roof == "slate":
                put("ridge_end", s * X, top + Z + FRAME, 0, 0 if s > 0 else 2)
            put("ridge_curl" if roof == "slate" else "ridge_cross", s * X, top + Z + FRAME, 0, 0 if s > 0 else 2)
            g = gables[0 if s > 0 else 1]
            side(g, 1 if s > 0 else 3, 0, top, X)
            if g.endswith("window"):
                side("window_lead", 1 if s > 0 else 3, 0, top, X)
                side("inner_sill_timber", 1 if s > 0 else 3, 0, top, X)
            if g.endswith("pair"):
                for dx in (-MEASURE["pair"], MEASURE["pair"]):
                    side("window_lead", 1 if s > 0 else 3, dx, top, X)
                    side("inner_sill_timber", 1 if s > 0 else 3, dx, top, X)

    def dormer(self, x, back=False):
        """a window in the great roof: the piece with the hole takes the place of the one that lies there"""
        roof = next(p[0].split("_")[0] for p in self.pieces if p[0].startswith(("turf_3", "slate_4")))
        y = next(p[2] for p in self.pieces if p[0].startswith(("turf_3", "slate_4")))
        name, deep = ("dormer_brow", HALF) if roof == "turf" else ("dormer_cruck", 0.0)  # both are made for a roof 4 cells deep
        t = 2 if back else 0
        self.add([name, x, y, deep if back else -deep, t])
        old = next(p for p in self.pieces if p[0][:-1] in ("turf_3_", "slate_4_") and abs(p[1] - x) < 0.01 and p[4] == t)
        old[0] = f"{roof}_open"

    def chimney(self, x, z, turn, roof, kind="chimney_square", foot="hearth"):
        """a hearth, its flue through every floor and the chimney over the roof. roof: how high the ridge is"""
        self.add([foot, x, 0, z, turn])
        y, low = H, roof - 1.45  # SHAFT in bring.py: the stones of the shaft begin inside the roof
        while y < low + 0.1:
            self.add(["flue", x, y, z, turn])
            y += H / 2
        self.add([kind, x, min(low, y - 0.05), z, (turn + 1) % 4 - 2 if (turn + 1) % 4 > 1 else (turn + 1) % 4])

    def floor(self, y, *rows):  # boards: [piece, x, z, turn]
        self.add(*[(n, x, y, z, *t) for n, x, z, *t in rows])

    def write(self):
        OUT.mkdir(parents=True, exist_ok=True)
        row = lambda q: json.dumps(q)
        block = lambda k: f' "{k}": [\n  ' + ",\n  ".join(map(row, getattr(self, k))) + "\n ]"
        text = (
            f'{{\n "name": "{self.name}", "wash": "{self.wash}", "settle": {self.settle}, "luck": {self.luck},\n "home": {json.dumps(self.home)},\n'
            + ",\n".join(block(k) for k in ("doors", "pieces", "things", "yard"))
            + "\n}\n"
        )
        (OUT / f"{self.name}.json").write_text(text, newline="\n")
        print(self.name, len(self.pieces), "pieces,", len(self.things), "things")


RED, BLUE, GOLD, GREEN, BROWN, GRAY = "#8f4a38", "#4d6478", "#a98645", "#6c7550", "#7c6450", "#8b8378"


BACKWALL = MEASURE["hearth"] * 0.66 + FACE - 0.01  # from the line of the wall to the middle of a hearth


def meal(x, z, along, across, y=0.762, by="ab", turn=0.0):
    """the table is laid: a plate, a bowl on it and a cup for each seat, along: how far from the middle of the table, on both sides. by: pottery of the first or the second potter"""
    rows, k = [], 0
    for a in along:
        for s in (-1, 1):
            who, n = by[k % len(by)], ("", "2", "3")[k % 3]
            for name, o, d in (("plate", 0.0, across), ("bowl", 0.0, across), ("cup", 0.17 * s, across - 0.13)):
                q = (a + o, s * d)
                at = (x + q[0], z + q[1]) if not turn else (x + q[1], z - q[0])
                rows.append(
                    [
                        f"{name}_{who}{n}" + ("~soup" if name == "bowl" else ""),
                        at[0],
                        y + (0.012 if name == "bowl" else 0.0),
                        at[1],
                        round(0.7 * k + d, 2),
                    ]
                )
            k += 1
    return rows


def beside(x, z, turn, dx, dz):  # a place seen from a thing that stands at x, z with this turn
    a = turn * 3.14159265 / 2
    return x + dx * cos(a) + dz * sin(a), z - dx * sin(a) + dz * cos(a)


def pile(what, x, z, many, wide=0.33, high=0.20):
    """rolls that lie on each other: many below, one less in each row above. Along x, from z towards the room"""
    side = -1 if z > 0 else 1
    return [
        [
            what,
            x + 0.03 * ((i + 2 * k) % 3 - 1),
            high * k,
            z + side * wide * (i + k / 2),
            round(0.05 * ((i + k) % 3 - 1) + 2 * ((i + k) % 2), 2),
        ]
        for k in range(many)
        for i in range(many - k)
    ]


def clothes(x, z, turn, color, shirt=True):
    """a board with hooks and what hangs there"""
    rows = [["pegs_a", x, 0, z, turn]]
    for n, dx, y, dz, *c in [("cloak_a", -0.146, 1.685, 0.090, color)] + ([("shirt_a", 0.418, 1.690, 0.085)] if shirt else []):
        a, b = beside(x, z, turn, dx, dz)
        rows.append([n, a, y, b, turn, *c])
    return rows


def cottage():
    """a shepherd, his wife or her man, one child. A room to live in, a chamber with the stairs, a loft under living turf. 5 x 3 cells"""
    h = House("cottage", "#c2a276", 0.07, 1.7)
    X, Z = 2.5 * CELL, 1.5 * CELL
    h.part(0, 0, 0, 5, 3, [dict(
        front=["win", "grown_porch", "b", "win", "win2"], right=["a", "win", "b"], back=["win", "a", "c", "win", "b"], left=["b", "a", "eye"],
    )], "turf", ["gable_3_window", "gable_3"])  # fmt: skip
    h.chimney(-X + BACKWALL, 0, 1, H + Z + FRAME, "chimney_round")
    h.dormer(CELL)  # over the bed of the child
    h.dormer(2 * CELL, back=True)  # over the spinning wheel; from the stairs nobody could reach its window
    h.dormer(-CELL, back=True)  # over the bench where one works
    h.add(["herb_box", 2 * CELL, 0, Z + 0.25])
    h.add(["bench", 0.62, -0.30, Z + 0.42], ["wood_pile", -X + 1.0, -0.32, Z + 0.50], ["lantern", -0.32, 0, Z], to="yard")
    # the wall between the rooms stands in the middle; the stairs rise from the right gable to it, below the ridge
    h.add(["inner_b", 0, 0, -CELL, 1], ["inner_a", 0, 0, 0, 1], ["inner_door", 0, 0, CELL, 1], ["stair", 1.8, 0, -HALF])
    h.add(["door_in", 0, 0, CELL + 0.63, 1, 1.50], to="doors")
    h.add(*[["girder", x * CELL, H, 0] for x in (-2, -1, 0, 1, 2)])
    for x in (-2, -1, 0, 1, 2):
        h.floor(H, ["floor_half", x * CELL, -3.0], ["floor_wood", x * CELL, HALF], ["floor_half", x * CELL, 3.0])
    h.floor(H, ["floor_wood", -2 * CELL, -HALF], ["floor_wood", -CELL, -HALF], ["floor_slim", -0.6, -HALF], ["floor_stair", 1.8, -HALF], ["floor_wood", 2 * CELL, -HALF])  # fmt: skip
    h.add(["rail_long", 1.8, H, -HALF + 0.77], ["rail_long", 1.8, H, -HALF - 0.77], ["rail_short", 3.63, H, -HALF, 1])
    x, z, i = X - FACE, Z - FACE, SIDE
    h.add(
        # round the fire: two chairs on the rug, behind them the settle at the wall. Over it is room for a hanging
        ["chainpot~soup", -X + BACKWALL, 0, 0, 1], ["fire_irons", -x, 0, -1.32, 1], ["firewood_stack", -5.52, 0, 1.55, 1],
        ["armchair_a", -2.95, 0, 1.00, 2.72], ["chair_a", -3.05, 0, -0.32, 3.17], ["rug_b", -3.48, 0.012, 0.36, 1.03, RED], ["settle_a", -i - 0.27, 0, 0.55, 3], ["curtain_b", -2 * CELL, 0, z, 2, RED],
        # where they eat: under the window to the back, a bench on each side
        ["table_a", -2.30, 0, -1.85, 0.02], ["bench_a", -2.30, 0, -2.56, 0.0], ["bench_a", -2.28, 0, -1.16, 2.02], *meal(-2.30, -1.85, (-0.45, 0.42), 0.24), ["jug_a", -2.47, 0.755, -1.86, 0.4], ["loaf~half", -2.24, 0.755, -1.84, 0.2], ["herb_rack", -2.3, JOIST, -1.85, 0.0],
        ["shelf_a", -i, 0, -2.45, 3], ["crock_a", -i - 0.11, 1.18, -2.72, 0.3], ["bowl_a", -i - 0.11, 1.18, -2.35, 0.3], ["bowl_a2", -i - 0.11, 1.235, -2.35, 1.3], ["jug_b", -i - 0.11, 1.18, -2.12, 2.2], ["cup_b", -i - 0.10, 1.54, -2.62, 0.4], ["cup_b2", -i - 0.10, 1.54, -2.48, 1.4], ["plate_a", -i - 0.11, 1.54, -2.18, 0.4],
        ["cupboard_a", -4.60, 0, -z], ["mortar", -4.92, 0.885, -z + 0.34, 0.4], ["cheese~cut", -4.60, 0.885, -z + 0.33, 1.6], ["jug_a2", -4.26, 0.885, -z + 0.35, 1.0], ["onion_string", -3.80, 1.95, -z], ["onion_string", -3.58, 2.02, -z],
        # by the door
        ["chest_b", -x, 0, 2.62, 1], *clothes(-0.66, z, 2, GREEN), ["crook", -1.28, 0, z, 2], ["basket_a", -4.85, 0, 3.05, 0.4],
        # the chamber
        ["bed_wide_a", 4.66, 0, 1.62, 3], ["blanket_d~wide", 4.66, 0, 1.62, 3], ["stool_a", 5.42, 0, 0.55, 0.6], ["candlestick_a~half", 5.42, 0.43, 0.55], ["rug_a", 3.35, 0.012, 1.62, 1.02, BLUE], ["curtain_a", 2 * CELL, 0, z, 2], ["wardrobe_a", i, 0, 0.75, 1], ["chest_a", 2.40, 0, z, 2], ["chair_a", 1.28, 0, 2.98, 1.7], *clothes(1.02, -z, 0, BROWN, False), ["sconce_a~new", x, 0, 0.55, 3],
        # what the sheep give, behind and below the stairs
        ["cheeses", 2.30, 0, -z], ["churn", 3.35, 0, -2.95, 0.1], ["cask", 5.35, 0, -2.95], ["bucket", 4.62, 0, -3.05, 0.4], ["basket_b", 0.55, 0, -0.35, 0.7],
        to="things",
    )  # fmt: skip
    h.add(  # the loft. The child sleeps at the dormer to the front
        ["bed_child_a", 3.80, 0, 2.55, 1], ["stool_a", 4.80, 0, 2.62, 0.4], ["candle_b", 4.84, 0.43, 2.60], ["rug_b", 3.55, 0.012, 1.45, 0.04, GREEN], ["horse_a", 3.25, 0.108, 1.50, 0.3], ["chest_b", 5.92, 0, 1.95, 3], ["cord_coil", 5.62, 0.50, 1.90, 0.6],
        # in the light of the gable the wool becomes yarn
        ["wheel_a", 5.50, 0, -0.75, 3], ["basket_wool", 5.50, 0, -1.78, 0.3],
        # under the dormer to the back the shepherd works on hurdles and crooks
        ["carpenters_bench~working", -2.40, 0, -1.92], ["board_stack", -4.55, 0, -2.75, 0.02], ["oak_board", -4.50, 0.165, -2.70, 0.06],
        # what is stored: fleeces, reed for the thatch of the pen, hay
        *pile("fleece_roll", -0.45, 2.78, 3), *pile("fleece_roll", 0.22, 2.78, 2), ["sack_a", 0.95, 0, 2.75, 2.05], ["sack_b", 1.12, 0, 2.25, 2.4],
        ["reed_bundle", -2.60, 0, 2.95, 0.03], ["reed_bundle", -2.55, 0, 2.62, 2.05], ["reed_bundle", -2.62, 0.14, 2.78, 0.0], ["hay", -4.75, 0, 3.10, 2],
        to="things", y=H,
    )  # fmt: skip
    h.write()


def two_floors():
    """a weaver and a dyer with two children and a helper: kitchen, dye room and a room to sell below, bedroom and loom above, wool and the bed of the helper under the slates. 5 x 4 cells"""
    h = House("two_floors", "#cbb58e", 0.08, 4.1)
    X, Z = 2.5 * CELL, 2 * CELL
    h.part(0, 0, 0, 5, 4, [
        dict(front=["win", "half_porch", "bay", "a", "win"], right=["win", "b", "win2", "c"], back=["c", "win", "a", "win2", "b"], left=["win2", "a", "b", "c"]),
        dict(front=["fwin", "fa", "fwin", "fb", "fwin"], right=["fwin", "fa", "fb", "fwin2"], back=["fwin3", "fb", "fwin2", "fa", "fwin2"], left=["fwin2", "fa", "fb", "fwin"]),
    ], "slate", ["gable_4_window", "gable_4_pair"])  # fmt: skip
    top = 2 * H
    h.chimney(-X + BACKWALL, 0, 1, top + Z + FRAME)
    h.dormer(-CELL)  # over the bed of the helper
    h.dormer(CELL)  # over the wool
    h.dormer(0, back=True)  # over the stairs
    h.add(["herb_box", 2 * CELL, 0, Z + 0.25])
    h.add(["lantern", 1.35, 0, Z], ["bench", 2.55, -0.32, Z + 0.42], to="yard")
    # below: the kitchen on the left, its stairs along the back wall; on the right the dye room behind, before it the room where they sell
    h.add(
        ["inner_a", HALF, 0, -1.5 * CELL, 1], ["inner_door", HALF, 0, -HALF, 3], ["inner_door", HALF, 0, HALF, 1], ["inner_b", HALF, 0, 1.5 * CELL, 1],
        ["inner_a", CELL, 0, 0], ["inner_b", 2 * CELL, 0, 0], ["stair_l", -0.6, 0, -1.5 * CELL], ["prop", -HALF, 0, 0], *[["girder", x * CELL, H, 0] for x in (-2, -1, 0)],
    )  # fmt: skip
    h.add(["door_in", HALF, 0, -HALF - 0.63, 3, 2.0], ["door_in", HALF, 0, HALF + 0.63, 1, 1.55], to="doors")
    for z in (-0.5, 0.5, 1.5):
        h.floor(H, *[["floor_wood", x * CELL, z * CELL] for x in (-2, -1, 0, 1, 2)])
    z = -1.5 * CELL
    h.floor(
        H,
        ["floor_wood", -2 * CELL, z],
        ["floor_slim", -3.0, z],
        ["floor_stair", -0.6, z],
        ["floor_wood", CELL, z],
        ["floor_wood", 2 * CELL, z],
    )
    h.add(["rail_long", -0.6, H, z + 0.77], ["rail_short", -2.43, H, z, 1])
    # above: the bedroom on the left, a closet behind it, everything else belongs to the loom. The second stairs rise the other way
    h.add(
        ["inner_door", -2 * CELL, H, -CELL], ["inner_b", -CELL, H, -CELL], ["inner_a", -HALF, H, -HALF, 1], ["inner_door", -HALF, H, HALF, 1], ["inner_b", -HALF, H, 1.5 * CELL, 1],
        ["stair", 0.6, H, -HALF], ["prop", 2 * CELL - HALF, H, 0], *[["girder", x * CELL, top, 0] for x in (-2, -1, 0, 1, 2)],
    )  # fmt: skip
    h.add(["door_in", -HALF, H, HALF + 0.63, 1, 1.55], ["door_in", -2 * CELL - 0.63, H, -CELL, 0, 1.55], to="doors")
    for z in (-1.5, 0.5, 1.5):
        h.floor(top, *[["floor_wood", x * CELL, z * CELL] for x in (-2, -1, 0, 1, 2)])
    h.floor(top, ["floor_wood", -2 * CELL, -HALF], ["floor_wood", -CELL, -HALF], ["floor_stair", 0.6, -HALF], ["floor_slim", 3.0, -HALF], ["floor_wood", 2 * CELL, -HALF])  # fmt: skip
    h.add(["rail_long", 0.6, top, -HALF + 0.77], ["rail_long", 0.6, top, -HALF - 0.77], ["rail_short", 2.43, top, -HALF, 1])
    # what a household has in its own colors stands in the plan as a word, "=blanket": another family in the same house brings its own (town.put)
    h.home = {"trade": "weaver", "blanket": BLUE, "clothes": BLUE, "cushion": BLUE}
    x, z, i = X - FACE, Z - FACE, SIDE
    h.add(
        # round the fire: the settle stands across, so three sides are closed and the way from the door leads in at the fourth
        ["chainpot~soup", -X + BACKWALL, 0, 0, 1], ["firewood_stack", -5.52, 0, 1.55, 1], ["fire_irons", -x, 0, -1.32, 1], ["settle_a", -4.45, 0, 2.02, 2.03], ["armchair_a", -3.05, 0, -0.75, 3.25], ["chair_a", -2.85, 0, 0.35, 2.95], ["rug_a", -3.22, 0.012, 0.45, 0.02, BLUE], ["hanging_a", -x, 0, 3.42, 1],
        # where they eat: eight at the long table, in the light of the bay
        ["table_long_a", -0.42, 0, 2.62, 0.01], ["bench_long_a", -0.42, 0, 3.32, 2.0], ["bench_long_a", -0.42, 0, 1.92, 0.01], ["runner_a", -0.42, 0, 2.62, 0.01, BLUE], *meal(-0.42, 2.62, (-0.85, -0.10, 0.70), 0.27), ["jug_b", -0.46, 0.762, 2.62, 0.4], ["jug_a", 0.32, 0.762, 2.64, 1.9], ["loaf~cut", -0.16, 0.762, 2.60, 0.1], ["candle_ring_a", -0.42, JOIST, 2.62, 0.2],
        # by the door
        ["chest_b", -x, 0, 3.35, 1], ["basket_a", -5.35, 0, 4.25, 0.3], *clothes(HALF - i, 3.45, 3, "=clothes"), ["broom", -4.25, 0, z, 2],
        # where they cook, and what stands below the stairs
        ["cupboard_a", HALF - i, 0, 0, 3], ["mortar", HALF - i - 0.34, 0.885, 0.25, 0.4], ["jug_a2", HALF - i - 0.33, 0.885, -0.24, 0.9], ["table_a", -0.95, 0, -1.72, 0.02], ["knife_board", -1.30, 0.755, -1.70, 0.3], ["carrots", -0.42, 0.755, -1.60, 0.4], ["turnips", -0.40, 0.755, -1.90, 0.8], ["eggs", -1.68, 0.755, -1.78, 0.6], ["pan", -0.92, 0.755, -1.86, 2.4], ["onion_string", -x, 1.95, -1.74, 1], ["onion_string", -x, 2.02, -1.94, 1],
        ["shelf_a", -x, 0, -2.55, 1], ["crock_a", -x + 0.11, 1.18, -2.25, 0.3], ["bowl_b", -x + 0.11, 1.18, -2.60, 0.3], ["bowl_b2", -x + 0.11, 1.23, -2.60, 0.9], ["jug_b2", -x + 0.11, 1.18, -2.88, 1.3], ["cup_a", -x + 0.10, 1.54, -2.35, 0.3], ["cup_a2", -x + 0.10, 1.54, -2.50, 1.3], ["plate_b", -x + 0.11, 1.54, -2.78, 0.3],
        ["cask", 0.70, 0, -3.35], ["sack_a", 0.10, 0, -z + 0.32, 0.15], ["sack_b", -0.38, 0, -z + 0.36, 0.5], ["bucket", 0.15, 0, -2.62, 0.3], ["basket_b", -0.62, 0, -3.40, 0.4],
        # the dye room
        ["vat", 4.70, 0, -3.35, 0.4, BLUE], ["tub_dye", 5.30, 0, -2.10, 0.1, RED], ["tub_dye", 3.55, 0, -4.05, 0.3, GOLD], ["skeins", 4.45, 0, -1.85, 1.02, BLUE], ["skeins", 3.35, 0, -3.10, 0.03, RED], ["skeins", 2.90, 0, -1.30, 1.0, GOLD],
        ["table_small", 3.25, 0, -0.40, 2.02], ["mortar", 3.25, 0.74, -0.42, 2.0], ["shelf_b", 4.75, 0, -i, 2], ["basket_yarn", 5.42, 0, -0.45, 0.3, GOLD], ["water_tub", 5.35, 0, -4.12, 0.4], ["stool_a", 1.75, 0, -4.10, 0.2],
        # where they sell
        ["bolts", 3.05, 0, i, 0, BLUE], ["bolts", 4.55, 0, i, 0, RED], ["table_a", 3.60, 0, 2.55, 0.03], ["basket_yarn", 3.15, 0.755, 2.55, 0.5, RED], ["shears", 3.75, 0.77, 2.45, 0.4], ["candlestick_a~new", 4.25, 0.755, 2.45], ["chair_a", 4.35, 0, 3.40, 2.3], ["chest_a", x, 0, 2.05, 3], ["rug_b", 3.10, 0.012, 1.45, 0.3, RED], ["stool_a", 1.75, 0, 3.95, 0.3], *clothes(HALF + i, 2.85, 1, RED), ["curtain_a", 2 * CELL, 0, z, 2],
        to="things",
    )  # fmt: skip
    h.add(
        # the parents in the box bed, the children, the smallest beside the warm chimney
        ["bed_box_a", -HALF - i, 0, 3.45, 3, BLUE], ["stool_a", -3.05, 0, 2.75, 0.3], ["candlestick_a~low", -3.05, 0.43, 2.75], ["rug_a", -4.05, 0.012, 2.75, 0.02, RED], ["curtain_b", -2 * CELL, 0, 4.70, 2, BLUE], ["wardrobe_a", -5.95, 0, 1.55, 1], ["chest_a", -5.95, 0, 3.60, 1], ["chair_a", -4.65, 0, 4.25, 2.3],
        ["bed_child_a", -3.05, 0, -CELL + 0.75, 0], ["bed_child_a", -1.72, 0, -1.62, 0], ["rug_b", -3.05, 0.012, -0.30, 0.05, GOLD], ["cradle_a", -4.05, 0, 0.62, 0.15, RED], ["horse_a", -2.62, 0.108, -0.15, 1.3],
        ["sconce_a~half", -HALF - i, 0, 2.12, 3], *clothes(-HALF - i, 0.05, 3, RED),
        # the closet over the stairs
        ["chest_b", -5.95, 0, -4.05, 1], *clothes(-3.40, -CELL - i, 2, BLUE), ["basket_b", -3.05, 0, -4.35, 0.4],
        # where they weave
        ["loom_a~half", 1.35, 0, 2.65, 2], ["wheel_a", 3.72, 0, 3.45, 2], ["basket_wool", 2.52, 0, 3.85, 0.2], ["basket_yarn", 2.60, 0, 2.05, 1.2, BLUE], ["rug_b", 3.95, 0.012, 1.55, 0.05, GOLD],
        ["bolts", 5.92, 0, 1.10, 3, BLUE], ["table_small", 5.60, 0, 2.20, 3], ["basket_yarn", 5.58, 0.74, 2.10, 0.6, RED], ["sconce_a~new", 5.95, 0, 3.55, 3], ["shelf_b", 3.55, 0, -4.72, 0], ["chest_b", 5.92, 0, -2.25, 3], ["basket_b", 5.45, 0, -4.25, 0.3], ["skeins", 4.85, 0, -3.30, 0.04, BLUE], ["curtain_a", 0.0, 0, 4.70, 2],
        ["table_round_a", 3.60, 0, -2.75, 0.1], ["stool_a", 3.00, 0, -2.35, 0.3], ["stool_a", 4.15, 0, -2.25, 1.3], ["basket_c", 3.60, 0.75, -2.75, 0.3],
        to="things", y=H,
    )  # fmt: skip
    h.add(
        # the helper sleeps at the dormer
        ["bed_loft_a", -4.40, 0, 3.10, 1], ["chest_b", -4.0, 0, -3.75, 0.03], ["rug_b", -3.45, 0.012, 2.35, 0.05, BROWN], ["table_small", -1.05, 0, 2.90, 2.03], ["lantern_a", -1.25, 1.088, 2.92, 2.2], ["jug_b3~drink", -0.85, 0.74, 2.95, 0.4], ["stool_a", -1.05, 0, 2.25, 0.2], ["basket_a", -2.45, 0, -3.35, 0.4],
        # the wool
        *pile("fleece_roll", 1.05, 3.95, 3), *pile("fleece_roll", 1.72, 3.95, 3), ["basket_wool", 3.55, 0, 3.20, 0.4], ["basket_b", 0.35, 0, 3.45, 0.7], ["skeins", 4.35, 0, 1.45, 0.05, GOLD], ["skeins", 4.35, 0, 2.15, 0.02, RED], ["sack_a", 4.75, 0, 3.55, 2.05], ["sack_a", 5.35, 0, 3.35, 2.5], ["sack_c", 4.15, 0, 3.75, 0.3], *pile("flax_bundle", 1.55, -3.95, 3, 0.20, 0.10), *pile("flax_bundle", 2.45, -3.95, 2, 0.20, 0.10), ["sack_b", 3.30, 0, -3.45, 0.1], ["sack_a", 3.95, 0, -3.55, 0.6], ["bolts", 5.92, 0, -1.40, 3, GREEN],
        to="things", y=top,
    )  # fmt: skip
    h.write()


def cutter():
    """a slate cutter, his old mother who knows herbs, a wife or a man and one child. A house of two floors, a kitchen under turf set across it later, a work shed that leans on it: an L with a tail"""
    h = House("cutter", "#b48d68", 0.06, 7.3)
    X, Z = 2.5 * CELL, 1.5 * CELL
    h.part(0, 0, 0, 5, 3, [
        dict(front=["win", "a", "pass", "b", "win"], right=["b", "win", "c"], back=["win", "b", "win2", "a", "win"], left=["a", "slope", "bars"]),
        dict(front=["fwin", "fwin2", "fa", "fb", "fwin"], right=["fwin", "fa", "fb"], back=["fwin2", "fa", "fwin2", "fb", "fwin2"], left=["fb", "fa", "fwin"]),
    ], "slate", ["gable_3", "gable_3"])  # fmt: skip
    # the kitchen: its ridge runs to the front, its right end stands against the house
    kx, far = HALF, Z + 3 * CELL
    h.part(kx, Z + 1.5 * CELL, 1, 3, 2, [dict(front=["win", "a", "eye"], back=["win2", "round_r", "c"], left=["b", "a"])], "turf", [None, "gable_2"], ends=("left",))  # fmt: skip
    # there the outside of the old house is the wall of the kitchen
    h.add(["lining_door", 0, 0, Z], ["lining", CELL, 0, Z], ["lining_gable", kx, H, Z])
    hz = far - BACKWALL
    h.chimney(kx, hz, 2, H + CELL + FRAME, "chimney_round")
    h.add(*[["tie_2", kx, H, Z + k * CELL, 1] for k in (0.75, 1.75)])
    # the shed: two cells along the left gable, open to the yard
    sx = -X - HALF
    h.part(sx, -0.5 * CELL, 3, 2, 1, [dict(front=["sw", "sw"], right=["sw"], left=["sw"])], None, None)
    for x, z, t in ((sx, -Z, 2), (sx, HALF, 0)):
        h.pieces = [p for p in h.pieces if not (p[0] == "shed_wall" and abs(p[1] - x) < 0.01 and abs(p[3] - z) < 0.01)]
    h.add(["shed_side", sx, 0, -Z, 2], ["shed_open_l", sx, 0, HALF, 0], *[["shed_post", -X - CELL, 0, z] for z in (HALF, -HALF, -Z)])
    y = MEASURE["shed"]
    h.add(["lean_a", -X, y, -CELL, 3], ["lean_b", -X, y, 0, 3], ["lean_end", -X, y, HALF, 3], ["lean_end_l", -X, y, -Z, 3])
    h.add(
        ["bench", -HALF - 0.42, -0.3, far - 1.35, 3],
        ["lantern", -HALF, 0, Z + CELL * 2.05, 3],
        ["herb_log", kx + CELL + 0.45, -0.3, Z + 2.55 * CELL, 1],
        ["wood_pile", kx + CELL + 0.45, -0.3, Z + 1.55 * CELL, 1],
        to="yard",
    )
    # the old house: a room to live and work in, the stairs along its back wall, behind the wall the chamber of the mother
    h.add(
        ["stair_l", -0.6, 0, -CELL], ["inner_a", HALF, 0, -CELL, 1], ["inner_door", HALF, 0, 0, 1], ["inner_b", HALF, 0, CELL, 1],
        ["prop", -HALF, 0, 0], *[["girder", x * CELL, H, 0] for x in (-2, -1, 0, 1, 2)],
    )  # fmt: skip
    h.add(["door_in", HALF, 0, 0.63, 1, 1.55], to="doors")
    for z in (0, 1):
        h.floor(H, *[["floor_wood", x * CELL, z * CELL] for x in (-2, -1, 0, 1, 2)])
    h.floor(H, ["floor_wood", -2 * CELL, -CELL], ["floor_slim", -3.0, -CELL], ["floor_stair", -0.6, -CELL], ["floor_wood", CELL, -CELL], ["floor_wood", 2 * CELL, -CELL])  # fmt: skip
    h.add(["rail_long", -0.6, H, -CELL + 0.77], ["rail_short", -2.43, H, -CELL, 1])
    # above: a passage along the back, two bedrooms to the front, a ceiling of boards
    h.add(
        ["inner_a", -2 * CELL, H, 0], ["inner_b", -CELL, H, 0], ["inner_door", 0, H, 0, 2], ["inner_b", CELL, H, 0], ["inner_door", 2 * CELL, H, 0, 2],
        ["inner_half", HALF, H, HALF / 2, 1], ["inner_a", HALF, H, CELL, 1],
    )  # fmt: skip
    h.add(["door_in", 0.63, H, 0, 2, 1.55], ["door_in", 2 * CELL + 0.63, H, 0, 2, 1.55], to="doors")
    for z in (-1, 0, 1):
        h.floor(2 * H, *[["floor_wood", x * CELL, z * CELL] for x in (-2, -1, 0, 1, 2)])
    x, z, i = X - FACE, Z - FACE, SIDE
    h.add(
        # the room: a table to work and to sit at with friends, in the light of two windows; what one takes off at the door
        ["table_a", -3.35, 0, 1.90, 2.02], ["bench_a", -3.35, 0, 2.62, 2.0], ["stool_a", -3.80, 0, 1.15, 0.5], ["stool_a", -2.85, 0, 1.12, 0.2], ["candlestick_a~half", -3.75, 0.755, 1.95], ["jug_a", -3.30, 0.755, 1.92, 0.7], ["cup_a", -3.02, 0.755, 1.75, 0.3], ["cup_a2", -2.75, 0.755, 2.05, 0.3],
        *clothes(-1.95, z, 2, BROWN), ["settle_a", HALF - i - 0.27, 0, 2.35, 3], ["rug_b", -0.10, 0.012, 2.05, 0.03, GREEN], ["chest_b", -x, 0, 2.65, 1], ["shelf_a", HALF - i, 0, -1.30, 3], ["jug_a2", HALF - i - 0.11, 1.18, -1.05, 0.7], ["bowl_a", HALF - i - 0.11, 1.18, -1.45, 0.2], ["plate_a", HALF - i - 0.11, 1.54, -1.30, 0.2],
        ["slate_stack", -5.05, 0, -z + 0.22, 0.05], ["slate_stack", -4.70, 0, -z + 0.22, 3.96], ["basket_b", -5.40, 0, -1.55, 0.3], ["cask", 0.70, 0, -2.45], ["sack_a", 0.12, 0, -z + 0.32, 0.12], ["broom", -5.55, 0, 1.25, 1],
        # the mother
        ["bed_a", 4.32, 0, -z + 1.06, 0], ["blanket_c~narrow", 4.32, 0, -z + 1.06, 0], ["pillow_a", 4.32, 0, -z + 1.06, 0], ["stool_a", 3.45, 0, -z + 0.35, 0.3], ["candlestick_a~low", 3.45, 0.43, -z + 0.35], ["rug_a", 3.55, 0.012, -1.45, 1.02, GREEN], ["curtain_b", x, 0, 0.0, 3, GOLD], ["chest_a", 2.20, 0, -z, 0], ["table_small", x - 0.30, 0, 0.38, 3], ["mortar", x - 0.30, 0.74, 0.40, 3], ["stool_a", 4.70, 0, 0.42, 0.5],
        ["rack", 2.35, 0, z, 2], ["shelf_b", x, 0, 2.05, 3], ["herb_rack", 4.05, JOIST, 1.45, 0.0], ["armchair_a", 4.35, 0, 2.60, 2.5], ["basket_a", 3.60, 0, 3.0, 0.6], *clothes(HALF + i, 2.35, 1, GRAY),
        # the kitchen: the table with its two benches in the middle, behind it the fire with two chairs
        ["chainpot~soup", kx, 0, hz, 2], ["firewood_stack", -0.45, 0, far - 0.48], ["fire_irons", 2.62, 0, far - FACE, 2], ["table_a", 1.65, 0, 5.72, 3.02], ["tablecloth_a", 1.65, 0, 5.72, 3.02], ["bench_a", 0.95, 0, 5.72, 3.0], ["bench_a", 2.35, 0, 5.62, 3.0], *meal(1.65, 5.72, (-0.45, 0.42), 0.24, by="b", turn=1), ["jug_b", 1.66, 0.762, 5.90, 0.4], ["loaf~cut", 1.64, 0.762, 5.60, 1.2],
        ["cupboard_a", -HALF + FACE, 0, 4.75, 1], ["mortar", -HALF + FACE + 0.33, 0.885, 4.55, 0.4], ["crock_a", 3.05, 0, 9.35, 1.0], ["bucket", 3.10, 0, 8.90, 0.4], ["bowl_b", -HALF + FACE + 0.36, 0.885, 4.95, 0.4], ["bowl_b2", -HALF + FACE + 0.36, 0.935, 4.95, 1.4], ["jug_b2", -HALF + FACE + 0.35, 0.885, 5.20, 0.4], ["onion_string", -HALF + FACE, 1.98, 5.62, 1], ["onion_string", -HALF + FACE, 1.90, 5.84, 1],
        ["armchair_a", 2.15, 0, 8.22, 5.72], ["chair_a", 0.15, 0, 8.20, 0.45], ["rug_b", 1.20, 0.012, 8.02, 0.03, RED], ["kettle", 1.95, 0, 8.72, 0.6],
        # the shed
        ["slate_bench~working", -X - CELL + 0.42, 0, -1.55, 1], ["slate_heap", -6.80, 0, -2.80, 0.1], ["basket_a", -7.95, 0, 0.45, 0.3], ["stool_a", -6.45, 0, -0.55, 0.4],
        to="things",
    )  # fmt: skip
    inn = Z - SIDE  # a wall of timber is thinner than one of stone
    h.add(
        # the bedroom of the parents
        ["bed_wide_a", -3.85, 0, inn - 1.07, 2], ["blanket_e~wide", -3.85, 0, inn - 1.07, 2], ["stool_a", -5.45, 0, inn - 0.35, 0.3], ["candle_c", -5.45, 0.43, inn - 0.35], ["chest_a", -5.92, 0, 1.05, 1], ["rug_a", -3.95, 0.012, 1.15, 1.02, RED], ["curtain_a", -5.95, 0, CELL, 1], ["wardrobe_a", HALF - i, 0, 1.25, 3], ["cradle_a", -2.35, 0, 2.55, 0.1, RED], ["chair_a", -1.65, 0, 2.70, 3.3], *clothes(-3.55, i, 0, GRAY),
        # the child
        ["bed_child_a", 5.15, 0, z - 0.60, 2], ["table_small", 3.30, 0, 3.10, 2], ["candlestick_a~half", 3.50, 0.74, 3.12], ["stool_a", 3.30, 0, 2.45, 0.2], ["rug_b", 4.10, 0.012, 1.75, 0.05, GOLD], ["curtain_b", 2 * CELL, 0, inn, 2, BLUE], ["chest_b", 1.95, 0, inn, 2], ["basket_a", 2.60, 0, 0.45, 0.6], *clothes(HALF + i, 1.55, 1, RED),
        # the passage
        *pile("flax_bundle", -4.75, -0.30, 3, 0.20, 0.10), ["basket_c", -3.95, 0, -0.42, 0.3], ["chest_b", -5.92, 0, -2.35, 1], ["shelf_b", 3.60, 0, -3.52, 0], ["rack", 5.92, 0, -2.0, 3], ["lantern_a", -5.88, 0.848, -2.45, 0.6], ["rug_b", -3.7, 0.012, -2.35, 0.03, BLUE],
        to="things", y=H,
    )  # fmt: skip
    h.write()


def smithy():
    """a smith's workshop, open to the yard: slates on the roof, for sparks would burn turf. 2 x 3 cells. Kiln and bloomery stand free on either side of it"""
    h = House("smithy", "#bfae92", 0.06, 6.3)
    X, Z = CELL, 1.5 * CELL
    h.part(0, 0, 0, 2, 3, [dict(front=["open", "open"], right=["a", "win", "b"], back=["win2", "c"], left=["b", "a", "c"])], "slate", ["gable_3", "gable_3"])  # fmt: skip
    h.add(["post", 0, 0, Z, 0], ["tie_3", HALF / 2, H, 0])
    fire = -X + BACKWALL
    h.chimney(fire, 0, 1, H + Z + FRAME, "chimney_round", foot="smoke_hood")
    x, z, i = X - FACE, Z - FACE, SIDE
    h.add(
        # the forge at the gable, its bellows to the open side; one step from the fire to the anvil
        ["forge~burning", fire - 0.23, 0, 0, 1],
        # at the back what he needs less often
        ["table_a", 1.25, 0, -z + 0.45, 0.01], ["knife", 0.85, 0.77, -z + 0.48, 0.4], ["sickle", 1.30, 0.77, -z + 0.50, 1.2], ["shears", 1.75, 0.77, -z + 0.42, 0.2],
        ["charcoal_heap", -1.45, 0, -z + 0.55, 0.1], ["chest_b", x, 0, 1.90, 3], ["cask", 1.80, 0, 2.95], ["stool_a", 0.35, 0, -2.05, 0.3], ["lantern_a", 1.55, 1.103, -z + 0.30, 0.0],
        to="things",
    )  # fmt: skip
    h.add(
        ["bench", X + 0.42, -0.30, 0.0, 1], ["wood_pile", 0.9, -0.32, -Z - 0.5, 2],
        ["kiln~burning", 6.6, 0, 2.4, 0], ["firewood_stack", 9.0, 0, 2.3, 3], ["clay_heap", 4.35, 0, 2.0, 0],
        ["bloomery~burning", -6.0, 0, 2.6, 0], ["charcoal_heap", -7.9, 0, 2.4, 0], ["firewood_stack", -4.35, 0, 1.4, 0],
        to="yard",
    )  # fmt: skip
    h.write()


cottage()
two_floors()
cutter()
smithy()
