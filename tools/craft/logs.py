"""What a cut limb turns into (game/craft/cut.gd): a short log as thick as a thigh, a pole as thick as an arm. Bark all round with the cut stubs of side shoots; both ends chopped by an axe: a few slanting faces, and torn fibres where the wood gave way.
Frame: metres, y along it, 0 in its middle. pack.py puts them into game/assets/goods; the third thing, for thin wood, is the `branch` of things.py."""

import numpy as np
from rings import SKIN as WOOD
from rings import disc
from things import BARK, lumps, normals, unit

THICK_BARK = "oak-bark"
# half length, half as thick at both ends, how crooked, skin, how often the skin goes round it, metres of one tile along it, stubs (height, angle, how thick)
LOGS = {
    "log": (0.50, (0.100, 0.088), 0.016, THICK_BARK, 1, 0.62, [(0.13, 1.1, 0.026), (-0.24, 3.9, 0.019)], 5),
    "pole": (
        0.80,
        (0.043, 0.032),
        0.022,
        BARK,
        3,
        0.30,
        [(0.36, 0.4, 0.012), (-0.10, 2.9, 0.015), (-0.47, 5.1, 0.010), (0.62, 4.0, 0.008)],
        8,
    ),
}


def chopped(x, z, r, seed):  # how far an end is taken back at each place of it
    d = np.random.default_rng(seed)
    a = d.uniform(0, 2 * np.pi)
    t = (x * np.cos(a) + z * np.sin(a)) / r  # -1 where the axe came from
    s = (-x * np.sin(a) + z * np.cos(a)) / r
    deep = np.zeros(len(x))
    for k in range(4):  # one blow, one face
        to, slant, lean = 0.52 - 0.42 * k + d.uniform(-0.08, 0.08), [0.30, 0.46, 0.62, 0.80][k], d.uniform(-0.16, 0.16)
        deep = np.maximum(deep, (to - t) * slant + s * lean * np.clip(to - t, 0, 0.3) / 0.3)
    p = np.stack([x, np.zeros(len(x)), z], 1)
    torn = lumps(p, seed + 1, 0.026, 1.0) * lumps(p, seed + 2, 0.011, 1.0)
    return r * (np.maximum(deep, 0) + 0.42 * torn * np.clip((t - 0.50) / 0.12, 0, 1))


