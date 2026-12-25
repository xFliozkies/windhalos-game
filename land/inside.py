"""The other space: whoever goes through the crack comes out on an island that floats in the clouds, with nothing round about, and on it stands the mountain with the shard.
Here is the plan: the range with the crack, the coast of the island, the way up, the heights. sculpt.py cuts the rock out of it, ground.py takes the earth."""

import numpy as np
from scipy import ndimage, spatial
from noise import spline, smooth, ridged, grad, fbm

SUN = np.array([-0.80, 0.60, 0.12])
SUN = SUN / np.linalg.norm(SUN)  # towards the sun: from the left, a little behind us, 36 degrees high
# The sun climbs in the east (right of the first view), goes a little behind us and sets in the west; the moon follows the same way at night. Angle on this way: 0 rises, 90 highest, 180 sets
EAST = np.array([1.0, 0.0, 0.0])
HIGH = np.array([0.0, SUN[1], SUN[2]]) / np.hypot(SUN[1], SUN[2])

# ---- outside: a range of rock across the whole land, with one crack in it
FLOOR = 6.0  # height of the ground in the crack
CRACK = [(8, -372), (12, -408), (-7, -446), (17, -486), (-3, -526), (10, -566), (12, -600)]  # it bends, so that nobody sees through
HALF = 12.5  # half the width of the crack at the top of its walls
FOG = (12.0, -494.0)  # here one sees nothing, and here one space ends and the other begins
WAY_IN = spline(CRACK, 1.0)
_way_in = spatial.cKDTree(WAY_IN)
BACK = -585.0


def halves():  # the outlines of the rock left and right of the crack
    c = WAY_IN[(WAY_IN[:, 1] < -424) & (WAY_IN[:, 1] > BACK + 14)][::14]
    west = [
        (-10, -408),
        (-70, -399),
        (-150, -404),
        (-240, -388),
        (-330, -371),
        (-430, -380),
        (-540, -352),
        (-660, -330),
        (-800, -322),
        (-930, -330),
    ]
    west += [(-960, -440), (-920, BACK - 10), (-700, BACK), (-450, BACK), (-200, BACK), (-60, BACK)]
    east = [
        (34, -406),
        (100, -414),
        (190, -398),
        (300, -402),
        (410, -380),
        (520, -386),
        (650, -362),
        (790, -366),
        (930, -338),
        (1090, -330),
        (1300, -322),
        (1440, -330),
    ]
    east += [(1470, -440), (1430, BACK - 10), (1150, BACK), (850, BACK), (550, BACK), (300, BACK), (110, BACK)]
    return west + [(x - HALF, z) for x, z in c[::-1]], east + [(x + HALF, z) for x, z in c[::-1]]


def tight(x, z):  # inside the crack the rock may stand out only a little, or it would close it
    return 0.16 + 0.84 * smooth(15, 75, _way_in.query(np.stack([x, z], 1))[0])


_w, _e = halves()
_all = dict(reach=130.0, rag=3.0, rise=14.0, soft=50.0, tight=tight)
WEST_ROCK = dict(
    rim=_w, top=[(-900, 96), (-620, 122), (-420, 150), (-250, 138), (-120, 168), (-14, 192)], foot=[(-700, 13), (0, 12)], **_all
)
EAST_ROCK = dict(rim=_e, top=[(20, 164), (150, 172), (300, 140), (470, 156), (760, 120), (1300, 98)], foot=[(0, 12), (840, 14)], **_all)

# ---- the island. Its maps have one point per metre
X0, Z0, NX, NZ = -660, -1792, 1400, 1360
ISLE = (40.0, -1118.0)
MOUNT = (52.0, -1185.0)
BASE = 8.0
TOP = 318.0  # height of the round place with the shard
R_TOP = 27.0
HALF_WAY = 5.5  # half the width of the way

# The way up, drawn by hand. Direction seen from the middle of the mountain (0: towards the crack, + to the right as one arrives), distance from the middle, height
WAY = [
    (4, 520, 7.5), (-3, 455, 8), (-12, 400, 10), (-17, 350, 17), (-9, 306, 27), (8, 276, 39), (26, 262, 51), (42, 256, 61), (52, 246, 67),
    (54, 230, 73), (43, 216, 81), (24, 208, 92), (4, 206, 104), (-17, 209, 115), (-36, 212, 125), (-52, 208, 132), (-72, 198, 144),
    (-94, 190, 158), (-116, 186, 171), (-138, 178, 183), (-157, 170, 191), (-178, 160, 201), (-202, 152, 213), (-226, 146, 224), (-250, 141, 234),
    (-270, 135, 241), (-292, 125, 250), (-316, 115, 260), (-340, 109, 269), (-364, 104, 277), (-388, 97, 284), (-412, 88, 289), (-440, 76, 297),
    (-472, 62, 306), (-508, 47, 313), (-548, 33, 318), (-585, 20, 318),
]  # fmt: skip
GROUNDS = (  # wide places on the way: which point of WAY, radius. Here something will wait
    (8, 26.0),  # the hairpin on the right shoulder
    (15, 38.0),  # high over the plain, on the left: room for a village
    (20, 33.0),  # behind the mountain, under the great overhang: an older village
    (25, 22.0),  # on the right, a long way down
    (31, 17.0),  # below the cloud
)


