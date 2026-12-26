# Rochester High Street, west end (part A): the Royal Crown with the buff block behind it, the orange brick corner
# pub at the mouth of the High Street, and the railway beside Corporation Street (cream and green plate girders on
# round columns, then the brown brick wall with blind arches and its orange-red length), on the mapped outlines.
# The Guildhall's mansard wing and clock tower are in lm_rochester_guildhall.py. Placed by scripts/lm_roch_a.gd.
#
# Run: blender-launcher.exe --background --python tools/blender/lm_roch_a.py   (log: tools/blender/roch_a.log)
#      add  -- name [name ...]  to build only royal_crown, crown_rear, corner_pub, rail_girder or rail_wall
import bpy, math, os, sys, json, traceback, random
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import kit
importlib.reload(kit)
import roch_a_kit
importlib.reload(roch_a_kit)
from roch_a_kit import *
import roch_a_kit as K

LOG = os.path.join(kit.HERE, "roch_a.log")
WHITE, BLACK, LEAD = "#e9e8e2", "#1d1e20", "#6f757a"
OUT = []


class Off:
    """A wall face moved `d` metres out (or in): for windows in dormers and door cases."""
    def __init__(self, w, d):
        self.w, self.d, self.L = w, d, w.L

    def P(self, u, o, z):
        return self.w.P(u, o + self.d, z)

    def cuts(self, a, b):
        return self.w.cuts(a, b)


def done(name, cam, lens=50, zoom=1.0):
    K.flush()
    info = kit.finish(name, cam=cam, lens=lens, zoom=zoom)
    OUT.append(info)
    OUT.append(K.far(name, 0.14 if name == "ra_rail_girder" else 0.3))


# ------------------------------------------------------------------------------------------- the Royal Crown

A, T1, T2, C = (-1937.3, -141.6), (-1945.6, -152.0), (-1950.5, -152.5), (-1958.6, -145.7)
D0, D1 = (-1952.9, -138.8), (-1946.8, -132.7)


def cross_pt(p, q, r, s):
    a, b = q - p, s - r
    t = ((r.x - p.x) * b.y - (r.y - p.y) * b.x) / (a.x * b.y - a.y * b.x)
    return p + a * t


