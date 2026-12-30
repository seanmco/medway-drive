# The village of Grain: the shared house types of its streets, and its pub, flint terrace, food shop, village store,
# school and fire station, on the mapped footprints. Placed by scripts/lm_sv_grain_village.gd (see lm_sv_grain_village_kit.py for
# the surfaces). Every model is written twice: <name>.glb and the plain <name>_far.glb for the distance.
#
# Run: blender-launcher.exe --background --python tools/blender/lm_sv_grain_village.py   (log: lm_sv_grain_village.log)
#      add  -- name [name ...]  to build only those
# Sizes, heights and colours: from the survey notes where a building was seen; the rest is plain and says so.
import os, sys, traceback

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import kit
importlib.reload(kit)
import lm_sv_grain_village_kit as K
importlib.reload(K)
from lm_sv_grain_village_kit import *

LOG = os.path.join(kit.HERE, "lm_sv_grain_village.log")
RED_STACK = "ch_brick_old"


def hood(x, y, w, d, z, col, t=0.14, brackets=True):
    """A flat door canopy."""
    box(col, x - w / 2, x + w / 2, y, y + t, z, z + d)
    if brackets and not S["far"]:
        for s in (-1, 1):
            box(col, x + s * (w / 2 - 0.08) - 0.03, x + s * (w / 2 - 0.08) + 0.03, y - 0.35, y, z, z + 0.06)


# ------------------------------------------------------------------------------------------------- shared house types

def semi_c(half=False):
    """Rendered hipped pair with one stack in the middle (TYPE W of the survey: Chapel Road, north side)."""
    W, D, E, T = 16.4, 7.4, 4.75, 7.0
    f, b = [], []
    for s in (-1, 1):
        f += [win(s * 2.3 + W / 2, 2.0, 3.05, 1.2, 4), win(s * 6.2 + W / 2, 1.1, 3.05, 1.2, 2),
              win(s * 3.4 + W / 2, 2.2, 0.95, 1.3, 3), door(s * 6.4 + W / 2)]
        b += [win(s * 2.4 + W / 2, 1.2, 3.05, 1.15, 2), win(s * 6.2 + W / 2, 1.7, 3.05, 1.15, 2),
              win(s * 2.4 + W / 2, 1.7, 1.0, 1.2, 2), door(s * 5.2 + W / 2, col=WHITE)]
    side = [win(D * 0.5, 0.7, 3.2, 1.0, 1)]
    w = room(-W / 2, W / 2, -D / 2, D / 2, E, front=f, back=b, left=side, right=side)
    if half:                                                      # the right-hand house left in bare brick
        for k, u0, u1, ops in (("f", W / 2, W, f), ("r", 0, D, side), ("b", 0, W / 2, b)):
            clad(w[k], u0, u1, BASE, E, ops, RED_STACK, 0.03)
    hip_roof(-W / 2, W / 2, -D / 2, D / 2, E, T)
    stack(RED_STACK, 0, 0, 1.5, 0.65, T - 0.9, T + 1.25, 4)
    for s in (-1, 1):
        hood(s * 6.4, 2.35, 1.5, 0.75, D / 2, WHITE)
    pipe(w["f"], W / 2, E - 0.1)
    pipe(w["b"], W / 2, E - 0.1)


def panel(W, brown=None, stk=False):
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
    gable_roof(-W / 2, W / 2, -D / 2, D / 2, E, T, over=0.3, verge=0.12, board="#efefea" if brown != BROWN else BROWN)
    if stk:
        stack(RED_STACK, -W * 0.2, 0, 0.8, 0.8, T - 0.5, T + 0.9, 2)
    o = 0.0
    for s in (-1, 1):
        x = s * 3.9 * q + W / 2
        if brown and s < 0:                                       # the left house is clad all over upstairs
            w["f"].bx(brown, 0.0, W / 2, 2.55, 3.23, o, o + 0.035)
            w["f"].bx(brown, 0.0, x - w1 / 2, 3.23, E - 0.12, o, o + 0.035)
            w["f"].bx(brown, x + w1 / 2, W / 2, 3.23, E - 0.12, o, o + 0.035)
            if not S["far"]:
                for k in range(1, 5):                             # joints of the boarding
                    w["f"].quad("#47342a" if brown == BROWN else "#5f6d78", 0.0, W / 2, 2.55 + k * 0.136 - 0.01, 2.55 + k * 0.136 + 0.01, o + 0.04)
        else:
            w["f"].bx(WHITE, x - w1 / 2, x + w1 / 2, 2.3, 3.23, o, o + 0.035)
        hood(s * 5.75 * q, 2.32, 1.35, 0.7, D / 2, BROWN)
    pipe(w["f"], W / 2, E - 0.1, DARK)


def terrace(W=9.6):
    """Two houses of a plain brick terrace with a tiled porch roof along the ground floor (Pannell Road, seen from the
    High Street). Copies stand side by side."""
    D, E, T = 7.4, 5.0, 6.5
    f, b = [], []
    for s in (-1, 1):
        x = s * W / 4 + W / 2
        f += [win(x, 2.1, 3.35, 1.15, 3), win(x + s * 0.75, 1.9, 0.85, 1.3, 3), door(x - s * 1.35, light=0.8)]
        b += [win(x, 1.7, 3.35, 1.1, 2), win(x + s * 0.6, 1.7, 0.95, 1.2, 2), door(x - s * 1.4, col=WHITE)]
    z = D / 2
    w = room(-W / 2, W / 2, -z, z, E, front=f, back=b, gable="x", ends=T - 0.08)
    gable_roof(-W / 2, W / 2, -z, z, E, T, over=0.3, verge=0.0, board=WHITE)
    lean_roof(-W / 2, W / 2, z, z + 0.9, 2.42, 2.9, over=0.1, board=BROWN, ends=False)
    if not S["far"]:
        for x in (-W / 2 + 0.05, 0, W / 2 - 0.05):
            box(BROWN, x - 0.05, x + 0.05, 2.0, 2.45, z, z + 0.75)
    stack(RED_STACK, 0, 0.0, 0.95, 0.6, T - 0.5, T + 0.8, 2)


def porch_pair():
    """Modern hipped pair with gabled porches: the two beside the flint terrace, seen square on."""
    W, D, E, T = 12.4, 9.0, 4.95, 8.0
    f, b, z = [], [], D / 2
    for s in (-1, 1):
        f += [win(s * 1.55 + W / 2, 1.15, 3.35, 1.15, 2, head="#9a4a35"), win(s * 4.55 + W / 2, 1.15, 3.35, 1.15, 2, head="#9a4a35"),
              win(s * 1.95 + W / 2, 1.75, 0.95, 1.25, 2, head="#9a4a35")]
        b += [win(s * 1.6 + W / 2, 1.1, 3.35, 1.1, 2), win(s * 4.6 + W / 2, 1.1, 3.35, 1.1, 2),
              win(s * 1.6 + W / 2, 1.7, 0.95, 1.2, 2), door(s * 4.6 + W / 2, col=WHITE)]
    side = [win(z, 0.6, 3.45, 0.95, 1)]
    w = room(-W / 2, W / 2, -z, z, E, front=f, back=b, left=side, right=side)
    hip_roof(-W / 2, W / 2, -z, z, E, T)
    for k, m in w.items():
        m.bx("#c9b8a0", 0, m.L, 2.72, 2.84, 0, 0.02)
    for s in (-1, 1):                                            # porches: brick cheeks, a tiled gable, cream boarding
        x, p = s * 4.7, 1.25
        P = Wall((x - 0.95, z + p), (x + 0.95, z + p))
        P.skin("lm_sv_grain_village_wall", BASE, 2.3, [door(0.95, 0.95, 2.05, light=0.45, col="#e4e4df" if s < 0 else None)])
        fill(P, [door(0.95, 0.95, 2.05, light=0.45, col="#e4e4df" if s < 0 else None)])
        Wall((x + 0.95, z + p), (x + 0.95, z)).skin("lm_sv_grain_village_wall", BASE, 2.3)
        Wall((x - 0.95, z), (x - 0.95, z + p)).skin("lm_sv_grain_village_wall", BASE, 2.3)
        P.tri("#e6dfc8", 0.0, 1.9, 2.3, 0.95, 3.1, 0.0)
        gable_roof(x - 0.95, x + 0.95, z, z + p, 2.3, 3.12, over=0.18, verge=0.12, axis="z", gutter=None)
    pipe(w["f"], W / 2, E - 0.1, DARK)


def pair_a(W=12.8, hoods=True, porch=False):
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
    if porch:
        gable_porch(0, z, 3.0, 1.3)
    for s in (-1, 1):
        stack(RED_STACK, s * 3.2 * q, 0, 0.75, 0.75, T - 0.5, T + 1.0, 2)
    pipe(w["f"], W / 2 + 0.25, E - 0.1)


MOCK, BLACK = "#33291f", "#29251f"


def clad(w, u0, u1, y0, y1, ops, col, o=0.035):
    """Boarding, tiles or brickwork laid over part of a wall, left open at its windows."""
    w.skin(col, y0, y1, [q for q in ops if u0 < (q["a"] + q["b"]) / 2 < u1 and q["y1"] > y0 and q["y0"] < y1], u0, u1, o)


def boards(w, u0, u1, y0, y1, col, step=0.28, o=0.04):
    """Lap joints of boarding."""
    if not S["far"]:
        y = y0 + step
        while y < y1 - 0.05:
            w.quad(col, u0, u1, y - 0.012, y + 0.012, o)
            y += step


def mansard():
    """TYPE M of the survey: brick below, the upper floor a steep tile-hung slope all round, then a shallow hipped top;
    two small stacks. St James Road type, here on Chapel Road."""
    W, D, E, T, I = 16.0, 7.6, 2.62, 6.6, 0.55
    f, b = [], []
    for s in (-1, 1):
        f += [win(s * 5.2 + W / 2, 2.3, 0.85, 1.35, 3), door(s * 2.2 + W / 2, light=0.5)]
        b += [win(s * 5.2 + W / 2, 1.8, 0.95, 1.2, 2), door(s * 1.8 + W / 2, col=WHITE)]
    x, z = W / 2, D / 2
    room(-x, x, -z, z, E, front=f, back=b, left=[win(z, 0.7, 1.0, 1.0, 1)], right=[win(z, 0.7, 1.0, 1.0, 1)])
    o, y0, y1 = 0.16, E - 0.12, 5.0
    a = [(-x - o, y0, z + o), (x + o, y0, z + o), (x + o, y0, -z - o), (-x - o, y0, -z - o)]
    c = [(-x + I, y1, z - I), (x - I, y1, z - I), (x - I, y1, -z + I), (-x + I, y1, -z + I)]
    emit(K.PRE + "roof", a + c, [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)])
    emit(BROWN, a, [(3, 2, 1, 0)])
    hip_roof(-x + I, x - I, -z + I, z - I, y1, T, over=0.28, board=BROWN)
    for side in (1, -1):                                          # upright windows standing in the slope
        w = Wall((-x, z), (x, z)) if side > 0 else Wall((x, -z), (-x, -z))
        q = [win(s * 5.2 + x, 2.1, 3.2, 1.2, 3) for s in (-1, 1)] + [win(s * 2.1 + x, 1.15, 3.2, 1.2, 2) for s in (-1, 1)]
        for g in q:
            w.bx(WHITE, g["a"] - 0.05, g["b"] + 0.05, g["y0"] - 0.05, g["y1"] + 0.08, -0.62, -0.1)
        fill(w, q)
    for s in (-1, 1):
        hood(s * 2.2, 2.3, 1.4, 0.7, z, WHITE)
        stack(RED_STACK, s * 3.9, 0, 0.65, 0.65, T - 0.8, T + 0.7, 2)
    if not S["far"]:
        for s in (-1, 1):
            pipe(Wall((-x, z), (x, z)), x + s * 7.7, E)


