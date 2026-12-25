"""Do the hands go through each other? Asked of the real skin, not of rods in its place.
deep(): millimetres by which any point of one skin lies inside the other; crossings(): the edges of one net that cut a triangle of the other. No crossing = nothing goes through."""

import igl
import numpy as np
from model import COUNT, FINGERS, FIRST, HALF, Glb, Hand, Sleeve, fingers, half, swing, turn, unit


def closed(v, t):  # the glove is open at the wrist: a lid makes it a body with an inside
    key = np.unique(np.round(v * 2e4).astype(int), axis=0, return_index=True, return_inverse=True)
    one, back = key[1], key[2].ravel()
    t = back[t]
    t = t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]
    e = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]])
    have = {(a, b) for a, b in e}
    rim = [(b, a) for a, b in e if (b, a) not in have]
    if rim:
        c = len(one)
        t = np.concatenate([t, [[a, b, c] for a, b in rim]])
    return one, t, np.array(sorted({a for x in rim for a in x}), int)


class Body:  # a hand with sleeve, ready to be put anywhere
    def __init__(self, glb, side):
        self.s = 1.0 if side == "Right" else -1.0
        self.hand = Hand(
            glb, "Right"
        )  # the left hand is the right one in a mirror, to the last point: then two hands that both keep off the mirror never meet
        self.sleeve = Sleeve(glb, "Right", self.hand)
        h = self.hand
        self.one, self.net, self.rim = closed(h.v, h.tris)
        self.v, self.w = h.v[self.one], h.w[self.one]
        # which finger a point belongs to, and how far out: roots lie side by side and may touch
        self.of = np.full(len(self.v), -1)
        out = np.zeros((len(self.v), 5))
        for i, k in enumerate(FIRST):
            helpers = [19 + HALF.index(k + 1), 19 + HALF.index(k + 2)]
            out[:, i] = self.w[:, [k + 1, k + 2] + helpers].sum(1)
            if i:
                out[:, i] += self.w[:, k] * (((h.heads[k, 2] - self.v[:, 2]) > 0.026) & (self.w[:, k] > 0.9))
        m = out.max(1) > 0.6
        self.of[m] = out.argmax(1)[m]
        self.rest = []  # the hand without one finger, closed again where that was
        where = np.concatenate([self.of, [-1]])
        for i in range(5):
            t = self.net[~(where[self.net] == i).any(1)]
            e = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]])
            have = {(x, y) for x, y in e}
            rim = [(y, x) for x, y in e if (y, x) not in have]
            c = len(self.v) + 1
            self.rest.append((np.array([x for x, _ in rim]), np.concatenate([t, [[x, y, c] for x, y in rim]])))

    def pose(self, place, turn_, elbow, at, cup):  # as in the game: place and elbow in metres, everything as if it were a right hand
        h = self.hand
        t = fingers(h.axes, h.thumb[0], at, cup)
        t[0] = wrist(turn_.T @ unit(np.asarray(place) - elbow))
        r, p = h.place(t, h.heads)
        rr = np.einsum("ij,bjk->bik", turn_, r)
        pp = p @ turn_.T + place
        a = np.einsum("nb,bij->nij", self.w, rr)
        v = np.einsum("nij,nj->ni", a, self.v) + self.w @ (pp - np.einsum("bij,bj->bi", rr, h.rest))
        return Placed(self, v, rr, pp)


def wrist(l):  # the elbow is a wish: a wrist bends only so far
    bend = np.clip(np.arctan2(l[1], -l[2]), -1.152, 0.960)
    side = np.clip(np.arcsin(np.clip(l[0], -1, 1)), -0.593, 0.384)
    return swing(np.array([0, 0, -1.0]), np.array([np.sin(side), np.cos(side) * np.sin(bend), -np.cos(side) * np.cos(bend)]))


