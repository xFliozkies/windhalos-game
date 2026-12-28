"""The poses of the ritual. What is wanted stands here; solve() finds the nearest pose in which nothing goes through anything and every joint stays in what a human hand can do.
Written for a right hand (the left is its mirror): wrist, elbow in metres before the eyes; fing: where the fingers point; back: where the back of the hand looks.
Fingers: [bend of the root, to the side (+ toward the little finger), middle joint, end joint]; thumb: [away from the fingers (-), forward out of the palm, middle, end].
touch: these fingers meet those of the other hand; meet: the hands touch somewhere."""

import json
import sys
from concurrent.futures import ProcessPoolExecutor
from multiprocessing import get_all_start_methods, get_context
from pathlib import Path

import numpy as np
from collide import Body, between, own, through
from model import GAME, FINGERS, Glb, turn, unit
from scipy.optimize import least_squares

HERE = Path(__file__).parent
LOW = np.array([[-30, -45, -5, -10], [-12, -14, 0, 0], [-12, -10, 0, 0], [-12, -10, 0, 0], [-12, -14, 0, 0]], float)
HIGH = np.array([[32, 45, 55, 75], [92, 12, 105, 70], [92, 10, 108, 70], [92, 12, 108, 70], [92, 20, 105, 70]], float)
FLAT, CURL = [2, 0, 5, 3], [80, 0, 92, 45]


def F(thumb, index, middle, ring, pinky):
    return [thumb, index, middle, ring, pinky]


def basis(fing, back):
    z = -unit(np.array(fing, float))
    y = np.array(back, float)
    y = unit(y - z * float(y @ z))
    return np.stack([np.cross(y, z), y, z], 1)


def before(light, fing, back):  # the wrist of a hand whose hollow lies at this place (hollow() in gestures.gd): there the light is
    return (np.array(light) - basis(fing, back) @ [0, -0.046, -0.064]).tolist()


CLAW = F([-16, 16, 22, 36], [6, -9, 46, 32], [3, -2, 42, 30], [8, 5, 46, 32], [15, 13, 48, 32])
UNDER = dict(  # the left hand lies open, and something falls on it
    wrist=[0.075, -0.165, -0.45], elbow=[0.32, -0.36, -0.22], fing=[-0.95, 0.15, -0.20], back=[0, -0.8, -0.6],
    at=F([-10, -6, 8, 8], [4, -4, 8, 5], [4, -1, 8, 5], [5, 2, 8, 5], [6, 6, 9, 6]), cup=3)  # fmt: skip

PINCH = F([-6, 22, 20, 30], [46, -4, 44, 26], [62, 0, 70, 42], [70, 2, 76, 45], [74, 3, 78, 45])
BACK = dict(  # the left hand lies palm down, its back open to the blow
    wrist=[0.085, -0.130, -0.43], elbow=[0.33, -0.30, -0.20], fing=[-0.95, 0.10, -0.25], back=[0.05, 0.86, 0.50],
    at=F([-4, -14, 8, 8], [8, -3, 12, 7], [9, -1, 13, 8], [10, 2, 14, 8], [12, 5, 15, 9]), cup=3)  # fmt: skip