def royal_crown():
    start(-1948.0, -143.0, 7.6)
    a, t1, t2, c, d0, d1 = [g2b(p) for p in (A, T1, T2, C, D0, D1)]
    V = cross_pt(a, t1, c, t2)
    left, right = Wall([a, t1], blender=True), Wall([t2, c], blender=True)
    n0, n1 = left.N(0), right.N(0)
    a0, a1 = math.atan2(n0.y, n0.x), math.atan2(n1.y, n1.x)
    if a1 < a0:
        a1 += math.tau
    half = (a1 - a0) / 2
    R = ((V - t1).length + (V - t2).length) / 2 / math.tan(half)

    def corner(i):
        """The rounded corner's points on the outline moved in by i."""
        q = inset(ccw([a, V, c, d0, d1]), i)
        v = min(q, key=lambda p: (p - V).length)
        r = max(R - i, 0.02)
        m = Vector((math.cos((a0 + a1) / 2), math.sin((a0 + a1) / 2)))
        ctr = v - m * (r / math.cos(half))
        return [ctr + Vector((math.cos(a0 + (a1 - a0) * k / 7), math.sin(a0 + (a1 - a0) * k / 7))) * r for k in range(8)], q

    pts, q = corner(0.0)
    ctr = pts[0] - n0 * R
    bend = Wall(None, arc=(ctr, R, a0, a1))
    rear = Wall([c, d0, d1, a], blender=True)
    BR, H = "ra_buff", 8.3
    ST = 4.2
    # left (High Street forecourt) face, the rounded corner, the Esplanade face
    g1 = [op(u, 0.78, 1.0, 3.0, 0.2) for u in (1.3, 3.5, 5.8, 10.7)] + [op(8.1, 0.95, 0.05, 3.0, 0.22, door=1)]
    f1 = [op(u, 0.82, 4.6, 6.6, 0.2) for u in (1.7, 6.2, 8.7, 11.1)]
    g2 = [op(1.05, 1.15, 1.15, 3.0, 0.22), op(2.75, 1.5, 0.0, 3.05, 0, door=2), op(4.45, 1.15, 1.15, 3.0, 0.22)]
    f2 = [op(1.0, 1.15, 4.6, 6.65, 0.24), op(4.5, 1.15, 4.6, 6.65, 0.24)]
    g3 = [op(u, 0.85, 1.05, 3.0, 0.2) for u in (2.2, 5.1, 8.1)]
    f3 = [op(u, 0.85, 4.6, 6.6, 0.2) for u in (2.2, 5.1, 8.1)]
    for o in g1 + g2 + g3 + [f1[1], f2[0], f3[2]]:
        o["lit"] = not o.get("door")
    for w, g, f in ((left, g1, f1), (bend, g2, f2), (right, g3, f3)):
        row(w, BR, 0, w.L, -1.2, ST, g, n=4)
        row(w, BR, 0, w.L, ST, H, f, n=4)
        for o in g:
            if o.get("door") == 2:
                continue
            if o.get("door"):
                glaze(w, o, frame=BLACK, glass="#15171a", bars=(1, 0), n=4)
            else:
                glaze(w, o, frame=BLACK, bars=(1, 1), sill=BR, n=4)
        for o in f:
            glaze(w, o, frame=BLACK, bars=(1, 1), sill="#cfc8b4", n=4)
            bx(w, "#4a3a2c", o["u"] - 0.45, o["u"] + 0.45, 4.6, 4.8, 0.14, 0.34, bottom=True)
            bx(w, "#4f6b39", o["u"] - 0.42, o["u"] + 0.42, 4.8, 5.02, 0.12, 0.38, bottom=False)
        bx(w, BR, 0, w.L, ST - 0.12, ST + 0.1, 0.14, 0.21, ends=False)                # string course
        bx(w, BR, 0, w.L, H - 0.95, H - 0.83, 0.14, 0.19, ends=False)
        nd = int(w.L / 0.42)
        for i in range(nd):                                                          # dentils under the eaves
            u = (i + 0.5) * w.L / nd
            bx(w, BR, u - 0.09, u + 0.09, H - 0.38, H - 0.2, 0.14, 0.25, top=False)
        bx(w, BR, 0, w.L, H - 0.2, H, 0.14, 0.3, ends=False)
        bx(w, BLACK, 0, w.L, H, H + 0.22, 0.0, 0.5, ends=False)                       # black gutter
    pg(left, BR, [(3.62, 4.6), (4.38, 4.6)] + arc(3.62, 4.38, 6.4, 0.2, 4)[::-1], 0.14, 0.17)   # blind window
    # corner door: black leaves between pale pilasters under a black cornice
    d = g2[1]
    glaze(bend, d, frame=BLACK, glass="#15171a", bars=(1, 1), n=1)
    bx(bend, BLACK, d["u"] - 0.6, d["u"] + 0.6, 0.0, 1.2, 0.02, 0.09)
    for s in (-1, 1):
        bx(bend, "#b9b7ab", d["u"] + s * 0.94 - 0.17, d["u"] + s * 0.94 + 0.17, -0.6, 3.2, 0.14, 0.34)
    bx(bend, "#b9b7ab", d["u"] - 1.12, d["u"] + 1.12, 3.15, 3.5, 0.14, 0.36)
    bx(bend, BLACK, d["u"] - 1.3, d["u"] + 1.3, 3.5, 3.68, 0.14, 0.55)
    for s in (-1, 1):                                                                 # iron lamp bracket over the door
        pg(bend, BLACK, [(d["u"] + min(0, s * 0.55), 3.72), (d["u"] + max(0, s * 0.55), 3.72), (d["u"] + 0.0, 4.45)], 0.3, 0.34, back=True)
    bx(bend, "#e8d9a8", d["u"] - 0.12, d["u"] + 0.12, 3.75, 4.1, 0.38, 0.6)
    letters(bend, "#3a2c14", "ROYAL CROWN", bend.L / 2 + 0.05, 6.9, 0.72, 0.14, 0.17, width=5.0)      # the shadow side
    letters(bend, "#d9c384", "ROYAL CROWN", bend.L / 2, 6.95, 0.72, 0.16, 0.25, width=5.0)
    # hanging sign on the left face and the menu board by the door
    bx(left, BLACK, 8.05, 8.13, 6.7, 6.78, 0.14, 1.3, back=True)
    bx(left, "#6b1f22", 8.04, 8.14, 5.35, 6.65, 0.3, 1.2, back=True)
    bx(left, "#d8cfae", 8.02, 8.16, 5.55, 6.15, 0.42, 1.08, back=True)
    bx(left, BLACK, 6.5, 7.35, 1.2, 2.7, 0.14, 0.2)
    for w, us in ((left, (2.8, 9.8, 13.1)), (right, (0.2, 10.3))):                     # rainwater pipes
        for u in us:
            bx(w, BLACK, u - 0.05, u + 0.05, -0.4, H, 0.14, 0.25, top=False, bottom=False)
    # the two sides away from the junction
    ops = [op(u, 0.9, z, z + 1.9, 0.15) for u in (rear.s[2] + 3.0, rear.s[2] + 7.0, rear.s[2] + 10.5) for z in (1.1,)]
    row(rear, BR, 0, rear.s[2], -1.2, H, [])
    row(rear, BR, rear.s[2], rear.L, -1.2, ST, ops, n=3)
    up = [op(o["u"], 0.9, 4.6, 6.5, 0.15) for o in ops]
    row(rear, BR, rear.s[2], rear.L, ST, H, up, n=3)
    for o in ops + up:
        glaze(rear, o, frame=BLACK, bars=(1, 1), sill=BR, n=3)
    bx(rear, BLACK, 0, rear.L, H, H + 0.22, 0.0, 0.4, ends=False)

    # roof: steep dark lower slope with the dormers, a flatter tiled one over it
    def rring(i):
        cs, q = corner(i)
        others = [min(q, key=lambda p: (p - x).length) for x in (c, d0, d1, a)]
        return cs + others
    r0, r1, r2 = rring(-0.42), rring(1.35), rring(4.7)
    loft("ra_mansard", r0, H + 0.2, r1, H + 2.05)
    loft("ra_tile", r1, H + 2.05, r2, H + 3.9)
    cap("ra_tile", r2, H + 3.9)

    def dormer(w, u, wd):
        z0, z1 = H + 0.35, H + 2.15
        pg(w, "#25282c", [(u - wd / 2, z0), (u + wd / 2, z0)] + arc(u - wd / 2, u + wd / 2, z1 - 0.28, 0.28, 4)[::-1], -2.3, -0.32)
        glaze(Off(w, -0.32), op(u, wd - 0.24, z0 + 0.12, z1 - 0.12, 0.2), frame="#3a3f45", bars=(1, 1), fw=0.05, n=4)
        pg(w, LEAD, arc(u - wd / 2 - 0.1, u + wd / 2 + 0.1, z1 - 0.26, 0.28, 4) + arc(u - wd / 2 - 0.1, u + wd / 2 + 0.1, z1 - 0.16, 0.3, 4)[::-1], -2.3, -0.2)
    for u in (1.9, 7.0, 9.3, 11.6):
        dormer(left, u, 1.15)
    for u in (0.95, bend.L - 0.95):
        dormer(bend, u, 1.35)
    for u in (2.0, 4.9, 7.9):
        dormer(right, u, 1.15)
    stack(left, BR, 4.6, -0.75, H + 0.1, 14.3, 1.7, 1.0, pots=0)
    stack(left, BR, 10.2, -5.0, H + 2.6, 14.0, 1.5, 1.0, pots=0)
    stack(right, BR, 2.6, -2.5, H + 2.2, 14.7, 1.3, 1.1, pots=1)
    done("ra_royal_crown", (0.35, 1.0, 0.25))


