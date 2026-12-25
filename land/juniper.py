"""Juniper: the dark blue-green bushes that dot the slopes. Draws the branches (scene/data/juniper.png) and builds two bushes in five levels (scene/data/juniper.bin, same format as heather.bin). ./make/run.sh juniper"""

import numpy as np
from pathlib import Path
from PIL import Image, ImageDraw
from scipy import ndimage

OUT = Path(__file__).resolve().parent.parent / "game/data"
W, H, N, S = 320, 640, 4, 3
SOLID = 64  # four branches beside each other; the lowest strip is closed needles, for the bush seen from far away
NEEDLE = [(74, 92, 72), (88, 108, 82), (62, 80, 66), (102, 122, 92), (80, 96, 70)]
WOOD = [(88, 70, 54), (74, 60, 48)]


def k_(c, k):
    return tuple(int(np.clip(v * k, 0, 255)) for v in c) + (255,)


def needles(d, rng, x, y, b, L, light):
    for side in (-1, 1):
        for q in range(2):
            e = b + side * rng.uniform(0.30, 0.95)
            l = L * rng.uniform(0.6, 1.1) * S
            c = NEEDLE[rng.integers(5)]
            ox, oy = x + rng.uniform(-1.5, 1.5) * S, y + rng.uniform(-3, 3) * S
            d.line(
                [(ox, oy), (ox + np.sin(e) * l, oy - np.cos(e) * l)],
                fill=k_(c, light * rng.uniform(0.82, 1.16)),
                width=int(rng.uniform(2.2, 3.4) * S),
            )


def card(rng):
    im = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)

    def twig(x, y, a, L, w, depth, high):
        n = max(5, int(L / 9))
        bend = rng.normal(0, 0.25) - a * 0.25
        p = [(x, y)]
        for i in range(n):
            b = a + bend * i / n
            p.append((p[-1][0] + np.sin(b) * L / n * S, p[-1][1] - np.cos(b) * L / n * S))
        d.line(p, fill=k_(WOOD[rng.integers(2)], 0.8), width=max(2, int(w * S)))
        for i in range(1, n + 1):
            b = np.arctan2(p[i][0] - p[i - 1][0], p[i - 1][1] - p[i][1])
            t = i / n
            if depth < 2 and i > 1 and rng.random() < (0.92 if depth == 0 else 0.55):
                side = 1 if (i + depth) % 2 else -1
                twig(
                    p[i][0],
                    p[i][1],
                    b + side * rng.uniform(0.45, 0.85),
                    L * (0.40 if depth == 0 else 0.42) * (1.12 - t * 0.75) * rng.uniform(0.75, 1.15),
                    w * 0.6,
                    depth + 1,
                    high * 0.5 + 0.5 * t,
                )
            if depth > 0 or t > 0.3:
                needles(d, rng, p[i][0], p[i][1], b, 15 if depth else 13, 0.72 + 0.42 * (high * 0.5 + 0.5 * t))

    twig(W * S / 2, H * S * 0.985, rng.uniform(-0.08, 0.08), H * 0.80, 6, 0, 0.2)
    return np.asarray(im.resize((W, H), Image.LANCZOS)).astype(np.float32) / 255


def picture():
    rng = np.random.default_rng(5)
    a = np.concatenate([card(rng) for _ in range(N)], 1)
    im = Image.new("RGBA", (W * N * 2, SOLID * 2), k_(NEEDLE[2], 0.7))
    d = ImageDraw.Draw(im)
    for i in range(5200):
        x, y = rng.uniform(0, W * N * 2), rng.uniform(0, SOLID * 2)
        e = rng.normal(0, 0.8)
        l = rng.uniform(9, 22)
        d.line([(x, y), (x + np.sin(e) * l, y - np.cos(e) * l)], fill=k_(NEEDLE[rng.integers(5)], rng.uniform(0.6, 1.15)), width=4)
    strip = np.asarray(im.resize((W * N, SOLID), Image.LANCZOS)).astype(np.float32) / 255
    strip[..., 3] = 1
    a = np.concatenate([a, strip], 0)
    al = a[..., 3:]
    o = np.where(al > 0.5, a[..., :3], 0)
    w = (al > 0.5).astype(np.float32)  # color spreads into the empty parts, or the edges turn dark
    for s in (2, 6, 20):
        g = ndimage.gaussian_filter(o, (s, s, 0))
        v = ndimage.gaussian_filter(w, (s, s, 0))
        f = (w < 0.5) & (v > 0.02)
        o = np.where(f, g / np.maximum(v, 1e-4), o)
        w = np.where(f, 1, w)
    Image.fromarray(
        (np.clip(np.concatenate([np.where(al > 0.02, np.where(al > 0.5, a[..., :3], o), o), al], -1), 0, 1) * 255 + 0.5).astype(np.uint8),
        "RGBA",
    ).save(OUT / "juniper.png")
    print("branches drawn, covered: %.2f" % a[:H, :, 3].mean())


def lobes(rng):  # the bush is a heap of rounded parts: x, y, z, radius
    n = rng.integers(5, 7)
    o = [(0, 0.50, 0, 0.52)]
    for i in range(n):
        a = i / n * 2 * np.pi + rng.uniform(-0.3, 0.3)
        r = rng.uniform(0.36, 0.58)
        s = rng.uniform(0.28, 0.42)
        o.append((np.cos(a) * r, s * rng.uniform(0.62, 1.1), np.sin(a) * r, s))
    return np.array(o)