def around(a, r):  # direction in degrees, distance -> x, z
    a = np.radians(a)
    return MOUNT[0] + r * np.sin(a), MOUNT[1] + r * np.cos(a)


def way_up():  # x, z, height, half width, metre by metre
    k = np.array(WAY, float)
    fine = np.linspace(0, len(k) - 1, 12000)
    from scipy.interpolate import PchipInterpolator, CubicSpline

    a, r = CubicSpline(np.arange(len(k)), k[:, 0])(fine), CubicSpline(np.arange(len(k)), k[:, 1])(fine)
    x, z = around(a, r)
    s = np.r_[0, np.cumsum(np.hypot(np.diff(x), np.diff(z)))]
    y = PchipInterpolator(np.arange(len(k)), k[:, 2])(fine)
    rise = np.gradient(y, s)
    half = np.full(len(s), HALF_WAY)
    for at, wide in GROUNDS:
        d = np.abs(s - np.interp(at, fine, s))
        rise = rise * smooth(wide * 0.7, wide * 1.3, d)
        half = np.maximum(half, HALF_WAY + (wide - HALF_WAY) * np.sqrt(np.clip(1 - (d / wide) ** 2, 0, 1)))
    rise = ndimage.gaussian_filter1d(rise, 60)
    y = np.r_[0, np.cumsum(0.5 * (rise[1:] + rise[:-1]) * np.diff(s))]
    y = k[0, 2] + y * (k[-1, 2] - k[0, 2]) / y[-1]
    m = np.arange(0, s[-1], 1.0)
    return np.stack([np.interp(m, s, q) for q in (x, z, y, half)], 1), [np.interp(at, fine, s) for at, _ in GROUNDS]


UP, _at = way_up()
PLACES = [tuple(float(v) for v in UP[int(m)][:3]) + (wide,) for m, (_, wide) in zip(_at, GROUNDS)]
_up = spatial.cKDTree(UP[:, :2])


def village(
    n, back
):  # the frame of a village on the n-th of the PLACES: its middle, how it is turned, its height. x along the way, z out to the drop
    x, z, y, _ = PLACES[n]
    along = UP[np.hypot(UP[:, 0] - x, UP[:, 1] - z) < 30.0]
    mid = along[:, :2].mean(0)
    dx, dz = along[-1, :2] - along[0, :2]
    nx, nz = np.array([-dz, dx]) / np.hypot(dx, dz)
    if nx * (x - MOUNT[0]) + nz * (z - MOUNT[1]) < 0:
        nx, nz = -nx, -nz
    return float(mid[0] - nx * back), float(mid[1] - nz * back), float(np.arctan2(nx, nz)), y


VILLAGES = [  # frame, and the yards the mountain leaves free for the houses: x from, to, z from, to
    (village(1, 0.8), [(-32.0, 32.0, -30.5, 8.0)]),
    (village(2, 0.8), [(-20.5, 20.5, -20.5, 8.0), (-31.0, 31.0, -14.0, 8.0)]),
]


def local(frame, x, z):  # from the land into the frame of a village
    c, s = np.cos(frame[2]), np.sin(frame[2])
    dx, dz = x - frame[0], z - frame[1]
    return dx * c - dz * s, dx * s + dz * c


def yard(x, z):  # metres to the nearest yard, less than 0: in it; and how high it lies
    d, y = np.full(x.shape, 1e3), np.zeros(x.shape)
    for frame, boxes in VILLAGES:
        u, v = local(frame, x, z)
        for x0, x1, z0, z1 in boxes:
            p, q = np.maximum(x0 - u, u - x1), np.maximum(z0 - v, v - z1)
            e = np.hypot(np.maximum(p, 0), np.maximum(q, 0)) + np.minimum(np.maximum(p, q), 0)
            y = np.where(e < d, frame[3], y)
            d = np.minimum(d, e)
    return d, y


