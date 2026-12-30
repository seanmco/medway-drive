# The side streets and estates of Grain (Isle of Grain): shared, repeated house types on the mapped footprints. Placed by
# scripts/lm_sv_grain_homes.gd. Surfaces: see lm_sv_grain_homes_kit.py. Every type is written near and "_far".
# Run: blender-launcher.exe --background --python tools/blender/lm_sv_grain_homes.py [-- name ...]   (log beside this file)
# Each type says what it rests on: the dated DESKTOP section of the Grain survey, or (where it says so) only the mapped plan
# and measured heights. Several types are shared with the grain-village package; pair_a() is type A of the Knights Road
# survey, mansard() its type D, which is TYPE M of the Grain survey.
import os, sys, traceback

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import kit
importlib.reload(kit)
import lm_sv_grain_homes_kit as K
importlib.reload(K)
from lm_sv_grain_homes_kit import *

P = "lm_sv_grain_homes_"
LOG = os.path.join(kit.HERE, "lm_sv_grain_homes.log")
RED_STACK = "ch_brick_old"


# shared with the grain-village package

def hood(x, y, w, d, z, col, t=0.14, brackets=True):
    """A flat door canopy."""
    box(col, x - w / 2, x + w / 2, y, y + t, z, z + d)
    if brackets and not S["far"]:
        for s in (-1, 1):
            box(col, x + s * (w / 2 - 0.08) - 0.03, x + s * (w / 2 - 0.08) + 0.03, y - 0.35, y, z, z + 0.06)


def panel(W, brown=False, stacks=False):
    """1960s to 70s pair: brick, low roof along the street, wide windows with boarded panels between the floors.
    Seen at the Pannell Road corner and beside the food shop."""
    D, E, T = 7.8, 5.0, 6.45
    q = W / 13.0
    f, b, w1 = [], [], 2.3 * q + 0.1
    for s in (-1, 1):
        x = s * 3.9 * q + W / 2
        f += [win(x, w1, 3.3, 1.15, 3), win(x - s * 0.35, w1, 0.85, 1.35, 3), door(s * 5.75 * q + W / 2, light=0.9)]
        b += [win(x, w1 * 0.8, 3.3, 1.1, 2), win(x, w1 * 0.8, 0.95, 1.2, 2), door(s * 1.2 + W / 2, col=WHITE)]
    side = [win(D * 0.3, 0.75, 3.4, 0.9, 1), win(D * 0.7, 0.75, 3.4, 0.9, 1)]
    w = room(-W / 2, W / 2, -D / 2, D / 2, E, front=f, back=b, left=side, right=side, gable="x", ends=T - 0.08)
    gable_roof(-W / 2, W / 2, -D / 2, D / 2, E, T, over=0.3, verge=0.12, board="#efefea" if not brown else BROWN)
    o = 0.0
    for s in (-1, 1):
        x = s * 3.9 * q + W / 2
        if brown and s < 0:                                       # the left house is clad all over upstairs
            w["f"].bx(BROWN, 0.0, W / 2, 2.55, 3.23, o, o + 0.035)
            w["f"].bx(BROWN, 0.0, x - w1 / 2, 3.23, E - 0.12, o, o + 0.035)
            w["f"].bx(BROWN, x + w1 / 2, W / 2, 3.23, E - 0.12, o, o + 0.035)
            if not S["far"]:
                for k in range(1, 5):                             # joints of the boarding
                    w["f"].quad("#47342a", 0.0, W / 2, 2.55 + k * 0.136 - 0.01, 2.55 + k * 0.136 + 0.01, o + 0.04)
        else:
            w["f"].bx("#a9793f" if stacks and s < 0 else WHITE, x - w1 / 2, x + w1 / 2, 2.3, 3.23, o, o + 0.035)
        hood(s * 5.75 * q, 2.32, 1.35, 0.7, D / 2, BROWN)
    for s in (-1, 1) if stacks else ():                           # Doggetts Row #160: two small chimneys, one ochre panel
        stack(RED_STACK, s * W * 0.3, 0, 0.6, 0.6, T - 0.5, T + 0.75, 1)
    pipe(w["f"], W / 2, E - 0.1, DARK)


def pair_a(W=12.8, hoods=True):
    """Plain gabled pair with ridge stacks: type A of the Knights Road survey (doors together in the middle). Used where
    the notes for Grain are silent."""
    D, E, T = 7.8, 4.85, 7.05
    q, f, b, z = W / 12.8, [], [], D / 2
    for s in (-1, 1):
        f += [win(s * 1.45 * q + W / 2, 1.0, 3.15, 1.15, 1 if q < 0.9 else 2), win(s * 4.4 * q + W / 2, 2.0 * q, 3.15, 1.15, 3),
              win(s * 4.1 * q + W / 2, 2.2 * q, 0.9, 1.35, 3), door(s * 0.95 + W / 2)]
        b += [win(s * 1.6 * q + W / 2, 1.0, 3.15, 1.1, 1), win(s * 4.4 * q + W / 2, 1.6, 3.15, 1.1, 2),
              win(s * 4.4 * q + W / 2, 1.6, 1.0, 1.15, 2), door(s * 1.7 * q + W / 2, col=WHITE)]
    w = room(-W / 2, W / 2, -z, z, E, front=f, back=b, left=[win(D / 2, 0.7, 3.3, 0.95, 1)], right=[win(D / 2, 0.7, 3.3, 0.95, 1)], gable="x", ends=T - 0.08)
    gable_roof(-W / 2, W / 2, -z, z, E, T, over=0.32, verge=0.1)
    if hoods:
        lean_roof(-1.75, 1.75, z, z + 0.85, 2.38, 2.8, over=0.08)
        if not S["far"]:
            for x in (-1.7, 0, 1.7):
                box(WHITE, x - 0.04, x + 0.04, 1.95, 2.4, z, z + 0.6)
    for s in (-1, 1):
        stack(RED_STACK, s * 3.2 * q, 0, 0.75, 0.75, T - 0.5, T + 1.0, 2)
    pipe(w["f"], W / 2 + 0.25, E - 0.1)


def det_h():
    """Small modern detached house under a hipped roof (Doggetts Row, west side: only its top was seen)."""
    W, D, E, T = 7.7, 5.7, 4.9, 6.9
    f = [win(W * 0.25, 1.15, 3.3, 1.15, 2, head="#9a4a35"), win(W * 0.75, 1.15, 3.3, 1.15, 2, head="#9a4a35"), win(W * 0.68, 1.9, 0.95, 1.3, 3, head="#9a4a35"), door(W * 0.2)]
    b = [win(W * 0.25, 1.1, 3.3, 1.1, 2), win(W * 0.75, 1.1, 3.3, 1.1, 2), door(W * 0.35, 1.6, 2.05, light=1.4, col=WHITE)]
    side = [win(D / 2, 0.6, 3.4, 0.95, 1)]
    room(-W / 2, W / 2, -D / 2, D / 2, E, front=f, back=b, left=side, right=side)
    hip_roof(-W / 2, W / 2, -D / 2, D / 2, E, T, over=0.3)
    hood(-W / 2 + W * 0.2, 2.32, 1.3, 0.7, D / 2, WHITE)


def boarded(w, col, u0, u1, y0, y1, ops=(), o=0.03, joint="#c3c3bd"):
    """Level boarding laid on a wall round its windows."""
    us = sorted({u0, u1, *[q[k] for q in ops for k in ("a", "b")]})
    for a, b in zip(us, us[1:]):
        y = y0
        for q in sorted((q for q in ops if q["a"] < (a + b) / 2 < q["b"]), key=lambda q: q["y0"]):
            w.quad(col, a, b, y, q["y0"], o)
            y = q["y1"]
        w.quad(col, a, b, y, y1, o)
        if not S["far"]:
            for k in range(1, int((y1 - y0) / 0.3)):
                h = y0 + k * 0.3
                if not any(q["a"] < (a + b) / 2 < q["b"] and q["y0"] < h < q["y1"] for q in ops):
                    w.quad(joint, a, b, h - 0.012, h + 0.012, o + 0.006)


