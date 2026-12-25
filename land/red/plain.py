"""The red land outside: where it lies in the world, how it goes over into the highland, its ground, and what grows there. ground.py puts it into the one map of the world.
The scripts of this folder count from a middle of their own: x = 0 there is x = AT[0] in the world. z is the same."""

import numpy as np
from scipy import spatial

import inside as I
from noise import fbm, grad, ridged, smax, smooth, spline

AT = (2048.0, 0.0)  # here the red land lies in the world, about two kilometres east of the start and outside the first view

# The way from the start: it leaves the old path behind the player's back, goes east over the hills, and through the crack into the fog. x, z in the world
WAY = spline(
    [
        (-5.4, 8), (4, 15), (18, 21), (38, 22), (62, 14), (92, 9), (130, 16), (175, 8), (225, -14), (285, -20), (350, -2), (420, 12), (500, 4),
        (580, -26), (660, -40), (745, -28), (835, -2), (925, 4), (1015, -22), (1110, -58), (1205, -66), (1300, -40), (1400, -22), (1500, -44),
        (1590, -84), (1690, -102), (1790, -84), (1880, -66), (1960, -62), (2012, -84), (2034, -126), (2030, -168), (2034, -206), (2052, -262), (2048, -320),
        (2056, -372),
    ],
    1.0,
)  # fmt: skip
WAY = np.concatenate([WAY, (I.WAY_IN + AT)[(I.WAY_IN[:, 1] < -373) & (I.WAY_IN[:, 1] > -530)]])
RANGE = dict(west=I.WEST_ROCK, east=I.EAST_ROCK)  # the rock left and right of the crack (range.py), counted from the middle of the red land


def slabs():  # x, z, width, thickness, height, lean: great slabs that lean away from the shard
    return [
        (x, z, w, t, h, float(np.arctan2(x - I.MOUNT[0], z - I.MOUNT[1])), lean)
        for x, z, w, t, h, lean in (
            (-58, -118, 8, 4.6, 13, 0.20),
            (76, -150, 9, 5.0, 16, 0.22),
            (-128, -262, 11, 6.0, 21, 0.24),
            (150, -286, 10, 5.5, 18, 0.26),
            (-330, -300, 13, 7.0, 25, 0.18),
            (300, -300, 12, 6.0, 22, 0.18),
            (-520, -28, 3.6, 2.2, 5.2, 0.24),  # the first one beside the way
        )
    ]


SLABS = slabs()


def weight(x, z):
    """How red the land is, 0 highland to 1; and how much of the red air, light and storm there is for an eye at this place, which begins farther out. x, z in the world.
    The first view from the start must stay free of it: nothing red where x is less than 1.3 times as far as z."""
    r = 500.0
    dx, dz = np.abs(x - 2380.0) - 1480.0 + r, np.abs(z + 150.0) - 750.0 + r  # a rounded box, metres inside its edge
    d = r - np.hypot(np.maximum(dx, 0), np.maximum(dz, 0)) - np.minimum(np.maximum(dx, dz), 0)
    d = np.minimum(d, 0.6 * (x + 1.3 * np.minimum(z, 0) - 100.0))
    near = d + 75 * fbm(x, z, 260, 901, 3) + 14 * grad(x / 38, z / 38, 905)
    return smooth(-110, 110, near).astype(np.float32), smooth(-480, 60, d).astype(np.float32)