# ------------------------------------------------------------------------------- the block behind it, Esplanade

def crown_rear():
    start(-1955.0, -136.0, 7.2)
    BR, QU = "ra_buff2", "ra_buff"
    f = Wall([C, (-1965.4, -138.9)])
    # The mapped outline goes on to (-1952.1, -124.1), which is in the Esplanade: the block stops short, clear of its pavement.
    E0, E1 = (-1954.15, -126.35), (-1948.3, -134.2)
    side = Wall([(-1965.4, -138.9), E0])
    back = Wall([E0, E1])
    rest = Wall([E1, D0, C])
    L, DEP, E = f.L, 7.6, 10.7
    us = (1.7, 2.75, 5.0, 7.1, 8.1)
    rows = ((-1.2, 3.7, 1.15, 3.0), (3.7, 7.05, 4.35, 6.35), (7.05, E, 7.7, 9.3))
    for k, (z0, z1, a, b) in enumerate(rows):
        ops = [op(u, 0.78, a, b, 0.14) for u in us]
        if k == 0:
            ops[2] = op(5.0, 1.1, 0.2, 2.95, 0.0, door=1)
        row(f, BR, 0, L, z0, z1, ops, n=3)
        for i in ((0, 1), (3,), (2, 4))[k]:
            ops[i]["lit"] = 1
        for o in ops:
            if o.get("door"):
                glaze(f, o, frame=WHITE, glass="#1c1f22", bars=(1, 1), n=1)
            else:
                glaze(f, o, frame=WHITE, bars=(0, 1), sill="#cfc8b4", n=3)
        if k:
            bx(f, QU, 0, L, z0 - 0.1, z0 + 0.12, 0.14, 0.22, ends=False)
        sops = [op(u, 0.85, a, min(b, 8.9), 0.14) for u in (2.0, 5.4)]
        row(side, BR, 0, DEP, z0, z1, sops, n=3)
        for o in sops:
            glaze(side, o, frame=WHITE, bars=(0, 1), sill="#cfc8b4", n=3)
    for r in range(16):                                                              # brick quoins
        wd = 0.62 if r % 2 else 0.42
        for a, b in ((0.0, wd), (L - wd, L)):
            bx(f, QU, a, b, -0.3 + r * 0.67, -0.3 + r * 0.67 + 0.6, 0.14, 0.19)
    # white portico
    for s in (-1, 1):
        bx(f, WHITE, 5.0 + s * 0.8 - 0.13, 5.0 + s * 0.8 + 0.13, -0.6, 3.05, 0.14, 0.75)
    bx(f, WHITE, 3.9, 6.1, 3.05, 3.4, 0.14, 0.95)
    bx(f, "#b9b5aa", 4.2, 5.8, -0.6, 0.2, 0.1, 0.9)
    # front range: gabled, ridge along the Esplanade
    bx(f, BR, 0, L, -1.2, E, -DEP, -0.0, back=True, top=False, bottom=False)
    xp(f, BR, 0.0, L, [(0.0, E), (-DEP, E), (-DEP / 2, E + 3.0)])
    xp(f, "ra_slate", -0.2, L + 0.2, [(0.5, E - 0.12), (0.5, E + 0.06), (-DEP / 2, E + 3.3), (-DEP - 0.4, E + 0.06), (-DEP - 0.4, E - 0.12), (-DEP / 2, E + 3.08)])
    bx(f, BR, 0, L, E - 0.45, E - 0.1, 0.14, 0.32)
    for i in range(22):
        u = (i + 0.5) * L / 22
        bx(f, QU, u - 0.09, u + 0.09, E - 0.62, E - 0.45, 0.14, 0.26, top=False)
    for u in (2.4, 4.9, 7.3):
        z0, z1, hw = E + 0.35, E + 1.75, 0.62
        pg(f, LEAD, [(u - hw, z0), (u + hw, z0), (u + hw, z1), (u, z1 + 0.42), (u - hw, z1)], -2.6, -0.42)
        pg(f, WHITE, [(u - hw - 0.06, z0), (u + hw + 0.06, z0), (u + hw + 0.06, z1), (u, z1 + 0.5), (u - hw - 0.06, z1)], -0.5, -0.36)
        glaze(Off(f, -0.36), op(u, 0.9, z0 + 0.15, z1 - 0.02, 0.0), frame=WHITE, bars=(0, 1), n=1)
    stack(f, BR, 0.75, -2.3, E - 0.2, E + 5.2, 1.0, 1.9, pots=3)
    stack(f, BR, L - 0.7, -3.8, E + 1.5, E + 4.6, 0.9, 1.7, pots=2)
    # lower rear range
    HR = 9.2
    ops = [op(u, 0.9, 1.2, 3.0, 0.14) for u in (9.2, 12.1, 15.0)]
    ups = [op(u, 0.9, 5.2, 7.0, 0.14) for u in (9.2, 12.1, 15.0)]
    row(side, BR, DEP, side.L, -1.2, 4.2, ops, n=3)
    row(side, BR, DEP, side.L, 4.2, HR, ups, n=3)
    bo = [op(u, 0.95, 1.2, 3.0, 0.14) for u in (1.8, 5.0, 8.2)]
    bu = [op(u, 0.95, 5.2, 7.0, 0.14) for u in (1.8, 5.0, 8.2)]
    row(back, BR, 0, back.L, -1.2, 4.2, bo, n=3)
    row(back, BR, 0, back.L, 4.2, HR, bu, n=3)
    for o in ops + ups:
        glaze(side, o, frame=WHITE, bars=(0, 1), sill="#cfc8b4", n=3)
    for o in bo + bu:
        glaze(back, o, frame=WHITE, bars=(0, 1), sill="#cfc8b4", n=3)
    row(rest, BR, 0, rest.L, -1.2, HR, [])
    p0, p1 = Vector(f.P(0, -DEP + 0.3, 0)[:2]), Vector(f.P(L, -DEP + 0.3, 0)[:2])
    r = ccw([p0, p1, g2b(E0), g2b(E1), g2b(D0)])
    lo, hi = inset(r, -0.4), inset(r, 3.6)
    cap("#8f8a7c", lo, HR, down=True)
    loft("ra_slate", lo, HR, hi, HR + 2.2)
    cap("ra_slate", hi, HR + 2.2)
    stack(side, BR, 12.4, -3.0, HR + 1.0, HR + 4.0, 0.9, 1.5, pots=2)
    done("ra_crown_rear", (-0.75, 1.0, 0.3))