WANT = {
    # after the seals: claws toward the stone, they pull at something heavy
    "grasp": dict(
        wrist=before([0.165, -0.065, -0.50], [-0.22, 0.90, -0.25], [0.34, 0.24, 0.90]), elbow=[0.36, -0.40, -0.26], fing=[-0.22, 0.90, -0.25], back=[0.34, 0.24, 0.90],
        at=CLAW, cup=7,
        left=dict(wrist=before([0.165, -0.095, -0.50], [-0.14, 0.90, -0.32], [0.38, 0.28, 0.88]), fing=[-0.14, 0.90, -0.32], back=[0.38, 0.28, 0.88])),
    # one hand from above, one from below: they force together what lies between them
    "press": dict(
        wrist=before([0.128, -0.045, -0.495], [-0.30, 0.78, -0.55], [0.82, 0.48, 0.30]), elbow=[0.40, -0.34, -0.24], fing=[-0.30, 0.78, -0.55], back=[0.82, 0.48, 0.30],
        at=CLAW, cup=8,
        left=dict(wrist=before([0.128, -0.115, -0.495], [0.10, 0.70, -0.70], [0.90, -0.28, 0.32]), elbow=[0.36, -0.43, -0.22], fing=[0.10, 0.70, -0.70], back=[0.90, -0.28, 0.32])),
    # the word leaves: one palm thrust at the stone, the other hand braces behind it
    "push": dict(
        wrist=before([0.092, -0.045, -0.605], [-0.12, 0.97, 0.10], [0.10, -0.12, 0.98]), elbow=[0.25, -0.33, -0.30], fing=[-0.12, 0.97, 0.10], back=[0.10, -0.12, 0.98],
        at=F([-18, -4, 6, 6], [-4, -9, 12, 6], [-5, -2, 9, 5], [-3, 5, 12, 6], [0, 13, 16, 9]), cup=2,
        left=dict(wrist=before([0.135, -0.125, -0.50], [-0.30, 0.86, -0.30], [0.42, 0.22, 0.88]), elbow=[0.34, -0.42, -0.22], fing=[-0.30, 0.86, -0.30], back=[0.42, 0.22, 0.88], at=CLAW)),
    "palms": dict(
        wrist=[0.035, -0.165, -0.40], elbow=[0.31, -0.34, -0.30], fing=[-0.05, 0.96, -0.25], back=[0.98, 0.05, 0],
        at=F([12, -30, 5, 5], FLAT, FLAT, FLAT, FLAT), cup=2, touch=["thumb", "index", "middle", "ring", "pinky"], mirror=True),
    "shard": dict(
        wrist=[0.085, -0.15, -0.39], elbow=[0.27, -0.35, -0.24], fing=[-0.36, 0.90, -0.25], back=[0.92, 0.36, 0.1],
        at=F([0, -12, 5, 5], [2, 2, 8, 4], [2, 0, 8, 4], [80, 0, 92, 45], [80, 0, 92, 45]), cup=4, touch=["thumb", "index", "middle"], mirror=True),
    "blades": dict(
        wrist=[-0.030, -0.125, -0.455], elbow=[0.20, -0.32, -0.29], fing=[-0.35, 0.93, -0.1], back=[0.25, 0, 0.97],
        at=F([10, 32, 25, 35], [0, 3, 3, 2], [0, -3, 3, 2], [80, 0, 92, 45], [80, 0, 92, 45]), cup=6,
        left=dict(wrist=[-0.030, -0.135, -0.350], elbow=[0.21, -0.32, -0.20])),
    "window": dict(
        wrist=[0.125, -0.10, -0.41], elbow=[0.28, -0.32, -0.2], fing=[-0.45, 0.86, -0.22], back=[0.1, 0.25, 0.96],
        at=F([-14, -10, 5, 5], [2, -12, 6, 3], [3, -3, 8, 4], [5, 4, 9, 5], [8, 10, 10, 6]), cup=0, touch=["thumb", "index"], mirror=True),
    "hook": dict(
        wrist=[0.128, -0.085, -0.435], elbow=[0.33, -0.30, -0.27], fing=[-0.98, 0.1, 0.0], back=[0, 0.1, -1],
        at=F([-5, -5, 10, 10], [15, 0, 68, 42], [15, 0, 68, 42], [15, 0, 68, 42], [15, 0, 68, 42]), cup=4,
        left=dict(wrist=[0.128, -0.075, -0.360], elbow=[0.36, -0.20, -0.24], back=[0, 0.1, 1]), near=True),
    "heart": dict(
        wrist=[0.085, -0.19, -0.385], elbow=[0.30, -0.38, -0.25], fing=[-0.86, 0.46, -0.20], back=[0.12, -0.1, -0.98],
        at=F([-5, -5, 8, 8], [10, 0, 14, 8], [11, 0, 14, 8], [12, 0, 15, 9], [13, 0, 16, 10]), cup=8,
        left=dict(wrist=[0.10, -0.205, -0.315], elbow=[0.31, -0.40, -0.19])),
    # "tak", break! Its only seal: the edge of one hand falls on the palm of the other. No other word has it
    "chop": dict(
        wrist=[0.075, -0.088, -0.354], elbow=[0.30, -0.31, -0.19], fing=[-0.30, 0.57, -0.76], back=[0.95, 0.18, -0.24],
        at=F([8, -14, 6, 6], [2, 2, 6, 4], [2, 0, 6, 4], [2, -2, 6, 4], [2, -4, 6, 4]), cup=2, meet=True, left=UNDER),
    # "take", break, all of you! Its only seal: five fingertips stand on the palm of the other hand, one for each blow
    "five": dict(
        wrist=[0.062, 0.022, -0.375], elbow=[0.32, -0.10, -0.16], fing=[-0.45, -0.55, -0.70], back=[0.25, 0.70, -0.66],
        at=F([-3, -8, 14, 20], [28, -10, 26, 14], [28, -2, 28, 15], [28, 6, 28, 15], [28, 15, 26, 14]), cup=3, meet=True, left=UNDER),
    # then a small word stands on each fingertip, the hand drawn across to the other side
    "fan": dict(
        wrist=[0.105, -0.155, -0.44], elbow=[0.30, -0.36, -0.20], fing=[-0.30, 0.92, -0.20], back=[0.20, 0.18, 0.96],
        at=F([-24, -6, 4, 4], [2, -12, 8, 5], [2, -3, 8, 5], [3, 7, 9, 5], [4, 17, 10, 6]), cup=0,
        left=dict(wrist=[0.215, -0.215, -0.43], elbow=[0.34, -0.42, -0.20], fing=[-0.40, 0.55, -0.70], back=[0.55, 0.70, 0.35], at=F([-6, 4, 10, 10], [20, -3, 26, 15], [24, 0, 30, 17], [28, 3, 32, 18], [32, 6, 32, 18]), cup=6)),
    # and the arm sweeps them out over the land
    "swept": dict(
        wrist=[0.285, -0.105, -0.53], elbow=[0.34, -0.34, -0.26], fing=[0.42, 0.66, -0.58], back=[-0.10, 0.62, 0.72],
        at=F([-24, -8, 3, 3], [-6, -12, 5, 3], [-6, -3, 5, 3], [-5, 7, 6, 3], [-4, 18, 7, 4]), cup=0,
        left=dict(wrist=[0.245, -0.235, -0.39], elbow=[0.35, -0.44, -0.18], fing=[-0.30, 0.50, -0.78], back=[0.60, 0.70, 0.30], at=F([-6, 4, 10, 10], [24, -3, 30, 17], [28, 0, 34, 19], [32, 3, 36, 20], [36, 6, 36, 20]), cup=6)),
    # "taki", it will break. Its only seal: one hand laid flat upon the other, and something is hidden between them
    "cover": dict(
        wrist=[0.088, -0.098, -0.453], elbow=[0.32, -0.24, -0.16], fing=[-0.95, -0.12, 0.16], back=[0, 0.8, 0.6],
        at=F([-6, -12, 6, 6], [3, -3, 6, 4], [3, -1, 6, 4], [4, 2, 6, 4], [5, 6, 7, 5]), cup=2, meet=True, left=UNDER),
    # the palm hangs over the land, the word burns beneath it
    "bury": dict(
        wrist=[0.105, -0.095, -0.47], elbow=[0.33, -0.26, -0.20], fing=[-0.35, 0.12, -0.92], back=[0.10, 0.97, 0.10],
        at=F([-22, -4, 6, 6], [-4, -11, 10, 6], [-4, -3, 10, 6], [-3, 6, 11, 6], [-2, 15, 12, 7]), cup=0,
        left=dict(wrist=[0.215, -0.215, -0.43], elbow=[0.34, -0.42, -0.20], fing=[-0.40, 0.55, -0.70], back=[0.55, 0.70, 0.35], at=F([-6, 4, 10, 10], [20, -3, 26, 15], [24, 0, 30, 17], [28, 3, 32, 18], [32, 6, 32, 18]), cup=6)),
    # and presses it into the ground
    "buried": dict(
        wrist=[0.105, -0.195, -0.55], elbow=[0.31, -0.30, -0.24], fing=[-0.28, 0.10, -0.95], back=[0.08, 0.98, 0.08],
        at=F([-24, -4, 4, 4], [-6, -12, 6, 4], [-6, -3, 6, 4], [-5, 7, 7, 4], [-4, 17, 8, 5]), cup=0,
        left=dict(wrist=[0.215, -0.215, -0.43], elbow=[0.34, -0.42, -0.20], fing=[-0.40, 0.55, -0.70], back=[0.55, 0.70, 0.35], at=F([-6, 4, 10, 10], [20, -3, 26, 15], [24, 0, 30, 17], [28, 3, 32, 18], [32, 6, 32, 18]), cup=6)),
    # "taku", do not break! Its only seal: both hands closed, the forearms crossed before the chest. So they stand as long as it holds
    "cross": dict(
        wrist=[-0.045, -0.085, -0.50], elbow=[0.21, -0.30, -0.32], fing=[-0.62, 0.66, -0.42], back=[0.10, -0.45, -0.88],
        at=F([27.7, 10.4, 22.4, 50], [79, 0, 62.7, 42], [78.6, 0.3, 53, 43], [82.7, 1.1, 54.2, 44], [76.9, -1, 83, 43]), cup=4,
        left=dict(wrist=[-0.045, -0.100, -0.385], elbow=[0.21, -0.315, -0.215])),
    # "gar", burn! Its only seal: the hand holds something small between thumb and finger and strikes it across the back of the other hand, like a match. First it is set on near the wrist ...
    "match": dict(
        wrist=[0.030, 0.000, -0.360], elbow=[0.32, -0.12, -0.14], fing=[-0.62, -0.52, -0.58], back=[0.30, 0.62, -0.72],
        at=PINCH, cup=5, meet=True, left=BACK),
    # ... then it has run over the knuckles, and burns
    "struck": dict(
        wrist=[0.115, 0.000, -0.395], elbow=[0.36, -0.12, -0.16], fing=[-0.62, -0.52, -0.58], back=[0.30, 0.62, -0.72],
        at=PINCH, cup=5, meet=True, left=BACK),
    # the arm throws the word forward, low over the land, and stays stretched out while it leads the fire
    "lash": dict(
        wrist=[0.095, -0.120, -0.60], elbow=[0.28, -0.26, -0.26], fing=[-0.22, 0.10, -0.97], back=[0.30, 0.94, 0.05],
        at=F([-20, -6, 6, 6], [-2, -11, 10, 6], [-2, -3, 10, 6], [0, 5, 12, 7], [3, 13, 14, 9]), cup=0,
        left=dict(wrist=[0.215, -0.215, -0.40], elbow=[0.34, -0.42, -0.18], fing=[-0.40, 0.55, -0.70], back=[0.55, 0.70, 0.35], at=F([-6, 4, 10, 10], [20, -3, 26, 15], [24, 0, 30, 17], [28, 3, 32, 18], [32, 6, 32, 18]), cup=6)),
    # "ren", speak! Its only seal: both hands are cupped to an open mouth, the fingertips meet above, the thumbs below
    "mouth": dict(
        wrist=[0.092, -0.150, -0.41], elbow=[0.29, -0.35, -0.22], fing=[0.02, 0.86, -0.50], back=[0.96, 0.10, 0.22],
        at=F([-16, 0, 6, 8], [36, -3, 42, 24], [36, 0, 42, 24], [36, 3, 42, 24], [37, 7, 42, 24]), cup=3, touch=["index", "middle"], mirror=True),
    # the breath is drawn in: both palms before the chest, turned to the land
    "breath": dict(
        wrist=[0.140, -0.165, -0.375], elbow=[0.33, -0.36, -0.12], fing=[-0.22, 0.93, -0.28], back=[0.16, 0.26, 0.95],
        at=F([-22, -6, 5, 5], [14, -9, 24, 14], [15, -2, 24, 14], [17, 5, 25, 14], [20, 13, 26, 15]), cup=1, touch=[], mirror=True),
    # and both palms push the voice out over the land
    "shout": dict(
        wrist=[0.120, -0.120, -0.590], elbow=[0.27, -0.30, -0.28], fing=[0.10, 0.97, 0.12], back=[0.10, -0.14, 0.98],
        at=F([-22, -4, 5, 5], [-5, -12, 10, 6], [-6, -3, 8, 5], [-4, 7, 10, 6], [-1, 17, 13, 8]), cup=1, touch=[], mirror=True),
    # or, as it is thrown since 2026-12-28: both palms strike it into the ground
    "slam": dict(
        wrist=[0.125, -0.320, -0.600], elbow=[0.30, -0.40, -0.26], fing=[-0.12, 0.05, -0.99], back=[0.04, 0.99, 0.05],
        at=F([-26, -4, 4, 4], [-5, -13, 7, 4], [-6, -4, 6, 4], [-5, 7, 7, 4], [-3, 18, 9, 5]), cup=0, touch=[], mirror=True),
    # "rin rag", wake, Wrath! Three seals of its own. The clouds over the earth, and between them the light
    "sky": dict(
        wrist=[0.095, -0.055, -0.43], elbow=[0.34, -0.25, -0.24], fing=[-0.96, 0.10, -0.18], back=[0.08, 0.95, 0.30],
        at=F([-8, 6, 10, 10], [8, -6, 12, 7], [9, -1, 12, 7], [10, 4, 13, 8], [12, 9, 14, 9]), cup=6,
        left=dict(wrist=[0.095, -0.185, -0.43], elbow=[0.33, -0.38, -0.22], fing=[-0.96, 0.10, -0.18], back=[-0.08, -0.95, -0.30])),
    # thunder: a fist on the palm
    "drum": dict(
        wrist=[0.060, -0.074, -0.367], elbow=[0.30, -0.30, -0.19], fing=[-0.30, 0.57, -0.76], back=[0.95, 0.18, -0.24],
        at=F([27.7, 10.4, 22.4, 50], [79, 0, 62.7, 42], [78.6, 0.3, 53, 43], [82.7, 1.1, 54.2, 44], [76.9, -1, 83, 43]), cup=4, meet=True, left=UNDER),
    # and the sign by which one knows it from afar: the horns of the storm
    "horns": dict(
        wrist=[0.105, -0.135, -0.41], elbow=[0.29, -0.35, -0.22], fing=[-0.10, 0.97, -0.20], back=[0.10, 0.22, 0.97],
        at=F([-16, -8, 5, 5], [2, -6, 5, 3], [82, 0, 94, 46], [82, 0, 94, 46], [2, 13, 6, 4]), cup=2, touch=["thumb"], mirror=True),
    # "tak mor", break the land! The land lies whole: two flat hands beside each other. Then they are torn apart
    "land": dict(
        wrist=[0.052, -0.150, -0.36], elbow=[0.24, -0.33, -0.20], fing=[-0.14, 0.34, -0.93], back=[0.02, 0.94, 0.34],
        at=F([-2, -14, 6, 6], [4, 0, 8, 5], [4, 0, 8, 5], [5, 1, 8, 5], [6, 3, 9, 6]), cup=2, touch=["index"], mirror=True),
    # "rag mulu", Wrath does not sleep: an open eye
    "eye": dict(
        wrist=[0.108, -0.135, -0.41], elbow=[0.29, -0.35, -0.22], fing=[-0.30, 0.92, -0.24], back=[0.12, 0.24, 0.96],
        at=F([-12, 14, 14, 22], [34, -4, 30, 18], [6, 0, 10, 6], [0, 6, 8, 5], [-4, 14, 8, 5]), cup=2, touch=["thumb", "index"], mirror=True),
    "away": dict(
        wrist=[0.23, -0.50, -0.30], elbow=[0.34, -0.72, -0.05], fing=[-0.12, 0.24, -0.96], back=[0.55, 0.8, 0.1],
        at=F([5, 0, 10, 10], [18, -2, 24, 14], [22, 0, 28, 16], [26, 3, 30, 17], [30, 6, 30, 17]), cup=6),
}  # fmt: skip


