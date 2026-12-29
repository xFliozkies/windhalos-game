"""The sand: heights, what lies where, and baked light. Writes game/data/dune/ (place.json, fine_* 1 m, far_* 8 m)."""

import json
import time
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from scipy import ndimage, spatial

import dune_plan as P
from ground import SUN, bands, light, picture, rising
from noise import fbm, grad, smax, smooth, spline
from where import OUT


def wave(x, z, long, high, seed, turn, lee=0.15, rare=0.0):
    """One family of dunes across the wind: a long back to the wind, a sharp crest, a steep slip face behind it. The crests wander, swell and end."""
    a = np.arctan2(P.WIND[1], P.WIND[0]) + turn
    u, v = x * np.cos(a) + z * np.sin(a), -x * np.sin(a) + z * np.cos(a)
    t = u / long + 0.85 * grad(u / (3.1 * long), v / (2.3 * long), seed) + 0.16 * grad(u / (1.1 * long), v / (0.8 * long), seed + 1)
    t = t - np.floor(t)
    much = smooth(
        -0.42 + rare, 0.50 + rare, grad(u / (2.3 * long), v / (2.9 * long), seed + 2) + 0.25 * grad(u / long, v / (0.9 * long), seed + 3)
    )
    up = np.clip(t / (1 - lee), 0, 1)
    down = np.clip((1 - t) / lee, 0, 1)
    f = np.where(t < 1 - lee, 0.45 * up**1.3 + 0.55 * (0.5 - 0.5 * np.cos(np.pi * up)), down * (0.72 + 0.28 * down))
    return high * much * f


def window(x, z, lo, hi):  # the part of a grid between two corners
    return slice(*np.searchsorted(z[:, 0], (lo[1], hi[1]))), slice(*np.searchsorted(x[0], (lo[0], hi[0])))


def crest(
    x, z, line, wind, lee, piece=14.0
):  # a great dune along a line of points (x, z, height) on a grid, sharp on top, wide and hollow at its foot
    out = np.zeros(x.shape, np.float32)
    r = spline(line, piece)
    flat = 1.35 / np.tan(np.radians(min(wind, lee)))
    wide = r[:, 2].max() * flat + 12
    w = window(x, z, r[:, :2].min(0) - wide, r[:, :2].max(0) + wide)
    x, z, high = x[w], z[w], out[w]
    if not high.size:
        return out
    px = x + 9 * grad(x / 70, z / 70, 71) + 0.7 * grad(x / 23, z / 23, 73)
    pz = z + 9 * grad(x / 70, z / 70, 72) + 0.7 * grad(x / 23, z / 23, 74)
    for (ax, az, ah), (bx, bz, bh) in zip(r, r[1:]):  # the highest of what each piece of the crest heaps up, so nothing jumps
        wide = max(ah, bh) * flat + 12
        i = window(x, z, (min(ax, bx) - wide, min(az, bz) - wide), (max(ax, bx) + wide, max(az, bz) + wide))
        t = np.clip(((px[i] - ax) * (bx - ax) + (pz[i] - az) * (bz - az)) / ((bx - ax) ** 2 + (bz - az) ** 2), 0, 1)
        qx, qz, top = px[i] - ax - (bx - ax) * t, pz[i] - az - (bz - az) * t, np.maximum(ah + (bh - ah) * t, 0.01)
        d = np.hypot(qx, qz)
        away = (qx * P.WIND[0] + qz * P.WIND[1]) / np.maximum(d, 0.01)  # 1: on the side away from the wind
        k = np.tan(np.radians(wind + (lee - wind) * smooth(-0.3, 0.3, away)))
        high[i] = np.maximum(high[i], top * np.clip(1 - d * k / (top * 1.35), 0, 1) ** 1.35)
    return out


def chains(
    x, z
):  # the high dunes: two families that run into each other, with quiet basins between them, and mountains of sand on the horizon
    d = [np.hypot(x - a, z - b) for a, b in P.QUIET]
    d = -45 * np.logaddexp.reduce([-q / 45 for q in d])  # how far to the nearest quiet place, without an edge half way between two
    near = smooth(140, 460, d)
    c = smax(wave(x, z, 560, 42, 101, 0.16, 0.16, 0.04), wave(x, z, 410, 31, 111, -0.50, 0.16, 0.10), 8.0) * near
    return smax(c, wave(x, z, 1150, 94, 121, 0.30, 0.17, -0.04) * smooth(1000, 2300, np.hypot(x, z)) - 14, 14.0)