def gable_porch(x, z, w=1.7, d=1.2, key=None, h=2.25, light=0.45, col=None):
    key = key or K.PRE + "wall"
    P = Wall((x - w / 2, z + d), (x + w / 2, z + d))
    q = [door(w / 2, 0.95, 2.05, light=light, col=col)]
    P.skin(key, BASE, h, q)
    fill(P, q)
    Wall((x + w / 2, z + d), (x + w / 2, z)).skin(key, BASE, h)
    Wall((x - w / 2, z), (x - w / 2, z + d)).skin(key, BASE, h)
    P.tri(key, 0, w, h, w / 2, h + 0.75)
    gable_roof(x - w / 2, x + w / 2, z, z + d, h, h + 0.8, over=0.15, verge=0.1, axis="z", gutter=None, board=BROWN)


def house_145():
    """Cream rendered house facing the pub: low hipped roof, brown and white casements, a small middle window, an arched
    porch under a gable, two framed bays at the left."""
    W, D, E, T = 16.3, 7.5, 4.85, 6.7
    f = [win(W * k, 1.5, 3.2, 1.15, 2) for k in (0.12, 0.33, 0.67, 0.88)] + [win(W * 0.5, 0.7, 3.4, 0.9, 1), win(W * 0.67, 1.7, 0.95, 1.25, 3), win(W * 0.88, 1.7, 0.95, 1.25, 3)]
    b = [win(W * k, 1.3, y, 1.15, 2) for k in (0.15, 0.4, 0.62, 0.85) for y in (0.95, 3.25)]
    s = [win(D / 2, 0.9, 3.3, 1.0, 1)]
    w = room(-W / 2, W / 2, -D / 2, D / 2, E, front=f, back=b, left=s, right=s)
    hip_roof(-W / 2, W / 2, -D / 2, D / 2, E, T)
    for k in (0.12, 0.33):                                        # the bays
        c = W * (k - 0.5)
        box("#6b4330", c - 1.2, c + 1.2, BASE, 0.75, D / 2, D / 2 + 0.6, skip="db")
        q = [win(1.2, 2.2, 0.82, 1.5, 3, frame="#6b4330", sill=None)]
        box("#6b4330", c - 1.2, c + 1.2, 0.75, 2.5, D / 2, D / 2 + 0.6 - 0.09, skip="db")
        fill(Wall((c - 1.2, D / 2 + 0.6), (c + 1.2, D / 2 + 0.6)), q)
        box("#5b4a42", c - 1.3, c + 1.3, 2.42, 2.56, D / 2, D / 2 + 0.7)
    gable_porch(0, D / 2, 1.9, 1.3)
    stack(RED_STACK, W * 0.3, 0, 0.8, 0.8, T - 0.7, T + 0.8, 2)


def house_148():
    """House with a great spreading hipped roof coming down low: black-stained boarding above, brick below, an aerial."""
    W, D, E, T = 16.3, 7.6, 4.3, 7.2
    f = [win(W * k, 1.6, 2.95, 1.0, 3) for k in (0.17, 0.5, 0.83)] + [win(W * 0.17, 2.0, 0.9, 1.3, 3), win(W * 0.83, 2.0, 0.9, 1.3, 3), door(W * 0.44), win(W * 0.55, 1.0, 1.0, 1.1, 1)]
    b = [win(W * k, 1.5, y, 1.0, 2) for k in (0.17, 0.5, 0.83) for y in (0.95, 2.95)]
    w = room(-W / 2, W / 2, -D / 2, D / 2, E, front=f, back=b)
    for k, ops in (("f", f), ("b", b), ("l", []), ("r", [])):
        clad(w[k], 0, w[k].L, 2.55, E, ops, BLACK)
        if k in "lr":
            boards(w[k], 0, w[k].L, 2.55, E, "#1a1714")
    hip_roof(-W / 2, W / 2, -D / 2, D / 2, E, T, over=0.75, board="#2c2621")
    hood(W * (0.44 - 0.5), 2.3, 1.5, 0.8, D / 2, BLACK)
    if not S["far"]:
        box(GREY, 2.0, 2.04, T - 0.1, T + 1.9, 0, 0.04)
        for k in range(4):
            box(GREY, 1.7, 2.34, T + 1.5 + k * 0.1, T + 1.52 + k * 0.1, 0.01, 0.03)


def house_154():
    """West half white, the rest black boarding over white; brown hipped roof, a chunky brick chimney with pots, a white
    gabled porch."""
    W, D, E, T = 15.1, 7.2, 4.6, 6.4
    f = [win(W * k, 1.6, 3.05, 1.1, 3) for k in (0.13, 0.38, 0.62, 0.87)] + [win(W * 0.13, 1.9, 0.9, 1.3, 3), win(W * 0.87, 1.9, 0.9, 1.3, 3), win(W * 0.68, 1.4, 0.95, 1.2, 2)]
    b = [win(W * k, 1.4, y, 1.1, 2) for k in (0.15, 0.4, 0.62, 0.85) for y in (0.95, 3.05)]
    w = room(-W / 2, W / 2, -D / 2, D / 2, E, front=f, back=b)
    # seen from the street the white half is at the right (west)
    for k, ops, a, c in (("f", f, 0, W / 2), ("l", [], 0, D), ("b", b, W / 2, W)):
        clad(w[k], a, c, 2.6, E, ops, BLACK)
    boards(w["l"], 0, D, 2.6, E, "#1a1714")
    hip_roof(-W / 2, W / 2, -D / 2, D / 2, E, T, over=0.4)
    stack(RED_STACK, -W * 0.18, 0.3, 1.3, 0.9, T - 1.0, T + 1.2, 4)
    gable_porch(-W * 0.02, D / 2, 1.8, 1.2)


def house_25():
    """Yellow brick with white block quoins and red bands, its gable to the street and a lower one on the recessed right."""
    W, D, E, T, WA = 11.6, 8.5, 5.0, 7.6, K.PRE + "wall"
    z, m = D / 2, 0.7                                             # the left part stands to x = m
    Q, B = "#e6e4dc", "#8f4a36"
    fl = [win(2.0, 1.9, 3.3, 1.2, 3), win(4.9, 1.5, 3.3, 1.2, 3), win(2.0, 2.2, 0.85, 1.4, 3), door(5.2, col=WHITE)]
    fr = [win(2.6, 1.9, 3.1, 1.15, 3), win(2.6, 2.2, 0.85, 1.4, 3)]
    A = Wall((-W / 2, z), (m, z))
    C = Wall((m, z - 1.4), (W / 2, z - 1.4))
    for w, ops, e in ((A, fl, E), (C, fr, E - 0.3)):
        w.skin(WA, BASE, e, ops)
        fill(w, ops)
        w.bx(B, 0, w.L, 2.62, 2.8, 0, 0.02, ends=False)
        for q in ops:
            w.quad(B, q["a"] - 0.1, q["b"] + 0.1, q["y1"], q["y1"] + 0.2, 0.012)
        if not S["far"]:
            for u in (0, w.L):
                for i in range(int(e / 0.3)):
                    n = 0.36 if i % 2 else 0.22
                    w.quad(Q, u if u == 0 else u - n, n if u == 0 else u, i * 0.3 + 0.02, i * 0.3 + 0.28, 0.014)
    A.tri(WA, 0, A.L, E, A.L / 2, T - 0.08)
    C.tri(WA, 0, C.L, E - 0.3, C.L / 2, 6.7)
    Wall((m, z), (m, -z)).skin(WA, BASE, E)
    side = [win(D * 0.35, 1.0, 3.3, 1.1, 2), win(D * 0.7, 1.2, 1.0, 1.1, 2)]
    L = Wall((-W / 2, -z), (-W / 2, z)); L.skin(WA, BASE, E, side); fill(L, side)
    Rr = Wall((W / 2, z - 1.4), (W / 2, -z)); Rr.skin(WA, BASE, E - 0.3)
    N = Wall((W / 2, -z), (-W / 2, -z)); bk = [win(2.6, 1.6, y, 1.15, 2) for y in (0.95, 3.2)] + [win(8.2, 1.6, y, 1.15, 2) for y in (0.95, 3.2)]
    N.skin(WA, BASE, E - 0.3, bk); fill(N, bk)
    N.tri(WA, 0, W / 2 - m, E - 0.3, (W / 2 - m) / 2, 6.7); N.tri(WA, W / 2 - m, N.L, E - 0.3, (W / 2 - m + N.L) / 2, T - 0.2)
    gable_roof(-W / 2, m, -z, z, E, T, over=0.3, verge=0.25, axis="z")
    gable_roof(m, W / 2, -z, z - 1.4, E - 0.3, 6.8, over=0.3, verge=0.25, axis="z")
    stack(WA, -W / 2 + 0.2, -0.5, 0.8, 0.8, 4.5, T + 0.9, 2, along="z")


def house_26():
    """One and a half storeys in the same yellow brick, quoins and bands: a big roof with a small gabled dormer, and three
    white windows in the end gable. The front here is the side to the drive; the gable end stands by the road."""
    W, D, E, T, WA = 10.7, 6.5, 3.2, 6.6, K.PRE + "wall"
    B, Q = "#8f4a36", "#e6e4dc"
    f = [win(2.2, 1.9, 0.9, 1.3, 3), door(5.0), win(8.3, 1.9, 0.9, 1.3, 3)]
    e = [win(D * 0.27, 1.3, 0.9, 1.3, 2), win(D * 0.73, 1.3, 0.9, 1.3, 2)]
    w = room(-W / 2, W / 2, -D / 2, D / 2, E, front=f, back=f, left=e, right=e, gable="x", ends=T - 0.08)
    gable_roof(-W / 2, W / 2, -D / 2, D / 2, E, T, over=0.35, verge=0.2)
    for k in "lrf":
        w[k].bx(B, 0, w[k].L, 2.5, 2.68, 0, 0.02, ends=False)
        for u in (0, w[k].L) if not S["far"] else ():
            for i in range(10):
                n = 0.36 if i % 2 else 0.22
                w[k].quad(Q, u if u == 0 else u - n, n if u == 0 else u, i * 0.3 + 0.02, i * 0.3 + 0.28, 0.014)
    for k in "lr":                                                # the window up in the gable
        g = Wall(w[k].p, (w[k].p[0] + w[k].u[0] * D, w[k].p[1] + w[k].u[1] * D))
        q = [win(D / 2, 1.2, 3.75, 1.15, 2)]
        g.bx(WHITE, D / 2 - 0.62, D / 2 + 0.62, 3.7, 4.95, 0, 0.012)
        g.p = (g.p[0] + g.n[0] * (R + 0.02), g.p[1] + g.n[1] * (R + 0.02))
        fill(g, q)
    dormer(1.6, D / 2 - 0.5, 1.7, 3.9, 1.1)
    stack(WA, -2.4, 0, 0.75, 0.75, T - 0.6, T + 0.9, 2)


def dormer(x, z, w, y, h, back=2.2):
    """A small gabled dormer whose window stands at z."""
    F = Wall((x - w / 2, z), (x + w / 2, z))
    q = [win(w / 2, w - 0.3, y + 0.1, h, 2, sill=None)]
    F.skin(WHITE, y - 0.6, y + h + 0.2, q)
    fill(F, q)
    F.tri(WHITE, 0, w, y + h + 0.2, w / 2, y + h + 0.8)
    for s in (-1, 1):
        a, b = (x + s * w / 2, z), (x + s * w / 2, z - back)
        Wall(*((a, b) if s > 0 else (b, a))).skin(WHITE, y - 0.6, y + h + 0.2)
    gable_roof(x - w / 2, x + w / 2, z - back - 0.6, z, y + h + 0.2, y + h + 0.85, over=0.12, verge=0.12, axis="z", gutter=None)


