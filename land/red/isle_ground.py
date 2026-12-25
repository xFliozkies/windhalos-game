"""The ground of the island (inside.py): heights, colors and light, one point per metre. sculpt.py has cut the rock and said where the earth lies on it.
All numbers count from the middle of the red land. The game puts the island into a space of its own, see ISLE in game/main.gd."""

import json
import time

import numpy as np
from scipy import ndimage, spatial

import inside as I
import plain
import village
from ground import SUN, bands, more, picture
from noise import grad, smooth, spline
from where import OUT

N = 2048
FINE = dict(x=-768.0, z=-1792.0, s=1.0, nx=N, nz=N)
# through the crack, over the tongue of land and up the mountain
PATH = np.concatenate([I.WAY_IN[I.WAY_IN[:, 1] > -574], spline([(9, -574), (16, -610), (60, -650), I.UP[0, :2]], 1.0), I.UP[:, :2]])
Z_END = -453.0  # the last metre of the tongue of land
VOID = -400.0  # height where there is nothing


if __name__ == "__main__":
    t0 = time.time()
    m = dict(np.load(OUT / "isle.npz"))
    m["bare"] = np.maximum(m["rocky"], smooth(0.1, 0.6, m["roof"] - m["earth"]) * (m["roof"] - m["earth"] < 3.0))
    m["bare"] = np.maximum(m["bare"], smooth(6.0, 3.5, m["rim"]))
    n = int(Z_END - I.Z0)  # only so many rows: nearer to us lies the crack, in the land outside
    m = {k: v[:n] for k, v in m.items()}
    x, z = np.meshgrid(I.X0 + np.arange(I.NX, dtype=float), I.Z0 + np.arange(n, dtype=float))
    points = np.stack([x.ravel(), z.ravel()], 1)
    d = I._way_in.query(points, distance_upper_bound=40)[0].reshape(x.shape)
    d = np.where(np.isfinite(d), d, 40)
    floor = 1 - smooth(11, 15, d)  # the crack: the same earth in both spaces, so that nobody notices the change
    k = smooth(-480, -458, z) * floor
    earth = m["earth"] * (1 - k) + (I.FLOOR + 0.35 * grad(x / 9, z / 9, 53) + 0.05 * d) * k
    land = (m["rim"] > 3.4) | (d < 9) & (z > -520)
    h = np.where(land, earth, VOID).astype(np.float32)
    gz, gx = np.gradient(ndimage.gaussian_filter(earth, 0.7))
    middle = spatial.cKDTree(PATH).query(points, distance_upper_bound=30, workers=-1)[0].reshape(x.shape)
    path = np.minimum(np.where(np.isfinite(middle), middle, 99) / 2.6, 99)  # a broad way: many have gone up here
    from_heart = np.hypot(x - I.MOUNT[0], z - I.MOUNT[1])
    curve = ndimage.gaussian_filter(h, 6) - ndimage.gaussian_filter(h, 22)

    def color(x, z, gx, gz, path, curve, away, bare):
        change = lambda isle: isle - 0.22 * (1 - smooth(240, 420, away)) - 0.8 * bare - 1.6 * village.trodden(x, z)  # noqa: E731
        return plain.colors(x, z, gx, gz, path, curve, True, change, away)

    def whole(a, rest):  # into the map, which is larger than the island
        out = np.full((N, N) + a.shape[2:], rest, np.float32)
        j, i = int(I.Z0 - FINE["z"]), int(I.X0 - FINE["x"])
        out[j : j + n, i : i + I.NX] = a
        return out

    height = whole(h, VOID)
    for name in ("height", "solid"):
        height.tofile(OUT / f"fine_{name}.f32")
    picture(whole(bands(color, x, z, gx, gz, path, curve, from_heart, m["bare"]), 0), "fine_grows.png")
    far = np.full(x.shape, 9.0, np.float32)  # no water anywhere near
    much = bands(more, x, z, h, path, far)
    much[..., 2] = 0  # nothing flowers here
    picture(whole(much, 0), "fine_more.png")
    k = 1 / np.sqrt(1 + gx * gx + gz * gz)
    lit = 1 - smooth(0.36, 0.44, m["down"])
    picture(whole(np.stack([0.5 - 0.5 * gx * k, 0.5 - 0.5 * gz * k, lit, m["sky"]], -1), 0.5), "fine_light.png")
    picture(whole(np.stack([m["rise"], m["down"]], -1), 0), "fine_sun.png")
    json.dump(
        dict(
            fine=FINE,
            sun=SUN.tolist(),
            storm=[*I.MOUNT, I.TOP],
            isle=dict(x=I.X0, z=I.Z0, nx=I.NX // 4, nz=I.NZ // 4, s=4.0, middle=I.ISLE, low=I.BASE),
            places=I.PLACES,
            low=I.FLOOR,
            fog=I.FOG,
            path=PATH.round(2).tolist(),
        ),
        open(OUT / "place.json", "w"),
    )
    print("the ground of the island, %.1f s" % (time.time() - t0))
