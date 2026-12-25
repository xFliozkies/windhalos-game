"""Heights, colors and baked light of the starting place. uv run play.py land
x goes right (east), z towards us (south); one looks to -z. Fine grid: 1 m, 2 x 2 km. Far grid: 8 m, 16 x 16 km."""

import numpy as np, json, sys, time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from scipy import ndimage, spatial

sys.path.insert(0, str(Path(__file__).parent))
from noise import *
import inside as I
import village
from inside import SUN, EAST, HIGH, FLOOR, FOG, UP, WAY_IN

OUT = Path(__file__).resolve().parent.parent / "game/data"
N = 2048
FINE = dict(x=-768.0, z=-1792.0, s=1.0)
FAR = dict(x=-8192.0, z=-8192.0, s=8.0)

# ---- the plan
PATH = spline(
    [
        (-9, 24),
        (-5.4, 8),
        (-3.2, 0),
        (-2.3, -6),
        (0.6, -13),
        (2.2, -19),
        (-1.5, -27),
        (-9, -35),
        (-13.5, -46),
        (-9, -60),
        (3, -74),
        (9, -90),
        (-3, -110),
        (-20, -134),
        (-24, -166),
        (-14, -206),
        (4, -262),
        (0, -320),
        (8, -372),
    ],
    1.0,
)
# through the crack (WAY_IN ends inside the island), over the tongue of land and up the mountain
PATH = np.concatenate([PATH, WAY_IN[WAY_IN[:, 1] > -574], spline([(9, -574), (16, -610), (60, -650), UP[0, :2]], 1.0), UP[:, :2]])
POND = dict(x=9000.0, z=9000.0, rx=61.0, rz=33.0, level=-90.0)  # the red land is dry: no water anywhere near
# The heart: the round place at the top of the mountain. Everything in this land points to it or away from it
HEART = I.MOUNT


def slabs():  # x, z, width, thickness, height, turn, lean
    r = np.random.default_rng(31)
    out = []
    for x, z, w, t, h, l in (
        (-58, -118, 8, 4.6, 13, 0.20),
        (76, -150, 9, 5.0, 16, 0.22),
        (-128, -262, 11, 6.0, 21, 0.24),
        (150, -286, 10, 5.5, 18, 0.26),
        (-330, -300, 13, 7.0, 25, 0.18),
        (300, -300, 12, 6.0, 22, 0.18),
        (-21, -24, 3.2, 2.0, 4.6, 0.24),
    ):
        out.append((x, z, w, t, h, l))
    return [(x, z, w, t, h, float(np.arctan2(x - HEART[0], z - HEART[1])), l) for x, z, w, t, h, l in out]


SLABS = slabs()
LEFT = dict(
    rim=[
        (-2650, -1900),
        (-2300, -1690),
        (-1900, -1600),
        (-1560, -1570),
        (-1345, -1610),
        (-1290, -1700),
        (-1370, -1840),
        (-1700, -2000),
        (-2200, -2100),
    ],
    top=[(-2650, 178), (-1900, 188), (-1500, 192), (-1290, 180)],
    foot=[(-2650, 160), (-1900, 142), (-1500, 116), (-1290, 108)],
    reach=620.0,
    rag=16.0,
    rise=18.0,
    soft=110.0,
)
TABLES = dict(west=I.WEST_ROCK, east=I.EAST_ROCK, left=LEFT)
STEP = (1.4, 9.5)  # how far behind the rock the land makes its step up to the top of a table mountain: fine grid, far grid
WALLS = {}  # the rock faces (cliffs.py), made once before the land is computed
HILLS = [  # middle x, z, half length, half width, height, turn, how flat the top is: the blue layers
    (-620, -2700, 900, 420, 150, 0.10, 0.45),
    (60, -3500, 1100, 480, 210, -0.12, 0.35),
    (-1650, -3900, 1200, 560, 265, 0.2, 0.5),
    (1700, -2650, 1150, 480, 215, -0.22, 0.55),
    (900, -4300, 1500, 560, 300, 0.1, 0.4),
    (2900, -3300, 1200, 700, 280, 0.5, 0.5),
    (-3600, -3000, 1300, 700, 290, -0.4, 0.45),
    (-700, -5900, 2300, 800, 430, 0.06, 0.3),
    (2300, -6300, 2000, 900, 470, -0.15, 0.35),
    (-3900, -5600, 1800, 900, 450, 0.35, 0.4),
    (5200, -4200, 1700, 1000, 460, 0.8, 0.4),
    (-6000, -2500, 1600, 1200, 430, 1.2, 0.4),
    (-1500, -400, 520, 330, 70, 0.9, 0.3),
    (1750, -700, 620, 400, 95, -0.7, 0.4),
    (-2600, 900, 900, 600, 150, 0.3, 0.4),
    (2500, 1000, 1000, 600, 170, -0.5, 0.4),
    (300, 2300, 1300, 600, 190, 0.1, 0.4),
    (-1400, 3300, 1500, 700, 260, -0.2, 0.4),
    (3200, 3500, 1600, 900, 330, 0.4, 0.4),
    (5600, 600, 1500, 1100, 380, 1.4, 0.4),
    (-5600, 2200, 1600, 1100, 380, 1.1, 0.4),
    (1200, 5800, 2400, 900, 430, 0, 0.4),
    (-4300, 6000, 1900, 1000, 430, 0.5, 0.4),
    (5300, 5600, 1900, 1000, 440, -0.6, 0.4),
]