def gable_front(white=False):
    """Two-storey house with its gable to the street, for footprints deeper than they are wide. Not seen: plain."""
    W, D, E, T = 8.0, 11.0, 4.7, 7.0
    f = [win(W * 0.27, 1.4, 3.15, 1.15, 2), win(W * 0.73, 1.4, 3.15, 1.15, 2), win(W * 0.68, 2.1, 0.9, 1.35, 3), door(W * 0.2)]
    b = [win(W * 0.3, 1.2, 3.15, 1.1, 2), win(W * 0.7, 1.2, 3.15, 1.1, 2), win(W * 0.3, 1.5, 0.95, 1.2, 2), door(W * 0.75, col=WHITE)]
    side = [win(D * 0.3, 0.8, 3.2, 1.0, 1), win(D * 0.65, 1.2, 1.0, 1.1, 2)]
    w = room(-W / 2, W / 2, -D / 2, D / 2, E, front=f, back=b, left=side, right=side, gable="z", ends=T - 0.08)
    if white:                                                     # West Lane #296, seen: white boards upstairs
        boarded(w["f"], "#ebeae4", 0, W, 2.6, E, f[:2])
        w["f"].tri("#ebeae4", 0, W, E, W / 2, T - 0.08, 0.03)
    gable_roof(-W / 2, W / 2, -D / 2, D / 2, E, T, over=0.3, verge=0.12, axis="z")
    hood(-W / 2 + W * 0.2, 2.32, 1.4, 0.75, D / 2, WHITE)
    stack(RED_STACK, 0, -2.2, 0.75, 0.75, T - 0.5, T + 0.95, 2, along="z")


def bung_g(W=11.0):
    """Gabled bungalow. Not seen: plain, for the footprints whose measured height allows one storey."""
    D, E, T = 7.6, 2.6, 4.7
    if W > 13:
        f = [win(W * 0.12, 2.0, 0.85, 1.3, 3), door(W * 0.27), win(W * 0.39, 1.6, 0.95, 1.2, 2), win(W * 0.61, 1.6, 0.95, 1.2, 2), door(W * 0.73), win(W * 0.88, 2.0, 0.85, 1.3, 3)]
    else:
        f = [win(W * 0.2, 2.3, 0.85, 1.3, 3), door(W * 0.46), win(W * 0.77, 2.3, 0.85, 1.3, 3)]
    b = [win(W * 0.2, 1.6, 0.95, 1.2, 2), door(W * 0.5, col=WHITE), win(W * 0.8, 1.6, 0.95, 1.2, 2)]
    side = [win(D * 0.5, 1.0, 0.95, 1.1, 1)]
    room(-W / 2, W / 2, -D / 2, D / 2, E, front=f, back=b, left=side, right=side, gable="x", ends=T - 0.08)
    gable_roof(-W / 2, W / 2, -D / 2, D / 2, E, T, over=0.35, verge=0.15)
    if W > 13:
        stack(RED_STACK, 0, 0, 0.9, 0.7, T - 0.5, T + 0.75, 4)
    else:
        stack(RED_STACK, W * 0.22, 0, 0.7, 0.7, T - 0.5, T + 0.75, 2)


def garage(col="#dcdcd6"):
    """Flat-roofed garage: one up-and-over door. 3 m wide; copies stand side by side."""
    W, D, H = 3.0, 5.0, 2.4
    f = [door(W / 2, 2.35, 2.0, y0=0.02, light=0, col=col)]
    w = room(-W / 2, W / 2, -D / 2, D / 2, H - 0.1, front=f)
    if not S["far"]:
        for k in range(1, 5):
            w["f"].quad("#b9b9b2" if col != DARK else "#4a4c4f", W / 2 - 1.1, W / 2 + 1.1, 0.02 + k * 0.4 - 0.012, 0.02 + k * 0.4 + 0.012, -R + 0.006)
    flat_roof(-W / 2, W / 2, -D / 2, D / 2, H, over=0.0, board=GREY)


def shed():
    """Small flat-roofed garden building, as the one behind the High Street fence: pale walls, dark fascia, white
    glazed doors. Scaled to the footprint."""
    W, D, H = 5.0, 3.6, 2.4
    f = [door(W * 0.32, 1.6, 2.0, light=1.5, col=WHITE), win(W * 0.76, 1.1, 1.0, 1.05, 2)]
    room(-W / 2, W / 2, -D / 2, D / 2, H - 0.1, front=f)
    flat_roof(-W / 2, W / 2, -D / 2, D / 2, H)


def wing(clad=None):
    """Low addition to a house: walls, a flat roof, one window to the front and one to the back. Scaled to fit."""
    W, D, H = 4.0, 3.0, 2.65
    o = [win(W / 2, 1.3, 0.95, 1.1, 2)]
    w = room(-W / 2, W / 2, -D / 2, D / 2, H - 0.1, front=o, back=o)
    for k in "fblr" if clad else "":
        boarded(w[k], clad, 0, w[k].L, 0.1, H - 0.1, o if k in "fb" else (), joint="#26231f")
    flat_roof(-W / 2, W / 2, -D / 2, D / 2, H, over=0.08, board=WHITE)


def wing0():
    """The same without windows, for the narrow ones."""
    W, D, H = 4.0, 3.0, 2.55
    room(-W / 2, W / 2, -D / 2, D / 2, H - 0.1)
    flat_roof(-W / 2, W / 2, -D / 2, D / 2, H, over=0.06, board=WHITE)


def garden_wall():
    """2.4 m of low brick garden wall with a coping; the front is +z."""
    box("lm_sv_grain_homes_wall", -1.2, 1.2, -0.4, 0.62, -0.11, 0.11, skip="du")
    box(STONE, -1.2, 1.2, 0.62, 0.69, -0.15, 0.15)


def picket():
    """2.4 m of white picket fence."""
    for y in (0.25, 0.68):
        box(WHITE, -1.2, 1.2, y, y + 0.07, -0.04, 0.0)
    if S["far"]:
        box(WHITE, -1.2, 1.2, 0.1, 0.85, 0.0, 0.015)
        return
    for k in range(17):
        x = -1.13 + k * 0.141
        box(WHITE, x - 0.04, x + 0.04, 0.06, 0.92, 0.0, 0.025, skip="d")
    box(WHITE, -1.2, -1.1, -0.3, 1.0, -0.1, 0.0, skip="d")


def board_fence():
    """2.4 m of 1.8 m close-boarded fence with a concrete post and gravel board, as along the south side of the street."""
    box("#a7a49b", -1.2, -1.09, -0.4, 1.88, -0.06, 0.06, skip="d")
    box("#a7a49b", -1.09, 1.2, -0.3, 0.16, -0.025, 0.025, skip="d")
    if S["far"]:
        box("#75675a", -1.09, 1.2, 0.16, 1.8, -0.02, 0.02)
        return
    cols = ("#7a6a5b", "#6f6257", "#80715f", "#736459")
    for k in range(16):
        a = -1.09 + k * 0.1431
        box(cols[k * 7 % 4], a, a + 0.139, 0.16, 1.78 + 0.012 * (k % 3), -0.012 - 0.006 * (k % 2), 0.012 + 0.006 * (k % 2), skip="d")
    box("#5f5348", -1.09, 1.2, 0.35, 0.43, -0.07, -0.02)
    box("#5f5348", -1.09, 1.2, 1.4, 1.48, -0.07, -0.02)