def one(half, thick, crooked, skin, times, tile, stubs, seed, round_, rings, deep):
    a = np.linspace(0, 2 * np.pi, round_ + 1)
    y = np.linspace(-1, 1, rings)
    r = np.random.default_rng(seed)
    bend = r.uniform(0, 6.3, 4)

    def line(u):  # the middle of the wood, -1 to 1
        return crooked * np.stack(
            [np.sin(u * 2.1 + bend[0]) + 0.4 * np.sin(u * 5.3 + bend[1]), np.sin(u * 1.7 + bend[2]) + 0.4 * np.sin(u * 4.6 + bend[3])], 1
        )

    ends = []
    for k, sign in enumerate((-1, 1)):
        ends.append(lambda x, z, k=k, sign=sign: sign * (half - chopped(x, z, thick[k], seed * 10 + k)))
    way = np.stack([np.cos(a), np.sin(a)], 1)
    u = np.repeat(y, round_ + 1)
    out = np.tile(way, (rings, 1))
    base = thick[0] + (thick[1] - thick[0]) * (u + 1) / 2
    where = np.stack([out[:, 0] * base, u * half, out[:, 1] * base], 1)
    bump = 1 + lumps(where * [1, 0.35, 1], seed + 3, 0.16, 0.055) + lumps(where * [1, 0.25, 1], seed + 4, 0.05, 0.022)
    for h, w, thin in stubs:  # the wood swells where a shoot grew
        off = np.hypot(np.angle(np.exp(1j * (np.arctan2(out[:, 1], out[:, 0]) - w))) * base, (where[:, 1] - h) * 0.6)
        bump += 0.9 * thin / base * np.exp(-((off / (thin * 1.5)) ** 2))
    rad = base * bump
    x, z = out[:, 0] * rad, out[:, 1] * rad
    rim = [ends[k](way[:, 0] * rad[s], way[:, 1] * rad[s]) for k, s in ((0, slice(0, round_ + 1)), (1, slice(-round_ - 1, None)))]
    low, high = np.tile(rim[0], rings), np.tile(rim[1], rings)
    up = low + (high - low) * (u + 1) / 2
    mid = line(np.clip(up / half, -1, 1))
    p = np.stack([x + mid[:, 0], up, z + mid[:, 1]], 1)
    uv = np.stack([np.tile(a / (2 * np.pi) * times, rings), up / tile + 0.2], 1)
    f = []
    for i in range(rings - 1):
        for k in range(round_):
            q = [i * (round_ + 1) + k, i * (round_ + 1) + k + 1, (i + 1) * (round_ + 1) + k + 1, (i + 1) * (round_ + 1) + k]
            f += [[q[0], q[2], q[1]], [q[0], q[3], q[2]]]
    f = np.array(f)
    n = normals(p, f)
    bark = [(p, n, uv, np.ones((len(p), 4)), f)]
    fresh = []

    def flat(v, place, corner):  # triangles that share no point: every face of a blow is even
        t = v[corner].reshape(-1, 3, 3)
        m = unit(np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]))
        q = t.reshape(-1, 3)
        m = np.repeat(m, 3, 0)
        fresh.append((q, m, place[corner].reshape(-1, 2), np.ones((len(q), 4)), np.arange(len(q)).reshape(-1, 3)))

    for k, s in ((0, 0), (1, (rings - 1) * (round_ + 1))):
        edge = rad[s : s + round_]
        v, place = [], []
        steps = np.r_[1.0, np.linspace(0.93, 0, deep)]
        for q in steps:
            xx, zz = way[:-1, 0] * edge * q, way[:-1, 1] * edge * q
            yy = ends[k](xx, zz)
            m = line(np.clip(yy / half, -1, 1))
            v.append(np.stack([xx + m[:, 0], yy, zz + m[:, 1]], 1))
            place.append(disc(way[:-1, 0] * q, way[:-1, 1] * q, seed))  # the same rings at both ends
        v, place = np.concatenate(v), np.concatenate(place)
        t = []
        for j in range(len(steps) - 1):
            for i in range(round_):
                q = [j * round_ + i, j * round_ + (i + 1) % round_, (j + 1) * round_ + (i + 1) % round_, (j + 1) * round_ + i]
                t += [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]
        t = np.array(t)
        area = np.linalg.norm(np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]), axis=1)
        t = t[area > 1e-9]
        flat(v, place, t if k == 0 else t[:, [0, 2, 1]])
    for h, w, thin in stubs:  # cut off close to the wood
        m = line(np.array([h / half]))[0]
        d = np.array([np.cos(w), 0.45, np.sin(w)])
        d /= np.linalg.norm(d)
        side = unit(np.cross(d, [0, 1.0, 0]))
        top = np.cross(side, d)
        q = np.linspace(0, 2 * np.pi, 13)
        b = np.interp(h, [-half, half], thick)
        c0 = np.array([m[0], h, m[1]]) + np.array([np.cos(w), 0, np.sin(w)]) * b * 0.9
        rows = [
            c0 + (np.cos(q)[:, None] * side + np.sin(q)[:, None] * top) * thin * g + d * o
            for g, o in ((1.25, 0.0), (1.0, thin * 0.9), (0.95, b * 0.1 + thin * 1.7))
        ]
        v = np.concatenate(rows)
        g = []
        for i in range(2):
            for j in range(12):
                e = [i * 13 + j, i * 13 + j + 1, (i + 1) * 13 + j + 1, (i + 1) * 13 + j]
                g += [[e[0], e[1], e[2]], [e[0], e[2], e[3]]]
        g = np.array(g)
        n = normals(v, g)
        if ((v - c0) * n).sum() < 0:
            g, n = g[:, [0, 2, 1]], -n
        bark.append((v, n, np.stack([np.tile(q / 6.2832 * 0.2 * times + 0.3, 3), v[:, 1] / tile], 1), np.ones((len(v), 4)), g))
        v = np.concatenate([rows[-1][:-1], rows[-1][:-1].mean(0, keepdims=True) + d * thin * 0.1])
        t = np.array([[i, (i + 1) % 12, 12] for i in range(12)])
        m = np.cross(v[t[0, 1]] - v[t[0, 0]], v[t[0, 2]] - v[t[0, 0]])
        flat(v, disc(np.r_[np.cos(q[:-1]), 0], np.r_[np.sin(q[:-1]), 0], h), t if m @ d > 0 else t[:, [0, 2, 1]])

    def together(some):
        first = np.cumsum([0] + [len(s[0]) for s in some])
        f = np.concatenate([s[4] + first[i] for i, s in enumerate(some)])
        return (*(np.concatenate([s[k] for s in some]) for k in range(4)), f[:, [0, 2, 1]])  # the engine turns the other way

    return {skin: together(bark), WOOD: together(fresh)}


def levels(name):
    half, thick, crooked, skin, times, tile, stubs, seed = LOGS[name]
    return [one(half, thick, crooked, skin, times, tile, stubs, seed, *k) for k in ((40, 34, 9), (14, 10, 4))]
