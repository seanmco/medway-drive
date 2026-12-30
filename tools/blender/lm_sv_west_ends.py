# Rochester High Street, west end, corrected against a Street View survey of December 2026 (looked at only): the Royal
# Crown (tall round-topped dormers, bolder name, gold lantern, railings), the Esplanade block (cream rendered flank), the
# corner pub (three wide windows and two doors on the High Street) and the railway wall (wider arches, thin rings).
# Started from lm_roch_a.py, which still builds the girders. Placed by scripts/lm_sv_roch_west.gd.
#
# Run: blender-launcher.exe --background --python tools/blender/lm_sv_west_ends.py   (log: tools/blender/sv_west_ends.log)
#      add  -- name [name ...]  to build only royal_crown, crown_rear, corner_pub, yard_gable or rail_wall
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

SW = {   # preview copies of the colours lm_sv_roch_west.gd registers
    "sw_crown": ("stock_brick_gemini", 0.78, "#b8a580"), "sw_block": ("stock_brick_gemini", 0.78, "#bba883"),
    "sw_pub": ("brick_bridge_gemini", 0.55, "#c08259"), "sw_mews": ("brick_bridge_gemini", 0.55, "#ab7458"),
    "sw_yellow": ("stock_brick_gemini", 0.78, "#a08c68"), "sw_pantile": ("clay_roof_tiles_02", 0.5, "#8c4a33"), "sw_quoin": ("brick_bridge_gemini", 0.55, "#9c4c34"),
    "sw_ring": ("stock_brick_gemini", 0.78, "#8a744f"), "sw_wall": ("Bricks097", 0.6, "#43372c")}
for _k, _v in SW.items():
    kit.GAME_TEX[_k] = _v
    kit.TINT_PREVIEW[_k] = _v[2]

LOG = os.path.join(kit.HERE, "sv_west_ends.log")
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


def bold(w, key, text, uc, z, size, o0, o1, width, by=0.035):
    """Heavier raised letters: the thin face of the built-in font, drawn twice a little apart."""
    for du, dz in ((-by, 0.0), (by, by * 0.6)):
        letters(w, key, text, uc + du, z + dz, size, o0, o1, width=width, res=4)


def rails(w, u0, u1, o, z0, z1, key="#17181a", step=0.16, tip=None):
    """Iron railings along a wall, `o` metres out from it: two flat rails and upright bars."""
    for z in (z0 + 0.12, z1 - 0.14):
        bx(w, key, u0, u1, z, z + 0.04, o - 0.02, o + 0.02, back=True)
    n = max(1, int((u1 - u0) / step))
    for i in range(n + 1):
        u = u0 + (u1 - u0) * i / n
        r = 0.03 if i % 10 == 0 else 0.011
        bx(w, key, u - r, u + r, z0, z1 + (0.08 if r > 0.02 else 0), o - r, o + r, back=True, bottom=False)
        if tip and r > 0.02:
            bx(w, tip, u - 0.045, u + 0.045, z1 + 0.08, z1 + 0.17, o - 0.045, o + 0.045, back=True)