RIDGES = [  # direction, distance and height where it begins and ends, half its width: shoulders and buttresses that give the mountain its form
    (-30, -34, 300, 268, 30, 92, 12),
    (18, 14, 176, 140, 128, 206, 10),
    (-14, -10, 172, 136, 150, 222, 9),
    (84, 78, 330, 200, 22, 120, 16),
    (112, 104, 300, 190, 40, 168, 12),
    (146, 150, 320, 210, 24, 142, 16),
    (-74, -70, 330, 232, 20, 108, 14),
    (-108, -104, 322, 226, 26, 128, 12),
    (-150, -154, 340, 210, 18, 150, 16),
    (62, 66, 300, 268, 26, 44, 14),
]
LAYERS = np.array(
    [-60, -20, 10, 58, 84, 138, 172, 232, 262, 318, 370], float
)  # the beds of the stone: where one terrace ends and the next begins


def terraced(y, x, z):
    """slopes of earth below, a band of rock above, bed by bed"""
    y = y + 16.0 * grad(x / 210, z / 210, 401) + 5.0 * grad(x / 70, z / 70, 402) + 2.0 * grad(x / 31, z / 31, 403)
    i = np.clip(np.searchsorted(LAYERS, y) - 1, 0, len(LAYERS) - 2)
    lo, hi = LAYERS[i], LAYERS[i + 1]
    t = (y - lo) / (hi - lo)
    c = 0.66 + 0.16 * grad(x / 90 + i * 7.3, z / 90, 405)  # how far the slope of earth reaches before the rock begins
    up = 0.40 + 0.16 * grad(x / 110 + i * 3.1, z / 110, 407)  # and how high it lies against it
    earth = up * (0.45 * t / c + 0.55 * np.clip(t / c, 0, 1) ** 2.2)
    rock = up + (1 - up) * np.clip((t - c) / np.maximum(0.985 - c, 0.05), 0, 1) ** 0.8
    return lo + (hi - lo) * np.where(t < c, earth, rock)


