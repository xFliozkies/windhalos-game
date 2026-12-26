"""What each piece is made of, in the words and units of game/materials/materials.json: a player who builds it needs this much. All amounts are first estimates from the size of the piece.
A post or a corner is counted by itself, so a house costs the sum of its pieces (kit.gd: made_of)."""

from geo import HALF, MEASURE

STONES = {"slate": 100, "lime mortar": 20, "limewash": 2}
TIMBER = {"oak beam": 9, "oak peg": 18, "hazel rod": 48, "clay": 40, "straw": 3, "lime mortar": 5, "limewash": 3}
WINDOW = {"oak rail": 6, "oak board": 1, "iron": 2}
DOOR = {"oak board": 14, "iron": 7, "oak peg": 10}
SHUTTERS = {"oak board": 4, "iron": 4}


def turf(cells, share=1.0):  # one side of the roof, one cell along the ridge
    return {
        k: max(1, round(v * share * cells / 3))
        for k, v in {"turf": 54, "oak board": 35, "oak beam": 7, "oak bark": 28, "slate slab": 3, "oak peg": 14, "limewash": 2.4}.items()
    }


def slates(cells, share=1.0):
    return {
        k: max(1, round(v * share * cells / 3))
        for k, v in {"roof slate": 205, "oak board": 35, "oak beam": 7, "iron": 8, "oak peg": 14, "limewash": 2.4}.items()
    }


def gable(cells, clay=1.0):
    k = (cells * HALF + 0.3) ** 2 / (2 * HALF * MEASURE["storey"])  # its area against that of a wall
    return {m: max(1, round(v * k * (clay if m in ("clay", "hazel rod") else 1))) for m, v in TIMBER.items()}


ROOFS = {
    f"{r}_{c}_{p}": (turf if r == "turf" else slates)(c, 0.25 if p == "end" else 1)
    for r, cs in MEASURE["roofs"].items()
    for c in cs
    for p in ("a", "b", "end")
}
SPANS = sorted({c for cs in MEASURE["roofs"].values() for c in cs})


