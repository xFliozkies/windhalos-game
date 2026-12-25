# /// script
# requires-python = ">=3.12"
# dependencies = ["numpy==2.5.5", "scipy==1.18.1", "pillow==13.0.0", "OpenEXR"]
# ///
"""Makes game/assets/sky/galaxy.webp out of NASA's star map. Only needed when the galaxy shall look different.

uv run tools/galaxy.py milkyway_2020_4k_gal.exr
Source: NASA Scientific Visualization Studio, Deep Star Maps 2020 (svs.gsfc.nasa.gov/4851), the layer without the bright stars, galactic coordinates
"""
import sys
from pathlib import Path
import numpy as np, OpenEXR
from PIL import Image
from scipy import ndimage

a = OpenEXR.File(sys.argv[1]).channels()
a = next(iter(a.values())).pixels if len(a) == 1 else np.stack([a[k].pixels for k in "RGB"], -1)
a = np.nan_to_num(a[..., :3].astype(np.float32)).clip(0)
print("size", a.shape, "median", np.median(a), "99.9 %", np.quantile(a, .999), "max", a.max())
wide = lambda x, s: np.stack([ndimage.gaussian_filter(x[..., k], s, mode=("nearest", "wrap")) for k in range(3)], -1)
a = (a - np.quantile(a, .04)).clip(0)
grain = np.minimum(a, wide(a, 6) * 1.7 + 1e-4)                       # single stars held down: the game draws its own, sharp ones
soft = wide(grain, 1.8); body = wide(grain, 7)
lat = np.abs(np.linspace(90, -90, a.shape[0]))[:, None, None]; far = ((lat - 9) / 16).clip(0, 1); far = far * far * (3 - 2 * far)
cloud = np.zeros_like(far) + far; cloud[1290:1620, 2550:3150] = 0; cloud = ndimage.gaussian_filter(np.broadcast_to(cloud, (*a.shape[:2], 1)), (30, 30, 0))   # the two small neighbour galaxies stay sharp
c = soft + (soft - body) * .35 * (1 - cloud); c = c * (1 - cloud) + wide(grain, 22) * cloud                                      # dust lanes a little clearer
top = np.quantile(c, .9985); c = (c / top).clip(0, None); c = c / (1 + 1.6 * c) * 2.6
l = c @ np.array([.3, .5, .2], np.float32); c = l[..., None] + (c - l[..., None]) * 1.05
v = np.sqrt(c.clip(0, 1)) * 255 + np.random.default_rng(1).uniform(-.5, .5, c.shape)      # stored as a square root, with a little noise against steps in the dark
out = Path(__file__).resolve().parent.parent / "game/assets/sky/galaxy.webp"
Image.fromarray(v.round().clip(0, 255).astype(np.uint8)).save(out, quality=92, method=6)
print(out, out.stat().st_size // 1024, "KB")