def cards(rng, L, per, joints, big):
    P, Q, U, C, I = [], [], [], [], []
    V = H / (H + SOLID)
    for li, (cx, cy, cz, r) in enumerate(L):
        for k in range(per):
            y = 1 - (k + 0.5) / per * 1.35
            a = k * 2.39996 + rng.uniform(-0.3, 0.3) + li
            q = np.sqrt(max(1 - y * y, 0))
            out = np.array([np.cos(a) * q, y, np.sin(a) * q])
            out = out + rng.normal(0, 0.16, 3)
            out /= np.linalg.norm(out)
            up = out + np.array([0, 0.55, 0])
            up /= np.linalg.norm(up)
            p = np.array([cx, cy, cz]) + out * r * 0.30
            le = r * rng.uniform(0.80, 1.06) * (1 if big == 1 else 1.08)
            w = le * 0.5 * big
            f = rng.normal(0, 1, 3)
            side = np.cross(up, f)
            side /= np.linalg.norm(side) + 1e-6
            n0 = len(P)
            u0 = (k % N) / N
            for j in range(joints + 1):
                t = j / joints
                if j:
                    p = p + up * le / joints
                    up = up + np.array([0, 0.22, 0]) / joints
                    up /= np.linalg.norm(up)
                dome = (p - np.array([cx, cy, cz])) / r * 0.6 + (p - np.array([0, 0.25, 0])) * 0.7
                dome /= np.linalg.norm(dome) + 1e-6
                rr = np.linalg.norm((p - np.array([cx, cy, cz])) / r)
                for s in (-1, 1):
                    P.append(p + side * s * w * 0.5)
                    Q.append(dome)
                    U.append((u0 + (0.5 + 0.5 * s) / N * 0.98 + 0.01 / N, (1 - t) * V))
                    C.append(
                        (
                            t * t * p[1],
                            (k * 0.618 + li * 0.37) % 1,
                            np.clip(0.10 + 0.62 * min(rr, 1.2) + 0.42 * (p[1] - 0.35), 0.06, 1),
                            max(p[1], 0),
                        )
                    )
            for j in range(joints):
                o = n0 + 2 * j
                I += [o, o + 1, o + 2, o + 1, o + 3, o + 2]
    return [
        np.array(P, np.float32),
        np.array(Q, np.float32),
        np.array(U, np.float32),
        np.clip(np.array(C), 0, 1).astype(np.float32),
        np.array(I, np.int32),
    ]


def clump(rng, L, a_=9, b_=5, swell=1.05):  # for the distance: rounded bodies with an uneven skin, closed needles on them
    P, Q, U, C, I = [], [], [], [], []
    V0 = H / (H + SOLID)
    for li, (cx, cy, cz, r) in enumerate(L):
        n0 = len(P)
        for j in range(b_ + 1):
            for i in range(a_ + 1):
                th = j / b_ * np.pi * 0.78
                ph = i / a_ * 2 * np.pi
                k = r * swell * (1 + 0.16 * np.sin(ph * 3 + li * 2.1 + j * 1.7) * np.sin(th * 2.3 + li))
                d = np.array([np.sin(th) * np.cos(ph), np.cos(th), np.sin(th) * np.sin(ph)])
                p = np.array([cx, cy, cz]) + d * k
                dome = d * 0.7 + (p - np.array([0, 0.25, 0])) * 0.6
                dome /= np.linalg.norm(dome)
                P.append(p)
                Q.append(dome)
                U.append(((i / a_ * 0.6 + li * 0.13) % 1, V0 + (1 - V0) * (0.12 + 0.76 * (j / b_))))
                C.append((0, (li * 0.37 + 0.2) % 1, np.clip(0.34 + 0.75 * (p[1] - 0.1), 0.15, 1), max(p[1], 0)))
        for j in range(b_):
            for i in range(a_):
                o = n0 + j * (a_ + 1) + i
                I += [o, o + 1, o + a_ + 1, o + 1, o + a_ + 2, o + a_ + 1]
    return [
        np.array(P, np.float32),
        np.array(Q, np.float32),
        np.array(U, np.float32),
        np.clip(np.array(C), 0, 1).astype(np.float32),
        np.array(I, np.int32),
    ]


if __name__ == "__main__":
    picture()
    with open(OUT / "juniper.bin", "wb") as f:
        np.array([10], np.int32).tofile(f)
        for i in range(2):
            L = lobes(np.random.default_rng(40 + i))
            for m in (
                cards(np.random.default_rng(3 + i), L, 96, 2, 1.0),
                cards(np.random.default_rng(3 + i), L, 30, 1, 1.7),
                clump(np.random.default_rng(i), L),
                clump(np.random.default_rng(i), L, 5, 2, 1.13),
                clump(np.random.default_rng(i), L[[0, 1 + i, 4]], 4, 2, 1.30),
            ):
                np.array([len(m[0]), len(m[4])], np.int32).tofile(f)
                [x.tofile(f) for x in m]
                print(i, len(m[4]) // 3, "triangles, height %.2f, radius %.2f" % (m[0][:, 1].max(), np.hypot(m[0][:, 0], m[0][:, 2]).max()))