# ------------------------------------------------------------------------ the corner pub, mouth of the High Street

def corner_pub():
    start(-1898.0, -126.0, 7.1)
    BR, MU, GR, PL = "ra_orange", "#94802a", "#2b3c32", "#191b1f"
    w1 = Wall([(-1890.1, -128.5), (-1904.6, -134.6)])
    w2 = Wall([(-1904.6, -134.6), (-1908.2, -130.4)])
    w3 = Wall([(-1908.2, -130.4), (-1900.9, -117.8)])
    w4 = Wall([(-1900.9, -117.8), (-1888.5, -125.4), (-1890.1, -128.5)])
    FA, UP, H = 3.45, 4.1, 6.8
    G = {
        1: [op(0.6, 0.75, 1.3, 3.3), op(2.1, 0.95, -0.15, 3.1, door=1), op(3.6, 0.85, 1.3, 3.3), op(4.55, 0.42, 1.9, 3.2),
            op(5.55, 0.95, 1.25, 3.2), op(7.8, 1.75, 1.25, 3.3, wide=1), op(10.3, 0.8, 1.25, 3.2), op(12.7, 1.25, 1.25, 3.3)],
        2: [op(1.1, 0.8, 1.3, 3.35), op(2.75, 1.5, 0.75, 3.4, door=2), op(4.45, 0.8, 1.3, 3.35)],
        3: [op(1.6, 1.3, 1.5, 3.3), op(4.1, 1.3, 1.5, 3.3), op(6.6, 1.3, 1.5, 3.3), op(9.2, 1.0, 0.85, 3.35, door=1), op(12.0, 1.4, 1.6, 3.3)]}
    F = {
        1: [op(0.6, 0.65, 4.65, 6.2), op(3.6, 0.85, 4.65, 6.2), op(7.8, 1.05, 4.65, 6.2), op(12.9, 0.95, 4.65, 6.2)],
        2: [op(1.15, 0.78, 4.65, 6.2), op(2.7, 1.0, 4.65, 6.2), op(4.25, 0.78, 4.65, 6.2)],
        3: [op(u, 0.95, 4.65, 6.2) for u in (1.7, 4.5, 7.3, 10.1, 12.9)]}
    for o in G[1] + G[2] + G[3] + [F[1][2], F[3][0], F[3][3]]:
        o["lit"] = not o.get("door")
    for k, w in ((1, w1), (2, w2), (3, w3)):
        row(w, BR, 0, w.L, -1.2, FA + 0.6, G[k])
        row(w, BR, 0, w.L, FA + 0.6, H, F[k])
        at = 0.0
        for o in G[k]:
            if o.get("door"):
                a, b = o["u"] - o["w"] / 2, o["u"] + o["w"] / 2
                tr = 0.62
                pg(w, "ra_lit", [(a, o["z1"] - tr), (b, o["z1"] - tr), (b, o["z1"]), (a, o["z1"])], 0, 0.03, sides=False)
                for s0, s1, t0, t1 in ((a, b, o["z1"] - 0.09, o["z1"]), (a, b, o["z1"] - tr - 0.05, o["z1"] - tr + 0.05),
                                       (a, a + 0.09, o["z0"], o["z1"]), (b - 0.09, b, o["z0"], o["z1"])):
                    bx(w, MU, s0, s1, t0, t1, 0.03, 0.12)
                bx(w, "#39443a", a + 0.09, b - 0.09, o["z0"], o["z1"] - tr - 0.05, 0.0, 0.05)
                nl = 2 if o["door"] == 2 else 1
                lw = (b - a - 0.18) / nl
                for i in range(nl):
                    c = a + 0.09 + lw * (i + 0.5)
                    if o["door"] == 2:
                        bx(w, "ra_lit", c - lw * 0.36, c + lw * 0.36, o["z0"] + 0.85, o["z1"] - tr - 0.2, 0.05, 0.065)
                    bx(w, "#2f3931", c - lw * 0.34, c + lw * 0.34, o["z0"] + 0.15, o["z0"] + 0.7, 0.05, 0.075)
                if o["z0"] > 0.2:                                                    # stone steps
                    for i in range(3):
                        bx(w, "#8d8a83", a - 0.25 - i * 0.1, b + 0.25 + i * 0.1, -0.9, o["z0"] - i * 0.2, 0.1, 0.5 + i * 0.3)
                if a - at > 0.05:
                    bx(w, PL, at, a - 0.04, -1.2, 0.95, 0.14, 0.2)
                at = b + 0.04
            else:
                glaze(w, o, frame=MU, bars=(1 if o.get("wide") else 0, 0 if o["w"] < 0.5 else 1), fw=0.1, sill=GR if k == 2 else MU, sill_o=0.28, o=0.03)
        bx(w, PL, at, w.L, -1.2, 0.95, 0.14, 0.2)
        for o in F[k]:
            glaze(w, o, frame=MU, bars=(1, 1), fw=0.09, sill=MU, sill_o=0.3, o=0.03)
        # green fascia under a lead-topped cornice
        a0 = 4.25 if k == 1 else 0.0
        bx(w, GR, a0, w.L, FA, FA + 0.55, 0.14, 0.26)
        bx(w, BLACK, a0 - 0.05, w.L + 0.0, FA + 0.55, FA + 0.65, 0.14, 0.42)
        bx(w, LEAD, a0 - 0.05, w.L + 0.0, FA + 0.65, FA + 0.7, 0.14, 0.45)
        # eaves: dark board with mustard brackets
        bx(w, BR, 0, w.L, H - 0.5, H - 0.4, 0.14, 0.2, ends=False)
        bx(w, "#26261f", 0, w.L, H - 0.22, H + 0.05, 0.0, 0.4, ends=False)
        nb = int(w.L / 0.55)
        for i in range(nb):
            u = (i + 0.5) * w.L / nb
            bx(w, MU, u - 0.07, u + 0.07, H - 0.38, H - 0.22, 0.14, 0.36, top=False)
        # brick pilasters at the corners, with sunk courses
        for a, b in ((0.0, 0.45), (w.L - 0.45, w.L)) if k == 2 else (((w.L - 0.45, w.L),) if k == 1 else ((0.0, 0.45),)):
            for r in range(5):
                bx(w, BR, a, b, FA + 0.8 + r * 0.5, FA + 1.2 + r * 0.5, 0.14, 0.2)
            bx(w, "#744534", a, b, FA - 0.22, FA, 0.14, 0.27)
    bx(w1, GR, 0.05, 4.1, FA, FA + 0.42, 0.14, 0.2)
    for u in (1.7, 3.95):                                                            # lanterns by the corner door
        bx(w2, "#141516", u - 0.03, u + 0.03, 2.75, 2.81, 0.14, 0.42)
        bx(w2, "#141516", u - 0.12, u + 0.12, 2.6, 2.68, 0.26, 0.5, back=True)
        bx(w2, "ra_lamp", u - 0.09, u + 0.09, 2.32, 2.6, 0.29, 0.47, back=True)
        bx(w2, "#141516", u - 0.11, u + 0.11, 2.27, 2.32, 0.27, 0.49, back=True)
    letters(w2, "#d8b33c", "PIZZERIA", w2.L / 2, FA + 0.15, 0.36, 0.26, 0.28)
    bx(w1, "#e6e5df", 2.85, 4.75, 0.98, 1.16, 0.2, 0.23)
    letters(w1, BLACK, "CORPORATION STREET", 3.8, 1.03, 0.13, 0.23, 0.232, width=1.7)
    letters(w1, "#d8b33c", "PIZZERIA", 9.8, FA + 0.15, 0.36, 0.26, 0.28)
    for w in (w4,):
        row(w, BR, 0, w.L, -1.2, H, [])
    r = ccw([w1.p[0], w1.p[1], w2.p[1], w3.p[1], w4.p[1]])
    lo, hi = inset(r, -0.5), inset(r, 5.0)
    loft("ra_slate", lo, H + 0.05, hi, H + 2.45)
    cap("ra_slate", hi, H + 2.45)
    stack(w1, BR, 3.6, -5.4, H + 1.9, H + 4.6, 1.1, 0.75, pots=2)
    stack(w1, BR, 8.0, -7.4, H + 2.0, H + 4.7, 1.1, 0.75, pots=2)
    stack(w1, BR, 11.8, -5.2, H + 1.9, H + 4.3, 1.1, 0.75, pots=2)
    done("ra_corner_pub", (-0.75, 1.0, 0.35))


