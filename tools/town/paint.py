"""The shared pictures of the kit, nine layers of 1024 pixels: slate from the side, oak, plaster, sod, odds and ends, the pictures of the far level (bake.py), cloth, wares (wicker, straw, wool, clay), and the split face of slate.
paint.py SCANS SHARED   SHARED: the folder of the surfaces that all models of the towns use; oak and the face of slate are the same there and here. slate-split was tried for the walls and turned down: its stripes make a stone look like a bundle of boards.
base: color round a middle of .6 (the tint of each stone or beam decides the color), alpha: how open. relief: normal, height.
The structure of slate, plaster and sod comes from CC0 scans of Poly Haven (game/CREDITS.md), calmed down: broad planes stay, grain and photo noise go."""

import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

SRC = (
    Path(sys.argv[1]) if len(sys.argv) > 1 else None
)  # the folder with the scans, NAME_Diffuse.png, NAME_Displacement.png, NAME_nor_gl.png
SHARED = Path(sys.argv[2]) if len(sys.argv) > 2 else None
W = Path(__file__).resolve().parent / "work"
N = 1024
G = lambda a, s: ndimage.gaussian_filter(a, s, mode="wrap")


def sm(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def noise(s, cells, seed, stretch=1):  # tiles
    r = np.random.default_rng(seed)
    a = ndimage.gaussian_filter(r.normal(size=(N, N)), [N / cells / 4, N / cells / 4 * stretch], mode="wrap")
    return a / a.std() * s


def load(name, kind):
    i = Image.open(SRC / f"{name}_{kind}.png")
    a = np.asarray(i).astype(np.float32)
    return a / (65535 if a.max() > 255 else 255)


def lum(a):
    return (a[..., :3] ** 2.2) @ [0.21, 0.72, 0.07]


def slopes(name, soft=1.0):
    n = load(name, "nor_gl")[..., :3] * 2 - 1
    g = n[..., :2] / np.maximum(n[..., 2:], 0.25)
    return np.stack([G(g[..., 0], soft), G(g[..., 1], soft)], -1)


def pack(tone, g, h, ao=None, warm=None):
    tone = np.clip(tone * 0.6 / tone.mean(), 0.05, 1)
    c = np.repeat(tone[..., None], 3, 2)
    if warm is not None:
        c = c * (1 + warm[..., None] * np.array([0.026, 0.0, -0.036]))
    n = np.concatenate([g, np.ones((N, N, 1))], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return np.concatenate([np.clip(c, 0, 1), (np.ones((N, N)) if ao is None else np.clip(ao, 0.2, 1))[..., None]], -1), np.concatenate(
        [n[..., :2] * 0.5 + 0.5, np.clip(h, 0, 1)[..., None]], -1
    )


def unitize(a):
    return (a - np.percentile(a, 1)) / (np.percentile(a, 99) - np.percentile(a, 1))


def shared(name, turned=False):
    """a surface of the towns: its colors round a middle of .6. turned: the grain runs to the side here, there it runs up"""
    get = lambda k: np.asarray(Image.open(SHARED / name / f"{k}.png").convert("RGB")).astype(float) / 255
    base, orm, n = get("base"), get("orm"), get("normal") * 2 - 1
    h = np.asarray(Image.open(SHARED / name / "height.png")).astype(float)
    h = (h if h.ndim == 2 else h[..., 0]) / (65535 if h.max() > 255 else 255)
    c = np.where(base <= 0.04045, base / 12.92, ((base + 0.055) / 1.055) ** 2.4)
    c = c / c.mean((0, 1)) * 0.6
    if turned:
        c, h, orm, n = (np.rot90(a) for a in (c, h, orm, n))
        n = np.stack([-n[..., 1], n[..., 0], n[..., 2]], -1)
    return np.concatenate([np.clip(c, 0, 1), np.clip(orm[..., :1], 0.2, 1)], -1), np.concatenate([n[..., :2] * 0.5 + 0.5, h[..., None]], -1)


def slate():
    h = unitize(load("dark_rock_02", "Displacement"))
    h = ndimage.median_filter(h, 5, mode="wrap")
    g = slopes("dark_rock_02", 1.3)
    d = np.log(G(lum(load("dark_rock_02", "Diffuse")), 1.2) + 0.004)
    d = np.clip((d - G(d, 60)) / 0.5, -1, 1)
    low = np.clip((G(h, 14) - h) / 0.10, -1, 1)
    tone = 0.60 + 0.05 * d - 0.10 * np.clip(low, 0, 1) + 0.09 * np.clip(-low, 0, 1) + noise(0.035, 5, 1) + noise(0.022, 18, 2)
    return pack(tone, g * 0.62, h, 1 - 0.45 * np.clip(low, 0, 1), noise(1.0, 4, 3))


def plaster():
    h = G(unitize(load("clay_plaster", "Displacement")), 1.0)
    g = slopes("clay_plaster", 1.0)
    r = np.random.default_rng(8)
    n1 = noise(1.0, 7, 11) + 0.35 * noise(1.0, 40, 12)
    hair = np.exp(-((n1 / 0.018) ** 2)) * sm(0.5, 1.4, noise(1.0, 3, 13))  # few hair cracks
    tone = 0.62 + 0.050 * (h - 0.5) + noise(0.030, 3, 14) + noise(0.016, 11, 15) - 0.10 * hair
    return pack(tone, g * 1.5, h, 1 - 0.25 * hair, noise(0.7, 3, 16))


def sod():
    h = unitize(load("thatch_roof_angled", "Displacement"))
    g = slopes("thatch_roof_angled", 1.5)
    tone = 0.45 + 0.42 * G(h, 1.2) + noise(0.05, 7, 21)
    return pack(tone, g * 0.35, h, 0.55 + 0.6 * h)


def odds():
    c = np.full((N, N, 4), 0.6)
    c[..., 3] = 1
    n = np.zeros((N, N, 3))
    n[..., :2] = 0.5
    n[..., 2] = 0.5
    r = np.random.default_rng(5)
    y, x = np.mgrid[0:512, 0:512] / 512
    # old glass: every pane a little crooked, greenish, never quite clear
    waves = ndimage.gaussian_filter(r.normal(size=(512, 512)), 22)
    waves /= waves.std()
    for k, (nx, ny) in enumerate(((2, 3), (0, 0))):
        if k == 0:
            i, j = np.floor(x * nx).astype(int), np.floor(y * ny).astype(int)
            lead = np.zeros((512, 512))
        else:
            u, v = x * 5 + y * 7, x * 5 - y * 7
            i, j = np.floor(u).astype(int) + 20, np.floor(v).astype(int) + 20
            e = np.minimum(np.abs(u - np.round(u)), np.abs(v - np.round(v)))
            lead = np.clip(1.5 - e / 0.042, 0, 1)
        own = r.random((60, 60, 3))[i, j]
        col = np.array([0.30, 0.36, 0.34]) * (0.75 + 0.5 * own[..., :1]) * (1 + 0.10 * waves[..., None])
        col = col * (1 - lead[..., None]) + np.array([0.20, 0.20, 0.20]) * lead[..., None]
        X = slice(k * 512, k * 512 + 512)
        c[:512, X, :3] = col
        c[:512, X, 3] = 1 - lead  # here: how much light comes through
        n[:512, X, 0] = np.clip(0.5 + (own[..., 1] - 0.5) * 0.10 + 0.012 * waves, 0, 1)
        n[:512, X, 1] = np.clip(0.5 + (own[..., 2] - 0.5) * 0.10 + 0.012 * np.roll(waves, 99, 0), 0, 1)
    # the end of a beam: rings, cracks from the heart
    y, x = np.mgrid[0:256, 0:256] / 128 - 1
    w = ndimage.gaussian_filter(r.normal(size=(256, 256)), 14)
    w /= w.std()
    rr = np.hypot(x + 0.12, y - 0.08) * (1 + 0.05 * w)
    a = np.arctan2(y - 0.08, x + 0.12)
    rings = np.sin(rr * 42 + w)
    crack = np.exp(-((np.abs(np.sin(a * 1.5 + 0.4 + 0.12 * w)) * rr / 0.030) ** 2)) * sm(0.02, 0.3, rr)
    t = 0.66 + 0.05 * rings + 0.03 * w - 0.30 * crack - 0.16 * rr
    c[512:768, :256, :3] = t[..., None] * [1.03, 1.0, 0.94]
    c[512:768, :256, 3] = 1 - 0.6 * crack
    H = 0.012 * rings - 0.10 * crack
    n[512:768, :256, 0] = np.clip(0.5 - np.gradient(H, axis=1) * 4, 0, 1)
    n[512:768, :256, 1] = np.clip(0.5 + np.gradient(H, axis=0) * 4, 0, 1)
    # hammered iron
    f = ndimage.gaussian_filter(r.normal(size=(256, 256)), 7)
    f /= f.std()
    c[512:768, 256:512, :3] = np.clip(0.60 + 0.07 * f, 0, 1)[..., None] * (1 + 0.05 * np.roll(f, 50, 0)[..., None] * [1.0, 0.1, -0.6])
    n[512:768, 256:512, 0] = np.clip(0.5 - np.gradient(f, axis=1) * 0.35, 0, 1)
    n[512:768, 256:512, 1] = np.clip(0.5 + np.gradient(f, axis=0) * 0.35, 0, 1)
    return c, n


def from_height(tone, H, deep, ao=None, warm=None):
    """H: 0..1, deep: how strong its slopes are"""
    gx = (np.roll(H, -1, 1) - np.roll(H, 1, 1)) * deep
    gy = (np.roll(H, -1, 0) - np.roll(H, 1, 0)) * deep
    return pack(tone, np.stack([-gx, gy], -1), H, ao, warm)


def cloth():  # a loose weave of thick yarn, 4 mm a thread, one tile is half a metre
    k = 128
    y, x = np.mgrid[0:N, 0:N] / N * k
    x = x + noise(0.10, 20, 41)
    y = y + noise(0.10, 20, 42)
    i, j = np.floor(x).astype(int) % k, np.floor(y).astype(int) % k
    u, v = x - np.floor(x) - 0.5, y - np.floor(y) - 0.5
    over = (i + j) % 2
    r = np.random.default_rng(43)
    a, b = r.normal(0, 1, k)[i], r.normal(0, 1, k)[j]
    up = np.cos(u * np.pi) ** 0.7 * (0.55 + 0.45 * np.cos(v * np.pi))
    side = np.cos(v * np.pi) ** 0.7 * (0.55 + 0.45 * np.cos(u * np.pi))
    H = G(np.where(over, up, side), 0.9)
    fuzz = noise(1.0, 200, 44)
    tone = 0.50 + 0.17 * H + 0.030 * np.where(over, a, b) + 0.022 * fuzz + noise(0.030, 4, 45)
    return from_height(tone, H + 0.05 * fuzz, 1.0, 0.72 + 0.35 * H, noise(0.6, 4, 46))


def wares():
    C, R = np.zeros((N, N, 4)), np.zeros((N, N, 3))
    r = np.random.default_rng(50)

    def band(k, tone, H, deep, ao, warm=None):
        c, n = from_height(tone, H, deep, ao, warm)
        C[k * 256 : k * 256 + 256] = c[k * 256 : k * 256 + 256]
        R[k * 256 : k * 256 + 256] = n[k * 256 : k * 256 + 256]

    y, x = np.mgrid[0:N, 0:N]
    # wicker: rods go before and behind the stakes by turns
    row, stake = y / 21.3, x / 64.0
    i, j = np.floor(row).astype(int), np.floor(stake).astype(int)
    v, u = row - i - 0.5, stake - np.floor(stake) - 0.5
    front = np.cos((stake + i) * np.pi)
    rod = np.sqrt(np.clip(1 - (v * 2.05) ** 2, 0, 1)) * (0.66 + 0.34 * front)
    pole = np.sqrt(np.clip(1 - ((np.abs(u) - 0.5) * 6.5) ** 2, 0, 1)) * 0.62
    H = G(np.maximum(rod, pole), 1.0)
    own = r.normal(0, 1, 60)[i % 60]
    band(0, 0.34 + 0.34 * H + 0.035 * own + noise(0.03, 30, 51, 4), H, 5.0, 0.35 + 0.7 * H, noise(0.8, 9, 52))
    # straw: stalks that lie over each other
    H = np.zeros((N, N))
    T = np.zeros((N, N))
    for k in range(5200):
        x0, y0, a, ln = r.uniform(0, N), r.uniform(250, 520), r.normal(0, 0.22), r.uniform(60, 240)
        t = np.arange(0, ln)
        px, py = (x0 + t * np.cos(a)).astype(int) % N, y0 + t * np.sin(a) + 3 * np.sin(t / 40 + k)
        h = 0.25 + 0.75 * k / 5200
        c = r.normal(0, 1)
        for d, s in ((-2, 0.55), (-1, 0.9), (0, 1.0), (1, 0.85), (2, 0.5)):
            q = np.clip(py + d, 0, N - 1).astype(int)
            H[q, px] = h * 0.75 + s * 0.25
            T[q, px] = c
    H = G(H, 0.7)
    band(1, 0.40 + 0.30 * H + 0.06 * G(T, 0.7), H, 3.0, 0.45 + 0.6 * H, noise(0.8, 9, 53))
    # wool as it comes from the sheep: small curls
    n1, n2 = noise(1.0, 34, 54), noise(1.0, 34, 55)
    H = 0.5 + 0.5 * np.cos(np.hypot(n1, n2) * 5.0 + noise(0.8, 60, 56))
    H = G(H, 1.6) * 0.7 + 0.3 * sm(-1.5, 1.5, noise(1.0, 14, 57))
    band(2, 0.42 + 0.30 * H, H, 4.0, 0.50 + 0.55 * H, noise(0.8, 12, 58))
    # clay from the wheel: soft rings, glaze that ran, a few specks
    rings = np.sin(y / 5.3 + noise(0.5, 6, 59, 8)) * 0.5 + 0.5
    speck = sm(2.6, 3.4, noise(1.0, 170, 60))
    band(3, 0.60 + 0.025 * rings + noise(0.035, 8, 61) - 0.22 * speck, G(rings, 1) * 0.5, 0.35, np.ones((N, N)), noise(0.9, 6, 62))
    return C, R


def main():
    W.mkdir(exist_ok=True)
    L = [slate(), shared("oak-worn", True), plaster(), sod(), odds()]
    L.append((np.full((N, N, 4), 0.6), np.full((N, N, 3), 0.5)))
    L += [cloth(), wares(), shared("slate-roof")]
    C, R = np.concatenate([a for a, _ in L]).astype(np.float32), np.concatenate([b for _, b in L]).astype(np.float32)
    np.save(W / "C.npy", C)
    np.save(W / "R.npy", R)
    for name, i in zip(("base", "relief"), images(C, R)):
        i.save(W / f"{name}.png")


def images(C, R):
    """base is stored as it is, not in sRGB: the shader multiplies, it does not have to be a color"""
    s = lambda a: (np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8)
    return Image.fromarray(s(C), "RGBA"), Image.fromarray(s(R), "RGB")


if __name__ == "__main__":
    main()
