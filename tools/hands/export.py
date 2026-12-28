"""Writes what the game needs: hand_rig.json (skeleton), poses.json (the poses it moves between by itself), hands.bin (skin of the right hand, its sleeve and its cuff)."""

import json

import numpy as np
from collide import Glb, unit
from model import FINGERS, GAME, HALF, NAMES, PARENT, THUMB_ROLL, Hand, Sleeve
from signs import HERE, unpack
from motion import as_row

LOOSE = {
    "away": (60, 120),
    "grasp": (85, 130),
    "press": (85, 130),
    "push": (240, 260),
    "heart": (40, 60),
    "fan": (90, 130),
    "swept": (210, 230),
    "bury": (80, 120),
    "buried": (150, 170),
    "lash": (260, 240),
    "breath": (90, 130),
    "shout": (300, 260),
    "slam": (520, 260),
}  # stiffness of arm and fingers, 1/s2


def even(v, t, key, rounds):  # normals of the skin, the same on both sides of a seam of the picture
    m = key.max() + 1
    n = np.zeros((m, 3))
    c = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    for k in range(3):
        np.add.at(n, key[t[:, k]], c)
    n = unit(np.where(np.abs(n).sum(1, keepdims=True) > 0, n, 1))
    e = key[np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]])]
    for _ in range(rounds):
        o = n.copy()
        np.add.at(o, e[:, 0], n[e[:, 1]] * 0.5)
        np.add.at(o, e[:, 1], n[e[:, 0]] * 0.5)
        n = unit(o)
    return n[key]


def block(v, n, tan, uv, bones, shares, t):
    n = unit(n)
    d = tan[:, :3] - n * (n * tan[:, :3]).sum(1, keepdims=True)
    tan = np.concatenate([unit(d + 1e-9), tan[:, 3:]], 1)
    out = np.array([len(v), len(t)], np.int32).tobytes()
    for a in (v, n, tan, uv, shares):
        out += a.astype(np.float32).tobytes()
    return (
        out + bones.astype(np.int32).tobytes() + t[:, [0, 2, 1]].astype(np.int32).tobytes()
    )  # the engine counts corners the other way round


if __name__ == "__main__":
    glb = Glb(GAME / "assets/figure/character.glb")
    h = Hand(glb, "Right")
    s = Sleeve(glb, "Right", h)
    r = lambda a: np.round(np.asarray(a, float), 5).tolist()  # noqa: E731
    rig = {
        "about": "Made by tools/hands/export.py out of the hand of the figure. Right hand, metres, wrist at 0, -z along the fingers, y out of the back of the hand",
        "names": NAMES, "parents": PARENT, "half": HALF, "heads": r(h.heads), "axes": {k: r(v) for k, v in h.axes.items()},
        "thumb": r(h.thumb[0]), "thumb_roll": THUMB_ROLL, "tips": {k: r(h.tips[k]) for k in FINGERS},
    }  # fmt: skip
    (GAME / "figure/hand_rig.json").write_text("{\n" + ",\n".join(f"  {json.dumps(k)}: {json.dumps(v)}" for k, v in rig.items()) + "\n}\n")
    done = json.loads((HERE / "solved.json").read_text())
    about = "Made by tools/hands/signs.py and export.py; what is wanted of each pose stands there. For each hand [left, right], both written as right hands: place 3, turn 4, elbow 3, five times four degrees, cup"
    lines = [f'  "about": {json.dumps(about)}'] + [
        f'  "{k}": ' + json.dumps({"hands": [np.round(as_row(q), 5).tolist() for q in unpack(done[k])], "k_arm": a, "k_fing": b})
        for k, (a, b) in LOOSE.items()
    ]
    (GAME / "figure/poses.json").write_text("{\n" + ",\n".join(lines) + "\n}\n")
    back = np.linalg.inv(h.sew)
    old = unit(np.einsum("nij,nj->ni", back, h.raw["NORMAL"] @ h.g))
    n = even(h.v, h.tris, h.key, 3)
    n = np.where((n * old).sum(1, keepdims=True) > 0.2, n, old)
    tan = np.concatenate([np.einsum("nij,nj->ni", back, h.raw["TANGENT"][:, :3] @ h.g), h.raw["TANGENT"][:, 3:]], 1)
    best = np.argsort(-h.w, axis=1)[:, :8]
    data = block(h.v, n, tan, h.uv, best, np.take_along_axis(h.w, best, 1), h.tris)
    for v, tris, i, raw in s.parts:
        k = len(v)
        one = np.zeros((k, 8))
        one[:, 0] = 1
        tan = np.concatenate([raw["TANGENT"][i, :3] @ s.fore, raw["TANGENT"][i, 3:]], 1)
        data += block(v, (raw["NORMAL"][i] @ s.fore), tan, raw["TEXCOORD_0"][i], np.zeros((k, 8)), one, tris)
    (GAME / "figure/hands.bin").write_bytes(data)
    print("hands.bin", len(data) // 1024, "KB")