def along(table, x):
    return np.interp(x, [p[0] for p in table], [p[1] for p in table])


def foot_at(t, x, z):
    return along(t["foot"], x) + t["rag"] * fbm(x, z, 95 if t["reach"] > 100 else 12, 47, 3)


def top_at(t, x, z):
    return np.maximum(along(t["top"], x), foot_at(t, x, z) + (1.5 if t["reach"] > 100 else 0.3))


def crown(t, d):
    return t["rise"] * (1 - np.exp(-np.clip(d, 0, None) / t["soft"]))


def rim_dist(t, x, z):  # metres inside the rim (negative outside), and a soft average of the nearest places on it
    big = t["reach"] > 100
    r = spline(t["rim"], 0.8 if big else 0.3, True)
    lo = r.min(0) - t["reach"] * 1.35
    hi = r.max(0) + t["reach"] * 1.35
    d = np.full(x.shape, -1e4, np.float32)
    nx = np.zeros(x.shape, np.float32)
    nz = np.zeros(x.shape, np.float32)
    m = (x > lo[0]) & (x < hi[0]) & (z > lo[1]) & (z < hi[1])
    if not m.any():
        return d, nx, nz
    tan = np.roll(r, -2, 0) - np.roll(r, 2, 0)
    out = np.stack([tan[:, 1], -tan[:, 0]], 1) * np.sign(np.sum(r[:, 0] * np.roll(r[:, 1], -1) - np.roll(r[:, 0], -1) * r[:, 1]))
    p = np.stack([x[m], z[m]], 1)
    q, i = spatial.cKDTree(r).query(p)
    d[m] = np.where(np.sum((p - r[i]) * out[i], 1) < 0, q, -q)
    cj = np.unique(np.r_[np.arange(0, x.shape[0], 4), x.shape[0] - 1])
    ci = np.unique(np.r_[np.arange(0, x.shape[1], 4), x.shape[1] - 1])
    g = np.ix_(cj, ci)
    far = r[:: 16 if big else 4]
    e, k = spatial.cKDTree(far).query(np.stack([x[g].ravel(), z[g].ravel()], 1), k=14)
    w = np.exp(-(e - e[:, :1]) / ((5 if big else 0.8) + 0.10 * e[:, :1]))
    w /= w.sum(1)[:, None]  # in the bays of the rim one single nearest point would jump
    jj, ii = np.meshgrid(
        np.interp(np.arange(x.shape[0]), cj, np.arange(len(cj))), np.interp(np.arange(x.shape[1]), ci, np.arange(len(ci))), indexing="ij"
    )
    up = lambda c: ndimage.map_coordinates((w * far[k, c]).sum(1).reshape(len(cj), len(ci)), [jj, ii], order=1).astype(np.float32)
    return d, up(0), up(1)