def house_274():
    """Red-orange brick, a storey and a half under a big red-brown roof: a wide front gable with raised diamond brickwork
    and two gabled dormers."""
    W, D, E, T, WA = 7.1, 15.6, 3.2, 7.0, K.PRE + "wall"
    f = [win(W * 0.5, 2.4, 0.85, 1.4, 4), win(W * 0.5, 1.8, 3.5, 1.2, 3)]
    # the gable faces the street; the upper window needs wall behind it, so the skin runs to 4.9 between the slopes
    z = D / 2
    room(-W / 2, W / 2, -z, z, E, front=f[:1], back=[win(W * 0.5, 1.8, 0.95, 1.2, 2)], left=[win(D * 0.75, 1.6, 0.95, 1.2, 2), door(D * 0.55), win(D * 0.3, 1.6, 0.95, 1.2, 2)], right=[win(D * 0.3, 1.6, 0.95, 1.2, 2), win(D * 0.7, 1.6, 0.95, 1.2, 2)], gable="z", ends=T - 0.08)
    F = Wall((-W / 2, z + 0.1), (W / 2, z + 0.1))
    F.bx(WHITE, W / 2 - 0.95, W / 2 + 0.95, 3.45, 4.75, -0.1, -R - 0.005)
    fill(F, f[1:])
    if not S["far"]:                                              # the lattice of raised bricks
        r = 0.035
        for i in range(-9, 10):
            for s in (-1, 1):
                pts = [(u, 3.3 + s * (u - W / 2) + i * 0.62) for u in (k * 0.31 + 0.12 for k in range(23))]
                ok = [(u, y) for u, y in pts if 3.3 < y < 3.25 + (T - E) * (1 - abs(u - W / 2) / (W / 2)) - 0.25 and not (abs(u - W / 2) < 1.05 and y < 4.9)]
                for (u0, y0), (u1, y1) in zip(ok, ok[1:]):
                    if u1 - u0 < 0.35:
                        o = 0.02 - 0.1
                        emit("#b0583a", [F.P(u0, y0 - r, o), F.P(u1, y1 - r, o), F.P(u1, y1 + r, o), F.P(u0, y0 + r, o)], [(0, 1, 2, 3)])
    gable_roof(-W / 2, W / 2, -z, z, E, T, over=0.35, verge=0.3, axis="z")
    stack(RED_STACK, 0, -2.0, 0.8, 0.8, T - 0.5, T + 0.9, 2, along="z")
    for q in (-4.4, 2.6):
        turned(dormer, q, 2.95, 1.7, 4.15, 0.95)


def pub_store():
    """The pub's outbuilding at the back of its car park: white front, three pairs of black garage doors, bare
    yellow-brown brick ends with a small blocked opening."""
    W, D, E, T, WA = 13.2, 5.6, 2.6, 4.9, K.PRE + "wall"
    f = [door(W * k, 2.5, 2.15, y0=0.02, col="#1f2022", light=0, frame="#1f2022") for k in (0.2, 0.5, 0.8)]
    w = room(-W / 2, W / 2, -D / 2, D / 2, E, front=f, sides="blr", gable="x", ends=T - 0.08)
    w["f"].skin("ch_render", BASE, E, f)
    fill(w["f"], f)
    if not S["far"]:
        for q in f:
            m = (q["a"] + q["b"]) / 2
            w["f"].quad("#0f1011", m - 0.02, m + 0.02, 0.05, 2.1, -R + 0.006)
        n = 8
        c = w["r"].P(D / 2, 3.4, 0.01)
        emit("#6e604a", [(c[0], c[1] + math.cos(math.tau * k / n) * 0.22, c[2] - math.sin(math.tau * k / n) * 0.22) for k in range(n)][::-1], [tuple(range(n))])
    gable_roof(-W / 2, W / 2, -D / 2, D / 2, E, T, over=0.3, verge=0.1, board="#3d3530")


def chapel():
    """The old chapel at the corner of Doggetts Row: brown-red brick, low eaves under a steep dark slate roof, three broad
    windows with pale surrounds, a small lean-to."""
    W, D, E, T = 16.4, 8.2, 3.4, 7.7
    f = [win(W * k, 2.0, 1.0, 1.75, 3, frame="#d8d5cb") for k in (0.22, 0.5, 0.78)]
    w = room(-W / 2, W / 2, -D / 2, D / 2, E, front=f, back=f, left=[win(D / 2, 1.8, 1.2, 1.6, 2)], right=[win(D / 2, 1.8, 1.2, 1.6, 2)], gable="x", ends=T - 0.08)
    for k in "fb" if not S["far"] else ():
        for q in f:
            for a, b, c, d in ((q["a"] - 0.24, q["a"], 0.9, 2.95), (q["b"], q["b"] + 0.24, 0.9, 2.95), (q["a"] - 0.24, q["b"] + 0.24, 2.75, 3.0)):
                w[k].bx("#cfcabb", a, b, c, d, 0, 0.04)
    gable_roof(-W / 2, W / 2, -D / 2, D / 2, E, T, over=0.3, verge=0.15, board="#3a3b3d")
    x0, x1, z = -W / 2 + 0.3, -W / 2 + 2.5, D / 2
    room(x0, x1, z, z + 1.7, 2.1, front=[win(1.1, 0.9, 1.0, 0.9, 1, frame="#7d93a5")], right=[door(0.85, col="#5a3a28")], sides="flr")
    lean_roof(x0, x1, z, z + 1.7, 2.1, 3.1, board="#3a3b3d")


def cottage_pair():
    """Older white rendered pair: black window surrounds, a slate-brown gable roof and one big red chimney."""
    W, D, E, T = 13.2, 8.7, 4.4, 6.5
    f, b = [], []
    for s in (-1, 1):
        f += [win(s * 1.6 + W / 2, 1.2, 2.9, 1.1, 2), win(s * 4.6 + W / 2, 1.3, 2.9, 1.1, 2), win(s * 4.3 + W / 2, 1.6, 0.9, 1.25, 2), door(s * 1.7 + W / 2)]
        b += [win(s * 4.4 + W / 2, 1.4, y, 1.1, 2) for y in (0.95, 2.9)]
    w = room(-W / 2, W / 2, -D / 2, D / 2, E, front=f, back=b, gable="x", ends=T - 0.08)
    for q in f if not S["far"] else ():
        if q["kind"] == "w":
            for a, c, y0, y1 in ((q["a"] - 0.13, q["a"], q["y0"] - 0.08, q["y1"] + 0.13), (q["b"], q["b"] + 0.13, q["y0"] - 0.08, q["y1"] + 0.13), (q["a"], q["b"], q["y1"], q["y1"] + 0.13)):
                w["f"].bx("#1e1f20", a, c, y0, y1, 0, 0.03)
    gable_roof(-W / 2, W / 2, -D / 2, D / 2, E, T, over=0.3, verge=0.12)
    stack("ch_brick_old", 0, 0, 1.9, 0.9, T - 0.7, T + 1.4, 5)


def terrace_four():
    """Yellow brick terrace of four: red heads, four doors in two pairs, each pair under one small tiled canopy."""
    W, D, E, T = 14.6, 9.2, 4.9, 7.0
    B = "#96503a"
    f = [win(W * k, 1.5, 3.2, 1.15, 2, head=B) for k in (0.08, 0.25, 0.42, 0.58, 0.75, 0.92)]
    b = []
    for c in (0.25, 0.75):
        f += [door(W * c - 0.6, light=0.5), door(W * c + 0.6, light=0.5), win(W * (c - 0.165), 1.7, 0.9, 1.3, 3, head=B), win(W * (c + 0.165), 1.7, 0.9, 1.3, 3, head=B)]
        b += [win(W * (c + s * 0.12), 1.5, y, 1.1, 2) for s in (-1, 1) for y in (0.95, 3.2)]
    room(-W / 2, W / 2, -D / 2, D / 2, E, front=f, back=b, gable="x", ends=T - 0.08)
    gable_roof(-W / 2, W / 2, -D / 2, D / 2, E, T, over=0.3, verge=0.1)
    for c in (-0.25, 0.25):
        lean_roof(W * c - 1.3, W * c + 1.3, D / 2, D / 2 + 0.8, 2.4, 2.78, over=0.08)


def wing_pair():
    """Yellow-brown pair with a gabled wing standing forward at each end and a recessed middle; black bargeboards."""
    W, D, E, T, g, r = 12.7, 8.4, 4.4, 6.2, 4.4, 1.7
    z, G, BK = D / 2, W / 2 - g, "#1f2022"
    WA = K.PRE + "wall"
    for s in (-1, 1):
        a, b = (-W / 2, -G) if s < 0 else (G, W / 2)
        ops = [win(g / 2, 2.0, 2.95, 1.1, 3), win(g / 2, 2.3, 0.85, 1.35, 3)]
        w = Wall((a, z), (b, z)); w.skin(WA, BASE, E, ops); fill(w, ops)
        w.tri(WA, 0, g, E, g / 2, E + 1.6)
        gable_roof(a, b, 0.0, z, E, E + 1.68, over=0.3, verge=0.25, axis="z", board=BK)
        (Wall((b, z), (b, z - r)) if s < 0 else Wall((a, z - r), (a, z))).skin(WA, BASE, E)
    m = [win(G * k, 1.1, 2.95, 1.1, 2) for k in (0.5, 1.5)] + [door(G * k) for k in (0.6, 1.4)]
    w = Wall((-G, z - r), (G, z - r)); w.skin(WA, BASE, E, m); fill(w, m)
    bk = [win(W * k, 1.6, y, 1.1, 2) for k in (0.15, 0.4, 0.6, 0.85) for y in (0.95, 2.95)]
    room(-W / 2, W / 2, -z, z, E, back=bk, sides="blr")
    for x, f in ((-W / 2, 1), (W / 2, 0)):
        w = Wall((x, -z), (x, z - r)) if f else Wall((x, z - r), (x, -z))
        w.tri(WA, 0, w.L, E, w.L / 2, T - 0.08)
    gable_roof(-W / 2, W / 2, -z, z - r, E, T, over=0.3, verge=0.15, board=BK)
    hood(0, 2.3, 3.4, 0.7, z - r, BK, brackets=False)


def blue_house():
    """The bright blue house at the lane to the beach: two storeys under a nearly flat roof, one small window up and two
    down, a blue lean-to beside it (the mapped small part, made by the usual low addition)."""
    W, D, E = 7.5, 8.8, 4.9
    side = [win(D * 0.5, 1.1, 3.2, 1.1, 2, top=0.4), win(D * 0.28, 1.1, 0.95, 1.2, 2, top=0.4), win(D * 0.72, 1.1, 0.95, 1.2, 2, top=0.4)]
    f = [win(W * 0.3, 1.2, 3.2, 1.1, 2, top=0.4), win(W * 0.3, 1.4, 0.95, 1.2, 2, top=0.4), door(W * 0.7, col=WHITE)]
    room(-W / 2, W / 2, -D / 2, D / 2, E, front=f, back=f, left=side, right=side)
    flat_roof(-W / 2, W / 2, -D / 2, D / 2, E + 0.25, over=0.2, board=WHITE)


