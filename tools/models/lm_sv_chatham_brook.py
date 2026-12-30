# The Brook and Dock Road, Chatham: models for scripts/lm_sv_chatham_brook.gd, near and far, on the mapped outlines.
# Pure Python 3 + numpy, no Blender:  python -I lm_sv_chatham_brook.py   (writes ../../assets/models/*.glb and the
# DATA block of the script). World axes: x east, y up (metres above datum), z south.
import sys, os, math, json
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from lm_sv_chatham_brook_kit import *
import lm_sv_chatham_brook_kit as K

P = "lm_sv_chatham_brook_"
CONC, CONCL, BRED, BDK, BCOURT, BBUFF, STOCK, REDV = (P + k for k in ("conc", "conc_lt", "brick_red", "brick_dk", "brick_court", "brick_buff", "stock", "brick_vic"))
CREAM, PALE, TILE, SLATE, WHITE, CLAD, CLADL, STONE = (P + k for k in ("cream", "pale", "tile", "slate", "rubble_white", "clad", "clad_lt", "stone"))
GLASS, LAMP = P + "glass", P + "lamp"
NAVY, BLUE, ROOF, DARK, STEEL = "#1f2a44", "#2f5fae", "#5b5d5e", "#1b1c1e", "#8a8f93"
SOLID = {}                                     # group -> [[name, y0, y1, x, z, x, z ...], ...] wall collision


# key: photo, repeats per metre, colour wanted. Keys on the same photo share one material: the tint is in the mesh colour.
TEX = {
    "conc": ("Concrete048", .4, "#a3a097"), "conc_lt": ("Concrete048", .4, "#c9c8c1"), "brick_red": ("Bricks051", .6, "#a8532f"),
    "brick_dk": ("Bricks097", .6, "#4c362e"), "brick_court": ("Bricks097", .6, "#6c5342"), "brick_vic": ("Bricks097", .6, "#9a4c37"),
    "brick_buff": ("yellow_brick", .6, "#a98a5e"), "stock": ("stock_brick_gemini", .8, "#bfa874"),
    "cream": ("Plaster001", .5, "#e4d3a0"), "pale": ("Plaster001", .5, "#e6ded0"), "tile": ("clay_roof_tiles_02", .5, "#54443a"),
    "slate": ("slate_gemini", .45, "#565b62"), "rubble_white": ("castle_wall_slates", .5, "#e6e5df"), "stone": ("large_sandstone_blocks_01", .75, "#c4bba4"),
    "clad": ("CorrugatedSteel005", .5, "#46524d"), "clad_lt": ("cladding_gemini", .35, "#c5cac8"), "ivy": ("grass_bank_gemini", .8, "#33502a")}
# average colour of each photo, as Landmarks.TEX_MEAN
MEAN = {"castle_wall_slates": "#8a7e66", "large_sandstone_blocks_01": "#928568", "yellow_brick": "#a5896b", "Bricks097": "#856a54", "Bricks051": "#a8705d",
        "clay_roof_tiles_02": "#91502b", "Plaster001": "#d7d3d0", "Concrete048": "#a29887", "CorrugatedSteel005": "#999b9e", "slate_gemini": "#595f66",
        "cladding_gemini": "#a9adb3", "stock_brick_gemini": "#ab9873", "grass_bank_gemini": "#5f6339"}
PHOTO = {}


def tints():
    lin = lambda v: v / 12.92 if v <= .04045 else ((v + .055) / 1.055) ** 2.4
    unl = lambda v: v * 12.92 if v <= .0031308 else 1.055 * v ** (1 / 2.4) - .055
    want = {}
    for k, (ph, s, c) in TEX.items():                     # the same tint as Landmarks.pbr_like
        want[k] = [lin(.75 * min(2.2, max(.2, a / max(m, .05))) + .25) for a, m in zip(K._hex(c), K._hex(MEAN[ph]))]
    for ph in MEAN:
        ks = [k for k in TEX if TEX[k][0] == ph]
        top = [max(want[k][i] for k in ks) for i in range(3)]
        PHOTO[ph] = (TEX[ks[0]][1], [round(unl(v), 4) for v in top])
        for k in ks:
            K.TINT[P + k] = (P + "ph_" + ph, tuple(unl(want[k][i] / top[i]) for i in range(3)))


tints()
FLOOR = {}                                     # group -> triangles a car or a person can stand on


def solid(g, name, y0, y1, ring):
    if not G.far:
        SOLID.setdefault(g, []).append([name, y0, y1] + [round(v, 2) for p in ring for v in p])


def E(ring, a):
    """The outward-facing wall of `ring` that starts at (or, failing that, is nearest to) point a."""
    return min(edges(ring), key=lambda w: math.dist(w.a, a))


def clear(w, ops, m=.2):
    """Only the openings whose sill stands above the ground outside."""
    return [q for q in ops if SITE_Y(*w.P((q["u0"] + q["u1"]) / 2, 0, .4)[::2]) < q["y0"] - m]


def bar(w, key, u0, u1, y, o, t=0.05):
    """A thin rail along a wall line, seen from both sides."""
    bx(w, key, u0, u1, y - t / 2, y + t / 2, o - t / 2, o + t / 2, ends=False)
    rect2(w, key, u0, u1, y - t / 2, y + t / 2, o - t / 2)


def rect2(w, key, u0, u1, y0, y1, o):
    face(key, [w.P(u0, y0, o), w.P(u1, y0, o), w.P(u1, y1, o), w.P(u0, y1, o)], neg(w.N))


def post(w, key, u, y0, y1, o, t=0.06):
    if G.far: return
    bx(w, key, u - t / 2, u + t / 2, y0, y1, o - t / 2, o + t / 2, top=False, bottom=False)
    rect2(w, key, u - t / 2, u + t / 2, y0, y1, o - t / 2)


def railing(w, key, u0, u1, y, h, o, step=2.0, rails=2):
    if G.far: return
    for k in range(rails):
        bar(w, key, u0, u1, y + h * (k + 1) / rails, o)
    n = max(1, round((u1 - u0) / step))
    for i in range(n + 1):
        post(w, key, u0 + (u1 - u0) * i / n, y, y + h, o)


def block(w, key, u0, u1, y0, y1, o0, o1):
    """A closed box standing in the wall's own axes."""
    bx(w, key, u0, u1, y0, y1, o0, o1, bottom=y0 > 6)
    rect2(w, key, u0, u1, y0, y1, o0)


def mansard(w, key, u0, u1, y0, y1, back, cut=0.0):
    face(key, [w.P(u0, y0, 0.02), w.P(u1, y0, 0.02), w.P(u1 - cut, y1, -back), w.P(u0 + cut, y1, -back)], (w.n[0], 0.3, w.n[1]))


# ---------------------------------------------------------------- Dock Road: former drill hall range (391)
R391 = [(-328.6, 477.4), (-326.5, 482.1), (-325.8, 482.0), (-320.6, 494.6), (-321.2, 494.8), (-319.0, 499.9), (-318.5, 499.8), (-312.3, 516.6), (-304.9, 516.8), (-302.1, 515.5), (-299.5, 510.7), (-298.4, 508.7), (-304.9, 495.4), (-304.3, 495.1), (-304.9, 493.6), (-302.1, 492.2), (-303.1, 489.9), (-297.8, 487.7), (-300.0, 475.3), (-302.6, 467.5)]


def dockroad():
    A = [(-328.6, 477.4), (-326.5, 482.1), (-325.8, 482.0), (-320.6, 494.6), (-303.1, 489.9), (-297.8, 487.7), (-300.0, 475.3), (-302.6, 467.5)]
    B = [(-320.6, 494.6), (-321.2, 494.8), (-319.0, 499.9), (-318.5, 499.8), (-312.3, 516.6), (-304.9, 516.8), (-302.1, 515.5), (-298.4, 508.7), (-304.9, 495.4), (-304.3, 495.1), (-304.9, 493.6), (-302.1, 492.2), (-303.1, 489.9)]
    solid("dockroad", "Dock Road range", 5.0, 15.0, A)
    solid("dockroad", "Low brick block", 5.0, 10.6, B)
    Y0, S1, S2, EV = 5.0, 7.2, 11.4, 15.0
    for w in edges(A):
        street = w.a[0] < -319 and w.n[0] < -0.5
        ops = []
        n = int(w.L / 3.9)
        if w.L > 3.5 and w.a != (-320.6, 494.6):
            for i in range(n):
                c = w.L * (i + .5) / n
                for k in ((-1, 0, 1) if street and w.L > 8 else (0,)):
                    for y, h in ((S1, 2.7), (S2, 2.5)):
                        ops.append(op(c + k * 1.0, .82 if street else 1.0, y, y + h, nx=2, nz=4, sill=None, fw=.06, reveal=REDV, lit=.25))
        wall(w, STOCK, 0, w.L, Y0, EV, ops)
        rect(w, REDV, 0, w.L, Y0, 6.7, .04)
        if not G.far or street:
            for y in (S1 - .22, S2 - .22):
                bx(w, STONE, 0, w.L, y, y + .2, 0, .1, ends=False)
            bx(w, STONE, 0, w.L, EV - .45, EV + .1, 0, .22, ends=False)
        for q in ops:                                       # red brick lintels
            if not G.far: bx(w, REDV, q["u0"] - .08, q["u1"] + .08, q["y1"], q["y1"] + .34, 0, .035, ends=False, top=False, bottom=False)
        if street and w.L > 8:
            for i in range(n + 1):
                u = min(max(w.L * i / n, .3), w.L - .3)
                bx(w, REDV, u - .3, u + .3, Y0, EV - .4, 0, .12, top=False, bottom=False)
            sign("DOCK ROAD", w, w.L - 2.0, 6.9, .16, .2, "#20242a", 1.7)
            rect(w, "#f1f0ea", w.L - 3.0, w.L - 1.0, 6.72, 7.08, .14)
    flat(ROOF, A, EV - .1)
    quad_roof(SLATE, [(-326.0, 482.2), (-320.8, 494.2), (-298.0, 487.2), (-302.8, 468.0)][::1], EV, 3.3, hip=.24, over=.35)
    # the low block
    T = 10.2
    for w in edges(B):
        ops = []
        if w.a == (-318.5, 499.8):
            for i in range(6): ops.append(op(1.2 + i * 1.45, .62, 7.1, 9.3, nx=1, nz=3, frame="#d9d8d2", fw=.05, lit=.15))
            ops.append(op(11.0, 1.7, 5.75, 8.3, "door", col="#2d3a4d", nx=2, frame="#d9d8d2"))
            for i in range(3): ops.append(op(13.2 + i * 1.5, .62, 7.1, 9.3, nx=1, nz=3, frame="#d9d8d2", fw=.05, lit=.15))
        wall(w, BDK, 0, w.L, 5.0, T, ops)
        if ops: bx(w, STONE, 0, w.L, 6.85, 7.0, 0, .06, ends=False)
    flat(ROOF, B, T - .25)
    parapet(STONE, B, T, .16)