def height(x, z):
    x, z = np.asarray(x, np.float32), np.asarray(z, np.float32)
    far = np.hypot(x, z)
    big = smax(wave(x, z, 250, 17, 11, 0.0), wave(x, z, 330, 15, 21, 0.55, 0.13, 0.1), 5.0)
    calm = 1 - 0.55 * np.exp(-(((x - 10) / 210) ** 2) - ((z - 170) / 120) ** 2)  # the wide low land of the first view
    h = 6.0 + smax(big * calm * (1 + 0.6 * smooth(900, 3000, far)), chains(x, z) - 7, 7.0)  # - 7: where there are none, nothing changes
    h = h + wave(x, z, 92, 4.4, 31, -0.2, 0.17) * (0.4 + 0.6 * calm) + wave(x, z, 33, 0.95, 41, 0.12, 0.2)
    h = h + 0.8 * grad(x / 120, z / 120, 51) + 0.22 * grad(x / 21, z / 21, 52)
    return h.astype(np.float32)


def great(h, x, z, s):  # the great dunes over the others
    for line, *how in P.RIDGES:
        q = np.array(line)[:, :2]
        lo, hi = q.min(0) - 400, q.max(0) + 400
        w = window(x, z, lo, hi)
        c = crest(x[w], z[w], line, *how)
        soft = ndimage.gaussian_filter(c, 9.0 / s)  # where two pieces of a crest meet, a fold would run down the slope
        at_top = np.clip((c - soft) / 0.9, 0, 1)
        h[w] = smax(h[w], 5.0 + soft + (c - soft) * at_top, 7.0)
    return h


def places(x, z, h):  # level ground where people live, and the hollows of the oasis, the court and the door
    sx, sz = P.STAND
    # the first view: a broad back of sand with the gate on it, which falls away before us
    up = (
        15.4
        + 0.35 * grad(x / 11, z / 11, 61)
        - 8.6 * smooth(6, 50, sz - z)
        + 1.3 * np.exp(-(((x - sx - 9) / 9) ** 2) - ((z - sz + 6) / 6) ** 2)
    )
    e = np.hypot((x - sx) / 1.35, (z - sz - 10) / 1.0)
    w = 1 - smooth(18, 60, e)
    h = h * (1 - w) + up * w
    # a low crest from the right down into the middle of the picture, as in the reference
    h = smax(
        h,
        5.0
        + crest(
            x,
            z,
            [(92, 200, 4.0), (70, 220, 8.4), (48, 238, 10.4), (30, 250, 10.2), (13, 260, 8.0), (-3, 268, 5.0), (-18, 276, 1.0)],
            21,
            30,
        ),
        1.0,
    )
    for line in P.LOW:  # and more of them behind it
        h = smax(h, 5.0 + crest(x, z, line, 14, 31), 1.3)
    a, b = P.turned(x, z, P.ARCH)
    w = 1 - smooth(0.8, 1.9, np.hypot(a / 46, b / 24))
    h = h * (1 - w) + (np.minimum(h, 9.0) * 0.4 + 0.6 * 7.6 + 0.4 * grad(x / 17, z / 17, 62)) * w
    for v in P.VILLAGES.values():
        d = np.hypot(x - v["x"], z - v["z"]) + 5 * grad(x / 26, z / 26, 63)
        w = 1 - smooth(v["r"] * 0.86, v["r"] * 1.55, d)
        h = h * (1 - w) + (v["level"] + 0.30 * grad(x / 15, z / 15, 64) + 0.10 * grad(x / 5, z / 5, 65)) * w
    cx, cz = P.CHURCH
    apron = np.hypot(np.maximum(abs(x - cx) - 9, 0), np.maximum(abs(z - cz) - 11, 0))
    # Low shoulders on either side of the processional road. Keep the ramp free of steps.
    area = (abs(x - cx) < 100) & (abs(z + 112) < 85)
    u, v = x[area] - cx, z[area]
    hill = np.clip((-v - 80) / 49, 0, 1)
    terrace = sum(smooth(edge - 4, edge + 4, -v) for edge in (86, 99, 112, 125)) / 4
    shoulder = smooth(3, 11, abs(u))
    weight = (1 - smooth(44, 86, abs(u))) * smooth(70, 82, -v) * (1 - smooth(150, 194, -v))
    height = 9 + (P.CHURCH_LEVEL - 9) * (hill * (1 - shoulder) + terrace * shoulder)
    h[area] += (height - h[area]) * weight
    h += (P.CHURCH_LEVEL - h) * (1 - smooth(0, 4, apron))
    for q in (P.POND, P.COURT, P.DOOR):  # a low floor between the crests, long as they are; the sand comes down to it in tongues
        a, b = P.turned(x, z, dict(x=q["x"], z=q["z"], turn=30.0))
        far = 1 + 0.34 * grad(x / 47, z / 47, 69) + 0.12 * grad(x / 19, z / 19, 70)
        inner, outer = np.hypot(a / q["flat"][0], b / q["flat"][1]), np.hypot(a / q["wide"][0], b / q["wide"][1]) * far
        w = smooth(0, 1, np.clip((1 - outer) / np.maximum(1 - outer + np.maximum(inner - 1, 0) * 0.6, 1e-6), 0, 1))
        floor = q["level"] + (1.0 if q is P.POND else 0.0) + 0.5 * smooth(0.9, 2.2, inner) * grad(x / 17, z / 17, 72)
        h = h * (1 - w) + np.minimum(h, floor) * w if q is P.POND else h * (1 - w) + floor * w
    e = shore(x, z)
    p = P.POND
    bed = p["level"] - 1.5 + 1.62 * smooth(0.35, 1.03, e) + 0.9 * smooth(1.0, 2.6, e)
    w = 1 - smooth(1.2, 2.9, e)
    h = h * (1 - w) + np.minimum(h, bed) * w
    return h