def tile_hung():
    """Red-brown brick below, red hanging tiles above, brown hipped roof, dark brown windows (lane to the beach)."""
    W, D, E, T = 12.0, 9.0, 4.7, 7.0
    dk = "#3a2a20"
    f = [win(W * k, 1.6, 3.1, 1.1, 3, frame=dk) for k in (0.17, 0.5, 0.83)] + [win(W * 0.17, 2.0, 0.9, 1.3, 3, frame=dk), door(W * 0.5, col=dk, frame=dk), win(W * 0.83, 2.0, 0.9, 1.3, 3, frame=dk)]
    s = [win(D * 0.3, 1.2, 3.1, 1.1, 2, frame=dk), win(D * 0.7, 1.4, 0.95, 1.2, 2, frame=dk)]
    w = room(-W / 2, W / 2, -D / 2, D / 2, E, front=f, back=f, left=s, right=s)
    for k, ops in (("f", f), ("b", f), ("l", s), ("r", s)):
        clad(w[k], 0, w[k].L, 2.6, E, ops, "ch_tile", 0.06)
    hip_roof(-W / 2, W / 2, -D / 2, D / 2, E, T, over=0.4, board=dk)
    stack(RED_STACK, 1.5, 0, 0.8, 0.8, T - 0.8, T + 0.8, 2)


def timber_gable():
    """White render with thin mock-timber strips, a steep gable to the road with a square bay up and down, one tall slim
    chimney."""
    W, D, E, T = 9.5, 6.3, 4.6, 8.2
    z = D / 2
    c = "#4c443c"
    f = [win(W * 0.8, 1.3, 0.95, 1.2, 2), win(W * 0.8, 1.1, 3.1, 1.1, 2), door(W * 0.6)]
    s = [win(z, 1.2, 0.95, 1.2, 2), win(z, 1.2, 3.1, 1.1, 2)]
    w = room(-W / 2, W / 2, -z, z, E, front=f, back=[win(W * k, 1.3, y, 1.15, 2) for k in (0.2, 0.75) for y in (0.95, 3.1)], left=s, right=s, gable="z", ends=T - 0.08)
    gable_roof(-W / 2, W / 2, -z, z, E, T, over=0.35, verge=0.35, axis="z", board=c)
    x0, x1 = -W * 0.4, -W * 0.08
    box("ch_render", x0, x1, BASE, 4.75, z, z + 0.7 - 0.1, skip="db")
    B = Wall((x0, z + 0.7), (x1, z + 0.7))
    for y in (0.85, 3.1):
        fill(B, [win(B.L / 2, B.L - 0.2, y, 1.4, 3, frame=c, sill=None)])
        B.bx("ch_render", 0, B.L, y - 0.5, y, -0.7, 0.0)
    box(c, x0 - 0.1, x1 + 0.1, 4.7, 4.85, z, z + 0.8)
    if not S["far"]:
        for k in range(1, 12):
            u = W * k / 12
            y1 = E + (T - E) * (1 - abs(u - W / 2) / (W / 2)) - 0.35
            if y1 > 5.0:
                w["f"].bx(c, u - 0.05, u + 0.05, 4.9, y1, 0, 0.03, bottom=False)
        w["f"].bx(c, 0.05, W - 0.05, 4.78, 4.92, 0, 0.035)
        for u in (W * 0.62, W * 0.71, W * 0.89, W * 0.98):
            w["f"].bx(c, u - 0.04, u + 0.04, 2.8, 4.78, 0, 0.03, bottom=False)
        w["f"].bx(c, W * 0.55, W - 0.05, 2.7, 2.82, 0, 0.035)
    stack("ch_brick_old", W * 0.3, -0.6, 0.6, 0.6, 5.5, T + 1.4, 1)


def clay_cottage():
    """One-storey orange-pink brick cottage under a steep orange clay roof, black gutters, one window, a front door and a
    black boarded door."""
    W, D, E, T = 15.0, 6.6, 2.45, 5.4
    f = [win(W * 0.2, 1.3, 0.95, 1.15, 2), door(W * 0.38, col="#7d8f9c"), win(W * 0.62, 1.3, 0.95, 1.15, 2), door(W * 0.85, 1.1, 2.1, col="#1f2022", light=0)]
    room(-W / 2, W / 2, -D / 2, D / 2, E, front=f, back=[win(W * k, 1.2, 0.95, 1.1, 2) for k in (0.25, 0.7)], gable="x", ends=T - 0.08)
    gable_roof(-W / 2, W / 2, -D / 2, D / 2, E, T, over=0.25, verge=0.08, board="#1f2022", gutter="#1f2022")
    if not S["far"]:                                              # a tiny rooflight
        k = (T - E) / (D / 2)
        z = 1.7
        y = T - z * k
        emit("#2a3036", [(1.0, y - 0.3 * k + 0.05, z + 0.3), (1.6, y - 0.3 * k + 0.05, z + 0.3), (1.6, y + 0.3 * k + 0.05, z - 0.3), (1.0, y + 0.3 * k + 0.05, z - 0.3)], [(0, 1, 2, 3)])


def bung_end():
    """Bungalow with its gable to the lane: smooth render, black bargeboards, two white windows, a low roof, a thin stack."""
    W, D, E, T = 8.5, 13.0, 2.65, 4.5
    f = [win(W * 0.27, 1.8, 0.85, 1.3, 2), win(W * 0.73, 1.8, 0.85, 1.3, 2)]
    s = [win(D * 0.25, 1.5, 0.95, 1.2, 2), door(D * 0.5), win(D * 0.75, 1.5, 0.95, 1.2, 2)]
    room(-W / 2, W / 2, -D / 2, D / 2, E, front=f, back=f, left=s, right=s, gable="z", ends=T - 0.08)
    gable_roof(-W / 2, W / 2, -D / 2, D / 2, E, T, over=0.3, verge=0.25, axis="z", board="#1f2022")
    stack(RED_STACK, 1.4, -1.0, 0.45, 0.45, T - 0.6, T + 0.8, 1)


def bung_w():
    """Wide hipped bungalow: a door and three windows to the road."""
    W, D, E, T = 13.0, 8.0, 2.65, 4.4
    f = [win(W * 0.14, 2.0, 0.85, 1.3, 3), door(W * 0.36, light=1.2, col=WHITE), win(W * 0.52, 1.2, 0.95, 1.2, 2), win(W * 0.82, 2.2, 0.85, 1.3, 3)]
    s = [win(D * 0.5, 1.2, 0.95, 1.2, 2)]
    room(-W / 2, W / 2, -D / 2, D / 2, E, front=f, back=[win(W * k, 1.5, 0.95, 1.2, 2) for k in (0.2, 0.5, 0.8)], left=s, right=s)
    hip_roof(-W / 2, W / 2, -D / 2, D / 2, E, T, over=0.4)
    stack(RED_STACK, W * 0.2, 0, 0.7, 0.7, T - 0.6, T + 0.75, 2)


def two_gables():
    """Dark red brick with two front gables under a slate roof, facing the field at the south end."""
    W, D, E, T, WA = 10.0, 7.0, 4.7, 7.0, K.PRE + "wall"
    z, g = D / 2, 3.6
    f = [win(W * k, 1.7, y, 1.2, 3) for k in (0.2, 0.8) for y in (0.9, 3.1)] + [door(W * 0.5), win(W * 0.5, 0.9, 3.2, 1.0, 1)]
    w = room(-W / 2, W / 2, -z, z, E, front=f, back=f[:4], left=[win(z, 0.8, 3.2, 1.0, 1)], right=[win(z, 0.8, 3.2, 1.0, 1)], gable="x", ends=T - 0.08)
    gable_roof(-W / 2, W / 2, -z, z, E, T, over=0.3, verge=0.12)
    for s in (-1, 1):
        c = s * W * 0.3
        w["f"].tri(WA, c + W / 2 - g / 2, c + W / 2 + g / 2, E - 0.05, c + W / 2, E + 1.55, 0.03)
        gable_roof(c - g / 2, c + g / 2, 0.3, z + 0.03, E, E + 1.65, over=0.2, verge=0.25, axis="z", gutter=None)


def det_h():
    """Small modern detached house under a hipped roof (Doggetts Row, west side: only its top was seen)."""
    W, D, E, T = 7.7, 5.7, 4.9, 6.9
    f = [win(W * 0.25, 1.15, 3.3, 1.15, 2, head="#9a4a35"), win(W * 0.75, 1.15, 3.3, 1.15, 2, head="#9a4a35"), win(W * 0.68, 1.9, 0.95, 1.3, 3, head="#9a4a35"), door(W * 0.2)]
    b = [win(W * 0.25, 1.1, 3.3, 1.1, 2), win(W * 0.75, 1.1, 3.3, 1.1, 2), door(W * 0.35, 1.6, 2.05, light=1.4, col=WHITE)]
    side = [win(D / 2, 0.6, 3.4, 0.95, 1)]
    room(-W / 2, W / 2, -D / 2, D / 2, E, front=f, back=b, left=side, right=side)
    hip_roof(-W / 2, W / 2, -D / 2, D / 2, E, T, over=0.3)
    hood(-W / 2 + W * 0.2, 2.32, 1.3, 0.7, D / 2, WHITE)


def beach_house():
    """The white house at the beach end: smooth white below, red-brown hanging tiles above, one white bay full height at the
    inland end, a black door and wide black glazed doors to the lane, a low flat-roofed part with a rail at the beach end."""
    x0, x1, D, E, T, WA = -2.5, 6.5, 5.6, 4.6, 6.3, K.PRE + "wall"
    z, c, g, bk = D / 2, 4.95, 2.6, "#1b1c1e"
    f = [door(0.95, 0.98, 2.1, col=bk, frame=bk, light=0), door(3.6, 2.5, 2.1, col=bk, frame=bk, light=0), win(7.45, 1.7, 0.95, 1.2, 3),
         win(1.5, 1.7, 3.05, 1.05, 3), win(4.6, 1.9, 3.05, 1.05, 3), win(7.45, 1.3, 3.05, 1.05, 2)]
    b = [win(k, 1.4, y, 1.1, 2) for k in (2.0, 6.8) for y in (0.95, 3.05)]
    l = [win(D / 2, 1.9, 3.05, 1.05, 3)]
    r = [win(D * 0.5, 1.2, 0.95, 1.2, 2)]
    w = room(x0, x1, -z, z, E, front=f, back=b, left=l, right=r, gable="x", ends=T - 0.08)
    for u in (3.02, 4.18):                                        # the panes of the wide doors
        w["f"].quad("#15%02x30" % 42, u - 0.46, u + 0.46, 0.35, 2.06, -R + 0.012 if not S["far"] else 0.06, a=0.25)
    clad(w["f"], 0, c - x0 - g / 2, 2.6, E, f, "ch_tile", 0.06)
    clad(w["b"], 0, x1 - x0, 2.6, E, b, "ch_tile", 0.06)
    for s, ops in (("l", l), ("r", ())):
        clad(w[s], 0, D, 2.6, E, ops, "ch_tile", 0.06)
        w[s].tri("ch_tile", 0, D, E, D / 2, T - 0.1, 0.06)
    gable_roof(x0, x1, -z, z, E, T, over=0.3, verge=0.18)
    w["f"].tri(WA, c - x0 - g / 2, c - x0 + g / 2, E - 0.05, c - x0, E + 1.15, 0.03)
    gable_roof(c - g / 2, c + g / 2, 0.2, z + 0.03, E, E + 1.2, over=0.12, verge=0.18, axis="z", gutter=None)
    q = [win(1.9, 1.5, 0.9, 1.2, 2, frame=bk)]
    room(-6.5, x0, -z, z, 2.6, front=q, back=q, left=[win(D / 2, 1.6, 0.9, 1.2, 2, frame=bk)], sides="fbl")
    flat_roof(-6.5, x0 - 0.07, -z, z, 2.78, over=0.1, board=WHITE)
    if not S["far"]:
        P = [(-6.45, -z + 0.1), (-6.45, 0.0), (-6.45, z - 0.1), (-4.6, z - 0.1), (-2.75, z - 0.1), (-4.6, -z + 0.1), (-2.75, -z + 0.1)]
        for x, y in P:
            box("#8d9092", x - 0.03, x + 0.03, 2.75, 3.8, y - 0.03, y + 0.03, skip="d")
        for h in (3.2, 3.75):
            box("#8d9092", -6.48, -6.42, h, h + 0.05, -z + 0.1, z - 0.1)
            for y in (-z + 0.1, z - 0.1):
                box("#8d9092", -6.45, -2.6, h, h + 0.05, y - 0.03, y + 0.03)
        for u in (0.25, 1.75):                                    # small black wall lamps
            w["f"].bx(bk, u - 0.07, u + 0.07, 1.8, 2.05, 0.0, 0.14)
        w["r"].bx(bk, 0.25, 0.33, 0.1, E - 0.1, 0.06, 0.15, bottom=False)