def maps():
    x, z = np.meshgrid(X0 + np.arange(NX, dtype=np.float32), Z0 + np.arange(NZ, dtype=np.float32))
    # the coast
    dx, dz = x - ISLE[0], z - ISLE[1]
    a, r = np.arctan2(dz, dx), np.hypot(dx, dz)
    coast = 618 * (1 + 0.045 * np.sin(2 * a + 0.8) + 0.035 * np.sin(3 * a + 2.0) + 0.022 * np.sin(5 * a + 4.1))
    coast = coast + 26 * grad(x / 120, z / 120, 411) + 11 * grad(x / 44, z / 44, 413) + 4 * grad(x / 15, z / 15, 415)
    land = r < coast
    land |= np.hypot((x - 8) / 46, (z + 505) / 52) < 1 + 0.12 * grad(x / 13, z / 13, 417)  # the tongue of land where one arrives
    land = ndimage.binary_opening(land, iterations=3)
    name, _ = ndimage.label(land)
    land = name == name[int(ISLE[1] - Z0), int(ISLE[0] - X0)]
    rim = np.where(land, ndimage.distance_transform_edt(land), -ndimage.distance_transform_edt(~land)).astype(np.float32)
    rim = ndimage.gaussian_filter(rim, 1.2)
    # the plain
    plain = (
        BASE
        - 1.0
        + 3.6 * grad(x / 210, z / 210, 421)
        + 1.6 * grad(x / 83, z / 83, 423)
        + 0.5 * grad(x / 29, z / 29, 425)
        + 0.18 * grad(x / 11, z / 11, 427)
    )
    plain = plain - 5.0 * (1 - smooth(0, 60, rim)) ** 2  # it bends down to the coast
    d_in = _way_in.query(np.stack([x.ravel(), z.ravel()], 1), distance_upper_bound=60)[0].reshape(x.shape)
    w = 1 - smooth(12, 46, np.where(np.isfinite(d_in), d_in, 99))
    plain = plain * (1 - w) + FLOOR * w
    # the way
    d, near = _up.query(np.stack([x.ravel(), z.ravel()], 1), workers=-1)
    way = (d - UP[near, 3]).reshape(x.shape).astype(np.float32)  # metres to the edge of the way, less than 0: on it
    way_y = UP[near, 2].reshape(x.shape).astype(np.float32)
    d, y = yard(x, z)
    way_y = np.where(d < way, y, way_y).astype(np.float32)
    way = np.minimum(way, d).astype(np.float32)
    # The mountain is a skin stretched over what is fixed: the plain at its foot, the way, the top, and some ridges and hollows. On every fourth metre
    q = (slice(None, None, 4), slice(None, None, 4))
    X, Z = x[q], z[q]
    dx, dz = X - MOUNT[0], Z - MOUNT[1]
    r, a = np.hypot(dx, dz), np.degrees(np.arctan2(dx, dz))
    foot = 352 + 30 * np.sin(np.radians(3 * a + 40)) + 20 * np.sin(np.radians(5 * a - 60)) + 26 * grad(X / 90, Z / 90, 431)
    held = np.full(X.shape, np.nan, np.float32)
    held[r > foot] = plain[q][r > foot]
    for a0, a1, r0, r1, y0, y1, wide in RIDGES:
        t = np.linspace(0, 1, 200)
        px, pz = around(a0 + (a1 - a0) * t, r0 + (r1 - r0) * t)
        e, i = spatial.cKDTree(np.stack([px, pz], 1)).query(np.stack([X, Z], -1).reshape(-1, 2))
        on = e.reshape(X.shape) < wide
        held = np.where(on & (way[q] > 14), (y0 + (y1 - y0) * t[i]).reshape(X.shape), held)
    held = np.where(way[q] < 2.0, way_y[q], held)
    held[r < R_TOP + 2] = TOP
    fix = np.isfinite(held)
    i = ndimage.distance_transform_edt(~fix, return_distances=False, return_indices=True)
    skin = held[i[0], i[1]]
    for size in (24, 12, 6, 3, 1.5, 1):  # from coarse to fine, so that it settles quickly
        for _ in range(60):
            skin = np.where(fix, held, ndimage.gaussian_filter(skin, size) if size > 1 else ndimage.uniform_filter(skin, 3))
    s = ndimage.zoom(skin, 4, order=1)[: x.shape[0], : x.shape[1]]
    s = ndimage.gaussian_filter(s, 3)
    dx, dz = x - MOUNT[0], z - MOUNT[1]
    r = np.hypot(dx, dz)
    steep = ndimage.gaussian_filter(np.hypot(*np.gradient(s)), 8)
    free = smooth(1, 16, way) * smooth(0.10, 0.40, steep) * smooth(R_TOP, R_TOP + 12, r)
    s = s + free * (9.0 * (ridged(x, z, 95, 433, 3) - 0.35) + 2.5 * grad(x / 26, z / 26, 435))
    some = smooth(-0.45, 0.05, fbm(x, z, 120, 437, 2)) * smooth(
        0.25, 0.60, steep
    )  # not everywhere: some slopes are earth from top to bottom
    h = s + (terraced(s, x, z) - s) * free * some
    h = np.maximum(h, plain - 0.5)
    # smooth only where it is earth, so that the bands of rock keep their edges
    g = np.hypot(*np.gradient(h))
    soft = ndimage.gaussian_filter(h, 2.2)
    rocky = smooth(0.85, 1.25, ndimage.gaussian_filter(g, 1.0))
    h = soft * (1 - rocky) + ndimage.gaussian_filter(h, 0.8) * rocky
    w = 1 - smooth(-1.5, 3.0, way)  # the way itself is level across
    h = h * (1 - w) + (way_y + 0.10 * grad(x / 6, z / 6, 439)) * w
    top = 1 - smooth(R_TOP - 4, R_TOP + 1, r)
    h = h * (1 - top) + TOP * top
    g = np.hypot(*np.gradient(ndimage.gaussian_filter(h, 0.7)))
    rocky = smooth(0.85, 1.25, g)
    return dict(x=x, z=z, h=h.astype(np.float32), rim=rim, way=way, way_y=way_y, rocky=rocky.astype(np.float32), plain=plain)


if __name__ == "__main__":
    import time
    from PIL import Image

    t = time.time()
    m = maps()
    print(
        "%.1f s, the way is %d m long, at most %.2f steep" % (time.time() - t, len(UP), np.gradient(UP[:, 2]).max()),
        [np.round(p) for p in PLACES],
    )
    gz, gx = np.gradient(m["h"])
    n = 1 / np.sqrt(1 + gx * gx + gz * gz)
    s = np.clip((0.7 * gx + 0.5 * gz + 0.6) * n, 0, 1)
    c = np.stack([s, s * 0.6, s * 0.55], -1)
    c = np.where((m["rocky"] > 0.5)[..., None], c * [0.75, 0.9, 1.1], c)
    c = np.where((m["way"] < 0)[..., None], c * 0.4 + [0.55, 0.42, 0.3], c)
    c[m["rim"] < 0] = 0.1
    Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8)).save("/tmp/lead/red/plan.png")