def shore(x, z):  # 1: the edge of the water
    p = P.POND
    return np.hypot((x - p["x"]) / p["rx"], (z - p["z"]) / p["rz"]) * (1 + 0.16 * grad(x / 11, z / 11, 66) + 0.05 * grad(x / 4, z / 4, 67))


def near_house(x, z, at, radius):
    # Compute the same circular mask inside a small square, once per footprint.
    cx, cz = at["x"], at["z"]
    area = window(x, z, (cx - radius, cz - radius), (cx + radius, cz + radius))
    rows, cols = np.nonzero(np.hypot(x[area] - cx, z[area] - cz) < radius)
    return rows + area[0].start, cols + area[1].start


def floors(h, x, z):  # under a house the ground lies level
    import dune_village as V

    for x0, x1, z0, z1, at in V.footprints():
        m = near_house(x, z, at, 14)
        u, v = P.turned(x[m], z[m], at)
        d = np.hypot(np.maximum(np.maximum(x0 - u, u - x1), 0), np.maximum(np.maximum(z0 - v, v - z1), 0))
        w = 1 - smooth(0.8, 3.2, d)
        h[m] = h[m] * (1 - w) + h[int(at["z"] - P.FINE["z"]), int(at["x"] - P.FINE["x"])] * w
    return h


def banks(x, z):  # sand the wind has heaped against the walls of the houses
    import dune_village as V

    out, under = np.zeros(x.shape, np.float32), np.zeros(x.shape, np.float32)
    for x0, x1, z0, z1, at in V.footprints():
        m = near_house(x, z, at, 16)
        u, v = P.turned(x[m], z[m], at)
        d = np.hypot(np.maximum(np.maximum(x0 - u, u - x1), 0), np.maximum(np.maximum(z0 - v, v - z1), 0))
        inside = (u > x0 + 0.4) & (u < x1 - 0.4) & (v > z0 + 0.4) & (v < z1 - 0.4)
        much = 0.55 * smooth(-0.15, 0.55, grad(x[m] / 5.5, z[m] / 5.5, 68))
        free = V.door_side(u, v, z1, at)  # nobody lets the sand lie before the door
        out[m] = np.maximum(out[m], np.where(inside, 0, much * np.exp(-((d / 1.3) ** 2)) * free))
        deep = np.minimum(np.minimum(u - x0, x1 - u), np.minimum(v - z0, z1 - v))
        under[m] = np.maximum(
            under[m], 0.35 * free * ((deep > 0.1) & (deep < 1.2))
        )  # the grid is coarse: behind the wall it goes down, or the bank would look through the floor
    return np.where(under > 0, -under, out)


def points(g):
    return np.meshgrid(g["x"] + np.arange(g["nx"]) * g["s"], g["z"] + np.arange(g["nz"]) * g["s"])


def distance_to_ways(x, z, lines=P.WAYS):
    way = np.full(x.shape, 99.0, np.float32)
    m = (np.abs(x) < 420) & (np.abs(z) < 420)
    way[m] = spatial.cKDTree(np.concatenate(lines)).query(np.stack([x[m], z[m]], 1), workers=-1)[0]
    return way


