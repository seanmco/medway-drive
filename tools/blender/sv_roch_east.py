# Rochester High Street from College Yard to the Eagle Tavern (both sides): the buildings of lm_sv_roch_east.gd on their
# mapped outlines. Shapes, bays, heights and colours were judged by eye from street-level pictures looked at in
# December 2026; no texture, lettering or tracing comes from a picture. Today's shops have trade words only; the inns,
# the hotel and the visitor centre keep their long-standing names.
#
# Run: blender-launcher.exe --background --python <abs>/tools/blender/sv_roch_east.py [-- group group ...]
# Writes assets/models/sv_re_<group>.glb and sv_re_<group>_far.glb, tools/blender/sv_roch_east.json (lettering and lantern
# positions for scripts/lm_sv_roch_east.gd) and tools/blender/sv_roch_east.log (triangle counts for every building).
import bpy, json, math, os, sys, traceback

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import importlib
import sv_re_kit as K
importlib.reload(K)
from sv_re_kit import Frame, Op, body, roof

MODELS = os.path.join(os.path.dirname(os.path.dirname(HERE)), "assets", "models")
WHITE, STONE, IRON, GOLD, LEAD = "#ecebe4", "#d9d2bf", "#1b1c1e", "#c9a04a", "#8a8d8e"
FLAT = "#4a4d50"


def back(F, x, y):
    g = F.game(x, y, 0)
    return (g[0], g[2])


def sashes(F, mat, x0, x1, z0, z1, rows, t=0.14, **kw):
    """A wall with rows of sash windows: rows = [(sill, height, [centres], width, bars across, bars up)]."""
    ops = []
    for z, h, cs, w, nx, nz in rows:
        ops += [(Op(c, w, z, h, kw.get("arch", ""), kw.get("rise", 0)), nx, nz) for c in cs]
    F.wall(mat, x0, x1, z0, z1, [o for o, _, _ in ops], t=t, reveal=kw.get("reveal"))
    for o, nx, nz in ops:
        F.sash(o, kw.get("col", WHITE), nx, nz, kw.get("sill", STONE), t=t, head=kw.get("head"))
    return [o for o, _, _ in ops]


def bays(x0, x1, n, edge=None):
    """n window centres shared out over x0..x1; `edge` = distance of the outer ones from the ends."""
    if edge is None:
        return [x0 + (x1 - x0) * (i + 0.5) / n for i in range(n)]
    return [x0 + edge + (x1 - x0 - 2 * edge) * i / (n - 1) for i in range(n)]


def block(F, E, D, mat, x0=0.0, x1=None, left=None, right=None, kind="hip", rise=1.4, tile="ch_slate", over=0.0, drop=1.4, gable=None, y=0.0, bottom=None):
    """The full-height front part of a building, D metres deep, without its street wall."""
    x1 = F.W if x1 is None else x1
    q = [back(F, x0, y), back(F, x1, y), back(F, x1, y + D), back(F, x0, y + D)]
    body(mat, q, F.y0 + (bottom if bottom is not None else -drop), F.y0 + E, skip=[(q[0], q[1])], edges={(q[1], q[2]): right or mat, (q[3], q[0]): left or mat})
    if kind:
        roof(tile, gable or mat, q, F.y0 + E, rise, kind, over)
    else:
        K.face(FLAT, [K.wpt(*p, F.y0 + E) for p in K._ccw(q)])
    return q


def rear(F, ring, H, mat, fronts, drop=2.6, cap=FLAT, edges=None):
    """The lower rear of the mapped outline."""
    body(mat, ring, F.y0 - drop, F.y0 + H, skip=fronts, cap=cap, edges=edges)


def parapet(F, mat, x0, x1, z, h=0.45, cope=STONE, t=0.28):
    F.box(mat, x0, x1, z, z + h, 0.0, t, "FKLRT", always=True)
    F.box(cope, x0 - 0.02, x1 + 0.02, z + h, z + h + 0.08, 0.06, t + 0.04, "FKLRTB")


# ============================================================================== north-east side, College Yard end

def ornate():        # L 35: red brick with stone bands over a cream shop
    R = [(-1812.2, 43.0), (-1814.8, 37.9), (-1795.3, 26.6), (-1792.6, 31.6), (-1805.7, 39.1)]
    F = Frame(R[0], R[1], R[2], 6.82)
    BR, W, E, S = "se_red", F.W, 10.0, "#ddd5c2"
    block(F, E, 10, BR, drop=2.0)
    rear(F, R, 6.0, "se_brown", [(R[0], R[1])])
    F.shopfront(0, W, 3.75, "#e6dfcc", "#efe9d8", [("w", 1.9), ("w", 1.9), ("d", 0.95)], "GIFT EMPORIUM", "#a98f7c", fh=0.62, size=0.36, trim="#f1ecdd", back="#dfe6dc",
                goods=["#a8c4a0", "#d86a6a", "#e8d8b0", "#7a9a9c", "#f0ece4"])
    for x in (0.0, W - 0.34):                                # carved end brackets
        F.box("#e6dfcc", x, x + 0.34, 3.05, 3.95, 0.36)
        F.cyl("#d8d0ba", x + 0.17, -0.34, 3.45, 3.75, 0.16, n=8)
    xs = bays(0, W, 2, 1.5)
    ops = sashes(F, BR, 0, W, 3.75, E, [(4.5, 1.95, xs, 1.15, 0, 1), (7.45, 1.45, xs, 1.15, 0, 1)], sill=S)
    for o in ops:
        F.surround(o, S, 0.2, 0.07)
        F.box(S, o.cx - 0.13, o.cx + 0.13, o.z1 + 0.05, o.z1 + 0.42, 0.13)
    for z in (4.12, 5.4, 6.72, 7.02, 8.2, 9.2):
        cut = [o for o in ops if o.z0 - 0.15 < z + 0.17 and o.z1 + 0.2 > z]
        x = 0.0
        for a, b in sorted((o.x0 - 0.2, o.x1 + 0.2) for o in cut) + [(W, W)]:
            F.box(S, x, a, z, z + 0.17, 0.045)
            x = b
    F.quoins(S, W, 3.95, E - 0.5, -1, 0.05)
    F.quoins(S, 0, 3.95, E - 0.5, 1, 0.05)
    F.cornice(S, 0, W, E - 0.42, [(0.12, 0.14), (0.26, 0.12), (0.42, 0.16)], ret=False)
    F.dentils(S, 0, W, E - 0.42, 0.22, 0.13, 0.12, 0.34)
    parapet(F, BR, 0, W, E, 0.35, S)
    F.chimney(BR, W - 0.5, 4.0, E, E + 2.8, 0.7, 1.5, 4)


def blue_fascia():   # L 41
    R = [(-1810.2, 47.0), (-1803.5, 43.4), (-1805.7, 39.1), (-1812.2, 43.0)]
    F = Frame(R[0], R[3], R[1], 6.84)
    BR, W, E = "se_plain", F.W, 9.3
    block(F, E, 7.4, BR, drop=2.0, rise=1.2)
    F.shopfront(0, W, 3.6, "#39444f", "#2153bd", [("d", 0.8), ("w", 2.3, (4, 3)), ("d", 0.8)], "CHARITY SHOP", "#f2f4f8", fh=0.5, size=0.27, trim="#4a5763", back="#c4b190")
    ops = sashes(F, BR, 0, W, 3.6, E, [(4.35, 1.5, bays(0, W, 2, 1.45), 0.95, 2, 3), (7.0, 1.05, bays(0, W, 2, 1.45), 0.95, 2, 1)], head="se_rub")
    for o in ops[:2]:
        F.flowers(o.x0 - 0.05, o.x1 + 0.05, o.z0 - 0.02, 0.08, "#7d8468", ("#4f7a3a", "#5d8a42", "#3f6a34"))
    parapet(F, BR, 0, W, E, 0.3)
    F.pipe(0.12, 3.6, E - 0.2, "#7a4a3a")


def white_doors():   # L 46: white front with a door under a fan light at each side
    R = [(-1807.7, 52.0), (-1799.3, 47.5), (-1800.8, 44.5), (-1795.4, 41.8), (-1797.3, 38.6), (-1802.4, 41.1), (-1801.7, 42.5), (-1803.5, 43.4), (-1810.2, 47.0)]
    F = Frame(R[0], R[8], R[1], 6.86)
    BR, W, E, P = "se_plain", F.W, 9.8, "#eceae5"
    block(F, E, 7.6, BR, drop=2.0, rise=1.3, kind="x")
    rear(F, R[1:8], 5.6, "se_brown", [(R[1], R[7])])
    top = 3.6
    d = [Op(0.75, 0.95, 0.05, 2.75), Op(W - 0.75, 0.95, 0.05, 2.75)]
    win = [Op(W / 2 - 0.86, 1.5, 0.7, 2.25), Op(W / 2 + 0.86, 1.5, 0.7, 2.25)]
    F.wall(P, 0, W, -0.6, top - 0.6, d + win, t=0.14)
    for o in d:
        F.door(Op(o.cx, o.w, o.z0, 2.05), "#f3f2ee", 0.14, glazed=0.0 if o is d[0] else 0.6)
        g = Op(o.cx, o.w, 2.12, 0.2, "round")
        F.rect(P, o.x0, o.x1, 2.08, o.z1, 0.1) if not K.FAR else None
        if not K.FAR:
            f = Op(o.cx, o.w * 0.8, 2.14, 0.12, "round")
            F.pane(("se_glass", "#ffb060"), f, 0.09)
            F.arch_band("#f3f2ee", f, 0.05, -0.05, foot=False)
            for k in range(1, 6):
                a = math.pi * k / 6
                F.beam("#f3f2ee", (f.cx, 0.075, f.z1), (f.cx + 0.36 * math.cos(a), 0.075, f.z1 + 0.36 * math.sin(a)), 0.022)
    for o in win:
        F.display(o, 0.14, "#d8c8b4", ["#c86a5a", "#e8d8c0", "#6a8a9c", "#d8b0a0", "#f0ece4"])
        F.frame(o, "#f3f2ee", 0.14, 0.07, 0.06)
        F.bars(o, "#f3f2ee", 0.14, 3, 4, 0.035, 0.04)
        F.box("#f3f2ee", o.x0 - 0.06, o.x1 + 0.06, 0.6, 0.7, 0.1)
    for x in (0.12, 1.4, W / 2, W - 1.4, W - 0.12):
        F.box("#f3f2ee", x - 0.1, x + 0.1, -0.6, top - 0.6, 0.07)
    F.box("#f3f2ee", 0, W, top - 0.6, top - 0.14, 0.12, always=True)
    F.box("#dcdad3", 0, W, top - 0.14, top, 0.3, always=True)
    F.text("NEARLY NEW", W / 2, top - 0.38, 0.13, 0.24, "#7a4a48", W * 0.7)
    sashes(F, BR, 0, W, top, E, [(4.3, 1.7, bays(0, W, 2, 1.5), 1.1, 2, 3), (7.15, 1.45, bays(0, W, 2, 1.5), 1.05, 2, 3)], head="se_rub")
    parapet(F, BR, 0, W, E, 0.3)


def white_ground():  # L 51: a long yellow-brown front over a white ground floor, and a low white link with old plank doors
    R = [(-1801.7, 64.1), (-1790.9, 58.3), (-1791.7, 56.3), (-1789.1, 55.0), (-1788.5, 57.0), (-1782.7, 53.9), (-1783.2, 53.1), (-1776.3, 49.4), (-1777.6, 46.6),
         (-1775.8, 45.7), (-1777.4, 42.4), (-1782.2, 44.9), (-1780.8, 47.5), (-1792.2, 53.2), (-1793.1, 51.7), (-1794.0, 52.2), (-1796.1, 47.6), (-1792.2, 43.2),
         (-1794.0, 41.6), (-1797.7, 46.6), (-1799.3, 47.5), (-1807.7, 52.0)]
    F = Frame(R[0], R[21], R[1], 6.94)
    BR, W, E, P, FT = "se_ystock", F.W, 9.1, "se_render", "#c3d2cc"
    m = W - 2.45                                                # the link, open to the sky above, takes the right-hand end
    block(F, E, 8.6, BR, 0, m, drop=2.0, kind=None, right=P)
    rear(F, R, 3.45, "se_brown", [(R[0], R[21])])
    lo = [Op(3.35, 2.15, 1.0, 1.7), Op(6.7, 2.35, 1.0, 1.7), Op(9.6, 1.1, 0.95, 1.95)]
    d = Op(1.15, 1.0, 0.05, 2.3)
    F.wall(P, 0, m, -0.6, 3.75, lo + [d], t=0.16)
    F.door(d, "#3f4a48", 0.16, light=0.35)
    for o in lo:
        F.sash(o, WHITE, 7 if o.w > 2 else 2, 3, WHITE, t=0.16)
        if o.w > 2 and not K.FAR:                               # thick posts make each of the wide ones a triple
            for f in (0.27, 0.73):
                F.box(WHITE, o.x0 + o.w * f - 0.06, o.x0 + o.w * f + 0.06, o.z0, o.z1, -0.07, 0.16, "FLR")
    for a, b in ((0, d.x0), (d.x1, m)):
        F.box(FT, a, b, -0.6, 0.34, 0.05)
    F.box("#e9e7e0", 0, m, 3.68, 3.8, 0.07, always=True)
    F.box("#30343a", 4.72, 5.12, 1.9, 2.35, 0.04)
    xs = [0.95 + i * 1.72 + (0.35 if i > 2 else 0.0) for i in range(6)]
    sashes(F, BR, 0, m, 3.75, E, [(4.3, 2.0, xs, 1.0, 2, 4), (7.25, 1.1, xs, 0.95, 2, 2)], head="se_stock", sill=WHITE)
    parapet(F, BR, 0, m, E, 0.25, "#d9d6cc")
    F.cyl("#1d1e20", m - 0.35, -0.14, 5.1, 5.4, 0.15, 0.15, 8)
    # the link: one storey, round-shouldered plank doors on iron hinges
    pl = Op(m + 1.3, 1.75, 0.02, 2.1, "seg", 0.3)
    F.wall(P, m, W, -0.6, 3.45, [pl], t=0.22)
    F.door(pl, "#4a4038", 0.22, leaves=2, handle="#26221f")
    if not K.FAR:
        F.pane("#4a4038", Op(pl.cx, pl.w, 2.0, 0.12, "seg", 0.3), 0.205)
        for i in range(1, 12):
            x = pl.x0 + pl.w * i / 12
            F.rect("#2c2621", x - 0.01, x + 0.01, 0.03, 2.2, 0.17)
    F.box("#d9d6cc", m, W, 3.4, 3.5, 0.08, 0.3, "FLRTB", always=True)
    F.box(P, m, W, -0.6, 3.4, -0.35, 0.36, "K", always=True)
    F.pipe(m + 0.12, 0.1, 3.4)


def barber():        # L 65
    R = [(-1798.7, 69.6), (-1801.7, 64.1), (-1790.9, 58.3), (-1788.5, 57.0), (-1782.7, 53.9), (-1778.7, 51.8), (-1777.8, 53.2), (-1776.1, 52.6), (-1775.5, 54.1),
         (-1779.7, 56.2), (-1778.9, 57.8)]
    F = Frame(R[0], R[1], R[2], 6.95)
    BR, W, E, BK = "se_pale", F.W, 8.7, "#1d1f22"
    block(F, E, 9, BR, drop=2.0, rise=1.6, kind="x", right="se_brown")
    rear(F, R, 4.4, "se_brown", [(R[0], R[1])])
    F.shopfront(0, W, 3.3, BK, "#24272b", [("w", 2.0), ("d", 0.95), ("w", 2.0)], "BARBER", "#e8e4da", fh=0.5, size=0.28, trim="#2b2e33", back="#b8a890", riser=0.75, mull=2,
                goods=["#c23a34", "#e8e4dc", "#2a4a8a", "#d8b48a", "#3a3a3c"])
    sashes(F, BR, 0, W, 3.3, E, [(3.85, 1.6, bays(0, W, 2, 1.7), 1.05, 2, 3), (6.35, 1.4, bays(0, W, 2, 1.7), 1.05, 2, 3)], head="se_rub")
    parapet(F, BR, 0, W, E, 0.3)
    F.beam(IRON, (0.55, 0, 5.1), (0.55, -0.9, 5.1), 0.05)
    F.beam(IRON, (0.55, 0, 4.5), (0.55, -0.7, 5.1), 0.03)
    if not K.FAR:                                             # red and white pole
        for i in range(6):
            F.cyl(("#c23a34", WHITE)[i % 2], W * 0.34, -0.2, 1.7 + i * 0.12, 1.82 + i * 0.12, 0.05, n=6, cap=False)
    F.pipe(W - 0.08, 3.4, E - 0.2)


def white_pair():    # L 71 and L 77: white fronts, the second with black window surrounds and a blue awning
    R = [(-1796.2, 74.6), (-1798.7, 69.6), (-1778.9, 57.8), (-1777.6, 59.3), (-1776.6, 61.1), (-1776.0, 63.0)]
    Q = [(-1793.4, 80.6), (-1796.2, 74.6), (-1776.0, 63.0), (-1762.9, 57.0), (-1768.1, 47.2), (-1762.3, 44.3), (-1755.9, 56.5), (-1776.3, 68.4), (-1776.6, 67.7),
         (-1780.6, 70.0), (-1783.3, 71.0), (-1781.9, 74.1), (-1789.5, 78.0), (-1789.3, 78.7)]
    F, G = Frame(R[0], R[1], R[2], 6.95), Frame(Q[0], Q[1], Q[2], 7.0)
    P, W, E = "se_render", F.W, 8.5
    block(F, E, 9, P, drop=2.0, rise=1.6, kind="x")
    rear(F, R, 5.0, P, [(R[0], R[1])])
    F.shopfront(0, W, 3.2, "#e9e8e3", "#f1f0eb", [("w", 1.7), ("d", 0.95), ("w", 1.7)], "SECOND-HAND BOOKS", "#4a4a52", size=0.24, trim="#f4f3ef", back="#c0a888")
    sashes(F, P, 0, W, 3.2, E, [(3.85, 1.6, bays(0, W, 2, 1.5), 1.05, 2, 3), (6.35, 1.4, bays(0, W, 2, 1.5), 1.05, 2, 3)], sill=WHITE)
    parapet(F, P, 0, W, E, 0.22, "#d8d6ce")
    W, E = G.W, 8.3
    block(G, E, 4.6, P, drop=2.0, rise=1.4, kind="x")
    rear(G, Q, 3.6, P, [(Q[0], Q[1])])
    G.shopfront(0, W, 3.1, "#23262b", "#2a3340", [("w", 2.2), ("d", 1.0), ("w", 1.7)], "", trim="#30353c", back="#b89a90", goods=["#d85a8a", "#e8c0d0", "#4a7ab0", "#f0e8e0", "#8a3a5a"])
    G.awning(0.15, W - 0.15, 3.0, 1.25, 0.45, "#2f79b8")
    G.text("CLOTHING", W / 2, 2.44, 1.27, 0.15, "#eef2f6", 2.0)
    ops = sashes(G, P, 0, W, 3.1, E, [(3.75, 1.65, bays(0, W, 2, 1.7), 1.0, 2, 3), (6.2, 1.4, bays(0, W, 2, 1.7), 1.0, 2, 3)], sill="#23262a")
    for o in ops:
        G.surround(o, "#23262a", 0.13, 0.045)
    G.box("#1e2022", -0.02, W + 0.02, E, E + 0.14, 0.24, 0.1, "FLRTB", always=True)
    G.pipe(W - 0.1, 3.1, E - 0.1)


def steak_house():   # L 83: two storeys, a full-width green front
    R = [(-1790.6, 86.2), (-1793.4, 80.6), (-1789.3, 78.7), (-1789.5, 78.0), (-1781.9, 74.1), (-1760.7, 63.2), (-1760.0, 64.4), (-1758.3, 63.4), (-1756.3, 67.4),
         (-1767.4, 73.9), (-1767.9, 73.0), (-1773.4, 76.1), (-1773.0, 77.0), (-1778.9, 80.2)]
    F = Frame(R[0], R[1], R[4], 7.08)
    BR, W, E, GN = "se_pale", F.W, 7.0, "#446f30"
    block(F, E, 8.5, BR, drop=2.2, rise=1.6, kind="x")
    rear(F, R, 4.0, "se_brown", [(R[0], R[1])])
    F.shopfront(0, W, 3.3, GN, "#39602a", [("d", 0.95), ("w", 2.7), ("d", 0.95)], "STEAK HOUSE", "#d9a63c", fh=0.46, size=0.28, trim="#5a8f44", cornice="#446f30", back="#8a5a44", riser=0.7, mull=2, lights=0,
                goods=["#6a4030", "#a87850", "#d8c0a0", "#7a3a2a"])
    for x in (0.0, W - 0.36):
        F.box(GN, x, x + 0.36, 2.55, 3.45, 0.34)
    o = sashes(F, BR, 0, W, 3.3, E, [(3.85, 1.85, bays(0, W, 3, 1.05), 0.95, 2, 3)], head="se_rub", sill=WHITE)
    for v in o:
        F.box("se_rub", v.x0 - 0.05, v.x1 + 0.05, 6.15, 6.2, 0.03)
        F.box("se_brown", v.x0, v.x1, 6.2, 6.5, 0.015)
    F.box("se_rub", 0, W, E - 0.3, E - 0.2, 0.06)
    F.box("se_rub", 0, W, E - 0.2, E, 0.12, always=True)
    F.hanging(W * 0.34, 5.95, 0.35, 0.8, 1.35, "#55684a", "STEAK HOUSE", "#dcd6be", 0.12, "#3c4a34")
    F.pipe(W - 0.05, 0.1, E - 0.5, "#4c7d38")


def ironmonger():    # L 90: patchy orange brick with iron wall ties, black shop, faded red awning
    R = [(-1787.3, 92.7), (-1790.0, 87.4), (-1790.6, 86.2), (-1778.9, 80.2), (-1778.4, 81.6), (-1771.2, 77.8), (-1769.9, 80.6), (-1766.6, 78.9), (-1765.5, 81.1),
         (-1772.0, 84.6), (-1776.3, 87.0)]
    F = Frame(R[0], R[2], R[3], 7.14)
    BR, W, E, BK = "se_patch", F.W, 9.1, "#1c1e20"
    block(F, E, 9, BR, drop=2.4, rise=2.0, kind="x", tile="se_tile")
    rear(F, R, 5.2, "se_brown", [(R[0], R[1]), (R[1], R[2])])
    F.shopfront(0, W, 3.25, BK, "#26282b", [("d", 0.95), ("w", 2.4), ("w", 2.4)], "IRONMONGER", "#d8dcd8", fh=0.5, size=0.34, trim="#2c2f33", back="#8a6a48", riser=0.5,
                goods=["#c8a060", "#5a8a9c", "#c23a34", "#d8d8d4", "#4a6a3a", "#e0b040"])
    F.awning(0.1, 1.45, 2.66, 0.8, 0.3, "#34363a")
    F.awning(1.5, W - 0.05, 2.66, 1.2, 0.5, "#b9544b")
    xs = bays(0, W, 3, 1.2)
    o = sashes(F, BR, 0, W, 3.25, E, [(3.85, 1.65, xs, 1.1, 2, 3), (6.55, 1.45, xs, 1.1, 2, 3)], head="se_rub", sill=WHITE)
    for v in o[3:]:
        F.box("se_rub", v.x0 + 0.05, v.x1 - 0.05, 6.0, 6.35, 0.03)
    for x in ((xs[0] + xs[1]) / 2, (xs[1] + xs[2]) / 2):
        F.scurve(x, 5.95, 0.24)
    F.box("#c9c4b6", 0, W, E, E + 0.09, 0.08, 0.2, "FLRTB", always=True)
    F.dormer(W * 0.5, 0.55, E + 0.3, 2.6, 1.0, "#e6e3d8", "#3a3d40")
    F.pipe(0.05, 0.1, E - 0.4, "#4c7d38")
    if not K.FAR:                                             # racks of goods under the awning
        for z in (0.55, 0.95, 1.35):
            F.box("#8a8d90", 2.0, 3.7, z, z + 0.03, 0.62 - z * 0.2, 0, "FT")
            for i in range(8):
                F.box(K.rng.choice(["#e4e2dc", "#4a6a9c", "#c84a40", "#d8c8a0", "#5a8a6c"]), 2.03 + i * 0.2, 2.18 + i * 0.2, z + 0.03, z + 0.16, 0.58 - z * 0.2, -0.35 + z * 0.2, "FLRT")


