"""pack.py raw     every piece at every level -> work/raw.npz, for bake.py
pack.py [draft]  what bake.py has worked out -> game/assets/town/: kit.bin, kit.json, pictures/kit_*.bc7. draft: without the baked parts, for a first look"""

import json
import sys
from pathlib import Path

import numpy as np
import lighter
import press
from geo import GLASS, HALF, INDOORS, LAYER, MEASURE, SOD, WASH, swap
from paint import W, images
from scipy.spatial import cKDTree

OUT = Path(__file__).resolve().parents[2] / "game" / "assets" / "town"
SLOT = {
    "gable_3": 192,
    "gable_3_window": 192,
    "gable_4": 224,
    "gable_4_window": 224,
    "gable_4_pair": 224,
    "corner": 160,
    "corner_b": 160,
    "corner_foot": 96,
    "slate_4_a": 192,
    "slate_4_b": 192,
    "slate_3_a": 160,
    "slate_3_b": 160,
    "foot_a": 96,
    "foot_b": 96,
    "post": 96,
    "post_corner": 96,
    "ridge_a": 64,
    "ridge_b": 64,
    "ridge_end": 48,
    "lantern": 32,
    "bench": 64,
    "wood_pile": 96,
    "turf_2_a": 64,
    "turf_2_b": 64,
    "turf_3_a": 64,
    "turf_3_b": 64,
    "turf_2_end": 96,
    "turf_3_end": 96,
    "slate_3_end": 128,
    "slate_4_end": 128,
    "stoop": 96,
    "stoop_foot": 64,
    "flight": 96,
    "parapet": 48,
    "parapet_2": 48,
    "shed_wall": 96,
    "shed_side": 96,
    "shed_post": 32,
    "lean_a": 128,
    "lean_b": 128,
    "lean_end": 64,
}
NEXT = {
    n: [(n, (2 * HALF, 0, 0)), (n, (-2 * HALF, 0, 0))]
    for n in [
        "stone_a",
        "stone_b",
        "stone_c",
        "stone_door",
        "stone_window",
        "foot_a",
        "foot_b",
        "frame_a",
        "frame_b",
        "frame_window",
        "frame_door",
        *(f"{r}_{c}_{p}" for r, cs in MEASURE["roofs"].items() for c in cs for p in "ab"),
        "ridge_a",
        "ridge_b",
        "slate_open",
        "turf_open",
        "lean_a",
        "lean_b",
        "shed_wall",
        "inner_a",
        "inner_b",
        "inner_door",
    ]
}
BESIDE = {
    "lantern": "stone_a",
    "corner": None,
}
GROUND = {
    "bench": 0.0,
    "wood_pile": 0.0,
    "stoop": -1.1,
    "flight": -1.6,
    "shed_wall": 0.0,
    "shed_side": 0.0,
    "shed_post": 0.0,
    "inner_a": 0.0,
    "lining": 0.0,
    "lining_door": 0.0,
    "inner_b": 0.0,
    "inner_door": 0.0,
    "stair": 0.0,
}
HANGS = ("chest_lid", "cupboard_leaf", "shelf", "herbs", "skeins", "pegs", "sconce")  # nothing below them


def raw():
    import kit_list
    import pieces

    d = {}
    for n in kit_list.ALL:
        lv = kit_list.build(n)
        far = None
        if n not in kit_list.NO_PICTURE and lv[2] is not None:
            far = split(lv[2], lambda l: l[:, 1] % 3 == 0)
        ghosts = NEXT.get(n, []) + ([(BESIDE[n], (0, 0, 0))] if BESIDE.get(n) else [])
        d[n] = {
            0: lv[0],
            1: lv[1],
            2: lv[2],
            "far": far,
            "size": SLOT.get(n, 128),
            "ghosts": ghosts,
            "ground": GROUND.get(n, 0.0 if n in kit_list.things.THINGS and not n.startswith(HANGS) else None),
            "blades": pieces.BLADES.get(n),
        }
    W.mkdir(exist_ok=True)
    np.savez(W / "raw.npz", d=np.array({"pieces": d, "layers": 9}, object))


def split(a, which):
    p, n, t, l, c, f = a
    f = f[which(l)[f[:, 0]]]
    if not len(f):
        return None
    u, i = np.unique(f, return_inverse=True)
    return p[u], n[u], t[u], l[u], c[u], i.reshape(-1, 3)


