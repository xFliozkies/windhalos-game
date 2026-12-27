"""pack.py MODELS   things that can be carried, stored and thrown: finished models of the towns -> game/assets/goods/
uv run --no-project --with numpy --with pillow tools/goods/pack.py ../../artifacts/asset-lab/building-town/models
MODELS holds SET/final/SET.glb with nodes NAME_0, NAME_1 ... (levels) and NAME_PART_0 (moving parts at their hinge), SET/final/maps, SET/final/pieces.json and shared/SURFACE.
goods.bin: for each thing, for two levels, for each surface: points, normals, places in the picture, colors, triangles. goods.json says where. Each surface has two pictures of 1024 (LARGE: more): color, and relief (normal x, normal y, roughness)."""

import json
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.append(str(Path(__file__).resolve().parents[1] / "craft"))
import grass  # noqa: E402
import logs  # noqa: E402
import rings  # noqa: E402
import things  # noqa: E402

OUT = Path(__file__).resolve().parents[2] / "game" / "assets" / "goods"
# name: set, how heavy (kg), name for the player, bundle
THINGS = {
    "stool_a": ("furniture-and-cloth", 4.0, "stool", ["left", "right", "lid"]),
    "basket_a": ("furniture-and-cloth", 1.2, "basket", []),
    "chest_a": ("furniture-and-cloth", 34.0, "chest", ["lid"]),
    "wardrobe_a": ("furniture-and-cloth", 90.0, "wardrobe", ["left", "right"]),
    "jug_a": ("hearth-and-kitchen", 1.6, "jug", []),
    "firewood": ("trades-and-tools", 2.0, "firewood", []),
    "oak_log": ("trades-and-tools", 85.0, "oak log", []),
    "stone_axe": ("trades-and-tools", 2.2, "stone axe", []),
    "cord_coil": ("trades-and-tools", 0.2, "cord", []),
}
# What the stone axe is made from, before hands have touched it: worked out of the finished one (tools/craft/things.py), so that the one becomes the other point by point
RAW = {
    "cobble": (1.8, "stone", "a flat smooth stone, a little longer than a hand"),
    "hammer_stone": (0.5, "small stone", "a round stone that lies well in the fist: to strike other stones with"),
    "branch": (1.0, "branch", "a branch with its bark, as thick as one can hold well"),
}
CUT = {  # what a limb of a tree turns into under the axe (tools/craft/logs.py)
    "log": (22.0, "log", "a short log from a limb, as thick as a thigh, chopped off at both ends", "short oak log"),
    "pole": (5.0, "pole", "a pole from a thinner limb, as thick as an arm, chopped off at both ends", "oak pole"),
}
LARGER = ["stone_axe", "cord_coil"]  # by things.S
TYPES = {5120: "i1", 5121: "u1", 5122: "<i2", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
SIZE = 1024
LARGE = {rings.SKIN: rings.N}  # pictures that hold more than one thing


class Set:  # the models of one set; a large one comes in several files
    def __init__(self, folder):
        self.files = [Glb(f) for f in sorted(folder.glob("*.glb"))]

    def of(self, node):
        return next(g for g in self.files if node in g.nodes)

    def has(self, node):
        return any(node in g.nodes for g in self.files)

    def parts(self, node):
        return self.of(node).parts(node)


class Glb:
    def __init__(self, path):
        with open(path, "rb") as f:
            f.read(12)
            n, _ = struct.unpack("<II", f.read(8))
            self.j = json.loads(f.read(n))
            n, _ = struct.unpack("<II", f.read(8))
            self.b = f.read(n)
        self.nodes = {n["name"]: n for n in self.j["nodes"]}

    def read(self, i):
        a = self.j["accessors"][i]
        v = self.j["bufferViews"][a["bufferView"]]
        kind, n = np.dtype(TYPES[a["componentType"]]), WIDE[a["type"]]
        at, step = v.get("byteOffset", 0) + a.get("byteOffset", 0), v.get("byteStride", kind.itemsize * n)
        raw = np.frombuffer(self.b, "u1", a["count"] * step - (step - kind.itemsize * n), at)
        rows = np.lib.stride_tricks.as_strided(raw, (a["count"], kind.itemsize * n), (step, 1)).copy()
        out = rows.view(kind).reshape(a["count"], n)
        return out / np.iinfo(kind).max if a.get("normalized") else out

    def parts(self, node):  # surface -> points, normals, uv, color, triangles
        n = self.nodes[node]
        off = np.array(n.get("translation", [0, 0, 0]))
        assert "rotation" not in n and "scale" not in n and "matrix" not in n, node
        for p in self.j["meshes"][n["mesh"]]["primitives"]:
            q = p["attributes"]
            yield (
                self.j["materials"][p["material"]]["name"],
                self.read(q["POSITION"]) + off,
                self.read(q["NORMAL"]),
                self.read(q["TEXCOORD_0"]),
                self.read(q["COLOR_0"]),
                self.read(p["indices"]).ravel().astype(int),
            )


def picture(models, name):
    if name in (things.BARK, grass.SKIN):
        base, relief = (things.young_bark if name == things.BARK else grass.skin)(SIZE)
        Image.fromarray(base).save(OUT / f"{name}_base.jpg", quality=90)
        Image.fromarray(relief).save(OUT / f"{name}_relief.jpg", quality=92, subsampling=0)
        return
    own = next(models.glob(f"*/final/maps/{name}_base.png"), None)
    path = (lambda n: own.parent / f"{name}_{n}.png") if own else (lambda n: models / "shared" / name / f"{n}.png")
    size = lambda n, mode: Image.open(path(n)).convert(mode).resize((LARGE.get(name, SIZE),) * 2, Image.LANCZOS)
    size("base", "RGB").save(OUT / f"{name}_base.jpg", quality=90)
    n, orm = size("normal", "RGB").split(), size("orm", "RGB").split()
    Image.merge("RGB", (n[0], n[1], orm[1])).save(OUT / f"{name}_relief.jpg", quality=92, subsampling=0)


def main(models):
    OUT.mkdir(parents=True, exist_ok=True)
    for f in OUT.iterdir():
        f.unlink()
    blob, about, seen, sets, pieces = bytearray(), {}, set(), {}, []

    def put(name, says, heavy, levels):  # levels: for each {surface: points, normals, uv, color, triangles as the engine turns them}
        out = []
        for by in levels:
            out.append([])
            for surface, (v, n, uv, c, f) in by.items():
                out[-1].append({"surface": surface, "at": len(blob), "points": len(v), "corners": f.size})
                c8 = np.clip(np.concatenate([c, np.ones((len(c), 4 - c.shape[1]))], 1) * 255 + 0.5, 0, 255).astype("u1")
                for a, kind in ((v, "<f4"), (n, "<f4"), (uv, "<f4"), (c8, "u1"), (f, "<i4")):
                    blob.extend(np.ascontiguousarray(a).astype(kind).tobytes())
                seen.add(surface)
        all_ = np.concatenate([p[0] for p in levels[0].values()])
        about[name] = {"low": all_.min(0).tolist(), "high": all_.max(0).tolist(), "says": says, "heavy": heavy, "levels": out}

    for name, (set_, heavy, says, moving) in THINGS.items():
        if set_ not in sets:
            told = json.loads((models / set_ / "final" / "pieces.json").read_text())
            told = told if isinstance(told, list) else told.get("pieces", told)
            told = list(told.values()) if isinstance(told, dict) else told
            sets[set_] = Set(models / set_ / "final"), {p["name"]: p for p in told}
        glb, told = sets[set_]
        levels = []
        for level in (0, 1):
            by = {}
            for node in [f"{name}_{level}"] + [f"{name}_{m}_{level}" for m in moving if glb.has(f"{name}_{m}_{level}")]:
                for surface, *rest in glb.parts(node):
                    by.setdefault(surface, []).append(rest)
            for surface, some in by.items():
                first = np.cumsum([0] + [len(s[0]) for s in some])
                large = things.S if name in LARGER else 1.0
                f = np.concatenate([s[4] + first[i] for i, s in enumerate(some)]).reshape(-1, 3)
                by[surface] = (
                    *(np.concatenate([s[k] for s in some]) * (large if k == 0 else 1.0) for k in range(4)),
                    f[:, [0, 2, 1]],
                )  # the engine turns the other way
            if name == "oak_log":  # the same layers of wood as on everything that is cut
                v, n, _, c, f = by.pop("trades-and-tools4")
                by[rings.SKIN] = (v, n, rings.ends(v, n), np.ones_like(c), f)
            levels.append(by)
        put(name, says, heavy, levels)
        pieces.append({"name": name, **{key: told[name][key] for key in ("what", "size", "made_of", "craft") if key in told[name]}})
        if name in LARGER:
            pieces[-1]["size"] = [round(x * things.S, 3) for x in pieces[-1]["size"]]
        if name == "stone_axe":
            pieces[-1]["made_of"] = {"cobble": 1, "branch": 1, "cord": 1}  # it takes a small stone, not one as big as a head
    glb = sets["trades-and-tools"][0]
    raw = [things.raw(things.load(glb, f"stone_axe_{level}")) for level in (0, 1)]
    for name, (heavy, says, what) in RAW.items():
        put(name, says, heavy, [r[name] for r in raw])
        size = [round(h - l, 3) for l, h in zip(about[name]["low"], about[name]["high"], strict=True)]
        pieces.append({"name": name, "what": what, "size": size, "made_of": {"branch" if name == "branch" else "cobble": 1}})
    put("long_grass", "long grass", 0.15, grass.levels())
    size = [round(h - l, 3) for l, h in zip(about["long_grass"]["low"], about["long_grass"]["high"], strict=True)]
    pieces.append(
        {"name": "long_grass", "what": "a handful of long grass, pulled out of the meadow", "size": size, "made_of": {"long grass": 1}}
    )
    for name, (heavy, says, what, wood) in CUT.items():
        put(name, says, heavy, logs.levels(name))
        size = [round(h - l, 3) for l, h in zip(about[name]["low"], about[name]["high"], strict=True)]
        pieces.append({"name": name, "what": what, "size": size, "made_of": {wood: 1}})
    for s in sorted(seen):
        picture(models, s)
    (OUT / "goods.bin").write_bytes(blob)
    (OUT / "goods.json").write_text(json.dumps(about, indent=1), newline="\n")
    (OUT / "pieces.json").write_text(json.dumps(pieces, indent=1), newline="\n")
    print(
        f"{len(about)} things, {len(seen)} surfaces: {', '.join(sorted(seen))}; {sum(f.stat().st_size for f in OUT.iterdir()) / 1e6:.1f} MB"
    )
    for n, a in about.items():
        print(
            f"  {n}: {[round(h - l, 2) for l, h in zip(a['low'], a['high'])]}, triangles {[sum(s['corners'] // 3 for s in lv) for lv in a['levels']]}"
        )


if __name__ == "__main__":
    main(Path(sys.argv[1]).resolve())
