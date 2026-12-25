"""A quick picture of nets without the game: triangles from far to near, lit from above."""

import numpy as np
from PIL import Image, ImageDraw


def look(parts, eye, at, up=(0, 1, 0), fov=30.0, size=(480, 480), light=(-0.4, 0.8, 0.5)):  # parts: list of (points, triangles, color)
    w, h = size[0] * 2, size[1] * 2
    im = Image.new("RGB", (w, h), (112, 98, 106))
    d = ImageDraw.Draw(im)
    eye, at = np.asarray(eye, float), np.asarray(at, float)
    z = eye - at
    z /= np.linalg.norm(z)
    x = np.cross(up, z)
    x /= np.linalg.norm(x)
    y = np.cross(z, x)
    f = h / 2 / np.tan(np.radians(fov) / 2)
    li = np.asarray(light, float)
    li = li / np.linalg.norm(li)
    li = li[0] * x + li[1] * y + li[2] * z
    all_ = []
    for v, t, c in parts:
        q = v - eye
        cam = np.stack([q @ x, q @ y, -(q @ z)], 1)
        n = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
        vn = np.zeros_like(v)
        for k in range(3):
            np.add.at(vn, t[:, k], n)
        n = vn[t].sum(1)
        n = n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
        ok = cam[t][:, :, 2].min(1) > 0.02
        s = 0.35 + 0.65 * np.clip((n @ li + 0.25) / 1.25, 0, 1)
        p = np.stack([w / 2 + cam[:, 0] / np.maximum(cam[:, 2], 0.02) * f, h / 2 - cam[:, 1] / np.maximum(cam[:, 2], 0.02) * f], 1)
        face = n @ z
        for i in np.nonzero(ok)[0]:
            all_.append((cam[t[i], 2].mean(), p[t[i]], np.array(c) * s[i] * (1.0 if face[i] > -0.2 else 0.8)))
    all_.sort(key=lambda a: -a[0])
    for _, p, c in all_:
        q = [tuple(a) for a in p]
        d.polygon(q, fill=tuple(int(a) for a in c), outline=tuple(int(a) for a in c))
    return im.resize(size, Image.LANCZOS)


def sheet(rows, path):
    w, h = rows[0][0].size
    s = Image.new("RGB", (w * max(len(r) for r in rows), h * len(rows)))
    for j, r in enumerate(rows):
        for i, m in enumerate(r):
            s.paste(m, (i * w, j * h))
    s.save(path, quality=90)
