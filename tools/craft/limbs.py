"""What hangs on what in the lone tree: game/assets/tree/limbs.bin and limbs.json. With it an axe can cut any limb anywhere (game/craft/cut.gd): everything beyond the cut falls.
uv run --no-project --with numpy,scipy python tools/craft/limbs.py   (after land/places.py: it needs the built land and the tree; again whenever the tree changes)
The wood is walked from the roots outwards along its bark. Every 10 cm of a limb are one node; nodes are numbered so that all that grows out of node k has the numbers k to last[k]. Then each point of wood, each spray, each leaf card gets the number of the node it hangs on.
Places are those of the tree as the game loads it (things.gd: points(), `tall` applied), so metres divided by its size."""

import json
from pathlib import Path

import numpy as np
import scipy.sparse as sp
from scipy.sparse.csgraph import connected_components, dijkstra
from scipy.spatial import cKDTree

GAME = Path(__file__).resolve().parents[2] / "game"
TREE = GAME / "assets/tree"
LAND = GAME / "data/highland"
STEP = 0.10  # metres of a limb that are one node
FINE = 0.045  # no edge is longer while walking
KNOB = 0.22  # what sticks out less is only a knob of the bark


def points(name, each):
    raw = (TREE / name).read_bytes()
    n, m = np.frombuffer(raw, "<u4", 2).astype(int)
    d = np.frombuffer(raw, "<f4", n * each, 8).reshape(n, each).astype(float)
    return d, np.frombuffer(raw, "<i4", m, 8 + n * each * 4).reshape(-1, 3)


def crown():  # the small leaves (land/crown.py)
    raw = (GAME / "data/crown.bin").read_bytes()
    n, m = np.frombuffer(raw, "<u4", 2).astype(int)
    return np.frombuffer(raw, "<f4", n * 3, 8).reshape(n, 3).astype(float)


def cards(v, tall):  # leaf cards only move up, all four corners alike
    q = v.reshape(-1, 4, 3).copy()
    q[:, :, 1] += q[:, :, 1].mean(1, keepdims=True) * (tall - 1)
    return q.mean(1)


def graph(v, f):
    e = np.unique(np.sort(np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), 1), axis=0)
    return e, np.linalg.norm(v[e[:, 0]] - v[e[:, 1]], axis=1)


def finer(v, f, most):  # split long edges in the middle until none is longer
    while True:
        e = np.sort(np.stack([f, np.roll(f, -1, 1)], 2).reshape(-1, 2), 1)
        long = np.linalg.norm(v[e[:, 0]] - v[e[:, 1]], axis=1) > most
        if not long.any():
            return v, f
        u, back = np.unique(e[long], axis=0, return_inverse=True)
        mid = np.full(len(e), -1)
        mid[long] = len(v) + back.ravel()
        mid = mid.reshape(-1, 3)
        v = np.concatenate([v, v[u].mean(1)])
        out = []
        for t, m in zip(f, mid, strict=True):
            k = (m >= 0).sum()
            if k == 0:
                out.append(t)
                continue
            s = int(np.argmax(m >= 0)) if k == 1 else int(np.argmax(m < 0)) if k == 2 else 0
            a, b, c = np.roll(t, -s)
            x, y, z = np.roll(m, -s)  # middles of ab, bc, ca
            if k == 1:
                out += [[a, x, c], [x, b, c]]
            elif k == 2:  # ab is whole
                out += [[a, b, y], [a, y, z], [z, y, c]]
            else:
                out += [[a, x, z], [x, b, y], [z, y, c], [x, y, z]]
        f = np.array(out)