BODY = None


def bodies():
    global BODY
    if BODY is None:
        g = Glb(GAME / "assets/figure/character.glb")
        BODY = [Body(g, "Left"), Body(g, "Right")]
    return BODY


def start(want, i):  # one hand as wanted: place, turn, elbow, angles
    d = dict(want, **(want.get("left", {}) if i == 0 else {}))
    return np.array(d["wrist"], float), basis(d["fing"], d["back"]), np.array(d["elbow"], float), np.array(d["at"], float), d["cup"]


STEP = np.concatenate([[0.012] * 3, [7.0] * 3, [0.03] * 3, np.tile([9.0, 6.0, 9.0, 9.0], 5)])


def moved(first, x):  # x: how far from what is wanted, in units of what one gives up gladly
    x = x * STEP
    a = np.linalg.norm(x[3:6])
    r = turn(x[3:6], a) if a > 1e-9 else np.eye(3)
    return first[0] + x[:3], r @ first[1], first[2] + x[6:9], first[3] + x[9:].reshape(5, 4), first[4]


GAP = 0.0006  # metres that stay free between skins


COST = None  # of the pose that is being solved: the helpers of its pool have it from the moment they are born


def ask(x):
    return COST(x)


def solve(name, quick=False):  # quick: one pose, its slopes worked out side by side
    global COST
    want, both = WANT[name], bodies()
    mirror = "left" not in want
    use = [1] if mirror else [0, 1]
    first = {i: start(want, i) for i in use}
    scale = STEP[9:].reshape(5, 4)
    lo = np.concatenate([np.concatenate([[-4.0] * 9, ((LOW - first[i][3]) / scale).ravel()]) for i in use])
    hi = np.concatenate([np.concatenate([[4.0] * 9, ((HIGH - first[i][3]) / scale).ravel()]) for i in use])
    n = len(STEP)

    def cost(x):
        q = [moved(first[i], x[k * n : k * n + n]) for k, i in enumerate(use)]
        h = [both[i].pose(*q[k]) for k, i in enumerate(use)]
        out = [x * 0.5]
        for k, a in enumerate(h):
            out.append(np.maximum(own(a) + GAP * 0.3, 0) * 2500)
            e = q[k][3]
            out.append((e[1:, 3] - 0.6 * e[1:, 2]) / 25)  # the end joint of a finger follows its middle joint
        if want.get("mirror"):  # the other hand is a picture in a mirror: nothing may reach beyond it
            a = h[0]
            v = a.world[:, 0]
            out.append(np.maximum(GAP / 2 - v, 0) * 2500)
            s = (a.b.sleeve.v @ a.r[0].T + a.p[1])[:, 0]
            out.append(np.maximum(0.001 - s, 0) * 400)
            out.append([(v[a.b.of == FINGERS.index(f)].min() - GAP / 2) * 600 for f in want["touch"]])
        elif not mirror:
            ds = between(*h)
            for d in ds:
                out.append(np.maximum(d + GAP, 0) * 1500)
            if want.get("meet"):
                out.append([(max(ds[0].max(), ds[1].max()) + GAP * 1.5) * 500])
        return np.concatenate([np.atleast_1d(o) for o in out])

    x = np.clip(np.zeros(n * len(use)), lo + 1e-3, hi - 1e-3)
    COST = cost
    pool = get_context("fork").Pool(6) if quick and "fork" in get_all_start_methods() else None

    def slopes(x):
        step = np.where(x >= 0, 1, -1) * 2e-2 * np.maximum(np.abs(x), 0.5)
        step = np.where((x + step > hi) | (x + step < lo), -step, step)
        all_ = np.array(pool.map(ask, [x] + [x + step * (np.arange(len(x)) == k) for k in range(len(x))], chunksize=2))
        return (all_[1:] - all_[0]).T / step

    r = least_squares(
        cost,
        x,
        jac=slopes if pool else "2-point",
        bounds=(lo, hi),
        diff_step=None if pool else 2e-2,
        max_nfev=16,
        method="trf",
        x_scale=1.0,
    )
    if pool:
        pool.terminate()
    out = [moved(first[i], r.x[k * n : k * n + n]) for k, i in enumerate(use)]
    if mirror:
        out = [out[0], out[0]]
    return name, out


def judge(q):
    both = bodies()
    h = [both[i].pose(*q[i]) for i in (0, 1)]
    d = between(*h)
    return h, dict(
        hands=max(d[0].max(), d[1].max()) * 1e3, sleeves=d[2].max() * 1e3, own=max(own(a).max() for a in h) * 1e3, cuts=through(*h)
    )


def pack(q):
    return [[p.tolist(), t.tolist(), e.tolist(), at.tolist(), float(c)] for p, t, e, at, c in q]


def unpack(q):
    return [(np.array(p), np.array(t), np.array(e), np.array(at), c) for p, t, e, at, c in q]


if __name__ == "__main__":
    names = sys.argv[1].split(",") if len(sys.argv) > 1 else list(WANT)
    path = HERE / "solved.json"
    done = json.loads(path.read_text()) if path.exists() else {}
    with ProcessPoolExecutor(6) as pool:
        for name, q in [solve(names[0], True)] if len(names) == 1 else pool.map(solve, names):
            done[name] = pack(q)
            _, j = judge(q)
            print(f"{name:8s} " + "  ".join(f"{k} {v:.2f}" for k, v in j.items()), flush=True)
    path.write_text(json.dumps(done))