def gable_centre():
    """Red brick house with a white boarded gable in the middle of its front, under a brown roof."""
    W, D, E, T = 10.4, 7.8, 4.85, 7.05
    z, g = D / 2, 4.2
    f = [win(W * k, 1.3, y, 1.15, 2) for k in (0.14, 0.86) for y in (0.95, 3.15)] + [win(W * 0.5, 2.2, 3.15, 1.15, 3), win(W * 0.58, 1.6, 0.95, 1.2, 3), door(W * 0.38)]
    s = [win(z, 0.8, 3.2, 1.0, 1)]
    w = room(-W / 2, W / 2, -z, z, E, front=f, back=f[:5], left=s, right=s, gable="x", ends=T - 0.08)
    gable_roof(-W / 2, W / 2, -z, z, E, T, over=0.3, verge=0.12)
    u0, u1 = W / 2 - g / 2, W / 2 + g / 2
    clad(w["f"], u0, u1, BASE, E, f, WHITE, 0.05)
    boards(w["f"], u0, u1, 2.5, 3.1, "#c9c9c2", 0.2, 0.056)
    w["f"].tri(WHITE, u0, u1, E - 0.05, W / 2, E + 1.65, 0.05)
    for y in (4.95, 5.2, 5.45, 5.7, 5.95):
        h = g / 2 * (1 - (y - E) / 1.7) - 0.08
        if not S["far"]:
            w["f"].quad("#c9c9c2", W / 2 - h, W / 2 + h, y - 0.012, y + 0.012, 0.056)
    gable_roof(-g / 2, g / 2, 0.3, z + 0.05, E, E + 1.75, over=0.2, verge=0.25, axis="z", gutter=None)
    stack(RED_STACK, 3.4, 0, 0.75, 0.75, T - 0.5, T + 1.0, 2)


def gable_end():
    """Plain brown-red brick house whose blank gable end stands at the lane; doors and windows on its two long sides."""
    W, D, E, T = 8.8, 6.0, 4.6, 6.5
    a = [win(D * 0.27, 1.3, 3.1, 1.1, 2), win(D * 0.75, 1.3, 3.1, 1.1, 2), win(D * 0.27, 1.6, 0.95, 1.2, 3), door(D * 0.75)]
    room(-W / 2, W / 2, -D / 2, D / 2, E, back=[win(W * k, 1.3, y, 1.15, 2) for k in (0.27, 0.73) for y in (0.95, 3.1)], left=a, right=a, gable="z", ends=T - 0.08)
    gable_roof(-W / 2, W / 2, -D / 2, D / 2, E, T, over=0.3, verge=0.12, axis="z")
    stack(RED_STACK, 0, -1.5, 0.75, 0.75, T - 0.5, T + 0.9, 2, along="z")


def turned(fn, *a, **k):
    """Runs a builder and turns what it made so that its front faces -x."""
    n = {m: len(v[0]) for m, v in K.M.items()}
    fn(*a, **k)
    for m, v in K.M.items():
        for i in range(n.get(m, 0), len(v[0])):
            x, y, h = v[0][i]
            v[0][i] = (y, -x, h)


def gable_front():
    """Two-storey house with its gable to the street, for footprints deeper than they are wide. Not seen: plain."""
    W, D, E, T = 8.0, 11.0, 4.7, 7.0
    f = [win(W * 0.27, 1.4, 3.15, 1.15, 2), win(W * 0.73, 1.4, 3.15, 1.15, 2), win(W * 0.68, 2.1, 0.9, 1.35, 3), door(W * 0.2)]
    b = [win(W * 0.3, 1.2, 3.15, 1.1, 2), win(W * 0.7, 1.2, 3.15, 1.1, 2), win(W * 0.3, 1.5, 0.95, 1.2, 2), door(W * 0.75, col=WHITE)]
    side = [win(D * 0.3, 0.8, 3.2, 1.0, 1), win(D * 0.65, 1.2, 1.0, 1.1, 2)]
    room(-W / 2, W / 2, -D / 2, D / 2, E, front=f, back=b, left=side, right=side, gable="z", ends=T - 0.08)
    gable_roof(-W / 2, W / 2, -D / 2, D / 2, E, T, over=0.3, verge=0.12, axis="z")
    hood(-W / 2 + W * 0.2, 2.32, 1.4, 0.75, D / 2, WHITE)
    stack(RED_STACK, 0, -2.2, 0.75, 0.75, T - 0.5, T + 0.95, 2, along="z")


def bung_h():
    """Hipped bungalow beside the food shop: leaded casement to the street, glazed double door round the side, a flat
    dormer box at the back."""
    W, D, E, T = 8.8, 10.0, 2.65, 5.0
    f = [win(W * 0.27, 2.2, 0.8, 1.35, 3, lead=True), win(W * 0.74, 1.7, 0.95, 1.2, 2, lead=True)]
    r = [door(D * 0.3, 1.7, 2.05, light=1.5, col=WHITE), win(D * 0.68, 1.2, 0.95, 1.2, 2)]
    b = [win(W * 0.3, 1.6, 0.95, 1.2, 2), door(W * 0.7, col=WHITE)]
    room(-W / 2, W / 2, -D / 2, D / 2, E, front=f, right=r, back=b, left=[win(D * 0.5, 1.2, 0.95, 1.2, 2)])
    hip_roof(-W / 2, W / 2, -D / 2, D / 2, E, T, over=0.4)
    stack(RED_STACK, -1.6, 0.6, 0.65, 0.9, T - 1.7, T + 0.75, 2, along="z")
    box(WHITE, -1.7, 1.7, 3.1, 4.55, -D / 2 + 0.6, -1.0, skip="d")
    box("#55575a", -1.8, 1.8, 4.55, 4.67, -D / 2 + 0.5, -0.9)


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


def garage():
    """Flat-roofed garage: one up-and-over door. 3 m wide; copies stand side by side."""
    W, D, H = 3.0, 5.0, 2.4
    f = [door(W / 2, 2.35, 2.0, y0=0.02, light=0, col="#dcdcd6")]
    w = room(-W / 2, W / 2, -D / 2, D / 2, H - 0.1, front=f)
    if not S["far"]:
        for k in range(1, 5):
            w["f"].quad("#b9b9b2", W / 2 - 1.1, W / 2 + 1.1, 0.02 + k * 0.4 - 0.012, 0.02 + k * 0.4 + 0.012, -R + 0.006)
    flat_roof(-W / 2, W / 2, -D / 2, D / 2, H, over=0.0, board=GREY)


def shed():
    """Small flat-roofed garden building, as the one behind the High Street fence: pale walls, dark fascia, white
    glazed doors. Scaled to the footprint."""
    W, D, H = 5.0, 3.6, 2.4
    f = [door(W * 0.32, 1.6, 2.0, light=1.5, col=WHITE), win(W * 0.76, 1.1, 1.0, 1.05, 2)]
    room(-W / 2, W / 2, -D / 2, D / 2, H - 0.1, front=f)
    flat_roof(-W / 2, W / 2, -D / 2, D / 2, H)


def wing():
    """Low addition to a house: walls, a flat roof, one window to the front and one to the back. Scaled to fit."""
    W, D, H = 4.0, 3.0, 2.65
    o = [win(W / 2, 1.3, 0.95, 1.1, 2)]
    room(-W / 2, W / 2, -D / 2, D / 2, H - 0.1, front=o, back=o)
    flat_roof(-W / 2, W / 2, -D / 2, D / 2, H, over=0.08, board=WHITE)


def wingd():
    """The same with a front door beside a smaller window, for additions on the street side."""
    W, D, H = 4.0, 3.0, 2.65
    room(-W / 2, W / 2, -D / 2, D / 2, H - 0.1, front=[door(W * 0.26), win(W * 0.68, 1.1, 0.95, 1.1, 2)], back=[win(W / 2, 1.3, 0.95, 1.1, 2)])
    flat_roof(-W / 2, W / 2, -D / 2, D / 2, H, over=0.08, board=WHITE)


def wing0():
    """The same without windows, for the narrow ones."""
    W, D, H = 4.0, 3.0, 2.55
    room(-W / 2, W / 2, -D / 2, D / 2, H - 0.1)
    flat_roof(-W / 2, W / 2, -D / 2, D / 2, H, over=0.06, board=WHITE)


# -------------------------------------------------------------------------------------------------- single buildings