# ============================================================================== north-east side, the yard to the visitor centre

def yard_cafe():     # L 97: the corner of the yard lane, with a long flank
    R = [(-1783.9, 99.0), (-1771.5, 92.5), (-1773.6, 89.3), (-1775.2, 89.2), (-1776.3, 87.0), (-1787.3, 92.7)]
    F, S = Frame(R[0], R[5], R[1], 7.08), Frame(R[0], R[1], R[5], 6.9)
    BR, W, E, GY = "se_orange", F.W, 9.0, "#45484b"
    body(BR, R, F.y0 - 2.4, F.y0 + E, skip=[(R[0], R[5]), (R[0], R[1])])
    roof("se_tile", BR, [R[5], R[0], R[1], R[4]] if F.loc(R[5])[0] < 1 else [R[0], R[5], R[4], R[1]], F.y0 + E, 1.8, "x", 0.0)
    # plain brick, one dark sash each side of a pilastered doorcase under a flat hood
    xs = [W * 0.3, W * 0.56, W * 0.83]
    d = Op(W * 0.53, 1.2, 0.05, 2.7)
    lo = [Op(W * 0.24, 1.2, 0.85, 1.85), Op(W * 0.83, 1.15, 0.85, 1.85)]
    F.wall(BR, 0, W, -0.6, 3.42, lo + [d], t=0.14)
    for o in lo:
        F.sash(o, GY, 2, 3, GY, t=0.14, lit=True)
        F.surround(o, GY, 0.09, 0.04, sill=False)
        F.box("se_rub", o.x0 - 0.1, o.x1 + 0.1, o.z1 + 0.09, o.z1 + 0.33, 0.03)
    F.door(d, "#2c2e30", 0.14, glazed=0.72, light=0.5)
    for e in (-1, 1):
        x = d.cx + e * 0.82
        F.box(GY, x - 0.2, x + 0.2, -0.4, 2.72, 0.16, always=True)
        F.box("#505457", x - 0.12, x + 0.12, 0.45, 2.5, 0.19, 0.0, "FLRTB")
        F.box(GY, x - 0.25, x + 0.25, -0.4, 0.3, 0.22)
        F.box("#505457", x - 0.24, x + 0.24, 2.6, 2.76, 0.21)
    F.box(GY, d.cx - 1.05, d.cx + 1.05, 2.76, 3.2, 0.18, always=True)
    F.cornice(GY, d.cx - 1.1, d.cx + 1.1, 3.2, [(0.3, 0.08), (0.42, 0.1)])
    F.text("COFFEE", d.cx, 2.98, 0.195, 0.24, "#d9a648", 1.7)
    F.box("#b7b2a4", d.x0 - 0.05, d.x1 + 0.05, -0.3, 0.04, 0.14, 0.14)
    F.disc("#7a4a2a", W * 0.07, 2.3, 0.36, 0.36, 0.05, 16)       # a round wooden plaque
    F.disc("#e8e2d2", W * 0.07, 2.3, 0.13, 0.17, 0.056, 10, 0.006)
    F.box("se_rub", 0, W, 3.42, 3.52, 0.05)
    F.box("se_rub", 0, W, 6.32, 6.42, 0.05)
    sashes(F, BR, 0, W, 3.42, E, [(3.95, 1.8, xs, 1.1, 2, 3), (6.75, 1.4, xs, 1.1, 2, 3)], head="se_rub", sill=WHITE)
    parapet(F, BR, 0, W, E, 0.3)
    for x, z in ((W * 0.43, 6.16), (W * 0.95, 6.16)):
        F.disc(IRON, x, z, 0.13, 0.13, 0.08, 10, 0.03)
    SW = S.W
    n = 1 if S.loc(R[0])[0] > 1 else -1                       # +1: the street corner is at the right-hand end
    X = lambda d: SW - d if n > 0 else d
    lo = [Op(X(2.0), 1.25, 0.95, 1.45), Op(X(6.0), 1.25, 0.95, 1.45), Op(X(10.2), 1.0, 0.95, 1.3)]
    up = [Op(X(d), 0.85, 3.95, 1.45) for d in (6.4, 9.0, 12.2)] + [Op(X(12.2), 0.75, 6.7, 1.1)]
    S.wall(BR, 0, SW, -1.6, E + 0.18, lo + up, t=0.14)
    for o in lo:
        S.sash(o, GY, 2, 3, "#8a857a", t=0.14)
    for o in up:
        S.sash(o, WHITE, 2, 3, WHITE, t=0.14)
    S.box("se_rub", 0, SW, 3.6, 3.7, 0.05)
    S.box("se_rub", 0, SW, 6.5, 6.6, 0.05)
    if not K.FAR:
        for d, z in ((3.6, 3.36), (3.6, 6.2), (8.0, 6.2)):
            S.disc(IRON, X(d), z, 0.13, 0.13, 0.08, 10, 0.03)
    S.box("#2a2c2e", min(X(4.2), X(5.1)), max(X(4.2), X(5.1)), -0.1, 1.0, 0.5)      # a dark locker by the wall


def weatherboards(): # L 108: one outline, three fronts: navy and purple shops under boards, a tile-hung cafe
    R = [(-1782.2, 102.3), (-1770.2, 95.0), (-1767.1, 100.1), (-1764.8, 98.5), (-1766.9, 95.0), (-1763.7, 93.1), (-1757.8, 103.3), (-1762.3, 106.0), (-1775.1, 113.9)]
    F = Frame(R[0], R[8], R[1], 7.12)
    W, WB, HT = F.W, "se_board", "se_hung"
    x1, x2, E, Ec = 4.35, 8.6, 5.2, 6.0
    y0 = F.y0
    lane = F.loc(R[0])[0] < 1
    q = [back(F, 0, 0), back(F, x2, 0), back(F, x2, 7.0), back(F, 0, 7.0)]
    body("se_orange", q, y0 - 2.2, y0 + E, skip=[(q[0], q[1]), (q[3], q[0])])
    # the boarded side to the yard lane: a navy display window and five cream sashes
    S = Frame(R[0], R[1], R[8], y0)
    X = (lambda d: S.W - d) if S.loc(R[0])[0] > 1 else (lambda d: d)
    CS = "#eadfb4"
    show = Op(X(2.75), 2.5, 0.55, 1.75)
    a, b = sorted((X(0.0), X(7.0)))
    first = [Op(X(2.3), 0.95, 3.2, 1.5), Op(X(5.7), 0.85, 3.2, 1.4)]
    S.wall(WB, a, b, -2.2, E, [show] + first, t=0.08)
    a, b = sorted((X(7.0), X(S.W)))
    low = [Op(X(8.6), 0.8, 2.1, 1.25), Op(X(11.2), 0.8, 2.1, 1.25)]
    S.wall(WB, a, b, -2.2, 4.2, low, t=0.08)
    for o in first + low:
        S.sash(o, CS, 2, 3, CS, t=0.08)
        S.surround(o, CS, 0.08, 0.04, sill=False)
    o = Op(X(3.6), 0.75, 5.75, 1.15)                             # one more up in the gable
    S.rect(("se_glass", "#000000"), o.x0, o.x1, o.z0, o.z1, -0.02)
    S.frame(o, CS, -0.02, 0.09, 0.05)
    S.bars(o, CS, -0.02, 2, 3, 0.03, 0.03)
    S.display(show, 0.08, "#2a3a5c", ["#e8e4da", "#c86a8a", "#d8b070", "#5a8a9c", "#b0563a"], 0.6)
    S.frame(show, "#1d3057", 0.08, 0.09, 0.12)
    S.bars(show, "#1d3057", 0.08, 3, 2, 0.04, 0.05)
    S.surround(show, "#1d3057", 0.12, 0.06)
    S.box("#1d3057", show.x0 - 0.15, show.x1 + 0.15, 2.42, 2.85, 0.1, always=True)
    S.text("PET SUPPLIES", show.cx, 2.63, 0.115, 0.22, "#f1f0ea", 2.2)
    S.box("#1a1c20", 0, S.W, -2.2, 0.25, 0.05)
    S.cyl(IRON, X(0.6), -0.14, 0.1, 5.0, 0.05, n=6, cap=False)
    roof("se_tile", WB, q, y0 + E, 3.0, "x", 0.22)
    q = [back(F, x2, 0), back(F, W, 0), back(F, W, 6.6), back(F, x2, 6.6)]
    body("se_orange", q, y0 - 2.2, y0 + Ec, skip=[(q[0], q[1])])
    roof("se_tile", HT, q, y0 + Ec, 2.7, "x", 0.18)
    rear(F, R, 4.2, "se_orange", [(R[0], R[8]), (R[0], R[1])])
    NV, PU = "#1d3057", "#45367a"
    F.shopfront(0, x1, 2.72, NV, "#2a4a80", [("d", 0.95), ("w", 2.2, (4, 2))], "PET SUPPLIES", "#f1f0ea", fh=0.42, size=0.27, trim="#2b4b86", back="#8a7a62", riser=0.55,
                goods=["#e8e4da", "#c86a8a", "#d8b070", "#5a8a9c", "#b0563a"])
    F.shopfront(x1, x2, 2.72, PU, "#57449a", [("w", 1.5, (3, 2)), ("d", 0.95), ("w", 1.5, (3, 2))], "SWEET SHOP", "#f0ecf6", fh=0.42, size=0.27, trim="#5d4aa2", back="#7a3a3c", riser=0.6,
                goods=["#e0b040", "#d84a5a", "#e87a3a", "#f0e0a0", "#8ac0a0", "#c04a8a"])
    if not K.FAR:                                             # yellow window frames in the purple front
        for o in (Op(x1 + 0.98, 1.17, 0.66, 1.42), Op(x2 - 0.98, 1.17, 0.66, 1.42)):
            F.frame(o, "#d9a62e", 0.02, 0.06, 0.02)
    for a, b in ((0.0, x1), (x1, x2)):
        xs = bays(a, b, 2, 1.15)
        o = sashes(F, WB, a, b, 2.72, E, [(3.35, 1.4, xs, 0.95, 2, 3)], sill=WHITE, t=0.06)
        for v in o:
            F.surround(v, WHITE, 0.07, 0.05, sill=False)
        F.box("#5a5148", b - 0.07, b + 0.07, 2.75, E, 0.05)
    F.box("#2a2724", 0, x2, E - 0.14, E + 0.02, 0.2, 0.0)       # gutter board
    F.dormer(x1 * 0.52, 1.0, E + 0.7, 1.25, 1.0, "#e6e3d8", "#2c2c2c")
    F.dormer(x1 + 2.6, 1.0, E + 0.7, 1.35, 1.0, "#e6e3d8", "#2c2c2c")
    F.chimney("se_orange", x1 + 0.4, 3.0, E + 1.6, E + 4.6, 0.95, 0.8, 1)
    SG = "#b9bd9c"
    F.shopfront(x2, W, 2.72, SG, "#c5c8a8", [("w", 1.15, (2, 3)), ("d", 0.95), ("w", 2.2, (5, 3))], "TEA & CAKE", "#7c7a58", fh=0.36, size=0.24, trim="#d3d6b8", back="#a88a62", riser=0.6,
                goods=["#e0c8a0", "#a86a3a", "#f0e8d8", "#8aa06a"])
    xs = bays(x2, W, 2, 1.35)
    o = sashes(F, HT, x2, W, 2.72, Ec, [(3.4, 1.4, xs, 0.95, 2, 3)], sill=WHITE, t=0.06)
    for v in o:
        F.surround(v, WHITE, 0.07, 0.05, sill=False)
    if not K.FAR:                                             # bands of dark scalloped tiles
        for r in range(3):
            z = 5.3 + r * 0.15
            n = int((W - x2) / 0.2)
            for i in range(n):
                x = x2 + (i + 0.5 * (r % 2)) * 0.2
                F.f("#51493f" if (i * 7 + r * 3) % 5 else "#6a5140", [(x + 0.01, -0.03, z + 0.15), (x + 0.02, -0.035, z + 0.05), (x + 0.1, -0.035, z), (x + 0.18, -0.035, z + 0.05), (x + 0.19, -0.03, z + 0.15)])
    F.box("#232323", x2, W, Ec - 0.12, Ec + 0.04, 0.2, 0.0)
    for x in xs:
        F.dormer(x, 0.7, Ec + 0.35, 1.05, 1.0, "#dcd8cc", "#2c2c2c")
    F.pipe(x2, 0.1, Ec - 0.1)
    F.hanging(x1 + 2.2, 4.75, 0.35, 0.75, 0.75, "#b03a64", "SWEETS", "#f2dfe6", 0.13, "#8a2c4c")
    F.lantern(W - 0.3, 4.7, 0.5)


def gordon():        # L 121: a low chip shop beside the Gordon Hotel
    R = [(-1767.4, 124.8), (-1768.4, 125.5), (-1775.1, 113.9), (-1762.3, 106.0), (-1761.1, 108.2), (-1747.2, 100.2), (-1741.1, 108.6), (-1750.4, 114.6)]
    F = Frame(R[1], R[2], R[3], 7.34)
    W, BR, a, E = F.W, "se_chequer", 2.5, 10.1
    block(F, 5.5, 9, "se_patch", 0, a, kind=None, drop=2.4)
    block(F, E, 10.5, BR, a, W, kind="hip", rise=1.8, drop=2.4, left="se_plain")
    rear(F, R, 5.4, "se_brown", [(R[0], R[1]), (R[1], R[2])])
    BL = "#2b78be"
    F.shopfront(0, a, 3.05, BL, "#2f82cc", [("w", 0.7), ("d", 0.8), ("w", 0.6)], "FISH & CHIPS", "#eef4fa", fh=0.5, size=0.22, trim="#3a8ad0", back="#e0e4e4", goods=["#e8ecee", "#d8c090"], lights=0)
    sashes(F, "se_chequer", 0, a, 3.05, 5.5, [(3.65, 1.3, [a * 0.52], 0.85, 2, 3)], head="se_rub", sill=WHITE)
    F.box("se_rub", 0, a, 5.38, 5.6, 0.05, 0.25, "FKLRTB")
    # the hotel: black foot, big sashes, a white bracketed cornice, raised gold letters, a pedimented door case
    n = W - 1.15
    lo = [Op(x, 1.15, 0.85, 2.15) for x in (a + 1.35, a + 4.0, a + 6.65)]
    d = Op(n, 1.1, 0.05, 2.75)
    F.wall(BR, a, W, -0.6, 3.45, lo + [d], t=0.14)
    for o in lo:
        F.sash(o, WHITE, 2, 3, WHITE, t=0.14, head="se_rub")
        F.surround(o, WHITE, 0.06, 0.02, sill=False)
    F.box("#1e1f21", a, d.x0 - 0.3, -0.6, 0.72, 0.03)
    F.door(d, "#a9c4b4", 0.14, glazed=0.5, leaves=2, light=0.5)
    for e in (-1, 1):
        F.box(WHITE, d.cx + e * 0.73 - 0.15, d.cx + e * 0.73 + 0.15, -0.3, 2.95, 0.22)
    F.cornice(WHITE, d.cx - 0.95, d.cx + 0.95, 2.95, [(0.24, 0.2), (0.4, 0.1)])
    ped = [(d.cx - 1.12, 3.25), (d.cx + 1.12, 3.25), (d.cx, 3.8)]
    F.f(WHITE, [(x, -0.34, z) for x, z in ped])
    F.beam(WHITE, (ped[0][0], -0.22, 3.27), (ped[2][0], -0.22, 3.84), 0.12, 0.46, always=True)
    F.beam(WHITE, (ped[1][0], -0.22, 3.27), (ped[2][0], -0.22, 3.84), 0.12, 0.46, always=True)
    F.box("#9b9a92", d.x0 - 0.35, d.x1 + 0.35, -0.3, 0.05, 0.3)
    xs = [a + 1.35, a + 4.0, a + 6.65, n]
    sashes(F, BR, a, W, 3.45, E, [(4.35, 1.85, xs, 1.1, 2, 3), (7.45, 1.4, xs, 1.1, 2, 3)], head="se_rub", sill=WHITE)
    F.box("se_rub", a, W, 6.85, 7.0, 0.04)
    F.text("GORDON", a + 2.3, 3.86, 0.1, 0.56, "#e2b646", 4.6)
    F.text("HOTEL", a + 6.4, 3.86, 0.1, 0.56, "#e2b646", 3.6)
    F.cornice("#efede6", a, W, E - 0.45, [(0.12, 0.16), (0.5, 0.14), (0.66, 0.15)])
    F.dentils("#efede6", a, W, E - 0.43, 0.46, 0.15, 0.16, 0.5)
    F.pipe(a + 0.12, 0.1, E - 0.5)
    F.hanging(a + 5.3, 5.8, 0.4, 0.9, 0.75, "#3f4a38", "HOTEL", "#d8c48a", 0.16)
    F.chimney("se_plain", a + 0.6, 3.6, E, E + 2.6, 0.8, 1.6, 4)


def housewares():    # L 135: narrow brown brick front between the hotel and the visitor centre
    R = [(-1764.5, 130.0), (-1767.4, 124.8), (-1750.4, 114.6), (-1748.5, 117.4), (-1749.9, 118.3), (-1748.4, 120.5), (-1749.2, 121.1)]
    F = Frame(R[0], R[1], R[2], 7.4)
    W, BR, E, BK = F.W, "se_brown", 9.6, "#17181a"
    block(F, E, 11, BR, drop=2.4, rise=1.4)
    rear(F, R, 6.2, BR, [(R[0], R[1])])
    F.shopfront(0, W, 3.6, BK, "#1b1c1f", [("w", 1.7, (2, 1)), ("d", 1.2), ("w", 1.7, (2, 1))], "HOUSEWARES", "#e6e2d8", fh=0.5, size=0.3, trim="#24262a", back="#5a4a38", riser=0.55,
                goods=["#d8c8a8", "#8a6a48", "#c8ccc8", "#4a6a5a", "#e8e0d0"])
    xs = bays(0, W, 2, 1.65)
    sashes(F, BR, 0, W, 3.6, E, [(4.3, 1.55, xs, 0.95, 1, 1), (7.0, 1.2, xs, 0.95, 1, 1)], col="#2a2c2e", head="se_rub", sill=WHITE)
    F.cornice("#efede6", 0, W, E - 0.4, [(0.1, 0.14), (0.4, 0.12), (0.54, 0.14)], ret=False)
    F.dentils("#efede6", 0, W, E - 0.38, 0.36, 0.13, 0.14, 0.46)
    F.chimney("se_plain", W * 0.75, 3.4, E, E + 2.4, 0.8, 0.8, 1)


def visitor_centre():  # L 141: three white arches over an open porch on paired columns, a cupola on the roof
    R = [(-1764.5, 130.0), (-1756.8, 142.7), (-1744.5, 134.7), (-1741.6, 132.8), (-1732.8, 126.9), (-1719.8, 117.5), (-1715.1, 113.8), (-1721.7, 104.1), (-1727.1, 107.5),
         (-1739.2, 115.4), (-1739.8, 114.0), (-1748.4, 120.5), (-1749.2, 121.1)]
    F = Frame(R[0], R[1], R[2], 7.44)
    W, BR, WH, E, D = F.W, "se_orange", "#eceae2", 9.3, 2.4
    top = 4.45
    q = [back(F, 0, 0), back(F, W, 0), back(F, W, 11), back(F, 0, 11)]
    body(BR, q, F.y0 + top, F.y0 + E, skip=[(q[0], q[1])])
    body(BR, [back(F, 0, D), back(F, W, D), back(F, W, 11), back(F, 0, 11)], F.y0 - 2.4, F.y0 + top, skip=[(back(F, 0, D), back(F, W, D))])
    roof("ch_slate", BR, q, F.y0 + E, 1.8, "hip", -0.2)
    rear(F, R, 7.0, "se_brown", [(R[0], R[1])])
    roof("ch_slate", "se_brown", [(-1749.2, 121.1), (-1744.5, 134.7), (-1719.8, 117.5), (-1727.1, 107.5)], F.y0 + 7.0, 3.2, "y", 0.1)
    # porch: white side walls and ceiling, stone floor, a glass wall behind
    for x, m in ((0.0, 1), (W, -1)):
        s = [(x, 0, -0.4), (x, D, -0.4), (x, D, 3.4), (x, 0, 3.4)]
        F.f("#e6e4dc", s)
        F.f("#e6e4dc", s[::-1])
        for t in (s, s[::-1]):
            F.f("#e6e4dc", [(p[0] + m * 0.45, p[1], p[2]) for p in t])
        F.box(WH, min(x, x + m * 0.45), max(x, x + m * 0.45), -0.5, 3.4, 0.0, 0.5, "FLR", always=True)
    F.f("#e6e4dc", [(0, 0, 3.4), (0, D, 3.4), (W, D, 3.4), (W, 0, 3.4)])
    F.f("se_paving", [(0, 0, 0.06), (W, 0, 0.06), (W, D, 0.06), (0, D, 0.06)])
    F.box("#8c8a84", 0, W, -0.5, 0.06, 0.0, 0.0, "F")
    G = Op(W / 2, 8.6, 0.08, 3.1)
    F.wall(WH, 0.45, W - 0.45, 0.0, 3.4, [G], y=D, t=0.08)
    F.display(G, D + 0.08, "#4a4640", ["#a8344a", "#3a6a8a", "#d8c8a0", "#e8e4dc", "#5a7a5a"], 1.4)
    F.bars(G, "#5a5e60", D + 0.08, 5, 0, 0.07, 0.05)
    F.rect("#5a5e60", G.x0, G.x1, 2.35, 2.43, D + 0.03) if not K.FAR else None
    F.box("#5a6468", W - 3.0, W - 2.2, 0.9, 2.0, 0.06 - D, D)     # a plain notice case
    for c in (1.05, 5.25, 9.65, W - 1.05):                       # paired columns on dark plinths
        F.box("#26282a", c - 0.68, c + 0.68, -0.4, 0.28, -0.12, 0.78, "FKLRT", always=True)
        for e in (-0.34, 0.34):
            F.cyl(WH, c + e, 0.45, 0.28, 0.42, 0.29, 0.29, 10, always=True)
            F.cyl(WH, c + e, 0.45, 0.42, 3.05, 0.235, 0.2, 10, cap=False, always=True)
            F.cyl(WH, c + e, 0.45, 3.05, 3.2, 0.2, 0.3, 10, cap=False)
            F.box(WH, c + e - 0.31, c + e + 0.31, 3.2, 3.4, -0.14, 0.76)
    # entablature with the name, the brick storey and its arches
    F.box(WH, 0, W, 3.4, 4.1, 0.03, 0.4, "FLRB", always=True)
    F.cornice("#e2e0d6", 0, W, 4.1, [(0.16, 0.12), (0.42, 0.1), (0.55, 0.13)])
    F.dentils("#e2e0d6", 0, W, 4.12, 0.36, 0.1, 0.14, 0.42)
    F.text("VISITOR CENTRE & ART GALLERY", W / 2, 3.74, 0.05, 0.33, "#a9adb0", 9.5)
    ar = [Op(x, 2.05, 4.9, 2.15, "round") for x in (W * 0.2, W * 0.5, W * 0.8)]
    F.wall(BR, 0, W, top, E, ar, t=0.12, reveal=WH)
    for o in ar:
        r = Op(o.cx, o.w, o.z0, o.h)
        F.sash(r, WHITE, 5, 5, None, t=0.12, lit=True)
        if not K.FAR:
            F.f(WH, [(o.x0, 0.08, o.z1)] + [(o.x1, 0.08, o.z1)] + [(x, 0.08, z) for x, z in o.curve()[1:-1]])
            f = Op(o.cx, 1.3, o.z1 + 0.14, 0.02, "round")
            F.f("#d2d0c8", [(x, 0.06, z) for x, z in f.curve()])
            for k in range(1, 8):
                a = math.pi * k / 8
                F.beam(WHITE, (o.cx, 0.05, f.z1), (o.cx + 0.62 * math.cos(a), 0.05, f.z1 + 0.62 * math.sin(a)), 0.03)
        else:
            F.f(WH, [(o.x0, -0.04, o.z1)] + [(o.x1, -0.04, o.z1)] + [(x, -0.04, z) for x, z in o.curve()[1:-1]])
        F.arch_band(WH, o, 0.2, 0.1)
        F.box(WH, o.cx - 0.2, o.cx + 0.2, o.top - 0.02, o.top + 0.42, 0.2)
        big = Op(o.cx, 3.05, 6.9, 0.05, "round")
        F.arch_band(WH, big, 0.3, 0.13, foot=False)
        for e in (-1, 1):
            F.box(WH, o.cx + e * 1.68 - 0.2, o.cx + e * 1.68 + 0.2, 6.78, 6.98, 0.17)
            F.box(WH, o.cx + e * 1.4 - 0.16, o.cx + e * 1.4 + 0.16, top + 0.1, top + 0.38, 0.12)
    ends = [0.0] + [v for o in ar for v in (o.cx - 1.5, o.cx + 1.5)] + [W]
    for a, b in zip(ends[::2], ends[1::2]):                      # the white band that joins the three hoods
        F.box(WH, a, b, 6.78, 6.98, 0.1, always=True)
    F.quoins(WH, 0, top, E - 0.3, 1, 0.07, 0.6, 0.42, 0.33)
    F.quoins(WH, W, top, E - 0.3, -1, 0.07, 0.6, 0.42, 0.33)
    F.cornice(WH, 0, W, E - 0.35, [(0.14, 0.14), (0.34, 0.12), (0.46, 0.13)])
    parapet(F, WH, 0, W, E, 0.3, "#d8d6cc")
    # the cupola: a stepped base, eight-sided lantern in two stages, a little dome and a vane
    cx, cy, z = W * 0.53, 2.3, E + 0.75
    F.box("#dcdad0", cx - 1.05, cx + 1.05, E, z + 0.5, 1.05 - cy, cy + 1.05, "FKLRT", always=True)
    F.cyl(WH, cx, cy, z + 0.5, z + 0.75, 1.1, 1.0, 8, always=True, turn=math.pi / 8)
    F.cyl(WH, cx, cy, z + 0.75, z + 2.25, 0.82, 0.8, 8, always=True, turn=math.pi / 8)
    if not K.FAR:
        for i in range(8):
            a = 2 * math.pi * i / 8
            u = (math.cos(a), math.sin(a))
            v = (-u[1], u[0])
            for zz, h, rr, ww in ((z + 0.95, 1.0, 0.765, 0.2), (z + 2.75, 0.6, 0.555, 0.14)):
                F.f("#4a4f54", [(cx + u[0] * rr - v[0] * ww, cy + u[1] * rr - v[1] * ww, zz), (cx + u[0] * rr + v[0] * ww, cy + u[1] * rr + v[1] * ww, zz),
                                (cx + u[0] * rr + v[0] * ww, cy + u[1] * rr + v[1] * ww, zz + h), (cx + u[0] * rr, cy + u[1] * rr, zz + h + ww), (cx + u[0] * rr - v[0] * ww, cy + u[1] * rr - v[1] * ww, zz + h)])
    F.cyl(WH, cx, cy, z + 2.25, z + 2.5, 1.02, 0.95, 8, always=True, turn=math.pi / 8)
    F.cyl(WH, cx, cy, z + 2.5, z + 3.5, 0.6, 0.58, 8, always=True, turn=math.pi / 8)
    F.cyl(WH, cx, cy, z + 3.5, z + 3.65, 0.75, 0.7, 8, turn=math.pi / 8)
    F.cyl(LEAD, cx, cy, z + 3.65, z + 4.15, 0.62, 0.36, 8, cap=False, always=True, turn=math.pi / 8)
    F.cyl(LEAD, cx, cy, z + 4.15, z + 4.5, 0.36, 0.0, 8, always=True, turn=math.pi / 8)
    F.cyl(IRON, cx, cy, z + 4.4, z + 5.5, 0.03, n=5)
    F.box(GOLD, cx - 0.4, cx + 0.35, z + 5.1, z + 5.22, 0.02 - cy, cy + 0.02, "FKTB")