def done(name, cam, lens=50, zoom=1.0):
    K.flush()
    info = kit.finish(name, cam=cam, lens=lens, zoom=zoom)
    OUT.append(info)
    OUT.append(K.far(name, 0.3))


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
    rear = Wall([c, d0, d1], blender=True)
    gab = Wall([d1, a], blender=True)
    front = Wall([a] + pts + [c], blender=True)                                       # one line round the street sides, for the eaves
    BR, H = "sw_crown", 8.3
    ST = 4.2
    # left (High Street forecourt) face, the rounded corner, the Esplanade face
    g1 = [op(u, 0.95, 0.85, 3.0, 0.2) for u in (1.3, 3.5, 5.8, 10.7)] + [op(8.1, 0.95, 0.05, 3.0, 0.22, door=1)]
    f1 = [op(u, 0.95, 4.6, 6.7, 0.2) for u in (1.7, 6.2, 8.7, 11.1)]
    g2 = [op(1.05, 1.15, 1.15, 3.0, 0.22), op(2.75, 1.5, 0.0, 3.05, 0, door=2), op(4.45, 1.15, 1.15, 3.0, 0.22)]
    f2 = [op(1.0, 1.15, 4.6, 6.65, 0.24), op(4.5, 1.15, 4.6, 6.65, 0.24)]
    g3 = [op(u, 1.0, 0.85, 3.0, 0.2) for u in (2.2, 5.1, 8.1)]
    f3 = [op(u, 0.85, 4.6, 6.6, 0.2) for u in (2.2, 5.1, 8.1)]
    for o in g1 + g2 + g3 + [f1[1], f2[0], f3[2]]:
        o["lit"] = not o.get("door")
    for w, g, f in ((left, g1, f1), (bend, g2, f2), (right, g3, f3)):
        row(w, BR, 0, w.L, -1.2, ST, g, n=4)
        row(w, BR, 0, w.L, ST, H, f + ([op(3.95, 0.9, 4.6, 6.7, 0.2)] if w is left else []), n=4)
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
            bx(w, "#4f6b39", o["u"] - 0.42, o["u"] + 0.42, 4.8, 4.92, 0.12, 0.38, bottom=False)
            for k, cc in enumerate(("#c8323c", "#d86a86", "#4f6b39", "#c8323c", "#e3a3b4", "#d8d5c8")):          # flowers
                x, y, _ = w.P(o["u"] - 0.36 + k * 0.145, 0.25 + 0.05 * (k % 2), 0)
                cyl(cc, x, y, 4.88, 0.13 + 0.04 * (k % 3), 0.085, 5, 0.05)
        bx(w, BR, 0, w.L, ST - 0.12, ST + 0.1, 0.14, 0.21, ends=False)                # string course
        bx(w, BR, 0, w.L, H - 0.95, H - 0.83, 0.14, 0.19, ends=False)
        nd = int(w.L / 0.42)
        for i in range(nd):                                                          # dentils under the eaves
            u = (i + 0.5) * w.L / nd
            bx(w, BR, u - 0.09, u + 0.09, H - 0.38, H - 0.2, 0.14, 0.25, top=False)
    bx(front, BR, 0, front.L, H - 0.2, H, 0.14, 0.3)
    bx(front, BLACK, -0.25, front.L, H, H + 0.22, 0.0, 0.5)                           # black gutter, unbroken round the corner
    # the blind window, second from the left upstairs: sunk brick under a curved head
    pg(left, "sw_ring", [(3.5, 4.6), (4.4, 4.6)] + arc(3.5, 4.4, 6.5, 0.2, 4)[::-1], 0.0, 0.02, sides=False)
    hd, hu = arc(3.5, 4.4, 6.5, 0.2, 4), arc(3.36, 4.54, 6.62, 0.26, 4)
    for i in range(4):
        pg(left, "sw_ring", [hd[i], hd[i + 1], hu[i + 1], hu[i]], 0.14, 0.17)
    bx(left, "#cfc8b4", 3.42, 4.48, 4.48, 4.6, 0.0, 0.24)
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
    x, y, _ = bend.P(d["u"], 0.95, 0)                                                 # big gold lantern on its bracket
    bx(bend, BLACK, d["u"] - 0.03, d["u"] + 0.03, 4.55, 4.61, 0.14, 1.0, back=True)
    for z, h, r, r1, cc in ((3.72, 0.12, 0.05, 0.16, "#b98f35"), (3.84, 0.45, 0.16, 0.27, "ra_lit"), (4.29, 0.06, 0.31, 0.31, "#b98f35"), (4.35, 0.22, 0.29, 0.06, "#b98f35")):
        cyl(cc, x, y, z, h, r, 6, r1)
    rails(right, 0.6, right.L - 0.3, 1.15, -0.45, 0.6)                                # waist-high railings, Esplanade side
    for s in (0.6, right.L - 0.3):
        bx(right, BLACK, s - 0.02, s + 0.02, 0.42, 0.46, 0.14, 1.15, back=True)
    bold(bend, "#1c1611", "ROYAL CROWN", bend.L / 2 + 0.06, 6.86, 0.82, 0.14, 0.17, 5.2, 0.05)       # the shadow side
    bold(bend, "#e3cc93", "ROYAL CROWN", bend.L / 2, 6.93, 0.82, 0.18, 0.27, 5.2)
    # hanging sign on the left face and the menu board by the door
    bx(left, BLACK, 8.05, 8.13, 6.7, 6.78, 0.14, 1.3, back=True)
    bx(left, "#6b1f22", 8.04, 8.14, 5.35, 6.65, 0.3, 1.2, back=True)
    bx(left, "#d8cfae", 8.02, 8.16, 5.55, 6.15, 0.42, 1.08, back=True)
    bx(left, BLACK, 6.5, 7.35, 1.2, 2.7, 0.14, 0.2)
    for w, us in ((left, (2.8, 9.8, 13.1)), (right, (0.2, 10.3))):                     # rainwater pipes
        for u in us:
            bx(w, BLACK, u - 0.05, u + 0.05, -0.4, H, 0.14, 0.25, top=False, bottom=False)
    row(rear, BR, 0, rear.L, -1.2, H, [])
    bx(rear, BLACK, 0, rear.L, H, H + 0.22, 0.0, 0.4)

    # roof: one ridge from the gable on Gundolph Square, hipped towards the bridge; the slope a little steeper low down
    ng, dg = gab.N(0), (a - d1).normalized()

    def on_gable(p, d, out=0.25):
        """p moved along d until it lies `out` metres outside the gable wall."""
        return p + d * ((out - (p - d1).dot(ng)) / d.dot(ng))

    def rring(i):
        cs, q = corner(i)
        others = [min(q, key=lambda p: (p - x).length) for x in (c, d0)]
        return cs + others + [on_gable(d1 - rear.N(1) * i, (d1 - d0).normalized()), on_gable(a - n0 * i, (a - t1).normalized())]
    r0, r1 = rring(-0.42), rring(2.0)
    gm = (d1 + a) / 2 + ng * 0.25
    em = (t2 + c) / 2
    re = em + (gm - em).normalized() * 4.8
    Z1, Z2 = H + 1.95, H + 4.4
    r2 = [re] * (len(r0) - 3) + [gm + (re - gm) * 0.5, gm, gm]
    for key, lo_, za, hi_, zb in (("ra_mansard", r0, H + 0.2, r1, Z1), ("ra_tile", r1, Z1, r2, Z2)):
        n = len(lo_)
        for i in range(n):
            if i == n - 2:                                                            # open at the gable
                continue
            j = (i + 1) % n
            q = [(lo_[i].x, lo_[i].y, za), (lo_[j].x, lo_[j].y, za), (hi_[j].x, hi_[j].y, zb), (hi_[i].x, hi_[i].y, zb)]
            if (hi_[i] - hi_[j]).length < 1e-4:
                q = q[:3]
            emit(key, q, [tuple(range(len(q)))])
            if i in (n - 3, n - 1):                                                   # underside, seen past the verge
                emit(key, q, [tuple(range(len(q)))[::-1]])
    # the gable end, painted white: sashes and doors below, a row of tall curved-headed windows, three small ones in the gable
    WH, G = "#e6e4dc", gab.L
    U = lambda p: (p - d1).dot(dg)
    lo = [op(3.6, 0.95, 1.0, 2.9, 0.18), op(5.6, 0.95, 0.0, 2.75, 0.15, door=1), op(7.5, 0.95, 1.0, 2.9, 0.18), op(9.6, 0.95, 0.0, 2.75, 0.15, door=1), op(11.6, 0.95, 1.0, 2.9, 0.18)]
    up = [op(0.9, 0.95, 4.1, 6.1, 0.0, door=1)] + [op(u, 1.0, 4.65, 6.85, 0.22) for u in (3.3, 6.0, 8.7, 11.4)]
    row(gab, WH, 0, G, -1.2, 3.6, lo, n=4)
    row(gab, WH, 0, G, 3.6, H, up, n=4)
    for i, o in enumerate(lo + up):
        o["lit"] = i in (2, 4, 7)
        glaze(gab, o, frame=BLACK, glass="#3a1a1c" if o.get("door") else "glass", bars=(1, 1), sill=None if o.get("door") else WH, n=4)
    pg(gab, WH, [(0, H), (G, H), (U(r1[-1]), Z1 - 0.06), (U(gm), Z2 - 0.08), (U(r1[-2]), Z1 - 0.06)], 0.0, 0.14)
    for u in (G / 2 - 1.75, G / 2, G / 2 + 1.75):
        o = op(u, 0.62, H + 0.65, H + 1.75, 0.31)
        glaze(Off(gab, 0.13), o, frame=BLACK, bars=(1, 1), fw=0.05, sill=WH, n=6)
        hd, hu = arc(u - 0.33, u + 0.33, H + 1.46, 0.31, 6), arc(u - 0.5, u + 0.5, H + 1.48, 0.46, 6)
        for i in range(6):
            pg(gab, "#d3d0c5", [hd[i], hd[i + 1], hu[i + 1], hu[i]], 0.14, 0.2)
    pg(gab, "#a7a59c", [(G / 2 - 0.28, H + 2.6), (G / 2 + 0.28, H + 2.6), (G / 2, H + 3.15)], 0.14, 0.15)        # small sunk ornament near the top
    nd = int(G / 0.42)
    for i in range(nd):
        u = (i + 0.5) * G / nd
        bx(gab, WH, u - 0.09, u + 0.09, H - 0.38, H - 0.2, 0.14, 0.25, top=False)
    bx(gab, WH, 0, G + 0.3, H - 0.2, H, 0.14, 0.3)
    bx(gab, WH, 0, G, 3.55, 3.75, 0.14, 0.22)
    for p, q in (((U(r0[-1]) , H + 0.14), (U(r1[-1]), Z1 - 0.06)), ((U(r1[-1]), Z1 - 0.06), (U(gm), Z2 - 0.06)), ((U(gm), Z2 - 0.06), (U(r1[-2]), Z1 - 0.06)), ((U(r1[-2]), Z1 - 0.06), (U(r0[-2]), H + 0.14))):
        pg(gab, BLACK, [p, q, (q[0], q[1] - 0.24), (p[0], p[1] - 0.24)][::-1], 0.14, 0.27)                     # dark verge boards
    bx(gab, "#6b1f22", 9.0, 12.4, 3.0, 3.42, 0.14, 0.24)                              # dark red sign board over the last door
    letters(gab, "#d9c27c", "CROWN", 10.7, 3.1, 0.26, 0.24, 0.25, width=1.5, res=3)
    rails(gab, 5.3, 8.6, 0.55, -0.6, 0.55)
    # black iron stair at the far end, up to a landing and a door on the first floor; narrow, as the mapped road runs close to the wall
    for i in range(15):
        u = 5.0 - i * 0.24
        bx(gab, BLACK, u - 0.14, u + 0.14, 0.2 + i * 0.265, 0.24 + i * 0.265, 0.06, 0.55, back=True)
    bx(gab, BLACK, 0.1, 1.65, 4.0, 4.08, 0.05, 0.57, back=True)
    for o in (0.1, 0.55):
        pg(gab, BLACK, [(5.1, -0.1), (5.1, 0.2), (1.6, 4.1), (1.6, 3.8)], o - 0.02, o + 0.02, back=True)
    pg(gab, BLACK, [(5.1, 1.1), (5.1, 1.16), (1.6, 5.06), (1.6, 5.0)], 0.53, 0.57, back=True)
    for i in range(8):
        u = 5.0 - i * 0.48
        bx(gab, BLACK, u - 0.015, u + 0.015, 0.25 + i * 0.53, 1.2 + i * 0.53, 0.535, 0.565, back=True)
    rails(gab, 0.1, 1.6, 0.54, 4.08, 5.05)
    for u in (0.15, 1.6):
        bx(gab, BLACK, u - 0.04, u + 0.04, -0.6, 4.0, 0.5, 0.57, back=True)

    def dormer(w, u, wd):
        z0, z1 = H + 0.3, H + 2.75
        pg(w, "#25282c", [(u - wd / 2, z0), (u + wd / 2, z0)] + arc(u - wd / 2, u + wd / 2, z1 - 0.28, 0.28, 4)[::-1], -3.9, -0.32)
        glaze(Off(w, -0.32), op(u, wd - 0.24, z0 + 0.3, z1 - 0.14, 0.2), frame="#d9d8cf", bars=(1, 1), fw=0.07, n=4)
        pg(w, LEAD, arc(u - wd / 2 - 0.1, u + wd / 2 + 0.1, z1 - 0.26, 0.28, 4) + arc(u - wd / 2 - 0.1, u + wd / 2 + 0.1, z1 - 0.16, 0.3, 4)[::-1], -3.9, -0.2)
    for u in (1.9, 7.0, 9.3, 11.6):
        dormer(left, u, 1.35)
    for u in (0.95, bend.L - 0.95):
        dormer(bend, u, 1.45)
    for u in (2.0, 4.9, 7.9):
        dormer(right, u, 1.35)
    stack(left, BR, 4.4, -0.95, H + 0.1, 15.0, 1.7, 1.0, pots=0)
    stack(left, BR, 10.2, -5.0, H + 2.6, 14.6, 1.5, 1.0, pots=0)
    stack(right, BR, 2.6, -2.5, H + 1.6, 14.9, 1.3, 1.1, pots=1)
    done("sw_royal_crown", (0.35, 1.0, 0.25))


