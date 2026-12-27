"""bring.py FOLDER SET ...   finished models of others -> game/assets/town/sets/. Run it again whenever a set has changed; nothing is written by hand.
bring.py FOLDER SET:door_grown,hood_low   only these pieces of a set
FOLDER holds SET/final/*.glb with nodes NAME_0, NAME_1, NAME_2 (levels) and NAME_PART_0 (moving parts, at their hinge), SET/final/maps/*_{base,normal,orm,height}.png and SET/final/pieces.json,
and shared/SURFACE/{base,normal,orm,height}.png: surfaces that all sets use. The name of a material says what lies on it: SURFACE, or a picture in the maps of the set; with _dye, _glass, _glow, _turf, _cut behind it for its kind.
A shared surface is one more layer of 1024 beside those of the kit, however many sets use it. The own pictures of the sets (1024, 2048 x 1024, 2048) lie side by side on sheets of 2048. list.json says where.
In the lists of pieces such a model is named NAME; in a state of its own NAME~soup. Parts with a hinge (moves: axis and angle) become leaves, NAME+PART: the player opens them (game/town/leaves.gd).
Parts that are only put elsewhere (moves: to) give NAME~open. Loose parts (places) and whole other pieces (states: piece) are put where the list says.
Blades of grass (roof-grass) become grass of the houses (roof_grass.gdshader)."""

import json
import re
import struct
import sys
import zlib
from pathlib import Path

import numpy as np
import lighter
import press
from geo import CUT, DYE, EMBER, GLASS, HORN, INDOORS, LAYER, MEASURE, PLAIN, SHUT, SIZE, SOD, WAX, swap
from geo import cut as cut_along
from PIL import Image, ImageDraw
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial.transform import Rotation

OUT = Path(__file__).resolve().parents[2] / "game" / "assets" / "town" / "sets"
FIRST = 9  # layers of the shared surfaces
SHEET = 64  # from here on: sheets
WIDE = 2048
KIND = {"dye": DYE, "glass": GLASS, "glow": EMBER, "turf": SOD, "cut": CUT}
HORNS = {"furniture-and-cloth7_glass"}  # panes of horn: cloudy, not the glass of the houses
GRASS = "roof-grass"
SHAFT = 1.45  # so far under the ridge a chimney begins (houses.py)
SCALE = {"chainpot": MEASURE["hearth"]}  # made for a hearth of the first size
HIDDEN = {"cask": {"pour", "drop"}, "chainpot": {"chain"}}  # shown only for a moment
FLAMES = {  # x, y, z, light, size: they lick round the pot
    "chainpot": [
        [0.0, 0.13, 0.13, 1.35, 0.60],
        [-0.17, 0.12, 0.05, 0.0, 0.62],
        [0.18, 0.12, 0.03, 0.0, 0.55],
        [-0.09, 0.12, -0.17, 0.0, 0.85],
        [0.11, 0.12, -0.15, 0.0, 0.75],
    ],
    "lantern_a": [[-0.005, -0.239, 0.002, 0.42]],  # behind its horn, but it has to light a table, the floor and a wall
    "forge": [
        [0.03, 0.87, -0.05, 1.0, 0.46],
        [-0.05, 0.86, 0.01, 0.0, 0.36],
        [0.10, 0.86, -0.02, 0.0, 0.40],
        [0.05, 0.86, 0.06, 0.0, 0.27],
        [-0.11, 0.86, -0.06, 0.0, 0.25],
        [0.17, 0.86, -0.08, 0.0, 0.27],
    ],
    "bloomery": [[0.0, 1.44, 0.0, 0.7, 0.62], [0.07, 1.42, -0.05, 0.0, 0.45], [0.0, 0.16, 0.30, 0.3, 0.30]],
    "kiln": [
        [0.0, 0.08, 0.55, 1.0, 0.75],
        [-0.12, 0.06, 0.66, 0.0, 0.58],
        [0.12, 0.06, 0.62, 0.0, 0.62],
        [0.04, 0.05, 0.74, 0.0, 0.42],
        [-0.20, 0.05, 0.58, 0.0, 0.45],
        [0.21, 0.05, 0.56, 0.0, 0.48],
    ],
}
PLACES = {  # where the list of the set says nothing
    "loaf": {
        "cut": [
            {"piece": "loaf_slice_1", "at": [0.115, 0, 0.012], "turn": [0, 8, 0]},
            {"piece": "loaf_slice_2", "at": [0.205, 0, -0.02], "turn": [0, -21, 0]},
        ]
    },
    "bottle_c": {None: [{"piece": "bottle_stopper", "at": [0, 0.209, 0], "turn": [0, 30, 0]}]},
}
PALER = {"trades-and-tools": 0.35}  # its maker's shader never lets a corner get darker than this
LIVE = {  # what moves while somebody works the bellows, whatever state the thing is in: how it moves (leaves.gd, run)
    "bellows_top": {"pumps": "turn", "axis": "z", "swing": -0.3194, "rest": 1},
    "bellows_leather": {"pumps": "fold", "axis": "z", "swing": -0.3194, "rest": 1},
    "forge_coals": {"pumps": "heat", "axis": "z", "swing": 0},
}
WATER = {
    "water_tub": (0.0, 0.31, 0.0, 0.262),
    "forge": (1.16, 0.31, 0.3, 0.262),
}  # x, y, z of its middle, radius: the water of the pot, larger
DORMER = {  # how much sky a dormer lets in, and from where: the middle of its window
    "dormer_brow": {"at": [0, 2.0, 3.40], "area": 1.5, "to": [0, 0, -1]},
    "dormer_cruck": {"at": [0, 2.05, 3.40], "area": 2.0, "to": [0, 0, -1]},
}  # more than the glass has: it looks up into the open sky, over the hills
STEPS = {"walk": {"ways": [[[0, 0, 0.05], [0, -0.72, 2.2]]]}}
PORCH = {"yard": 1, "walk": {"floor": [[-1.6, 1.6, 0.0, 2.0]]}}  # its floor lies outside
RAMP = {"steps_narrow": 1.20, "steps_wide": 1.80}  # half of its width: a walker takes the steps as a slope
OUTSIDE = (
    "outside",
    "fronts",
)  # sets with one of these words in their name are lit by the sky. What sits in a wall is lit by the room on its inner side
LEAF, HIGH = MEASURE["leaf"]
WINDOW = MEASURE["window"]
SKY = {"window_round": 0.55, "window_lead": 0.70, "window_hole": 0.62, "window_bay": 1.05}  # how much of the hole lets the sky in
DOOR = {
    "gate": 1,
    "light": {"at": [0, round(HIGH / 2, 2), 0.0], "area": round(LEAF * HIGH * 0.9, 1), "to": [0, 0, -1], "door": 1},
}  # a frame that sits in the wall, with its leaf


