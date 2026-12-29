"""The pack "Windhalos Expedition v2" -> things of the kit of Remembrance (game/assets/remembrance). The same input gives the same files.

uv run --no-project -p 3.12 --with numpy==2.1.3,pillow==11.0.0,matplotlib==3.9.2,mapbox-earcut==1.0.2 python -I tools/expedition.py PACK

PACK: the unpacked folder with expedition/models and expedition/textures. It is only read as data, nothing of it is run.
What happens to it:
- All that does not move by itself becomes one mesh, with one surface for each material. What moves is a part of its own, at the point round which it turns (PARTS).
- Its materials become surfaces of the kit (MADE), so that they share pictures, shader and lamps. UV are laid anew, as many metres to a picture as in the kit.
- What lies (book, gloves, compass) lies flat: up is y, the upper edge is north, -z. Everything else stands with its front to +z.
- Only the two paintings are pictures of their own, 1024 x 1024. The shard is cut into 4 x 4: each piece but the last carries its number, as Egypt wrote it.
- Of the guide only clasp, pins and its measure are the pack's. Hood, cape, mantle, sleeves, hands and boots are laid anew with round folds (robe()): the pack has them with flat faces.
- The three pieces of the tablet get one drawing together, in the surface Ink, that the game shows when all three are whole.
It also corrects Coordinate_Tablet.gltf of the kit, where 147 W stood instead of 847 W."""

import base64
import json
import math
import struct
import sys
from io import BytesIO
from pathlib import Path

import mapbox_earcut
import numpy as np
from matplotlib.textpath import TextPath
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent.parent / "game/assets/remembrance"
# the surfaces as the kit has them: color, metal, rough, pictures to the metre. New ones share the pictures of another: SAME in kit.gd
SURFACES = {
    "Limestone": ([1, 1, 1], 1, 1, 0.67),
    "Sandstone": ([0.80, 0.66, 0.53], 1, 1, 0.67),
    "Blue": ([0.619607843, 0.289, 0.56], 1, 1, 1.67),
    "Turquoise": ([1, 1, 1], 1, 1, 1.67),
    "Gold": ([0.79, 0.422, 0.118], 0.83, 0.32, 1.0),
    "Mirror": ([0.86, 0.82, 0.69], 0.93, 0.14, 1.0),
    "Jet": ([0.02, 0.018, 0.022], 0, 0.5, 1.0),
    "Walnut": ([0.42, 0.46, 0.5], 1, 1, 0.82),
    "Leather": ([1, 1, 1], 1, 1, 1.6),
    "Papyrus": ([1, 1, 1], 1, 1, 2.05),
    "Indigo": ([1, 1, 1], 1, 1, 1.2),
    "Ink": ([0.22, 0.22, 0.25], 1, 1, 1.6),
    "Night": ([0.05, 0.085, 0.27], 1, 1, 1.6),
    "Crimson": ([0.62, 0.09, 0.06], 1, 1, 1.6),
    "Village": ([1, 1, 1], 0, 0.7, 0),
    "Shard": ([1, 1, 1], 0, 0.7, 0),
}
MADE = {
    "sandstone": "Limestone",
    "stone": "Sandstone",
    "sand": "Limestone",
    "blue": "Blue",
    "jade": "Turquoise",
    "gold": "Gold",
    "mirror": "Mirror",
    "black": "Jet",
    "walnut": "Walnut",
    "trunk": "Walnut",
    "umber": "Leather",
    "red": "Leather",
    "parchment": "Papyrus",
    "cloak": "Night",
    "hem": "Indigo",
    "village": "Village",
    "shard": "Shard",
}
LIES = np.array([[1, 0, 0, 0], [0, 0, 1, 0], [0, -1, 0, 0], [0, 0, 0, 1]], float)
MARK = 0.031  # how high the pieces of the tablet are with their marks
FACE = 0.0215  # and without


