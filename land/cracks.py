"""The cracks in the crust round the shard: game/data/cracks.bin. A few large ones run out from it, fork and end as hairs.

For every point: signed distance to the middle of the next crack, the same without sign, and the direction across it x half its width.
ground.gdshader makes depth from that. Also cracks.json: the places on the large cracks where sparks come out (metres from the shard, how strong).
"""

import json, math
import numpy as np
from pathlib import Path

OUT = Path(__file__).resolve().parent.parent / "game/data"
SPAN, M = 40.0, 1536  # metres across, points across
BIG = 1.75  # how much larger than life
luck = np.random.default_rng(
    2
)  # the layout that looked best in the workshop (vfx-study, bake.py), which drew these numbers for something else first
for _ in range(4):
    luck.standard_normal((512, 512))
lines, mains = [], []  # mains: the points of the large cracks


def crack(p, way, length, wide, level):
    points, half, done, bent = [p], [wide * (0.55 if level == 0 else 1.0)], 0.0, 0.0
    while done < length:
        step = luck.uniform(0.18, 0.75) * (1.0 if level == 0 else 0.7) * BIG  # rock breaks in straight pieces with sudden bends
        bent = float(np.clip(0.30 * bent + luck.normal(0.0, 0.40), -0.75, 0.75))
        a = way + bent
        p = p + step * np.array([math.cos(a), math.sin(a)])
        done += step
        left = max(1.0 - done / length, 0.0)
        w = wide * left**0.75 * luck.uniform(0.72, 1.15) * min(1.0, 0.55 + done * 0.35 / BIG)
        points.append(p)
        if level == 0:
            mains.append((p, w))
        half.append(max(w, 0.0025 if left > 0.0 else 0.0))
        if level < 3 and left > 0.15 and luck.random() < (0.30 if level == 0 else 0.22):  # a fork: thinner, shorter, at a sharp angle
            side = -1.0 if bent > 0.0 else 1.0  # away from the bend, so that the two do not run beside each other
            crack(
                p,
                a + side * math.radians(luck.uniform(32.0, 68.0)),
                (length - done) * luck.uniform(0.35, 0.75),
                w * luck.uniform(0.35, 0.65),
                level + 1,
            )
    lines.append((np.array(points), np.array(half), level))


def main():
    many = 7
    for i in range(many):
        a = (i + luck.uniform(-0.28, 0.28)) * math.tau / many
        crack(0.35 * BIG * np.array([math.cos(a), math.sin(a)]), a, luck.uniform(6.5, 11.0) * BIG, luck.uniform(0.045, 0.095) * BIG, 0)
    for r in (2.6, 4.7, 7.4):  # hairlines across, from one large crack to the next: they make plates of the crust
        for i in range(many):
            if luck.random() < 0.55:
                a = (i + luck.uniform(0.0, 0.3)) * math.tau / many
                at = r * BIG * luck.uniform(0.85, 1.15) * np.array([math.cos(a), math.sin(a)])
                crack(at, a + luck.choice([-1.0, 1.0]) * math.pi / 2, r * 0.75 * BIG, luck.uniform(0.006, 0.014) * BIG, 2)
    grid = (np.arange(M) + 0.5) / M * SPAN - SPAN / 2
    near = np.full((M, M), 9.0, np.float32)
    out = np.zeros((M, M, 4), np.float32)
    out[..., :2] = 9.0
    for points, half, _ in lines:
        for a, b, wa, wb in zip(points[:-1], points[1:], half[:-1], half[1:]):
            lo, hi = np.minimum(a, b) - 1.5, np.maximum(a, b) + 1.5
            x0, z0 = np.clip(((lo + SPAN / 2) / SPAN * M).astype(int), 0, M)
            x1, z1 = np.clip(((hi + SPAN / 2) / SPAN * M).astype(int) + 1, 0, M)
            if x0 >= x1 or z0 >= z1:
                continue
            x, z = np.meshgrid(grid[x0:x1], grid[z0:z1])
            along = b - a
            long_ = max(math.hypot(*along), 1e-6)
            t = along / long_
            m = np.array([-t[1], t[0]])
            u = np.clip(((x - a[0]) * t[0] + (z - a[1]) * t[1]) / long_, 0.0, 1.0)
            dx, dz = x - (a[0] + u * along[0]), z - (a[1] + u * along[1])
            d = np.hypot(dx, dz)
            s = np.where(dx * m[0] + dz * m[1] >= 0.0, d, -d)
            w = wa + (wb - wa) * u
            block, into = near[z0:z1, x0:x1], out[z0:z1, x0:x1]
            win = d - w < block
            block[win] = (d - w)[win]
            into[win] = np.stack([s, d, m[0] * w, m[1] * w], -1)[win]
    out.astype("<f2").tofile(OUT / "cracks.bin")
    vents = []  # twelve places on the large cracks, not too close to each other
    for i in luck.permutation(len(mains)):
        p, w = mains[i]
        if (
            len(vents) < 12
            and 0.8 < math.hypot(*p) / BIG < 5.0
            and w > 0.03 * BIG
            and all(math.hypot(*(p - v)) > 0.9 * BIG for v, _ in vents)
        ):
            vents.append((p, luck.uniform(0.25, 1.0)))
    vents = [[round(float(p[0]), 3), round(float(p[1]), 3), round(q, 2)] for p, q in vents]
    (OUT / "cracks.json").write_text(json.dumps(dict(span=SPAN, size=M, vents=vents)))
    print(len(lines), "cracks, widest", round(max(h.max() for _, h, _ in lines) * 200), "cm")


main()