# ------------------------------------------------------------------------------- the block behind it, Esplanade

def flowers(w, u0, u1, z, o):
    """Trailing plants in a window box."""
    n = max(3, int((u1 - u0) / 0.2))
    for k in range(n):
        x, y, _ = w.P(u0 + (u1 - u0) * (k + 0.5) / n, o + 0.05 * (k % 2), 0)
        cyl(("#4f6b39", "#5d7a40", "#c8505a", "#4f6b39", "#d8d0d8")[k % 5], x, y, z - 0.03, 0.14 + 0.05 * (k % 3), 0.11, 5, 0.05)


def mews(w, a, HR):
    """The red-brick mews on Gundolph Square, 0 to a metres along: green double doors and wide sashes in part buff brick
    below, two floors of white sashes under orange heads with black window boxes, a blind recess, white dormers."""
    RD, BF, OR, BX = "sw_mews", "sw_block", "#b4623c", "#1d211f"
    n = max(2, int(a / 2.5 + 0.5))
    s = a / n
    lo, mid, top = [], [], []
    for k in range(n):
        c = (k + 0.5) * s
        lo.append(op(c, 2.0, -0.2, 2.45, 0.0, door=1) if k % 2 == 0 else op(c, 1.55, 0.95, 2.6, 0.16))
        mid.append(op(c, 1.1 if k % 3 != 2 else 0.95, 4.15, 5.85, 0.14, blind=k % 3 == 2, lit=k == 1))
        top.append(op(c, 1.05, 6.95, 8.3, 0.12, lit=k == 0))
    row(w, BF, 0, a, -1.2, 3.2, lo, n=4)
    row(w, RD, 0, a, 3.2, 6.3, mid, n=4)
    row(w, RD, 0, a, 6.3, HR, top, n=4)
    for o in lo + mid + top:
        a0, a1 = o["u"] - o["w"] / 2, o["u"] + o["w"] / 2
        if o.get("door"):
            for i in range(2):
                m = a0 + (i + 0.5) * o["w"] / 2
                bx(w, "#21443a", m - o["w"] / 4 + 0.03, m + o["w"] / 4 - 0.03, o["z0"], o["z1"], 0.0, 0.05)
                for j in range(1, 5):
                    u = m - o["w"] / 4 + j * o["w"] / 10
                    bx(w, "#17322b", u - 0.01, u + 0.01, o["z0"], o["z1"] - 0.1, 0.05, 0.055, ends=False, top=False, bottom=False)
            bx(w, "#21443a", a0 - 0.1, a1 + 0.1, o["z1"], o["z1"] + 0.2, 0.14, 0.24)
            continue
        if o.get("blind"):
            pg(w, RD, [(a0, o["z0"]), (a1, o["z0"])] + arc(a0, a1, o["z1"] - o["rise"], o["rise"], 4)[::-1], 0.0, 0.02, sides=False)
        else:
            glaze(w, o, frame=WHITE, bars=(3, 3), n=4, fw=0.08)
        r = o["rise"]
        hd, hu = arc(a0 - 0.02, a1 + 0.02, o["z1"] - r, r, 4), arc(a0 - 0.12, a1 + 0.12, o["z1"] - r + 0.27, r, 4)
        for i in range(4):
            pg(w, OR, [hd[i], hd[i + 1], hu[i + 1], hu[i]], 0.14, 0.155, sides=False)
        if o not in lo:
            bx(w, BX, a0 - 0.12, a1 + 0.12, o["z0"] - 0.3, o["z0"] - 0.04, 0.14, 0.46)
            flowers(w, a0, a1, o["z0"] - 0.04, 0.3)
    for k in range(1, n, 2):
        bx(w, BLACK, k * s - 0.05, k * s + 0.05, -0.6, HR - 0.1, 0.14, 0.25, top=False, bottom=False)
    bx(w, "#5a4132", 0, a, HR - 0.16, HR + 0.08, 0.14, 0.45)
    for k in range(n):
        c = (k + 0.5) * s
        bx(w, WHITE, c - 0.68, c + 0.68, HR + 0.3, HR + 1.7, -1.6, -0.12)
        bx(w, LEAD, c - 0.78, c + 0.78, HR + 1.7, HR + 1.8, -1.7, -0.02)
        glaze(Off(w, -0.12), op(c, 1.1, HR + 0.45, HR + 1.58), frame=WHITE, bars=(2, 2), n=1)


