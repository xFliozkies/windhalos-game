"""The layers of wood on a fresh cut: one surface, `oak-rings`, with two pictures in it. Above: the stump of the lone tree, painted to its own outline. Below: a round slice for limbs, logs and poles.
uv run --no-project --with numpy --with scipy --with pillow tools/craft/rings.py SHARED      SHARED: models/shared of the workshop
SHARED/oak-rings/source holds what Gemini painted (stump, stump_height, slice; the height of the slice and both roughnesses are worked out here) and outline.png, outline.json: the cut seen from above, a square of 2 x half metres around centre (x, z of the tree, before it is turned).
Writes base.png, normal.png, orm.png of 2048 there; ../goods/pack.py brings them into the game. The places below stand in game/craft/timber.gd too."""

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates

SKIN = "oak-rings"
N = 2048
METRE = 728.0  # points of the picture for one metre of the stump
MIDDLE = (1024.0, 744.0)  # where the middle of the outline lies
SLICE, ROUND = (300.0, 1768.0), 262.0  # the round slice: middle, how far to its bark


def disc(x, y, turn=0.0):  # x, y: -1 to 1 across the slice -> places in the picture
    c, s = np.cos(turn), np.sin(turn)
    return np.stack([(SLICE[0] + (x * c - y * s) * ROUND) / N, (SLICE[1] + (x * s + y * c) * ROUND) / N], -1)


def ends(v, n):  # a finished log with its long way along x: the slice, drawn to the outline of each of its ends -> places in the picture
    out = np.zeros((len(v), 2))
    for side in (-1, 1):
        k = n[:, 0] * side > 0
        q = v[k][:, [2, 1]]
        q = q - (q.min(0) + q.max(0)) / 2
        a, far = np.arctan2(q[:, 1], q[:, 0]), np.hypot(q[:, 0], q[:, 1])
        most = np.array([far[np.abs(np.angle(np.exp(1j * (a - b)))) < 0.22].max() for b in np.linspace(-np.pi, np.pi, 49)])
        rim = np.maximum(np.interp(a, np.linspace(-np.pi, np.pi, 49), most), 1e-6)
        out[k] = disc(np.cos(a) * far / rim, np.sin(a) * far / rim, side * 0.9)
    return out


def read(path, mode):
    a = np.asarray(Image.open(path).convert(mode)).astype(np.float32) / 255
    return a if a.ndim == 3 else a[..., None]


def closed(
    a, inside
):  # what lies outside takes the color of the nearest bark: so nothing foreign shows at the rim, however small the picture is drawn
    i = distance_transform_edt(~inside, return_distances=False, return_indices=True)
    return a[i[0], i[1]]


def taken(a, x, y):
    return np.stack([map_coordinates(a[..., k], [y, x], order=3 if a.shape[2] == 3 else 1, mode="nearest") for k in range(a.shape[2])], -1)


def painted(folder, name):  # color and height beside each other, and where the wood is
    base = read(folder / f"{name}.jpg", "RGB")
    empty = np.median(np.concatenate([base[:8].reshape(-1, 3), base[-8:].reshape(-1, 3)]), 0)
    inside = gaussian_filter(np.abs(base - empty).max(-1), 1.0) > 0.07
    inside = distance_transform_edt(inside) > 2.0
    told = folder / f"{name}_height.jpg"
    high = read(told if told.exists() else folder / f"{name}.jpg", "L")  # no height painted: dark is low, right for cracks and pores
    a = closed(np.concatenate([base, high], -1), inside)
    wide = gaussian_filter(a[..., 3], 6)
    if told.exists():  # the height has more cracks than the color: they are dark
        a[..., :3] *= 1 - 0.65 * np.clip((wide - a[..., 3] - 0.12) / 0.15, 0, 1)[..., None]
    a[..., 3] -= gaussian_filter(a[..., 3], 12)  # the layers and cracks, not the color of the wood
    return a, inside


def main(shared):
    folder = shared / SKIN
    told = json.loads((folder / "source/outline.json").read_text())
    yy, xx = np.mgrid[0:N, 0:N].astype(np.float32)
    a, _ = painted(folder / "source", "stump")
    # the order showed the outline cut out and enlarged (told["ref"])
    ref = told["ref"]
    each = 1024 / (2 * told["half"])  # points of outline.png for one metre
    x = ((xx - MIDDLE[0]) / METRE * each + 512 - ref["box"][0]) * ref["scale"] + ref["x"]
    y = ((yy - MIDDLE[1]) / METRE * each + 512 - ref["box"][1]) * ref["scale"] + ref["y"]
    all_ = taken(a, x, y)
    b, inside = painted(folder / "source", "slice")
    at = np.argwhere(inside)
    low, top = at.min(0), at.max(0)
    mid, far = (low + top) / 2, (top - low).mean() / 2
    x = (xx - SLICE[0]) / ROUND * far + mid[1]
    y = (yy - SLICE[1]) / ROUND * far + mid[0]
    below = yy > SLICE[1] - ROUND - 12
    all_[below] = taken(b, x, y)[below]
    base, high = all_[..., :3], all_[..., 3]
    d = np.random.default_rng(5)
    pores = gaussian_filter(d.standard_normal((N, N)), 0.8)  # the painting ends at 3 mm; open pores are finer
    pores /= pores.std()
    base = np.clip(base * (1 + 0.035 * pores[..., None]), 0, 1)
    h = gaussian_filter(high, 0.9) * 5.0 + 0.10 * pores
    gx, gy = np.gradient(h, axis=1), np.gradient(h, axis=0)
    n = np.stack([-gx, gy, np.ones_like(h)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    rough = np.clip(0.80 - 0.5 * high + 0.02 * pores, 0.6, 0.97)  # dry wood; cracks and pores swallow the light
    save = lambda p, name: Image.fromarray((np.clip(p, 0, 1) * 255 + 0.5).astype("u1")).save(folder / name)
    save(base, "base.png")
    save(n * 0.5 + 0.5, "normal.png")
    save(np.stack([np.ones_like(h), rough, np.zeros_like(h)], -1), "orm.png")
    sun = np.array([-0.55, 0.45, 0.70])
    lit = np.clip(n @ (sun / np.linalg.norm(sun)), 0, 1)[..., None] * 1.05 + 0.25
    look = np.clip(base**2.2 * lit, 0, 1) ** (1 / 2.2)
    Image.fromarray((look * 255).astype("u1")).resize((1024, 1024), Image.LANCZOS).save(folder / "look.jpg", quality=90)
    print(f"{SKIN}: middle of the outline {told['centre']}, slope of the relief {np.hypot(gx, gy).mean():.3f}")


if __name__ == "__main__":
    main(Path(sys.argv[1]).resolve())
