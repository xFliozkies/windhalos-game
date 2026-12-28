"""Coat and stole of whoever throws a word: real cloth (Newton), then stored in their bones. From the main folder of the workshop's computer, W = worlds/NAME/tools/casts:
1. GODOT --headless --fixed-fps 60 --path worlds/NAME/game --script ABSOLUTE/W/record.gd -- WORD artifacts/asset-lab/motion/work/body/game-WORD.rec
2. artifacts/asset-lab/motion/work/venv/bin/python W/cloth.py body WORD
3. in artifacts/asset-lab/character-black-coat: ../gpu pic src/nw ../motion/src/cloth.py swing game-WORD, then the same with bones
4. artifacts/asset-lab/motion/work/venv/bin/python W/cloth.py out WORD...      all words at once -> game/figure/casts.bin, and what is in it into casts.json
bodies.py forgets the cloth: after it do all four again. Rows of 113 bones: turn x y z w, place, to the bone above; for each word first "winds", then "goes", then the step into the stance, 30 a second."""

import json
import os
import sys
from pathlib import Path

import numpy as np
from scipy.spatial.transform import Rotation

ROOT = Path(__file__).resolve().parents[2]
HOME = ROOT.parents[1] if ROOT.parent.name == "worlds" else ROOT
LAB = HOME / "artifacts/asset-lab/motion"
BEGINS, WINDS, FULL, GOES = 0.5, 2.0, 3.8, 4.4  # seconds, as in record.gd
ROWS = 25  # from empty to full
RATE = 30
COMES = 36  # rows of the step into the stance
CLOTH = {
    w: dict(arms=False, holds=1.28) for w in ("ren", "taki", "rin_rag", "tak_mor", "rag_mulu")
}  # what motion/src/cloth.py must know besides: the hands go through the coat's room, and the body drops
CLOTH["tak_mor"]["upper"] = False  # in so deep a squat the end of the stole would hook on the elbow


def body(word):
    os.chdir(LAB)
    sys.path.insert(0, str(LAB / "src"))
    import body as B

    f = B.f
    b = Path(f"work/body/game-{word}.rec").read_bytes()
    n, o, names = int.from_bytes(b[:4], "little"), 4, []
    for _ in range(n):
        k = int.from_bytes(b[o : o + 4], "little")
        names.append(b[o + 4 : o + 4 + k].decode())
        o += 4 + k
    X = np.frombuffer(b, "<f4", offset=o).reshape(-1, n, 4, 3).astype(float)[:, [names.index(x) for x in f.nm]]
    U, _, V = np.linalg.svd(np.swapaxes(X[:, :, :3], 2, 3))
    G, P = U @ V, X[:, :, 3]
    R, t = G.copy(), P.copy()
    for i, p in enumerate(f.par):
        if p >= 0:
            R[:, i] = np.swapaxes(G[:, p], 1, 2) @ G[:, i]
            t[:, i] = np.einsum("fji,fj->fi", G[:, p], P[:, i] - P[:, p])
    np.savez(f"work/body/game-{word}.npz", R=R, t=t, loop=False, speed=0.0, source="game", **CLOTH.get(word, {}))
    print("BODY", word, len(R))


def chains(rows, above, back=False):  # each bone in the space of its uppermost bone's parent, or back to its own parent
    q, p = Rotation.from_quat(rows[:, :, :4].reshape(-1, 4)).as_matrix().reshape(len(rows), -1, 3, 3), rows[:, :, 4:]
    R, t = q.copy(), p.copy()
    for i, a in enumerate(above):  # a bone always comes after the one above it
        if a >= 0 and not back:
            R[:, i] = R[:, a] @ q[:, i]
            t[:, i] = t[:, a] + np.einsum("fij,fj->fi", R[:, a], p[:, i])
        elif a >= 0:
            R[:, i] = np.swapaxes(q[:, a], 1, 2) @ q[:, i]
            t[:, i] = np.einsum("fji,fj->fi", q[:, a], p[:, i] - p[:, a])
    return np.concatenate([Rotation.from_matrix(R.reshape(-1, 3, 3)).as_quat().reshape(len(rows), -1, 4), t], 2)