def ground(x, z, fine):
    x = x.astype(np.float32)
    z = z.astype(np.float32)
    r = np.hypot(x, z)
    h = 3.2 + 3.4 * grad(x / 430, z / 430, 1) + 1.5 * grad(x / 175, z / 175, 2) + smooth(300, 700, r) * 2.2 * grad(x / 90, z / 90, 3)
    # the hill we stand on: its brow runs from left to right just behind us
    h = (
        h
        + 25.5 * bump(x, z, -25, 82, 330, 118, 0.05)
        + 5.5 * bump(x, z, 95, 0, 60, 60)
        + 3.0 * bump(x, z, 22.8, -24, 15, 13)
        + 1.2 * bump(x, z, 20.2, -24, 4.07, 4.07)
        + 3.4 * bump(x, z, -20, -20, 13, 14)
        + 2.4 * bump(x, z, -48, -52, 26, 20)
        + 1.6 * bump(x, z, 30, -62, 22, 16)
    )
    h = h + 1.15 * bump(x, z, 1.6, 1.2, 6.5, 5.5)  # the player stands on a small rise, so that the path stays in sight
    h = h + 0.5 * grad(x / 31, z / 31, 5) + 0.22 * grad(x / 13, z / 13, 6) + (0.07 * grad(x / 4.7, z / 4.7, 7) if fine else 0)
    # the open land beyond the pond: rounded hills one behind the other across the view, higher with the distance, so that each lets the next one show over its back
    from_heart = np.hypot(x - HEART[0], z - HEART[1])
    roll = smooth(170, 420, r) * (0.12 + 0.88 * smooth(170, 420, from_heart))
    wide = x + 70 * grad(x / 420, z / 420, 13)
    deep_ = z + 60 * grad(x / 380, z / 380, 14)
    grow = 1 + np.clip(r / 1000, 0, 1.5)
    a = smooth(-0.12, 0.78, grad(wide / 330, deep_ / 150, 11))
    b = smooth(-0.15, 0.80, grad(wide / 165, deep_ / 80, 12))
    h = h + roll * grow * (11.5 * a + 4.8 * b + 1.1 * ridged(x, z, 60, 17, 2) - 1.6)
    # great hills, eaten by water: folds run down their flanks
    wx = x + 120 * grad(x / 700, z / 700, 21)
    wz = z + 120 * grad(x / 700, z / 700, 22)
    fold = ridged(wx, wz, 520, 23, 3)
    small = ridged(wx, wz, 170, 27, 2)
    far = np.zeros_like(h)
    for cx, cz, a, b, H, t, flat in HILLS:
        c, s = np.cos(t), np.sin(t)
        u = ((wx - cx) * c + (wz - cz) * s) / a
        v = (-(wx - cx) * s + (wz - cz) * c) / b
        e = np.sqrt(u * u + v * v) * (1 + 0.10 * fold)
        k = 1 - smooth(flat, 1.75, e)
        far = smax(far, H * k * (1 + 0.075 * fold * (1 - k) + 0.014 * small * (1 - k)), 30.0)
    h = h + far * smooth(500, 1200, r)
    h = h + smooth(700, 2600, r) * (16 * fbm(x, z, 900, 31, 3) + 1.2 * small)
    # table mountains. low: the land as if the tops were not there. roof: the tops, 12 m farther out than they reach. The rock edge (sd = 0) divides them for whoever stands there; the drawn land makes its step behind the rock
    h = smax(h, np.full_like(h, 1.1), 1.4)  # no second lake
    sd = np.full(h.shape, -1e3, np.float32)
    deep = np.zeros(h.shape, np.float32)
    roof = np.full(h.shape, -1e3, np.float32)
    for name, t in TABLES.items():
        d, nx, nz = rim_dist(t, x, z)
        R = t["reach"]
        foot = foot_at(t, x, z)
        big = R > 100
        rib = ridged(nx, nz, 78 if big else 9, 41, 2) * 0.7 + 0.3 * ridged(
            x, z, 130 if big else 14, 43, 2
        )  # folds run down from the cliff, so they depend on the nearest point of the rim
        q = np.clip(1 + d / R + 0.055 * rib * np.clip(-d / R * 4, 0, 1), 0, 1)
        slope = foot * ((0.52 * q**1.35 + 0.48 * q**3.4) if big else q**1.7) * (1 + 0.05 * rib * (1 - q))
        cand = np.where(d > 0, foot + 0.04 * d, h * (1 - q**1.2) + slope)
        h = np.where(d > -R, np.maximum(h, cand), h)
        e, b, y = WALLS[name].ask(x.ravel(), z.ravel())
        e, b, y = e.reshape(h.shape), b.reshape(h.shape), y.reshape(h.shape)
        near = e > -31
        dome = top_at(t, x, z) + crown(t, d) + (1.6 if big else 0.1) * grad(x / 60, z / 60, 43) * smooth(10, 40, d)
        dome = dome + (y - dome) * (1 - smooth(0, 24 if name == "left" else 15 if big else 3.5, e))
        up = near & (e > sd)
        roof = np.where(up, dome, roof)
        sd = np.where(up, e, sd)
        deep = np.where(up, b, deep)  # the turf bends down to the edge of the rock, which is higher here and lower there
    h = h + (2.6 * grad(x / 74, z / 74, 58) + 1.3 * grad(x / 33, z / 33, 59)) * smooth(60, 130, r) * smooth(
        80, 150, from_heart
    )  # low swells in the plain
    # the floor of the crack
    m = (np.abs(x - 5) < 60) & (z < -350) & (z > -620)
    if m.any():
        d = spatial.cKDTree(WAY_IN).query(np.stack([x[m], z[m]], 1))[0]
        w = 1 - smooth(9, 30, d)
        h[m] = h[m] * (1 - w) + (FLOOR + 0.35 * grad(x[m] / 9, z[m] / 9, 53) + 0.05 * d) * w
    e = np.full(h.shape, 9.0, np.float32)
    return h.astype(np.float32), roof.astype(np.float32), sd, deep, e


