"""Fingers that move like fingers: what our hands take from Handcraft (github.com/kevintngo/handcraft, Kevin Ngo, MIT; game/CREDITS.md), 64 finger movements at 60 a second.
P="uv run --no-project --with numpy,scipy python tools/craft/borrow.py"
$P make HANDS.glb     reads the library (library/hands.glb of that repository) and writes fingers.npz. Only needed for another movement
Two things are taken, never whole poses: ours were tested on the real skin.
way(name, u)    how far each of our 21 angles is on its way from one pose to the next, u from 0 to 1: every finger in its own time, the little one first, the thumb last
life(name, s)   small movements around a pose, in degrees, second s of a movement that goes round"""

import json
import struct
import sys
from pathlib import Path

import numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.spatial.transform import Rotation

HERE = Path(__file__).resolve().parent
RATE = 60
# name: which movement, from picture, to picture
WAYS = {
    "grasp": ("TakeHold", 23, 64),  # reaches, finds, closes, loads
    "close": ("Gather", 14, 70),  # one finger after the other
    "wrap": ("Line", 30, 76),  # round a rope or a handle
    "leave": ("LeaveHold", 14, 62),  # unloads, thumb clears, peels away
    "pinch": ("Pinch", 34, 72),  # thumb and first finger meet
    "drop": ("Pinch", 112, 140),
}
LIVES = {"rest": "Rest", "rub": "Fidget", "bears": "BearWeight", "rolls": "RollGrip", "feeds": "FollowLine", "weary": "Fatigue"}
OURS = np.array(
    [[0, -1.0, 0], [0, 0, 1], [-1, 0, 0]]
)  # their hand: x to the fingertips, y to the thumb, z out of the back. Ours: -z, -x, y
DIGITS = ("thumb", "index", "middle", "ring", "pinky")


class Library:
    def __init__(self, path):
        b = Path(path).read_bytes()
        n = struct.unpack("<I", b[12:16])[0]
        self.j, self.b = json.loads(b[20 : 20 + n]), b[28 + n :]
        self.clips = {a["name"]: a for a in self.j["animations"]}
        self.names = [q.get("name") for q in self.j["nodes"]]

    def read(self, i):
        a = self.j["accessors"][i]
        v = self.j["bufferViews"][a["bufferView"]]
        c = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[a["type"]]
        t = {5126: "<f4", 5122: "<i2"}[a["componentType"]]
        out = np.frombuffer(self.b, t, a["count"] * c, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, c).astype(float)
        return out / 32767 if t == "<i2" else out

    def turns(self, clip):  # -> joint name: turns against the parent, 60 a second
        a, out, end = self.clips[clip + "_r"], {}, 0.0
        for c in a["channels"]:
            s = a["samplers"][c["sampler"]]
            t, q = self.read(s["input"])[:, 0], self.read(s["output"])
            out[self.names[c["target"]["node"]][:-2]] = t, q
            end = max(end, t[-1])
        when = np.arange(int(round(end * RATE)) + 1) / RATE
        done = {}
        for k, (t, q) in out.items():
            q = q * np.sign(np.cumprod(np.r_[1, np.where((q[1:] * q[:-1]).sum(1) < 0, -1, 1)]))[:, None]
            q = np.stack([np.interp(when, t, q[:, i]) for i in range(4)], 1)
            done[k] = Rotation.from_quat(q).as_matrix()
        return done


def thumb_way(a, b, first):  # where the first bone of our thumb points, as fingers() in tools/hands/model.py turns it
    t = Rotation.from_euler("y", a, degrees=True) * Rotation.from_euler("z", b, degrees=True)
    return t.apply(first)