# ---------------------------------------------------------------------------------- railway beside Corporation Street

# track centre lines (x, z, rail deck height) as in LmBridges.DATA["-2_-1"], first two records
S_TRACK = [-1678.2,-34.9,9.5,-1683.4,-39.2,9.6,-1688.6,-43.6,9.6,-1693.7,-47.9,9.7,-1698.9,-52.2,9.9,-1704.6,-56.3,10,-1710.4,-60.4,10.2,-1716.2,-64.4,10.4,-1721.9,-68.5,10.7,-1727.9,-72,10.8,-1733.8,-75.6,11,-1739.8,-79.1,11.1,-1745.8,-82.6,11.2,-1751.8,-86.1,11.3,-1757.7,-89.7,11.3,-1763.7,-93.2,11.3,-1770.6,-97.1,11.3,-1777.5,-101.1,11.2,-1784.4,-105,11.1,-1791.3,-108.9,11,-1798.2,-112.8,10.8,-1805.2,-116.8,10.7,-1812.1,-120.7,10.5,-1819,-124.6,10.4,-1825.9,-128.6,10.5,-1832.8,-132.5,10.5,-1839.6,-136.4,10.5,-1846.5,-140.3,10.5,-1852.7,-143.7,10.5,-1859,-147.1,10.6,-1865.2,-150.5,10.6,-1871.4,-153.9,10.6,-1877.7,-157.2,10.6,-1883.9,-160.6,10.6,-1890.2,-164,10.6,-1896.4,-167.4,10.5,-1901.7,-171.2,10.5,-1907,-174.9,10.5,-1912.3,-178.7,10.5,-1918.2,-184,10.6,-1924,-189.4,10.6,-1929.8,-194.8,10.6,-1935.7,-200.1,10.6]
N_TRACK = [-1939.1,-209.6,10.8,-1934.2,-205,10.8,-1929.4,-200.3,10.8,-1925.4,-196.5,10.7,-1920,-191.7,10.7,-1915.5,-188,10.7,-1911.9,-185.1,10.7,-1908.3,-182.3,10.7,-1902.4,-177.8,10.6,-1896.9,-173.9,10.6,-1891.3,-170.2,10.6,-1885.3,-166.3,10.6,-1882.2,-164.4,10.6,-1877,-161.3,10.6,-1873.2,-159.1,10.6,-1867.3,-155.6,10.6,-1861.4,-152.1,10.6,-1855.4,-148.6,10.6,-1849.5,-145.1,10.6,-1843.6,-141.6,10.5,-1838.5,-138.7,10.5,-1832.2,-135.1,10.5,-1825.9,-131.6,10.5,-1819.6,-128,10.5,-1813.4,-124.5,10.5,-1807.1,-121,10.5,-1800.8,-117.4,10.6,-1794.6,-113.9,10.7,-1788.4,-110.4,10.9,-1782.2,-106.8,11,-1775.9,-103.3,11.2,-1769.7,-99.8,11.3,-1763.5,-96.3,11.3,-1757.9,-93.3,11.3,-1752.3,-90.3,11.3,-1746.2,-86.6,11.2,-1740.2,-82.9,11,-1734.2,-79.2,10.8,-1728.1,-75.5,10.6]
EXT = 9.0           # both start 9 m further west, up to the lattice girders of the river bridge
GEND = 51.0         # metres from there where the girders end and the brick wall begins (past Horsewash Lane)
HALF = 2.3          # half the generated deck