def bands(f, *a, n=32):  # any function of single points, in small strips on four threads: two grids are made at the same time
    cut = np.array_split(np.arange(a[0].shape[0]), n)
    with ThreadPoolExecutor(4) as e:
        r = list(e.map(lambda i: f(*[q[i[0] : i[-1] + 1] for q in a]), cut))
    return tuple(np.concatenate(k) for k in zip(*r)) if isinstance(r[0], tuple) else np.concatenate(r)


def make(g, fine):
    t0 = time.time()
    a = g["x"] + np.arange(N) * g["s"]
    b = g["z"] + np.arange(N) * g["s"]
    x, z = np.meshgrid(a, b)
    low, roof, sd, deep, shore = bands(lambda x, z: ground(x, z, fine), x, z)
    print("   land %.1f s" % (time.time() - t0))
    path = np.full(low.shape, 99.0, np.float32)
    if fine:  # the path has been walked into the ground
        m = (np.abs(x - 40) < 270) & (z > -1440) & (z < 60)
        d, _ = spatial.cKDTree(PATH).query(np.stack([x[m], z[m]], 1), workers=-1)
        path[m] = d
        soft = ndimage.gaussian_filter(low, 3.0)
        w = 1 - smooth(1.0, 5.0, path)
        low = (low * (1 - w) + soft * w - 0.18 * (1 - smooth(0.7, 1.9, path))).astype(np.float32)
    top = np.where(roof > -900, np.maximum(roof, low), low)
    stand = np.where(sd > 0, top, low)
    solid = np.where(deep > STEP[not fine], top, low)
    up = sd > -1.7 * g["s"]
    sd = np.where(
        (sd > -31) & (top < low + 0.35), np.where(sd > 0, 900.0, -900.0), sd
    )  # where the slope is higher than the rock there is no edge. stand: what a foot, a blade or a stone stands on. solid: what is drawn
    gx, gz = [np.where(up, np.gradient(top, g["s"], axis=k), np.gradient(low, g["s"], axis=k)).astype(np.float32) for k in (1, 0)]
    print(
        "heights %.1f s, %.1f to %.1f m, at the start %.2f"
        % (time.time() - t0, stand.min(), stand.max(), stand[int((0 - g["z"]) / g["s"]), int((0 - g["x"]) / g["s"])])
    )
    return x, z, low, stand, solid, top, sd, gx, gz, path, shore


