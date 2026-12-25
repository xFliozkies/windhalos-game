"""Heather: fine upright stems with tiny needles, dusty pink buds on the upper third. Draws the sprigs (scene/data/heather.png) and builds three bushes in two levels (scene/data/heather.bin). ./make/run.sh heather"""

import numpy as np
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

OUT = Path(__file__).resolve().parent.parent / "game/data"
W, H, N, S = 256, 768, 4, 4  # four cards beside each other, each 21 x 63 cm, drawn four times larger
GREEN = [(92, 96, 58), (110, 112, 70), (128, 130, 84), (78, 80, 50), (120, 112, 74)]
BUD = [(150, 112, 122), (172, 132, 140), (128, 94, 106), (188, 152, 156), (142, 104, 110), (112, 84, 94)]
WOOD = [(92, 72, 52), (78, 62, 46), (108, 86, 62)]


def mixc(c, k):
    return tuple(int(np.clip(v * k, 0, 255)) for v in c)


def card(rng):
    im = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)

    def stem(x, y, a, L, w, t0, main):  # a: direction from upright, t0: where on the plant it begins, 0 foot, 1 top
        n = max(8, int(L / 14))
        bend = rng.normal(0, 0.16) - a * 0.35
        p = [(x, y)]
        up = t0
        for i in range(n):
            b = a + bend * (i / n)
            p.append((p[-1][0] + np.sin(b) * L / n * S, p[-1][1] - np.cos(b) * L / n * S))
        c = WOOD[rng.integers(3)]
        d.line(p, fill=mixc(c, 0.9) + (255,), width=max(2, int(w * S)), joint="curve")
        buds_from = rng.uniform(0.46, 0.62)
        for i in range(1, n):
            t = i / n
            u = t0 + (1 - t0) * t
            px, py = p[i]
            b = np.arctan2(p[i][0] - p[i - 1][0], p[i - 1][1] - p[i][1])
            if main and 0.22 < t < 0.86 and rng.random() < 0.34:
                side = rng.choice([-1, 1])
                stem(px, py, b + side * rng.uniform(0.28, 0.62), L * rng.uniform(0.13, 0.30) * (1.15 - t * 0.5), w * 0.62, u, False)
            if t < 0.10 and main:
                continue
            for side in (-1, 1):
                if u > buds_from and rng.random() < 0.93:
                    for q in range(rng.integers(1, 4)):
                        r = rng.uniform(2.0, 4.1) * S * (1.12 - 0.45 * t)
                        ox = px + side * rng.uniform(0.2, 5.6) * S
                        oy = py + rng.uniform(-6, 6) * S
                        c = BUD[rng.integers(6)]
                        k = rng.uniform(0.82, 1.12)
                        d.ellipse([ox - r * 0.72, oy - r, ox + r * 0.72, oy + r], fill=mixc(c, k * 0.84) + (255,))
                        d.ellipse([ox - r * 0.62, oy - r * 0.95, ox + r * 0.34, oy + r * 0.35], fill=mixc(c, k * 1.12) + (255,))
                if u < buds_from + 0.22 or rng.random() < 0.3:
                    for q in range(2):
                        l = rng.uniform(5, 11) * S
                        e = b + side * rng.uniform(0.35, 0.85)
                        ox = px + rng.uniform(-1, 1) * S
                        oy = py + rng.uniform(-6, 6) * S
                        c = GREEN[rng.integers(5)]
                        d.line(
                            [(ox, oy), (ox + np.sin(e) * l, oy - np.cos(e) * l)],
                            fill=mixc(c, rng.uniform(0.72, 1.1) * (0.62 + 0.38 * min(1, u * 1.8))) + (255,),
                            width=int(rng.uniform(1.8, 3.0) * S),
                        )
        ex, ey = p[-1]
        r = 2.4 * S
        c = BUD[1]
        d.ellipse([ex - r * 0.7, ey - r * 1.5, ex + r * 0.7, ey + r], fill=c + (255,))

    order = [(rng.uniform(-0.30, 0.30), rng.uniform(0.60, 0.97)) for _ in range(rng.integers(6, 9))]
    order.sort(key=lambda q: -q[1])
    for a, l in order:
        stem((W / 2 + a * 60 + rng.uniform(-8, 8)) * S, (H - 4) * S, a * 0.72, (H - 24) * l, rng.uniform(2.0, 3.0), 0, True)
    return im.resize((W, H), Image.LANCZOS)