SLIDE = ("drawn", "half", "gathered")


def old_glass(
    v, f
):  # the houses have one glass, that of the kit (paint.py, odds): each pane of a set gets one of the six panes painted there
    ends = np.unique(np.round(v, 4), axis=0, return_inverse=True)[1].ravel()[f]
    pairs = coo_matrix((np.ones(len(f) * 2), (ends[:, [0, 1]].ravel(), ends[:, [1, 2]].ravel())), shape=(ends.max() + 1,) * 2)
    pane = np.zeros(len(v), int)
    pane[f] = connected_components(pairs, directed=False)[1][ends]
    u = np.zeros((len(v), 2))
    for k in np.unique(pane[f]):
        q = v[pane == k][:, :2]
        low, size = q.min(0), np.maximum(np.ptp(q, 0), 1e-6)
        x, y = np.round(low / 0.12).astype(int)  # front and back of a pane, and all three levels, find the same one
        u[pane == k] = (np.array([x % 2, y % 3]) + 0.05 + 0.90 * (q - low) / size) / [4, 6]
    return u


def batten(z, layer, color):  # a strip of oak on the sill, outside against the foot of the shut leaf: no light comes in below it
    ring = np.array([(z, -0.01), (z + 0.050, -0.01), (z + 0.050, 0.030), (z + 0.036, 0.043), (z + 0.004, 0.044)])
    half = LEAF / 2 + 0.055  # between the posts
    v, n, u, f = [], [], [], []
    for a, b in zip(ring, np.roll(ring, -1, 0)):
        m = np.array([0, a[0] - b[0], b[1] - a[1]])
        f += [[len(v) + k for k in q] for q in ((0, 1, 2), (0, 2, 3))]
        v += [(-half, a[1], a[0]), (-half, b[1], b[0]), (half, b[1], b[0]), (half, a[1], a[0])]
        n += [m / np.linalg.norm(m)] * 4
        u += [(0.21 + x, 0.37 + y) for x, y in ((0, a.sum()), (0, b.sum()), (2 * half, b.sum()), (2 * half, a.sum()))]
    v, n, f = np.array(v), np.array(n), np.array(f)
    wrong = (np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]) * n[f[:, 0]]).sum(1) < 0
    f[wrong] = f[wrong][:, ::-1]
    return [v, n, np.array(u), np.tile(color, (len(v), 1)), f, np.full(len(v), PLAIN), np.full(len(v), layer)]


class Model:
    """what is needed of a glb: per node its place and its surfaces"""

    TYPES = {5120: "i1", 5121: "u1", 5122: "<i2", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
    WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}

    def __init__(self, path):
        raw = path.read_bytes()
        assert raw[:4] == b"glTF", f"{path} is no glb"
        n = struct.unpack("<I", raw[12:16])[0]
        self.head = json.loads(raw[20 : 20 + n])
        self.body = raw[28 + n :]
        self.nodes = {}
        up = {c: i for i, q in enumerate(self.head["nodes"]) for c in q.get("children", [])}
        for i, q in enumerate(self.head["nodes"]):
            assert not any(abs(a - b) > 1e-4 for a, b in zip(q.get("rotation", [0, 0, 0, 1]), [0, 0, 0, 1])), (
                f"{q['name']} is turned: apply the rotation"
            )
            assert not any(abs(a - 1) > 1e-4 for a in q.get("scale", [])), f"{q['name']} is scaled: apply the scale"
            at, j = np.zeros(3), i
            while j is not None:
                at = at + self.head["nodes"][j].get("translation", [0, 0, 0])
                j = up.get(j)
            if "mesh" in q:
                self.nodes[q["name"]] = (at, Shape(self, q["mesh"]))

    def read(self, i):
        a = self.head["accessors"][i]
        v = self.head["bufferViews"][a["bufferView"]]
        kind, wide = np.dtype(self.TYPES[a["componentType"]]), self.WIDE[a["type"]]
        at = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        step = v.get("byteStride", kind.itemsize * wide)
        rows = np.frombuffer(self.body, np.uint8, count=step * (a["count"] - 1) + kind.itemsize * wide, offset=at)
        rows = np.lib.stride_tricks.as_strided(rows, (a["count"], kind.itemsize * wide), (step, 1))
        r = np.ascontiguousarray(rows).view(kind).reshape(a["count"], wide)
        if a.get("normalized"):
            r = r / np.iinfo(kind).max
        return r

    def materials(self, i):
        return [self.head["materials"][p["material"]]["name"] for p in self.head["meshes"][i]["primitives"]]

    def mesh(
        self, i, where, only=None
    ):  # place, normal, picture, color, triangles, kind and layer of each corner. where: material -> its picture
        parts, n = [], 0
        for p in self.head["meshes"][i]["primitives"]:
            if only and self.head["materials"][p["material"]]["name"] != only:
                continue
            a = p["attributes"]
            v = self.read(a["POSITION"])
            c = self.read(a["COLOR_0"]) if "COLOR_0" in a else np.ones((len(v), 4))
            if c.shape[1] == 3:
                c = np.concatenate([c, np.ones((len(c), 1))], 1)
            f = self.read(p["indices"]).reshape(-1, 3).astype(np.int64)
            layer, kind, at, size = where(self.head["materials"][p["material"]]["name"])
            u = old_glass(v, f) if kind == GLASS else self.read(a["TEXCOORD_0"]) * size + at
            parts.append((v, self.read(a["NORMAL"]), u, c, f + n, np.full(len(v), kind), np.full(len(v), layer)))
            n += len(v)
        return [np.concatenate(q) for q in zip(*parts)]


