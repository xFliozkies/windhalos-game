"""The desert of dunes: what stands where. All numbers are metres from the middle of the desert, x to the right, z towards us, as everywhere.
The game puts this land into a space of its own (DUNE in ../../game/main.gd). One comes out of the gate looking to -z, and before one lies the first view."""

import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from noise import spline

CHURCH = (320, -139)
CHURCH_LEVEL = 26.0
FINE = dict(x=-1024.0, z=-1024.0, s=1.0, nx=2048, nz=2048)
FAR = dict(x=-8192.0, z=-8192.0, s=8.0, nx=2048, nz=2048)  # the same dunes, on to the horizon
WIND = np.array([0.94, -0.34])  # as in game/look.json: it has heaped the dunes, so their steep sides look the way it blows

STAND = (0.0, 300.0)  # the first view: from here one looks to -z
GATE = dict(x=4.0, z=318.0, turn=0.0)  # the arch full of dust. turn as of a player who walks through it into the desert, degrees
ARCH = dict(x=92.0, z=150.0, turn=-30.0)  # the great arch in the middle distance; here one sees through
# Three hollows behind the dunes in the west, each seen only when one has gone round the end of a crest (tools/check_desert_memory.py measures it).
# quest.json says the same places; level: height of the water, or of the ground. flat, wide: half axes of the level floor and of the whole hollow, across the crests and along them
POND = dict(
    x=-512.0, z=518.0, rx=17.0, rz=11.0, level=7.5, flat=(25.0, 34.0), wide=(60.0, 88.0), bank=(-514.0, 532.0)
)  # the oasis; bank: from there one comes, and nothing tall grows before the water
COURT = dict(x=-826.0, z=746.0, level=10.5, flat=(15.0, 21.0), wide=(38.0, 62.0))  # the solar court
DOOR = dict(
    x=-884.0, z=866.0, level=10.5, flat=(12.0, 18.0), wide=(50.0, 70.0)
)  # the ancient door; at least 95 m from the edge of the fine land, where that melts into the coarse one
CANYON = dict(x=-698.0, z=672.0, turn=0.0)  # the split rock on the way from the oasis to the court
FORMER = (
    -30.0,
    186.0,
)  # here the oasis lay until 2026-12-28. The outposts and the stones of the first view still keep their distance from it, so that they stay where they are

# Great dunes by hand: the line of the crest with its height, and how steep it falls to both sides (degrees: to the wind, away from it)
RIDGES = [
    ([(40, -170, 7), (-40, -135, 21), (-120, -95, 37), (-190, -66, 51), (-250, -52, 66), (-310, -84, 50), (-385, -104, 32), (-470, -160, 12)], 17, 27),
    ([(-250, -52, 66), (-216, -14, 52), (-168, 16, 38), (-116, 34, 24), (-70, 38, 12), (-36, 30, 3)], 21, 30),  # its left side takes the evening light
    ([(500, -330, 8), (570, -250, 24), (610, -160, 32), (670, -80, 24), (750, -30, 8)], 16, 28),
    ([(-520, 330, 8), (-560, 420, 30), (-640, 500, 38), (-700, 600, 12)], 16, 28),
    ([(300, 420, 8), (380, 500, 28), (470, 540, 30), (560, 620, 10)], 16, 28),
    # round the low land and Veyrath, one behind the other, so that no side of the horizon is empty
    ([(-290, 110, 3), (-330, 180, 14), (-322, 250, 21), (-362, 325, 16), (-430, 380, 3)], 15, 29),
    ([(-520, 40, 4), (-585, 120, 25), (-560, 215, 35), (-625, 305, 25), (-710, 350, 5)], 17, 30),
    ([(-260, 420, 3), (-185, 452, 14), (-104, 440, 20), (-34, 472, 14), (40, 520, 2)], 15, 29),
    ([(236, 262, 2), (292, 220, 12), (348, 160, 19), (384, 92, 12), (398, 40, 2)], 15, 29),
    # what hides the oasis: in the north the second crest closes it, in the south two crests whose ends pass each other, and one goes in between them. The last number: their crest is cut into pieces so short that their inner side has no folds
    ([(-704, 588, 13), (-652, 594, 21), (-612, 588, 22), (-582, 578, 20), (-560, 566, 11)], 17, 29, 3.0),
    ([(-622, 668, 3), (-575, 654, 12), (-520, 632, 19), (-470, 590, 22), (-440, 530, 21), (-428, 470, 22), (-446, 424, 25), (-482, 394, 27), (-520, 382, 29), (-552, 374, 29), (-588, 376, 18), (-615, 390, 5)], 16, 29, 3.0),
    # what hides the court from the canyon, and the door from the court. One goes round their ends in the west
    ([(-748, 812, 24), (-756, 764, 22), (-770, 718, 21), (-797, 686, 20), (-830, 670, 19), (-856, 660, 15), (-880, 656, 6)], 17, 29, 3.0),
    ([(-800, 862, 24), (-826, 834, 22), (-856, 814, 19), (-884, 802, 14), (-908, 796, 5)], 17, 29, 3.0),
]  # fmt: skip