def mixed(a, b, u, above):  # two ways the cloth lies, as a whole: bone by bone it would be torn
    a, b = chains(a, above), chains(np.broadcast_to(b, a.shape), above)
    b[:, :, :4] *= np.where((a[:, :, :4] * b[:, :, :4]).sum(2, keepdims=True) < 0, -1, 1)
    m = a * (1 - u) + b * u
    m[:, :, :4] /= np.linalg.norm(m[:, :, :4], axis=2, keepdims=True)
    return chains(m, above, True)


def out(words):
    here = os.getcwd()
    os.chdir(LAB)
    sys.path.insert(0, str(LAB / "src"))
    import body as B

    f = B.f
    os.chdir(here)
    kneel = json.loads((ROOT / "game/figure/kneel.json").read_text())["bones"]
    book = json.loads((ROOT / "game/figure/casts.json").read_text())
    every, at = [], 0
    for w in words:
        D = np.load(LAB / f"work/cloth/game-{w}.npz")
        names = D["names"].tolist()
        k = [names.index(b) for b in kneel]
        above = [k.index(f.par[names.index(b)]) if f.par[names.index(b)] in k else -1 for b in kneel]
        assert all(a < i for i, a in enumerate(above)) and names == list(f.nm)
        q = Rotation.from_matrix(D["R"][:, k].reshape(-1, 3, 3)).as_quat().reshape(len(D["R"]), -1, 4)
        for i in range(1, len(q)):
            q[i] *= np.where((q[i] * q[i - 1]).sum(1, keepdims=True) < 0, -1, 1)
        rows = np.concatenate([q, D["t"][:, k]], 2)  # not smoothed again: a leg that steps would come through
        read = lambda s: (lambda x: rows[int(x)] + (rows[min(int(x) + 1, len(rows) - 1)] - rows[int(x)]) * (x - int(x)))(
            min(s * RATE, len(rows) - 1)
        )
        many = int(np.ceil((len(book["words"][w]["goes"]) - 1) / book["rate"] * RATE)) + 1
        rite = w == "mul"  # the whole ritual is one movement, from its first seal on
        goes = np.stack([read((BEGINS if rite else GOES) + i / RATE) for i in range(many)])
        still = read(WINDS)  # ready; after the word the cloth would lie otherwise each time
        c = np.linspace(0, 1, ROWS)
        winds = np.stack([read(WINDS + x * (FULL - WINDS)) for x in c])
        e = c[:, None, None]
        winds = mixed(winds, goes[0], np.clip(e * 3 - 2, 0, 1), above)
        back = min(0.4, 0.88 * RATE / (many - 1))  # only at the end, also of a long word, or the legs come through
        u = np.clip((np.arange(many) / (many - 1) - 1 + back) / back, 0, 1)[:, None, None]
        goes = goes if rite else mixed(goes, still, u, above)
        comes = np.stack([read(BEGINS + 1 / 60 + i / RATE) for i in range(COMES)])
        u = np.clip((np.arange(COMES) / (COMES - 1) - 0.6) * 2.5, 0, 1)[:, None, None]
        comes = mixed(comes, still, u, above)
        if rite:  # it knows neither a charge nor a step into the stance
            winds, comes = np.repeat(goes[:1], ROWS, 0), np.repeat(goes[:1], COMES, 0)
        both = np.concatenate([winds, goes, comes])
        both[:, :, :4] /= np.linalg.norm(both[:, :, :4], axis=2, keepdims=True)
        book["words"][w]["cloth"] = [at, ROWS, many, COMES]
        at += len(both)
        every.append(both)
    np.concatenate(every).astype("<f4").tofile(ROOT / "game/figure/casts.bin")
    book["cloth_rate"] = RATE
    (ROOT / "game/figure/casts.json").write_text(json.dumps(book, separators=(",", ":")) + "\n")
    print("CLOTH", at, "rows", (ROOT / "game/figure/casts.bin").stat().st_size, "bytes")


body(sys.argv[2]) if sys.argv[1] == "body" else out(sys.argv[2:])