def face(rec):
    p = [Vector((rec[i], rec[i + 1])) for i in range(0, len(rec), 3)]
    h = list(rec[2::3])
    if p[0].x > p[-1].x:
        p, h = p, h
    else:
        p, h = p, h
    return p, h


def tracks():
    """[(Wall of the outer face, height(u), from west?)]: the south face runs west to east, the north one east to west."""
    p, h = [Vector(q) for q in zip(S_TRACK[0::3], S_TRACK[1::3])], S_TRACK[2::3]
    p, h = p[::-1], h[::-1]
    p.insert(0, p[0] + (p[0] - p[1]).normalized() * EXT)
    h.insert(0, h[0])
    q, g = [Vector(v) for v in zip(N_TRACK[0::3], N_TRACK[1::3])], N_TRACK[2::3]
    q.insert(0, q[0] + (q[0] - q[1]).normalized() * EXT)
    g.insert(0, g[0])
    out = []
    for pts, hs in ((p, h), (q[::-1], g[::-1])):
        c = Wall([(v.x, v.y) for v in pts])
        w = Wall([Vector(c.P(s, HALF, 0)[:2]) for s in c.s], blender=True)
        s = w.s

        def H(u, s=s, hs=hs):
            u = max(0.0, min(u, s[-1]))
            for i in range(len(s) - 1):
                if u <= s[i + 1] + 1e-6:
                    return hs[i] + (hs[i + 1] - hs[i]) * (u - s[i]) / max(s[i + 1] - s[i], 1e-6)
            return hs[-1]
        out.append((w, H))
    return out


META = {}


