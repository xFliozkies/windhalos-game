"""Painted textures, all of them computed: noise, cliff rock, feather clouds. ./make/run.sh textures [name ...]"""
import numpy as np, sys; from pathlib import Path; from PIL import Image; from scipy import ndimage, spatial, interpolate; from concurrent.futures import ThreadPoolExecutor
sys.path.insert(0, str(Path(__file__).parent)); from noise import *; from noise import _h, _GX, _GZ
OUT = Path(__file__).resolve().parent.parent / "game/data"
def tg(x, z, px, pz, s):        # gradient noise that repeats after px, pz bumps
    i = np.floor(x); j = np.floor(z); fx = x - i; fz = z - j; i = i.astype(np.int64); j = j.astype(np.int64); u = fx ** 3 * (fx * (fx * 6 - 15) + 10); v = fz ** 3 * (fz * (fz * 6 - 15) + 10)
    def c(a, b): k = _h(((i + a) % px).astype(np.int32), ((j + b) % pz).astype(np.int32), s) & np.uint32(255); return _GX[k] * (fx - a) + _GZ[k] * (fz - b)
    a = c(0, 0); b = c(1, 0); d = c(0, 1); e = c(1, 1); return 1.5 * ((a + (b - a) * u) * (1 - v) + (d + (e - d) * u) * v)
def tf(x, z, px, pz, s, n=4, g=.5):
    o = 0; a = 1; t = 0
    for k in range(n): o = o + a * tg(x * 2 ** k, z * 2 ** k, px * 2 ** k, pz * 2 ** k, s + k); t += a; a *= g
    return o / t
def u8(a): return np.clip(a * 255 + .5, 0, 255).astype(np.uint8)
def even(a): r = a.ravel().argsort().argsort().reshape(a.shape); return r / r.max()          # every value equally often
def noise(n=512):
    v, u = np.mgrid[0:n, 0:n] / n; a = even(tf(u * 5, v * 5, 5, 5, 1, 4)); b = even(tf(u * 17, v * 17, 17, 17, 9, 3)); c = even(tf(u * 60, v * 60, 60, 60, 17, 3)); w = u + .012 * tf(u * 7, v * 7, 7, 7, 40, 2); d = even(tf(w * 96, v * 9, 96, 9, 23, 3)); Image.fromarray(u8(np.stack([a, b, c, d], -1)), "RGBA").save(OUT / "noise.png")
def cells(u, v, nu, nv, seed, jit=.85):          # stretched Voronoi, repeating: distance to the edge, number of the cell, place inside it
    r = np.random.default_rng(seed); p = np.stack(np.meshgrid((np.arange(nu) + .5) / nu, (np.arange(nv) + .5) / nv), -1).reshape(-1, 2); p = p + (r.random(p.shape) - .5) * jit / [nu, nv]; m = len(p); q = np.concatenate([p + [a, b] for a in (-1, 0, 1) for b in (-1, 0, 1)]); k = np.array([nu, nv]); t = spatial.cKDTree(q * k)
    d, i = t.query(np.stack([u, v], -1).reshape(-1, 2) * k, k=2, workers=6); a = q[i[:, 0]] * k; b = q[i[:, 1]] * k; x = np.stack([u, v], -1).reshape(-1, 2) * k; e = np.sum((x - (a + b) / 2) * (a - b), 1) / np.linalg.norm(a - b, axis=1); return e.reshape(u.shape), (i[:, 0] % m).reshape(u.shape), (x - a).reshape(u.shape + (2,)), m, r
def save(H, dx, tone, open_, file, strong=1.):          # height in metres -> normal x y, tone, how open it lies
    gx = (np.roll(H, -1, 1) - np.roll(H, 1, 1)) / (2 * dx) * strong; gy = (np.roll(H, 1, 0) - np.roll(H, -1, 0)) / (2 * dx) * strong; k = np.sqrt(1 + gx * gx + gy * gy); Image.fromarray(u8(np.stack([.5 - .5 * gx / k, .5 - .5 * gy / k, tone, open_], -1)), "RGBA").save(OUT / file)
