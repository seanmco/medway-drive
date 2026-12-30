# Rochester High Street from the Eagle Tavern to Star Hill, both sides, with the first fronts across the junction:
# models for scripts/lm_sv_roch_east2.gd. Every building stands on its mapped outline (sv_e2_rings.py). What each front
# looks like was read off by eye; nothing is copied from a picture. Shop names are invented or plain trade words.
#
# Run: blender-launcher.exe --background --factory-startup --python tools/blender/sv_east2.py [-- group ...]
# Writes assets/models/se2_<group>.glb and se2_<group>_far.glb, sv_east2.json (origins, lettering, lanterns) and sv_east2.log.
import json, math, os, sys, traceback
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import rc_kit as K
from rc_kit import Frame, Op, body, roof, face, wpt
from sv_e2_kit import *
from sv_e2_rings import R

MODELS = os.path.normpath(os.path.join(HERE, "..", "..", "assets", "models"))

STOCK, STOCKD, GOLDB = "se2_stock", "se2_stock_dk", "se2_stock_gold"
RED, REDB, REDW = "se2_red", "se2_redbrown", "se2_red_worn"
WREN, CREAM, VILLA = "rc_render", "se2_cream", "se2_villa"
BUFF, MOSS, HUNG, GLZ = "se2_buff", "se2_moss", "se2_hung", "se2_green"
BB, BK = "se2_board_brown", "se2_board_black"
SLATE, TILE = "ch_slate", "rc_tile"
BLACK, CHAR, INK = "#202224", "#33363a", "#e9e4d4"
LEAD = "#4b565d"       # old leaded glass, catching the sky
GILT = "#d9b45c"
SPL = "#e6e3d8"        # painted splayed lintels
RUB = "#a85a3c"        # rubbed orange-red brick arches


def row(z, h, at, w=1.0, nx=1, nz=3, **k):
    return dict(z=z, h=h, at=at, w=w, nx=nx, nz=nz, **k)


def stacks(F, E, *pos, mat=RED, y=None):
    """Chimneys: (x, y, height over the eaves, width, depth, pots)."""
    for x, yy, h, w, d, n in pos:
        F.chimney(mat, x, yy, E - 0.6, E + h, w, d, n)


def string(F, z, col=SPL, h=0.16, out=0.06):
    F.box(col, 0, F.W, z, z + h, out, 0, always=True)


# ------------------------------------------------------------------ right side (south-west), going to Star Hill

def b99():          # red-brown bar beside the Eagle, lilac and pale blue ground floor
    E, W0 = 9.3, None
    F, q = shell(R[99], (-1702.9, 248.2), (-1715.4, 232.9), 7.35, E, RED, D=7.5, rear=5.0)
    W = F.W
    at = [W * v for v in (0.08, 0.24, 0.47, 0.64, 0.91)]
    windows(F, REDW, 0, W, 3.3, E, [row(4.1, 1.75, at, 1.05), row(6.9, 1.35, at, 1.05)])
    parapet(F, REDW, E, 0.4)
    LI, PB = "#a99bc4", "#aebfd0"
    shop(F, 0, W, 3.45, LI, BLACK, [("w", 2.0), ("d", 1.0), ("w", 2.4), ("w", 2.4), ("d", 1.0), ("w", 2.4)], "TAPROOM", "#eeeae0", show="table", bcol=PB, trim="#d8d2e4", cornice=BLACK, size=0.34)
    F.flowers(0.4, W - 0.4, 3.62, 0.05, box=BLACK, cols=("#4f7a3a", "#5d8a42", "#6d9a4c", "#3f6a34"))
    F.lantern(W * 0.57, 4.6, 0.8)
    stacks(F, E, (0.6, 4.0, 1.9, 0.7, 1.5, 3))


def b102():         # low barber's shop, white panels between black posts under a steep mossy roof
    E = 5.2
    F, q = shell(R[102], (-1695.5, 258.7), (-1691.3, 265.2), 6.75, E, WREN, D=7.0, rear=3.6, top=(MOSS, "hip", 4.1), over=0.2)
    W = F.W
    windows(F, WREN, 0, W, 2.7, E, [row(3.35, 1.3, [W * 0.27, W * 0.73], 1.15, 1, 3, sill=BLACK, surround=BLACK)], t=0.08)
    for x in (0.09, W * 0.09, W * 0.4, W * 0.6, W * 0.91, W - 0.09):
        bar(F, x, 2.75, x, E, 0.17)
    bar(F, 0, E - 0.1, W, E - 0.1, 0.2)
    bar(F, 0, 2.82, W, 2.82, 0.2, d=0.12)
    F.rect(BLACK, W * 0.43, W * 0.57, 3.2, 4.8, -0.05)
    F.text("BARBER", W / 2, 4.1, 0.09, 0.17, GILT, W * 0.12)
    F.box(BLACK, -0.15, W + 0.15, E - 0.02, E + 0.12, 0.42, 0.1, always=True)
    shop(F, 0, W, 2.85, "#1d1c1b", "#1d1c1b", [("w", 2.4, 2), ("d", 0.95), ("w", 2.4, 2)], "THE CORNER BARBER", GILT, show="seats", trim="#a86a28", fh=0.42, size=0.27, back="#8a5a2c", lights=0)
    if not K.FAR:
        for x in (W * 0.22, W * 0.78):            # thin gold panels under the windows
            F.box(GILT, x - 1.0, x + 1.0, 0.36, 0.38, 0.04)
            F.box(GILT, x - 1.0, x + 1.0, 0.14, 0.16, 0.04)
    S = Frame((-1695.5, 258.7), (-1701.2, 264.8), q[2], 6.75)       # the side to the lane
    for i in range(6):
        x = 0.2 + (S.W - 0.4) * i / 5
        bar(S, x, 0.2, x, E, 0.16)
    for z in (0.3, 2.8, E - 0.1):
        bar(S, 0, z, S.W, z, 0.18)


def b86():          # tiny weatherboarded shop
    E = 4.9
    F, q = shell(R[86], (-1691.3, 265.2), (-1689.4, 268.2), 6.65, E, BK, D=4.0, rear=3.4, top=(MOSS, "x", 2.9), over=0.18)
    W = F.W
    windows(F, BK, 0, W, 2.7, E, [row(3.3, 1.25, [W * 0.4], 1.0)], t=0.06)
    dormer(F, W * 0.42, 0.75, E + 0.55, 1.15, 0.9, roofm=MOSS, kind="flat", cheek="#e4e0d6")
    CR = "#7c2233"
    shop(F, 0, W, 2.85, CR, "#e8dfd6", [("d", 0.9), ("a", 1.0), ("a", 1.0)], "CURIOS", CR, trim=WHITE, fh=0.38, size=0.22, back="#6a4a3a", dcol=CR)


def b104():         # tall stock brick chemist
    E = 10.6
    F, q = shell(R[104], (-1689.4, 268.2), (-1686.6, 273.8), 6.6, E, STOCKD, D=8.0, rear=6.4)
    W = F.W
    at = [W * 0.27, W * 0.72]
    windows(F, STOCKD, 0, W, 3.35, E, [row(4.1, 2.0, at, 1.2), row(7.7, 1.75, at, 1.1, lint=RUB)])
    if not K.FAR:
        for x in at:                               # blind arches over the first-floor pair
            o = Op(x, 1.7, 4.1, 2.0, "round")
            F.arch_band("#6b4c36", o, 0.2, 0.03, foot=False)
    for a, b in ((0, at[0] - 0.85), (at[0] + 0.85, at[1] - 0.85), (at[1] + 0.85, W)):
        F.box(SPL, a, b, 6.0, 6.14, 0.04)
    parapet(F, STOCKD, E, 0.55)
    G = "#1f4a35"
    shop(F, 0, W, 3.5, G, "#eceade", [("p", 1.95), ("d", 0.8), ("d", 0.8), ("p", 1.95)], "CHEMIST", G, show="bottles", goods=["#e8e6dc", "#6fa08c", "#c9d4d8", "#a86a4a"], trim=WHITE, cornice=WHITE, bcol=G, dcol=WHITE, back="#b8b4a6", con=G, pil=0.13)
    for sg in (-1, 1):                             # the two slanted bays beside the doors, round-headed lights
        x = W / 2 + sg * W * 0.325
        canted(F, x, 2.0, 0.72, 2.0, 0.42, 0.42, WHITE, (1, 2, 1), 0.0, arch=True, curtain="#b9bfae", lit=True)
        F.f(G, [(x - 1.0, 0, -0.5), (x - 0.58, -0.42, -0.5), (x - 0.58, -0.42, 0.58), (x - 1.0, 0, 0.58)])
        F.f(G, [(x - 0.58, -0.42, -0.5), (x + 0.58, -0.42, -0.5), (x + 0.58, -0.42, 0.58), (x - 0.58, -0.42, 0.58)])
        F.f(G, [(x + 0.58, -0.42, -0.5), (x + 1.0, 0, -0.5), (x + 1.0, 0, 0.58), (x + 0.58, -0.42, 0.58)])
    for x in (W * 0.18, W * 0.5, W * 0.82):
        swan(F, x, 3.55, GOLD)
    stacks(F, E, (W - 0.5, 4.5, 2.0, 0.8, 1.6, 3))


def b105():         # corner of Crow Lane: yellow stock brick, slate mansard with round-headed dormers
    E, Y = 8.9, 6.7
    A, B, C = (-1686.6, 273.8), (-1682.3, 282.0), (-1694.3, 295.2)
    ring = [A, B, C, (-1699.4, 290.7), (-1694.1, 285.2), (-1697.6, 281.8), (-1693.3, 278.8), (-1693.9, 277.9)]
    F = Frame(A, B, (-1690.0, 283.5), Y)
    S = Frame(B, C, (-1690.0, 283.5), Y)
    body(STOCK, ring, Y - 1.5, Y + E, skip=[(A, B), (B, C)])
    mansard(ring, Y + E + 0.25, 2.3, 0.8, SLATE)
    W, V = F.W, S.W
    d = lambda v: v if S.loc(B)[0] < 1 else V - v
    at = [W * 0.27, W * 0.74]
    windows(F, STOCK, 0, W, 3.2, E, [row(4.0, 1.65, at, 1.55, 2, 1, lint=RUB), row(6.7, 1.5, at, 1.55, 2, 1, lint=RUB)])
    PB, TQ = "#a9cbd4", "#e9e5d8"
    shop(F, 0, W, 3.3, PB, PB, [("w", 2.0), ("d", 1.0), ("w", 3.0), ("w", 1.2)], "", trim="#c8dfe4", back="#8a7a64", show="table")
    for a, b in ((0.15, W * 0.42), (W * 0.54, W - 0.15)):
        awning(F, a, b, 2.95, 1.1, 0.55, [TQ])
    F.text("CAFE", W * 0.72, 3.02, 0.16, 0.22, "#5a7f88", 2.0)
    # Crow Lane: cafe wing, arched door, pink shop, oriel
    s1 = [d(2.6), d(5.2)]
    zs = 3.2
    dr = Op(d(7.2), 1.25, 0.05, 1.9, "round")
    windows(S, STOCK, 0, V, zs, E, [row(4.0, 1.5, s1 + [d(8.8)], 1.5, 2, 1, lint=RUB), row(6.7, 1.4, s1 + [d(11.4), d(15.0)], 1.5, 2, 1, lint=RUB)])
    lo, hi = sorted((d(0), d(6.1)))
    shop(S, lo, hi, 3.35, "#c7d8d8", "#e6e4da", [("w", 1.4), ("w", 1.4), ("d", 0.9), ("w", 1.2)], "TEAS & CAKES", "#6a7a78", trim=WHITE, back="#8a7a64", show="table")
    awning(S, lo + 0.25, hi - 0.25, 2.95, 0.7, 0.45, [TQ])
    lo, hi = sorted((d(6.1), d(9.6)))
    S.wall(STOCK, lo, hi, -1.0, zs, [dr])
    if not K.FAR:
        S.arch_band(RUB, dr, 0.24, 0.03, foot=False)
        S.door(dr, BLACK, 0.16, 0.0)
    lo, hi = sorted((d(9.6), d(14.8)))
    PK = "#e35aa0"
    shop(S, lo, hi, 3.35, PK, PK, [("w", 1.5, 1), ("d", 0.9), ("w", 1.5, 1)], "DRESS AGENCY", "#5a1f42", trim="#f0a8cc", back="#d8c0cc", show="clothes")
    lo, hi = sorted((d(14.8), V if d(0) < 1 else 0.0))
    windows(S, STOCK, lo, hi, -1.0, zs, [row(1.0, 1.4, [(lo + hi) / 2], 1.2, 1, 3, lint=RUB)])
    oriel(S, d(13.2), 1.7, 3.7, 1.7, 0.6, WHITE, 3, 3, 2)
    for G, w, ds in ((F, W, (W * 0.18, W * 0.5, W * 0.82)), (S, V, (2.0, 5.2, 8.4, 11.6, 15.0))):
        G.box(WHITE, -0.2, w + 0.2, E - 0.05, E + 0.3, 0.3, 0, always=True)
        for x in ds:
            dormer(G, x, 0.12, E + 0.5, 1.3, 1.25, kind="round", roofm="#7d8286", cheek="#7d8286", depth=1.5)
    F.lantern(W - 0.3 if F.loc(B)[0] > 1 else 0.3, 4.6, 0.75)
    S.chimney(STOCK, V / 2, 5.0, E, E + 3.7, 1.6, 0.8, 4)


def mansard(ring, z, h, inn, mat, cap=GREYROOF):
    r = K._ccw([tuple(p) for p in ring])
    n = len(r)
    ins = []
    for i in range(n):
        a, p, b = r[i - 1], r[i], r[(i + 1) % n]
        d1, d2 = (p[0] - a[0], p[1] - a[1]), (b[0] - p[0], b[1] - p[1])
        l1, l2 = math.hypot(*d1), math.hypot(*d2)
        # inward normals of an outline that is anticlockwise in (x, -z)
        n1, n2 = (d1[1] / l1, -d1[0] / l1), (d2[1] / l2, -d2[0] / l2)
        k = max(0.35, 1 + n1[0] * n2[0] + n1[1] * n2[1])
        ins.append((p[0] + (n1[0] + n2[0]) / k * inn, p[1] + (n1[1] + n2[1]) / k * inn))
    for i in range(n):
        j = (i + 1) % n
        face(mat, [wpt(*r[i], z), wpt(*r[j], z), wpt(*ins[j], z + h), wpt(*ins[i], z + h)])
    face(cap, [wpt(*p, z + h) for p in ins])


def b115():         # mock timber face on a plain rendered box, corner of Crow Lane
    E = 9.0
    A, B = (-1673.9, 298.1), (-1671.0, 302.5)
    F, q = shell(R[115], A, B, 6.36, E, CREAM, D=10.0, rear=5.6)
    W = F.W
    windows(F, CREAM, 0, W, 3.2, E, [row(4.1, 1.5, [W / 2], 2.3, 3, 1, sill=None), row(6.7, 1.45, [W / 2], 2.3, 3, 1, sill=None)], t=0.08)
    T = "#231f1c"
    for z in (3.35, 6.2, 8.75):
        bar(F, 0, z, W, z, 0.24, d=0.14)
    for x in (0.12, W - 0.12, W / 2 - 1.27, W / 2 + 1.27):
        bar(F, x, 3.4, x, E, 0.2)
    for z0, z1 in ((3.5, 6.1), (6.35, 8.65)):
        for sg in (-1, 1):
            for k in (0.0, 0.42):
                bar(F, W / 2 + sg * (1.45 + k), z0, W / 2 + sg * (1.75 + k), z1, 0.13, col=T)
    for x in (W / 2 - 0.75, W / 2 - 0.25, W / 2 + 0.25, W / 2 + 0.75):
        bar(F, x, 5.72, x, 6.15, 0.12, col=T)
    F.box(BLACK, -0.05, W + 0.05, E, E + 0.18, 0.2, 0.2, "FKLRTB", always=True)
    G = "#1e4634"
    shop(F, 0, W, 3.3, "#d6d1c4", G, [("w", 2.0, 1), ("d", 1.0), ("w", 1.1, 0)], "OUTFITTERS", INK, show="clothes", trim="#e2ded2", dcol=G, back="#a09684")
    S = Frame(q[0], q[3], q[1], 6.6) if math.hypot(q[0][0] - A[0], q[0][1] - A[1]) < 1 else Frame(q[1], q[2], q[0], 6.6)
    S.box("#8c8f90", 0, S.W, -1.5, 2.9, 0.03, 0, "FT", always=True)     # grey painted ground floor
    sx = lambda v: v if S.loc(A)[0] < 1 else S.W - v                      # blank by the street, one window at the far end
    if not K.FAR:
        S.box("#2c2a28", sx(1.9) - 0.6, sx(1.9) + 0.6, 1.5, 2.7, 0.07)
        S.box("#8a7a62", sx(1.9) - 0.5, sx(1.9) + 0.5, 1.6, 2.6, 0.08)
    for x, z in ((sx(S.W * 0.86), 4.0),):
        o = Op(x, 0.95, z, 1.4)
        S.rect(("rc_glass", "#000000"), o.x0, o.x1, o.z0, o.z1, -0.02)
        if not K.FAR:
            S.frame(o, WHITE, -0.02, 0.08, 0.05)
            S.bars(o, WHITE, -0.02, 1, 3)


def b114():         # wide red brick front, pale splayed lintels, dark green shop
    E = 9.3
    F, q = shell(R[114], (-1671.0, 302.5), (-1665.4, 311.4), 6.25, E, RED, D=8.5, rear=5.2)
    W = F.W
    at = spread(4, W, m=1.7)
    windows(F, RED, 0, W, 3.35, E, [row(4.05, 1.75, at, 1.3, 2, 3, lint=SPL, splay=0.2, lh=0.32), row(6.9, 1.4, at, 1.3, 2, 2, lint=SPL, splay=0.2, lh=0.32)])
    F.box(RED, 0, W, E - 0.28, E - 0.12, 0.1)
    F.box(RED, 0, W, E - 0.12, E, 0.16)
    parapet(F, RED, E, 0.35)
    G = "#17543d"
    shop(F, 0, W, 3.5, G, G, [("w", 3.2, 2), ("o", 1.5), ("w", 4.2, 3)], "WHOLEFOODS", INK, show="bottles", trim="#1f6a4e", back="#b09a70", riser=0.4)
    if not K.FAR:
        F.beam(IRON, (W * 0.55, 0, 5.7), (W * 0.55, -0.9, 5.7), 0.04)
    stacks(F, E, (0.5, 5, 1.6, 0.7, 1.4, 3))


def b117():         # two storeys under a big bracketed cream cornice, pale grey shop
    E = 6.9
    F, q = shell(R[95], (-1665.4, 311.4), (-1661.8, 317.1), 6.12, E, RED, D=6.5, rear=4.6, top=(TILE, "x", 2.3), over=0.05)
    W = F.W
    at = [W * 0.2, W * 0.5, W * 0.8]
    windows(F, RED, 0, W, 3.35, E, [row(3.95, 1.75, at, 1.15, 1, 3, surround=WHITE)], reveal=WHITE)
    CR = "#ebdfc0"
    F.cornice(CR, 0, W, E - 0.62, [(0.08, 0.2), (0.14, 0.12)])
    F.dentils(CR, 0, W, E - 0.3, 0.42, 0.26, 0.12, 0.42)
    F.box(CR, -0.1, W + 0.1, E - 0.05, E + 0.08, 0.5, 0, always=True)
    F.box(BLACK, -0.15, W + 0.15, E + 0.08, E + 0.2, 0.62, 0.05, always=True)
    dormer(F, W * 0.55, 1.0, E + 0.75, 1.3, 1.0, col="#c9ccce", roofm="#6b7074")
    G = "#c6c8c8"
    shop(F, 0, W, 3.5, G, "#4b4e52", [("d", 0.95), ("w", 3.1, 2), ("d", 0.95)], "KITCHENS & JOINERY", INK, show="table", trim="#d2d4d3", dcol="#43474c", back="#b8b4aa", lights=1, con=G)
    for x in (W * 0.18, W * 0.5, W * 0.82):
        swan(F, x, 3.5, "#a8acb0")