def hedge():
    """2.4 m of clipped hedge with an uneven top."""
    import random
    r = random.Random(5)
    n = 2 if S["far"] else 6
    top = [1.05 + r.uniform(-0.07, 0.07) for _ in range(n + 1)]
    top[-1] = top[0]
    for k in range(n):
        a, b = -1.2 + 2.4 * k / n, -1.2 + 2.4 * (k + 1) / n
        c = ("#3f5430", "#475d35", "#3a4e2d")[k % 3]
        v = [(a, -0.2, 0.36), (b, -0.2, 0.36), (b, top[k + 1] * 0.8, 0.4), (a, top[k] * 0.8, 0.4), (b, top[k + 1], 0.24), (a, top[k], 0.24)]
        v += [(x, y, -z) for x, y, z in v]
        emit(c, v, [(0, 1, 2, 3), (3, 2, 4, 5), (7, 6, 9, 8), (8, 9, 11, 10)])
        emit("#526a3d", v, [(5, 4, 10, 11)])
    for s in (-1, 1):
        x = s * 1.2
        v = [(x, -0.2, 0.36), (x, top[0] * 0.8, 0.4), (x, top[0], 0.24), (x, top[0], -0.24), (x, top[0] * 0.8, -0.4), (x, -0.2, -0.36)]
        emit("#3f5430", v, [tuple(range(6)) if s < 0 else tuple(range(5, -1, -1))])


# --------------------------------------------------------------------------------- types made for these streets

def low_pair(W=13.2):
    """Pair of low bungalows under one shallow gabled roof. Not seen; the measured walls (2.4 to 3.3 m) and ridges (3.7 to
    4.6 m) on 13 x 10 m plans allow nothing taller. Plain."""
    D, E, T = 10.0, 2.55, 4.25
    z, f, b = D / 2, [], []
    for s in (-1, 1):
        f += [win(W / 2 + s * W * 0.13, 2.5, 0.75, 1.45, 3), win(W / 2 + s * W * 0.32, 1.5, 0.95, 1.25, 2), door(W / 2 + s * W * 0.435, light=0.9)]
        b += [win(W / 2 + s * W * 0.12, 1.5, 0.95, 1.2, 2), win(W / 2 + s * W * 0.27, 1.0, 1.1, 1.05, 1), door(W / 2 + s * W * 0.41, col=WHITE)]
    side = [win(D * 0.3, 0.8, 1.0, 1.05, 1), win(D * 0.68, 1.2, 0.95, 1.15, 2)]
    w = room(-W / 2, W / 2, -z, z, E, front=f, back=b, left=side, right=side, gable="x", ends=T - 0.08)
    gable_roof(-W / 2, W / 2, -z, z, E, T, over=0.4, verge=0.15)
    for s in (-1, 1):                                            # boarded panels under the bedroom windows
        x = W / 2 + s * W * 0.32
        w["f"].bx("#d9d6cc" if s < 0 else "#b9a78c", x - 0.75, x + 0.75, 0.3, 0.88, 0, 0.03)
        hood(s * W * 0.435, 2.22, 1.2, 0.6, z, WHITE, t=0.1, brackets=False)
    stack(RED_STACK, 0, 0, 0.95, 0.6, T - 0.45, T + 0.7, 2)
    pipe(w["f"], W / 2, E - 0.1)


def link():
    """Small plain gabled house of about 1980 (Lapwing Road, Puffin Road). Not seen; walls 4 to 5 m, ridge 6.2 m on 8 x 6 m."""
    W, D, E, T = 8.0, 6.0, 4.75, 6.25
    z = D / 2
    f = [win(W * 0.26, 1.7, 3.2, 1.1, 3), win(W * 0.78, 1.1, 3.2, 1.1, 2), win(W * 0.29, 2.2, 0.8, 1.35, 3), door(W * 0.78, light=0.9)]
    b = [win(W * 0.27, 1.5, 3.2, 1.05, 2), win(W * 0.76, 0.9, 3.4, 0.85, 1), door(W * 0.3, 1.8, 2.05, light=1.4, col=WHITE), win(W * 0.76, 1.2, 1.0, 1.1, 2)]
    w = room(-W / 2, W / 2, -z, z, E, front=f, back=b, left=[win(z, 0.6, 3.4, 0.9, 1)], right=[], gable="x", ends=T - 0.08)
    gable_roof(-W / 2, W / 2, -z, z, E, T, over=0.28, verge=0.12)
    lean_roof(W * 0.28 - 0.85, W * 0.28 + 0.85, z, z + 0.7, 2.42, 2.8, over=0.06)
    if not S["far"]:                                              # brackets, no posts: some of these fronts stand on the footway
        for s in (-1, 1):
            box(WHITE, W * 0.28 + s * 0.8 - 0.04, W * 0.28 + s * 0.8 + 0.04, 1.95, 2.38, z, z + 0.08)
            box(WHITE, W * 0.28 + s * 0.8 - 0.04, W * 0.28 + s * 0.8 + 0.04, 2.28, 2.38, z, z + 0.7)
    w["f"].bx(WHITE, W * 0.29 - 1.1, W * 0.29 + 1.1, 2.2, 3.12, 0, 0.035)      # white panel between the windows, as seen on Seaview
    pipe(w["f"], W * 0.54, E - 0.1, DARK)


def row():
    """Two homes of a long 1960s to 70s block with a low roof (Shelldrake Close, Green Lane, Pintail Close). Not seen;
    walls about 4.9 m, ridge 6.7 m, 9 to 10 m deep. Copies stand side by side."""
    W, D, E, T = 10.8, 9.2, 4.95, 6.7
    f, b = [], []
    for s in (-1, 1):
        x = W / 2 + s * W / 4
        f += [win(x + s * 0.55, 2.4, 3.2, 1.2, 3), win(x - s * 1.7, 0.8, 3.45, 0.95, 1), win(x + s * 0.55, 2.4, 0.85, 1.35, 3), door(x - s * 1.7, light=1.0)]
        b += [win(x, 2.2, 3.2, 1.15, 3), win(x + s * 0.8, 1.8, 0.95, 1.2, 2), door(x - s * 1.2, col=WHITE)]
    z = D / 2
    w = room(-W / 2, W / 2, -z, z, E, front=f, back=b, left=[win(z, 0.7, 3.4, 0.9, 1)], right=[win(z, 0.7, 3.4, 0.9, 1)], gable="x", ends=T - 0.08)
    gable_roof(-W / 2, W / 2, -z, z, E, T, over=0.35, verge=0.0)
    for s in (-1, 1):
        x = W / 2 + s * W / 4
        w["f"].bx("#e4e2da", x + s * 0.55 - 1.2, x + s * 0.55 + 1.2, 2.32, 3.12, 0, 0.035)
    hood(0, 2.3, 3.4, 0.8, z, WHITE, brackets=False)
    pipe(w["f"], W / 2, E - 0.1, DARK)


def wing2():
    """Low back addition, 4.4 x 5 m, under a slope falling away from the house (origin in its middle, the house behind it)."""
    W, D, E, T = 4.4, 5.0, 2.35, 3.7
    z = D / 2
    room(-W / 2, W / 2, -z, z, E, front=[win(W / 2, 1.0, 0.95, 1.15, 1, top=0.55)], left=[door(D * 0.7, col=WHITE)], right=[win(D * 0.5, 0.9, 1.0, 1.1, 1)], sides="flr")
    for x, s in ((-W / 2, -1), (W / 2, 1)):
        emit(P + "wall", [(x, E, z), (x, E, -z), (x, T, -z)], [(0, 1, 2)] if s > 0 else [(2, 1, 0)])
    lean_roof(-W / 2, W / 2, -z, z, E, T, over=0.12)


