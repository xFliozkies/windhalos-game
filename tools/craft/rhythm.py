"""What a machine would do evenly, a human does not: movements that repeat get uneven gaps, and the back works along with the arms.
Only the time is bent, never a pose: whatever touches or does not touch stays so."""

import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import gaussian_filter1d


class Rhythm:
    def __init__(self, end, knots):  # (second as it was worked out, second as it is played), in order
        a, b = np.array([(0.0, 0.0), *knots, (end, end)]).T
        self.new, self.old = PchipInterpolator(a, b), PchipInterpolator(b, a)

    def __call__(self, s):  # when does it happen now?
        return float(self.new(s))

    def of(
        self, rows, rate, turns=()
    ):  # moments by how they were worked out -> as they are played. turns: columns where a turn (4 numbers) begins
        n = len(rows)
        x = np.clip(self.old(np.arange(n) / rate) * rate, 0, n - 1.001)
        i = x.astype(int)
        out = rows[i] + (rows[i + 1] - rows[i]) * (x - i)[:, None]
        for o in turns:
            out[:, o : o + 4] /= np.linalg.norm(out[:, o : o + 4], axis=1)[:, None]
        return out


def gaps(begin, end, shares):  # so many equal pieces of the time from begin to end -> pieces of these shares: [(old, new)]
    s = np.array(shares, float) / np.sum(shares)
    n = len(s)
    return [(begin + (end - begin) * (k + 1) / n, begin + (end - begin) * s[: k + 1].sum()) for k in range(n)]


HANDS = (3, 34)  # where the turns stand in a moment of both hands (62 numbers)


def back(rows, rate, more=None, gain=1.0, most=9):
    """How the back works along, for whoever sees it from outside: radians, the right shoulder back, forward, over to the right (figure/arms.gd).
    It follows from the hands: what they do slowly the arms do alone, for what is quick and wide the shoulders go along, a little ahead of the hands"""
    left, right = rows[:, [0, 1, 2]] * [-1, 1, 1], rows[:, [31, 32, 33]]
    quick = lambda p: gaussian_filter1d(p, 0.04 * rate, axis=0) - gaussian_filter1d(p, 0.9 * rate, axis=0)  # noqa: E731
    a, b = quick(left), quick(right)
    t = np.arange(len(rows)) / rate
    turn = 75 * (b[:, 2] - a[:, 2]) + 0.8 * np.sin(t * 0.9)
    lean = -55 * (a[:, 2] + b[:, 2]) - 45 * (a[:, 1] + b[:, 1]) + 0.9 * np.sin(t * 1.7 + 1)
    side = -55 * (b[:, 1] - a[:, 1]) + 25 * (a[:, 0] + b[:, 0]) + 0.6 * np.sin(t * 1.2 + 2)
    q = np.stack([turn, lean, side], 1)
    q = np.roll(q, -int(0.05 * rate), axis=0)
    q = most * np.tanh(q * gain / most)  # most: degrees
    if more is not None:
        q = q + more
    ends = np.clip(np.minimum(t, t[-1] - t) / 0.3, 0, 1)[:, None]
    return np.radians(gaussian_filter1d(q, 0.03 * rate, axis=0) * ends).astype("<f4")