def lattice(F, o, y, col="#5b5f5e", w=0.016):
    """Leaded diamonds: flat strips crossing a pane."""
    if K.FAR:
        return
    s, p = 1.5, 0.26
    for sg in (-1, 1):
        k = o.x0 - (o.h / s) + p / 2
        while k < o.x1 + o.h / s:
            t = []
            for x in (o.x0, o.x1):
                z = o.z0 + (x - k) * s if sg > 0 else o.z1 - (x - k) * s
                t.append((x, min(max(z, o.z0), o.z1)))
            q = [(k + (z - o.z0) / s if sg > 0 else k + (o.z1 - z) / s, z) for _, z in t]
            (xa, za), (xb, zb) = q
            if abs(zb - za) > 0.05:
                if xa > xb:
                    xa, za, xb, zb = xb, zb, xa, za
                F.f(col, [(xa, y, za - w), (xb, y, zb - w), (xb, y, zb + w), (xa, y, za + w)])
            k += p


def six_poor():      # L 153: the Six Poor Travellers: three storeys of plain pale cut stone, low windows of two lights, three wide gables
    R = [(-1744.5, 134.7), (-1742.2, 139.0), (-1743.0, 139.9), (-1740.8, 142.6), (-1744.3, 145.0), (-1752.3, 150.6), (-1757.3, 143.0), (-1756.8, 142.7)]
    F = Frame(R[5], R[6], R[2], 7.5)
    ST, SM, W, E = "se_stone", "#cfc9b8", F.W, 7.25
    block(F, E, 8.4, "se_brown", drop=2.4, rise=1.5, kind="x", tile="se_tile", left="se_render", right="se_render", gable="se_render")
    rear(F, R, 5.4, "se_brown", [(R[5], R[6])])
    xs = [W * 0.2, W * 0.5, W * 0.81]
    d = Op(xs[1], 1.3, 0.05, 2.35)
    lo = [Op(xs[0], 1.6, 0.85, 1.5), Op(xs[2], 1.3, 0.85, 1.5)]
    mid = [Op(xs[0], 1.5, 3.75, 1.0), Op(xs[1], 1.35, 3.85, 0.85), Op(xs[2], 1.3, 3.75, 1.0)]
    top = [Op(xs[0], 1.4, 5.75, 0.9), Op(xs[1], 1.15, 5.75, 0.9), Op(xs[2], 1.2, 5.75, 0.9)]
    F.wall(ST, 0, W, -0.6, E, [d] + lo + mid + top, t=0.2, reveal=SM)
    for o in lo + mid + top:
        for e in (-1, 1):
            l = Op(o.cx + e * (o.w / 4 + 0.02), o.w / 2 - 0.12, o.z0 + 0.05, o.h - 0.1)
            if not K.FAR:
                F.rect(("se_glass", K.rng.choice(["#000000", "#000000", "#ffb060"])), l.x0, l.x1, l.z0, l.z1, 0.2)
                lattice(F, l, 0.19)
        F.box(SM, o.cx - 0.07, o.cx + 0.07, o.z0, o.z1, -0.06, 0.2, "FLR")          # stone mullion and frame
        F.frame(o, SM, 0.2, 0.07, 0.1)
        if o not in lo:
            F.box(SM, o.x0 - 0.16, o.x1 + 0.16, o.z0 - 0.12, o.z0, 0.1)
            F.box("#b9b2a0", o.x0 - 0.12, o.x1 + 0.12, o.z0 - 0.2, o.z0 - 0.12, 0.05)
    # the open oak door in a plain frame, under a flat hood
    F.door(d, "#4a2c1c", 0.2, leaves=2, handle="#2a2520", panel="#54331f")
    for e in (-1, 1):
        F.box("#3d2417", d.cx + e * 0.6 - 0.06, d.cx + e * 0.6 + 0.06, 0.05, 2.4, -0.02, 0.2, "FLR")
    F.box("#aaa390", d.x0 - 0.05, d.x1 + 0.05, -0.3, 0.06, 0.12, 0.2)
    # string courses and the plinth
    for z, h, o in ((2.62, 0.2, 0.09), (5.0, 0.16, 0.08), (7.05, 0.2, 0.12)):
        F.box(SM, 0, W, z, z + h, o, always=True)
    F.box(SM, d.x0 - 0.16, d.x1 + 0.16, 2.5, 2.66, 0.2)
    F.box("#c2bba8", 0, d.x0 - 0.12, -0.6, 0.3, 0.07)
    F.box("#c2bba8", d.x1 + 0.12, W, -0.6, 0.3, 0.07)
    # plain tablets where the old inscriptions are, a small shield, and the name board
    for x, z, w, h in ((xs[1], 2.9, 0.95, 0.78), (xs[0], 3.05, 0.95, 0.42), (xs[1], 5.2, 0.8, 0.4)):
        F.box("#b9b19b", x - w / 2 - 0.05, x + w / 2 + 0.05, z - 0.05, z + h + 0.05, 0.02)
        F.box("#d3c6a4", x - w / 2, x + w / 2, z, z + h, 0.035)
    F.box("#d8d4c6", xs[2] - 0.2, xs[2] + 0.2, 3.02, 3.42, 0.04)
    F.box("#4a5a78", xs[2] - 0.12, xs[2] + 0.12, 3.12, 3.36, 0.05)
    F.box("#1c1d1f", d.x1 + 0.35, d.x1 + 1.25, 1.35, 1.95, 0.05)
    F.text("THE SIX POOR", d.x1 + 0.8, 1.76, 0.06, 0.09, "#d9b76a", 0.78)
    F.text("TRAVELLERS HOUSE", d.x1 + 0.8, 1.55, 0.06, 0.09, "#d9b76a", 0.78)
    for e in (-1, 1):                                           # two dark boot-scraper niches beside the door
        F.box("#26272a", d.cx + e * 0.98 - 0.11, d.cx + e * 0.98 + 0.11, 0.0, 0.32, 0.09)
    # three low gables standing on the parapet, stone copings, ball and urn finials
    g = W / 3
    for i in range(3):
        a, b, c = g * i + 0.04, g * (i + 1) - 0.04, g * (i + 0.5)
        h = 1.62 if i == 1 else 1.4
        F.f(ST, [(a, 0, E), (b, 0, E), (c, 0, E + h)])
        F.f(ST, [(b, 0.36, E), (a, 0.36, E), (c, 0.36, E + h)])
        for s in (a, b):
            F.beam(SM, (s, 0.17, E + 0.02), (c, 0.17, E + h + 0.03), 0.15, 0.48, always=True)
        F.box(SM, c - 0.13, c + 0.13, E + h - 0.02, E + h + 0.2, 0.06, 0.38, "FKLRT")
        F.cyl(SM, c, 0.17, E + h + 0.2, E + h + 0.34, 0.06, 0.15, 8, cap=False)
        F.cyl(SM, c, 0.17, E + h + 0.34, E + h + 0.52, 0.15, 0.03, 8)
        if i == 1:                                              # a carved oval on the middle one
            F.disc("#b4ab94", c, E + 0.62, 0.4, 0.3, 0.05, 18)
            F.disc("#d8d2c0", c, E + 0.62, 0.32, 0.23, 0.075, 18, 0.03)
            F.disc("#a79e88", c, E + 0.62, 0.15, 0.13, 0.095, 10, 0.02)
    for x in (0.0, g, 2 * g, W):
        F.box(SM, max(0.0, x - 0.2), min(W, x + 0.2), E, E + 0.2, 0.08, 0.4, "FKLRT")
    for x in (0.12, W - 0.12):
        F.pipe(x, 0.1, 6.95)
    F.chimney("se_brown", W * 0.5, 5.6, E + 0.8, E + 3.4, 1.4, 0.8, 4)


# ============================================================================== north-east side, past the Six Poor Travellers

def carriage_house():  # L 165: five bays of yellow-brown brick over round arches and black carriage doors
    R = [(-1752.3, 150.6), (-1748.1, 157.3), (-1745.5, 161.5), (-1737.6, 155.8), (-1740.2, 151.7), (-1744.3, 145.0)]
    F = Frame(R[0], R[2], R[3], 7.6)
    W, BR, E = F.W, "se_yellow", 9.0
    block(F, E, 9.4, BR, drop=2.2, rise=1.6)
    k = W / 12.85
    ar = [Op(1.45 * k, 0.95, 0.95, 1.5, "round"), Op(3.0 * k, 0.95, 0.95, 1.5, "round"), Op(4.75 * k, 0.95, 0.12, 2.33, "round"), Op(9.55 * k, 0.95, 0.12, 2.33, "round"), Op(11.6 * k, 0.95, 0.95, 1.5, "round")]
    car = Op(7.15 * k, 2.6, -0.02, 2.75)
    F.wall(BR, 0, W, -0.6, 3.5, ar + [car], t=0.2)
    for i in (0, 1, 4):
        F.sash(ar[i], WHITE, 2, 3, WHITE, t=0.2)
        F.surround(Op(ar[i].cx, 0.95, 0.95, 1.4), WHITE, 0.03, 0.02, sill=False)
    F.door(ar[2], "#d8d3c4", 0.2, glazed=0.0)
    F.door(ar[3], "#a9b79a", 0.2, panel="#b4c2a6", handle="#2a2a2a")
    F.door(car, "#17181a", 0.16, leaves=2, handle="#3a3a3a")
    if not K.FAR:
        for i in range(1, 16):                                 # plank joints
            x = car.x0 + car.w * i / 16
            F.rect("#0c0d0e", x - 0.012, x + 0.012, 0.0, 2.72, 0.115)
    F.surround(car, WHITE, 0.17, 0.06, sill=False)
    F.box(WHITE, car.x0 - 0.2, car.x1 + 0.2, car.z1 + 0.15, car.z1 + 0.28, 0.12)
    for o in ar:
        F.arch_band("se_brown", o, 0.24, 0.025, foot=False)
        F.arch_band("#b9ad90", o, 0.05, 0.03, foot=False)
    x = 0.0
    for o in sorted(ar + [car], key=lambda v: v.cx) + [None]:   # white string at the springing, black foot
        b = W if o is None else o.x0 - (0.2 if o is car else 0.0)
        if b - x > 0.05:
            F.box(WHITE, x, b, 2.42, 2.52, 0.05)
            F.box("#1d1f22", x, b, -0.6, 0.78, 0.025)
        x = W if o is None else o.x1 + (0.2 if o is car else 0.0)
    for o in ar[:2] + [ar[4]]:
        F.box("#1d1f22", o.x0, o.x1, -0.6, 0.78, 0.025)
    for o in ar[2:4]:
        F.box("#b7b2a4", o.x0 - 0.12, o.x1 + 0.12, -0.3, 0.12, 0.3, 0.2)
    xs = [1.75 * k, 4.75 * k, 7.0 * k, 9.95 * k, 11.7 * k]
    sashes(F, BR, 0, W, 3.5, E, [(4.05, 1.6, xs, 1.0, 2, 3), (6.75, 1.3, xs[:1] + xs[2:], 1.0, 2, 3)], head="se_stock", sill=WHITE)
    F.box("se_brown", xs[1] - 0.5, xs[1] + 0.5, 6.75, 8.05, 0.012)
    F.box(WHITE, xs[1] - 0.6, xs[1] + 0.6, 6.65, 6.75, 0.09)
    F.box("se_stock", xs[1] - 0.6, xs[1] + 0.6, 8.05, 8.31, 0.03)
    parapet(F, BR, 0, W, E, 0.28)
    F.beam(IRON, (5.95 * k, 0, 5.4), (5.95 * k, -0.95, 5.4), 0.05)
    F.box(IRON, 5.95 * k - 0.03, 5.95 * k + 0.03, 4.0, 5.6, 0.05)
    F.pipe(W - 0.1, 0.1, E - 0.3)
    F.chimney("se_plain", 1.0, 3.4, E, E + 2.2, 0.9, 0.8, 2)


def _providence(F, S, W, SW, street_right, shop):
    """The street face F and lane face S of one of the two matching corner blocks; `street_right`: the lane corner is at the
    right-hand end of the street face (so at the left-hand end of the lane face)."""
    BR, WH, E = "se_plain", "#efede4", 10.8
    b0, b1 = 4.2, 4.6                                          # the white band over the ground floor
    nT = []
    for G, x0, x1, xs in ((F, 0.0, W, [W * 0.3, W * 0.72]), (S, 0.0, SW, [SW * f for f in ((0.17, 0.5, 0.83) if street_right else (0.17, 0.5, 0.83))])):
        lane = G is S
        tall = [Op(x, 1.05, 4.75, 2.6) for i, x in enumerate(xs) if not (lane and i == 1)]
        low = [Op(xs[1], 1.0, 5.15, 1.6)] if lane else []
        top = [Op(x, 1.05, 8.55, 1.35) for x in xs]
        G.wall(BR, x0, x1, b1, E, tall + low + top, t=0.16)
        for o in tall:
            G.sash(o, WHITE, 1, 3, None, t=0.16)
        for o in low + top:
            G.sash(o, WHITE, 1, 1, WHITE, t=0.16)
        for o in tall + low:
            G.surround(o, WH, 0.24, 0.07, sill=o in low)
            G.cornice(WH, o.x0 - 0.3, o.x1 + 0.3, o.z1 + 0.24, [(0.14, 0.12), (0.26, 0.1)])
        G.box(WH, x0, x1, b0, b1, 0.12, always=True)
        G.box("#f6f4ec", x0 - 0.05, x1 + 0.05, b1 - 0.1, b1, 0.26)
        G.box(WH, x0, x1, 8.2, 8.38, 0.06)
        for o in tall:                                          # white slab, iron rail and scroll brackets
            a, b = o.x0 - 0.62, o.x1 + 0.62
            G.box(WH, a, b, 4.55, 4.72, 0.75, always=True)
            G.railing(a + 0.05, b - 0.05, 4.72, 0.85, 0.7, "#1f2428", gap=0.16, floor=False)
            if not K.FAR:
                n = 7
                for i in range(n):
                    c = a + 0.2 + (b - a - 0.4) * i / (n - 1)
                    G.disc("#1f2428", c, 4.98, 0.09, 0.13, 0.715, 6, 0.02)
                    G.disc("#1f2428", c, 5.32, 0.07, 0.07, 0.715, 5, 0.02)
                for x in (a + 0.25, b - 0.25):
                    G.beam("#1f2428", (x, -0.03, 4.1), (x, -0.62, 4.5), 0.09)
                    G.beam("#1f2428", (x, -0.05, 4.5), (x, -0.62, 4.52), 0.07)
        G.cornice(WH, x0, x1, E - 0.42, [(0.1, 0.16), (0.3, 0.12), (0.46, 0.14)])
        for x, d in ((x0, 1), (x1, -1)):
            G.quoins(WH, x, b1 + 0.02, 8.18, d, 0.07, 0.62, 0.42, 0.36)
            G.quoins(WH, x, 8.4, E - 0.45, d, 0.07, 0.62, 0.42, 0.36)
    return E, b0


def providence_north():  # L 178: corner block with a turquoise cafe, and the low shop beside it
    R = [(-1735.2, 159.5), (-1738.2, 161.5), (-1740.0, 158.8), (-1744.9, 162.3), (-1746.2, 163.0), (-1744.2, 166.5), (-1743.4, 165.9), (-1739.5, 172.5), (-1731.0, 166.5)]
    Y = 7.82
    F, S, L = Frame(R[6], R[7], R[8], Y), Frame(R[7], R[8], R[6], Y), Frame(R[4], R[5], R[3], Y - 0.08)
    W, SW, BR, TQ, WH = F.W, S.W, "se_plain", "#7ccfc4", "#efede4"
    E, b0 = _providence(F, S, W, SW, True, True)
    q = [R[6], R[7], R[8], R[0], R[1], R[2]]
    body(BR, q, Y - 2.4, Y + E, skip=[(R[6], R[7]), (R[7], R[8])])
    roof("ch_slate", BR, [R[6], R[7], R[8], (-1735.0, 159.7)], Y + E, 1.5, "hip", 0.0)
    body("se_brown", [R[2], R[3], R[4], R[5], R[6]], Y - 2.2, Y + 3.9, skip=[(R[4], R[5])], cap=FLAT)
    L.shopfront(0, L.W, 3.75, TQ, "#8ad8ce", [("w", 1.6, (3, 2)), ("d", 0.9)], "", trim="#93dcd3", back="#9c7a5a", fh=0.55, goods=["#e8d8b8", "#c86a4a", "#7a9a6a"])
    F.shopfront(0, W - 0.75, b0 - 0.12, TQ, "#8ad8ce", [("w", 1.9, (2, 1)), ("w", 1.9, (2, 1)), ("d", 1.0)], "THE CORNER CAFE", "#5a4a2c", fh=0.55, size=0.32, trim="#93dcd3", cornice="#2a2d30", back="#9c7a5a", riser=0.7,
                goods=["#e8d8b8", "#c86a4a", "#7a9a6a", "#f0ece0"])
    F.wall(BR, W - 0.75, W, -0.6, b0)
    F.quoins(WH, W, 0.1, b0 - 0.05, -1, 0.07, 0.62, 0.42, 0.36)
    # lane side: open cafe window, arched white doorway, small shop window
    o = [Op(SW * 0.17, 2.1, 0.95, 2.3), Op(SW * 0.83, 1.9, 0.95, 2.2)]
    d = Op(SW * 0.5, 1.05, 0.05, 2.35, "round")
    S.wall(BR, 0, SW, -1.0, b0, o + [d], t=0.18)
    for v in o:
        S.display(v, 0.18, "#8a6a4c", ["#e8d8b8", "#c86a4a", "#7a9a6a"], 0.9)
        S.frame(v, TQ, 0.18, 0.09, 0.1)
        S.bars(v, TQ, 0.18, 2, 0, 0.06, 0.06)
        S.box(TQ, v.x0, v.x1, v.z1 - 0.62, v.z1 - 0.54, -0.1, 0.18, "FTB")
        S.surround(v, TQ, 0.1, 0.05)
    S.door(d, TQ, 0.18, glazed=0.5)
    S.arch_band(WH, d, 0.42, 0.09)
    S.arch_band("#dcd9cc", d, 0.14, 0.14)
    S.cornice(WH, d.cx - 1.05, d.cx + 1.05, 3.55, [(0.14, 0.3), (0.3, 0.14)])
    S.quoins(WH, 0, 0.1, b0 - 0.05, 1, 0.07, 0.62, 0.42, 0.36)
    S.quoins(WH, SW, 0.1, b0 - 0.05, -1, 0.07, 0.62, 0.42, 0.36)
    S.box("#e9e7dd", 1.55 - 1.0, 1.55 + 0.6, 3.72, 3.98, 0.05)   # the lane's name plate
    S.text("LA PROVIDENCE", 1.35, 3.85, 0.06, 0.14, "#2a2a28", 1.4)
    F.chimney(BR, 0.7, 3.0, E, E + 1.7, 0.8, 1.2, 4)
    S.chimney(BR, SW * 0.72, 1.6, E, E + 1.7, 1.2, 0.8, 4)