def court():
    """A bay of a low care home or sheltered flats block (Chapel Court, Rose Terrace, Corinthian Court): one storey, 7 m wide,
    copies side by side. Not seen: plain."""
    W, D, E, T = 7.0, 9.0, 2.75, 4.6
    f = [win(W * 0.27, 2.0, 0.85, 1.35, 3), win(W * 0.75, 2.0, 0.85, 1.35, 3)]
    b = [win(W * 0.27, 1.6, 0.95, 1.2, 2), door(W * 0.75, light=1.2, col=WHITE)]
    z = D / 2
    room(-W / 2, W / 2, -z, z, E, front=f, back=b, left=[win(z, 1.0, 0.95, 1.2, 2)], right=[win(z, 1.0, 0.95, 1.2, 2)], gable="x", ends=T - 0.08)
    gable_roof(-W / 2, W / 2, -z, z, E, T, over=0.4, verge=0.0)


class Lean(Wall):
    """A wall that leans in as it goes up: k metres for each metre above y0."""
    def __init__(self, p, q, y0, k):
        super().__init__(p, q)
        self.y0, self.k = y0, k

    def P(self, u, y, o=0.0):
        return super().P(u, y, o - (y - self.y0) * self.k)


def mansard(n, H=6.7):
    """TYPE M of the survey, seen all along St James Road and Chapel Road: brick below, the upper floor a steep tile-hung slope that
    goes round the corners, a shallow hipped top, white casements set in the slope, a small stack to each house.
    n houses of 6.7 m (the four-house terrace #176 is narrower: 5.4 m each)."""
    W, D, G, E, T, lip, ins = H * n, 7.4, 2.55, 4.95, 7.0, 0.2, 0.72
    z, k, dx, us = D / 2, (lip + ins) / (E - G), (2.35 if H > 6 else 1.9), (2.0 if H > 6 else 1.38)
    f, b, fu, bu = [], [], [], []
    for i in range(n):
        s, c = (1 if i % 2 else -1), H * (i + 0.5)
        f += [door(c + s * dx, light=0.5), win(c - s * 0.55, 2.1, 0.85, 1.35, 3)]
        b += [win(c + s * 1.3, 1.6, 0.95, 1.2, 2), door(c - s * 1.3, col=WHITE)]
        fu += [win(c + s * us + lip, 1.15, 3.12, 1.2, 2, sill=None), win(c - s * (1.2 if H > 6 else 0.97) + lip, 1.9, 3.12, 1.2, 3, sill=None)]
        bu += [win(c + s * 1.6 + lip, 1.5, 3.12, 1.15, 2, sill=None), win(c - s * 1.7 + lip, 0.9, 3.12, 1.15, 1, sill=None)]
        for x in (c - W / 2 + s * dx,):
            hood(x, 2.24, 1.4, 0.75, z, WHITE, t=0.11, brackets=False)
        stack(RED_STACK, c - W / 2 + s * 1.5, 0, 0.62, 0.62, T - 0.75, T + 0.75, 2)
    room(-W / 2, W / 2, -z, z, G, front=f, back=b, left=[win(D * 0.35, 0.8, 1.05, 1.1, 1)], right=[win(D * 0.65, 0.8, 1.05, 1.1, 1)])
    a, c = W / 2 + lip, z + lip
    R0, i2 = P + "roof", lip + ins
    for w, ops in ((Lean((-a, c), (a, c), G, k), fu), (Lean((a, -c), (-a, -c), G, k), bu), (Lean((a, c), (a, -c), G, k), []), (Lean((-a, -c), (-a, c), G, k), [])):
        w.skin(R0, G, E, ops, i2, w.L - i2)
        emit(R0, [w.P(0, G), w.P(i2, G), w.P(i2, E)], [(0, 1, 2)])
        emit(R0, [w.P(w.L - i2, G), w.P(w.L, G), w.P(w.L - i2, E)], [(0, 1, 2)])
        fill(w, ops)
        emit("#4a3f39", [w.P(0, G), w.P(w.L, G), w.P(w.L - lip, G, -lip), w.P(lip, G, -lip)], [(3, 2, 1, 0)])
        for q in ([] if S["far"] else ops):                      # white boards round the windows
            w.bx(WHITE, q["a"] - 0.09, q["b"] + 0.09, q["y1"], q["y1"] + 0.09, -0.02, 0.05)
            w.bx(WHITE, q["a"] - 0.09, q["b"] + 0.09, q["y0"] - 0.09, q["y0"], -0.02, 0.07)
    hip_roof(-W / 2 + ins, W / 2 - ins, -z + ins, z - ins, E, T, over=0.16, gutter=None, board="#4a3f39")
    for i in range(1, n, 2):
        box(DARK, H * i - W / 2 - 0.035, H * i - W / 2 + 0.035, 0.1, G, z, z + 0.08, skip="d")


def block4():
    """Four houses under one long hipped roof (Grayne Avenue: an orange-red brick block with a brown hipped roof was seen at its
    corner with Chapel Road)."""
    W, D, E, T = 26.8, 7.9, 5.3, 8.2
    f, b, z = [], [], D / 2
    for i in range(4):
        s, c = (1 if i % 2 else -1), W / 4 * (i + 0.5)
        f += [win(c + s * 1.7, 1.2, 3.3, 1.2, 2), win(c - s * 1.3, 2.0, 3.3, 1.2, 3), win(c - s * 0.9, 2.1, 0.9, 1.35, 3), door(c + s * 2.2)]
        b += [win(c + s * 1.7, 1.1, 3.3, 1.15, 2), win(c - s * 1.3, 1.6, 3.3, 1.15, 2), win(c - s * 1.3, 1.6, 0.95, 1.2, 2), door(c + s * 1.4, col=WHITE)]
        hood(c - W / 2 + s * 2.2, 2.32, 1.4, 0.75, z, WHITE, brackets=False)
    w = room(-W / 2, W / 2, -z, z, E, front=f, back=b, left=[win(z, 0.7, 3.4, 1.0, 1)], right=[win(z, 0.7, 3.4, 1.0, 1)])
    hip_roof(-W / 2, W / 2, -z, z, E, T, over=0.35)
    for x in (-W / 4, W / 4):
        stack(RED_STACK, x, 0, 1.1, 0.62, T - 0.5, T + 0.9, 4)
    pipe(w["f"], W / 2, E - 0.1)


def terrace(lean=True):
    """Two houses of a plain brick terrace. lean: a tiled porch roof along the ground floor (Pannell Road, seen); without it small
    gabled porches (Grain Road, seen). Copies stand side by side."""
    W, D, E, T = 9.6, 7.4, 5.0, 6.5
    f, b, z = [], [], D / 2
    for s in (-1, 1):
        x = s * W / 4 + W / 2
        f += [win(x, 2.1, 3.35, 1.15, 3), win(x + s * 0.75, 1.9, 0.85, 1.3, 3), door(x - s * 1.35, light=0.8)]
        b += [win(x, 1.7, 3.35, 1.1, 2), win(x + s * 0.6, 1.7, 0.95, 1.2, 2), door(x - s * 1.4, col=WHITE)]
    room(-W / 2, W / 2, -z, z, E, front=f, back=b, gable="x", ends=T - 0.08)
    gable_roof(-W / 2, W / 2, -z, z, E, T, over=0.3, verge=0.0, board=WHITE)
    if lean is None:                                              # Pannell Road #1: its two north houses
        for s in (-1, 1):
            hood(s * (W / 4 - 1.35), 2.3, 1.3, 0.7, z, WHITE)
    elif lean:
        lean_roof(-W / 2, W / 2, z, z + 0.9, 2.42, 2.9, over=0.1, board=BROWN, ends=False)
        if not S["far"]:
            for x in (-W / 2 + 0.05, 0, W / 2 - 0.05):
                box(BROWN, x - 0.05, x + 0.05, 2.0, 2.45, z, z + 0.75)
    else:
        for s in (-1, 1):
            x = s * (W / 4 - 1.35)
            gable_roof(x - 0.7, x + 0.7, z, z + 0.8, 2.25, 2.8, over=0.12, verge=0.05, axis="z", gutter=None, board=BROWN)
            w = Wall((x - 0.7, z + 0.8), (x + 0.7, z + 0.8))
            w.tri(BROWN, 0, 1.4, 2.25, 0.7, 2.75)
    stack(RED_STACK, 0, 0.0, 0.95, 0.6, T - 0.5, T + 0.8, 2)