def pub():
    """The Hogarth Inn: white walls, black-framed bays on the ground floor, small dark casements above, a brown hipped tile
    roof, the great stepped brick stack on the west end, a white lean-to at the east end, low additions behind. Local
    frame: the front line faces the High Street; mapped outline #57 of tile 12_-8."""
    x0, x1, z0, z1, E, T = -9.4, 6.9, 1.6, 9.3, 5.0, 7.7
    n, X = x1 - x0, lambda x: x - x0
    BK, BR, WH = "#1b1c1d", RED_STACK, "ch_render"
    bays = (-6.9, -3.5, 2.6)
    lo = [door(X(-0.6), 1.15, 2.1, col="#26201c", light=0.7, frame=BK), win(X(5.2), 1.3, 0.95, 1.25, 2, frame=BK, top=0.4)]
    up = [win(X(x), 1.05, 3.4, 1.0, 2, frame=BK) for x in (-7.6, -4.4, -1.4, 1.6, 4.8)]
    walls = {"f": Wall((x0, z1), (x1, z1)), "r": Wall((x1, z1), (x1, z0)), "b": Wall((x1, z0), (x0, z0)), "l": Wall((x0, z0), (x0, z1))}
    for k, a in (("f", lo + up), ("r", [win(3.0, 0.9, 3.4, 1.0, 1, frame=BK), win(5.4, 0.9, 3.4, 1.0, 1, frame=BK)]),
                 ("b", [win(4.0, 1.0, 3.4, 1.0, 2, frame=BK), win(12.0, 1.0, 3.4, 1.0, 2, frame=BK)]), ("l", [])):
        w = walls[k]
        w.skin(WH, BASE, E, a)
        fill(w, a)
        w.bx("#4a4644", 0, w.L, BASE, 0.35, 0, 0.03, ends=False, bottom=False)
    for x in bays:                                                # square bays with small panes and flat lead tops
        d, h = 0.75, 1.25
        box(WH, x - h, x + h, BASE, 0.8, z1, z1 + d, skip="db")
        box(BK, x - h, x + h, 0.8, 2.4, z1, z1 + d - R - 0.01, skip="db")
        F = Wall((x - h, z1 + d), (x + h, z1 + d))
        fill(F, [win(h, 2 * h, 0.8, 1.6, 4, frame=BK, sill=None, top=0.53)])
        if not S["far"]:
            F.bx(BK, 0.06, 2 * h - 0.06, 1.33, 1.38, -R, -R + 0.045, ends=False)
        for a, b in (((x + h, z1 + d), (x + h, z1)), ((x - h, z1), (x - h, z1 + d))):
            fill(Wall((a[0] + (0.02 if a[0] > x else -0.02), a[1]), (b[0] + (0.02 if a[0] > x else -0.02), b[1])), [win(d / 2 - 0.02, d - 0.12, 0.86, 1.48, 1, frame=BK, sill=None)])
        box("#8c9093", x - h - 0.1, x + h + 0.1, 2.4, 2.52, z1, z1 + d + 0.1)
    if not S["far"]:                                              # hanging baskets
        for x in (-5.2, -1.75, 0.55, 4.2):
            box(BK, x - 0.02, x + 0.02, 2.45, 2.49, z1, z1 + 0.42)
            box("#4c6636", x - 0.2, x + 0.2, 1.95, 2.25, z1 + 0.2, z1 + 0.6)
            box("#b0485a", x - 0.16, x + 0.16, 2.25, 2.33, z1 + 0.24, z1 + 0.56, skip="d")
    hip_roof(x0, x1, z0, z1, E, T, over=0.4, board="#3d3530")
    # the stack: a wide brick base standing against the west end, stepping in twice on its way up past the ridge
    c = 5.6
    for a, b, d, w in ((BASE, 2.9, 1.0, 3.4), (2.9, 5.2, 0.85, 2.5), (5.2, T + 1.7, 0.75, 1.7)):
        box(BR, x0 - d, x0 + 0.05, a, b, c - w / 2, c + w / 2, skip="d")
        if b < T and not S["far"]:                                # tiled shoulders
            nw = 2.5 if b < 3 else 1.7
            for s in (-1, 1):
                q0, q1 = c + s * nw / 2, c + s * w / 2
                v = [(x0 - d, b, q1), (x0, b, q1), (x0, b + 0.35, q0), (x0 - d, b + 0.35, q0), (x0 - d, b, q0), (x0, b, q0)]
                f = [(0, 1, 2, 3), (0, 3, 4), (1, 5, 2)]
                emit(BR, v, f if s > 0 else [tuple(reversed(g)) for g in f])
    box(BR, x0 - 0.85, x0 + 0.1, T + 1.7, T + 1.95, c - 0.97, c + 0.97)
    if not S["far"]:
        for k in (-0.5, 0.0, 0.5):
            kit_pot(x0 - 0.38, T + 1.95, c + k)
    stack(BR, 2.6, 5.4, 0.8, 0.8, T - 0.5, T + 1.0, 3)
    if not S["far"]:                                              # aerial
        box(GREY, 0.75, 0.79, T, T + 2.6, 5.4, 5.44)
        for k in range(4):
            box(GREY, 0.45, 1.1, T + 2.2 + k * 0.1, T + 2.22 + k * 0.1, 5.41, 5.43)
    # dark red sign boards; the game script letters them
    walls["f"].bx("#5a1a1c", X(-6.2), X(3.0), 2.7, 3.08, 0.0, 0.06)
    walls["l"].bx("#5a1a1c", 0.7, 2.9, 3.4, 4.1, 0.0, 0.06)
    # east end: the white lean-to, on ground the map leaves open beside the wall (1.6 m deep)
    a, b, zz0, zz1 = x1, x1 + 1.6, 2.6, 8.4
    q = [win(2.9, 1.3, 0.95, 1.0, 3, frame=BK, top=0.35)]
    G = Wall((b, zz1), (b, zz0)); G.skin(WH, BASE, 2.2, q); fill(G, q)
    for w in (Wall((a, zz1), (b, zz1)), Wall((b, zz0), (a, zz0))):
        w.skin(WH, BASE, 2.2)
        front = w.p[0] == a
        emit(WH, [w.P(0, 2.2), w.P(1.6, 2.2), w.P(0 if front else 1.6, 3.6)], [(0, 1, 2)])
    v = [(b + 0.2, 2.03, zz1 + 0.12), (b + 0.2, 2.03, zz0 - 0.12), (a, 3.62, zz0 - 0.12), (a, 3.62, zz1 + 0.12)]
    emit(K.PRE + "roof", v, [(0, 1, 2, 3)])
    emit("#3d3530", v + [(x, y - 0.12, z) for x, y, z in v], [(4, 5, 1, 0), (7, 4, 0, 3), (5, 6, 2, 1), (7, 6, 5, 4)])
    # low additions behind: the mapped wing going back, and a link
    room(3.4, 6.6, -8.4, 1.6, 2.7, key=WH, sides="blr", left=[win(2.5, 1.2, 1.0, 1.1, 2, frame=BK), door(5.5, col="#3a3b3c", light=0), win(8.0, 1.2, 1.0, 1.1, 2, frame=BK)], right=[win(4.0, 1.2, 1.0, 1.1, 2, frame=BK)], gable="z", ends=4.1)
    gable_roof(3.4, 6.6, -8.4, 1.9, 2.7, 4.2, over=0.2, verge=0.1, axis="z", board="#3d3530")
    room(-4.0, 3.4, -0.6, 1.6, 2.5, key=WH, sides="bl", back=[win(2.0, 1.2, 1.0, 1.1, 2, frame=BK), door(5.0, col="#3a3b3c", light=0)])
    flat_roof(-4.0, 3.4, -0.6, 1.6, 2.7, over=0.05)


def kit_pot(x, y, z):
    n = 6
    v = [(x + math.cos(math.tau * k / n) * r, h, z + math.sin(math.tau * k / n) * r) for h, r in ((y, 0.14), (y + 0.4, 0.11)) for k in range(n)]
    emit(POT, v, [(k, n + k, n + (k + 1) % n, (k + 1) % n) for k in range(n)] + [tuple(range(2 * n - 1, n - 1, -1))])


def flint():
    """The terrace of four beside the pub: red brick quoins, bands and window surrounds with pale flint panels between,
    and a boarded gable at each end. Mapped outline #43 of tile 12_-8."""
    W, D, E, T = 19.0, 9.5, 5.1, 8.3
    z, r, FL, g = D / 2, 0.7, "lm_sv_grain_village_flint", 4.6                      # g: width of the end gables; r: how far they stand out
    zf = z - r
    BR = "lm_sv_grain_village_wall"

    def face(w, ops, y1, tri=None):
        """Flint skin with brick round everything."""
        w.skin(FL, 0.35, y1, ops)
        fill(w, ops)
        o = 0.025
        w.bx(BR, 0, w.L, BASE, 0.45, 0, o, ends=False, bottom=False)
        for a, b in ((0, 0.34), (w.L - 0.34, w.L)):
            w.bx(BR, a, b, 0.45, y1, 0, o, bottom=False)
        cuts = sorted((q["a"] - 0.22, q["b"] + 0.22) for q in ops if q["y0"] < 2.6 < q["y1"] + 0.3)
        w.bx(BR, 0.34, w.L - 0.34, 2.62, 2.9, 0, o, ends=False)
        w.bx(BR, 0.34, w.L - 0.34, y1 - 0.25, y1, 0, o, ends=False)
        if S["far"]:
            return
        for q in ops:
            a, b, c, e = q["a"], q["b"], q["y0"], q["y1"]
            w.bx(BR, a - 0.22, a, c - 0.1, e, 0, o)
            w.bx(BR, b, b + 0.22, c - 0.1, e, 0, o)
            w.bx(BR, a - 0.22, b + 0.22, e, min(e + 0.24, y1 - 0.25), 0, o)

    G = W / 2 - g
    for s in (-1, 1):                                             # the gables, one house each
        a, b = (-W / 2, -G) if s < 0 else (G, W / 2)
        ops = [win(g * 0.5, 1.7, 3.3, 1.2, 3, sill=None), win(g * (0.5 + s * 0.16), 1.7, 0.95, 1.25, 3, sill=None), door(g * (0.5 - s * 0.3), light=0.5, col=WHITE)]
        w = Wall((a, z), (b, z))
        face(w, ops, E)
        w.tri(WHITE, 0, g, E, g / 2, E + 2.35, 0.0)
        if not S["far"]:                                          # thin dark strips on the white boarding
            for k in range(1, 8):
                x = g * k / 8
                h = 2.35 * (1 - abs(x - g / 2) / (g / 2)) - 0.1
                w.bx("#33291f", x - 0.045, x + 0.045, E + 0.02, E + max(h, 0.1), 0, 0.03, bottom=False)
            w.bx("#33291f", 0.05, g - 0.05, E, E + 0.13, 0, 0.04)
        gable_roof(a, b, 0.0, z, E, E + 2.45, over=0.25, verge=0.3, axis="z")
        m = Wall((b, z), (b, zf)) if s < 0 else Wall((a, zf), (a, z))
        m.skin(BR, BASE, E)
        hood((a + b) / 2 - s * g * 0.3, 2.3, 1.5, 0.8, z, WHITE)
    mid = [win(G * k, 1.35, 3.3, 1.2, 2, sill=None) for k in (0.3, 0.8, 1.2, 1.7)] + \
          [win(G * k, 1.7, 0.95, 1.25, 3, sill=None) for k in (0.35, 1.65)] + [door(G * k, light=0.5, col=WHITE) for k in (0.82, 1.18)]
    face(Wall((-G, zf), (G, zf)), mid, E)
    hood(0, 2.3, 3.0, 0.7, zf, WHITE)
    face(Wall((W / 2, z), (W / 2, -z)), [win(D * 0.45, 0.7, 3.4, 1.0, 1, sill=None)], E)
    face(Wall((-W / 2, -z), (-W / 2, z)), [win(D * 0.55, 0.7, 3.4, 1.0, 1, sill=None)], E)
    face(Wall((W / 2, -z), (-W / 2, -z)), [win(W * k / 8, 1.2, 3.3, 1.15, 2, sill=None) for k in (1, 3, 5, 7)] + [win(W * k / 8, 1.5, 0.95, 1.2, 2, sill=None) for k in (1, 3, 5, 7)], E)
    for x, f in ((-W / 2, 1), (W / 2, 0)):                        # end walls up into the main roof
        w = Wall((x, -z), (x, zf)) if f else Wall((x, zf), (x, -z))
        w.tri(BR, 0, w.L, E, w.L / 2, T - 0.08)
    gable_roof(-W / 2, W / 2, -z, zf, E, T, over=0.3, verge=0.12)
    if not S["far"]:
        for x in (-0.9, 0.9):                                     # two dishes in the middle of the front
            n = 8
            v = [(x, 4.75, zf + 0.12)] + [(x + math.cos(math.tau * k / n) * 0.3, 4.8 + math.sin(math.tau * k / n) * 0.3, zf + 0.24) for k in range(n)]
            emit(GREY, v, [(0, 1 + k, 1 + (k + 1) % n) for k in range(n)] + [(0, 1 + (k + 1) % n, 1 + k) for k in range(n)])
            box(GREY, x - 0.03, x + 0.03, 4.4, 4.72, zf, zf + 0.14)