# ---------------------------------------------------------------- the corner of Whiffen's Avenue (389) and the rear wing (505)
R389 = [(-279.8, 580.5), (-285.4, 571.4), (-285.1, 570.2), (-284.8, 568.5), (-270.2, 559.6), (-263.6, 570.3)]
WING = [([(-262.7, 569.7), (-269.5, 559.0), (-258.7, 552.2), (-251.9, 562.9), (-256.4, 565.8)], 10.6),
        ([(-258.7, 552.2), (-255.0, 549.9), (-251.7, 549.7), (-242.6, 563.8), (-248.9, 567.7), (-251.9, 562.9)], 12.7)]
R505 = [(-242.6, 563.8), (-248.9, 567.7), (-251.9, 562.9), (-256.4, 565.8), (-262.7, 569.7), (-269.5, 559.0), (-255.0, 549.9), (-251.7, 549.7)]


def pediment(w, u, y, ww):
    """Navy window head: cornice, triangle and two scrolls."""
    bx(w, NAVY, u - ww / 2, u + ww / 2, y, y + .14, 0, .2, bottom=not G.far)
    if G.far: return
    a, b, c = (u - ww / 2, y + .14), (u + ww / 2, y + .14), (u, y + .72)
    face(NAVY, [w.P(*a, .16), w.P(*b, .16), w.P(*c, .16)], w.N)
    for p, q in ((a, c), (b, c)):
        face(NAVY, [w.P(*p, 0), w.P(*p, .16), w.P(*q, .16), w.P(*q, 0)], UP)
    for s in (-1, 1):
        bx(w, NAVY, u + s * (ww / 2 - .1) - .07, u + s * (ww / 2 - .1) + .07, y - .4, y, 0, .13)


def corner():
    solid("corner", "Whiffens Avenue corner", 3.8, 13.6, R389)
    for i, (ring, top) in enumerate(WING): solid("corner", "Rear wing " + "WE"[i], 4.4, top, ring)
    T = 13.5
    front, side = E(R389, (-285.4, 571.4)), E(R389, (-270.2, 559.6))
    for w in edges(R389):
        ops = []
        if w.a == front.a:
            ops = [op(1.6, 1.35, 5.6, 8.5, arch=.62, nx=2, nz=2, frame="#efece2", sill=NAVY, lit=.4), op(4.1, 1.35, 5.6, 8.5, arch=.62, nx=2, nz=2, frame="#efece2", sill=NAVY, lit=.4),
                   op(6.6, 1.35, 4.75, 8.5, "door", arch=.62, col=NAVY, nx=2, frame="#efece2"), op(9.1, 1.35, 5.6, 8.5, arch=.62, nx=2, nz=2, frame="#efece2", sill=NAVY, lit=.4)]
            ops += [op(q, 1.35, 9.7, 12.0, nx=2, nz=2, frame="#efece2", sill=NAVY) for q in (1.6, 4.1, 6.6, 9.1)]
        elif w.a == side.a:
            for i in range(5):
                u = 1.9 + i * 3.1
                if i != 2: ops.append(op(u, 1.15, 7.25, 8.75, nx=2, nz=2, frame="#efece2", sill=NAVY, lit=.3))
                ops.append(op(u, 1.15, 9.5, 11.2, nx=2, nz=2, frame="#efece2", sill=NAVY))
                ops.append(op(u, 1.15, 11.9, 13.05, nx=2, nz=1, frame="#efece2"))
        wall(w, CREAM, 0, w.L, 3.8, T, ops)
        rect(w, NAVY, 0, w.L, 3.8, 5.1 if w.a == front.a else 5.4, .03)
        bx(w, NAVY, 0, w.L, 9.05, 9.25, 0, .12, ends=False)
        bx(w, NAVY, 0, w.L, T - .3, T + .05, 0, .26, ends=False)
        for q in ops:
            if q["y0"] in (9.7, 9.5): pediment(w, (q["u0"] + q["u1"]) / 2, q["y1"] + .12, 1.75)
    quad_roof(SLATE, [(-285.4, 571.0), (-279.8, 580.5), (-263.6, 570.3), (-270.2, 559.6)], T, 2.7, hip=.25, over=.25)
    # corner oriel turret
    cx, cz = -284.9, 569.7
    n = 8 if not G.far else 6
    tube(NAVY, (cx, 8.0, cz), (cx, 9.0, cz), .3, 1.35, n)
    tube(CREAM, (cx, 9.0, cz), (cx, 14.6, cz), 1.35, 1.35, n)
    for y in (9.9, 12.3):
        tube(GLASS, (cx, y, cz), (cx, y + 1.5, cz), 1.37, 1.37, n)
        if not G.far:
            for i in range(n):
                t = math.tau * i / n
                x, z = cx + 1.39 * math.cos(t), cz + 1.39 * math.sin(t)
                tube(CREAM, (x, y, z), (x, y + 1.5, z), .13, n=4)
    for y in (9.0, 11.7, 14.5): tube(NAVY, (cx, y, cz), (cx, y + .2, cz), 1.48, 1.48, n, cap=True)
    tube(SLATE, (cx, 14.7, cz), (cx, 17.6, cz), 1.5, .05, n)
    # chimney, front steps, low wall with railings
    box(REDV, -276.5, 569.8, 13.5, 1.5, 4.3, .8, math.atan2(-8.9, 14.6))
    if not G.far:
        for i, x in enumerate((-276.9, -276.1)): tube(TILE, (x, 17.8, 569.8), (x, 18.4, 569.8), .16, .12, 6)
        for i in range(2): block(front, STONE, 5.7, 7.5, 3.9, 4.75 - .25 * (i + 1) + .1, 0, .45 * (i + 1))
        for a, b in ((0, 5.5), (7.7, front.L)):
            block(front, REDV, a, b, 3.8, 4.95, 1.15, 1.4)
            railing(front, DARK, a, b, 4.95, .8, 1.27, step=.42, rails=1)
    # rear wing: not seen, plain, in two parts that step up with the avenue
    for ring, top in WING:
        for w in edges(ring):
            n = int(w.L / 3.0) if w.L > 5 else 0
            ops = []
            for i in range(n):
                u = w.L * (i + .5) / n
                y = SITE_Y(*w.P(u, 0, .4)[::2]) + 1.0
                if y + 1.1 < top - .3: ops.append(op(u, 1.2, y, y + 1.1, nx=2, nz=1, lit=.2))
            wall(w, BDK, 0, w.L, 4.4, top, ops)
        flat(ROOF, ring, top - .2); parapet(STONE, ring, top, .14)


# ---------------------------------------------------------------- Brook House (390)
R390 = [(-279.8, 580.5), (-272.0, 593.3), (-260.1, 586.2), (-259.2, 585.6), (-253.4, 582.1), (-248.3, 579.0), (-256.4, 565.8), (-262.7, 569.7), (-263.6, 570.3), (-263.4, 570.6)]