def low_hip(W=13.2, D=10.0, n=2):
    """Bungalow, or a pair, under a low hipped roof: the row seen across the green on Green Lane, and Chapel Road's corner (#134)."""
    E, T = 2.6, 4.5
    z, f, b = D / 2, [], []
    if n == 2:
        for s in (-1, 1):
            f += [win(W / 2 + s * W * 0.13, 2.4, 0.8, 1.4, 3), win(W / 2 + s * W * 0.31, 1.5, 0.95, 1.25, 2), door(W / 2 + s * W * 0.43, light=0.9)]
            b += [win(W / 2 + s * W * 0.12, 1.5, 0.95, 1.2, 2), win(W / 2 + s * W * 0.27, 1.0, 1.1, 1.05, 1), door(W / 2 + s * W * 0.41, col=WHITE)]
    else:
        f = [win(W * 0.22, 2.3, 0.8, 1.4, 3), door(W * 0.5, light=0.9), win(W * 0.78, 2.0, 0.8, 1.4, 3)]
        b = [win(W * 0.22, 1.6, 0.95, 1.2, 2), door(W * 0.5, col=WHITE), win(W * 0.78, 1.6, 0.95, 1.2, 2)]
    side = [win(D * 0.3, 0.8, 1.0, 1.05, 1), win(D * 0.68, 1.2, 0.95, 1.15, 2)]
    w = room(-W / 2, W / 2, -z, z, E, front=f, back=b, left=side, right=side)
    hip_roof(-W / 2, W / 2, -z, z, E, T, over=0.42)
    stack(RED_STACK, 0 if n == 2 else W * 0.2, 0, 0.75, 0.6, T - 1.2, T + 0.65, 2)


def front_gable():
    """Bungalow with a low roof along the street and a gable standing forward: the new ones on Grain Road (white bargeboards),
    and the pale-gabled ones at the mouth of Lapwing Road. Origin: middle of the mapped plan, the gable is inside it."""
    W, D, E, T, g, pr = 12.4, 9.3, 2.55, 4.4, 4.8, 1.1
    z, zf = D / 2, D / 2 - pr
    G, M = Wall((-W / 2, z), (-W / 2 + g, z)), Wall((-W / 2 + g, zf), (W / 2, zf))
    a = [win(g / 2, 2.4, 0.75, 1.45, 3)]
    m = [door(M.L * 0.16, light=1.0), win(M.L * 0.42, 1.3, 0.95, 1.25, 2), win(M.L * 0.78, 2.0, 0.8, 1.4, 3)]
    for w, q in ((G, a), (M, m)):
        w.skin(P + "wall", -1.2, E, q)
        fill(w, q)
    G.tri(P + "wall", 0, g, E, g / 2, E + 1.25)
    Wall((-W / 2 + g, z), (-W / 2 + g, zf)).skin(P + "wall", -1.2, E)
    side = [win(D * 0.4, 1.2, 0.95, 1.15, 2)]
    room(-W / 2, W / 2, -z, zf, E, back=[win(W * 0.2, 1.6, 0.95, 1.2, 2), door(W * 0.48, 1.6, 2.05, light=1.4, col=WHITE), win(W * 0.78, 1.6, 0.95, 1.2, 2)],
         left=side, right=side, sides="blr", gable="x", ends=T - 0.08)
    Wall((-W / 2, zf), (-W / 2, z)).skin(P + "wall", -1.2, E)
    gable_roof(-W / 2, W / 2, -z, zf, E, T, over=0.35, verge=0.15)
    gable_roof(-W / 2, -W / 2 + g, 0.6, z, E, E + 1.35, over=0.3, verge=0.2, axis="z", gutter=None)


def det_skirt():
    """The corner house of Lapwing Road: brown brick under a hipped roof, with a tiled skirt roof right round the ground floor and
    dark frames."""
    W, D, E, T, k = 8.7, 8.6, 4.7, 6.1, 0.75
    a, z = W / 2 - k, D / 2 - k
    up = [win(1.7, 1.3, 3.35, 1.05, 2, frame=DARK), win(2 * a - 1.7, 1.3, 3.35, 1.05, 2, frame=DARK)]
    room(-a, a, -z, z, E, front=up, back=up, left=[win(z, 0.8, 3.4, 0.95, 1, frame=DARK)], right=[win(z, 0.8, 3.4, 0.95, 1, frame=DARK)], y0=2.5)
    f = [win(W * 0.26, 2.0, 0.85, 1.3, 3, frame=DARK), door(W * 0.52, frame=DARK), win(W * 0.79, 1.6, 0.95, 1.2, 2, frame=DARK)]
    room(-a - k, a + k, -z - k, z + k, 2.4, front=f, back=[win(W * 0.3, 1.6, 0.95, 1.2, 2, frame=DARK), door(W * 0.7, frame=DARK)], left=[win(D / 2, 1.4, 0.95, 1.2, 2, frame=DARK)], right=[win(D / 2, 1.4, 0.95, 1.2, 2, frame=DARK)])
    o = k + 0.25
    A = [(-a - o, 2.35, z + o), (a + o, 2.35, z + o), (a + o, 2.35, -z - o), (-a - o, 2.35, -z - o)]
    B = [(-a, 3.0, z), (a, 3.0, z), (a, 3.0, -z), (-a, 3.0, -z)]
    emit(P + "roof", A + B, [(i, (i + 1) % 4, 4 + (i + 1) % 4, 4 + i) for i in range(4)])
    emit(DARK, A + [(x * 0.94, 2.3, y * 0.94) for x, _, y in A], [((i + 1) % 4, i, 4 + i, 4 + (i + 1) % 4) for i in range(4)])
    hip_roof(-a, a, -z, z, E, T, over=0.35, board=DARK)


