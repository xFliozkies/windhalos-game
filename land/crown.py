# crown.py: the crown of the lone tree for Low and Medium. The tree's own far crown has 6,000 leaves of more than a metre; from 15 m they look like paper.
# Here three smaller leaves take the place of each large one: one goes on to the tip, two reach out to the sides, each a little out of the common plane. Same boughs, same colors, same light.
# Writes game/data/crown.bin: number of points, number of indices, then points, normals, tangents (4), places in the picture (2), colors (4), way to the middle of the bough (4), indices.
import json, os, struct, numpy as np

D = os.path.join(os.path.dirname(os.path.realpath(__file__)), "..", "game")
tall = json.load(open(D + "/data/highland/things.json"))["tree"].get("tall", 1.0)
raw = open(D + "/assets/tree/back0_leaves0.bin", "rb").read()
n, m = struct.unpack("<II", raw[:8])
d = np.frombuffer(raw, "<f4", n * 24, 8).reshape(-1, 4, 24).astype(np.float64)
r = np.random.default_rng(5)
k = len(d)
P = d[..., 0:3]
foot, tip = P[:, 0], P[:, 2]
way = tip - foot
long = np.linalg.norm(way, axis=1, keepdims=True)
way /= long
N = d[..., 3:6].mean(1)
N -= way * (N * way).sum(1, keepdims=True)
N /= np.linalg.norm(N, axis=1, keepdims=True)
side = np.cross(N, way)


def turn(v, axis, a):
    c, s = np.cos(a)[:, None], np.sin(a)[:, None]
    return v * c + np.cross(axis, v) * s + axis * (axis * v).sum(1, keepdims=True) * (1 - c)


out = []
at = np.stack([((P - foot[:, None]) * a[:, None]).sum(2) for a in (side, N, way)], 2)  # every leaf in its own frame: sideways, up, along
for start, angle, size in ((0.40, 0.0, 0.62), (0.08, 0.62, 0.60), (0.16, -0.66, 0.58)):
    a = angle + r.normal(0, 0.16, k)
    s = size * r.uniform(0.88, 1.12, k)[:, None]
    w = turn(way, N, a)
    droop = r.normal(-0.10, 0.20, k)
    u = turn(side, N, a)
    w = turn(w, u, droop)
    up = np.cross(w, u)
    u = turn(u, w, r.normal(0, 0.22, k))
    up = np.cross(w, u)
    q = d.copy()
    o = foot + way * long * start + N * (r.normal(0, 0.05, k)[:, None] * long)
    q[..., 0:3] = o[:, None] + (at[..., :1] * u[:, None] + at[..., 1:2] * up[:, None] + at[..., 2:3] * w[:, None]) * s[:, None]
    for c in (3, 6):
        v = d[..., c : c + 3]
        p = np.stack([(v * b[:, None]).sum(2) for b in (side, N, way)], 2)
        q[..., c : c + 3] = p[..., :1] * u[:, None] + p[..., 1:2] * up[:, None] + p[..., 2:3] * w[:, None]
    q[..., 13] = np.clip(d[..., 13] * 0.55 + r.uniform(0, 1, k)[:, None] * 0.45, 0, 1)
    out.append(q)
q = np.concatenate(out)
y = q[..., 1].mean(1) * (tall - 1.0)
q[..., 1] += y[:, None]
q[..., 17] *= tall
q = q.reshape(-1, 24)
c = len(q)
ix = (np.arange(c // 4)[:, None] * 4 + np.array([0, 1, 3, 1, 2, 3])).astype("<i4")
with open(D + "/data/crown.bin", "wb") as f:
    f.write(struct.pack("<II", c, ix.size))
    for a, b in ((0, 3), (3, 6), (6, 10), (10, 12), (12, 16), (16, 20)):
        f.write(q[:, a:b].astype("<f4").tobytes())
    f.write(ix.tobytes())
area = lambda q: (
    np.linalg.norm(np.cross(q[:, 1, :3] - q[:, 0, :3], q[:, 3, :3] - q[:, 0, :3]), axis=1).sum() / 2
    + np.linalg.norm(np.cross(q[:, 1, :3] - q[:, 2, :3], q[:, 3, :3] - q[:, 2, :3]), axis=1).sum() / 2
)
print(
    "%d leaves instead of %d, together %.2f times their area, %.2f m long before the tree is enlarged"
    % (
        c // 4,
        k,
        area(q.reshape(-1, 4, 24)) / area(d),
        np.linalg.norm(q.reshape(-1, 4, 24)[:, 2, :3] - q.reshape(-1, 4, 24)[:, 0, :3], axis=1).mean(),
    )
)