def windows(g):  # table mountain -> its part of the grid
    for name, w in WALLS.items():
        if (name == "left") == (g is FAR):
            i = [int((k - g["x"]) / g["s"]) for k in (w.lo[0] - 24, w.hi[0] + 24)]
            j = [int((k - g["z"]) / g["s"]) for k in (w.lo[1] - 24, w.hi[1] + 24)]
            yield name, slice(max(j[0], 0), min(j[1] + 2, N)), slice(max(i[0], 0), min(i[1] + 2, N))


def edges(maps, g, sd):  # a map has no room for a step: close to the edge it takes over what lies a little farther in
    s = g["s"]
    for name, j, i in windows(g):
        e = sd[j, i]
        core = e >= 3.2 * s
        need = (e > -1.7 * s) & ~core
        if core.any():
            k = ndimage.distance_transform_edt(~core, return_distances=False, return_indices=True)
            [m[j, i].__setitem__(need, m[j, i][k[0][need], k[1][need]]) for m in maps]


def light(h, s, reach):  # how much of the sun and of the sky each point sees; at half the resolution
    q = h[::2, ::2]
    s = s * 2
    n = q.shape[0]
    jj, ii = np.mgrid[0:n, 0:n].astype(np.float32)
    per = []
    steps = np.unique(np.round(np.geomspace(1, reach / s, 26), 1))
    hd = SUN[[0, 2]] / np.hypot(SUN[0], SUN[2])
    rise = SUN[1] / np.hypot(SUN[0], SUN[2])
    lit = np.ones_like(q)

    def sun(k):
        v = ndimage.map_coordinates(q, [jj + hd[1] * k, ii + hd[0] * k], order=1, mode="nearest")
        return 1 - np.clip((v - q - rise * k * s) / (k * s * 0.06 + 0.4) + 0.5, 0, 1)

    with ThreadPoolExecutor(6) as e:
        lit = np.minimum.reduce(list(e.map(sun, steps)))
    D = 12

    def one(a):
        c, sn = np.cos(a * 2 * np.pi / D), np.sin(a * 2 * np.pi / D)
        t = np.zeros_like(q)
        for k in steps[::2]:
            v = ndimage.map_coordinates(q, [jj + sn * k, ii + c * k], order=1, mode="nearest")
            t = np.maximum(t, (v - q) / (k * s))
        return 1 - t / np.sqrt(1 + t * t)

    with ThreadPoolExecutor(6) as e:
        sky = sum(e.map(one, range(D)))
    up = lambda a: np.clip(ndimage.zoom(a, 2, order=1), 0, 1)
    return up(lit), up(sky / D)


def rising(
    h, s, reach
):  # for each point the angle at which the sun comes over the land in the morning, and how long before 180 it goes behind it in the evening; so the shadows of the hills can move with the sun
    q = h[::2, ::2]
    s = s * 2
    n = q.shape[0]
    jj, ii = np.mgrid[0:n, 0:n].astype(np.float32)
    steps = np.unique(np.round(np.geomspace(1, reach / s, 24), 1))
    angles = np.array([0, 2.5, 5, 8, 12, 17, 23, 30, 38, 48, 60, 90.0])
    out = []

    def one(job):  # how far the sun stands over the edge of the land, in degrees
        side, a = job
        d = side * np.cos(np.radians(a)) * EAST + np.sin(np.radians(a)) * HIGH
        flat = np.hypot(d[0], d[2])
        edge = np.full_like(q, -1.0)
        for k in steps:
            edge = np.maximum(
                edge, (ndimage.map_coordinates(q, [jj + d[2] / flat * k, ii + d[0] / flat * k], order=1, mode="nearest") - q) / (k * s)
            )
        return (np.degrees(np.arctan2(d[1], flat)) - np.degrees(np.arctan(edge))).astype(np.float32)

    with ThreadPoolExecutor(6) as e:
        m = list(e.map(one, [(side, a) for side in (1, -1) for a in angles[:-1]]))
    for part in (m[: len(angles) - 1], m[len(angles) - 1 :]):
        r = np.zeros_like(q)
        part = part + [np.full_like(q, 60.0)]
        for k in range(len(angles) - 1):
            hid = part[k] < 0
            r = np.where(
                hid, angles[k] + (angles[k + 1] - angles[k]) * np.clip(-part[k] / np.maximum(part[k + 1] - part[k], 1e-3), 0, 1), r
            )
        out.append(np.clip(ndimage.zoom(r, 2, order=1) / 90, 0, 1))
    return out