def rail_girder():
    start(-1920.0, -188.0, 0.0)
    CR, RIB, PLATE, DK = "#c3c4a6", "#4d615b", "#566a64", "#262b2a"
    cols = []
    for side, (w, H) in enumerate(tracks()):
        a, b = (0.0, GEND) if side == 0 else (w.L - GEND + 1.5, w.L)
        z = lambda d: (lambda u: H(u) + d)
        bx(w, CR, a, b, z(-0.28), z(1.12), 0.0, 0.06, top=False, bottom=False)
        bx(w, PLATE, a, b, z(-1.42), z(-0.36), 0.0, 0.05, top=False, bottom=False)
        bx(w, RIB, a, b, z(-0.38), z(-0.22), 0.0, 0.2)
        bx(w, RIB, a, b, z(1.0), z(1.12), 0.06, 0.13, top=False)
        bx(w, RIB, a, b, z(-1.52), z(-1.4), -0.3, 0.3)
        bx(w, DK, a, b, z(1.12), z(1.3), -0.42, 0.3, back=True)
        bx(w, "#3f4a47", a, b, z(0.0), z(1.12), -0.42, -0.37, back=True, bottom=False)      # track side of the parapet
        n = int((b - a) / 1.4 + 0.5)
        for i in range(n + 1):
            u = a + 0.1 + (b - a - 0.2) * i / n
            bx(w, RIB, u - 0.1, u + 0.1, z(-0.24), z(1.02), 0.06, 0.17, top=False, bottom=False)
            bx(w, RIB, u - 0.03, u + 0.03, z(-0.24), z(1.02), 0.17, 0.24, top=False, bottom=False)
            if i < n:
                v = u + 0.55
                bx(w, RIB, v - 0.035, v + 0.035, z(-1.4), z(-0.38), 0.05, 0.24, top=False, bottom=False)
        # cream round columns with dark spreading heads and a cream riveted block under the girder
        for s in (3.5, 10.7, 17.9, 25.1, 32.3, 46.6):
            u = s if side == 0 else w.L - s
            x, y, _ = w.P(u, -0.25, 0)
            top = H(u) - 1.52
            cyl("#b4b598", x, y, 3.2, top - 0.95 - 3.2, 0.46, 14, 0.43, top=False)
            cyl(DK, x, y, top - 1.02, 0.12, 0.52, 14, 0.52)
            cyl(DK, x, y, top - 0.9, 0.3, 0.45, 14, 0.78)
            cyl(DK, x, y, top - 0.6, 0.12, 0.82, 14, 0.82)
            bx(w, CR, u - 0.45, u + 0.45, top - 0.5, top, -0.62, 0.12, back=True)
            cols.append([round(x + K.ORG[0], 2), round(-(y) + K.ORG[1], 2)])
        # pier where the girders land on the brickwork
        u0, u1 = (GEND - 0.1, GEND + 1.7) if side == 0 else (w.L - GEND - 0.2, w.L - GEND + 1.6)
        bx(w, "ra_walldk", u0, u1, 3.2, z(1.35), -1.1, 0.75, back=True, bottom=False)
        bx(w, "#8d887b", u0 - 0.12, u1 + 0.12, z(1.35), z(1.55), -1.2, 0.87, back=True)
        bx(w, "#8d887b", u0 - 0.1, u1 + 0.1, z(-1.95), z(-1.6), -0.4, 0.95)
    META["columns"] = cols
    done("ra_rail_girder", (-0.25, -1.0, 0.25), zoom=0.8)