def planes(u, v, nu, nv, seed, jit=.8):          # chiselled rock: flat faces that meet in edges, without steps between them; repeating, about -1..1
    r = np.random.default_rng(seed); p = np.stack(np.meshgrid((np.arange(nu) + .5) / nu, (np.arange(nv) + .5) / nv), -1).reshape(-1, 2); p = p + (r.random(p.shape) - .5) * jit / [nu, nv]; h = r.uniform(-1, 1, len(p)); q = np.concatenate([p + [a, b] for a in (-1, 0, 1) for b in (-1, 0, 1)]); k = np.all((q > -.35) & (q < 1.35), 1); t = np.tile(h, 9)[k]; f = interpolate.LinearNDInterpolator(q[k] * [nu, nv], t); n = u.shape[0]
    with ThreadPoolExecutor(4) as e: return np.concatenate(list(e.map(lambda i: f(np.stack([(u[i] % 1.) * nu, (v[i] % 1.) * nv], -1)), np.array_split(np.arange(n), 8)))).astype(np.float32)
def cliff(n=2048, M=48.):       # 48 x 48 m of rock face, u along the wall, v up: tall blocks between clefts, beds across them; broad planes on the blocks
    v, u = np.mgrid[0:n, 0:n].astype(np.float32) / n; v = 1 - v; dx = M / n; w = u + .010 * tf(u * 6, v * 4, 6, 4, 3, 3); y = v + .006 * tf(u * 5, v * 5, 5, 5, 8, 3); worn = .5 + .5 * tf(u * 24, v * 20, 24, 20, 31, 3)
    e, i, p, m, r = cells(w, y, 13, 3, 5, .75); big = r.normal(0, 1, m)[i] * .5 + (p * r.normal(0, 1., (m, 2))[i]).sum(-1) * 1.0; crack = np.clip(e / (.03 + .06 * worn), 0, 1); some = smooth(.18, .42, .5 + .5 * tf(u * 9, v * 6, 9, 6, 77, 2)); crack = 1 - (1 - crack) * some          # clefts begin and end
    edges = np.sort(np.random.default_rng(8).random(13)); k = np.searchsorted(edges, y % 1.); tone = np.random.default_rng(9).normal(0, 1, 15)[k % 13]; dist = np.min(np.abs((y % 1.)[..., None] - edges), -1); bed = np.clip(dist / .0035, 0, 1); keep = smooth(-.25, .35, tg(u * 7, v * 5, 7, 5, 31))
    faces = planes(w, y, 21, 9, 6); H = 1.0 * big + .42 * faces + .35 * tone - .55 * (1 - crack) - .30 * (1 - bed) * keep + .10 * tf(u * 30, v * 24, 30, 24, 33, 4); H = ndimage.gaussian_filter(H, 2., mode="wrap"); s = 3.2 * n / 1024 * dx * 2
    ao = np.clip(1 + .55 * (H - ndimage.gaussian_filter(H, 14 * n / 1024, mode="wrap")), 0, 1) * (.55 + .45 * crack) * (.80 + .20 * (bed * keep + 1 - keep)); stain = smooth(.0, .8, tf(w * 40, v * 3, 40, 3, 51, 3)) * smooth(-.2, .5, tf(u * 4, v * 3, 4, 3, 55, 2)); edge = np.clip(H - ndimage.gaussian_filter(H, 4., mode="wrap"), 0, .12) / .12
    t = .5 + .10 * tone + .08 * r.normal(0, 1, m)[i] + .035 * faces - .16 * stain + .05 * tf(u * 12, v * 12, 12, 12, 61, 4) + .10 * edge; save(H, dx, t, ao, "cliff.png", s)