def softened(
    v, f, a
):  # the baked darkness of stones whose faces share no corners: the same at the same place, and a little of what lies beside it
    own = np.unique(np.round(v, 4), axis=0, return_inverse=True)[1].ravel()
    many = np.bincount(own)
    a = np.bincount(own, a) / many
    e = np.concatenate([own[f][:, [0, 1]], own[f][:, [1, 2]], own[f][:, [2, 0]]])
    for _ in range(2):
        a = (a + np.bincount(e[:, 0], a[e[:, 1]], len(a)) / np.maximum(np.bincount(e[:, 0], minlength=len(a)), 1)) / 2
    return a[own]


class Shape:
    """a mesh in one of the files of a set"""

    def __init__(self, model, i, scale=1.0):
        self.model, self.i, self.scale = model, i, scale
        self.maps = None  # where its pictures lie, if not in its own set

    def mesh(self, where, only=None):
        v, *rest = self.model.mesh(self.i, where, only)
        return [v * self.scale, *rest]

    @property
    def materials(self):
        return self.model.materials(self.i)


def cut(a, z):  # the same mesh, but no triangle goes through the plane at this z. And which corners lie behind it
    v, n, u, c, f, kind, layer = a
    side = v[:, 2] > z
    s = side[f].sum(1)
    out = [f[(s == 0) | (s == 3)]]
    more, count = [], len(v)
    for t in f[(s == 1) | (s == 2)]:
        k = next(k for k in range(3) if side[t[k]] != side[t[k - 1]] and side[t[k]] != side[t[k - 2]])
        p, q, r = t[k], t[(k + 1) % 3], t[(k + 2) % 3]  # p is alone on its side
        for e in (q, r):
            w = (z - v[p, 2]) / (v[e, 2] - v[p, 2])
            for own in (p, e):  # twice: one for each side
                more.append([own, *(x[p] * (1 - w) + x[e] * w for x in (v, n, u, c))])
        a0, b0, a1, b1 = range(count, count + 4)
        count += 4
        out.append(np.array([[p, a0, a1], [b0, q, r], [b0, r, b1]]))
    if not more:
        return a, ~side
    own = np.array([m[0] for m in more])
    v, n, u, c = (np.concatenate([x, np.array([m[i] for m in more])]) for i, x in ((1, v), (2, n), (3, u), (4, c)))
    n = n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    return [v, n, u, c, np.concatenate(out), np.r_[kind, kind[own]], np.r_[layer, layer[own]]], ~side[np.r_[np.arange(len(side)), own]]


class Pictures:
    """which picture lies where. Places are never given to another one: what is in the game already stays as it is"""

    def __init__(self, folder):
        self.folder = folder
        self.file = OUT / "list.json"
        self.known = json.loads(self.file.read_text()) if self.file.exists() else {"sets": [], "shared": [], "own": {}}
        self.used = {}
        self.hot = {}  # picture -> where embers lie on it, and how hot they are

    def find(self, maps, material):  # layer, kind, corner and size of the picture there
        stem, _, end = material.rpartition("_")
        name, kind = (stem, KIND[end]) if stem and end in KIND else (material, PLAIN)
        if (maps / f"{material}_base.png").exists():  # a picture of its own for this kind
            name = material
        if material in HORNS:
            kind = HORN
        if kind == SOD:  # the turf of the houses, so that no edge shows where a small roof runs into the great one
            return LAYER["sod"], kind, np.zeros(2), np.ones(2) / SIZE["sod"]
        if kind == GLASS:
            return LAYER["odds"], kind, np.zeros(2), np.ones(2)
        if (maps / f"{name}_base.png").exists():
            x, y, w, h, sheet = self.own(maps, name)
            return SHEET + sheet, kind, np.array([x, y]) / WIDE, np.array([w, h]) / WIDE
        assert (self.folder / "shared" / name / "base.png").exists(), f"{material}: neither a picture of the set nor a shared surface"
        if name not in self.known["shared"]:
            self.known["shared"].append(name)
        if name not in self.used:
            self.used[name] = pictures(lambda k: self.folder / "shared" / name / f"{k}.png", name)
            assert self.used[name] == (1024, 1024), f"{name}: a shared surface is 1024 x 1024"
        return FIRST + self.known["shared"].index(name), kind, np.zeros(2), np.ones(2)

    def own(self, maps, name):
        if name not in self.used:
            self.used[name] = pictures(lambda k: maps / f"{name}_{k}.png", name, self.hot.get(name))
        w, h = self.used[name]
        was = self.known["own"].get(name)
        if not was or was[2:4] != [w, h]:
            self.known["own"].pop(name, None)
            self.known["own"][name] = self.free(w, h)
        return self.known["own"][name]

    def free(self, w, h):
        assert w in (1024, WIDE) and h in (1024, WIDE), f"a picture of {w} x {h} fits on no sheet: 1024 or 2048"
        for sheet in range(40):
            for y in range(0, WIDE - h + 1, 1024):
                for x in range(0, WIDE - w + 1, 1024):
                    if not any(
                        q[4] == sheet and x < q[0] + q[2] and q[0] < x + w and y < q[1] + q[3] and q[1] < y + h
                        for q in self.known["own"].values()
                    ):
                        return [x, y, w, h, sheet]
        raise SystemExit("too many pictures")


NEW = {}  # files that take the place of the old ones at the end