def brookhouse():
    g = "brookhouse"
    solid(g, "Brook House", 3.6, 15.5, R390)
    G0, B, EV, T = 3.6, 5.3, 12.8, 15.6
    ring = [(-279.8, 580.5), (-272.0, 593.3), (-248.3, 579.0), (-256.4, 565.8), (-263.4, 570.6)]
    es = edges(ring)
    for w in es:
        street = w.a in ((-279.8, 580.5), (-272.0, 593.3))
        if street:
            pier = 1.6
            u1 = w.L - pier if w.a == (-279.8, 580.5) else w.L
            u0 = 0 if w.a == (-279.8, 580.5) else pier
            wall(w, BDK, 0, w.L, G0, B)
            rect(w, BDK, 0 if u0 else u1, u0 if u0 else w.L, B, EV + 1.6)          # brick end pier at the S corner
            # curtain wall in upright bays
            n = round((u1 - u0) / 1.45); p = (u1 - u0) / n
            for f in range(3):
                y = B + f * 2.5
                for i in range(n if not G.far else max(1, n // 3)):
                    q = p if not G.far else (u1 - u0) / max(1, n // 3)
                    rect(w, GLASS, u0 + q * i, u0 + q * (i + 1), y + .62, y + 2.5, 0, lit(.3))
                rect(w, "#241c18", u0, u1, y, y + .62, .02)
            if not G.far:
                for i in range(n + 1):
                    bx(w, "#2c211b", u0 + p * i - .05 - (.05 if i == n else 0), u0 + p * i + .05, B, EV, 0, .14, top=False, bottom=False)
            bx(w, "#2c211b", 0, w.L, EV - .06, EV + .14, 0, .16, ends=False)
            if w.a == (-279.8, 580.5) and not G.far:       # entrance at the S end under a small canopy
                rect(w, GLASS, u1 - 2.3, u1 - .2, 4.05, 6.5, .06, (.9, .75, .5))
                for u in (u1 - 2.3, u1 - 1.25, u1 - .2): bx(w, "#c9ccce", u - .04, u + .04, 4.05, 6.5, .04, .12, top=False, bottom=False)
                block(w, "#2b2e31", u1 - 2.7, u1 + .2, 6.55, 6.75, 0, 1.3)
                rect(w, "#17191b", u1 - 2.7, u1 + .1, 6.85, 7.35, .17)
                sign("BROOK HOUSE", w, u1 - 1.25, 6.96, .2, .26, "#e9e8e2", 2.6)
        else:
            wall(w, BDK, 0, w.L, G0, EV, () if w.L < 6 else clear(w, [q for f in range(3) for q in grid(w, 0, w.L, int(w.L / 2.6), 1.3, B + f * 2.5 + .8, B + f * 2.5 + 2.2, nx=1, nz=1, lit=.25)]))
    top = offset(ring, -1.5)
    ro = orient(ring)
    for i in range(len(ro)):                             # sloped dark glazed top storey
        a, b, c, d = ro[i], ro[(i + 1) % len(ro)], top[(i + 1) % len(ro)], top[i]
        w = W(a, b)
        n = 1 if G.far else max(1, round(w.L / 1.45))
        for k in range(n):
            s, t = k / n, (k + 1) / n
            m0, m1, m2, m3 = mix(a, b, s), mix(a, b, t), mix(d, c, t), mix(d, c, s)
            face(GLASS, [(m0[0], EV + .14, m0[1]), (m1[0], EV + .14, m1[1]), (m2[0], T, m2[1]), (m3[0], T, m3[1])], (w.n[0], .4, w.n[1]), lit(.25))
            if not G.far and k:
                e = .04 / w.L
                m0, m1, m2, m3 = mix(a, b, s - e), mix(a, b, s + e), mix(d, c, s + e), mix(d, c, s - e)
                f = lambda p, y: (p[0] + w.n[0] * .05, y + .03, p[1] + w.n[1] * .05)
                face("#2c211b", [f(m0, EV + .14), f(m1, EV + .14), f(m2, T), f(m3, T)], (w.n[0], .4, w.n[1]))
    flat(ROOF, top, T); parapet("#2c211b", top, T, .16)
    box(ROOF, -263.5, 579.5, T, 5, 1.9, 3.2, -.54)
    annex()


def annex():
    """S of Brook House, in the order the notes give: blank stair block, lower 3-storey block, planter wall and steps. Seen, but
    no mapped outline: they stand on the line of Brook House's front, 0.7 m further in; lengths and depth are assumed."""
    g = "brookhouse"
    f = W((-279.8, 580.5), (-272.0, 593.3))
    if f.n[0] > 0: f = W(f.b, f.a)
    s = 1 if f.b == (-272.0, 593.3) else -1
    r = W((-272.0, 593.3), (-272.0 + f.d[0] * 40 * s, 593.3 + f.d[1] * 40 * s))      # u runs S from Brook House's corner
    q = lambda u, i: (r.a[0] + r.d[0] * u - f.n[0] * i, r.a[1] + r.d[1] * u - f.n[1] * i)
    box4 = lambda u0, u1, i0, i1: [q(u0, i0), q(u1, i0), q(u1, i1), q(u0, i1)]
    st, bl = box4(.15, 5.2, .7, 9.0), box4(5.2, 18.6, 1.2, 10.5)
    solid(g, "Stair block", 3.4, 14.4, st); solid(g, "Three-storey block", 3.4, 12.6, bl)
    prism(BDK, st, 3.4, 14.4, roof=ROOF); parapet(CONC, st, 14.4, .16)
    for w in edges(bl):
        rect(w, BDK, 0, w.L, 3.4, 5.0)
        front = w.n[0] * f.n[0] + w.n[1] * f.n[1] > .9
        for i in range(3):                                 # white and ochre bands with ribbon windows
            y = 5.0 + i * 2.5
            rect(w, "#e2e0d8", 0, w.L, y, y + .55); rect(w, "#b98a3e", 0, w.L, y + .55, y + .95)
            m = max(1, round(w.L / 1.7)) if not G.far else 2
            buried = SITE_Y(*w.P(w.L / 2, 0, .4)[::2]) > y + .8
            for k in range(m):
                if buried: rect(w, BDK, w.L * k / m, w.L * (k + 1) / m, y + .95, y + 2.5)
                else: rect(w, GLASS, w.L * k / m, w.L * (k + 1) / m, y + .95, y + 2.5, 0, lit(.3))
                if not G.far and k and not buried and (front or w.L > 6): bx(w, "#e9e8e2", w.L * k / m - .04, w.L * k / m + .04, y + .95, y + 2.5, 0, .06, top=False, bottom=False, ends=False)
    flat(ROOF, bl, 12.5); parapet("#e2e0d8", bl, 12.5, .3)
    # stone-faced planter with shrubs, then steps up the bank
    pl = box4(18.9, 23.6, 1.0, 4.2)
    solid(g, "Planter", 3.4, 5.6, pl)
    prism(STONE, pl, 3.4, 5.6, roof="#4b3a2a"); parapet(STONE, pl, 5.6, .14, inn=.3)
    if not G.far:
        for i in range(4): blob(P + "ivy", (q(19.6 + i * 1.1, 2.6)[0], 5.85, q(19.6 + i * 1.1, 2.6)[1]), .75, .6, 6, 3)
    n = 7
    for i in range(n):                                     # each step is set on the bank under it
        ring = box4(23.8, 26.4, 1.0 + i * .5, 1.0 + (i + 1) * .5 + .02)
        c = q(25.1, 1.25 + i * .5); y = max(SITE_Y(*c) + .1, SITE_Y(*q(25.1, 1.0)) + .1 + i * .14)
        prism(CONC, ring, y - .7, y)


# ---------------------------------------------------------------- Magistrates' Court (365) and its retaining wall
R365 = [(-236.8, 637.3), (-212.7, 677.9), (-183.5, 660.7), (-207.6, 620.2)]


def court():
    g = "court"
    solid(g, "Magistrates Court", 5.5, 17.0, R365)
    core = offset(R365, -1.0)
    Y0, ST, T = 5.4, 8.1, 16.6
    for k, w in enumerate(edges(core)):                   # what shows in the slots: dark brick and tall slit windows
        rect(w, BCOURT, 0, w.L, Y0, T - .5)
    n_ = {47: 5, 33: 4, 34: 4}
    for k, w in enumerate(edges(R365)):
        n = 5 if w.L > 40 else 4
        slot = 1.5
        p = (w.L + slot) / n
        west = w.a == (-236.8, 637.3)
        for i in range(n):
            a, b = i * p, i * p + p - slot
            t = T + (.9 if (i + k) % 2 else 0)
            bx(w, BCOURT, a, b, Y0, t, -1.0, 0)
            rect2(w, BCOURT, a, b, T - 1, t, -1.0)
            bx(w, STONE, a - .02, b + .02, ST - .35, ST, 0, .07, bottom=False)
            bx(w, STONE, a - .03, b + .03, t, t + .16, -1.0, .05)
            if i < n - 1:
                rect(w, GLASS, b + .35, b + slot - .35, 6.9, T - 1.4, -.96, lit(.5))
                if not G.far:
                    for y in (9.1, 11.6, 14.0): rect(w, DARK, b + .35, b + slot - .35, y, y + .28, -.94)
        if west: sign("MEDWAY MAGISTRATES' COURT", w, p * 2 + (p - slot) / 2, 8.6, .06, .42, "#e4e1d8", 6.6)
    flat(ROOF, core, T - .5)
    c = (sum(p[0] for p in R365) / 4, sum(p[1] for p in R365) / 4)
    box(BCOURT, c[0], c[1], T - .6, 17, 3.4, 11, math.atan2(40.6, 24.1))
    # the retaining wall along the pavement: 8.6 to 9 m out from the W face, clear of the service road behind it
    w = E(R365, (-236.8, 637.3))
    a, b, o0, o1 = 1.0, 44.0, 8.5, 8.9
    top = 7.7
    solid(g, "Retaining wall", 2.5, top, [w.P(a, 0, o0)[::2], w.P(b, 0, o0)[::2], w.P(b, 0, o1)[::2], w.P(a, 0, o1)[::2]])
    bx(w, BDK, a, b, 2.5, top, o0, o1, bottom=False); rect2(w, BDK, a, b, 5.5, top, o0)
    bx(w, STONE, a - .05, b + .05, top, top + .12, o0 - .06, o1 + .06)
    for u, h in ((a, neg(w.D)), (b, w.D)):                # return ends
        face(BDK, [w.P(u, 3, 6.4), w.P(u, 3, o0), w.P(u, top, o0), w.P(u, 6.6, 6.4)], h)
        face(BDK, [w.P(u, 3, 6.4), w.P(u, 3, o0), w.P(u, top, o0), w.P(u, 6.6, 6.4)], neg(h))
    face("#4f6a35", [w.P(a, 6.9, o0), w.P(b, 6.9, o0), w.P(b, 6.45, 6.35), w.P(a, 6.75, 6.35)], UP)
    if not G.far:
        for i in range(20):                               # shrubs behind the wall
            blob(P + "ivy", w.P(a + 1.2 + i * 2.14, 7.05 + .1 * (i % 3), 7.5 + .25 * (i % 2)), .75 + .1 * (i % 4), .7, 6, 3)
        for i in range(16):                               # ivy hanging over the N end
            u, h, z = a + .5 + i * .62, .9 + 1.9 * rnd() * (1 - i / 22), o1 + .04 + .05 * (i % 3)
            q = [(-.6, .1), (.6, .1), (.72, -h * .35), (.42, -h * .75), (.1, -h), (-.3, -h * .8), (-.7, -h * .4)]
            face(P + "ivy", [w.P(u + x, top + y, z) for x, y in q], w.N)
            face(P + "ivy", [w.P(u - .6, top + .1, z), w.P(u + .6, top + .1, z), w.P(u + .6, top + .2, o0 - .1), w.P(u - .6, top + .2, o0 - .1)], UP)
        for i in range(1, 9): post(w, "#33241f", a + (b - a) * i / 9, 3.5, top, o1 + .0, .05)


# ---------------------------------------------------------------- Jobcentre block (64) and the pale house (65)
R64 = [(-204.9, 695.9), (-191.3, 687.7), (-181.8, 703.2), (-168.8, 695.3), (-162.2, 706.0), (-177.0, 714.9), (-167.5, 730.2), (-179.4, 737.4)]
R65 = [(-176.6, 739.3), (-170.3, 735.3), (-165.4, 743.1), (-171.7, 747.0)]


def jobcentre():
    g = "jobcentre"
    solid(g, "Jobcentre", 3.5, 17.2, R64)
    solid(g, "Pale house", 3.5, 10.4, R65)
    Y0, F, H, T = 3.4, 7.5, 3.15, 17.0
    fr = E(R64, (-204.9, 695.9))
    for w in edges(R64):
        west = w.a == fr.a
        o = .4 if west else 0.0
        n = max(1, round(w.L / 3.4)); p = w.L / n
        # ground storey: frame, dark glass, brick stall
        ops = []
        for i in range(n):
            if west and i == 1: continue
            ops.append(op(p * (i + .5), p - .55, 4.9, 7.0, nx=2, nz=1, frame="#d9dbdb", lit=.35, dep=.2))
        wall(w, CONCL, 0, w.L, Y0, F, clear(w, ops))
        # three upper floors: ribbon windows between white and grey panels
        for f in range(3):
            y = F + f * H
            rect(w, "#e4e5e2", 0, w.L, y, y + 1.05, o)
            m = n if G.far else n * 2
            for i in range(m):
                rect(w, GLASS, w.L * i / m, w.L * (i + 1) / m, y + 1.05, y + 2.65, o, lit(.3))
                if not G.far and i % 4 == 1: rect(w, "#9aa2a6", w.L * i / m, w.L * (i + 1) / m, y, y + 1.05, o + .02)
            rect(w, "#8f979b", 0, w.L, y + 2.65, y + H, o)
            if not G.far:
                for i in range(m + 1):
                    u = min(max(w.L * i / m, .04), w.L - .04)
                    bx(w, "#f0f0ec", u - .035, u + .035, y + 1.05, y + 2.65, o, o + .06, top=False, bottom=False)
        if west:
            face(CONCL, [w.P(0, F, 0), w.P(w.L, F, 0), w.P(w.L, F, o), w.P(0, F, o)], neg(UP))
            for u, h in ((0, neg(w.D)), (w.L, w.D)): face("#e4e5e2", [w.P(u, F, 0), w.P(u, F, o), w.P(u, T, o), w.P(u, T, 0)], h)
        bx(w, CONCL, 0, w.L, T - .12, T + .2, -.2, o + .1)
        if west:                                          # plain panel at the N end, then an open concrete frame
            block(w, CONC, 0, 8.2, T, T + 2.3, -.1, .3)
            m = 11; q = (w.L - 8.2) / m
            for i in range(1, m + 1):
                u = 8.2 + q * i - .2
                block(w, CONC, u - .2, u + .2, T, T + 1.95, -.1, .3)
            block(w, CONC, 8.2, w.L, T + 1.95, T + 2.35, -.1, .3)
    flat(ROOF, R64, T)
    # entrance at the N end
    if not G.far:
        a, b = p0 = fr.L / round(fr.L / 3.4), 2 * fr.L / round(fr.L / 3.4)
        rect(fr, GLASS, a + .2, b - .2, 4.55, 7.2, .06, (.9, .78, .55))
        for u in (a + .2, (a + b) / 2, b - .2): bx(fr, "#e8e8e4", u - .05, u + .05, 4.55, 7.2, .05, .12, top=False, bottom=False)
        rect(fr, "#9a5a34", 1.2, a - .15, 4.55, 7.2, .07)
        for i in range(3): block(fr, CONC, a, b, 3.6, 4.55 - .16 * (i + 1) + .16, 0, .5 * (i + 1))
        # brick ramp with blue handrails, up from the S
        u0, u1 = b + .1, b + 7.0
        face(CONC, [fr.P(u0, 4.5, .25), fr.P(u1, 4.02, .25), fr.P(u1, 4.02, .62), fr.P(u0, 4.5, .62)], UP)
        face(BRED, [fr.P(u0, 3.6, .62), fr.P(u1, 3.6, .62), fr.P(u1, 4.05, .62), fr.P(u0, 4.55, .62)], fr.N)
        for i in range(6): post(fr, BLUE, u0 + (u1 - u0) * i / 5, 4.4 - .09 * i, 5.4 - .09 * i, .6, .05)
        c0, c1 = fr.P(u0, 5.42, .6), fr.P(u1, 4.95, .6)
        tube(BLUE, c0, c1, .035, n=5)
        rect(fr, "#26343c", a - .1, b + .1, 7.55, 8.2, .43)
        sign("JOBCENTRE", fr, (a + b) / 2, 7.72, .46, .32, "#f3f3ee", 2.6)
    # pale rendered house, brown roof
    for w in edges(R65):
        n = 2 if w.L > 8 else 2
        wall(w, PALE, 0, w.L, 3.4, 10.3, clear(w, [q for y in (5.4, 8.1) for q in grid(w, 0, w.L, n, 1.15, y, y + 1.35, nx=2, nz=2, sill=CONCL)]))
    quad_roof(TILE, [R65[0], R65[3], R65[2], R65[1]], 10.3, 3.2, over=.35, gable=PALE)
    if not G.far: box(REDV, -170.2, 742.5, 12.4, .9, 2.0, .6, 1.0)


# ---------------------------------------------------------------- garden wall, white rubble wall, flags
def yard():
    def run(key, cap, pts, y0, hts, t=.3, name="Wall"):
        for i in range(len(pts) - 1):
            w = W(pts[i], pts[i + 1]); h0, h1 = hts[i], hts[i + 1]
            q = [w.P(0, 0, 0)[::2], w.P(w.L, 0, 0)[::2], w.P(w.L, 0, -t)[::2], w.P(0, 0, -t)[::2]]
            solid("yard", name, y0, max(h0, h1), q)
            face(key, [w.P(0, y0), w.P(w.L, y0), w.P(w.L, h1), w.P(0, h0)], w.N)
            face(key, [w.P(0, y0, -t), w.P(w.L, y0, -t), w.P(w.L, h1, -t), w.P(0, h0, -t)], neg(w.N))
            face(cap, [w.P(0, h0, .05), w.P(w.L, h1, .05), w.P(w.L, h1, -t - .05), w.P(0, h0, -t - .05)], UP)
            for u, h, d in ((0, h0, neg(w.D)), (w.L, h1, w.D)):
                face(key, [w.P(u, y0, 0), w.P(u, y0, -t), w.P(u, h, -t), w.P(u, h, 0)], d)
    # buff garden wall S of the Jobcentre, 1.6 m behind the footway line, about 2 m high
    run(BBUFF, STONE, YARD["buff"], 3.0, YARD["buff_y"], name="Garden wall")
    run(WHITE, WHITE, YARD["white"], 3.0, YARD["white_y"], t=.45, name="White rubble wall")
    run("#3d6ea5", "#3d6ea5", YARD["blue"], 3.0, YARD["blue_y"], t=.25, name="Blue yard wall")
    if G.far: return
    for i in range(len(YARD["blue"]) - 1):
        w = W(YARD["blue"][i], YARD["blue"][i + 1])
        railing(w, "#5d6467", 0, w.L, YARD["blue_y"][i], .95, -.12, step=.5, rails=2)
    cols = ("#c2322c", "#2f6fc0", "#e8b52c")
    for i, (x, z, y) in enumerate(YARD["flags"]):         # plain feather flags, no lettering
        tube("#c9ccce", (x, y - .4, z), (x, y + 3.9, z), .03, .02, 5)
        d = (.56, .83)
        q = [(0, 1.2), (.55, 1.4), (.72, 2.6), (.6, 3.5), (.25, 3.95), (0, 3.9)]
        for s in (1, -1):
            face(cols[i % 3], [(x + d[0] * u, y + v, z + d[1] * u) for u, v in q], (-.83 * s, 0, .56 * s))


# ---------------------------------------------------------------- Pentagon Centre, the leaning concrete frame on The Brook
R0 = [(-396.7, 696.9), (-381.3, 672.0), (-376.2, 663.7), (-378.8, 662.0), (-377.4, 659.5), (-375.2, 656.2), (-372.8, 657.7), (-360.4, 636.8), (-359.7, 634.9), (-356.6, 634.1), (-338.4, 636.0), (-319.8, 626.6), (-314.5, 623.9), (-281.3, 613.6), (-257.9, 654.1), (-237.8, 689.0), (-232.8, 697.8), (-226.0, 708.8), (-224.4, 711.6), (-210.5, 740.2), (-216.0, 742.6), (-209.8, 752.9), (-193.7, 779.1), (-178.4, 796.6), (-147.9, 831.4), (-158.7, 841.2), (-171.6, 852.9), (-190.7, 831.7), (-205.9, 814.9), (-215.9, 804.2)]


def deckpair(w, u0, u1, oi, oo, back):
    """One car deck with its deep parapet and blue rail, the second deep slab, light railing on top."""
    L = u1 - u0
    face(CONC, [w.P(u0, 7.5, oi), w.P(u1, 7.5, oi), w.P(u1, 7.5, oo), w.P(u0, 7.5, oo)], neg(UP))
    face(CONC, [w.P(u0, 8.0, oi), w.P(u1, 8.0, oi), w.P(u1, 8.0, oo), w.P(u0, 8.0, oo)], UP)
    bx(w, CONC, u0, u1, 7.35, 9.25, oo - .22, oo); rect2(w, CONC, u0, u1, 7.35, 9.25, oo - .22)
    face("#55534e", [w.P(u0, 11.5, oi), w.P(u1, 11.5, oi), w.P(u1, 11.5, oo), w.P(u0, 11.5, oo)], neg(UP))
    face(ROOF, [w.P(u0, 12.3, oi), w.P(u1, 12.3, oi), w.P(u1, 12.3, oo), w.P(u0, 12.3, oo)], UP)
    bx(w, CONC, u0, u1, 11.35, 13.0, oo - .22, oo); rect2(w, CONC, u0, u1, 11.35, 13.0, oo - .22)
    if back is not None:
        rect(w, BDK, u0, u1, back, 12.3, oi); rect2(w, BDK, u0, u1, 6, 12.3, oi - .2)
        rect(w, "#2b2a29", u0, u1, 8.0, 11.5, oi + .03)
    for u, h in ((u0, neg(w.D)), (u1, w.D)):
        for y0, y1 in ((7.5, 8.0), (11.5, 12.3)):
            face(CONC, [w.P(u, y0, oi), w.P(u, y0, oo), w.P(u, y1, oo), w.P(u, y1, oi)], h)
    if not G.far:
        bar(w, BLUE, u0, u1, 9.65, oo - .1, .07)
        railing(w, STEEL, u0, u1, 13.0, 1.05, oo - .1, step=3.6)
        for i in range(int(L / 3.6) + 1): post(w, BLUE, u0 + min(L - .05, .05 + 3.6 * i), 9.25, 9.65, oo - .1)
        n = int(L / 7)
        for i in range(n):                                # strip lamps under the decks
            u = u0 + L * (i + .5) / n
            for y in (7.47, 11.47): face(LAMP, [w.P(u - .7, y, oi + 3), w.P(u + .7, y, oi + 3), w.P(u + .7, y, oi + 3.2), w.P(u - .7, y, oi + 3.2)], neg(UP))


def frame():
    g = "frame"
    e = W((-237.8, 689.0), (-281.3, 613.6))                # S to N, so its outside is The Brook
    L, OI, OO = e.L, -6.4, 4.05
    deckpair(e, 4.0, L, OI, OO, 1.0)
    block(e, CONC, 3.7, 4.02, 7.35, 13.0, OI - .2, OO)     # end wall: the decks stop here, short of the ramps (assumed)
    # pairs of slanting columns on splayed feet, in the strip between the slip lane and the kerb
    n = 11
    for i in range(n):
        c = 9.0 + (L - 17.0) * i / (n - 1) - {1: .6, 2: .3, 8: .3, 9: .6, 10: .4}.get(i, 0.0)   # wider gaps where cars turn in off The Brook
        out = {0: .25, 1: .25, 2: .12}.get(i, 0.0)           # the slip lane comes closest here: the feet stand a little further out
        for s in (-.95, .95):
            u = c + s
            for a, b, y0, y1, o0, o1 in ((.42, .42, 3.6, 7.4, 2.55 + out, 3.7), (.42, .42, 9.2, 11.4, 2.95, 3.65)):
                lean = (o1 - o0)
                f = [(o0 - .3, y0), (o0 + .34, y0), (o1 + .34, y1), (o1 - .5, y1)]
                for k, h in ((1, e.N), (3, neg(e.N))):
                    p, q = f[k], f[(k + 1) % 4]
                    face(CONC, [e.P(u - a, p[1], p[0]), e.P(u + a, p[1], p[0]), e.P(u + a, q[1], q[0]), e.P(u - a, q[1], q[0])], h)
                if not G.far:
                    for uu, h in ((u - a, neg(e.D)), (u + a, e.D)): face(CONC, [e.P(uu, y, o) for o, y in f], h)
        # foot, wider at the ground
        y0, y1 = -.6, 4.1
        for (u, h) in ((c - 1.0, neg(e.D)), (c + 1.0, e.D)):
            s = -1 if h == neg(e.D) else 1
            face(CONC, [e.P(c + s * 1.75, y0, 2.24 + out), e.P(c + s * 1.75, y0, 2.9 + out), e.P(c + s * 1.4, y1, 2.9 + out), e.P(c + s * 1.4, y1, 2.24 + out)], h)
        for o, h in ((2.9 + out, e.N), (2.24 + out, neg(e.N))): face(CONC, [e.P(c - 1.75, y0, o), e.P(c + 1.75, y0, o), e.P(c + 1.4, y1, o), e.P(c - 1.4, y1, o)], h)
        face(CONC, [e.P(c - 1.4, y1, 2.24 + out), e.P(c + 1.4, y1, 2.24 + out), e.P(c + 1.4, y1, 2.9 + out), e.P(c - 1.4, y1, 2.9 + out)], UP)
        solid(g, "Frame foot %d" % i, 0.0, 7.4, [e.P(c + a, 0, o)[::2] for a, o in ((-1.5, 2.24 + out), (1.5, 2.24 + out), (1.5, 2.9 + out), (-1.5, 2.9 + out))])
    for a, b, h in ((10, 21, 16.4), (34, 43, 17.0), (62, 74, 16.2)):   # brick boxes set back on the roof
        block(e, BDK, a, b, 12.3, h, -6.3, -1.6)
        bx(e, CONC, a - .1, b + .1, h, h + .2, -6.4, -1.5)
    # beyond the ramps: the same decks stand further in, behind the lanes that run through here
    f = W((-210.5, 740.2), (-224.4, 711.6))
    deckpair(f, 19.0, f.L - 1.5, -12.5, -6.6, 3.0)
    for i in range(2):
        u = 21.0 + 7.6 * i
        block(f, CONC, u - .4, u + .4, 3.2, 7.5, -7.6, -6.8); block(f, CONC, u - .4, u + .4, 9.2, 11.5, -7.4, -6.7)
    solid(g, "Inner deck", 3.0, 7.5, [f.P(a, 0, o)[::2] for a, o in ((19, -12.6), (f.L - 1.5, -12.6), (f.L - 1.5, -12.4), (19, -12.4))])
    # the ramp bridge's one massive ribbed concrete pier on the W pavement, wider at the foot, a step up to the higher ramp
    r = W((-226.0, 708.8), (-237.8, 689.0))
    m, hw, o, ho = r.L - 15.6, 5.25, 2.45, .75
    block(r, CONC, m - hw - .4, m + hw + .4, 2.0, 5.2, o - ho * 1.3, o + ho * 1.3)
    for a, b, top in ((m - hw, m, 12.8), (m, m + hw, 14.55)):
        block(r, CONC, a, b, 5.2, top, o - ho, o + ho)
        if not G.far:
            for i in range(9):
                q = a + .22 + i * (b - a - .44) / 8
                bx(r, CONCL, q - .1, q + .1, 5.2, top, o + ho, o + ho + .12, top=False, bottom=False)
    solid(g, "Ramp pier", 1.0, 12.8, [r.P(m + a, 0, o + b)[::2] for a, b in ((-hw - .4, -.95), (hw + .4, -.95), (hw + .4, .95), (-hw - .4, .95))])


# ---------------------------------------------------------------- the multi-storey car park
def deckwall(w, u0, u1, floors, y0, base, OO=1.25, bars=True, lamps=True, rail=False, bay=6.0, door=None):
    """Open decks on the face of the block: base wall, solid parapets, columns, dark depth behind."""
    rect(w, "#26272a", u0, u1, base, floors[-1] + .2, .16)
    top = floors[-1] + .2
    if door is None or G.far:
        bx(w, BRED, u0, u1, y0, base, 0, OO)
    else:                                                  # brick ground storey with one door in a recess
        g0 = SITE_Y(*w.P(door, 0, OO + .3)[::2])
        bx(w, BRED, u0, door - .75, y0, base, 0, OO); bx(w, BRED, door + .75, u1, y0, base, 0, OO)
        bx(w, BRED, door - .75, door + .75, g0 + 2.15, base, 0, OO)
        rect(w, "#3a4a5c", door - .75, door + .75, y0, g0 + 2.15, OO - .55)
        rect(w, "#22303c", door - .03, door + .03, g0, g0 + 2.1, OO - .53)
    # the inner side: seen from under the Pentagon Centre
    rect2(w, BRED, u0, u1, y0, base, .1); rect2(w, CONC, u0, u1, base, top, .1)
    if not G.far:
        for y, f in zip([base + .1] + [y + 1.0 for y in floors[:-1]], floors): rect2(w, "#26272a", u0 + .4, u1 - .4, y, f - .35, .07)
    n = max(1, round((u1 - u0) / bay)); p = (u1 - u0) / n
    for y in floors:
        # solid parapet with a sloped face: widest at the deck, leaning in to the top
        face(CONCL, [w.P(u0, y - .35, OO), w.P(u1, y - .35, OO), w.P(u1, y - .05, OO), w.P(u0, y - .05, OO)], w.N)
        face(CONCL, [w.P(u0, y - .05, OO), w.P(u1, y - .05, OO), w.P(u1, y + 1.0, OO - .3), w.P(u0, y + 1.0, OO - .3)], w.N)
        face(CONCL, [w.P(u0, y + 1.0, OO - .3), w.P(u1, y + 1.0, OO - .3), w.P(u1, y + 1.0, OO - .45), w.P(u0, y + 1.0, OO - .45)], UP)
        for u, h in ((u0, neg(w.D)), (u1, w.D)):
            face(CONCL, [w.P(u, y - .35, 0), w.P(u, y - .35, OO), w.P(u, y - .05, OO), w.P(u, y + 1.0, OO - .3), w.P(u, y + 1.0, 0)], h)
        face("#6f6e6a", [w.P(u0, y - .35, .16), w.P(u1, y - .35, .16), w.P(u1, y - .35, OO - .2), w.P(u0, y - .35, OO - .2)], neg(UP))
        if not G.far: face(CONC, [w.P(u0, y + .02, .16), w.P(u1, y + .02, .16), w.P(u1, y + .02, OO - .2), w.P(u0, y + .02, OO - .2)], UP)
    rect2(w, CONCL, u0, u1, floors[-1], floors[-1] + 1.0, OO - .45)
    for i in range(n + 1):
        u = min(max(u0 + p * i, u0 + .22), u1 - .22)
        bx(w, CONCL, u - .22, u + .22, base, floors[-1], min(.4, OO - .4), OO - .12, top=False, bottom=False, ends=not G.far)
    ys = [base] + [y + 1.0 for y in floors[:-1]]
    for y, f in zip(ys, floors):
        if f - .35 - y < .3: continue
        if bars and not G.far:
            m = int((u1 - u0) / 1.2)
            for i in range(m):
                u = u0 + (u1 - u0) * (i + .5) / m
                rect(w, "#2f3133", u - .05, u + .05, y, f - .35, OO - .34)
        if lamps and not G.far:
            for i in range(0, n, 2):
                u = u0 + p * (i + .5)
                face(LAMP, [w.P(u - .6, f - .37, .4), w.P(u + .6, f - .37, .4), w.P(u + .6, f - .37, .55), w.P(u - .6, f - .37, .55)], neg(UP))
    if rail: railing(w, BLUE, u0, u1, floors[-1] + 1.0, .75, OO - .36, step=3.0)
    q = [w.P(u, 0, o)[::2] for u, o in ((u0, 0), (u1, 0), (u1, OO), (u0, OO))]
    solid("carpark", "Car park front", y0, floors[-1] + 1.0, q)


def carpark():
    F5 = [6.9, 9.45, 12.0, 14.55, 17.1]
    F6 = [6.55 + 2.4 * i for i in range(6)]              # brick ground storey, six parapets, five rows of openings between them
    B6 = 6.2
    ed = {w.a: w for w in edges(R0)}
    # edges() turns the ring so the outside is on the W side; walk the car park's own edges by their two ends
    def wl(a, b):
        for w in ed.values():
            if {w.a, w.b} == {a, b}: return w
        raise KeyError((a, b))
    w = wl((-224.4, 711.6), (-210.5, 740.2)); a = 0 if w.a == (-210.5, 740.2) else w.L - 11.0
    deckwall(w, a, a + 11.0, F5, 3.2, 6.55, OO=.6)
    w = wl((-210.5, 740.2), (-216.0, 742.6)); deckwall(w, 0, w.L, F5, 3.2, 6.55)
    w = wl((-216.0, 742.6), (-209.8, 752.9)); deckwall(w, 0, w.L, F5, 3.2, 6.55)
    w = wl((-209.8, 752.9), (-193.7, 779.1)); deckwall(w, 0, w.L, F5, 3.2, 6.55)
    w = wl((-193.7, 779.1), (-178.4, 796.6)); deckwall(w, 0, w.L, F5, 3.2, 6.55)
    s = wl((-178.4, 796.6), (-147.9, 831.4)); far_end = s.a == (-147.9, 831.4)
    a, b = (5.2, s.L) if far_end else (0, s.L - 5.2)
    deckwall(s, a, b, F6, 3.2, B6, bars=True, rail=True, door=b - 4 if not far_end else a + 4)
    # S end, rear and the side to Solomons Road: not seen, the same decks kept plain
    e1 = wl((-147.9, 831.4), (-158.7, 841.2)); e2 = wl((-158.7, 841.2), (-171.6, 852.9))
    deckwall(e1, 0 if e1.b == (-147.9, 831.4) else 5.0, e1.L - (5.0 if e1.b == (-147.9, 831.4) else 0), F6, 3.2, B6, lamps=False)
    deckwall(e2, 0, e2.L, F6, 3.2, B6, lamps=False)
    for p, q in (((-171.6, 852.9), (-190.7, 831.7)), ((-190.7, 831.7), (-205.9, 814.9)), ((-205.9, 814.9), (-215.9, 804.2))):
        w = wl(p, q); deckwall(w, 0, w.L, F6, 3.2, B6, OO=.6, lamps=False)
    # the S part stands one and a half metres higher than the N part: its own roof deck and the step between them (heights guessed)
    sr = [(-178.4, 796.6), (-147.9, 831.4), (-158.7, 841.2), (-171.6, 852.9), (-190.7, 831.7), (-205.9, 814.9), (-215.9, 804.2)]
    flat(ROOF, sr, F6[-1])
    st = W((-215.9, 804.2), (-178.4, 796.6))
    if st.n[1] > 0: st = W(st.b, st.a)
    rect(st, CONCL, 0, st.L, 16.5, F6[-1] + 1.0); rect2(st, CONCL, 0, st.L, F6[-1], F6[-1] + 1.0, -.15)
    face(CONCL, [st.P(0, F6[-1] + 1.0, 0), st.P(st.L, F6[-1] + 1.0, 0), st.P(st.L, F6[-1] + 1.0, -.15), st.P(0, F6[-1] + 1.0, -.15)], UP)
    slip()
    # stair tower at the S end, red brick with a rounded corner
    d, n = s.d if not far_end else (-s.d[0], -s.d[1]), s.n
    C = (-147.9, 831.4)
    pt = lambda u, o: (C[0] - d[0] * u + n[0] * o, C[1] - d[1] * u + n[1] * o)
    R, X, Oo, TW = 1.9, 1.6, 1.7, 22.2
    arc = [pt(-X + R - R * math.cos(t), Oo - R + R * math.sin(t)) for t in [math.pi / 2 * k / (6 if not G.far else 2) for k in range(7 if not G.far else 3)]]
    ring = [pt(-X, -5.0)] + arc + [pt(5.3, Oo), pt(5.3, -5.0)]
    prism(BRED, ring, 3.2, TW, roof=ROOF)
    parapet(CONCL, ring, TW, .22)
    solid("carpark", "Stair tower", 3.2, TW, ring)
    if not G.far:
        t = W(pt(5.3, Oo), pt(.3, Oo)) if W(pt(5.3, Oo), pt(.3, Oo)).n[0] * n[0] + W(pt(5.3, Oo), pt(.3, Oo)).n[1] * n[1] > 0 else W(pt(.3, Oo), pt(5.3, Oo))
        rect(t, "#3a4a5c", 1.9, 3.0, 4.0, 6.1, .03)
        bx(t, CONC, 1.7, 3.2, 3.3, 4.0, 0, .5)
        e = W(ring[1], ring[0]) if W(ring[1], ring[0]).n[0] * d[0] + W(ring[1], ring[0]).n[1] * d[1] > 0 else W(ring[0], ring[1])
        for u in (e.L * .3, e.L * .6): tube(BRED, e.P(u, 3.2, 0), e.P(u, TW, 0), .42, n=8)
    # the Pentagon Centre's end wall across the head of Solomons Road: dark green glazing under a dark sign strip
    w = W((-233.8, 819.4), (-215.9, 804.2))
    bx(w, "#1c3a2c", .5, w.L - .5, 3.3, 10.4, 0, .44); bx(w, "#17191b", .5, w.L - .5, 10.4, 11.5, 0, .5)
    rect2(w, BRED, 0, w.L, 3.3, 11.5, .0)
    n = 10 if not G.far else 1; p = (w.L - 1.6) / n
    for i in range(n):
        for y0, y1 in ((3.7, 6.7), (7.0, 10.2)): rect(w, GLASS, .8 + p * i + .08, .8 + p * (i + 1) - .08, y0, y1, .47, lit(.6))
    # blue sign panels at ground level on the Solomons Road side, no lettering
    w = wl((-190.7, 831.7), (-205.9, 814.9))
    for i in range(5): rect(w, "#2f5f9e", 2.0 + i * 4.2, 3.4 + i * 4.2, 4.3, 5.7, .63)


def slip():
    """The tarmac slip road that climbs N beside the car park, behind its rising brick wall. Seen; not mapped, so its width (4.3 m),
    slope and the opening at the top are assumed. It can be driven."""
    A, B, C = (-178.4, 796.6), (-193.7, 779.1), (-209.8, 752.9)
    n = lambda p, q: (lambda d, L: (-d[1] / L, d[0] / L))((q[0] - p[0], q[1] - p[1]), math.dist(p, q))
    n1, n2 = n(A, B), n(B, C)
    if n1[0] < 0: n1, n2 = (-n1[0], -n1[1]), (-n2[0], -n2[1])
    k = 1 + n1[0] * n2[0] + n1[1] * n2[1]
    nb = ((n1[0] + n2[0]) / k * 1.0, (n1[1] + n2[1]) / k * 1.0)
    A, C = mix(A, B, .05), mix(C, B, .06)
    at = lambda p, m, o: (p[0] + m[0] * o, p[1] + m[1] * o)
    L1, L2 = math.dist(A, B), math.dist(B, C)
    pts = []
    for i in range(5): pts.append((mix(A, B, i / 4), tuple(n1[j] + (nb[j] - n1[j]) * (i / 4) ** 4 for j in (0, 1)), L1 * i / 4))
    for i in range(1, 6): pts.append((mix(B, C, i / 5), tuple(n2[j] + (nb[j] - n2[j]) * (1 - i / 5) ** 4 for j in (0, 1)), L1 + L2 * i / 5))
    g0 = SITE_Y(*at(A, n1, 3.5))
    Y = lambda s: g0 - .02 + (6.95 - g0) * s / (L1 + L2)
    I, O, T = 1.3, 5.6, 5.9
    for i in range(len(pts) - 1):
        (p, m, s), (q, l, t) = pts[i], pts[i + 1]
        y0, y1 = Y(s), Y(t)
        v = lambda c, h, o, y: (at(c, h, o)[0], y, at(c, h, o)[1])
        face("#3b3c3e", [v(p, m, I, y0), v(q, l, I, y1), v(q, l, O, y1), v(p, m, O, y0)], UP)
        FLOOR.setdefault("carpark", [])
        if not G.far:
            a, b, c, d = v(p, m, I - 1.3, y0), v(q, l, I - 1.3, y1), v(q, l, T, y1), v(p, m, T, y0)
            FLOOR["carpark"] += [a, b, c, a, c, d]
        w0, w1 = y0 + .65, y1 + .65
        face(BRED, [v(p, m, T, 3.0), v(q, l, T, 3.0), v(q, l, T, w1), v(p, m, T, w0)], (m[0], 0, m[1]))
        face(BRED, [v(p, m, O, y0), v(q, l, O, y1), v(q, l, O, w1), v(p, m, O, w0)], (-m[0], 0, -m[1]))
        face(CONCL, [v(p, m, O - .05, w0), v(q, l, O - .05, w1), v(q, l, T + .05, w1), v(p, m, T + .05, w0)], UP)
        solid("carpark", "Slip road wall", 3.0, max(w0, w1), [at(p, m, O), at(q, l, O), at(q, l, T), at(p, m, T)])
    p, m, s = pts[0]; w = W(at(p, m, O), at(p, m, T))     # wall end at the foot, end wall at the top
    face(BRED, [w.P(0, 3.0), w.P(w.L, 3.0), w.P(w.L, Y(0) + .65), w.P(0, Y(0) + .65)], (A[0] - B[0], 0, A[1] - B[1]))
    p, m, s = pts[-1]; h = (C[0] - B[0], 0, C[1] - B[1])
    w = W(at(p, m, 0), at(p, m, T))
    if w.N[0] * h[0] + w.N[2] * h[2] < 0: w = W(w.b, w.a)
    rect(w, BRED, 0, w.L, 3.0, 7.95); rect2(w, BRED, 0, w.L, 6.9, 7.95, -.3)
    face(CONCL, [w.P(0, 7.95, 0), w.P(w.L, 7.95, 0), w.P(w.L, 7.95, -.3), w.P(0, 7.95, -.3)], UP)
    solid("carpark", "Slip road end", 3.0, 7.95, [w.P(0, 0, 0)[::2], w.P(w.L, 0, 0)[::2], w.P(w.L, 0, -.3)[::2], w.P(0, 0, -.3)[::2]])
    w = W(B, C)                                            # dark entrance to the first deck at the top
    if w.n[0] * n2[0] + w.n[1] * n2[1] < 0: w = W(C, B)
    u = (w.L - 5.4, w.L - .4) if w.b == C else (.4, 5.4)
    rect(w, "#1b1c1e", u[0], u[1], 6.7, 9.05, 1.28)


# ---------------------------------------------------------------- the Pentagon Centre's two inner blocks (506, 433)
def ring_of(i):
    p = json.load(open(os.path.join(HERE, "../../data/tiles/t_-1_0.json"), encoding="utf-8"))[i]["p"]
    return [(p[j] / 10, p[j + 1] / 10) for j in range(0, len(p) - 2, 2)]


def thin(r, e):
    """The ring without points that lie closer than e to the line through their neighbours."""
    def dp(a):
        if len(a) < 3: return a
        w = W(a[0], a[-1]) if math.dist(a[0], a[-1]) > .01 else None
        d = [abs((q[0] - a[0][0]) * w.n[0] + (q[1] - a[0][1]) * w.n[1]) if w else math.dist(q, a[0]) for q in a[1:-1]]
        m = max(range(len(d)), key=d.__getitem__)
        return [a[0], a[-1]] if d[m] < e else dp(a[:m + 2])[:-1] + dp(a[m + 1:])
    r = [tuple(q) for q in r]
    k = max(range(len(r)), key=lambda i: math.dist(r[i], r[0]))
    return dp(r[:k + 1])[:-1] + dp(r[k:] + r[:1])[:-1]


def inner():
    """Seen only as red-brown brick boxes over the decks: plain brick on the mapped outlines, at the heights in the map data.
    Up to 7.4 m the service lanes that run through them are left open, as the game's own builder does: those outlines come from
    lm_sv_chatham_brook_inner.json (tools/lm_sv_chatham_brook_cut.gd)."""
    cut = json.load(open(os.path.join(HERE, "lm_sv_chatham_brook_inner.json")))
    e = .3 if not G.far else 1.0
    for i, top in ((506, 19.5), (433, 21.8), (434, 21.0), (430, 21.0), (431, 21.0)):
        for r in cut[str(i)]:
            q = thin(r, .2)
            solid("inner", "Inner block %d" % i, 1.0, 7.4, q)
            for w in edges(thin(r, e)): rect(w, BDK, 0, w.L, 1.0, 7.4)
        r = thin(ring_of(i), e)
        solid("inner", "Inner block %d, upper part" % i, 7.4, top, thin(ring_of(i), .2))
        flat("#33302e", r, 7.4, False); flat(ROOF, r, top - .6)
        for w in edges(r):
            rect(w, BDK, 0, w.L, 7.4, top); rect2(w, BDK, 0, w.L, top - .6, top, -.02)
            if w.L > 1.5: rect(w, CONC, 0, w.L, 7.4, 8.0, .08)
            if G.far: continue
            if w.L > 4: rect(w, CONC, 0, w.L, 12.3, 12.7, .06)
            if w.L > .5: bx(w, CONC, 0, w.L, top - .15, top + .15, -.3, .1, ends=False, bottom=False)


# ---------------------------------------------------------------- retail shed (26)
R26 = [(-128.4, 854.7), (-148.2, 868.1), (-147.8, 868.7), (-123.5, 904.0), (-115.5, 898.6), (-103.7, 890.6)]


def shed():
    solid("shed", "Retail shed", 3.3, 11.6, R26)
    G0, PL, B, T = 3.3, 4.75, 6.9, 11.6
    for w in edges(R26):
        if w.L < 2: rect(w, CLAD, 0, w.L, G0, T); continue
        rect(w, "#4a4b4d", 0, w.L, G0, PL, .05); rect(w, BBUFF, 0, w.L, PL, B)
        face("#5a5b5d", [w.P(0, PL, 0), w.P(w.L, PL, 0), w.P(w.L, PL, .05), w.P(0, PL, .05)], UP)
        rect(w, CLAD, 0, w.L, B, T, .06)
        bx(w, "#2f3835", 0, w.L, B - .06, B + .1, 0, .14, ends=False)
        bx(w, "#2f3835", -.1, w.L + .1, T - .25, T + .12, -.3, .22)
        if not G.far:
            for i in range(1, 9): bx(w, "#4b5853", 0, w.L, B + i * .52, B + i * .52 + .07, .06, .1, ends=False, bottom=False)
        n = max(1, round(w.L / 10.9)); p = w.L / n
        brook = w.L > 40 and w.n[0] > 0
        south = w.a == (-103.7, 890.6)                    # u runs S to N along The Brook when it starts at the S corner
        if w.L > 9:
            for i in range(n):                            # big panels of pale upright ribbed metal
                a, b = p * i + p * .22, p * i + p * .78
                if brook and i not in (0, n - 1): continue
                rect(w, CLADL, a, b, B + .35, T - .6, .13)
                if not G.far:
                    m = int((b - a) / .45)
                    for k in range(m + 1): bx(w, CLADL, a + (b - a) * k / m - .06, a + (b - a) * k / m + .06, B + .35, T - .6, .13, .18, top=False, bottom=False)
            for i in range(n + 1):                        # buff brick piers
                u = min(max(p * i, .35), w.L - .35)
                bx(w, BBUFF, u - .35, u + .35, PL, B, 0, .16, bottom=False)
        if brook:
            c = w.L / 2
            block(w, "#dd8a52", c - 7.2, c + 7.2, 7.5, 10.9, .1, .3)
            sign("MOTOR SPARES", w, c, 8.55, .33, 1.05, "#f6f3ea", 12.0)
            u = c + (8.4 if south else -8.4)
            rect(w, "#c9cdcc", u - .5, u + .5, 4.1, 6.2, .09)
        elif w.L > 40:                                    # car park side: not seen, a plain glazed entrance
            rect(w, P + "shop", w.L / 2 - 2.2, w.L / 2 + 2.2, 4.3, 6.7, .08, (.6, .55, .45))
            if not G.far:
                for k in range(4): bx(w, "#d8dad9", w.L / 2 - 2.2 + 4.4 * k / 3 - .05, w.L / 2 - 2.2 + 4.4 * k / 3 + .05, 4.3, 6.7, .08, .16, top=False, bottom=False)
            block(w, "#dd7424", w.L / 2 - 3, w.L / 2 + 3, 7.1, 8.3, .18, .3)
            sign("MOTOR SPARES", w, w.L / 2, 7.4, .33, .5, "#f6f3ea", 5.0)
    flat("#7d8180", R26, T)


# ---------------------------------------------------------------- Old Brook Pumping Station (56)
R56 = [(-178.3, 868.8), (-173.6, 865.2), (-174.9, 863.5), (-171.7, 861.1), (-173.3, 859.1), (-165.9, 853.4), (-164.5, 855.3), (-162.0, 853.3), (-153.7, 864.1), (-158.0, 867.3), (-159.2, 865.7), (-162.1, 868.0), (-160.9, 869.6), (-165.0, 872.7), (-166.6, 870.7), (-167.8, 871.6), (-169.2, 869.8), (-172.2, 872.1), (-173.5, 870.4), (-175.7, 872.1)]


def pumping():
    o, V = (-162.0, 853.3), (.6094, .7929)
    U = (-V[1], V[0])                                     # u runs WSW to the road fork, v SSE
    q = lambda u, v: (o[0] + U[0] * u + V[0] * v, o[1] + U[1] * u + V[1] * v)
    r = lambda u0, u1, v0, v1: [q(u0, v0), q(u1, v0), q(u1, v1), q(u0, v1)]
    solid("pumping", "Old Brook Pumping Station", 3.2, 9.4, R56)
    EV, RI = 8.2, 3.0
    for ring, y in ((r(3.2, 12.45, -2.3, .3), 7.2), (r(0, 5.4, 11.2, 13.5), 7.0), (r(14.2, 19.5, 5.8, 8.7), 7.0)):
        prism(STOCK, ring, 3.2, y, roof=ROOF); parapet(STONE, ring, y, .16)
    for v0, v1 in ((.2, 5.8), (5.8, 11.3)):               # two parallel gabled ranges, ridges along u
        ring = r(0, 15.8, v0, v1)
        for w in edges(ring):
            end = abs(w.n[0] * U[0] + w.n[1] * U[1]) > .7
            wall(w, STOCK, 0, w.L, 3.2, EV)
            bx(w, STONE, 0, w.L, 4.3, 4.45, 0, .06, ends=False)
            if end:
                m = w.L / 2
                face(STOCK, [w.P(0, EV), w.P(w.L, EV), w.P(m, EV + RI)], w.N)
                for a, b in ((0, m), (w.L, m)):           # pale stone coping up the gable
                    face(STONE, [w.P(a, EV - .05, .07), w.P(a, EV + .28, .07), w.P(b, EV + RI + .33, .07), w.P(b, EV + RI, .07)], w.N)
                    face(STONE, [w.P(a, EV + .28, .07), w.P(a, EV + .28, -.3), w.P(b, EV + RI + .33, -.3), w.P(b, EV + RI + .33, .07)], UP)
                if w.n[0] * U[0] + w.n[1] * U[1] > 0:     # small round opening near the top of the W gables
                    n = 12 if not G.far else 6
                    for key, R, z in ((STONE, .62, .03), (DARK, .42, .05)):
                        face(key, [w.P(m + R * math.cos(math.tau * i / n), EV + 1.35 + R * math.sin(math.tau * i / n), z) for i in range(n)], w.N)
        quad_roof(SLATE, [q(.1, v0), q(15.7, v0), q(15.7, v1), q(.1, v1)], EV, RI, over=.06)
    if not G.far:                                          # rooflights on the E half
        for v, sg in ((1.6, -1), (4.4, 1)):
            for i in range(3):
                a, b = 1.5 + i * 2.0, 2.7 + i * 2.0
                h = lambda x: EV - .05 + (RI + .05) * (1 - abs(x - 3.0) / 2.86) + .06
                face(GLASS, [q(a, v - .5)[:1] + (h(v - .5),) + q(a, v - .5)[1:], q(b, v - .5)[:1] + (h(v - .5),) + q(b, v - .5)[1:],
                             q(b, v + .5)[:1] + (h(v + .5),) + q(b, v + .5)[1:], q(a, v + .5)[:1] + (h(v + .5),) + q(a, v + .5)[1:]], UP)
        n = min(edges(r(3.2, 12.45, -2.3, .3)), key=lambda w: w.n[0] * V[0] + w.n[1] * V[1])
        ar = op(n.L / 2, 2.6, 4.6, 6.8, "door", arch=1.0, col=STOCK, frame="#a89668", dep=.12)      # round-headed blind arch, N flank
        h = _arc_(ar); fill_arch(n, h, ar)
    # low slate-roofed entrance lean-to at the W end, green door
    ring = r(15.8, 22.35, 2.4, 6.6)
    for w in edges(ring):
        west = w.n[0] * U[0] + w.n[1] * U[1] > .7
        ops = [op(1.2, .7, 5.2, 6.2, nx=1, nz=2, frame="#3a3c3a", lit=.2), op(2.9, 1.05, 4.2, 6.3, "door", col="#1f4a33", frame="#cfc6ad")] if west else ()
        wall(w, STOCK, 0, w.L, 3.2, 6.7, ops)
    a, b, c, d = q(22.55, 2.2), q(22.55, 6.8), q(15.8, 6.8), q(15.8, 2.2)
    face(SLATE, [(a[0], 6.7, a[1]), (b[0], 6.7, b[1]), (c[0], 8.1, c[1]), (d[0], 8.1, d[1])], UP)
    for m, n_ in ((q(22.35, 2.4), q(15.8, 2.4)), (q(22.35, 6.6), q(15.8, 6.6))):
        for sg in (1, -1): face(STOCK, [(m[0], 6.7, m[1]), (n_[0], 6.7, n_[1]), (n_[0], 8.05, n_[1])], (V[0] * sg, 0, V[1] * sg))
    # square stub tower on the S side and the tall chimney
    t = r(9.1, 14.2, 10.2, 13.6); prism(STOCK, t, 3.2, 10.9, roof=ROOF); parapet(STONE, t, 10.9, .3, o=.14)
    c = q(7.6, 5.8); g = math.atan2(V[1], V[0])
    box(STOCK, c[0], c[1], 9.0, 1.2, 6.6, 1.2, g); box(STONE, c[0], c[1], 15.4, 1.5, .25, 1.5, g)
    if not G.far:
        for i in (-.28, .28): tube(TILE, (c[0] + V[0] * i, 15.6, c[1] + V[1] * i), (c[0] + V[0] * i, 16.2, c[1] + V[1] * i), .16, .13, 6)


    # black railings round the grass in the road fork; the S yard behind an old brick wall with a black gate
    rail = [(-177.6, 858.3), (-182.9, 863.25), (-178.4, 868.7)]      # (both kept off the line the walkers take)
    for a, b in zip(rail, rail[1:]):
        w = W(a, b); n = max(1, round(w.L / 3))
        solid("pumping", "Railings", 3.4, 5.5, [w.P(0, 0, .04)[::2], w.P(w.L, 0, .04)[::2], w.P(w.L, 0, -.04)[::2], w.P(0, 0, -.04)[::2]])
        if G.far: continue
        for i in range(n):
            y = SITE_Y(*w.P(w.L * (i + .5) / n, 0)[::2])
            u0, u1 = w.L * i / n, w.L * (i + 1) / n
            for h in (.2, 1.15): bar(w, DARK, u0, u1, y + h, 0, .05)
            for j in range(10):
                v = u0 + (u1 - u0) * j / 10
                for s in (1, -1): face(DARK, [w.P(v - .015, y - .1), w.P(v + .015, y - .1), w.P(v + .015, y + 1.3), w.P(v - .015, y + 1.3)], w.N if s > 0 else neg(w.N))
    yard_ = [(-171.9, 873.7), (-165.15, 880.05), (-160.9, 870.4)]
    for k, (a, b) in enumerate(zip(yard_, yard_[1:])):
        w = W(a, b); y = SITE_Y(*w.P(w.L / 2, 0)[::2])
        for u0, u1 in (((0, 3.0), (6.0, w.L)) if k == 0 else ((0, w.L),)):
            block(w, STOCK, u0, u1, 3.0, y + 2.5, -.17, .17); bx(w, STONE, u0 - .03, u1 + .03, y + 2.5, y + 2.6, -.22, .22)
        solid("pumping", "Yard wall", 3.0, y + 2.6, [w.P(0, 0, .17)[::2], w.P(w.L, 0, .17)[::2], w.P(w.L, 0, -.17)[::2], w.P(0, 0, -.17)[::2]])
        if k == 0:
            for h in (.15, 1.2, 2.2): bar(w, DARK, 3.0, 6.0, y + h, 0, .06)
            for j in range(16 if not G.far else 6):
                v = 3.0 + 3.0 * (j + .5) / (16 if not G.far else 6)
                for s in (w.N, neg(w.N)): face(DARK, [w.P(v - .02, y), w.P(v + .02, y), w.P(v + .02, y + 2.3), w.P(v - .02, y + 2.3)], s)


def _arc_(q): return K._arc(q)


def fill_arch(w, head, q):
    """A shallow blind arch laid on the wall: pale brick ring with a darker panel."""
    a, b, y0 = q["u0"], q["u1"], q["y0"]
    face("#8f7c50", [w.P(a, y0, .02), w.P(b, y0, .02)] + [w.P(u, y, .02) for u, y in head[::-1]], w.N)
    for i in range(len(head) - 1):
        p, s = head[i], head[i + 1]
        m = (a + b) / 2; yc = y0 + (head[0][1] - y0)
        o = lambda e: (m + (e[0] - m) * 1.18, yc + (e[1] - yc) * 1.18 + .02)
        face(STONE, [w.P(*p, .05), w.P(*s, .05), w.P(*o(s), .05), w.P(*o(p), .05)], w.N)


# ---------------------------------------------------------------- the building site N of the Pentagon Centre
def site():
    pts = [(-332.2, 582.1), (-323.5, 577.8), (-319.0, 576.7), (-314.4, 577.9), (-309.0, 577.4), (-288.6, 607.2)]
    pts = offset(pts + [(-340, 620)], -1.2)
    pts = orient(pts)
    cols = ("#22304a", "#22304a", "#c9b48a", "#2f7f8c", "#22304a", "#d08a36")
    k = 0
    for i in range(len(pts)):
        a, b = pts[i], pts[(i + 1) % len(pts)]
        if min(a[0], b[0]) < -336 or a[0] < -333 and b[0] < -333: continue
        w = W(a, b)
        n = max(1, round(w.L / 2.44))
        for j in range(n):
            y = SITE_Y(*w.P(w.L * (j + .5) / n, 0)[::2])
            u0, u1 = w.L * j / n, w.L * (j + 1) / n
            rect(w, cols[(k + j) // 3 % 6], u0, u1, y - .5, y + 2.4); rect2(w, "#8c7654", u0, u1, y - .5, y + 2.4, -.05)
            face("#8c7654", [w.P(u0, y + 2.4, 0), w.P(u1, y + 2.4, 0), w.P(u1, y + 2.4, -.05), w.P(u0, y + 2.4, -.05)], UP)
        k += n
        y = SITE_Y(*w.P(w.L / 2, 0)[::2])
        solid("site", "Hoarding", y - 1.5, y + 2.4, [w.P(u, 0, o)[::2] for u, o in ((0, 0), (w.L, 0), (w.L, -.08), (0, -.08))])
    # the new concrete frame in scaffold, seen behind the hoarding (Oct 2026): four floors and its place are assumed
    d, m = (.565, .825), (-.825, .565)
    p = lambda u, v: (-309.6 + d[0] * u + m[0] * v, 578.7 + d[1] * u + m[1] * v)
    rq = lambda u0, u1, v0, v1: [p(u0, v0), p(u1, v0), p(u1, v1), p(u0, v1)]
    fr = rq(1, 20.5, 4.5, 15.5); y0 = SITE_Y(*p(11, 10)); FH = 3.3
    solid("site", "New frame", y0 - 1, y0 + 4 * FH, rq(0, 21.5, 3.5, 16.5))
    for i in range(1, 5):
        for w in edges(fr): rect(w, CONCL, 0, w.L, y0 + i * FH - .3, y0 + i * FH)
        flat(CONCL, fr, y0 + i * FH); flat(CONC, fr, y0 + i * FH - .3, False)
    for u in (1.3, 7.6, 13.9, 20.2):
        for v in (4.8, 10, 15.2):
            c = p(u, v); tube(CONC, (c[0], y0 - .4, c[1]), (c[0], y0 + 4 * FH, c[1]), .28, n=4)
    for w in edges(rq(0, 21.5, 3.5, 16.5)):
        if not G.far:
            for i in range(int(w.L / 2.4) + 1): tube(STEEL, w.P(2.4 * i, y0 - .3), w.P(2.4 * i, y0 + 4 * FH + 1.1), .035, n=3)
            for i in range(1, 9): bar(w, STEEL, 0, w.L, y0 + i * 1.75, 0, .07)
        for i in range(1, 4): rect(w, "#8c7654", 0, w.L, y0 + i * FH - .5, y0 + i * FH - .3, -.1); rect2(w, "#8c7654", 0, w.L, y0 + i * FH - .5, y0 + i * FH - .3, -.12)
    # tower crane: seen from two sides, its exact place is assumed (middle of the mapped site)
    x, z, H = -326.0, 606.0, 46.0
    y = SITE_Y(x, z)
    Y = "#e4e4df"
    box(CONC, x, z, y - .5, 5, 1.1, 5)
    s = .85
    c = [(-s, -s), (s, -s), (s, s), (-s, s)]
    if G.far:
        box(Y, x, z, y, 1.0, H, 1.0)
        tube(Y, (x, y + H + .6, z), (x + 34, y + H + 1.0, z - 20), .5, .3, 4); tube(Y, (x, y + H + .6, z), (x - 11, y + H + .6, z + 6.5), .5, n=4)
    else:
        for a, b in c: tube(Y, (x + a, y, z + b), (x + a, y + H, z + b), .11, n=4)
        m = 18
        for j in range(m):
            y0, y1 = y + H * j / m, y + H * (j + 1) / m
            for i in range(4):
                a, b = c[i], c[(i + 1) % 4]
                if j % 2: a, b = b, a
                tube(Y, (x + a[0], y0, z + a[1]), (x + b[0], y1, z + b[1]), .06, n=3)
        jd = (.862, -.507)
        yy = y + H + .3
        for o in (-.55, .55):
            tube(Y, (x - jd[0] * 11 - jd[1] * o, yy, z - jd[1] * 11 + jd[0] * o), (x + jd[0] * 38 - jd[1] * o, yy, z + jd[1] * 38 + jd[0] * o), .09, n=4)
        tube(Y, (x - jd[0] * 11, yy + 1.2, z - jd[1] * 11), (x + jd[0] * 38, yy + 1.1, z + jd[1] * 38), .09, n=4)
        for j in range(20):
            r0, r1 = -11 + 49 * j / 20, -11 + 49 * (j + 1) / 20
            o = -.55 if j % 2 else .55
            tube(Y, (x + jd[0] * r0 - jd[1] * o, yy, z + jd[1] * r0 + jd[0] * o), (x + jd[0] * r1, yy + 1.15, z + jd[1] * r1), .05, n=3)
        tube(Y, (x, yy, z), (x, yy + 6, z), .35, .12, 4)
        for r in (-10, 26): tube("#3a3c3e", (x, yy + 5.9, z), (x + jd[0] * r, yy + 1.2, z + jd[1] * r), .03, n=3)
        box("#e8e8e4", x + 1.3, z + .8, yy - 1.6, 1.3, 1.9, 1.5)
        for r in (-10.2, -8.8): box(CONC, x + jd[0] * r, z + jd[1] * r, yy - 2.0, 1.1, 2.2, 1.6, math.atan2(jd[1], jd[0]))
        tube("#2a2b2c", (x + jd[0] * 22, yy, z + jd[1] * 22), (x + jd[0] * 22, yy - 17, z + jd[1] * 22), .03, n=3)
    solid("site", "Crane base", y - .5, y + 6, [(x - 1, z - 1), (x + 1, z - 1), (x + 1, z + 1), (x - 1, z + 1)])


# ---------------------------------------------------------------- write
import gzip
_h = np.frombuffer(gzip.decompress(open(os.path.join(HERE, "../../data/terrain/h_-1_0.bin"), "rb").read()), "<i2").reshape(201, 201) * .1


def SITE_Y(x, z):
    fx, fz = (x + 1000) / 5, z / 5
    a, b = int(fx), int(fz)
    tx, tz = fx - a, fz - b
    return float((_h[b, a] * (1 - tx) + _h[b, a + 1] * tx) * (1 - tz) + (_h[b + 1, a] * (1 - tx) + _h[b + 1, a + 1] * tx) * tz)


def along(pts, off):
    """A footway line moved `off` metres to the E side of The Brook."""
    out = []
    for i, p in enumerate(pts):
        a, b = pts[max(0, i - 1)], pts[min(len(pts) - 1, i + 1)]
        L = math.dist(a, b); n = ((b[1] - a[1]) / L, -(b[0] - a[0]) / L)
        if n[0] < 0: n = (-n[0], -n[1])
        out.append((round(p[0] + n[0] * off, 2), round(p[1] + n[1] * off, 2)))
    return out


# lines follow the E footway of The Brook (way 1277), N to S; the W side is the front
_b = along([(-188.9, 737.6), (-184.1, 745.4), (-180.7, 750.9)], 1.7)
_w = along([(-168.4, 765.5), (-161.0, 773.6), (-156.0, 779.8), (-149.0, 788.7), (-144.4, 795.1)], 2.6)      # (2.6: clear of the line the walkers take)
_c = along([(-122.6, 826.8), (-115.8, 835.8), (-109.4, 844.1), (-103.0, 852.3)], 1.7)
YARD = dict(blue=_c, blue_y=[max(SITE_Y(*p) for p in _c) + .95] * 4, buff=_b, buff_y=[SITE_Y(*p) + 2.0 for p in _b], white=_w, white_y=[SITE_Y(*p) + 1.35 for p in _w],
            flags=[(x, z, SITE_Y(x, z)) for x, z in along([(-165.0, 769.2), (-158.5, 776.7), (-152.5, 784.2), (-146.5, 792.2)], 3.6)])

GROUPS = dict(dockroad=(dockroad, (-313, 492)), corner=(corner, (-268, 566)), brookhouse=(brookhouse, (-264, 580)), court=(court, (-212, 650)),
              jobcentre=(jobcentre, (-184, 713)), yard=(yard, (-168, 768)), frame=(frame, (-250, 670)), carpark=(carpark, (-180, 795)), shed=(shed, (-126, 880)), pumping=(pumping, (-166, 862)), inner=(inner, (-290, 690)), site=(site, (-310, 595)))


def main():
    out = os.path.join(HERE, "../../assets/models/")
    data, only = [], sys.argv[1:]
    for name, (fn, org) in GROUPS.items():
        G.signs = []; n = []
        for far in (False, True):
            start(far); fn()
            n.append(tris())
            write(out + "lm_sv_chatham_brook_%s%s.glb" % (name, "_far" if far else ""), {name: G.parts}, org)
        print("%-11s near %5d far %5d  parts %d" % (name, n[0], n[1], len(G.parts)))
        rings = ",\n\t\t\t".join(json.dumps(r) for r in SOLID.get(name, []))
        signs = ",\n\t\t\t".join(json.dumps(s, ensure_ascii=False) for s in G.signs)
        FL = ", ".join("%.2f, %.2f, %.2f" % p for p in FLOOR.get(name, []))
        data.append('\t"%s": {"origin": Vector2(%s, %s),\n\t\t"solid": [\n\t\t\t%s],\n\t\t"signs": [%s], "floor": [%s]},' % (name, org[0], org[1], rings, ("\n\t\t\t" + signs) if signs else "", FL))
    gd = os.path.join(HERE, "../../scripts/lm_sv_chatham_brook.gd")
    if os.path.exists(gd):
        t = open(gd, encoding="utf-8").read()
        h = "# Written by tools/models/lm_sv_chatham_brook.py: do not edit below this line.\n"
        t = t[:t.index(h) + len(h)] + "const PHOTO := {\n" + "".join('\t"%s": [%s, Color(%s, %s, %s)],\n' % (k, v[0], *v[1]) for k, v in PHOTO.items()) + "}\nconst DATA := {\n" + "\n".join(data) + "\n}\n"
        open(gd, "w", encoding="utf-8", newline="\n").write(t)


def heights():
    """deliver/heights.csv: every solid piece with the fixed heights used and the ground it was set from."""
    rows = ["group,name,x,z,fixed_bottom,fixed_top,ground_height_lowest,ground_height_highest"]
    for g, l in SOLID.items():
        for s in l:
            q = list(zip(s[3::2], s[4::2])); h = [SITE_Y(*p) for p in q]
            rows.append("%s,%s,%.2f,%.2f,%.2f,%.2f,%.2f,%.2f" % (g, s[0].replace(",", ""), sum(p[0] for p in q) / len(q), sum(p[1] for p in q) / len(q), s[1], s[2], min(h), max(h)))
    open(os.path.join(HERE, "lm_sv_chatham_brook_heights.csv"), "w", newline="\n").write("\n".join(rows) + "\n")


main()
heights()