def food_shop():
    """The food shop: one storey, a green fascia right across under a brick parapet, a low gable behind, palisade gates to
    the yard at the left. Mapped outline #29 of tile 12_-8; the name is made up (the game script letters the fascia)."""
    x0, x1, z0, z1 = -6.4, 12.8, 1.35, 11.5
    BR, W = "lm_sv_grain_village_wall", x1 - x0
    dk = "#2c2f31"
    ops = [win(2.3, 3.3, 0.55, 2.0, 3, frame=dk, sill=None), win(6.1, 3.3, 0.55, 2.0, 3, frame=dk, sill=None),
           door(9.6, 1.9, 2.5, y0=0.05, light=0, col=dk, frame=dk), win(13.1, 3.3, 0.55, 2.0, 3, frame=dk, sill=None), win(16.9, 3.3, 0.55, 2.0, 3, frame=dk, sill=None)]
    w = room(x0, x1, z0, z1, 3.7, key=BR, front=ops, left=[], right=[win(4.0, 1.0, 1.6, 0.7, 1), door(7.6, 1.0, 2.05, col="#5c6266", light=0)])
    f = w["f"]
    if not S["far"]:                                              # plain printed panels inside the glass, and the glazed doors
        for q, c in zip([ops[0], ops[1], ops[3], ops[4]], ("#6f8a5e", "#a08553", "#8f4d3b", "#6b828d")):
            f.quad(c, q["a"] + 0.12, q["b"] - 0.12, 0.65, 1.85, -R + 0.02)
        for s in (-1, 1):
            f.quad("#802a30", 9.6 + s * 0.45 - 0.36, 9.6 + s * 0.45 + 0.36, 0.25, 2.35, -R + 0.02, a=0.25)
    f.bx("#35882c", 0.0, W, 2.72, 3.5, 0.0, 0.16)
    f.bx("#e8e8e3", 0.0, W, 3.5, 3.56, 0.0, 0.18)
    box(BR, x0, x1, 3.7, 3.95, z1 - 0.25, z1)                     # parapet
    box(STONE, x0 - 0.04, x1 + 0.04, 3.95, 4.03, z1 - 0.3, z1 + 0.05)
    for x, a in ((x0, 0), (x1, 1)):
        g = Wall((x, z0), (x, z1)) if a == 0 else Wall((x, z1), (x, z0))
        g.tri(BR, 0, g.L, 3.7, g.L / 2, 5.95)
    gable_roof(x0, x1, z0, z1 - 0.3, 3.7, 6.0, over=0.0, verge=0.15, gutter=None)
    # the lower parts behind, as mapped
    room(-3.35, 5.9, -5.5, z0, 3.0, key=BR, sides="blr", back=[door(3.0, 1.6, 2.1, col="#5c6266", light=0), win(6.5, 1.2, 1.4, 0.8, 2)])
    flat_roof(-3.35, 5.9, -5.5, z0, 3.2)
    room(-8.9, -3.35, -10.0, -4.0, 2.7, key=BR, front=[door(2.6, 2.6, 2.2, y0=0.02, col="#5c6266", light=0)])
    flat_roof(-8.9, -3.35, -10.0, -4.0, 2.9)
    # palisade gates across the yard mouth, left of the front
    a, b, z = -10.0, x0, 8.0
    n = 6 if S["far"] else 22
    for y in (0.45, 1.75):
        box(GREY, a, b, y, y + 0.07, z - 0.03, z + 0.03)
    for k in range(n + 1):
        x = a + (b - a) * k / n
        box(GREY, x - 0.035, x + 0.035, 0.08, 2.2 if k % (n // 2) else 2.4, z + 0.03, z + 0.05)


def store():
    """The parade of four shops on Chapel Road: one long storey under a dark brown tile roof, a deep fascia between brick
    piers, glass fronts. Mapped outline #350 of tile 12_-8; the names are made up (the game script letters them)."""
    x0, x1, z0, z1, E, T = -10.5, 10.8, -4.1, 7.3, 2.95, 5.75
    W, u = x1 - x0, (x1 - x0) / 4
    dk, f = "#4a4d50", []
    # from the left as seen from the street (east) to the right (west): store, motor repairs, cafe, fish and chips
    for k in range(4):
        a = u * k
        f += [win(a + u * 0.37, u * 0.56, 0.45, 1.85, 3 if k else 4, frame=dk if k else WHITE, sill=None), door(a + u * 0.8, 1.0, 2.2, light=1.6, col=dk if k else WHITE)]
    w = room(x0, x1, z0, z1, E, front=f, left=[], right=[], back=[q for k in range(4) for q in (win(u * k + 1.4, 1.2, 1.1, 1.0, 2), door(u * k + 3.6, col="#5c6266", light=0))], gable="x", ends=T - 0.08)
    gable_roof(x0, x1, z0, z1, E, T, over=0.45, verge=0.2, board=BROWN)
    F = w["f"]
    for k, c in enumerate(("#2a5fa5", "#17181a", "#2f2836", "#1b2133")):
        F.bx(c, u * k + 0.2, u * (k + 1) - 0.2, 2.32, 3.02, 0.0, 0.56)
    for k in range(5):
        m = min(max(u * k, 0.2), W - 0.2)
        F.bx(K.PRE + "wall", m - 0.2, m + 0.2, BASE, 2.98, 0.0, 0.24)
    if not S["far"]:                                              # the store's glass is covered in plain blue panels
        q = f[0]
        F.quad("#3f78b8", q["a"] + 0.07, q["b"] - 0.07, 0.55, 1.75, -R + 0.02)
    room(2.9, x1, -5.4, z0, 2.4, sides="blr")
    flat_roof(2.9, x1, -5.4, z0, 2.6, over=0.05)


def fire_station():
    """Grain fire station: a low yellow brick building under a brown tile roof with one engine door, and a black steel
    lattice drill tower behind it. Mapped outline #225 of tile 12_-8; the tower's place in the yard is judged."""
    E, T = 3.7, 5.6
    room(-8.4, 1.0, -4.9, 5.0, 2.75, front=[win(2.0, 1.8, 0.95, 1.2, 3), door(4.6, 1.0, 2.1, col="#8f1d21"), win(7.2, 1.8, 0.95, 1.2, 3)], left=[win(3, 1.4, 1.0, 1.1, 2), win(7, 1.4, 1.0, 1.1, 2)], back=[win(3, 1.4, 1.0, 1.1, 2), win(6, 1.4, 1.0, 1.1, 2)], sides="fbl", gable="x", ends=4.9)
    gable_roof(-8.4, 1.3, -4.9, 5.0, 2.75, 4.95, over=0.35, verge=0.15)
    d = dict(a=1.1, b=5.0, y0=0.02, y1=3.3, kind="d", light=0, col="#8f1d21", frame=GREY, side=0.0)
    w = room(1.0, 7.1, -7.2, 7.1, E, front=[d], right=[win(4, 1.6, 1.9, 0.9, 2), win(10, 1.6, 1.9, 0.9, 2)], gable="z", ends=T - 0.08)
    if not S["far"]:
        for k in range(1, 8):
            w["f"].quad("#6d1518", 1.17, 4.93, 0.02 + k * 0.41, 0.05 + k * 0.41, -R + 0.006)
        for k in range(3):
            w["f"].quad("#902a30", 1.45 + k * 1.15, 2.35 + k * 1.15, 1.7, 2.3, -R + 0.012, a=0.25)
    gable_roof(1.0, 7.1, -7.2, 7.1, E, T, over=0.25, verge=0.1, axis="z")
    w["f"].bx("#8f1d21", 0.6, 5.5, 3.36, 3.7, 0.0, 0.06)
    # the drill tower: four legs, landings, cross bracing
    cx, cz, h, r, c = -4.5, -8.2, 10.5, 1.15, "#1c1d1f"
    for sx in (-1, 1):
        for sz in (-1, 1):
            box(c, cx + sx * r - 0.07, cx + sx * r + 0.07, BASE, h, cz + sz * r - 0.07, cz + sz * r + 0.07, skip="d")
    for y in (3.0, 6.0, 9.0):
        box(c, cx - r, cx + r, y, y + 0.1, cz - r, cz + r)
    if not S["far"]:
        for k in range(3):
            y0, y1 = k * 3.0 + 0.1, k * 3.0 + 3.0
            for s in (-1, 1):
                for g in (-1, 1):
                    a, e = (cx - r * g, y0), (cx + r * g, y1)
                    Q = [(a[0], a[1], cz + s * r), (a[0] + 0.09, a[1], cz + s * r), (e[0] + 0.09, e[1], cz + s * r), (e[0], e[1], cz + s * r)]
                    emit(c, Q, [(0, 1, 2, 3), (3, 2, 1, 0)])
                    Q = [(cx + s * r, y, cz + (x - cx)) for x, y, z in Q]
                    emit(c, Q, [(0, 1, 2, 3), (3, 2, 1, 0)])
        for s in (-1, 1):
            for y in (9.55, 10.05):
                box(c, cx - r, cx + r, y, y + 0.05, cz + s * r - 0.025, cz + s * r + 0.025)
                box(c, cx + s * r - 0.025, cx + s * r + 0.025, y, y + 0.05, cz - r, cz + r)


def school():
    """The school: one storey, flat roofs with a deep white fascia, blue panels under long bands of windows, one taller
    white block, a buff brick end. Mapped outline #27 of tile 12_-8; which side has which windows is judged."""
    WA, BL = K.PRE + "wall", "#3f6ea8"

    def block(x0, x1, z0, z1, E, sides, doors=(), key="ch_render", panels=True, over=0.35):
        ops = {}
        for s, L in (("f", x1 - x0), ("b", x1 - x0), ("l", z1 - z0), ("r", z1 - z0)):
            n = max(1, round(L / 3.6))
            ops[s] = [win(L * (k + 0.5) / n, L / n * 0.86, 1.05, E - 1.75, 3, sill=None) for k in range(n)] if s in sides else []
            ops[s] = [q for q in ops[s] if not any(d[0] == s and q["a"] - 0.2 < d[1] < q["b"] + 0.2 for d in doors)] + [door(d[1], 1.7, 2.1, col="#2f5a8a", light=1.2) for d in doors if d[0] == s]
        w = room(x0, x1, z0, z1, E, key=key, front=ops["f"], back=ops["b"], left=ops["l"], right=ops["r"], sides=sides)
        for s in sides if panels else "":
            for q in ops[s]:
                if q["kind"] == "w":
                    w[s].bx(BL, q["a"], q["b"], 0.25, 1.0, 0, 0.03, bottom=False, ends=False)
        flat_roof(x0, x1, z0, z1, E + 0.35, over=over, board=WHITE, top="#8a8c8d", t=0.55)
        return w
    block(-14.3, 20.1, -19.0, -5.6, 3.1, "fblr", [("f", 5.0)])
    block(-38.4, -19.7, -17.7, -3.4, 3.0, "fblr")
    block(8.2, 43.4, 2.0, 9.5, 3.0, "fblr", [("f", 11.0)])
    block(24.2, 43.4, 9.5, 15.2, 2.8, "flr", key=WA)
    block(12.4, 20.7, 9.5, 20.4, 2.9, "flr", [("f", 4.1)], key=WA)
    room(2.6, 20.3, -5.6, 2.0, 4.6, key="ch_render", sides="fblr")          # the taller white block
    flat_roof(2.6, 20.3, -5.6, 2.0, 4.8, board=WHITE, top="#8a8c8d")
    room(-19.7, -14.3, -12.8, -6.6, 2.7, key="ch_render", sides="fb", front=[door(2.7, 1.7, 2.1, col="#2f5a8a", light=1.2)])
    flat_roof(-19.7, -14.3, -12.8, -6.6, 2.9, board=WHITE)


# --------------------------------------------------------------------------------------------------- street furniture

def garden_wall():
    """2.4 m of low brick garden wall with a coping; the front is +z."""
    box("lm_sv_grain_village_wall", -1.2, 1.2, -0.4, 0.62, -0.11, 0.11, skip="du")
    box(STONE, -1.2, 1.2, 0.62, 0.69, -0.15, 0.15)


def screen():
    """2.4 m of the school's boundary: 2 m dark green mesh on posts, backed with brown brushwood."""
    c = "#1f3a2a"
    box(c, -1.2, -1.14, -0.4, 2.05, -0.03, 0.03, skip="d")
    cols = ("#5d4a38", "#665240", "#554434", "#6b5846")
    n = 2 if S["far"] else 12
    for k in range(n):
        a = -1.14 + k * 2.34 / n
        t = 1.85 + 0.03 * (k * 5 % 3)
        box(cols[k * 7 % 4], a, a + 2.34 / n, 0.05, t, -0.05, -0.02, skip="dlr")
    for y in (0.1, 0.7, 1.3, 1.92):
        box(c, -1.14, 1.2, y, y + 0.025, -0.012, 0.012, skip="d")
    if not S["far"]:
        for k in range(1, 12):
            x = -1.14 + k * 0.195
            emit(c, [(x - 0.006, 0.1, 0.014), (x + 0.006, 0.1, 0.014), (x + 0.006, 1.94, 0.014), (x - 0.006, 1.94, 0.014)], [(0, 1, 2, 3)])


def church_wall():
    """2.4 m of the churchyard wall: old brown-red brick, 1.2 m, with a rounded brick top."""
    box("ch_brick_old", -1.2, 1.2, BASE, 1.12, -0.17, 0.17, skip="du")
    v = [(x, y, z) for x in (-1.2, 1.2) for y, z in ((1.12, 0.2), (1.24, 0.12), (1.24, -0.12), (1.12, -0.2))]
    emit("ch_brick_old", v, [(0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 2, 1, 0), (4, 5, 6, 7), (0, 3, 7, 4)])


def pillar_box():
    """Red pillar box beside the parade, and the black bin next to it."""
    n = 10
    rings = ((0.0, 0.26, "#1c1c1c"), (0.18, 0.26, "#a8161c"), (1.38, 0.25, "#a8161c"), (1.40, 0.30, "#a8161c"), (1.48, 0.30, "#a8161c"), (1.60, 0.12, "#a8161c"))
    for (y0, r0, c), (y1, r1, _) in zip(rings, rings[1:]):
        v = [(math.cos(math.tau * k / n) * r, y, math.sin(math.tau * k / n) * r) for y, r in ((y0, r0), (y1, r1)) for k in range(n)]
        emit(c, v, [(k, n + k, n + (k + 1) % n, (k + 1) % n) for k in range(n)])
    box("#1a1a1a", -0.13, 0.13, 1.2, 1.25, 0.2, 0.262)
    box("#222425", 0.85, 1.35, 0.0, 1.05, -0.25, 0.25, skip="d")
    box("#101112", 0.82, 1.38, 1.05, 1.15, -0.28, 0.28)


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


def rail_fence():
    """2.4 m of timber post and rail."""
    c = "#6f5c48"
    box(c, -1.2, -1.08, -0.3, 1.0, -0.06, 0.06, skip="d")
    for y in (0.35, 0.75):
        box(c, -1.2, 1.2, y, y + 0.1, -0.025, 0.025)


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


def pole():
    """Wooden service pole, 8 m, with its insulator arm (wires: the game script). The arm lies along x."""
    n = 6 if S["far"] else 9
    c = "#5b4a3b"
    v = [(math.cos(math.tau * k / n) * r, y, math.sin(math.tau * k / n) * r) for y, r in ((-0.5, 0.15), (8.0, 0.1)) for k in range(n)]
    emit(c, v, [(k, n + k, n + (k + 1) % n, (k + 1) % n) for k in range(n)] + [tuple(range(2 * n - 1, n - 1, -1))])
    box(c, -0.55, 0.55, 7.45, 7.56, 0.09, 0.18)
    if not S["far"]:
        for x in (-0.48, -0.16, 0.16, 0.48):
            box("#d8d4c8", x - 0.035, x + 0.035, 7.56, 7.7, 0.1, 0.17)
        box("#c9b23a", -0.09, 0.09, 1.9, 2.1, 0.13, 0.15)


def lamp():
    """Slim grey street lamp with a flat head reaching out over +z."""
    n = 6 if S["far"] else 8
    v = [(math.cos(math.tau * k / n) * r, y, math.sin(math.tau * k / n) * r) for y, r in ((-0.3, 0.09), (1.2, 0.08), (1.2, 0.055), (6.0, 0.04)) for k in range(n)]
    f = [(j * n + k, j * n + n + k, j * n + n + (k + 1) % n, j * n + (k + 1) % n) for j in range(3) for k in range(n)]
    emit(GREY, v, f)
    box(GREY, -0.03, 0.03, 5.94, 6.0, 0.0, 0.35)
    box("#74787a", -0.12, 0.12, 5.93, 6.0, 0.3, 0.85, skip="d")
    emit("#ff2a30", [(-0.1, 5.93, 0.34), (-0.1, 5.93, 0.82), (0.1, 5.93, 0.82), (0.1, 5.93, 0.34)], [(3, 2, 1, 0)], a=0.75)


def pyramid():
    """Knee-high white concrete pyramid from the edge of the green."""
    a, b = 0.24, 0.05
    v = [(-a, -0.15, a), (a, -0.15, a), (a, -0.15, -a), (-a, -0.15, -a), (-b, 0.5, b), (b, 0.5, b), (b, 0.5, -b), (-b, 0.5, -b)]
    emit("#deddd6", v, [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 6, 7)])


def marker():
    """White marker post with a red band."""
    box(WHITE, -0.05, 0.05, -0.2, 0.95, -0.05, 0.05, skip="d")
    box("#b3272d", -0.053, 0.053, 0.68, 0.82, -0.053, 0.053)


def bench():
    """White picnic bench: a table with a seat each side."""
    for z in (-0.25, 0.0, 0.25):
        box(WHITE, -0.9, 0.9, 0.7, 0.74, z - 0.11, z + 0.11)
    for s in (-1, 1):
        box(WHITE, -0.9, 0.9, 0.42, 0.46, s * 0.72 - 0.13, s * 0.72 + 0.13)
        if not S["far"]:
            x = s * 0.62
            box(WHITE, x - 0.03, x + 0.03, 0.34, 0.42, -0.8, 0.8)
            for t in (-1, 1):
                v = [(x - 0.03, 0.0, t * 0.62), (x + 0.03, 0.0, t * 0.62), (x + 0.03, 0.7, t * 0.22), (x - 0.03, 0.7, t * 0.22),
                     (x - 0.03, 0.0, t * 0.52), (x + 0.03, 0.0, t * 0.52), (x + 0.03, 0.7, t * 0.12), (x - 0.03, 0.7, t * 0.12)]
                f = [(0, 1, 2, 3), (5, 4, 7, 6), (1, 5, 6, 2), (4, 0, 3, 7)]
                emit(WHITE, v, f if t > 0 else [tuple(reversed(q)) for q in f])


def plate():
    """Street name board on two short posts, blank; the game script letters both faces."""
    for x in (-0.5, 0.5):
        box(DARK, x - 0.035, x + 0.035, -0.3, 0.75, -0.08, -0.02, skip="d")
    box("#eeeee9", -0.75, 0.75, 0.42, 0.72, -0.02, 0.02)
    box(DARK, -0.77, 0.77, 0.4, 0.74, -0.03, -0.019)


def post_sign():
    """The dark red board on two posts at the pub forecourt."""
    for x in (-0.75, 0.75):
        box("#3a1517", x - 0.05, x + 0.05, -0.4, 2.2, -0.05, 0.05, skip="d")
    box("#5a1a1c", -0.7, 0.7, 1.1, 2.1, -0.03, 0.03)


CREAM = ("Plaster001", 0.5, "#ecebe4")
YELL = ("stock_brick_gemini", 0.78, "#a58d62")
RED = ("Bricks051", 0.6, "#a35840")
ALL = {"semi_c": (semi_c, {"lm_sv_grain_village_wall": CREAM}), "panel13": (lambda: panel(13.0), {"lm_sv_grain_village_wall": YELL}), "panel13b": (lambda: panel(13.0, BROWN), {"lm_sv_grain_village_wall": YELL}),
       "panel10": (lambda: panel(10.2), {}), "terrace": (terrace, {}), "porch_pair": (porch_pair, {"lm_sv_grain_village_wall": RED}), "pair_a": (pair_a, {}),
       "beach_house": (beach_house, {"lm_sv_grain_village_wall": CREAM}), "gable_end": (gable_end, {}), "gable_centre": (gable_centre, {"lm_sv_grain_village_wall": RED}), "semi_cb": (lambda: semi_c(True), {"lm_sv_grain_village_wall": CREAM}), "pair_af": (lambda: pair_a(12.8, False, True), {}), "pair10": (lambda: pair_a(10.4), {}), "pair10f": (lambda: pair_a(10.4, False), {}), "det_h": (det_h, {"lm_sv_grain_village_wall": RED}), "gable_front": (gable_front, {}),
       "bung_h": (bung_h, {}), "bung_g": (bung_g, {}), "bung_g2": (lambda: bung_g(15.0), {}), "garage": (garage, {}), "shed": (shed, {"lm_sv_grain_village_wall": CREAM}), "wing": (wing, {}), "mansard": (mansard, {"lm_sv_grain_village_wall": RED}), "panel10c": (lambda: panel(10.2, "#7d8c98"), {}), "panel10b": (lambda: panel(10.2, BROWN), {}), "panel10s": (lambda: panel(10.2, None, True), {}), "panel13s": (lambda: panel(13.0, None, True), {}), "house_145": (house_145, {}), "house_148": (house_148, {}), "house_154": (house_154, {"lm_sv_grain_village_wall": CREAM}), "house_25": (house_25, {}), "house_26": (house_26, {}), "house_274": (house_274, {}),
       "pub_store": (pub_store, {}), "chapel": (chapel, {}), "cottage_pair": (cottage_pair, {}), "terrace_four": (terrace_four, {}), "wing_pair": (wing_pair, {}), "blue_house": (blue_house, {}), "tile_hung": (tile_hung, {}), "timber_gable": (timber_gable, {}),
       "clay_cottage": (clay_cottage, {}), "bung_end": (bung_end, {}), "bung_w": (bung_w, {}), "two_gables": (two_gables, {}), "wing0": (wing0, {}), "wingd": (wingd, {}),
       "pub": (pub, {}), "flint": (flint, {"lm_sv_grain_village_wall": RED}), "food_shop": (food_shop, {}), "store": (store, {}), "fire_station": (fire_station, {}), "school": (school, {"lm_sv_grain_village_wall": CREAM}),
       "garden_wall": (garden_wall, {}), "picket": (picket, {}), "rail_fence": (rail_fence, {}), "board_fence": (board_fence, {}), "hedge": (hedge, {}), "screen": (screen, {}), "church_wall": (church_wall, {}), "pillar_box": (pillar_box, {}),
       "pole": (pole, {}), "lamp": (lamp, {}), "pyramid": (pyramid, {}), "marker": (marker, {}), "bench": (bench, {}), "plate": (plate, {}), "post_sign": (post_sign, {})}
NEAR_ONLY = ("screen", "church_wall", "pillar_box", "garden_wall", "picket", "rail_fence", "lamp", "pyramid", "marker", "bench", "plate", "post_sign")   # not drawn far off

if __name__ == "__main__":
    OUT = []
    try:
        want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
        for nm, (fn, show) in ALL.items():
            if want and nm not in want:
                continue
            for far in ((False,) if nm in NEAR_ONLY else (False, True)):
                start(far, **show)
                fn()
                OUT.append(export("lm_sv_grain_village_" + nm + ("_far" if far else "")))
    except Exception:
        OUT.append(traceback.format_exc())
    with open(LOG, "w") as f:
        f.write("\n".join(OUT) + "\nDONE\n")