def b113():         # white painted front, green shop with a cream fascia
    E = 9.7
    F, q = shell(R[113], (-1661.5, 317.6), (-1658.3, 322.5), 6.02, E, WREN, D=9.0, rear=5.4)
    W = F.W
    at = spread(3, W, m=1.05)
    windows(F, WREN, 0, W, 3.35, E, [row(4.1, 1.85, at, 1.15), row(7.2, 1.35, at, 1.1, 1, 3)])
    parapet(F, WREN, E, 0.3, "#c9c2b2")
    G = "#1d5b38"
    shop(F, 0, W, 3.5, G, "#efe8d2", [("d", 0.95), ("w", 1.9, 0), ("w", 1.9, 0)], "PIE & MASH", "#2c2a26", show="table", trim="#23693f", bcol=G, back="#7a4a34", con=G, lights=0, dcol="#4a3020")
    if not K.FAR:                                  # gilded reeds on the brackets, cream panels
        for a in (0.11, W - 0.11):
            for d in (-0.05, 0.0, 0.05):
                F.box("#c3a24e", a + d - 0.012, a + d + 0.012, 2.82, 3.3, 0.335, 0, "FB")
        for a in (0.11, W - 0.11):
            F.box("#efe8d2", a - 0.05, a + 0.05, 0.4, 2.3, 0.085)
    for x in (W * 0.35, W * 0.65):
        swan(F, x, 3.75)


def b112():         # dark red-brown brick, bright blue shop
    E = 9.7
    F, q = shell(R[112], (-1658.3, 322.5), (-1655.4, 327.1), 5.95, E, REDB, D=9.0, rear=5.4)
    W = F.W
    at = spread(3, W, m=1.0)
    windows(F, REDB, 0, W, 3.35, E, [row(4.1, 1.85, at, 1.1, lint=SPL, splay=0.15), row(7.2, 1.35, at, 1.1, 1, 3, lint=SPL, splay=0.15)])
    parapet(F, REDB, E, 0.3, "#6a4a3e")
    for x in (0.35, W * 0.36, W * 0.64, W - 0.35):
        F.disc(BLACK, x, 6.65, 0.13, 0.13, 0.04, 8)
    B = "#2152a8"
    shop(F, 0, W, 3.5, B, "#e9e2da", [("w", 1.8, 0), ("o", 1.0), ("w", 1.8, 0)], "FRIED CHICKEN", "#8a2430", show="table", trim="#2a5cb4", back="#c9b48a", dcol=B)
    stacks(F, E, (0.6, 4.5, 1.7, 0.7, 1.4, 3))


def b94():          # the big timber range: three gables, two jettied floors with oriel windows
    E = 8.35
    ring = R[94]
    A, B = (-1654.0, 329.8), (-1644.2, 346.7)
    F, q = shell(ring, A, B, 5.8, E, REDB, D=8.0, rear=5.0, top=None, cap=GREYROOF)
    W = F.W
    T, P = "#2a2827", "se2_plaster"
    y1, y2, z1, z2 = -0.28, -0.55, 3.35, 5.95
    F.rect(P, 0, W, z1, z2, y1)
    F.rect(P, 0, W, z2, E, y2)
    for y, a, b in ((y1, z1, z2), (y2, z2, E)):
        for x, s in ((0.0, "L"), (W, "R")):
            F.box(P, x, x + 0.001, a, b, -y, 0, s, always=True)
        F.box(T, -0.05, W + 0.05, a - 0.14, a + 0.14, -y + 0.1, 0, always=True)          # moulded beam under each jetty
    F.box(T, -0.05, W + 0.05, E - 0.12, E + 0.14, -y2 + 0.12, 0, always=True)
    zg = E + 0.1
    rise = 2.9
    for i in range(3):
        a, b = W * i / 3, W * (i + 1) / 3
        qd = [back(F, a, y2), back(F, b, y2), back(F, b, 8.0), back(F, a, 8.0)]
        roof(TILE, P, qd, 5.8 + zg, rise, "y", 0.0)
        m = (a + b) / 2
        for sg in (-1, 1):
            F.beam(T, (m + sg * (b - a) / 2, y2 - 0.2, zg - 0.05), (m, y2 - 0.2, zg + rise - 0.02), 0.3, 0.12, always=True)
            bar(F, m + sg * (b - a) * 0.22, zg, m + sg * (b - a) * 0.22, zg + rise * 0.55, 0.16, y2)
            F.f(TILE, [(m + sg * (b - a) / 2, y2 - 0.26, zg + 0.08), (m, y2 - 0.26, zg + rise + 0.14), (m, y2 + 0.2, zg + rise + 0.14), (m + sg * (b - a) / 2, y2 + 0.2, zg + 0.08)][::1 if sg < 0 else -1])
        bar(F, a + 1.6, zg + rise * 0.5, b - 1.6, zg + rise * 0.5, 0.16, y2)
        o = Op(m, 1.35, zg + 0.35, 0.9)
        F.rect(("rc_glass", "#000000"), o.x0, o.x1, o.z0, o.z1, y2 - 0.05)
        if not K.FAR:
            F.frame(o, T, y2 - 0.05, 0.1, 0.06)
            F.bars(o, T, y2 - 0.05, 2, 1)
    # oriels: the same four groups on both floors
    G = [(W * 0.15, 2.5), (W * 0.42, 3.9), (W * 0.66, 2.0), (W * 0.86, 2.5)]
    for x, w in G:
        oriel(F, x, w, z1 + 0.85, 1.35, 0.42 if w != 2.0 else 0.15, T, int(w / 0.5), 2, 3 if w > 3 else 2, y=y1, high=0.4, glass=LEAD)
        oriel(F, x, w, z2 + 0.75, 1.25, 0.42 if w != 2.0 else 0.15, T, int(w / 0.5), 2, 3 if w > 3 else 2, y=y2, high=0.4, glass=LEAD)
    edges = [0.0] + [v for x, w in G for v in (x - w / 2 - 0.12, x + w / 2 + 0.12)] + [W]
    for y, a, b in ((y1, z1, z2), (y2, z2, E)):
        for x in edges:
            bar(F, min(max(x, 0.1), W - 0.1), a, min(max(x, 0.1), W - 0.1), b, 0.2, y, T)
        for i in range(0, len(edges), 2):
            x0, x1 = edges[i], edges[i + 1]
            bar(F, x0, a + (b - a) * 0.36, x1, a + (b - a) * 0.36, 0.13, y, T)
            bar(F, x0, a + (b - a) * 0.72, x1, a + (b - a) * 0.72, 0.13, y, T)
            if x1 - x0 > 1.2:
                bar(F, (x0 + x1) / 2, a, (x0 + x1) / 2, b, 0.15, y, T)
    # three shopfronts
    s1, s2 = W * 0.33, W * 0.67
    shop(F, 0, s1, 3.3, "#1d1b1a", "#1d1b1a", [("w", 2.2, 1), ("o", 1.1), ("w", 2.2, 2)], "THE PANTRY", "#d2873a", show="bottles", trim="#2a2725", back="#8a5a3a", fh=0.46, size=0.3)
    shop(F, s1, s2, 3.3, "#1d1b1a", "#eceae4", [("w", 2.2, 1), ("d", 1.0), ("w", 2.0, 1)], "ESTATE AGENTS", "#33475c", show="cards", trim=WHITE, back="#c9ccca", fh=0.46, size=0.24)
    shop(F, s2, W, 3.3, "#1d1b1a", "#1d1b1a", [("w", 1.0, 1), ("w", 1.0, 1), ("d", 0.9), ("w", 1.0, 1), ("w", 1.0, 1)], "LETTINGS", "#e6dfcf", show="cards", trim="#1d1b1a", wcol=WHITE, back="#b8b4aa", fh=0.46, size=0.24, lights=2)
    for i in range(9):
        swan(F, W * (i + 0.5) / 9, 3.42)
    F.hanging(W * 0.2, 5.6, 0.7, 0.85, 1.0, BLACK, "PANTRY", GILT)
    F.hanging(W * 0.97, 5.1, 0.6, 0.8, 0.5, "#ecebe4", "TO LET", "#33475c")
    for x, h in ((0.6, 4.2), (W * 0.67, 4.6)):
        F.chimney(REDB, x, 5.5, E, E + h, 0.9, 1.6, 4)


def b118():         # quiet red brick house with white dormers and a stone door case
    E = 9.7
    F, q = shell(R[118], (-1644.2, 346.7), (-1639.7, 354.1), 5.57, E, RED, D=9.0, rear=5.4, top=(SLATE, "x", 2.6))
    W = F.W
    at = spread(4, W, m=1.25)
    d1 = at[0] + 0.12                               # the door case is right under the first bay from the Star Hill end
    door = Op(d1, 1.05, 0.12, 2.45)
    d2 = Op(W - 1.0, 0.9, 0.05, 2.2)
    gr = [at[1] + 0.15, at[2] + 0.05]
    windows(F, RED, 0, W, -1.0, E, [row(1.0, 1.75, gr, 1.05), row(4.3, 1.75, at, 1.05), row(7.4, 1.35, at, 1.05)], more=[door, d2])
    F.box(REDB, 0, W, E - 0.62, E - 0.5, 0.06)
    parapet(F, RED, E, 0.35)
    if not K.FAR:
        F.door(door, "#1c1d1f", 0.05, 0.0)
        F.door(d2, "#1c1d1f", 0.14, 0.0)
        for s in (-1, 1):
            F.box(STONE, d1 + s * 0.71 - 0.2, d1 + s * 0.71 + 0.2, -0.3, 2.7, 0.1, 0, "FLR")
    F.box(STONE, d1 - 0.95, d1 + 0.95, 2.62, 3.0, 0.12, 0, always=True)
    F.box(STONE, d1 - 1.05, d1 + 1.05, 3.0, 3.14, 0.34, 0, always=True)
    F.box(STONE, d1 - 0.8, d1 + 0.8, -0.4, 0.1, 0.35, 0.1, "FLRT")
    for x in (W * 0.24, W * 0.66):                  # forward on the roof, clear of the parapet as in the street view
        dormer(F, x, 0.42, E + 0.3, 1.7, 1.75, nx=3, depth=2.4)
    F.hanging(W * 0.58, 5.9, 0.4, 0.8, 0.5, "#d9d5c8", "SOLICITORS", "#33373c", 0.12)
    F.lantern(0.3, 4.3, 0.75)
    stacks(F, E, (0.5, 4.6, 3.2, 0.8, 1.6, 4), (W * 0.72, 2.9, 4.3, 1.8, 0.8, 5))


def _narrow(n, p, q, Y, col, fas, text, ink, parts, dens, **k):
    E = 9.4
    F, qd = shell(R[n], p, q, Y, E, STOCK, D=7.5, rear=5.0)
    W = F.W
    windows(F, STOCK, 0, W, 3.25, E, [row(4.0, 1.75, [W / 2], 1.15, lint=SPL, splay=0.16), row(6.9, 1.5, [W / 2], 1.1, lint=SPL, splay=0.16)])
    parapet(F, STOCK, E, 0.35)
    shop(F, 0, W, 3.4, col, fas, parts, text, ink, **k)
    return F


def b119():
    F = _narrow(119, (-1639.7, 354.1), (-1637.7, 356.8), 5.45, "#e9e6da", "#efece2", "FROCKS", "#7a6a50", [("w", 1.6, 1), ("o", 1.0)], 0, show="clothes", con="#e9e6da", trim=WHITE, goods=["#a84a3c", "#d88a4a", "#7a3a4c", "#c9a06a"])


def b120():
    F = _narrow(120, (-1637.7, 356.8), (-1635.1, 360.0), 5.4, "#2c8a4a", "#2c8a4a", "LETTINGS", INK, [("w", 2.4, 1), ("d", 0.95)], 0, show="cards", bcol="#1c6a38", trim="#37975a", back="#c4c8c0")
    F.chimney(STOCK, 0.4, 4.0, 9.0, 11.6, 0.7, 1.5, 4)


def cut_way(F, first, x0, x1, zt):
    """Opens a way x0..x1, zt high, through every wall across it among the faces from `first` on; back windows in it go. Gives the
    depth where it comes out of the last wall."""
    old = [([K._V[i] for i in f], m, c) for f, m, c in zip(K._F[first:], K._M[first:], K._C[first:])]
    v0 = K._F[first][0]
    del K._V[v0:], K._F[first:], K._M[first:], K._C[first:]
    deep = 0.0

    def put(pts, m, c):
        n = len(K._V)
        K._V.extend(pts)
        K._F.append(tuple(range(n, n + len(pts))))
        K._M.append(m)
        K._C.append(c)

    for pts, m, c in old:
        l = [((p[0] - F.o[0]) * F.ax[0] + (p[1] - F.o[1]) * F.ax[1], (p[0] - F.o[0]) * F.dn[0] + (p[1] - F.o[1]) * F.dn[1], p[2] - F.y0) for p in pts]
        lo_, hi = min(q[0] for q in l), max(q[0] for q in l)
        upright = len(pts) == 4 and abs(l[0][0] - l[3][0]) + abs(l[0][1] - l[3][1]) + abs(l[1][0] - l[2][0]) + abs(l[1][1] - l[2][1]) < 1e-3
        if not upright or l[0][2] >= zt or hi <= x0 + 0.01 or lo_ >= x1 - 0.01 or hi - lo_ < 0.3 or min(l[0][1], l[1][1]) < 0.5:
            put(pts, m, c)
            continue
        if l[2][2] - l[0][2] < 2.0:                    # a window plate
            continue
        a, b = pts[0], pts[1]
        P = lambda t, z: tuple(a[i] + (b[i] - a[i]) * t for i in range(2)) + (z,)
        s, e = sorted(min(1.0, max(0.0, (x - l[0][0]) / (l[1][0] - l[0][0]))) for x in (x0, x1))
        z0, z1, zc = pts[0][2], pts[2][2], F.y0 + zt
        for u, v, za in ((0.0, s, z0), (s, e, zc), (e, 1.0, z0)):
            if v - u > 1e-4:
                put([P(u, za), P(v, za), P(v, z1), P(u, z1)], m, c)
        deep = max(deep, *(l[0][1] + (l[1][1] - l[0][1]) * u for u in (s, e)))
    return deep


def b121():         # empty white shop with an open passage beside it
    E = 9.4
    n = len(K._F)
    F, q = shell(R[121], (-1635.1, 360.0), (-1631.7, 365.3), 5.33, E, STOCK, D=6.0, rear=5.0)
    W = F.W
    deep = cut_way(F, n, W * 0.66 + 0.08, W - 0.08, 2.75)      # Eastgate Court runs through here
    at = [W * 0.25, W * 0.75]
    windows(F, STOCK, 0, W, 3.25, E, [row(4.0, 1.75, at, 1.15, lint=SPL, splay=0.16), row(6.9, 1.5, at, 1.1, lint=SPL, splay=0.16)])
    parapet(F, STOCK, E, 0.35)
    c = W * 0.66
    shop(F, 0, c, 3.4, "#eeede8", "#eeede8", [("d", 0.9), ("w", 2.2, 0)], "", trim=WHITE, back="#8e8c86", show="empty", dcol="#e2e1da")
    F.wall("#e9e7e0", c, W, 2.75, 3.4)
    if K.FAR:
        F.rect("#3a3834", c, W, -0.7, 2.75)
    else:                                          # the passage, white, with a rail: open right through to the court
        x0, x1, y1 = c + 0.08, W - 0.08, deep
        F.box("#e4e2da", c, x0, -0.7, 2.75, 0, 0.12, "FLR")
        F.box("#e4e2da", x1, W, -0.7, 2.75, 0, 0.12, "FLR")
        F.f("#d6d3ca", [(x0, 0, -0.5), (x0, y1, -0.5), (x0, y1, 2.75), (x0, 0, 2.75)])
        F.f("#d6d3ca", [(x1, y1, -0.5), (x1, 0, -0.5), (x1, 0, 2.75), (x1, y1, 2.75)])
        F.f("#c9c6bc", [(x0, 0, 2.75), (x0, y1, 2.75), (x1, y1, 2.75), (x1, 0, 2.75)])
        F.beam(IRON, (x0 + 0.08, 0.1, 0.95), (x0 + 0.08, 2.6, 1.0), 0.04)
        g = lambda x, y: [round(v, 2) for v in F.game(x, y, 0)]
        LOG.append("way %s" % [g(x0, 0), g(x1, 0), g(x1, y1), g(x0, y1), g(x0, y1 + 1)])
    F.text("EASTGATE COURT", (c + W) / 2, 3.0, 0.02, 0.14, "#a03028", 1.7)
    stacks(F, E, (W - 0.5, 4.0, 1.8, 0.8, 1.5, 4))


def b122():
    E = 9.1
    F, q = shell(R[122], (-1631.7, 365.3), (-1627.9, 371.0), 5.27, E, REDB, D=8.5, rear=5.0, top=(TILE, "x", 1.8))
    W = F.W
    at = spread(3, W, m=1.2)
    windows(F, REDB, 0, W, 3.3, E, [row(4.05, 1.75, at, 1.1), row(7.1, 1.0, at, 1.1, 2, 1)])
    F.box(BLACK, -0.05, W + 0.05, E, E + 0.14, 0.24, 0.1, "FKLRTB", always=True)
    shop(F, 0, W, 3.45, "#1e1f20", "#1e1f20", [("d", 1.0), ("w", 3.6, 2)], "THE BOATHOUSE", "#d2873a", show="table", trim="#26282a", back="#6a5a44", dcol="#2a3a30", riser=0.95)
    if not K.FAR:                                  # the small boat full of flowers under the window
        x, w = W * 0.64, 1.7
        F.f("#6a4526", [(x - w, -0.2, 1.05), (x - w * 0.6, -0.3, 0.72), (x + w * 0.6, -0.3, 0.72), (x + w, -0.2, 1.05)])
        F.f("#4a3018", [(x - w, -0.2, 1.05), (x + w, -0.2, 1.05), (x + w * 0.8, -0.05, 1.05), (x - w * 0.8, -0.05, 1.05)])
        F.flowers(x - w * 0.8, x + w * 0.8, 1.08, 0.02, box="#6a4526", cols=("#e0b04a", "#d8564a", "#4f7a3a", "#5d8a42"))
    F.lantern(W * 0.93, 4.75, 0.75)
    F.hanging(0.4, 6.0, 0.4, 0.8, 0.6, BLACK, "", scroll=True)
    stacks(F, E, (W * 0.55, 3.5, 2.6, 0.9, 0.9, 3))


def b123():         # smooth white front with a blank band and four sashes close together
    E = 8.0
    F, q = shell(R[123], (-1627.9, 371.0), (-1624.1, 376.8), 5.18, E, WREN, D=8.5, rear=5.2)
    W = F.W
    at = [W * v for v in (0.17, 0.39, 0.61, 0.83)]
    windows(F, WREN, 0, W, 3.0, E, [row(5.7, 1.45, at, 0.85, 1, 1)])
    F.box(WHITE, 0, W, E - 0.2, E, 0.12, 0, always=True)
    F.box(WHITE, 0, W, 5.42, 5.52, 0.06)
    parapet(F, WREN, E, 0.2, "#dcd9ce")
    F.box("#f2f1ea", W * 0.14, W * 0.86, 3.45, 4.05, 0.06)
    F.text("SECOND CHANCES", W / 2, 3.72, 0.08, 0.27, "#3a8a4a", W * 0.62)
    shop(F, 0, W, 3.1, "#ecebe4", "#ecebe4", [("w", 1.9, 1), ("o", 1.8), ("w", 1.9, 1)], "", show="clothes", trim="#3a2f29", back="#a89a84", fh=0.2, dcol="#3a2f29", bcol="#2a2522")


def _stock2(n, p, q, Y, D):
    E = 9.6
    F, qd = shell(R[n], p, q, Y, E, STOCK, D=D, rear=5.2)
    return F, F.W, E