# Low crests that cross the first view between the stand and the great dune, by hand: x, z, height
LOW = [
    [(-86, 112, 1), (-74, 146, 6.5), (-66, 184, 9.0), (-62, 218, 9.4), (-46, 250, 7.0), (-26, 272, 1)],
    [(-190, 90, 1), (-172, 130, 8.0), (-160, 168, 9.5), (-172, 200, 1)],
    [(8, 120, 1), (40, 112, 5.2), (86, 96, 6.6), (130, 68, 4.4), (160, 40, 1)],
    [(-120, 110, 1), (-66, 118, 6.4), (-16, 100, 7.0), (24, 66, 5.4), (60, 20, 1)],
    [(130, 190, 1), (150, 158, 6.5), (190, 128, 8.5), (240, 110, 1)],
]
# Here the sand stays low: round these places (x, z) the high chains of dunes come up only slowly
QUIET = [(0, 300), (-60, 210), (-146, 236), (92, 150), (190, 40), (322, -64)]
# Villages: middle, turn, height of the ground there; the houses stand in dune_village.py
VILLAGES = dict(
    oasis=dict(x=-846.0, z=236.0, r=39.0, level=7.4),  # Veyrath, the abandoned village in the west
    well=dict(x=322.0, z=-64.0, r=45.0, level=9.0),  # Azhara, with the church on the north side
)


def settlements(seed=1):
    """Keep satellite villages inside the detailed terrain and outside the pilgrimage."""
    rng = np.random.default_rng(seed)
    occupied = [VILLAGES["well"], VILLAGES["oasis"], dict(x=FORMER[0], z=FORMER[1]), ARCH, GATE]
    result = {}
    for i, size in enumerate(("small", "large", "medium")):
        for _ in range(512):
            x, z = map(int, rng.integers(-910, 911, 2))
            if any((x - p["x"]) ** 2 + (z - p["z"]) ** 2 < 1000**2 for p in occupied):
                continue
            v = dict(x=x, z=z, level=9.0, r=42.0 if size == "large" else 27.0, layout=size, angle=int(rng.integers(360)))
            result[f"outpost_{i}"] = v
            occupied.append(v)
            break
    return result


VILLAGES.update(settlements())
# What one walks in the west, in straight pieces. No stone, no trunk and no steep sand lies on them. guide: from Veyrath over the six markers to the bank; court: through the canyon; door: round the last crest
ROUTES = dict(
    guide=[(-843, 317), (-811, 455), (-750, 591), (-638, 644), (-581, 617), (-548, 584), (-514, 532)],
    court=[(-514, 532), (-548, 584), (-581, 617), (-638, 644), (-672, 662), (-698, 668), (-722, 668), (-748, 650), (-800, 642), (-874, 642), (-898, 664), (-892, 690), (-840, 744)],
    door=[(-840, 744), (-860, 738), (-900, 758), (-920, 790), (-918, 830), (-906, 866), (-884, 884)],
)  # fmt: skip
# The bends at which each place comes into sight. Before them no sand lets it through
GAPS = dict(oasis=(-651, 644), court=(-877, 645), door=(-897, 756))
# The lines that heights, stones, plants and stalls keep to. Never change them: where these stand comes out of one row of random numbers, and one more or less free spot moves everything after it
WAYS = [
    spline([(4, 322), (3, 306), (-4, 286), (-20, 262), (-34, 236), (-38, 214)], 1.0),
    spline([(-808, 222), (-846, 236)], 1.0),  # into Veyrath by its gate. Nothing is trodden between there and here: nobody has gone that way for long
    spline([(-38, 214), (-8, 206), (28, 186), (60, 166), (84, 146), (96, 128), (128, 92), (176, 44), (226, 2), (276, -36), (300, -54), (322, -64)], 1.0),
]  # fmt: skip
# The ways people really walk, only a little trodden: what one sees on the sand, and place.json. Only color. The one to Azhara goes through the opening of the great arch and round the house,
# where the line above leads into rock and wall. tools/check_desert_memory.py measures how much is free beside it
TRODDEN = [
    *WAYS[:2],
    spline([(-38, 214), (-8, 206), (38.7, 179.7), (59.8, 176), (81.7, 175.8), (91.2, 171.6), (99.2, 164.2), (103.4, 155.3), (110, 147.9), (117.8, 140.2), (124.1, 131.4), (127.5, 119), (132, 102), (146, 78), (176, 44), (226, 2), (262, -25), (276, -37.5), (285, -50), (296, -56), (306, -58), (316.5, -61)], 1.0),
]  # fmt: skip


def off_routes(x, z):  # metres to the nearest of them
    best = 1e9
    for line in ROUTES.values():
        for (ax, az), (bx, bz) in zip(line, line[1:]):
            t = min(max(((x - ax) * (bx - ax) + (z - az) * (bz - az)) / ((bx - ax) ** 2 + (bz - az) ** 2), 0), 1)
            best = min(best, float(np.hypot(x - ax - t * (bx - ax), z - az - t * (bz - az))))
    return best


def turned(x, z, at):  # from the land into the frame of a thing that stands there with its turn (degrees, + left as for a player)
    a = np.radians(at.get("turn", 0.0))
    c, s = np.cos(a), np.sin(a)
    x, z = x - at["x"], z - at["z"]
    return x * c - z * s, x * s + z * c


def back(u, v, at):  # and back again
    a = np.radians(at.get("turn", 0.0))
    c, s = np.cos(a), np.sin(a)
    return at["x"] + u * c + v * s, at["z"] - u * s + v * c