def picture():
    rng = np.random.default_rng(3)
    im = Image.new("RGBA", (W * N, H), (0, 0, 0, 0))
    [im.paste(card(rng), (i * W, 0)) for i in range(N)]
    a = np.asarray(im).astype(np.float32) / 255
    al = a[..., 3:]
    c = a[..., :3] * al
    o = c.copy()
    w = al.copy()
    for s in (2, 6, 20, 60):
        b = ndimage.gaussian_filter(c, (s, s, 0))
        g = ndimage.gaussian_filter(al, (s, s, 0))
        k = np.clip(1 - w * 4, 0, 1)
        fill = b / np.maximum(g, 1e-4)
        o = o + (fill * k - o * 0) * (w < 0.02) * (g > 1e-3)
        w = np.maximum(w, (g > 1e-3) * 1.0)  # color runs on under the empty parts, so that no dark rim appears from afar
    rgb = np.where(al > 0.02, a[..., :3], o)
    Image.fromarray((np.clip(np.concatenate([rgb, al], -1), 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(OUT / "heather.png")
    print("sprigs drawn, covered: %.2f" % al.mean())


def bush(rng, cards, joints, wide):
    """cards rise from a small foot and lean outwards into a dome; per point: place, normal of the dome, uv, color (r how far it sways, g one value per card, b open to the sky, a height)"""
    P, Q, U, C, I = [], [], [], [], []
    R = 1.0
    lean = rng.uniform(-0.12, 0.12, 2)
    for k in range(cards):
        a = k * 2.39996 + rng.uniform(-0.35, 0.35)
        q = np.sqrt((k + 0.5) / cards)
        out = np.array([np.cos(a), np.sin(a)])
        foot = out * q * 0.34 * R + rng.normal(0, 0.03, 2)
        th = q**1.25 * 1.12 + rng.normal(0, 0.09)
        L = (0.98 - 0.30 * q**2) * rng.uniform(0.82, 1.10)
        f = a + rng.uniform(-1.3, 1.3) + (0 if rng.random() < 0.5 else np.pi / 2)
        w = wide * L * 0.335
        face = np.array([np.cos(f), 0, np.sin(f)])
        n0 = len(P)
        p = np.array([foot[0], -0.05, foot[1]])
        m = joints
        for j in range(m + 1):
            t = j / m
            b = th * (1 - 0.30 * t)
            up = np.array([out[0] * np.sin(b) + lean[0], np.cos(b), out[1] * np.sin(b) + lean[1]])
            up /= np.linalg.norm(up)
            side = np.cross(up, face)
            side /= np.linalg.norm(side) + 1e-6
            if j:
                p = p + up * L / m
            dome = np.array([p[0], p[1] * 1.0 + 0.10, p[2]])
            dome /= np.linalg.norm(dome) + 1e-6
            r = np.linalg.norm(p)
            u0 = (k % N) / N
            flip = rng.random() < 0.5 if j == 0 else flip
            for s in (-1, 1):
                P.append(p + side * s * w * 0.5)
                Q.append(dome)
                U.append((u0 + (0.5 + 0.5 * s * (-1 if flip else 1)) / N * 0.98 + 0.01 / N, 1 - t))
                C.append((t * t, (k * 0.618) % 1, np.clip(0.25 + 0.85 * r - 0.25 * (1 - q), 0, 1) * (0.35 + 0.65 * t**0.8), t))
        for j in range(m):
            o = n0 + 2 * j
            I += [o, o + 1, o + 2, o + 1, o + 3, o + 2]
    return [
        np.array(P, np.float32),
        np.array(Q, np.float32),
        np.array(U, np.float32),
        (np.clip(np.array(C), 0, 1)).astype(np.float32),
        np.array(I, np.int32),
    ]


if __name__ == "__main__":
    picture()
    with open(OUT / "heather.bin", "wb") as f:
        np.array([6], np.int32).tofile(f)
        for i in range(3):
            for cards, joints, wide in ((190, 3, 1.0), (46, 1, 1.75)):
                m = bush(np.random.default_rng(20 + i), cards, joints, wide)
                np.array([len(m[0]), len(m[4])], np.int32).tofile(f)
                [x.tofile(f) for x in m]
                print(
                    i,
                    cards,
                    "cards",
                    len(m[4]) // 3,
                    "triangles, height %.2f, radius %.2f" % (m[0][:, 1].max(), np.hypot(m[0][:, 0], m[0][:, 2]).max()),
                )