def b125():         # stock brick with blind arches; a gift shop and a green shop
    F, W, E = _stock2(125, (-1624.1, 376.8), (-1619.5, 383.7), 5.12, 8.5)
    at = [W * v for v in (0.1, 0.29, 0.48, 0.7, 0.9)]
    windows(F, STOCK, 0, W, 3.3, E, [row(4.05, 1.85, at, 0.95), row(7.3, 1.45, at, 0.92)])
    if not K.FAR:
        for x in at:
            F.arch_band(STOCKD, Op(x, 1.2, 4.05, 2.05, "round"), 0.16, 0.03, foot=False)
    for a, b in zip([0] + [x + 0.62 for x in at], [x - 0.62 for x in at] + [W]):
        F.box(SPL, a, b, 5.9, 6.05, 0.04)
    parapet(F, STOCK, E, 0.45)
    c = W * 0.34
    G = "#24503a"
    shop(F, 0, c, 3.4, G, G, [("w", 1.4, 0), ("d", 0.85)], "COMICS", "#e0c46a", trim="#2f6248", back="#8a94a0", con=G)
    shop(F, c, W, 3.4, "#1c1c1d", "#1c1c1d", [("a", 0.75, 0), ("a", 0.75, 0), ("a", 0.75, 0), ("e", 0.95), ("a", 0.75, 0), ("a", 0.75, 0), ("a", 0.75, 0)], "THE GIFT BOX", "#d9a83c", back="#d0c4b8", trim="#26262a",
         goods=["#c0404a", "#5a9aa8", "#8a5aa0", "#e0d8c8", "#d8843a"],
         pil=0.1, heads=["#8a5aa8", "#c8484c", "#4a8ac0", "#d87a3a", "#3aa088", "#c04a7a"])
    stacks(F, E, (W * 0.5, 4.2, 2.0, 0.8, 1.6, 4))


def b124():         # corner of Bishops Walk: orange-red brick with cambered sashes, white bridal shop
    E = 9.6
    F, q = shell(R[124], (-1619.5, 383.7), (-1614.8, 390.9), 5.1, E, RED, D=9.0, rear=5.0, L=VILLA, R=VILLA)
    W = F.W
    at = spread(3, W, m=1.75)
    windows(F, RED, 0, W, 3.25, E, [row(4.0, 1.65, at, 1.25, 1, 3, arch="seg", rise=0.18), row(6.95, 1.2, at, 1.15, 1, 3, arch="seg", rise=0.16)])
    parapet(F, RED, E, 0.35)
    WH = "#efeee9"
    shop(F, 0, W, 3.4, WH, WH, [("e", 0.75), ("s", 2.7, 1), ("e", 0.68, "#f4f3ee"), ("e", 0.68, "#f4f3ee"), ("s", 2.5, 1), ("e", 0.75)], "BRIDAL ROOMS", "#1c1c1d", show="clothes", trim=WHITE, bcol=WH, dcol="#1c1c1d", back="#d9d3cc",
         goods=["#f2efe8", "#e8e0d8", "#f4f2ee"])
    if not K.FAR:                                  # the flower garland round the door
        for i in range(120):                         # a heart, its point at the door step
            t = 2 * math.pi * (i + 0.5) / 120
            x = W / 2 + 2.0 * math.sin(t) ** 3
            z = 2.62 + 0.42 * math.exp(-(1.7 * math.sin(t) ** 3) ** 2 * 2.2) * (math.cos(t) > 0) + 0.107 * (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t))
            F.blob(K.rng.choice(["#c23a4a", "#e8dcd4", "#d87a88", "#a82a3a", "#4f7a3a"]), x + K.rng.uniform(-0.05, 0.05), -0.26 - K.rng.uniform(0, 0.08), z + K.rng.uniform(-0.05, 0.05), K.rng.uniform(0.1, 0.15))
    c = F.loc((-1614.8, 390.9))[0]
    F.lantern(0.35 if c < 1 else W - 0.35, 4.2, 0.75)
    stacks(F, E, (W * 0.12, 5.0, 1.6, 0.8, 1.6, 4))


# ------------------------------------------------------------------ right side, Bishops Walk to Star Hill

def b137():         # charcoal corner grill with a canted corner
    E, Y = 7.0, 5.0
    ring = R[137]
    a, b, c, d = (-1622.0, 402.4), (-1612.9, 397.3), (-1611.5, 397.4), (-1607.9, 405.2)
    F, S, N = Frame(c, d, ring[4], Y), Frame(a, b, ring[4], Y), Frame(b, c, ring[4], Y)
    body(STOCK, ring, Y - 1.5, Y + E, skip=[(a, b), (b, c), (c, d)], cap=GREYROOF)
    W, V, U = F.W, S.W, N.W
    dx = 1.0 if F.loc(d)[0] < 1 else W - 1.0          # the stone door case stands at the Star Hill end
    door = Op(dx, 1.0, 0.35, 1.75, "round")
    s0, s1 = (2.0, W) if dx < 2 else (0.0, W - 2.0)
    at = [(s0 + s1) / 2 - 1.7, (s0 + s1) / 2 + 1.7]
    windows(F, STOCK, 0, W, 3.3, E, [row(4.0, 1.6, at + [dx], 1.05, 1, 1, arch="seg", rise=0.14)])
    lo, hi = (0.0, 2.0) if dx < 2 else (W - 2.0, W)
    F.wall(STOCK, lo, hi, -1.0, 3.3, [door])
    if not K.FAR:
        F.arch_band(WHITE, door, 0.24, 0.1)
        F.box(WHITE, dx - 0.14, dx + 0.14, door.top + 0.02, door.top + 0.36, 0.16)
        F.door(door, "#1c1d1f", 0.14, 0.0)
        F.box(STONE, dx - 0.8, dx + 0.8, -0.5, 0.16, 0.6, 0, "FLRT")
        F.box(STONE, dx - 0.7, dx + 0.7, 0.16, 0.34, 0.3, 0.1, "FLRT")
    C = "#2f3236"
    shop(F, s0, s1, 3.45, C, C, [("a", 1.5, 0), ("a", 1.5, 0), ("a", 1.5, 0)], "CHARCOAL GRILL", INK, show="table", back="#7a5a3c", trim="#3a3e42", goods=["#b87a3a", "#8a4a2c", "#d8c48a"])
    N.wall(STOCK, 0, U, 3.3, E)
    N.wall(C, 0, U, -1.0, 3.45, [Op(U / 2, 0.9, 0.05, 2.2)], t=0.12)
    N.door(Op(U / 2, 0.9, 0.05, 2.2), C, 0.12, 0.6)
    N.box(C, 0, U, 3.3, 3.45, 0.3, 0, always=True)
    N.rect("#26282b", 0.05, U - 0.05, 4.0, 6.0, -0.05)
    N.text("GRILL", U / 2, 5.0, 0.08, 0.2, "#d2873a", U * 0.8)
    nr = V if S.loc(b)[0] > 1 else 0.0
    m = (nr - 5.0, nr) if nr else (0.0, 5.0)
    shop(S, m[0], m[1], 3.45, C, C, [("a", 1.5, 0), ("a", 1.5, 0)], "SMOKE & FIRE", INK, show="table", back="#7a5a3c", trim="#3a3e42")
    rest = (0.0, m[0]) if nr else (m[1], V)
    windows(S, STOCK, 0, V, 3.3, E, [row(4.0, 1.6, [(m[0] + m[1]) / 2], 1.05, 1, 1), row(4.0, 1.6, [(rest[0] + rest[1]) / 2], 1.05, 1, 1)])
    windows(S, STOCK, rest[0], rest[1], -1.0, 3.3, [row(1.1, 1.3, [(rest[0] + rest[1]) / 2], 1.1, 1, 1)])
    for G, w in ((F, W), (S, V), (N, U)):
        G.box(STOCKD, 0, w, E - 0.7, E - 0.56, 0.06)
        parapet(G, STOCK, E, 0.45, "#a8a294")
    F.chimney(STOCK, dx if dx < 2 else W - 0.9, 0.9, E, E + 1.9, 1.3, 0.8, 4)
    F.chimney(STOCK, W / 2, 6.0, E, E + 1.6, 1.4, 0.7, 4)


def b135():         # fishmonger: green Victorian front
    E = 6.7
    F, q = shell(R[135], (-1607.9, 405.2), (-1606.0, 409.1), 4.73, E, STOCK, D=8.5, rear=4.6)
    W = F.W
    windows(F, STOCK, 0, W, 3.3, E, [row(4.0, 1.6, [W * 0.27, W * 0.73], 1.05, 1, 1, arch="seg", rise=0.16)])
    F.box(STOCKD, 0, W, E - 0.3, E - 0.12, 0.08)
    F.box(STOCKD, 0, W, E - 0.12, E + 0.05, 0.16)
    parapet(F, STOCK, E, 0.35, "#a8a294")
    F.box("#4e5357", W * 0.2, W * 0.8, E, E + 1.5, -2.2, 4.0, "FLRT", always=True)
    G = "#1f4436"
    shop(F, 0, W, 3.45, G, G, [("w", 1.3, 0), ("d", 0.9), ("w", 1.3, 0)], "WET FISH", GILT, show="meat", trim="#2a5444", bcol="#17342a", back="#c8ccc8", goods=["#c8d0d4", "#a8b4bc", "#e08a6a", "#e8ecec"], con=G)
    for x in (W * 0.15, W * 0.38, W * 0.62, W * 0.85):
        swan(F, x, 3.5, GOLD)
    F.chimney(STOCK, W - 0.5, 4.5, E, E + 2.2, 0.8, 1.6, 4)


def b134():         # flat white modern front, one wide band of four big panes
    E = 7.4
    F, q = shell(R[134], (-1606.0, 409.1), (-1604.0, 413.0), 4.65, E, WREN, D=8.5, rear=4.6)
    W = F.W
    o = Op(W / 2, W - 0.42, 3.85, 1.75)
    F.wall(WREN, 0, W, 3.1, E, [o], t=0.12)
    if not K.FAR:
        F.pane(("rc_glass", "#000000"), o, 0.12)
        F.rect("#8fa3b4", o.x0, o.x1, o.z0 + 0.95, o.z1, 0.115)       # sky in the upper half of the wide panes
        F.frame(o, WHITE, 0.12, 0.05, 0.07)
        for i in range(5):
            x = o.x0 + o.w * i / 4
            if 0 < i < 4:
                F.rect(WHITE, x - 0.03, x + 0.03, o.z0, o.z1, 0.05)
            for s in (-1, 1):                                          # small rounded corners at the head of each pane
                a, b = x, x + s * 0.2
                if o.x0 <= b <= o.x1:
                    p = [(a, 0.048, o.z1 - 0.22), (b, 0.048, o.z1), (a, 0.048, o.z1)]
                    F.f(WHITE, p if s > 0 else p[::-1])
    F.box(WHITE, 0, W, 5.85, 5.97, 0.08)
    F.box("#c9ccca", 0, W, 6.12, 6.16, 0.05)
    parapet(F, WREN, E, 0.25, "#5a5e62")
    B = "#9fb0ba"
    shop(F, 0, W, 3.2, B, B, [("w", 2.4, 1), ("o", 1.3)], "TO LET", INK, show="empty", trim="#c4d0d6", back="#5f6468", dcol="#c4d0d6", fh=0.55)


def b133():         # the long stone and brick range of six bays
    E = 10.6
    ring = R[133]
    A, B = (-1604.3, 413.2), (-1589.8, 435.9)
    F, q = shell(ring, A, B, 4.65, E, STOCK, D=11.0, rear=6.0, base=3.8)
    W = F.W
    n = 6
    pitch = W / n
    P = 0.62                                        # half-width of nothing: brick strip width
    ops = []
    for i in range(n):
        c = (i + 0.5) * pitch
        for z, h in ((4.35, 2.0), (7.45, 2.0)):
            ops.append((c, z, h))
    lights = 4
    aw = pitch - P - 0.42
    allops = []
    for c, z, h in ops:
        for k in range(lights):
            allops.append(Op(c - aw / 2 + aw * (k + 0.5) / lights, aw / lights - 0.13, z, h))
    F.wall(BUFF, 0, W, 3.35, E, allops if not K.FAR else [Op(c, aw, z, h) for c, z, h in ops], t=0.16)
    for o in allops:
        if K.FAR:
            break
        F.pane(("rc_glass", K.rng.choice(["#000000", "#000000", "#ffb060"])), o, 0.16)
        if K.rng.random() < 0.45:                  # curtains
            F.rect(K.rng.choice(["#8f98a0", "#a8a69c", "#7a7f90"]), o.x0, o.x1, o.z0, o.z0 + o.h * K.rng.choice([0.55, 0.66, 1.0]), 0.15)
        zt = o.z0 + o.h * 0.66
        F.box(BUFF, o.x0, o.x1, zt - 0.05, zt + 0.05, -0.08, 0.16, "FTB")
        for zz in (zt + (o.z1 - zt) / 2,):
            F.rect("#4c4d4c", o.x0, o.x1, zz - 0.012, zz + 0.012, 0.14)
        for m in (0.33, 0.67):
            F.rect("#4c4d4c", o.x0 + o.w * m - 0.012, o.x0 + o.w * m + 0.012, zt, o.z1, 0.14)
        F.rect("#4c4d4c", o.cx - 0.012, o.cx + 0.012, o.z0, zt, 0.14)
    for z in (3.95, 6.65, 7.05, 9.7):               # moulded stone bands, brick between the two middle ones
        F.box(BUFF, 0, W, z, z + 0.16, 0.12, 0, always=True)
    for z0, z1 in ((6.81, 7.05), (9.86, E - 0.1)):
        F.rect(RED, 0, W, z0, z1, -0.02)
    for i in range(n + 1):
        c = min(max(i * pitch, P / 2), W - P / 2)
        F.box(RED, c - P / 2, c + P / 2, 3.4, E - 0.05, 0.2, 0, "FLRT", always=True)
        if not K.FAR:
            for j in range(8):                      # stone blocks in the brick strips
                z = 3.95 + j * 0.8
                w = P / 2 + (0.03 if j % 2 else -0.12)
                F.box(BUFF, c - w, c + w, z, z + 0.17, 0.225)
            F.box(BUFF, c - 0.26, c + 0.26, 9.55, 9.75, 0.42)
            F.box(BUFF, c - 0.2, c + 0.2, 9.15, 9.55, 0.36)
    F.cornice(BUFF, 0, W, E - 0.12, [(0.24, 0.12), (0.36, 0.12)])
    parapet(F, RED, E, 0.75, "#cbb890")
    CR = "#ddd6c6"
    s = [0, W * 0.375, W * 0.565, W * 0.755, W]
    # seen from the street the Star Hill end is on the left
    shop(F, s[0], s[1], 3.5, "#ecebe6", "#ecebe6", [("w", 2.2, 1), ("w", 2.2, 1), ("d", 1.2), ("w", 2.2, 1)], "HOUSEHOLD GOODS", "#2a6a8a", trim="#f2f1ec", back="#b0a894", fh=0.85, size=0.32, lights=0)
    shop(F, s[1], s[2], 3.5, "#4a4c4c", "#4a4c4c", [("d", 0.9), ("w", 1.4, 1), ("w", 1.4, 1)], "TO LET", INK, trim="#5a5c5c", back="#6a6a64", show="empty")
    shop(F, s[2], s[3], 3.5, "#e9e6de", "#e9e6de", [("w", 1.6, 1), ("w", 1.6, 1), ("d", 1.0)], "TREATMENT ROOMS", "#8a8478", show="blind", trim="#26282a", back="#b8b4aa", dcol="#26282a", bcol="#26282a")
    shop(F, s[3], s[4], 3.5, "#efeee8", "#efeee8", [("o", 1.4), ("w", 3.2, 4)], "ESTATE AGENTS", "#2c3a4c", show="cards", trim=WHITE, back="#c4c4be", con="#efeee8")
    for x in s:
        c = min(max(x, 0.2), W - 0.2)
        F.box(CR, c - 0.2, c + 0.2, -0.7, 3.2, 0.2, 0, "FLRT")
        F.box(CR, c - 0.24, c + 0.24, 3.0, 3.62, 0.38)
    F.chimney(STOCK, 0.9, 5.0, E, E + 2.2, 0.9, 1.8, 4)
    F.chimney(REDB, W - 0.6, 3.0, E, E + 2.0, 0.8, 1.5, 4)


def b130():         # low all-black bar, north wing of the forecourt
    E, Y = 5.5, 4.8
    A, B, C = (-1589.5, 435.6), (-1586.8, 438.6), (-1590.6, 441.9)
    F, q = shell(R[130], A, B, Y, E, "#e6e0d2", D=12.0, rear=4.6, base=1.4, xs=(0.0, 4.6))
    W = F.W
    BL = "#1e1f21"
    dr = Op(W * 0.5, 1.15, 0.05, 2.5)
    wi = Op(W * 0.5, 0.95, 3.75, 0.7, "round")
    F.wall(BL, 0, W, -1.0, E, [dr, wi], t=0.2)
    F.sash(wi, BLACK, 1, 1, None, t=0.2)
    F.door(dr, "#141516", 0.2, 0.4)
    F.rect(BL, W * 0.12, W * 0.88, 2.62, 3.1, -0.05)
    F.text("BAR", W / 2, 2.85, 0.08, 0.3, GILT, 1.2)
    for z in (3.3, 4.95):
        F.box(GILT, -0.02, W + 0.02, z, z + 0.035, 0.05)
    F.box(BL, -0.1, W + 0.1, E - 0.05, E + 0.2, 0.24, 0.1, "FKLRTB", always=True)
    for x in (W * 0.17, W * 0.83):
        F.box("#c9b98a", x - 0.24, x + 0.24, 1.1, 1.8, 0.05)
        F.box(BL, x - 0.19, x + 0.19, 1.15, 1.75, 0.06)
        swan(F, x, 2.3, GOLD)
    # flank to the forecourt: cream with a blind arch
    S = Frame(B, C, A, Y)
    if not K.FAR:
        o = Op(S.W * 0.5, 2.2, 0.4, 1.9, "round")
        S.arch_band("#d9d2c2", o, 0.18, 0.05)
    S.box("#d9d2c2", 0, S.W, 3.6, 3.75, 0.06)


def b129():         # the villa set back behind its railings
    E, Y = 7.4, 4.87
    A, B = (-1590.6, 441.9), (-1582.2, 450.4)
    F, q = shell(R[129], A, B, Y, E, VILLA, D=11.5, rear=4.6, top=(SLATE, "hip", 1.4))
    W = F.W
    at = [W * 0.18, W * 0.5, W * 0.82]
    big = [Op(W * 0.18, 2.3, 1.15, 2.3), Op(W * 0.82, 2.3, 1.15, 2.3)]
    door = Op(W / 2, 1.15, 0.75, 1.85, "round")
    windows(F, VILLA, 0, W, -1.0, E, [row(5.0, 1.65, at, 1.3, 1, 3, col="#a9a79f", sill="#cfc8ba")], more=big + [door])
    T = "#cbc4b6"
    for o in big:
        F.sash(o, "#6f6d68", 5, 3, T, t=0.14)
        F.arch_band(T, Op(o.cx, 2.6, 1.15, 2.35, "seg", 0.8), 0.16, 0.05, foot=False)
    F.box(T, 0, W, 4.55, 4.68, 0.07, 0, always=True)
    F.box(T, -0.05, W + 0.05, E - 0.1, E + 0.14, 0.3, 0.1, "FKLRTB", always=True)
    c, o = W / 2, 1.35
    if not K.FAR:
        F.door(door, "#3a3c3e", 0.14, 0.5)
        for x in (c - 1.0, c - 0.72, c + 0.72, c + 1.0):
            for y in (-o + 0.12,):
                F.cyl(T, x, y, 0.75, 3.2, 0.1, 0.085, 8, False)
        for i in range(4):                          # steps
            F.box("#b9b3a6", c - 1.6 + i * 0.12, c + 1.6 - i * 0.12, -0.3 + i * 0.26, -0.04 + i * 0.26, o + 0.9 - i * 0.26, 0, "FLRT")
        for sg in (-1, 1):
            F.beam(IRON, (c + sg * 1.25, -o - 0.8, 0.95), (c + sg * 1.25, -o, 1.75), 0.04)
            for k in range(5):
                F.beam(IRON, (c + sg * 1.25, -o - 0.8 + k * 0.2, -0.1 + k * 0.2), (c + sg * 1.25, -o - 0.8 + k * 0.2, 0.95 + k * 0.2), 0.022)
    F.box(T, c - 1.3, c + 1.3, 3.2, 3.55, o + 0.05, 0, always=True)
    F.f(T, [(c - 1.45, -o - 0.15, 3.55), (c + 1.45, -o - 0.15, 3.55), (c, -o - 0.15, 4.25)])
    F.f("#8f8c84", [(c - 1.5, -o - 0.18, 3.55), (c, -o - 0.18, 4.32), (c, 0, 4.32), (c - 1.5, 0, 3.55)][::-1])
    F.f("#8f8c84", [(c + 1.5, -o - 0.18, 3.55), (c, -o - 0.18, 4.32), (c, 0, 4.32), (c + 1.5, 0, 3.55)])
    F.chimney("#b7b1a4", 0.8, 4.5, E, E + 2.0, 0.8, 1.2, 3)
    F.chimney("#b7b1a4", W - 0.8, 4.5, E, E + 1.8, 0.8, 1.2, 3)
    if not K.FAR:                                   # spike railings on a low kerb, with a gate, and pots
        G = Frame((-1586.8, 438.6), (-1579.1, 447.2), A, 4.75)
        G.box("#b5afa2", 0, G.W, -0.4, 0.14, 0.12, 0.12, "FKLRT")
        m = G.W / 2
        fence(G, 0.05, m - 0.8, 0.0, 1.45, z=0.12)
        fence(G, m + 0.8, G.W - 0.05, 0.0, 1.45, z=0.12)
        fence(G, m - 0.75, m + 0.75, 0.0, 1.55, z=0.12)
        for x in (m - 0.8, m + 0.8):
            G.box(IRON, x - 0.05, x + 0.05, 0, 1.75, 0.05, 0.05, "FKLRT")
        G.box("#2f4660", m - 0.55, m + 0.55, 0.85, 1.35, 0.06, -0.03, "FKLRT")
        G.text("GARDEN KITCHEN", m, 1.1, 0.08, 0.16, INK, 0.95)
        for x in (1.0, 2.2, 3.3, G.W - 3.3, G.W - 2.2, G.W - 1.0):
            G.cyl("#3a3d40", x, 1.0, -0.1, 0.4, 0.2, 0.25, 8)
            for k in range(3):
                G.blob(["#3f6a34", "#4f7a3a", "#5d8a42"][k], x + 0.1 * (k - 1), 1.0, 0.65 + 0.16 * k, 0.26)