def angles(q, first):  # turns of their bones -> our 21 numbers for each picture
    n = len(q["index_01"])
    out = np.zeros((n, 21))
    for i, f in enumerate(DIGITS):
        d = np.einsum("ij,njk,k->ni", OURS, q[f + "_01"], [1.0, 0, 0])
        if i:
            out[:, i * 4] = np.degrees(np.arctan2(-d[:, 1], -d[:, 2]))
            out[:, i * 4 + 1] = np.degrees(np.arcsin(np.clip(d[:, 0], -1, 1)))
        else:  # the thumb goes from its first picture as far as theirs does
            for k in range(n):
                by, _ = Rotation.align_vectors([d[k]], [d[0]])
                want = by.apply(first)
                x = np.array([out[k - 1, 0], out[k - 1, 1]]) if k else np.zeros(2)
                for _ in range(6):
                    e = 0.5
                    now = thumb_way(*x, first)
                    j = np.stack([(thumb_way(x[0] + e, x[1], first) - now) / e, (thumb_way(x[0], x[1] + e, first) - now) / e], 1)
                    x = x + np.linalg.lstsq(j, want - now, rcond=1e-3)[0].clip(-8, 8)
                out[k, :2] = x
        for c, b in ((2, "_02"), (3, "_03")):
            e = np.einsum("njk,k->nj", q[f + b], [1.0, 0, 0])
            out[:, i * 4 + c] = np.degrees(np.arctan2(-e[:, 2], e[:, 0]))
    return out


def make(path):
    lib = Library(path)
    sys.path.insert(0, str(HERE.parent / "hands"))
    from signs import bodies

    first = bodies()[1].hand.thumb[0]
    out = {}
    for name, (clip, a, b) in WAYS.items():
        q = gaussian_filter1d(angles(lib.turns(clip), first), 1.0, axis=0, mode="nearest")[a : b + 1]
        go = q[-1] - q[0]
        much = np.zeros_like(q)
        for i in range(5):
            k = [i * 4, i * 4 + 2, i * 4 + 3] if i else [0, 1, 2, 3]
            big = [j for j in k if abs(go[j]) > 6]
            own = {j: (q[:, j] - q[0, j]) / go[j] for j in big}
            all_ = np.average([own[j] for j in big], axis=0, weights=[abs(go[j]) for j in big]) if big else None
            for j in range(i * 4, i * 4 + 4):
                much[:, j] = own.get(j, all_) if all_ is not None else np.nan
        rest = np.nanmean(much[:, :20], axis=1)
        much = np.where(np.isnan(much), rest[:, None], much)
        much[:, 20] = rest
        # it may swing a little beyond its goal, but our grips end at the skin of the thing: there it comes to rest exactly
        u = np.linspace(0, 1, len(q))[:, None]
        much = much.clip(-0.06, 1.0)
        out["way_" + name] = (much * (1 - u**6) + u**6).astype(np.float32)
        print(
            f"{name}: {(b - a) / RATE:.2f} s, half way there at",
            {f: round(float(u[np.argmax(much[:, i * 4] > 0.5)][0]), 2) for i, f in enumerate(DIGITS)},
        )
    for name, clip in LIVES.items():
        q = angles(lib.turns(clip), first)
        q = q - q.mean(0)
        u = np.linspace(0, 1, len(q))[:, None]
        q = q - (q[-1] - q[0]) * (u - 0.5)
        out["life_" + name] = q.astype(np.float32)
        print(f"{name}: {len(q) / RATE:.2f} s, moves by {np.ptp(q, axis=0).max():.0f} degrees at most")
    np.savez_compressed(HERE / "fingers.npz", **out)


_all = None


def _book():
    global _all
    if _all is None:
        _all = dict(np.load(HERE / "fingers.npz"))
    return _all


def way(name, u):
    q = _book()["way_" + name]
    x = np.clip(u, 0, 1) * (len(q) - 1)
    i = min(int(x), len(q) - 2)
    return q[i] + (q[i + 1] - q[i]) * (x - i)


def life(name, s):
    q = _book()["life_" + name]
    x = s * RATE % (len(q) - 1)
    i = int(x)
    return q[i] + (q[i + 1] - q[i]) * (x - i)


if __name__ == "__main__":
    make(sys.argv[2])