def heights(name, g, far):
    x, z = points(g)
    h = great(bands(height, x, z), x, z, g["s"])
    if name == "fine":
        h = places(x, z, h)
        way = distance_to_ways(x, z)
        w = 1 - smooth(1.5, 7.0, way)
        h = h * (1 - w) + ndimage.gaussian_filter(h, 3.0) * w - 0.10 * (1 - smooth(0.6, 1.7, way))
        h = ndimage.gaussian_filter(floors(h, x, z), 0.55)  # a crest is sharp, but no saw
        h = h + banks(x, z)
        # at its edge the fine land is what the coarse one is, so that nobody sees where one ends
        i = (np.arange(g["nx"]) + g["x"] - P.FAR["x"]) / P.FAR["s"]
        soft = ndimage.map_coordinates(far, np.meshgrid(i, i, indexing="ij"), order=1)
        e = np.minimum(np.minimum(x - g["x"], g["x"] + g["nx"] - 1 - x), np.minimum(z - g["z"], g["z"] + g["nz"] - 1 - z))
        w = 1 - smooth(8, 90, e)
        h = h * (1 - w) + soft * w
    h = h.astype(np.float32)
    h.tofile(OUT / f"{name}_height.f32")
    h.tofile(OUT / f"{name}_solid.f32")
    return h


def shone(name):  # the baked light
    g = P.FAR if name == "far" else P.FINE
    h = np.fromfile(OUT / f"{name}_height.f32", np.float32).reshape(g["nz"], g["nx"])
    gz, gx = np.gradient(h, g["s"])
    lit, sky = light(h, h, g["s"], 500 if name == "fine" else 4000)
    k = 1 / np.sqrt(1 + gx * gx + gz * gz)
    return np.stack([0.5 - 0.5 * gx * k, 0.5 - 0.5 * gz * k, lit, sky], -1), f"{name}_light.png"


def shadows(name):  # when the sun comes over the dunes, and when it goes
    g = P.FAR if name == "far" else P.FINE
    h = np.fromfile(OUT / f"{name}_height.f32", np.float32).reshape(g["nz"], g["nx"])
    return np.stack(rising(h, h, g["s"], 700 if name == "fine" else 4000), -1), f"{name}_sun.png"


def shelter(x, z):
    """Solid footprints and the quiet air downwind of them, in the spare channel of fine_grows."""
    import dune_village as V

    out = np.zeros(x.shape, np.float32)
    door = (
        "door",
        0,
        dict(x=P.DOOR["x"], z=P.DOOR["z"], turn=0.0),
    )  # the gatehouse over the stair (game/remembrance/door.gd): nothing blows through its doorway
    for kind, _, at in [*V.stands(), door]:
        if kind == "door":
            x0, x1, z0, z1, reach = -2.1, 2.1, -1.2, 5.6, 8.0
        elif kind in V.SIZE:
            x0, x1, z0, z1 = V.SIZE[kind]
            reach = 13.0 if kind == "tower" else 8.0
        elif kind == "wall":
            x0, x1, z0, z1, reach = -3.4, 3.4, -0.35, 0.35, 4.0
        else:
            continue
        area = window(x, z, (at["x"] - 24, at["z"] - 24), (at["x"] + 24, at["z"] + 24))
        for distance in np.arange(0, reach, 0.75):
            u, v = P.turned(x[area] - P.WIND[0] * distance, z[area] - P.WIND[1] * distance, at)
            edge = np.maximum(np.maximum(x0 - u, u - x1), np.maximum(z0 - v, v - z1))
            cover = (1 - smooth(0.65, 2.3 + 0.14 * distance, edge)) * (1 - smooth(0, reach, distance))
            np.maximum(out[area], cover, out=out[area])
    return out