def b128():         # cream south wing, charcoal front
    E, Y = 5.9, 4.91
    A, B, C = (-1579.1, 447.2), (-1573.8, 453.1), (-1582.2, 450.4)
    F, q = shell(R[128], A, B, Y, E, CREAM, D=8.5, rear=5.0)
    W = F.W
    at = [W * 0.27, W * 0.68]
    windows(F, CREAM, 0, W, 3.3, E, [row(3.8, 1.0, at, 1.25, 1, 2, arch="seg", rise=0.4, col="#8c8a84")])
    F.box("#26303a", W * 0.41, W * 0.54, 3.7, 5.2, 0.06)
    parapet(F, CREAM, E, 0.2, "#d8d0bc")
    C2 = "#3c4147"
    shop(F, 0, W, 3.4, C2, C2, [("w", 2.6, 1), ("w", 2.6, 1), ("d", 1.5)], "CURRY HOUSE", "#cfd2d4", show="table", trim="#4a5057", back="#7a6a54", lights=1)
    S = Frame(A, C, B, 4.85)
    if not K.FAR:
        S.arch_band("#ddd3bc", Op(S.W * 0.5, 2.0, 0.4, 2.0, "round"), 0.18, 0.05)
    S.box("#ddd3bc", 0, S.W, 3.6, 3.75, 0.06)


def _ornate(n, p, q, Y, col, D, xs=None):
    E = 9.9
    F, qd = shell(R[n], p, q, Y, E, STOCK, D=D, rear=5.2, R=None)
    W = F.W
    return F, W, E, qd


def b127():         # stock brick with heavy dark window cases, blue shop
    F, W, E, q = _ornate(127, (-1573.1, 453.8), (-1569.8, 458.7), 4.95, "#3c4045", 6.5)
    C = "#454a50"
    ops = []
    big, small = W * 0.33, W * 0.8            # wide window at the Star Hill side as seen
    rows = [row(4.45, 1.7, [big], 1.75, 2, 1), row(4.45, 1.7, [small], 0.8, 0, 1), row(7.5, 1.45, [big], 1.75, 2, 1), row(7.5, 1.45, [small], 0.8, 0, 1)]
    for o in windows(F, STOCK, 0, W, 3.45, E, rows, sill=None):
        ornate(F, o, C)
    F.box(SPL, (big + small) / 2 + 0.05 - 0.28, (big + small) / 2 + 0.05 + 0.28, 5.0, 5.75, 0.05)
    F.cornice(STOCKD, 0, W, E - 0.2, [(0.1, 0.1), (0.2, 0.12)])
    B = "#28348c"
    shop(F, 0, W, 3.6, B, B, [("w", 1.3, 0), ("d", 1.1), ("w", 1.8, 0), ("d", 0.85)], "", trim="#33409c", back="#b8a888")
    F.box("#141518", W * 0.24, W * 0.8, 2.95, 3.5, 0.32)
    F.text("NEWS & TOBACCO", W * 0.52, 3.22, 0.35, 0.22, INK, W * 0.5)


def b154():         # its twin with white cases, red shop
    F, W, E, q = _ornate(154, (-1569.8, 458.7), (-1567.8, 464.9), 4.98, WHITE, 6.0)
    rows = [row(4.45, 1.7, [W * 0.25, W * 0.72], 1.35, 1, 1), row(7.5, 1.45, [W * 0.25, W * 0.72], 1.35, 1, 1)]
    ops = windows(F, STOCK, 0, W, 3.45, E, rows, sill=None)
    for o in ops:
        ornate(F, o, WHITE)
        if o.z0 < 5 and not K.FAR:
            F.railing(o.x0 - 0.25, o.x1 + 0.25, o.z0 + 0.02, 0.32, 0.3, floor=False)
    F.cornice(STOCKD, 0, W, E - 0.2, [(0.1, 0.1), (0.2, 0.12)])
    RD = "#b01e26"
    shop(F, 0, W, 3.6, RD, RD, [("d", 1.0), ("w", 2.0, 0), ("w", 2.0, 0)], "GROCER", "#f2ece2", show="bottles", trim="#c02830", back="#c9b48a", size=0.4, fh=0.62, goods=["#8a3a3a", "#5a7a3a", "#d8b04a", "#3a5a6a"], con=RD)
    # the tall white flank facing the junction
    S = Frame((-1567.8, 464.9), (-1573.4, 468.6), (-1575, 465), 4.98)
    S.box(WREN, 0, S.W, -1.2, E, 0.04, 0, "FLRT", always=True)
    F.lantern(0.3, 4.6, 0.75)


def _dent(n, p, q, Y, D, m, k):
    E = 9.6
    F, qd = shell(R[n], p, q, Y, E, m, D=D, rear=5.4)
    W = F.W
    at = spread(k, W, m=W / k * 0.5)
    windows(F, m, 0, W, 3.35, E, [row(4.1, 1.95, at, 1.05, 1, 3, lint=SPL, splay=0.18), row(7.35, 1.2, at, 1.05, 1, 3)])
    F.box(SPL, 0, W, 6.95, 7.1, 0.07, 0, always=True)
    F.cornice(SPL, 0, W, E - 0.35, [(0.1, 0.12), (0.22, 0.14)])
    parapet(F, m, E, 0.4)
    return F, W, E


def b153():         # dentist: big arched windows either side of a blue door
    F, W, E = _dent(153, (-1567.2, 467.0), (-1564.7, 475.0), 5.3, 6.5, STOCK, 3)
    WH, B = "#edece6", "#2c4f9a"
    shop(F, 0, W, 3.5, WH, WH, [("a", 2.3, 2), ("d", 1.0), ("a", 2.3, 2), ("d", 0.85)], "DENTAL SURGERY", "#33568e", show="blind", trim=WHITE, bcol=B, dcol=B, back="#c4ccd0", size=0.34, lights=0)
    F.chimney(STOCK, W - 0.6, 3.5, E, E + 2.0, 0.8, 1.6, 4)


def b152():
    F, W, E = _dent(152, (-1564.7, 475.0), (-1563.2, 482.4), 5.62, 6.5, STOCKD, 3)
    G = "#1f4a5a"
    shop(F, 0, W, 3.5, G, "#a9c4dc", [("w", 1.6, 1), ("d", 1.0), ("w", 1.6, 1), ("w", 1.2, 1)], "BOARD & BEAN CAFE", "#24384c", show="table", trim="#2a5a6c", back="#8a7a64")
    F.chimney(STOCK, 0.7, 3.5, E, E + 1.8, 0.8, 1.6, 4)


def b513():         # the 1960s office block on the corner of Star Hill
    ring = R[513]
    Yb = 5.8
    podium_top = Yb + 4.2
    body("#e7e8e6", ring, Yb - 0.6, podium_top, cap=GREYROOF)
    front = [(-1565.4, 483.4), (-1565.2, 486.2), (-1566.0, 490.1), (-1567.8, 494.3), (-1571.7, 498.1), (-1581.4, 503.6)]
    inside = (-1575.0, 492.5)
    for i, (p, q) in enumerate(zip(front, front[1:])):
        G = Frame(p, q, inside, Yb)
        G.box("#1f2123", -0.02, G.W + 0.02, 3.25, 4.25, 0.35, 0, always=True)
        lo = max(0.0, (6.1 - Yb) if i > 2 else 0.2) + (0.55 if i == 4 else 0)
        G.rect(("rc_inside", "#8d999e"), 0, G.W, lo + 0.3, 3.25, -0.06)
        if not K.FAR:
            n = max(2, int(G.W / 0.55))
            for k in range(n + 1):
                x = G.W * k / n
                G.box("#e9eae8", max(0, x - 0.05), min(G.W, x + 0.05), lo - 0.4, 3.25, 0.16)
            G.box("#c9cbca", 0, G.W, lo - 0.5, lo + 0.32, 0.1)
    F0 = Frame(front[2], front[3], inside, Yb)
    F0.text("RIVER HOUSE", F0.W / 2, 3.75, 0.38, 0.4, "#c98a5a", 4.0)
    # the tower: a pale, even grid of glass and panels on the two street faces, a buff brick stair end
    T = [(-1567.4, 485.3), (-1572.3, 497.2), (-1580.6, 502.0), (-1587.4, 495.9), (-1580.9, 492.0)]
    top = Yb + 16.6
    body("se2_office", T, podium_top - 0.1, top, skip=[(T[0], T[1]), (T[1], T[2])], cap=GREYROOF)
    for (p, q, n) in ((T[0], T[1], 8), (T[1], T[2], 5)):
        G = Frame(p, q, (-1577.0, 493.5), Yb)
        z0, z1 = 4.2, 16.6
        a0, a1 = 0.0, G.W
        if n == 5:                                  # brick frame round three tall windows at the far end
            far0 = G.loc(T[2])[0] < 1
            e0, e1 = (0.0, 2.6) if far0 else (G.W - 2.6, G.W)
            a0, a1 = (2.6, G.W) if far0 else (0.0, G.W - 2.6)
            G.rect("#e4e5e1", e0, e1, z0, z1)
            for f in range(4):
                za = z0 + 0.45 + f * 3.0
                G.box("se2_office", e0 + 0.2, e1 - 0.2, za - 0.2, za + 2.5, 0.12, 0, "FLRTB", always=True)
                G.rect(("rc_glass", "#ffb060" if f == 1 else "#000000"), e0 + 0.45, e1 - 0.45, za, za + 2.3, -0.14)
                if not K.FAR:
                    G.rect("#7d8a92", e0 + 0.45, e1 - 0.45, za + 1.2, za + 2.3, -0.145)
                    for x in (e0 + 0.45, (e0 + e1) / 2, e1 - 0.45):
                        G.rect("#e6e8e8", x - 0.03, x + 0.03, za, za + 2.3, -0.16)
        G.rect("#c3c9ca", a0, a1, z0, z1)
        fl = (z1 - z0) / 4
        w = (a1 - a0) / n
        for f in range(4):
            a = z0 + f * fl
            if K.FAR:
                G.rect("#a9b6bc", a0 + 0.2, a1 - 0.2, a + fl * 0.5, a + fl - 0.1, -0.03)
                continue
            for k in range(n):
                xa, xb = a0 + w * k + 0.06, a0 + w * (k + 1) - 0.06
                # upper half glass with pale blinds, lower half grey-white panels: nearly one tone, as from the street
                pane = ("rc_inside", "#a9b8c0") if K.rng.random() < 0.18 else K.rng.choice(["#a3b1b8", "#b4bfc3", "#97a7b0", "#c3cacb"])
                G.rect(pane, xa, xb, a + fl * 0.5, a + fl - 0.06, -0.03)
                G.rect(K.rng.choice(["#b9bfbd", "#c4c9c6", "#adb4b2"]), xa, xb, a + 0.08, a + fl * 0.5 - 0.04, -0.03)
            for z in (a, a + fl * 0.5):
                G.box("#e4e6e4", a0, a1, z - 0.045, z + 0.045, 0.1)
        if not K.FAR:
            for k in range(2 * n + 1):
                x = a0 + w * k / 2
                t = 0.055 if k % 2 == 0 else 0.025
                G.box("#e4e6e4", max(a0, x - t), min(a1, x + t), z0, z1, 0.12, 0, "FLR")
        G.box("#dcdedd", -0.05, G.W + 0.05, z1 - 0.15, z1 + 0.5, 0.2, 0.15, "FKLRTB", always=True)
    F1 = Frame(T[0], T[1], (-1577.0, 493.5), Yb)    # plant room and aerials, wholly on the roof
    F1.box("#b9bcbc", 2.4, 5.4, 16.6, 18.4, -2.6, 5.6, "FKLRT", always=True)
    for x, h in ((3.0, 3.4), (3.8, 4.2), (4.8, 3.0)):
        F1.cyl("#8a8d8f", x, 4.2, 18.3, 18.3 + h, 0.05, n=5)
        F1.box("#c9cccc", x - 0.12, x + 0.12, 18.3 + h * 0.4, 18.3 + h * 0.8, -4.05, 4.35, "FKLRTB")


# ------------------------------------------------------------------ left side (north-east)

def b106():         # coffee house, corner of Blue Boar Lane
    E = 9.4
    F, q = shell(R[106], (-1678.0, 268.7), (-1675.4, 274.3), 6.62, E, CREAM, D=9.0, rear=5.2)
    W = F.W
    at = [W * 0.27, W * 0.72]
    windows(F, CREAM, 0, W, 3.3, E, [row(4.05, 1.75, at, 1.15), row(7.0, 1.55, at, 1.1)])
    parapet(F, CREAM, E, 0.35, "#d8cfb8")
    M = "#7a2638"
    shop(F, 0, W, 3.4, "#efe9dc", M, [("w", 1.8, 2), ("d", 0.95), ("w", 1.8, 2)], "COFFEE HOUSE", GILT, show="table", trim=WHITE, cornice=M, bcol=M, dcol=M, back="#8a6a4a", lights=2)
    F.chimney(STOCK, 0.6, 5.5, E, E + 1.9, 0.8, 1.6, 4)


def b93():
    E = 9.4
    F, q = shell(R[93], (-1675.4, 274.3), (-1672.8, 279.3), 6.61, E, STOCK, D=9.0, rear=5.2)
    W = F.W
    at = [W * 0.27, W * 0.72]
    windows(F, STOCK, 0, W, 3.3, E, [row(4.05, 1.75, at, 1.1, lint=SPL, splay=0.16), row(7.0, 1.5, at, 1.05, lint=SPL, splay=0.16)])
    parapet(F, STOCK, E, 0.35)
    M = "#7a2638"
    shop(F, 0, W, 3.4, M, M, [("w", 2.0, 1), ("w", 1.6, 1), ("d", 0.95)], "BAKERY", GILT, show="loaves", trim="#efe9dc", bcol=M, back="#c9a878", goods=["#c98a4a", "#d8a860", "#a86a34", "#e8dcc0"])
    awning(F, 0.3, W - 0.3, 3.32, 0.45, 0.42, ["#7a2638", "#efe9dc"], 0.16, 0.2)
    F.chimney(STOCK, W - 0.6, 5.5, E, E + 1.8, 0.8, 1.6, 4)


def b286():         # bright white front, bright blue shop
    E = 9.9
    F, q = shell(R[286], (-1672.8, 279.3), (-1670.2, 284.7), 6.58, E, REDB, D=11.0, rear=5.2)
    W = F.W
    at = [W * 0.3, W * 0.7]
    windows(F, WREN, 0, W, 3.25, E, [row(4.0, 1.6, at, 1.1, 1, 1, col="#4a4f55"), row(7.2, 1.5, at, 1.1, 1, 1, col="#4a4f55")])
    parapet(F, WREN, E, 0.4, "#e2e0d8")
    B = "#2a7cc0"
    shop(F, 0, W, 3.4, "#f0efea", B, [("d", 0.95), ("w", 3.4, 5)], "PROPERTY SHOP", INK, show="cards", trim=WHITE, cornice=B, dcol="#8f9498", back="#b8bcbc", fh=0.6)
    F.lantern(W * 0.86, 4.9, 0.85, 1.15)
    F.hanging(W * 0.52, 6.7, 0.4, 0.75, 0.75, "#3f9ac0", "", scroll=False)
    F.chimney(REDB, W - 0.55, 3.0, E - 1.5, E + 2.3, 1.0, 2.2, 4)


def b288():         # broad two-storey brick house under a hipped roof, and the low entrance range to Eastgate House
    E = 6.9
    A, B, C = (-1669.1, 284.2), (-1663.0, 295.7), (-1658.8, 303.9)
    ring = [A, B, (-1651.9, 290.1), (-1658.4, 278.5)]
    F, q = shell(ring, A, B, 6.36, E, REDB, D=11.8, rear=0, top=(MOSS, "hip", 5.0), over=0.0)
    W = F.W
    CR = "#e6dfcb"
    at = [W * 0.17, W * 0.5, W * 0.83]
    windows(F, REDB, 0, W, -1.0, E, [row(1.15, 1.5, [at[0], at[2]], 1.5, 3, 3, surround=WHITE), row(1.15, 1.5, [at[1]], 2.4, 5, 3, surround=WHITE),
                                      row(4.6, 1.45, [at[0], at[2]], 1.5, 3, 3, surround=WHITE), row(4.6, 1.45, [at[1]], 2.4, 5, 3, surround=WHITE)], reveal=WHITE)
    F.box(REDB, 0, W, 3.2, 3.34, 0.05)
    F.box(CR, W * 0.5 - 0.6, W * 0.5 + 0.6, 3.55, 3.95, 0.06)
    F.cornice(CR, 0, W, E - 0.3, [(0.12, 0.14), (0.3, 0.16), (0.42, 0.08)])
    F.quoins(REDW, 0, 0, E - 0.4, 1, 0.09, 0.95, 0.62, 0.42)
    F.quoins(REDW, W, 0, E - 0.4, -1, 0.09, 0.95, 0.62, 0.42)
    if not K.FAR:
        for x in (W * 0.09, W * 0.91):
            F.cyl("#ece8dc", x, -0.14, -0.4, E - 0.4, 0.075, n=6, cap=False)
            F.box("#ece8dc", x - 0.17, x + 0.17, E - 0.75, E - 0.35, 0.26)
    F.chimney(REDB, W * 0.12, 7.5, E + 0.6, E + 5.6, 1.4, 0.8, 3)
    # entrance range
    H, Y = 2.55, 6.22
    r2 = [B, C, (-1656.8, 302.7), (-1661.1, 294.6)]
    L = Frame(B, C, r2[2], Y)
    V = L.W
    body(REDB, r2, Y - 1.0, Y + H, skip=[(B, C)])
    m = V * 0.5
    dr = Op(m, 1.25, 0.03, 2.1)
    windows(L, REDB, 0, V, -1.0, H, [row(1.1, 0.95, [V * 0.17, V * 0.85], 1.3, 3, 2, surround=WHITE)], more=[dr], t=0.1, reveal=WHITE)
    L.door(dr, "#e9e7de", 0.1, 0.8, leaves=2)
    for sg in (-1, 1):                              # studded plank doors folded back against the wall
        x = m + sg * 1.12
        L.box("#1d1c1b", x - 0.46, x + 0.46, 0.05, 2.15, 0.07)
        if not K.FAR:
            for zz in (0.45, 0.9, 1.35, 1.8):
                L.box("#35322f", x - 0.43, x + 0.43, zz, zz + 0.05, 0.095, 0, "FTB")
            L.rect(("rc_glass", "#000000"), x - 0.17, x + 0.17, 1.45, 1.78, -0.1)
    q2 = [back(L, 0, 0), back(L, V, 0), back(L, V, 2.35), back(L, 0, 2.35)]
    roof(MOSS, REDB, q2, Y + H, 1.25, "x", 0.3)
    if not K.FAR:
        for x in (0.25, V - 0.25):
            L.cyl("#ece8dc", x, -0.1, -0.4, H, 0.06, n=6, cap=False)
    # the lantern on the corner of Eastgate House itself (its own model has none)
    H = Frame((-1660.2, 304.69), (-1653.5, 317.1), (-1645.0, 305.0), 5.35)
    H.lantern(0.45, 4.75, 0.5, 1.1)          # high and close to the wall: the street is mapped narrow here