class Placed:
    def __init__(self, body, v, r, p):
        self.b, self.v, self.r, self.p = body, v, r, p
        self.m = np.array([body.s, 1, 1])
        self.world = v * self.m
        n = body.net
        self.net = n if body.s > 0 else n[:, ::-1]
        lid = self.world[body.rim].mean(0)
        self.solid = np.concatenate([self.world, [lid]])

    def arm(self, q):  # places in the world -> on the straight forearm
        return (q * self.m - self.p[1]) @ self.r[0]


def inside(p, v, t):  # metres by which points lie in a closed body; outside negative
    lo, hi = v[np.unique(t)].min(0) - 0.012, v[np.unique(t)].max(0) + 0.012
    out = np.full(len(p), -0.012)
    m = ((p > lo) & (p < hi)).all(1)
    if m.any():
        s = igl.signed_distance(p[m], v, t, sign_type=igl.SIGNED_DISTANCE_TYPE_FAST_WINDING_NUMBER)[0]
        out[m] = -np.asarray(s)
    return out


def between(a, b):  # two hands: how deep each point of a lies in b and in its sleeve, and the other way
    out = []
    for x, y in ((a, b), (b, a)):
        d = np.maximum(inside(x.world, y.solid, y.net), y.b.sleeve.deep(y.arm(x.world)))
        out.append(d)
    q = (a.b.sleeve.v @ a.r[0].T + a.p[1]) * a.m
    out.append(b.b.sleeve.deep(b.arm(q)))
    return out


def own(a):  # one hand: each finger against everything else of it, palm included
    out = np.full(len(a.v), -0.012)
    for i in range(5):
        p = np.nonzero(a.b.of == i)[0]
        one, net = a.b.rest[i]
        v = np.concatenate([a.v, [a.v[a.b.rim].mean(0)], [a.v[one].mean(0)]])
        out[p] = inside(a.v[p], v, net)
    return out


def crossings(v1, t1, v2, t2):  # edges of the first net through triangles of the second
    e = np.unique(np.sort(np.concatenate([t1[:, [0, 1]], t1[:, [1, 2]], t1[:, [2, 0]]]), axis=1), axis=0)
    a, b = v1[e[:, 0]], v1[e[:, 1]]
    lo, hi = v2[t2].min(1), v2[t2].max(1)
    m = ((np.minimum(a, b) < hi.max(0)) & (np.maximum(a, b) > lo.min(0))).all(1)
    a, b = a[m], b[m]
    k = ((hi > np.minimum(a, b).min(0)) & (lo < np.maximum(a, b).max(0))).all(1) if len(a) else np.zeros(len(t2), bool)
    t, lo, hi = t2[k], lo[k], hi[k]
    if not len(a) or not len(t):
        return 0
    i, j = np.nonzero(((np.minimum(a, b)[:, None] <= hi[None]) & (np.maximum(a, b)[:, None] >= lo[None])).all(2))
    p, d = a[i], b[i] - a[i]
    v0 = v2[t[j, 0]]
    e1, e2 = v2[t[j, 1]] - v0, v2[t[j, 2]] - v0
    h = np.cross(d, e2)
    det = np.einsum("ij,ij->i", e1, h)
    det = np.where(np.abs(det) < 1e-18, np.inf, det)
    s = p - v0
    u = np.einsum("ij,ij->i", s, h) / det
    q = np.cross(s, e1)
    w = np.einsum("ij,ij->i", d, q) / det
    x = np.einsum("ij,ij->i", e2, q) / det
    return int(((u >= 0) & (w >= 0) & (u + w <= 1) & (x >= 0) & (x <= 1)).sum())


def through(a, b):  # both ways, the skins of two hands
    v1, v2 = a.world, b.world
    n = [t[(t < len(v)).all(1)] for t, v in ((a.net, v1), (b.net, v2))]
    return crossings(v1, n[0], v2, n[1]) + crossings(v2, n[1], v1, n[0])
