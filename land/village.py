"""The villages and ruins of Wrath: where every wall, house and lamp stands. Writes game/data/buildings.json for game/village.gd.
The pieces and their places within a village come from game/assets/wrath (made in the workshop, building-wrath); the yards for them are cut in inside.py."""

import json, struct, sys
from functools import lru_cache
from pathlib import Path
import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
import inside as I

HERE = Path(__file__).resolve().parent.parent / "game"
SOURCE = HERE / "assets/wrath"
RUINS = [  # layout, x, z, turn in degrees. Turn 0: it looks to the mountain in the north
    ("ruin-1", 24.0, -734.5, 44.0),  # the gate: the way to the mountain goes through it
    ("ruin-2", -78.0, -790.0, -18.0),  # the hall, beside the way
    ("ruin-3", -290.0, -621.5, -71.5),  # its last stones lie on the edge of the island
]


def sites():  # name, frame, layout
    out = [(n, f, json.load(open(SOURCE / f"{n}.json"))) for n, (f, _) in zip(("village-a", "village-b"), I.VILLAGES)]
    return out + [(n, (x, z, np.radians(t), None), json.load(open(SOURCE / f"{n}.json"))) for n, x, z, t in RUINS]


def out_of(frame, u, v):  # from the frame of a place into the land
    c, s = np.cos(frame[2]), np.sin(frame[2])
    return frame[0] + u * c + v * s, frame[1] - u * s + v * c


@lru_cache(None)
def size(piece):  # the box round a piece: x from, to, z from, to
    b = open(SOURCE / f"{piece}.glb", "rb").read()
    g = json.loads(b[20 : 20 + struct.unpack("<I", b[12:16])[0]])
    mesh = next(n["mesh"] for n in g["nodes"] if n.get("name", "").endswith("_L0"))
    box = [g["accessors"][p["attributes"]["POSITION"]] for p in g["meshes"][mesh]["primitives"]]
    return [f(b[k][i] for b in box) for i in (0, 2) for f, k in ((min, "min"), (max, "max"))]


def placed():  # every piece in the land: site, frame, piece, x, z, turn
    for name, frame, plan in sites():
        for p in plan["pieces"]:
            x, z = out_of(frame, p["at"][0], p["at"][2])
            yield name, frame, p, x, z, frame[2] + np.radians(p["turn"])


def trodden(x, z):  # 1: where people have walked and built, no grass grows there; whole maps
    from noise import grad, smooth

    d, _ = I.yard(x, z)
    out = 0.55 * (1 - smooth(-6.0, 6.0, d + 5.0 * grad(x / 9, z / 9, 811)))
    for _, _, p, px, pz, turn in placed():
        x0, x1, z0, z1 = size(p["piece"])
        c, s = np.cos(turn), np.sin(turn)
        u, v = (x - px) * c - (z - pz) * s, (x - px) * s + (z - pz) * c
        e = np.maximum(np.maximum(x0 - u, u - x1), np.maximum(z0 - v, v - z1))
        out = np.maximum(out, 1 - smooth(-0.6, 0.9, e))
    return out


def main():
    from ground import FINE, N, OUT

    high = np.fromfile(OUT / "fine_height.f32", np.float32).reshape(N, N)

    def ground(x, z):
        a, b = x - FINE["x"], z - FINE["z"]
        i, j = int(a), int(b)
        a, b = a - i, b - j
        q = high[j : j + 2, i : i + 2]
        return float((q[0, 0] * (1 - a) + q[0, 1] * a) * (1 - b) + (q[1, 0] * (1 - a) + q[1, 1] * a) * b)

    pieces = []
    for name, frame, p, x, z, turn in placed():
        x0, x1, z0, z1 = size(p["piece"])
        c, s = np.cos(turn), np.sin(turn)
        here = [ground(x + u * c + v * s, z - u * s + v * c) for u in (x0 * 0.7, 0, x1 * 0.7) for v in (z0 * 0.7, 0, z1 * 0.7)]
        here = [h for h in here if h > -100] or [I.BASE]
        y = p["at"][1]
        if frame[3] is None or (y == 0 and not p["piece"].startswith(("terrace", "stairs"))):  # it stands on the land itself
            y += 0.5 * float(np.median(here)) + 0.5 * min(here)
            foot = max(float(np.mean(here)) - y, 0.0)
        else:
            y += frame[3]
            foot = 0.0
        pieces.append(
            dict(site=name, piece=p["piece"], at=[round(float(v), 3) for v in (x, y, z)], turn=round(float(turn), 4), foot=round(foot, 2))
        )
    floors, lamps = [], []
    for name, frame, plan in sites():
        for s in plan["steps"]:
            floors.append(
                dict(y=round(frame[3] + s["y"], 3), outline=[[round(float(v), 3) for v in out_of(frame, *q)] for q in s["outline"]])
            )
        if plan["lights"]:
            around = [[*out_of(frame, q[0], q[2]), q[1] + frame[3]] for q in plan["lights"]]
            lamps.append(dict(middle=[frame[0], frame[3], frame[1]], at=[[round(float(v), 3) for v in (q[0], q[2], q[1])] for q in around]))
    json.dump(dict(pieces=pieces, floors=floors, lamps=lamps), open(OUT / "buildings.json", "w"))
    print(len(pieces), "pieces of villages and ruins")


if __name__ == "__main__":
    main()