def b299():         # broad red brick shop: two white oriels side by side, paired sashes, a shaped gable in a pierced parapet
    E = 9.6
    F, q = shell(R[299], (-1645.1, 328.0), (-1640.1, 335.6), 5.82, E, RED, D=10.0, rear=5.2, L=STOCKD, R=RED)
    W = F.W
    cs = (W * 0.27, W * 0.73)
    at = [c + s * 0.52 for c in cs for s in (-1, 1)]
    windows(F, RED, 0, W, 3.6, E, [row(7.15, 1.45, at, 0.86, 1, 1, sill=None)])
    for c in cs:                                    # stone post, sill and head round each pair
        F.box(BUFF, c - 0.08, c + 0.08, 7.15, 8.6, 0.06, 0, "FLR")
        F.box(BUFF, c - 1.12, c + 1.12, 7.0, 7.15, 0.12)
        F.box(BUFF, c - 1.05, c + 1.05, 8.6, 8.78, 0.07)
    for a, b in ((0, cs[0] - 1.05), (cs[0] + 1.05, cs[1] - 1.05), (cs[1] + 1.05, W)):
        F.box(BUFF, a, b, 7.95, 8.08, 0.05)
        F.box(BUFF, a, b, 6.75, 6.9, 0.07)
    for x in (0.0, W):                              # corner stones
        F.quoins(BUFF, x, 3.7, E, 1 if x == 0 else -1, 0.06, 0.72, 0.42, 0.4)
    if not K.FAR:                                   # carved panel between the pairs
        F.box(BUFF, W / 2 - 0.42, W / 2 + 0.42, 8.2, 8.7, 0.05)
        for x, r in ((W / 2 - 0.25, 0.13), (W / 2, 0.19), (W / 2 + 0.25, 0.13)):
            F.disc("#d8c69e", x, 8.45, r, r, 0.12, 10, 0.07)
    for c in cs:
        w, z, h, o = W * 0.385, 4.2, 2.2, 0.66
        oriel(F, c, w, z, h, o, WHITE, 5, 1, 0, lit=c < W / 2)
        a, b = c - w / 2, c + w / 2
        f = -o - 0.005
        F.f("#6f7274", [(a - 0.12, -o - 0.12, z + h + 0.14), (b + 0.12, -o - 0.12, z + h + 0.14), (b + 0.12, 0, z + h + 0.5), (a - 0.12, 0, z + h + 0.5)])
        F.f("#6f7274", [(a - 0.12, 0, z + h + 0.14), (a - 0.12, -o - 0.12, z + h + 0.14), (a - 0.12, 0, z + h + 0.5)])
        F.f("#6f7274", [(b + 0.12, -o - 0.12, z + h + 0.14), (b + 0.12, 0, z + h + 0.14), (b + 0.12, 0, z + h + 0.5)])
        if K.FAR:
            F.rect("#cfd1ce", a + 0.15, b - 0.15, z + 0.1, z + h * 0.66, f - 0.03)
            continue
        zt = z + h * 0.68                           # white curtains below, a band of small panes above
        for i in range(5):
            xa, xb = a + w * i / 5 + 0.05, a + w * (i + 1) / 5 - 0.05
            F.rect("#aeb6b9" if i % 2 else "#b9c0c2", xa, xb - 0.14, z + 0.04, zt, f)
            for k in range(1, 5):                  # folds of the curtains
                xx = xa + (xb - 0.14 - xa) * k / 5
                F.rect("#98a1a5", xx - 0.012, xx + 0.012, z + 0.04, zt, f - 0.004)
        for sg, x in ((-1, a), (1, b)):
            p = [(x + sg * 0.005, -0.08, z + 0.05), (x + sg * 0.005, -o + 0.08, z + 0.05), (x + sg * 0.005, -o + 0.08, zt), (x + sg * 0.005, -0.08, zt)]
            F.f("#aeb6b9", p if sg < 0 else p[::-1])
            F.beam(WHITE, (x, 0, zt), (x, -o, zt), 0.06)
        F.box(WHITE, a, b, zt - 0.04, zt + 0.04, o + 0.03, -o, "FTB")
        for i in range(1, 15):
            x = a + w * i / 15
            F.rect(WHITE, x - 0.013, x + 0.013, zt, z + h, -o - 0.012)
        zz = (zt + z + h) / 2
        F.rect(WHITE, a, b, zz - 0.013, zz + 0.013, -o - 0.012)
        n = 8                                       # row of small blocks under the sill
        for i in range(n):
            x = a + 0.12 + (w - 0.24) * i / (n - 1)
            F.box(WHITE, x - 0.05, x + 0.05, z - 0.34, z - 0.16, o - 0.05)
        F.box(WHITE, a + 0.05, b - 0.05, z - 0.42, z - 0.34, o * 0.6)
    # brick cornice, pierced stone parapet, corner piers with balls, and the shaped gable
    F.box(REDB, 0, W, E - 0.42, E - 0.26, 0.1)
    F.box(BUFF, 0, W, E - 0.26, E - 0.1, 0.2, 0, always=True)
    F.box(REDB, 0, W, E - 0.1, E + 0.08, 0.12, 0.28, "FKLRT", always=True)
    g0, g1 = W * 0.27, W * 0.73
    for a, b in ((0.5, g0), (g1, W - 0.5)):
        if K.FAR:
            F.box(BUFF, a, b, E + 0.08, E + 0.8, 0.02, 0.2, "FKT", always=True)
            continue
        F.box(BUFF, a, b, E + 0.08, E + 0.22, 0.06, 0.24, "FKT")
        F.box(BUFF, a, b, E + 0.68, E + 0.82, 0.08, 0.26, "FKTB")
        n = max(3, int((b - a) / 0.27))
        for i in range(n):
            x = a + (i + 0.5) * (b - a) / n
            F.box("#cbb88f", x - 0.065, x + 0.065, E + 0.22, E + 0.68, 0.0, 0.16, "FKLR")
    for x in (0.25, W - 0.25):
        F.box(RED, x - 0.25, x + 0.25, E, E + 0.95, 0.06, 0.4, "FKLRT", always=True)
        F.box(BUFF, x - 0.31, x + 0.31, E + 0.95, E + 1.08, 0.12, 0.46, "FKLRTB")
        F.cyl(BUFF, x, 0.17, E + 1.08, E + 1.3, 0.09, 0.15, 8)
        F.cyl(BUFF, x, 0.17, E + 1.3, E + 1.48, 0.15, 0.04, 8)
    half = [(0.0, 0.95), (0.22, 0.95), (0.24, 1.18), (0.42, 1.24), (0.58, 1.42), (0.68, 1.75), (0.76, 2.1), (0.86, 2.3)]
    gw = W / 2 - g0
    prof = [(g0 + t * gw, E + z) for t, z in half]
    crest(F, RED, prof + [(W / 2, E + 2.75)] + [(W - x, z) for x, z in prof[::-1]], E + 0.08, BUFF)
    if not K.FAR:
        F.box(BUFF, W / 2 - 0.55, W / 2 + 0.55, E + 0.75, E + 1.6, 0.08)
        F.box("#d8c69e", W / 2 - 0.42, W / 2 + 0.42, E + 0.86, E + 1.49, 0.1)
        F.disc(BUFF, W / 2, E + 1.18, 0.24, 0.28, 0.16, 12, 0.08)
        F.box(BUFF, W / 2 - 0.13, W / 2 + 0.13, E + 2.62, E + 3.05, 0.1, 0.3, "FKLRT")
        F.pipe(0.12, 3.9, E - 0.5)
    B = "#1f4fb4"
    shop(F, 0, W, 3.75, B, B, [("w", 2.2, 3), ("o", 1.4), ("w", 3.6, 5)], "CHARITY SHOP", INK, show="clothes", trim="#2a5cc4", back="#c8b8a4", fh=0.72, size=0.4, lights=1, con=B, goods=["#a83a4a", "#e8e0d4", "#3a5a8a", "#d8b04a"])


def b298():         # narrow Victorian front with a stepped gable
    E = 8.4
    F, q = shell(R[298], (-1640.1, 335.6), (-1636.3, 341.3), 5.68, E, RED, D=8.0, rear=5.4, top=None)
    W = F.W
    big = [W * 0.29, W * 0.71]
    top2 = [W * 0.37, W * 0.63]
    windows(F, RED, 0, W, 3.35, E, [row(4.15, 1.65, big, 1.95, 2, 2, arch="seg", rise=0.42, head=RUB, hw=0.34), row(7.0, 1.4, top2, 0.85, 1, 1, lint=REDB, key=True)])
    if not K.FAR:
        for x in big:
            F.arch_band(REDB, Op(x, 2.63, 5.72, 0.08, "seg", 0.62), 0.12, 0.16, foot=False)
            F.box(BUFF, x - 0.14, x + 0.14, 6.22, 6.8, 0.2)
            for s in (-1, 1):
                F.box(BUFF, x + s * 1.22 - 0.16, x + s * 1.22 + 0.16, 5.62, 5.8, 0.14)
    F.dentils(REDB, 0, W, 6.72, 0.09, 0.16, 0.16, 0.32)
    F.box(REDB, 0, W, 6.88, 6.98, 0.12)
    prof = [(0, E), (W * 0.18, E), (W * 0.18, E + 0.5), (W * 0.3, E + 0.5), (W * 0.42, E + 1.35), (W * 0.42, E + 1.6), (W * 0.58, E + 1.6), (W * 0.58, E + 1.35), (W * 0.7, E + 0.5), (W * 0.82, E + 0.5), (W * 0.82, E), (W, E)]
    crest(F, RED, prof[1:-1], E, "#b9a88c")
    roof(TILE, RED, q, F.y0 + E - 0.4, 1.7, "x", 0.0)
    body(RED, q, F.y0 + E - 0.02, F.y0 + E + 0.01, cap=GREYROOF)
    shop(F, 0, W, 3.5, "#eeece2", "#eeece2", [("o", 1.1), ("w", 1.9, 0), ("d", 1.0), ("w", 1.3, 0)], "STEAK & RIBS", "#3a342e", show="table", trim="#e4dfc8", back="#b8a67e", size=0.3, fh=0.62)
    F.lantern(0.35, 4.75, 0.75)


def crest(F, mat, pts, z0, cope, t=0.28):
    """A shaped wall head: pts (x, z) left to right over the base line z0."""
    base = [(pts[0][0], z0)] + pts + [(pts[-1][0], z0)]
    cx = (pts[0][0] + pts[-1][0]) / 2
    for a, b in zip(pts, pts[1:]):                  # strips keep the outline simple for any shape
        if b[0] - a[0] > 1e-4:
            F.f(mat, [(a[0], 0, z0), (b[0], 0, z0), (b[0], 0, b[1]), (a[0], 0, a[1])])
            F.f(mat, [(b[0], t, z0), (a[0], t, z0), (a[0], t, a[1]), (b[0], t, b[1])])
        F.f(cope, [(a[0], -0.06, a[1]), (b[0], -0.06, b[1]), (b[0], t + 0.06, b[1]), (a[0], t + 0.06, a[1])])
        if not K.FAR:
            F.f(cope, [(a[0], -0.06, a[1] - 0.12), (b[0], -0.06, b[1] - 0.12), (b[0], -0.06, b[1]), (a[0], -0.06, a[1])] if b[0] - a[0] > 1e-4 else
                [(a[0] - 0.05, -0.06, min(a[1], b[1])), (a[0] + 0.05, -0.06, min(a[1], b[1])), (a[0] + 0.05, -0.06, max(a[1], b[1])), (a[0] - 0.05, -0.06, max(a[1], b[1]))])


def _curve(W, h0, h1):
    """The pottery-shop parapet: shoulders, scoops and a round middle."""
    p = [(0, h0 + 0.25), (W * 0.08, h0 + 0.25)]
    for i in range(1, 6):
        t = i / 5
        p.append((W * (0.08 + 0.2 * t), h0 + 0.25 - 0.22 * math.sin(math.pi * t) + 0.25 * t))
    n = 8
    for i in range(n + 1):
        t = math.pi * i / n
        p.append((W * 0.5 - W * 0.18 * math.cos(t), h0 + 0.5 + (h1 - 0.5) * math.sin(t) ** 0.6))
    for i in range(5):
        t = 1 - i / 5
        p.append((W * (1 - 0.08 - 0.2 * t), h0 + 0.25 - 0.22 * math.sin(math.pi * t) + 0.25 * t))
    p += [(W * 0.92, h0 + 0.25), (W, h0 + 0.25)]
    return p


def _pottery(n, p, q, Y, h1, E=4.35):
    F, qd = shell(R[n], p, q, Y, E, STOCK, D=5.0, rear=E - 0.2, top=None)
    W = F.W
    F.wall(GLZ, 0, W, 3.2, E)
    crest(F, GLZ, _curve(W, E, h1), E, "#c2b48c")
    if not K.FAR:
        F.f("#c2b48c", [(W / 2, -0.03, E + 0.05), (W / 2 + 0.17, -0.03, E + 0.36), (W / 2, -0.03, E + 0.67), (W / 2 - 0.17, -0.03, E + 0.36)])
    return F, W


def b297():
    F, W = _pottery(297, (-1636.3, 341.3), (-1634.2, 344.7), 5.58, 1.35)
    V = "#6a4a94"
    shop(F, 0, W, 3.4, V, "#eceaf0", [("a", 1.1, 0), ("e", 0.9), ("a", 1.1, 0)], "LADIES' WEAR", V, show="clothes", trim="#7a5aa4", back="#c4b8cc", con=V)


def b296():
    F, W = _pottery(296, (-1634.2, 344.7), (-1631.9, 348.0), 5.5, 1.6, 4.5)
    B = "#93acc8"
    shop(F, 0, W, 3.4, B, "#a4bad2", [("w", 2.4, 0), ("d", 0.9)], "", trim="#a9bfd6", back="#6a7a4a", show="flowers", goods=["#d8843a", "#c0404a", "#e0b84a", "#5d8a42", "#b05aa0"])
    awning(F, 0.05, W - 0.05, 3.0, 0.9, 0.45, ["#2f7a54", "#f0efe8"], 0.24, 0.17)
    if not K.FAR:                                   # tiers of flowers under the window, close to the wall
        for lvl in range(3):
            z, y = 0.25 + lvl * 0.28, -0.62 + lvl * 0.2
            F.box("#4a3a2a", 0.4, W * 0.68, z - 0.2, z, -y + 0.12, y + 0.12, "FLRT")
            for i in range(11):
                F.blob(K.rng.choice(["#d8564a", "#e0b04a", "#c05a9a", "#e8e2d8", "#4f7a3a", "#5d8a42"]), 0.5 + i * (W * 0.66 - 0.5) / 11, y, z + 0.1, 0.11)


def _key(F, W, E, first, second):
    """The yellow range: sashes under curved brick heads with tall stone keystones. first, second: (x, width) for each floor."""
    r = [row(4.2, 1.8, [x], w, 2 if w > 1 else 1, 1, arch="seg", rise=0.17, head=STOCKD, hw=0.27) for x, w in first]
    r += [row(7.35, 1.5, [x], w, 2 if w > 1 else 1, 1, arch="seg", rise=0.15, head=STOCKD, hw=0.24) for x, w in second]
    ops = windows(F, GOLDB, 0, W, 3.4, E, r)
    if not K.FAR:
        for o in ops:
            t = o.top
            F.box(BUFF, o.cx - 0.11, o.cx + 0.11, t - 0.04, t + 0.42, 0.13)
            F.box(BUFF, o.cx - 0.24, o.cx + 0.24, t + 0.36, t + 0.48, 0.17)
            for s in (-1, 1):
                x = o.cx + s * (o.w / 2 + 0.16)
                F.box(BUFF, x - 0.13, x + 0.13, o.z1 - 0.05, o.z1 + 0.1, 0.1)
    F.box(BUFF, 0, W, 6.85, 7.0, 0.08, 0, always=True)
    F.box(BUFF, 0, W, 3.95, 4.06, 0.05)
    F.cornice(BUFF, 0, W, E - 0.35, [(0.12, 0.16), (0.3, 0.16)])
    F.dentils(BUFF, 0, W, E - 0.5, 0.14, 0.15, 0.14, 0.4)


def b295():
    E = 9.9
    F, q = shell(R[295], (-1631.9, 348.0), (-1628.9, 352.7), 5.42, E, GOLDB, D=8.0, rear=5.6, L=STOCK)
    W = F.W
    xs = [(W * 0.17, 0.8), (W * 0.5, 1.4), (W * 0.83, 0.8)]          # narrow, wide, narrow
    _key(F, W, E, xs, [(x, w * 0.94) for x, w in xs])
    parapet(F, GOLDB, E, 0.45, "#c2b48c")
    dormer(F, W * 0.6, 0.4, E + 0.3, 2.0, 1.75, nx=3, nz=1, depth=2.4)
    WH = "#efeee8"
    shop(F, 0, W, 3.55, WH, "#dfe4e6", [("d", 0.85), ("o", 0.9), ("w", 2.6, 1)], "FIREPLACES", "#4a90b8", trim=WHITE, back="#8a8a84", bcol="#1d1d1e", dcol=WH, goods=["#3a3a3a", "#d8d4c8", "#6a5a4a"])


def b294():
    E = 9.9
    F, q = shell(R[294], (-1628.9, 352.7), (-1623.8, 360.5), 5.3, E, GOLDB, D=9.0, rear=6.4, xs=(0.0, 9.32))
    W = F.W
    x, gw = W * 0.25, 1.95
    _key(F, W, E, [(W * 0.64, 1.0), (W * 0.86, 1.0)], [(W * 0.14, 0.95), (W * 0.36, 0.95), (W * 0.64, 0.95), (W * 0.86, 0.95)])
    parapet(F, GOLDB, E, 0.45, "#c2b48c", 0, x - gw)
    parapet(F, GOLDB, E, 0.45, "#c2b48c", x + gw, W)
    # pointed brick gable over the oriel bay, with a round-headed window
    rise, z = 2.35, E
    o = Op(x, 1.0, z + 0.35, 0.55, "round")
    F.box(GOLDB, x - gw, x + gw, z, z + 0.3, 0.0, 0.28, "FK", always=True)
    F.f(GOLDB, [(x - gw, 0, z + 0.3), (x + gw, 0, z + 0.3), (x, 0, z + 0.3 + rise)])
    F.f(GOLDB, [(x + gw, 0.28, z + 0.3), (x - gw, 0.28, z + 0.3), (x, 0.28, z + 0.3 + rise)])
    F.pane(("rc_glass", "#000000"), o, -0.02)
    if not K.FAR:
        F.frame(o, WHITE, -0.02, 0.07, 0.05)
        F.bars(o, WHITE, -0.02, 1, 0)
        F.rect(WHITE, o.x0, o.x1, o.z1 - 0.03, o.z1 + 0.03, -0.06)
        F.arch_band(BUFF, o, 0.17, 0.08, foot=False)
        F.box(BUFF, x - 0.09, x + 0.09, o.top - 0.02, o.top + 0.34, 0.13)
        F.box(BUFF, o.x0 - 0.14, o.x1 + 0.14, o.z0 - 0.1, o.z0, 0.12)
    for s in (-1, 1):                               # stone coping and the roof running back
        F.beam(BUFF, (x + s * (gw + 0.1), 0.1, z + 0.28), (x, 0.1, z + 0.36 + rise), 0.16, 0.44, always=True)
        p = [(x + s * gw, 0.2, z + 0.25), (x, 0.2, z + 0.25 + rise), (x, 4.2, z + 0.25 + rise), (x + s * gw, 4.2, z + 0.25)]
        F.f(SLATE, p if s > 0 else p[::-1])
    F.f(GOLDB, [(x + gw, 4.2, z), (x - gw, 4.2, z), (x, 4.2, z + 0.2 + rise)])
    F.box(BUFF, x - 0.12, x + 0.12, z + 0.3 + rise, z + 0.62 + rise, 0.1, 0.3, "FKLRT")
    dormer(F, W * 0.75, 0.4, E + 0.3, 2.1, 1.75, nx=3, nz=1, depth=2.4)
    if not K.FAR:
        F.pipe(W * 0.5, 3.9, E - 0.4)
    # white oriel: slanted sides with coloured top lights, a half-round light in the middle, on a dark curved foot
    w = 2.5
    canted(F, x, w, 4.2, 2.15, 0.8, 0.62, "#f1f0ea", (1, 3, 1), 0.36, fan=True, tint=("#5a8a5a", "#a86a4a", "#4f7f8a", "#c9a04a"), curtain="#a9b1b4", lit=True, head=0.16, foot=0.16)
    c1 = [(x - w / 2, 0), (x - w / 2 + 0.62, -0.8), (x + w / 2 - 0.62, -0.8), (x + w / 2, 0)]
    c0 = [(x - w / 2 + 0.35, 0), (x - w / 2 + 0.85, -0.3), (x + w / 2 - 0.85, -0.3), (x + w / 2 - 0.35, 0)]
    for i in range(3):
        F.f("#2f4a3a", [(*c0[i], 3.6), (*c0[i + 1], 3.6), (*c1[i + 1], 4.04), (*c1[i], 4.04)])
        r = lambda p, k, zz: (x + (p[0] - x) * k, p[1] * k, zz)
        F.f("#8a8d8e", [r(c1[i], 1.06, 6.51), r(c1[i + 1], 1.06, 6.51), r(c1[i + 1], 0.5, 6.78), r(c1[i], 0.5, 6.78)])
    F.f("#8a8d8e", [r(p, 0.5, 6.78) for p in c1])
    G = "#3d8a58"
    c = W * 0.12
    shop(F, 0, c, 3.55, "#1d1e1f", "#1d1e1f", [("d", 0.85)], "", trim="#2a2c2d")
    shop(F, c, W, 3.55, "#b8bdbd", G, [("w", 1.5, 1), ("w", 1.5, 1), ("w", 1.5, 1), ("d", 1.0)], "FAMILY BUTCHER", INK, show="meat", trim="#c9cdcd", cornice=G, back="#c0b4a8", fh=0.85, size=0.4, goods=["#b04a42", "#d8a08a", "#a83a34"])


