"""The built desert against the plan and the quest of Remembrance: do the places lie where quest.json says, does no sand give them away too early, can one walk there?
Run it after `uv run play.py land`, whenever something of the desert or a place in quest.json has changed. It takes some seconds and must end with "No faults.":
uv run --no-project --with numpy==2.5.5 --with scipy==1.18.1 --with ziglang==0.17.1 python tools/check_desert_memory.py"""

import json
import math
import sys
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parent.parent
sys.path[:0] = [str(ROOT / "land"), str(ROOT / "land/dune")]
import dune_plan as P  # noqa: E402
import dune_village as V  # noqa: E402

DATA = ROOT / "game/data/dune"
QUEST = json.loads((ROOT / "game/remembrance/quest.json").read_text(encoding="utf-8"))
PLACE = json.loads((DATA / "place.json").read_text())
HEIGHT = np.fromfile(DATA / "fine_height.f32", np.float32).reshape(P.FINE["nz"], P.FINE["nx"])
FAR = np.fromfile(DATA / "far_height.f32", np.float32).reshape(P.FAR["nz"], P.FAR["nx"])
ROCKS = json.loads((DATA / "rocks.json").read_text())["big"]
EYE = 2.0  # metres over the ground
MARGIN = 1.0  # so much sand at least stands over the line of sight
STEEP = 22.0  # degrees, along the way
WIDE = 1.2  # so far from the middle of the way nothing stands
FREE = 1.5  # and beside a trodden way, metres
OUTPOSTS = dict(outpost_0=(-754, -860, "small", 311), outpost_1=(863, 852, "large", 61), outpost_2=(886, -891, "medium", 63))
TALL = dict(palm_a=9.6, palm_b=7.6, palm_c=11.2, acacia=5.2)  # to the top of the crown
TOPS = dict(
    court=(12.0, 3.9), door=(5.0, 6.0)
)  # half as wide as what stands there, and how high over the ground. The arch of the court is 3.7 m high (game/remembrance/quest.json). The door is 3.7 m high and reaches 2.4 m to each side (game/remembrance/door.gd)
faults = []


def tell(good, what):
    print(("ok    " if good else "FAULT ") + what, flush=True)
    if not good:
        faults.append(what)


def ground(x, z, h=HEIGHT, g=P.FINE):
    a = np.clip((np.asarray(x, float) - g["x"]) / g["s"], 0, g["nx"] - 1.001)
    b = np.clip((np.asarray(z, float) - g["z"]) / g["s"], 0, g["nz"] - 1.001)
    i, j = a.astype(int), b.astype(int)
    a, b = a - i, b - j
    return (1 - b) * (h[j, i] * (1 - a) + h[j, i + 1] * a) + b * (h[j + 1, i] * (1 - a) + h[j + 1, i + 1] * a)


def line(points, step):
    out = []
    for a, b in zip(points, points[1:]):
        n = max(1, math.ceil(math.dist(a, b) / step))
        out += [(a[0] + (b[0] - a[0]) * k / n, a[1] + (b[1] - a[1]) * k / n) for k in range(n)]
    return out + [points[-1]]


def rings(middle, radii, many=36):
    return [
        (middle[0] + r * math.cos(a), middle[1] + r * math.sin(a)) for r in radii for a in np.linspace(0, 2 * np.pi, many, endpoint=False)
    ]