def villa():
    """The white stuccoed house on the river side, next to the cream flank: three floors, three bays, a flat parapet."""
    WH, IR = "#e9e8e3", BLACK
    V0, V1, DP, H = (-1961.3, -131.5), (-1972.3, -121.6), 9.5, 10.3
    w = Wall([V0, V1])
    n = w.N(0)
    b0, b1 = w.p[0] - n * DP, w.p[1] - n * DP
    L = w.L
    u0, u1, u2 = L * 0.16, L * 0.46, L * 0.79
    lo = [op(u0, 1.15, 0.5, 3.0, 0.5), op(u1, 1.25, 0.25, 3.0, 0.0, door=1), op(u2, 1.55, 0.35, 3.15, 0.7)]
    mi = [op(u0, 0.95, 4.35, 6.05), op(u1, 1.3, 4.05, 6.75, 0.65), op(u2, 1.35, 4.2, 6.3)]
    to = [op(u0, 0.95, 7.45, 8.55), op(u1, 1.05, 7.5, 8.6), op(u2, 1.1, 7.45, 8.65)]
    row(w, WH, 0, L, -1.6, 3.8, lo, n=8)
    row(w, WH, 0, L, 3.8, 7.1, mi, n=8)
    row(w, WH, 0, L, 7.1, H, to)
    for o in lo + mi + to:
        o["lit"] = o in (lo[0], mi[2])
        if o.get("door"):
            glaze(w, o, frame=WHITE, glass="#20262a", bars=(1, 2), n=1)
        else:
            glaze(w, o, frame="#33383a", bars=(1, 2), sill=WH, n=8, fw=0.06)
    bx(w, WH, 0, L, 3.7, 3.85, 0.14, 0.2)
    for k in range(5):                                                                # courses of the ground floor
        z = 0.75 + k * 0.6
        for a, b in ((0.0, u0 - 0.7), (u0 + 0.7, u1 - 1.6), (u1 + 1.6, u2 - 0.95), (u2 + 0.95, L)):
            bx(w, "#c9c7c0", a, b, z, z + 0.03, 0.14, 0.143, ends=False, top=False, bottom=False)
    for s in (-1, 1):                                                                 # the middle bay between pilasters under an arch
        bx(w, WH, u1 + s * 1.05 - 0.2, u1 + s * 1.05 + 0.2, 3.85, 6.9, 0.14, 0.3)
        x, y, _ = w.P(u1 + s * 0.95, 1.15, 0)
        cyl(WH, x, y, -1.2, 4.4, 0.13, 8)
    bx(w, WH, u1 - 1.4, u1 + 1.4, 6.9, 7.1, 0.14, 0.4)
    bx(w, WH, u1 - 1.25, u1 + 1.25, 3.2, 3.6, 0.14, 1.35)
    rails(w, u1 - 1.2, u1 + 1.2, 1.28, 3.6, 4.5)
    bx(w, "#c9c5bb", u1 - 1.2, u1 + 1.2, -1.4, 0.2, 0.14, 1.5)
    bx(w, WH, u2 - 1.0, u2 + 1.0, 4.0, 4.12, 0.14, 0.65)
    rails(w, u2 - 0.95, u2 + 0.95, 0.6, 4.12, 4.95)
    bx(w, IR, u2 - 0.02 - 0.95, u2 - 0.95 + 0.02, 4.9, 4.95, 0.14, 0.6, back=True)
    bx(w, WH, -0.1, L + 0.1, H - 0.75, H - 0.6, 0.14, 0.34)
    bx(w, WH, -0.1, L + 0.1, H, H + 0.12, -0.2, 0.22, back=True)
    s1 = Wall([w.p[1], b1], blender=True)
    row(s1, WH, 0, DP, -1.6, H, [])
    s0 = Wall([b0, w.p[0]], blender=True)
    row(s0, WH, 0, DP, -1.6, H, [])
    for s in (s0, s1):
        bx(s, WH, 0, DP, H, H + 0.12, -0.2, 0.22, back=True)
    r = ccw([w.p[0], w.p[1], b1, b0])
    cap("#7b7d7f", inset(r, 0.02), H - 0.25)
    stack(w, "sw_block", 1.2, -5.0, H - 0.3, H + 1.7, 1.4, 0.8, pots=3)
    stack(w, "sw_block", L - 1.2, -5.0, H - 0.3, H + 1.7, 1.4, 0.8, pots=3)
    # its back on Gundolph Square is the same red mews
    bk = Wall([b1, b0], blender=True)
    mews(bk, bk.L, 8.8)
    bx(bk, "ra_mansard", 0, bk.L, 8.85, H, -1.0, -0.6, back=True)
    # low brown wall between the cream flank and the white house
    g = Wall([g2b((-1960.6, -133.6)), w.p[0]], blender=True)
    bx(g, "#6a4a3c", 0, g.L, -1.4, 1.3, -0.3, 0.0, back=True)