def b293():         # yellow stock brick, white stone windows, a recess with three faces in the middle
    E, Y = 7.4, 5.24
    A, B = (-1624.2, 360.7), (-1615.6, 373.8)
    dp, sl = 1.15, 0.95                             # depth of the recess and run of its slanted sides
    F, q = shell(R[293], A, B, Y, E, GOLDB, D=9.0, rear=5.6, xs=(0.0, 14.5), roof0=dp + 0.3)
    W = F.W
    WC = "#e9e4d6"
    xa, xb = W * 0.36, W * 0.64
    f1 = dp + 0.3
    F.f(GREYROOF, [(0, 0, E), (xa, 0, E), (xa + sl, dp, E), (xa + sl, f1, E), (0, f1, E)])
    F.f(GREYROOF, [(xb, 0, E), (W, 0, E), (W, f1, E), (xb - sl, f1, E), (xb - sl, dp, E)])
    F.f(GREYROOF, [(xa + sl, dp, E), (xb - sl, dp, E), (xb - sl, f1, E), (xa + sl, f1, E)])
    def lights(G, c, n, w):
        """n tall lights in a white frame with a heavy head and sill."""
        t = n * w + (n + 1) * 0.2
        for z0, z1, o in ((3.94, 4.12, 0.15), (6.05, 6.32, 0.1), (6.32, 6.42, 0.2)):
            G.box(WC, c - t / 2 - 0.08, c + t / 2 + 0.08, z0, z1, o, 0, always=True)
        for i in range(n + 1):
            x = c - t / 2 + 0.1 + i * (w + 0.2)
            G.box(WC, x - 0.1, x + 0.1, 4.12, 6.05, 0.1, 0, "FLR")
        return [row(4.12, 1.93, [c - t / 2 + 0.2 + w / 2 + i * (w + 0.2) for i in range(n)], w, 0, 1, sill=None)]
    for a, b in ((0, xa), (xb, W)):
        windows(F, GOLDB, a, b, 3.4, E, lights(F, (a + b) / 2, 3, 0.85))
        F.box(BUFF, a, b, E - 0.25, E, 0.12, 0, always=True)
        parapet(F, GOLDB, E, 0.4, "#c2b48c", a, b)
    P = lambda x, y: (F.game(x, y, 0)[0], F.game(x, y, 0)[2])
    for p, r, n, w in ((P(xa, 0), P(xa + sl, dp), 1, 0.8), (P(xa + sl, dp), P(xb - sl, dp), 2, 0.85), (P(xb - sl, dp), P(xb, 0), 1, 0.8)):
        S = Frame(p, r, P(W / 2, 6), Y)
        windows(S, GOLDB, 0, S.W, 3.4, E, lights(S, S.W / 2, n, w))
        S.box(BUFF, 0, S.W, E - 0.25, E, 0.1, 0, always=True)
        parapet(S, GOLDB, E, 0.4, "#c2b48c")
    F.f("#3a3c3e", [(xa, 0, 3.52), (xb, 0, 3.52), (xb - sl, dp, 3.52), (xa + sl, dp, 3.52)])
    for x in (W * 0.1, W * 0.88):
        dormer(F, x, 0.55, E + 0.2, 1.5, 1.6, nx=2, nz=1, depth=2.6)
    C = "#37393c"
    s = [0, W * 0.36, W * 0.56, W]
    shop(F, s[0], s[1], 3.55, "#e6e6e2", C, [("w", 3.0, 3), ("o", 1.2)], "LETTING AGENTS", INK, show="cards", trim="#f0efea", wcol="#3a3c3f", back="#a8a8a2", fh=0.8, size=0.26)
    shop(F, s[1], s[2], 3.55, "#5c6265", "#a9adae", [("w", 0.7, 0), ("d", 1.3), ("w", 0.7, 0)], "MENSWEAR", "#f2f2ee", show="clothes", trim="#6d7376", back="#6a6258", fh=0.8, size=0.26, dcol="#5a6063", goods=["#3a4658", "#6a3040", "#8a7a5a", "#2f3a34"])
    shop(F, s[2], s[3], 3.55, "#46484b", C, [("d", 1.0), ("w", 2.4, 2), ("w", 2.4, 2)], "MARLOW'S COFFEE", "#d08a5a", show="table", trim="#6e5a44", back="#8a6a4a", fh=0.8, size=0.3)
    for a, b in ((s[2] + 0.2, s[2] + 3.4), (s[2] + 3.6, W - 0.15)):
        awning(F, a, b, 2.62, 1.0, 0.55, ["#26282b", "#e8e6e0"], 0.2, 0.53)
    F.hanging(W * 0.67, 6.6, 0.3, 0.75, 0.6, "#2a2623", "", scroll=False)


def lion(F, x, z, s=0.4, col="#c9973a", out=0.16):
    """A small gilt walking lion, one forepaw raised, tail curled over its back: a cut-out standing off the fascia."""
    if K.FAR:
        return
    p = [(-1.2, 0.42), (-1.16, 0.24), (-0.98, 0.17), (-0.84, 0.16), (-0.8, -0.02), (-1.0, -0.02), (-1.2, 0.1), (-1.34, 0.08), (-1.36, -0.08), (-1.2, -0.14), (-1.02, -0.24), (-0.72, -0.27),
         (-0.7, -0.52), (-0.8, -0.7), (-0.98, -0.76), (-0.98, -0.88), (-0.6, -0.88), (-0.5, -0.66), (-0.4, -0.3), (-0.02, -0.2), (0.28, -0.24), (0.3, -0.46), (0.16, -0.68), (0.0, -0.76), (0.0, -0.88),
         (0.36, -0.88), (0.5, -0.66), (0.58, -0.4), (0.74, -0.5), (0.84, -0.66), (0.7, -0.76), (0.7, -0.88), (1.06, -0.88), (1.1, -0.62), (1.04, -0.36), (1.1, -0.08), (1.02, 0.16), (0.84, 0.27),
         (0.36, 0.22), (0.02, 0.3), (-0.14, 0.52), (-0.18, 0.76), (-0.36, 0.94), (-0.6, 1.0), (-0.82, 0.92), (-0.96, 0.74), (-1.06, 0.6)]
    q = [(x + a * s, z + b * s) for a, b in p]
    F.f(col, [(a, -out, b) for a, b in q])
    for (a, b), (c, d) in zip(q, q[1:] + q[:1]):
        F.f("#8f6a24", [(a, -0.1, b), (c, -0.1, d), (c, -out, d), (a, -out, b)][::-1])
    up = lambda a, b, r, c: F.disc(c, x + a * s, z + b * s, r * s, r * s * 0.9, out + 0.035, 9, 0.035)
    for a, b, r in ((-0.42, 0.42, 0.36), (0.78, -0.02, 0.27), (-0.6, -0.02, 0.2)):       # mane, haunch, shoulder in relief
        up(a, b, r, "#d9ab4c")
    up(-0.8, 0.56, 0.25, "#e2b65a")
    for k in range(9):                              # tufts round the mane
        t = 0.9 + k * 0.52
        up(-0.5 + 0.44 * math.cos(t), 0.46 + 0.46 * math.sin(t), 0.12, "#b9862e")
    up(-0.86, 0.62, 0.045, "#2a2014")
    t = [(1.0, 0.1), (1.24, 0.2), (1.36, 0.46), (1.24, 0.72), (1.02, 0.78), (0.96, 0.98), (1.12, 1.14), (1.36, 1.1)]
    for a, b in zip(t, t[1:]):
        F.beam(col, (x + a[0] * s, -out + 0.02, z + a[1] * s), (x + b[0] * s, -out + 0.02, z + b[1] * s), 0.13 * s, 0.05)
    up(1.42, 1.08, 0.13, col)


def b290():         # The Golden Lion, first of its three fronts: white
    E = 9.2
    F, q = shell(R[290], (-1615.6, 373.8), (-1611.8, 379.8), 5.12, E, WREN, D=8.0, rear=5.0)
    W = F.W
    at = [W * 0.2, W * 0.5, W * 0.8]
    windows(F, WREN, 0, W, 3.4, E, [row(4.4, 1.65, at, 1.05), row(7.1, 1.35, at, 1.0)])
    F.box(BLACK, 0, W, E - 0.1, E + 0.05, 0.12, 0, always=True)
    parapet(F, WREN, E, 0.3, "#d6d3c8")
    shop(F, 0, W, 3.55, BLACK, BLACK, [("w", 2.2, 2), ("d", 1.0), ("w", 2.2, 2)], "ALES & SPIRITS", GILT, show="table", back="#8a5a34", size=0.34, trim="#2a2c2e", fh=0.6)
    F.hanging(W - 0.45, 5.9, 0.35, 1.0, 1.1, "#191a1c", "GOLDEN LION", GILT, 0.13, GILT,
              art=[("#c9973a", 0.3, 0.26, 0.08, 7)])


def b291():         # its red brick middle
    E = 9.2
    F, q = shell(R[291], (-1611.8, 379.8), (-1607.1, 387.1), 5.08, E, RED, D=8.5, rear=5.0)
    W = F.W
    at = spread(4, W, m=1.4)
    windows(F, RED, 0, W, 4.0, E, [row(4.35, 1.75, at, 1.1), row(7.05, 1.45, at, 1.1)])
    parapet(F, RED, E, 0.4)
    CR = "#d9cfa8"
    z = F.cornice(CR, 0, W, 3.55, [(0.14, 0.1), (0.26, 0.1), (0.42, 0.1), (0.34, 0.12)])
    F.dentils(CR, 0, W, 3.62, 0.36, 0.12, 0.16, 0.5)
    F.box(BLACK, 0, W, 2.8, 3.55, 0.1, 0, always=True)
    F.text("THE GOLDEN LION", W * 0.56, 3.18, 0.13, 0.46, GILT, W * 0.62)
    lion(F, W * 0.1, 3.16, 0.37)
    # white ground floor with black pilasters; tiled entrance on the left
    e = Op(W * 0.2, 2.6, 0.02, 2.55)
    w1, w2 = Op(W * 0.56, 1.25, 0.95, 1.6), Op(W * 0.87, 1.25, 0.95, 1.6)
    F.wall(WREN, 0, W, -0.9, 2.85, [e, w1, w2], t=0.14)
    if not K.FAR:
        for o in (w1, w2):
            display(F, o, 0.14, "#7a4a2a", None, "table")
            F.frame(o, BLACK, 0.14, 0.09)
            F.bars(o, BLACK, 0.14, 1, 0, 0.05)
        y1 = 1.4
        F.f("#e2dfd4", [(e.x0, 0.14, e.z0), (e.x0, y1, e.z0), (e.x0, y1, e.z1), (e.x0, 0.14, e.z1)])
        F.f("#e2dfd4", [(e.x1, y1, e.z0), (e.x1, 0.14, e.z0), (e.x1, 0.14, e.z1), (e.x1, y1, e.z1)])
        F.f("#b8b4a8", [(e.x0, 0.14, e.z1), (e.x0, y1, e.z1), (e.x1, y1, e.z1), (e.x1, 0.14, e.z1)])
        n = 7
        for i in range(n):                          # small tiles on the lobby floor
            for j in range(4):
                xa, xb = e.x0 + e.w * i / n, e.x0 + e.w * (i + 1) / n
                ya, yb = y1 * j / 4, y1 * (j + 1) / 4
                F.f("#d9d2bd" if (i + j) % 2 else "#8a6a50", [(xa, ya, 0.03), (xb, ya, 0.03), (xb, yb, 0.03), (xa, yb, 0.03)])
        F.door(Op(e.cx, e.w - 0.02, 0.04, e.h - 0.02), "#3a3c40", y1 - 0.01, 0.7, leaves=2)
        F.box("#17181a", W * 0.715 - 0.33, W * 0.715 + 0.33, 1.0, 2.4, 0.05)
        F.box(GILT, W * 0.715 - 0.26, W * 0.715 + 0.26, 2.1, 2.14, 0.06)
        F.text("FOOD\nALL DAY", W * 0.715, 1.7, 0.07, 0.13, GILT, 0.5)
    for x in (0.18, W * 0.39, W * 0.985):
        F.box(BLACK, x - 0.17, x + 0.12, -0.9, 2.85, 0.1, 0, "FLR")
    F.box(BLACK, 0, W, -0.9, 0.3, 0.05, 0, "FT") if K.FAR else [F.box(BLACK, a, b, -0.9, 0.3, 0.05, 0, "FLRT") for a, b in ((e.x1, W),)]
    F.lantern(W * 0.5, 4.9, 0.7) if False else None


def b292():         # and its white end with the tiled attic
    E = 6.7
    F, q = shell(R[292], (-1607.1, 387.1), (-1604.1, 391.6), 5.0, E, WREN, D=7.5, rear=4.8, top=(TILE, "x", 3.0), over=0.05)
    W = F.W
    at = [W * 0.27, W * 0.75]
    windows(F, WREN, 0, W, 3.4, E, [row(4.05, 1.9, at, 1.1, 1, 1, arch="seg", rise=0.22)])
    if not K.FAR:
        bar(F, W * 0.51, 3.5, W * 0.51, E, 0.16)
        for x in (0.25, W * 0.51, W - 0.25):
            F.beam(IRON, (x - 0.28, -0.04, 5.2), (x + 0.28, -0.04, 5.2), 0.045)
            for s in (-1, 1):
                F.beam(IRON, (x + s * 0.28, -0.04, 5.08), (x + s * 0.28, -0.04, 5.32), 0.045)
    F.box(BLACK, -0.05, W + 0.05, E - 0.25, E + 0.06, 0.34, 0.05, always=True)
    for x in (W * 0.27, W * 0.73):
        dormer(F, x, 0.7, E + 0.45, 1.25, 1.2, roofm=TILE, kind="gable", cheek="#e8e5dc")
    shop(F, 0, W, 3.5, BLACK, BLACK, [("w", 2.4, 2), ("d", 0.9), ("w", 1.2, 0)], "FREE HOUSE   HOTEL", GILT, show="table", back="#8a5a34", size=0.34, trim="#ecebe4", fh=0.6, bcol=BLACK, cornice=BLACK)
    F.lantern(W * 0.93, 4.95, 0.7)