def rail_wall():
    start(-1840.0, -135.0, 0.0)
    rnd = random.Random(7)
    BR, DK, RI, RED, CO = "ra_wall", "ra_walldk", "ra_ring", "ra_wallred", "#6d6558"
    segs = []
    for side, (w, H) in enumerate(tracks()):
        z = lambda d: (lambda u: H(u) + d)

        def at_x(x):                                                                # chainage where the face passes x
            for i in range(4000):
                u = w.L * i / 3999
                if (w.P(u, 0, 0)[0] + K.ORG[0] >= x) == (side == 0):
                    return u
            return w.L
        # the street under the line at Gas House Road stays open: plain girders there
        gap = (at_x(-1762.4), at_x(-1749.5)) if side == 0 else (at_x(-1743.6), at_x(-1763.5))
        start_u, stop_u = (GEND + 1.7, w.L) if side == 0 else (0.0, w.L - GEND - 0.2)
        red = (at_x(-1843.0), at_x(-1800.0)) if side == 0 else None
        runs = []
        for a, b in ((start_u, gap[0]), (gap[1], stop_u)):
            if red and a < red[0] < b:
                runs += [(a, red[0], 0), (red[0], red[1], 1), (red[1], b, 0)]
            else:
                runs.append((a, b, 0))
        bx(w, "#5a625f", gap[0], gap[1], z(-1.4), z(1.12), 0.0, 0.15)
        bx(w, "#4a514f", gap[0], gap[1], z(1.12), z(1.3), -0.42, 0.3, back=True)
        for a, b, kind in runs:
            if b - a < 1.0:
                continue
            if kind == 1:
                # its face lies back a little, so that the pavement of Corporation Street stays clear of it
                bx(w, RED, a, b, 3.2, z(1.15), 0.0, 0.3, bottom=False)
                nj = int((b - a) / 4.6 + 0.5)
                for i in range(nj + 1):
                    u = a + (b - a) * i / nj
                    bx(w, "#6d3a2b", u - 0.05, u + 0.05, 5.0, z(1.15), 0.3, 0.33, bottom=False, top=False)
                bx(w, "#8a6a58", a, b, z(1.15), z(1.3), -0.42, 0.38, back=True)
                segs.append([side, a, b])
                continue
            T = 0.42
            nb = max(1, int((b - a) / 9.2 + 0.5))
            bay = (b - a) / nb
            near = side == 0 and a < 130
            nseg = 10 if near else 6
            ops = []
            for i in range(nb):
                u = a + (i + 0.5) * bay
                g = 6.5 if side == 0 else 5.2
                crown = H(u) - 1.75
                if crown - g < 0.6:                                                  # ground nearly up to the deck
                    continue
                aw = min(6.7, bay - 1.6)
                ops.append(op(u, aw, 3.2, crown, min(aw * 0.36, crown - 3.4)))
            row(w, BR, a, b, 3.2, z(-0.78), ops, t=T, n=nseg)
            for q in ops:
                s0, s1, zs, r = q["u"] - q["w"] / 2, q["u"] + q["w"] / 2, q["z1"] - q["rise"], q["rise"]
                pg(w, BR if near else DK, [(s0, 3.2), (s1, 3.2)] + arc(s0, s1, zs, r, nseg)[::-1], 0.0, 0.2, sides=False)
                if side == 0:                                                        # brick arch rings, paler than the wall
                    hd, hu = arc(s0, s1, zs, r, nseg), arc(s0 - 0.62, s1 + 0.62, zs - 0.1, r + 0.66, nseg)
                    for i in range(nseg):
                        pg(w, RI, [hd[i], hd[i + 1], hu[i + 1], hu[i]], T, T + 0.035, sides=False)
            # string course, parapet, dark coping
            bx(w, DK, a, b, z(-0.78), z(-0.62), 0.0, T + 0.16)
            bx(w, DK, a, b, z(-0.62), z(-0.5), 0.0, T + 0.08, bottom=False)
            bx(w, BR, a, b, z(-0.5), z(1.12), 0.0, T, bottom=False, top=False)
            bx(w, CO, a, b, z(1.12), z(1.3), -0.42, T + 0.1, back=True)
            bx(w, DK, a, b, z(0.05), z(1.12), -0.42, -0.37, back=True, bottom=False)
            if near:
                for i in range(nb + 1):                                              # rainwater pipes on the piers
                    u = min(max(a + i * bay, a + 0.3), b - 0.3)
                    if i % 2:
                        bx(w, "#5e5146", u - 0.05, u + 0.05, 5.5, z(0.9), T, T + 0.09, bottom=False)
                for i in (5,):
                    if i < len(ops):
                        q = ops[i]
                        bx(w, "#4a3b30", q["u"] - 0.9, q["u"] - 0.05, 6.2, 8.3, 0.2, 0.27)
                        bx(w, "#9a9284", q["u"] - 1.0, q["u"] + 0.05, 8.3, 8.45, 0.2, 0.3)
            segs.append([side, a, b])
        if side == 0:                                                               # shrubs rooted in the parapet
            for u in (54.5, 56.5, 63.0, 65.5, 67.5, 74.0, 76.0, 83.5, 93.0, 94.5, 108.0):
                bush(w, u + rnd.uniform(-0.6, 0.6), H(u) + 1.35, rnd.uniform(0.7, 1.15), rnd)
    META["wall"] = [[s, round(a, 2), round(b, 2)] for s, a, b in segs]
    for side, (w, H) in enumerate(tracks()):
        META["face%d" % side] = [[round(w.P(s, 0.4, 0)[0] + K.ORG[0], 2), round(-w.P(s, 0.4, 0)[1] + K.ORG[1], 2), round(s, 2), round(H(s), 2)] for s in w.s]
    done("ra_rail_wall", (-0.35, -1.0, 0.25), zoom=0.8)


def bush(w, u, z, r, rnd):
    """A self-sown shrub: a clump of small ragged lumps, darker below and lighter on top."""
    import bmesh
    for k in range(6):
        up = k / 5.0
        q = r * rnd.uniform(0.38, 0.6) * (1.15 - 0.45 * up)
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=1, radius=q)
        cx, cy, _ = w.P(u + rnd.uniform(-0.75, 0.75) * r, rnd.uniform(-0.6, 0.12), 0)
        for v in bm.verts:
            v.co *= rnd.uniform(0.65, 1.3)
        bm.verts.index_update()
        emit(("#3c4a2a", "#4a5a31", "#5d6a3a")[min(2, int(up * 3))],
             [(v.co.x + cx, v.co.y + cy, v.co.z + z + up * r * 0.95) for v in bm.verts],
             [tuple(v.index for v in f.verts) for f in bm.faces])
        bm.free()

if __name__ == "__main__":
    try:
        want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
        for fn in (royal_crown, crown_rear, corner_pub, rail_girder, rail_wall):
            if not want or fn.__name__ in want:
                fn()
        with open(LOG, "w") as f:
            f.write("\n".join(OUT) + "\n" + json.dumps(META) + "\nDONE\n")
    except Exception:
        with open(LOG, "w") as f:
            f.write("\n".join(OUT) + "\n" + traceback.format_exc() + "\nDONE\n")