def crown_rear():
    start(-1955.0, -136.0, 7.2)
    BR, QU, CR, DO = "sw_block", "sw_ring", "#e9e1cc", "#9fb0b6"
    f = Wall([C, (-1965.4, -138.9)])
    side = Wall([(-1965.4, -138.9), (-1952.1, -124.1)])
    back = Wall([(-1952.1, -124.1), (-1946.1, -132.1)])
    rest = Wall([(-1946.1, -132.1), D1, D0, C])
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
                glaze(f, o, frame=DO, glass="#5f737b", bars=(1, 1), n=1)
            else:
                glaze(f, o, frame=WHITE, bars=(0, 1), sill="#cfc8b4", n=3)
        if k:
            bx(f, QU, 0, L, z0 - 0.1, z0 + 0.12, 0.14, 0.22, ends=False)
    # the whole flank is smooth cream render with one small window low down
    so = op(2.1, 0.8, 1.5, 2.75)
    row(side, CR, 0, DEP, -1.2, E, [so])
    glaze(side, so, frame=WHITE, bars=(1, 1), sill=WHITE)
    pg(side, CR, [(0, E), (DEP, E), (DEP / 2, E + 3.0)], 0, 0.14)

    for r in range(16):                                                              # brick quoins
        wd = 0.62 if r % 2 else 0.42
        for a, b in ((0.0, wd), (L - wd, L)):
            bx(f, QU, a, b, -0.3 + r * 0.67, -0.3 + r * 0.67 + 0.6, 0.14, 0.19)
    # pale blue-grey door case with a small pediment
    for s in (-1, 1):
        bx(f, DO, 5.0 + s * 0.8 - 0.13, 5.0 + s * 0.8 + 0.13, -0.6, 3.05, 0.14, 0.75)
    bx(f, DO, 3.9, 6.1, 3.05, 3.3, 0.14, 0.95)
    pg(f, DO, [(3.85, 3.3), (6.15, 3.3), (5.0, 3.85)], 0.14, 0.95)
    rails(f, 0.2, 4.0, 1.25, -0.9, 0.25)
    rails(f, 6.0, L - 0.1, 1.25, -0.9, 0.25)
    bx(f, "#b9b5aa", 4.2, 5.8, -0.6, 0.2, 0.1, 0.9)
    # front range: gabled, ridge along the Esplanade
    bx(f, BR, 0, L, -1.2, E, -DEP, -0.0, back=True, top=False, bottom=False)
    xp(f, BR, 0.0, L, [(0.0, E), (-DEP, E), (-DEP / 2, E + 3.0)])
    xp(f, "ra_slate", -0.2, L + 0.2, [(0.5, E - 0.12), (0.5, E + 0.06), (-DEP / 2, E + 3.3), (-DEP - 0.4, E + 0.06), (-DEP - 0.4, E - 0.12), (-DEP / 2, E + 3.08)])
    for s0, s1 in ((-0.05, DEP / 2), (DEP + 0.05, DEP / 2)):                           # black bargeboards on the gable
        z0, z1 = E - 0.05, E + 3.22
        pts = [(s0, z0 - 0.3), (s0, z0 + 0.12), (s1, z1), (s1, z1 - 0.42)]
        pg(side, BLACK, pts if s0 > s1 else pts[::-1], 0.14, 0.3)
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
    row(side, "sw_mews", DEP, side.L, -1.6, HR, [])                                   # plain: the white house stands against it
    # Gundolph Square: the red mews, then a buff link beside the Royal Crown
    LK = 2.7
    mews(back, back.L - LK, HR)
    lo = [op(back.L - LK / 2, 0.85, 4.6, 6.2, 0.14), op(back.L - LK / 2, 0.85, 7.0, 8.3, 0.12)]
    row(back, BR, back.L - LK, back.L, -1.2, 6.5, lo[:1], n=3)
    row(back, BR, back.L - LK, back.L, 6.5, HR + 0.5, lo[1:], n=3)
    for o in lo:
        glaze(back, o, frame=WHITE, bars=(1, 1), sill="#cfc8b4", n=3)
    bx(back, "#cfc8b4", back.L - LK - 0.05, back.L + 0.05, HR + 0.5, HR + 0.65, -0.4, 0.24, back=True)
    row(rest, BR, 0, rest.L, -1.2, HR, [])
    p0, p1 = Vector(f.P(0, -DEP + 0.3, 0)[:2]), Vector(f.P(L, -DEP + 0.3, 0)[:2])
    r = ccw([p0, p1, g2b((-1952.1, -124.1)), g2b((-1946.1, -132.1)), g2b(D0)])
    lo, hi = inset(r, -0.3), inset(r, 1.1)
    cap("#5a4132", lo, HR + 0.05, down=True)
    loft("ra_mansard", lo, HR + 0.05, hi, HR + 2.1)
    cap("ra_slate", hi, HR + 2.1)
    stack(side, "sw_mews", 13.8, -3.0, HR + 1.0, HR + 4.0, 0.9, 1.5, pots=2)
    villa()
    done("sw_crown_rear", (-0.75, 1.0, 0.3))