def modern():
    """Highgrove, seen: yellow-brown brick below, white weatherboard above, a small white-boarded front gable, brown tiles."""
    W, D, E, T = 9.4, 7.2, 4.85, 7.5
    z, g, pr, w0, WB = D / 2, 4.2, 0.9, 2.5, "#ebeae4"
    G, M = Wall((-W / 2, z), (-W / 2 + g, z)), Wall((-W / 2 + g, z - pr), (W / 2, z - pr))
    B, L, Q, X = Wall((W / 2, -z), (-W / 2, -z)), Wall((-W / 2, -z), (-W / 2, z)), Wall((W / 2, z - pr), (W / 2, -z)), Wall((-W / 2 + g, z), (-W / 2 + g, z - pr))
    for w, lo, hi in ((G, [win(g / 2, 2.2, 0.8, 1.4, 3)], [win(g / 2, 1.8, 3.2, 1.2, 3)]),
                      (M, [door(M.L * 0.25, light=0.6), win(M.L * 0.72, 1.4, 0.95, 1.25, 2)], [win(M.L * 0.62, 1.2, 3.2, 1.2, 2)]),
                      (B, [win(W * 0.25, 1.5, 0.95, 1.2, 2), door(W * 0.7, 1.8, 2.05, light=1.4, col=WHITE)], [win(W * 0.25, 1.4, 3.2, 1.1, 2), win(W * 0.75, 1.4, 3.2, 1.1, 2)]),
                      (L, [], [win(D * 0.45, 0.7, 3.3, 1.0, 1)]), (Q, [], [win(D * 0.4, 0.7, 3.3, 1.0, 1)]), (X, [], [])):
        w.skin(P + "wall", -1.2, w0, lo)
        w.skin(WB, w0, E, hi)
        fill(w, lo + hi)
        if not S["far"]:                                         # joints of the boarding
            for i in range(1, 12):
                y = w0 + i * 0.2
                c = [(0.0, w.L)]
                for q in hi:
                    if q["y0"] - 0.08 < y < q["y1"]:
                        c = [r for p in c for r in ((p[0], q["a"] - 0.07), (q["b"] + 0.07, p[1])) if r[1] > r[0] + 0.05] if any(p[0] < q["a"] < p[1] for p in c) else c
                for p in c:
                    w.quad("#c3c3bd", p[0], p[1], y - 0.009, y + 0.009, 0.006)
    G.tri(WB, 0, g, E, g / 2, E + 1.9)
    zc = (-z + z - pr) / 2
    for x, s in ((-W / 2, -1), (W / 2, 1)):
        emit(P + "wall", [(x, E, z - pr), (x, E, -z), (x, T - 0.08, zc)], [(0, 1, 2)] if s > 0 else [(2, 1, 0)])
    gable_roof(-W / 2, W / 2, -z, z - pr, E, T, over=0.3, verge=0.12)
    gable_roof(-W / 2, -W / 2 + g, 0.4, z, E, E + 2.0, over=0.25, verge=0.15, axis="z", gutter=None)
    lean_roof(-W / 2 + g, W / 2, z - pr, z - pr + 0.95, 2.35, 2.85, over=0.05, ends=False)


def cottages():
    """The old cottage row on West Lane (#306), seen: white render, the N house (right) with thin black timber strips and dark
    leaded windows, the S one plain, a red-brown tiled pent roof across the whole front."""
    W, D, E, T = 16.7, 7.6, 4.6, 6.9
    z = D / 2
    f = [win(2.0, 1.3, 3.1, 1.05, 2), win(6.2, 1.3, 3.1, 1.05, 2), win(2.0, 1.7, 0.9, 1.25, 3), door(4.3), win(6.6, 1.5, 0.9, 1.25, 2),
         win(10.6, 1.4, 3.1, 1.05, 2, frame=DARK, lead=True), win(14.4, 1.4, 3.1, 1.05, 2, frame=DARK, lead=True), win(10.4, 1.8, 0.9, 1.25, 3, frame=DARK, lead=True),
         door(12.6, col="#2b2c2e", frame=DARK), win(14.8, 1.8, 0.9, 1.25, 3, frame=DARK, lead=True)]
    b = [win(x, 1.3, y, 1.1, 2) for x in (2.5, 6.5, 10.5, 14.2) for y in (0.95, 3.05)]
    w = room(-W / 2, W / 2, -z, z, E, front=f, back=b, left=[win(z, 0.8, 3.1, 1.0, 1)], right=[win(z, 0.8, 3.1, 1.0, 1, frame=DARK)], gable="x", ends=T - 0.08)
    gable_roof(-W / 2, W / 2, -z, z, E, T, over=0.3, verge=0.1, board=DARK)
    lean_roof(-W / 2, W / 2, z, z + 1.1, 2.35, 2.95, over=0.08, board=DARK, ends=False)
    if not S["far"]:
        for i in range(12):                                      # timber strips, clear of the windows
            u = 8.6 + i * 0.72
            hit = any(q["a"] - 0.08 < u + 0.05 and u - 0.05 < q["b"] + 0.08 for q in f if q["y0"] > 2.6)
            w["f"].bx("#26231f", u - 0.05, u + 0.05, 4.2 if hit else 2.95, E, 0, 0.025, bottom=False)
        w["f"].bx("#26231f", 8.5, W, 2.95, 3.05, 0, 0.03)
        for x in (-W / 2 + 0.1, -W / 2 + 3.4, -W / 2 + 5.2, 0.1, W / 2 - 5.0, W / 2 - 3.2, W / 2 - 0.1):
            box(DARK, x - 0.05, x + 0.05, 0.0, 2.4, z + 0.9, z + 1.0, skip="d")
    for x in (-W / 2 + 0.6, 0.1, W / 2 - 0.6):
        stack(RED_STACK, x, 0, 0.7, 0.8, T - 0.5, T + 1.0, 2, along="z")


def coast():
    """Two cottages of the long coastguard terrace (Coastguard Cottages), seen from the N-W yard and Chapel Road: dull yellow-grey brick, steep
    slate-grey roof, a small gable breaking the eaves for each pair, tall brick stacks with pots, white windows."""
    W, D, E, T = 8.42, 7.9, 4.9, 8.5
    z = D / 2
    f, b = [], []
    for s in (-1, 1):
        f += [win(W / 2 + s * 0.62, 0.95, 3.25, 1.5, 1, top=0.75), win(W / 2 + s * 3.0, 1.0, 3.0, 1.35, 1, top=0.68), win(W / 2 + s * 2.95, 1.2, 0.85, 1.5, 1, top=0.75, head=STONE), door(W / 2 + s * 0.95, light=0.35)]
        b += [win(W / 2 + s * 0.62, 0.95, 3.25, 1.5, 1, top=0.75), win(W / 2 + s * 3.0, 1.0, 3.0, 1.35, 1, top=0.68), win(W / 2 + s * 3.0, 1.0, 0.95, 1.3, 1, top=0.65)]
    w = room(-W / 2, W / 2, -z, z, E, front=f, back=b, gable="x", ends=T - 0.08)
    gable_roof(-W / 2, W / 2, -z, z, E, T, over=0.2, verge=0.0)
    g, h = 2.9, 1.75
    for s in (-1, 1):                                            # the gables on both long sides
        m = w["f"] if s > 0 else w["b"]
        m.tri(P + "wall", W / 2 - g / 2, W / 2 + g / 2, E - 0.1, W / 2, E + h, 0.03)
        a, c = (0.6, z) if s > 0 else (-z, -0.6)
        gable_roof(-g / 2, g / 2, a, c, E, E + h + 0.08, over=0.12, verge=0.16, axis="z", gutter=None)
    w["f"].bx(STONE, 0, W, 2.72, 2.84, 0, 0.03, ends=False)
    for x in (0.0, W / 2 - 0.4):
        stack(RED_STACK, x, -0.6 if x == 0 else 0.0, 0.62, 1.15, T - 1.4, T + 1.35, 3, along="z")


def coast_end():
    """The N end of the same terrace: taller-looking, grey-white render with dark mock timber, two tall red brick stacks."""
    W, D, E, T = 13.8, 7.9, 5.0, 8.7
    z = D / 2
    f = [win(W * k, 1.3, 3.15, 1.35, 2, top=0.4) for k in (0.17, 0.5, 0.83)] + [win(W * k, 1.6, 0.85, 1.45, 2, top=0.45) for k in (0.2, 0.8)] + [door(W * 0.5, light=0.5)]
    w = room(-W / 2, W / 2, -z, z, E, front=f, back=[dict(q) for q in f], left=[win(z, 1.3, 3.15, 1.35, 2, top=0.4), win(z, 1.5, 0.85, 1.45, 2, top=0.45)], right=[], gable="x", ends=T - 0.08)
    gable_roof(-W / 2, W / 2, -z, z, E, T, over=0.3, verge=0.25, board=DARK)
    if not S["far"]:
        for k, m in w.items():
            if k == "r":
                continue
            m.bx("#33302c", 0, m.L, 2.75, 2.93, 0, 0.03)
            m.bx("#33302c", 0, m.L, E - 0.16, E, 0, 0.03)
            n = round(m.L / 1.15)
            for i in range(n + 1):
                u = min(max(m.L * i / n, 0.08), m.L - 0.08)
                if any(abs(u - W * c) < 0.8 for c in (0.17, 0.5, 0.83)) if k != "l" else abs(u - z) < 0.8:
                    continue
                m.bx("#33302c", u - 0.07, u + 0.07, 2.93, E - 0.16, 0, 0.03, bottom=False)
    for x in (-W * 0.3, W * 0.3):
        stack(RED_STACK, x, 0, 0.7, 1.2, T - 0.8, T + 1.9, 3, along="z")


