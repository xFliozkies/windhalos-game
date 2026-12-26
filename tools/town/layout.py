"""Where the houses of the town stand: writes game/town/towns.json. Always the same town, out of one seed.

uv run --no-project --with numpy --with scipy python tools/town/layout.py [--map FILE.png]   (the map also needs --with pillow)

Streets are lines by hand. Beside them houses are set up one after the other, their door to the street, as close as their true outlines allow:
porch, steps, wood pile and shed belong to it (SIZE, measured by play.py town --check 1, which also refuses houses that touch).
No house stands on heather, stones or the pond, across the way to the red land, or where the ground under it differs by more than RISE.
"""

import json
import sys
from pathlib import Path

import numpy as np

GAME = Path(__file__).resolve().parents[2] / "game"
LAND = GAME / "data/highland"
SEED = 7
GAP = 2.6  # metres between the outlines of two houses: two people pass each other
RISE = 1.3
# outline of each plan with everything round it, on its own ground: x from, x to, z from, z to. Its door looks to +z
SIZE = {
    "cottage": (-6.7, 6.8, -4.6, 7.6),
    "two_floors": (-7.2, 7.3, -5.8, 8.8),
    "cutter": (-9.3, 7.3, -4.6, 11.5),
    "smithy": (-8.8, 9.3, -4.7, 6.0),
}
STREETS = [  # points, half the width of what feet have worn
    (
        [
            (331, -62),
            (332.5, -83),
            (338, -98),
            (345, -112),
            (347, -136),
            (351, -158),
            (352.5, -172),
            (351, -186),
            (351, -202),
            (345, -226),
            (341, -246),
        ],
        1.7,
    ),
    ([(352.5, -172), (374, -185), (394, -186), (414, -180), (432, -178)], 1.4),
    ([(347, -136), (366, -134), (386, -140), (406, -146)], 1.3),
]
WAY = [(296, 6), (306, -10), (320, -26), (326, -42), (331, -62)]  # from the way to the red land into the town
GREEN = (369, -166, 9.0)  # an open place in the middle, nobody builds there
MANY = 24
SHARE = {"cottage": 9.0, "two_floors": 8.0, "cutter": 6.0, "smithy": 1.0}  # how many of each, about
PATIENCE = 44  # half metres along the street
WASHES = ["", "#d2c4a6", "#b59372", "#c6b8a2", "#cbb58e", "#bfa684"]
CLOTHS = [("weaver", "#4d6478"), ("weaver", "#7a4a3c"), ("weaver", "#5f6b45"), ("weaver", "#8a7343")]


def corners(kind, x, z, turn, grow=0.0):
    a, b, c, d = SIZE[kind]
    p = np.array([(a - grow, c - grow), (b + grow, c - grow), (b + grow, d + grow), (a - grow, d + grow)])
    s, k = np.sin(np.radians(turn)), np.cos(np.radians(turn))
    return np.stack([x + p[:, 0] * k + p[:, 1] * s, z - p[:, 0] * s + p[:, 1] * k], 1)


def apart(p, q):  # two rectangles do not touch if one of their four directions shows a gap
    for r in (p, q):
        for e in (r[1] - r[0], r[2] - r[1]):
            n = np.array([-e[1], e[0]])
            u, v = p @ n, q @ n
            if u.max() < v.min() or v.max() < u.min():
                return True
    return False


def dense(line, step=0.5):
    line = np.array(line, float)
    d = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(line, axis=0).T))])
    t = np.arange(0, d[-1], step)
    return np.stack([np.interp(t, d, line[:, 0]), np.interp(t, d, line[:, 1])], 1)


def inside(kind, x, z, turn, points, grow):  # is one of the points in the outline?
    s, k = np.sin(np.radians(turn)), np.cos(np.radians(turn))
    q = points - [x, z]
    u, v = q[:, 0] * k - q[:, 1] * s, q[:, 0] * s + q[:, 1] * k
    a, b, c, d = SIZE[kind]
    return bool(np.any((u > a - grow) & (u < b + grow) & (v > c - grow) & (v < d + grow)))