# ------------------------------------------------------------------------ the corner pub, mouth of the High Street

def corner_pub():
    start(-1898.0, -126.0, 7.1)
    BR, MU, GR, PL = "sw_pub", "#a48a32", "#2e4536", "#191b1f"
    w1 = Wall([(-1890.1, -128.5), (-1904.6, -134.6)])
    w2 = Wall([(-1904.6, -134.6), (-1908.2, -130.4)])
    w3 = Wall([(-1908.2, -130.4), (-1900.9, -117.8)])
    w4 = Wall([(-1900.9, -117.8), (-1888.5, -125.4), (-1890.1, -128.5)])
    FA, UP, H = 3.45, 4.1, 6.8
    G = {
        1: [op(0.6, 0.75, 1.3, 3.3), op(2.1, 0.95, -0.15, 3.1, door=1), op(3.6, 0.85, 1.3, 3.3), op(4.55, 0.42, 1.9, 3.2),
            op(5.55, 0.95, 1.25, 3.2), op(7.8, 1.75, 1.25, 3.3, wide=1), op(10.3, 0.8, 1.25, 3.2), op(12.7, 1.25, 1.25, 3.3)],
        2: [op(1.1, 0.8, 1.3, 3.35), op(2.75, 1.5, 0.75, 3.4, door=2), op(4.45, 0.8, 1.3, 3.35)],
        3: [op(1.95, 2.5, 1.35, 3.32, wide=2), op(5.0, 2.5, 1.35, 3.32, wide=2), op(7.35, 1.15, 0.8, 3.36, door=1), op(9.8, 2.5, 1.4, 3.32, wide=2), op(12.75, 1.7, 0.95, 3.36, door=2)]}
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
                if o.get("wide") == 2:                                               # a row of small top lights over one large pane
                    glaze(w, o, frame=MU, bars=(0, 0), fw=0.1, sill=MU, sill_o=0.28, o=0.03)
                    a, b, z = o["u"] - o["w"] / 2, o["u"] + o["w"] / 2, o["z1"] - 0.52
                    bx(w, MU, a, b, z - 0.04, z + 0.04, 0.03, 0.09, ends=False)
                    for i in range(1, 6):
                        c = a + (b - a) * i / 6
                        bx(w, MU, c - 0.02, c + 0.02, z, o["z1"], 0.03, 0.07, ends=False, top=False, bottom=False)
                    continue
                glaze(w, o, frame=MU, bars=(o.get("wide", 0), 0 if o["w"] < 0.5 else 1), fw=0.1, sill=GR if k == 2 else MU, sill_o=0.28, o=0.03)
        bx(w, PL, at, w.L, -1.2, 0.95, 0.14, 0.2)
        for o in F[k]:
            glaze(w, o, frame=MU, bars=(0, 1), fw=0.09, sill=MU, sill_o=0.3, o=0.03)
            zm, wd = (o["z0"] + o["z1"]) / 2, o["w"]                                  # six small panes over one plain one
            for i in (1, 2):
                c = o["u"] - wd / 2 + wd * i / 3
                pg(w, MU, [(c - 0.018, zm), (c + 0.018, zm), (c + 0.018, o["z1"]), (c - 0.018, o["z1"])], 0, 0.065, sides=False)
            z = (zm + o["z1"]) / 2
            pg(w, MU, [(o["u"] - wd / 2, z - 0.018), (o["u"] + wd / 2, z - 0.018), (o["u"] + wd / 2, z + 0.018), (o["u"] - wd / 2, z + 0.018)], 0, 0.065, sides=False)
        # green fascia under a lead-topped cornice
        a0 = 4.25 if k == 1 else 0.0
        bx(w, GR, a0, w.L, FA, FA + 0.55, 0.14, 0.26)
        bx(w, BLACK, a0 - 0.05, w.L + 0.0, FA + 0.55, FA + 0.65, 0.14, 0.42)
        bx(w, LEAD, a0 - 0.05, w.L + 0.0, FA + 0.65, FA + 0.7, 0.14, 0.45)
        # eaves: dark board with mustard brackets
        bx(w, BR, 0, w.L, H - 0.5, H - 0.4, 0.14, 0.2, ends=False)

        nb = int(w.L / 0.55)
        for i in range(nb):
            u = (i + 0.5) * w.L / nb
            bx(w, MU, u - 0.07, u + 0.07, H - 0.38, H - 0.22, 0.14, 0.36, top=False)
        # brick pilasters at the corners, with sunk courses
        for a, b in ((0.0, 0.45), (w.L - 0.45, w.L)) if k == 2 else (((w.L - 0.45, w.L),) if k == 1 else ((0.0, 0.45),)):
            for r in range(5):
                bx(w, BR, a, b, FA + 0.8 + r * 0.5, FA + 1.2 + r * 0.5, 0.14, 0.2)
            bx(w, "sw_quoin", a, b, FA - 0.22, FA, 0.14, 0.27)
    # the eaves board runs unbroken round the three street sides and back along the end wall
    eave = Wall([(-1888.5, -125.4), (-1890.1, -128.5), (-1904.6, -134.6), (-1908.2, -130.4), (-1900.9, -117.8)])
    bx(eave, "#26261f", 0, eave.L, H - 0.22, H + 0.05, 0.0, 0.4)
    bx(eave, BLACK, 0, eave.L, H + 0.05, H + 0.14, 0.0, 0.48)                          # gutter
    bx(w1, GR, 0.05, 4.1, FA, FA + 0.42, 0.14, 0.2)
    for u in (1.7, 3.95):                                                            # lanterns by the corner door
        bx(w2, "#141516", u - 0.03, u + 0.03, 2.75, 2.81, 0.14, 0.42)
        bx(w2, "#141516", u - 0.12, u + 0.12, 2.6, 2.68, 0.26, 0.5, back=True)
        bx(w2, "#e3dfd0", u - 0.09, u + 0.09, 2.32, 2.6, 0.29, 0.47, back=True)
        bx(w2, "#141516", u - 0.11, u + 0.11, 2.27, 2.32, 0.27, 0.49, back=True)
    for w, us in ((w3, (1.95, 5.0, 9.8, 12.9)), (w2, (2.75,)), (w1, (1.9, 7.8, 12.7))):      # painted shields in threes on the board
        for u in us:
            for i, c in enumerate(("#a5342c", "#c9a23a", "#a5342c")):
                x = u + (i - 1) * 0.34
                pg(w, c, [(x, FA + 0.12), (x + 0.1, FA + 0.24), (x + 0.1, FA + 0.44), (x - 0.1, FA + 0.44), (x - 0.1, FA + 0.24)], 0.26, 0.28)
    bx(w3, GR, 6.55, 8.15, FA - 0.02, FA + 0.1, 0.14, 0.75)                           # canopy board over the first door
    bx(w1, "#e6e5df", 2.85, 4.75, 0.98, 1.16, 0.2, 0.23)
    letters(w1, BLACK, "CORPORATION STREET", 3.8, 1.03, 0.13, 0.23, 0.232, width=1.7)
    for w in (w4,):
        row(w, BR, 0, w.L, -1.2, H, [])
    r = ccw([w1.p[0], w1.p[1], w2.p[1], w3.p[1], w4.p[1]])
    lo, hi = inset(r, -0.42), inset(r, 5.0)
    loft("ra_slate", lo, H + 0.12, hi, H + 2.45)
    cap("ra_slate", hi, H + 2.45)
    stack(w1, BR, 3.6, -5.4, H + 1.9, H + 3.7, 0.9, 0.6, pots=2)
    stack(w1, BR, 8.0, -7.4, H + 2.0, H + 3.8, 0.9, 0.6, pots=2)
    stack(w1, BR, 11.8, -5.2, H + 1.9, H + 3.6, 0.9, 0.6, pots=2)
    done("sw_corner_pub", (-0.75, 1.0, 0.35))