def colors(x, z, h, gx, gz, path, shore, curve, sd, fine):
    """what grows where: red gold against green, green path, blue heather and brown patches, alpha bare stone"""
    steep = np.hypot(gx, gz)
    gold = (
        0.55
        + 0.38 * fbm(x + 40 * grad(x / 60, z / 60, 61), z, 74, 62, 3)
        + 0.22 * fbm(x, z, 19, 66, 2)
        + 0.35 * fbm(x, z, 420, 69, 2)
        + np.clip(curve * (0.22 if fine else 0.02), -0.3, 0.3)
        - 0.5 * (1 - smooth(1.0, 2.2, shore))
    )
    gold = gold - 0.32 * smooth(350, 900, np.hypot(x, z))  # far slopes are greener
    dirt = (
        (1 - smooth(0.62, 1.25, path + 0.30 * grad(x / 2.7, z / 2.7, 71) + 0.10 * grad(x / 1.1, z / 1.1, 72))) if fine else np.zeros_like(h)
    )
    dirt = np.maximum(dirt, (1 - smooth(0.90, 0.955, shore)) * 0.8)
    heath = (
        smooth(0.33, 0.60, fbm(x * 0.62, z, 30, 81, 3) + 0.30 * fbm(x, z, 160, 84, 2)) * smooth(9, 16, np.hypot(x, z))
        if fine
        else smooth(0.3, 0.6, fbm(x * 0.6, z, 210, 85, 3)) * 0.5
    )
    heath = heath * smooth(1.3, 3.5, path) * smooth(1.15, 1.6, shore) * (1 - smooth(0.35, 0.6, steep))
    heath = heath * 0
    # grass only in large calm islands, and in the shelter behind the slabs; bare red earth between them, bare stone in the bowl
    from_heart = np.hypot(x - HEART[0], z - HEART[1])
    isle = fbm(x, z, 62 if fine else 210, 201, 3) + 0.35 * fbm(x, z, 230, 204, 2) + (0.16 * grad(x / 7, z / 7, 206) if fine else 0)
    if fine:
        isle = np.where(ISLAND["here"](x, z), isle - 0.22 * (1 - smooth(240, 420, from_heart)) - 0.8 * ISLAND["at"]("bare", x, z), isle)
        isle = isle - 1.6 * village.trodden(x, z)
        isle = isle + 0.30 * bump(x, z, 2, -4, 16, 13)
        for sx, sz, sw, st, sh, turn, lean in SLABS:
            ox, oz = np.sin(turn), np.cos(turn)
            far_, side = (x - sx) * ox + (z - sz) * oz, (x - sx) * oz - (z - sz) * ox
            isle = isle + 0.55 * np.exp(-((side / (sw * 0.8)) ** 2) - ((far_ - st * 1.6) / (st * 1.9)) ** 2)
            isle = np.where((np.abs(side) < sw * 0.55 + 0.3) & (np.abs(far_) < st * 0.62 + 0.3), -1, isle)
    dirt = np.maximum(dirt, 1 - smooth(-0.10, 0.13, isle)) * smooth(26, 34, from_heart + 2.0 * grad(x / 11, z / 11, 207))
    steep = np.maximum(steep, 1.4 * (1 - smooth(26, 34, from_heart + 2.0 * grad(x / 11, z / 11, 207))))
    # the meadow ends at the edge of the rock, sharp to a hand's breadth
    dirt = np.maximum(dirt, smooth(0.45, 0.75, steep))  # too steep for grass: earth, and above it the rock itself
    stone = 0.35 * smooth(0.8, 1.3, steep + 0.16 * fbm(x, z, 14 if fine else 90, 87, 2))
    s = 1.0 if fine else 8.0
    stone = np.where((sd > -1.2 * s) & (sd < 1.5 * s), np.maximum(stone * (sd < 0), np.clip(0.35 - sd / (2 * s), 0, 1)), stone)
    return np.stack([np.clip(gold, 0, 1), np.clip(dirt, 0, 1), np.clip(heath, 0, 1), np.clip(stone, 0, 1)], -1)