def providence_south():  # L 201: the matching block, a house front behind spiked railings
    R = [(-1735.3, 182.0), (-1731.2, 189.2), (-1723.8, 184.3), (-1721.9, 183.1), (-1723.2, 180.9), (-1717.8, 177.4), (-1721.5, 171.6), (-1725.8, 174.6), (-1725.2, 175.5)]
    Y = 7.9
    F0 = Frame(R[0], R[1], R[2], Y)
    lk = 1.15                                                   # the low white link takes the right-hand end
    F, S = Frame(R[0], back(F0, F0.W - lk, 0), R[2], Y), Frame(R[0], R[8], R[1], Y)
    W, SW, BR, WH = F.W, S.W, "se_plain", "#efede4"
    E, b0 = _providence(F, S, W, SW, False, False)
    P = back(F0, F0.W - lk, 0)
    D = back(F0, F0.W - lk, 9.0)
    body(BR, [R[0], P, D, R[8]], Y - 1.4, Y + E, skip=[(R[0], P), (R[0], R[8])])
    roof("ch_slate", BR, [R[0], P, D, R[8]], Y + E, 1.5, "hip", 0.0)
    rear(F0, R, 6.2, "se_brown", [(R[0], R[1]), (R[0], R[8])], drop=1.4)
    for G, w, xs in ((F, W, [W * 0.3, W * 0.72]), (S, SW, [SW * 0.17, SW * 0.83])):
        o = [Op(x, 1.05, 1.05, 2.35) for x in xs]
        d = [Op(SW * 0.5, 1.05, 0.05, 2.35, "round")] if G is S else []
        G.wall(BR, 0, w, -1.0, b0, o + d, t=0.16)
        for v in o:
            G.sash(v, WHITE, 1, 2, WHITE, t=0.16)
            G.surround(v, WH, 0.2, 0.08)
        for v in d:
            G.door(v, "#4e5a44", 0.16)
            G.arch_band(WH, v, 0.4, 0.09)
            G.cornice(WH, v.cx - 1.0, v.cx + 1.0, 3.5, [(0.14, 0.3), (0.3, 0.14)])
        G.box("#e6e3d6", 0, w, -0.8, 0.75, 0.05)
        for x, e in ((0, 1), (w, -1)):
            G.quoins(WH, x, 0.8, b0 - 0.05, e, 0.07, 0.62, 0.42, 0.36)
    # railings on a low kerb round the corner, tight to the house so the footway stays open
    F.box("#c9c4b4", -0.6, W, -0.4, 0.14, 0.68, -0.52, "FKLRT")
    F.spikes(-0.6, W, 0.14, 1.1, -0.6)
    S.box("#c9c4b4", SW * 0.58, SW + 0.6, -0.4, 0.14, 0.68, -0.52, "FKLRT")
    S.spikes(SW * 0.58, SW + 0.6, 0.14, 1.1, -0.6)
    # the white link with its door
    L = Frame(P, R[1], R[2], Y)
    d = Op(lk * 0.52, 0.72, 0.1, 2.0)
    L.wall("se_render", 0, L.W, -0.6, 4.55, [d], t=0.2)
    L.door(d, "#8f9672", 0.2, light=0.35)
    L.surround(d, WH, 0.13, 0.07, sill=False)
    L.box(WH, d.cx - 0.12, d.cx + 0.12, d.z1 + 0.12, d.z1 + 0.62, 0.16)       # a carved keystone
    L.cornice(WH, 0, L.W, 2.95, [(0.1, 0.1), (0.2, 0.08)], ret=False)
    L.cornice(WH, 0, L.W, 3.8, [(0.12, 0.14), (0.26, 0.12), (0.34, 0.1)], ret=False)
    L.box(WH, 0, L.W, 4.16, 4.55, 0.05, 0.4, "FKLRT", always=True)
    L.box(WH, 0.12, L.W - 0.12, 4.55, 4.72, 0.0, 0.35, "FKLRT")
    K.face("se_render", [L.at(L.W, 0, 3.0), L.at(L.W, 3, 3.0), L.at(L.W, 3, 4.55), L.at(L.W, 0, 4.55)])
    K.face("se_render", [L.at(0, 0, 4.55), L.at(L.W, 0, 4.55), L.at(L.W, 3, 4.55), L.at(0, 3, 4.55)])
    F.chimney(BR, W - 0.7, 3.0, E, E + 1.7, 0.8, 1.2, 4)


def plates(F, cs, w, rows, y=0.0):
    """Cheap white-framed windows standing on a wall: rows = [(sill, height)]."""
    for z, h in rows:
        for c in cs:
            if not K.FAR:
                F.rect("#e9e7df", c - w / 2 - 0.09, c + w / 2 + 0.09, z - 0.1, z + h + 0.09, y - 0.025)
            F.rect(("se_glass", K.rng.choice(["#000000", "#000000", "#ffb060"])), c - w / 2, c + w / 2, z, z + h, y - 0.045)
            if not K.FAR:
                F.rect("#e9e7df", c - 0.03, c + 0.03, z, z + h, y - 0.06)
                F.rect("#e9e7df", c - w / 2, c + w / 2, z + h * 0.5 - 0.03, z + h * 0.5 + 0.03, y - 0.06)


def lane_range():    # La Providence: the long red-orange brick range down the lane and the one across its end, two storeys
    R = [(-1731.0, 166.5), (-1696.0, 134.7), (-1682.0, 152.7), (-1704.1, 168.1), (-1697.8, 177.0), (-1675.9, 160.5), (-1673.1, 164.7), (-1666.1, 158.4), (-1693.0, 122.9), (-1735.8, 158.5), (-1735.2, 159.5)]
    BR, WH = "se_range", "#efede4"
    L = Frame(R[0], R[1], (-1717.0, 149.0), 0.0)
    dep = lambda x: 9.15 - 0.043 * x                           # the mapped range narrows along its length
    n = 1 if L.loc(R[0])[0] < 1 else -1
    X = (lambda x: x) if n > 0 else (lambda x: L.W - x)
    cut = [0.0, L.W * 0.36, L.W * 0.7, L.W]
    for i, y0 in enumerate((7.5, 6.95, 6.35)):                 # it steps down with the ground
        a, b = cut[i], cut[i + 1]
        G = Frame(back(L, X(a), 0), back(L, X(b), 0), (-1717.0, 149.0), y0)
        E = 5.75
        q = [back(L, X(a), 0), back(L, X(b), 0), back(L, X(b), dep(b)), back(L, X(a), dep(a))]
        body(BR, q, 3.6, y0 + E, skip=[(q[0], q[1])], cap=FLAT)
        k = int(G.W / 2.9)
        cs = bays(0, G.W, k)
        ops = [Op(c, 0.95, 0.05, 2.35) if j % 5 == 2 else Op(c, 0.95, 0.95, 1.45) for j, c in enumerate(cs)]
        up = [Op(c, 0.95, 3.6, 1.35) for c in cs]
        G.wall(BR, 0, G.W, -1.6, E, ops + up, t=0.12)
        for j, o in enumerate(ops):
            if j % 5 == 2:
                G.door(o, "#e8e6de", 0.12, glazed=0.4, light=0.3)
                G.box(WH, o.x0 - 0.2, o.x1 + 0.2, o.z1 + 0.05, o.z1 + 0.15, 0.4)
            else:
                G.sash(o, WHITE, 1, 1, "#d8d2c2", t=0.12, head="se_rub")
        for o in up:
            G.sash(o, WHITE, 1, 1, "#d8d2c2", t=0.12, head="se_rub")
        G.box("se_rub", 0, G.W, 3.05, 3.17, 0.04)
        G.box("#cfc8b6", -0.03, G.W + 0.03, E, E + 0.1, 0.07, 0.3, "FKLRTB", always=True)
    # across the end: seven bays under a tiled hip, the middle three under a small gable
    A = Frame(R[1], R[2], (-1680.0, 140.0), 6.45)
    body(BR, [R[1], R[2], R[5], R[6], R[7], R[8]], 3.6, A.y0 + 5.8, skip=[(R[1], R[2])], cap=FLAT)
    q = [back(A, -0.3, -0.3), back(A, A.W + 0.3, -0.3), back(A, A.W + 0.3, 9.0), back(A, -0.3, 9.0)]
    roof("se_tile", BR, q, A.y0 + 5.8, 2.3, "hip", 0.0)
    cs = bays(0, A.W, 7)
    d = Op(cs[3], 1.3, 0.05, 2.4)
    ops = [Op(c, 1.0, 0.95, 1.45) for c in cs[:3] + cs[4:]]
    up = [Op(c, 1.0, 3.65, 1.35) for c in cs]
    A.wall(BR, 0, A.W, -1.6, 5.8, ops + up + [d], t=0.12)
    for o in ops + up:
        A.sash(o, WHITE, 1, 1, "#d8d2c2", t=0.12, head="se_rub")
    A.door(d, "#e8e6de", 0.12, glazed=0.5, leaves=2, light=0.3)
    A.box(WH, d.x0 - 0.35, d.x1 + 0.35, 2.55, 2.7, 0.55, always=True)
    A.box(WH, -0.3, A.W + 0.3, 5.68, 5.84, 0.34, 0.0, "FLRTB", always=True)
    a, b, c = cs[2] - 1.5, cs[4] + 1.5, cs[3]
    A.f(BR, [(a, -0.36, 5.84), (b, -0.36, 5.84), (c, -0.36, 7.35)])
    for s in (a, b):
        A.beam(WH, (s, -0.36, 5.86), (c, -0.36, 7.4), 0.14, 0.12, always=True)
        p = [(s, -0.4, 5.84), (s, 4.0, 5.84), (c, 4.0, 7.4), (c, -0.4, 7.4)]
        A.f("se_tile", p if s > c else p[::-1])
    A.disc(WH, c, 6.4, 0.32, 0.32, 0.4, 14)
    # the return towards the street
    B = Frame(R[2], R[3], R[5], 6.5)
    body(BR, [R[2], R[3], R[4], R[5]], 3.6, B.y0 + 5.7, skip=[(R[2], R[3])], cap=FLAT)
    cs = bays(0, B.W, 9)
    B.wall(BR, 0, B.W, -2.4, 5.7)
    plates(B, cs, 0.95, [(0.95, 1.45), (3.6, 1.35)])
    B.box("#cfc8b6", 0, B.W, 5.7, 5.8, 0.07, 0.3, "FKLRTB", always=True)
    C = Frame(R[3], R[4], R[5], 6.5)
    plates(C, bays(0, C.W, 3), 0.95, [(0.95, 1.45), (3.6, 1.35)])


def offices():       # L 209: one outline, two fronts: four bays over a white ground floor, and two tall brick arches set back
    R = [(-1731.2, 189.2), (-1732.2, 189.7), (-1728.6, 196.5), (-1727.8, 196.0), (-1723.9, 202.1), (-1715.4, 195.7), (-1711.2, 192.5), (-1704.9, 187.9), (-1709.6, 181.9),
         (-1713.2, 184.4), (-1715.9, 186.3), (-1717.3, 184.3), (-1722.1, 187.3), (-1723.8, 184.3)]
    F, G = Frame(R[1], R[2], R[5], 7.92), Frame(R[3], R[4], R[5], 7.9)
    BR, WH = "se_dark", "se_render"
    W, E = F.W, 8.0
    block(F, E, 8.2, BR, drop=1.6, rise=1.4)
    d = Op(W - 0.95, 1.0, 0.05, 2.55)
    lo = [Op(W * f, 0.95, 1.0, 1.5) for f in (0.14, 0.36, 0.58)]
    F.wall("#bdb9ae", 0, W, -0.6, 3.45, lo + [d], t=0.18)
    F.rustic(WH, 0, d.x0 - 0.25, 0.3, 3.05, lo, 0.39, 0.035, 0.04)
    F.box(WH, d.x1, W, -0.6, 3.05, 0.03)
    F.box("#e2e0d8", 0, W, -0.6, 0.3, 0.06)
    F.cornice("#f1efe8", 0, W, 3.05, [(0.04, 0.3), (0.14, 0.1)], ret=False)
    for o in lo:
        F.sash(o, WHITE, 2, 3, WHITE, t=0.18)
    F.door(d, "#8f9672", 0.18, panel="#9aa17c", light=0.42)
    for e in (-1, 1):
        F.box("#f1efe8", d.cx + e * 0.68 - 0.14, d.cx + e * 0.68 + 0.14, -0.2, 2.65, 0.16)
        F.box("#f1efe8", d.cx + e * 0.68 - 0.17, d.cx + e * 0.68 + 0.17, 2.5, 2.68, 0.22)
    F.cornice("#f1efe8", d.cx - 0.9, d.cx + 0.9, 2.65, [(0.18, 0.22), (0.34, 0.12)])
    F.dentils("#f1efe8", d.cx - 0.85, d.cx + 0.85, 2.78, 0.26, 0.09, 0.07, 0.17)
    xs = [W * f for f in (0.15, 0.385, 0.62, 0.855)]
    sashes(F, BR, 0, W, 3.45, E, [(3.72, 1.45, xs, 0.92, 2, 3), (5.95, 1.15, xs, 0.92, 2, 3)], head="se_rub", sill=WHITE)
    F.box("se_rub", 0, W, 7.35, 7.44, 0.06)
    F.box("#4a2f28", 0, W, 7.44, 7.62, 0.12)
    F.dentils("se_rub", 0, W, 7.45, 0.2, 0.15, 0.1, 0.24)
    F.box("#4a2f28", 0, W, 7.62, 7.72, 0.3)
    parapet(F, BR, 0, W, E, 0.45, "#e4e1d8")
    # (b) set back: tall round-arched recesses, very tall ground sashes, area railings on the street line
    w, e, s = G.W, 7.5, 1.0
    block(G, e, 8.0, BR, drop=1.6, rise=1.0, y=s, kind="hip")
    rc = [Op(w * 0.29, 2.15, 0.0, 5.75, "round"), Op(w * 0.72, 2.15, 0.0, 5.75, "round")]
    B = Frame(back(G, 0, s), back(G, w, s), R[5], 7.9)
    B.wall(BR, 0, w, -1.2, e, rc, t=0.14)
    if not K.FAR:
        for o in rc:
            lo2 = [Op(o.cx, 1.15, 1.35, 2.35), Op(o.cx, 1.1, 4.7, 1.25)]
            K_ops = lo2
            B.wall(BR, o.x0, o.x1, 0.0, 5.75, K_ops, y=0.14, t=0.12)
            B.f(BR, [(x, 0.14, z) for x, z in o.curve()])
            for v in lo2:
                B.sash(v, WHITE, 2, 4 if v is lo2[0] else 1, WHITE, y=0.14, t=0.12, head=None)
            B.arch_band("se_rub", o, 0.24, 0.02, foot=False)
            for sd in (-1, 1):
                B.box(WHITE, o.cx + sd * 1.33 - 0.25, o.cx + sd * 1.33 + 0.25, 5.62, 5.78, 0.05)
    else:
        for o in rc:
            for z0, h in ((1.35, 2.35), (4.7, 1.25)):
                B.rect(("se_glass", "#000000"), o.cx - 0.5, o.cx + 0.5, z0, z0 + h, -0.03)
    B.box("#efece2", 0, w, e - 0.3, e, 0.3, 0.1, "FLRTB", always=True)
    for x, m in ((0.0, "se_dark"), (w, "se_patch")):             # returns of the neighbours at the set-back
        q = [(x, 0, -0.6), (x, s, -0.6), (x, s, e), (x, 0, e)]
        G.f(m, q if x == 0.0 else q[::-1])
        G.f(m, q[::-1] if x == 0.0 else q)
    G.box("#b9b3a4", 0, w, -0.5, 0.1, 0.0, 0.16, "FKT")
    G.spikes(0.05, w - 0.05, 0.1, 1.15, 0.08)
    rear(F, R, 5.6, "se_brown", [(R[1], R[2]), (R[2], R[3]), (R[3], R[4]), (R[0], R[1])])


def brewers():       # L 224: one brown-orange front over a royal blue newsagent and the cream Two Brewers
    R = [(-1724.7, 202.6), (-1723.9, 202.1), (-1715.4, 195.7), (-1711.2, 192.5), (-1704.9, 187.9), (-1700.8, 192.2), (-1704.4, 196.6), (-1709.9, 204.2), (-1718.8, 211.8), (-1721.9, 207.1)]
    F = Frame(R[0], R[8], R[4], 7.88)
    BR, W, E, h = "se_brew", F.W, 8.3, 0.505
    block(F, E, 8.4, BR, drop=2.0, rise=1.5, kind="x")
    rear(F, R, 4.4, "se_brown", [(R[0], R[1]), (R[0], R[9]), (R[9], R[8])])
    m = W * h
    BL, CR = "#1d387c", "#dcd8b8"
    F.shopfront(0, m, 3.3, BL, "#22418a", [("d", 0.85), ("w", 2.0), ("d", 0.95)], "NEWSAGENT", "#e8d9a0", fh=0.44, size=0.3, trim="#264690", back="#c8c0b4", riser=0.75, goods=["#e8e4dc", "#c84a3a", "#e0c040", "#4a8ac0", "#8ac08a"])
    F.shopfront(m, W, 3.35, CR, "#d6dcc0", [("d", 0.85), ("w", 2.2, (3, 1)), ("d", 0.85)], "THE TWO BREWERS", "#c79a34", fh=0.42, size=0.25, trim="#ebe8d2", cornice="#c9c7a8", back="#5a3a28", riser=0.95, dcol="#26282a",
                goods=["#a8743c", "#d8b070", "#6a4a30"])
    F.box("#232527", m, W, 3.35, 3.52, 0.34, 0.0)
    xs = bays(0, m, 2, 1.45) + bays(m, W, 2, 1.45)
    o = sashes(F, BR, 0, W, 3.3, E, [(3.95, 1.45, xs, 1.0, 2, 3), (6.2, 1.25, xs, 1.0, 2, 3)], head="se_rub", sill=WHITE)
    for v in o[2:4]:
        F.railing(v.x0 - 0.12, v.x1 + 0.12, 3.76, 0.22, 0.26, gap=0.18)
    parapet(F, BR, 0, W, E, 0.3)
    F.hanging(m + 2.6, 6.3, 0.3, 0.9, 1.15, "#8c2f2a", "TWO BREWERS", "#eadfc0", 0.12, "#5a1c1a", art=[("#d8c8a0", 0.3, 0.3, 0.08, 10), ("#7a4a2a", 0.13, 0.2, 0.08, 6)])
    F.pipe(0.1, 0.1, E - 0.2)
    F.chimney(BR, W - 0.5, 3.6, E, E + 2.4, 0.7, 1.3, 3)
    F.cyl("#a8aaac", m, 1.6, E + 0.6, E + 5.4, 0.04, n=5)        # the tall mast aerial
    if not K.FAR:
        for i in range(5):
            F.beam("#a8aaac", (m - 0.35, 1.6, E + 4.2 + i * 0.25), (m + 0.35, 1.6, E + 4.2 + i * 0.25), 0.025)


def old_house():     # L 235: three bays, steep tiled roof with one pedimented dormer, a white door case
    R = [(-1709.9, 204.2), (-1704.7, 210.5), (-1714.5, 217.2), (-1718.8, 211.8)]
    F = Frame(R[3], R[2], R[0], 7.82)
    BR, W, E = "se_soft", F.W, 5.9
    q = block(F, E, 10.6, BR, drop=2.0, rise=3.4, kind="x", tile="se_tile", over=0.1)
    xs = [W * 0.18, W * 0.5, W * 0.83]
    lo = [Op(xs[0], 1.05, 0.95, 1.8), Op(xs[1], 1.05, 0.95, 1.8)]
    d = Op(xs[2] - 0.02, 0.95, 0.15, 2.25)
    F.wall(BR, 0, W, -0.6, 3.3, lo + [d], t=0.14)
    for o in lo:
        F.sash(o, WHITE, 3, 4, "#6a5148", t=0.14, head="se_rub")
    F.door(d, "#1c1e22", 0.14, light=0.0)
    for e in (-1, 1):
        F.box(WHITE, d.cx + e * 0.66 - 0.16, d.cx + e * 0.66 + 0.16, 0.0, 2.6, 0.2)
    F.box(WHITE, d.x0 - 0.33, d.x1 + 0.33, 2.4, 2.78, 0.2)
    F.cornice(WHITE, d.cx - 0.9, d.cx + 0.9, 2.78, [(0.3, 0.1), (0.4, 0.08)])
    F.box("#2a2c2e", d.cx - 0.85, d.cx + 0.85, -0.4, 0.35, 0.22, 0.0, "FLR")
    F.box("#b7b2a4", d.x0 - 0.05, d.x1 + 0.05, -0.3, 0.15, 0.42, 0.14)
    o = sashes(F, BR, 0, W, 3.3, E, [(4.0, 1.4, xs, 1.0, 3, 3)], sill="#6a5148")
    for v in o:
        F.box("se_rub", v.x0, v.x1, 3.5, 3.78, 0.03)
    F.box("#5a5f62", 0, W, E - 0.02, E + 0.14, 0.42, 0.1, "FLRTB", always=True)
    F.box("#3a3633", 0, W, E - 0.12, E - 0.02, 0.3)
    F.dentils("se_brown", 0, W, E - 0.24, 0.16, 0.12, 0.11, 0.26)
    c, z = xs[1], E + 0.45                                      # dormer: three lights under a white pediment
    F.box(WHITE, c - 0.95, c + 0.95, z, z + 1.05, -0.7, 2.6, "FLR", always=True)
    if not K.FAR:
        for i in range(3):
            v = Op(c - 0.58 + i * 0.58, 0.5, z + 0.12, 0.82)
            F.rect(("se_glass", "#ffb060"), v.x0, v.x1, v.z0, v.z1, 0.685)
            F.bars(v, WHITE, 0.685, 1, 2, 0.03, 0.01)
    else:
        F.rect(("se_glass", "#000000"), c - 0.8, c + 0.8, z + 0.12, z + 0.94, 0.66)
    F.f(WHITE, [(c - 1.1, 0.62, z + 1.05), (c + 1.1, 0.62, z + 1.05), (c, 0.62, z + 1.8)])
    for sg in (-1, 1):
        p = [(c + sg * 1.16, 0.55, z + 1.0), (c + sg * 1.16, 3.2, z + 1.0), (c, 3.2, z + 1.86), (c, 0.55, z + 1.86)]
        F.f("se_tile", p if sg > 0 else p[::-1])
        F.beam(WHITE, (c + sg * 1.14, 0.56, z + 1.02), (c, 0.56, z + 1.83), 0.1, 0.08)
    F.chimney("se_plain", 0.4, 3.0, E, E + 3.7, 0.7, 1.4, 3)
    F.chimney("se_plain", W - 0.3, 3.4, E, E + 3.5, 0.6, 3.0, 2)
    F.lantern(W * 0.68, 4.75, 0.55)
    F.pipe(W - 0.08, 0.2, E - 0.3)