def b300():         # brown weatherboard on the corner of Almon Place
    E, Y = 8.5, 4.82
    A, B, C = (-1604.1, 391.6), (-1595.6, 404.7), (-1577.4, 392.6)
    q0 = [A, B, C, (-1588.0, 379.8)]
    F = Frame(A, B, C, Y)
    S = Frame(B, C, A, Y)
    left, right = (A, B) if F.loc(A)[0] < 1 else (B, A)
    LO, DF = 6.0, 5.0                               # wall height behind, depth of the full-height front block
    mix = lambda a, b, t: (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
    M1, M2 = mix(B, C, DF / math.dist(B, C)), mix(A, q0[3], DF / math.dist(A, q0[3]))
    body(BB, [A, B, M1, M2], Y - 1.5, Y + E, skip=[(A, B), (B, M1)])
    body(BB, [M2, M1, C, q0[3]], Y - 1.5, Y + LO, skip=[(M1, M2), (M1, C)])
    face(BB, [wpt(*M1, Y + LO), wpt(*M2, Y + LO), wpt(*M2, Y + E), wpt(*M1, Y + E)])
    fq = [left, right, M1 if right == B else M2, M2 if right == B else M1]
    roof(TILE, BB, fq, Y + E, 2.6, "hip", 0.0)
    m1, m2 = mix(M1, M2, 0.5), mix(C, q0[3], 0.5)
    P = lambda p, h: wpt(p[0], p[1], Y + h)
    for a, b in ((M1, C), (q0[3], M2)):
        r0, r1 = (m1, m2) if a == M1 else (m2, m1)
        face(TILE, [P(a, LO), P(b, LO), P(r1, LO + 4.6), P(r0, LO + 4.6)] if right == A else [P(b, LO), P(a, LO), P(r0, LO + 4.6), P(r1, LO + 4.6)])
        face(TILE, [P(b, LO), P(a, LO), P(r0, LO + 4.6), P(r1, LO + 4.6)] if right == A else [P(a, LO), P(b, LO), P(r1, LO + 4.6), P(r0, LO + 4.6)])
    face(BB, [P(C, LO), P(q0[3], LO), P(m2, LO + 4.6)] if right == B else [P(q0[3], LO), P(C, LO), P(m2, LO + 4.6)])
    W, V = F.W, S.W
    up, dn = [W * v for v in (0.2, 0.47, 0.7, 0.9)], [W * v for v in (0.21, 0.52, 0.76, 0.93)]
    rows = [row(4.15, 1.45, dn, 1.05, 2, 3, col="#1f1d1c", sill="#1f1d1c"), row(6.75, 1.05, up, 1.0, 2, 2, col="#1f1d1c", sill="#1f1d1c")]
    T = "#1b1a19"
    ops = windows(F, BB, 0, W, 3.3, E, rows, t=0.05)
    for o in ops:
        F.box(T, o.x0 - 0.16, o.x0, o.z0 - 0.1, o.z1 + 0.05, 0.1)
        F.box(T, o.x1, o.x1 + 0.16, o.z0 - 0.1, o.z1 + 0.05, 0.1)
        F.box(T, o.x0 - 0.24, o.x1 + 0.24, o.z1, o.z1 + 0.13, 0.2)
        F.box(T, o.x0 - 0.2, o.x1 + 0.2, o.z0 - 0.2, o.z0 - 0.06, 0.14)
    nr = lambda v: v if S.loc(B)[0] < 1 else V - v
    side = Op(nr(8.2), 0.95, 4.35, 1.25)

    def boards(G, x0, x1, z0, z1, skip, count):
        """Old boards: odd lengths, tones and a slight slope, so that the wall is not one even sheet."""
        if K.FAR:
            return
        for i in range(count):
            L, h = K.rng.uniform(1.5, 5.0), K.rng.uniform(0.04, 0.09)
            xa, z = K.rng.uniform(x0 - 1.0, max(x0, x1 - L * 0.6)), z0 + 0.1 + (z1 - z0 - 0.45) * (i + K.rng.random()) / count
            xb, d = min(x1, xa + L), K.rng.uniform(-0.03, 0.03)
            xa = max(x0, xa)
            if any(xb > o.x0 - 0.3 and xa < o.x1 + 0.3 and z + h + 0.1 > o.z0 - 0.3 and z - 0.1 < o.z1 + 0.25 for o in skip):
                continue
            G.f(K.rng.choice(["#75604d", "#5c4a3b", "#806a55", "#4c3d32", "#685545"]), [(xa, -0.014, z), (xb, -0.014, z + d), (xb, -0.014, z + d + h), (xa, -0.014, z + h)])
            G.f("#2c241d", [(xa, -0.018, z - 0.035), (xb, -0.018, z + d - 0.035), (xb, -0.018, z + d), (xa, -0.018, z)])

    boards(F, 0.25, W - 0.25, 3.5, E, ops, 170)
    for x in (0.1, W - 0.1):
        F.box(T, x - 0.1, x + 0.1, 3.4, E, 0.06)
    F.dentils(T, 0, W, E - 0.2, 0.26, 0.18, 0.13, 0.27)
    F.box(T, -0.1, W + 0.1, E, E + 0.12, 0.34, 0.1, always=True)
    G, N, CR = "#43b04a", "#24386e", "#f0ead8"
    s = [0, W * 0.4, W * 0.7, W]
    shop(F, s[0], s[1], 3.45, "#eef0ea", G, [("d", 0.9), ("w", 3.6, 1)], "HOME HELP", INK, show="cards", trim="#eef0ea", cornice=G, bcol=G, back="#c8ccc0", con=G)
    shop(F, s[1], s[2], 3.45, "#eef0ec", N, [("d", 0.95), ("w", 2.5, 0)], "MORTGAGE ADVICE", INK, show="cards", trim="#eef0ec", cornice=N, bcol=N, dcol=WHITE, back="#a8acb0", con="#eef0ec")
    shop(F, s[2], s[3], 3.45, CR, CR, [("s", 1.1, 0), ("s", 1.1, 0), ("s", 1.1, 0), ("s", 1.1, 0), ("d", 0.8)], "LETTINGS & SALES", "#a03a34", show="cards", pil=0.07, trim="#f4f0e2", dcol="#7a2a2e", back="#c9a468", con=CR)
    # Almon Place side: red door, a curved-headed shop window and a second shop below, boards above
    lohi = lambda a, b: tuple(sorted((nr(a), nr(b))))
    flip = S.loc(B)[0] > 1
    order = lambda ps: ps[::-1] if flip else ps
    a, b = lohi(0, DF)
    S.rect(BB, a, b, 3.05, E)
    a, b = lohi(DF, V)
    S.wall(BB, a, b, 3.05, LO, [side], t=0.05)
    S.sash(side, "#1f1d1c", 2, 3, "#1f1d1c", t=0.05)
    boards(S, *lohi(0.3, DF), 3.2, E, [], 45)
    boards(S, *lohi(DF, V - 0.3), 3.2, LO, [side], 60)
    a, b = lohi(0, 7.6)
    shop(S, a, b, 3.2, CR, CR, order([("d", 1.05, "#7a2a2e"), ("s", 1.15, 0), ("s", 1.15, 0), ("s", 1.15, 0), ("s", 1.15, 0)]), "", show="cards", pil=0.14, trim="#f4f0e2", back="#c9a468", fh=0.4, riser=0.95, base=-1.4)
    a, b = lohi(7.6, 14.6)
    shop(S, a, b, 3.1, CR, CR, order([("w", 2.6, 1), ("d", 0.95, "#e8e4d6"), ("d", 0.95, "#e8e4d6"), ("w", 1.3, 0)]), "LETTINGS", "#8a5a58", show="cards", trim="#f4f0e2", back="#a8a298", fh=0.45, riser=0.6, base=-1.4)
    a, b = lohi(14.6, V)
    S.rect("#e9e4d6", a, b, -1.5, 3.05)
    S.box(T, nr(0) - 0.12, nr(0) + 0.12, 3.2, E, 0.07)
    F.chimney(REDB, W * 0.25 if F.loc(A)[0] < 1 else W * 0.75, 6.0, E + 0.8, E + 5.4, 1.6, 0.9, 5)


def _white(F, W, E, band, shellp, c, w, side, wcol):
    """The white twins: a three-part window under a half-round pediment, one sash beside it."""
    F.box(band, 0, W, 3.95, 4.05, 0.05)
    ops = windows(F, WREN, 0, W, 3.4, E, [row(4.25, 1.6, [c], 1.15, 1, 1, col=wcol), row(4.25, 1.6, [c - 1.15, c + 1.15], 0.75, 0, 1, col=wcol), row(4.25, 1.6, [side], 0.95, 1, 1, col=wcol)])
    for xx in (c - 1.62, c - 0.67, c + 0.67, c + 1.62):
        F.box(band if band != BLACK else "#dcdad2", xx - 0.09, xx + 0.09, 4.15, 5.95, 0.1, 0, "FLR")
    F.box(WHITE, c - w / 2, c + w / 2, 5.95, 6.12, 0.14)
    halfround(F, c, w, E, w * 0.42, WREN, band, 0.0, shellp)
    parapet(F, WREN, E, 0.3, band, 0, c - w / 2)
    parapet(F, WREN, E, 0.3, band, c + w / 2, W)


def b132():         # The Queen Charlotte
    E, Y = 6.35, 4.68
    ring = R[132]
    A, B, C = (-1592.2, 410.3), (-1588.1, 416.5), (-1568.1, 393.5)
    F, S = Frame(A, B, (-1576, 405), Y), Frame(A, C, (-1576, 405), Y)
    body(WREN, ring, Y - 1.3, Y + E, skip=[(A, B), (A, C)], cap=GREYROOF)
    W, V = F.W, S.W
    BG, DK = "#4b7186", "#1f2427"
    c = W * 0.38
    grey = "#9a9c9e"
    _white(F, W, E, grey, False, c, 4.0, W * 0.84, "#2a2c2e")
    nr = lambda v: v if S.loc(A)[0] < 1 else V - v
    fr = lambda v: v if F.loc(A)[0] < 1 else W - v
    # the corner is cut away on the ground floor: the pub door stands across it, under the jutting board
    k = 1.5
    f0, f1 = sorted((fr(k), fr(W)))
    shop(F, f0, f1, 3.35, BG, DK, [("w", 1.9, 1), ("w", 1.9, 1)], "THE QUEEN CHARLOTTE", "#b8a8a0", show="table", trim="#5d8398", wcol=WHITE, cornice=DK, bcol=BG, back="#7a5a3c", riser=0.95, fh=0.42, size=0.26, lights=0)
    p, r = F.game(fr(k), 0, 0), S.game(nr(k), 0, 0)
    D = Frame((p[0], p[2]), (r[0], r[2]), (-1580, 405), Y)
    dr = Op(D.W / 2, 1.3, 0.12, 2.3)
    D.wall(BG, 0, D.W, -1.0, 3.35, [dr], t=0.1)
    D.box(BLACK, 0, dr.x0 - 0.05, -1.0, 0.22, 0.06, 0, "FLRT")
    D.box(BLACK, dr.x1 + 0.05, D.W, -1.0, 0.22, 0.06, 0, "FLRT")
    if not K.FAR:
        I = lambda q: ("rc_inside", q)
        y1 = 1.2
        D.rect(I("#4a3626"), dr.x0, dr.x1, dr.z0, dr.z1, y1)
        for x, s in ((dr.x0, 1), (dr.x1, -1)):
            w = [(x, 0.1, dr.z0), (x, y1, dr.z0), (x, y1, dr.z1), (x, 0.1, dr.z1)]
            D.f(I("#5a4634"), w if s > 0 else w[::-1])
        D.f(I("#6a5644"), [(dr.x0, 0.1, dr.z1), (dr.x0, y1, dr.z1), (dr.x1, y1, dr.z1), (dr.x1, 0.1, dr.z1)])
        D.f("#8a857a", [(dr.x0, 0, dr.z0), (dr.x1, 0, dr.z0), (dr.x1, y1, dr.z0), (dr.x0, y1, dr.z0)])
        D.door(Op(D.W / 2, 1.0, 0.14, 2.1), BG, y1 - 0.02, 0.6)
        D.box(BLACK, dr.x0 + 0.08, dr.x1 - 0.08, 2.52, 2.84, 0.05)
        D.text("QUEEN CHARLOTTE", D.W / 2, 2.67, 0.07, 0.12, "#d8c88a", 1.05)
        D.box("#b7b2a4", dr.x0, dr.x1, -0.4, 0.12, 0.1, 0.1, "FLRT")
        for x in (0.14, D.W - 0.14):
            D.box(BG, x - 0.13, x + 0.13, 0.22, 2.9, 0.08, 0, "FLRT")
            D.box("#3c5f73", x - 0.02, x + 0.02, 0.5, 2.6, 0.09, 0, "F")
    # board and soffit carried on to the corner
    a, b = sorted((fr(-0.12), fr(k)))
    F.box(DK, a, b, 2.8, 3.35, 0.12, 0, always=True)
    F.box(DK, a, b, 3.2, 3.35, 0.3, 0, always=True)
    a, b = sorted((nr(-0.12), nr(k)))
    S.box(DK, a, b, 2.8, 3.35, 0.3, 0, always=True)
    tri = [F.at(fr(0), 0, 2.9), F.at(fr(k), 0, 2.9), S.at(nr(k), 0, 2.9)]
    face("#3a4046", tri)
    face("#3a4046", tri[::-1])
    if not K.FAR:
        for x in (f0 + 0.11, (f0 + f1) / 2, f1 - 0.11):       # fluted pilasters
            F.box(BG, max(f0, x - 0.2), min(f1, x + 0.2), -0.7, 2.75, 0.13, 0, "FLR")
            for d in (-0.08, 0.0, 0.08):
                F.box("#3c5f73", x + d - 0.018, x + d + 0.018, 0.4, 2.4, 0.14, 0, "F")
    F.box(BLACK, f0, f1, -0.9, 0.22, 0.1, 0, "FLRT")
    F.hanging(W * 0.68, 6.0, 0.35, 0.85, 1.2, "#2a4a42", "QUEEN CHARLOTTE", "#d8d4c4", 0.12)
    for x in (f0 + 0.2, (f0 + f1) / 2):
        if not K.FAR:
            F.beam(IRON, (x, 0, 2.75), (x, -0.4, 2.75), 0.03)
            F.cyl("#5a4632", x, -0.4, 2.2, 2.38, 0.08, 0.19, 7)
            for j in range(12):
                F.blob(["#5d8a42", "#c8455a", "#4f7a3a", "#e0b04a", "#4f7a3a", "#d8843a"][j % 6], x + 0.15 * math.cos(j * 2.4) * (j % 3) / 2, -0.4 + 0.15 * math.sin(j * 2.4) * (j % 3) / 2, 2.42 + 0.02 * (j % 2), 0.075)
    # Almon Place side: the pediment again, black band, petrol ground floor with one wide and four narrow windows
    up0, up1 = sorted((nr(0), nr(14.0)))
    lo, hi = sorted((nr(k), nr(14.0)))
    a2, b2 = sorted((nr(14.0), nr(V)))
    cs = nr(4.2)
    windows(S, WREN, up0, up1, 3.35, E, [row(4.25, 1.6, [cs], 1.15, 1, 1, col="#2a2c2e"), row(4.25, 1.6, [cs - 1.15, cs + 1.15], 0.75, 0, 1, col="#2a2c2e"), row(4.25, 1.6, [nr(9.2), nr(11.6)], 1.0, 1, 1, col="#2a2c2e")])
    windows(S, WREN, a2, b2, -1.3, E, [row(4.25, 1.5, [nr(17), nr(20.5), nr(24)], 1.0, 1, 1, col="#2a2c2e"), row(1.0, 1.5, [nr(17), nr(22)], 1.0, 1, 1)])
    halfround(S, cs, 4.0, E, 1.68, WREN, grey)
    parapet(S, WREN, E, 0.3, grey, 0, cs - 2.0)
    parapet(S, WREN, E, 0.3, grey, cs + 2.0, V)
    ws = [Op(nr(v), w, 0.95, 1.7) for v, w in ((3.7, 2.7), (6.7, 0.85), (8.4, 0.85), (10.6, 0.85), (12.4, 0.85))]
    S.wall(BG, lo, hi, -1.0, 3.35, ws, t=0.1)
    for o in ws:
        S.sash(o, WHITE, 2 if o.w > 1 else 0, 1, WHITE, t=0.1, lit=True)
    S.box(DK, lo, hi, 2.8, 3.35, 0.3, 0, always=True)
    S.box(BLACK, lo, hi, -1.0, 0.22, 0.08, 0, "FLRT")
    S.text("QUEEN CHARLOTTE", nr(5.2), 3.05, 0.33, 0.26, "#b8a8a0", 5.0)
    if not K.FAR:
        S.cyl(BLACK, nr(7.55), -0.1, 3.4, E + 0.2, 0.06, n=6, cap=False)
        for v in (1.75, 5.7, 7.55, 9.5, 11.5):
            S.box("#5d8398", nr(v) - 0.12, nr(v) + 0.12, 0.22, 2.8, 0.06, 0, "FLR")
    F.chimney(REDB, W * 0.85, 4.5, E, E + 2.0, 1.4, 0.7, 5)


def b279():         # its twin with the fan, cream stone ground floor
    E, Y = 6.35, 4.64
    F, q = shell(R[279], (-1588.1, 416.5), (-1584.3, 422.4), Y, E, WREN, D=9.0, rear=5.0)
    W = F.W
    _white(F, W, E, "#dedcd4", True, W * 0.36, 4.0, W * 0.83, WHITE)
    CS = "#ebe5d2"
    ws = [Op(W * 0.2, 1.45, 1.05, 1.65), Op(W * 0.52, 1.45, 1.05, 1.65)]
    d = Op(W * 0.84, 1.1, 0.32, 2.45)
    F.wall(CS, 0, W, -0.9, 3.4, ws + [d], t=0.16)
    for o in ws:
        F.sash(o, WHITE, 2, 3, CS, t=0.16, lit=True)
    F.door(d, "#7a4a2e", 0.16, 0.0, light=0.4)
    F.box("#cfc8b4", d.x0 - 0.15, d.x1 + 0.15, -0.5, 0.14, 0.6, 0.0, "FLRT")
    F.box("#cfc8b4", d.x0 - 0.05, d.x1 + 0.05, 0.14, 0.31, 0.3, 0.1, "FLRT")
    for x in (0.18, W * 0.36, W * 0.695, W - 0.17):
        F.box(CS, x - 0.17, x + 0.17, -0.7, 2.85, 0.12, 0, "FLR")
        F.box(CS, x - 0.21, x + 0.21, 2.72, 2.88, 0.18)
        F.box(CS, x - 0.21, x + 0.21, -0.7, 0.35, 0.18, 0, "FLRT")
    F.box(CS, 0, W, 2.88, 3.32, 0.1, 0, always=True)
    F.box(CS, -0.02, W + 0.02, 3.32, 3.48, 0.34, 0, always=True)
    F.text("ESTATE AGENTS", W * 0.38, 3.08, 0.13, 0.24, "#4a7a94", 2.8)
    if not K.FAR:
        F.beam(IRON, (W * 0.63, 0, 5.4), (W * 0.63, -1.2, 5.4), 0.04)
        F.beam(IRON, (W * 0.63, 0, 4.7), (W * 0.63, -1.1, 5.36), 0.03)


def b280():
    E = 9.4
    F, q = shell(R[280], (-1584.3, 422.4), (-1579.7, 429.5), 4.7, E, GOLDB, D=9.0, rear=5.2, L=WREN, R=WREN)
    W = F.W
    at = [W * 0.21, W * 0.5, W * 0.8]
    windows(F, GOLDB, 0, W, 3.3, E, [row(4.0, 1.85, at, 1.1, 1, 3), row(7.0, 1.35, at, 1.1, 1, 3)])
    parapet(F, GOLDB, E, 0.4)
    F.pipe(0.12, 0.0, E - 0.4)
    B, D = "#2450a8", "#2b2c2e"
    c, e = W * 0.46, W * 0.8
    shop(F, 0, c, 3.4, B, B, [("w", 2.2, 0), ("d", 0.9)], "HAIR STUDIO", INK, show="seats", trim="#2e5cb8", back="#6a5a4a")
    shop(F, c, W, 3.4, D, "#4a4c4e", [("w", 1.2, 0), ("d", 0.85), ("w", 0.9, 0), ("o", 1.1)], "THE BEAUTY PARLOUR", INK, show="seats", trim="#38393b", back="#8a7a70")
    if not K.FAR:
        for x0, x1 in ((0.35, 2.4),):               # thin gold panel lines
            for z in (0.17, 0.4):
                F.box(GILT, x0, x1, z, z + 0.018, 0.045)
    F.lantern(W * 0.95, 4.6, 0.75)


def b281():         # the old post office
    E, Y = 8.8, 4.85
    A, B = (-1579.4, 429.3), (-1569.7, 443.6)
    F, q = shell(R[281], A, B, Y, E, "se2_po", D=11.0, rear=5.5)
    W = F.W
    WS, OR = "#e2dac8", "se2_orange"
    e0, e1 = W * 0.075, W * 0.925
    mid = W * 0.44
    a0, a1 = W * 0.145, W * 0.83                    # the stone front
    U = [row(5.45, 1.75, [e0, e1], 1.1, 2, 3), row(5.45, 1.75, [W * 0.235], 1.05, 2, 3), row(5.45, 1.75, [mid], 1.25, 2, 3),
         row(5.45, 1.75, [mid - 1.45, mid + 1.45], 0.62, 1, 3), row(5.45, 1.75, [W * 0.725], 1.25, 2, 3)]
    windows(F, "se2_po", 0, W, 4.55, E, U)
    ends = [row(1.35, 1.9, [e0, e1], 1.2, 2, 3)]
    windows(F, "se2_po", 0, a0, -1.0, 4.55, [row(1.35, 1.9, [e0], 1.2, 2, 3)])
    windows(F, "se2_po", a1, W, -1.0, 4.55, [row(1.35, 1.9, [e1], 1.2, 2, 3)])
    dr = Op(W * 0.215, 1.25, 0.5, 2.85)
    g = [Op(mid, 1.4, 1.35, 1.95), Op(mid - 1.4, 0.7, 1.35, 1.95), Op(mid + 1.4, 0.7, 1.35, 1.95)]
    bw = Op(W * 0.725, 1.45, 1.3, 2.05)
    F.wall(WS, a0, a1, -1.0, 4.55, [dr] + g + [bw], t=0.25)
    for o in g + [bw]:
        F.sash(o, WHITE, 2 if o.w > 1 else 1, 3, WS, t=0.25, lit=True)
    F.door(dr, "#5a3826", 0.25, 0.0)
    if not K.FAR:
        F.box("#cfc8b6", dr.x0 - 0.3, dr.x1 + 0.3, -0.5, 0.2, 0.55, 0, "FLRT")
        F.box("#cfc8b6", dr.x0 - 0.15, dr.x1 + 0.15, 0.2, 0.48, 0.28, 0.1, "FLRT")
        for x in (mid - 1.95, mid - 0.9, mid + 0.9, mid + 1.95):       # round columns
            F.cyl(WS, x, -0.17, 1.2, 3.5, 0.15, 0.13, 10, False)
            F.box(WS, x - 0.2, x + 0.2, 3.44, 3.6, 0.38)
            F.box(WS, x - 0.2, x + 0.2, -0.8, 1.2, 0.38, 0, "FLRT")
        for x in (dr.x0 - 0.24, dr.x1 + 0.24):
            F.box(WS, x - 0.16, x + 0.16, -0.6, 3.6, 0.14, 0, "FLR")
        for x in (bw.x0 - 0.24, bw.x1 + 0.24):
            F.box(WS, x - 0.2, x + 0.2, 0.9, 4.2, 0.16, 0, "FLR")
        F.box(WS, bw.cx - 0.25, bw.cx + 0.25, 3.3, 4.15, 0.34)
    F.box(WS, a0, a1, -1.0, 0.95, 0.12, 0, "FLRT", always=True)
    F.box(WS, a0, a1, 3.6, 4.35, 0.2, 0, always=True)
    F.box(WS, a0 - 0.1, a1 + 0.1, 4.35, 4.6, 0.5, 0, always=True)
    F.text("POST OFFICE", mid, 3.96, 0.215, 0.36, "#b9b09c", 4.0)
    F.box(WS, bw.cx - 1.1, bw.cx + 1.1, 4.35, 4.75, 0.6)
    for a, b in ((0, a0), (a1, W)):
        F.box(WS, a, b, 4.3, 4.45, 0.1)
    # orange-red brick frames, and stone cases on the two single windows
    if not K.FAR:
        for x, z, w, h in ((e0, 1.35, 1.2, 1.9), (e1, 1.35, 1.2, 1.9), (e0, 5.45, 1.1, 1.75), (e1, 5.45, 1.1, 1.75)):
            for s in (-1, 1):
                F.box(OR, x + s * (w / 2 + 0.19) - 0.17, x + s * (w / 2 + 0.19) + 0.17, z - 0.1, z + h, 0.035)
            F.box(OR, x - w / 2 - 0.36, x + w / 2 + 0.36, z + h, z + h + 0.42, 0.035)
            F.box(OR, x - w / 2 - 0.1, x + w / 2 + 0.1, z - 0.4, z - 0.1, 0.06)
            F.box(WS, x - 0.13, x + 0.13, z + h - 0.02, z + h + 0.5, 0.09)
        for x in (mid - 0.88, mid + 0.88, mid - 1.98, mid + 1.98):
            F.box(OR, x - 0.2, x + 0.2, 5.35, 7.2, 0.035)
        for x, w in ((W * 0.235, 1.05), (W * 0.725, 1.25)):
            for s in (-1, 1):
                F.box(WS, x + s * (w / 2 + 0.13) - 0.13, x + s * (w / 2 + 0.13) + 0.13, 4.7, 7.2, 0.09, 0, "FLR")
            F.box(WS, x - w / 2 - 0.3, x + w / 2 + 0.3, 7.2, 7.42, 0.12)
            F.box(WS, x - 0.16, x + 0.16, 7.1, 7.7, 0.18)
            F.box(WS, x - w / 2 - 0.3, x + w / 2 + 0.3, 4.6, 5.35, 0.1)
    F.box(WS, 0, W, 7.75, 7.95, 0.12, 0, always=True)
    F.dentils(WS, 0, W, 7.95, 0.46, 0.24, 0.17, 0.5)
    F.box(WS, -0.1, W + 0.1, 8.19, 8.4, 0.62, 0, always=True)
    F.box("se2_po", 0, W, 8.4, E + 0.2, 0.02, 0.3, "FKLRT", always=True)
    F.box(WS, -0.05, W + 0.05, E + 0.2, E + 0.32, 0.1, 0.36, "FKLRTB", always=True)


def b282():
    E = 6.4
    F, q = shell(R[282], (-1570.1, 443.9), (-1567.2, 447.4), 4.91, E, WREN, D=7.0, rear=4.6, top=(TILE, "x", 3.7), over=0.1)
    W = F.W
    windows(F, WREN, 0, W, 3.2, E, [row(4.0, 1.35, [W * 0.3, W * 0.72], 0.75, 1, 3)])
    G = "#1f5a3a"
    shop(F, 0, W, 3.35, G, G, [("w", 2.0, 1), ("d", 0.9)], "HERBS & TEAS", GILT, show="bottles", trim="#2a6a48", back="#7a8a5a", goods=["#5d8a42", "#8a6a34", "#c9b48a"])
    F.lantern(0.35, 4.6, 0.8)
    F.chimney(REDB, W - 0.45, 2.6, E, E + 4.9, 0.7, 1.4, 4)


def b283():         # hung tiles over an all-blue ground floor
    E = 6.3
    F, q = shell(R[283], (-1567.2, 447.4), (-1563.5, 451.9), 4.95, E, REDB, D=7.0, rear=4.6, top=(TILE, "x", 1.9), over=0.1)
    W = F.W
    courses(F, 0, W, 3.5, E, windows(F, HUNG, 0, W, 3.3, E, [row(3.95, 1.5, [W * 0.32, W * 0.76], 0.95, 2, 3)], t=0.08))
    F.box("#3a3634", -0.05, W + 0.05, E, E + 0.12, 0.26, 0.05, always=True)
    B = "#234a84"
    shop(F, 0, W, 3.45, B, "#2b5490", [("w", 1.0, 1), ("d", 1.0), ("w", 2.9, 5)], "THE ANCHOR & BELL", INK, show="table", trim="#2c5896", back="#3a3a44", lights=2, fh=0.6, riser=0.95)
    F.chimney(REDB, 0.5, 3.5, E, E + 3.0, 0.7, 1.4, 4)


def b284():
    E = 9.4
    F, q = shell(R[284], (-1563.5, 451.9), (-1560.3, 455.8), 5.0, E, REDW, D=8.0, rear=5.0)
    W = F.W
    at = [W * 0.28, W * 0.72]
    windows(F, REDW, 0, W, 3.35, E, [row(4.0, 1.8, at, 1.05, 1, 1, lint=RUB), row(6.95, 1.6, at, 1.0, 1, 1, lint=RUB)])
    F.box("#3a2c28", 0, W, E - 0.05, E + 0.12, 0.2, 0, always=True)
    for x in (0.4, W * 0.5, W - 0.4):
        F.disc(BLACK, x, 6.5, 0.13, 0.13, 0.04, 8)
    shop(F, 0, W, 3.5, "#eceae4", "#232426", [("d", 0.9), ("w", 1.8, 2), ("o", 0.95)], "WOOD FIRED PIZZA", INK, show="table", trim=WHITE, cornice=WHITE, back="#b8a07a", lights=2, con=WHITE)


def b285():         # the corner to Corporation Street, with a striped blind
    E = 9.4
    A, B, C = (-1560.3, 455.8), (-1557.3, 459.0), (-1543.7, 444.0)
    ring = [A, B, C, (-1546.1, 441.3), (-1547.3, 442.1), (-1550.3, 444.5), (-1549.8, 445.1)]
    F, q = shell(ring, A, B, 5.08, E, REDW, D=7.0, rear=6.8, base=1.0)
    W = F.W
    at = [W * 0.3, W * 0.76]
    windows(F, REDW, 0, W, 3.35, E, [row(4.0, 1.8, at, 1.05, 1, 1, lint=RUB), row(6.95, 1.6, at, 1.0, 1, 1, lint=RUB)])
    F.box("#3a2c28", 0, W, E - 0.05, E + 0.12, 0.2, 0, always=True)
    shop(F, 0, W, 3.5, "#2c2d2f", "#303234", [("o", 1.2), ("w", 2.6, 1)], "NAIL BAR", INK, show="seats", trim="#3a3c3f", back="#b0a090", fh=0.6, cornice="#8f9294")
    awning(F, 0.1, W - 0.1, 2.75, 0.32, 0.3, ["#f0e6c0", "#e2cd86"], 0.2, 0.26)
    c = 0.3 if F.loc(B)[0] < 1 else W - 0.3
    F.lantern(c, 4.8, 0.9, 1.1)
    S = Frame(B, C, A, 5.0)
    V = S.W
    nr = lambda v: v if S.loc(B)[0] < 1 else V - v
    def bx(mat, a, b, z0, z1, o):
        lo, hi = sorted((nr(a), nr(b)))
        S.box(mat, lo, hi, z0, z1, o, 0, "FLRT", always=True)
    bx(REDW, 0, 0.7, -1.0, E, 0.03)
    bx("#d9d3c4", 0.7, 2.7, 2.9, E - 0.4, 0.05)     # worn white and buff panels where a painted wall sign was
    bx("#c4b48e", 0.0, 0.62, 5.2, E - 0.4, 0.05)
    bx("#e9e6dc", 0.7, 7.0, -1.0, 2.9, 0.04)
    bx(HUNG, 2.7, 7.0, 2.9, E, 0.06)
    if not K.FAR:
        S.cyl(BLACK, nr(2.75), -0.13, 0, E, 0.05, n=6, cap=False)
    F.chimney(REDW, W * 0.5, 4.5, E, E + 1.8, 1.2, 0.7, 4)


# ------------------------------------------------------------------ across the junction

def far_side():     # the 1930s brick block between Star Hill and the High Street: #147 at the Star Hill end, then #148 to #150
    Y, E = 5.5, 9.4
    P = [(-1544.1, 498.3), (-1540.5, 492.7), (-1534.4, 488.8), (-1529.2, 487.8), (-1521.9, 489.7)]
    ring = P + [(-1524.9, 498.4), (-1528.4, 497.5), (-1531.6, 497.5), (-1535.4, 499.0), (-1538.4, 501.9)]
    inside = (-1532.5, 494.0)
    M = "se2_dark"
    body(M, ring, Y - 1.0, Y + E, skip=list(zip(P, P[1:])), cap=GREYROOF)
    base = [6.3, 5.65, 5.3, 5.05]
    for i, (p, q) in enumerate(zip(P, P[1:])):
        F = Frame(p, q, inside, Y)
        W = F.W
        d = base[i] - Y
        at = [W * 0.27, W * 0.73]
        windows(F, M, 0, W, 3.3 + d, E, [row(4.3, 1.6, at, 1.5, 3, 3), row(7.1, 1.45, at, 1.5, 3, 3)])
        F.box(M, 0, W, 6.45, 6.6, 0.07)
        if i == 1 and not K.FAR:                    # crossed brick pattern between the floors
            for j in range(int(W / 0.42)):
                x = 0.2 + j * 0.42
                for a, b in ((6.65, 6.86), (6.86, 6.65)):
                    F.beam("#4a2c26", (x, -0.005, a), (x + 0.42, -0.005, b), 0.05, 0.03)
        for x in (0.08, W - 0.08):
            if not K.FAR and i < 2:
                F.cyl(BLACK, x, -0.09, 3.2 + d, E, 0.055, n=6, cap=False)
        G = Frame(p, q, inside, Y + d)
        if i == 0:                                  # red board over a strong blue small-paned front, door on the right
            BL, RD = "#1f55b0", "#c22a30"
            shop(G, 0, W, 3.45, BL, RD, [("w", 3.0, 4), ("d", 0.95)], "PIZZA & KEBABS", "#f2f0ea", show="table", trim="#2a63c4", cornice=RD, dcol=BL, back="#a08a6a", fh=0.72, size=0.34, lights=1, base=-1.0)
        elif i == 1:                                # black front under a silver board
            shop(G, 0, W, 3.45, "#17181a", "#b4b8ba", [("w", 2.5, 1), ("o", 1.3), ("w", 2.3, 0)], "GENTS' HAIRDRESSER", "#1b3f9c", show="seats", trim="#232528", cornice="#17181a", back="#8b8f92", fh=0.68, size=0.32, base=-1.0, dcol="#232528")
            G.box("#232528", 0.1, W - 0.1, 2.36, 2.55, 0.14, 0, "FTB")
        else:
            shop(G, 0, W, 3.45, *(("#8b9092", "#6f7478", [("w", 1.8, 1), ("d", 1.0), ("w", 1.8, 1)], "") if i == 2 else ("#3a3d41", "#2c2f33", [("w", 1.8, 1), ("d", 1.0), ("w", 1.8, 1)], "TAILOR")), INK, show="empty" if i == 2 else "clothes", back="#8a8272", base=-1.0)
        if i == 2:                                  # here the tiled roof simply slopes back, without a gable
            F.f(TILE, [(-0.05, -0.12, E - 0.05), (W + 0.05, -0.12, E - 0.05), (W + 0.05, 3.6, E + 2.5), (-0.05, 3.6, E + 2.5)])
            F.f(TILE, [(W + 0.05, 7.2, E), (-0.05, 7.2, E), (-0.05, 3.6, E + 2.5), (W + 0.05, 3.6, E + 2.5)])
            F.f(M, [(0, 7.2, E), (0, 0, E), (0, 3.6, E + 2.45)])
            F.f(M, [(W, 0, E), (W, 7.2, E), (W, 3.6, E + 2.45)])
            F.box(BLACK, 0, W, E - 0.14, E, 0.16)
            continue
        gb = 2.7 if W > 6 else 2.2                  # brick gable with an attic window
        F.f(M, [(W * 0.1, -0.02, E), (W * 0.9, -0.02, E), (W / 2, -0.02, E + gb)])
        F.f(M, [(W * 0.9, 0.3, E), (W * 0.1, 0.3, E), (W / 2, 0.3, E + gb)])
        F.f(TILE, [(W * 0.1 - 0.1, -0.1, E), (W / 2, -0.1, E + gb + 0.1), (W / 2, 3.2, E + gb + 0.1), (W * 0.1 - 0.1, 3.2, E)][::-1])
        F.f(TILE, [(W * 0.9 + 0.1, -0.1, E), (W / 2, -0.1, E + gb + 0.1), (W / 2, 3.2, E + gb + 0.1), (W * 0.9 + 0.1, 3.2, E)])
        F.f(M, [(W * 0.9, 3.2, E), (W * 0.1, 3.2, E), (W / 2, 3.2, E + gb)])
        o = Op(W / 2, 0.95, E + 0.35, 0.95)
        F.rect(("rc_glass", "#000000"), o.x0, o.x1, o.z0, o.z1, -0.05)
        if not K.FAR:
            F.frame(o, WHITE, -0.05, 0.07, 0.05)
            F.bars(o, WHITE, -0.05, 1, 2)
    F = Frame(P[1], P[2], inside, Y)
    F.chimney(M, 0.3, 3.6, E, E + 3.8, 1.5, 0.8, 4)
    F.chimney(M, F.W - 0.3, 4.2, E, E + 3.8, 1.5, 0.8, 4)


# ------------------------------------------------------------------ the Swiss chalet in the garden behind Eastgate House

def b287():         # ochre boards, a white fretted edge on both gables, balcony on the garden side
    Y, H, L2, W2 = 5.9, 5.3, 4.05, 2.85
    u, v = (0.892, -0.452), (0.452, 0.892)
    pt = lambda a, b: (-1654.5 + u[0] * a + v[0] * b, 296.25 + u[1] * a + v[1] * b)
    ring = [pt(L2, -W2), pt(L2, W2), pt(-L2, W2), pt(-L2, -W2)]
    OC, WH, SH = "se2_ochre", "#efeee8", "#9fbcc6"
    body(OC, ring, Y - 0.5, Y + H)
    K.REAR = None
    mid = (-1654.5, 296.25)
    rise, ov = 1.75, 0.95
    for a, b, front in ((ring[2], ring[3], False), (ring[0], ring[1], True)):
        F = Frame(a, b, mid, Y)
        W = F.W
        k = rise / (W / 2)
        F.f(OC, [(0, 0, H), (W, 0, H), (W / 2, 0, H + rise)])
        s0 = lambda x: H + rise - abs(x - W / 2) * k
        F.f(MOSS, [(-ov, -ov, s0(-ov) + 0.12), (W / 2, -ov, H + rise + 0.12), (W / 2, L2, H + rise + 0.12), (-ov, L2, s0(-ov) + 0.12)][::-1])
        F.f(MOSS, [(W + ov, -ov, s0(W + ov) + 0.12), (W / 2, -ov, H + rise + 0.12), (W / 2, L2, H + rise + 0.12), (W + ov, L2, s0(W + ov) + 0.12)])
        F.f("#8a7a5a", [(-ov, -ov, s0(-ov) + 0.04), (W / 2, -ov, H + rise + 0.04), (W / 2, L2, H + rise + 0.04), (-ov, L2, s0(-ov) + 0.04)])
        F.f("#8a7a5a", [(W + ov, -ov, s0(W + ov) + 0.04), (W / 2, -ov, H + rise + 0.04), (W / 2, L2, H + rise + 0.04), (W + ov, L2, s0(W + ov) + 0.04)][::-1])
        for sg in (-1, 1):                          # white board along the gable with a cut, toothed lower edge
            e = W / 2 + sg * (W / 2 + ov)
            F.beam(WH, (e, -ov - 0.03, s0(e) + 0.02), (W / 2, -ov - 0.03, H + rise + 0.02), 0.24, 0.05, always=True)
            if K.FAR:
                continue
            n = 17
            for i in range(n):
                x0, x1 = e + (W / 2 - e) * i / n, e + (W / 2 - e) * (i + 1) / n
                xm = (x0 + x1) / 2
                p = [(x0, -ov - 0.05, s0(x0) - 0.06), (xm, -ov - 0.05, s0(xm) - 0.38), (x1, -ov - 0.05, s0(x1) - 0.06)]
                F.f(WH, p if sg < 0 else p[::-1])
                F.f(WH, [(a_, y_ + 0.03, z_) for a_, y_, z_ in (p[::-1] if sg < 0 else p)])
        if not K.FAR:
            F.box(WH, W / 2 - 0.05, W / 2 + 0.05, H + rise - 0.75, H + rise + 0.5, ov + 0.07, -ov, "FKLRTB")
            for z0, h, xs in ((0.9, 1.3, (W * 0.25, W * 0.75)), (3.3, 1.3, (W * 0.22, W * 0.5, W * 0.78))):
                for x in xs:
                    o = Op(x, 0.8, z0, h)
                    F.rect(("rc_glass", "#000000"), o.x0, o.x1, o.z0, o.z1, -0.02)
                    F.frame(o, WH, -0.02, 0.07, 0.05)
                    F.bars(o, WH, -0.02, 1, 1)
                    for s in (-1, 1):
                        F.box(SH, x + s * 0.62 - 0.2, x + s * 0.62 + 0.2, z0, z0 + h, 0.05)
            F.box(WH, 0, W, 5.0, 5.12, 0.05)
        if front:
            F.box(WH, -0.7, W + 0.7, 2.6, 2.72, 0.95, 0, always=True)
            if K.FAR:
                F.box(WH, -0.7, W + 0.7, 2.72, 3.5, 0.95, -0.9, "FK", always=True)
            else:
                F.railing(-0.7, W + 0.7, 2.72, 0.85, 0.93, WH, 0.11, False)
                for x in (-0.6, W + 0.6):
                    F.box(OC, x - 0.07, x + 0.07, -0.4, 2.6, 0.9, -0.76, "FKLR")


LOG = []
GROUPS = {
    "wall": ((-1709.0, 241.0), [b99]),
    "crow": ((-1690.0, 272.0), [b102, b86, b104, b105]),
    "green": ((-1665.0, 312.0), [b115, b114, b117, b113, b112]),
    "gables": ((-1650.0, 345.0), [b94, b118]),
    "stock": ((-1633.0, 364.0), [b119, b120, b121, b122]),
    "bishop": ((-1622.0, 385.0), [b123, b125, b124]),
    "boar": ((-1667.0, 285.0), [b106, b93, b286, b288]),
    "garden": ((-1634.0, 339.0), [b299, b298, b297, b296]),
    "yellow": ((-1622.0, 360.0), [b295, b294, b293]),
    "lion": ((-1608.0, 383.0), [b290, b291, b292]),
    "almon": ((-1592.0, 405.0), [b300, b132, b279]),
    "range": ((-1602.0, 420.0), [b137, b135, b134, b133]),
    "villa": ((-1584.0, 447.0), [b130, b129, b128]),
    "post": ((-1577.0, 432.0), [b280, b281, b282]),
    "corner": ((-1562.0, 453.0), [b283, b284, b285]),
    "star": ((-1570.0, 470.0), [b127, b154, b153, b152]),
    "office": ((-1574.0, 493.0), [b513]),
    # drawn by sv_banks.py (starhill) since the join: "across": ((-1533.0, 494.0), [far_side]),
    "chalet": ((-1654.5, 296.25), [b287]),
}


def main():
    want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    log, data = LOG, {}
    jp = os.path.join(HERE, "sv_east2.json")
    if os.path.exists(jp):
        data = json.load(open(jp))
    try:
        for g, (org, fns) in GROUPS.items():
            if want and g not in want:
                continue
            for far in (False, True):
                K.FAR = far
                K.reset(org)
                for fn in fns:
                    n = K.tris()
                    K.REAR = None
                    fn()
                    log.append("  %s%s: %d" % (fn.__name__, " far" if far else "", K.tris() - n))
                if not far:
                    data[g] = {"origin": org, "signs": list(K.SIGNS), "lamps": list(K.LAMPS)}
                nm = "se2_" + g + ("_far" if far else "")
                log.append(K.export(os.path.join(MODELS, nm + ".glb"), nm))
        json.dump(data, open(jp, "w"), indent=0)
        log.append("DONE")
    except Exception:
        log.append(traceback.format_exc())
        log.append("FAILED")
    open(os.path.join(HERE, "sv_east2.log"), "w").write("\n".join(log) + "\n")


main()