def main():
    place = json.loads((LAND / "place.json").read_text())
    g = place["fine"]
    high = np.fromfile(LAND / "fine_height.f32", "<f4").reshape(int(g["nz"]), int(g["nx"]))
    things = json.loads((LAND / "things.json").read_text())
    full = [[s["x"], s["z"]] for s in things["stones"]]
    for n in ("heather", "juniper"):
        a = np.fromfile(LAND / f"{n}_places.bin", "<f4").reshape(-1, 12)
        full.extend(a[:, [3, 11]].tolist())
    full = np.array(full)
    full = full[np.hypot(full[:, 0] - 370, full[:, 1] + 170) < 160]
    streets = [(dense(s), w) for s, w in STREETS + [(WAY, 1.6)]]
    red = dense(place["way"])
    rng = np.random.default_rng(SEED)
    homes = []

    def fits(kind, x, z, turn):
        p = corners(kind, x, z, turn, GAP / 2)
        if not all(apart(p, corners(h[0], h[1], h[2], h[3], GAP / 2)) for h in homes):
            return False
        if any(inside(kind, x, z, turn, s, w + 0.9) for s, w in streets) or inside(kind, x, z, turn, red, 6.0):
            return False
        if inside(kind, x, z, turn, full, 1.2) or inside(kind, x, z, turn, np.array([GREEN[:2]]), GREEN[2]):
            return False
        q = corners(kind, x, z, turn)
        u, v = np.meshgrid(np.linspace(0, 1, 9), np.linspace(0, 1, 9))
        f = q[0] + u.ravel()[:, None] * (q[1] - q[0]) + v.ravel()[:, None] * (q[3] - q[0])
        h = high[np.round(f[:, 1] - g["z"]).astype(int), np.round(f[:, 0] - g["x"]).astype(int)]
        return h.max() - h.min() < RISE

    def beside(line, wide, side, i, kind):  # the place at the street, or nothing
        along = line[min(i + 3, len(line) - 1)] - line[max(i - 3, 0)]
        out = np.array([along[1], -along[0]]) / np.hypot(*along) * side
        turn = float(np.degrees(np.arctan2(-out[0], -out[1])) + rng.uniform(-7, 7))
        x, z = line[i] + out * (SIZE[kind][3] + wide + 1.2 + float(rng.uniform(0, 2.4)))
        return [kind, round(float(x), 2), round(float(z), 2), round(turn % 360, 1)] if fits(kind, x, z, turn) else None

    def wanted(before, wide):  # the plan that is missing most, and never the neighbour's once more
        have = {k: sum(h[0] == k for h in homes) / SHARE[k] for k in SHARE}
        have["smithy"] = 1e9 if have["smithy"] or wide > 1.5 else -1.0  # one smithy, not at the main street
        return sorted((k for k in have if have[k] < 1e9), key=lambda k: have[k] + (100 if k == before else 0) + rng.uniform(0, 0.3))

    for line, wide in streets[: len(STREETS)]:
        for side in (1, -1):
            i = int(rng.integers(0, 6))
            before = None
            while i < len(line) - 2 and len(homes) < MANY:
                found = None
                for kind in wanted(before, wide):
                    for j in range(
                        i, min(i + PATIENCE, len(line) - 2)
                    ):  # first which house, then where: or the smallest would win everywhere
                        found = beside(line, wide, side, j, kind)
                        if found:
                            break
                    if found:
                        break
                if found:
                    homes.append(found)
                    before = found[0]
                    i = j
                i += 6 if found else PATIENCE
    last = {}
    for i, h in enumerate(homes):
        free = [w for w in WASHES if w != last.get("wash")]
        wash = free[int(rng.integers(0, len(free)))]
        last["wash"] = wash
        home = {}
        if h[0] == "two_floors":
            trade, cloth = CLOTHS[i % len(CLOTHS)]
            home = {"trade": trade, "blanket": cloth, "clothes": cloth, "cushion": cloth}
        h.extend([wash, home])
    paths = [{"line": [list(p) for p in s], "half": w} for s, w in STREETS + [(WAY, 1.6)]]
    out = GAME / "town/towns.json"
    out.write_text(
        '{\n"about": "written by tools/town/layout.py. houses: plan, x, z, turn in degrees, plaster, household",\n"houses": [\n'
        + ",\n".join(json.dumps(h) for h in homes)
        + '\n],\n"paths": [\n'
        + ",\n".join(json.dumps(p) for p in paths)
        + "\n]\n}\n",
        newline="\n",
    )
    for s, w in streets:  # nothing may grow on a path
        d = np.hypot(full[:, None, 0] - s[None, :, 0], full[:, None, 1] - s[None, :, 1]).min(1)
        if d.min() < w + 0.6:
            print("heather, a bush or a stone on the path at", full[d < w + 0.6].round(1).tolist())
    mid = np.mean([[h[1], h[2]] for h in homes], 0)
    print(f"{len(homes)} houses:", {k: sum(h[0] == k for h in homes) for k in SIZE})
    print(f"middle {mid.round()}, nearest to the start {min(np.hypot(h[1], h[2]) for h in homes):.0f} m")
    if "--map" in sys.argv:
        from PIL import Image, ImageDraw

        im = Image.new("RGB", (1200, 1200), (150, 140, 80))
        d = ImageDraw.Draw(im)

        def at(p):
            return [((x - 260) * 6.0, (z + 280) * 6.0) for x, z in p]

        for p in at(full):
            d.ellipse([p[0] - 3, p[1] - 3, p[0] + 3, p[1] + 3], fill=(120, 60, 110))
        for s, w in streets:
            d.line(at(s), fill=(200, 180, 140), width=int(w * 12))
        c = at([GREEN[:2]])[0]
        d.ellipse([c[0] - 54, c[1] - 54, c[0] + 54, c[1] + 54], outline=(60, 140, 60), width=3)
        for h in homes:
            q = at(corners(*h[:4]))
            d.polygon(
                q,
                fill={"cottage": (90, 130, 60), "two_floors": (120, 120, 130), "cutter": (190, 150, 100), "smithy": (200, 80, 60)}[h[0]],
                outline=(0, 0, 0),
            )
            d.line([q[2], q[3]], fill=(255, 255, 0), width=4)
        im.save(sys.argv[sys.argv.index("--map") + 1])


main()