def comics():        # L 242: modern block in an old manner: long black shopfront that sweeps round the right-hand corner
    R = [(-1703.9, 228.5), (-1701.8, 227.5), (-1700.0, 225.5), (-1700.4, 223.8), (-1706.0, 218.1), (-1699.8, 212.9), (-1702.8, 208.9), (-1703.8, 209.9), (-1704.7, 210.5),
         (-1714.5, 217.2), (-1705.4, 228.1)]
    F = Frame(R[9], R[10], R[4], 7.62)
    BR, E, BK = "se_modern", 8.8, "#1b1c1e"
    top = 3.5
    W = F.W - 0.7                                                # where the flat front ends and the curve begins
    P0 = back(F, W, 0)
    P1 = K._mid(R[3], R[4], 0.12)
    run = K.smooth([P0, R[10], R[0], R[1], R[2], R[3], P1], 3)
    T = sum(math.hypot(q[0] - p[0], q[1] - p[1]) for p, q in zip(run, run[1:]))
    # one flat facet in the middle carries the sashes; the rest are short, so the wall reads as a curve
    s0 = T * 0.5 - 0.62
    k = 6 if not K.FAR else 3
    at = [s0 * i / k for i in range(k + 1)] + [s0 + 1.24 + (T - s0 - 1.24) * i / k for i in range(k + 1)]
    c = [K.walk(run, d) for d in at]
    body(BR, [R[9], P0] + c[1:] + [R[4], R[5], R[6], R[7], R[8]], F.y0 - 1.6, F.y0 + E, skip=[(R[9], P0)] + list(zip(c, c[1:])))
    roof("ch_slate", BR, [R[9], R[10], (-1700.9, 223.6), (-1706.6, 211.8)], F.y0 + E, 1.8, "hip", 0.0)
    K.face(FLAT, [K.wpt(*p, F.y0 + E - 0.02) for p in K._ccw([R[9], P0] + c[1:] + [R[4], R[5], R[6], R[7], R[8]])])
    g = Op(1.5, 1.9, 0.02, 2.55)                                 # the passage gate at the left-hand end
    F.wall(BK, 0, 2.75, -0.6, top - 0.6, [g], t=0.5)
    F.rect("#3a3430", g.x0, g.x1, g.z0, g.z1, 0.5) if not K.FAR else None
    F.spikes(g.x0, g.x1, 0.06, 2.3, 0.3, "#2f3a40", 0.13)
    F.box("#26282a", 0, 2.75, top - 0.6, top - 0.16, 0.12)
    F.box(BK, 0, 2.75, top - 0.16, top, 0.3)
    goods = ["#d84a3a", "#3a6ac0", "#e8c040", "#f0ece4", "#7a4aa0", "#4aa06a", "#e07ab0"]
    F.shopfront(2.75, W, top, BK, "#1d1e20", [("w", 1.35, (0, 0)), ("w", 1.35, (0, 0)), ("w", 1.35, (0, 0)), ("d", 1.0), ("w", 1.35, (0, 0)), ("w", 1.35, (0, 0)), ("w", 1.35, (0, 0))], "COMICS & GAMES", "#d87a34", fh=0.46, size=0.33,
                trim="#2a2c2f", back="#5a4e48", riser=0.75, goods=goods)
    F.box("#9a9d9e", 0, W, top, top + 0.1, 0.36, 0.0, "FLTB")
    xs = [1.4 + i * (F.W - 2.4) / 5 for i in range(6)]
    sashes(F, BR, 0, W, top, E, [(4.15, 1.65, xs, 1.0, 0, 1), (6.85, 1.2, xs, 1.0, 0, 1)], head="se_stock", sill="#b0a894")
    F.box("#efe4c8", 0, 0.3, top, E, 0.03)
    # round the corner: panelled riser, tall panes between slim posts, one fascia and cornice carried right round
    Y, z0, z1 = F.y0, 0.75, 2.8
    K.band(BK, c, Y, -0.6, z0, 0.0, faces="F", always=True)
    K.band("#2a2c2f", c, Y, z0 - 0.09, z0, 0.07)
    K.band("#26282b", c, Y, 0.05, 0.16, 0.05)
    K.band(BK, c, Y, z1, top - 0.6, 0.0, faces="F", always=True)
    K.band("#1d1e20", c, Y, top - 0.62, top - 0.16, 0.12, faces="FBR", always=True)
    K.band(BK, c, Y, top - 0.23, top - 0.16, 0.2)
    K.band(BK, c, Y, top - 0.16, top, 0.3, faces="FTBR", always=True)
    K.band("#c25a2c", c, Y, top - 0.2, top - 0.17, 0.215, faces="F")
    K.band("#9a9d9e", c, Y, top, top + 0.1, 0.36, faces="FTBR")
    K.band("#eceae2", c, Y, E - 0.14, E, 0.62, faces="FTBR", always=True)
    K.band("#2a2c2e", c, Y, E, E + 0.12, 0.7, 0.5, faces="FTBR")
    I = lambda h: ("se_inside", h)
    pl = {0, 5, 8, len(c) - 1} if not K.FAR else {0, len(c) - 1}   # wide piers; everything between them is glass
    if K.FAR:
        K.band(("se_glass", "#000000"), c, Y, z0, z1, 0.01, faces="F", always=True)
    else:
        inn = K.offs(c, -0.75)
        K.band(I("#5a4e48"), inn, Y, z0, z1, 0.0, faces="F")
        for i in range(len(c) - 1):
            for m, z, up in ((I("#8a8174"), z0 + 0.01, True), (I("#d8d2c4"), z1 - 0.01, False), (I("#b9ab92"), z0 + 0.95, True)):
                q = [K.wpt(*c[i], Y + z), K.wpt(*c[i + 1], Y + z), K.wpt(*inn[i + 1], Y + z), K.wpt(*inn[i], Y + z)]
                if abs(z - z0 - 0.95) < 0.1:
                    e, f = K._mid(c[i], inn[i], 0.55), K._mid(c[i + 1], inn[i + 1], 0.55)
                    q[0], q[1] = K.wpt(*e, Y + z), K.wpt(*f, Y + z)
                K.face(m, q if up else q[::-1])
        for i in range(len(c) - 1):
            C = Frame(c[i], c[i + 1], R[4], Y)
            o = Op(C.W / 2, C.W, z0, z1 - z0)
            C.pane("se_clear", o, 0.06)
            C.box("#2a2c2f", 0, C.W, z0, z0 + 0.06, 0.0, 0.06, "FT")
            C.box("#2a2c2f", 0, C.W, 2.28, 2.33, 0.0, 0.06, "FTB")
            for lv, y in ((0.02, 0.22), (0.96, 0.5)):
                x = 0.08
                while x < C.W - 0.16:
                    w = K.rng.uniform(0.13, 0.24)
                    if K.rng.random() < 0.8:
                        C.box(I(K.rng.choice(goods)), x, min(x + w, C.W), z0 + lv, z0 + lv + K.rng.uniform(0.18, 0.55), -y, y + 0.14, "FLRT")
                    x += w + 0.08
        for i, p in enumerate(c):
            a, b = c[max(0, i - 1)], c[min(len(c) - 1, i + 1)]
            C = Frame(a, b, R[4], Y)
            x = C.loc(p)
            w = 0.2 if i in pl else 0.035
            C.box("#232528" if i in pl else "#2a2c2f", x[0] - w, x[0] + w, -0.6 if i in pl else z0, z1 + 0.1, (0.08 if i in pl else 0.02) - x[1], x[1] + 0.1, "FLR")
            if i in pl:
                C.box("#26282b", x[0] - 0.26, x[0] + 0.26, -0.6, 0.25, 0.14 - x[1], x[1] + 0.1, "FLRT")
    for i in range(len(c) - 1):
        C = Frame(c[i], c[i + 1], R[4], Y)
        u = [Op(C.W / 2, 1.0, 4.15, 1.65), Op(C.W / 2, 1.0, 6.85, 1.2)] if i == k else []
        C.wall(BR, 0, C.W, top, E, u)
        for v in u:
            C.sash(v, WHITE, 0, 1, "#b0a894", head="se_stock")
    F.box("#eceae2", 0, W, E - 0.14, E, 0.62, 0.0, "FLTB", always=True)
    F.box("#2a2c2e", 0, W, E, E + 0.12, 0.7, -0.5, "FT")
    F.pipe(0.15, top, E - 0.3)




# ============================================================================== south-west side, the stone bank to the garden

def stone_bank():    # R 56: one tall storey of pale cut stone with a great arched window and a balustrade
    R = [(-1814.3, 60.6), (-1810.6, 67.7), (-1818.3, 71.7), (-1824.7, 74.9), (-1826.9, 71.2), (-1829.7, 72.6), (-1831.2, 70.8), (-1823.1, 66.9), (-1824.0, 65.1)]
    F = Frame(R[0], R[1], R[2], 7.0)
    ST, SM, W, E = "se_ashlar", "#dcd8ca", F.W, 5.75
    body("se_brown", R, F.y0 - 1.2, F.y0 + E, skip=[(R[0], R[1])], cap=FLAT)
    d, big, sq = Op(1.15, 1.05, 0.05, 2.45), Op(W * 0.52, 2.35, 1.0, 1.75, "round"), Op(W - 1.15, 1.05, 1.05, 1.75)
    ops = [d, big, sq]
    F.wall("#8f8877", 0, W, -0.6, E, ops, t=0.32)
    F.box(ST, 0, W, 4.6, 4.8, 0.05)
    F.rustic(ST, 0, W, 0.5, 4.75, [d, Op(big.cx, big.w + 0.9, big.z0, big.h + 1.1), sq], 0.42, 0.06, 0.05)
    F.box(SM, 0, d.x0 - 0.1, -0.6, 0.42, 0.12)
    F.box(SM, d.x1 + 0.1, W, -0.6, 0.42, 0.12)
    F.door(d, "#5a3026", 0.32, leaves=2, light=0.45)
    F.box("#a8a294", d.x0, d.x1, -0.3, 0.06, 0.12, 0.3)
    for o in (big, sq):
        F.sash(o, "#eeece4", 4 if o is big else 1, 3, SM, t=0.32, lit=True)
    if not K.FAR:                                               # radial stones round the arch, carved keystones
        for i in range(11):
            a = math.pi * (i + 0.5) / 11
            for r0, r1, u in ((1.2, 1.72, 0.09),):
                da = math.pi / 22 * 0.88
                p = [(big.cx + r * math.cos(b), -u, big.z1 + r * math.sin(b)) for r, b in ((r0, a + da), (r0, a - da), (r1, a - da), (r1, a + da))]
                F.f(ST, p)
                for j in range(4):
                    q, v = p[j], p[(j + 1) % 4]
                    F.f(SM, [(v[0], 0, v[2]), (q[0], 0, q[2]), (q[0], -u, q[2]), (v[0], -u, v[2])][::-1])
        for x, z in ((big.cx, 3.95), (sq.cx, 2.74)):
            F.box(SM, x - 0.2, x + 0.2, z, z + 0.62, 0.24)
            F.disc(SM, x, z + 0.42, 0.15, 0.17, 0.3, 8, 0.08)
    for x in (1.35, W - 1.35):                                 # two plain black sign boards
        F.box("#1c1e21", x - 0.82, x + 0.82, 3.42, 4.05, 0.16, -0.05)
        F.text("MENSWEAR", x, 3.74, 0.175, 0.24, "#e6e4dc", 1.4)
    F.cornice(SM, 0, W, 4.78, [(0.1, 0.2), (0.3, 0.14), (0.52, 0.16), (0.6, 0.08)])
    F.box(SM, 0, W, 5.36, 5.52, 0.1, 0.2, "FKLRT", always=True)
    F.box(SM, 0, W, 6.08, 6.24, 0.12, 0.24, "FKLRTB", always=True)
    n = 4
    for i in range(n + 1):
        x = min(max(i * W / n, 0.28), W - 0.28)
        F.box(SM, x - 0.28, x + 0.28, 5.52, 6.08, 0.08, 0.2, "FKLR", always=True)
    if not K.FAR:
        for i in range(n):
            for j in range(6):
                x = i * W / n + 0.5 + (W / n - 1.0) * (j + 0.5) / 6
                F.cyl(SM, x, 0.05, 5.52, 5.78, 0.09, 0.045, 5, cap=False)
                F.cyl(SM, x, 0.05, 5.78, 6.08, 0.045, 0.09, 5, cap=False)
    F.chimney("se_soot", W * 0.2, 6.5, E, E + 2.7, 1.2, 0.8, 2)


def alley_house():   # R 64: sooty yellow brick, a projecting middle bay under a pediment; Black Boy Alley runs through its right-hand end
    R = [(-1806.1, 76.6), (-1810.0, 68.8), (-1810.6, 67.7), (-1818.3, 71.7), (-1817.9, 72.7), (-1817.5, 73.6), (-1821.9, 75.8), (-1817.7, 82.2)]
    Y = 7.0
    F = Frame(R[0], R[2], R[3], Y)
    BR, W, E, SM = "se_soot", F.W, 7.9, "#b9ad92"
    p = W - 1.75                                                # the passage runs from here to the right-hand end
    H = 2.75
    # upper part over everything; ground part stops at the passage
    q = [R[0], R[2], R[3], R[4], R[5], R[6], R[7]]
    body(BR, q, Y + H, Y + E, skip=[(R[0], R[2])], cap=FLAT)
    A = back(F, p, 0)
    body(BR, [R[0], A, R[5], R[6], R[7]], Y - 1.0, Y + H, skip=[(R[0], A)])
    K.face("#3a3530", [K.wpt(*v, Y + H) for v in K._ccw([A, R[2], R[3], R[5]])[::-1]])   # the passage ceiling
    N = Frame(R[2], R[3], (-1815.0, 66.0), Y)                    # its far wall
    N.wall("se_brown", 0, N.W, -0.6, H + 0.02)
    roof("ch_slate", BR, [R[0], R[2], R[3], (-1815.5, 81.1)], Y + E, 1.6, "x", 0.05)
    PG, SB = "#d5d3cb", "#646c76"
    win = Op(2.75, 2.6, 0.65, 2.0)
    d = Op(6.55, 1.15, 0.05, 2.5)
    F.wall(PG, 0, p, -0.6, 3.5, [win, d], t=0.18)
    F.display(win, 0.18, "#a8a08c", ["#5a4030", "#d8c8a0", "#3a3a40", "#8a5a3a"], 0.9)
    F.frame(win, WHITE, 0.18, 0.08, 0.07)
    F.bars(win, WHITE, 0.18, 2, 0, 0.08, 0.06)
    if not K.FAR:                                               # three round-headed lights
        for i in range(3):
            c = win.x0 + win.w * (i + 0.5) / 3
            a = Op(c, win.w / 3 - 0.08, win.z0, win.h - 0.42, "round")
            pts = a.curve()
            for u, v in zip(pts, pts[1:]):
                F.f(WHITE, [(v[0], 0.12, v[1]), (u[0], 0.12, u[1]), (u[0], 0.12, win.z1), (v[0], 0.12, win.z1)])
    F.door(d, "#e4e2da", 0.18, glazed=0.75, light=0.45)
    for x in (0.3, 4.95, p - 0.32):
        F.box(SB, x - 0.3, x + 0.3, -0.6, 3.35, 0.16, always=True)
        F.box("#e6e4dc", x - 0.36, x + 0.36, 3.2, 3.42, 0.24)
        F.box(SB, x - 0.36, x + 0.36, -0.6, 0.3, 0.22)
    for a, b in ((0.6, 4.65), (5.25, p - 0.62)):
        F.box("#f0efe9", a, b, 2.82, 3.28, 0.09)
    F.text("MUSIC", 3.6, 3.05, 0.1, 0.24, "#5a5a5e", 2.0)
    F.box(BR, p, W, H, 3.5, 0.0, 0.3, "FB", always=True)
    F.box(BR, p - 0.02, p + 0.12, -0.6, H, 0.0, 0.4, "FR", always=True)
    F.disc(SM, p + 0.95, 3.13, 0.33, 0.33, 0.035, 18, 0.035)     # the round opening over the alley
    F.disc("#121110", p + 0.95, 3.13, 0.27, 0.27, 0.045, 18, 0.01)
    F.cornice(SM, 0, W, 3.5, [(0.1, 0.12), (0.2, 0.1)])
    F.box(WHITE, 2.4, 6.9, 3.92, 4.28, 0.05)
    # one window, the bay (narrow, arched, narrow), one window
    c0, c1, m, B = W * 0.245, W * 0.775, W * 0.51, 0.24
    out = [Op(W * 0.125, 0.98, 4.95, 1.65), Op(W * 0.885, 0.98, 4.95, 1.65)]
    nar = [Op(m - 1.62, 0.72, 4.95, 1.65), Op(m + 1.62, 0.72, 4.95, 1.65)]
    v = Op(m, 1.6, 4.95, 1.75, "round")
    F.wall(BR, 0, W, 3.72, E, out, t=0.14)
    F.wall(BR, c0, c1, 4.6, E + 0.95, nar + [v], y=-B, t=0.14)
    F.box(BR, c0, c1, 4.6, E + 0.95, B, 0.0, "LR", always=True)
    F.box(BR, c0, c1, E, E + 0.95, -0.55, 0.6, "K", always=True)
    F.box(BR, c0, c1, E, E + 0.95, 0.0, 0.6, "LR", always=True)
    F.sash(v, WHITE, 2, 1, STONE, y=-B, t=0.14)
    F.arch_band(SM, v, 0.2, 0.08, y=-B, foot=False)
    F.box(SM, m - 0.13, m + 0.13, v.top, v.top + 0.4, B + 0.15)
    for o in out + nar:
        y = 0.0 if o in out else -B
        F.sash(o, WHITE, 0, 1, STONE, y=y, t=0.14)
        F.box("se_stock", o.x0 - 0.1, o.x1 + 0.1, o.z1, o.z1 + 0.26, 0.03 - y)
        F.box(SM, o.cx - 0.1, o.cx + 0.1, o.z1, o.z1 + 0.34, 0.09 - y)
    F.cornice(SM, 0, W, 4.35, [(0.08, 0.14), (0.16, 0.1)])
    F.cornice(SM, c0 - 0.02, c1 + 0.02, 4.37, [(B + 0.08, 0.12), (B + 0.16, 0.1)])
    for x in (0.2, W - 0.2):
        F.box(BR, x - 0.17, x + 0.17, 4.6, E, 0.1)
    for a, b in ((0, c0), (c1, W)):
        F.cornice(SM, a, b, E - 0.2, [(0.16, 0.12), (0.3, 0.12)], ret=False)
    # the bay's own wall carries the pediment
    z, a, b = E + 1.17, c0 - 0.2, c1 + 0.2
    F.cornice(SM, c0, c1, E + 0.95, [(B + 0.12, 0.11), (B + 0.24, 0.11)])
    F.f(BR, [(a, -B - 0.02, z), (b, -B - 0.02, z), (m, -B - 0.02, z + 1.0)])
    F.f(BR, [(b, 0.6, z), (a, 0.6, z), (m, 0.6, z + 1.0)])
    for s in (a - 0.05, b + 0.05):
        F.beam(SM, (s, 0.1, z), (m, 0.1, z + 1.04), 0.14, 1.05, always=True)
    F.box(SM, m - 0.24, m + 0.24, z + 0.24, z + 0.5, B + 0.12, -B)
    F.disc(SM, m, z + 0.38, 0.17, 0.22, B + 0.17, 10)
    F.pipe(0.12, 0.2, E - 0.4)


def terrace():       # R 74, 82 and 87: ornate red brick terrace of three, its flank to the cathedral garden
    A, B, C, D = (-1806.1, 76.6), (-1802.5, 83.6), (-1800.2, 88.1), (-1797.0, 94.4)
    R = [A, (-1817.7, 82.2), (-1814.3, 89.7), (-1814.3, 90.7), (-1812.2, 94.6), (-1814.3, 95.7), (-1812.7, 99.3), (-1808.0, 96.9), (-1806.4, 99.6), D, C, B]
    Y, E = 7.12, 10.4
    BR, S = "se_red", "#d6c7a6"
    P, Q = back(Frame(A, D, R[1], Y), 0, 9.6), None
    F0 = Frame(A, D, R[1], Y)
    body(BR, [A, D, (-1806.4, 99.6), (-1812.5, 87.4), (-1816.0, 81.4)], Y - 1.0, Y + E, skip=[(A, D), (D, (-1806.4, 99.6))])
    rear(F0, R, 6.0, "se_brown", [(A, B), (B, C), (C, D), (D, (-1806.4, 99.6))], drop=1.0)
    roof("ch_slate", BR, [D, A, (-1816.0, 81.4), (-1806.4, 99.6)], Y + E, 1.9, "hip", 0.0)
    units = [(D, C, "#e08cb0", "#e898ba", "SWEETS & ICES", "#7a2a50", "#eac0d0"), (C, B, "#1c1d20", "#24262a", "CHEESE & WINE", "#d8c89a", "#7a5a3a"),
             (B, A, "#e9e6dd", "#5fae82", "SECOND CHANCES", "#f4f2ea", "#b8b0a0")]
    for i, (p, q, col, fas, txt, ink, bk) in enumerate(units):
        F = Frame(p, q, R[1], Y)
        W = F.W
        parts = [("w", 1.7), ("d", 1.0), ("w", 1.7)] if W > 5.5 else [("w", 1.7), ("d", 0.95)]
        if i == 2:
            parts = [("w", 2.2), ("w", 0.8), ("d", 1.1), ("w", 1.6)]
        F.shopfront(0, W, 3.85, col, fas, parts, txt, ink, fh=0.62, size=0.34, back=bk, trim=col, riser=0.6)
        if i == 2 and not K.FAR:                                # patches of colour along the fascia
            for j, c in enumerate(("#e8804a", "#f0c040", "#d85a7a", "#4a8ac8", "#f0c040", "#e8804a", "#5a4a9a")):
                x = W * (0.06 + j * 0.03) if j < 4 else W * (0.8 + (j - 4) * 0.07)
                F.disc(c, x, 3.38, 0.2, 0.2, 0.128 + j * 0.001, 10, 0.004)
        for x in (0.0, W - 0.3):                                # carved end brackets
            F.box(col, x, x + 0.3, 3.05, 4.05, 0.42)
            F.cyl(col, x + 0.15, -0.4, 3.6, 3.86, 0.16, n=8)
        wide = Op(W / 2, min(2.3, W - 2.4), 4.75, 1.45, "seg", 0.42)
        lo = [wide]
        n = 5 if W > 6 else 4
        nar = []
        hi = [Op(x, 0.72, 7.55, 1.4) for x in bays(0, W, n, 0.75)]
        if W > 6:                                               # the widest unit has two broad arched windows, and pairs above them
            lo = [Op(W * f, 2.3, 4.75, 1.45, "seg", 0.42) for f in (0.27, 0.73)]
            hi = [Op(W * f + e * 0.55, 0.78, 7.55, 1.4) for f in (0.27, 0.73) for e in (-1, 1)]
        F.wall(BR, 0, W, 3.85, E, lo + nar + hi, t=0.16, reveal=BR)
        for wide in lo:
            F.sash(wide, WHITE, 2, 1, S, t=0.16)
            for x in (-wide.w / 6, wide.w / 6):
                F.box(WHITE, wide.cx + x - 0.07, wide.cx + x + 0.07, 4.75, 6.5, -0.05, 0.16, "FLR")
            F.arch_band(S, wide, 0.26, 0.07, foot=False)
            F.box(S, wide.cx - 0.17, wide.cx + 0.17, wide.top - 0.02, wide.top + 0.42, 0.16)
        for o in nar:
            F.sash(o, WHITE, 0, 1, S, t=0.16)
            F.box(S, o.x0 - 0.16, o.x1 + 0.16, o.z1 + 0.06, o.z1 + 0.18, 0.16)     # small pointed hood
            F.f(S, [(o.x0 - 0.18, -0.12, o.z1 + 0.18), (o.x1 + 0.18, -0.12, o.z1 + 0.18), (o.cx, -0.12, o.z1 + 0.52)])
        for o in hi:
            F.sash(o, WHITE, 0, 1, None, t=0.16)
        allo = lo + nar + hi
        for z in (4.45, 5.25, 5.95, 6.95, 7.35, 8.2, 8.95, 9.5):
            x = 0.0
            for o in sorted([o for o in allo if o.z0 - 0.1 < z + 0.16 and o.top + 0.1 > z], key=lambda v: v.cx) + [None]:
                b = W if o is None else o.x0 - 0.05
                if b - x > 0.08:
                    F.box(S, x, b, z, z + 0.16, 0.035)
                x = W if o is None else o.x1 + 0.05
        F.box("se_rub", 0, W, 7.02, 7.3, 0.03)
        F.cornice(S, 0, W, E - 0.42, [(0.12, 0.14), (0.3, 0.12), (0.44, 0.16)], ret=False)
        F.dentils("se_rub", 0, W, E - 0.72, 0.13, 0.28, 0.13, 0.36)
        parapet(F, BR, 0, W, E, 0.4, S)
        for x in (0.0, W):
            F.box(BR, x - 0.16, x + 0.16, 4.1, E + 0.3, 0.09, always=True)
        if i < 2:
            F.pipe(W - 0.02, 4.0, E - 0.5)
        if i == 0:
            F.lantern(W - 0.45, 4.35, 0.6)
    # the flank: plain orange-red brick with three pale bands, a downpipe and a chimney
    G = Frame(D, (-1806.4, 99.6), B, Y)
    G.wall("se_plain", 0, G.W, -0.4, E + 0.1)
    for z in (3.85, 7.05, 9.75):
        G.box("#e6dfcb", 0, G.W, z, z + 0.24, 0.05, always=True)
    G.box("#b7ad98", 0, G.W, -0.4, 0.55, 0.05)
    G.pipe(G.W * 0.42, 0.3, E)
    G.chimney(BR, G.W * 0.34 if G.loc(D)[0] > 1 else G.W * 0.66, 0.8, E, E + 2.6, 1.7, 0.8, 5)
    G.chimney(BR, 0.9 if G.loc(D)[0] > 1 else G.W - 0.9, 0.8, E, E + 1.9, 1.0, 0.7, 2)


# ============================================================================== south-west side, garden to the yard gates