def more(x, z, h, path, shore):
    """what the meadow needs besides: red how close the path is, green how tall it grows, blue flowers, alpha wet ground"""
    near = 1 - smooth(0.8, 4.4, path + 0.7 * grad(x / 3.1, z / 3.1, 91))
    tall = 0.56 + 0.42 * fbm(x, z, 33, 92, 3) + 0.22 * fbm(x, z, 140, 93, 2)
    fl = np.zeros_like(near)  # nothing flowers here
    wet = 1 - smooth(0.985, 1.10, shore)
    return np.stack([near, np.clip(tall, 0, 1), fl, wet], -1)


ISLAND = {}  # what sculpt.py has left for the earth, on the same metres as the fine grid


def island():
    m = dict(np.load(OUT / "isle.npz"))
    i, j = int(I.X0 - FINE["x"]), int(I.Z0 - FINE["z"])
    m["bare"] = np.maximum(m["rocky"], smooth(0.1, 0.6, m["roof"] - m["earth"]) * (m["roof"] - m["earth"] < 3.0))
    m["bare"] = np.maximum(m["bare"], smooth(6.0, 3.5, m["rim"]))

    def at(name, x, z):  # x and z are whole metres
        a, b = np.clip((x - I.X0).astype(int), 0, I.NX - 1), np.clip((z - I.Z0).astype(int), 0, I.NZ - 1)
        return m[name][b, a]

    here = lambda x, z: (x >= I.X0) & (x < I.X0 + I.NX) & (z < Z_END)
    ISLAND.update(maps=m, at=at, here=here, j=slice(j, j + int(Z_END - I.Z0)), i=slice(i, i + I.NX))


Z_END = -453.0  # the last metre of the tongue of land. Nearer to us everything belongs to the land outside
VOID = -400.0  # height where there is nothing