def pictures(file, name, hot=None):
    def get(k):
        im = Image.open(file(k)) if k != "height" or file(k).exists() else Image.new("L", Image.open(file("base")).size, 128)
        return im if im.width >= 1024 else im.resize((1024, 1024), Image.LANCZOS)  # coals: small lumps on a small picture

    if name.endswith("_glow") and file("glow").exists():  # a picture of its own only for embers: how hot each lump gets
        heat = np.asarray(get("glow").convert("RGB")).max(2) / 255.0
        hot = [np.ones(heat.shape, bool), heat]
    base = np.asarray(get("base").convert("RGB")) / 255.0
    linear = np.where(base <= 0.04045, base / 12.92, ((base + 0.055) / 1.055) ** 2.4)
    orm = np.asarray(get("orm").convert("RGB")) / 255.0
    normal = np.asarray(get("normal").convert("RGB")) / 255.0
    h = np.asarray(get("height")).astype(float)
    h = (h if h.ndim == 2 else h[..., 0]) / (65535.0 if h.max() > 255 else 255.0)
    assert base.shape == orm.shape == normal.shape and base.shape[:2] == h.shape, f"{name}: its pictures differ in size"
    shine = np.clip(orm[..., 2] * 0.6 * (1 - 0.5 * orm[..., 1]) + 0.5 * (1 - orm[..., 1]) ** 2, 0, 1)
    eight = lambda *a: Image.fromarray((np.clip(np.dstack(a), 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA")
    press.FROM.mkdir(parents=True, exist_ok=True)
    alpha = np.clip(orm[..., 0], 0.2, 1)  # how open
    if get("base").mode == "RGBA":  # or where there is something at all
        alpha = np.asarray(get("base"))[..., 3] / 255.0
    if hot is not None:  # or how hot
        alpha = np.where(hot[0], hot[1], alpha)
    eight(np.sqrt(linear), alpha).save(press.FROM / f"{name}_base.png")
    eight(normal[..., :2], h, shine).save(press.FROM / f"{name}_relief.png")
    return base.shape[1], base.shape[0]


def short(a, bits):  # rounded, so that it packs well
    return (np.round(np.asarray(a, float) * 2**bits) / 2**bits).astype("<f4")


def box(q, low):
    x0, x1, y0, y1, z0, z1 = q
    if low and -0.3 < y0 < 0.1 < y1:
        y1 = max(y1, 0.45)  # or a walker climbs it like a step
    return [[x, y, z] for x in (x0, x1) for y in (y0, y1) for z in (z0, z1)]


def bring(folder, name, only=()):
    final = folder / name / "final"
    OUT.mkdir(parents=True, exist_ok=True)
    pics = Pictures(folder)
    if name not in pics.known["sets"]:
        pics.known["sets"].append(name)
    facts = json.loads((final / "pieces.json").read_text())
    facts = facts["pieces"] if isinstance(facts, dict) and isinstance(facts.get("pieces"), list) else facts
    facts = (
        {q["name"]: q for q in facts} if isinstance(facts, list) else {n: {**q, "name": n} for n, q in facts.items() if isinstance(q, dict)}
    )
    for q in facts.values():
        if isinstance(q.get("stands_on"), list):  # what may stand on a table is no body one bumps into
            q["stands_on"] = "table" if "table" in q["stands_on"] else q["stands_on"][0]
        if "contents" in q:  # a bowl: empty as itself, NAME~soup, NAME~drink with a dye
            q["states"] = {
                p[0].rpartition("_")[2].replace("fill", "drink"): [o.removeprefix(q["name"] + "_") for o in p]
                for p in q["contents"].values()
                if p
            }
            q["empty"] = 1
        q["stands_on"] = re.split(r"[;,]", q.get("stands_on") or "")[0].replace("carpenters_bench", "table")
    all_nodes = {}  # name of a node -> its place and its shape, from all files of the set
    for f in sorted(final.glob("*.glb")):
        for n, (at, shape) in Model(f).nodes.items():
            all_nodes[n] = (at, shape)
    blob, table = bytearray(), {}
    inside = not any(w in name for w in OUTSIDE)

    def put(a):  # one lump: all streams of a surface, packed
        raw = b"".join(np.ascontiguousarray(q).tobytes() for q in a)
        z = zlib.compress(raw, 9)
        at = len(blob)
        blob.extend(z)
        return [at, len(z), len(raw), len(a[0]), len(a[5]) // 3 * 3]

    def lights(q):  # state -> the flames of its candles
        w = q.get("light")
        return {k: x for k, x in w.items() if x} if isinstance(w, dict) else {"": w} if isinstance(w, list) and w else {}

    left = set()
    nodes = {}  # piece -> part ("" is the piece itself) -> level -> (place, mesh)
    stems = {}  # the same for every node by its own name: loose parts, and pieces that lie on others
    for n, (at, mesh) in all_nodes.items():
        stem, level = re.fullmatch(r"(.+)_(\d)", n).groups()
        stems.setdefault(stem, {})[int(level)] = (at, mesh)
        owner = stem if stem in facts else max((f for f in facts if stem.startswith(f + "_")), key=len, default=None)
        if owner is None or only and owner not in only or stem[len(owner) + 1 :] in HIDDEN.get(owner, ()):
            left.add(stem)
            continue
        said = re.search(r"(?:^|: |; )at \[([^\]]+)\]", (facts[owner].get("parts") or {}).get(stem, "") if stem != owner else "")
        if said and not np.any(at):  # some makers leave a part at 0 and write its place down
            at = np.array([float(x) for x in said[1].split(",")])
        if owner in SCALE:
            at, mesh = at * SCALE[owner], Shape(mesh.model, mesh.i, SCALE[owner])
        nodes.setdefault(owner, {}).setdefault(stem[len(owner) + 1 :], {})[int(level)] = (at, mesh)
    for n, by in SCALE.items():
        if n in facts and n in nodes:
            q = facts[n]
            q["solid"] = [(np.array(b, float) * by).tolist() for b in q.get("solid", [])]
            for u in q.get("use", []):
                u.update({k: [x * by for x in u[k]] for k in ("stand", "hands", "at") if k in u})
            for m in q.get("moves", []):
                m.update({k: [x * by for x in m[k]] for k in ("to",) if k in m})
            q["size"] = [round(x * by, 3) for x in q["size"]]
    for n, q in facts.items():  # embers: how hot they are lies in a picture of its own
        for levels in nodes.get(n, {}).values():
            for at, shape in levels.values():
                for m in {m for m in shape.materials if m.endswith("_glow") and not (final / "maps" / f"{m}_base.png").exists()}:
                    glow = np.asarray(Image.open(final / "maps" / f"{m}.png").convert("L")) / 255.0
                    had = pics.hot.setdefault(m[:-5], [np.zeros(glow.shape, bool), glow])
                    im = Image.fromarray(had[0].astype(np.uint8) * 255)
                    _, _, u, _, f, *_ = shape.mesh(lambda _: (0, 0, 0, 1), m)
                    for t in u[f] * glow.shape[::-1]:
                        ImageDraw.Draw(im).polygon([tuple(x) for x in t], fill=255, outline=255, width=3)
                    had[0] = np.asarray(im) > 0

    panes = {}  # front -> square metres of glass in its leaves
    for n in facts:
        for p, levels in nodes.get(n, {}).items():
            v, *_, f, kind, _ = levels[min(levels)][1].mesh(lambda m: (0, KIND.get(m.rpartition("_")[2], PLAIN), 0, 1))
            g = v[f[(kind[f] == GLASS).all(1)]]
            if n.startswith("door_") and len(g):
                panes[n] = panes.get(n, 0) + float(np.linalg.norm(np.cross(g[:, 1] - g[:, 0], g[:, 2] - g[:, 0]), axis=1).sum()) / 4
    shut = {}  # front -> z of the outer face of its shut leaves, at the foot
    for n, q in facts.items():
        if n in nodes and n.startswith("door_") and q.get("stands_on") == "wall":
            here = []
            for p in (m["part"] for m in q.get("moves", []) if m["part"] in nodes[n] and abs(m.get("angle", 0)) >= 15):
                at, mesh = nodes[n][p][0]
                v = mesh.mesh(lambda m: (0, 0, 0, 1))[0] + at
                here.append((v[:, 1].min(), v[v[:, 1] < v[:, 1].min() + 0.03, 2].max()))
            if here:
                shut[n] = float(min(here)[1]) + 0.002

    looked = {}

    def within(owner):  # a dormer: which of its faces one sees from the loft. From points in it to each face, past all that stands between
        if owner not in looked:
            block = []
            for levels in nodes[owner].values():
                at, mesh = levels[1]
                if GRASS not in mesh.materials:
                    v, _, _, _, f, *_ = mesh.mesh(lambda m: (0, 0, 0, 1))
                    block.append((v + at)[f])
            looked[owner] = np.concatenate(block)
        t = looked[owner]
        a, e1, e2 = t[:, 0], t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]
        eyes = np.array(
            [
                (x, y, z)
                for x, y, z in (
                    (0, 2.0, 3.3),
                    (0.45, 1.75, 3.35),
                    (-0.45, 1.75, 3.35),
                    (0, 1.2, 2.6),
                    (0.5, 0.8, 3.0),
                    (-0.5, 0.8, 3.0),
                    (0, 2.2, 2.7),
                    (0, 0.6, 1.6),
                )
            ]
        )

        def seen(c, n):  # middle and normal of faces
            r = np.zeros(len(c), bool)
            for o in eyes:
                for i in range(0, len(c), 400):
                    q = np.arange(i, min(i + 400, len(c)))
                    d = o - c[q]
                    q = q[((d * n[q]).sum(1) > 0) & ~r[q]]
                    if not len(q):
                        continue
                    d = o - c[q]
                    p = c[q] + 0.004 * n[q]
                    h = np.cross(d[:, None], e2[None])
                    det = (h * e1[None]).sum(2)
                    det = np.where(np.abs(det) < 1e-12, 1e-12, det)
                    s = p[:, None] - a[None]
                    u = (s * h).sum(2) / det
                    k = np.cross(s, e1[None])
                    v = (d[:, None] * k).sum(2) / det
                    w = (e2[None] * k).sum(2) / det
                    r[q] = ~((u > 0) & (v > 0) & (u + v < 1) & (w > 0.02) & (w < 1)).any(1)
            return r

        return seen

    shapes = {}  # node -> its lumps: what lies in several places is stored once

    def lumps(owner, part):  # per level three groups: shell, rooms, panes
        key = part[1:] if part.startswith("@") else (owner, part)
        if key not in shapes:
            shapes[key] = shaped(owner, part)
        return shapes[key]

    def shaped(owner, part):
        out, points = [], None
        mine = nodes[owner][part]
        flames = [] if part.startswith("@") else np.array([f[:3] for f in lights(facts[owner]).get(part, [])]).reshape(-1, 3)
        for l in (0, 1, 2):
            if l not in mine and (inside and l == 2 or not mine):
                out.append([None, None, None])
                continue
            at, mesh = mine[l if l in mine else max(k for k in mine if k < l or k == min(mine))]
            if GRASS in mesh.materials:
                out.append([None, None, None])
                continue
            v, n, u, c, f, kind, layer = mesh.mesh(lambda m: pics.find(mesh.maps or final / "maps", m))
            if mesh.maps is None and name in PALER:
                c[:, 3] = (PALER[name] + (1 - PALER[name]) * softened(v, f, c[:, 3])) ** (
                    1 / 0.62
                )  # house.gdshader takes it to the power of 0.62
            if points is None:
                points = v
            for o in flames:  # the end of a candle, warm of its own flame. Its weight stands behind the point of the kind
                near = lambda x: (np.hypot(x[:, 0] - o[0], x[:, 2] - o[2]) < 0.026) & (x[:, 1] < o[1] + 0.02)
                if not (near(v + at) & (np.abs((v + at)[:, 1] - o[1]) < 0.05)).any():
                    continue
                (v, n, u, c, k, f), _ = cut_along(
                    (v, n, u, c, np.stack([kind, layer], 1).astype(float), f), (v + at)[:, 1] - (o[1] - 0.045)
                )
                kind, layer = np.round(k).T
                w = np.clip(((v + at)[:, 1] - (o[1] - 0.045)) / 0.035, 0, 1) * near(v + at)
                mine_ = np.zeros(len(v), bool)
                mine_[f[((w[f] > 0).any(1)) & near(v[f].mean(1) + at)]] = True
                kind = np.where(mine_, WAX + 0.25 * w, kind)
            stands = facts[owner].get("stands_on") if not inside else ""
            if stands == "roof" and l < 2:  # a chimney goes through the roof
                (v, n, u, c, k, f), over = cut_along(
                    (v, n, u, c, np.stack([kind, layer], 1).astype(float), f), v[:, 1] + np.abs(v[:, 2]) - SHAFT
                )
                kind, layer = np.round(k).T
            wall = stands == "wall"
            own = at if wall else 0
            indoor = np.full(len(v), inside)
            if wall and l < 2:
                back = 0.03
                if part == "" and owner in shut:  # sill and posts up to the outer face of the shut leaf see no sky
                    back = shut[owner]
                    (v, n, u, c, f, kind, layer), indoor = cut((v, n, u, c, f, kind, layer), back - own[2])
                    oak = FIRST + pics.known["shared"].index("oak-worn")
                    more = batten(back + 0.004, oak, np.median(c[layer == oak], 0))
                    more[0] = more[0] - own
                    f = np.concatenate([f, more.pop(4) + len(v)])
                    v, n, u, c, kind, layer = (np.concatenate(q) for q in zip((v, n, u, c, kind, layer), more))
                    indoor = np.r_[indoor, np.zeros(len(more[0]), bool)]
                w = v + own
                indoor = (indoor > 0 if back != 0.03 else w[:, 2] < 0.03) | (n[:, 2] < -0.5) & (w[:, 2] < 0.23)
                if part and owner in shut:  # of a leaf only the outer face is outdoors
                    indoor |= (w[:, 2] < shut[owner] - 0.014) & (n[:, 2] < 0.35)
                if owner in shut:
                    kind = np.where((indoor > 0) & (kind == PLAIN), SHUT, kind)
            if owner.startswith("inner_"):
                indoor[:] = True
            if owner.startswith("porch_"):
                indoor[:] = False
            if stands == "roof" and l < 2:
                indoor = ~over
            if stands == "great roof" and l < 2:
                flat = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
                flat = flat / np.maximum(np.linalg.norm(flat, axis=1, keepdims=True), 1e-12)
                room = within(owner)(v[f].mean(1) + at, flat)
                f = np.where(room[:, None], f + len(v), f)  # a corner that belongs to both sides stands twice
                indoor = np.repeat([False, True], len(v))
                v, n, u, c, kind, layer = (np.concatenate([x, x]) for x in (v, n, u, c, kind, layer))
            back_ = f[(kind[f] == CUT).all(1)]
            f = np.concatenate([f, back_[:, ::-1]])  # leaves and locks of wool are seen from both sides
            k = np.stack([layer, kind + INDOORS * indoor], 1)
            color = np.concatenate([np.sqrt(np.clip(c[:, :3], 0, 1)), np.clip(c[:, 3:], 0, 1)], 1)
            color = (color * 255 + 0.5).astype(np.uint8)
            room = indoor[f].all(1)
            pane = (kind[f] == GLASS).all(1)
            groups = []
            for i, which in enumerate((~room & ~pane, room & ~pane, pane)):
                g = f[which]
                if not len(g):
                    groups.append(None)
                    continue
                if part not in SLIDE:  # the three shapes of a curtain have to keep the same corners
                    g = lighter.lighter(v, n, u, k, color, g, (lighter.THINGS if inside or i == 1 else lighter.OUTSIDE)[l], not inside)
                used, i = np.unique(g, return_inverse=True)
                i = i.reshape(-1, 3)[:, ::-1]  # the engine wants them clockwise
                groups.append(
                    put(
                        [
                            short(v[used], 13),
                            short(n[used], 8),
                            short(u[used], 13),
                            k[used].astype("<f4"),
                            color[used],
                            i.astype("<i4").ravel(),
                        ]
                    )
                )
            out.append(groups)
        return out, points

    for n, q in facts.items():
        if n not in nodes and isinstance(q.get("places"), list) and (not only or n in only):
            nodes[n] = {}  # nothing but loose parts: a few turnips
        if n not in nodes:
            continue
        moves = {m["part"]: m for m in q.get("moves", [])}
        states = dict(q.get("states", {}))
        alive = {}  # what of it moves by itself -> its place
        if n in WATER:
            x, y, z, r = WATER[n]
            pot = Model(folder / "hearth-and-kitchen" / "final" / "hearth-and-kitchen.glb").nodes
            at, shape = pot["chainpot_water_0"]
            pics.used.setdefault(
                "hearth-and-kitchen", tuple(pics.known["own"]["hearth-and-kitchen"][2:4])
            )  # its picture is in the game already
            wide = np.ptp(shape.mesh(lambda _: (0, 0, 0, 1))[0][:, 0]) / 2
            stems[n + "_wet"] = {
                l: (np.zeros(3), Shape(pot[f"chainpot_water_{l}"][1].model, pot[f"chainpot_water_{l}"][1].i, r / wide)) for l in (0, 1, 2)
            }
            for _, wet in stems[n + "_wet"].values():
                wet.maps = folder / "hearth-and-kitchen" / "final" / "maps"
            nodes[n]["@" + n + "_wet"] = stems[n + "_wet"]
        laid = {}  # state (None: always) -> [node, place, turned about x, y, z]
        for s, rows in {None: q.get("places") if isinstance(q.get("places"), list) else [], **PLACES.get(n, {}), **states}.items():
            for r in rows if rows and isinstance(rows[0], dict) else []:
                if "basis" in r:
                    turn = Rotation.from_matrix(np.array(r["basis"]).T)
                elif "turn_order" in r:  # first about z, then about y
                    turn = Rotation.from_euler("YXZ", np.array(r["turn"])[[1, 0, 2]], degrees=True)
                else:
                    turn = Rotation.from_euler("YXZ", np.array(r["turn"], float)[[1, 0, 2]], degrees=True)
                o = r.get("piece") or r["part"]
                if o in LIVE:
                    alive[o] = np.array(r["at"], float)
                    nodes[n]["@" + o] = stems[o]
                    left.discard(o)
                    continue
                nodes[n]["@" + o] = stems[o]
                left.discard(o)
                laid.setdefault(s, []).append(("@" + o, [*np.round(r["at"], 4).tolist(), *np.round(turn.as_euler("XYZ"), 4).tolist()]))
        if n in WATER:
            laid.setdefault(None, []).append(("@" + n + "_wet", [*WATER[n][:3], 0, 0, 0]))
        states = {s: [] if p and isinstance(p[0], dict) else p for s, p in states.items()}
        empty = q.get("empty") or any(isinstance(p, list) and p and isinstance(p[0], dict) for p in q.get("states", {}).values())
        gone_too = set()
        slides = (
            SLIDE if all(k in states and k in nodes[n] for k in SLIDE) else ()
        )  # a curtain: one cloth in three shapes, point for point the same
        if slides:
            states = {}
        special = {p for s in states.values() for p in s}
        parts, low, outline = {}, [], {}
        for p in nodes[n]:
            level, points = lumps(n, p)
            if p.startswith("@") or points is None:
                parts[p] = (np.zeros(3), level)
                continue
            if slides and p in SLIDE:
                parts[p] = (nodes[n][p][0][0], level)
                outline[p] = points + nodes[n][p][0][0]
                continue
            parts[p] = (nodes[n][p][0][0], level)
            outline[p] = [c for k in range(3) for c in (float(points[:, k].min()), float(points[:, k].max()))]
            if p not in special:
                low.append(points + nodes[n][p][0][0])
            elif p in states[next(iter(states))] and all(k in special for k in nodes[n] if not k.startswith("@")):
                low.append(points + nodes[n][p][0][0])
        low = np.concatenate(low or [np.array(box(b, False)) for b in q["solid"]])
        turns = {p for p, m in moves.items() if p in parts and 15 <= abs(m.get("angle", 0)) < 300 and not p.startswith("hook")}
        leaves = [p for p in parts if p in turns]
        in_wall = q.get("stands_on") == "wall" and n.startswith("door_")
        bodies = q.get("solid_parts") or {}

        def path(p, move):  # where a part lies, as itself or as it is when moved: [x, y, z, turned about x, y, z]
            m, at = moves.get(p), np.array(parts[p][0], float)
            if m and p.startswith("hook"):  # what holds an open shutter stays as it holds it
                return [*at.round(4).tolist(), *(round(float(np.radians(m["angle"])) * (m["axis"] == a), 4) for a in "xyz")]
            if m and "shut" in m:
                return [*at.round(4).tolist(), *(round(float(np.radians(m["shut"])) * (m["axis"] == a), 4) for a in "xyz")]
            if not (move and m):
                return [*at.round(4).tolist(), 0, 0, 0]
            if "to" not in m:
                return [*at.round(4).tolist(), 0, 0, 0]
            return [*np.round(np.array(m["to"], float), 4).tolist(), *np.round(np.radians(m.get("turn", [0, 0, 0])), 4).tolist()]

        def put_together(which, move, at=None, loose=()):  # levels: for each group a list of [lump, where]
            out = []
            for l in (0, 1, 2):
                groups = []
                for g in (0, 1, 2):
                    here = []
                    for p in which:
                        e = parts[p][1][l][g]
                        if e:
                            w = path(p, move)
                            if at is not None:
                                w[:3] = (np.array(w[:3]) - at).round(4).tolist()
                            here.append([*e, *w])
                    here += [[*parts[p][1][l][g], *w] for p, w in loose if parts[p][1][l][g]]
                    groups.append(here or None)
                out.append(groups)
            return out

        flat = low[:, 1].max() < 0.06
        solid = (
            []
            if q.get("stands_on") == "table" or flat
            else [box(s, not in_wall) if isinstance(s[0], (int, float)) else s for s in q.get("solid", [])]
        )
        if n in RAMP:
            w = RAMP[n]
            solid = [[[x, y, z] for x in (-w, w) for y, z in ((0.0, 0.2), (0.0, 0.80), (-0.62, 2.04), (-1.4, 2.04), (-1.4, 0.2))]]
        e = {"solid": [np.round(s, 3).reshape(-1).tolist() for s in solid], "set": name}
        solid_ = e["solid"]
        e["use"] = [
            {
                "do": u["does"],
                "at": [round(float(x), 3) for x in u.get("at") or u.get("seat") or u["hands"]],
                "look": float(u.get("face", 180)),
                "stand": [round(float(u["stand"][0]), 3), 0, round(float(u["stand"][1]), 3)],
                "hands": [round(float(x), 3) for x in u.get("hands") or u["seat"]],
            }
            for u in q.get("use", [])
            if "stand" in u and not n.startswith(("window_", "shutter_"))  # these open from wherever one reaches them
        ]
        foot = low[low[:, 1] < 0.22]
        if len(foot) and not flat and q.get("stands_on") in ("floor", "ground"):
            e["shade"] = np.round([*np.percentile(foot[:, 0], [1, 99]), *np.percentile(foot[:, 2], [1, 99])], 3).tolist()
        if q.get("flames"):
            e["flames"] = FLAMES.get(n, q["flames"])
        if not inside:
            e["foot"] = np.round([low[:, 0].min(), low[:, 0].max(), low[:, 2].min(), low[:, 2].max()], 2).tolist()
        if q.get("glow") and q.get("stands_on") == "ground":  # a fire outside lights the ground before it
            e["lamp"] = q["glow"]["light"]["at"]
        for key in ("dye", "what", "made_of", "craft", "variant_of", "trades", "stands_on", "size"):
            if q.get(key) and not (key == "dye" and isinstance(q[key], dict)):  # what may be dyed is undyed until a plan says a color
                e[key] = q[key]
        hang = []
        for m in q.get("moves", []):
            p = m["part"]
            if m.get("angle") == 360 or "rolls" in m:  # a wheel goes round and round, a cradle rolls to and fro
                at = parts[p][0]
                table[f"{n}+{p or 'body'}"] = {
                    "levels": put_together([p] if p else list(parts), False, at),
                    "solid": [],
                    "set": name,
                    "leaf": 1,
                }
                table[f"{n}+{p or 'body'}"]["solid"] = [np.round(box(outline[p], False), 3).reshape(-1).tolist()]
                how = (
                    {"rolls": m["rolls"], "swing": round(float(np.radians(m["angle"])), 4)}
                    if "rolls" in m
                    else {"spins": 1, "swing": 6.2832}
                )
                hang.append({"leaf": f"{n}+{p or 'body'}", "at": np.round(at, 4).tolist(), "axis": m["axis"], **how})
                spun = list(parts) if not p else [p]
                moves = {k: x for k, x in moves.items() if k not in spun}
                gone_too |= set(spun)
        for p in leaves:
            at = parts[p][0]
            with_ = [p, *(o for o in parts if moves.get(o, {}).get("parent") == p)]
            leaf = f"{n}+{p}"
            table[leaf] = {
                "levels": put_together(with_, False, at),
                "solid": [
                    np.round(box(b, False) if isinstance(b[0], (int, float)) else b, 3).reshape(-1).tolist()
                    for b in bodies.get(p, [outline[p]])
                ],
                "set": name,
                "leaf": 1,
            }
            hang.append(
                {
                    "leaf": leaf,
                    "at": np.round(at, 4).tolist(),
                    "swing": round(float(np.radians(moves[p]["angle"])), 4),
                    "axis": moves[p]["axis"],
                    **({"rest": 1} if n.startswith("shutter_") else {"pane": 1} if n.startswith(("window_", "dormer_")) else {}),
                }
            )
        for o, at in alive.items():
            points = lumps(n, "@" + o)[1]
            size = [c for k in range(3) for c in (float(points[:, k].min()), float(points[:, k].max()))]
            table[f"{n}+{o}"] = {
                "levels": put_together(["@" + o], False),
                "solid": [np.round(box(size, False), 3).reshape(-1).tolist()] if LIVE[o]["pumps"] != "heat" else [],
                "set": name,
                "leaf": 1,
            }
            hang.append({"leaf": f"{n}+{o}", "at": at.round(4).tolist(), **LIVE[o]})
        if slides:
            same = {tuple(tuple(tuple(g[3:]) if g else None for g in level) for level in parts[p][1]) for p in SLIDE}
            assert len(same) == 1, f"{n}: the three shapes of its curtain have not the same points"
            leaf = f"{n}+curtain"
            faces = lambda x: np.round([c for k in range(3) for c in (float(x[:, k].min()), float(x[:, k].max()))], 3).tolist()
            open_ = outline["gathered"]
            halves = [open_[open_[:, 0] < 0], open_[open_[:, 0] >= 0]]  # one curtain on each side, or one alone
            halves = [open_] if min(map(len, halves)) == 0 or np.ptp(open_[:, 0]) < 0.8 else halves
            table[leaf] = {
                "levels": put_together(["drawn"], False),
                "shapes": [put_together([p], False) for p in ("half", "gathered")],
                "solid": [],
                "set": name,
                "leaf": 1,
                "cover": faces(outline["drawn"]),
                "beside": [faces(x) for x in halves],
            }
            hang.append({"leaf": leaf, "at": [0, 0, 0], "swing": 0, "axis": "y", "slide": 1, "rest": 1})
        if hang:
            e["hang"] = hang
        if n in SKY:
            e["light"] = {
                "at": [0, round(sum(WINDOW[2:]) / 2, 2), 0.0],
                "area": round(SKY[n] * 2 * WINDOW[1] * (WINDOW[3] - WINDOW[2]), 2),
                "to": [0, 0, -1],
            }
        if n in DORMER:
            e["light"] = DORMER[n]
        if n in RAMP:
            e.update(STEPS)
        if n.startswith("porch_"):
            e.update(PORCH)
        grass = [nodes[n][p] for p in nodes[n] if any(GRASS in x.materials for _, x in nodes[n][p].values())]
        if grass:
            e["blades"] = []
            for l in (0, 1, 2):
                at, mesh = grass[0][l]
                if GRASS not in mesh.materials:
                    e["blades"].append(None)
                    continue
                v, m, u, c, f, *_ = mesh.mesh(lambda _: (0, 0, 0, 1))
                e["blades"].append(
                    put(
                        [
                            short(v + at, 13),
                            short(m, 8),
                            short(u, 13),
                            short(c[:, 0], 13),
                            np.zeros(0, "<i4"),
                            f[:, ::-1].astype("<i4").ravel(),
                        ]
                    )
                )
        if in_wall:
            e.update(DOOR)
            if n in shut:
                e["made_of"] = {**e["made_of"], "oak board": e["made_of"].get("oak board", 0) + 1}  # the batten
            if n in panes:
                e["light"] = {**DOOR["light"], "pane": round(panes[n], 3)}
        gone = gone_too | {p for p in parts if slides and p in SLIDE or p in leaves or moves.get(p, {}).get("parent") in leaves}
        for s in [None, *states]:
            if s is None and states and not empty:
                continue
            which = [p for p in parts if p not in gone and not p.startswith("@") and (p not in special or p in (states.get(s) or []))]
            loose = laid.get(None, []) + (laid.get(s, []) if s else [])
            e = {**e}
            others = {}  # what lies there is made of something, too
            for p, _ in loose:
                for m, k in facts.get(p[1:], {}).get("made_of", {}).items():
                    others[m] = others.get(m, 0) + k
            for m, k in q.get("yarn", {}).items() if isinstance(q.get("yarn"), dict) else []:
                if s and list(q["yarn"]).index(m) <= list(q["yarn"]).index(s):
                    others["wool yarn"] = others.get("wool yarn", 0) + int(k.split()[0])
            if others:
                base = q["made_of"]
                e["made_of"] = {m: base.get(m, 0) + others.get(m, 0) for m in {**base, **others}}
            if isinstance(q.get("light"), dict):  # a candle burns down
                e["flames"] = FLAMES.get(n, [[*f[:3], 0.16] for f in q["light"].get(s, [])])
            e["solid"] = solid_ + [
                np.round(box(b, True), 3).reshape(-1).tolist()
                for p, w in loose
                if not any(w) and p[1:] in facts
                for b in facts[p[1:]].get("solid", [])
            ]
            for move in (False, True) if any("to" in m for p, m in moves.items() if p in parts and p not in gone) else (False,):
                table[n + (f"~{s}" if s else "") + ("~open" if move else "")] = {**e, "levels": put_together(which, move, loose=loose)}
    text = json.dumps(
        {"pieces": {n: q for n, q in table.items() if "leaf" not in q}, "leaves": {n: q for n, q in table.items() if "leaf" in q}},
        separators=(",", ":"),
        sort_keys=True,
    )
    NEW[f"{name}.bin"] = lambda p: p.write_bytes(bytes(blob))
    NEW[f"{name}.json"] = lambda p: p.write_text(text)
    NEW["list.json"] = lambda p: p.write_text(json.dumps(pics.known, indent=1))
    swap(OUT, NEW)
    NEW.clear()
    print(f"{name}: {' '.join(table)}; {len(blob) // 1024} KB; pictures: {' '.join(pics.used)}")
    print(f"    left out: {' '.join(sorted(left)) or 'nothing'}")


if __name__ == "__main__":
    folder = Path(sys.argv[1])
    for s in sys.argv[2:] or sorted(p.parent.parent.name for p in folder.glob("*/final/pieces.json")):
        s, _, which = s.partition(":")
        bring(folder, s, set(which.split(",")) if which else ())
    press.press()