# --------------------------------------------------------------------------------- correction round, 25 Dec

def pent(W):
    """A low addition along a house front with its own front door, under a tiled lean-to roof (seen on Pannell Road and West Lane;
    elsewhere a guess for mapped additions in front of a house). Origin in its middle, the house behind it."""
    D, E, T = 2.0, 2.32, 2.9
    z = D / 2
    f = [door(W * 0.2 if W < 5 else W * 0.17, light=0.8), win(W * 0.66 if W < 5 else W * 0.6, 1.3 if W < 5 else 2.3, 0.9, 1.2, 2 if W < 5 else 3)]
    room(-W / 2, W / 2, -z, z, E, front=f, sides="flr")
    for x, s in ((-W / 2, -1), (W / 2, 1)):
        emit(P + "wall", [(x, E, z), (x, E, -z), (x, T, -z)], [(0, 1, 2)] if s > 0 else [(2, 1, 0)])
    lean_roof(-W / 2, W / 2, -z, z, E, T, over=0.1)


def porch():
    """White glazed porch with a flat top (seen on St James Road #111 and Doggetts Row #160)."""
    W, D, H = 2.2, 1.6, 2.4
    room(-W / 2, W / 2, -D / 2, D / 2, H - 0.1, key=WHITE, front=[win(W * 0.25, 0.75, 0.8, 1.35, 1), door(W * 0.68, 0.9, light=1.45, col=WHITE)],
         left=[win(D / 2, 1.3, 0.8, 1.35, 2)], right=[win(D / 2, 1.3, 0.8, 1.35, 2)], sides="flr")
    flat_roof(-W / 2, W / 2, -D / 2, D / 2, H, over=0.08, board=WHITE)


def tshed():
    """West Lane #293, seen: a low dark timber garage with orange-brown double gates."""
    W, D, E, T = 2.7, 11.3, 2.25, 2.95
    f = [door(W / 2, 2.2, 1.98, y0=0.04, light=0, col="#9a5a32", frame="#3b352e")]
    w = room(-W / 2, W / 2, -D / 2, D / 2, E, key="#3b352e", front=f, gable="z", ends=T - 0.06)
    if not S["far"]:
        w["f"].quad("#3b2418", W / 2 - 0.015, W / 2 + 0.015, 0.04, 2.0, -R + 0.008)
        for k in range(1, 9):
            w["f"].quad("#7d4726", W / 2 - 1.1 + k * 0.244 - 0.008, W / 2 - 1.1 + k * 0.244 + 0.008, 0.04, 2.0, -R + 0.006)
        for k in "lr":
            for i in range(1, 8):
                w[k].quad("#26231f", 0, D, i * 0.28 - 0.01, i * 0.28 + 0.01, 0.006)
    gable_roof(-W / 2, W / 2, -D / 2, D / 2, E, T, over=0.15, verge=0.1, axis="z", board="#3b352e", gutter=None)


def dogrow():
    """Doggetts Row #161, seen: three houses in dull brown brick; the N one (left) has a tiled pent roof over two white garage doors
    and a white door, the next a white panel and a white framed bay, the S one is plain; three small chimneys."""
    W, D, E, T = 19.7, 8.9, 5.0, 6.8
    z = D / 2
    f = [win(1.7, 1.8, 3.3, 1.15, 2), win(4.8, 1.8, 3.3, 1.15, 2), door(1.4, 2.3, 2.0, y0=0.02, light=0, col="#dcdcd6"), door(3.95, 2.3, 2.0, y0=0.02, light=0, col="#dcdcd6"),
         door(5.85, light=0.6, col=WHITE), win(9.1, 2.3, 3.3, 1.15, 3), win(11.9, 1.0, 3.3, 1.15, 1), door(12.2, light=0.9),
         win(15.4, 2.2, 3.3, 1.15, 3), win(18.2, 1.0, 3.3, 1.15, 1), win(15.4, 2.2, 0.9, 1.3, 3), door(18.5, light=0.6)]
    b = [win(x, 1.6, y, 1.15, 2) for x in (2.2, 5, 8.8, 11.6, 15.2, 18.0) for y in (0.95, 3.3)]
    w = room(-W / 2, W / 2, -z, z, E, front=f, back=b, left=[win(z, 0.7, 3.4, 0.9, 1)], gable="x", ends=T - 0.08)
    gable_roof(-W / 2, W / 2, -z, z, E, T, over=0.32, verge=0.1)
    lean_roof(-W / 2, -W / 2 + 6.55, z, z + 0.95, 2.35, 2.85, over=0.05)
    w["f"].bx(WHITE, 7.95, 10.25, 2.45, 3.23, 0, 0.035)
    x0 = -W / 2 + 7.9                                             # the bay
    room(x0, x0 + 2.4, z, z + 0.6, 2.35, key=WHITE, front=[win(1.2, 2.1, 0.75, 1.45, 3)], left=[win(0.3, 0.42, 0.75, 1.45, 1)], right=[win(0.3, 0.42, 0.75, 1.45, 1)], sides="flr")
    flat_roof(x0, x0 + 2.4, z, z + 0.6, 2.45, over=0.06, board=WHITE)
    hood(-W / 2 + 12.2, 2.3, 1.2, 0.7, z, WHITE)
    hood(-W / 2 + 18.5, 2.3, 1.2, 0.7, z, WHITE)
    for x in (3.3, 9.85, 16.4):
        stack(RED_STACK, x - W / 2, 0, 0.6, 0.6, T - 0.45, T + 0.75, 1)


def hall():
    """Chapel Court #204, seen from Chapel Road: a long one-storey hall in yellow-buff brick under a shallow curved dark
    green-grey roof, a pale green door and a garage-like door in the lower front part, about seven small windows."""
    W, D, E, RISE = 33.1, 13.6, 2.9, 2.0
    z, G = D / 2, "#48524c"
    f = [win(2.2, 1.0, 1.3, 0.95, 1)] + [win(x, 1.0, 1.3, 0.95, 1) for x in (20.6, 23.2, 25.8, 28.4, 31.0)]
    b = [win(x, 1.0, 1.3, 0.95, 1) for x in range(3, 32, 4)]
    w = room(-W / 2, W / 2, -z, z, E, front=f, back=b)
    n = 4 if S["far"] else 10
    h = z + 0.35
    arc = [(h - 2 * h * i / n, E + RISE * (1 - (1 - 2 * i / n) ** 2)) for i in range(n + 1)]
    for (za, ya), (zb, yb) in zip(arc, arc[1:]):
        emit(G, [(-W / 2 - 0.25, ya, za), (W / 2 + 0.25, ya, za), (W / 2 + 0.25, yb, zb), (-W / 2 - 0.25, yb, zb)], [(0, 1, 2, 3)])
    for s in (-1, 1):
        x = s * W / 2
        v = [(x, y - 0.06, q * z / h) for q, y in arc]
        emit(P + "wall", v + [(x, E - 0.06, 0)], [(i, i + 1, n + 1) if s > 0 else (i + 1, i, n + 1) for i in range(n)])
        x = s * (W / 2 + 0.25)
        v = [(x, y, q) for q, y in arc] + [(x, y - 0.22, q) for q, y in arc]
        emit("#6d726d", v, [(i, n + 1 + i, n + 2 + i, i + 1) if s > 0 else (i + 1, n + 2 + i, n + 1 + i, i) for i in range(n)])
        box("#6d726d", -W / 2 - 0.25, W / 2 + 0.25, E - 0.2, E + 0.02, *((h - 0.1, h) if s > 0 else (-h, -h + 0.1)))
    a, c = -12.15, 2.45                                           # the lower front part
    room(a, c, z, z + 4.0, 2.55, front=[win(1.6, 1.0, 1.1, 1.0, 1), door(4.6, 1.0, col="#a9c4a6", light=0.4), door(8.2, 2.6, 2.1, y0=0.02, light=0, col="#c9ccc6"), win(12.4, 1.0, 1.1, 1.0, 1)], sides="flr")
    flat_roof(a, c, z, z + 4.0, 2.68, over=0.12, board=GREY)