def main():
    t = json.loads((LAND / "things.json").read_text())["tree"]
    size, tall = t["size"], t["tall"]
    d, f = points("bg0.bin", 21)
    v = d[:, :3] * [1, tall, 1] * size  # metres, as the tree is modelled (not turned)
    over = d[:, 17] * size  # metres over the soil
    _, first, weld = np.unique(np.round(v, 3), axis=0, return_index=True, return_inverse=True)
    weld = weld.ravel()
    w = v[first]
    g = weld[f]
    g = g[(g[:, 0] != g[:, 1]) & (g[:, 1] != g[:, 2]) & (g[:, 0] != g[:, 2])]
    w, g = finer(w, g, FINE)
    e, long = graph(w, g)
    n = len(w)
    many, part = connected_components(sp.coo_matrix((long, e.T), shape=(n, n)), False)
    count = np.bincount(part)
    trunk = int(np.argmax(count))
    # twigs are pieces of their own that only stick in the wood: tie each to what it sticks in, from the thick ones to the thin ones
    order = [int(k) for k in np.argsort(-count) if k != trunk]
    ties = []
    done = part == trunk
    left = set(order)
    while left:
        have = np.nonzero(done)[0]
        near = cKDTree(w[have])
        best = {}
        for k in left:
            mine = np.nonzero(part == k)[0]
            far, at = near.query(w[mine])
            i = int(np.argmin(far))
            best[k] = (far[i], mine[i], have[at[i]])
        close = min(q[0] for q in best.values())
        for k, q in best.items():
            if q[0] <= max(close, 0.03):
                ties.append(q)
                done |= part == k
                left.discard(k)
    e = np.concatenate([e, [[q[1], q[2]] for q in ties]])
    long = np.concatenate([long, [max(q[0], 0.001) for q in ties]])
    far_ = np.array([q[0] for q in ties])
    print(f"{many - 1} twigs stick in the wood, the farthest off {far_.max() * 100:.0f} cm")
    high = np.full(n, np.inf)
    np.minimum.at(high, weld, over)
    roots = np.nonzero((high < 0.25) & (part == trunk))[0]
    a = sp.coo_matrix((long, e.T), shape=(n, n))
    way = dijkstra(a, directed=False, indices=roots, min_only=True)
    assert np.isfinite(way).all()
    # a node: a ring of bark of one piece, between two distances from the roots
    band = (way / STEP).astype(int)
    same = (band[e[:, 0]] == band[e[:, 1]]) & (part[e[:, 0]] == part[e[:, 1]])
    k, node = connected_components(sp.coo_matrix((np.ones(same.sum()), e[same].T), shape=(n, n)), False)
    up = np.full(k, -1)
    touch = {}
    for x, y in e:
        p, q = node[x], node[y]
        if p == q:
            continue
        if way[x] > way[y]:
            p, q = q, p
        touch.setdefault(q, {}).setdefault(p, 0)
        touch[q][p] += 1
    level = np.full(k, 10**9)
    np.minimum.at(level, node, band)
    size_ = np.bincount(node)
    for q, all_ in touch.items():
        low = {p: c for p, c in all_.items() if level[p] < level[q]} or {p: c for p, c in all_.items() if level[p] == level[q]}
        up[q] = max(low, key=low.get) if low else -1
    for q in range(k):  # no circles, and one beginning
        seen = {q}
        p = q
        while up[p] >= 0:
            p = up[p]
            if p in seen:
                up[q] = -1
                break
            seen.add(p)
    # knobs go to what they stand on
    kids = [[] for _ in range(k)]
    for q in range(k):
        if up[q] >= 0:
            kids[up[q]].append(q)
    turn = sorted(range(k), key=lambda q: level[q])
    end = np.zeros(k)
    np.maximum.at(end, node, way)
    for q in reversed(turn):
        for c in kids[q]:
            end[q] = max(end[q], end[c])
    into = np.arange(k)
    loose = np.bincount(node, part[np.arange(n)] != trunk) > 0
    for q in turn:
        p = up[q]
        if p < 0:
            continue
        if into[p] != p:
            into[q] = into[p]
        elif end[q] - level[q] * STEP < KNOB and len(kids[p]) > 1 and not loose[q] and max(end[c] for c in kids[p]) > end[q]:
            into[q] = p
    # number them, each limb after the other, all of a limb in one row
    kids = [[] for _ in range(k)]
    starts = []
    for q in turn:
        if into[q] == q:
            if up[q] < 0:
                starts.append(q)
            else:
                kids[into[up[q]]].append(q)
    number = np.full(k, -1)
    parent, last, line = [], [], []

    def walk(q, p):
        stack = [(q, p, False)]
        while stack:
            q, p, out = stack.pop()
            if out:
                last[number[q]] = len(parent) - 1
                continue
            number[q] = len(parent)
            parent.append(p)
            last.append(0)
            line.append(q)
            stack.append((q, p, True))
            for c in sorted(kids[q], key=lambda c: end[c]):  # the longest first
                stack.append((c, number[q], False))

    # everything that begins at the soil hangs on one node, the root
    parent.append(-1)
    last.append(0)
    line.append(-1)
    for q in sorted(starts, key=lambda q: -size_[q]):
        walk(q, 0)
    last[0] = len(parent) - 1
    of = number[into[node]]
    assert (of > 0).all()
    many = len(parent)
    middle = np.stack([np.bincount(of, w[:, i], many) for i in range(3)], 1) / np.maximum(np.bincount(of, minlength=many), 1)[:, None]
    parent, last = np.array(parent), np.array(last)
    thick = np.zeros(many)
    for i in range(1, many):
        p = parent[i] if parent[i] > 0 else i
        nxt = np.nonzero(parent == i)[0]
        q = nxt[0] if len(nxt) else i
        along = middle[q] - middle[p]
        along /= max(np.linalg.norm(along), 1e-9)
        x = w[of == i] - middle[i]
        thick[i] = np.linalg.norm(x - np.outer(x @ along, along), axis=1).mean() * 2
    piece = np.zeros(many, int)
    names = {}
    for i in range(1, many):
        piece[i] = names.setdefault(int(part[np.argmax(of == i)]), len(names))
    # what hangs on it
    tags = {"wood": of[weld]}
    far, _ = points("bg1.bin", 21)
    near = cKDTree(w)
    tags["wood_far"] = of[near.query(far[:, :3] * [1, tall, 1] * size)[1]]
    plan = json.loads((TREE / "back0.json").read_text())
    raw = (TREE / "back0.bin").read_bytes()
    all_w, all_of = [w], [of]
    rows = []
    for c in plan["cells"]:
        b = np.frombuffer(raw, "<f4", c["n"] * 16, c["at"]).reshape(-1, 16).astype(float)
        m = b[:, :12].reshape(-1, 3, 4).copy()
        m[:, 1, 3] *= tall
        m *= size
        m[:, :, 3] += np.array(c["mid"]) * [1, tall, 1] * size
        rows.append((c, m))
    worst = 0
    of_cell = [None] * len(rows)
    for i, (c, m) in enumerate(rows):
        if c["what"] == "wood":
            off, at = near.query(m[:, :, 3])
            worst = max(worst, off.max())
            of_cell[i] = of[at]
            b, _ = points(f"bough_low_{c['kind']}.bin", 19)
            all_w.append((np.einsum("nij,kj->nki", m[:, :, :3], b[:, :3]) + m[:, None, :, 3]).reshape(-1, 3))
            all_of.append(np.repeat(of_cell[i], len(b)))
    print(f"side shoots stick in the wood, the farthest off {worst * 100:.0f} cm")
    near = cKDTree(np.concatenate(all_w))
    all_of = np.concatenate(all_of)
    worst = 0
    where, whose = [], []
    for i, (c, m) in enumerate(rows):
        if c["what"] == "spray":
            off, at = near.query(m[:, :, 3])
            worst = max(worst, off.max())
            of_cell[i] = all_of[at]
            where.append(m[:, :, 3] + m[:, :, 1] * 0.2)
            whose.append(of_cell[i])
    print(f"sprays sit on it, the farthest off {worst * 100:.0f} cm")
    near, whose = cKDTree(np.concatenate(where)), np.concatenate(whose)
    cells = {}
    flat = []
    for i, (c, m) in enumerate(rows):
        if of_cell[i] is not None:
            cells[str(i)] = sum(len(q) for q in flat)
            flat.append(of_cell[i])
    tags["hangs"] = np.concatenate(flat)
    leaf = points("back0_leaves0.bin", 24)[0][:, :3]
    off, at = near.query(cards(leaf, tall) * size)
    print(f"far leaves: {np.median(off) * 100:.0f} cm from a spray, at most {off.max() * 100:.0f}")
    tags["crown"] = whose[at]  # one for each card
    small = crown()
    off, at = near.query(small.reshape(-1, 4, 3).mean(1) * size)
    print(f"small far leaves: {np.median(off) * 100:.0f} cm from a spray, at most {off.max() * 100:.0f}")
    tags["small"] = whose[at]
    shade, sf = points("back0_shade0.bin", 24)
    _, at = near.query(shade[:, :3] * [1, tall, 1] * size)
    tag = whose[at]
    _, lab = connected_components(
        sp.coo_matrix((np.ones(len(sf) * 2), (np.r_[sf[:, 0], sf[:, 0]], np.r_[sf[:, 1], sf[:, 2]])), shape=(len(shade),) * 2), False
    )
    for q in range(lab.max() + 1):  # one card, one number: the one in its middle
        one = lab == q
        tag[one] = whose[near.query(shade[one, :3].mean(0) * [1, tall, 1] * size)[1]]
    tags["shade"] = tag
    shoot = json.loads((TREE / "shoot.json").read_text())
    pulls = [int(of_cell[q["instead"][0]][q["instead"][1]]) for q in shoot]
    out = {"nodes": many, "step": STEP, "cells": cells, "pulls": pulls, "at": {}}
    data = b""
    for name, a in {
        "middle": (middle / size).astype("<f4"),
        "thick": thick.astype("<f4"),
        "parent": parent,
        "last": last,
        "piece": piece,
        **tags,
    }.items():
        out["at"][name] = [len(data), int(a.size)]
        data += (a if a.dtype.kind == "f" else a.astype("<i4")).tobytes()
    (TREE / "limbs.bin").write_bytes(data)
    (TREE / "limbs.json").write_text(json.dumps(out) + "\n")
    print(f"{many} nodes, {len(data) / 1024:.0f} KB; the branch for bare hands hangs on {pulls}")


if __name__ == "__main__":
    main()