# ------------------------------------------------------------------------ the windowless gable behind the bookshop

def yard_gable():
    """Corporation Street: a yellow-brown brick gable with a stone coping, no windows, red pantiles behind it."""
    start(-1836.0, -91.0, 6.0)
    BR = "sw_yellow"
    A0, A1, B0, B1 = (-1822.3, -93.6), (-1831.6, -99.8), (-1852.7, -89.6), (-1850.5, -78.7)
    w = Wall([A0, A1])
    L, E, R, um = w.L, 3.5, 6.5, w.L * 0.46
    bx(w, BR, 0, L, -1.0, E, 0.0, 0.14, bottom=False, top=False)
    pg(w, BR, [(0, E), (L, E), (um, R)], -0.2, 0.14, back=True)
    for p, q in (((-0.12, E - 0.04), (um, R)), ((um, R), (L + 0.12, E - 0.04))):      # stone coping
        pg(w, "#c4bda9", [p, q, (q[0], q[1] + 0.2), (p[0], p[1] + 0.2)], -0.26, 0.22, back=True)
    for u in (0.0, L):
        bx(w, "#c4bda9", u - 0.2, u + 0.2, E - 0.3, E + 0.12, -0.26, 0.24, back=True)
    bx(w, BLACK, L - 0.16, L - 0.05, -0.5, E - 0.3, 0.14, 0.26, bottom=False)          # rainwater pipe
    bx(w, "#3d3a36", 1.0, 1.6, 0.0, 0.25, 0.14, 0.155)                                # air bricks
    bx(w, "#3d3a36", 8.0, 8.6, 0.0, 0.25, 0.14, 0.155)
    s1, bk, s0 = Wall([A1, B0]), Wall([B0, B1]), Wall([B1, A0])
    for s in (s1, bk, s0):
        row(s, BR, 0, s.L, -1.0, E, [])
    a0, a1, b0, b1 = w.p[0], w.p[1], s1.p[1], s0.p[0]
    n0, n1 = s0.N(0), s1.N(0)
    ra = Vector(w.P(um, -0.15, 0)[:2])
    rb = b1 + (b0 - b1) * 0.46
    q = lambda p, z: (p.x, p.y, z)
    ov = 0.25
    emit("sw_pantile", [q(b1 + n0 * ov, E - 0.1), q(a0 + n0 * ov, E - 0.1), q(ra, R), q(rb, R)], [(0, 1, 2, 3)])
    emit("sw_pantile", [q(a1 + n1 * ov, E - 0.1), q(b0 + n1 * ov, E - 0.1), q(rb, R), q(ra, R)], [(0, 1, 2, 3)])
    emit(BR, [q(b0, E), q(b1, E), q(rb, R)], [(0, 1, 2)])
    done("sw_yard_gable", (0.9, 0.6, 0.35))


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