MADE = {
    "stone_a": STONES,
    "stone_b": STONES,
    "stone_c": STONES,
    "stone_door": {"slate": 52, "slate slab": 2, "lime mortar": 11, "oak beam": 1, "limewash": 1},
    "stone_window": {"slate": 80, "slate slab": 1, "lime mortar": 16, "oak beam": 1, "limewash": 2},
    "foot_a": {"slate": 48, "lime mortar": 10},
    "foot_b": {"slate": 48, "lime mortar": 10},
    "corner": {"slate": 25, "lime mortar": 4},
    "corner_b": {"slate": 25, "lime mortar": 4},
    "corner_foot": {"slate": 12, "lime mortar": 2},
    "frame_a": TIMBER,
    "frame_b": TIMBER,
    "frame_window": {**TIMBER, "hazel rod": 38, "clay": 32},
    "frame_door": {**TIMBER, "hazel rod": 18, "clay": 15, "lime mortar": 2, "limewash": 1},
    "post": {"oak beam": 3, "oak peg": 2},
    "post_corner": {"oak beam": 4, "oak peg": 4},
    **ROOFS,
    **{f"gable_{c}": gable(c) for c in SPANS},
    **{f"gable_{c}_window": gable(c, 0.8) for c in SPANS if c > 2},
    **{f"gable_{c}_pair": gable(c, 0.7) for c in SPANS if c > 3},
    **{f"tie_{c}": {"oak beam": c, "oak peg": 4} for c in SPANS},
    "slate_open": slates(SPANS[-1], 0.85),
    "turf_open": turf(3, 0.85),
    "ridge_a": {"slate slab": 3, "lime mortar": 1},
    "ridge_b": {"slate slab": 3, "lime mortar": 1},
    "ridge_end": {"slate slab": 1},
    "hearth": {"slate": 96, "slate slab": 5, "oak beam": 1, "oak board": 1, "lime mortar": 15},
    "flue": {"slate": 40, "lime mortar": 8},
    "lantern": {"iron": 3, "horn pane": 4, "candle": 1},
    "floor_stone": {"slate slab": 7, "sand": 9},
    "floor_wood": {"oak board": 15, "oak beam": 3, "oak peg": 18},
    "floor_half": {"oak board": 8, "oak beam": 2, "oak peg": 9},
    "floor_slim": {"oak board": 8, "oak beam": 2, "oak peg": 9},
    "floor_stair": {"oak board": 9, "oak beam": 5, "oak peg": 14},
    "bench": {"oak log": 1, "oak beam": 1},
    "wood_pile": {"firewood": 40, "slate slab": 2, "oak board": 2},
    "inner_a": {**TIMBER, "oak beam": 6},
    "inner_b": {**TIMBER, "oak beam": 6},
    "inner_door": {**TIMBER, "oak beam": 6, "hazel rod": 28, "clay": 22, "lime mortar": 3, "limewash": 2},
    "inner_half": {k: max(1, round(v / 2)) for k, v in {**TIMBER, "oak beam": 6}.items()},
    "lining": {"oak beam": 4, "oak peg": 8, "hazel rod": 24, "clay": 20, "straw": 2, "lime mortar": 3, "limewash": 2},
    "lining_door": {"oak beam": 5, "oak peg": 8, "hazel rod": 12, "clay": 10, "straw": 1, "lime mortar": 2, "limewash": 1},
    "lining_gable": {"oak beam": 4, "oak peg": 10, "hazel rod": 28, "clay": 24, "straw": 2, "lime mortar": 3, "limewash": 2},
    "inner_boards": {"oak board": 22, "oak rail": 4, "oak peg": 30},
    "door_in": {"oak board": 10, "oak rail": 2, "iron": 4, "oak peg": 10},
    "stair": {"oak beam": 6, "oak board": 24, "oak rail": 6, "oak peg": 50},
    "rail_long": {"oak rail": 9, "oak peg": 14},
    "rail_short": {"oak rail": 4, "oak peg": 7},
    "girder": {"oak beam": 2, "oak peg": 2},
    "prop": {"oak beam": 3, "slate slab": 1, "oak peg": 4},
    "stoop": {"slate slab": 6, "slate": 36, "fieldstone": 20, "lime mortar": 5},
    "stoop_foot": {"slate": 48, "fieldstone": 24, "lime mortar": 6},
    "flight": {"slate slab": 9, "slate": 34, "fieldstone": 16, "lime mortar": 5},
    "parapet": {"slate": 10, "slate slab": 1, "lime mortar": 2},
    "parapet_2": {"slate": 24, "slate slab": 2, "lime mortar": 4},
    "shed_wall": {"oak board": 20, "oak beam": 3, "oak peg": 28},
    "shed_side": {"oak board": 26, "oak beam": 4, "oak peg": 32},
    "shed_open": {"oak beam": 4, "oak peg": 6},
    "shed_open_front": {"oak beam": 5, "oak peg": 8},
    "smoke_hood": {"oak beam": 7, "hazel rod": 60, "clay": 30, "straw": 4, "limewash": 1, "oak peg": 14},
    "charcoal_heap": {"charcoal": 12},
    "clay_heap": {"clay": 60},
    "shed_post": {"oak beam": 2, "slate slab": 1},
    "lean_a": {"roof slate": 80, "oak board": 15, "oak beam": 3, "iron": 3, "oak peg": 8},
    "lean_b": {"roof slate": 80, "oak board": 15, "oak beam": 3, "iron": 3, "oak peg": 8},
    "lean_end": {"roof slate": 8, "oak board": 2, "oak beam": 1},
    # the simple furniture
    "table_small": {"oak board": 2, "oak rail": 3, "oak peg": 8},
    "shelf_b": {"oak board": 2, "oak block": 4, "oak peg": 8, "fired clay": 9, "glaze": 3},
    "basket_wool": {"willow rod": 28, "fleece": 1},
    "basket_yarn": {"willow rod": 22, "wool yarn": 9, "red dye": 1},
    "tub_dye": {"oak board": 4, "ash rail": 2, "water": 3, "red dye": 4},
    "bucket": {"oak board": 1, "ash rail": 1, "rope": 1},
    "fire_irons": {"iron": 6},
    "broom": {"hazel rod": 1, "branch": 6, "cord": 1},
    "crook": {"hazel rod": 1},
    "cheeses": {"oak board": 4, "oak rail": 3, "oak peg": 12, "linen": 1},
    "churn": {"oak board": 2, "ash rail": 2, "ash pole": 1},
    "hay": {"straw": 12},
    "skeins": {"hazel rod": 1, "wool yarn": 7},
    "bolts": {"oak board": 5, "oak peg": 10, "wool": 12, "blue dye": 5},
    "vat": {"slate": 14, "clay": 6, "copper": 12, "water": 5, "blue dye": 6},
    "rack": {"oak rail": 6, "linen": 2, "cord": 1, "herb bunch": 6},
}