def _brick_row(p, q, ring, D, Y, n, shop, left=None, right=None, last=False, z0=None):
    """One house of the long red-brown brick front beside the garden."""
    F = Frame(p, q, ring[len(ring) // 2], Y)
    W, E, BR = F.W, 8.9, "se_redbrown"
    b = block(F, E, D, BR, drop=1.0, rise=2.7, kind="x", tile="se_tile", left=left, right=right, gable=right or left)
    rear(F, ring, 5.2, "se_brown", [(p, q)], drop=1.0, edges=z0)
    shop(F, W)
    xs = bays(0, W, n, 1.2 if n > 2 else 1.35)
    for o in sashes(F, BR, 0, W, 3.6, E, [(4.05, 1.65, xs, 1.0, 2, 3), (6.7, 1.35, xs, 1.0, 2, 3)], sill="#e2d8bc"):
        F.surround(o, "#e2d8bc", 0.1, 0.03, sill=False)
    parapet(F, BR, 0, W, E, 0.3, "#cfc6b0")
    return F


def garden_row():    # R 121, 127 and 132: three shops under one long front
    A, B, C, D = (-1783.9, 118.9), (-1781.3, 123.5), (-1778.8, 128.0), (-1775.4, 134.0)
    CRM = "se_cream"
    r1 = [A, B, (-1790.5, 129.7), (-1796.9, 133.9), (-1798.5, 131.2), (-1792.9, 127.4), (-1794.4, 124.6)]
    r2 = [B, C, (-1785.9, 132.7), (-1787.7, 134.0), (-1795.4, 142.3), (-1798.3, 139.0), (-1796.2, 137.2), (-1795.3, 138.1), (-1788.8, 132.4), (-1790.5, 129.7)]
    r3 = [D, C, (-1785.9, 132.7), (-1783.8, 135.6), (-1791.5, 144.1), (-1788.6, 146.7)]

    def clothes(F, W):
        F.shopfront(0, W, 3.6, "#2d2f33", "#33363a", [("w", 2.2), ("d", 0.95), ("w", 1.5)], "OUTFITTER", "#d8c07a", fh=0.55, size=0.32, trim="#3a3d42", back="#a89c88", riser=0.6, goods=["#3a4a5a", "#c8b89a", "#8a4a3a", "#e4e0d4"])

    def hair(F, W):
        F.shopfront(0, W, 3.55, "#1f4a36", "#26282a", [("w", 1.5), ("w", 1.5), ("d", 0.95)], "HAIR SALON", "#d8d4c4", fh=0.5, size=0.28, trim="#2a5a42", back="#b08a4a", riser=0.7)

    def jeweller(F, W):
        F.shopfront(0, W, 3.6, "#2c3340", "#323a48", [("w", 2.1), ("d", 1.0), ("w", 2.1), ("d", 0.85)], "JEWELLER", "#cfd2d4", fh=0.55, size=0.34, trim="#38414f", back="#e8e6e0", riser=0.75,
                    goods=["#f4f2ec", "#d8dce0", "#c8a84a", "#4a8a9c"])
        for x in (0.0, W - 0.3):
            F.box("#38414f", x, x + 0.3, 2.85, 3.75, 0.4)
        F.box("#a8a6a2", 0.3, W * 0.36, 0.0, 0.62, 0.05, always=True)
        F.box("#a8a6a2", W * 0.52, W * 0.84, 0.0, 0.62, 0.05, always=True)

    F = _brick_row(A, B, r1, 9.5, 7.38, 2, clothes, right=CRM, z0={(r1[0], r1[6]): CRM, (r1[5], r1[4]): CRM, (r1[6], r1[5]): CRM})
    F.chimney("se_plain", 0.3, 4.0, 10.6, 13.4, 0.8, 1.6, 4)
    G = Frame(A, (-1794.4, 124.6), B, 7.4)                       # the long cream flank to the garden
    G.box(CRM, 0, G.W, -0.6, 0.35, 0.05)
    n = 1 if G.loc(A)[0] < 1 else -1
    X = lambda d: d if n > 0 else G.W - d
    if not K.FAR:
        for d, z in ((8.2, 2.9), (9.0, 5.2)):
            o = Op(X(d), 0.6, z, 0.85)
            G.rect(("se_glass", "#000000"), o.x0, o.x1, o.z0, o.z1, -0.02)
            G.frame(o, WHITE, -0.02, 0.07, 0.04)
    G.pipe(X(9.7), 0.2, 8.4)
    F = _brick_row(B, C, r2, 8.4, 7.38, 2, hair)
    F.pipe(W_(F), 0.1, 8.6)
    F = _brick_row(D, C, r3, 7.4, 7.42, 3, jeweller)
    F.pipe(F.W - 0.03, 3.6, 8.6)
    F.pipe(0.08, 0.1, 8.6)
    F.chimney("se_plain", F.W * 0.3, 3.6, 10.8, 13.0, 1.2, 0.7, 4)


def W_(F):
    return F.W - 0.05


def cream_low():     # R 139: two low storeys, off-white, a mossy tiled roof
    R = [(-1772.6, 138.9), (-1779.3, 145.3), (-1780.8, 143.8), (-1785.9, 149.0), (-1788.6, 146.7), (-1775.4, 134.0)]
    F = Frame(R[0], R[5], R[1], 7.48)
    W, E, CR = F.W, 5.7, "se_offwhite"
    q = block(F, E, 8.6, CR, drop=1.0, rise=2.6, kind="hip", tile="se_tile", over=0.0, left="se_board_white")
    rear(F, R, 4.2, CR, [(R[0], R[5])], drop=1.0)
    F.shopfront(0, W - 1.0, 3.3, "#3d4044", "#484b50", [("w", 1.15), ("d", 0.85), ("w", 2.3)], "HOME & GARDEN", "#d8d8d2", fh=0.5, size=0.28, trim="#4a4e53", back="#b8a07a", riser=0.65, goods=["#d8c8a0", "#6a8a5a", "#c89a6a", "#e8e4da", "#5a7a8a"])
    F.wall(CR, W - 1.0, W, -0.6, 3.3)
    F.box("#1e1f21", W - 1.0, W, -0.6, 0.22, 0.03)
    F.box("#33363a", W - 0.3, W - 0.12, 0.2, 0.6, 0.14)
    sashes(F, CR, 0, W, 3.3, E, [(3.85, 1.5, [W * 0.52], 0.95, 2, 3)], sill=WHITE)
    F.box("#4a3a30", 0, W, E - 0.05, E + 0.1, 0.32, 0.1, "FLRTB", always=True)
    F.box("#3a3634", -0.68, -0.02, -0.4, 2.5, -0.3, 0.38, "FT")   # the dark boarded gate in the gap


def bow_house():     # R 145: a white gable whose upper floor swells out over the shop, with a wide black bow window in the swell
    R = [(-1769.6, 144.2), (-1770.0, 144.6), (-1776.6, 151.6), (-1779.8, 155.0), (-1782.0, 153.5), (-1784.2, 155.8), (-1786.4, 154.2), (-1772.3, 139.4)]
    F = Frame(R[0], R[7], R[3], 7.55)
    W, PL, BK = F.W, "se_render", "#1e1f21"
    z1, E, RISE, J, BU = 2.65, 5.3, 2.3, 0.3, 0.5                # the jetty at its ends, and how much further it swells in the middle
    body(PL, R, F.y0 - 1.0, F.y0 + z1, skip=[(R[0], R[7])])
    q = [back(F, 0.03, -J), back(F, W - 0.03, -J), back(F, W - 0.03, 9.0), back(F, 0.03, 9.0)]
    body(PL, q, F.y0 + z1, F.y0 + E, skip=[(q[0], q[1])])
    roof("se_tile", None, q, F.y0 + E, RISE, "y", 0.16, rear=PL)
    rear(F, R, 4.0, PL, [(R[0], R[7])], drop=1.0)
    d = Op(0.85, 0.95, 0.28, 2.05)
    w = Op(3.15, 2.55, 0.75, 1.7)
    F.wall(PL, 0, W, -0.6, z1, [d, w], t=0.2)
    F.door(d, "#1a1513", 0.2)
    F.box("#8d887c", d.x0 - 0.1, d.x1 + 0.1, -0.3, 0.14, 0.45, 0.2)
    F.box("#9d988c", d.x0 - 0.1, d.x1 + 0.1, 0.14, 0.28, 0.2, 0.2)
    F.display(w, 0.2, "#5a3a2c", ["#c84a3a", "#e0a040", "#6a8a4a", "#e8d8b0"], 0.8)
    F.frame(w, BK, 0.2, 0.08, 0.08)
    F.bars(w, BK, 0.2, 7, 1, 0.04, 0.07)
    F.surround(w, BK, 0.07, 0.04)
    U = Frame(q[0], q[1], q[2], F.y0)
    w = U.W
    c, bw = w * 0.53, 2.7
    zb, zs = z1 - 0.1, 5.35                                      # foot of the swell, and where it dies back into the gable
    n = 13 if not K.FAR else 5
    prof = lambda x: -BU * math.sin(math.pi * min(max(x / w, 0.0), 1.0)) ** 0.8
    xs = [w * i / n for i in range(n + 1)] if K.FAR else [0.0, 0.3, 0.75, c - bw / 2] + [c - bw / 2 + bw * i / 5 for i in range(1, 6)] + [w - (w - c - bw / 2) * f for f in (0.62, 0.28, 0.0)]
    pts = [(x, prof(x)) for x in xs]
    U.wall(PL, 0, w, zs, E + 0.0) if E > zs else None
    U.f(PL, [(0, 0, E), (w, 0, E), (w / 2, 0, E + RISE)])
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        a, b, i = U.game(x0, y0, 0), U.game(x1, y1, 0), U.game(c, 5, 0)
        B = Frame((a[0], a[2]), (b[0], b[2]), (i[0], i[2]), F.y0)
        inside = x0 > c - bw / 2 - 0.01 and x1 < c + bw / 2 + 0.01
        if inside and not K.FAR:
            o = Op(B.W / 2, B.W - 0.07, 3.55, 1.45)
            B.wall(PL, 0, B.W, zb, 3.42, [])
            B.wall(BK, 0, B.W, 3.42, 5.12, [o], y=-0.05, t=0.05)
            B.sash(o, BK, 1, 3, None, y=-0.05, t=0.05, lit=False)
            B.box(BK, -0.03, B.W + 0.03, 3.34, 3.46, 0.13)
            B.box(BK, -0.03, B.W + 0.03, 5.06, 5.2, 0.15)
            B.wall(PL, 0, B.W, 5.12, zs, [])
        else:
            B.wall(PL, 0, B.W, zb, zs, [])
            if inside:
                B.rect(("se_glass", "#000000"), 0, B.W, 3.5, 5.05, -0.04)
        # the curved soffit, and the slope that runs the swell back into the gable
        U.f("#d8d5cc", [(x0, J + 0.02, zb), (x1, J + 0.02, zb), (x1, y1, zb), (x0, y0, zb)])
        U.f(PL, [(x0, y0, zs), (x1, y1, zs), (x1, 0, zs + 0.3), (x0, 0, zs + 0.3)] if 0.3 < x0 and x1 < w - 0.3 else [(x0, y0, zs), (x1, y1, zs), (x1, 0, zs), (x0, 0, zs)])
    if not K.FAR:                                               # a garland along the foot of it
        r = K.rng
        for i in range(48):
            x = 0.15 + (w - 0.3) * i / 47
            U.blob(r.choice(("#c23a34", "#d8a03a", "#4f7440", "#5d8248", "#b83a50")), x, prof(x) - 0.05, zb + r.uniform(-0.1, 0.06), r.uniform(0.05, 0.1))
    o = Op(w * 0.5, 1.15, 6.0, 0.8)
    U.rect(("se_glass", "#ffb060"), o.x0, o.x1, o.z0, o.z1, -0.02)
    U.frame(o, BK, -0.02, 0.08, 0.06)
    U.bars(o, BK, -0.02, 3, 1, 0.025, 0.03)
    for s in (-1, 1):
        U.beam("#4a3a30", (w / 2 + s * (w / 2 + 0.14), -0.17, E - 0.14), (w / 2, -0.17, E + RISE - 0.03), 0.13, 0.05, always=True)
    sx = w - 0.48
    y = -prof(sx)
    U.box("#e0902a", sx - 0.16, sx + 0.16, 2.95, 5.0, y + 0.1, -y + 0.1)
    for i, ch in enumerate("TAPAS"):
        U.text(ch, sx, 4.72 - i * 0.38, y + 0.11, 0.24, "#8a2a22", 0.3)
    F.lantern(0.2, 2.75, 0.35, 0.7)
    F.chimney("se_plain", 0.45, 4.6, E, E + 2.3, 0.6, 0.9, 2)
    F.chimney("se_plain", W - 0.45, 5.6, E, E + 2.2, 0.6, 0.9, 2)


def teal_shop():     # R 151: antiques behind curved glass
    R = [(-1770.0, 144.6), (-1766.5, 150.5), (-1777.6, 161.1), (-1778.4, 161.9), (-1780.4, 159.6), (-1774.9, 153.8), (-1776.6, 151.6)]
    F = Frame(R[0], R[1], R[2], 7.55)
    W, E, BR, TL = F.W, 6.5, "se_redbrown", "#86b3aa"
    block(F, E, 7.0, BR, drop=1.0, rise=1.2)
    rear(F, R, 4.2, "se_brown", [(R[0], R[1])], drop=1.0)
    top = 3.55
    D = 0.75                                                     # the front stands back between its curved windows
    F.box(TL, 0, W, 2.85, 3.38, 0.14, D, "FLRB", always=True)
    F.box("#e6dfc6", -0.03, W + 0.03, 3.38, 3.52, 0.3, 0.0, always=True)
    F.box("#e6dfc6", 0, W, 3.52, 3.74, 0.12, 0.0, "FLRTB")
    F.text("ANTIQUES & CLOCKS", W / 2, 3.12, 0.15, 0.34, "#2c4a78", W * 0.72)
    F.box("#e6dfc6", 0, 0.22, -0.6, 3.38, 0.06, D, "FLR", always=True)
    F.box("#e6dfc6", W - 0.22, W, -0.6, 3.38, 0.06, D, "FLR", always=True)
    I = lambda c: ("se_inside", c)
    if K.FAR:
        F.rect(TL, 0, W, -0.6, 0.7, 0.05)
        F.rect(("se_glass", "#000000"), 0, W, 0.7, 2.85, 0.05)
    else:
        d = Op(W * 0.40, 1.0, 0.05, 2.65)
        F.wall(TL, 0.2, W - 0.2, -0.6, 2.86, [d], y=D, t=0.05)
        F.door(d, "#2b2622", D + 0.05, glazed=0.6, light=0.5)
        F.f("#a9a596", [(0.2, 0, 0.04), (W - 0.2, 0, 0.04), (W - 0.2, D, 0.04), (0.2, D, 0.04)])
        F.f("#d8d2c0", [(0.2, D, 2.85), (W - 0.2, D, 2.85), (W - 0.2, 0, 2.85), (0.2, 0, 2.85)])
        for a, b in ((0.25, W * 0.31), (W * 0.49, W - 1.9), (W - 1.85, W - 0.25)):       # three curved glass bays
            c, ww = (a + b) / 2, b - a
            p = [(c - ww / 2 * math.cos(math.pi * i / 6), D - (D - 0.05) * math.sin(math.pi * i / 6) ** 0.6) for i in range(7)]
            for (x0, y0), (x1, y1) in zip(p, p[1:]):
                F.f(TL, [(x0, y0, -0.4), (x1, y1, -0.4), (x1, y1, 0.72), (x0, y0, 0.72)])
                F.f("se_clear", [(x0, y0, 0.78), (x1, y1, 0.78), (x1, y1, 2.85), (x0, y0, 2.85)])
                F.f("#d8b46a", [(x0, y0 - 0.01, 0.72), (x1, y1 - 0.01, 0.72), (x1, y1 - 0.01, 0.78), (x0, y0 - 0.01, 0.78)])
                F.beam(TL, (x0, y0 - 0.01, 0.72), (x0, y0 - 0.01, 2.85), 0.045)
            F.f(I("#a89878"), [(x, y, 0.8) for x, y in p])
            F.f(I("#6a5a48"), [(a, D - 0.02, 0.8), (b, D - 0.02, 0.8), (b, D - 0.02, 2.85), (a, D - 0.02, 2.85)])
            for z in (0.8, 1.45, 2.05):
                for i in range(int(ww / 0.26)):
                    x = a + 0.2 + i * 0.26
                    if x > b - 0.2:
                        break
                    F.box(I(K.rng.choice(["#d8b46a", "#e8e0cc", "#8a5a34", "#c8ccd0", "#5a7a8a"])), x - 0.07, x + 0.07, z, z + K.rng.uniform(0.15, 0.4), 0.3 - D, D - 0.05, "FLRT")
    xs = bays(0, W, 2, 1.9)
    sashes(F, BR, 0, W, 3.6, E, [(4.2, 1.45, xs, 1.15, 2, 3)], head="se_rub", sill=WHITE)
    F.box(WHITE, 0, W, E - 0.42, E - 0.3, 0.05)
    parapet(F, BR, 0, W, E, 0.15)
    F.chimney("se_plain", 0.7, 3.0, E, E + 1.8, 1.0, 0.7, 2)
    F.lantern(W - 0.3, 4.4, 0.4, 0.8)


def cream_offices(): # R 157: five bays of dark brown brick over a cream ground floor, and a low cream link
    R = [(-1766.5, 150.5), (-1763.4, 155.8), (-1760.1, 161.3), (-1769.8, 166.7), (-1771.8, 164.1), (-1773.7, 165.8), (-1777.6, 161.1)]
    F = Frame(R[0], R[2], R[4], 7.62)
    W, BR, CR, E = F.W, "se_dkbrown", "se_cream", 9.4
    m = W - 1.95                                                 # the link takes the right-hand end
    block(F, E, 9.0, BR, 0, m, drop=1.0, rise=1.4)
    rear(F, R, 4.0, "se_brown", [(R[0], R[1]), (R[1], R[2])], drop=1.0)
    ops = [Op(2.35, 1.9, 0.85, 2.0), Op(5.1, 1.05, 0.08, 2.75), Op(8.25, 1.9, 0.85, 2.0)]
    d = Op(m + 1.0, 1.0, 0.08, 2.55)
    F.wall("#b9ae8c", 0, W, -0.6, 3.6, ops + [d], t=0.2)
    F.rustic(CR, 0, W, 0.38, 3.1, ops + [d], 0.4, 0.035, 0.035)
    for i in (0, 2):
        F.sash(ops[i], WHITE, 3, 1, WHITE, t=0.2, lit=True)
    F.door(ops[1], "#e2e0d8", 0.2, glazed=0.7, light=0.5)
    F.frame(ops[1], "#2a3a6a", 0.12, 0.09, 0.06)
    F.door(d, "#2a4292", 0.2, glazed=0.45)
    F.box("#1e1f21", 0, ops[1].x0, -0.6, 0.38, 0.05)
    F.box("#1e1f21", ops[1].x1, d.x0, -0.6, 0.38, 0.05)
    F.box("#1e1f21", d.x1, W, -0.6, 0.38, 0.05)
    for x in (0.25, ops[1].x0 - 0.3, ops[1].x1 + 0.3, m - 0.25):
        F.box("#e6ddc0", x - 0.22, x + 0.22, 0.38, 3.1, 0.08)
    F.box("#ece4ca", 0, W, 3.1, 3.55, 0.09, 0.0, always=True)
    F.cornice("#e6ddc0", 0, W, 3.55, [(0.2, 0.12), (0.34, 0.12)], ret=False)
    F.text("SOLICITORS", 3.6, 3.32, 0.1, 0.3, "#2c3558", 3.4)
    F.text("SURVEYORS", 8.4, 3.32, 0.1, 0.24, "#8a4a3a", 2.4)
    # the link's little curved top
    F.box(CR, m, W, 3.79, 4.0, 0.02, 0.3, "FKLRT", always=True)
    p = [(m + 0.05, 4.0), (W, 4.0), (W, 4.28), (W - 0.2, 4.32), (W - 0.42, 4.52), (W - 0.6, 4.72), (m + 0.55, 4.72), (m + 0.4, 4.52), (m + 0.2, 4.32), (m + 0.05, 4.28)]
    F.f(CR, [(x, -0.02, z) for x, z in p])
    F.f(CR, [(x, 0.28, z) for x, z in p[::-1]])
    for a, b in zip(p[2:], p[3:]):
        F.f("#d8cfb2", [(a[0], -0.05, a[1]), (a[0], 0.3, a[1]), (b[0], 0.3, b[1]), (b[0], -0.05, b[1])])
    xs = bays(0, m, 5, 1.25)
    sashes(F, BR, 0, m, 3.6, E, [(4.05, 1.65, xs, 1.02, 1, 3), (6.6, 1.5, xs, 1.02, 1, 3)], head="se_rub", sill=WHITE)
    F.cornice("#e6ddc0", 0, m, E - 0.62, [(0.06, 0.28), (0.2, 0.12), (0.36, 0.12), (0.46, 0.1)])
    F.box("#8a8574", 0, m, E, E + 0.12, 0.3, 0.3, "FLRT")
    F.lantern(xs[3] - 0.65, 5.2, 0.55, 1.1)
    F.chimney("se_plain", m - 0.5, 3.2, E - 1.0, E + 1.4, 0.8, 1.2, 3)


def farm_shop():     # R 170: one storey, cream, with a curved Dutch gable
    R = [(-1760.1, 161.3), (-1757.0, 168.2), (-1766.8, 173.8), (-1771.2, 167.9), (-1769.8, 166.7)]
    F = Frame(R[0], R[1], R[3], 7.7)
    W, CR, SM = F.W, "se_cream", "#e6ddc0"
    body(CR, R, F.y0 - 1.0, F.y0 + 3.6, skip=[(R[0], R[1])], cap=FLAT, edges={(R[1], R[2]): "se_brown"})
    d, w = Op(1.55, 1.0, 0.05, 2.45), Op(4.95, 2.9, 0.85, 1.95)
    F.wall("#b9ae8c", 0, W, -0.6, 3.5, [d, w], t=0.2)
    F.rustic(CR, 0, W, 0.38, 2.95, [d, w], 0.4, 0.035, 0.035)
    F.door(d, "#232c4a", 0.2, glazed=0.5)
    F.display(w, 0.2, "#4a3f34", ["#c84a3a", "#e0902a", "#6a9a4a", "#e8d8a0", "#8ab05a", "#a83a50"], 0.9)
    F.frame(w, WHITE, 0.2, 0.07, 0.07)
    F.bars(w, WHITE, 0.2, 3, 0, 0.05, 0.05)
    F.box(WHITE, w.x0 - 0.1, w.x1 + 0.1, 0.72, 0.85, 0.12)
    for a, b in ((0, d.x0), (d.x1, W)):
        F.box("#1e1f21", a, b, -0.6, 0.38, 0.05)
    F.box("#ece4ca", 0, W, 2.95, 3.4, 0.09, always=True)
    F.cornice(SM, 0, W, 3.4, [(0.2, 0.12), (0.34, 0.12)])
    F.box("#1f2126", 3.3, W - 0.3, 2.98, 3.3, 0.13)
    F.text("FRESH FROM THE FARM", 5.25, 3.14, 0.14, 0.19, "#ecebe4", 3.5)
    # the gable: a low wall sweeping up to a flat-topped curve
    half = [(0.0, 5.45), (0.42, 5.45), (0.5, 5.3), (0.85, 5.24), (1.35, 5.05), (1.75, 4.75), (2.2, 4.5), (2.9, 4.32), (3.6, 4.25)]
    c = W * 0.51
    p = [(c - x * (c / 3.6), z) for x, z in half[::-1]] + [(c + x * ((W - c) / 3.6), z) for x, z in half[1:]]
    ring = [(0.0, 3.64), (W, 3.64)] + p[::-1]
    F.f(CR, [(x, 0.0, z) for x, z in ring])
    F.f(CR, [(x, 0.25, z) for x, z in ring[::-1]])
    for a, b in zip(p, p[1:]):
        F.f(SM, [(a[0], -0.07, a[1] + 0.05), (b[0], -0.07, b[1] + 0.05), (b[0], 0.3, b[1] + 0.05), (a[0], 0.3, a[1] + 0.05)])
        F.f(SM, [(a[0], -0.07, a[1] - 0.05), (b[0], -0.07, b[1] - 0.05), (b[0], -0.07, b[1] + 0.05), (a[0], -0.07, a[1] + 0.05)])
    F.text("FARM SHOP", c, 4.42, 0.02, 0.42, "#2c3558", 3.0)
    if not K.FAR:                                               # an orange carrot over the name
        F.f("#d8702a", [(c, -0.02, 4.74), (c + 0.1, -0.02, 5.08), (c - 0.1, -0.02, 5.08)])
        F.f("#4f8a3a", [(c - 0.05, -0.02, 5.08), (c + 0.05, -0.02, 5.08), (c + 0.1, -0.02, 5.25), (c - 0.1, -0.02, 5.25)])
        for i in range(4):                                     # crates and a table of produce, tight to the wall
            F.box("#8a5a34", 4.0 + i * 0.62, 4.55 + i * 0.62, 0.62, 0.78, 0.72, -0.1)
            for j in range(7):
                F.blob(("#c84a3a", "#e0902a", "#7aa04a", "#d8b84a")[i], 4.08 + i * 0.62 + (j % 4) * 0.13, -0.28 - 0.2 * (j // 4), 0.82, 0.07)
        for x in (4.05, 6.3):
            F.box("#7a5030", x, x + 0.08, -0.2, 0.62, 0.7, -0.2)
        F.box("#6a4428", 2.35, 3.2, -0.2, 0.5, 0.55, 0.0)
        for j in range(8):
            F.blob("#5d8248", 2.45 + (j % 4) * 0.2, -0.18 - 0.2 * (j // 4), 0.58, 0.13)


# ============================================================================== south-west side, the yard gates to the alley

def two_shops():     # R 180
    R = [(-1750.7, 178.9), (-1753.2, 174.6), (-1755.7, 170.3), (-1770.0, 179.8), (-1768.8, 181.9), (-1771.9, 184.1), (-1770.6, 186.5), (-1768.2, 191.2)]
    F = Frame(R[0], R[2], R[3], 7.82)
    W, E, BR = F.W, 6.1, "se_brown"
    block(F, E, 8.5, BR, drop=1.0, rise=1.0)
    rear(F, R, 3.8, "se_brown", [(R[0], R[1]), (R[1], R[2])], drop=1.0)
    m = W * 0.5
    F.shopfront(0.25, m, 3.45, "#a5a49e", "#b0afa8", [("d", 1.0), ("w", 2.4)], "HAIRDRESSER", "#3a3a3c", fh=0.46, size=0.28, trim="#b8b7b0", back="#b0a8a0", riser=0.35, goods=["#c84a3a", "#e4e2dc", "#3a3a3c"])
    F.shopfront(m, W - 0.2, 3.45, "#e8e6de", "#efeee8", [("w", 2.5), ("d", 1.0)], "THRIFT SHOP", "#5a6a4a", fh=0.46, size=0.28, trim="#f0efe8", back="#a89c8a", riser=0.35, dcol="#3a4a3a")
    F.wall(BR, 0, 0.25, -0.6, 3.45)
    F.wall(BR, W - 0.2, W, -0.6, 3.45)
    xs = [W * f for f in (0.13, 0.36, 0.62, 0.86)]
    sashes(F, BR, 0, W, 3.45, E, [(4.05, 1.4, xs, 0.95, 2, 3)], head="se_rub", sill=WHITE)
    F.box("se_dkbrown", 0, W, 3.72, 3.82, 0.03)
    parapet(F, BR, 0, W, E, 0.12)
    F.lantern(W * 0.49, 4.95, 0.65)


def trattoria():     # R 190: white gabled house over a black restaurant front
    R = [(-1748.3, 182.9), (-1767.6, 197.1), (-1769.0, 195.0), (-1766.8, 193.5), (-1768.2, 191.2), (-1750.7, 178.9)]
    F = Frame(R[0], R[5], R[1], 7.85)
    W, PL, BK = F.W, "se_render", "#1b1c1e"
    E, RISE = 5.0, 2.75
    q = block(F, E, 9.5, PL, drop=1.0, kind=None)
    roof("se_tile", PL, q, F.y0 + E, RISE, "y", 0.12, rear=PL)
    rear(F, R, 4.4, "se_brown", [(R[0], R[5])], drop=1.0)
    F.shopfront(0, W, 3.3, BK, "#202124", [("w", 0.6), ("d", 0.95), ("w", 2.3)], "TRATTORIA", "#d8464a", fh=0.5, size=0.3, trim="#292b2e", back="#5a4030", riser=0.75, goods=["#8a3a2a", "#d8c090", "#4a6a3a"])
    F.flowers(0.1, W - 0.1, 3.42, 0.12, "#26241f", ("#c23a34", "#b83a50", "#4f7440", "#5d8248", "#3f6a34"))
    F.wall(PL, 0, W, 3.3, E)
    F.f(PL, [(0, 0, E), (W, 0, E), (W / 2, 0, E + RISE)])
    for o, a, b in ((Op(W * 0.5, 1.1, 3.75, 1.15), 2, 3), (Op(W * 0.5, 1.1, 5.7, 0.5), 3, 1)):
        F.rect(("se_glass", "#ffb060" if b == 3 else "#000000"), o.x0, o.x1, o.z0, o.z1, -0.02)
        F.frame(o, BK, -0.02, 0.09, 0.06)
        if not K.FAR:                                           # pale curtains, so that the panes show behind the black bars
            F.rect("#8f8d84", o.x0 + 0.08, o.x0 + o.w * 0.3, o.z0, o.z1, -0.03)
            F.rect("#8f8d84", o.x1 - o.w * 0.3, o.x1 - 0.08, o.z0, o.z1, -0.03)
            F.rect("#5f6a72", o.x0 + o.w * 0.3, o.x1 - o.w * 0.3, o.z0 + o.h * 0.5, o.z1, -0.03)
        F.bars(o, "#2a2c2f", -0.02, a, b, 0.03, 0.04)
    for s in (-1, 1):
        F.beam("#33302e", (W / 2 + s * (W / 2 + 0.1), -0.13, E - 0.12), (W / 2, -0.13, E + RISE - 0.02), 0.15, 0.05, always=True)
    F.chimney("se_plain", 0.4, 4.2, E, E + 2.7, 0.7, 1.2, 2)
    F.pipe(W - 0.06, 0.1, E - 0.2)


def timber_pair():   # R 195 and 201: white plaster with dark navy timbers, small bay windows, two shops
    A, B, M, C = (-1748.3, 182.9), (-1744.8, 188.9), (-1741.8, 193.9), None
    r1 = [M, (-1744.8, 188.9), (-1745.5, 187.6), A, (-1767.6, 197.1), (-1765.5, 200.1), (-1763.5, 198.6), (-1762.6, 200.1), (-1760.5, 198.8), (-1759.6, 200.1), (-1756.5, 204.7)]
    PL, OAK, E = "se_render", "#1f273a", 8.0
    F0 = Frame(A, M, (-1759.6, 200.1), 7.88)
    block(F0, E, 9.5, PL, drop=1.0, rise=1.8, kind="x", tile="se_tile")
    rear(F0, r1, 4.6, "se_brown", [(M, r1[1]), (r1[1], r1[2]), (r1[2], A)], drop=1.0)
    T = F0.W
    m = 5.75
    F0.shopfront(0, m - 0.55, 3.4, "#7c1f24", "#1f1c1c", [("w", 2.2, (1, 0)), ("w", 1.3), ], "PHONE REPAIRS", "#d8bc6a", fh=0.55, size=0.34, trim="#8c262b", cornice="#6c1a1e", back="#c8c4c0", riser=0.6, goods=["#d84a5a", "#4a8ac0", "#e8e4dc", "#e0b040", "#5a5a60"])
    d = Op(m - 0.28, 0.5, 0.05, 2.4)
    F0.wall("#1b1c1e", m - 0.55, m, -0.6, 3.4, [], t=0.3)
    F0.box("#d8d4ca", m - 0.48, m - 0.08, 0.1, 2.4, 0.02)
    F0.shopfront(m, T, 3.4, "#17181b", "#202226", [("w", 1.6), ("d", 1.7), ("w", 1.6)], "SANDWICHES", "#e2b43c", fh=0.55, size=0.36, trim="#24262a", back="#6a5a44", riser=0.4, goods=["#d8b070", "#7a9a4a", "#c84a3a", "#e8e0c8"])
    w3 = [(0, m), (m, T)]
    hi, lo = [], []
    for a, b in w3:
        for f in (0.33, 0.67):
            hi.append(Op(a + (b - a) * f, 0.95, 6.1, 1.4))
            lo.append(a + (b - a) * f)
    F0.wall(PL, 0, T, 3.4, E, hi, t=0.08)
    for o in hi:
        F0.sash(o, WHITE, 1, 1, WHITE, t=0.08)
        F0.surround(o, WHITE, 0.06, 0.05, sill=False)
    for x in lo:
        F0.bay(WHITE, x, 0.58, 0.34, 0.36, 3.6, 5.35, 3.8, 1.35, WHITE, 0, 1)
    sg = [(0, 3.5, T, 3.5, 0.2), (0, 5.62, T, 5.62, 0.17), (0, 7.92, T, 7.92, 0.18)]
    for a, b in w3:
        W = b - a
        X = lambda f: a + W * f
        for f in (0.012, 0.988):
            sg.append((X(f), 3.45, X(f), 7.9, 0.17))
        for f in (0.215, 0.445, 0.555, 0.785):
            sg.append((X(f), 5.65, X(f), 7.9, 0.12))
            sg.append((X(f), 3.5, X(f), 5.6, 0.12))
        sg += [(X(0.03), 7.8, X(0.2), 5.75, 0.13), (X(0.97), 7.8, X(0.8), 5.75, 0.13)]    # long braces at the ends
        sg += [(X(0.03), 5.5, X(0.2), 4.2, 0.13), (X(0.97), 5.5, X(0.8), 4.2, 0.13)]
        sg += [(X(0.445), 7.75, X(0.5), 6.4, 0.1), (X(0.555), 7.75, X(0.5), 6.4, 0.1), (X(0.445), 6.95, X(0.555), 6.95, 0.11), (X(0.5), 7.9, X(0.5), 5.65, 0.1)]
        sg += [(X(0.215), 4.6, X(0.0), 4.6, 0.11), (X(0.785), 4.6, X(1.0), 4.6, 0.11), (X(0.445), 4.6, X(0.555), 4.6, 0.11)]
    F0.timber(OAK, sg)
    F0.box(OAK, -0.04, T + 0.04, E - 0.02, E + 0.18, 0.3, 0.1, "FLRTB", always=True)
    F0.pipe(m, 3.5, E - 0.1, OAK)
    F0.chimney("se_plain", T - 0.5, 3.8, E, E + 2.0, 0.7, 1.1, 3)
    F0.lantern(0.25, 4.75, 0.6)


def white_shop():    # R 207: tall white front with black window surrounds
    R = [(-1738.9, 199.0), (-1764.5, 217.9), (-1768.1, 213.1), (-1756.5, 204.7), (-1741.8, 193.9)]
    F = Frame(R[0], R[4], R[1], 7.93)
    W, E, PL, BK = F.W, 9.7, "se_render", "#1f2124"
    block(F, E, 9.5, "se_dkbrown", drop=1.0, rise=1.4)
    rear(F, R, 5.0, "se_dkbrown", [(R[0], R[4])], drop=1.0)
    F.shopfront(0, W, 3.75, "#dcdbd4", "#25272a", [("w", 2.2, (1, 0)), ("w", 1.6, (0, 0)), ("d", 1.0)], "BOOKS & GIFTS", "#d8d6c8", fh=0.62, size=0.36, trim="#e6e5de", cornice="#2a2c2f", back="#39503f", riser=0.35,
                goods=["#c8a870", "#e4e0d0", "#8a3a34", "#3a5a7a", "#d8d0b0"])
    xs = bays(0, W, 2, 1.55)
    o = sashes(F, PL, 0, W, 3.75, E, [(4.35, 2.0, xs, 1.1, 2, 3), (7.45, 1.35, xs, 1.0, 2, 3)], sill=BK, col="#e6e5de")
    for v in o:
        F.box(BK, v.x1, v.x1 + 0.12, v.z0 - 0.05, v.z1 + 0.1, 0.04, 0.0, "FLR")
        F.box(BK, v.x0 - 0.12, v.x0, v.z0 - 0.05, v.z1 + 0.1, 0.04, 0.0, "FLR")
        F.box(BK, v.x0 - 0.12, v.x1 + 0.12, v.z1, v.z1 + 0.12, 0.05)
    F.cornice(WHITE, 0, W, E - 0.1, [(0.1, 0.1), (0.18, 0.1)], ret=False)
    parapet(F, PL, 0, W, E, 0.15, "#d8d6ce")
    F.pipe(0.1, 3.8, E - 0.2, "#3a2e28")


def blue_grill():    # R 213: dark blue painted brick, a white bay window, a black and gold restaurant front
    R = [(-1735.7, 204.4), (-1736.3, 205.0), (-1747.5, 213.5), (-1760.7, 223.3), (-1762.7, 220.4), (-1752.9, 213.3), (-1754.5, 211.4), (-1738.6, 199.5)]
    F = Frame(R[0], R[7], R[3], 7.98)
    W, E, BR, BK, GD = F.W, 10.3, "se_blue", "#212429", "#b08a48"
    block(F, E, 9.5, "se_dkbrown", drop=1.0, rise=1.0, left="se_dkbrown", right="se_dkbrown")
    rear(F, R, 5.2, "se_dkbrown", [(R[0], R[7])], drop=1.0)
    a, b = 0.55, W - 0.55
    c = (a + b) / 2
    w1, w2, d = Op(a + 0.95, 1.55, 0.95, 1.65), Op(b - 0.95, 1.55, 0.95, 1.65), Op(c, 0.95, 0.05, 2.55)
    F.wall(BK, 0, W, -0.6, 4.35, [w1, w2, d], t=0.15)
    for o in (w1, w2):
        F.display(o, 0.15, "#3a3a3c", ["#4a7a80", "#d8c8a0", "#5a4030", "#c8ccd0"], 1.0)
        F.frame(o, GD, 0.15, 0.07, 0.17)
        F.box(GD, o.x0, o.x1, 0.1, 0.16, 0.03)
        F.box(GD, o.x0, o.x1, 0.8, 0.88, 0.03)
    F.door(d, "#1a1b1e", 0.15, glazed=0.75, light=0.35, handle=GD)
    for x in (a, d.x0 - 0.07, d.x1 + 0.07, b):
        F.box(GD, x - 0.05, x + 0.05, 0.0, 3.42, 0.05)
    F.box("#26292e", a, b, 2.72, 3.38, 0.08, always=True)
    F.box(GD, a - 0.05, b + 0.05, 3.38, 3.46, 0.12)
    F.dentils(GD, a, b, 3.46, 0.1, 0.05, 0.05, 0.12)
    F.box(GD, a, b, 2.64, 2.72, 0.06)
    F.text("GRILL & MEZE", c, 3.06, 0.09, 0.36, "#d9cfae", (b - a) * 0.74)
    F.cornice(BK, 0, W, 4.2, [(0.1, 0.1), (0.2, 0.12)])
    for x in (a + 0.5, c, b - 0.5):                              # three brass lamps on swan necks
        F.beam(GD, (x, 0, 3.95), (x, -0.45, 4.0), 0.035)
        F.cyl(GD, x, -0.45, 3.68, 3.95, 0.16, 0.05, 8)
        if not K.FAR:
            F.f("se_lamp", [(x - 0.09, -0.54, 3.675), (x - 0.09, -0.36, 3.675), (x + 0.09, -0.36, 3.675), (x + 0.09, -0.54, 3.675)])
            g = F.game(x, -0.5, 3.62)
            K.LAMPS.append([round(v, 2) for v in g] + [round(-F.dn[0], 3), round(F.dn[1], 3)])
    top = [Op(x, 1.0, 8.0, 1.35, "seg", 0.14) for x in (W * 0.29, W * 0.71)]
    F.wall(BR, 0, W, 4.35, E, top)
    for o in top:
        F.sash(o, WHITE, 2, 1, "#1c2333")
        F.arch_band("#34496b", o, 0.16, 0.06, foot=False)
        F.box("#34496b", o.cx - 0.1, o.cx + 0.1, o.top + 0.05, o.top + 0.4, 0.1)
    F.bay("#f0efe9", c, 1.25, 0.72, 0.6, 4.75, 7.35, 5.05, 1.95, WHITE, 1, 1, "#d8d6cc", BK)
    F.dentils(WHITE, c - 0.72, c + 0.72, 7.22, 0.72, 0.1, 0.08, 0.2)
    for x in (0.0, W - 0.42):
        F.box(BR, x, x + 0.42, 4.42, E + 0.2, 0.1, always=True)
        F.box("#34496b", x - 0.04, x + 0.46, E + 0.2, E + 0.36, 0.18, 0.3, "FKLRT")
    F.box("#34496b", 0.42, W - 0.42, E - 0.35, E - 0.2, 0.1)
    parapet(F, BR, 0, W, E, 0.1, "#34496b")
    for x in (0.28, W - 0.28):                                  # planters with little olive trees, tight to the wall
        F.box("#1f2124", x - 0.3, x + 0.3, -0.3, 0.75, 0.75, -0.15)
        F.box(GD, x - 0.32, x + 0.32, 0.75, 0.8, 0.77, -0.13)
        if not K.FAR:
            F.cyl("#6a5a44", x, -0.45, 0.8, 1.4, 0.03, n=5)
            for i in range(26):
                r = K.rng
                F.blob(r.choice(("#6f7d58", "#7c8a64", "#5f6f4c", "#8a9672")), x + r.uniform(-0.32, 0.32), -0.45 + r.uniform(-0.28, 0.28), 1.35 + r.uniform(-0.25, 0.85), r.uniform(0.12, 0.2))
            for i in range(5):
                F.blob("#c23a34", x - 0.2 + i * 0.1, -0.6, 0.85, 0.05)


def _cafe(F, o, y, n, door=False, curtain=False):
    """Full-height dark-framed restaurant glass with tables behind it."""
    if K.FAR:
        return
    I = lambda h: ("se_inside", h)
    DK, b = "#26282b", y + 1.5
    zt = o.top
    F.f(I("#4a382c"), [(o.x0, b, o.z0), (o.x1, b, o.z0), (o.x1, b, zt), (o.x0, b, zt)])
    F.f(I("#6a4a34"), [(o.x0, y, o.z0 + 0.01), (o.x1, y, o.z0 + 0.01), (o.x1, b, o.z0 + 0.01), (o.x0, b, o.z0 + 0.01)])
    F.f(I("#8a8072"), [(o.x0, b, zt), (o.x1, b, zt), (o.x1, y, zt), (o.x0, y, zt)])
    F.f(I("#3c2f27"), [(o.x0, y, o.z0), (o.x0, b, o.z0), (o.x0, b, zt), (o.x0, y, zt)])
    F.f(I("#3c2f27"), [(o.x1, b, o.z0), (o.x1, y, o.z0), (o.x1, y, zt), (o.x1, b, zt)])
    if not door:
        for i in range(n):
            c = o.x0 + o.w * (i + 0.5) / n
            F.box(I("#9a6a40"), c - 0.38, c + 0.38, 0.74, 0.79, -(y + 0.35), y + 1.0, "FLRT")
            F.box(I("#3a3430"), c - 0.04, c + 0.04, 0.05, 0.74, -(y + 0.65), y + 0.72, "FLR")
            for e in (-1, 1):
                F.box(I("#b07c48"), c + e * 0.52 - 0.03, c + e * 0.52 + 0.03, 0.05, 0.95, -(y + 0.5), y + 0.85, "FLRT")
            F.box(I("#e8e4d8"), c - 0.05, c + 0.05, 0.79, 0.92, -(y + 0.6), y + 0.7, "FLRT")
    if curtain:
        F.rect(I("#d8d2c2"), o.x0, o.x0 + o.w * 0.22, 0.6, zt, y + 0.12)
        F.rect(I("#d8d2c2"), o.x1 - o.w * 0.22, o.x1, 0.6, zt, y + 0.12)
    F.pane("se_clear", o, y)
    F.frame(o, DK, y, 0.07, 0.05)
    F.box(DK, o.x0, o.x1, o.z0, 0.42, 0.04 - y, y, "FT")
    F.box(DK, o.x0, o.x1, 2.12, 2.2, 0.05 - y, y, "FTB")
    m = n if n > 1 else 0
    for i in range(1, m):
        x = o.x0 + o.w * i / m
        F.box(DK, x - 0.03, x + 0.03, o.z0, zt, 0.05 - y, y, "FLR")
    if door:
        for x in (o.cx - 0.42, o.cx, o.cx + 0.42):
            F.box(DK, x - 0.04, x + 0.04, o.z0, 2.15, 0.06 - y, y, "FLR")
        F.box("#b9bcbc", o.cx - 0.1, o.cx - 0.07, 0.9, 1.3, 0.12 - y, y - 0.05, "FLR")


def arcade():        # R 219: modern red brick over a white arcade of nine tall openings; a way through to the yard at its north-west end
    R = [(-1736.3, 205.0), (-1747.5, 213.5), (-1746.1, 215.2), (-1744.9, 216.9), (-1737.7, 227.4), (-1741.7, 230.3), (-1740.4, 232.3), (-1744.8, 235.4), (-1743.6, 237.2),
         (-1747.1, 239.3), (-1745.8, 241.1), (-1750.1, 244.0), (-1744.7, 252.1), (-1740.5, 248.9), (-1742.4, 246.5), (-1738.0, 243.5), (-1739.1, 241.7), (-1735.3, 239.2),
         (-1736.1, 238.0), (-1730.5, 233.8), (-1731.6, 232.1), (-1726.5, 228.6), (-1727.7, 227.0), (-1723.1, 223.8), (-1733.5, 209.3), (-1734.9, 207.2), (-1735.9, 205.6)]
    Y, BR, WH, H, E = 7.98, "se_modred", "#e9e5da", 3.05, 8.7
    A, J, Z = R[0], R[24], R[23]                                 # yard-side corner, the pier beside the way through, the alley corner
    F, P = Frame(J, Z, R[4], Y), Frame(A, J, R[1], Y)
    W, PW = F.W, P.W
    # over the way through: two floors on a concrete lid, open below from the street to the yard
    wing = [A, R[1], R[2], R[3], J]
    body(BR, wing, Y + H, Y + E, skip=[(A, J), (R[3], J)], cap=FLAT)
    K.face("#b9b2a2", [K.wpt(*p, Y + H) for p in K._ccw([A, R[1], R[3], J])[::-1]])
    for a, b, i in ((A, R[1], (-1744.0, 206.0)), (J, R[3], (-1732.0, 220.0))):
        N = Frame(a, b, i, Y)
        N.wall(BR, 0, N.W, -0.6, H)
    sashes_modern(P, BR, 0, PW, H + 0.35, E, [PW * 0.27, PW * 0.75])
    P.box("#cfc8b6", 0, PW, H, H + 0.35, 0.08, 0.3, "FLRB", always=True)
    P.box("#cfc8b6", PW - 0.32, PW, -0.6, H, 0.02, 0.4, "FLR", always=True)
    # the long part
    body(BR, [J, Z, R[22], R[21], R[20], R[19], R[18], R[17], R[16], R[15], R[14], R[13], R[12], R[11], R[10], R[9], R[8], R[7], R[6], R[5], R[4], R[3]], Y - 0.4, Y + E,
         skip=[(J, Z), (Z, R[22]), (R[3], J)], cap=FLAT)
    K.face(BR, [K.wpt(*J, Y + H), K.wpt(*R[3], Y + H), K.wpt(*R[3], Y + E), K.wpt(*J, Y + E)])
    S = Frame(Z, R[22], R[3], Y)
    nb, ns, t = 9, 3, 0.4
    pt = W / nb
    left = F.loc(Z)[0] < 1                                       # the alley corner is at the left-hand end of the street front
    fx = (lambda i: (i + 0.5) * pt) if left else (lambda i: W - (i + 0.5) * pt)
    fo = [Op(fx(i), pt - 0.4, 0.0, 2.35, "soft", 0.42) for i in range(nb)]
    so = [Op((i + 0.5) * S.W / ns, S.W / ns - 0.4, 0.0, 2.35, "soft", 0.42) for i in range(ns)]
    dark = "#26282b"
    for G, w, ops in ((F, W, fo), (S, S.W, so)):
        G.wall(WH, 0, w, -0.6, 3.45, ops, t=t)
        for o in ops:                                            # the little step under each springing
            for x, e in ((o.x0, -1), (o.x1, 1)):
                G.box("#f1eee6", min(x, x + e * 0.2), max(x, x + e * 0.2), 2.28, 2.36, 0.04, 0.0, "FLRTB")
        G.box("#dad6ca", 0, w, 3.4, 3.5, 0.04)
    F.text("RESTAURANT", fx(3.4), 3.12, 0.02, 0.3, "#4a4440", 3.2)
    F.text("PIZZA & PASTA", fx(5.7), 3.12, 0.02, 0.3, "#4a4440", 3.6)
    S.text("RESTAURANT", S.W * 0.5, 3.12, 0.02, 0.28, "#4a4440", 3.0)
    # the open walk behind the first two arches and round the corner: glass at its far side, a door at its end
    dp, wx = 5.2, 2 * pt
    xa, xb = (0.0, wx) if left else (W - wx, W)
    if not K.FAR:
        I = lambda h: ("se_inside", h)
        F.f("se_paving", [(xa, 0, 0.03), (xb, 0, 0.03), (xb, dp, 0.03), (xa, dp, 0.03)])
        F.f("#cfcabd", [(xa, dp, 2.85), (xb, dp, 2.85), (xb, 0.0, 2.85), (xa, 0.0, 2.85)])
        e = xb if left else xa                                   # the restaurant's side glass, seen along the walk
        a, b, i = F.game(e, t, 0), F.game(e, dp, 0), F.game(e + (1 if left else -1), 2, 0)
        for G, gw in ((Frame((a[0], a[2]), (b[0], b[2]), (i[0], i[2]), Y), dp - t), (Frame(back(F, xa, dp), back(F, xb, dp), back(F, xa, dp + 2), Y), wx)):
            o = Op(gw / 2, gw - 0.1, 0.05, 2.75)
            G.wall(dark, 0, gw, 0.0, 2.85, [o], t=0.05)
            _cafe(G, o, 0.05, max(1, int(gw / 1.3)))
        for G, ops in ((F, fo[:2]), (S, so)):                   # the posts seen from inside the walk
            gx = sorted([o.x0 for o in ops] + [o.x1 for o in ops])
            gx = [gx[0] - 0.2] + gx + [gx[-1] + 0.2]
            for p0, p1 in zip(gx[::2], gx[1::2]):
                G.rect(WH, p1, p0, 0.0, 2.85, t)
            for o in ops:
                c = o.curve()
                for (px, pz), (qx, qz) in zip(c, c[1:]):
                    if abs(px - qx) > 1e-4:
                        G.f(WH, [(px, t, pz), (qx, t, qz), (qx, t, 2.85), (px, t, 2.85)])
    for i in range(2, nb):                                       # the other arches: dark glass close behind, one of them the way in
        o = fo[i]
        if K.FAR:
            continue
        deep = 1.0 if i == 7 else t                              # the recessed door near the yard
        g = Op(o.cx, o.w, 0.05, o.top - 0.05)
        if i == 7:
            for x, m in ((o.x0, 1), (o.x1, -1)):
                q = [(x, t, 0), (x, deep, 0), (x, deep, 2.8), (x, t, 2.8)]
                F.f("#b9b4a8", q if m > 0 else q[::-1])
            F.f("#8a5a40", [(o.x0, t, 0.04), (o.x1, t, 0.04), (o.x1, deep, 0.04), (o.x0, deep, 0.04)])
            F.f("#cfcabd", [(o.x0, deep, 2.75), (o.x1, deep, 2.75), (o.x1, t, 2.75), (o.x0, t, 2.75)])
        _cafe(F, g if i == 7 else Op(o.cx, o.w, 0.05, o.z1 - 0.05, "soft", 0.42), deep, 1, door=i in (5, 7), curtain=i in (2, 4))
    for i in (2, 3, 4, 5, 6, 8):                                 # swan-neck lamps under the brick
        F.beam(IRON, (fx(i) + pt / 2, 0, 3.52), (fx(i) + pt / 2, -0.35, 3.5), 0.035)
        F.cyl(IRON, fx(i) + pt / 2, -0.38, 3.3, 3.46, 0.13, 0.05, 8)
    # two floors of wide pivot windows, one to each stepped length of brickwork
    cx = [1.6 * pt, 3.45 * pt, 5.3 * pt, 7.2 * pt]
    ed = [0.0, 2.5 * pt, 4.35 * pt, 6.25 * pt, W]
    for j in range(4):
        a, b, c = ed[j], ed[j + 1], cx[j]
        if not left:
            a, b, c = W - b, W - a, W - c
        G = F
        y = -0.26 if j % 2 else 0.0
        sashes_modern(F, BR, a, b, 3.45, E + (0.28 if j % 2 else 0.0), [c], y=y)
        if j % 2:
            F.box(BR, a, b, 3.45, E + 0.28, 0.26, 0.0, "LRB", always=True)
        F.box("#7d3f2c", a, b, E + (0.28 if j % 2 else 0.0), E + (0.42 if j % 2 else 0.14), 0.05 - y, 0.3, "FKLRT", always=j % 2 == 1)
    sashes_modern(S, BR, 0, S.W, 3.45, E, [S.W * 0.27, S.W * 0.73])
    for G, w in ((S, S.W), (P, PW)):
        G.box("#7d3f2c", 0, w, E, E + 0.14, 0.05, 0.3, "FKLRT")
    # the stepped side to the alley: windows on every step, and a white-framed ground floor on the first ones
    rg = R[12:23][::-1]
    for i, (a, b) in enumerate(zip(rg, rg[1:])):
        L = math.hypot(a[0] - b[0], a[1] - b[1])
        mx, mz = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
        dx, dz = (b[0] - a[0]) / L, (b[1] - a[1]) / L
        G = Frame(a, b, (mx - dz * 2, mz + dx * 2), Y)          # the building lies to the right going away from the street
        cs = bays(0, G.W, 2) if L > 4 else [G.W / 2]
        z0 = [4.35, 6.85] if i > 5 else [1.0, 4.35, 6.85]
        for z in z0:
            for c in cs:
                w = 1.35 if L > 4 else 0.85
                if K.FAR:
                    if L > 4:
                        G.rect(("se_glass", "#000000"), c - w / 2, c + w / 2, z, z + 1.2, -0.03)
                    continue
                G.rect("#8a8276", c - w / 2 - 0.08, c + w / 2 + 0.08, z - 0.08, z + 1.28, -0.02)
                G.rect(("se_glass", K.rng.choice(["#000000", "#ffb060", "#000000"])), c - w / 2, c + w / 2, z, z + 1.2, -0.035)
                G.rect("#a9acad", c + w * 0.2, c + w / 2, z, z + 1.2, -0.045)
                G.rect("#8a8276", c + w * 0.14, c + w * 0.2, z, z + 1.2, -0.05)
                G.box("#5a3326", c - w / 2 - 0.08, c + w / 2 + 0.08, z - 0.2, z - 0.08, 0.05)


def sashes_modern(F, mat, x0, x1, z0, z1, cols, y=0.0):
    """Two floors of plain wide pivot windows in pale metal frames."""
    ops = [Op(c, 1.6, z, 1.3) for c in cols for z in (4.3, 6.8)]
    F.wall(mat, x0, x1, z0, z1, ops, y=y, t=0.12)
    for o in ops:
        if K.FAR:
            continue
        F.pane(("se_glass", K.rng.choice(["#000000", "#ffb060", "#000000"])), o, y + 0.12)
        k = K.rng.random()
        if k < 0.6:                                             # net curtains
            F.rect("#a9acad", o.x0 + 0.08, o.x0 + o.w * (0.3 if k < 0.4 else 0.5), o.z0, o.z1, y + 0.112)
            F.rect("#9ea1a2", o.x1 - o.w * (0.3 if k < 0.4 else 0.46), o.x1 - 0.08, o.z0, o.z1, y + 0.112)
        F.frame(o, "#c9c8c2", y + 0.12, 0.07, 0.08)
        F.box("#5a3326", o.x0 - 0.05, o.x1 + 0.05, o.z0 - 0.16, o.z0, 0.05 - y, y)


# ============================================================================== the Eagle Tavern

def eagle():         # R 273: blue-grey painted brick, slate-blue pub front, a two-storey wing with its own small front
    R = [(-1702.9, 248.2), (-1705.4, 249.9), (-1706.9, 247.7), (-1714.3, 253.9), (-1711.1, 258.4), (-1710.7, 258.1), (-1707.9, 261.6), (-1706.8, 260.7), (-1706.0, 261.5),
         (-1705.2, 260.5), (-1702.3, 263.4), (-1700.3, 261.2), (-1697.7, 258.2), (-1700.2, 255.6), (-1698.2, 254.1)]
    F, G = Frame(R[0], R[14], R[4], 6.92), Frame(R[13], R[12], R[10], 6.72)
    BR, SL, TR, E = "se_greyblue", "#3a3f4a", "#474d5a", 8.5
    W = F.W
    INK = "#dcc684"
    block(F, E, 7.4, BR, drop=2.4, rise=1.3, kind="x", right="se_modern")
    rear(F, R, 5.0, BR, [(R[0], R[14]), (R[13], R[12]), (R[14], R[13])], drop=2.4)
    F.shopfront(0, W, 3.6, SL, "#3c424f", [("d", 1.35), ("w", 1.9, (1, 0)), ("d", 1.0), ("w", 1.7, (1, 0)), ("d", 0.7)], "THE EAGLE TAVERN", INK, fh=0.55, size=0.4, trim=TR, cornice=SL, back="#4a3424", riser=0.95,
                goods=["#8a5a2c", "#b8803c", "#5a3a22", "#c8b080"], dcol="#4f5a72")
    F.box("#26282c", 0, W, -0.6, 0.12, 0.09)
    F.text("HOME COOKED FOOD", W * 0.33, 0.62, 0.05, 0.15, INK, 1.5)
    F.text("LIVE MUSIC", W * 0.71, 0.62, 0.05, 0.15, INK, 1.2)
    if not K.FAR:                                               # lattice lights over the windows, spikes along the cornice
        for i in range(26):
            x = 0.2 + (W - 0.4) * i / 25
            F.beam(IRON, (x, -0.22, 3.6), (x, -0.22, 3.75), 0.02)
    xs = [W * 0.17 + 0.95, W - 1.35]
    lo = [Op(x, 0.95, z, h, "seg", 0.12) for x in xs for z, h in ((4.05, 1.45), (6.45, 0.85))]
    F.wall(BR, 0, W, 3.6, E, lo)
    for o in lo:
        F.sash(o, "#4a5468", 1 if o.h > 1 else 0, 1, "#4a5468")
    F.box("#5f6878", 0, W, E, E + 0.12, 0.05, 0.3, "FKLRT")
    c = (xs[0] + xs[1]) / 2 + 0.2
    F.text("THE", c - 0.3, 7.12, 0.02, 0.36, "#efe6c4", 1.1)
    F.text("EAGLE TAVERN", c - 0.1, 6.55, 0.02, 0.4, "#efe6c4", 2.45)
    F.text("EAT  DRINK  RELAX", c, 6.1, 0.02, 0.13, "#d8d0b4", 2.2)
    F.hanging(W * 0.62, 5.55, 0.35, 0.8, 1.35, "#22252c", "EAGLE", "#d9b45c", 0.17, art=[("#d9b45c", 0.17, 0.27, 0.12, 10), ("#22252c", 0.07, 0.1, 0.2, 6)])
    F.lantern(W - 0.15, 4.35, 0.6)
    F.pipe(0.08, 3.7, E - 0.2, "#465064")
    # the wing, set back at the left-hand end
    w, e = G.W, 5.35
    q = [R[13], R[12], R[11], (-1704.6, 259.9)]
    body(BR, [R[13], R[12], R[11], R[10], R[9]], G.y0 - 1.4, G.y0 + e, skip=[(R[13], R[12])])
    a, b = back(G, 0, 0), back(G, w, 0)
    roof("se_tile", BR, [a, b, back(G, w, 5.5), back(G, 0, 5.5)], G.y0 + e, 1.7, "x", 0.12)
    G.shopfront(0, w, 2.95, SL, "#3c424f", [("d", 0.9), ("w", 1.7, (1, 0))], "FAMILY GARDEN", INK, fh=0.38, size=0.24, trim=TR, cornice=SL, back="#4a3424", riser=0.95, dcol="#4f5a72")
    G.text("SUNDAY JAZZ", w * 0.66, 0.62, 0.05, 0.14, INK, 1.4)
    sashes(G, BR, 0, w, 2.95, e, [(3.45, 1.25, [w * 0.55], 1.1, 2, 1)], col="#55607a", sill="#4a5468")


# ============================================================================== the cathedral garden and the lane gate

def garden():        # the low stone wall, the steps, the memorial cross, the dark red beds and the notice board
    A, D = (-1797.0, 94.4), (-1783.9, 118.9)
    F = Frame(A, D, (-1800.0, 110.0), 7.2)
    W = F.W
    ST, CP = "se_rubble", "#b3a98f"
    s = F.loc((-1792.2, 103.2))[0] + 0.35                              # the mapped steps
    for a, b in ((0.0, s - 1.15), (s + 1.15, W)):
        n = max(1, int((b - a) / 4.0))
        for i in range(n):                                      # follows the pavement's gentle rise
            x0, x1 = a + (b - a) * i / n, a + (b - a) * (i + 1) / n
            F.box(ST, x0, x1, -0.7, 0.58, 0.0, 0.42, "FKLR", always=True)
            F.box(CP, x0, x1, 0.58, 0.7, 0.05, 0.47, "FKLRTB", always=True)
    for e in (-1, 1):                                          # square ends beside the steps
        F.box(CP, s + e * 1.15 - 0.22, s + e * 1.15 + 0.22, -0.7, 0.76, 0.1, 0.55, "FKLRT", always=True)
    for i in range(4):                                         # four shallow steps up to the path
        F.box("#c2baa4", s - 0.95, s + 0.95, -0.6, 0.05 + i * 0.085, 0.05 - i * 0.36, 2.2, "FT", always=True)
    if not K.FAR:
        for e in (-1, 1):                                       # black handrails
            x = s + e * 0.9
            for y, z in ((0.1, 0.05), (1.55, 0.3)):
                F.cyl(IRON, x, y, z, z + 0.95, 0.022, n=5)
            F.beam(IRON, (x, -0.15, 0.95), (x, 1.75, 1.28), 0.045)
            F.beam(IRON, (x, 0.1, 0.55), (x, 1.55, 0.8), 0.03)
    # the memorial: stepped eight-sided base, tapering shaft, a plain cross
    g = F.loc((-1802.2, 109.2))
    m = [("#d9d6cb", 1.5, 1.5, 0.35, 0.62), ("#dedbd1", 1.15, 1.15, 0.62, 0.9), ("#e2dfd6", 0.82, 0.78, 0.9, 1.85), ("#d9d6cb", 0.9, 0.7, 1.85, 2.05), ("#e4e1d8", 0.33, 0.2, 2.05, 5.2)]
    for c, r0, r1, a, b in m:
        F.cyl(c, g[0], g[1], a if a > 0.4 else -0.2, b, r0, r1, 8, always=True, turn=math.pi / 8)
    F.cyl("#d9d6cb", g[0], g[1], 5.2, 5.45, 0.2, 0.34, 8, always=True)
    F.box("#e4e1d8", g[0] - 0.12, g[0] + 0.12, 5.45, 6.75, 0.1 - g[1], g[1] + 0.1, "FKLRT", always=True)
    F.box("#e4e1d8", g[0] - 0.46, g[0] + 0.46, 6.1, 6.34, 0.1 - g[1], g[1] + 0.1, "FKLRTB", always=True)
    if not K.FAR:                                               # beds of dark red planting either side of the path
        r = K.rng
        for (x0, x1, y0, y1) in ((s - 9.0, s - 3.2, 3.6, 5.0), (s + 2.6, s + 8.4, 4.4, 5.8)):
            for i in range(190):
                x, y = r.uniform(x0, x1), r.uniform(y0, y1)
                u = (x - (x0 + x1) / 2) / ((x1 - x0) / 2)
                if u * u + ((y - (y0 + y1) / 2) / ((y1 - y0) / 2)) ** 2 > 1:
                    continue
                F.blob(r.choice(("#7a2430", "#8c2c38", "#6a1f2a", "#7d3038", "#5a4a34", "#4d5a34")), x, y, 0.22 + y * 0.06 + r.uniform(0.0, 0.28), r.uniform(0.16, 0.26))
    # a blue notice board on two posts, just inside the wall at its left-hand end
    for b0 in (1.1, W - 3.3):                                  # and another at the terrace end
        for x in (b0, b0 + 1.7):
            F.box("#1c1d20", x - 0.05, x + 0.05, -0.2, 2.15, -0.9, 1.0, "FKLRT")
        F.box("#1c1d20", b0 - 0.1, b0 + 1.8, 1.15, 2.1, -0.86, 0.94, "FKLRTB")
        F.box("#5d78ad", b0 - 0.04, b0 + 1.74, 1.4, 2.04, -0.85, 0.86, "F")
        F.text("ROCHESTER", b0 + 0.85, 1.86, -0.835, 0.17, "#e8e6dc", 1.5)
        F.text("CATHEDRAL", b0 + 0.85, 1.6, -0.835, 0.17, "#e8e6dc", 1.5)
    # old red brick boundary walls either side of the lawn, in lengths that follow the rising ground
    for p, q, i, g in (((-1794.4, 124.6), (-1804.0, 130.1), (-1802.0, 120.0), (7.9, 8.45, 8.8)), ((-1806.4, 99.6), (-1816.0, 104.5), (-1810.0, 108.0), (8.2, 8.35, 8.5))):
        for k in range(3):
            B = Frame(K._mid(p, q, k / 3), K._mid(p, q, (k + 1) / 3), i, g[k])
            B.box("se_brown", 0, B.W, -0.9, 1.55, 0.0, 0.32, "FKLR", always=True)
            B.box("#8a5a48", 0, B.W, 1.55, 1.67, 0.05, 0.37, "FKLRTB", always=True)


def lane_arch():     # the iron lantern arch and open gates of La Providence, clear of the lane
    c, ax = (-1732.35, 175.25), (0.8455, -0.5340)                # lane centre here, and its direction away from the street
    v = (ax[1], -ax[0])
    P = lambda a, u: (c[0] + ax[0] * a + v[0] * u, c[1] + ax[1] * a + v[1] * u)
    h = 2.55
    F = Frame(P(0, -h), P(0, h), P(5, 0), 7.8)
    W = F.W
    for x in (0.0, W):
        F.cyl(IRON, x, 0, -0.4, 3.15, 0.1, n=8, always=True)
        F.cyl(IRON, x, 0, -0.4, 0.25, 0.16, n=8)
        F.cyl(IRON, x, 0, 3.15, 3.4, 0.14, 0.03, 8)
    pts = [(W / 2 - W / 2 * math.cos(math.pi * i / 10), 3.1 + 0.85 * math.sin(math.pi * i / 10)) for i in range(11)]
    for a, b in zip(pts, pts[1:]):
        F.beam(IRON, (a[0], 0, a[1]), (b[0], 0, b[1]), 0.07, always=True)
    for e in (-1, 1):
        F.beam(IRON, (W / 2 + e * 0.42, 0, 3.93), (W / 2 + e * 0.24, 0, 3.2), 0.035)
    F.beam(IRON, (W / 2 - 0.24, 0, 3.2), (W / 2 + 0.24, 0, 3.2), 0.035)
    m = W / 2
    if not K.FAR:                                               # the lantern in the crown
        lo, hi = 0.09, 0.17
        A = [(m + i * lo, j * lo, 3.24) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        B = [(m + i * hi, j * hi, 3.6) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        for i in range(4):
            j = (i + 1) % 4
            F.f("se_lamp", [A[i], A[j], B[j], B[i]])
            F.beam(IRON, A[i], B[i], 0.02)
            F.f(IRON, [B[i], B[j], (m, 0, 3.8)])
        g = F.game(m, 0, 3.42)
        K.LAMPS.append([round(t, 2) for t in g] + [round(-F.dn[0], 3), round(F.dn[1], 3)])
    for x, e in ((0.0, -1), (W, 1)):                           # each gate leaf stands open along the lane
        a, b = P(0.12, -h if x == 0 else h), P(2.3, -h if x == 0 else h)
        if F.loc(a)[0] < W / 2 and x > 0 or F.loc(a)[0] > W / 2 and x == 0:
            a, b = P(0.12, h if x == 0 else -h), P(2.3, h if x == 0 else -h)
        G = Frame(a, b, P(1, 0), 7.75)
        G.spikes(0, G.W, 0.1, 1.9, 0.0, IRON, 0.13)
        G.box(IRON, 0, G.W, 0.95, 1.05, 0.02, 0.02, "FKTB")


def posts():         # black lamp posts with four-sided lanterns, on the line of the bollards
    for x, z in ((-1779.5, 109.0), (-1769.4, 126.1), (-1755.9, 147.8), (-1810.35, 65.9), (-1792.74, 99.82)):
        y = {109.0: 7.16, 126.1: 7.38, 147.8: 7.55, 65.9: 6.98, 99.82: 7.13}[z]
        s = 1 if x > -1790 else -1
        F = Frame((x, z), (x + 0.51 * s, z + 0.86 * s), (x + 0.86 * s, z - 0.51 * s), y)
        for a, b, r0, r1 in ((-0.2, 0.32, 0.17, 0.16), (0.32, 0.42, 0.2, 0.2), (0.42, 1.15, 0.13, 0.11), (1.15, 1.25, 0.15, 0.13), (1.25, 3.5, 0.065, 0.05), (2.55, 2.63, 0.09, 0.09)):
            F.cyl(IRON, 0, 0, a, b, r0, r1, 8, always=r0 != 0.09)
        F.beam(IRON, (-0.32, 0, 3.12), (0.32, 0, 3.12), 0.035)
        F.cyl(IRON, 0, 0, 2.3, 2.56, 0.14, 0.36, 8, cap=False)      # a flower bowl round the shaft
        F.cyl('#2a2c2e', 0, 0, 2.56, 2.6, 0.38, 0.38, 8)
        if not K.FAR:
            for i in range(14):
                a = 2 * math.pi * i / 14
                F.blob(K.rng.choice(('#c23a34', '#b83a50', '#4f7440', '#5d8248', '#d88a9a')), 0.25 * math.cos(a), 0.25 * math.sin(a), 2.66, 0.11)
        lo, hi, z0, z1 = 0.1, 0.21, 3.56, 4.06
        A = [(i * lo, j * lo, z0) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        B = [(i * hi, j * hi, z1) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        C = [(i * 0.09, j * 0.09, z1 + 0.2) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        for i in range(4):
            j = (i + 1) % 4
            F.f("se_lamp", [A[i], A[j], B[j], B[i]])
            F.f(IRON, [B[i], B[j], C[j], C[i]])
            F.beam(IRON, A[i], B[i], 0.028)
            F.beam(IRON, B[i], B[j], 0.035)
        F.cyl(IRON, 0, 0, 3.48, 3.57, 0.05, 0.13, 6)
        F.cyl(IRON, 0, 0, z1 + 0.2, z1 + 0.42, 0.1, 0.02, 6)
        g = F.game(0, 0, 3.8)
        K.LAMPS.append([round(t, 2) for t in g] + [round(-F.dn[0], 3), round(F.dn[1], 3)])


GROUPS = {
    "n1": ((-1802.0, 63.0), [ornate, blue_fascia, white_doors, white_ground, barber, white_pair, steak_house, ironmonger]),
    "n2": ((-1770.0, 118.0), [yard_cafe, weatherboards, gordon, housewares, visitor_centre]),
    "six": ((-1750.0, 143.0), [six_poor]),
    "n3": ((-1738.0, 170.0), [carriage_house, providence_north, providence_south, lane_arch]),
    "lane": ((-1700.0, 150.0), [lane_range]),
    "n4": ((-1716.0, 208.0), [offices, brewers, old_house, comics]),
    "s1": ((-1808.0, 80.0), [stone_bank, alley_house, terrace]),
    "s2": ((-1774.0, 145.0), [garden_row, cream_low, bow_house, teal_shop]),
    "s3": ((-1758.0, 170.0), [cream_offices, farm_shop, two_shops, trattoria]),
    "s4": ((-1740.0, 205.0), [timber_pair, white_shop, blue_grill, arcade]),
    "eagle": ((-1702.0, 254.0), [eagle]),
    "garden": ((-1795.0, 106.0), [garden]),
    "posts": ((-1780.0, 109.0), [posts]),
}


def main():
    want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    log, data = [], {}
    jp = os.path.join(HERE, "sv_roch_east.json")
    if os.path.exists(jp):
        data = json.load(open(jp))
    ok = True
    for g, (org, fns) in GROUPS.items():
        if want and g not in want:
            continue
        try:
            for far in (False, True):
                K.FAR = far
                K.reset(org)
                for fn in fns:
                    n = K.tris()
                    K.REAR = None
                    fn()
                    log.append("  %s%s: %d tris" % (fn.__name__, " far" if far else "", K.tris() - n))
                if not far:
                    data[g] = {"origin": org, "signs": list(K.SIGNS), "lamps": list(K.LAMPS)}
                nm = "sv_re_" + g + ("_far" if far else "")
                log.append(K.export(os.path.join(MODELS, nm + ".glb"), nm))
        except Exception:
            ok = False
            log.append(traceback.format_exc())
    json.dump(data, open(jp, "w"), indent=0)
    log.append("DONE" if ok else "FAILED")
    open(os.path.join(HERE, "sv_roch_east.log"), "w").write("\n".join(log) + "\n")


main()