def tiles(wide: int) -> dict:
    """Stone and art of a tile are one part. Number 1 is at the top left, as in slides.gd; in the pack they begin with 0."""
    out = {}
    for i in range(wide * wide - 1):
        at = ((i % wide + 0.5) / wide - 0.5, 0.5 - (i // wide + 0.5) / wide, 0.055)
        out[f"Tile_{i + 1:02}"] = (lambda name, c, i=i: name.startswith(f"Tile_{i:02}"), at)
    return out


# name: file in the pack, how it is turned, parts {name: (which pieces of the pack: name and middle -> yes or no, the point it turns round)}, other surfaces.
# The parts are asked in this order; what nobody takes is the Body. Middle and point count after the turning
PARTS = {
    "Ancient_Book_Open": (
        "BookOpen",
        LIES,
        {"Left": (lambda n, c: c[0] < -0.05, (0, 0, 0)), "Right": (lambda n, c: c[0] > 0.05, (0, 0, 0))},
        {},
    ),
    "Ancient_Book_Closed": ("BookClosed", LIES, {"Cover": (lambda n, c: c[1] > 0.034, (-0.108, 0.034, 0))}, {}),
    "Readers_Gloves": ("ReadersGloves", LIES, {}, {"blue": "Night"}),
    "Book_Pedestal": ("BookPedestal", None, {}, {}),
    "Fragment_Left": ("Fragment1", None, {"Body": (lambda n, c: True, (0, 0.2, 0))}, {"stone": "Limestone"}),
    "Fragment_Center": ("Fragment2", None, {"Body": (lambda n, c: True, (0, 0.0, 0))}, {"stone": "Limestone"}),
    "Fragment_Right": ("Fragment3", None, {"Body": (lambda n, c: True, (0, -0.2, 0))}, {"stone": "Limestone"}),
    "Assembly_Pedestal": ("AssemblyPedestal", None, {}, {}),
    "Shadow_Guide": (
        "ShadowGuide",
        None,
        {
            "Hood": (lambda n, c: n.startswith("Hood"), (0, 1.34, 0)),
            "SleeveL": (lambda n, c: n == "SleeveL", (-0.17, 1.24, 0)),
            "SleeveR": (lambda n, c: n == "SleeveR", (0.17, 1.24, 0)),
            "BootL": (lambda n, c: n == "BootL", (-0.146, 0.19, 0)),
            "BootR": (lambda n, c: n == "BootR", (0.146, 0.19, 0)),
            "Mantle": (lambda n, c: True, (0, 1.28, 0)),
        },
        {},
    ),
    "Solar_Mirror": (
        "SolarMirror",
        None,
        {
            "Collar": (lambda n, c: n in ("detail.016", "detail.017", "detail.018", "disc.002", "disc.003"), (0, 1.04, 0)),
            "Reflector": (lambda n, c: c[1] > 1.15, (0, 1.66, 0)),
        },
        {},
    ),
    "Solar_Receiver": ("SolarReceiver", None, {}, {}),
    "Pilgrim_Sundial": ("Sundial", None, {}, {}),
    "Sanctuary_Door": (
        "SanctuaryDoor",
        None,
        {"LeafL": (lambda n, c: c[0] < -0.3, (-0.83, 0, 0)), "LeafR": (lambda n, c: c[0] > 0.3, (0.83, 0, 0))},
        {},
    ),
    "Door_Tiles_Village": ("DoorPuzzle_village", None, tiles(3), {"stone": "Limestone"}),
    "Door_Tiles_Shard": ("DoorPuzzle_shard", None, tiles(4), {"stone": "Limestone"}),
    "Church_Mural_Village": ("ChurchMural_village", None, {}, {}),
    "Church_Mural_Shard": ("ChurchMural_shard", None, {}, {}),
    "Cairn": ("Cairn", None, {}, {}),
    "Ruined_Arch": ("RuinedArch", None, {}, {}),
    "Trail_Banner": ("TrailBanner", None, {"Cloth": (lambda n, c: n.endswith("/red"), (0, 1.07, 0))}, {"red": "Crimson"}),
    "Travellers_Compass": (
        "Compass",
        LIES,
        {"Needle": (lambda n, c: n in ("North", "South", "disc.002"), (0, 0.047, 0))},
        {"red": "Crimson"},
    ),
}


def fail(what: str) -> None:
    sys.exit(f"expedition: {what}")


# ---- reading
def numbers(g: dict, raw: bytes, i: int) -> np.ndarray:
    a = g["accessors"][i]
    v = g["bufferViews"][a["bufferView"]]
    kind = {5121: "<u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}[a["componentType"]]
    wide = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[a["type"]]
    if v.get("byteStride", 0) not in (0, wide * int(kind[2])):
        fail("a file with mixed rows, this script cannot read it")
    return np.frombuffer(raw, kind, a["count"] * wide, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, wide)


def local(n: dict) -> np.ndarray:
    x, y, z, w = n.get("rotation", (0, 0, 0, 1))
    m = np.eye(4)
    m[:3, :3] = [
        [1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
        [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
        [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)],
    ]
    m[:3, :3] = m[:3, :3] @ np.diag(n.get("scale", (1, 1, 1)))
    m[:3, 3] = n.get("translation", (0, 0, 0))
    return m


def pieces(path: Path, turned) -> list[dict]:
    """All surfaces of a model, where they stand: name, made, points, normals, uv, faces."""
    data = path.read_bytes()
    if data[:4] != b"glTF":
        fail(f"{path.name} is no GLB")
    long = struct.unpack("<I", data[12:16])[0]
    g = json.loads(data[20 : 20 + long])
    raw = data[28 + long :]
    out = []

    def walk(i: int, above: np.ndarray) -> None:
        n = g["nodes"][i]
        if "matrix" in n:
            fail(f"{path.name}: a node with a matrix")
        m = above @ local(n)
        for p in g["meshes"][n["mesh"]]["primitives"] if "mesh" in n else []:
            at = numbers(g, raw, p["attributes"]["POSITION"]) @ m[:3, :3].T + m[:3, 3]
            to = numbers(g, raw, p["attributes"]["NORMAL"]) @ np.linalg.inv(m[:3, :3])
            made = g["materials"][p["material"]]["name"]
            out.append(
                {
                    "name": n["name"] + (f"/{made}" if len(g["meshes"][n["mesh"]]["primitives"]) > 1 else ""),
                    "made": made,
                    "at": at,
                    "to": to / np.linalg.norm(to, axis=1, keepdims=True),
                    "uv": numbers(g, raw, p["attributes"]["TEXCOORD_0"]).astype(float),
                    "faces": numbers(g, raw, p["indices"]).reshape(-1, 3).astype(int),
                }
            )
        for c in n.get("children", []):
            walk(c, m)

    for i in g["scenes"][g.get("scene", 0)]["nodes"]:
        walk(i, np.eye(4) if turned is None else turned)
    return out


# ---- shapes
def laid(p: dict, made: str) -> dict:
    """UV anew: each face from the side it looks to, in metres. The grain of wood runs along the piece."""
    if SURFACES[made][3] == 0:  # a painting keeps its own, half a point away from the edge, where the other side would shine through
        return {**p, "uv": np.clip(p["uv"], 0.5 / 1024, 1 - 0.5 / 1024)}
    a = p["at"][p["faces"]]
    side = np.abs(np.cross(a[:, 1] - a[:, 0], a[:, 2] - a[:, 0])).round(9).argmax(axis=1)
    at = a.reshape(-1, 3)
    side = np.repeat(side, 3)
    u = np.where(side == 0, at[:, 2], at[:, 0])
    v = np.where(side == 1, at[:, 2], -at[:, 1])
    if made == "Walnut" and np.ptp(p["at"], axis=0).argmax() == 1:
        u, v = np.where(side == 1, u, v), np.where(side == 1, v, u)
    return {
        **p,
        "at": at,
        "to": p["to"][p["faces"]].reshape(-1, 3),
        "uv": np.stack([u, v], axis=1) * SURFACES[made][3],
        "faces": np.arange(len(at)).reshape(-1, 3),
    }


def finer(p: dict) -> dict:
    """Each face in four: cloth that the wind takes needs points to bend at."""
    f = p["faces"]
    new = {}
    for k in ("at", "to", "uv"):
        c = p[k][f]
        half = [(c[:, 0] + c[:, 1]) / 2, (c[:, 1] + c[:, 2]) / 2, (c[:, 2] + c[:, 0]) / 2]
        four = [(c[:, 0], half[0], half[2]), (half[0], c[:, 1], half[1]), (half[2], half[1], c[:, 2]), tuple(half)]
        new[k] = np.stack([x for t in four for x in t], axis=1).reshape(-1, c.shape[2])
    return {**p, **new, "faces": np.arange(len(new["at"])).reshape(-1, 3)}


def raised(rings: list[np.ndarray], low: float, high: float) -> dict:
    """A flat shape with holes as a low relief: its face and its edges, like the letters of the kit. The first ring is the outer one."""
    flat = np.concatenate(rings)
    ends = np.cumsum([len(r) for r in rings]).astype(np.uint32)
    faces = mapbox_earcut.triangulate_float64(flat, ends).reshape(-1, 3).astype(int)
    a = flat[faces]
    turn = (a[:, 1, 0] - a[:, 0, 0]) * (a[:, 2, 1] - a[:, 0, 1]) - (a[:, 1, 1] - a[:, 0, 1]) * (a[:, 2, 0] - a[:, 0, 0]) < 0
    faces[turn] = faces[turn][:, ::-1]
    at = [np.column_stack([flat, np.full(len(flat), high)])]
    to = [np.tile([0.0, 0.0, 1.0], (len(flat), 1))]
    all_ = [faces]
    n = len(flat)
    for k, r in enumerate(rings):
        x, y = r.T
        area = (x * np.roll(y, -1) - np.roll(x, -1) * y).sum()
        if (area > 0) != (k == 0):  # outside against the clock, holes with it: the stroke always lies on the left
            r = r[::-1]
        for p, q in zip(r, np.roll(r, -1, axis=0)):
            d = (q - p) / max(np.linalg.norm(q - p), 1e-9)
            at.append(np.array([[*p, low], [*q, low], [*q, high], [*p, high]]))
            to.append(np.tile([d[1], -d[0], 0.0], (4, 1)))
            all_.append(np.array([[n, n + 1, n + 2], [n, n + 2, n + 3]]))
            n += 4
    at = np.concatenate(at)
    return {"name": "", "made": "Ink", "at": at, "to": np.concatenate(to), "uv": at[:, :2], "faces": np.concatenate(all_)}


def letters(text: str, box: tuple) -> list[list[np.ndarray]]:
    """The outlines of a word in the letters of the kit (DejaVu Serif), fitted into x, y to x, y. Each letter: outer ring first, then its holes."""
    rings = [
        np.array(p[:-1] if np.allclose(p[0], p[-1]) else p, float) for p in TextPath((0, 0), text, size=100, prop=face()).to_polygons()
    ]
    every = np.concatenate(rings)
    low, high = every.min(0), every.max(0)
    rings = [(r - low) / (high - low) * (np.array(box[2:]) - box[:2]) + box[:2] for r in rings]
    rings.sort(key=lambda r: -np.prod(np.ptp(r, axis=0)))
    out = []
    for r in rings:
        mid = (r.min(0) + r.max(0)) / 2
        home = next((o for o in out if (o[0].min(0) < mid).all() and (mid < o[0].max(0)).all()), None)
        if home is None:
            out.append([r])
        else:
            home.append(r)
    return out


def face():
    from matplotlib import font_manager, get_data_path

    return font_manager.FontProperties(fname=str(Path(get_data_path()) / "fonts/ttf/DejaVuSerif.ttf"))


def inside(p, ring) -> bool:
    yes = False
    for (x0, y0), (x1, y1) in zip(ring, ring[1:] + ring[:1]):
        if (y0 > p[1]) != (y1 > p[1]) and p[0] < (x1 - x0) * (p[1] - y0) / (y1 - y0) + x0:
            yes = not yes
    return yes


def drawing() -> list[dict]:
    """What the three pieces show together: the great arch, a high sun in it, and a staff whose short shadow lies between two cuts. No number: it is a riddle."""
    lines = []

    def bow(x, y, rx, ry, start, end, many):
        return [(x + rx * math.cos(a), y + ry * math.sin(a)) for a in np.linspace(math.radians(start), math.radians(end), many)]

    def stroke(x0, y0, x1, y1):
        return [(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t) for t in np.linspace(0, 1, 24)]

    lines.append(bow(0, -0.20, 0.215, 0.475, 0, 180, 90))
    lines.append(bow(0, -0.20, 0.172, 0.400, 0, 180, 80))
    lines.append(bow(0, 0.118, 0.028, 0.028, 0, 360, 40))
    for i in range(8):
        a = math.radians(i * 45)
        lines.append([(math.cos(a) * r, 0.118 + math.sin(a) * r) for r in np.linspace(0.038, 0.056 if i % 2 else 0.064, 5)])
    lines.append([(x, -0.150 + 0.004 * math.sin(x * 40)) for x in np.linspace(-0.255, 0.255, 80)])
    for k in (-1, 1):  # the staff is as thick as two strokes, and so is its shadow
        lines.append(stroke(k * 0.0035, -0.150, k * 0.0025, 0.030))
        lines.append(stroke(k * 0.0035, -0.150, 0.006 + k * 0.0045, -0.192))
        lines.append(stroke(k * 0.040, -0.160, k * 0.092, -0.236))  # a cut on either side
    out = []
    for line in lines:
        p = np.array(line)
        d = np.gradient(p, axis=0)
        d /= np.linalg.norm(d, axis=1, keepdims=True)
        side = np.stack([-d[:, 1], d[:, 0]], axis=1) * 0.0036
        for i in range(len(p) - 1):
            out.append(
                raised([np.array([p[i] - side[i], p[i + 1] - side[i + 1], p[i + 1] + side[i + 1], p[i] + side[i]])], FACE, FACE + 0.003)
            )
    return out


def tablet(name: str, all_: list[dict]) -> list[dict]:
    """The pack marks its pieces with one, two and three squares in the middle. They move to the left edge and make room for the drawing."""
    stone = next(p for p in all_ if p["made"] == "stone")
    front = stone["at"][stone["at"][:, 2] > FACE][:, :2]
    ring = {
        "Fragment_Left": [(-0.27, 0.33), (-0.27, 0.04), (-0.035, 0.152), (0.09, 0.08), (0.27, 0.175), (0.27, 0.33)],
        "Fragment_Center": [
            (-0.27, 0.04),
            (-0.27, -0.149),
            (-0.14, -0.063),
            (0.04, -0.165),
            (0.27, -0.073),
            (0.27, 0.175),
            (0.09, 0.08),
            (-0.035, 0.152),
        ],
        "Fragment_Right": [(-0.27, -0.149), (-0.27, -0.33), (0.27, -0.33), (0.27, -0.073), (0.04, -0.165), (-0.14, -0.063)],
    }[name]
    if any(np.abs(front - q).sum(axis=1).min() > 0.002 for q in np.array(ring)):
        fail(f"{name}: its edge is not where it was, the drawing would not fit")
    marks = next(p for p in all_ if p["made"] == "blue")
    where = {
        "Fragment_Left": [(-0.243, 0.303)],
        "Fragment_Center": [(-0.246, 0.012), (-0.246, -0.030)],
        "Fragment_Right": [(-0.243, -0.303), (-0.200, -0.303), (-0.157, -0.303)],
    }[name]
    order = np.argsort(marks["at"][:, 0], kind="stable")
    each = len(order) // len(where)
    at = marks["at"].copy()
    for i, w in enumerate(where):
        own = order[i * each : (i + 1) * each]
        mid = (at[own, :2].min(0) + at[own, :2].max(0)) / 2
        at[own, :2] = (at[own, :2] - mid) * 0.5 + w
        at[own, 2] = np.where(at[own, 2] > 0.026, 0.026, at[own, 2])
    marks["at"] = at
    return all_ + [d for d in drawing() if inside(d["at"][:, :2].mean(0), ring)]


# ---- the guide
def skin(name: str, made: str, at: np.ndarray) -> dict:
    """A net of points, rows by columns, closed round its columns: smooth normals that look outwards, UV in metres."""
    ahead, down = np.roll(at, -1, 1) - np.roll(at, 1, 1), np.gradient(at, axis=0)
    to = np.cross(down, ahead)
    to /= np.maximum(np.linalg.norm(to, axis=2, keepdims=True), 1e-9)
    if (to * (at - at.mean(1, keepdims=True))).sum() < 0:
        to = -to
    rows, wide = at.shape[:2]
    at, to = (np.concatenate([a, a[:, :1]], 1) for a in (at, to))
    u = np.linspace(0, 1, wide + 1) * np.linalg.norm(np.diff(at, axis=1), axis=2).sum(1).max()
    v = np.r_[0, np.cumsum(np.linalg.norm(np.diff(at, axis=0), axis=2).mean(1))]
    uv = np.stack(np.meshgrid(u, v), -1) * SURFACES[made][3]
    i = np.arange((rows - 1) * (wide + 1)).reshape(rows - 1, wide + 1)[:, :-1].ravel()
    faces = np.concatenate([np.stack([i, i + 1, i + wide + 1], 1), np.stack([i + 1, i + wide + 2, i + wide + 1], 1)])
    at, to, uv = at.reshape(-1, 3), to.reshape(-1, 3), uv.reshape(-1, 2)
    a = at[faces]
    wrong = (np.cross(a[:, 1] - a[:, 0], a[:, 2] - a[:, 0]) * to[faces].mean(1)).sum(1) < 0
    faces[wrong] = faces[wrong][:, ::-1]
    return {"name": name, "made": made, "at": at, "to": to, "uv": uv, "faces": faces}


def along(rows: int, table: list) -> np.ndarray:
    """Values between those of a table, evenly from its first row to its last, without corners."""
    q = np.array(table, float)
    t = np.linspace(0, len(q) - 1, rows)
    i = np.clip(t.astype(int), 0, len(q) - 2)
    f = (t - i)[:, None]
    m = np.gradient(q, axis=0)
    return (2 * f**3 - 3 * f**2 + 1) * q[i] + (f**3 - 2 * f**2 + f) * m[i] + (3 * f**2 - 2 * f**3) * q[i + 1] + (f**3 - f**2) * m[i + 1]


def ball(name: str, made: str, at, half, tip=(0, 0, 0), wide=10, rows=7) -> dict:
    """An egg. tip: which way its long axis (y) leans."""
    a, b = np.linspace(0, 2 * np.pi, wide, endpoint=False), np.linspace(0.02, np.pi - 0.02, rows)[:, None]
    p = np.stack([np.sin(b) * np.cos(a) * half[0], np.cos(b) * half[1] + 0 * a, np.sin(b) * np.sin(a) * half[2]], -1)
    y = np.array([0, 1, 0]) + np.array(tip, float)
    y /= np.linalg.norm(y)
    x = np.cross(y, [0, 0, 1.0])
    x /= np.linalg.norm(x)
    return skin(name, made, p @ np.stack([x, y, np.cross(x, y)]) + np.array(at))


def limb(name: str, made: str, rings: np.ndarray, wide=10) -> dict:
    """A round thing along a bent line: middle of each ring, half as thick across, half as wide along z."""
    q = along(len(rings) * 2 - 1, rings)
    q[:, 3:] = np.maximum(q[:, 3:], 0.0008)
    ahead = np.gradient(q[:, :3], axis=0)
    across = np.cross(ahead, [0, 0, 1.0])
    across /= np.linalg.norm(across, axis=1, keepdims=True)
    along_z = np.cross(across, ahead)
    along_z /= np.linalg.norm(along_z, axis=1, keepdims=True)
    a = np.linspace(0, 2 * np.pi, wide, endpoint=False)[None, :, None]
    return skin(name, made, q[:, None, :3] + np.cos(a) * across[:, None] * q[:, None, 3:4] + np.sin(a) * along_z[:, None] * q[:, None, 4:5])


def robe(pack: list[dict]) -> list[dict]:
    out = [p for p in pack if p["name"] in ("Part.002", "Part.003", "detail")]
    for p in out:  # pins and clasp lie on the new cape
        p["at"] = p["at"] * [0.8, 1, 0.60] + [0, 0.02, 0.058]
    round_ = lambda n: np.linspace(0, 2 * np.pi, n, endpoint=False)  # noqa: E731  0 is the left side, a quarter on the front
    # the mantle: height, half as wide, half as deep, how deep its folds are
    a = round_(52)
    y, x, z, deep = along(20, [(1.46, 0.09, 0.085, 0), (1.39, 0.205, 0.125, 0.004), (1.18, 0.232, 0.160, 0.012), (0.90, 0.255, 0.20, 0.026), (0.60, 0.295, 0.255, 0.040), (0.30, 0.345, 0.315, 0.052), (0.02, 0.385, 0.365, 0.060)]).T[:, :, None]  # fmt: skip
    k = (1.44 - y) / 1.42
    fold = (
        0.55 * np.sin(9 * a + 1.3 * np.sin(2 * a + 0.7) + 0.9 * k)
        + 0.30 * np.sin(14 * a + 2.1 + 1.7 * np.sin(a) - 1.4 * k)
        + 0.15 * np.sin(5 * a + 4.0)
    )
    fold = np.sign(fold) * np.abs(fold) ** np.where(fold < 0, 0.75, 1.15)  # narrow valleys, round backs
    out.append(skin("Mantle", "Night", np.stack([np.cos(a) * (x + deep * fold), y + 0 * a, np.sin(a) * (z + deep * fold)], -1)))
    # the cape over the shoulders, longer before and behind
    a = round_(44)
    y, x, z, deep = along(8, [(1.50, 0.080, 0.080, 0), (1.455, 0.165, 0.110, 0.002), (1.38, 0.250, 0.158, 0.006), (1.26, 0.284, 0.205, 0.012), (1.15, 0.302, 0.240, 0.018)]).T[:, :, None]  # fmt: skip
    k = (1.49 - y) / 0.32
    fold = 0.6 * np.sin(7 * a + 0.6 * np.sin(3 * a)) + 0.4 * np.sin(11 * a + 1.9)
    out.append(
        skin(
            "Cape", "Indigo", np.stack([np.cos(a) * (x + deep * fold), y - 0.07 * k**2 * np.sin(a) ** 4, np.sin(a) * (z + deep * fold)], -1)
        )
    )
    # the hood: rings from the inside of its edge over that to the back. z, middle height, half wide, half high
    a = round_(36)
    z, m, x, h = along(17, [(0.09, 1.640, 0.074, 0.108), (0.150, 1.640, 0.090, 0.134), (0.166, 1.640, 0.101, 0.150), (0.11, 1.640, 0.118, 0.170), (0.03, 1.628, 0.132, 0.186), (-0.05, 1.600, 0.138, 0.190), (-0.125, 1.555, 0.122, 0.165), (-0.185, 1.490, 0.076, 0.105), (-0.215, 1.430, 0.004, 0.006)]).T[:, :, None]  # fmt: skip
    top = np.maximum(np.sin(a), 0)
    k = np.linspace(0, 1, 17)[:, None]
    fall = 0.010 * np.sin(6 * a + 7 * k) * np.sin(np.pi * k)
    lean = 0.028 * top**2 * np.exp(-(((k - 0.22) / 0.2) ** 2))  # its upper edge reaches forward and keeps the face dark
    at = np.stack(
        [
            np.cos(a) * (x + fall) * (1 - 0.16 * top**3),
            m + np.sin(a) * (h + fall) + 0.012 * top**6 * np.sin(np.pi * k),
            z + lean - 0.02 * np.minimum(np.sin(a), 0) ** 2,
        ],
        -1,
    )
    out.append(skin("Hood", "Night", at))
    out.append(ball("Hood.dark", "Jet", (0, 1.625, 0.01), (0.100, 0.148, 0.088), wide=14, rows=8))  # there is no face, only dark
    for side, n in ((-1, "L"), (1, "R")):
        a = round_(18)
        q = along(10, [(0.150, 1.36, 0.00, 0.050, 0.060), (0.215, 1.26, 0.00, 0.072, 0.082), (0.262, 1.10, 0.012, 0.074, 0.088), (0.300, 0.94, 0.045, 0.074, 0.092), (0.322, 0.80, 0.080, 0.076, 0.098)])  # fmt: skip
        k = np.linspace(0, 1, 10)[:, None]
        fold = 0.012 * k * np.sin(5 * a + 1.0) + 0.006 * np.sin(3 * a + 9 * k)
        at = np.stack(
            [
                side * (q[:, :1] + np.cos(a) * (q[:, 3:4] + fold)),
                q[:, 1:2] + 0.03 * k * np.cos(a) - 0.05 * k**3 * np.maximum(-np.sin(a), 0),
                q[:, 2:3] + np.sin(a) * (q[:, 4:5] + fold),
            ],
            -1,
        )
        out.append(skin(f"Sleeve{n}", "Night", at))
        # a hand that hangs: wrist and palm, the finger that points, three that are bent into the palm, the thumb before them. Middle of each ring, half as thick, half as wide
        for rings in (
            [(0.317, 0.835, 0.076, 0.018, 0.025), (0.320, 0.785, 0.082, 0.019, 0.029), (0.323, 0.745, 0.087, 0.018, 0.037), (0.324, 0.712, 0.089, 0.014, 0.037), (0.324, 0.698, 0.089, 0.003, 0.026)],
            [(0.324, 0.735, 0.115, 0.009, 0.010), (0.326, 0.700, 0.117, 0.0098, 0.0098), (0.328, 0.665, 0.119, 0.0086, 0.0086), (0.3285, 0.632, 0.121, 0.0076, 0.0076), (0.328, 0.608, 0.122, 0.0058, 0.0058), (0.3275, 0.602, 0.122, 0.001, 0.001)],
            *(
                [(0.324, 0.725, z, 0.009, 0.0092), (0.327, 0.697, z, 0.0098, 0.0094), (0.322, 0.673 + up, z, 0.0092, 0.0090), (0.303, 0.667 + up, z, 0.0082, 0.0084), (0.294, 0.684 + up, z, 0.0072, 0.0076), (0.296, 0.698 + up, z, 0.001, 0.001)]
                for z, up in ((0.0965, 0.0), (0.0780, 0.003), (0.0605, 0.010))
            ),
            [(0.318, 0.775, 0.104, 0.012, 0.012), (0.309, 0.745, 0.121, 0.0115, 0.0115), (0.302, 0.716, 0.128, 0.0098, 0.0098), (0.299, 0.692, 0.128, 0.0074, 0.0074), (0.299, 0.686, 0.128, 0.001, 0.001)],
        ):  # fmt: skip
            out.append(limb(f"Sleeve{n}", "Jet", np.array(rings) * [side, 1, 1, 1, 1]))
        # the boot, from heel to toe, and its shaft
        a = round_(12)
        q = along(9, [(-0.118, 0.045, 0.004, 0.004), (-0.105, 0.052, 0.040, 0.050), (-0.05, 0.062, 0.046, 0.060), (0.05, 0.050, 0.050, 0.048), (0.14, 0.038, 0.048, 0.037), (0.205, 0.028, 0.034, 0.026), (0.232, 0.022, 0.004, 0.004)])  # fmt: skip
        high = q[:, 1:2] + np.sin(a) * q[:, 3:4]
        out.append(skin(f"Boot{n}", "Jet", np.stack([side * 0.146 + np.cos(a) * q[:, 2:3], np.maximum(high, 0.0), q[:, :1] + 0 * a], -1)))
        q = along(6, [(0.05, 0.045, 0.058), (0.11, 0.045, 0.056), (0.17, 0.046, 0.056), (0.23, 0.050, 0.058)])
        out.append(
            skin(f"Boot{n}", "Jet", np.stack([side * 0.146 + np.cos(a) * q[:, 1:2], q[:, :1] + 0 * a, -0.045 + np.sin(a) * q[:, 2:3]], -1))
        )
    return out


# ---- writing
def write(name: str, parts: dict, order: list[str]) -> tuple[int, int]:
    raw, views, accessors, meshes, nodes, used = b"", [], [], [], [], []

    def store(a: np.ndarray, kind: str, target: int) -> int:
        nonlocal raw
        views.append({"buffer": 0, "byteOffset": len(raw), "byteLength": a.nbytes, "target": target})
        accessors.append({"bufferView": len(views) - 1, "componentType": 5125 if kind == "SCALAR" else 5126, "count": len(a), "type": kind})
        if kind == "VEC3":
            accessors[-1] |= {"min": a.min(0).tolist(), "max": a.max(0).tolist()}
        raw += a.tobytes()
        return len(accessors) - 1

    for part in order:
        point, surfaces = parts[part]
        prims = []
        for made in sorted(surfaces, key=list(SURFACES).index):
            rows, faces, n = [], [], 0
            for p in surfaces[made]:
                rows.append(np.column_stack([p["at"] - point, p["to"], p["uv"]]))
                faces.append(p["faces"] + n)
                n += len(p["at"])
            rows = np.concatenate(rows).round(6) + 0.0
            faces = np.concatenate(faces)
            rows, first, back = np.unique(rows, axis=0, return_index=True, return_inverse=True)
            rank = np.argsort(np.argsort(first))  # in the order they came
            rows = rows[np.argsort(first)].astype("<f4")
            faces = rank[back.ravel()[faces]]
            a = rows[faces][:, :, :3]
            faces = faces[np.linalg.norm(np.cross(a[:, 1] - a[:, 0], a[:, 2] - a[:, 0]), axis=1) > 1e-10]
            if made not in used:
                used.append(made)
            attributes = {
                k: store(rows[:, i:j], t, 34962)
                for k, i, j, t in (("POSITION", 0, 3, "VEC3"), ("NORMAL", 3, 6, "VEC3"), ("TEXCOORD_0", 6, 8, "VEC2"))
            }
            prims.append(
                {"attributes": attributes, "indices": store(faces.astype("<u4").reshape(-1), "SCALAR", 34963), "material": used.index(made)}
            )
        meshes.append({"name": f"{name}__{part}", "primitives": prims})
        nodes.append({"name": part, "mesh": len(meshes) - 1, "translation": list(map(float, point))})
    nodes.append({"name": name, "children": list(range(len(nodes)))})
    g = {
        "asset": {"version": "2.0", "generator": "Windhalos, tools/expedition.py"},
        "scene": 0,
        "scenes": [{"name": name, "nodes": [len(nodes) - 1]}],
        "nodes": nodes,
        "meshes": meshes,
        "materials": [
            {
                "name": m,
                "pbrMetallicRoughness": {
                    "baseColorFactor": [*SURFACES[m][0], 1],
                    "metallicFactor": SURFACES[m][1],
                    "roughnessFactor": SURFACES[m][2],
                },
                "doubleSided": True,
            }
            for m in used
        ],
        "buffers": [{"byteLength": len(raw), "uri": "data:application/octet-stream;base64," + base64.b64encode(raw).decode()}],
        "bufferViews": views,
        "accessors": accessors,
    }
    path = OUT / f"{name}.gltf"
    path.write_bytes(json.dumps(g, separators=(",", ":")).encode())
    return path.stat().st_size, sum(len(m["primitives"]) for m in meshes)


def convert(pack: Path, name: str) -> None:
    file, turned, wanted, other = PARTS[name]
    path = pack / f"expedition/models/{file}.glb"
    all_ = pieces(path, turned)
    many = len(all_)
    if name.startswith("Fragment"):
        all_ = tablet(name, all_)
    if name == "Ancient_Book_Open":  # its two flat pages: the game lays its own there, with what is written on them
        all_ = [p for p in all_ if not p["name"].endswith("Page")]
    if name == "Shadow_Guide":
        all_ = robe(all_)
    low = min(p["at"][:, 1].min() for p in all_)
    if name in ("Ancient_Book_Closed", "Travellers_Compass"):  # they lie on something
        for p in all_:
            p["at"] = p["at"] - [0, low, 0]
    parts = {}
    for p in all_:
        middle = (p["at"].min(0) + p["at"].max(0)) / 2 + ([0, low, 0] if name == "Ancient_Book_Closed" else 0)
        part, point = next(((n, at) for n, (takes, at) in wanted.items() if takes(p["name"], middle)), ("Body", (0, 0, 0)))
        if part == "Cloth":
            p = finer(finer(finer(p)))
        if name in ("Ancient_Book_Closed", "Travellers_Compass") and part != "Body":
            point = np.array(point) - [0, low, 0]
        new = p["made"] in SURFACES  # made here, and its UV with it
        made = p["made"] if new else {**MADE, **other}[p["made"]]
        parts.setdefault(part, (np.array(point, float), {}))[1].setdefault(made, []).append(p if new and made != "Ink" else laid(p, made))
    for n in wanted:
        if n not in parts:
            fail(f"{name}: nothing in the pack belongs to {n}")
    size, draws = write(name, parts, sorted(parts, key=lambda n: (n != "Body", n)))
    print(f"{name:22} {path.stat().st_size:9} -> {size:7} bytes, {many:3} -> {draws:2} draws, {', '.join(sorted(parts))}")


# ---- the paintings
def numeral(n: int, wide: int) -> Image.Image:
    """A heel bone is ten, a stroke is one: cut into a small plate of sandstone."""
    big = wide * 4
    out = Image.new("RGB", (big, big), (204, 161, 105))
    pen = ImageDraw.Draw(out)
    pen.rectangle((0, 0, big - 1, big - 1), outline=(69, 41, 23), width=big // 22)

    def groove(points: list, w: float) -> None:
        for off, broad, color in ((0.02, w, (237, 201, 143)), (0.0, w, (69, 41, 23)), (0.008, w * 0.5, (33, 84, 120))):
            line = [((x + off) * big, (y + off) * big) for x, y in points]
            r = broad * big / 2
            pen.line(line, fill=color, width=round(r * 2), joint="curve")
            for x, y in (line[0], line[-1]):
                pen.ellipse((x - r, y - r, x + r, y + r), fill=color)

    ones = n % 10
    rows = [[], [1], [2], [3], [2, 2], [3, 2], [3, 3], [4, 3], [4, 4], [3, 3, 3]][ones]
    ten = n >= 10
    apart = 0.17 if ten else 0.21
    most = max(rows, default=0)
    middle = 0.5
    if ten:
        r = 0.15 if ones else 0.22
        broad = (most - 1) * apart + 0.17 if ones else 0.0
        x = 0.5 - broad / 2
        middle = x + r + 0.17 + (most - 1) * apart / 2
        bow = [(x + r * math.cos(a), 0.22 + r + r * math.sin(a)) for a in np.linspace(math.pi, 2 * math.pi, 24)]
        groove([(x - r, 0.80), *bow, (x + r, 0.80)], 0.10)
    high = (0.60 - 0.12 * (len(rows) - 1)) / max(len(rows), 1)
    for k, row in enumerate(rows):
        y = 0.20 + k * (high + 0.12)
        for i in range(row):
            x = middle + (i - (row - 1) / 2) * apart
            groove([(x, y), (x, y + high)], 0.085 if ten else 0.10)
    return out.resize((wide, wide), Image.LANCZOS)


def paintings(pack: Path) -> None:
    for name in ("Village", "Shard"):
        i = (
            Image.open(BytesIO((pack / f"expedition/textures/{name.lower()}.png").read_bytes()))
            .convert("RGB")
            .resize((1024, 1024), Image.LANCZOS)
        )
        if name == "Shard":
            for n in range(1, 16):
                i.paste(numeral(n, 72), ((n - 1) % 4 * 256 + 12, (n - 1) // 4 * 256 + 12))
        path = OUT / f"textures/Expedition_{name}_BaseColor.webp"
        i.save(path, quality=88, method=6)
        print(f"{path.name}: {path.stat().st_size} bytes")


# ---- the stone at the altar
def correct() -> None:
    """Its first number was a 1. Where it stood, an 8 is cut in the same letters."""
    path = OUT / "Coordinate_Tablet.gltf"
    g = json.loads(path.read_bytes())
    raw = base64.b64decode(g["buffers"][0]["uri"].split(",")[1])
    parts = {}
    for p in g["meshes"][0]["primitives"]:
        made = g["materials"][p["material"]]["name"]
        SURFACES.setdefault(made, (g["materials"][p["material"]]["pbrMetallicRoughness"]["baseColorFactor"][:3], 1, 1, 1.5))
        got = {
            k: numbers(g, raw, p["attributes"][n]).astype(float) for k, n in (("at", "POSITION"), ("to", "NORMAL"), ("uv", "TEXCOORD_0"))
        }
        faces = numbers(g, raw, p["indices"]).reshape(-1, 3).astype(int)
        if made == "Ink":
            old = (got["at"][:, 0] < -0.0835) & (got["at"][:, 1] > 0.19)
            if not old.any():
                fail("Coordinate_Tablet: the first number is not where it was")
            faces = faces[~old[faces].any(axis=1)]
            eight = letters("8", (-0.1385, 0.2055, -0.0930, 0.2728))[0]
            parts[made] = [{**got, "faces": faces}, laid(raised(eight, 0.0413, 0.0448), "Ink")]
        else:
            parts[made] = [{**got, "faces": faces}]
    for p in parts["Ink"][:1]:  # points of the old number that no face needs any more
        keep, new = np.unique(p["faces"], return_inverse=True)
        p |= {"at": p["at"][keep], "to": p["to"][keep], "uv": p["uv"][keep], "faces": new.reshape(-1, 3)}
    write("Coordinate_Tablet", {"Body": (np.zeros(3), parts)}, ["Body"])


def main() -> None:
    if len(sys.argv) != 2 or not (Path(sys.argv[1]) / "expedition/models").is_dir():
        fail(__doc__)
    pack = Path(sys.argv[1])
    for name in PARTS:
        convert(pack, name)
    paintings(pack)
    correct()


if __name__ == "__main__":
    main()