def court_end():
    """The Chapel Road end of Rose Terrace (#373), seen: a white boarded gable, below it a white garage door in a brick surround."""
    W, D, E, T = 7.0, 9.0, 2.75, 4.6
    z = D / 2
    side = [door(D * 0.68, 2.9, 2.05, y0=0.02, light=0, col="#e4e4df"), win(D * 0.22, 1.3, 0.95, 1.2, 2)]
    w = room(-W / 2, W / 2, -z, z, E, front=[win(W * 0.27, 2.0, 0.85, 1.35, 3), win(W * 0.75, 2.0, 0.85, 1.35, 3)], back=[win(W * 0.27, 1.6, 0.95, 1.2, 2)],
             right=side, sides="fbr", gable="x", ends=T - 0.08)
    boarded(w["r"], "#ebeae4", 0, D, 2.3, E)
    w["r"].tri("#ebeae4", 0, D, E, D / 2, T - 0.08, 0.03)
    gable_roof(-W / 2, W / 2, -z, z, E, T, over=0.4, verge=0.0)
    gable_roof(W / 2, W / 2 + 0.2, -z, z, E, T, over=0.4, verge=0.0, gutter=None)


def dorm():
    """The low W part of the Grain Road terrace #298, seen: one storey under a tiled roof with a grey box dormer."""
    W, D, E, T = 3.8, 6.5, 2.6, 4.7
    z = D / 2
    room(-W / 2, W / 2, -z, z, E, front=[win(W * 0.5, 2.0, 0.9, 1.25, 3)], back=[win(W * 0.5, 1.4, 0.95, 1.2, 2)], gable="x", ends=T - 0.08)
    gable_roof(-W / 2, W / 2, -z, z, E, T, over=0.3, verge=0.08)
    room(-1.35, 1.35, 0.2, 2.3, 4.35, key=GREY, front=[win(1.35, 1.9, 3.25, 0.95, 2)], sides="flr", y0=2.9)
    flat_roof(-1.35, 1.35, 0.0, 2.3, 4.5, over=0.1, board="#7b7e80")


def ivy():
    """A patch of ivy over an end wall (Grain Road #298, seen), 6 m wide; the wall is behind it."""
    import random
    r = random.Random(3)
    for k in range(9 if S["far"] else 26):
        x, y, a = r.uniform(-2.3, 2.3), r.uniform(0.2, 3.6), r.uniform(0.55, 1.0)
        o = 0.05 + 0.17 * r.random()
        rim = [(x + a * r.uniform(0.75, 1.1) * math.cos(math.tau * i / 7), max(-0.3, y + a * r.uniform(0.75, 1.1) * math.sin(math.tau * i / 7)), 0.02) for i in range(7)]
        emit(("#3c5230", "#46603a", "#34482b", "#506a3f")[k % 4], rim + [(x, y, o)], [(i, (i + 1) % 7, 7) for i in range(7)])


def solar(E, T, zr):
    """Solar panels on the front slope of a roof with its eaves at (E, zr) and its ridge at T; the origin is the house's."""
    k = (T - E) / zr
    for i in range(4):
        a = -2.1 + i * 1.05
        v = [(x, E + (zr - q) * k + 0.09, q) for q in (zr * 0.8, zr * 0.8 - 1.55) for x in (a, a + 1.0)]
        emit("#c3c6c8", [v[0], v[1], v[3], v[2]], [(0, 1, 2, 3)])
        v = [(x, E + (zr - q) * k + 0.1, q) for q in (zr * 0.8 - 0.04, zr * 0.8 - 1.51) for x in (a + 0.04, a + 0.96)]
        emit("#1b2434", [v[0], v[1], v[3], v[2]], [(0, 1, 2, 3)])


def wall_fence():
    """2.4 m of dark brown boards on a low red-brown brick wall (Rose Terrace, seen)."""
    box(P + "wall", -1.2, 1.2, -0.5, 0.5, -0.11, 0.11, skip="d")
    box("#4b382c", -1.2, 1.2, 0.5, 1.5, -0.02, 0.02, skip="d")
    for k in range(17):
        x = -1.2 + k * 0.141
        box("#3f2f25", x, x + 0.012, 0.52, 1.5, 0.02, 0.026, skip="dbu")
    for x in (-1.2, 0.0):
        box("#5a4334", x, x + 0.09, 0.5, 1.56, -0.07, 0.04, skip="d")


ALL = {"mans2": lambda: mansard(2), "mans3": lambda: mansard(3), "mans4": lambda: mansard(4), "mans5": lambda: mansard(5), "mans6": lambda: mansard(6), "block4": block4,
       "panel13": lambda: panel(13.0), "panel13b": lambda: panel(13.0, True), "panel10": lambda: panel(10.2), "terrace": terrace, "terrace_p": lambda: terrace(False),
       "pair_a": pair_a, "pair10": lambda: pair_a(10.4), "det_h": det_h, "gable_front": gable_front, "low_pair": low_pair, "low_hip": low_hip,
       "low_hip1": lambda: low_hip(9.4, 8.6, 1), "bung_g": bung_g, "bung_g2": lambda: bung_g(15.0), "front_gable": front_gable, "link": link, "det_skirt": det_skirt,
       "modern": modern, "row": row, "cottages": cottages, "coast": coast, "coast_end": coast_end, "wing2": wing2, "court": court,
       "mans4n": lambda: mansard(4, 5.4), "panel13c": lambda: panel(13.0, stacks=True), "terrace_n": lambda: terrace(None), "gable_wb": lambda: gable_front(True), "dogrow": dogrow, "hall": hall,
       "court_end": court_end, "dorm": dorm, "tshed": tshed, "pent4": lambda: pent(4.0), "pent7": lambda: pent(7.0), "porch": porch, "garagek": lambda: garage(DARK), "wingk": lambda: wing("#3b352e"),
       "ivy": ivy, "solar_m": lambda: solar(4.95, 7.0, 2.98), "solar_r": lambda: solar(4.95, 6.7, 4.6), "wall_fence": wall_fence,
       "garage": garage, "shed": shed, "wing": wing, "wing0": wing0, "garden_wall": garden_wall, "picket": picket, "board_fence": board_fence, "hedge": hedge}
NEAR_ONLY = ("garden_wall", "picket", "board_fence", "hedge", "wall_fence")                              # not drawn far off

if __name__ == "__main__":
    OUT = []
    try:
        want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
        for nm, fn in ALL.items():
            if want and nm not in want:
                continue
            for far in ((False,) if nm in NEAR_ONLY else (False, True)):
                start(far)
                fn()
                OUT.append(export(P + nm + ("_far" if far else "")))
    except Exception:
        OUT.append(traceback.format_exc())
    with open(LOG, "w") as f:
        f.write("\n".join(OUT) + "\nDONE\n")