def cliff_near(n=1024, M=9.):       # 9 x 9 m for the last steps: planes that catch the light one by one, thin beds in places, a few cracks that begin and end
    v, u = np.mgrid[0:n, 0:n].astype(np.float32) / n; v = 1 - v; dx = M / n; w = u + .008 * tf(u * 7, v * 7, 7, 7, 3, 3); y = v + .008 * tf(u * 6, v * 6, 6, 6, 8, 3); soft = smooth(-.25, .35, tf(u * 3, v * 4, 3, 4, 49, 2)); r = np.random.default_rng(4); line = np.full_like(u, 9.)
    for k in range(7):          # cracks: mostly upright, wavering, far from each other
        c = (k * 4) % 9; x0, z0, half, le = (c % 3 + r.uniform(.2, .8)) / 3, (c // 3 + r.uniform(.2, .8)) / 3, r.uniform(.05, .17), r.normal(0, .30); dv = (v - z0 + .5) % 1. - .5; du = (u - x0 - le * dv - .040 * tg(v * 5, np.zeros_like(v) + k, 5, 16, 90) - .006 * tg(v * 41, np.zeros_like(v) + k, 41, 16, 91) + .5) % 1. - .5; line = np.minimum(line, np.abs(du) * M + .35 * smooth(.25, 1., np.abs(dv) / half))
    f1 = planes(w, y, 6, 5, 5); f2 = planes(w, y, 17, 13, 6); H = .22 * f1 + .055 * f2 * (.35 + .65 * soft); H = ndimage.gaussian_filter(H, 1.6, mode="wrap"); thin = tf(u * 5, v * 56, 5, 56, 47, 3) * smooth(-.1, .5, tf(u * 4, v * 3, 4, 3, 50, 2))
    H = H + .020 * thin + .020 * tf(u * 22, v * 26, 22, 26, 44, 4, .55) - .060 * np.exp(-(line / .030) ** 1.5) - .03 * np.exp(-(line / .16) ** 2); H = ndimage.gaussian_filter(H, .8, mode="wrap"); small = ndimage.gaussian_filter(H, .05 / dx, mode="wrap"); large = ndimage.gaussian_filter(H, .30 / dx, mode="wrap"); tone = .5 + .16 * np.clip(H - small, -.03, .05) / .05 + .06 * tf(u * 14, v * 14, 14, 14, 61, 4) + .05 * f2; ao = np.clip(1 - 2.4 * np.clip(large - H, 0, .2), 0, 1); save(H, dx, tone, ao, "cliff_near.png")
def cirrus(n=2048):             # feather clouds seen from below, 1 = 1 km or so; combed along one direction, frayed to one side
    v, u = np.mgrid[0:n, 0:n] / n; a = .42; c, s = np.cos(a), np.sin(a); x = (u - .5) * c + (v - .5) * s; y = -(u - .5) * s + (v - .5) * c; wx = x + .035 * fbm(x, y, .33, 3, 3); wy = y + .05 * fbm(x, y, .40, 7, 3) + .012 * fbm(x, y, .11, 12, 3)
    where = smooth(.05, .62, fbm(wx * .55, wy * 1.5, .21, 21, 3) + .12); hair = .5 + .5 * fbm(wx * .10, wy * 1.0, .020, 31, 4, .6); hair2 = .5 + .5 * fbm(wx * .16 + wy * .35, wy, .045, 41, 3); soft = smooth(.1, .8, .5 + .5 * fbm(wx * .4, wy, .09, 51, 3)); d = where * (.30 * soft + .95 * smooth(.30, .85, hair) * smooth(.25, .75, hair2)); d = ndimage.gaussian_filter(d, 1.2)
    edge = 1 - smooth(.36, .5, np.hypot(u - .5, v - .5)); Image.fromarray(u8(np.clip(d * 1.15, 0, 1) * edge), "L").save(OUT / "cirrus.png")
def straw(n=1024, S=2):         # what lies under the living grass: a thatch of old stalks, 1.6 x 1.6 m. r = brightness, g = how high it lies, b = green shoots
    from PIL import ImageDraw; r = np.random.default_rng(12); N = n * S; im = Image.new("RGB", (N, N), (52, 30, 0)); d = ImageDraw.Draw(im); px = N / 1.6; count = 15000
    for k in range(count):
        q = k / count; x, y = r.uniform(0, N, 2); a = r.normal(-.35, .75) + (np.pi if r.random() < .5 else 0); L = r.uniform(.05, .22) * px; w = max(1, int(r.uniform(.0016, .0040) * px)); bend = r.normal(0, .5); v = int(np.clip((.22 + .62 * q) * r.uniform(.7, 1.25), 0, 1) * 255); green = int(255 * (r.random() < .22) * r.uniform(.5, 1)); p = [(x, y)]
        for i in range(6): a += bend / 6; p.append((p[-1][0] + np.cos(a) * L / 6, p[-1][1] + np.sin(a) * L / 6))
        xs = [c[0] for c in p]; ys = [c[1] for c in p]
        for ox in (-N, 0, N):
            for oy in (-N, 0, N):
                if max(xs) + ox > 0 and min(xs) + ox < N and max(ys) + oy > 0 and min(ys) + oy < N: d.line([(c[0] + ox, c[1] + oy) for c in p], fill=(v, int(255 * (.15 + .85 * q)), green), width=w, joint="curve")
    im.resize((n, n), Image.LANCZOS).save(OUT / "straw.png")
ALL = dict(noise=noise, cliff=cliff, cliff_near=cliff_near, cirrus=cirrus, straw=straw)
if __name__ == "__main__":
    for k in sys.argv[1:] or ALL: ALL[k]()