def put_island(low, h, solid, top, sd, gx, gz, path):
    """the island takes its place in the maps. Back: what is drawn of the land outside, and of the island"""
    m, j, i = ISLAND["maps"], ISLAND["j"], ISLAND["i"]
    n = j.stop - j.start
    x, z = np.meshgrid(I.X0 + np.arange(I.NX), I.Z0 + np.arange(n))
    d = I._way_in.query(np.stack([x.ravel(), z.ravel()], 1), distance_upper_bound=40)[0].reshape(x.shape)
    d = np.where(np.isfinite(d), d, 40)
    floor = 1 - smooth(11, 15, d)  # the crack: the same earth in both spaces, so that nobody notices the change
    e = m["earth"][:n]
    k = smooth(-480, -458, z) * floor
    e = (e * (1 - k) + low[j, i] * k).astype(np.float32)
    outside = solid.copy()
    outside[j, i] = np.where(floor > 0.5, e, solid[j, i])
    land = m["rim"][:n] > 3.4
    land |= (d < 9) & (z > -520)
    inside = np.full_like(solid, VOID)
    inside[j, i] = np.where(land, e, VOID)
    ex = np.where(m["rim"][:n] > -6, e, VOID)
    for a in (low, h, solid, top):
        a[j, i] = np.where(land, e, VOID)
    sd[j, i] = -1e3
    soft = ndimage.gaussian_filter(e, 0.7)
    gz[j, i], gx[j, i] = np.gradient(soft)
    middle = spatial.cKDTree(PATH).query(np.stack([x.ravel(), z.ravel()], 1), distance_upper_bound=30, workers=-1)[0].reshape(x.shape)
    path[j, i] = np.minimum(np.where(np.isfinite(middle), middle, 99) / 2.6, 99)  # a broad way: many have gone up here
    return outside, inside, ex


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    from PIL import Image

    for name, g, reach in [q for q in (("fine", FINE, 900), ("far", FAR, 5000)) if len(sys.argv) < 2 or sys.argv[1] == q[0]]:
        if not WALLS:
            from cliffs import Wall, KINDS

            WALLS.update({k: Wall(k) for k in KINDS})
        fine = name == "fine"
        x, z, low, h, solid, top, sd, gx, gz, path, shore = make(g, fine)
        if fine:
            island()
        t0 = time.time()
        lit, sky = light(h, g["s"], reach)
        rise, down = rising(h, g["s"], reach)
        edges([lit, sky, rise, down], g, sd)
        range_ = (z < -300) & (z > -640) & (x > -1010) & (x < 1530)  # under the range the land stays low: range.py has cut its rock whole
        h, solid = np.where(range_, low, h), np.where(range_, low, solid)
        if fine:  # the land outside knows nothing of the island, and the other way round
            outside, inside, _ = put_island(low, h, solid, top, sd, gx, gz, path)
            j, i = ISLAND["j"], ISLAND["i"]
            m = {k: v[: j.stop - j.start] for k, v in ISLAND["maps"].items()}
            k = smooth(-470, -456, z[j, i])
            for a, b in ((rise, m["rise"]), (down, m["down"]), (sky, m["sky"]), (lit, 1 - smooth(0.36, 0.44, m["down"]))):
                a[j, i] = b * (1 - k) + a[j, i] * k
            outside.tofile(OUT / "fine_outside.f32")
            inside.tofile(OUT / "fine_inside.f32")
        cu = np.where(sd > -20, 0, ndimage.gaussian_filter(low, 6 if fine else 1.2) - ndimage.gaussian_filter(low, 22 if fine else 4))
        c = bands(lambda *q: colors(*q, fine), x, z, h, gx, gz, path, shore, cu, sd)
        h.tofile(OUT / f"{name}_height.f32")
        solid.tofile(OUT / f"{name}_solid.f32")
        for k, j, i in windows(g):
            np.savez(OUT / f"table_{k}.npz", low=low[j, i], roof=top[j, i], x=x[0, i.start], z=z[j.start, 0], s=g["s"])
        u8 = lambda a: np.clip(a * 255 + 0.5, 0, 255).astype(np.uint8)
        if name == "fine":
            Image.fromarray(u8(bands(more, x, z, h, path, shore)), "RGBA").save(OUT / "fine_more.png", compress_level=1)
        Image.fromarray(u8(c), "RGBA").save(OUT / f"{name}_grows.png", compress_level=1)
        k = 1 / np.sqrt(1 + gx * gx + gz * gz)
        Image.fromarray(u8(np.stack([0.5 - 0.5 * gx * k, 0.5 - 0.5 * gz * k, lit, sky], -1)), "RGBA").save(
            OUT / f"{name}_light.png", compress_level=1
        )
        Image.fromarray(u8(np.stack([rise, down], -1)), "LA").save(OUT / f"{name}_sun.png", compress_level=1)
        print(name, "light and colors %.1f s" % (time.time() - t0))
    json.dump(
        dict(
            fine=FINE,
            far=FAR,
            n=N,
            sun=SUN.tolist(),
            pond=POND,
            storm=[*HEART, I.TOP],
            isle=dict(x=I.X0, z=I.Z0, nx=I.NX // 4, nz=I.NZ // 4, s=4.0, middle=I.ISLE, low=I.BASE),
            places=I.PLACES,
            low=FLOOR,
            fog=FOG,
            path=PATH.round(2).tolist(),
        ),
        open(OUT / "place.json", "w"),
    )