def height(x, z, fine):
    """The red ground without the rock on it. x, z in the world"""
    from ground import foot_at, rim_dist

    x = (x - AT[0]).astype(np.float32)
    z = (z - AT[1]).astype(np.float32)
    r = np.hypot(x, z)
    h = 3.2 + 3.4 * grad(x / 430, z / 430, 1) + 1.5 * grad(x / 175, z / 175, 2) + smooth(300, 700, r) * 2.2 * grad(x / 90, z / 90, 3)
    h = h + 0.5 * grad(x / 31, z / 31, 5) + 0.22 * grad(x / 13, z / 13, 6) + (0.07 * grad(x / 4.7, z / 4.7, 7) if fine else 0)
    wide = x + 70 * grad(x / 420, z / 420, 13)
    deep = z + 60 * grad(x / 380, z / 380, 14)
    a = smooth(-0.12, 0.78, grad(wide / 330, deep / 150, 11))
    b = smooth(-0.15, 0.80, grad(wide / 165, deep / 80, 12))
    grow = 1 + np.clip(r / 1000, 0, 1.5)
    h = h + smooth(170, 420, r) * grow * (11.5 * a + 4.8 * b + 1.1 * ridged(x, z, 60, 17, 2) - 1.6)
    h = smax(h, np.full_like(h, 1.1), 1.4)
    for t in RANGE.values():  # it rises to the foot of the range
        d, nx, nz = rim_dist(t, x, z)
        foot = foot_at(t, x, z)
        rib = ridged(nx, nz, 78, 41, 2) * 0.7 + 0.3 * ridged(x, z, 130, 43, 2)
        q = np.clip(1 + d / t["reach"] + 0.055 * rib * np.clip(-d / t["reach"] * 4, 0, 1), 0, 1)
        slope = foot * (0.52 * q**1.35 + 0.48 * q**3.4) * (1 + 0.05 * rib * (1 - q))
        h = np.where(d > -t["reach"], np.maximum(h, np.where(d > 0, foot + 0.04 * d, h * (1 - q**1.2) + slope)), h)
    h = h + 2.6 * grad(x / 74, z / 74, 58) + 1.3 * grad(x / 33, z / 33, 59)  # low swells
    m = (np.abs(x - 5) < 60) & (z < -350) & (z > -580)  # the floor of the crack
    if m.any():
        d = spatial.cKDTree(I.WAY_IN[I.WAY_IN[:, 1] > -540]).query(np.stack([x[m], z[m]], 1))[0]
        w = 1 - smooth(9, 30, d)
        h[m] = h[m] * (1 - w) + (I.FLOOR + 0.35 * grad(x[m] / 9, z[m] / 9, 53) + 0.05 * d) * w
    return h.astype(np.float32)


def colors(x, z, gx, gz, path, curve, fine, change=None, from_heart=None):
    """What grows where, as colors() in ../ground.py: grass only in large calm islands and in the shelter behind the slabs, bare red earth between them. x, z count from the middle of the red land.
    The island (isle_ground.py) uses it too: change does something to the islands of grass, from_heart is the distance to the shard, where nothing grows"""
    steep = np.hypot(gx, gz)
    gold = (
        0.55
        + 0.38 * fbm(x + 40 * grad(x / 60, z / 60, 61), z, 74, 62, 3)
        + 0.22 * fbm(x, z, 19, 66, 2)
        + 0.35 * fbm(x, z, 420, 69, 2)
        + np.clip(curve * (0.22 if fine else 0.02), -0.3, 0.3)
        - 0.32 * smooth(350, 900, np.hypot(x, z))
    )
    dirt = (
        (1 - smooth(0.62, 1.25, path + 0.30 * grad(x / 2.7, z / 2.7, 71) + 0.10 * grad(x / 1.1, z / 1.1, 72)))
        if fine
        else np.zeros_like(steep)
    )
    isle = fbm(x, z, 62 if fine else 210, 201, 3) + 0.35 * fbm(x, z, 230, 204, 2) + (0.16 * grad(x / 7, z / 7, 206) if fine else 0)
    if change:
        isle = change(isle)
    elif fine:
        for sx, sz, sw, st, sh, turn, lean in SLABS:
            ox, oz = np.sin(turn), np.cos(turn)
            far, side = (x - sx) * ox + (z - sz) * oz, (x - sx) * oz - (z - sz) * ox
            isle = isle + 0.55 * np.exp(-((side / (sw * 0.8)) ** 2) - ((far - st * 1.6) / (st * 1.9)) ** 2)
            isle = np.where((np.abs(side) < sw * 0.55 + 0.3) & (np.abs(far) < st * 0.62 + 0.3), -1, isle)
    dirt = np.maximum(dirt, 1 - smooth(-0.10, 0.13, isle))
    if from_heart is not None:  # bare stone in the bowl
        bowl = smooth(26, 34, from_heart + 2.0 * grad(x / 11, z / 11, 207))
        dirt = dirt * bowl
        steep = np.maximum(steep, 1.4 * (1 - bowl))
    dirt = np.maximum(dirt, smooth(0.45, 0.75, steep))  # too steep for grass: earth, and above it the rock itself
    stone = 0.35 * smooth(0.8, 1.3, steep + 0.16 * fbm(x, z, 14 if fine else 90, 87, 2))
    return np.stack([np.clip(gold, 0, 1), np.clip(dirt, 0, 1), np.zeros_like(steep), np.clip(stone, 0, 1)], -1)