def hidden(eyes, middle, wide, top):
    """For each eye: by how many metres the sand covers the point of the place that is covered least. Under 0: one sees it."""
    eyes, to = np.array(eyes, float), np.array([middle, *rings(middle, (wide / 2, wide))])
    up = ground(eyes[:, 0], eyes[:, 1]) + EYE
    share = np.linspace(0, 1, 320)[1:-1]
    out = []
    for some in np.array_split(np.arange(len(eyes)), max(1, len(eyes) // 60)):
        e, y = eyes[some][:, None, None, :], up[some][:, None, None]
        x = e[..., 0] + (to[None, :, 0, None] - e[..., 0]) * share
        z = e[..., 1] + (to[None, :, 1, None] - e[..., 1]) * share
        out.append((ground(x, z) - y - (top - y) * share).max(-1).min(1))
    return np.concatenate(out)


def trunks():  # kind, x, y, z, size of everything that has a trunk, out of grown.bin
    raw = (DATA / "grown.bin").read_bytes()
    at, out = 4, []
    for _ in range(int.from_bytes(raw[:4], "little")):
        kind = raw[at : at + 8].rstrip(b"\0").decode()
        many = int.from_bytes(raw[at + 8 : at + 12], "little")
        rows = np.frombuffer(raw, np.float32, many * 12, at + 12).reshape(-1, 12)
        at += 12 + many * 48
        if kind in ("palm_a", "palm_b", "palm_c", "acacia", "barrel", "pear1", "pear2", "branch"):
            out += [(kind, float(q[3]), float(q[7]), float(q[11]), float(np.linalg.norm(q[[0, 4, 8]]))) for q in rows]
    return out


def anchors():
    q = QUEST["places"]
    near = lambda n, x, z: math.dist((q[n]["at"][0], q[n]["at"][2]), (x, z)) if n in q else 1e9  # noqa: E731
    for name, at in (("oasis", P.POND), ("solar_seal", P.DOOR), ("court", P.COURT), ("canyon", P.CANYON)):
        tell(near(name, at["x"], at["z"]) < 0.01, f"{name} of quest.json lies where the plan has it")
    for name in ("pond", "court", "door", "canyon", "gate", "arch"):
        plan = getattr(P, name.upper())
        tell(name in PLACE and all(np.allclose(PLACE[name][k], plan[k]) for k in ("x", "z")), f"the built land knows the same {name}")
    tell(
        tuple(q["oasis"]["shore"]) == (P.POND["rx"], P.POND["rz"]) and q["oasis"]["at"][1] == P.POND["level"],
        "shore and water are the same",
    )
    markers = [f"marker_{i}" for i in range(QUEST["markers"])] + ["bank"]
    off = [near(n, *p) for n, p in zip(markers, P.ROUTES["guide"], strict=True)]
    tell(max(off) < 0.01, "markers and bank lie on the way of the guide")
    wrong = {}
    skip = ("oasis", "stair_foot")
    for n, v in q.items():
        if v["in"] != "desert" or n in skip or n.startswith(("wall_", "library", "lectern", "tablet", "church")):
            continue
        d = v["at"][1] - float(ground(v["at"][0], v["at"][2]))
        if abs(d) > 0.25:
            wrong[n] = round(d, 2)
    tell(not wrong, f"every place stands on the ground {wrong or ''}")
    here = [(q["solar_seal"]["at"][0] + a, q["solar_seal"]["at"][2] + b) for a in (-2, -1, 0, 1, 2) for b in range(-5, 7)]
    y = ground(*np.array(here).T)
    tell(np.ptp(y) < 0.2, f"level round the stair ({np.ptp(y):.2f} m)")
    round_it = [(P.DOOR["x"] - P.DOOR["wide"][0] / 2, P.DOOR["z"] + P.DOOR["wide"][1] / 2), *[c[:2] for c in P.RIDGES[-1][0]]]
    edge = min(1023 - max(abs(x), abs(z)) for x, z in round_it)
    tell(edge >= 95, f"the door and the crest before it lie {edge:.0f} m from the edge of the fine land")
    west, south = P.POND["x"] - 19.5, P.POND["z"] - 4
    wet = [round(float(ground(west + a, south + b)) - P.POND["level"], 2) for a, b in ((0, 0), (2, 0), (-2, 0), (0, 1), (0, -1))]
    tell(min(wet) > 0.03, f"who comes back from the kingdom stands dry {wet}")


def sights():
    places = {}
    trees = [t for t in trunks() if t[0] in TALL and math.dist(t[1::2][:2], (P.POND["x"], P.POND["z"])) < 45]
    tell(len(trees) >= 6, f"{len(trees)} trees at the oasis")
    top = max((t[2] + TALL[t[0]] * t[4] for t in trees), default=P.POND["level"])
    wide = max((math.dist((t[1], t[3]), (P.POND["x"], P.POND["z"])) for t in trees), default=17) + 3
    places["oasis"] = ((P.POND["x"], P.POND["z"]), wide, top, "guide")
    for n, at in (("court", P.COURT), ("door", P.DOOR)):
        places[n] = ((at["x"], at["z"]), TOPS[n][0], float(ground(at["x"], at["z"])) + TOPS[n][1], n)
    church, plaza, stone, stand = P.CHURCH, (322, -64), (1, 268), P.STAND
    veyrath = (P.VILLAGES["oasis"]["x"], P.VILLAGES["oasis"]["z"])
    disk = lambda m: [m, *rings(m, range(5, 46, 5))]  # noqa: E731
    straight = [(x, z + d) for x, z in line([stone, veyrath], 5) for d in (-25, -12, -5, 0, 5, 12, 25)]
    seen = {
        "church": disk(church),
        "plaza": disk(plaza),
        "survey stone": disk(stone),
        "stand": [stand],
        "Veyrath": disk(veyrath),
        "the way there": line([church, plaza, (175, 44), (4, 248), stone], 5) + straight,
    }
    for n, (middle, wide, top, leg) in places.items():
        print(f"      {n}: {wide:.0f} m to each side, top at {top:.1f} m", flush=True)
        for who, eyes in seen.items():
            m = hidden(eyes, middle, wide, top)
            k = int(m.argmin())
            tell(
                m[k] >= MARGIN,
                f"{n} not seen from {who}: {m[k]:.1f} m of sand over the line, least at ({eyes[k][0]:.0f}, {eyes[k][1]:.0f})",
            )
        way = line(P.ROUTES[leg], 4)
        bend = min(range(len(way)), key=lambda i: math.dist(way[i], P.GAPS[n]))
        before = [(x + a, z + b) for x, z in way[: max(1, bend - 3)] for a, b in ((0, 0), (5, 0), (-5, 0), (0, 5), (0, -5))]
        m = hidden(before, middle, wide, top)
        k = int(m.argmin())
        tell(
            m[k] >= MARGIN,
            f"{n} not seen on the way to it before its bend: {m[k]:.1f} m, least at ({before[k][0]:.0f}, {before[k][1]:.0f})",
        )
        after = hidden(way[bend:], middle, wide, float(ground(*middle)) + 1.0)
        first = next((i for i, v in enumerate(after) if v < 0), None)
        tell(first is not None, f"{n} lies open {first and first * 4} m behind the bend, {math.dist(P.GAPS[n], middle):.0f} m from it")
        seen["the way to the " + n] = way


def ways():
    from scipy import spatial

    feet = [p for p in V.footprints()]
    stones = [(q[1], q[3], q[6], q[0]) for q in ROCKS]
    size = dict(shoulder=(9.6, 4.6), split=(3.6, 2.1), slab_a=(2, 1.2), slab_b=(1.6, 1.1), slab_c=(2.3, 1.1))
    grown = trunks()
    tree = spatial.cKDTree([(t[1], t[3]) for t in grown])
    for n, leg in P.ROUTES.items():
        way = np.array(line(leg, 1.0))
        y = ground(*way.T)
        grade = np.degrees(np.arctan(np.abs(np.diff(y)) / np.hypot(*np.diff(way, axis=0).T)))
        k = int(grade.argmax())
        tell(grade[k] <= STEEP, f"way {n}: {len(way)} m, {grade[k]:.1f} degrees at most, at ({way[k][0]:.0f}, {way[k][1]:.0f})")
        on = []
        for x0, x1, z0, z1, at in feet:
            u, v = P.turned(way[:, 0], way[:, 1], at)
            if ((u > x0 - WIDE) & (u < x1 + WIDE) & (v > z0 - WIDE) & (v < z1 + WIDE)).any():
                on.append("house at %.0f, %.0f" % (at["x"], at["z"]))
        for q, (x, z, s, kind) in zip(ROCKS, stones):
            u, v = P.turned(way[:, 0], way[:, 1], dict(x=x, z=z, turn=q[4]))
            a, b = size.get(kind, (1.3, 1.3))
            if ((np.abs(u) < a * s + WIDE) & (np.abs(v) < b * s + WIDE)).any():
                on.append("%s at %.0f, %.0f" % (kind, x, z))
        on += [
            "%s at %.0f, %.0f" % (grown[i][0], grown[i][1], grown[i][3]) for i in {j for p in tree.query_ball_point(way, WIDE) for j in p}
        ]
        e = np.hypot((way[:, 0] - P.POND["x"]) / P.POND["rx"], (way[:, 1] - P.POND["z"]) / P.POND["rz"])
        if ((e < 2) & (y < P.POND["level"] + 0.05)).any():
            on.append("water")
        tell(not on, f"nothing stands on the way {n} {on[:5] or ''}")


def trodden():
    """What one sees as a way on the sand (dune_ground.py paints it up to 420 m from the middle) must be free to walk: no house, wall, well, no rock that stops one, and not the arch."""
    from scipy import ndimage

    import dune_rocks as R

    size = {s[1]: s[3] for s in R.SHAPES if s[0] == "rock"} | dict(shoulder=(9.6, 9.0, 4.6), split=(3.6, 9.0, 2.1))
    solid = []
    for kind, _, at in V.stands():
        box = V.SIZE.get(kind) or dict(wall=(-3.4, 3.4, -0.35, 0.35), well=(-1.1, 1.1, -1.1, 1.1)).get(kind)
        solid.append((kind, box or (-1.0, 1.0, -1.0, 1.0), at))
    for kind, x, _, z, turn, _, s in ROCKS:
        a, high, b = (v * s for v in size[kind])
        if high > R.SOLID:
            solid.append((kind, (-a, a, -b, b), dict(x=x, z=z, turn=turn)))
    g = 0.25  # the foot of the arch, as high as a player: how far is its rock?
    u, v = np.meshgrid(np.arange(-52, 50, g), np.arange(-16, 16, g))
    body = R.arch_shape(R.ARCH_TOP, (10.0, 12.5, 9.0), 6.8, 1.15, 301, 0.95)  # as shape() in dune_rocks.py makes it
    rock = np.min([body(u.ravel(), np.full(u.size, y), v.ravel()) for y in (0.4, 1.0, 1.7)], 0).reshape(u.shape) < 0
    off = ndimage.distance_transform_edt(~rock) * g
    for i, way in enumerate(PLACE["ways"]):
        w = np.array(way)
        w = w[np.abs(w).max(1) < 420]
        if not len(w):
            print(f"      way {i} is not painted", flush=True)
            continue
        near = []
        for kind, (x0, x1, z0, z1), at in solid:
            a, b = P.turned(w[:, 0], w[:, 1], at)
            a, b = np.maximum(x0 - a, a - x1), np.maximum(z0 - b, b - z1)
            d = np.hypot(np.maximum(a, 0), np.maximum(b, 0)) + np.minimum(np.maximum(a, b), 0)
            near.append((float(d.min()), kind, w[int(d.argmin())]))
        a, b = P.turned(w[:, 0], w[:, 1], P.ARCH)
        m = (np.abs(a + 1) < 50) & (np.abs(b) < 15.5)
        if m.any():
            d = off[((b[m] + 16) / g).astype(int), ((a[m] + 52) / g).astype(int)]
            near.append((float(d.min()), "great arch", w[m][int(d.argmin())]))
        near.sort(key=lambda q: q[0])
        bad = ["%s %.1f m at %.0f, %.0f" % (k, d, *p) for d, k, p in near if d < FREE]
        tell(not bad, f"the trodden way {i} is free, nearest {near[0][1]} {near[0][0]:.1f} m {bad[:5] or ''}")


def guided():
    """The way the guide really takes (dune_way.py). Everything is measured here anew, against all that was built."""
    file = DATA / "way.json"
    tell(file.exists(), "there is a way for the guide")
    if not file.exists():
        return
    way = json.loads(file.read_text())
    legs = [np.array(leg) for leg in way["legs"]]
    tell(len(legs) == QUEST["markers"], "one leg from each marker")
    q = QUEST["places"]
    stops = [q[f"marker_{i}"]["at"][::2] for i in range(QUEST["markers"])] + [q["bank"]["at"][::2]]
    off = [max(math.dist(leg[0, ::2], a), math.dist(leg[-1, ::2], b)) for leg, a, b in zip(legs, stops, stops[1:])]
    tell(max(off) < 5.5, f"each begins and ends beside its marker ({max(off):.1f} m)")
    gaps = max(math.dist(a[-1], b[0]) for a, b in zip(legs, legs[1:]))
    tell(gaps < 0.01, "and where one ends the next begins")
    p = np.concatenate([leg[:-1] for leg in legs] + [legs[-1][-1:]])
    x, y, z = p.T
    tell(np.abs(y - ground(x, z)).max() < 0.02, "it lies on the ground")
    step = np.hypot(np.diff(x), np.diff(z))
    tell(0.9 < step.min() and step.max() < 1.1, f"in steps of a metre ({step.min():.2f} to {step.max():.2f}), {step.sum():.0f} m in all")
    grade = np.degrees(np.arctan(np.abs(np.diff(y)) / step))
    tell(grade.max() <= STEEP, f"{grade.max():.1f} degrees at most")
    long = 0.0
    for i in range(len(p)):  # the longest chord from which nothing in between strays half a metre
        d = p[i + 1 : i + 90, ::2] - p[i, ::2]
        for k in range(1, len(d)):
            if np.abs(d[:k, 0] * d[k, 1] - d[:k, 1] * d[k, 0]).max() > 0.5 * np.hypot(*d[k]):
                break
            long = max(long, float(np.hypot(*d[k])))
    tell(long < 40, f"nowhere straight for more than {long:.0f} m")
    turn = np.unwrap(np.arctan2(np.diff(z), np.diff(x)))
    tell(np.abs(np.diff(turn)).max() < 0.6, f"no corner sharper than {np.degrees(np.abs(np.diff(turn)).max()):.0f} degrees in a metre")
    line_ = np.array(line(P.ROUTES["guide"], 1.0))
    far = max(np.hypot(*(line_ - (a, b)).T).min() for a, b in zip(x, z))
    tell(far < 26, f"never further than {far:.0f} m from the plan")
    dense = np.stack([np.interp(np.arange(0, len(p) - 1, 0.25), np.arange(len(p)), v) for v in (x, z)], 1)
    near = []
    size = dict(shoulder=(9.6, 4.6), split=(3.6, 2.1), slab_a=(2, 1.2), slab_b=(1.6, 1.1), slab_c=(2.3, 1.1))
    for kind, a, _, b, turned, _, s in ROCKS:
        u, v = P.turned(dense[:, 0], dense[:, 1], dict(x=a, z=b, turn=turned))
        half = size.get(kind, (1.3, 1.3))
        if (np.hypot(np.maximum(np.abs(u) - half[0] * s, 0), np.maximum(np.abs(v) - half[1] * s, 0)) < WIDE - 0.05).any():
            near.append(kind)
    near += [t[0] for t in trunks() if np.hypot(dense[:, 0] - t[1], dense[:, 1] - t[3]).min() < WIDE]
    tell(not near, f"nothing it would step through {near[:5] or ''}")
    trees = [t for t in trunks() if t[0] in TALL and math.dist(t[1::2][:2], (P.POND["x"], P.POND["z"])) < 45]
    top = max(t[2] + TALL[t[0]] * t[4] for t in trees)
    wide = max(math.dist((t[1], t[3]), (P.POND["x"], P.POND["z"])) for t in trees) + 3
    bend = min(range(len(p)), key=lambda i: math.dist(p[i, ::2], P.GAPS["oasis"]))
    m = hidden(p[: bend - 12 : 3, ::2], (P.POND["x"], P.POND["z"]), wide, top)
    tell(m.min() >= MARGIN, f"and it does not give the oasis away before the bend: {m.min():.1f} m of sand over the line")
    cell = np.floor(p[:, ::2]).astype(int) + 1024  # what one sees are triangles, what one reckons with is bent between four points
    c = [HEIGHT[cell[:, 1] + j, cell[:, 0] + i] for i, j in ((0, 0), (1, 0), (0, 1), (1, 1))]
    tell(np.abs(c[0] + c[3] - c[1] - c[2]).max() / 4 < 0.02, "the sand one sees and the sand one reckons with are the same to 2 cm")


def groove():
    """Until 2026-12-28 a flat strip ran from Azhara's side straight to Veyrath. How much deeper lies a line than what is 30 m beside it, on the mean of its whole length?"""
    x = np.arange(-790, -125, 2.0)
    deep = lambda off: float(
        np.mean((ground(x, 190 - 0.04 * x + off - 30) + ground(x, 190 - 0.04 * x + off + 30)) / 2 - ground(x, 190 - 0.04 * x + off))
    )  # noqa: E731
    beside = [deep(o) for o in range(-60, 61, 10)]
    tell(abs(deep(0)) < 0.8, f"no strip along the old lane: {deep(0):.2f} m deep, lines beside it {min(beside):.2f} to {max(beside):.2f}")
    flat = np.abs(ground(x, 190 - 0.04 * x + 3) - ground(x, 190 - 0.04 * x - 3))
    tell(np.mean(flat < 0.1) < 0.3, f"nor a level one: {100 * np.mean(flat < 0.1):.0f} of 100 metres are level across")


def rest():
    now = {k: (v["x"], v["z"], v["layout"], v["angle"]) for k, v in PLACE["villages"].items() if "layout" in v}
    tell(now == OUTPOSTS, "the three outposts are where they were")
    tell(np.isfinite(HEIGHT).all() and np.isfinite(FAR).all(), "no hole in the heights")
    a = np.arange(-1016, 1016, 4.0)
    off = [
        np.abs(ground(*p) - ground(*p, FAR, P.FAR)).max()
        for p in ((a, 0 * a - 1016), (a, 0 * a + 1015), (0 * a - 1016, a), (0 * a + 1015, a))
    ]
    tell(max(off) < 0.2, f"fine and coarse land meet ({max(off):.2f} m)")
    solid = np.fromfile(DATA / "fine_solid.f32", np.float32)
    tell(np.array_equal(solid, HEIGHT.ravel()), "one walks on what one sees")
    x, z = P.FORMER
    y = ground(*np.array([(x, z), *rings((x, z), (6, 12, 18, 24))]).T)
    tell(not [t for t in trunks() if t[0].startswith("palm") and math.dist((t[1], t[3]), (x, z)) < 60], "no palm at the old oasis")
    tell(y.min() > P.POND["level"] - 0.5, f"and no hollow ({y.min():.1f} to {y.max():.1f} m)")


for part in (anchors, sights, ways, trodden, guided, groove, rest):
    print(part.__name__)
    part()
print("%d faults." % len(faults) if faults else "No faults.")
sys.exit(bool(faults))