def rail_wall():
    start(-1840.0, -135.0, 0.0)
    rnd = random.Random(7)
    BR, DK, RI, RED, CO = "sw_wall", "ra_walldk", "sw_ring", "ra_wallred", "#4a443b"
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
        gap = (at_x(-1761.5), at_x(-1749.5)) if side == 0 else (at_x(-1743.6), at_x(-1763.5))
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
                bx(w, RED, a, b, 3.2, z(1.15), 0.0, 0.42, bottom=False)
                nj = int((b - a) / 4.6 + 0.5)
                for i in range(nj + 1):
                    u = a + (b - a) * i / nj
                    bx(w, "#6d3a2b", u - 0.05, u + 0.05, 5.0, z(1.15), 0.42, 0.45, bottom=False, top=False)
                bx(w, "#8a6a58", a, b, z(1.15), z(1.3), -0.42, 0.5, back=True)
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
                aw = bay * 0.9
                ops.append(op(u, aw, 3.2, crown, min(aw * (0.31 if side == 0 else 0.34), crown - 3.4)))
            row(w, BR, a, b, 3.2, z(-0.78), ops, t=T, n=nseg)
            for q in ops:
                s0, s1, zs, r = q["u"] - q["w"] / 2, q["u"] + q["w"] / 2, q["z1"] - q["rise"], q["rise"]
                pg(w, RED if near and q is ops[0] else BR if near else DK, [(s0, 3.2), (s1, 3.2)] + arc(s0, s1, zs, r, nseg)[::-1], 0.0, 0.2, sides=False)
                if side == 0:                                                        # brick arch rings, paler than the wall
                    hd, hu = arc(s0, s1, zs, r, nseg), arc(s0 - 0.24, s1 + 0.24, zs - 0.04, r + 0.27, nseg)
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
                    bx(w, "#2a2723", u - 0.05, u + 0.05, 5.5, 9.0 if i % 3 else z(0.9), T, T + 0.1, bottom=False)       # slim posts between the arches
                    if i % 3:
                        bx(w, "#2a2723", u - 0.13, u + 0.13, 8.85, 9.2, T, T + 0.26)
                for i in range(1, len(ops)):                                         # a boarded door in the blind arches
                    if i != 2:
                        q = ops[i]
                        bx(w, "#806455", q["u"] - 0.95, q["u"] - 0.05, 6.2, 8.4, 0.2, 0.25)
                        bx(w, "#5d483c", q["u"] - 0.82, q["u"] - 0.18, 6.9, 8.2, 0.25, 0.255)
                        bx(w, "#aaa08c", q["u"] - 1.15, q["u"] + 0.15, 8.4, 8.52, 0.2, 0.34)
            segs.append([side, a, b])
        if side == 0:                                                               # shrubs rooted in the parapet
            for u in (54.0, 55.0, 56.0, 57.2, 58.4, 62.5, 64.5, 67.0, 71.0, 72.0, 73.4, 82.5, 84.0, 85.4, 86.6, 93.0, 94.2, 108.0):
                bush(w, u + rnd.uniform(-0.6, 0.6), H(u) + 1.35, rnd.uniform(0.5, 0.95), rnd)
    META["wall"] = [[s, round(a, 2), round(b, 2)] for s, a, b in segs]
    for side, (w, H) in enumerate(tracks()):
        META["face%d" % side] = [[round(w.P(s, 0.4, 0)[0] + K.ORG[0], 2), round(-w.P(s, 0.4, 0)[1] + K.ORG[1], 2), round(s, 2), round(H(s), 2)] for s in w.s]
    done("sw_rail_wall", (-0.35, -1.0, 0.25), zoom=0.8)


def bush(w, u, z, r, rnd):
    """A self-sown shrub: small leaf cards in an uneven mound, thicker and darker low down."""
    x, y, _ = w.P(u, -0.45, 0)
    for k in range(64):
        a, q, t = rnd.uniform(0, math.tau), rnd.uniform(0.1, 1.0), rnd.random()
        lump = 1.0 + 0.3 * math.sin(a * 3 + u)
        p = Vector((x + r * 1.15 * q * lump * math.cos(a), y + r * 0.7 * q * math.sin(a), z - 0.15 + r * 1.15 * t * lump * (1.15 - 0.75 * q)))
        d = Vector((rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(0.4, 0.8))).normalized()
        i = d.cross(Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), 0.3))).normalized()
        j = d.cross(i)
        s = rnd.uniform(0.1, 0.17)
        v = [p - i * s * 1.5, p - j * s, p + i * s * 1.5, p + j * s]
        emit(("#3f4a26", "#4b5a2c", "#5d6a33", "#737038")[min(3, int(t * 4))], v, [(0, 1, 2, 3), (3, 2, 1, 0)])

if __name__ == "__main__":
    try:
        want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
        for fn in (royal_crown, crown_rear, corner_pub, yard_gable, rail_wall):
            if not want or fn.__name__ in want:
                fn()
        with open(LOG, "w") as f:
            f.write("\n".join(OUT) + "\n" + json.dumps(META) + "\nDONE\n")
    except Exception:
        with open(LOG, "w") as f:
            f.write("\n".join(OUT) + "\n" + traceback.format_exc() + "\nDONE\n")