def weld(p, n, t, l, c, f):
    key = np.concatenate([p, n, t, l, c], 1).round(5)
    _, i, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    return p[i], n[i], t[i], l[i], c[i], inv.reshape(-1)[f]


FINE = 2048  # pixels of the picture for the far level, a layer of its own (far.bc7). SLOT counts for 1024


def shrink(a, hit, k=2):
    n = a.shape[0] // k
    b = (a * hit[..., None]).reshape(n, k, n, k, -1).sum((1, 3))
    s = hit.reshape(n, k, n, k).sum((1, 3))
    return b / np.maximum(s, 1e-6)[..., None], s / k**2


def main(draft):
    import kit_list
    import pieces
    from scipy import ndimage

    D = np.load(W / "raw.npz", allow_pickle=True)["d"].item()["pieces"]
    C, R = np.load(W / "C.npy"), np.load(W / "R.npy")
    B = {n: dict(np.load(W / f"baked_{n}.npz")) for n in D if not draft and (W / f"baked_{n}.npz").exists()}
    x = y = row = 0
    slot = {}
    for n in sorted((n for n in D if D[n]["far"] is not None), key=lambda n: -D[n]["size"]):
        s = D[n]["size"]
        if x + s > 1024:
            x, y, row = 0, y + row, 0
        slot[n] = (x, y, s)
        x, row = x + s, max(row, s)
    assert y + row <= 1024, f"the layer for far pictures is full: {y + row}"
    print("far pictures fill", y + row, "of 1024 rows")
    far_c, far_r = np.full((FINE, FINE, 4), 0.5, np.float32), np.full((FINE, FINE, 3), 0.5, np.float32)
    blob, table = bytearray(), {}

    def put(a, kind):
        while len(blob) % 4:
            blob.append(0)
        at = len(blob)
        a = np.ascontiguousarray(a.astype(kind))
        blob.extend(a.tobytes())
        return [at, a.nbytes]

    def skin(p, nn, t, k, c4, f, level):
        if not len(f):
            return None
        p, nn, t, k, c4, f = weld(p, nn, t, k, c4, f)
        error = (lighter.THINGS if k[f[0, 0], 1] >= INDOORS else lighter.OUTSIDE)[level]
        turf = (k[f[:, 0], 1] == SOD) & (level > 0)  # two pieces must keep the same corners where they meet, or the sky shines through
        f = np.concatenate(
            [lighter.lighter(p, nn, t, k, np.clip(c4, 0, 1) * 255, f[q], error, edges=e) for q, e in ((~turf, False), (turf, True))]
        )
        used, i = np.unique(f, return_inverse=True)
        p, nn, t, k, c4, f = p[used], nn[used], t[used], k[used], c4[used], i.reshape(-1, 3)
        f = f[:, ::-1]  # the engine wants them clockwise
        return [
            put(p, "<f4"),
            put(nn, "<f4"),
            put(t, "<f4"),
            put(k, "<f4"),
            put(np.sqrt(np.clip(c4, 0, 1)) * [255, 255, 255, 0] + np.clip(c4, 0, 1) * [0, 0, 0, 255] + 0.5, "u1"),
            put(f, "<i4"),
        ]

    old = set()
    for n in D:
        e = {"levels": [], "solid": []}
        for l in (0, 1, 2):
            a = D[n][l]
            if a is None:
                e["levels"].append([None, None, None])
                continue
            p, nn, t, k, c, f = a
            o = np.ones(len(p))
            b = B.get(n)
            if b and l < 2 and any(len(b[str(j)]) != len(D[n][j][0]) for j in (0, 1)):
                old.add(n)  # its shape has changed since the bake
                b = None
            if b and l < 2:
                o = np.clip(b[str(l)], 0.16, 1)
                if (
                    l == 1
                ):  # broad plaster with few corners: each takes the mean of the fine skin around it, or the change of the level shows
                    fine, mine = D[n][0], k[:, 1] % INDOORS == WASH
                    if mine.any():
                        q = fine[3][:, 1] % INDOORS == WASH
                        near = cKDTree(fine[0][q]).query_ball_point(p[mine], 0.35)
                        o[mine] = [np.clip(b["0"][q][i], 0.16, 1).mean() if len(i) else 1 for i in near]
            if l == 2 and n in slot:
                x, y, s = (2 * q for q in slot[n])
                rest = split(a, lambda q: q[:, 1] % 3 != 0)
                p, nn, t, k, c, f = D[n]["far"]
                p, nn, c = p[f.ravel()], nn[f.ravel()], np.ones((f.size, 3))
                f = np.arange(f.size).reshape(-1, 3)
                k = np.tile([LAYER["far"], 0], (len(p), 1)).astype(float)
                if b:
                    col, both, nor = (b[q].astype(np.float32) for q in ("color", "both", "normal"))
                    hit = (both[..., 2] > 0.5) * 1.0
                    cc, w = shrink(col[..., :3], hit)
                    bb, _ = shrink(both[..., :2], hit)
                    nr, _ = shrink(nor[..., :3] * 2 - 1, hit)
                    dark, _ = shrink(b["joints"][..., :1].astype(np.float32), hit)
                    mean = (dark[..., 0] * w).sum() / w.sum()
                    if mean > 0.2:  # less: it stands inside another piece, and the bake says nothing about it
                        cc *= np.sqrt(np.clip(dark / mean, 0.1, 1.5))  # colors are stored as roots
                    void = w < 0.02
                    if void.any():
                        i = tuple(ndimage.distance_transform_edt(void, return_distances=False, return_indices=True))
                        cc, bb, nr = cc[i], bb[i], nr[i]
                    nr /= np.maximum(np.linalg.norm(nr, axis=-1, keepdims=True), 1e-6)
                    far_c[y : y + s, x : x + s] = np.concatenate([cc, np.clip(bb[..., :1], 0.2, 1)], -1)
                    far_r[y : y + s, x : x + s] = np.concatenate([nr[..., :2] * 0.5 + 0.5, bb[..., 1:]], -1)
                    t = np.stack([(x + 1 + b["uv"][:, 0] * (s - 2)) / FINE, (y + 1 + (1 - b["uv"][:, 1]) * (s - 2)) / FINE], 1)
                else:
                    c = np.repeat(D[n]["far"][4][D[n]["far"][5].ravel()].mean(0, keepdims=True), len(p), 0) / 0.36
                    t = np.zeros((len(p), 2)) + 0.99
                o = np.ones(len(p))
                if rest:
                    m = len(p)
                    p, nn, t, k, c, f = (
                        np.concatenate(q) for q in ((p, rest[0]), (nn, rest[1]), (t, rest[2]), (k, rest[3]), (c, rest[4]), (f, rest[5] + m))
                    )
                    o = np.ones(len(p))
            c4 = np.concatenate([c, o[:, None]], 1)
            room = k[f][:, :, 1].min(1) >= INDOORS
            pane = (k[f][:, :, 1] % INDOORS == GLASS).all(1) & (n != "lantern")
            e["levels"].append([skin(p, nn, t, k, c4, f[which], l) for which in (~room & ~pane, room & ~pane, pane)])
        g = D[n]["blades"]
        if g:
            e["blades"] = [
                [put(g[l][0], "<f4"), put(g[l][1], "<f4"), put(g[l][2], "<f4"), put(g[l][3], "<f4"), put(g[l][4][:, ::-1], "<i4")]
                for l in (0, 1, 2)
            ]
        for q in kit_list.ALL[n][1]:
            e["solid"].append(np.round(q, 3).reshape(-1).tolist())
        table[n] = {**e, **kit_list.facts(n)}
    for n, other in kit_list.LIKE.items():
        table[n]["levels"][2] = table[other]["levels"][2]
    OUT.mkdir(parents=True, exist_ok=True)
    text = json.dumps({"pieces": table, "mirror": pieces.MIRROR}, separators=(",", ":"))
    base_, relief = images(C, R)
    swap(
        OUT,
        {
            "kit.bin": lambda p: p.write_bytes(bytes(blob)),
            "kit.json": lambda p: p.write_text(text),
        },
    )
    press.FROM.mkdir(parents=True, exist_ok=True)
    base_.save(press.FROM / "kit_base.png")
    relief.save(press.FROM / "kit_relief.png")
    for q, kind in zip(images(far_c, far_r), ("base", "relief")):
        q.save(press.FROM / f"far_{kind}.png")
    press.press()
    print("kit.bin", len(blob) // 1024, "KB")
    late = sorted(old | (set(D) - set(B)))
    if late and not draft:
        print("not baked since they changed:", *late)


if __name__ == "__main__":
    raw() if sys.argv[1:] == ["raw"] else main(sys.argv[1:] == ["draft"])