def lies(name, g, h):  # what lies where: green, path, bare ground with stones, shelter; path, ripples, slip face, wet
    x, z = points(g)
    gz, gx = np.gradient(h, g["s"])
    steep = np.hypot(gx, gz)
    low = ndimage.gaussian_filter(h, 14 / g["s"]) - h  # more than 0: a hollow
    slip = smooth(0.36, 0.50, steep)  # fresh sand that slides: nothing lies on it, no ripple stays
    wash = smooth(0.05, 0.42, fbm(x, z, 85, 81, 3) + 0.18 * np.clip(low, -1, 1.5)) * (1 - smooth(0.10, 0.24, steep))
    ripple = smooth(-0.42, 0.22, fbm(x, z, 47, 84, 2) + 0.3) * (1 - slip)
    green, wet, path = [np.zeros_like(h)] * 3
    if name == "fine":
        e, way = shore(x, z), distance_to_ways(x, z, P.TRODDEN)
        green = (1 - smooth(1.15, 2.1, e + 0.35 * grad(x / 6, z / 6, 86))) * smooth(0.94, 1.03, e)
        wet = 1 - smooth(0.99, 1.16, e)
        path = 1 - smooth(0.7, 2.0, way + 0.5 * grad(x / 3, z / 3, 87))
        for v in P.VILLAGES.values():  # trodden, with small stones
            d = np.hypot(x - v["x"], z - v["z"]) + 6 * grad(x / 14, z / 14, 88)
            path = np.maximum(path, 0.85 * (1 - smooth(v["r"] * 0.45, v["r"] * 1.05, d)))
            wash = np.maximum(wash, 0.7 * (1 - smooth(v["r"] * 0.7, v["r"] * 1.2, d)))
        for q in (P.ARCH, P.GATE):  # what has crumbled from the arches
            a, b = P.turned(x, z, q)
            far = np.hypot(a / (42 if q is P.ARCH else 11), b / (17 if q is P.ARCH else 7)) + 0.3 * grad(x / 7, z / 7, 89)
            wash = np.maximum(wash, 1 - smooth(0.7, 1.25, far))
        wash = wash * (1 - green)
        # dry herbs further out, in patches: from a crest the hollow is no empty bowl. Only color; no plant is placed by it
        dry = (1 - smooth(1.6, 5.2, e + 1.6 * grad(x / 19, z / 19, 90))) * smooth(-0.15, 0.40, grad(x / 9, z / 9, 91))
        green = np.maximum(green, 0.42 * dry * smooth(0.94, 1.03, e))
        crests(h, x, z, steep)
    c = lambda *a: np.clip(np.stack(a, -1), 0, 1)  # noqa: E731
    picture(c(green, path, wash, shelter(x, z) if name == "fine" else np.zeros_like(h)), f"{name}_grows.png")
    picture(c(path, ripple, slip, wet), "fine_more.png") if name == "fine" else picture(c(ripple, slip), "far_more.png")


def main():
    t0 = time.time()
    OUT.mkdir(parents=True, exist_ok=True)
    far = heights("far", P.FAR, None)
    fine = heights("fine", P.FINE, far)
    for n, h in (("far", far), ("fine", fine)):
        print("%s heights, %.1f to %.1f m, %.1f s" % (n, h.min(), h.max(), time.time() - t0), flush=True)
    with (
        ProcessPoolExecutor(4) as e
    ):  # the longest work, side by side. They only reckon: a file that another process writes is not seen by tools/job.py, and would be missing in every later build
        jobs = [e.submit(f, n) for f in (shadows, shone) for n in ("fine", "far")]
        lies("fine", P.FINE, fine)
        lies("far", P.FAR, far)
        for j in jobs:
            picture(*j.result())
    json.dump(
        dict(fine=P.FINE, far=P.FAR, sun=SUN.tolist(), pond=P.POND, court=P.COURT, door=P.DOOR, canyon=P.CANYON, routes=P.ROUTES, gaps=P.GAPS, gate=P.GATE, arch=P.ARCH, stand=P.STAND, ways=[w.round(2).tolist() for w in P.TRODDEN], villages=P.VILLAGES),
        open(OUT / "place.json", "w"),
    )  # fmt: skip
    print("the desert, %.1f s" % (time.time() - t0))


MOST = 9000  # plumes in the whole desert


def crests(h, x, z, steep):  # places on sharp crests, from which the wind tears a plume of sand: x, height, z, how strong
    s = 2.0
    up = [
        ndimage.map_coordinates(h, [z - P.FINE["z"] + k * P.WIND[1], x - P.FINE["x"] + k * P.WIND[0]], order=1, mode="nearest")
        for k in (-3, 4)
    ]
    sharp = np.minimum((h - up[0]) / 3, 1) * 0.3 + (h - up[1]) / 4
    sharp = np.where((h > up[0]) & (h - ndimage.minimum_filter(h, 41) > 5), sharp, 0)
    r = np.random.default_rng(5)
    j, i = np.nonzero((sharp > 0.30) & (sharp >= ndimage.maximum_filter(sharp, 5) - 0.01))
    o = r.permutation(len(i))
    keep, taken = [], set()
    for k in o:
        cell = (int(i[k] // (3 * s)), int(j[k] // (3 * s)))
        if cell not in taken:
            taken.add(cell)
            keep.append(k)
    keep = np.array(keep)[:MOST]  # they lie in random order: if there are too many, every crest gives some away
    np.stack([x[j, i][keep], h[j, i][keep], z[j, i][keep], np.clip(sharp[j, i][keep] * 1.6, 0, 1)], 1).astype(np.float32).tofile(
        OUT / "crests.bin"
    )
    print(len(keep), "places on crests")


if __name__ == "__main__":
    main()
